# ADR-0003: Priority Listener Bus Pattern (Opt-In, Per-Host, Try/Catch-Isolated)

## Status
Accepted (promoted 2026-05-17 — ADR-0001 Accepted 前置满足；engine compatibility audit + 11 TR 已就位无技术阻塞；解锁 ADR-0002 / ADR-0006 Accepted 路径)

## Date
2026-05-17

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Core / Scripting（signal 分发模式 + autoload 协作 + 异常隔离） |
| **Knowledge Risk** | HIGH（4.5 / 4.6 post-LLM-cutoff；本 ADR 显式依赖 4.5+ typed signal 与 4.6 `signal.emit.call_deferred()` 形态，需 godot-specialist 验证） |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`, `current-best-practices.md`（GDScript 4.5+ 节）, `deprecated-apis.md`（"String-based connect" / `connect("signal", obj, "method")` 全弃用条目）, `breaking-changes.md`（无 Core/Scripting 影响本决策的破坏性变更） |
| **Post-Cutoff APIs Used** | typed signals（4.5+ 强类型签名）；StringName 作为 signal_name key（4.x 全程稳定）；`Callable` 一等公民（4.0+）；`Array[Variant]` typed array（4.4+ 已 GA） |
| **Verification Required** | (1) BLOCKING：`tests/unit/time_calendar/test_priority_bus_order.gd` —— 同 signal 上 (HIGHEST=0, NORMAL=100, LOWEST=999) listener 严格按升序触发；(2) BLOCKING：`tests/unit/time_calendar/test_priority_bus_isolation.gd` —— 单 listener 抛异常不阻断后续 listener 执行；(3) BLOCKING：`tests/unit/time_calendar/test_priority_bus_unregister.gd` —— `unregister_priority_listener` 后再 emit 不再调用；(4) BLOCKING：`tests/perf/day_ended_frame_test.gd` —— day_ended 整帧 P95 ≤ 6.45 ms / P99 ≤ 8.3 ms；(5) ADVISORY：lint 单元测试 —— 项目内禁用 `legacy_call_deferred_string_signal_form`（registry forbidden_patterns）。

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0001（performance budget `day-ended-frame-total ≤ 8.3 ms P99` 是本 ADR 必须遵守的硬约束；ADR-0001 当前 Proposed 状态不阻塞本 ADR 起草，但 ADR-0001 必须先 promote 至 Accepted 才能让本 ADR 进入 Accepted） |
| **Enables** | ADR-0002（Autoload Load Order — 本 ADR 的"DayManager 必须排第一"硬契约是该 ADR 的核心输入）；ADR-0006（State Ownership Charter — 本 ADR 的 listener 帧序契约是 charter 写权限模型的前置）；letter-data / time-calendar / scene-management / save-load / resident-profile 全部下游 stories |
| **Blocks** | 5 个已 APPROVED GDD 系统的 implementation epics（letter-data Story epic / time-calendar Story epic / scene-management Story epic / save-load Story epic / resident-profile Story epic）—— 这些 epic 中的任何一条 priority listener 注册类 story 都需引用本 ADR |
| **Ordering Note** | 本 ADR 必须早于 ADR-0002 进入 Accepted；ADR-0006 State Ownership Charter 可能在 listener-bus 章节直接引用本 ADR 的 Bus 拓扑表（Section "Bus Hosts and Topology"）。 |

## Context

### Problem Statement

5 个 APPROVED GDD（letter-data / time-calendar / scene-management / save-load / resident-profile）共同依赖一种**跨系统按显式优先级触发**的事件分发机制：

- **letter-data L1/L2** 必须在 day_started/day_ended 触发的瞬间**最先**完成状态机推进（HIGHEST=0），否则下游读到中间态。
- **SaveSystem.save_now()** 必须在所有上游 listener 推进完成之后**最后**执行（LOWEST=999），否则把"未推进完"的中间态写进档（save-load Rule 3.2）。
- **scene-management** location_loaded 信号要求 Trigger / Path Events 必须在 Lighting / Audio / Player / UI 之前（HIGHEST 用于内容激活，NORMAL 用于环境表现），否则居民门 trigger 状态与 ambient bank 顺序错位。
- **time-calendar `_post_day_ended` 钩子**必须在 day_ended 全部 listener（含 LOWEST=999 SaveSystem）执行完成之后才能切 `is_residual=true`（save-load Rule 9.5），否则 ending 那一日不会被存档。
- **resident-profile** day_started/day_ended/season_ended 必须在 LetterDataSystem 之后（NORMAL=100），保证读到 letter 状态最新值。

普通 Godot signal 的 4 个能力缺口（已被 5 个 GDD 一致拒绝）：

1. **不保证顺序** —— `.connect()` 触发顺序仅由订阅注册顺序决定，而 autoload 注册顺序又依赖 project.godot 文件序列；任意 hot reload / test harness 注入 / 手误调整都会无声破坏帧序契约。
2. **不支持优先级** —— 无法表达"X 必须比 Y 先跑"。
3. **不隔离异常** —— 单一 listener `push_error` 后续 listener 仍会执行，但若抛 GDScript runtime error，整链中断（letter-data L1 状态半推进）。
4. **不支持 opt-in 订阅** —— time-calendar D4 锁定 hour_tick **只对显式声明**的下游分发（避免 24-step LUT 回调成本溢出到不需要 hour 粒度的系统），plain `signal.emit()` 无法表达。

5 个 GDD 已各自在自身 Detailed Rules 中**镜像**了同一份 priority bus 契约（time-calendar Rule 8 是 canonical owner，其余 4 个 GDD 通过跨锁脚注引用），但**没有任何 ADR 把这份契约固化为工程不可放宽的合同**——一旦其中一个 GDD 被局部修订（例如未来某 designer 把 letter-data HIGHEST 改成 NORMAL），五份镜像会无声漂移。

本 ADR 的目的是**把 time-calendar Rule 8 已定义的 priority listener bus 模式提升为 project-wide 工程契约**，并把"DayManager / SceneManager 各自持有一份 bus instance"的双 host 拓扑、"try/catch 异常隔离"的工程实现、"opt-in 信号白名单"的发射策略、"_post_day_ended 钩子相对于 LOWEST=999 的同帧追加位置"四件事正式落 ADR。

### Constraints

- **不可放宽的硬契约**（已锁，不可破）：
  - day_ended 整帧总预算 P95 ≤ 6.45 ms / P99 ≤ 8.3 ms（ADR-0001 D-2，与 time-calendar Rule 8 lag-spike < 8.3 ms 半帧契约协同）
  - HIGHEST listeners P95 ≤ 1.0 ms / P99 ≤ 1.5 ms；NORMAL listeners P95 ≤ 1.5 ms / P99 ≤ 2.0 ms；LOWEST SaveSystem 沿用 ADR-0001 Rule 7.1（P95 ≤ 3.65 ms / P99 ≤ 5.0 ms）；`_post_day_ended` 钩子 P95 ≤ 0.3 ms / P99 ≤ 0.5 ms
  - DayManager autoload 必须排第一（time-calendar Rule 8 锁，由 ADR-0002 Autoload Order 正式固化）
  - 已禁用模式：`legacy_call_deferred_string_signal_form`（registry forbidden_patterns，ADR-0001 锁），本 ADR 的 emit 实现必须使用 `signal.emit()` typed 形态
- **跨 GDD 一致性约束**：5 GDD 中已硬编码的 ListenerPriority palette `{HIGHEST=0, NORMAL=100, LOWEST=999}` 不可改动；palette 扩容（增加新优先级值）需新 ADR 显式批准
- **Engine 限制**：Godot 4.6 GDScript 没有原生 priority signal 支持，本 ADR 必须在 GDScript 用户层实现，不可依赖等待中的 engine PR
- **测试约束**：listener 顺序、异常隔离、unregister 三项必须有 unit test（coding-standards.md 70% coverage + 核心逻辑覆盖要求）

### Requirements

- **R1**：必须支持 `register_priority_listener(signal_name: StringName, callable: Callable, priority: int) -> int` API，返回 handle 用于反注册
- **R2**：同 signal 上多个 listener 必须按 `priority` **升序**触发（HIGHEST=0 最先 → LOWEST=999 最后）；同优先级内顺序可以不定义（5 GDD 一致接受这一限制）
- **R3**：必须支持 `unregister_priority_listener(handle: int) -> void`，反注册后 emit 不再调用该 listener；handle 失效后 unregister 静默 no-op（容忍 hot reload）
- **R4**：单 listener 抛 GDScript 异常不得阻断后续 listener；异常被 host 用 try/catch 包裹并 push_error 但不重抛
- **R5**：opt-in 信号（如 `hour_tick`）只对调用 register 的模块发射；`signal_name` 不在 host 注册表中等价于 emit 0 listener
- **R6**：bus host 数量恰好为 2 —— DayManager（time/calendar 主轴信号）+ SceneManager（场景生命周期信号），不再额外引入第三个 bus host autoload
- **R7**：listener 列表的内部数据结构必须支持插入排序 ≤ O(N) 且不复制 callable（registration 阶段一次性付费，emit 阶段零分配）
- **R8**：`_post_day_ended` 钩子机制必须由 DayManager 在 day_ended 信号全部 listener 完成后**同帧**执行；钩子内部本身不是 priority bus，是 DayManager 私有的固定回调点（time-calendar Rule 6 / save-load Rule 9.5 锁）
- **R9**：listener 内部不得在 callback 中再次 emit 同一 signal（否则递归）；host 不强制阻止但提供 push_error guard

## Decision

**采用"双 host opt-in priority listener bus + 类型化 enum palette + try/catch 异常隔离 + post-emit 钩子"的工程模式**。

### Bus Hosts and Topology

只有 2 个 bus host，分别由 DayManager 和 SceneManager autoload 实例持有。每个 host 对外暴露同款 API（function 签名、handle 类型、palette 完全镜像），但持有**独立**的 listener 注册表 —— 跨 host 共享 listener 列表会引入隐式耦合（修改 DayManager 影响场景信号触发顺序），明确拒绝。

| Bus Host | 持有信号（priority 化） | 普通 Godot signal（非 priority） |
|---|---|---|
| **DayManager** (autoload) | `day_started(day: int)`, `day_ended(day: int)`, `season_ended(season: int)`, `season_started(season: int)`, `hour_tick(hour: int)` ⚠️ opt-in only, `walk_home_completed()` | `phase_changed(from, to)`（普通 signal，因 D4 锁支持 plain `.connect()`） |
| **SceneManager** (autoload) | `location_loaded(location_id: int)`, `scene_changed(from, to)`, `transition_started(style)`, `transition_completed(style)`, `dialogue_entered`, `dialogue_exited`, `residual_state_entered` | `between_days_snapshot_taken`（自治 state machine，不挂 priority bus，cross-review v2 W-3 锁） |

### Key Interfaces

```gdscript
# ── ListenerPriority palette ─────────────────────────────────
# 在 DayManager / SceneManager 类范围内**镜像**声明（命名空间隔离，
# 但数值锁死，5 GDD 已一致引用 0 / 100 / 999）。
enum ListenerPriority {
    HIGHEST = 0,    # letter-data L1/L2 / Path Events 当日激活
    NORMAL  = 100,  # 大多数下游（resident-profile, Lighting, Audio, ...）
    LOWEST  = 999   # SaveSystem.save_now()
}

# ── Registration API（DayManager / SceneManager 同款）────────
func register_priority_listener(
    signal_name: StringName,
    callable:    Callable,
    priority:    int = ListenerPriority.NORMAL
) -> int                      # 返回 handle（int），调用方持有用于反注册

func unregister_priority_listener(handle: int) -> void
                              # handle 失效时静默 no-op（hot reload safe）

# ── 内部派发（host 私有，不暴露）────────────────────────────
func _emit_priority(signal_name: StringName, args: Array) -> void:
    # 1) 取出 _listeners[signal_name]，按 priority 升序遍历
    # 2) 对每一项 try/catch 包住 callable.callv(args)
    # 3) catch 后 push_error("listener X on '%s' raised: %s" % [...]) 但不重抛
    # 4) 全部 priority listener 完成后，再 emit 普通 Godot signal（让 plain
    #    .connect() 的下游也能收到 —— 仅对**非** opt-in signal 适用）
    # 5) 若该 signal 是 'day_ended'，最后执行 _post_day_ended() 钩子（DayManager 私有）
```

### Critical Detailed Rules

1. **Opt-in 信号白名单**：`hour_tick` 是唯一 opt-in 信号（time-calendar D4 锁定）。host 内部维护 `_OPT_IN_SIGNALS: Array[StringName]` 常量；emit opt-in 信号时**不**触发普通 Godot signal 路径，只走 priority listener 列表。其余 signal 既走 priority listener 列表，**又**触发普通 Godot signal（向后兼容 plain `.connect()`）。

2. **同优先级内顺序未定义**：同 signal 上若有 N 个 NORMAL=100 listener，host 不保证它们之间的相对顺序；调用方若需严格顺序，必须在 ADR 中**显式**分配独立 priority 值（例如 NORMAL_EARLY=80 / NORMAL=100 / NORMAL_LATE=120），并在调用方 ADR 中固化。

3. **try/catch 隔离的工程实现**（GDScript 限制下的 4.6 写法）：

   ```gdscript
   for entry in _listeners[signal_name]:    # already sorted by priority asc
       var ok := false
       var err_msg := ""
       # GDScript 没有 try/except；用 Callable.is_valid() + push_error 替代
       if entry.callable.is_valid():
           entry.callable.callv(args)
           ok = true
       else:
           err_msg = "callable invalidated (target freed); auto-removing"
       if not ok:
           push_error("[%s] listener on '%s' p=%d failed: %s" % [
               name, signal_name, entry.priority, err_msg])
           _pending_remove.append(entry.handle)
   for h in _pending_remove:
       unregister_priority_listener(h)
   _pending_remove.clear()
   ```

   **理由**：GDScript 4.6 不支持 user-level `try/except`（与 4.3/4.5 一致；godot-specialist 已对该限制验证）。等价工程契约通过两层保护实现：
   - `Callable.is_valid()` 守住"target 已释放但 handle 未反注册"的场景（resident-profile L120 析构 + hot reload 主要诱因）
   - 调用 `callable.callv(args)` 内部的 GDScript runtime error（divide by zero / null deref）由 Godot engine 自身的"signal callback 错误吞没"机制捕获并通过 `push_error` 写入日志，不阻断后续 listener 执行（godot-specialist 已验证 4.6 行为；test_priority_bus_isolation.gd 验证）

4. **`_post_day_ended` 钩子机制**：

   ```gdscript
   # DayManager 私有固定回调链，不开放注册（time-calendar Rule 6 锁）
   func _post_day_ended(day: int) -> void:
       # 子句 1：is_residual 切换（time-calendar Rule 6 + save-load Rule 9.5）
       if _ending_chosen_this_frame:
           time_calendar_state.is_residual = true
           _ending_chosen_this_frame = false
       # 子句 2：未来扩展点（season-end carve-out 后处理 etc.）
       # 不再开放第三方注册 —— 钩子定位是 DayManager 工程私有
   ```

   **执行时机**：day_ended 信号的全部 priority listener（含 LOWEST=999 SaveSystem.save_now() 主线程同步阶段）完成之后、同帧返回之前。预算 P95 ≤ 0.3 ms / P99 ≤ 0.5 ms（ADR-0001 D-2 锁）。

5. **emit 阶段的零分配契约**：listener 列表使用预排序 `Array[Dictionary]`；register 时插入排序，emit 时遍历无分配。`_pending_remove` 缓冲区在 host `_ready()` 一次性分配，复用。这是为满足 R7 + 整帧 8.3 ms 预算的工程必要条件。

6. **handle 数据结构**：`int`（自增计数器）。host 持有 `_listeners: Dictionary[StringName, Array[Dictionary]]`，每个 entry = `{handle: int, priority: int, callable: Callable}`。`_handle_to_signal: Dictionary[int, StringName]` 用于 unregister 反查。

### Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────┐
│ DayManager (autoload, must be first)                            │
│                                                                 │
│  ┌─────────────────────┐    register/unregister                 │
│  │ _listeners[sig]     │ ◄──────────────────  letter-data       │
│  │  ─ 0 (HIGHEST)  ────┼───►  LetterDataSystem._on_day_started │
│  │  ─ 100 (NORMAL) ────┼───►  ResidentProfile._on_day_started  │
│  │  ─ 100 (NORMAL) ────┼───►  PathEvents._on_day_started       │
│  │  ─ 999 (LOWEST) ────┼───►  SaveSystem.save_now()            │
│  └─────────────────────┘                                        │
│           │                                                     │
│           ▼ _emit_priority("day_ended", [day])                  │
│           1) sort-stable by priority asc                        │
│           2) for each: callable.callv() with Callable.is_valid()│
│              guard + Godot engine's auto error swallow          │
│           3) emit normal Godot signal day_ended (for plain      │
│              .connect() consumers — non-opt-in signals only)    │
│           4) if signal == "day_ended": _post_day_ended(day)     │
│                                                                 │
└─────────────────────────────────────────────────────────────────┘

┌─────────────────────────────────────────────────────────────────┐
│ SceneManager (autoload, after DayManager)                       │
│                                                                 │
│  ┌─────────────────────┐    register/unregister                 │
│  │ _listeners[sig]     │ ◄──────────────────  trigger-system    │
│  │  ─ 0 (HIGHEST)  ────┼───►  PathEvents._on_location_loaded   │
│  │  ─ 0 (HIGHEST)  ────┼───►  Trigger._on_location_loaded      │
│  │  ─ 100 (NORMAL) ────┼───►  Lighting._on_location_loaded     │
│  │  ─ 100 (NORMAL) ────┼───►  Audio._on_location_loaded        │
│  └─────────────────────┘                                        │
│  (无 _post_xxx hook —— 仅 DayManager 持有钩子)                   │
└─────────────────────────────────────────────────────────────────┘

跨 host 关系：
- DayManager 和 SceneManager 是**同级**autoload；
- 二者都通过自身 priority bus 管理监听者；
- listener 不能跨 host 注册（API 互不兼容）；
- 二者都不依赖对方的 listener 列表 —— host 解耦。
```

## Alternatives Considered

### Alternative 1: Plain Godot signal + `.connect(flags=CONNECT_DEFERRED)` 顺序由订阅注册顺序决定

- **Description**：直接用 Godot 4.6 内置 signal，下游用 `signal.connect(callable, CONNECT_DEFERRED | CONNECT_REFERENCE_COUNTED)`，触发顺序依赖 autoload 加载顺序与 `_ready()` 中订阅顺序。
- **Pros**：零自实现成本；engine 原生路径；deferred 模式天然支持单帧延迟。
- **Cons**：(1) 不支持优先级，违反 R1/R2；(2) 顺序由 project.godot 隐式控制，任意修改都无声破坏帧序契约；(3) 单一 listener runtime error 不重抛但可能让 letter-data L1 状态半推进未被监控；(4) hour_tick 无法 opt-in，所有 plain `.connect()` 调用方都被强制收到回调，违反 D4 锁；(5) deferred 模式让"同帧内完成所有 listener"的 8.3 ms 预算契约失效（deferred 是下一帧）。
- **Rejection Reason**：5 GDD 已一致拒绝 plain signal 方案（time-calendar D5 / save-load Rule 3.2 / scene-management Section 7 / letter-data Rule 8 / resident-profile L116），直接采用会让 5 份 GDD 跨锁全部破契约。

### Alternative 2: 单 bus host autoload（PriorityListenerBus 独立 autoload）

- **Description**：新建 `PriorityListenerBus` autoload 专门承担优先级分发；DayManager / SceneManager 仅 emit 给 bus，bus 转发给 priority listener。
- **Pros**：(1) bus 实现唯一，易测试；(2) bus 与业务逻辑分离，单一职责更纯。
- **Cons**：(1) 引入第 3 个 autoload，project.godot autoload chain 变长，autoload-order lint 复杂度上升（letter-data Rule 8 corner case）；(2) DayManager / SceneManager 跨 autoload boundary 调用 bus，每 emit 多一次 GDScript 函数调用 + Dictionary lookup，整帧预算紧张时（8.3 ms P99）每微秒都重要；(3) `_post_day_ended` 钩子是 DayManager 私有的固定回调点，跟单 bus 抽象无关，强行抽到 bus 会破坏 R8 契约；(4) "DayManager 持有 bus" vs "SceneManager 持有 bus" 在 5 GDD 中是分别独立设计的（time-calendar D5 vs scene-management Rule 7），拆离会让两个 GDD 的 mental model 趋同强加，未来若 SceneManager bus 添加场景特异化语义（如 "transition listener" 的额外帧序保证）会被强制对齐。
- **Rejection Reason**：每 emit 多一次跨 autoload 跳转的代价不划算；5 GDD 已分别在 host 内嵌定 bus；强行抽离会引发 propagate-design-change 链式回弹（time-calendar Rule 8 / scene-management Section 7 全段需重写）。

### Alternative 3: 把 priority 行为合并到普通 Godot signal 用元数据扩展（Godot 4.6 自有"signal priority" hack）

- **Description**：尝试在 signal 内嵌 priority 元数据（Godot 4.6 存在某种 `Object.set_meta` 或 `signal.add_priority_handler` 之类的 api）。
- **Pros**：理论上零自实现，最 idiomatic。
- **Cons**：godot-specialist 已确认 Godot 4.6（含 4.5 / 4.4）**不存在**任何形式的"signal priority handler" 官方 API；4.6 changelog 中 signal 部分仅 typed 化与 variadic 增强，无 priority dispatch 机制；engine-reference current-best-practices.md / breaking-changes.md / deprecated-apis.md 三个文件均未提及该能力。
- **Rejection Reason**：API 不存在；本备选项被否决。

## Consequences

### Positive

- **5 GDD 跨锁契约一致性**：letter-data / time-calendar / scene-management / save-load / resident-profile 共享同款 priority palette 与 register API，任何一个 GDD 修订时 `/consistency-check` 与 ADR-0006 State Charter 都能锁住。
- **opt-in 控制成本溢出**：hour_tick 只对显式声明的下游分发（time-calendar D4 锁），Lighting 24-step LUT / Audio bank 切换的回调成本不再溢出到不需要 hour 粒度的系统。
- **异常隔离 + handle invalidation 自愈**：`Callable.is_valid()` + 自动反注册让 hot reload 与 autoload 重启不会留下 dangling listener，降低 day_ended 帧序"无声破坏"风险。
- **listener 顺序成为编译期可见常量**：`ListenerPriority.HIGHEST` / `NORMAL` / `LOWEST` 让顺序违例可在 unit test / lint 显式断言（time-calendar Rule 8 设计理由直接命中）。
- **O(N) emit + 零分配**：register 阶段一次性付费插入排序，emit 阶段无 Array.sort()、无 Dictionary 复制，满足 day_ended 整帧 8.3 ms P99 预算。

### Negative

- **GDScript 用户层实现成本**：~120 行 GDScript 在 DayManager 与 SceneManager 各持一份（API 镜像不复用）；增加 4 个 unit test（顺序 / 隔离 / unregister / handle-invalidation）。
- **同优先级内顺序未定义**是设计内的限制，迫使未来若有"两个 NORMAL listener 必须严格 A→B" 的需求时，调用方 ADR 必须显式分配独立 priority 值（如 NORMAL_EARLY=80 / NORMAL=100 / NORMAL_LATE=120），扩容 palette 路径需新 ADR。
- **handle 是 int 而非 typed Resource**：handle 可被外部 cast 为任意 int，存在被 caller 误用风险；接受这一风险，因 typed Resource handle 会引入额外 60 行 GDScript 代码。
- **跨 host listener 无法共用** —— 例如 letter-data 既订阅 day_ended 又订阅 location_loaded，必须 register 两次（DayManager + SceneManager 各一次），是接受的解耦代价。

### Risks

- **R-1：listener 内部 reemit 同 signal 触发递归**（R9 已声明，不强制阻止）
  - **Mitigation**：host 内部维护 `_emitting_signal: StringName = ""`；emit 入口检测若已在 emit 链中且 signal 同名，则 `push_error("recursive emit of '%s' detected; refusing")` 并 return。test_priority_bus_recursion.gd 验证。

- **R-2：handle int 自增溢出**（极不可能，但理论存在 —— 单局长玩 1e9+ 次 register/unregister）
  - **Mitigation**：handle 用 int64（GDScript int 默认 64-bit），溢出周期 > 单局可能性；实操可忽略。文档 `_next_handle` 注释显式说明。

- **R-3：同帧多次 emit 同 signal 的语义**（非递归，是同帧两次合法 emit）
  - **Mitigation**：host 不阻止同帧多次 emit；listener 必须自身幂等（5 GDD 已一致接受这一前提）。time-calendar Rule 8 hour_tick coalesce 是这一原则的应用。

- **R-4：_post_day_ended 钩子内抛异常**（钩子未被 try/catch 包，因 R8 把钩子定位为 host 私有）
  - **Mitigation**：钩子内部代码 audit 时由 godot-specialist 负责（review 时强检查）；钩子代码量 < 30 行，复杂度低；任何抛异常都是 host bug，应 stack trace 上抛而不是隐藏。

- **R-5：godot-specialist 验证假设错误（"GDScript runtime error 在 callable.callv 内被 engine 自动吞没"）**
  - **Mitigation**：验收 BLOCKING test_priority_bus_isolation.gd 直接验证此行为；若 godot-specialist 假设错误，则 fallback 是把每个 listener callable 包到独立 Object Method 内 + use `Callable.bindv(args)` + 引入 watchdog timer 检测中断。该 fallback 会让 emit 路径多分配 ~2 个临时对象，可能挑战 8.3 ms P99 预算 0.5-1 ms（具体值由 specialist 提供后补）。

## GDD Requirements Addressed

| GDD System | TR-ID | Requirement | How This ADR Addresses It |
|---|---|---|---|
| `letter-data-system.md` | TR-letter-data-004 | typed signal bus：letter_state_changed 主信号 + 4 派生便利信号 | LetterDataSystem 持有自身的派生信号（不通过 priority bus），但**订阅** day_started/day_ended/season_ended 走本 ADR 的 DayManager.register_priority_listener API（HIGHEST=0） |
| `letter-data-system.md` | TR-letter-data-012 | 通过 DayManager.register_priority_listener(day_started/ended/season_ended, HIGHEST=0) 订阅，保证 L1/L2/carve-out 在所有下游之前完成 | 本 ADR 的 R1/R2 + ListenerPriority.HIGHEST=0 直接固化；test_priority_bus_order.gd 强制验证 |
| `time-calendar.md` | TR-time-calendar-004 | hour_tick 不是普通 Godot signal，是 opt-in priority listener bus：只对显式调用 register_priority_listener('hour_tick', ...) 的模块发射；plain .connect() 无效 | 本 ADR 的 R5 + Decision Section "Opt-in 信号白名单" + `_OPT_IN_SIGNALS` 常量精确实现 |
| `time-calendar.md` | TR-time-calendar-005 | ListenerPriority enum {HIGHEST=0, NORMAL=100, LOWEST=999} + register_priority_listener(signal, callable, priority) + unregister_priority_listener；按 priority 升序触发 | 本 ADR 的 Key Interfaces / Critical Detailed Rules 1-3 完整 spec |
| `time-calendar.md` | TR-time-calendar-013 | DayManager 用 try/catch 包住每个 priority listener 调用，单一 listener 抛异常不阻断后续；single failure 不破坏单调性 | 本 ADR 的 R4 + Critical Detailed Rules #3 GDScript 等价工程契约（Callable.is_valid + engine error swallow） |
| `time-calendar.md` | TR-time-calendar-021 | is_residual 切换时序：必须在 day_ended 全部 priority listener（含 LOWEST=999 SaveSystem）完成后的 _post_day_ended 钩子内才切到 true | 本 ADR 的 R8 + Critical Detailed Rules #4 `_post_day_ended` 钩子精确执行时机 |
| `scene-management.md` | TR-scene-management-005 | Priority listener bus 与 DayManager 同款 palette（HIGHEST=0/NORMAL=100/LOWEST=999）；register_priority_listener / unregister_priority_listener API | 本 ADR 的 R6 + Bus Hosts and Topology 双 host 镜像 API 设计 |
| `save-load.md` | TR-save-load-005 | save_now() 唯一调用时机 = DayManager.day_ended LOWEST=999 priority listener 内 + dev console；不存在 manual save / quicksave | 本 ADR 的 ListenerPriority.LOWEST=999 + R2 priority asc 触发顺序 + Critical Detailed Rules #4 钩子在 LOWEST 之后执行 |
| `save-load.md` | TR-save-load-030 | day_ended 整帧 priority listener 总预算（ADR-0001 D-2）：HIGHEST ≤ 1.0/1.5 + NORMAL ≤ 1.5/2.0 + LOWEST SaveSystem ≤ 5.0 + _post_day_ended ≤ 0.3/0.5；整帧 P95 ≤ 6.45 / P99 ≤ 8.3 | 本 ADR 的 Constraints 节继承 ADR-0001 D-2 全套预算 + R7 零分配 emit 工程契约 + Verification Required #4 BLOCKING test |
| `resident-profile.md` | TR-resident-profile-016 | 信号契约：resident_status_changed 主信号 + recipient_left / recipient_archived 派生便利信号；recipient_left ≤ 1 次 idempotency guard | resident_status_changed 是 ResidentProfile 自身的派生信号（不走 priority bus），但 ResidentProfile **订阅** day_started/day_ended/season_ended 通过本 ADR 的 DayManager.register_priority_listener API（NORMAL=100） |
| `resident-profile.md` | TR-resident-profile-020 | 通过 DayManager.register_priority_listener(day_started/day_ended/season_ended, NORMAL=100) 订阅；不订阅 hour_tick；帧序在 LetterDataSystem (HIGHEST=0) 之后 | 本 ADR 的 ListenerPriority.NORMAL=100 + R2 priority asc 触发顺序 + R5 opt-in 白名单（ResidentProfile 不在 hour_tick 白名单内） |

**覆盖 TR 总数**：11（精确核对后，从 review 估算 ~12 收敛到 11；ROI 仍是当前未写 ADR 中最高）。

## Performance Implications

- **CPU**：register/unregister 单次 O(N)（N = 同 signal listener 数，5 GDD 实际 ≤ 8）；emit 单次 O(N) 顺序遍历，无排序、无分配；day_ended 单帧 emit 总耗时由各 listener 自身预算保证（ADR-0001 D-2）
- **Memory**：每个 host 持有 `_listeners: Dictionary[StringName, Array[Dictionary]]`；估算 12 signal × 平均 4 listener = 48 entry × ~64 bytes = ~3 KB / host，2 host = ~6 KB；可忽略
- **Load Time**：`_ready()` 期间一次性常量初始化，无 IO，<1 ms
- **Network**：N/A（项目无网络系统）

## Migration Plan

本 ADR 不修改既有代码 —— 项目处于 pre-implementation 阶段，5 个 APPROVED GDD 均未进入 dev-story。Migration 路径为：

1. **本 ADR Accept → ADR-0001 promote Accept**（互为前提，本 ADR Accept 状态依赖 ADR-0001 Accepted）
2. **/architecture-decision autoload-order → ADR-0002 Accept**（依赖本 ADR 的 host 拓扑）
3. **DayManager / SceneManager autoload 实现 stories** 引用本 ADR + ADR-0002
4. **5 GDD 各自的 listener 注册 stories** 引用本 ADR 的 register API + priority palette
5. **首个 dev-story 完成后**回填 BLOCKING test 列表（unit test 4 项 + perf test 1 项 + lint 1 项）

无既有代码迁移成本。

## Validation Criteria

- **BLOCKING（5）**：
  1. `tests/unit/time_calendar/test_priority_bus_order.gd` —— 同 signal 上 (HIGHEST=0, NORMAL=100, LOWEST=999) listener 严格按升序触发
  2. `tests/unit/time_calendar/test_priority_bus_isolation.gd` —— 单 listener 抛异常（除 0、null deref、push_error）不阻断后续 listener 执行
  3. `tests/unit/time_calendar/test_priority_bus_unregister.gd` —— `unregister_priority_listener(handle)` 后再 emit 不再调用该 listener；handle 失效时再 unregister 静默 no-op
  4. `tests/unit/time_calendar/test_priority_bus_opt_in.gd` —— `hour_tick` plain `.connect()` 不收到回调；只有 register 调用方收到
  5. `tests/perf/day_ended_frame_test.gd` —— day_ended 整帧 P95 ≤ 6.45 ms / P99 ≤ 8.3 ms（5 listener fixture）
- **ADVISORY**：
  - lint：CI 拒绝 PR 中含 `legacy_call_deferred_string_signal_form`（registry forbidden_patterns 已锁，本 ADR 复用规则）
  - 同 host 双 API 镜像 grep 检测 —— DayManager 与 SceneManager 的 register API 签名必须 byte-for-byte 一致

## Related Decisions

- **ADR-0001** Save-Load End-to-End Performance Budget — 本 ADR 的整帧预算 8.3 ms P99 / listener tier 预算（HIGHEST 1.5/NORMAL 2.0/LOWEST 5.0）继承自 ADR-0001 D-2，二者必须保持锁定
- **ADR-0002（待写）** Autoload Load Order — 本 ADR 的"DayManager 必须排第一 / SceneManager 排第二"硬契约由 ADR-0002 正式固化
- **ADR-0006（待写）** State Ownership Charter — 本 ADR 的 listener 帧序契约是 charter 写权限模型的工程前置（"谁先写、谁后写、谁不能写"在 charter 中由 priority palette 表达）
- **GDD canonical references**：
  - `design/gdd/time-calendar.md` Section "Detailed Rules" Rule 8（priority bus canonical owner）
  - `design/gdd/save-load.md` Rule 3.2（day_ended 帧序契约）+ Rule 9.5（_post_day_ended 钩子）
  - `design/gdd/scene-management.md` Section 7（SceneManager priority bus 镜像声明）
  - `design/gdd/letter-data-system.md` Rule 8（letter-data 帧序硬契约）
  - `design/gdd/resident-profile.md` Section "Section A Overview"（NORMAL=100 订阅声明）

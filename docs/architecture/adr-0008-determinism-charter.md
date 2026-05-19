# ADR-0008: Determinism Charter — Project-Wide Deterministic Computation Rules

## Status
Accepted (2026-05-17)

## Date
2026-05-17

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Core (cross-cutting — formula determinism, RNG policy, iteration order, signal frame contract, replay harness) |
| **Knowledge Risk** | LOW（本 ADR 不依赖 4.4–4.6 任何 post-cutoff API；引用的 Dictionary insertion-order、HashingContext、StringName 全为 4.0 GA） |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`、`docs/engine-reference/godot/breaking-changes.md`、`docs/engine-reference/godot/deprecated-apis.md`、`docs/engine-reference/godot/modules/`（核心模块） |
| **Post-Cutoff APIs Used** | None（HashingContext、StringName、Dictionary 迭代顺序、Time 单调时钟均为 4.0 GA） |
| **Verification Required** | (1) Headless CI 下 `HashingContext.start(HASH_SHA256)` + 多次 update + finish 字节级稳定；(2) Dictionary 迭代顺序在 `--headless` + dummy audio driver 下与编辑器一致；(3) StringName 字典序比较 `<` 在中文 ID 与英文 snake_case 混合下与 `String(...) <` 等价（D-2 fallback 路径必须显式 `String()` 转换）。 |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0003 (Priority Listener Bus Pattern) — D-4 帧序契约 normative reference；ADR-0006 (State Ownership Charter) — D-5 residual freeze 与 D-5 residual_write_deny 互补；ADR-0007 (Editor Validation / CI Lint) — D-6 SHA-256 harness 工程契约由 ADR-0007 D-6 提供，本 ADR 锁定语义层 fixture 范围与可重放面 |
| **Enables** | State Machine Charter ADR（依赖 D-2 tie-break + D-3 迭代顺序定义跨 FSM 仲裁）；Dialogue Resume ADR（依赖 D-5 residual freeze 边界判定 + D-1 wall-clock 禁用） |
| **Blocks** | None（无 epic 直接 block；但促成 letter-data / resident-profile / save-load 三 epic 的 N=5 重放回归测试可验收） |
| **Ordering Note** | 必须 Accepted 后才能解锁 control-manifest 中的 R-DET-* 规则槽（ADR-0007 D-2 已为其预留 slot 但未注册具体规则）。Accepted 后建议立即触发 ADR-0007 D-2 的 R-DET-* 规则注册微修订。 |

## Context

### Problem Statement

项目 4 处 GDD（letter-data §L3 / resident-profile §R3 / time-calendar §residual / save-load §V-2）已分散声明 "deterministic / N=5 重放一致 / SHA-256 hash 比对" 期望，但缺一份顶层 charter 显式锁定全局 D-rules。具体未锁定项：

1. **gameplay-state 是否允许 RNG**（写作期 RNG 用于内容生成 vs runtime gameplay-state 写入 RNG 是否禁用）
2. **canonical tie-break 算法**（letter-data L3 三键 + resident-profile R3 字典序仲裁是否提升为 project-wide 规则；新系统应继承哪种 tie-break 协议）
3. **Dictionary 迭代顺序协议**（Godot 4.6 文档化保证 Dictionary 是 insertion-ordered，但跨系统 fan-out 是否仍需 explicit sort）
4. **Season.residual 运行时 freeze 语义**（ADR-0006 D-5 锁了 residual_write_deny mutator 拒写；但 hour_tick / phase_changed / day_started / day_ended 信号在 is_residual=true 时是否还发射，无 ADR 显式锁——TR-time-cal-010 partial 长期未收口）
5. **SHA-256 N=5 重放 harness 的语义层 fixture 范围**（ADR-0007 D-6 锁了工程契约：N=5、SHA-256、报告格式；但 fixture 应该 hash 哪些字段、hash 谁的 serialize() 输出、何时取快照——属于语义层契约，需本 ADR 锁定）

### Constraints

- **不引入新的 RNG 抽象层**：项目尚未使用任何 RNG，禁令是当前实际实践的成文化；不为"未来可能的 RNG 内容生成"预留架构。
- **不修改已 Accepted ADR 的 Decision 部分**：本 ADR 通过 normative reference 引用 ADR-0003 / ADR-0006 / ADR-0007，不重写它们的规则。
- **Godot 4.6 Dictionary 行为契约**：4.6 文档明确 Dictionary 保持 insertion 顺序；本 ADR 依赖此契约，并以"跨系统 fan-out 仍需 explicit sort"作为防御。
- **静态类型 GDScript 限制**：StringName 的 `<` 比较未在 Godot 4.6 文档中明确为 lexicographic；D-2 fallback 路径必须显式 `String(name_a) < String(name_b)`，避免依赖未文档化语义。

### Requirements

- 必须显式声明 gameplay-state 输入的 RNG / wall-clock / ticks_msec 禁用边界（D-1）
- 必须将 letter-data L3 三键仲裁 + resident-profile R3 字典序仲裁的"id 字典序作为终极仲裁键"提升为 project-wide canonical 规则（D-2）
- 必须为跨系统 fan-out（一个信号触发多个监听器写各自状态）锁定迭代顺序协议（D-3）
- 必须 normative reference ADR-0003 帧序契约，标记 day_tick HIGHEST=0 → NORMAL=100 为确定性前提（D-4）
- 必须显式锁定 Season.residual 子态运行时信号 freeze 语义，收口 TR-time-cal-010 partial（D-5）
- 必须显式锁定 SHA-256 N=5 重放 harness 的语义层 fixture 契约（哪些 SaveData 字段必须进 hash），与 ADR-0007 D-6 工程契约对应（D-6）
- 必须列出 forbidden patterns 供 ADR-0007 D-7 lint runner 后续注册（D-7）

## Decision

本 ADR 建立项目 **Determinism Charter**，由 7 个互补子规则 D-1 至 D-7 构成，覆盖输入禁令、仲裁算法、迭代协议、帧序引用、residual freeze、重放 harness、forbidden patterns 七个维度。所有 D-rules 适用范围为 **gameplay-state 写入路径**（即 SaveData root 经 serialize() 入档的字段或其推导链路），不限制纯 UI / 视觉 / 音效 / 写作期工具链。

### D-1: Gameplay-State Input Forbidden List（输入禁令）

任何 **写入 gameplay-state** 的算法路径禁用以下输入源：

| Forbidden Input | Forbidden API | Allowed 替代 |
|---|---|---|
| RNG（任何形式） | `randf()`、`randi()`、`RandomNumberGenerator`、`Math.random*` | 无；项目 Pillar "家会记住你替它记住的一切" 明确拒绝随机性 |
| Wall-clock 时间 | `Time.get_datetime_dict_from_system()`、`Time.get_unix_time_from_system()`、`OS.get_system_time_*` | `DayManager.in_game_seconds`（受冻结条件 + time_scale 控制） |
| 引擎 ticks 计数 | `Time.get_ticks_msec()`、`Time.get_ticks_usec()` | `DayManager.in_game_seconds`；性能埋点可用 ticks 但**不入档** |
| 帧增量 | `delta`（process / physics_process 的入参） | gameplay-state 算法用 `DayManager` 单调时间；视觉插值可用 delta |

**Carve-outs（明示豁免）**：
- 视觉抖动 / 镜头摇晃 / 粒子效果：可用 RNG，因不入档（write_access 边界外）
- Performance harness（V-2 测试规约 ticks 测量）：可用 ticks_msec，因测量值不入 SaveData
- 写作期 dev tool（编辑器 plugin、placeholder generator）：可用 RNG，因运行在 EditorPlugin 上下文不在 release build

### D-2: Canonical Tie-Break Algorithm（仲裁算法）

提升 letter-data L3 + resident-profile R3 的 "**id 字典序作为终极仲裁键**" 为 project-wide canonical 规则。任何需要在多候选中选 1 的算法**必须**遵循以下三层仲裁结构：

```
ranked_candidates = sort(
    candidates,
    by = (primary_key DESC, secondary_key DESC, tertiary_id_lex_asc ASC)
)
winner = ranked_candidates[0]
```

**ID 比较实现规则**：

```gdscript
# CORRECT — 显式 String 转换避开 StringName 未文档化语义
func _id_lex_lt(a: StringName, b: StringName) -> bool:
    return String(a) < String(b)

# WRONG — 依赖 StringName 直接 < 比较的未文档化行为
# return a < b  # may silently change in future Godot versions
```

**Tie-break 终极兜底**：当三层 key 全部相等时（理论上不应发生，因 id 全局唯一），**抛 assert 而非静默选第一个**——D-2 把这种情形视为数据违例（duplicate id 已被 ADR-0007 R-LINT-EDITOR lint 卡住）。

**适用范围**：
- letter-data L3 emotional weather override 仲裁（已实现，本 ADR 仅 normative reference）
- resident-profile R3 同帧多 leaver 排序（已实现）
- 未来任何 "多候选取一" 场景：必须显式声明 primary/secondary key，最终用 `_id_lex_lt` 兜底

### D-3: Dictionary Iteration Order Protocol（迭代顺序协议）

Godot 4.6 文档保证 Dictionary 保持 insertion 顺序。但本 ADR 把以下区分定为强制：

| 场景 | 协议 | 理由 |
|---|---|---|
| 单系统内部迭代（owner 自己读写） | 直接 `for k in dict:` | insertion-order 保证已足够；且 owner 控制 insertion 顺序 |
| 跨系统 fan-out（一个信号 → 多个外部监听器） | **必须** `for k in dict.keys().sorted():` 或显式 sort_custom | insertion 顺序受调用次序影响；跨系统调用次序无保证 |
| Hash 输入（D-6 SHA-256 fixture） | **必须** `for k in dict.keys().sorted():` | hash 必须对相同 logical state 产生相同 bytes；sorted keys 是唯一稳定输入 |
| Resource 反序列化（deserialize 内部） | 直接 `for k in data:` | typed Resource 字段顺序由 ADR-0004 STATIC_SLOTS 决定；data 已是稳定序 |

**StringName key 排序**：跨系统 fan-out / hash 输入路径若 key 类型为 StringName，必须 `dict.keys().map(func(k): return String(k)).sorted()` 后取回，避免 StringName 排序未文档化。

### D-4: Frame Order Contract（帧序契约 — Normative Reference）

本 ADR **不重新定义**帧序协议。Normative reference：

- ADR-0003 (Priority Listener Bus Pattern) — `register_priority_listener(signal, callable, priority)` API
- letter-data §Dependencies — `day_tick HIGHEST=0` 在 letter-data
- resident-profile §Dependencies L258 — `day_tick NORMAL=100` 在 resident-profile，必须在 letter-data 之后

**确定性前提声明**：本 charter 的 D-1 至 D-7 仅在帧序契约满足时成立。若任何 listener 用 `signal.connect()` 而非 `register_priority_listener()`，等同绕过帧序契约，破坏全局确定性——应由 ADR-0007 R-LINT-CI-* 规则在 CI 期阻拦（已注册）。

### D-5: Season.residual Runtime Freeze Semantics（运行时 freeze 语义）

**收口 TR-time-cal-010 partial。** ADR-0006 D-5 已锁 residual_write_deny（mutator 拒写）；本 D-5 锁信号发射层：

当 `DayManager.is_residual == true`（即 Season.residual 子态激活后）：

| 信号 | Freeze 行为 | 唯一豁免 |
|---|---|---|
| `hour_tick` | **不发射** | 无 |
| `phase_changed` | **不发射** | 无 |
| `day_started` | **不发射** | 无 |
| `day_ended` | **不发射** | 无 |
| `late_night_warning` / `late_night_pulse` | **不发射** | 无 |
| `walk_home_started` / `walk_home_completed` | **不发射** | 无 |
| `season_started` / `season_ended` | **可发射一次** | 仅 residual 激活瞬间的 `season_started(Season.residual)`；无后续 |

**实现协议**：DayManager 内部维护 `_signal_emit_guard()` 辅助方法，所有 emit 调用 `if _is_residual: return; emit_signal(...)`。该 guard 不是新 API，是 D-5 charter 在实现层的体现。

**与 ADR-0006 互补**：
- ADR-0006 D-5: residual_write_deny → mutator 调用被拒（DayManager.advance_day() 等抛 assert）
- 本 D-5: 信号发射 freeze → 即使 mutator 因 bug 被调到，下游也不会因信号触发执行任何 gameplay 逻辑

二者形成 **defense-in-depth**：write 层 + signal 层各一道闸门。

### D-6: SHA-256 N=5 Replay Harness — Semantic Layer（重放 harness 语义层）

ADR-0007 D-6 已锁工程契约（N=5、SHA-256、`tests/det/*.json` 报告路径、headless runner）。本 D-6 锁语义层：

**Fixture 范围（必须进 hash 的字段）**：

```yaml
hash_input_canonical_form:
  schema_version: int                        # ADR-0004 dual-anchor version
  time_calendar:                             # 完整 TimeCalendarSaveData
    current_day: int
    current_season: enum
    is_residual: bool
  letter_data:
    per_letter_state:                        # sorted by letter id (D-3)
      - id: StringName (as String)
        state: enum
        delivered_on_day: int
        delivered_at_timestamp: int
        unreachable_reason: enum
        read_by_player: bool
        dialogue_completed: bool
  resident_runtime_state:
    residents:                               # sorted by resident id (D-3)
      - id: StringName (as String)
        status: enum
        actual_leave_day: int
        leave_reason_resolved: string
    scheduled_leaves:                        # sorted by resident id key
      - resident_id: StringName (as String)
        target_day: int
  scene_state:
    current_location_id: enum
    residual_overlay_active: bool
```

**Hash 计算契约**：

```gdscript
# CORRECT — Godot 4.6 idiomatic
func compute_state_hash(save_data: SaveData) -> String:
    var ctx := HashingContext.new()
    ctx.start(HashingContext.HASH_SHA256)
    var canonical_json := JSON.stringify(_to_canonical_form(save_data), "", false)
    ctx.update(canonical_json.to_utf8_buffer())
    return ctx.finish().hex_encode()
```

**N=5 Replay 协议**：

1. 加载 fixture（`tests/fixtures/det/*.tres` typed Resource）
2. 跑确定性 day_tick 序列（fixture 自带 day_count + 每日 letter_delivered 队列）
3. 序列结束后调用 `compute_state_hash()` 得 H_i
4. 重复 5 次得 H_1..H_5；assert all equal
5. 若任何 H_i 不等：报告 diff 字段（ADR-0007 D-6 报告格式）

**Fixture 不进 hash 的字段（明示排除）**：
- `_orphans` 桶：因 orphan 检测依赖资源集，资源集变更会导致 hash 漂移；orphan 行为由 letter-data §5c step 3 / resident-profile §5c step 3 单独 lint
- WalkingSceneSnapshot：autoload-held，不进 SaveData root（ADR-0006 D-1）
- Performance 数据：ticks_msec 测量结果不入档

### D-7: Forbidden Patterns Registry Slot（forbidden patterns 占位）

以下模式由本 ADR 声明，由 ADR-0007 D-2 R-DET-* lint slot 注册具体 grep 规则（本 ADR 仅锁语义；CI grep 规则在 ADR-0007 D-2 章节修订时落实）：

| Pattern ID | Forbidden Behavior | Detection Hint |
|---|---|---|
| `gameplay_state_rng` | gameplay-state 写路径调用 RNG 函数 | grep `randf\|randi\|RandomNumberGenerator` 在 src/gameplay/**.gd 文件 |
| `wall_clock_in_gameplay_formula` | gameplay 公式读 wall-clock | grep `Time.get_datetime\|Time.get_unix_time\|OS.get_system_time` 在 src/gameplay/**.gd |
| `ticks_msec_in_gameplay_formula` | gameplay 公式读 ticks_msec | grep `Time.get_ticks_msec\|Time.get_ticks_usec` 在 src/gameplay/**.gd（src/perf/* 豁免） |
| `dictionary_iteration_without_explicit_sort_across_systems` | 跨系统 fan-out 用 `for k in dict:` 而非 sorted keys | AST 检测较难；先用 grep `for .* in .*\.scheduled_leaves\|for .* in .*\.per_letter_state` 标记潜在点，配合 code review |

**注**：D-7 列表是 forbidden patterns 的语义清单。ADR-0007 D-2 在本 ADR Accepted 后做微修订（添加 R-DET-001..004 lint 条目）。两份文档分工：本 ADR 声明 *什么* 被禁；ADR-0007 声明 *怎么* 检测。

### Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│                    Determinism Charter (ADR-0008)                   │
│                                                                     │
│  D-1 Input Forbidden ──┐                                            │
│  D-2 Tie-Break ────────┼──> Gameplay-State Write Path               │
│  D-3 Iteration Order ──┘         │                                  │
│                                  ▼                                  │
│  D-4 Frame Contract ──> ADR-0003 Listener Priority Bus              │
│                                  │                                  │
│  D-5 Residual Freeze ────┐       ▼                                  │
│                          ├──> ADR-0006 State Ownership (D-5)        │
│                          │   (write-deny + signal-freeze 互补)      │
│                          ▼                                          │
│  D-6 Replay Harness ──> ADR-0007 D-6 (engineering contract)         │
│  Semantic Layer            │                                        │
│  (fixture scope)           ▼                                        │
│                       SHA-256 H_1..H_5 must equal                   │
│                                                                     │
│  D-7 Forbidden List ──> ADR-0007 D-2 R-DET-* slots                  │
│                                                                     │
└─────────────────────────────────────────────────────────────────────┘
```

### Key Interfaces

无新增 public API。本 ADR 全部为约束 / 协议 / normative reference，不引入新 class / 新 signal / 新方法。实现层将在以下既有 API 上落地：

- DayManager.advance_day() / advance_phase() — D-5 内部 `_signal_emit_guard()`
- LetterDataSystem.serialize() / deserialize() — D-6 fixture 字段范围
- ResidentDataSystem.serialize() / deserialize() — D-6 fixture 字段范围
- SaveSystem._compute_canonical_form() — D-3 sorted keys + D-6 hash 输入

## Alternatives Considered

### Alternative 1: 单一 D-rule "全局 deterministic"，不细分子项

- **Description**: ADR 只声明 "gameplay-state 必须 deterministic，N=5 重放 hash 一致"，不展开 D-1 至 D-7 子项。
- **Pros**: ADR 短小（< 100 行）；不与 ADR-0003 / ADR-0006 / ADR-0007 内容重叠。
- **Cons**: 无法收口 TR-time-cal-010 partial（residual freeze 仍语义模糊）；无法为 D-2 tie-break 提供 canonical 实现锁；新系统作者无法判断"我这段代码是否符合 deterministic"——只能等 review 期反馈。
- **Rejection Reason**: 现状已经如此（4 GDD 各自声明 deterministic 但缺顶层 charter），此 alternative 等于不写 ADR。审查报告 v4 明确点名 TR-time-cal-010 / TR-resident-017 partial 需 charter 收口，单 D-rule 不达标。

### Alternative 2: 把 D-5 residual freeze 直接合并到 ADR-0006 D-5（修订既有 ADR）

- **Description**: 不写新 ADR，而是修订 ADR-0006 把 residual_write_deny 扩展为 "write-deny + signal-freeze 二合一"。Determinism 其余规则（D-1/D-2/D-3/D-6/D-7）走 control-manifest 而非 ADR。
- **Pros**: 减少 ADR 数量；ADR-0006 D-5 现有 carve-out 直接扩张更符合 "single source of truth"。
- **Cons**: 
  1. ADR-0006 已 Accepted，修订需走 supersede 流程（v4 明示 promote-only 不改内容）
  2. D-1/D-2/D-3/D-6/D-7 不属于 state-ownership 域，硬塞 ADR-0006 会让该 ADR scope 膨胀
  3. control-manifest 是规则操作清单，不是设计决策记录——D-2 tie-break 算法是设计决策，应进 ADR
- **Rejection Reason**: 违反 "ADR-Accepted-no-revise" 流程 + scope 不匹配。本 ADR 通过 normative reference 引用 ADR-0006 D-5 而非修订之，是干净分工。

### Alternative 3: 把 D-1 RNG 禁令做成 "RNG 必须经 SeededRNG 抽象层" 而非纯禁用

- **Description**: 不禁 RNG，而引入 `SeededRNG` 单例，强制 gameplay-state 路径只能用 `SeededRNG.next_*()`，seed 入档。
- **Pros**: 给未来 procedural 内容（如随机居民配偶、随机天气）留架构口子；Hades 等游戏走此路。
- **Cons**:
  1. 项目 Pillar "家会记住你替它记住的一切" + "温柔接住失败" 明确拒绝随机性——这不是技术选择，是设计选择
  2. 引入 SeededRNG 会增加 1 个 autoload 槽位（ADR-0002 已锁 5 槽满）+ seed 入档增加 schema 复杂度
  3. "为未来可能用到" 的预留违反 CLAUDE.md "Don't design for hypothetical future requirements"
- **Rejection Reason**: 设计哲学冲突 + 架构预算不允许 + YAGNI。当确实需要 procedural 内容时，再写 ADR-supersede 加抽象层。

## Consequences

### Positive

- **TR-time-cal-010 partial → covered**：D-5 显式锁 residual 信号 freeze，闭合长期 partial gap
- **TR-resident-profile-017 → covered**：D-2 提升 R3 字典序为 charter，加上 D-1/D-3/D-4 形成完整确定性 envelope
- **letter-data L3 / R3 复用**：现有实现已遵循 D-2，本 ADR 把"事实"提升为"契约"
- **N=5 重放回归测试**：D-6 fixture 范围明确后，可在 ADR-0007 D-6 工程契约上挂具体测试（estimate 5 fixture × 3 system × N=5 = 75 个 hash 比对，全部 sub-second）
- **新系统作者有据可循**：D-1 至 D-7 是 7 条可勾选的 checklist，code review 可基于此判断
- **Forbidden patterns 进入 lint 路径**：D-7 → ADR-0007 D-2 R-DET-* 微修订，4 个 grep 规则进 CI

### Negative

- **D-2 显式 String() 转换损失少量性能**：StringName 比较改 String 比较多 1 次 alloc；但仅在 sort_custom 路径触发，N=12 居民排序 = 12 次 alloc，可忽略
- **D-3 跨系统 sorted keys 多 1 次 sort 开销**：scheduled_leaves N≤12 / per_letter_state N≤80，sort O(N log N) ~ 几 μs，远低于 0.1 ms 帧预算
- **D-5 增加 DayManager 信号发射判断**：每个 emit_signal 调用前多 1 次 bool 检查，可忽略（< 100ns）
- **D-6 fixture 维护成本**：5 个 .tres fixture 需写 + 维护；任何 SaveData schema 变更需同步更新 fixture，增加 ADR-0004 alias migration 的耦合面

### Risks

- **R1 (HIGH)**: Godot 4.6 StringName 排序行为未在文档中明确为 lexicographic — D-2 强制 String() 转换是正确防御，但若某处忘加 String()，bug 隐蔽（StringName 内部 hash 顺序不等同 lex 顺序）
  - **Mitigation**: ADR-0007 D-2 注册 R-DET-002 lint：grep `\.id < \.id\|StringName.*<` 标记可疑点
- **R2 (MEDIUM)**: Godot 4.6 Dictionary 迭代顺序在跨编辑器 ↔ headless 边界（D-6 CI 跑 headless）的稳定性未在 release notes 明文保证 —— 行为契约文档化但跨平台测试覆盖未知
  - **Mitigation**: D-6 N=5 重放本身就是该契约的回归测试；首次实施时同时跑 editor + headless 各 5 次共 10 次，验证 cross-context 稳定
- **R3 (MEDIUM)**: `String.to_utf8_buffer()` 编码非 ASCII 字符（中文 letter id 如果存在）的字节序在 Godot 版本间未必稳定 — 影响 D-6 hash
  - **Mitigation**: 项目当前 letter id 全 ASCII snake_case；ADR-0007 R-LINT-EDITOR-001 已 lint id 字符集；若未来引入非 ASCII id 需重审本 ADR
- **R4 (MEDIUM)**: D-1 wall-clock 禁令存在双重记账风险——某些"本应只记 in_game_seconds"的字段（如 letter delivered_at_timestamp）可能在某次 refactor 中被错配为 wall-clock
  - **Mitigation**: D-7 forbidden_patterns + ADR-0007 R-DET-002 grep；letter-data §L3 § L385 已明示 "由 DayManager 在 letter_delivered 信号触发瞬间快照" 锁源
- **R5 (LOW)**: Headless CI 使用 dummy audio driver 时 `--headless --audio-driver=Dummy`，某些 Godot 内部子系统初始化顺序与编辑器不同 — 可能间接影响 Dictionary 内部 bucket 分配
  - **Mitigation**: D-6 N=5 跑同一 runner 二进制；CI 首次配置时验证编辑器 hash 与 headless hash 一致
- **R6 (LOW)**: D-3 跨系统 fan-out vs 单系统迭代的边界判断主观 — code review 可能误判
  - **Mitigation**: 决策启发式："这个 dict 的 iteration 结果会进入另一个系统的 state 写入路径吗？是 → 跨系统 fan-out → sorted；否 → 单系统 → 直接迭代"
- **R7 (LOW)**: D-5 residual freeze 的"signal-freeze"层在 dev build 调试期可能让开发者困惑（"为什么时间不动了"）
  - **Mitigation**: DayManager._signal_emit_guard() 在 dev build 加 push_warning("[determinism] signal frozen by residual carve-out")；release build 静默
- **R8 (LOW)**: D-7 forbidden_patterns 未在本 ADR Accepted 时立即落地（依赖 ADR-0007 D-2 后续微修订）—— 存在窗口期 charter 已 Accepted 但 lint 未注册
  - **Mitigation**: 本 ADR Accepted 后 24h 内提交 ADR-0007 D-2 微修订（ADR-0007 已 Accepted 故走 in-place edit + traceability-index 注解，不走 supersede）

## GDD Requirements Addressed

| GDD System | Requirement | How This ADR Addresses It |
|------------|-------------|--------------------------|
| design/gdd/letter-data-system.md | L3 三键仲裁 emotional weather override (§L383-396) "neg_lex 字典序" + AC § Determinism N=10 重放一致 | D-2 提升 lex_asc 为 project-wide canonical 规则；D-6 fixture 含 per_letter_state sorted by id；letter-data L3 现有实现 = 本 charter 的 reference impl |
| design/gdd/letter-data-system.md | L1 / L2 求值依赖 in_game_seconds，禁用 wall-clock | D-1 显式禁 wall-clock；D-4 normative reference 帧序确保 day_tick 序列 |
| design/gdd/resident-profile.md | R1-R4 公式 deterministic（§R3 字典序仲裁 §L379-395） | D-2 提升 R3 为 canonical；D-3 锁 scheduled_leaves 跨系统 fan-out 必须 sort；D-6 fixture 含 residents + scheduled_leaves sorted |
| design/gdd/time-calendar.md | TR-time-cal-010 Season.residual 子态完全冻结：hour_tick / phase_changed / day_started / day_ended 全部不发射 | D-5 显式锁信号发射层 freeze 语义，与 ADR-0006 D-5 residual_write_deny 形成 defense-in-depth；TR-time-cal-010 partial → covered |
| design/gdd/save-load.md | V-2 N=5 SHA-256 重放回归测试规约 + Rule 7 serialize 性能预算 | D-6 锁 fixture 字段范围 + canonical_form 转换；ADR-0007 D-6 提供 runner 工程契约 |

## Performance Implications

- **CPU**:
  - D-2 String() 转换：N×alloc(String)，N≤12（resident）/ N≤80（letter），μs 级
  - D-3 sorted keys：O(N log N) sort，N=12 → ~12 * 4 = 48 比较，~5μs；N=80 → ~80 * 7 = 560 比较，~50μs
  - D-5 emit guard：每 emit 多 1 次 bool 检查，~50ns，可忽略
  - D-6 hash 计算：仅在 N=5 replay 测试或 dev save-game-state-snapshot 时调用；release 不跑
  - **总体**: < 0.1 ms/frame 增量，远低于 16.6 ms 帧预算
- **Memory**: D-2/D-3 的 String() 转换 alloc 在 sort 后释放；总驻留 +0
- **Load Time**: 不影响（D-6 hash 只在测试 / dev tool 路径触发）
- **Network**: N/A（项目无网络）

## Migration Plan

无现存代码需迁移：
- letter-data L3 三键仲裁：现实现已用 String() 比较（letter-data §L386 已声明 neg_lex）→ 本 ADR 是事实成文化
- resident-profile R3 字典序排序：现实现已用 sort_custom + r.id 比较 → 同上
- DayManager residual freeze：尚未实现（ADR-0006 D-5 仅锁 mutator）→ 本 ADR Accepted 后实现 D-5 _signal_emit_guard()，预计 1 story 完成
- D-6 SHA-256 harness：ADR-0007 D-6 工程契约已锁定 runner 入口；本 ADR Accepted 后写 fixture（5 个 .tres）+ canonical_form 转换函数，预计 2-3 story 完成

## Validation Criteria

本 ADR 决策正确的判定标准：

1. **D-1 输入禁令有效**：CI grep 检测无任何 src/gameplay/**.gd 文件触发 R-DET-001..003 lint
2. **D-2 tie-break 一致**：letter-data L3 + resident-profile R3 现有单元测试改用 D-2 canonical 实现后通过率不变（应 100%）
3. **D-3 跨系统 fan-out**：手工 review 1 处典型 fan-out（如 SaveSystem._compute_canonical_form 输出顺序）确认用 sorted keys
4. **D-5 residual freeze**：DayManager 在 is_residual=true 时连续 process(60s) 后无 hour_tick / phase_changed / day_started / day_ended 信号触发
5. **D-6 N=5 重放**：5 个 fixture × 5 次重放 = 25 次 hash 全部一致；任何 1 次不一致 → 本 ADR 失败
6. **D-7 forbidden patterns**：ADR-0007 D-2 微修订完成后 R-DET-001..004 全部 lint 通过

## Related Decisions

- ADR-0001 Save-Load End-to-End Performance Budget（serialize 0.7 ms 上限影响 D-6 hash 时机）
- ADR-0003 Priority Listener Bus Pattern（D-4 normative reference）
- ADR-0004 Save Schema Charter — Typed Resource Root + Dual-Anchor Version + 5-Step Alias（D-6 hash 输入字段顺序由 STATIC_SLOTS 决定）
- ADR-0006 State Ownership Charter — Single Writer + Read-Only Public API + Residual Write-Deny（D-5 与之互补）
- ADR-0007 Editor Validation / CI Lint（D-6 工程契约 + D-7 lint 注册路径）
- design/gdd/letter-data-system.md §L3 三键仲裁
- design/gdd/resident-profile.md §R3 字典序排序
- design/gdd/time-calendar.md §residual 冻结
- design/gdd/save-load.md §V-2 N 次重放规约

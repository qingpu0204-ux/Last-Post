# ADR-0002: Autoload Load Order Charter — Pinned List + DayManager-First + project.godot CI Lint

## Status
Accepted (2026-05-17, promoted from Proposed — v4 architecture review；前置 ADR-0003 Accepted 已就绪；0 cross-ADR 冲突 / 0 engine 问题 / 0 GDD revision flags) — **Amended 2026-05-18**: 新增 InputAbstraction Node autoload at index = 5（GameFlow 顺移至 index = 6），autoload 总数由 6 → 7。修订源：ADR-0013 D-1 specialist fix（InputAbstraction 必须为 Node autoload，extends Node + _input() 虚方法机制要求场景树成员）。同步更新 D-1 表 / D-2 偏序 / D-3 时序 / D-5 CI lint REQUIRED_AUTOLOADS / Architecture Diagram / Key Interfaces / Migration / Related Decisions。

## Date
2026-05-17 (amended 2026-05-18)

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Core / Scripting (Autoload + project.godot 配置 + 启动期初始化) |
| **Knowledge Risk** | MEDIUM（autoload 机制 4.0+ 全程稳定；4.5 引入 ProjectSettings 边界变化但不影响 [autoload] section 解析顺序契约；godot-gdscript-specialist 验证为最终凭据） |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`, `current-best-practices.md`（Autoload + Singleton 节）, `breaking-changes.md`（无 Autoload 域影响本决策的破坏性变更）, `deprecated-apis.md`（无相关弃用） |
| **Post-Cutoff APIs Used** | None — 仅依赖 `Engine.has_singleton()` / `Engine.get_singleton_list()` / `ProjectSettings.get_setting("autoload/<name>")`，全部为 4.0+ 全程稳定 API |
| **Verification Required** | (1) BLOCKING `tests/unit/setup/test_autoload_order.gd` —— 启动期断言 7 项硬契约：① autoload 列表恰为 {DayManager, SceneManager, LetterDataSystem, ResidentProfile, SaveSystem, InputAbstraction, GameFlow} ② DayManager index = 0 ③ SaveSystem 必须晚于 DayManager / SceneManager / LetterDataSystem / ResidentProfile ④ GameFlow 必须最后（index = 6）⑤ InputAbstraction 必须早于 GameFlow（index = 5）⑥ 不允许出现非列表 autoload ⑦ project.godot [autoload] section 严格 7 行；(2) BLOCKING `tests/unit/setup/test_autoload_ready_order.gd` —— 7 个 autoload 的 _ready() 调用顺序与 project.godot index 一致（用 timestamp 记录 + 排序断言）；(3) BLOCKING `tests/unit/setup/test_hot_reload_unregister_then_register.gd` —— hot reload 单 autoload 时必须先 unregister_priority_listener 再 register；(4) ADVISORY dev build assert：项目启动期 SaveSystem._ready() 进入时 DayManager / SceneManager / LetterDataSystem / ResidentProfile 全部就位；GameFlow._ready() 进入时 InputAbstraction != null |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0003 Proposed/Accepted（priority listener bus host 拓扑 = DayManager + SceneManager 各持 bus instance 是本 ADR autoload 列表的前置；ADR-0003 已显式列本 ADR 为 enables） |
| **Enables** | 5 个 APPROVED GDD epic 中所有「_ready() 注册 priority listener」类 stories；ADR-0006 State Ownership Charter（state 写权限模型依赖 autoload 已就位）；未来 ADR-0007 Game Flow Boot Sequence（boot sequence 依赖本 ADR 固化的 autoload 拓扑）|
| **Blocks** | save-load epic 中 SaveSystem._ready() 启动期 4 步自检（ADR-0005 D-7）相关 stories（D-7 Step 4 has_valid_save() 探测依赖 DayManager.is_residual 读取，要求 DayManager 已 ready） |
| **Ordering Note** | 本 ADR 必须早于 ADR-0006 State Ownership Charter 进入 Accepted；本 ADR 不依赖 ADR-0001 / ADR-0004 / ADR-0005 — 它们是「autoload 已就位之后」的契约，本 ADR 是它们的工程基底 |

## Context

### Problem Statement

5 份 APPROVED GDD 各自镜像了**autoload 加载顺序的隐式合同**：

| GDD | 镜像位置 | 镜像内容 |
|---|---|---|
| time-calendar.md | Rule 8 D5 锁 | DayManager 必须**第 1 个 autoload**（index = 0）；其余 autoload 之间顺序由 priority listener API 控制（不再由 autoload 顺序决定） |
| scene-management.md | Rule 4 锁 | DayManager 必须早于 SceneManager；SceneManager 必须早于 Trigger / Letter Delivery / Path Events |
| save-load.md | Rule 1 锁 | SaveSystem 在 DayManager + 三上游（letter-data / time-calendar / scene-management）之后、game-flow 之前 |
| letter-data-system.md | Rule 8 corner case | 所有调用 `register_priority_listener()` 的 autoload 必须在 DayManager `_ready()` 完成后才注册 |
| resident-profile.md | Section A | ResidentProfile 是 NORMAL=100 listener，要求 day_started / day_ended / season_ended 全部走 DayManager priority bus |

**漂移风险**：5 处镜像 + ADR-0003 已 Proposed 显式将本 ADR 列为 enables，但**本 ADR 本身从无 ADR 固化**。任何 PR 调整 `project.godot [autoload]` section 顺序都会**静默破坏 5 GDD 合同**，并触发以下连锁问题：

- DayManager 不在第 1 位 → 其它 autoload _ready() 拿到 null DayManager → register_priority_listener 报错（save-load Edge G.3 已记录但仅 try-guard fallback，不解决根因）
- SceneManager 在 DayManager 之前 → SceneManager._ready() 订阅 walk_home_started 信号失败（scene-management Rule 4 锁的根本要求）
- SaveSystem 早于上游 stateful → SaveSystem._ready() 启动期 4 步自检（ADR-0005 D-7 Step 4）尝试 deserialize SaveData 时上游 sub-Resource class 未注册 → 类型解析失败
- GameFlow 早于 SaveSystem → GameFlow `_ready()` 调 `SaveSystem.has_valid_save()` 拿到错误 false → 主菜单 [继续] 按钮不亮 → 玩家**看到他们的存档"消失了"**（Pillar 1 + Pillar 5 双重违反）

**架构 review 定位**（`docs/architecture/architecture-review-2026-05-17-v2.md` 第 75 行）：本 ADR 是 Wave 1 第 3 项；ADR-0003 已显式 depends-on，无本 ADR 则 ADR-0003 epic stories 无法落地。

### Constraints

- **不可放宽的硬契约**（已锁，不可破）：
  - time-calendar D5：DayManager **必须** project.godot autoload index = 0（其余 autoload 间顺序由 priority listener API 控制）
  - scene-management Rule 4：DayManager 早于 SceneManager（隐含于上一条）
  - save-load Rule 1：SaveSystem 必须晚于 DayManager / LetterDataSystem / SceneManager / ResidentProfile
  - save-load Rule 1：SaveSystem 必须早于 GameFlow（GameFlow 调 has_valid_save / load_latest）
  - ADR-0003 双 host 拓扑：bus instance 嵌于 DayManager 与 SceneManager 各自 autoload 内（不引入第 3 个 PriorityListenerBus autoload，ADR-0003 Alternative 2 已 reject）
  - ADR-0005 D-7 启动 4 步自检 ≤ 100 ms autoload `_ready()` 不计入帧预算但要求 ≤ 100 ms 防主菜单延迟
- **Engine 限制**：
  - Godot 4.6 autoload 顺序由 `project.godot` 文件中 `[autoload]` section 的**条目出现顺序**决定，**不**由 alphabetical sort 决定（specialist 已确认 4.0+ 全程稳定行为）
  - autoload 是 SceneTree root 下的 Node 子节点，`_ready()` 顺序与 `[autoload]` section 顺序一致
  - autoload 之间不允许循环依赖（Godot 启动期解析）
- **Pillar 约束**：autoload 列表是玩家心智模型的"游戏的骨架" — 任何"骨架顺序错"都会让 Pillar 1（温柔接住失败）/ Pillar 5（家会记住）出**冷退**风险（玩家看到"我的存档没了"）

### Requirements

- 必须把 5 处 GDD 镜像 + ADR-0003 隐式依赖升级为**唯一 source of truth**：未来任何 autoload 列表 / 顺序修订必须先改本 ADR
- 必须明文锁定 7 项 autoload 的**全顺序约束**（不仅 DayManager 第一；2026-05-18 amendment 新增 InputAbstraction）
- 必须给 hot reload / test harness 注入场景一条**unregister-then-register** 顺序（ADR-0003 dangling listener 自愈是兜底，本 ADR 是预防）
- 必须可通过 CI 测试机械化校验（GUT unit test 启动期断言）
- 必须明文写 D5 转向：autoload 顺序与 priority listener API 各管什么 —— 防止未来 designer 误以为"autoload 顺序决定回调顺序"

## Decision

锁定 **6 大 charter 锚点**作为 project-wide 工程合同：

### D-1: Autoload 列表（pinned 7 项 + 唯一性硬契约）

**charter 锁**（首次明文化，5 GDD 各自的 autoload 引用合并到此处；2026-05-18 amendment 新增 index 5 InputAbstraction，触发 ADR-0013 D-1 specialist fix）：

| Index | Autoload Name | Script Path | 角色 | tier |
|---|---|---|---|---|
| 0 | `DayManager` | `src/core/day_manager.gd` | 时间源 + day/season 状态 + DayManager priority listener bus host | Foundation (ADR-0001) |
| 1 | `SceneManager` | `src/core/scene_manager.gd` | 场景切换 + walking-scene snapshot + SceneManager priority listener bus host + fade/ESC/loading CanvasLayer 子节点 | Foundation (ADR-0001) |
| 2 | `LetterDataSystem` | `src/gameplay/letter_data_system.gd` | letter 资源管理 + L1/L2/L3 仲裁 + 5 步 alias 解析 (ADR-0004 D-3) | Foundation (ADR-0001) |
| 3 | `ResidentProfile` | `src/gameplay/resident_profile.gd` | 居民信息 + 5 步 alias 解析（与 letter-data 同形, ADR-0004 D-3） | Feature (ADR-0001) |
| 4 | `SaveSystem` | `src/core/save_system.gd` | 存档协调 + atomic write + backup + recovery + quarantine (ADR-0005) | （工程层，不属于 tier 分级） |
| 5 | `InputAbstraction` | `src/core/input_abstraction.gd` | Dual-focus 输入抽象（FocusMode enum + focus_mode_changed signal）+ pointer/keyboard-gamepad 动态切换（ADR-0013 D-1）。**Node autoload**（extends Node — 引擎只对场景树 Node 成员调用 `_input()` 虚方法；不可 extends Object + static func） | （工程层，UI 前置） |
| 6 | `GameFlow` | `src/core/game_flow.gd` | 主菜单流程 + boot sequence + new game / continue / ending 路由 | （工程层） |

**唯一性硬契约**：`project.godot [autoload]` section 的 entry 数 **恰为 7**，不允许出现 7 项之外的 autoload。任何新增需走新 ADR：

- 新加 stateful 系统（weather / inner-monologue / journal-book / keepsake）必须在 ResidentProfile 与 SaveSystem 之间插入（index = 4，SaveSystem / InputAbstraction / GameFlow index 后移）— **必须更新本 ADR**
- 新加非 stateful 工程层（如未来 audio-bus / localization）必须在 SaveSystem 与 GameFlow 之间插入（与 InputAbstraction 同段，按依赖关系排序）— **必须更新本 ADR**
- 第三方 plugin / addon 引入的 autoload 必须独立 ADR 评估（不允许 PR 静默引入）
- CanvasLayer 类节点（`_fade_layer` / `_esc_menu` / `_loading_indicator`）**不**作为独立 autoload —— 它们是 SceneManager 的子节点（scene-management Rule 7 锁），在 SceneManager `_ready()` 内 add_child

**为什么不引入 PriorityListenerBus 独立 autoload**：ADR-0003 Alternative 2 已 reject —— 双 host 拓扑（DayManager + SceneManager 各嵌一个 bus）让 emit 路径不跨 autoload 边界，省一次 GDScript 函数调用 + Dictionary lookup（day_ended 整帧 8.3 ms P99 紧张）。

### D-2: 顺序硬契约（DayManager-First + 4 偏序 + GameFlow-Last）

**charter 锁**（首次明文化为强约束矩阵；time-calendar D5 仅锁 DayManager 第一，其余偏序在 5 GDD 中各自隐式）：

```text
project.godot [autoload] section 顺序约束（必须全满足，CI lint 卡）：

(1) DayManager 必须 index = 0
    时间源 + DayManager priority listener bus host 必须早于任何调用方
    → time-calendar Rule 8 D5 锁

(2) SceneManager 必须 index ∈ {1, 2, 3, 4}（在 DayManager 之后、SaveSystem 之前）
    SceneManager priority listener bus host 必须早于 Trigger / PathEvents 等业务订阅方
    → scene-management Rule 4 锁；本 ADR D-1 列表中 index = 1（与 stateful 系统并列在 SaveSystem 之前）

(3) LetterDataSystem / ResidentProfile 必须先于 SaveSystem
    SaveSystem._ready() 启动期 4 步自检调 deserialize 需 sub-Resource class 已注册
    → save-load Rule 1 锁；本 ADR D-1 列表中 index = 2 / 3

(4) SaveSystem 必须晚于 4 个 stateful（DayManager / SceneManager / LetterDataSystem / ResidentProfile）
    save-load Rule 1 + ADR-0005 D-7 锁；本 ADR D-1 列表中 index = 4

(5) InputAbstraction 必须 index = 5（在 SaveSystem 之后、GameFlow 之前；2026-05-18 amendment）
    GameFlow._ready() 显示主菜单时立即依赖 InputAbstraction.current_focus_mode() 决定 FocusRouter 初态
    → ADR-0013 D-1 锁；InputAbstraction 与 stateful set 解耦（不进 SaveData，无序列化依赖），故置于 SaveSystem 之后

(6) GameFlow 必须 index = 6（最后；2026-05-18 amendment 由 5 → 6）
    GameFlow._ready() 调 SaveSystem.has_valid_save() 决定主菜单 [继续] 按钮亮灭
    GameFlow._ready() 同时订阅 InputAbstraction.focus_mode_changed（ADR-0013 D-1 集成点）
    → save-load Rule 1 隐式（"game-flow 之前"）；本 ADR 升级为显式 last 硬契约

完整顺序：[DayManager, SceneManager, LetterDataSystem, ResidentProfile, SaveSystem, InputAbstraction, GameFlow]
```

**D5 转向澄清**（time-calendar D5 已锁，本 ADR 重申 + 升级为 charter）：

| 决定 | 由谁控制 | 实现机制 |
|---|---|---|
| **autoload 加载顺序** | 本 ADR D-1 + D-2（project.godot [autoload] section） | Godot 引擎启动期按 entry 顺序实例化 |
| **同帧 priority listener 触发顺序** | ADR-0003 priority listener API（HIGHEST=0 / NORMAL=100 / LOWEST=999） | DayManager + SceneManager 内嵌 bus 的 priority sort |
| **plain Godot signal `.connect()` 触发顺序** | 注册顺序（不可控） | Godot 引擎默认行为；本项目 forbidden_patterns 已禁用 plain `.connect()` 在 priority 化 signal 上 |

**关键反直觉**：autoload **顺序决定 _ready() 调用顺序**，但**不决定 priority listener 触发顺序**。两件事正交。如果未来某 designer 想改回调顺序，应改 priority value（ADR-0003），**不**应改 autoload 顺序。

### D-3: 启动期 _ready() 链路时序（≤ 100 ms 总预算）

**charter 锁**（save-load Rule 1 启动 4 步自检 + ADR-0005 D-7 已写，本 ADR 锁全链路时序）：

```text
Godot 启动 → SceneTree 初始化 → autoload 顺序 _ready()：

[T+0ms]   DayManager._ready()
            - 初始化 in_game_seconds = 0 / current_day = 1 / current_season = AUTUMN
            - 实例化 priority_bus dict
            - SceneTree 入树
          [DayManager 就位] ≤ 5 ms

[T+5ms]   SceneManager._ready()
            - 初始化 priority_bus dict（Bus instance #2）
            - 实例化 _fade_layer / _esc_menu / _loading_indicator CanvasLayer 子节点
            - register_priority_listener("day_ended", ...) → DayManager bus（HIGHEST=0 给 between_days fade）
          [SceneManager 就位] ≤ 10 ms

[T+15ms]  LetterDataSystem._ready()
            - 加载所有 letter .tres 资源（≤ 25 letters）
            - 实例化 5 步 alias map (ADR-0004 D-3)
            - register_priority_listener("day_started", HIGHEST=0)
            - register_priority_listener("day_ended", HIGHEST=0)
          [LetterDataSystem 就位] ≤ 30 ms

[T+45ms]  ResidentProfile._ready()
            - 加载所有 resident .tres 资源（≤ 12 residents）
            - 实例化 5 步 alias map
            - register_priority_listener("day_started", NORMAL=100)
            - register_priority_listener("day_ended", NORMAL=100)
          [ResidentProfile 就位] ≤ 60 ms

[T+60ms]  SaveSystem._ready()
            - ADR-0005 D-7 启动 4 步自检（≤ 50 ms）
              ① 目录就位 → ② 扫 .tmp 残留 → ③ 扫超额 backup → ④ has_valid_save() 探测
            - register_priority_listener("day_ended", LOWEST=999) → DayManager bus
          [SaveSystem 就位] ≤ 110 ms

[T+110ms] InputAbstraction._ready()  ← 2026-05-18 amendment
            - 实例化 FocusMode enum 当前态（启动默认 = POINTER；首个 _input event 切换）
            - 连接 Input.joy_connection_changed → _on_joy_connection_changed（gamepad 即插即用）
            - 不调 register_priority_listener（非 DayManager/SceneManager 订阅方；自身用 plain Godot signal `focus_mode_changed`）
          [InputAbstraction 就位] ≤ 115 ms

[T+115ms] GameFlow._ready()
            - 读 SaveSystem.has_valid_save() 同步缓存结果
            - 连接 InputAbstraction.focus_mode_changed 给主菜单 FocusRouter（ADR-0013 D-1）
            - 决定主菜单初始路由（new game / continue / ending）
            - 显示主菜单
          [GameFlow 就位] ≤ 125 ms

总预算 ≤ 200 ms（玩家从 launcher 点击到主菜单显示）
```

**时序硬契约**：
- 任意 `_ready()` 内调 `register_priority_listener()` 必须在 DayManager / SceneManager 已 ready 之后（D-1 顺序保证）
- 任意 `_ready()` 内**禁止**调 await（autoload 链路不能 yield，否则后续 autoload `_ready()` 不阻塞等待 → 真就位时序与 [autoload] section 顺序脱钩）
- SaveSystem._ready() 启动 4 步自检 ≤ 50 ms（ADR-0005 D-7）；如超出 dev build 黄 toast「启动期自检超出预算」
- InputAbstraction._ready() ≤ 5 ms（无重资源加载；纯 enum + signal 拓扑）
- 总链路 ≤ 125 ms（main menu 显示前），玩家 launcher 点击到主菜单 ≤ 200 ms（含 splash + 1 frame render）

### D-4: Hot Reload / Test Harness Unregister-Then-Register（dev-only 协议）

**charter 锁**（首次明文化）：

dev build 中 hot reload（reload .gd / autoload 重启）或 test harness 注入会触发某个 autoload 重新 `_ready()`。如果该 autoload 在重启前已 register_priority_listener，重启后**直接 register** 会留下 dangling listener（旧 Callable 指向已释放对象）。ADR-0003 已锁 `Callable.is_valid()` 自愈兜底（dangling listener 在下次 emit 时被自动清除），但**预防优于自愈**。

**dev build 协议**（release build 不存在 hot reload，本协议仅 dev-only）：

```gdscript
# 任意 autoload _ready() 中注册前必须先反注册
func _ready() -> void:
    # Hot reload 路径：先反注册（idempotent，第一次启动时 unregister 是 no-op）
    if DayManager.has_method("unregister_priority_listener"):
        DayManager.unregister_priority_listener("day_started", _on_day_started)
        DayManager.unregister_priority_listener("day_ended", _on_day_ended)

    # 再注册（lookup 与 register 走标准路径）
    DayManager.register_priority_listener("day_started", _on_day_started, ListenerPriority.HIGHEST)
    DayManager.register_priority_listener("day_ended", _on_day_ended, ListenerPriority.HIGHEST)
```

**why 协议非自愈**：
- ADR-0003 自愈是 emit 路径成本（每次 emit 检查 is_valid + 清理）；register 路径预防是注册期成本（一次性）
- dev hot reload 频率 = 每次代码改动；自愈靠 emit 触发，长 idle 时间内 dangling listener 持续占内存（虽然只是一份 Callable，约 16 bytes）
- test harness 重复注入相同 autoload 5 次，自愈路径要 5 次 emit 才清完；预防路径每次 register 前清，无累积

**release build 行为**：autoload 不重启 → unregister_priority_listener 第一次调用是 no-op → 后续 register 与平常一致；本协议**不**引入 release 性能损失。

**测试要求**：tests/unit/setup/test_hot_reload_unregister_then_register.gd —— 模拟 hot reload 单 autoload，断言 register 之前 unregister 被调用一次（用 spy）。

### D-5: Project.godot CI Lint Protocol

**charter 锁**（首次明文化为可机械化校验）：

`tests/unit/setup/test_autoload_order.gd` GUT test 必须在 CI 启动期跑，验证以下 7 项硬契约（其中 1-6 来自 D-1 + D-2，7 来自 D-3；2026-05-18 amendment 新增 InputAbstraction 偏序断言）：

```gdscript
extends GutTest

const REQUIRED_AUTOLOADS: Array[String] = [
    "DayManager", "SceneManager", "LetterDataSystem",
    "ResidentProfile", "SaveSystem", "InputAbstraction", "GameFlow"
]

func test_autoload_list_exact():
    var actual: Array[String] = []
    for setting_name in ProjectSettings.get_property_list():
        var name: String = setting_name.name
        if name.begins_with("autoload/"):
            var stripped := name.substr(9)
            # 防御性：排除 `autoload/<name>.persistent` 等关联子键（specialist 验证建议）
            if "/" in stripped or "." in stripped:
                continue
            actual.append(stripped)
    assert_eq(actual, REQUIRED_AUTOLOADS,
        "autoload 列表必须严格 = %s（顺序敏感）" % REQUIRED_AUTOLOADS)

func test_day_manager_index_zero():
    var first := REQUIRED_AUTOLOADS[0]
    assert_eq(first, "DayManager",
        "DayManager 必须 index = 0（time-calendar D5 + ADR-0002 D-2 锁）")

func test_save_system_after_stateful():
    var save_idx := REQUIRED_AUTOLOADS.find("SaveSystem")
    for stateful in ["DayManager", "SceneManager", "LetterDataSystem", "ResidentProfile"]:
        assert_lt(REQUIRED_AUTOLOADS.find(stateful), save_idx,
            "%s 必须早于 SaveSystem（save-load Rule 1 + ADR-0005 D-7）" % stateful)

func test_input_abstraction_before_game_flow():
    var input_idx := REQUIRED_AUTOLOADS.find("InputAbstraction")
    var flow_idx := REQUIRED_AUTOLOADS.find("GameFlow")
    assert_lt(input_idx, flow_idx,
        "InputAbstraction 必须早于 GameFlow（ADR-0013 D-1：GameFlow._ready() 订阅 focus_mode_changed）")
    assert_eq(input_idx, 5,
        "InputAbstraction 必须 index = 5（ADR-0002 D-2 锁；2026-05-18 amendment）")

func test_game_flow_last():
    assert_eq(REQUIRED_AUTOLOADS[-1], "GameFlow",
        "GameFlow 必须 index = 6（save-load Rule 1 + ADR-0002 D-2）")

func test_no_extra_autoload():
    # 同 test_autoload_list_exact 但消息更明确
    var actual_count := REQUIRED_AUTOLOADS.size()
    assert_eq(actual_count, 7,
        "autoload 数量必须 = 7；新增需走新 ADR（ADR-0002 D-1 唯一性）")

func test_ready_order_matches_autoload_order():
    # 见 D-3：7 个 autoload 在 _ready() 内写 timestamp，按 index 升序应严格单调
    var timestamps: Array[int] = [
        DayManager._ready_timestamp,
        SceneManager._ready_timestamp,
        LetterDataSystem._ready_timestamp,
        ResidentProfile._ready_timestamp,
        SaveSystem._ready_timestamp,
        InputAbstraction._ready_timestamp,
        GameFlow._ready_timestamp
    ]
    for i in range(1, timestamps.size()):
        assert_lt(timestamps[i-1], timestamps[i],
            "autoload _ready() 顺序必须与 [autoload] section 顺序一致")
```

**lint 触发**：CI 每个 PR 跑；本机 dev 不强制（dev 改 project.godot 时偶尔会 lint fail，PR 前修复即可）。

**dev build assert**（advisory，非 BLOCKING）：SaveSystem._ready() 进入时 assert(DayManager != null and SceneManager != null and LetterDataSystem != null and ResidentProfile != null)；GameFlow._ready() 进入时 assert(SaveSystem != null and InputAbstraction != null)，违例 dev 红 toast；release 假设 lint 已通过。

### D-6: 新 Autoload 接入流程（与 ADR-0004 D-6 接入门槛对齐）

**charter 锁**（首次明文化）：

未来新 autoload（如 weather / inner-monologue / journal-book / keepsake）接入流程：

| # | 项 | 验证方式 | 阻塞级别 |
|---|---|---|---|
| 1 | 系统 GDD 已 APPROVED | `/design-review` PASS | BLOCKING |
| 2 | （若 stateful）满足 ADR-0004 D-6 全部 10 项接入门槛（typed sub-Resource + 双锚 version + 5 步 alias if 有 id 字段 + tier 申报） | 各项 grep 匹配 / unit test pass | BLOCKING |
| 3 | 新 ADR 显式扩展 ADR-0002 D-1 表（推 ADR-0002 supersede 路径或新 ADR 引用本 ADR D-1） | ADR review | BLOCKING |
| 4 | project.godot `[autoload]` section 在正确位置插入（stateful 在 SaveSystem 之前；非 stateful 工具类需新 ADR 评估位置） | D-5 lint 通过 | BLOCKING |
| 5 | tests/unit/setup/test_autoload_order.gd `REQUIRED_AUTOLOADS` 数组同步追加 | grep 匹配 | BLOCKING |
| 6 | tests/unit/setup/test_autoload_ready_order.gd timestamps 数组同步追加 | grep 匹配 | BLOCKING |
| 7 | 新 autoload `_ready()` 实现 D-4 unregister-then-register 协议（如使用 priority listener） | code review checklist | BLOCKING |

**未通过此清单的 autoload 不允许进入 project.godot**——godot-specialist code review 阶段卡死。

### Architecture Diagram

```text
project.godot [autoload] section（顺序敏感，CI lint 卡 D-5）：

  index 0: DayManager           ← time-calendar D5 锁；priority bus host #1
              │
              ├─ priority_bus("day_started") for HIGHEST/NORMAL/LOWEST listeners
              ├─ priority_bus("day_ended")   for HIGHEST/NORMAL/LOWEST listeners
              ├─ priority_bus("season_started") / season_ended
              └─ in_game_seconds + current_day + current_season state
  index 1: SceneManager         ← scene-management Rule 4 锁；priority bus host #2
              │
              ├─ priority_bus("location_loaded") / scene_changed / transition_*
              ├─ priority_bus("walk_home_started") / walk_home_completed
              ├─ priority_bus("dialogue_entered") / dialogue_exited / residual_state_entered
              ├─ _fade_layer (CanvasLayer, layer=100)         ← 子节点
              ├─ _esc_menu (CanvasLayer, layer=200)           ← 子节点
              └─ _loading_indicator (CanvasLayer, layer=150)  ← 子节点
  index 2: LetterDataSystem     ← letter-data Rule 8 + ADR-0004 D-3 5 步 alias
              │
              └─ register HIGHEST=0 on DayManager.day_started / day_ended
  index 3: ResidentProfile      ← resident-profile Rule 8 + ADR-0004 D-3 5 步 alias
              │
              └─ register NORMAL=100 on DayManager.day_started / day_ended / season_ended
  index 4: SaveSystem           ← save-load Rule 1 + ADR-0005 D-7 启动 4 步自检
              │
              ├─ register LOWEST=999 on DayManager.day_ended
              └─ has_valid_save() / save_now() / load_latest() / quarantine_current_save()
  index 5: InputAbstraction     ← ADR-0013 D-1 锁；Node autoload (extends Node, _input() 虚方法)
              │
              ├─ FocusMode enum {POINTER, KEYBOARD_GAMEPAD}
              ├─ focus_mode_changed signal（plain Godot signal — 非 priority bus）
              └─ _input(event) 监听 pointer / key / joypad 切换 FocusMode
  index 6: GameFlow             ← save-load Rule 1 隐式 last + ADR-0002 D-2 显式锁
              │
              ├─ read SaveSystem.has_valid_save() 决定主菜单 [继续] 亮灭
              ├─ connect InputAbstraction.focus_mode_changed → 主菜单 FocusRouter (ADR-0013 D-1)
              └─ new_game / continue / ending 路由

CI Lint (D-5 GUT test_autoload_order.gd)：
  ✓ REQUIRED_AUTOLOADS == [DayManager, SceneManager, LetterDataSystem, ResidentProfile, SaveSystem, InputAbstraction, GameFlow]
  ✓ DayManager.index == 0
  ✓ all stateful.index < SaveSystem.index
  ✓ InputAbstraction.index == 5 (< GameFlow.index)
  ✓ GameFlow.index == 6
  ✓ autoload 数量 == 7
  ✓ _ready() timestamps 单调升序

D5 转向（time-calendar D5 + ADR-0002 D-2）：
  autoload 顺序     →  控制 _ready() 调用顺序（本 ADR）
  priority listener →  控制 emit 时回调顺序（ADR-0003）
  plain .connect()  →  forbidden on priority signals（registry forbidden_patterns 锁）
```

### Key Interfaces

```gdscript
# 1. project.godot [autoload] section（D-1 + D-2；2026-05-18 amendment 7 项）
# autoload entries — section 内顺序决定 _ready() 调用顺序
[autoload]
DayManager="*res://src/core/day_manager.gd"
SceneManager="*res://src/core/scene_manager.gd"
LetterDataSystem="*res://src/gameplay/letter_data_system.gd"
ResidentProfile="*res://src/gameplay/resident_profile.gd"
SaveSystem="*res://src/core/save_system.gd"
InputAbstraction="*res://src/core/input_abstraction.gd"
GameFlow="*res://src/core/game_flow.gd"

# 2. 每个 autoload 必须公开 _ready_timestamp（D-3 + D-5 timestamps 测试）
class_name DayManager
extends Node

var _ready_timestamp: int = 0  # μs since engine start

func _ready() -> void:
    _ready_timestamp = Time.get_ticks_usec()
    # ... 初始化 priority_bus + state ...

# 3. unregister-then-register dev hot reload 协议（D-4）
class_name LetterDataSystem
extends Node

func _ready() -> void:
    # D-4 协议：先反注册（idempotent）再注册
    DayManager.unregister_priority_listener("day_started", _on_day_started)
    DayManager.unregister_priority_listener("day_ended", _on_day_ended)
    DayManager.register_priority_listener("day_started", _on_day_started, DayManager.ListenerPriority.HIGHEST)
    DayManager.register_priority_listener("day_ended", _on_day_ended, DayManager.ListenerPriority.HIGHEST)
    _ready_timestamp = Time.get_ticks_usec()
```

## Alternatives Considered

### Alternative 1: 薄 ADR — 仅 normative reference 指向 GDD
- **Description**：ADR 只列 5 GDD 的 autoload 锚点，不复制内容
- **Pros**：维护成本低
- **Cons**：未解决核心 problem（GDD 是设计文档可被 PR 静默修改）；无法定义 D-4 unregister-then-register 这种**新**工程契约；无法定义 D-5 CI lint 实现细节
- **Rejection Reason**：与 ADR-0004 / ADR-0005 同款论证（工程契约 ≠ 设计文档分层）

### Alternative 2: 引入 PriorityListenerBus 独立 autoload
- **Description**：第 7 个 autoload `PriorityListenerBus` 专门承担优先级分发；DayManager / SceneManager 仅 emit 给 bus
- **Pros**：bus 单点；priority listener 注册逻辑统一
- **Cons**：(1) ADR-0003 Alternative 2 已显式 reject 同款方案；(2) 跨 autoload boundary 调用每 emit 多一次 GDScript 函数调用 + Dictionary lookup（day_ended 整帧 8.3 ms P99 紧张）；(3) `_post_day_ended` 钩子是 DayManager 私有的固定回调点，跟单 bus 抽象无关
- **Rejection Reason**：ADR-0003 已 reject，本 ADR 必须与 ADR-0003 host 拓扑一致

### Alternative 3: autoload 顺序仅锁 DayManager 第一，其余顺序由 priority listener API 控制
- **Description**：time-calendar D5 转向的字面解读 —— 只锁 DayManager 第一，其余 autoload 任意顺序
- **Pros**：极简；最大化 priority API 控制范围
- **Cons**：忽略了 SaveSystem._ready() 启动 4 步自检需要 stateful 已就位的依赖（ADR-0005 D-7）；GameFlow._ready() 调 has_valid_save() 需要 SaveSystem 已就位 —— 这两件事**必须**靠 _ready() 顺序保证，priority listener API 不解决（priority API 只在 emit 时触发顺序）
- **Rejection Reason**：D-2 6 项偏序的存在是"启动期 _ready() 链路"语义所必需，不是"emit 帧序"语义；time-calendar D5 转向限定在"emit 帧序"，本 ADR 不否认 D5，而是补充"启动 _ready() 链路"维度（2026-05-18 amendment 由 5 项 → 6 项）

### Alternative 4: 不实施 D-4 unregister-then-register，仅靠 ADR-0003 自愈
- **Description**：dev hot reload 不预防，靠 ADR-0003 dangling listener 在 emit 时自动清理
- **Pros**：实现极简；少一次 register 调用
- **Cons**：自愈依赖 emit 触发，长 idle 时间 dangling listener 持续占内存；test harness 重复注入需多次 emit 才清完；dev 工程师在调试时可能遇到"为什么 emit 触发了多次相同 callback"的困惑（dangling 与 fresh 共存的中间态）
- **Rejection Reason**：D-4 仅在 register 路径加一次性预防成本，release 无影响；dev 体验提升

## Consequences

### Positive

- **5 GDD 镜像 + ADR-0003 隐式依赖收敛到唯一 source of truth**：未来任何 autoload 列表 / 顺序修订必须走 `/architecture-decision`
- **D-2 完整偏序矩阵**让 5 GDD 中的隐式依赖（save-load Rule 1 / scene-management Rule 4）变成可机械化校验（D-5 GUT lint）
- **D-3 启动期时序**让玩家 launcher → 主菜单 ≤ 200 ms 可机械化测量
- **D-4 unregister-then-register** 让 dev hot reload 体验干净（无 dangling listener 困惑）
- **D-6 新 autoload 接入流程**让未来 weather / inner-monologue / journal-book / keepsake 接入门槛清晰
- **D-2 + D-5 防玩家"存档消失"误报**：GameFlow 早于 SaveSystem 时 has_valid_save() 错返 false → CI lint 卡死，不会上线

### Negative

- **D-1 唯一性硬契约**让任何新 autoload（包括第三方 plugin）必须走新 ADR 评估，工程灵活性下降
- **D-4 unregister-then-register** 让每个 autoload `_ready()` 多 N 行（N = priority listener 数）；dev 工程师必须记住「register 前先 unregister」习惯
- **D-5 CI lint** 在 PR 改 project.godot 时需同步改 GUT test，PR review 时多一项 checklist

### Risks

- **R-1：Godot 4.6 未来更新改变 [autoload] section 解析顺序语义**（如改为 alphabetical sort）
  - **概率**：极低（4.0+ 全程稳定行为；Godot 不太可能 break 此核心契约）
  - **缓解**：D-5 CI lint 在引擎升级 PR 时仍跑；如失败立即触发新 ADR 评估
- **R-2：第三方 plugin / addon 引入 autoload 绕过本 ADR**
  - **概率**：中（如 GUT test framework 自身可能引入 autoload）
  - **缓解**：D-1 列表恰为 7（2026-05-18 amendment）；任何 plugin autoload 在 D-5 lint 中显形 → reject；GUT 是 dev-only test framework 不进 release build，dev 时 D-5 lint 临时白名单（在 dev build flag 下）
- **R-3：D-4 unregister-then-register 导致首次启动 unregister no-op 时 push_warning 噪声**
  - **概率**：低（unregister no-op 不应 push_warning）
  - **缓解**：ADR-0003 unregister_priority_listener API 设计为 silent no-op when not registered；如 specialist 验证发现行为不符，需在 ADR-0003 修订
- **R-4：D-3 启动期时序 ≤ 125 ms 在低端机器（Steam Deck）上超出**
  - **概率**：中（Steam Deck 是项目目标平台）
  - **缓解**：D-3 时序是 P95 设计目标而非硬上限；Steam Deck 实测超出 200 ms 时触发新 ADR 优化（如 lazy init 部分 autoload）；MVP 不预先优化
- **R-5：D-6 新 autoload 接入流程 7 项门槛过严，未来 weather 系统接入摩擦过大**
  - **概率**：低（清单都是已有契约的同步操作，非额外工作）
  - **缓解**：weather 系统 sprint 内一次性走完 7 项；如发现某项不必要，新 ADR 修订 D-6

## GDD Requirements Addressed

| GDD System | Requirement | How This ADR Addresses It |
|------------|-------------|--------------------------|
| time-calendar.md | Rule 8 D5 — DayManager 必须第 1 个 autoload | D-1 + D-2 锁 DayManager index = 0；D-5 GUT lint 卡 |
| time-calendar.md | Rule 8 D5 转向 — autoload 顺序与 priority listener API 各管什么 | D-2 D5 转向澄清表 + Architecture Diagram 双轴说明 |
| scene-management.md | Rule 4 — DayManager 早于 SceneManager；CanvasLayer autoload 子节点 | D-1 表 SceneManager index=1；D-1 末段 CanvasLayer 不独立列 autoload |
| save-load.md | Rule 1 — SaveSystem 在 stateful 之后、game-flow 之前 | D-2 偏序 (3) + (4) + (5) 共同覆盖 |
| save-load.md | Rule 1 启动期 4 步自检 | D-3 时序图 SaveSystem._ready() 段引用 ADR-0005 D-7 |
| save-load.md | Edge G.3 — autoload 顺序违反 try-guard fallback | D-5 CI lint 升级为「不允许出现违反」根因预防（仍保留 ADR-0005 D-7 的 try-guard 作为运行期兜底） |
| letter-data-system.md | Rule 8 — register_priority_listener 在 _ready() 内调用 | D-3 时序图 LetterDataSystem._ready() 段；D-4 unregister-then-register 协议 |
| resident-profile.md | Section A — NORMAL=100 listener 注册 | D-3 时序图 ResidentProfile._ready() 段；D-4 unregister-then-register 协议 |
| ADR-0013 D-1 | InputAbstraction Node autoload (extends Node) | D-1 表 index = 5；D-2 偏序 (5)；D-3 时序 InputAbstraction._ready() 段（≤ 5 ms）；D-5 lint test_input_abstraction_before_game_flow（2026-05-18 amendment） |

## Performance Implications

- **CPU**：
  - D-3 启动期总链路 ≤ 125 ms（autoload _ready 不计入帧预算，但用于主菜单显示延迟测量；2026-05-18 amendment 含 InputAbstraction ≤ 5 ms）
  - D-4 unregister-then-register 在 release 中是 no-op + register（与原方案等价；dev hot reload 多一次 dict.erase 调用 ≤ 1 μs）
  - D-5 CI lint 在 PR 跑一次 ≤ 50 ms（GUT test 本身轻量）
- **Memory**：
  - 7 autoload 总内存占用 ≤ 数 MB（DayManager / SceneManager / LetterDataSystem 较重，加载 letter / resident 资源；其余轻量；InputAbstraction 仅 enum + signal 拓扑约 KB 级）
- **Load Time**：D-3 时序 ≤ 200 ms（玩家 launcher → 主菜单），与目标平台 Steam Deck 60 FPS 16.6 ms 帧预算无冲突
- **Network**：N/A

## Migration Plan

1. **本 ADR Accepted 之后**：用 `/propagate-design-change ADR-0002` 扫描并通知 5 个 owning GDD：
   - time-calendar.md Rule 8 D5 加注脚 "锁定于 ADR-0002 D-1 + D-2"
   - scene-management.md Rule 4 加注脚 "锁定于 ADR-0002 D-2 偏序 (2)"
   - save-load.md Rule 1 加注脚 "锁定于 ADR-0002 D-2 偏序 (3)(4)(5)"
   - save-load.md Edge G.3 改写为 "由 ADR-0002 D-5 CI lint 根因预防 + ADR-0005 D-7 运行期 try-guard 兜底"
   - letter-data-system.md Rule 8 + resident-profile.md Section A 加注脚 "_ready() 注册路径锁定于 ADR-0002 D-3 时序"
2. **project.godot** 更新 [autoload] section 严格 7 行（如已存在不在 D-1 列表的 autoload，ADR review 期间评估迁移路径；2026-05-18 amendment 加 InputAbstraction 行）
3. **tests/unit/setup/test_autoload_order.gd** 新增/同步（D-5 完整 7 项断言 + test_input_abstraction_before_game_flow）
4. **tests/unit/setup/test_autoload_ready_order.gd** 新增/同步（D-3 timestamps 7 项单调断言）
5. **tests/unit/setup/test_hot_reload_unregister_then_register.gd** 新增（D-4 协议断言；InputAbstraction 不调 register_priority_listener，本测试不覆盖 InputAbstraction）
6. **每个 autoload 类**加 `var _ready_timestamp: int = 0` + `_ready()` 内 `_ready_timestamp = Time.get_ticks_usec()`（D-3 + D-5 timestamps 测试基础设施；含 InputAbstraction）
7. **`src/core/input_abstraction.gd`** 创建（ADR-0013 D-1 specialist fix 模板：extends Node + class_name InputAbstraction + FocusMode enum + focus_mode_changed signal + _input(event) 切换逻辑）

## Validation Criteria

- **V-1**：`tests/unit/setup/test_autoload_order.gd` 7 项断言 PASS（list / index 0 / save after stateful / input abstraction before game flow / game flow last / 数量 7 / ready_order 单调）
- **V-2**：`tests/unit/setup/test_autoload_ready_order.gd` D-3 timestamps 单调升序 PASS
- **V-3**：`tests/unit/setup/test_hot_reload_unregister_then_register.gd` D-4 协议 PASS（spy unregister called before register）
- **V-4**：godot-specialist code review checklist 加：
  - 任何新加 autoload 必须更新 D-1 表 + D-5 GUT REQUIRED_AUTOLOADS 数组同步
  - autoload `_ready()` 不允许 await（D-3 时序硬契约）
  - autoload `_ready()` 内 register_priority_listener 前必须先 unregister_priority_listener（D-4）
  - grep `[autoload]` section in `project.godot` 数量 = 6（D-1 唯一性）
- **V-5**：dev build assert：SaveSystem._ready() 进入时 4 个上游 autoload 全部 != null（advisory，违例 dev 红 toast）
- **V-6**：架构 review 复跑显示 ~5-7 TR 状态从 GAP → COVERED（autoload 顺序类 + 启动 4 步自检前置类）
- **V-7**：D-3 启动期时序在 dev fixture 实测 ≤ 125 ms（Steam Deck 实测可放宽到 ≤ 200 ms，不阻塞 Accepted）

## Related Decisions

- **ADR-0001 Save-Load End-to-End Performance Budget**（间接关联 — ADR-0005 D-7 启动 4 步自检 ≤ 50 ms 是本 ADR D-3 的 SaveSystem._ready() 段预算来源）
- **ADR-0003 Priority Listener Bus Pattern**（前置 — bus 双 host 拓扑是本 ADR D-1 列表的前置；本 ADR D-2 D5 转向直接引用）
- **ADR-0004 Save Schema Charter**（关联 — D-6 接入门槛 #2 引用 ADR-0004 D-6 stateful 系统接入 10 项）
- **ADR-0005 Atomic Write Charter**（关联 — D-3 时序图 SaveSystem._ready() 段引用 ADR-0005 D-7 启动 4 步自检）
- **未来 ADR-0006 State Ownership Charter**（被本 ADR enable）
- **未来 ADR-0007 Game Flow Boot Sequence**（被本 ADR enable — boot sequence 是 GameFlow._ready() 内的具体路由逻辑）
- **ADR-0013 UI Architecture + Accessibility Tier**（关联 — 2026-05-18 amendment 触发源；D-1 锁 InputAbstraction 必须 Node autoload + 在 GameFlow 之前 ready）
- **time-calendar.md** Rule 8 / D5 锁；**scene-management.md** Rule 4；**save-load.md** Rule 1 + Edge G.3；**letter-data-system.md** Rule 8；**resident-profile.md** Section A

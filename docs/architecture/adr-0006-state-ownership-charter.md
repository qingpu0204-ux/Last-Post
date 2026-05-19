# ADR-0006: State Ownership Charter — Single Writer + Read-Only Public API + Residual Write-Deny

## Status
Accepted (2026-05-17, promoted from Proposed — v4 architecture review；前置 ADR-0002 + ADR-0003 Accepted 已就绪；0 cross-ADR 冲突 / 0 engine 问题 / 0 GDD revision flags)

**Amended (2026-05-17, post-v5)**: D-3 末段追加 `reload_resources()` 内部协议（reload-only-static 契约 + 与 deserialize/reset_to_initial 的边界表 + ADR-0007 R-LINT-CI-010 跨锁说明）。收口 TR-resident-profile-023 partial→covered。无规则变更。

## Date
2026-05-17

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Core / Architecture (State Management + Encapsulation 模式) |
| **Knowledge Risk** | LOW（state ownership 是设计模式，不依赖 4.5+ 新 API；GDScript private prefix `_` 命名约定 4.0+ 全程稳定） |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`, `current-best-practices.md`（Encapsulation + Property/Method 命名约定节）, `breaking-changes.md`（无 state management 域影响本决策的破坏性变更）, `deprecated-apis.md`（无相关弃用） |
| **Post-Cutoff APIs Used** | None — 仅依赖 GDScript `var _name` private 命名约定 / `@export` 字段 / class_name 引用 + Engine 内置 autoload 单例引用，全部为 4.0+ 全程稳定语义 |
| **Verification Required** | (1) BLOCKING `tests/unit/setup/test_state_ownership_grep.gd` —— GUT test 用 reflection / file scan 断言：所有 owner 内部 state 字段以 `_` 开头 OR 是 read-only @export property（通过 `setget` 拒写 / 无 setter）；(2) BLOCKING `tests/unit/setup/test_no_external_state_setter.gd` —— grep 检查所有 src/**/*.gd 中不存在 `<Owner>.<state_field> = ` 写赋值（仅允许 `<Owner>.<read_only_method>()` 调用）；(3) BLOCKING `tests/unit/letter_data/test_residual_write_deny.gd` —— Season.residual 子态下任何 letter mutation API 拒绝 + log（letter-data §L650 已锁，本 ADR 验证存在）；(4) BLOCKING `tests/unit/resident_profile/test_residual_write_deny.gd` —— 同款 resident-profile §L674；(5) ADVISORY `godot-specialist` code review checklist：每个新 stateful 系统 GDD APPROVED 时必须明文列出 owner-internal state 清单 + write-protected 模型 |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0002 Proposed/Accepted（autoload 列表锁定 state owner identity — 没有 autoload 列表就没有 owner 引用解析路径）；ADR-0003 Proposed/Accepted（priority listener API 是 owner 写状态后通知下游的唯一路径 — 不允许下游 polling owner state） |
| **Enables** | 未来 weather / inner-monologue / journal-book / keepsake 接入时必须填 D-1 state ownership 表；未来 ADR-0007 Game Flow Boot Sequence（boot 期 state 初始化路径）；ADR-0008 NG+ Reset Semantics（如果未来引入，依赖本 ADR D-3 reset_to_initial 协议） |
| **Blocks** | save-load epic 中 SaveSystem deserialize → 各 owner 调 `deserialize()` 重置内部 state 的 stories（依赖本 ADR D-3 锁的 deserialize-only-from-SaveSystem 协议）；letter-data / resident-profile epic 中 residual write-deny stories（依赖本 ADR D-5 charter） |
| **Ordering Note** | 本 ADR 是 Wave 1 **最后一项**；与 ADR-0002 / ADR-0003 同期 Proposed，但建议 ADR-0002 + ADR-0003 先 Accepted 再本 ADR Accepted（依赖链） |

## Context

### Problem Statement

5 份 APPROVED GDD 通过**「read-only public API + 唯一持有方」** 隐式表达状态拥有权：

| Owner | 拥有的 state（GDD 锁） | 隐式表达方式 |
|---|---|---|
| **DayManager** (time-calendar) | current_day / in_game_seconds / current_phase / current_season | `time-calendar.md L63` 列 4 个公开属性「**read-only**」；L616 「所有公开 API 是 **read-only**」 |
| **SceneManager** (scene-management) | current_location_id / residual_overlay_active | `scene-management.md L243` 「`SceneManager.residual_overlay_active` ... **下游 read-only**」 |
| **LetterDataSystem** (letter-data) | letter 状态 5 元组 `(state, delivered_on_day, delivered_at_timestamp, read_by_player, dialogue_completed)` | `letter-data §L650` Residual write-deny 锁；§L430 同 id 资源 editor reject = 唯一性 |
| **ResidentProfile** (resident-profile) | resident status / relations / aliases 5 元组 carry-over | `resident-profile.md §L674` Residual write-deny 锁（与 letter-data 同形）；§L445 同 id 资源 editor reject |
| **SaveSystem** (save-load) | save_uuid / last_save_result / _async_in_flight / 7 态状态机 | `save-load.md L1025` BOOT/IDLE/SAVING/LOADING/AWAITING/IDLE_RESIDUAL... 状态机；ADR-0001 R-1 单实例守门 |

**漂移风险**：`docs/registry/architecture.yaml` 中 `state_ownership: []` **当前为空**——无 ADR 把 5 GDD 中隐式的 state ownership 实体化为工程合同。任意 PR 可能：
1. 从调用方写 owner state（如 `LetterDataSystem.letter_states[id] = ...` 直接索引赋值，绕过 `letter_delivered()` 公开方法）
2. 跳过 owner，建立**第二份 state 副本**（如 SceneManager 子系统自己缓存 current_location_id → 切场景时与 SceneManager 不同步）
3. 在 residual 子态下写 state（letter-data §L650 已锁但仅限 letter-data 自身；其它 owner 未锁）
4. dev console 在 release build 渗漏（save-load Rule 8.3 锁了 dev_only 但其它 owner 未锁）

**Pillar 5（家会记住）的工程对应**：state 身份是**唯一**的——「同一份记忆，整个家共享一个版本」。任何多点写入 = 身份取消 = 玩家看到「某些角色明明走了，又出现」「某天日历跳了」的破坏体验。

**架构 review 定位**（`docs/architecture/architecture-review-2026-05-17-v2.md` 第 75 行）：本 ADR 是 Wave 1 第 6 项（最后一项）；review-v2 第 140 行预期完成 ADR-0004 + ADR-0002 + ADR-0005 + ADR-0006 后覆盖率 ≈ **55-60% PASS**。本 ADR 直接解决 ~5-8 TR（residual write-deny / read-only API 契约 / cross-system state 访问路径）。

### Constraints

- **不可放宽的硬契约**（已锁，不可破）：
  - time-calendar L63 / L616：DayManager 4 个公开属性必须 read-only
  - scene-management L243：`SceneManager.residual_overlay_active` 下游 read-only
  - letter-data §L650：Season.residual 子态下任何 LetterDataSystem 写 API 拒绝 + log
  - resident-profile §L674：同款 ResidentProfile 残接 write-deny
  - ADR-0002 D-1：6 项 autoload 列表是 owner identity 锁
  - ADR-0003：priority listener API 是 emit 路径（owner 写完 state 后通知下游）
  - ADR-0004 D-1：每个 owner 的 typed sub-Resource 是 state 序列化形态，由 owner 全权拥有
  - ADR-0005 D-7：SaveSystem._ready() 启动期调 owner.deserialize()，要求 owner 必须接受 SaveSystem 来源的写
- **Engine 限制**：
  - Godot 4.6 GDScript **不支持 C++ 的 `private` 关键字**——只能靠**命名约定** `_` prefix + code review
  - Godot 4.6 `setget` 已被 4.0 推荐弃用（现用 `set` 函数 + `@export` 配合）；本 ADR 用 `_` prefix + 不暴露 setter 方法实现 read-only
  - autoload 类必须是 Node 派生（不能是 Object 或 RefCounted），不能完全私有 state（GDScript 反射可读）——本 ADR 通过**调用方约束**而非**实现方阻止**

### Requirements

- 必须把 5 处 GDD 隐式 ownership 升级为**唯一 source of truth**：未来任何 state 拥有权修订必须先改本 ADR
- 必须明文锁定 5 owner × N state 完整清单 + read-only API + 写权限模型
- 必须给 residual 子态一条**全 owner 一致的写拒绝协议**（letter-data + resident-profile 已锁同形 → 升级为 project-wide）
- 必须明文豁免 dev console 调试路径（保留 QA 能力，但锁 release build 不渗漏）
- 必须填充 `docs/registry/architecture.yaml` `state_ownership: []` 空仓
- 必须可通过 GUT 测试 / godot-specialist code review checklist 机械化校验

## Decision

锁定 **6 大 charter 锚点**作为 project-wide 工程合同。本 ADR 不复制 GDD 中已写好的 state 字段语义（如 letter-data 5 元组的具体含义），而是把 5 处 GDD 中**唯一**且**全部**的 ownership 工程合同抽到此处。

### D-1: State Ownership Matrix（state 拥有权矩阵）

**charter 锁**（首次明文化为工程合同；5 GDD 中已隐式表达，本 ADR 升级 + 实体化到 registry）：

| Owner | autoload 标识 | Owned State 清单 | Tier | source GDD |
|---|---|---|---|---|
| **DayManager** | autoload index=0 (ADR-0002 D-1) | `current_day: int (1..autumn_total_days)`, `in_game_seconds: int (0..86400)`, `current_phase: DayPhase enum`, `current_season: Season enum`, `is_residual: bool` (Season.residual 标志) | Foundation (ADR-0001) | time-calendar.md Rule 7 + L63 + L616 |
| **SceneManager** | autoload index=1 (ADR-0002 D-1) | `current_location_id: LocationID enum`, `residual_overlay_active: bool`, `_walking_scene_snapshot: WalkingSceneSnapshot` (autoload 持有，不进 SaveData) | Foundation (ADR-0001) | scene-management.md Rule 4 + Rule 7 + L243 |
| **LetterDataSystem** | autoload index=2 (ADR-0002 D-1) | letter 状态 5 元组 dict: `_letter_states: Dictionary[StringName, LetterRuntimeState]`，每条 entry 含 `(state, delivered_on_day, delivered_at_timestamp, read_by_player, dialogue_completed)` (letter-data §5c)；orphan_count（瞬态，per load） | Foundation (ADR-0001) | letter-data §L650 + §5c + ADR-0004 D-3 |
| **ResidentProfile** | autoload index=3 (ADR-0002 D-1) | resident_states + relations + family_relations 综合 dict: `_resident_data: Dictionary[StringName, ResidentRuntimeState]`，每条 entry 含 (status, met, traits_unlocked, ...)；alias 解析 cache | Feature (ADR-0001) | resident-profile.md §L674 + R4 + ADR-0004 D-3 |
| **SaveSystem** | autoload index=4 (ADR-0002 D-1) | 7 态状态机 `_state: SaveSystemState` (BOOT/IDLE_NO_SAVE/IDLE_VALID/IDLE_RESIDUAL/SAVING/LOADING/AWAITING_PLAYER_CHOICE)，`_async_in_flight: bool` (ADR-0001 R-1 单实例守门)，`_last_save_result: SaveResult`，`_current_save_uuid: String`，`_has_valid_save_cached: bool` | （工程层） | save-load.md Rule 9 + ADR-0001 R-1 + ADR-0005 D-1 |

**唯一性硬契约**：D-1 表中**所有 state** 由对应 owner **唯一持有**——其它系统**禁止**：
- 直接索引赋值（如 `LetterDataSystem._letter_states[id] = ...`）
- 缓存第二份副本（如某子系统自己存一份 current_location_id）
- 通过反射写入（`LetterDataSystem.set("_letter_states", ...)`）

**未通过 D-1 表登记的新 stateful 系统不允许进入 project**——godot-specialist code review 阶段卡死（grep state ownership matrix 缺项 → reject）。

### D-2: Read-Only Public API Contract（公开 API 只读契约）

**charter 锁**（time-calendar L63 + L616 + scene-management L243 已写，本 ADR 升级为 project-wide 模板）：

每个 owner **必须**暴露 read-only public API 让下游读 state；**禁止**暴露 setter API 让下游写 state。

```gdscript
# 1. 内部 state 字段：_ prefix 命名约定（GDScript private 命名）
var _current_day: int = 1
var _current_phase: DayPhase = DayPhase.MORNING
var _letter_states: Dictionary = {}
var _state: SaveSystemState = SaveSystemState.BOOT

# 2. 公开属性：getter only（@export 暴露给 Inspector，但无 setter 路径）
var current_day: int:
    get: return _current_day
    # 不定义 set: → 写入 = GDScript runtime error 「Read-only property」

# 或 OWN-style 公开方法 getter（推荐用于复杂 state）
func get_letter_state(id: StringName) -> LetterState:
    return _letter_states.get(id, LetterState.UNKNOWN)

# 3. 公开方法：仅状态转移行为，不直接接受外部 state 值
# 正确：行为命令式
func letter_delivered(id: StringName) -> void:
    _letter_states[id].state = LetterState.DELIVERED
    _letter_states[id].delivered_on_day = DayManager.current_day  # read-only 链式
    letter_state_changed.emit(id, LetterState.DELIVERED)  # priority listener 通知下游

# 错误：直接接受外部 state（违反 D-2）
func set_letter_state(id: StringName, new_state: LetterState) -> void:  # ❌ 禁止
    _letter_states[id].state = new_state
```

**read-only API 设计模板**（每个 owner 必须实现）：
- **State getter**: `get_<state_name>()` 或 `<state_name>` property with getter only
- **行为命令式 mutator**: `<verb_phrase>(<args>)` —— 不接受 raw state 值，仅接受**业务事件**（如 `letter_delivered(id)` 不是 `set_state(id, DELIVERED)`）
- **批量查询**: `get_all_<state_name>() -> Dictionary` 返回 deep copy（防止下游 mutate 返回值后修改 owner 内部）
- **状态机查询**: `is_<state>() -> bool` / `get_state() -> StateEnum`（多套）

**禁止 API 模板**：
- ❌ `set_<state_name>(new_value)` —— 任何接受 raw state 值的 setter
- ❌ `<state_name>` property with setter —— GDScript `var x: ... : set:` 形式
- ❌ `mutate_<state_name>(callback)` —— callback 接受 ref 后下游可任意写
- ❌ 暴露 internal Dictionary / Array 的引用（必须 deep copy 后返回）

### D-3: Single Writer Path Through SaveSystem.deserialize()（持久化反向写入唯一路径）

**charter 锁**（save-load.md Rule 1 + ADR-0005 D-7 已隐式约束，本 ADR 显式锁）：

**唯一例外**：SaveSystem 在 `load_latest()` 路径调 `<Owner>.deserialize(typed_sub_resource)` 时，**允许** owner 写自己的 internal state（这是反序列化的本质）。其它任何路径**不允许**绕过 D-2 公开 API。

**deserialize() 协议**（每个 owner 必须实现）：
```gdscript
# 仅 SaveSystem.load_latest() / SaveSystem.handle_new_game_confirmed() 调用
# Code review 卡：grep `\.deserialize\(` 调用方必须仅是 SaveSystem
func deserialize(data: <SubResource>) -> Dictionary:  # 返回 {orphan_count: int}
    # Step 1: schema version 双锚校验（ADR-0004 D-2）
    if data.version > CURRENT_VERSION or data.version < MIN_SUPPORTED_VERSION:
        push_error("Schema version out of supported range")
        return {orphan_count: 0}

    # Step 2: 应用 5 步 alias 解析（ADR-0004 D-3，仅含 id+aliases 字段的 owner）
    # ...

    # Step 3: 写 owner internal state（这是 D-3 唯一允许的外部写路径）
    _<state_field> = data.<state_field>
    # ...

    # Step 4: emit signal 通知下游 state 已重置
    state_loaded.emit()  # priority listener，HIGHEST=0 给依赖方
    return {orphan_count: <count>}

# 同款 reset_to_initial 仅 SaveSystem.handle_new_game_confirmed() 调用
func reset_to_initial() -> void:
    # 重置 internal state 到 day 1 / season=AUTUMN / location=FAMILY_HOME / 全 letter PENDING / 全 resident DEFAULT
    _<state_field> = <initial_value>
    # ...
    state_reset.emit()
```

**调用方约束**：
- `<Owner>.deserialize()` 调用方仅允许 SaveSystem 内部（save_load 路径）
- `<Owner>.reset_to_initial()` 调用方仅允许 SaveSystem.handle_new_game_confirmed() 内部
- 任何其它系统调用 deserialize / reset_to_initial → godot-specialist code review reject（grep 卡）

**`reload_resources()` 内部协议（dev-only F5 静态资源热重载）**：

owner 系统若提供 `reload_resources()` 必须遵循 **reload-only-static** 契约——只重读不可变静态资源（registry / matrix / config Resource），**绝不**触及 runtime per-entity state。形式化：

```gdscript
# dev-only；release build 必须在 OS.is_debug_build() 守卫内（参见 ADR-0007 R-LINT-CI-005）
func reload_resources() -> void:
    # ALLOWED：重读静态 .tres 资源到 owner 内部缓存
    _resident_registry = load("res://data/residents/registry.tres")
    _postman_relation_matrix = load("res://data/residents/postman_matrix.tres")

    # FORBIDDEN：以下任一项即破坏契约
    # ❌ 不得清空 / 重写 _per_resident_state（runtime mutation 集合）
    # ❌ 不得重发 state_loaded / state_reset signal（这两条信号是 deserialize / reset_to_initial 专属）
    # ❌ 不得调用 deserialize / reset_to_initial 内部步骤
    # ❌ 不得改 schema_fingerprint 输入字段（与 ADR-0004 D-5 跨锁：reload 不构成 schema 变化）
```

**与其它路径的边界**：

| 路径 | 触及 runtime state | 触及 静态资源 | 调用者 |
|---|---|---|---|
| `deserialize(data)` | ✅ 写（D-3 唯一允许） | ✅ 读（5-step alias 期间） | SaveSystem.load_latest() |
| `reset_to_initial()` | ✅ 写（清空回 day 1） | ✅ 读（重新绑定初始集） | SaveSystem.handle_new_game_confirmed() |
| `reload_resources()` | ❌ 不动 | ✅ 重读 | dev console / EditorPlugin F5 |

**Normative reference**：letter-data § Edge Cases L432（阅读中跳变破坏沉浸） + resident-profile § Edge Cases L469-470（静态资源运行时只读契约 + 跨锁 save-load Rule 8.4）。R-LINT-CI-010（ADR-0007 D-2）grep 该 API 调用点必在 owner 自身脚本内，本协议锁内部语义。

### D-4: Cross-System State Access Pattern（跨系统读 state 模板）

**charter 锁**（首次明文化为模板）：

下游系统读 owner state 必须走以下 4 种**允许**模式之一，禁止其它任何模式：

| # | 允许模式 | 实现示例 | 适用场景 |
|---|---|---|---|
| 1 | **直读 read-only property** | `var day := DayManager.current_day` | 一次性读，不需要变化通知 |
| 2 | **公开方法 query** | `if LetterDataSystem.is_delivered(id):` | 复杂查询逻辑封装在 owner 内部 |
| 3 | **subscribe priority listener** | `DayManager.register_priority_listener("day_started", _on_day_started, ListenerPriority.NORMAL)` | 需要 state 变化通知 + 帧序保证 |
| 4 | **deep copy 批量查询** | `var all := LetterDataSystem.get_all_letter_states_copy()` | dev tool / debug overlay / 跨多 entry 计算 |

**禁止模式**：
- ❌ **polling owner internal field**: `if DayManager._current_phase == DayPhase.NIGHT:` —— 绕过 read-only API + 破坏 ADR-0003 priority listener API 约定
- ❌ **缓存 owner state 副本**: `var _cached_day := DayManager.current_day; ... # 多帧后用 _cached_day` —— 与 owner 不同步
- ❌ **plain `.connect()` on priority signal**: `DayManager.day_started.connect(_on_day_started)` —— forbidden_patterns.plain_connect_for_priority_bus_signals 已锁
- ❌ **反射读 internal**: `DayManager.get("_current_phase")` —— 等价模式 1 但绕过 D-2 read-only 约束

### D-5: Residual Subset Write-Deny — Project-Wide Charter

**charter 锁**（letter-data §L650 + resident-profile §L674 已写同形，本 ADR 升级为 project-wide 全 owner 一致协议）：

```gdscript
# 每个 owner 的所有 mutator 方法（D-2 行为命令式）必须包含 residual 写拒绝守门
func letter_delivered(id: StringName) -> void:
    # D-5 Residual write-deny（charter）
    if DayManager.current_season_state == Season.residual:
        push_warning("[<OwnerName>] mutation rejected in residual state: letter_delivered(%s)" % id)
        return  # silent no-op，不抛异常（避免破坏调用方 day_ended 帧序契约）

    # 正常 mutation 路径
    _letter_states[id].state = LetterState.DELIVERED
    # ...
```

**charter 适用范围**（首次明文化为 project-wide）：
- ✅ DayManager: residual 下任何 day/season 推进 mutator 拒绝（如 advance_day、set_season）
- ✅ SceneManager: residual 下任何 location_id 写拒绝（仅 residual_overlay 模式允许 fade in/out 但不切 location）
- ✅ LetterDataSystem: residual 下任何 letter mutation 拒绝（letter-data §L650 已锁，本 ADR 升级为 charter 等同声明）
- ✅ ResidentProfile: residual 下任何 resident mutation 拒绝（resident-profile §L674 同上）
- ✅ SaveSystem: residual 下 save_now() 返 FAIL_VALIDATION（save-load Rule 9.2 已锁）

**read-only API 在 residual 下行为**：
- 全部 read-only API 正常工作（玩家走进余烬时仍能浏览 letter / 查看 resident 卡片 / 看日历）
- 这是 Pillar 5（家会记住）的核心：玩家在 residual 中"凭吊"已存在的记忆，但不再创造新记忆

**Dev console 豁免（D-6 锁）**：debug_force_state / debug_inject_fail 类调试 API 在 residual 下仍可调用（QA 需要测试 residual 内的所有路径）；但仅在 dev build 存在。

### D-6: Dev Console Exemption — Release Build Strict Lockout

**charter 锁**（与 save-load Rule 8.3 dev_only 路径对齐 + ADR-0001 R-1 dev_only inject path 对齐）：

dev console 调试接口（debug_force_state / debug_inject_fail / debug_corrupt_main_res / debug_force_quarantine 等）**豁免**本 ADR D-2 ~ D-5 所有约束：
- 允许直接写 owner internal state（绕过行为命令式 API）
- 允许在 residual 下 mutation
- 允许跳过 D-3 deserialize / reset_to_initial 唯一调用方约束

**release build 严格锁**（不可放宽）：
```gdscript
# 每个 dev console 调试方法必须以以下守门开头：
func debug_force_state(...) -> void:
    if not OS.is_debug_build():
        push_error("debug_force_state called in release build — this should never happen")
        return
    # ...

# 或用 #if 等价物（GDScript 不支持但有 ProjectSettings 等价）：
# 编译时通过 export preset 移除 dev_console.gd 整个文件
```

**release build 验证（V-7 godot-specialist code review checklist）**：
- export preset 必须排除 dev_console.gd / debug_*.gd 全部文件
- grep `OS.is_debug_build()` 出现位置仅限 dev_console.gd / 各 owner 的 debug_* 方法
- release build 二进制反汇编不出现 debug_force_state 字符串（advisory，需 polish 期一次性验证）

**charter 与 ADR-0005 D-4 Quarantine 对齐**：dev console `debug_force_quarantine` 是 D-6 豁免下的合法路径（save-load Rule 8.3 已锁），但 release build 不存在，玩家通过 [新游戏] 二次确认 modal 触发 quarantine。

### Architecture Diagram

```text
                            ┌─────────────────────────────────────┐
                            │     State Ownership Matrix (D-1)    │
                            │                                     │
                            │  DayManager (Foundation)            │
                            │    _current_day / _in_game_seconds  │
                            │    _current_phase / _current_season │
                            │    _is_residual                     │
                            │                                     │
                            │  SceneManager (Foundation)          │
                            │    _current_location_id             │
                            │    _residual_overlay_active         │
                            │    _walking_scene_snapshot          │
                            │                                     │
                            │  LetterDataSystem (Foundation)      │
                            │    _letter_states (Dict, 5-tuple)   │
                            │                                     │
                            │  ResidentProfile (Feature)          │
                            │    _resident_data (Dict)            │
                            │                                     │
                            │  SaveSystem (Engineering)           │
                            │    _state (7-state SM)              │
                            │    _async_in_flight                 │
                            │    _last_save_result                │
                            └────────────────┬────────────────────┘
                                             │
                                             │ READ ONLY (D-2 + D-4)
                                             │
                ┌────────────────────────────┼────────────────────────────┐
                │                            │                            │
        Mode 1: Direct property      Mode 2: Method query    Mode 3: priority listener
        var day := DM.current_day    if LD.is_delivered(id)  DM.register_priority_listener(...)
                │                            │                            │
                ▼                            ▼                            ▼
        ┌───────────────────────────────────────────────────────────────────┐
        │                       Downstream Systems                          │
        │  Trigger / Path Events / Lighting / Audio / UI / GameFlow ...     │
        │                                                                   │
        │  禁止: polling _internal field / 缓存副本 / plain .connect / 反射 │
        └───────────────────────────────────────────────────────────────────┘


WRITE PATHS（仅以下路径允许）:

  1. Owner 内部行为命令式 mutator（D-2）
     LD.letter_delivered(id) → 内部 _letter_states[id].state = DELIVERED → emit signal

  2. SaveSystem.deserialize()（D-3 唯一例外）
     SaveSystem.load_latest() → LD.deserialize(LetterDataSaveData) → 写 _letter_states

  3. SaveSystem.reset_to_initial()（D-3 同上）
     SS.handle_new_game_confirmed() → LD.reset_to_initial() → 重置 _letter_states

  4. dev console（D-6 豁免，仅 dev build）
     debug_force_state(...) → 直接写 _letter_states


RESIDUAL WRITE-DENY（D-5 charter）:

  Season.residual = true:
    LD.letter_delivered(id) → push_warning + silent return    ❌ no mutation
    DM.advance_day()       → push_warning + silent return    ❌ no mutation
    SS.save_now()          → return FAIL_VALIDATION          ❌ no save

  read-only API 全部正常工作:
    LD.is_delivered(id) → ✅
    DM.current_day      → ✅
    SS.has_valid_save() → ✅
```

### Key Interfaces

```gdscript
# 1. State owner 模板（每个 owner 必须遵守）
class_name DayManager  # 同 SceneManager / LetterDataSystem / ResidentProfile / SaveSystem
extends Node

# Internal state — _ prefix（GDScript private 命名约定，D-1 + D-2 锁）
var _current_day: int = 1
var _current_phase: DayPhase = DayPhase.MORNING
var _is_residual: bool = false

# Read-only public property（getter only，D-2 锁）
var current_day: int:
    get: return _current_day
var current_phase: DayPhase:
    get: return _current_phase
var is_residual: bool:
    get: return _is_residual

# 行为命令式 mutator（D-2 + D-5 residual write-deny）
func advance_day() -> void:
    if _is_residual:
        push_warning("[DayManager] advance_day rejected in residual state")
        return
    _current_day += 1
    day_started.emit.call_deferred()  # priority listener (ADR-0003)

# Deserialize — D-3 唯一外部写路径
func deserialize(data: TimeCalendarSaveData) -> Dictionary:
    if data.version > CURRENT_VERSION or data.version < MIN_SUPPORTED_VERSION:
        push_error("schema version out of range")
        return {orphan_count: 0}
    _current_day = data.current_day
    _current_phase = data.current_phase
    _is_residual = data.is_residual
    state_loaded.emit()
    return {orphan_count: 0}

# Reset to initial — D-3 同上
func reset_to_initial() -> void:
    _current_day = 1
    _current_phase = DayPhase.MORNING
    _is_residual = false
    state_reset.emit()

# Dev console 豁免（D-6，仅 dev build）
func debug_force_day(day: int) -> void:
    if not OS.is_debug_build():
        push_error("debug_force_day called in release build")
        return
    _current_day = day  # 绕过 D-2 / D-5 残接 write-deny
    push_warning("[DayManager] debug_force_day: %d" % day)

# 2. 下游系统 read pattern（D-4 4 种允许模式）
class_name LightingSystem
extends Node

# Mode 3: priority listener subscribe
func _ready() -> void:
    DayManager.unregister_priority_listener("day_started", _on_day_started)  # D-4
    DayManager.register_priority_listener("day_started", _on_day_started, ListenerPriority.NORMAL)

# Mode 1: 直读 read-only property
func _process(_delta: float) -> void:
    if DayManager.current_phase == DayPhase.NIGHT:
        _ambient_color = Color.MIDNIGHT_BLUE

# 禁止 mode：polling owner internal field
# func _process(...): if DayManager._current_phase == DayPhase.NIGHT:  ❌ D-2 + D-4 reject
```

## Alternatives Considered

### Alternative 1: 薄 ADR — 仅 normative reference 指向 5 GDD
- **Description**：ADR 只列 5 GDD 的 ownership 锚点，不复制内容
- **Pros**：维护成本低
- **Cons**：未解决核心 problem（registry state_ownership 仍空 + GDD 隐式合同可被 PR 静默改）；无法定义 D-3 / D-5 / D-6 这些**新**工程契约
- **Rejection Reason**：与 ADR-0002 / ADR-0004 / ADR-0005 同款论证

### Alternative 2: 运行期 stack inspection 检测违例
- **Description**：每个 mutator 内 inspect call stack，仅允许特定 caller（friend class 黑名单）
- **Pros**：运行期强制（理论最严）
- **Cons**：(1) Godot 4.6 GDScript stack inspection 性能成本高（每次调用 add ~10 μs）；(2) 实现复杂度（需 maintain caller 白名单）；(3) Release build 移除 → dev/release 行为分裂；(4) 设计期合同（D-2 + grep）已足够覆盖 — 多 1 个工程层不带来 ROI 增益
- **Rejection Reason**：设计期合同 + GUT lint + godot-specialist code review 在工程成本上比 stack inspection 低 1 个数量级
- **4.5 Script Backtracing 不改变结论**（godot-gdscript-specialist 验证锁）：Godot 4.5 引入的 release-build script backtracing 让运行期获取 call stack 在技术上更可行，但仍只能在**实际 mutation 发生时**事后 log，无法在静态 review 阶段拦截 PR；且 backtracing 调用本身有运行期开销。release build 的 ownership 卡仍必须靠**静态 grep + V-7 godot-specialist code review checklist**完成，4.5 backtracing 不替代本 ADR 选择。

### Alternative 3: GDScript private keyword（如果 4.6+ 引入）
- **Description**：用 GDScript private 关键字阻止反射读 / 反射写
- **Pros**：语言级强制
- **Cons**：Godot 4.6 GDScript **没有** private 关键字（`_` prefix 仅是社区命名约定）；指望未来引入是赌博
- **Rejection Reason**：本 ADR 必须用现有 GDScript 语义实现，不能依赖 unreleased feature

### Alternative 4: 仅锁 letter-data + resident-profile 残接 write-deny（不 project-wide）
- **Description**：D-5 仅 charter letter-data + resident-profile，不约束其它 owner
- **Pros**：与现状一致；改动小
- **Cons**：DayManager / SceneManager 在 residual 下如果误推进 day / 误切 location，玩家看到「我已经走进余烬，怎么时间还在跑 / 怎么换到了别的房间」 — 破 Pillar 5 「家会记住」（residual 是凭吊，不是延续）；letter-data + resident-profile 已有同形合同 → 自然推广到全 owner 是 charter 的本质
- **Rejection Reason**：Pillar 5 一致性要求 residual 下**所有 owner state** 都冻结，而不仅 letter / resident

## Consequences

### Positive

- **5 GDD 隐式 ownership 收敛到唯一 source of truth**：未来任何 state ownership 修订必须走 `/architecture-decision`
- **`docs/registry/architecture.yaml` `state_ownership: []` 空仓被实体化填充** —— 后续 `/architecture-review` 可机械化校验跨 ADR ownership 一致性（ADR-0001 D-1 `state_ownership` 锁定阶段终于落地）
- **D-3 single writer path** 让 SaveSystem deserialize / reset_to_initial 是唯一外部写路径，简化 debug 心智模型（state 异常 → 检查 deserialize 调用方即可）
- **D-5 project-wide residual write-deny** 让 Pillar 5 「家会记住」在工程层全 owner 一致
- **D-6 dev console 豁免**让 QA 不被 charter 阻拦
- **TR 覆盖率提升 ~5-8 项**（residual write-deny / read-only API / cross-system state 访问路径类）

### Negative

- **D-2 read-only public API contract** 让每个 owner 必须显式定义大量 getter（5 owner × 平均 4 state ≈ 20 个 getter）；GDScript 没有自动 getter 生成（C# 风格 `public int CurrentDay { get; }`）
- **D-5 residual write-deny** 让每个 owner 的 mutator 必须包含 residual 守门，加 5-10 行代码（每 owner）
- **D-1 唯一性硬契约** 让任何新 stateful 系统接入必须更新 D-1 表 + 经过 godot-specialist 验证 + ADR review
- **D-4 4 种允许模式 + 4 种禁止模式** 让初次接触项目的 contributor 需要学习 charter（onboarding 成本上升）

### Risks

- **R-1：GDScript `_` prefix 仅是命名约定，不是语言级 private — 反射读 / 反射写仍可能**（如 dev tool / GUT test 用 `set("_current_day", ...)` 绕过）
  - **概率**：中（dev tool 路径常用反射）
  - **缓解**：D-6 dev console 豁免明文允许 dev build 反射；release build 通过 export preset 移除反射式调用代码 + V-7 grep checklist
- **R-2：D-3 SaveSystem.deserialize() 唯一调用方约束在未来某 sprint 被忘记**（如某 dev 在 GameFlow 内调 LetterDataSystem.deserialize() 测试 hot reload）
  - **概率**：低-中
  - **缓解**：godot-specialist code review checklist V-7 锁 grep `\.deserialize\(` 调用方仅 SaveSystem；如发现额外调用方，PR review reject
- **R-3：D-5 residual write-deny 在新 stateful 系统接入时被忘记**（如 weather 系统作者只看到自己的 GDD，没读本 ADR）
  - **概率**：中（onboarding 风险）
  - **缓解**：ADR-0004 D-6 接入门槛 + ADR-0002 D-6 接入门槛 + 本 ADR 在 charter 中明文「所有 owner 的 mutator 必须含 residual 守门」 → 三层保护
  - **额外缓解**：本 ADR Validation Required V-3 / V-4 BLOCKING test 模板可作为 weather 系统接入时的复制起点
- **R-4：D-2 read-only API contract 的 getter-only property 在未来 GDScript 改动时行为变化**（罕见但理论可能）
  - **概率**：极低（GDScript getter-only 4.0+ 全程稳定）
  - **缓解**：godot-specialist 验证 + V-7 checklist + 引擎升级时 D-5 lint 重跑
- **R-5：D-6 dev console 豁免 release build 锁在 polish 期忘了验证**（`OS.is_debug_build()` 检查可能漏写）
  - **概率**：低（save-load Rule 8.3 + ADR-0001 已有同款先例，团队应熟悉模式）
  - **缓解**：V-7 godot-specialist code review checklist 加 grep；polish 期 release build 二进制反汇编 advisory test

## GDD Requirements Addressed

| GDD System | Requirement | How This ADR Addresses It |
|------------|-------------|--------------------------|
| time-calendar.md | L63 + L616 — DayManager 4 个公开属性 read-only | D-1 锁 5 个 owned state；D-2 read-only public API 模板 |
| time-calendar.md | Season.residual 子态 | D-5 project-wide residual write-deny 包括 DayManager |
| scene-management.md | L243 — `residual_overlay_active` 下游 read-only | D-1 锁 SceneManager owned state；D-2 read-only API |
| scene-management.md | walking-scene snapshot autoload 持有不进 SaveData | D-1 表显式标注 `_walking_scene_snapshot` 是 owner-internal state（不属于 SaveData root） |
| letter-data-system.md | §L650 — Residual write-deny | D-5 project-wide charter 等同声明；letter-data §L650 改为引用本 ADR D-5 |
| letter-data-system.md | letter 状态 5 元组 | D-1 表锁 LetterDataSystem owned state；D-3 deserialize 唯一外部写路径 |
| resident-profile.md | §L674 — Residual write-deny | D-5 同上 |
| resident-profile.md | R4 5 步 alias resolution | D-3 deserialize 协议引用 ADR-0004 D-3 |
| save-load.md | Rule 9 — 7 态状态机 | D-1 表锁 SaveSystem owned state（_state / _async_in_flight 等）|
| save-load.md | Rule 8.3 — dev console dev_only | D-6 dev console 豁免对齐 |
| save-load.md | Rule 9.2 — residual 下 save_now() FAIL_VALIDATION | D-5 project-wide charter 等同声明 |

## Performance Implications

- **CPU**：
  - D-2 read-only property getter 在 GDScript 中 = 1 次方法调用（~0.1 μs）；与直读 var 性能无差
  - D-5 residual write-deny 守门 = 1 次 bool 比较（~0.05 μs / mutator call）；可忽略
  - D-3 deserialize 协议无运行期成本（仅在 load 路径触发）
- **Memory**：
  - D-1 5 owner × 平均 4 state ≈ 20 internal var；总内存 ≤ 1 KB
  - D-2 getter property 不增加内存占用
- **Load Time**：
  - D-3 deserialize 协议在 ADR-0001 phase A serialize 0.7 ms / 0.3 ms 预算内
- **Network**：N/A

## Migration Plan

1. **本 ADR Accepted 之后**：用 `/propagate-design-change ADR-0006` 扫描并通知 5 个 owning GDD：
   - time-calendar.md L63 + L616 加注脚 "锁定于 ADR-0006 D-1 + D-2"
   - scene-management.md L243 加注脚 "锁定于 ADR-0006 D-1 + D-2"
   - letter-data-system.md §L650 改写为 "由 ADR-0006 D-5 project-wide charter 锁定（letter-data 是 charter 起源之一）"
   - resident-profile.md §L674 改写为 "由 ADR-0006 D-5 project-wide charter 锁定（与 letter-data §L650 同形）"
   - save-load.md Rule 9 / Rule 8.3 / Rule 9.2 加注脚 "锁定于 ADR-0006 D-1 / D-6 / D-5"
2. **`docs/registry/architecture.yaml`** state_ownership 空仓填充 7 项（D-1 表实体化）
3. **每个 owner 类**重构：将 `var current_day: int` 改为 `var _current_day: int` + getter only property `var current_day: int: get: return _current_day`（5 owner × 4-7 state = ~25 字段）
4. **每个 owner 的 mutator** 重构加 D-5 residual 守门（5 owner × 平均 3-5 mutator = ~20 方法）
5. **tests/unit/setup/** 新增 2 个 BLOCKING test 文件（V-1 grep / V-2 no_external_state_setter）
6. **tests/unit/letter_data/test_residual_write_deny.gd** 已锁（letter-data §L650），仅需迁移 charter 引用
7. **tests/unit/resident_profile/test_residual_write_deny.gd** 同上

## Validation Criteria

- **V-1**：`tests/unit/setup/test_state_ownership_grep.gd` GUT —— 所有 owner 内部 state 字段以 `_` 开头 OR 是 read-only @export property（无 setter） PASS
- **V-2**：`tests/unit/setup/test_no_external_state_setter.gd` —— grep 检查所有 src/**/*.gd 中不存在 `<Owner>.<state_field> = ` 写赋值 PASS
- **V-3**：`tests/unit/letter_data/test_residual_write_deny.gd` —— 已存在（letter-data §L650 BLOCKING） + 本 ADR D-5 charter 引用
- **V-4**：`tests/unit/resident_profile/test_residual_write_deny.gd` —— 已存在（resident-profile §L674 BLOCKING） + 本 ADR D-5 charter 引用
- **V-5**：`tests/unit/time_calendar/test_residual_write_deny.gd` —— 新增（D-5 charter 推广到 DayManager）
- **V-6**：`tests/unit/scene_management/test_residual_write_deny.gd` —— 新增（D-5 charter 推广到 SceneManager）
- **V-7**：godot-specialist code review checklist：
  - 所有 owner internal state 字段必须 `_` prefix
  - grep `\.deserialize\(` 调用方必须仅 SaveSystem 内部
  - grep `\.reset_to_initial\(` 调用方必须仅 `SaveSystem.handle_new_game_confirmed`
  - 所有 owner mutator 必须含 D-5 residual 守门 first line
  - 所有 dev console / debug_* 方法必须含 `OS.is_debug_build()` 守门 first line
  - grep `<Owner>.set("_<field>", ...)` 反射写 → reject（exception: dev_console.gd / GUT test）
- **V-8**：架构 review 复跑显示 ~5-8 TR 状态从 GAP → COVERED；总 PASS 率 ≥ **55-60%**（review-v2 第 140 行预期）
- **V-9**：`docs/registry/architecture.yaml` `state_ownership` section 含 7 项（DayManager 5 state + SceneManager 2 state + LetterDataSystem 1 dict + ResidentProfile 1 dict + SaveSystem 5 state）

## Related Decisions

- **ADR-0001 Save-Load End-to-End Performance Budget**（关联 — D-3 deserialize 协议在 phase A serialize 预算内）
- **ADR-0002 Autoload Load Order**（前置 — autoload 列表是 owner identity 锁）
- **ADR-0003 Priority Listener Bus Pattern**（前置 — D-4 mode 3 + D-2 mutator 内 emit 是唯一通知下游路径）
- **ADR-0004 Save Schema Charter**（关联 — D-3 deserialize 协议复用 ADR-0004 双锚 version + 5 步 alias）
- **ADR-0005 Atomic Write Charter**（关联 — D-3 deserialize 调用方 SaveSystem 行为锁）
- **未来 ADR-0007 Game Flow Boot Sequence**（被本 ADR enable — boot 期 owner state 初始化路径走 D-3 reset_to_initial）
- **未来 ADR-0008 NG+ Reset Semantics**（被本 ADR enable — NG+ 是 reset_to_initial 的特化场景）
- **time-calendar.md** L63 / L616 / Season.residual；**scene-management.md** L243；**letter-data-system.md** §L650 / §5c；**resident-profile.md** §L674 / R4；**save-load.md** Rule 8.3 / Rule 9 / Rule 9.2

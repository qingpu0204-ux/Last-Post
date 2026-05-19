# ADR-0009: Dialogue Resume Carve-Out — Letter-Data Driven Resume + Recipient Home Derived Return

## Status
Accepted (2026-05-17, promoted post-v6 — godot-specialist engine compat audit CR-1..CR-6 修订已落 + R-6..R-9 risk 增补；4 依赖 ADR-0003/0004/0006/0008 全 Accepted ✓；architecture-review v6 验证 0 cross-ADR 冲突 / 0 engine 问题 / 0 GDD revision flags / 5 TR GAP→COVERED 翻转)

## Date
2026-05-17

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Core / State Machine（场景过渡 + 跨系统状态恢复 + 信号帧序）|
| **Knowledge Risk** | LOW（不引入任何 4.4+ post-cutoff API；依赖 priority listener bus + Resource @export + plain Godot signal 三套已锁工程基底） |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`, `breaking-changes.md`（无 dialogue / scene-transition 域影响本决策的破坏性变更）, `current-best-practices.md`（GDScript 4.5+ typed signal 节）, `deprecated-apis.md`（无相关弃用） |
| **Post-Cutoff APIs Used** | None — 仅依赖 `signal.emit()` / `Callable` / `SceneTree.create_timer().timeout` / `Resource @export` / `class_name`，全部为 4.0+ 全程稳定 API |
| **Verification Required** | (1) BLOCKING `tests/unit/dialogue/test_dialogue_resume_load_path.gd` —— delivered_unread + dialogue_completed=false 的 sub-Resource fixture → load_latest 后 grace 2.0s ± 0.1s 触发 dialogue_resume_required 信号恰好 1 次；(2) BLOCKING `tests/unit/dialogue/test_dialogue_resume_grace_t0_anchor.gd` —— grace 倒计时 t=0 必须绑定 `SceneManager.transition_completed`（dialogue path 专用），不绑「load 完成」（gdd-cross-review WARN-A 修订项）；(3) BLOCKING `tests/unit/dialogue/test_dialogue_exit_recipient_home_derive.gd` —— dialogue exit 时 WalkingSceneSnapshot.return_location_id 必须从 `ResidentProfile.get(letter.recipient_id).home_location` 读取；(4) BLOCKING `tests/unit/dialogue/test_walk_home_dialogue_grace.gd` —— in_game_seconds 推进到 86400 时玩家在 dialogue 中 → walk_home_started 延后到 dialogue 退出（自然 / 手动）后再触发；(5) BLOCKING `tests/unit/dialogue/test_residual_no_dialogue_resume.gd` —— is_residual=true 时 load 含 delivered_unread 不发 dialogue_resume_required（ADR-0008 D-5 边界）；(6) ADVISORY `godot-specialist` code review checklist：grep `current_scene_id` 字段为 `Variant` 类型在 SceneManagerSaveData 之外不应出现；grep `return_to_location_id` 整库 0 次出现（Rule 7 D6 删除后） |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0003 Accepted（priority listener bus — `dialogue_entered` / `dialogue_exited` / `dialogue_resume_required` 三信号走 bus；`walk_home_started` 也走 bus）；ADR-0004 Accepted（SaveData schema — 本 ADR 通过 propagate-design-change 删 SceneManagerSaveData.return_to_location_id 字段，需 schema_fingerprint + version 双锚协议支撑）；ADR-0006 Accepted（state ownership — WalkingSceneSnapshot 锁定为 SceneManager 内部 autoload-held state，本 ADR D-1 唯一外部写路径例外）；ADR-0008 Accepted（D-5 residual freeze — residual 子态下 dialogue resume 路径必须 freeze） |
| **Enables** | State Machine Charter ADR（dialogue / walking 二分 carve-out 边界 + 入退仪式契约是 state machine 的前置）；Letter Delivery & Dialogue epic（dialogue 场景内分支选择 / UI / 推进基于本 ADR 的 lifecycle 锁） |
| **Blocks** | letter-data 实施 epic（delivered_unread 状态恢复 + L499 grace knob 默认 2.0s 应用 stories）；save-load 加载路径 stories（deserialize 后 dialogue resume 信号触发时序）；scene-management 实施 epic（exit_dialogue → recipient.home_location 推导路径） |
| **Ordering Note** | 本 ADR 必须早于 State Machine Charter ADR（H2）进入 Accepted；本 ADR Accepted 后立即触发 propagate-design-change：scene-management.md Rule 7 D6 删 `return_to_location_id` 字段 + Rule 4 末段引用同步；letter-data Edge L425 把 t=0 基准改绑 `SceneManager.transition_completed`（gdd-cross-review WARN-A 修订） |

## Context

### Problem Statement

5 份 GDD 共同镜像 dialogue resume / dialogue grace / WalkingSceneSnapshot **三事同源**契约，但**没有任何 ADR 把它锁定为工程合同**：

| GDD | 镜像位置 | 镜像内容 |
|---|---|---|
| letter-data-system.md | Edge L425 + Knob L499 | `delivered_unread` 状态存档 → load 时发 `dialogue_resume_required(letter_id)`；grace 默认 2.0s（范围 0.5–5.0） |
| scene-management.md | Rule 4（D4 锁）| dialogue lifecycle = 进入快照 WalkingSceneSnapshot（autoload-held）+ 退出 transition_to(return_location_id) |
| scene-management.md | Rule 7（D6 锁）| `SceneManagerSaveData.return_to_location_id: int = -1`；`-1 = NONE`；非 -1 触发 dialogue resume |
| time-calendar.md | Rule 5 dialogue grace | walk_home 跨 86400 时若在 dialogue → 过场延后到 dialogue 退出；in_game_seconds 冻结于 86400 |
| save-load.md | Rule 8.4 reload-only-static | scene-manager.reload_location_paths 不重置 WalkingSceneSnapshot |

**跨领域语义歧义**（gdd-cross-review-2026-05-16-v2 WARN-A 已识别但未修订）：letter-data L542 写「load 完成 2.0±0.1s 后」发信号；但「load 完成」（save-load deserialize done）≠ scene-management 的 dialogue scene `_ready()`。若 `change_scene_to_packed` > 0.1s，信号可能在 `_ready()` 之前发出 → drop or double-trigger。Fix 方案是把 t=0 改绑 `SceneManager.transition_completed`，但 fix **未落 ADR**。

**漂移风险**：3 处镜像 + 1 处歧义 + 1 处 D6 字段（`return_to_location_id`）= 5 GDD 共同表达 dialogue carve-out。任何 PR 调 grace 默认值 / 改变 t=0 基准 / 改 SaveData schema 都会**静默破坏 dialogue lifecycle**：

- t=0 基准漂移 → load 后玩家看到对话场景空白 1-2s 才出现敲门，节奏破裂（Pillar 1 温柔接住失败）
- grace 默认 < 1s → 玩家来不及切换心理状态，"被强塞回对话" 反 Pillar 1
- `return_to_location_id` 与 letter-data state 不同步漂移 → 退出 dialogue 后玩家瞬移到错误地点（Pillar 5「家会记住」契约破坏）
- walk_home grace 缺失 → 跨 86400 时玩家 dialogue 中途被强制中断到 walk-home 过场（设计契约：dialogue 不可被时间打断）

**架构 review 定位**（`docs/architecture/architecture-review-2026-05-17-v5.md` 第 168 行）：本 ADR 是 Wave H1 第 1 项；预期收口 5 TR（letter-data-014/018, scene-management-010/017, time-calendar-018），距 PASS 70% 门槛 +5.5 pp。

### Constraints

- **不可放宽的硬契约**（已锁，不可破）：
  - letter-data Edge L425 + L499 已 APPROVED：`delivered_unread` 存档 / load 后 grace 默认 2.0s
  - letter-data § 5c 5 元组 schema（state, delivered_on_day, delivered_at_timestamp, read_by_player, dialogue_completed）已锁；本 ADR **不**扩 6 元组
  - scene-management Rule 4 已 APPROVED：WalkingSceneSnapshot 4 字段（return_location_id / spawn_point / facing / ambient_state_snapshot）+ autoload-held 不进 SaveData
  - resident-profile.md Locked Constraint #5：`home_location: LocationID` 是 schema 字段（与 scene-management D2 LocationID enum 锁联）；`recipient_left` 后该字段不变
  - ADR-0006 D-1 + ADR-0008 D-6 已锁：WalkingSceneSnapshot autoload-held 不进 SaveData root，不参与 schema_fingerprint，不进 SHA-256 N=5 fixture
  - ADR-0008 D-5：is_residual=true 下信号 freeze（含 `walk_home_started` / `walk_home_completed`）
  - time-calendar Rule 5：dialogue 期间 in_game_seconds 冻结于 86400（不再推进）
  - Pillar 1：dialogue 不可被时间维度强制中断
  - Pillar 5：load 后玩家应感受「家记住了我上次告别到一半」而不是「重新敲了一次门」

### Requirements

- 必须收口 gdd-cross-review WARN-A：dialogue_resume_required 的 t=0 基准必须**显式绑定**到 `SceneManager.transition_completed`（dialogue path 专用），不绑「load 完成」
- 必须删除 `SceneManagerSaveData.return_to_location_id` 字段（B 路线：单一真相 = letter-data state；dialogue path 不进 root）
- 必须明文化 dialogue resume 的工程入口：load_latest → letter-data.deserialize 检测 delivered_unread + dialogue_completed=false → grace timer → SceneManager.transition_to(letter.dialogue_scene_path, FADE_DISSOLVE) → transition_completed → emit dialogue_resume_required(letter_id)
- 必须明文化 dialogue exit 时 WalkingSceneSnapshot.return_location_id 的来源：`ResidentProfile.get(letter.recipient_id).home_location`（不依赖 SaveData root）
- 必须明文化 walk_home dialogue grace：walk_home_started 在 dialogue 中触发时由 SceneManager 拦截，延后到 `dialogue_exited` 信号触发后再 emit
- 必须保留 letter-data Knob L499 `letter_dialogue_resume_grace_seconds = 2.0`（范围 0.5–5.0）作为唯一调参点
- 必须可通过 CI BLOCKING test 机械化校验全部 5 项

## Decision

采用 **「letter-data 单一真相驱动 + dialogue path 不进 root + recipient.home_location 推导 return + transition_completed t=0 锚」** 的 4 子规则碳查工程合同。

### D-1: SaveData Schema 删除 `return_to_location_id`（B 路线 — 单一真相锁）

**charter 锁**（首次明文化；触发 propagate-design-change：scene-management.md Rule 7 D6）：

```gdscript
class_name SceneManagerSaveData extends Resource

const MIN_SUPPORTED_VERSION: int = 1
const CURRENT_VERSION: int = 2   # 推进 +1（删字段触发 schema-break）

@export var version: int = CURRENT_VERSION
@export var current_scene_id: int = LocationID.FAMILY_HOME    # 仅 LocationID enum，不再是 Variant
@export var spawn_point: Vector2 = Vector2.ZERO
@export var facing: Vector2 = Vector2.DOWN
# DELETED v2: return_to_location_id（B 路线 — 单一真相 = letter-data delivered_unread state）
```

**变更摘要**：
- `current_scene_id: Variant` → `current_scene_id: int`（LocationID only；不再装 dialogue path String）
- 删除 `return_to_location_id: int` 字段
- `CURRENT_VERSION: 1 → 2` + 配套 `migrate_v1_to_v2` 静态函数（per ADR-0004 D-4 M-1 纯函数 + idempotent）

**v1 schema 类保留协议**（CR-1 audit 修订项）：

v1 schema 必须以独立 `class_name SceneManagerSaveDataV1 extends Resource` 保存（位于 `src/core/save/legacy/scene_manager_save_data_v1.gd`），CURRENT_VERSION 推 +1 后该类**只读不写**。理由：Godot 4.6 同 `class_name` 全局注册唯一；v1 .tres 反序列化必须落到 v1 类签名以正确字段映射，再经 migrator 转 v2，**禁止**让 v1 .tres 直接 `load()` 到 v2 类（字段错位）。

```gdscript
# src/core/save/legacy/scene_manager_save_data_v1.gd
class_name SceneManagerSaveDataV1 extends Resource

const MIN_SUPPORTED_VERSION: int = 1
const CURRENT_VERSION: int = 1
@export var version: int = 1
@export var current_scene_id: Variant = 0   # 历史：可能装 LocationID int 或 dialogue path String
@export var spawn_point: Vector2 = Vector2.ZERO
@export var facing: Vector2 = Vector2.DOWN
@export var return_to_location_id: int = -1   # 历史字段，v2 已删
```

**v1 → v2 migrator 行为**（ADR-0004 D-4 M-1 合同）：

```gdscript
# src/core/save/migrators/scene_manager_v1_to_v2.gd
static func migrate_v1_to_v2(v1: SceneManagerSaveDataV1) -> SceneManagerSaveData:
    var v2 := SceneManagerSaveData.new()
    # 字段映射
    if v1.current_scene_id is int:
        v2.current_scene_id = v1.current_scene_id
    else:
        # v1 存的是 dialogue path String → 映射为 FAMILY_HOME（保守 fallback）
        # 实际 dialogue resume 由 letter-data state 在 deserialize 后驱动
        v2.current_scene_id = LocationID.FAMILY_HOME
    v2.spawn_point = v1.spawn_point
    v2.facing = v1.facing
    # 丢弃 v1.return_to_location_id —— 该信息由 letter-data 状态恢复
    return v2
```

**Idempotent 语义澄清**（CR-1 audit 修订项）：ADR-0004 D-4 M-1 idempotent 定义在跨类型 migrator（v1 类型 → v2 类型）下指**dispatcher 层**（已 v2 的存档不再走 migrator；版本检测幂等），**非函数本体可重入**——`migrate(migrate(x))` 是类型错误，本 ADR 不要求函数体可双调。dispatcher 在 SaveSystem.deserialize 内部根据 `version` 字段选择 migrator，已 v2 直接进入 deserialize 主路径。

**与 ADR-0004 D-1 两阶段提交的边界**（CR-2 audit 修订项）：ADR-0004 D-1 两阶段提交规则适用于**同版本内字段重组**；本 ADR 触发 CURRENT_VERSION 推 +1，属 ADR-0004 D-2 双锚 + D-4 M-1 migrator 路径，**绕过两阶段，直接通过 migrator 完成 v1→v2 字段消除**。下游 PR 不可援引本 ADR 作为「同版本删字段」先例——任何同版本内的字段消除仍走 ADR-0004 D-1 两阶段提交。

**唯一性硬契约**：dialogue path 字符串**永远不**进 SaveData root；任何 PR 试图把 dialogue path / dialogue 信息装进 root 必须新 ADR 显式 supersede 本 ADR D-1。

### D-2: Dialogue Resume Trigger Path（letter-data 状态驱动 + transition_completed t=0 锚）

**charter 锁**（gdd-cross-review WARN-A 修订项首次明文化）：

dialogue resume 的工程入口路径**唯一**：

```
[T=load 完成]   SaveSystem.load_latest() → 各 owner.deserialize() 串调
                  ├─ DayManager.deserialize(time_calendar_data)
                  ├─ SceneManager.deserialize(scene_manager_data)
                  │    │ scene_manager_data.current_scene_id 永远是 LocationID
                  │    └─ transition_to(LocationID, FADE_BLACK) → location_loaded
                  ├─ LetterDataSystem.deserialize(letter_data) → state_loaded
                  │    │ 扫所有 letter，找 (state == delivered_unread) AND (dialogue_completed == false)
                  │    └─ if 命中：记录 _pending_dialogue_resume_letter_id
                  └─ ResidentProfile.deserialize(resident_data)

[T+0]            SaveSystem 全 deserialize 完成 → state_loaded 信号最后 emit

[T+0]            LetterDataSystem._on_state_loaded()
                  if _pending_dialogue_resume_letter_id != "":
                      if DayManager.is_residual:
                          push_warning("dialogue resume blocked in residual state")
                          _pending_dialogue_resume_letter_id = ""
                          return  # ADR-0008 D-5 边界
                      _start_dialogue_resume_grace()

[T+0]            _start_dialogue_resume_grace():
                  var letter := get_letter(_pending_dialogue_resume_letter_id)
                  await get_tree().create_timer(letter_dialogue_resume_grace_seconds).timeout
                  # 先把 WalkingSceneSnapshot 写好（recipient.home_location 推导）
                  var recipient := ResidentProfile.get(letter.recipient_id)
                  SceneManager._set_walking_scene_snapshot_from_resume(
                      return_location_id = recipient.home_location,
                      spawn_point = ResidentProfile.get_door_spawn_point(letter.recipient_id),
                      facing = Vector2.UP)  # 默认朝门
                  # 触发 transition；t=0 锚定 transition_completed
                  SceneManager.transition_to(letter.dialogue_scene_path, FADE_DISSOLVE)

[T+grace+fade]   SceneManager.transition_completed(FADE_DISSOLVE) emit (plain signal)
                  → DialogueScene._ready() 已就位
                  → DayManager.priority_bus.emit("dialogue_entered", [letter_id])
                  → LetterDataSystem._on_dialogue_entered() 收到 dialogue_resume_required 等价路径
                  → 玩家见到敲门 + 对话场景渐入
```

**关键不变量**（D-2 锁）：

1. **t=0 anchor = `SceneManager.transition_completed`**（dialogue path 专用），**不**是 SaveSystem.load_completed（gdd-cross-review WARN-A fix）
2. **dialogue_resume_required(letter_id) 信号在 dialogue scene `_ready()` 之后才 emit**——通过 transition_completed 锚保证 DialogueScene 已就位
3. **grace 默认 2.0s（letter-data Knob L499，范围 0.5-5.0）**；timer 用 `SceneTree.create_timer()` 不是 `await get_tree().process_frame`（避免帧率漂移破 0.1s 容差）。**timer 创建参数显式锁**（CR-3 audit 修订项）：

   ```gdscript
   # CORRECT — 不受 ESC pause / Engine.time_scale 影响
   var t := get_tree().create_timer(
       letter_dialogue_resume_grace_seconds,
       true,    # process_always — ESC pause 时仍倒计时（与 ESC 取消语义解耦）
       false,   # process_in_physics
       true     # ignore_time_scale — Engine.time_scale 调整不影响 grace 真实时长
   )
   await t.timeout
   ```

   理由：`create_timer()` 默认 `process_always=false`，玩家 ESC 触发 `get_tree().paused = true` 会冻结 timer，与 D-2 第 4 项「ESC 取消 grace 重启 2.0s」语义冲突；显式锁参数让 ESC 取消由调用方主动 `await` 中断 + 重启决定，timer 自身不受 pause 影响。

4. **timer 期间 ESC 仍可用**（`_esc_menu` autoload CanvasLayer layer=200 不受 grace timer 影响）；玩家 ESC → resume 取消时调用方**显式停止** timer（discard `await` 句柄）+ 解锁 `_input_lock` + 重启 grace 路径，**不**依赖 timer pause
5. **timer 期间玩家输入 disabled**（CR-4 audit 修订项实施路径锁）：

   ```
   _input_block_layer: CanvasLayer (autoload-held by SceneManager, layer=190)
       → layer 190 < ESC menu layer 200（ESC 仍接收输入）
       → layer 190 > dialogue UI layer（dialogue 进入后 UI 接收）
       → _input_lock = true 时显示透明全屏 Control，mouse_filter = MOUSE_FILTER_STOP（吸收 GUI input）
       → 玩家 movement 输入由 SceneManager._unhandled_input 检测 lock flag 跳过
   ```

   **禁止**实施路径：`Input.action_press/release` 全局拦截（侵入式）；`set_default_cursor_shape` 视觉提示但不屏蔽（实际仍接收输入）

6. **residual 子态拦截**（ADR-0008 D-5 边界）：is_residual=true 时 dialogue resume 路径**整段不执行**，`_pending_dialogue_resume_letter_id` 直接清空 + push_warning

### D-3: Dialogue Exit Return Location — recipient.home_location 推导

**charter 锁**（首次明文化；与 ADR-0006 D-1 ResidentProfile.home_location 静态字段联锁）：

dialogue exit 时 SceneManager 取 return location 的**唯一**路径：

```gdscript
# SceneManager.exit_dialogue(completed: bool)
func exit_dialogue(completed: bool) -> void:
    var letter_id := _current_dialogue_letter_id
    var letter := LetterDataSystem.get_letter(letter_id)
    var recipient := ResidentProfile.get(letter.recipient_id)

    # D-3 唯一路径：recipient.home_location 推导
    var return_loc: int = recipient.home_location  # LocationID enum
    var return_spawn: Vector2 = ResidentProfile.get_door_spawn_point(letter.recipient_id)
    var return_facing: Vector2 = Vector2.DOWN  # 默认背朝门

    # 写 WalkingSceneSnapshot（autoload-held，不进 SaveData root）
    _walking_scene_snapshot.return_location_id = return_loc
    _walking_scene_snapshot.return_spawn_point = return_spawn
    _walking_scene_snapshot.return_facing = return_facing

    # 走 transition_to + dialogue_exited 信号
    transition_to(return_loc, FADE_DISSOLVE)
    await transition_completed
    DayManager.priority_bus.emit("dialogue_exited", [letter_id, completed])
```

**唯一性硬契约**：
- **recipient.home_location 是 dialogue exit 的唯一权威 return source**（与 SaveData root 解耦）
- **新游戏 / 正常 dialogue 入退（非 resume 路径）也走此推导**（统一路径，避免 dialogue resume vs 普通 dialogue 双码）
- **ResidentProfile.home_location 必须是静态不变量**（resident-profile.md Locked Constraint #5 + ADR-0006 D-1 owner-internal state；`recipient_left` 信号触发后字段不变）
- **`get_door_spawn_point` 是 ResidentProfile 公开方法**（read-only 推导自 home_location 对应物理场景的门口 trigger zone 中心点）

### D-4: walk_home Dialogue Grace — Signal Hold Protocol

**charter 锁**（time-calendar Rule 5 已写，本 ADR 升级为工程合同）：

walk_home_started 与 dialogue 共存时的拦截路径：

```gdscript
# DayManager priority bus host 内部
func emit_walk_home_started() -> void:
    if SceneManager.is_in_dialogue():   # CR-6: 公开 query 方法，无 _ prefix
        # D-4 grace：信号挂起，等 dialogue_exited 触发再 emit
        _pending_walk_home_started = true
        # in_game_seconds 已被 time-calendar Rule 5 冻结于 86400
        return
    # 正常路径
    priority_bus.emit("walk_home_started", [])

# SceneManager 内部钩子（由 dialogue_exited 信号触发）
func _on_dialogue_exited(letter_id: StringName, completed: bool) -> void:
    if DayManager._pending_walk_home_started:
        DayManager._pending_walk_home_started = false
        DayManager.priority_bus.emit("walk_home_started", [])
        # walk_home cinematic 从 dialogue 退出后自然衔接
```

**唯一性硬契约**：
- **walk_home_started 在 dialogue 中只能挂起，不能丢弃**（Pillar 1 温柔接住）
- **挂起期间 in_game_seconds 保持 86400 冻结**（time-calendar Rule 5 锁；本 ADR 不重新定义）
- **挂起期间 ESC 仍可用**（同 D-2 第 4 项）
- **挂起信号在 dialogue 退出后**立即**emit**（不再走第二次 grace timer；walk_home_cinematic 自身有 0.5s fade-from-black 起步缓冲足够）
- **挂起期间不允许 letter_delivered emit**（time-calendar Rule 5 line 209 锁，本 ADR 重申）

### Key Interfaces

```gdscript
# letter-data 公开 API（新增 resume 入口）
class_name LetterDataSystem extends Node

signal dialogue_resume_required(letter_id: StringName)   # priority bus signal

func _on_state_loaded() -> void:
    # SaveSystem state_loaded priority listener (HIGHEST=0)
    var pending := _scan_pending_dialogue_resume()
    if pending == StringName(""):
        return
    if DayManager.is_residual:
        push_warning("[LetterDataSystem] dialogue resume blocked in residual state")
        return
    _start_dialogue_resume_grace(pending)

# scene-management 公开 API（无新方法；exit_dialogue 行为修订）
class_name SceneManager extends Node

# 修订：exit_dialogue 内部 return source 改为 recipient.home_location 推导
func exit_dialogue(completed: bool) -> void
    # 见 D-3 实现路径

# 内部 helper（dialogue resume 路径专用，不开放）
func _set_walking_scene_snapshot_from_resume(return_location_id: int, spawn_point: Vector2, facing: Vector2) -> void

# resident-profile 公开 API（新增 1 方法）
class_name ResidentProfile extends Node

func get_door_spawn_point(recipient_id: StringName) -> Vector2
    # 推导自 home_location 对应物理场景的门口 trigger zone 中心点
    # read-only；返回 Vector2（GDScript 4.6 value type，按值复制天然隔离 owner）

# scene-management 公开 API（新增 query 方法 — CR-6 audit 修订项）
class_name SceneManager extends Node

func is_in_dialogue() -> bool
    # 公开 query 方法（无 _ prefix），ADR-0006 D-2 read-only 公开 API 模板
    # DayManager 跨 autoload 调用此方法判定是否需要 D-4 walk_home grace hold
    return _current_dialogue_letter_id != StringName("")
```

### Architecture Diagram

```text
                          load_latest() 进入路径
                                      │
              ┌───────────────────────┼───────────────────────────────┐
              │ Phase: deserialize    │                                │
              │                       │                                │
              ▼                       ▼                                ▼
┌─ DayManager ┐  ┌─ SceneManager ─┐  ┌─ LetterDataSystem ──────────┐
│ deserialize │  │ deserialize    │  │ deserialize                 │
│             │  │ (current_scene │  │ (扫 delivered_unread        │
│             │  │  _id 仅 Loc)   │  │  + dialogue_completed=false)│
│             │  │ → location_    │  │ → 记录 pending_resume_id    │
│             │  │   loaded       │  │                              │
└─────────────┘  └────────────────┘  └─────────────┬────────────────┘
                                                    │
                                       state_loaded │
                                                    ▼
                              ┌─────────────────────────────────┐
                              │ if is_residual: 跳过 (D-2 §6)   │
                              │ else: grace timer 2.0s 启动     │
                              │      _input_lock = true         │
                              └────────────┬────────────────────┘
                                           │ grace_seconds 后
                                           ▼
                              ┌──────────────────────────────────┐
                              │ recipient = ResidentProfile.get( │
                              │   letter.recipient_id)           │
                              │ snapshot.return_loc =            │
                              │   recipient.home_location (D-3) │
                              │ snapshot.spawn = get_door_spawn  │
                              │ SceneManager.transition_to(      │
                              │   letter.dialogue_scene_path,    │
                              │   FADE_DISSOLVE)                 │
                              └────────────┬─────────────────────┘
                                           │
                                fade + load │
                                           ▼
                              ┌──────────────────────────────────┐
                              │ SceneManager.transition_completed│
                              │ (plain signal — t=0 anchor D-2) │
                              │ → DialogueScene._ready() 就位    │
                              │ → emit dialogue_entered(letter)  │
                              │ → emit dialogue_resume_required( │
                              │     letter_id)                   │
                              └──────────────────────────────────┘

Walk-home grace (D-4):

  in_game_seconds → 86400
        │
        ▼
  if SceneManager._is_in_dialogue():
       _pending_walk_home_started = true (HOLD)
  else:
       priority_bus.emit("walk_home_started")

  Later: dialogue_exited emit
        │
        ▼
  if _pending_walk_home_started:
       priority_bus.emit("walk_home_started") (RELEASE)
```

## Alternatives Considered

### Alternative A: 双重表达 — return_to_location_id 进 root（GDD 当前镜像隐含）

- **Description**: 保留 scene-management.md Rule 7 D6 `SceneManagerSaveData.return_to_location_id: int = -1` 字段；load 后 SceneManager 检测 current_scene_id 是 dialogue path 且 return != -1 → 重入 dialogue。letter-data state（delivered_unread）+ SaveData carve 二者并存。
- **Pros**: 不抨已 APPROVED 的 GDD（scene-management Rule 7 不动）；GDD 当前镜像直接接受；无 propagate-design-change 涟漪
- **Cons**:
  1. 二重真相 → letter-data state 与 SaveData.scene_manager.return_to_location_id 必须同步漂移；任一漂移玩家都看到错误（letter 已 delivered 但 location 还指 dialogue → load 后强进对话；letter 仍 delivered_unread 但 return=-1 → load 后玩家在错误地点错过 dialogue）
  2. ADR-0006 D-1 + ADR-0008 D-6 已锁 WalkingSceneSnapshot autoload-held 不进 root；保留 return_to_location_id 部分指针上档**与 D-1/D-6 carve-out 精神不一致**
  3. dialogue path 装进 SaveData root 的 `current_scene_id: Variant` → 类型检验 lint 表达不出来（Variant 不在 ADR-0007 R-LINT 范围）；保留 Variant 让未来类型不安全 PR 有可乘之机
  4. 同步不变量需 lint 校验：「return_to_location_id != -1 严格当且仅当 letter 处于 delivered_unread」——这条 lint 规则跨 owner 边界（SceneManager.scene_manager_save_data + LetterDataSystem.letter_data），grep 实现复杂度高
- **Rejection Reason**: 二重真相代价大于 GDD propagate-design-change 代价；scene-management Rule 7 D6 是设计文档（可由 designer 在 PR 中改），不是工程契约；本 ADR 是工程契约层面的"单一真相"承诺

### Alternative C: 混合 — letter-data sub-Resource 加 `delivery_walking_location: int` 字段

- **Description**: SaveData root 不存 dialogue carve（同 B）；letter-data sub-Resource runtime state 5 元组扩为 6 元组 `(state, delivered_on_day, delivered_at_timestamp, read_by_player, dialogue_completed, delivery_walking_location)`；delivered_unread 期间 walking_location 有值，转 delivered 后清 -1
- **Pros**: dialogue path 不进 root（同 B）；return location 来源明确不依赖跨系统推导；ADR-0006 D-1 carve-out 不被破坏
- **Cons**:
  1. **letter-data § 5c 5 元组 schema 已 APPROVED**；扩为 6 元组触发 letter-data CURRENT_VERSION 推 +1 + 配套 migrator + alias 重新校验——对一个 dialogue carve 的工程问题做出 letter-data schema 推进的代价不成比例
  2. delivery_walking_location 是空间数据（LocationID）装进信件状态（叙事数据）容器——**职责越界**；letter 不应记录"我在哪里被送出"，那是 SceneManager 的事
  3. 推导式（recipient.home_location）vs 显式存档式（delivery_walking_location）：推导式 = 单一真相；显式存档式 = 数据冗余（recipient.home_location 已是真相，再存一份 delivery 时点的 walking_location 等于双码同步）
  4. recipient 推导 vs delivery 时点 walking 推导：唯一真实差异 = 「玩家敲门时是否站在 recipient.home」——按 scene-management Rule 4 锁，玩家只能在 recipient 家门口的 trigger zone 触发 dialogue，所以两者**永远等价**（敲门即在 recipient.home）
- **Rejection Reason**: 6 元组扩展抨击 letter-data schema；信件状态不应混入空间数据；推导式与显式存档式在敲门 trigger 锁下等价，故选成本更低的推导式

### Alternative D: 全黑盒重现 — 不持久化 dialogue 状态，load 后回到 dialogue 入口前

- **Description**: SaveData 既不存 dialogue path 也不存 delivered_unread；load 后玩家回到 dialogue 入口前的 walking 场景；玩家需重新走到 recipient 门口、重新敲门、重新触发 dialogue
- **Pros**: SaveData schema 最简；无任何 carve-out 概念；letter-data 5 元组不变
- **Cons**:
  1. **直接违反 Pillar 5「家会记住」**：玩家关游戏前送到一半的对话，下次开档会被强制重做；"家忘了我上次告别到一半"
  2. letter-data L425 Edge Case 已 APPROVED：delivered_unread 必须 carry 跨 load——本 alternative 等于把 letter-data Edge L425 反向修订
  3. 用户研究：玩家中途存档 → 第二天回来发现要重新走到那扇门 + 再敲一次 → "我上次的告别白说了" → Pillar 1 温柔接住失败
- **Rejection Reason**: 与 Pillar 5 + Pillar 1 双重违反；letter-data Edge L425 的反向修订成本远高于本 ADR 的 propagate-design-change

## Consequences

### Positive

- **单一真相**：letter-data state 是 dialogue resume 的唯一权威源；SaveData root 不存 dialogue path → schema 更简洁，类型更严（current_scene_id 从 Variant 变 int）
- **gdd-cross-review WARN-A 收口**：t=0 锚定 transition_completed 解决 dialogue scene `_ready()` 之前信号触发的 race condition
- **ADR-0006 D-1 / ADR-0008 D-6 carve-out 一致**：WalkingSceneSnapshot autoload-held 不进 root 的精神延伸到 dialogue path 也不进 root
- **5 TR 收口**：letter-data-014（resume 信号 + 2.0±0.1s 延迟）+ letter-data-018（dialogue_scene_path 懒加载）+ scene-management-010（resume load 路径）+ scene-management-017（dialogue_scene_path 字符串懒加载）+ time-calendar-018（dialogue grace + walk-home 延后）
- **Pillar 5 强化**：玩家关游戏前敲门到一半 → load 后看到「镜头渐亮 → 站在门口 → 敲门声 + 对话渐进」的完整重现仪式（grace 2.0s 给玩家心理切换缓冲）
- **统一 dialogue exit 路径**：新游戏 / 正常 dialogue 入退 / dialogue resume 三场景共用同一 exit_dialogue 实现（recipient.home_location 推导），减少代码分支

### Negative

- **scene-management.md Rule 7 D6 必须 propagate-design-change**：删 `return_to_location_id` 字段 + Rule 4 末段「D6 return_to_location_id 字段直接装下」描述同步修订 + 触发 SceneManagerSaveData CURRENT_VERSION 推 +1 + migrator
- **letter-data Edge L425 文案修订**：把 t=0 基准从「load 完成 2.0±0.1s 后」改为「SceneManager.transition_completed 后立即触发 dialogue_resume_required（grace 2.0s 已在 transition 之前完成）」
- **首次实施需 v1→v2 migrator**：MVP 期 CURRENT_VERSION 从 1 推到 2，按 ADR-0004 D-4 M-1 写纯函数 + idempotent migrator + BLOCKING test_migrator_idempotent.gd
- **resident-profile 新增公开方法 `get_door_spawn_point(recipient_id) -> Vector2`**：跨 GDD API 增量；resident-profile.md sprint 需加 1 条 AC

### Risks

- **R-1（HIGH）：grace timer 启动到 transition_completed 期间玩家按 ESC 的 UX 边界未明**
  - **Mitigation**: D-2 第 4 项已锁 ESC 仍可用；玩家 ESC → resume 取消 → 玩家选 [继续游戏] 时 dialogue resume 路径**完全重启**（重新 grace 2.0s 倒计时），不"半状态续播"；test_dialogue_resume_esc_cancel.gd 验证

- **R-2（MEDIUM）：recipient 已 leave（ResidentProfile 触发 recipient_left）时 letter 仍处 delivered_unread 的语义边界**
  - **Mitigation**: letter-data § Edge L426 已锁 recipient_left → letter 转 unreachable（不再 delivered_unread）；本 ADR D-2 grace 路径只对 delivered_unread 触发，unreachable 不触发 → R-2 路径不存在；test_recipient_left_no_resume.gd 验证

- **R-3（MEDIUM）：grace 2.0s 期间 SaveSystem 可能再次触发 day_ended（极端边界）**
  - **Mitigation**: load_latest 路径不会触发 day_ended（save-load Rule 1 启动期 4 步自检不调 priority bus）；grace 2.0s 在 load 完成后才启动 → SaveSystem 已回到 IDLE 状态；ADR-0001 R-1 单实例守门保证 SaveSystem 不重复 saving

- **R-4（LOW）：dialogue path 资源懒加载在 grace 末段才开始 → transition_completed 延迟过长（> 1s）**
  - **Mitigation**: dialogue 场景 .tscn 文件 < 50 KB（letter-data § Schema 锁，避免 .tres 内嵌）；Steam Deck NVMe 加载 < 100ms；transition_completed 延迟 < 0.6s fade + 0.1s load = 0.7s，远低于玩家可感知阈值（1.5s）；BLOCKING perf test_dialogue_resume_transition_p95.gd 验证

- **R-5（LOW）：v1→v2 migrator 在 MVP CURRENT_VERSION=1 期间是否需要立即实施**
  - **Mitigation**: 本 ADR Accepted 后立即触发 propagate-design-change 在 scene-management.md 修订；migrator 在第一次 schema-break PR（即本 ADR 实施 PR）一次性写好；MVP 期 CURRENT_VERSION 直接落地 = 2，不存在 v1 存档（在 production 之前 schema 推进），故 migrator 仅作 future-proof 防御 + 单元测试存在

- **R-6（MEDIUM）：v1 schema 类被误删 → MVP 期之外的旧存档加载失败**（godot-specialist audit 增补，CR-1 关联）
  - **Mitigation**: `src/core/save/legacy/scene_manager_save_data_v1.gd` 必须永久保留（即使 MVP 期无 v1 存档），文件加 godot-specialist code review checklist：grep `class_name SceneManagerSaveDataV1` 必须命中；删除该文件需新 ADR 显式 supersede；CI lint R-LINT-CI-LEGACY-001（待 ADR-0007 D-2 微修订注册）守门

- **R-7（MEDIUM）：`SceneTree.create_timer()` 默认参数与 ESC pause 语义冲突**（godot-specialist audit 增补，CR-3 关联）
  - **Mitigation**: D-2 第 3 项已显式锁 timer 4 个参数（`process_always=true, process_in_physics=false, ignore_time_scale=true`）；BLOCKING `test_dialogue_resume_grace_timer_pause_independence.gd` 验证 timer 不受 `get_tree().paused = true` 影响；ESC 触发 grace 重启路径由调用方主动 await 中断 + 重新 create_timer 实现，不依赖 timer pause/resume 行为

- **R-8（MEDIUM）：`_input_block_layer` CanvasLayer layer 数值与 ESC menu / dialogue UI 层级冲突**（godot-specialist audit 增补，CR-4 关联）
  - **Mitigation**: D-2 第 5 项已锁 layer 数值（_input_block_layer=190 < ESC menu=200 < dialogue UI 由 dialogue 实施 sprint 决定）；scene-management 实施 epic 加 BLOCKING test `test_input_block_layer_below_esc.gd`：断言 `_input_block_layer.layer < _esc_menu.layer`；ADR-0007 D-2 grep CanvasLayer.layer = 190 整库唯一出现位置（防漂移）

- **R-9（MEDIUM）：`is_in_dialogue()` 跨 autoload polling 漂移（CR-6 关联）**（godot-specialist audit 增补）
  - **Mitigation**: D-4 路径明确 DayManager 在 `emit_walk_home_started()` **唯一入口**调用 `SceneManager.is_in_dialogue()`，**不**轮询；`_current_dialogue_letter_id` 状态机由 SceneManager 自身在 `transition_to(dialogue_path) / exit_dialogue()` 唯一两点写；godot-specialist code review grep `is_in_dialogue\(\)` 调用方仅 DayManager.emit_walk_home_started 内部（防其它系统借用）；BLOCKING `test_is_in_dialogue_no_polling.gd` 验证

## GDD Requirements Addressed

| GDD System | TR-ID | Requirement | How This ADR Addresses It |
|---|---|---|---|
| letter-data-system.md | TR-letter-data-014 | dialogue_resume_required 信号 + 2.0±0.1s 延迟 | D-2 锁 t=0 = transition_completed + grace 2.0s（letter-data Knob L499）；BLOCKING test_dialogue_resume_grace_t0_anchor 验证 |
| letter-data-system.md | TR-letter-data-018 | dialogue_scene_path 字符串懒加载 | D-1 删 return_to_location_id 后 dialogue_scene_path 永远不入档；D-2 触发路径**仅在** grace 末段才 load dialogue scene .tscn（懒加载）；BLOCKING test 验证 dialogue path 在 deserialize 期间不被 load |
| scene-management.md | TR-scene-management-010 | dialogue_resume_required load 路径 | D-2 锁工程入口路径：deserialize → state_loaded → grace → transition_to(dialogue_scene_path) → transition_completed → dialogue_resume_required；BLOCKING test_dialogue_resume_load_path 验证 |
| scene-management.md | TR-scene-management-017 | dialogue_scene_path 字符串懒加载 | 同 TR-letter-data-018；scene-management 视角的镜像 TR |
| time-calendar.md | TR-time-calendar-018 | dialogue grace + walk-home 延后 | D-4 锁 walk_home_started 在 dialogue 中 hold + dialogue_exited 后 release；BLOCKING test_walk_home_dialogue_grace 验证；time-calendar Rule 5 in_game_seconds 86400 冻结由 time-calendar 自身锁 |

## Performance Implications

- **CPU**: dialogue resume 路径整体 ≤ 0.5 ms（grace timer 不占 CPU；transition + recipient lookup + snapshot 写入 < 0.5 ms）；不在 day_ended 帧序内（load 路径独立帧）
- **Memory**: 删除 `return_to_location_id` 字段释放 8 字节 / SaveData；recipient.home_location 推导路径不分配（已存在 ResidentProfile 内）
- **Load Time**: dialogue path 懒加载 → load_latest 自身耗时减少（不再在 deserialize 期间 load dialogue .tscn）；grace 2.0s 是 UX 设计预算非工程预算
- **Network**: N/A（单机叙事走路游戏）

## Migration Plan

1. **本 ADR Accepted 之后**：用 `/propagate-design-change ADR-0009` 扫描并更新：
   - `design/gdd/scene-management.md` Rule 7 D6 删 `return_to_location_id` 字段 + Rule 4 末段同步修订（去掉「D6 return_to_location_id 字段直接装下」一句）
   - `design/gdd/letter-data-system.md` Edge L425 修订 t=0 基准 + Knob L499 注释「应用于 transition_completed 之前的 grace 段」
   - `design/gdd/save-load.md` § Schema 表更新 SceneManagerSaveData v2（CURRENT_VERSION 推 +1）
2. **写 v1→v2 migrator**：`src/core/save/migrators/scene_manager_v1_to_v2.gd`（per ADR-0004 D-4 M-1 纯函数 + idempotent）
3. **resident-profile.md sprint 加 AC**：`AC-resident-profile-NN: get_door_spawn_point(recipient_id) -> Vector2 推导自 home_location 对应物理场景 trigger zone 中心点；BLOCKING unit test`
4. **letter-data 实施 epic 加 stories**：(1) `_pending_dialogue_resume_letter_id` 状态 + scan_pending_dialogue_resume；(2) grace timer + transition_to 触发；(3) is_residual 拦截
5. **scene-management 实施 epic 加 stories**：(1) exit_dialogue 改为 recipient.home_location 推导路径；(2) `_set_walking_scene_snapshot_from_resume` helper；(3) `_is_in_dialogue` query
6. **time-calendar 实施 epic 加 stories**：(1) `_pending_walk_home_started` 挂起 + dialogue_exited release；(2) walk_home_started emit 守门（dialogue 中 hold）
7. **`tests/unit/dialogue/`** 5 BLOCKING test 加入 sprint：见 Engine Compatibility Verification Required

## Validation Criteria

- **V-1**：`tests/unit/dialogue/test_dialogue_resume_load_path.gd`：fixture（delivered_unread + dialogue_completed=false）→ load_latest → grace 2.0s ± 0.1s → dialogue_resume_required 信号触发恰好 1 次；t=0 anchor = transition_completed
- **V-2**：`tests/unit/dialogue/test_dialogue_resume_grace_t0_anchor.gd`：grace timer 完成后立刻 transition_to → transition_completed 后 dialogue_resume_required 触发；不绑「load 完成」（gdd-cross-review WARN-A 修订项验证）
- **V-3**：`tests/unit/dialogue/test_dialogue_exit_recipient_home_derive.gd`：dialogue exit 时 WalkingSceneSnapshot.return_location_id == ResidentProfile.get(letter.recipient_id).home_location
- **V-4**：`tests/unit/dialogue/test_walk_home_dialogue_grace.gd`：in_game_seconds → 86400 时玩家 _is_in_dialogue=true → walk_home_started 挂起；dialogue_exited 后 walk_home_started 触发恰好 1 次；in_game_seconds 保持 86400 直至 walk_home cinematic 结束
- **V-5**：`tests/unit/dialogue/test_residual_no_dialogue_resume.gd`：is_residual=true 时 load 含 delivered_unread → dialogue_resume_required **不触发**（ADR-0008 D-5 边界）；push_warning emit 1 次
- **V-6**：`godot-specialist` code review checklist：
  - grep `return_to_location_id` 整库 0 次（D-1 删字段后）
  - grep `current_scene_id: Variant` 整库 0 次（D-1 类型收紧后）
  - grep `dialogue_scene_path` 仅在 letter-data + dialogue 实施代码出现，**不**在 SaveData / migrator 出现（懒加载锁）
  - grep `\.deserialize\(.*\)` 调用方仅 SaveSystem 内部（ADR-0006 D-3 锁，本 ADR 复用）
  - dialogue resume 路径必须含 `if DayManager.is_residual: return` 守门（ADR-0008 D-5 边界）
- **V-7**：架构 review 复跑显示 5 TR 状态从 GAP → COVERED（letter-data-014/018 + scene-management-010/017 + time-calendar-018）；预期覆盖率 52.9% → ~58.4%（+5.5 pp）

## Related Decisions

- **ADR-0001 Save-Load End-to-End Performance Budget**（间接 — dialogue resume 路径在 load_latest 帧内，不占 day_ended 帧序预算）
- **ADR-0003 Priority Listener Bus Pattern**（前置 — `dialogue_entered` / `dialogue_exited` / `dialogue_resume_required` / `walk_home_started` 四信号走 priority bus）
- **ADR-0004 Save Schema Charter — Typed Resource Root + Dual-Anchor Version + 5-Step Alias**（前置 — 本 ADR D-1 触发 SceneManagerSaveData CURRENT_VERSION 推 +1 + v1→v2 migrator，遵循 ADR-0004 D-2 双锚 + D-4 M-1 纯函数 idempotent migrator）
- **ADR-0006 State Ownership Charter — Single Writer + Read-Only Public API + Residual Write-Deny**（前置 — WalkingSceneSnapshot autoload-held 是本 ADR D-3 推导路径的 owner-internal state；resident-profile.home_location 静态字段是本 ADR D-3 唯一权威源）
- **ADR-0008 Determinism Charter**（前置 — D-5 residual freeze 边界是本 ADR D-2 第 6 项 is_residual 拦截的语义来源）
- **未来 State Machine Charter ADR**（被本 ADR enable — dialogue / walking 二分 carve-out + 入退仪式契约是 state machine ADR 的前置）
- **未来 Letter Delivery & Dialogue GDD**（被本 ADR enable — dialogue 场景内分支选择 / UI / 推进基于本 ADR 的 lifecycle 锁）
- **letter-data-system.md** § Edge L425 + Knob L499（主受影响 GDD）
- **scene-management.md** Rule 4 + Rule 7 D6（主受影响 GDD — propagate-design-change 必修订）
- **time-calendar.md** Rule 5 dialogue grace（关联 — D-4 walk_home grace 与之协同）
- **resident-profile.md** Locked Constraint #5 home_location（关联 — D-3 唯一权威源）
- **save-load.md** Rule 8.4 reload-only-static（关联 — WalkingSceneSnapshot 跨锁）
- **gdd-cross-review-2026-05-16-v2.md** WARN-A（修订项收口）


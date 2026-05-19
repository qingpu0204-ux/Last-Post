# Scene Management（场景管理系统）

> **Status**: In Design
> **Author**: 用户 + game-designer + godot-specialist (planned spawns)
> **Last Updated**: 2026-05-16
> **Implements Pillar**: 1（温柔保护 — 场景切换不卡顿、不焦虑、ESC 永远可用）+ 2（这镇子的记忆住在我心里 — 场景是世界本身，不是关卡）
> **Layer**: Core | **Priority**: MVP | **Effort**: M

> **Quick reference** — Layer: `Core` · Priority: `MVP` · Key deps: `Save/Load (轻微循环 — 本 GDD 提交 provisional contract), Time & Calendar (walk-home / residual / between_days)` · Downstream: `Trigger, Letter Delivery & Dialogue, 2D Camera, Path Events, Lighting, Audio, Player Controller`

> **Locked design constraints**（来自 letter-data + time-calendar Approved GDD）:
> - `dialogue_scene_path: String`（res://scenes/dialogue/letter_*.tscn）懒加载（letter-data § Schema）
> - `dialogue_resume_required(letter_id)` 信号 → SaveSystem 协调重入对话场景（letter-data § Edge Case 388）
> - walk-home cinematic 终点是家门口 trigger zone，不是引擎瞬移（time-calendar Rule 5 line 202）
> - DayLifecycle 物理场景集：at_home_morning / in_town_active / at_home_late_night / between_days 必须由本系统提供
> - Season.residual 起始场景由本 GDD 决定（time-calendar Rule 7 line 285 — D5 待定）
> - dialogue grace + ESC overlay 层级支持（time-calendar Rule 5 line 206）
> - between_days → at_home_morning 自动 fade 过渡（time-calendar Transitions line 519）

---

## Overview

`Scene Management（场景管理系统）` 是《末班邮差》12-15 个游玩地点（家、邮局、山顶、河边、各居民门口）+ 20+ 封信对应 dialogue 场景的运行时**装载与过渡基础设施**。它由一个 Godot autoload `SceneManager` 提供，对内通过 `change_scene_to_packed()` 完成场景切换、维护一个跨场景持久化的 `WalkingSceneSnapshot` 暂存运行态、以 `LocationID` 枚举给所有下游一个稳定的逻辑命名空间（dialogue 场景保留 letter-data 锁定的路径串）；对外通过 `transition_to(location, style, payload)` API 提供 5 种语义化过渡（FADE_BLACK 镇内切换、FADE_DISSOLVE 进出对话、FADE_HOLD_BLACK between_days 隔日、CINEMATIC walk-home 步行剪影、INSTANT debug），并以 `register_priority_listener` priority bus 与 DayManager 同款架构发布跨场景信号（dialogue_entered / dialogue_exited / residual_state_entered / location_loaded / scene_changed / transition_started / transition_completed）。它**不**承担 Lighting / Audio / Path Events / Weather 的具体表现职责，只**发信号**让这些下游各自反应；它**也不**做对话内的分支选择（属于 Letter Delivery & Dialogue），只承担"敲门进 / 出对方家中"的物质切换。设计目标是**让玩家几乎察觉不到它的存在，却把"我去到了别人家中"和"这一段路走完了"的物质感稳定地交付出来**。

## Player Fantasy

> Pillar 对接：Pillar 1（温柔保护） — 场景过渡永不焦虑、ESC 永远可用、长 session 不崩溃；Pillar 2（这镇子的记忆住在我心里） — 每个地点是独立的空间记忆而非"关卡"。

场景管理系统是 **基础设施**，玩家不直接与它互动。但他们会**间接**感受到三种节奏：

1. **"这一段路走完了" 的呼吸节拍** —— 镇内角落切换的 0.4s FADE_BLACK 黑场不是 loading，是叙事的句号。它与 Spiritfarer / Unpacking 的过渡节奏同款，把"走"切成有节律的章节。
2. **"我去到了别人家中" 的物质切换** —— 敲门时的 0.6s FADE_DISSOLVE 镇子"溶解"，对方家中"显形"。退出时反向。这是仪式感而非延迟。每个居民的家是独立的空间记忆。
3. **"这一天结束了 / 这一天开始了" 的过渡** —— 24:00 的 walk-home 步行剪影 2s（迪发果带你回家） + between_days 的 1.0s FADE_HOLD_BLACK 隔日睡眠。被温柔接住的具体形态。

> 玩家**不会想到**"我用了一个 SceneManager"。他们只会感觉**这个游戏从一个空间到另一个空间从不卡顿、从不焦虑、从不让我等待、也从不让我撞墙**。这种"无形的稳"本身是 Pillar 1 在场景层的实现。

## Detailed Design

### Core Rules

#### Rule 1 — SceneManager Identity（autoload 单例契约）

- SceneManager 是 Godot autoload，类名 `SceneManager`
- 全局唯一实例，生命周期 = 应用生命周期
- 所有跨场景状态、信号、API 入口都从此单例发出
- **autoload 加载顺序约束**：DayManager 必须早于 SceneManager（time-calendar Rule 8 锁），SceneManager 必须早于其他 Core / Feature 系统（Trigger / Letter Delivery / Path Events 全部依赖 SceneManager 的 priority listener API）
- **设计理由**：与 DayManager 同款 autoload 单例模式 —— 跨场景稳定的全局服务必须脱离场景树（D1 锁定方案 A 的根本要求）

#### Rule 2 — LocationID Namespace（场景命名空间，D2 锁定）

- `enum LocationID { POST_OFFICE, FAMILY_HOME, MOUNTAIN_TOP, RIVER_BANK, LI_HOUSE_DOOR, ... }`（具体 enum 值由 Resident Profile + Route Planning GDD 联合决定全集，**本 GDD 不枚举**）
- `LOCATION_PATHS: Dictionary[LocationID → res:// path]` 由 SceneManager 持有，受控字典进 entities.yaml registry
- **walking 场景**用 LocationID 引用；**dialogue 场景**保留 letter-data 的 `dialogue_scene_path: String` 路径串 —— walking vs dialogue 命名空间二分
- **enum int 值锁定后永不复用**：删除地点 → 标记 `DEPRECATED_*`，不复用 int 值（与 letter-data MIN_SUPPORTED_VERSION 同款语义，旧存档兼容保障）
- **新增地点流程**：(1) enum 末尾追加 (2) LOCATION_PATHS 表追加 → 旧存档零迁移
- **设计理由**：跨 GDD 一致性 —— letter-data 用 EFFECT_PRIORITY enum / time-calendar 用 DayPhase / Season / ListenerPriority enum，本项目 cross-system 引用统一走 typed enum 模式

#### Rule 3 — Scene Switch API（D1 + D3 锁定）

- 唯一切换入口：`SceneManager.transition_to(location: Variant, style: TransitionStyle, payload: Dictionary = {}) -> Signal`
  - `location: Variant` —— int (LocationID) for walking OR String (dialogue path) for dialogue
  - `style: TransitionStyle` —— enum `{ FADE_BLACK, FADE_DISSOLVE, FADE_HOLD_BLACK, INSTANT, CINEMATIC }`
  - `payload: Dictionary` —— 仅 CINEMATIC 使用（含 `cinematic_scene: PackedScene` + `duration: float`）
  - 返回 `transition_completed` signal，调用方 `await` 拿完成时机
- 内部走 `get_tree().change_scene_to_packed()` 销毁旧场景树
- fade 由 SceneManager 自有的 autoload CanvasLayer `_fade_layer` 提供（场景切换时 fade 必须存活），层级 = `CanvasLayer.layer = 100`
- **TransitionStyle 受控字典**进 entities.yaml registry（受控字典治理同 LOCATION_PATHS）

| Style | 时长（默认） | 视觉 | 调用场景 |
|---|---|---|---|
| `FADE_BLACK` | 0.4s out + 0.4s in | 黑场 in/out | 镇内角落切换 |
| `FADE_DISSOLVE` | 0.6s | cross-fade | dialogue 进 / 出 |
| `FADE_HOLD_BLACK` | 0.6s + hold + 0.6s（hold = Tuning Knob `between_days_hold_seconds`，默认 1.0s；受控值，调用方不传 payload） | 黑场 + 持续 + 起 | between_days |
| `INSTANT` | 0s | 直切 | dev / debug |
| `CINEMATIC` | 0.6s + payload.duration + 0.6s | 3 段式，中间播 payload | walk-home（duration=2.0s） |

- **ESC menu 是独立 autoload CanvasLayer**，层级 `layer = 200`（在 `_fade_layer` 之上）—— 保证 fade / cinematic 期间 ESC 永远可用（time-calendar Rule 5 line 206 镜像）

#### Rule 4 — Dialogue Scene Lifecycle（D4 锁定 — Replace 模式）

- 进 dialogue：`SceneManager.transition_to(letter.dialogue_scene_path, FADE_DISSOLVE)`
  - 进入前快照 `WalkingSceneSnapshot`（autoload 持有，**不进磁盘 save**）：
    - `return_location_id: LocationID` = 当前 walking LocationID
    - `return_spawn_point: Vector2` = 玩家当前坐标（敲门时的门口位置）
    - `return_facing: Vector2` = 玩家朝向单位向量
    - `ambient_state_snapshot: Dictionary` = 留给 Path Events / Weather / Lighting 各下游 GDD 自填（本 GDD 不规定字段）
  - 发 `dialogue_entered(letter_id)` 信号（priority listener bus，letter-data HIGHEST 优先反应）
- 退 dialogue：调用方（Letter Delivery）调 `SceneManager.exit_dialogue(completed: bool)`
  - 内部走 `transition_to(snapshot.return_location_id, FADE_DISSOLVE)`
  - 加载完毕后将玩家放在 `snapshot.return_spawn_point`，朝向 `snapshot.return_facing`
  - 发 `dialogue_exited(letter_id, completed)` 信号
- **dialogue 场景内的分支选择 / UI / 对话推进** 属于 Letter Delivery & Dialogue GDD —— 本系统不介入
- **设计理由**：D4 锁定的"敲门 → 镜头溶解 → 进对方家中 → 退出 → 镜头溶解 → 回到门口"仪式节奏；letter-data dialogue_resume_required 协议在此 lifecycle 下实现简洁（见 ADR-0009 D-3：dialogue exit return location 由 `ResidentProfile.get(letter.recipient_id).home_location` 推导，**不**进 SaveData root）

#### Rule 5 — Day Lifecycle 场景集（与 time-calendar 锁定的 DayLifecycle 7 状态对接）

| DayLifecycle State | 物理场景 | LocationID | 进入触发 |
|---|---|---|---|
| `pre_day` | FAMILY_HOME 床 | FAMILY_HOME | between_days fade-in 完成 |
| `at_home_morning` | FAMILY_HOME 客厅 | FAMILY_HOME | 玩家从床起 |
| `in_town_active` | 任意 walking LocationID | 各地 | 玩家点 [出门] / day_started 后由 Trigger 决定 |
| `in_town_late_night_warning` | 任意 walking LocationID | 各地 | 22:00 hour_tick 触发（不切场景，仅 ambient overlay） |
| `walk_home_transition` | CINEMATIC payload | — | in_game_seconds ≥ 86400 |
| `at_home_late_night` | FAMILY_HOME 桌前 | FAMILY_HOME | walk_home_completed 信号 OR 玩家自然走回家 |
| `writing_journal` | FAMILY_HOME 桌前（同上）| FAMILY_HOME | day_ended 信号；不切场景，UI overlay |
| `between_days` | FAMILY_HOME（黑屏覆盖）| FAMILY_HOME | 独白完成 + save 完成；FADE_HOLD_BLACK 1.0s |

- **scene_changed 由 SceneManager 主动发**；DayLifecycle state 变更由 DayManager 主动发 —— **两者不互相驱动**，由 GameOrchestrator（未来 Vertical Slice 引入或留 Open Question）协调
- **设计理由**：time-calendar D4 锁定 day_started / day_ended 由玩家动作触发（出门 / 写日志），SceneManager 不抢 DayManager 的状态机职责，只提供物理场景

#### Rule 6 — Season.residual 起始场景（D5 锁定）

- 入口路径 1：玩家 ending cinematic 末点 [走进余烬] → SceneManager.transition_to(`FAMILY_HOME`, FADE_HOLD_BLACK) + 设 `residual_overlay_active = true`（hold 时长由 Tuning Knob `between_days_hold_seconds` 受控，调用方不传 payload —— R1 锁定）
- 入口路径 2：主菜单 [重启余烬]（仅 saved.is_residual=true 显示） → load saved → SceneManager.transition_to(`FAMILY_HOME`, FADE_HOLD_BLACK) + `residual_overlay_active = true`（**不重看 ending**，time-calendar Rule 6 line 250 锁）
- 入口路径 3：主菜单 [继续观看 ending] → ending cinematic 末按钮 → 路径 1
- spawn_point = `FAMILY_HOME` 内 `ResidualSpawnPoint` 节点（书桌前），facing = 朝窗外
- 进入后**立刻**发 `residual_state_entered(LocationID.FAMILY_HOME)` 信号（priority bus，letter-data HIGHEST 优先 — S4 写保护启用必须最早）
- 控制权立刻恢复，玩家可走出门 → 进入空镇变体（同 LocationID，但 SceneManager 看 `residual_overlay_active==true` 自动让镇子居民门 trigger disable + 不发 dialogue_entered）
- **本 GDD 只发信号，不规定 lighting / audio / UI 的 overlay 视觉**（由 Lighting / Audio / Journal Book UI 各自下游 GDD 实现）

#### Rule 7 — Save / Load Serialization（D6 锁定 — v2 schema per ADR-0009 D-1）

```gdscript
class_name SceneManagerSaveData extends Resource

const MIN_SUPPORTED_VERSION: int = 1
const CURRENT_VERSION: int = 2   # ADR-0009 D-1: v1→v2 删 return_to_location_id + current_scene_id 收紧为 int

@export var version: int = CURRENT_VERSION
@export var current_scene_id: int = LocationID.FAMILY_HOME    # 仅 LocationID enum（ADR-0009 D-1：dialogue path 不进 root）
@export var spawn_point: Vector2 = Vector2.ZERO
@export var facing: Vector2 = Vector2.DOWN
# DELETED in v2 (ADR-0009 D-1): return_to_location_id —— B 路线单一真相 = letter-data delivered_unread state
```

- API：`SceneManager.serialize() -> SceneManagerSaveData` / `SceneManager.deserialize(data: SceneManagerSaveData) -> void`
- 序列化时机：Save System day_ended priority listener (LOWEST=999) 调用 serialize()
- save-load.md 须将本 schema 列入其 § Schema 表，并写入 SaveData root 的 `scene_manager:` 子键（与 time-calendar `time_calendar:` 子键命名规范一致）
- 序列化预算 ≤ 0.5 ms
- version 字段配 MIN_SUPPORTED_VERSION 常量（grep 监控锚点）
- **v1 schema 保留**：`class_name SceneManagerSaveDataV1` 在 `src/core/save/legacy/` 永久保留（ADR-0009 D-1 + R-6）；`migrate_v1_to_v2` 静态函数走 ADR-0004 D-4 M-1 纯函数 + idempotent dispatcher 协议
- **dialogue resume 协议工程入口**：load 后 LetterDataSystem.deserialize 检测 `delivered_unread + dialogue_completed=false` → grace 2.0s（letter-data Knob L499，ADR-0009 D-2 第 3 项 timer 参数锁）→ SceneManager.transition_to(letter.dialogue_scene_path, FADE_DISSOLVE) → transition_completed 后 emit dialogue_resume_required(letter_id)（t=0 anchor = transition_completed，**不**绑「load 完成」—— ADR-0009 D-2 + gdd-cross-review WARN-A 修订）
- **dialogue exit return location**：从 `ResidentProfile.get(letter.recipient_id).home_location` 推导（ADR-0009 D-3）；WalkingSceneSnapshot.return_location_id 由 SceneManager 在 transition 期间写入；**不**依赖 SaveData root

#### Rule 8 — Frame Order Contract（信号帧序，D7 锁定 priority API）

```
frame N:
    SceneManager.transition_to(target, style, payload)
        → emit transition_started(style)         [plain signal]
        → fade_out tween 启动
        → ... fade out 完成 ...
    frame N+K:
        → call get_tree().change_scene_to_packed(target_packed)
        → 旧场景销毁、新场景加载完毕
        → if target is int (LocationID, walking 切换):
            → emit location_loaded(target)           [priority bus]
                call priority_listeners["location_loaded"][HIGHEST=0]   # Path Events 当日激活
                call priority_listeners["location_loaded"][NORMAL=100]  # Trigger / Audio / Lighting
                call priority_listeners["location_loaded"][LOWEST=999]  # （无默认订阅者）
        → if target is String (dialogue_scene_path, dialogue 切换):
            → emit dialogue_entered(letter_id)   [priority bus]
                call priority_listeners["dialogue_entered"][HIGHEST=0]   # letter-data 状态变更
                call priority_listeners["dialogue_entered"][NORMAL]      # Audio / Lighting
        → fade_in tween 启动
        → ... fade in 完成 ...
        → emit transition_completed()            [plain signal]
        → emit scene_changed(from, to, style)    [plain signal]
```

- **`location_loaded` 与 `dialogue_entered` 互斥发射（B1 锁定）**：walking 切换路径只发 location_loaded；dialogue 切换路径只发 dialogue_entered。避免 Path Events HIGHEST 监听者在 dialogue 进入时被误激活。下游订阅者据此选择对应信号，**不必**对 current_scene_id 类型做防御性过滤。
- **同 priority 内顺序 undefined contract**（与 DayManager 同款；如需严格顺序在 ADR 中分配独立数值 90/110）
- `PriorityListenerMixin` 由 architecture phase 决定具体实现 —— 本 GDD 只承诺 API 接口形态
- residual_state_entered / dialogue_exited 走相同 priority bus 协议

### States and Transitions

> **Normative reference**: 本节 SceneManager 5 态 + 6 转移 + 重入保护 + transition_failed fallback 由 ADR-0010 D-3 升级为工程合同（state machine charter）；本 GDD 表格是 charter 的设计层映射，**任何状态/转移/触发器变更必须先修订 ADR-0010**。

#### SceneManager 自身状态机

| State | 含义 | 进入触发 | 退出触发 | 特殊 |
|---|---|---|---|---|
| `idle` | 当前场景稳定，无过渡进行 | transition_completed 后 OR 启动初始化完毕 | transition_to 调用 | 默认状态 |
| `fading_out` | fade out tween 进行中 | transition_to 调用 | fade out tween 完成 | 玩家输入屏蔽（除 ESC） |
| `loading` | change_scene_to_packed 内部加载 | fade out 完成 | 新场景加载完毕 | ESC 仍可用 |
| `cinematic_payload` | CINEMATIC style 中间段播放 cinematic_scene | loading 完成（仅 CINEMATIC 走此态）| payload.duration 耗尽 OR 玩家 ESC 跳过 | ESC 跳过仅在 dev / accessibility 开关 |
| `fading_in` | fade in tween 进行中 | loading 完成（非 CINEMATIC）OR cinematic_payload 完成 | fade in tween 完成 | 玩家输入屏蔽 |

| 转移 | 触发 | 拥有方 |
|---|---|---|
| `idle → fading_out` | transition_to(...) 调用 | SceneManager |
| `fading_out → loading` | fade out tween 完成 | SceneManager |
| `loading → cinematic_payload` | 新场景加载完毕 + style==CINEMATIC | SceneManager |
| `loading → fading_in` | 新场景加载完毕 + style!=CINEMATIC | SceneManager |
| `cinematic_payload → fading_in` | duration 耗尽 OR 玩家 ESC 跳过 | SceneManager |
| `fading_in → idle` | fade in tween 完成 → emit transition_completed | SceneManager |

#### ASCII state diagram

```
   ┌──────────┐ transition_to() ┌────────────┐
   │   idle   │ ─────────────── ▶│ fading_out │
   └─────▲────┘                  └─────┬──────┘
         │ transition_completed         │ fade out done
         │                              ▼
   ┌─────┴────┐                  ┌────────────┐
   │ fading_in│ ◀──── ESC skip ──│  loading   │
   └─────▲────┘   OR duration end└─────┬──────┘
         │                              │ change_scene done
         │                              ▼
         │                       ┌────────────┐
         └────── if !CINEMATIC ──│cinematic_  │
                                 │  payload   │
                                 └────────────┘
                                 (仅 CINEMATIC)
```

### Interactions with Other Systems

| 系统 | 方向 | 数据 / 信号 | priority | hour_tick opt-in | Max callback cost (P95) | 备注 |
|---|---|---|---|---|---|---|
| **DayManager (time-calendar)** | This ↔ DayManager | walk_home_started 信号 → SceneManager 触发 CINEMATIC walk-home；day_ended 后 between_days 由 SceneManager FADE_HOLD_BLACK 包住 | — | — | — | 无直接 API call，仅信号联动；DayManager 必须早于 SceneManager autoload |
| **Letter Data System** | This → LetterData | dialogue_scene_path 路径懒加载（letter-data 提供路径，SceneManager 加载） | — | — | — | dialogue 走路径串而非 LocationID（D2 二分） |
| **Letter Delivery & Dialogue** | This ↔ LetterDelivery | LetterDelivery 调 transition_to(dialogue_scene_path, FADE_DISSOLVE) 进对话；调 exit_dialogue() 退；订阅 dialogue_entered/exited | letter-data HIGHEST=0 | — | 1.0 ms | 状态变更优先于 audio / lighting 反应 |
| **Save / Load System** | This → Save | SceneManager.serialize() → SceneManagerSaveData；Save 在 day_ended LOWEST=999 调用 | LOWEST=999 | — | 0.5 ms | provisional contract（D6） |
| **Trigger / Zone System** | This → Trigger | location_loaded 信号触发 Trigger 注册当前场景的 zone | NORMAL=100 | — | 0.3 ms | Path Events 早于 Trigger（修改 zone 配置）；R2 紧 listener |
| **Path Events System** | This → PathEvents | location_loaded → Path Events 当日激活；residual_state_entered → Path Events 全部 disable | HIGHEST=0 | — | 1.0 ms | 当日激活逻辑由 Path Events GDD 决定 |
| **Lighting System** | This → Lighting | location_loaded → Lighting 切 LUT；residual_state_entered → 调暗 LUT | NORMAL=100 | — | 1.0 ms | LUT 切换由 Lighting GDD 锁 |
| **Audio System** | This → Audio | location_loaded → Audio 切 ambient bank；dialogue_entered → 切对话 ambient | NORMAL=100 | — | 1.0 ms | ambient bank 由 Audio GDD 锁 |
| **2D Camera System** | This → Camera | scene_changed → Camera 重置 follow target | plain .connect() | — | 0.3 ms | 视觉信号即可 |
| **Player Controller** | This → Player | location_loaded → Player 放 spawn_point + 朝 facing；fading_out 期间 input 屏蔽 | NORMAL=100 | — | 0.3 ms | input 屏蔽由 SceneManager 直接控 |
| **UI Framework** | This → UI | residual_state_entered → UI 切 residual 主题；ESC menu 层级 200 由 UI Framework 提供 | NORMAL=100 | — | 0.3 ms | 层级契约：fade=100, ESC=200；R2 紧 listener |

#### Interface Contracts

| API | 返回 | 说明 |
|---|---|---|
| `SceneManager.transition_to(location: Variant, style: TransitionStyle, payload: Dictionary = {}) -> Signal` | transition_completed signal | 唯一切换入口；await 拿完成时机 |
| `SceneManager.exit_dialogue(completed: bool) -> Signal` | transition_completed signal | dialogue 退出快捷 API；内部走 transition_to(snapshot.return_location_id, FADE_DISSOLVE)，return_location_id 由 `ResidentProfile.get(letter.recipient_id).home_location` 推导（ADR-0009 D-3） |
| `SceneManager.current_scene_id() -> int` | LocationID enum | 当前 walking 场景标识；dialogue 中此 API 返回**进入 dialogue 前的 walking 场景 ID**（不返回 dialogue path）；状态查询用 `is_in_dialogue()` |
| `SceneManager.is_in_dialogue() -> bool` | bool | 公开 query；DayManager 在 walk_home_started 入口调用此方法判定是否走 D-4 grace hold（ADR-0009 D-4） |
| `SceneManager.serialize() -> SceneManagerSaveData` | SceneManagerSaveData | typed Resource 序列化 |
| `SceneManager.deserialize(data: SceneManagerSaveData) -> void` | void | version < MIN_SUPPORTED_VERSION 抛错；> CURRENT_VERSION 拒绝；v1 走 `migrate_v1_to_v2` |
| `SceneManager.register_priority_listener(signal_name: StringName, callable: Callable, priority: int) -> int` | handle (int) | priority bus 注册；与 DayManager 同款 |
| `SceneManager.unregister_priority_listener(handle: int) -> void` | void | 配套反注册 |
| `SceneManager.residual_overlay_active` | bool (property) | 由 Rule 6 入口路径设置；下游 read-only |

## Formulas

Scene Management 是基础设施系统，无显著数学计算。本节仅列与时长 / 几何相关的最小集。

#### F1 — fade tween 时长

`fade_duration = TRANSITION_STYLE_DURATIONS[style]`

| Variable | Symbol | Type | Range | Description |
|---|---|---|---|---|
| style | s | enum TransitionStyle | {FADE_BLACK, FADE_DISSOLVE, FADE_HOLD_BLACK, INSTANT, CINEMATIC} | 调用方传入 |
| TRANSITION_STYLE_DURATIONS | T | Dictionary | 见 Rule 3 表 | 受控字典 |

**Output Range**: 0s (INSTANT) 到 0.6 + payload.duration + 0.6 (CINEMATIC, payload.duration ∈ [1.0, 3.0])
**Example**: style=CINEMATIC, payload.duration=2.0 → 总时长 = 0.6 + 2.0 + 0.6 = 3.2s

#### F2 — between_days 隔日 hold 时长

`between_days_total = fade_out + hold + fade_in = 0.6 + 1.0 + 0.6 = 2.2s`

| Variable | Symbol | Type | Range | Description |
|---|---|---|---|---|
| hold | h | float | 0.5–2.0 | between_days_hold_seconds Tuning Knob |

**Output Range**: 1.6s 到 3.2s（hold 调到 2.0 极值）
**Example**: 默认 hold=1.0 → 2.2s 总过渡时长

#### F3 — dialogue carve-out 退出位置

`exit_position = WalkingSceneSnapshot.return_spawn_point`
`exit_facing = WalkingSceneSnapshot.return_facing`

非数值公式，是赋值契约。**理由**：letter-data dialogue_resume_required 协议要求精确恢复"敲门时门口位置"，不允许位置漂移（破坏 player agency 一致性）。

## Edge Cases

按场景切换 / dialogue / residual / 错误恢复 4 组组织。

### Group 1 — 切换 / 加载

- **If `transition_to(...)` 在 `state != idle` 时再次被调用**：忽略后调（log warning），返回当前进行中过渡的 `transition_completed` signal；不入队。**理由**：避免重叠 fade 视觉撕裂；调用方应 await 上一次完成。
- **If `change_scene_to_packed` 加载失败（资源缺失 / 损坏）**：进入 `_safe_fallback_scene`（FAMILY_HOME 默认），发 `transition_failed(reason: String)` 信号，强制 fade-in；**dev build assert 中止 + dump location id；release build 继续运行 + 写 error log**。**理由**：避免黑屏死锁，玩家总能回家。
- **If `LocationID` 在 `LOCATION_PATHS` 表中没有映射**：`transition_to` 立刻 return + log error；**dev assert 中止 / release 留在原场景**。
- **If `change_scene_to_packed` 加载耗时 > 1.0s**：fade-out 已完成但 fade-in 等待中 —— SceneManager 显示 `_loading_indicator`（autoload CanvasLayer 上一个最小 spinner，layer=150 介于 fade 100 与 ESC 200 之间），> 3.0s 视为加载失败走上一条规则。
- **If 玩家在 `fading_out` / `loading` / `fading_in` 期间触发 input**：除 ESC（菜单层 200）外全部屏蔽。**理由**：Pillar 1 ESC 永远可用；其他输入屏蔽避免玩家在过渡期间触发 trigger 导致状态错乱。

### Group 2 — Dialogue 生命周期

- **If 玩家在 dialogue 场景中存档（落档为 `delivered_unread`）→ load**：letter-data Edge Case line 388 锁 SaveSystem 协调 dialogue_resume_required；本系统 deserialize 看 `current_scene_id is String && return_to_location_id != -1` → 直接 transition_to(dialogue_scene_path, INSTANT) + WalkingSceneSnapshot 装回 saved.return_to_location_id。**fade 用 INSTANT 不用 DISSOLVE 的理由**：load 时玩家已在加载画面，再 dissolve 是多余视觉，破坏"无缝回到对话现场"的体验。
- **If `exit_dialogue()` 被调用但 `WalkingSceneSnapshot == null`**（异常情况，如 dialogue 场景被作为初始场景启动）：fallback 到 FAMILY_HOME default spawn_point + facing；log warning。
- **If dialogue 场景内 letter-data 调 `mark_delivered` 触发 letter_delivered 信号 → SceneManager 是否反应？** ❌ **不反应**。SceneManager 不订阅 letter_delivered；letter 状态变更与场景切换解耦。**理由**：dialogue 完成后由 Letter Delivery 主动调 exit_dialogue，不靠信号反向触发。
- **If 玩家在 dialogue 进行中按 ESC 选择 [回主菜单]**：SceneManager.transition_to(MAIN_MENU, FADE_BLACK)；**WalkingSceneSnapshot 清空**；letter 保持 delivered_unread 状态（letter-data 自处理）；下次 load 走 dialogue_resume_required 协议。

### Group 3 — Residual / Season End

- **If `residual_overlay_active==true` 时收到 `dialogue_entered` 触发请求**：拒绝（log error）—— letter-data S4 写保护已经在 letter-data 自带，但 SceneManager 也不应允许 dialogue 进入。**理由**：双重保护；residual 是凭吊不是延续，不会有新 dialogue。
- **If 玩家在 residual 状态下走出 FAMILY_HOME**：SceneManager 把目标 walking LocationID 加载为"空镇变体"（同 .tscn，但居民门 trigger 在 location_loaded 信号 priority listener 中由 Trigger 系统自动 disable）；ambient 由 Audio 系统切风声 bank。**本 GDD 不实现这两条 disable 逻辑**，只保证 `residual_overlay_active` 信号传递。
- **If `is_residual==true && current_scene_id == FAMILY_HOME` 但 saved.spawn_point != ResidualSpawnPoint**：deserialize 时**强制覆盖** spawn_point = ResidualSpawnPoint（书桌前）。**理由**：D5 锁定 residual 入口固定在书桌前，不允许由旧存档位置漂移。

### Group 4 — 错误恢复 / 兼容性

- **If `version > CURRENT_VERSION`**（玩家从未来版本回到旧版本）：拒绝加载，弹错误 UI "存档来自更新版本，请升级游戏"；保留旧存档不覆盖。
- **If `version < MIN_SUPPORTED_VERSION`**：同上，错误信息 "存档版本过旧，无法迁移"；保留旧存档不覆盖。**理由**：与 letter-data / time-calendar 同款 MIN/CURRENT 双锚点协议。
- **If `version == 1`（v1 schema）**：走 `migrate_v1_to_v2` 静态函数（ADR-0009 D-1 + ADR-0004 D-4 M-1 idempotent dispatcher）；v1 中可能存的 dialogue path String 转 v2 时映射为 FAMILY_HOME，dialogue resume 由 letter-data delivered_unread state 驱动（ADR-0009 D-2）。
- **If `LOCATION_PATHS[current_scene_id]` 在新版本中是 `DEPRECATED_*` 标记**：fallback 到 FAMILY_HOME；log warning。**理由**：D2 锁定 enum int 永不复用，废弃后 fallback 而非崩溃。
- **If autoload 加载顺序错乱**（DayManager 不在 SceneManager 之前）：dev build editor 启动 lint 检测，拒绝运行；release build assert 中止。**理由**：SceneManager 启动时若 DayManager 未就绪，walk_home_started 信号订阅会失败。

## Dependencies

### 上游（本系统消费）

| 系统 | GDD | 接口 | 强度 |
|---|---|---|---|
| **Time & Calendar (DayManager)** | ✅ Approved | walk_home_started 信号订阅；day_ended 后 between_days 触发；Save listener priority palette 复用 | Hard — 没有 DayManager，walk-home cinematic / between_days / 凭吊入口都触发不了 |
| **Letter Data System** | ✅ Approved | dialogue_scene_path 路径串消费；dialogue_resume_required 协议对偶；S4 residual 写保护信号约定 | Hard — 没有 letter-data，dialogue 入口与 ID 系统都缺失 |
| **Save / Load System** | ❌ 未写 | SceneManager.serialize/deserialize 由 Save 调用；Save 在 day_ended LOWEST=999 priority listener 触发 | Hard — provisional contract（D6）；save-load.md 必须实现 SceneManagerSaveData 写入 |

### 下游（消费本系统）

| 系统 | GDD | 接口 | 强度 |
|---|---|---|---|
| **Trigger / Zone System** | ❌ 未写 | location_loaded 信号 NORMAL priority；residual_overlay_active 控居民门 disable | Hard |
| **Letter Delivery & Dialogue** | ❌ 未写 | transition_to(dialogue_scene_path, FADE_DISSOLVE) 进对话；exit_dialogue() 退；订阅 dialogue_entered/exited HIGHEST 镜像（与 letter-data 协调） | Hard |
| **2D Camera System** | ❌ 未写 | scene_changed plain signal 重置 follow target | Hard |
| **Path Events System** | ❌ 未写 | location_loaded HIGHEST priority 当日激活；residual_overlay_active 全 disable | Hard |
| **Lighting System** | ❌ 未写 | location_loaded NORMAL priority 切 LUT；residual_state_entered 调暗 | Soft — Lighting 可独立 day_phase 切换，但 location_loaded 是必要补充 |
| **Audio System** | ❌ 未写 | location_loaded NORMAL priority 切 ambient bank；dialogue_entered 切对话 ambient | Soft — 同 Lighting |
| **Player Controller** | ❌ 未写 | location_loaded 后放 spawn_point；fading_out 期间 input 屏蔽 | Hard |
| **UI Framework** | ❌ 未写 | ESC menu CanvasLayer 层级 200；residual_state_entered 切 UI 主题 | Hard |
| **Inner Monologue** | ❌ 未写 | 不直接订阅本系统；通过 DayManager day_ended 触发 | None — 解耦 |
| **Weather & Season** | ❌ 未写 | ambient_state_snapshot Dictionary 留位（Rule 4）；具体字段由 Weather GDD 决定 | Soft |
| **Resident Profile** | ❌ 未写 | 提供 `home_location: LocationID` 给 Route Planning / Letter Delivery | None — 间接（通过 LocationID enum 共识） |
| **Route Map UI** | ❌ 未写 | 显示 LocationID 标签 + 路径 | Soft — 通过 LocationID enum |

### Non-deps（明确不依赖）

- Inner Monologue / Journal Book UI / Keepsake / Weather formulas / Route Planning algorithm —— 全部不直接耦合 SceneManager
- 战斗 / 经济 / 进阶 —— 项目无此类系统

## Tuning Knobs

| Knob | Default | Range | 调高效果 | 调低效果 |
|---|---|---|---|---|
| `fade_black_duration_seconds` | 0.4 | 0.2 – 0.8 | 镇内角落切换"呼吸感"更长，但累计黑场显著（每天送 5 信约 10 次切换 = 40-80s 总黑屏） | 切换更敏捷，但失去节拍感 |
| `fade_dissolve_duration_seconds` | 0.6 | 0.3 – 1.0 | 敲门"溶解"仪式感更长 | 进出对话更敏捷 |
| `between_days_hold_seconds` | 1.0 | 0.5 – 2.0 | 隔日"睡眠"更厚重 | 清晨切换更快，但失去"一天结束"的物质感 |
| `walk_home_cinematic_duration_seconds` | 2.0 | 1.0 – 3.0 | walk-home 步行剪影更长（与 time-calendar 同名 Tuning Knob 锁同步） | cinematic 更短，"被带回家"温柔感衰减 |
| `loading_indicator_threshold_seconds` | 1.0 | 0.5 – 2.0 | 加载花更久才显示 spinner | spinner 更早出现 |
| `loading_failure_threshold_seconds` | 3.0 | 2.0 – 5.0 | 加载更久才被判失败 | 更激进的失败检测 |

### 受控字典（不可通过 Tuning Knob 改）

- `LocationID` enum —— 改 enum 走 ADR + /propagate-design-change（旧存档 enum int 不可复用）
- `LOCATION_PATHS: Dictionary` —— 改路径表只在新增地点时追加；删除地点 → DEPRECATED_* 标记
- `TransitionStyle` enum —— 改 enum 走 ADR
- `listener_priority_palette` —— time-calendar 已锁 {HIGHEST=0, NORMAL=100, LOWEST=999}，本 GDD 复用不重定义

### 跨锁（与已 Approved GDD 同步）

- `walk_home_cinematic_duration_seconds` —— 与 time-calendar 同名 Tuning Knob 数值必须同步（/consistency-check 扫描点）
- `listener_priority_palette` —— 与 time-calendar `listener_priority_palette` registry 条目同源

### Player-Exposed Knobs

- **过渡视觉强度**：在 Settings → Accessibility 提供 `motion_intensity_scale: float (0.0–1.0)` 滑条，scale × 全部 fade duration —— 玩家偏好"快速切换"时可调低；offsets walking-fade 累计成本（前段 Edge Case Group 1 第 4 条的辅助治理）。

## Visual/Audio Requirements

| 需求 | 描述 | 责任方 |
|---|---|---|
| **Fade 视觉素材** | `_fade_layer` ColorRect 节点 + `Color(0,0,0,alpha)` tween；DISSOLVE 用纯 alpha cross-fade 不用 mask shader（保持像素美学） | art-director（已 art-bible 锁像素风）+ technical-artist 实现 |
| **Loading indicator** | 最小 spinner 在屏幕右下角，仅 > 1.0s 加载时显示；像素风格与游戏主美一致 | art-director + UI Framework |
| **Walk-home cinematic 内容** | `walk_home_cinematic.tscn` PackedScene：玩家角色 + 迪发果剪影从触发点到家门口的 1-2s 步行动画；art-bible Section 6.5.1 锁定迪发果"温柔同伴"造型；像素分辨率与镇子场景一致 | art-director + animation specialist（实施期）|
| **Residual ambient overlay** | residual_state_entered 信号触发 Audio 系统切风声 ambient + Lighting 系统调暗 LUT —— **本 GDD 不规定具体音色 / LUT 值**，由 Audio / Lighting GDD 决定，但 SceneManager 必须保证信号在 fade-in 完成前发出 | Audio + Lighting GDD |
| **过渡音效（可选）** | FADE_DISSOLVE 进 dialogue 时一个轻"敲门 / 开门"音效（letter delivery 协调）；本 GDD 不强制，但 sound-bible 应保留 hook | sound-designer（实施期）|

> **📌 Asset Spec**：本 GDD 锁定后，运行 `/asset-spec system:scene-management` 生成 walk_home_cinematic.tscn 的 per-asset 视觉描述与生成 prompt（art bible 章节 6.5.1 是输入）。

## UI Requirements

| 需求 | 描述 |
|---|---|
| **CanvasLayer 层级契约（架构关键）** | `_fade_layer.layer = 100`；ESC menu (UI Framework) `.layer = 200`；`_loading_indicator.layer = 150`。**任何更高层 UI 必须 ≥ 250**。这是 SceneManager 与 UI Framework 的硬契约。 |
| **ESC menu 在过渡期可用** | fading_out / loading / cinematic_payload / fading_in 任何阶段 ESC 都能弹出菜单（time-calendar Rule 5 line 206 镜像）。SceneManager 不拦 ESC 输入。 |
| **transition_failed 错误 UI** | 加载失败 / 资源缺失时由 SceneManager 触发 UI Framework 显示一个 modal："场景加载失败，已回到家中"。模板由 UI Framework 提供，SceneManager 调 `UIFramework.show_error_modal(reason)`。 |
| **Save 拒绝加载错误 UI** | version 不兼容时 SceneManager.deserialize 抛错 → SaveSystem 协调 UI 显示 "存档版本不兼容" modal。**本 GDD 只承担抛错责任，UI 由 UI Framework / Save GDD 协调**。 |
| **dev build debug overlay** | dev build 在屏幕角落显示 `current_scene_id + state` 文本（仅 dev 编译开关开启时）。release build 不显示。 |

> **📌 UX Flag — Scene Management**：本系统的 UI 接口是**契约性**的（CanvasLayer 层级、错误 modal hook），不需要独立 UX spec。但 ESC menu 自身的 UX spec 由 UI Framework GDD 在 Phase 4 (Pre-Production) 写。

## Acceptance Criteria

共 37 条 BLOCKING + 2 NTH，与 letter-data / time-calendar 同款 BLOCKING 标准。

### L.1 Identity & API（5 条 BLOCKING）

- **GIVEN** 项目启动，**WHEN** 引擎完成 autoload 加载，**THEN** `SceneManager` 单例存在且唯一，`SceneManager.current_scene_id()` 返回有效值
- **GIVEN** autoload 加载顺序错乱（DayManager 后于 SceneManager），**WHEN** dev build editor 启动，**THEN** 拒绝运行 + 显式 lint error
- **GIVEN** SceneManager 单例存在，**WHEN** 调用 `transition_to(LocationID.POST_OFFICE, FADE_BLACK)`，**THEN** 返回值是 Signal 类型，`await` 后场景切换为 POST_OFFICE 且玩家位于其 DefaultSpawnPoint
- **GIVEN** SceneManager 处于 `state != idle`，**WHEN** 再次调 `transition_to(...)`，**THEN** 后调被忽略（log warning），返回当前进行中过渡的 transition_completed signal
- **GIVEN** `LocationID.X` 在 LOCATION_PATHS 中无映射，**WHEN** transition_to(X, ...)，**THEN** dev build assert 中止 / release build log error 并留在原场景

### L.2 Scene Switch（5 条 BLOCKING）

- **GIVEN** 当前场景 POST_OFFICE，**WHEN** transition_to(FAMILY_HOME, FADE_BLACK) 完成，**THEN** transition_completed 与 scene_changed(POST_OFFICE, FAMILY_HOME, FADE_BLACK) 各发射恰好一次
- **GIVEN** transition_to(target, FADE_BLACK)，**WHEN** 总耗时统计，**THEN** 总时长 ∈ [0.8s, 1.4s]（包含 change_scene_to_packed 的 100-300ms loading 耗时）
- **GIVEN** transition_to(target, INSTANT)，**WHEN** 调用，**THEN** 切换在同一 frame 完成（< 16.6ms）
- **GIVEN** 过渡进行中（任意 state），**WHEN** 玩家按 ESC，**THEN** ESC menu 弹出（CanvasLayer.layer=200 在 fade=100 之上），过渡冻结于当前 state，菜单关闭后续播
- **GIVEN** change_scene_to_packed 加载耗时 > loading_indicator_threshold_seconds (1.0s)，**WHEN** loading 进行中，**THEN** `_loading_indicator` 显示（layer=150）；> loading_failure_threshold_seconds (3.0s) 视为失败走 fallback

### L.3 Dialogue Lifecycle（6 条 BLOCKING — 与 letter-data 镜像）

- **GIVEN** 玩家在 POST_OFFICE 敲老李门（位置 P, 朝向 F），**WHEN** Letter Delivery 调 transition_to(letter.dialogue_scene_path, FADE_DISSOLVE)，**THEN** WalkingSceneSnapshot 快照 {return_location_id=POST_OFFICE, return_spawn_point=P, return_facing=F}；dialogue_entered(letter_id) 信号发射恰好一次
- **GIVEN** WalkingSceneSnapshot 已快照，**WHEN** Letter Delivery 调 exit_dialogue(true)，**THEN** transition 回 POST_OFFICE，玩家位置 = P ± 1 像素，朝向 = F；dialogue_exited(letter_id, true) 发射恰好一次
- **GIVEN** dialogue_entered 信号待发，**WHEN** priority bus 调度，**THEN** letter-data HIGHEST(0) 订阅者在 Audio NORMAL(100) / Lighting NORMAL(100) 之前调用（letter-data § 状态独占写者契约运行时延伸）
- **GIVEN** WalkingSceneSnapshot 为 null，**WHEN** 调 exit_dialogue(true)，**THEN** fallback 到 FAMILY_HOME default spawn + log warning（不崩溃）
- **GIVEN** 玩家 dialogue 中按 ESC 选 [回主菜单]，**WHEN** transition_to(MAIN_MENU)，**THEN** WalkingSceneSnapshot 清空；letter 状态保持 delivered_unread（letter-data 自处理）
- **GIVEN** dialogue resume 路径触发（letter-data delivered_unread + dialogue_completed=false）→ grace 2.0s + transition_to(dialogue_scene_path) → exit_dialogue(true)，**WHEN** 退出对话，**THEN** 玩家位置 = `ResidentProfile.get_door_spawn_point(letter.recipient_id)`，朝向 = Vector2.DOWN；return_location_id 由 `recipient.home_location` 推导（ADR-0009 D-3），无崩溃

### L.4 Save / Load Serialization（6 条 BLOCKING — 与 D6 + time-calendar 同款）

- **GIVEN** 玩家 day_ended 触发，**WHEN** Save System priority listener (LOWEST=999) 调 SceneManager.serialize()，**THEN** 返回值是 SceneManagerSaveData 实例（version=2, current_scene_id=int (LocationID), spawn_point=Vector2, facing=Vector2）；**不**含 return_to_location_id 字段（v2 已删，per ADR-0009 D-1）
- **GIVEN** SceneManagerSaveData{version=1, current_scene_id=LocationID.FAMILY_HOME, spawn=V, facing=F}，**WHEN** deserialize(data)，**THEN** 玩家位于 FAMILY_HOME 的 V 坐标，朝向 F
- **GIVEN** SceneManagerSaveData{version=0, ...}（version < MIN_SUPPORTED_VERSION=1），**WHEN** deserialize(data)，**THEN** 抛 error 不加载；旧存档不被覆盖
- **GIVEN** SceneManagerSaveData{version=2, ...}（version > CURRENT_VERSION=1），**WHEN** deserialize(data)，**THEN** 抛 error 不加载；旧存档不被覆盖
- **GIVEN** is_residual=true && current_scene_id=FAMILY_HOME && saved.spawn=Vector2(123, 456)（不在书桌前），**WHEN** deserialize(data)，**THEN** spawn_point 强制覆盖为 ResidualSpawnPoint（D5 锁）
- **GIVEN** SceneManager.serialize() 调用，**WHEN** 测量耗时，**THEN** 耗时 ≤ 0.5 ms (P95)（运行 100 次取 P95）

### L.5 Residual State（4 条 BLOCKING — 与 D5 + letter-data S4 镜像）

- **GIVEN** 玩家 ending cinematic 末点 [走进余烬]，**WHEN** SceneManager.transition_to(FAMILY_HOME, FADE_HOLD_BLACK, hold=1.0)，**THEN** residual_overlay_active=true；residual_state_entered(FAMILY_HOME) 信号发射恰好一次（在 fade-in 完成前）
- **GIVEN** residual_state_entered 待发，**WHEN** priority bus 调度，**THEN** letter-data HIGHEST(0) 在所有其他订阅者之前接收（letter-data S4 写保护启用必须最早）
- **GIVEN** residual_overlay_active=true，**WHEN** Letter Delivery 尝试 transition_to(dialogue_scene_path, FADE_DISSOLVE)，**THEN** SceneManager 拒绝（log error）+ 不发 dialogue_entered；letter-data 保持 frozen 状态
- **GIVEN** is_residual=true 加载，**WHEN** deserialize 完成，**THEN** 不重看 ending cinematic（time-calendar Rule 6 line 250 镜像）；玩家直接出现在 FAMILY_HOME 书桌前

### L.6 Frame Order Contract（4 条 BLOCKING — 与 D7 priority API 镜像；含 B1 互斥发射锁）

- **GIVEN** 同一 priority 内多个 listener 注册，**WHEN** 信号触发，**THEN** 调用顺序 undefined contract（与 DayManager 同款；测试不应断言此顺序）
- **GIVEN** SceneManager.register_priority_listener(signal, callable, 100)，**WHEN** 信号发射，**THEN** callable 被调用恰好一次；同 signal 上 priority=0 的 listener 早于此调用
- **GIVEN** SceneManager.register_priority_listener 返回 handle H，**WHEN** SceneManager.unregister_priority_listener(H) 后再发信号，**THEN** 该 listener 不再被调用
- **GIVEN** transition_to(dialogue_scene_path, FADE_DISSOLVE) 完成，**WHEN** 信号发射阶段，**THEN** `location_loaded` **不**发射，仅 `dialogue_entered(letter_id)` 发射恰好一次（B1 互斥发射锁；Path Events HIGHEST 监听者不被误激活）；反之 transition_to(LocationID.X, FADE_BLACK) 完成时仅 `location_loaded` 发射，`dialogue_entered` 不发

### L.7 Performance Budget（4 条 BLOCKING）

- **GIVEN** 任何 transition_to 调用（除 INSTANT），**WHEN** 测量整体过渡耗时（excl. fade duration），**THEN** SceneManager 自身代码 + listener 调度 < 8.3 ms (单 frame 半 budget)
- **GIVEN** location_loaded 信号触发，**WHEN** 全部 listener 调度完毕，**THEN** P95 总耗时 < 5 ms（HIGHEST Path Events 1.0ms + NORMAL: Trigger 0.3 + Lighting 1.0 + Audio 1.0 + Player 0.3 + UI 0.3 = 3.9ms 累计，保留 1.1ms 余量；R2 紧 listener 锁定）
- **GIVEN** SceneManager.serialize() / deserialize() 各调用 100 次，**WHEN** 测 P95 耗时，**THEN** ≤ 0.5 ms (serialize) / ≤ 1.0 ms (deserialize)
- **GIVEN** 8 小时 session，**WHEN** 监控内存，**THEN** SceneManager autoload 占用 ≤ 50 MB（不含场景树本身）；总 RSS ≤ 1.5 GB

### L.8 Error Recovery（3 条 BLOCKING）

- **GIVEN** transition_to(LocationID.X, ...) 但 LOCATION_PATHS[X] 文件不存在，**WHEN** 加载失败，**THEN** transition_failed(reason) 信号发射；SceneManager fallback 到 FAMILY_HOME；玩家**不**被卡在黑屏
- **GIVEN** SceneManagerSaveData.current_scene_id 是已 DEPRECATED_* 的 LocationID，**WHEN** deserialize，**THEN** fallback 到 FAMILY_HOME default spawn + log warning
- **GIVEN** SceneManagerSaveData v1（含 return_to_location_id），**WHEN** deserialize，**THEN** dispatcher 走 `migrate_v1_to_v2` 静态函数（ADR-0009 D-1）：v1.current_scene_id 若是 String → v2 映射为 FAMILY_HOME；v1.return_to_location_id **丢弃**（信息由 letter-data delivered_unread state 在 ADR-0009 D-2 路径中恢复）；v1 .tres 不存在时（MVP 期）此 AC 仅作 future-proof 单元测试

### L.9 NTH（Nice-To-Have）

- (NTH) **GIVEN** dev build，**WHEN** 屏幕调出 debug overlay，**THEN** 显示 current_scene_id + state + listener handle 总数
- (NTH) **GIVEN** Steam Deck 实测，**WHEN** 8 小时连续 session，**THEN** OOM 概率 < 1%（实测验证 D1 决定）

## Open Questions

- **Q1** — `GameOrchestrator` 是否引入？Rule 5 提到 SceneManager 与 DayManager 不互相驱动，需要一个高层协调器决定"day_started 后玩家初始 LocationID 是哪里 / walk-home cinematic 完成后玩家是 at_home_late_night 还是直接 between_days"。**当前承诺**：MVP 不引入；Trigger / Letter Delivery / Player Controller 各自订阅 day_started + walk_home_completed 信号自处理。Vertical Slice 阶段如出现协调缺口，启动 ADR 决定是否引入 GameOrchestrator autoload。
- **Q2** — `ambient_state_snapshot: Dictionary` 字段集（Rule 4 WalkingSceneSnapshot）—— 由 Path Events / Weather / Lighting 各自下游 GDD 联合决定字段；本 GDD 留 Dictionary 占位。**Open 至**：上述 3 GDD 全部完成。
- **Q3** — Walk-home cinematic 是否允许玩家 ESC 跳过？time-calendar Rule 5 line 206 锁 ESC menu 可用，但**ESC menu 关闭后 cinematic 是续播还是跳过**未明。**当前承诺**：MVP 续播（与 time-calendar 一致）；Vertical Slice 玩测如发现跳过更优，调 Tuning Knob `walk_home_cinematic_skippable: bool` 默认 false。
- **Q4** — Steam Cloud 同步时机：本 GDD 不规定，由 save-load.md 决定。但若 Steam Cloud 同步发生在 SceneManager.deserialize 之后，**冲突存档处理**逻辑要 save-load.md 协调。
- **Q5** — `_safe_fallback_scene` 是否需要专门设计一个"出错的家"场景（提示玩家"刚才出了点小意外"）？**当前承诺**：MVP 复用 FAMILY_HOME 不专门设计，UI Framework 显示错误 modal 即可。

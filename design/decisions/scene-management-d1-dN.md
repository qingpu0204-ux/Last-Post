# Scene Management — D-Decision Lock Log

*Created: 2026-05-16*
*Linked GDD: design/gdd/scene-management.md*

每条 decision 在玩家锁定时写入此文件，作为 GDD 修订与追溯的真值源。

---

## D1 — 场景架构骨干

**锁定：方案 A** — autoload SceneManager + `get_tree().change_scene_to_packed()`，每场景独立 `.tscn`。

### 关键约束（下游 D 题与 GDD 节必须遵守）
- 跨场景持久化状态由 SceneManager autoload 持有（不放场景节点上）
- fade 服务由 autoload CanvasLayer 提供（场景切换时主场景被销毁，fade 必须存活）
- letter-data 锁定的 `dialogue_scene_path: res://scenes/dialogue/letter_*.tscn` 直接走 change_scene_to_packed 路径，零 wrapper
- 加载延迟预算：每次切换 ≤ 300ms（被 fade 包住）
- Steam Deck 内存目标：稳定 ≤ 1.5 GB（留 0.5 GB headroom）

### 反方意见保留
- 若玩测发现镇子内角落切换的 100ms 黑屏 frequent 到破坏沉浸，降级为 C 方案的轻量子集（镇子内部 streaming + dialogue change_scene）
- 这是 ship 后 patch / Vertical Slice 阶段调整方向，GDD 不预承担

### 拒绝方案
- **B Streaming overlay**：长 session 内存逼近 Steam Deck 上限，OOM 崩溃代价 > fade 黑屏代价（Pillar 1）
- **C 混合**：两套机制的 edge case 复杂度对独立开发者（4-6 月全职）预算不可承受

*Locked: 2026-05-16*

---

## D2 — 场景 ID 命名空间

**锁定：方案 B** — `enum LocationID { POST_OFFICE, FAMILY_HOME, MOUNTAIN_TOP, RIVER_BANK, ... }` + `LOCATION_PATHS: Dictionary[LocationID → res:// path]` 路径表，由 SceneManager autoload 持有。

### 关键约束
- 所有 walking 场景引用走 enum（Save / Route Planning / Path Events / Trigger / Route Map UI / 未来 Resident Profile 全部 enum 引用）
- dialogue 场景保留 letter-data 的 `dialogue_scene_path: String` 路径串（**walking vs dialogue 命名空间二分** — D4 将显式契约化此边界）
- enum int 值锁定后**永不复用**（删除地点 → 标记 `DEPRECATED_*`，不复用 int 值，与 letter-data MIN_SUPPORTED_VERSION 同款语义）
- 新增地点流程：(1) enum 末尾追加 (2) LOCATION_PATHS 表追加 → 旧存档零迁移
- LOCATION_PATHS 是受控字典，进 entities.yaml registry（与 day_phase_palette / season_palette 同款）

### 跨系统兼容
- letter-data: `recipient_id` (StringName) → 通过 ResidentProfile 查到 `home_location: LocationID` （未来 Resident Profile GDD 写）
- time-calendar Save: `current_scene_id` 字段类型为 `LocationID`（int）
- letter-data dialogue: 仍是 `dialogue_scene_path: String` —— 不进 LocationID enum

### 拒绝方案
- **A 纯路径串**：重命名 / 存档兼容脆弱，破坏 Pillar 2 "记忆住在心里"
- **C 双层 + variant**：MVP 无真需求（lighting 走 LUT），over-engineering；从 B 升 C 是兼容路径

*Locked: 2026-05-16*

---

## D3 — Fade Transition 服务接口

**锁定：方案 B** — `SceneManager.transition_to(location: LocationID, style: TransitionStyle, payload: Dictionary = {}) -> Signal`，配 5 个预设 style 枚举。

### TransitionStyle 预设表（受控字典，进 registry）

| Style | 时长 | 视觉 | 调用场景 |
|---|---|---|---|
| `FADE_BLACK` | 0.4s out + 0.4s in | 黑场 in/out | 镇子内角落切换（默认） |
| `FADE_DISSOLVE` | 0.6s | cross-fade（无黑场） | 敲门进 dialogue / dialogue 退回 walking |
| `FADE_HOLD_BLACK` | 0.6s out + N s hold + 0.6s in | 黑场 + 持续 + 起 | between_days 自动过渡（N = 1.0s 默认） |
| `INSTANT` | 0s | 直切 | dev / debug / 紧急回退 |
| `CINEMATIC` | 0.6s out + payload.duration + 0.6s in | 3 段式，中间播 payload.scene | walk-home cinematic（payload.duration=2.0s） |

### 关键约束
- TransitionStyle enum 与 LOCATION_PATHS 同款受控字典治理，进 entities.yaml registry
- 返回 `Signal`（transition_completed），调用方 `await` 拿到完成时机
- ESC menu 是独立 autoload CanvasLayer，**层级在 SceneManager fade 层之上**（time-calendar Rule 5 line 206 ESC 期间可用契约）
- CINEMATIC payload schema 由 walk-home cinematic 子契约约束（time-calendar Rule 5 已锁 walk_home_cinematic_duration_seconds=2.0s Tuning Knob）
- 调用规则表（哪个场景类型用哪个 style）由 architecture phase 的 control manifest 治理，**不在 GDD 内枚举每个调用点**

### 拒绝方案
- **A 统一黑场**：装不下 walk-home 的 3 段式，且过渡同质化破坏 Pillar 2 物质感
- **C 完全外置**：视觉漂移风险高，独立开发者预算下不可承受

*Locked: 2026-05-16*

---

## D4 — Dialogue 场景生命周期

**锁定：方案 B** — dialogue 走 `change_scene_to_packed(dialogue_scene)` 彻底替换 walking，退出时再 `change_scene_to_packed(walking_root_for_LocationID)` 重建镇子。

### 关键约束
- WalkingSceneSnapshot 运行时对象（autoload 持有，**不进磁盘 save**），字段：
  - `return_location_id: LocationID`
  - `return_spawn_point: Vector2`
  - `return_facing: Vector2`
  - `ambient_state_snapshot: Dictionary`（Path Event 当日状态、weather snapshot、lighting LUT 当前帧 — 由各下游 GDD 决定具体字段）
- dialogue 进/出走 `TransitionStyle.FADE_DISSOLVE`（D3 锁定 0.6s）
- letter-data `dialogue_resume_required(letter_id)` 在 B 下的协议（**本 GDD 与 letter-data 镜像契约**）：
  1. 磁盘 save 序列化 `current_scene_id` 是 dialogue scene path（不是 LocationID enum，因 dialogue 用路径串）
  2. 同时序列化 `return_to_location_id: LocationID`（来源：当时 WalkingSceneSnapshot.return_location_id）
  3. load → SceneManager 看到 current_scene 是 dialogue → 走 change_scene 入 dialogue + 把 return_to_location_id 装回 autoload snapshot → 玩家退出对话后回到镇子门口
- **AC 锚点**：letter-data § Edge Case line 388 "delivered_unread 时存档" 在本 GDD AC 必须有对偶 AC（"load dialogue 后退出能回到敲门时的门口位置"）

### 拒绝方案
- **A Push overlay**：违反 D1 一致性，Steam Deck 内存压力
- **C Hybrid**：推翻 letter-data APPROVED schema，复杂度爆炸

### 反方意见保留
- 若实测某天 10 次 dialogue 进出累计 fade 时间过长，architecture phase 可降级为 C 的轻量子集（短时间重复进出 same LocationID 时 walking 进 cache 不销毁）

*Locked: 2026-05-16*

---

## D5 — Season.residual 起始场景决策

**锁定：方案 A** — `LocationID.FAMILY_HOME`，玩家在书桌前 spawn，朝向窗外，控制权立刻恢复。

### 关键约束
- residual 入口场景 = `FAMILY_HOME`（与日常 at_home 同一 .tscn，不引入 D2 拒绝的 C 双层 variant）
- SceneManager autoload 持 `residual_overlay_active: bool`；当 `DayManager.current_season_state == residual` && `current_scene == FAMILY_HOME` 为 true → 触发 `family_home_residual_overlay`
- SceneManager 发新信号 `residual_state_entered(location: LocationID)`，由 Lighting / Audio / UI 下游 GDD 各自实现 overlay 表现（lighting LUT 调暗、ambient 去脆响留低频、日志本视觉强调）—— **本 GDD 只发信号，不规定视觉**
- spawn_point = 书桌前（具体坐标在 .tscn 内 `ResidualSpawnPoint` 节点）；facing = 朝向窗外
- 控制权恢复后玩家可走出门 → 进入 TOWN_SILENT 变体（同 LocationID，但 SceneManager 看 residual_overlay_active 自动把镇子居民门 trigger disable + ambient 转为风声）
- letter-data S4 写保护契约已在 letter-data § AC 锁定，本 GDD 不重复但在 Dependencies 节引用

### 进入路径（与 time-calendar 协议镜像）
1. 玩家点 ending cinematic 末按钮 [走进余烬] → SceneManager.transition_to(FAMILY_HOME, FADE_HOLD_BLACK, hold=1.0s)
2. 主菜单 [重启余烬] → load saved（is_residual=true）→ SceneManager.transition_to(FAMILY_HOME, FADE_HOLD_BLACK, hold=1.0s)（**不重看 ending cinematic** — time-calendar Rule 6 line 250 锁）
3. 主菜单 [继续观看 ending] → ending cinematic 末按钮 → 回到 path 1

### 拒绝方案
- **B TOWN_SILENT 空镇**：与 ending cinematic 空镇全景重复同一叙事节拍，破坏"自己走出门发现空"的玩家 agency 重量
- **C 主菜单分支**：在凭吊入口插 UI 决策，破坏沉浸；增加无意义认知负担违反 Pillar 1

### 反方意见保留
- 若玩测发现玩家进入 residual 后不知道"能做什么"（卡在书桌前），考虑在控制权恢复时由 Inner Monologue 系统淡入一行短独白（"……该出去看看了"）作为软提示。但**软提示不是 Scene Mgmt 责任**，由 Inner Monologue GDD 决定。

*Locked: 2026-05-16*

---

## D6 — Save/Load 提交字段集（Provisional Contract）

**锁定：方案 B Medium** — 5 字段 typed Resource，与 letter-data / time-calendar 同款 typed Resource 序列化策略。

### Schema（GDScript）

```gdscript
class_name SceneManagerSaveData extends Resource

const MIN_SUPPORTED_VERSION: int = 1
const CURRENT_VERSION: int = 1

@export var version: int = CURRENT_VERSION
@export var current_scene_id: Variant = LocationID.FAMILY_HOME  # int (LocationID) OR String (dialogue path)
@export var spawn_point: Vector2 = Vector2.ZERO
@export var facing: Vector2 = Vector2.DOWN
@export var return_to_location_id: int = -1   # LocationID OR -1 (=NONE)
```

### API（与 save-load.md 反向契约）

- `SceneManager.serialize() -> SceneManagerSaveData`
- `SceneManager.deserialize(data: SceneManagerSaveData) -> void`
- 序列化时机：Save System day_ended priority listener (priority=LOWEST=999) 调用 serialize()
- save-load.md 需在其 GDD 内引用本 schema 并写入 SaveData root 的 `scene_manager:` 子键（与 time-calendar 的 `time_calendar:` 子键同款命名规范）

### 关键约束
- `current_scene_id` 是 union 类型：int 时为 LocationID enum；String 时为 dialogue scene path（D2 锁的 walking/dialogue 二分）
- `return_to_location_id == -1` 表示无 dialogue carve-out；否则是 letter-data dialogue_resume_required 协议的"退出对话回哪里"
- version 字段配 MIN_SUPPORTED_VERSION 常量（grep 监控锚点，与 letter-data 同款语义）
- 序列化预算：`≤ 0.5 ms`（5 字段 + 1 Resource，< time-calendar 的 1.0 ms 预算）
- save-load GDD 必须将本 schema 列入其 § Schema 表

### 拒绝方案
- **A Minimal**：装不下 letter-data dialogue_resume_required 硬契约
- **C Full**：职责越界，反向冻结 save-load / Path Events / Weather GDD 设计自由度

*Locked: 2026-05-16*

---

## D7 — 场景间通信机制

**锁定：方案 A** — SceneManager 内置 priority listener API，与 DayManager 同款显式 priority bus 架构。

### API（与 DayManager 对齐）

```gdscript
SceneManager.register_priority_listener(
    signal_name: StringName,
    callable: Callable,
    priority: int   # 使用 listener_priority_palette enum: HIGHEST=0 / NORMAL=100 / LOWEST=999
) -> int   # 返回 handle

SceneManager.unregister_priority_listener(handle: int) -> void
```

### 信号分类（priority vs plain）

| 信号 | 模式 | 默认订阅者 priority |
|---|---|---|
| `dialogue_entered(letter_id: StringName)` | priority | letter-data=HIGHEST(0), Audio=NORMAL, Lighting=NORMAL |
| `dialogue_exited(letter_id: StringName, completed: bool)` | priority | letter-data=HIGHEST(0), Audio=NORMAL, Lighting=NORMAL |
| `residual_state_entered(location: int)` | priority | letter-data=HIGHEST(0)（S4 写保护启用必须最早）, Lighting=NORMAL, Audio=NORMAL, UI=NORMAL |
| `location_loaded(location: int)` | priority | Path Events=HIGHEST(0), Trigger=NORMAL, Audio=NORMAL |
| `scene_changed(from: Variant, to: Variant, style: int)` | plain | 任意下游 .connect() |
| `transition_started(style: int)` | plain | 视觉信号 |
| `transition_completed()` | plain | 视觉信号；Save 若需 .connect() |

### 关键约束
- listener_priority_palette enum 与 time-calendar D5 锁定的同款常量（HIGHEST=0 / NORMAL=100 / LOWEST=999）— registry 已注册，本 GDD 直接复用不重定义
- 同 priority 内顺序 undefined contract（与 DayManager 同款；如需严格顺序在 ADR 中分配独立数值 90 / 110）
- `PriorityListenerMixin` 由 architecture phase 决定具体实现（GDScript inheritance vs composition vs `Object` 工具类）— **本 GDD 只承诺 API 接口形态**
- letter-data 在 dialogue_entered/exited/residual_state_entered 必须订阅 HIGHEST(0) 是 letter-data § 状态独占写者契约的运行时延伸（letter-data line 279 + § AC line 612 镜像）

### 拒绝方案
- **B plain .connect()**：与 time-calendar D5 全项目拒绝的"隐式 autoload 顺序"同款问题
- **C EventBus autoload**：与 DayManager 直发模式不一致，两套模式并存降低可读性；如未来真出现解耦需求走 ADR 单独引入

*Locked: 2026-05-16*

---

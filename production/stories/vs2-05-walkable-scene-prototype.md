# VS2-05: E 最小可走场景原型（家→路径→1户门口）

## Metadata

| Field | Value |
|-------|-------|
| **ID** | VS2-05 |
| **Sprint** | 2 |
| **Status** | Done |
| **Priority** | must-have |
| **Estimate** | 2.0 days |
| **Owner** | godot-specialist + godot-gdscript-specialist |
| **Created** | 2026-05-21 |
| **Depends On** | VS1-02 (暖光 baseline), VS2-03 (DayManager lifecycle), scene-management GDD (D1 + D2 locked) |
| **Blocks** | VS2-07 (Player Controller 输入抽象层 — 本 story 先提供最小实现供 VS2-07 拆解抽象层) |

---

## Objective

创建《末班邮差》第一个可走场景原型（独立 Godot 4.6 工程），验证三件事：

1. **FAMILY_HOME → STREET → GRANDMA_HOUSE 三场景 FADE_BLACK 切换**可行
2. **2D 平台角色在场景内可行走 + 到门口触发切换**（最小 PlayerController 实现）
3. **LocationID enum 实例化**与 scene-management GDD D2 对齐

**不是目标**：不在本 prototype 中实现 dialogue 系统 / 动画 / 逐帧像素美术 / Save-Load / Priority Listener bus。

---

## Scope — 最小可走三角

```
[FamilyHome 内部]          [Street 路径]           [GrandmaHouse 门口]
  960×540 viewport           1920×540 横版            960×540 viewport
  深褐底 + CanvasModulate     暗色底 + 1 盏 PointLight2D   深褐底 + 门口 trigger
  玩家从左侧 spawn           玩家从左侧 spawn         玩家从左侧 spawn
  右侧 exit_zone            左/右 exit_zone          左侧 exit_zone
       │                         │                        │
       └── FADE_BLACK ──▶ STREET ◀── FADE_BLACK ──────────┘
```

### 场景列表（3 个 .tscn）

| LocationID | 文件名 | 尺寸 | 说明 |
|---|---|---|---|
| `FAMILY_HOME` | `family_home.tscn` | 960×540 | 家内 — 深褐底 + 暖光窗户 PointLight2D + 玩家 spawn + 右侧 exit_zone |
| `STREET` | `street.tscn` | 1920×540 | 街道 — 暗色底 + 1 盏路灯 PointLight2D + 左侧 exit_zone(FAMILY_HOME) + 右侧 exit_zone(GRANDMA_HOUSE) |
| `GRANDMA_HOUSE` | `grandma_house.tscn` | 960×540 | 老奶奶家门口 — 深褐底 + 门口 trigger zone + 左侧 exit_zone(STREET) |

---

## Acceptance Criteria

### AC #1 — LocationID enum 对齐 D2

**GIVEN** 项目启动，**WHEN** 读 `location_id.gd`，**THEN**：
- `enum LocationID` 包含 `FAMILY_HOME = 0`、`STREET = 1`、`GRANDMA_HOUSE = 2`
- `LOCATION_PATHS: Dictionary` 将每个 enum 值映射到 `res://scenes/` 下的 `.tscn` 路径
- 新增地点只在 enum 末尾追加（D2 锁定永不复用 int 值）

### AC #2 — 三场景 FADE_BLACK 切换

**GIVEN** 玩家在 STREET 场景，**WHEN** 走到右侧 exit_zone 触发 `transition_to(GRANDMA_HOUSE, FADE_BLACK)`，**THEN**：
- 黑场淡出 → 新场景加载 → 黑场淡入，总耗时 ≤ 1.5s
- 玩家出现在 GRANDMA_HOUSE 的 spawn_point
- 无 crash / 无黑屏死锁

### AC #3 — 玩家可行走

**GIVEN** 玩家在任意 walking 场景，**WHEN** 按 WASD / 方向键，**THEN**：
- 角色在 X 方向水平移动（2D side-view walk）
- 不会走出场景边界（简单 clamp 或 invisible wall）
- 角色底部有暖光矩形（placeholder，不需像素美术）

### AC #4 — Exit Zone 触发

**GIVEN** 玩家角色进入 exit_zone Area2D，**WHEN** zone 被触发，**THEN**：
- `SceneManager.transition_to(target_location_id, FADE_BLACK)` 被调用
- transition_to 返回后新场景加载完成

### AC #5 — SceneManager autoload 独立于场景树

**GIVEN** 场景切换期间，**WHEN** 旧场景被销毁，**THEN**：
- SceneManager autoload 仍然存活（不被 scene_tree 销毁）
- 新场景加载后 SceneManager 可继续接收 transition_to 调用

### AC #6 — Engine 实证

**GIVEN** prototype 完成，**WHEN** 在 Godot 4.6.2-stable (Windows x64) 下 headless 运行测试，**THEN**：
- SceneManager 单元测试 ≥ 6 条全绿
- PlayerController 单元测试 ≥ 3 条全绿
- 手动验证（可选）：3 个场景之间可来回切换

---

## Technical Notes

### Engine 参考（必须查）

- `docs/engine-reference/godot/modules/input.md` — 4.6 dual-focus（本 prototype 仅 WASD，暂不涉及 focus 切换）
- `docs/engine-reference/godot/modules/rendering.md` — glow 在 tonemap 之前处理（4.6 变化）
- VS1-02 暖光 spike baseline（`prototypes/warm-glow-spike/`）— 复用 WindowLight / CanvasModulate / WorldEnvironment glow 参数

### 架构约束（scene-management GDD D1 + D2 + D3）

- SceneManager 是 autoload，全局唯一，脱离场景树
- FADE_BLACK 由 SceneManager 自有 CanvasLayer（layer=100）提供
- `transition_to(location: LocationID, style: TransitionStyle) -> Signal` — 返回 transition_completed
- LocationID enum + LOCATION_PATHS 字典由 SceneManager 持有
- Dialogue 场景不进本 prototype scope

### Placeholder 美术

- 所有场景用 ColorRect 深褐底 + PointLight2D 暖光
- 角色用 32×48 ColorRect（深褐 + 底部暖光小矩形）
- 门口 trigger zone 用半透明 ColorRect 可视化（调试用）

### Testing Strategy

- `tests/unit/core/scene_manager_test.gd` — SceneManager 单元测试（LocationID 映射、transition_to 返回类型、状态枚举）
- `tests/unit/gameplay/player_controller_test.gd` — PlayerController 单元测试（输入→位移、边界 clamp、exit_zone 交互）

---

## Out of Scope

| 项目 | 原因 |
|---|---|
| Dialogue 进出（FADE_DISSOLVE） | VS2-05 只做 FADE_BLACK 镇内切换 |
| PlayerController 输入抽象层 | VS2-07 scope — 本 prototype 提供最小 WASD 实现供 VS2-07 拆解 |
| DayManager 时间推进 | VS2-03 已 done，本 prototype 不集成 |
| Pixel art / 动画 | placeholder 几何体 |
| Save-Load | VS2-09 scope |
| Priority Listener bus | architecture phase 实现 |
| ESC menu / CanvasLayer 层级 | 无 UI 需求 |

---

## Estimate Breakdown

| 步骤 | 估计 | 说明 |
|---|---|---|
| 原型工程搭建 + project.godot | 15 min | 参照 warm-glow-spike 工程结构 |
| LocationID enum + SceneManager autoload | 30 min | 最小 FADE_BLACK 实现 |
| 3 个 .tscn 场景 + exit_zone | 30 min | ColorRect + Area2D |
| PlayerController 最小实现 | 30 min | WASD + clamp + 触发 zone |
| 测试编写 + 运行 | 30 min | GdUnit4 |
| **总计** | ~2.5h（0.3d） | 远低于 2.0d 时盒 |

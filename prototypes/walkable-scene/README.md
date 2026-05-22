# Walkable Scene Prototype (VS2-05)

> **Status**: Concluded · 2026-05-21 · 15/15 GdUnit4 PASS
> **Created**: 2026-05-21
> **Sprint**: 2
> **Engine**: Godot 4.6.2-stable (Forward+)

## Hypothesis

《末班邮差》的最小可行走三角（家→街道→1户门口）可以在 Godot 4.6 下用
FADE_BLACK 场景切换 + 最小 PlayerController 验证。验证三件事：

1. **SceneManager autoload** 与 scene-management GDD D1/D2/D3 对齐
2. **LocationID enum** 可稳定引用 3 个 walking 场景
3. **玩家可以走动 + 触发出口 zone 进行场景切换**

## How to Run

1. 用 Godot 4.6 打开 `prototypes/walkable-scene/project.godot`
2. 按 F5 运行（默认进入 FAMILY_HOME）
3. WASD / 方向键移动角色
4. 走到右侧出口标签 → FADE_BLACK 切到 STREET
5. 在 STREET 走左/右出口 → 回家或去奶奶家门口

### 运行测试

```bash
# Windows
godot --headless --path prototypes/walkable-scene -- --run-tests
```

## Scenes

| LocationID | 场景 | 尺寸 | 出口 |
|---|---|---|---|
| FAMILY_HOME (0) | family_home.tscn | 960×540 | 右 → STREET |
| STREET (1) | street.tscn | 1920×540 | 左 → FAMILY_HOME / 右 → GRANDMA_HOUSE |
| GRANDMA_HOUSE (2) | grandma_house.tscn | 960×540 | 左 → STREET |

## Architecture

- **SceneManager**: autoload，FADE_BLACK + INSTANT 过渡，CanvasLayer layer=100
- **LocationId**: class_name，LocationID enum + LOCATION_PATHS 字典
- **PlayerController**: CharacterBody2D，WASD，120px/s，边界 clamp
- **ExitZone**: Area2D，进入时调用 SceneManager.transition_to()

## Key Learnings (updated during development)

1. scene-management GDD D1/D2/D3 的最小可行走验证通过
2. FADE_BLACK 0.4s out + 0.4s in 的节奏在 prototype 下工作正常
3. LocationID enum + LOCATION_PATHS 字典模式可扩展
4. PlayerController 与 SceneManager 解耦（只通过 ExitZone 间接调用）

## 踩坑记录（VS2-05 试玩中暴露 — 写入正式 GDD 时必须吸收）

### 坑 1：`class_name X` 必须显式 `extends Y`
- **现象**：`class_name LocationId` 单独一行，Godot 4.6 解析时抛 "Identifier 'LocationId' not declared"
- **修复**：补 `extends RefCounted`（即使继承默认值也要写）
- **教训**：Godot 4.6 GDScript 解析依赖显式 extends 才能注册 class_name

### 坑 2：测试文件需 `preload(...)` 才能识别 class_name
- **现象**：global_script_class_cache.cfg 已包含 LocationId，但测试文件仍报 "not declared"
- **修复**：测试文件顶部 `const _LocationIdScript = preload("res://scripts/location_id.gd")`
- **教训**：global script class cache 在 GdUnit4 测试上下文中不可靠

### 坑 3：GdUnit4 API 名差异（vs 直觉命名）
- `is_greater_equal`（不是 `is_greater_or_equal`）
- `contains_keys([...])`（不是 `contains_key(x)`，且参数是 Array）
- `starts_with`（不是 `begins_with`）

### 坑 4：Godot 4.6 .tscn 中 `group = "player"` 不是合法语法
- **现象**：场景里写 `group = "player"`，运行时 `is_in_group("player")` 返回 false
- **修复**：用 `groups = ["player"]`，或干脆不依赖 group 改用 `body is CharacterBody2D` 判断
- **教训**：Godot 4.6 `.tscn` 节点声明组用复数 `groups` 数组语法

### 坑 5：StaticBody2D 也会触发 Area2D.body_entered
- **现象**：场景一加载，ExitZone 立刻被 `Ground` / `RightWall` 触发，玩家还没动就切场景
- **修复**：用 collision_layer / collision_mask 隔离 — Player 占 layer 2，ExitZone mask=2，walls/ground 留在 layer 1
- **教训**：Area2D 默认 mask=1 会监听所有 layer 1 的物体（包括 walls/ground），必须显式过滤

### 坑 6：宽场景的 Camera2D 必须挂在 Player 下，且不能多 Camera enabled
- **现象**：STREET 1920×540，Camera2D 固定在 (960, 270)，玩家走到 X=1440 后出画面
- **修复**：Camera2D 挂到 Player 节点下 + 设 `position_smoothing_enabled = true` + 旧的固定 Camera 设 `enabled = false`
- **教训**：2D 横版宽于 viewport 的场景必须用 follow camera

### 坑 7：`previous_location_id` 必须在 `change_scene_to_file` **之前** 更新
- **现象**：从奶奶家回街道，玩家 spawn 在街道**左侧**而不是右侧（错误方向）
- **根因**：`change_scene_to_file` 调用瞬间，新场景的 `_ready()` 立刻执行；如果 `previous_location_id` 在 fade_in 完成后才更新，新场景读到的还是初始值 -1，永远走 default 分支
- **修复**：在 `_do_scene_switch()` 调用 `change_scene_to_file` **之前** 就更新 `previous_location_id` 和 `current_location_id`
- **教训**：跨场景共享状态必须在场景切换前提交，不能放在 fade_in 完成回调里

### 坑 8：Camera2D `top_level` / 多场景共存
- 每个场景都有 Camera2D 时，第一个 `enabled` 的会接管。要么场景级 Camera 全 disable，要么 Player 下 Camera 设 `make_current()` 显式接管

## Scope Limits

- 不做 dialogue 进出（FADE_DISSOLVE）
- 不做动画 / pixel art
- 不做 Save-Load
- 不做 Priority Listener bus
- 不做 ESC menu

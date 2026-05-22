# VS2-07: E Player Controller 输入抽象层

## Metadata

| Field | Value |
|-------|-------|
| **ID** | VS2-07 |
| **Sprint** | 2 |
| **Status** | In Progress |
| **Priority** | should-have |
| **Estimate** | 1.0 day |
| **Owner** | godot-specialist + godot-gdscript-specialist |
| **Created** | 2026-05-21 |
| **Depends On** | VS2-05 (walkable-scene 原型), ADR-0013 (InputAbstraction 架构), ADR-0002 (autoload 顺序) |
| **Blocks** | VS2-09 (Save/Load 集成 — 需要 ConfigFile 持久化模型) |

---

## Objective

将 VS2-05 中直接调用 `Input.get_axis()` 的最小 PlayerController，迁移至 **ADR-0013 定义的 InputAbstraction 架构**——实现 Dual-Focus 输入抽象层，统一处理键鼠/手柄输入，支持 FocusMode 动态切换。

**核心目标**：
1. **实现 InputAbstraction autoload**（ADR-0013 D-1）— FocusMode enum + focus_mode_changed signal + ConfigFile 持久化
2. **改造 PlayerController** — 从直接 Input 读取改为接收 InputAbstraction 的抽象输入信号/查询
3. **autoload 顺序对齐 ADR-0002** — InputAbstraction index=5（SaveSystem 之后，GameFlow 之前）
4. **GdUnit4 测试覆盖** — InputAbstraction 状态机 + PlayerController 输入响应

**不是目标**：
- 不实现完整的 Action Remapping UI（只留 ConfigFile 接口）
- 不实现手柄震动/LED 等高级功能
- 不涉及 Dialogue 系统的输入屏蔽（VS2-06 范围）

---

## Scope

### 交付物清单

| 文件 | 路径 | 说明 |
|------|------|------|
| InputAbstraction | `src/core/input_abstraction.gd` | Node autoload（ADR-0013 D-1） |
| PlayerController 更新 | `src/gameplay/player_controller.gd` | 对接 InputAbstraction |
| project.godot 更新 | `project.godot` | [autoload] section 追加 InputAbstraction |
| 单元测试 | `tests/unit/core/input_abstraction_test.gd` | FocusMode 切换、持久化、信号 |
| 单元测试 | `tests/unit/gameplay/player_controller_input_test.gd` | 输入响应、速度应用、边界 |

### 移除/迁移

- **移除**: `prototypes/walkable-scene/` 内的临时 Input 读取逻辑（原型代码不迁移，重写至生产标准）
- **新建**: 生产目录 `src/core/input_abstraction.gd`（非原型迁移）

---

## Acceptance Criteria

### AC #1 — InputAbstraction Autoload 实现

**GIVEN** 项目启动，**WHEN** InputAbstraction._ready() 执行，**THEN**：
- 加载 `user://settings.cfg` 恢复 `last_focus_mode`（默认 POINTER）
- `_current_mode` 设为恢复值
- 若配置文件不存在，静默使用 POINTER 默认值

### AC #2 — FocusMode 切换检测

**GIVEN** 游戏运行中，**WHEN**：
- 鼠标移动事件触发 → 当前模式 POINTER 保持不变；非 POINTER 时切换为 POINTER
- 键盘/手柄事件触发 → 当前模式 KEYBOARD_GAMEPAD 保持不变；非 KEYBOARD_GAMEPAD 时切换为 KEYBOARD_GAMEPAD

**THEN**：
- 模式实际变化时 emit `focus_mode_changed(new_mode)` 信号
- 模式未变化时**不** emit（防抖动）

### AC #3 — PlayerController 输入响应

**GIVEN** PlayerController 实例在 walking 场景，**WHEN**：
- 按 A/D 或 ←/→ 或 手柄左摇杆水平推

**THEN**：
- `horizontal_input: float` 范围 [-1.0, 1.0] 正确反映输入强度
- 无输入时值为 0.0
- 多键同时按下行为与 Godot Input.get_axis 一致（后按优先或叠加）

### AC #4 — 移动速度与边界

**GIVEN** PlayerController 接收非零 horizontal_input，**WHEN** _physics_process(delta)，**THEN**：
- `velocity.x = horizontal_input * move_speed`
- 应用后 clamp 在场景边界内
- 调用 `move_and_slide()`

### AC #5 — Autoload 顺序对齐

**GIVEN** `project.godot [autoload]` section，**WHEN** 读取顺序，**THEN**：
1. DayManager
2. SceneManager
3. LetterDataSystem
4. ResidentProfile
5. **SaveSystem**
6. **InputAbstraction**（新增，index=5）
7. **GameFlow**（index=6）

（符合 ADR-0002 D-1 + D-2 amendment 2026-05-18）

### AC #6 — ConfigFile 持久化

**GIVEN** 玩家操作导致 FocusMode 切换（如鼠标动后按键），**WHEN** 模式变化生效，**THEN**：
- `user://settings.cfg` section `[input]` key `last_focus_mode` 更新为新值
- 写入在切换后 deferred 执行（避免每帧写文件）
- 游戏重启后恢复上次模式

### AC #7 — GdUnit4 测试全绿

**GIVEN** 测试运行命令，**WHEN** `godot --headless --script tests/gdunit4_runner.gd`，**THEN**：
- InputAbstraction 测试 ≥ 6 条 PASS（初始化、切换检测、信号触发、持久化读写、防抖动、边界值）
- PlayerController 输入测试 ≥ 4 条 PASS（输入→速度映射、零输入停止、边界 clamp、方向 facing）
- 总耗时 < 5s（本 scope 轻量）

---

## Technical Notes

### Engine 参考

- `docs/engine-reference/godot/modules/input.md` — Godot 4.6 dual-focus 系统
- ADR-0013 D-1 — InputAbstraction 接口定义（specialist fix：extends Node，非 Object）
- ADR-0002 D-2 — autoload 顺序偏序契约
- ADR-0002 D-5 — CI lint REQUIRED_AUTOLOADS 需同步更新

### 架构约束

- **extends Node**：InputAbstraction 必须是 Node autoload，`_input(event)` 虚方法需要场景树成员身份
- **ConfigFile**：标准 Godot 配置持久化，非 SaveData root（跨档继承设置）
- **deferred write**：用 `call_deferred("_save_settings")` 或 timer 避免每帧磁盘 I/O

### Input Map 设计（简化 VS 版）

```gdscript
# project.godot [input] section 需预定义
move_left = A, Left Arrow, Joypad Left Stick Left
move_right = D, Right Arrow, Joypad Left Stick Right
interact = E, Joypad A (South)
menu = Esc, Joypad Start
```

### 与 VS2-05 的关系

VS2-05 的 `prototypes/walkable-scene/scripts/player_controller.gd` **不直接迁移**，而是作为参考重新实现生产版本：
- VS2-05：最小实现，直接 `Input.get_axis`，placeholder 质量
- VS2-07：生产标准，对接 InputAbstraction，完整文档+测试

### 命名规范

- `move_speed: float` — @export，默认 120.0
- `horizontal_input: float` — 运行时只读（由 InputAbstraction 更新）
- `boundary_left/right: float` — @export，场景边界
- `get_facing() -> int` — -1/0/1 表示面向

---

## Out of Scope

| 项目 | 原因 |
|------|------|
| Action Remapping UI | 超 VS 范围；只留 ConfigFile 接口 |
| 手柄震动/LED | 超 VS 范围 |
| Dialogue 输入屏蔽 | VS2-06 对话系统范围；InputAbstraction 只提供模式检测，不处理高层状态 |
| 鼠标光标隐藏/锁定 | 非走路游戏核心；保留系统默认 |
| Touch 支持 | technical-preferences 已排期 None |

---

## Estimate Breakdown

| 步骤 | 估计 | 说明 |
|------|------|------|
| InputAbstraction 核心实现 | 45 min | FocusMode + _input + signal + ConfigFile |
| project.godot autoload 更新 | 10 min | ADR-0002 顺序对齐 |
| PlayerController 生产版 | 30 min | 对接 InputAbstraction，边界处理 |
| 测试编写 | 30 min | GdUnit4，mock/spy Input 事件 |
| 运行验证 | 15 min | 手动 F5 + headless 测试 |
| **总计** | ~2h（0.25d） | 远低于 1.0d 时盒 |

---

## Done Evidence（完成后填写）

| 项 | 值 |
|---|---|
| 实现文件 | `src/core/input_abstraction.gd`（116 行） |
| 实现文件 | `src/gameplay/player_controller.gd`（60 行） |
| 测试文件 | `tests/unit/core/input_abstraction_test.gd`（8 tests） |
| 测试文件 | `tests/unit/gameplay/player_controller_input_test.gd`（8 tests） |
| project.godot | autoload: InputAbstraction="*res://src/core/input_abstraction.gd" (index=5) |
| Engine 实证 | Godot 4.6.2-stable build `71f334935`，Windows x64 |
| **测试结果** | **100/100 PASSED ✅ · 0 errors / 0 failures / 0 flaky / 0 skipped / 0 orphans · 21s 826ms** |
| Test runner | `Godot_v4.6.2-stable_win64.exe --no-window --no-header -s addons/gdUnit4/bin/GdUnitCmdTool.gd -a tests/unit` |
| Reports | `reports/report_36/results.xml` + `reports/report_36/index.html` |
| AC 覆盖 | AC #1 ✅ / AC #2 ✅ / AC #3 ✅ / AC #4 ✅ / AC #5 ✅ / AC #6 ✅ / AC #7 ✅ |
| 实耗 | ~30 min（1.0d 时盒 / 大量节余） |
| 关键修复 | class_name 不能与 autoload 同名 → 改为 `InputAbstractionAutoload` |
| Godot 路径（记住） | `E:\Godot_v4.6.2-stable_win64.exe\Godot_v4.6.2-stable_win64.exe` |


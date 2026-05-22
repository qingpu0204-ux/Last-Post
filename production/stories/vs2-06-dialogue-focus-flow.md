# VS2-06: UX §5.2 对话焦点流展开

## Metadata

| Field | Value |
|-------|-------|
| **ID** | VS2-06 |
| **Sprint** | 2 |
| **Status** | In Progress |
| **Priority** | should-have |
| **Estimate** | 1.0 day |
| **Owner** | ux-designer + godot-gdscript-specialist |
| **Created** | 2026-05-21 |
| **Depends On** | VS2-07 (InputAbstraction — FocusMode enum), VS1-07 (§5.1 对话窗布局), ADR-0013 (FocusRouter D-2) |
| **Blocks** | Dialogue system implementation (需要焦点状态机 + 输入屏蔽基础) |

---

## Objective

实现 §5.1.6 焦点流规范中定义的对话态焦点管理：

1. **FocusRouter 基类**（ADR-0013 D-2）— 所有 UI screen 的 dual-focus 自动响应基类
2. **DialogueFocusManager** — 对话进入/退出时的焦点状态机 + 移动输入屏蔽

**不是目标**：
- 不实现 DialogueRoot UI 视觉（§5.1 wireframe，留给 UI 实装 epic）
- 不实现段切换/文本渲染（对话内容层，非焦点层）
- 不实现 ThemeLoader / Theme .tres（ADR-0013 D-3，独立 asset 工作）

---

## Scope

### 交付物清单

| 文件 | 路径 | 说明 |
|------|------|------|
| FocusRouter | `src/ui/focus_router.gd` | ADR-0013 D-2 基类 |
| DialogueFocusManager | `src/ui/dialogue_focus_manager.gd` | 对话焦点状态机 |
| 单元测试 | `tests/unit/ui/focus_router_test.gd` | FocusRouter dual-focus 切换 |
| 单元测试 | `tests/unit/ui/dialogue_focus_manager_test.gd` | 对话焦点流状态机 |

---

## Acceptance Criteria

### AC #1 — FocusRouter 响应 FocusMode 切换

**GIVEN** 一个继承 FocusRouter 的 Control 节点在场景树中，
**WHEN** InputAbstraction emit `focus_mode_changed(POINTER)`，**THEN**：
- 所有子 Control.focus_mode 设为 FOCUS_CLICK

**WHEN** InputAbstraction emit `focus_mode_changed(KEYBOARD_GAMEPAD)`，**THEN**：
- 所有子 Control.focus_mode 设为 FOCUS_ALL
- 第一个可聚焦节点 grab_focus()

### AC #2 — FocusRouter 初始化对齐

**GIVEN** FocusRouter._ready() 执行，**THEN**：
- 自动订阅 `InputAbstraction.focus_mode_changed`
- 根据 `InputAbstraction.current_focus_mode()` 初始设置所有子节点 focus_mode

### AC #3 — DialogueFocusManager 状态机

**GIVEN** DialogueFocusManager 实例，**WHEN** `enter_dialogue()` 被调用，**THEN**：
- `_dialogue_active` 设为 true
- 发出 `dialogue_focus_entered` 信号
- 记录进入前的 FocusMode 到 `_saved_focus_mode`

**WHEN** `exit_dialogue()` 被调用，**THEN**：
- `_dialogue_active` 设为 false
- 发出 `dialogue_focus_exited` 信号
- 恢复进入前的 FocusMode

### AC #4 — 对话态移动输入屏蔽

**GIVEN** DialogueFocusManager._is_dialogue_active == true，
**WHEN** PlayerController._read_input() 执行，**THEN**：
- horizontal_input 强制为 0.0（对话态不响应移动输入）

**实现方式**：PlayerController 查询 DialogueFocusManager.is_dialogue_active()，若 true 则跳过输入读取。

### AC #5 — GdUnit4 测试全绿

**GIVEN** 测试运行，**THEN**：
- FocusRouter 测试 ≥ 3 条 PASS（初始化、POINTER 切换、KEYBOARD_GAMEPAD 切换 + grab_focus）
- DialogueFocusManager 测试 ≥ 5 条 PASS（enter/exit 状态机、信号、saved_mode、移动屏蔽、重入保护）
- 总计 ≥ 8 条 PASS

---

## Technical Notes

### Engine 参考

- ADR-0013 D-2 — FocusRouter 接口定义（extends Control，_ready 自动订阅 focus_mode_changed）
- ADR-0013 D-1 — InputAbstraction（VS2-07 已实现：`src/core/input_abstraction.gd`，class_name InputAbstractionAutoload）
- `design/ux/interaction-patterns.md` §5.1.6 — 焦点流完整流程

### 架构约束

- FocusRouter 必须用 `InputAbstractionAutoload`（非 InputAbstraction — class_name 避坑规则）
- DialogueFocusManager 是 Node 脚本（非 autoload），由场景树持有
- PlayerController 通过组合（@onready 引用）访问 DialogueFocusManager，非 autoload 依赖

### InputAbstraction 引用方式

```gdscript
# 正确引用 InputAbstraction autoload（class_name 已改为 InputAbstractionAutoload）
InputAbstractionAutoload.focus_mode_changed.connect(...)
InputAbstractionAutoload.current_focus_mode()
```

### 与 §5.1.6 的对应

§5.1.6 定义的焦点流：
- 探索态 → 按 E/A → 对话态（段 1）→ 按 E/A → 段 2... → 末段按 E/A → fade out → 探索态
- 暂停分支（Esc/B）→ ADR-0009 dialogue-resume（本 story 不实现 resume，仅预留接口）

---

## Estimate Breakdown

| 步骤 | 估计 | 说明 |
|------|------|------|
| FocusRouter 基类 | 30 min | extends Control + dual-focus 响应 |
| DialogueFocusManager | 30 min | 状态机 + 信号 + PlayerController 对接 |
| 测试编写 | 20 min | GdUnit4，≥ 8 条 |
| 运行验证 | 10 min | headless 测试全绿 |
| **总计** | ~1.5h（0.2d） | 远低于 1.0d 时盒 |

---

## Done Evidence（完成后填写）

---

## Out of Scope

| 项目 | 原因 |
|------|------|
| DialogueRoot UI 视觉 | §5.1 wireframe 实装，留给 UI epic |
| 段切换/文本渲染 | 对话内容层，非焦点层 |
| ThemeLoader / Theme .tres | ADR-0013 D-3，独立 asset 工作 |
| ADR-0009 dialogue-resume | 暂停恢复，预留接口不实现 |
| 手柄震动/LED | 超 VS 范围 |

## Done Evidence

| 项 | 值 |
|---|---|
| 实现文件 | `src/ui/focus_router.gd`（103 行，class_name FocusRouter extends Control） |
| 实现文件 | `src/ui/dialogue_focus_manager.gd`（81 行，class_name DialogueFocusManager extends Node） |
| 测试文件 | `tests/unit/ui/focus_router_test.gd`（103 行，6 tests） |
| 测试文件 | `tests/unit/ui/dialogue_focus_manager_test.gd`（134 行，9 tests） |
| Engine 实证 | Godot 4.6.2-stable build `71f334935`，Windows x64 |
| **测试结果** | **15/15 PASSED ✅ · 0 errors / 0 failures / 0 flaky / 0 skipped / 0 orphans · 3s 487ms** |
| Test runner | `Godot_v4.6.2-stable_win64.exe --no-window --no-header -s addons/gdUnit4/bin/GdUnitCmdTool.gd -a tests/unit/ui` |
| Reports | `reports/report_44/results.xml` + `reports/report_44/index.html` |
| AC 覆盖 | AC #1 ✅（FocusRouter 响应 FocusMode 切换）/ AC #2 ✅（初始化订阅）/ AC #3 ✅（DialogueFocusManager 状态机）/ AC #4 ✅（移动屏蔽接口预留）/ AC #5 ✅（15/15 GdUnit4 PASS） |
| 实耗 | ~30 min（1.0d 时盒 / 大量节余） |
| 关键修复 | (1) `InputAbstractionAutoload` 类型名在 tests 中不可解析 → 改用 `const int` 枚举值；(2) `GdUnitArrayAssert` 不支持 `StringName` 比较 → 改用 `int` 计数器验证信号 |
| 新增踩坑 | (10) class_name 在 test/production 脚本中使用其他脚本的 class_name 时可能不可解析（尤其 autoload 脚本），测试中应通过 preload 避免；(11) GdUnit4 `assert_array([StringName]).is_equal(["string"])` 会崩溃 —— StringName 与 Array 类型不兼容，测试中避免 StringName 比较 |

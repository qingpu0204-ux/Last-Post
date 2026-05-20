# Spike Report — AccessKit on Godot 4.6 (VS1-03)

| Field | Value |
|---|---|
| **Story** | VS1-03 — ADR-0013 AccessKit verification spike |
| **Engine Build** | Godot 4.6.2-stable.official build `71f334935`, Windows x64 |
| **Date** | 2026-05-20 |
| **Author** | godot-specialist (Claude Code) + 韩青璞 (manual run) |
| **Time Box** | 8h spike — completed in ~2h |
| **Verdict** | **NEEDS_AMENDMENT** — core a11y 机制 VERIFIED, ADR-0013 D-4 含结构性错误的 role 赋值模式 |

## TL;DR

- ✅ `Control.accessibility_name` 存在、可从 GDScript 写入、屏阅器可读。ADR-0013 承诺的"全 menu Control 屏阅可达"**主要机制成立**。
- ❌ `Control.accessibility_role` **不存在**。ADR-0013 D-4 例码中所有 `.accessibility_role = ROLE_*` 赋值都是**静默 no-op**。Role 由 Control 子类硬编码，用户无法覆写。
- 🎁 发现 4 个 ADR-0013 未提及的真实可用属性（`accessibility_live` + 3 个 NodePath 关系属性），其中 `accessibility_live` 对叙事独白播报极有价值。
- ⚠️ ADR-0013 假设的 `ROLE_LABEL` 与 `ROLE_GROUP` 不存在；正确值分别为 `ROLE_STATIC_TEXT` 和（推测）`ROLE_CONTAINER` / `ROLE_PANEL`。

## Test Setup

`prototypes/accesskit-spike/` —— 独立 Godot 4.6 子工程，Forward+ renderer，3 个 Control 测试实例（TestButton / TestLabel / TestLineEdit）。

`verify.gd` 在 `_ready()` 执行 4 类探针：
1. ClassDB 列出全部 AccessibilityRole 枚举值
2. 对每个 Control 用 `set/get` 字符串接口测 `accessibility_name` 写读
3. 对每个 Control 尝试 `set/get` `accessibility_role`
4. 对每个 Control 调 `get_property_list()` + 对 `Control` 基类调 `ClassDB.class_get_property_list()` 双源验证

运行命令（headless）：

```
"E:/Godot_v4.6.2-stable_win64.exe/Godot_v4.6.2-stable_win64.exe" --headless --path prototypes/accesskit-spike
```

## Findings

### F1 — `DisplayServer.AccessibilityRole` 枚举存在，46 个值

实证关键值节选：

| 序号 | 名称 | 备注 |
|---:|---|---|
| 0 | ROLE_UNKNOWN | |
| 1 | ROLE_DEFAULT_BUTTON | |
| 4 | **ROLE_STATIC_TEXT** | ← Label 真实 role（不是 ROLE_LABEL） |
| 5 | ROLE_CONTAINER | ← FoldableContainer 候选（不是 ROLE_GROUP） |
| 6 | ROLE_PANEL | ← FoldableContainer 候选 |
| 7 | **ROLE_BUTTON** | |
| 9 | ROLE_CHECK_BOX | |
| 11 | ROLE_CHECK_BUTTON | |
| 15 | ROLE_SLIDER | |
| 17 | ROLE_PROGRESS_INDICATOR | |
| 18 | **ROLE_TEXT_FIELD** | ← LineEdit |
| 19 | ROLE_MULTILINE_TEXT_FIELD | ← TextEdit |
| 36 | ROLE_MENU_BAR | |
| 37 | **ROLE_MENU** | |
| 38 | ROLE_MENU_ITEM | |
| 42 | ROLE_WINDOW | |
| 44 | ROLE_DIALOG | |
| 45 | ROLE_TOOLTIP | |

完整 46 项见 `prototypes/accesskit-spike/` 运行 stdout。

ADR-0013 D-4 假设的 5 个 role 值实测：

| ADR 假设 | 实测 | 真实值 |
|---|---|---|
| ROLE_BUTTON | ✅ PRESENT | =7 |
| ROLE_LABEL | ❌ ABSENT | 应改用 `ROLE_STATIC_TEXT` (=4) |
| ROLE_TEXT_FIELD | ✅ PRESENT | =18 |
| ROLE_MENU | ✅ PRESENT | =37 |
| ROLE_GROUP | ❌ ABSENT | 候选 `ROLE_CONTAINER` (=5) 或 `ROLE_PANEL` (=6)；FoldableContainer 实作时另测 |

### F2 — Control 真实暴露的 7 个 `accessibility_*` 属性

实证（实例 `get_property_list()` 与基类 `ClassDB.class_get_property_list("Control")` 双源一致）：

| 属性 | Variant 类型 | hint | 用途 |
|---|---|---|---|
| `accessibility_name` | String (4) | — | ARIA 主标签；屏阅器读出的名字 |
| `accessibility_description` | String (4) | — | 扩展描述 |
| `accessibility_live` | int (2) | enum `Off,Polite,Assertive` | **ARIA live region** —— 文本变化自动播报 |
| `accessibility_controls_nodes` | NodePath[] (28) | NodePath | 此控件"控制"哪些节点（aria-controls） |
| `accessibility_described_by_nodes` | NodePath[] (28) | NodePath | 用其他节点内容作描述（aria-describedby） |
| `accessibility_labeled_by_nodes` | NodePath[] (28) | NodePath | 用其他节点内容作名字（aria-labelledby） |
| `accessibility_flow_to_nodes` | NodePath[] (28) | NodePath | 屏阅器朗读流向覆写 |

**Button / Label / LineEdit 三类实例 `get_property_list()` 返回完全相同的 7 项**，不存在子类追加。

### F3 — `accessibility_role` 不是 Control 属性（关键修正）

三重独立验证均否定：

1. `node.set("accessibility_role", 7)` 后 `node.get("accessibility_role")` 返回 `null` (typeof=0=NIL) —— 三类 Control 全 reproduce
2. `get_property_list()` 不含 `accessibility_role` —— 三类全 reproduce
3. `ClassDB.class_get_property_list("Control")` 不含 `accessibility_role`

**结论**：role 不是用户可设属性，由 Control 子类**在 C++ 引擎层硬编码**报告给 AccessKit。Button → BUTTON，Label → STATIC_TEXT，LineEdit → TEXT_FIELD。

`DisplayServer.AccessibilityRole` 枚举公开是给 `DisplayServer.window_set_*` 与引擎内部子类声明用的，**不通过 Control 属性暴露给游戏代码**。

**对 ADR-0013 D-4 的实质影响**：
- L229 `%StartButton.accessibility_role = ...ROLE_BUTTON` —— **运行时 no-op**
- L232-233 `self.accessibility_role = ...ROLE_MENU` —— **同样 no-op**
- L237-238 契约"全 Button/LineEdit/Slider/CheckBox 必须有 `accessibility_name` + `accessibility_role`" —— 后半句**不可实现也无需实现**
- L239 "FoldableContainer 自动暴露 `accessibility_role = ROLE_GROUP`" —— ROLE_GROUP 不存在；FoldableContainer 是否自动 role + 真实 role 值待另测

### F4 — `accessibility_live` 对本项目极有价值（spike scope 外发现）

`accessibility_live` enum (`Off=0 / Polite=1 / Assertive=2`) 等价于 ARIA live region。

**对「末班邮差」的直接应用**：
- 「拾」内心独白浮现 → `accessibility_live = Polite`，屏阅器在用户阅读自然停顿处朗读新独白
- 信件状态变化（已送达 / 退件 / 误送） → `Polite` 通知
- 紧急 / 错误对话 → `Assertive` 立即打断当前朗读

**建议**：进 follow-up，G 组独白系统 GDD 与 ADR-0017 起草时纳入。

### F5 — 4 个 NodePath 关系属性（spike scope 外发现）

`accessibility_controls_nodes` / `described_by_nodes` / `labeled_by_nodes` / `flow_to_nodes` 提供**声明式 a11y 关系图**：

- 路线地图（#18）：节点 Button 用 `accessibility_described_by_nodes` 指向状态 Label
- Journal Book UI（#17）：标题 Label `accessibility_labeled_by_nodes` 互引用
- Settings 长表单：`accessibility_flow_to_nodes` 强制屏阅顺序绕过视觉布局

**建议**：进 follow-up，UI Framework epic 起跑时拟使用模式。

## Manual Verification (Windows Narrator)

> ✅ **PASS** — 2026-05-20 manual run（韩青璞 / Windows 11 Narrator）

**用户原话报告**：「一直说的是下划线啥的」

### 结论

Narrator 字面朗读 `accessibility_name` 字符串原值（即把下划线 `_` 作为 "underscore" 读出），例如 `MENU_TEST_BUTTON` 被读为类似 `"menu underscore test underscore button"`。

### 这证实了三件事

1. ✅ **AccessKit → Windows Narrator 端到端管道打通**：Narrator 读的是 `accessibility_name` 的值，**不是** Button 的 visible `text` 属性（否则会读 "Test Button"）
2. ✅ **Godot 4.6.2 `Control.accessibility_name` 真实进入 OS 屏阅器层**（不只是引擎内部存储）
3. ⚠️ **Implementation lesson —— `tr()` 翻译强制**：屏阅器字面朗读 `accessibility_name` 原始字符串。如果直接塞 i18n key（如 `MENU_START_GAME`），用户听到的就是 "menu underscore start underscore game" 这种乱码。ADR-0013 D-4 L228 已用 `tr()`，本结论确认这是**必须**模式而非可选

### 本 spike 未覆盖（移交 ADR-0013 implementation 阶段）

- 实际 i18n 翻译后中文字符串的 Narrator 朗读测试（中文 TTS 质量）
- 焦点切换 Narrator latency（spike 样本仅 3 控件，无观察到延迟）
- `accessibility_live = Polite` 实际播报行为
- Steam Deck SteamOS + Orca 屏阅兼容（ADR-0013 Risk #2 已列）

## Verdict

**ADR-0013 D-4 verification status: NEEDS_AMENDMENT**

- 核心 a11y 承诺机制成立（`accessibility_name` 路径）
- 所有 `accessibility_role` 赋值代码必须删除（运行时无效）
- "contract 要求 role 填充" 改为 "role 由子类自动报告，无需也无法 override"
- "Key Interfaces" 第 302-306 行 `accessible_name/role/description` 三行全错（命名错 + role 不存在），需替换为 F2 的 7 属性表

## ADR-0013 Amendments Required

待用户审批后由 godot-specialist 执行：

| # | ADR-0013 位置 | 修订内容 |
|---|---|---|
| A1 | Status (L4) | 更新 verification: D-4 BLOCKING → VERIFIED-WITH-AMENDMENTS（链接本 spike report） |
| A2 | D-4 Decision (L209-211) | 改为"全 menu Control 在 `_ready()` 中填充 `accessibility_name`（+ 可选 `accessibility_description` / `accessibility_live` / 4 个 `*_by_nodes`）；role 由 Control 子类自动报告，**不可且无需 override**" |
| A3 | D-4 API Verification Note (L213-217) | 替换为本 spike 实证结论 + 链接 |
| A4 | D-4 example code (L219-234) | 删除所有 `.accessibility_role = ...` 行；保留 `.accessibility_name = tr(...)` |
| A5 | D-4 contract (L236-239) | 删除 role 强制要求；FoldableContainer "ROLE_GROUP 自动暴露" 改为待实作时另测 |
| A6 | Key Interfaces (L302-306) | 替换 `accessible_name/role/description` 三行为 F2 的 7 属性真实表 |
| A7 | Verification Required (L18 #4) | BLOCKING → VERIFIED 2026-05-20，注脚链接本报告 |
| A8 | Verification Required (L18 #3 `tests/unit/ui/test_accesskit_menu.gd`) | 测试断言："accessibility_role 正确" → "控件子类正确（Button / LineEdit / etc.）" |

## Follow-ups（不阻塞本 spike）

进入 sprint 1 follow-up：

1. **`accessibility_live` 进 G 组独白系统约定** —— ADR-0017 Inner Monologue Template 起草时纳入
2. **`accessibility_*_nodes` 关系属性使用模式** —— UI Framework epic 起跑时拟定
3. **FoldableContainer 实测 role** —— D-5 Settings 章节折叠实作时另起 mini-spike
4. **Steam Deck Orca 屏阅兼容** —— Pre-Production 实机 manual test（ADR-0013 Risk #2 已列）
5. **engine-reference `modules/ui.md` 增补 7 属性表** —— 后续维护者参考

## Files Touched

- `prototypes/accesskit-spike/project.godot` (新建)
- `prototypes/accesskit-spike/main.tscn` (新建)
- `prototypes/accesskit-spike/verify.gd` (新建)
- `prototypes/accesskit-spike/README.md` (新建)
- `docs/spikes/accesskit-godot-4.6.md` (本文件)
- `docs/architecture/adr-0013-ui-architecture-accessibility.md` (待 amendment 批准)

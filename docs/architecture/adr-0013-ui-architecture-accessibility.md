# ADR-0013: UI Architecture + Accessibility Tier (Dual-Focus, AccessKit, Theme Strategy, Standard Tier)

## Status
Accepted (2026-05-19 — 属性名 `accessibility_*` 已由用户在 Godot 4.6 Inspector 实测确认；enum 路径 `DisplayServer.AccessibilityRole.ROLE_*` 留待 implementation story 启动时由 godot-specialist 在脚本编辑器自动补全中最终确认，详见 Verification Required #4)

**Amendment 2026-05-20 (VS1-03 spike)**: D-4 verification 完成 → 8 处 amendment 已应用（A1-A8）。**关键修正**：`Control.accessibility_role` 属性不存在；role 由 Control 子类硬编码上报。详见 `docs/spikes/accesskit-godot-4.6.md` 与 Verification Required #4。

## Date
2026-05-18

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | UI (Control nodes, Theme, Focus management, Accessibility) |
| **Knowledge Risk** | HIGH — 4.5/4.6 post-LLM-cutoff; 本 ADR 显式依赖 4.6 dual-focus system + 4.5 AccessKit + 4.5 FoldableContainer |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`, `docs/engine-reference/godot/modules/ui.md`, `breaking-changes.md` (UI dual-focus 4.6 / AccessKit 4.5 / FoldableContainer 4.5), `design/accessibility-requirements.md` (Standard tier 承诺) |
| **Post-Cutoff APIs Used** | (1) Godot 4.6 dual-focus: `Control.focus_mode` 区分 mouse/touch 与 keyboard/gamepad，两者可同时激活在不同 Control 上；(2) Godot 4.5 AccessKit: `Control.accessibility_name` / `Control.accessibility_description` / `Control.accessibility_live` + 4 个 `*_by_nodes` 关系属性 7 项总计暴露给 OS 屏幕阅读器（role 由 Control 子类硬编码，无 user property — 详见 D-4 与 spike report）；(3) Godot 4.5 FoldableContainer: 新 UI 节点用于可折叠章节（accordion 风格）；(4) Theme.set_font_size() / Theme.set_color() 4.0+ 稳定 API。**修正 (specialist fix)**: F8 InputAbstraction 必须为 Node autoload（extends Node），不可用 extends Object + static func _input() — 引擎只对场景树 Node 成员调用 _input() 虚方法 |
| **Verification Required** | (1) BLOCKING `tests/unit/ui/test_focus_router.gd` — FocusRouter 基类响应 F8.focus_mode_changed 正确切换 Control.focus_mode；(2) BLOCKING `tests/unit/ui/test_theme_variants.gd` — 3 套 Theme (75%/100%/150%) 字号比例正确、对比度通过 WCAG AA；(3) BLOCKING `tests/unit/ui/test_accesskit_menu.gd` — 全 menu Control 节点 `accessibility_name` 非空且经 `tr()` 翻译；控件子类正确（Button / Label / LineEdit / etc. — role 由子类自动报告，无 user property，**禁止断言 `accessibility_role`**）；(4) ✅ VERIFIED 2026-05-20 (VS1-03 spike) — godot-specialist 在 Godot 4.6.2-stable build `71f334935` 通过 `prototypes/accesskit-spike` 验证：`Control.accessibility_name` 真实存在且 Windows Narrator 端到端可读；`DisplayServer.AccessibilityRole` 46 个 ROLE_* 枚举值实存，但 **Control 不暴露 `accessibility_role` 属性**，role 由子类硬编码（详见 `docs/spikes/accesskit-godot-4.6.md`）；(5) MANUAL Steam Deck 7" 实机测试 — 100% Theme 字号 1m 距离可读；(6) MANUAL 屏幕阅读器测试 — NVDA/Narrator 可导航全 menu |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0002 Autoload Load Order (F6 GameFlow._ready() 末段调 F8.init() 注册 InputMap actions — architecture.md §2 Foundation 启动拓扑); ADR-0003 Priority Listener Bus (F8.focus_mode_changed signal 通过 bus 分发) |
| **Enables** | ADR-0014 2D Warm Glow (P4 Lighting reduced motion 模式依赖 UI settings 暴露); ADR-0017 Inner Monologue Template (Journal Book UI 28px 文本依赖本 ADR Theme 策略) |
| **Blocks** | UI Framework epic (#19) / Journal Book UI epic (#17) / Route Map UI epic (#18) — 全部需本 ADR Accepted 才能开始实现 |
| **Ordering Note** | 本 ADR 必须早于任何 UI screen 实现 epic 进入 Accepted；accessibility-requirements.md 已承诺 Standard tier，本 ADR 是该承诺的工程实现 |

## Context

### Problem Statement

项目需要 UI 架构决策覆盖 5 个关键问题：

1. **Godot 4.6 dual-focus 系统** — mouse/touch focus 与 keyboard/gamepad focus 现在分离，两者可同时激活在不同 Control 上。项目需键鼠主 + 手柄 partial 支持（technical-preferences + accessibility-requirements.md），必须显式建模两类 focus 切换。
2. **AccessKit menu 屏阅集成** — accessibility-requirements.md 承诺 Standard tier + above-tier AccessKit（Godot 4.5+ 原生免费）。需决定：哪些 Control 节点暴露 `accessibility_name`（role 由子类自动报告），如何在 _ready() 中填充。
3. **Theme 共享策略** — 22 MVP 系统中 5 个 UI 系统（#17 Journal / #18 Route Map / #19 Framework / #9 Audio settings / #7 Save/Load UI）。需决定：单一全局 Theme vs per-screen 独立 Theme。
4. **字号/对比度/缩放 a11y 实现** — accessibility-requirements.md 承诺：menu 24px / subtitle 32px / Journal 28px @ 1080p；对比度 4.5:1 (AA) / 7:1 (AAA)；UI scaling 75-150%。需决定：Theme 基础字号 + scale 缩放 vs 运行时 Theme 修改 vs 预生成多套 Theme。
5. **FoldableContainer 使用** — Godot 4.5 新增 accordion 风格可折叠容器。accessibility-requirements.md 未强制但 engine-reference 推荐用于 settings menu 章节。需决定：是否采用、用在哪些 UI。

**当前状态**：
- 0 ADR 覆盖 UI 层（ADR-0002/0003 仅覆盖 autoload + signal bus）
- accessibility-requirements.md 已承诺 Standard tier（293 行，20/22 系统 a11y 影响识别）
- architecture.md §5.7 F8 Input Abstraction 已预设 FocusMode enum + focus_mode_changed signal 接口（Provisional，待本 ADR 锁定）
- architecture.md §5.10 Engine API 风险汇总已标注 dual-focus / AccessKit / FoldableContainer 为 HIGH risk 4.5/4.6 post-cutoff API

**架构 review 定位**：architecture-review v10 (2026-05-18) 识别本 ADR 为 Pre-Production gate 3 项 must-have 之一（另 2 项：ADR-0014 Glow / ADR-0015 已被本 ADR 合并）。

### Constraints

- **Platform**: 仅 Steam (PC + Steam Deck Verified target) — 无 Xbox/PS5/iOS/Android
- **Input**: 键鼠主 + 手柄 partial（technical-preferences）
- **A11y tier**: Standard（含 2 above-tier：AccessKit menu 屏阅 + 暖光 reduced motion）
- **Engine**: Godot 4.6 pinned 2026-02-12 — 4.5/4.6 post-cutoff API 必须验证
- **Performance**: UI 不在 ADR-0001 performance budget 覆盖范围（UI 帧预算独立，暂无量化目标）
- **Timeline**: Pre-Production gate blocker — 必须在 Vertical Slice 前 Accepted

### Requirements

来自 accessibility-requirements.md Standard tier 承诺：

- 字号：menu 24px / subtitle 32px / Journal 28px @ 1080p；Steam Deck 7" 1280×800 物理可读
- 对比度：body 4.5:1 / large 3:1 (WCAG AA)；subtitle + Journal 7:1 (AAA)
- UI scaling：75-150%，默认 100%；HUD 与 menu 独立缩放
- 色盲模式：3 模式（Protanopia / Deuteranopia / Tritanopia）+ 非色唯一指示器审计
- 全输入重映射：keyboard/mouse + gamepad 独立重映射
- AccessKit menu 屏阅：全 menu Control 节点 `accessibility_name`（role 由 Control 子类自动报告）
- FoldableContainer：settings menu 可折叠章节（above-Standard，引擎推荐）
- Dual-focus：mouse hover 与 keyboard/gamepad focus 分离，两者可同时激活

## Decision

采用 **5-component UI 架构**：F8 Input Abstraction (dual-focus 抽象) + P1 UI Framework (FocusRouter 基类 + Theme 加载器) + per-screen 独立 Theme (3 套预生成 75%/100%/150%) + AccessKit 集成 (全 menu Control) + FoldableContainer (settings 章节)。

### D-1: Dual-Focus 抽象 (F8 Input Abstraction)

**决策**：F8 Input Abstraction 提供 FocusMode enum + focus_mode_changed signal，P1 UI Framework 提供 FocusRouter 基类响应切换。

> **Specialist Fix (2026-05-18)**: 原草案使用 `extends Object` + `static func _input()` — BLOCKING。
> `_input()` 是引擎对场景树 Node 成员调用的虚方法，Object 子类的 static 函数永远不会收到引擎 input 回调。
> 修正为 `extends Node` autoload + 实例方法。F8 加入 ADR-0002 autoload 列表末位（GameFlow 之前）。
> — godot-specialist validation 2026-05-18

**实现**（GDScript 4.6，锁定 architecture.md §5.7 Provisional 接口 — 修正版）：

```gdscript
# res://autoload/input_abstraction.gd (F8 — Node autoload)
# 注意：须在 project.godot [autoload] section 中注册为 Node autoload
class_name InputAbstraction extends Node

enum FocusMode { POINTER, KEYBOARD_GAMEPAD }

signal focus_mode_changed(new_mode: FocusMode)

var _current_mode: FocusMode = FocusMode.POINTER

func _ready() -> void:
    # autoload _ready() 自动调用，不需要 GameFlow 显式 init()
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    _detect_initial_mode()

func _detect_initial_mode() -> void:
    var last_mode := ConfigFile.new()
    last_mode.load("user://settings.cfg")
    _current_mode = last_mode.get_value("input", "last_focus_mode", FocusMode.POINTER)

func _input(event: InputEvent) -> void:
    # 引擎自动调用（Node 场景树成员）— 鼠标移动 → POINTER；键盘/手柄 → KEYBOARD_GAMEPAD
    if event is InputEventMouseMotion:
        if _current_mode != FocusMode.POINTER:
            _current_mode = FocusMode.POINTER
            focus_mode_changed.emit(_current_mode)
    elif event is InputEventKey or event is InputEventJoypadButton or event is InputEventJoypadMotion:
        if _current_mode != FocusMode.KEYBOARD_GAMEPAD:
            _current_mode = FocusMode.KEYBOARD_GAMEPAD
            focus_mode_changed.emit(_current_mode)

func current_focus_mode() -> FocusMode:
    return _current_mode
```

**ADR-0002 Autoload 列表更新（因本修正）**：
- F8 InputAbstraction 作为 Node autoload 加入 project.godot [autoload] section
- 推荐 index：GameFlow (index=5) 之前，SaveSystem (index=4) 之后 → F8 index = 5, GameFlow index = 6
- **待 ADR-0002 amendment 确认**（本 ADR 仅记录需求；ADR-0002 是 autoload 顺序权威来源）

**契约**：
- FocusMode.POINTER — 鼠标/触摸为主输入；UI Control.focus_mode = FOCUS_CLICK（鼠标点击获得焦点）
- FocusMode.KEYBOARD_GAMEPAD — 键盘/手柄为主输入；UI Control.focus_mode = FOCUS_ALL（方向键/Tab 导航）
- 任意 frame 只激活一个 FocusMode；emit focus_mode_changed 时全 UI 同步切换
- ConfigFile 持久化 last_focus_mode，下次启动恢复
- F8 不再需要 GameFlow 显式调用 init()；autoload _ready() 自动初始化
### D-2: FocusRouter 基类 (P1 UI Framework)

**决策**：P1 UI Framework 提供 FocusRouter 基类，所有 UI screen 继承并自动响应 focus_mode_changed。

```gdscript
# res://ui/focus_router.gd (P1 UI Framework)
class_name FocusRouter extends Control

func _ready() -> void:
    InputAbstraction.focus_mode_changed.connect(_on_focus_mode_changed)
    _apply_focus_mode(InputAbstraction.current_focus_mode())

func _on_focus_mode_changed(new_mode: InputAbstraction.FocusMode) -> void:
    _apply_focus_mode(new_mode)

func _apply_focus_mode(mode: InputAbstraction.FocusMode) -> void:
    match mode:
        InputAbstraction.FocusMode.POINTER:
            _set_all_focus_mode(Control.FOCUS_CLICK)
        InputAbstraction.FocusMode.KEYBOARD_GAMEPAD:
            _set_all_focus_mode(Control.FOCUS_ALL)
            var first_button := _find_first_focusable()
            if first_button:
                first_button.grab_focus()
```

**契约**：
- 所有 UI screen 继承 FocusRouter（main / pause / settings / journal / route map）
- POINTER → FOCUS_CLICK；KEYBOARD_GAMEPAD → FOCUS_ALL + grab_focus 第一 Button
- _ready() 自动订阅 focus_mode_changed

### D-3: Theme 策略 — Per-Screen 独立 × 3 套预生成

**决策**：每个 UI screen 独立 Theme resource，预生成 3 套 (75% / 100% / 150%) 对应 UI scaling。

**理由**：
- 单一全局 Theme 在 accessibility-requirements.md 20 系统差异（Journal 28px / menu 24px / subtitle 32px）难以 override
- 预生成避免运行时 Theme 修改触发大量 UI 重排
- Asset 膨胀可接受（3 × 5 ≈ 15 个 .tres，每个 ~10KB）

**目录**：

```
res://ui/themes/
  journal_75/100/150.tres   (Journal — 21/28/42px, 7:1)
  menu_75/100/150.tres      (Main/Pause/Settings — 18/24/36px, 4.5:1)
  route_map_75/100/150.tres (Route Map — 18/24/36px, 4.5:1)
  subtitle_75/100/150.tres  (Dialogue — 24/32/48px, 7:1)
  hud_100.tres              (HUD — 20px, 4.5:1, 无缩放)
```

**加载器**：

```gdscript
class_name ThemeLoader extends Object

enum ThemeVariant { SCALE_75, SCALE_100, SCALE_150 }

static func load_theme(screen_name: String, variant: ThemeVariant) -> Theme:
    var suffix := ["_75", "_100", "_150"][variant]
    return load("res://ui/themes/%s%s.tres" % [screen_name, suffix]) as Theme

static func get_current_variant() -> ThemeVariant:
    var settings := ConfigFile.new()
    settings.load("user://settings.cfg")
    var scale_pct := settings.get_value("accessibility", "ui_scale", 100)
    if scale_pct <= 75: return ThemeVariant.SCALE_75
    elif scale_pct >= 150: return ThemeVariant.SCALE_150
    else: return ThemeVariant.SCALE_100
```

**契约**：
- 每 UI screen _ready() 调 ThemeLoader.load_theme(screen_name, get_current_variant())
- Settings UI Scale slider 改 ConfigFile，下次进入 screen 生效（不支持运行时热切换）
- Steam Deck 默认 SCALE_100

### D-4: AccessKit 集成 — 全 Menu Control 节点

**决策**：全 menu Control 节点在 `_ready()` 中填充 `accessibility_name`（强制经 `tr()` 翻译）；可选 `accessibility_description` / `accessibility_live` / 4 个 `*_by_nodes` 关系属性。**Role 由 Control 子类自动报告，无需也无法 override**（Button → ROLE_BUTTON、Label → ROLE_STATIC_TEXT、LineEdit → ROLE_TEXT_FIELD —— 实测 2026-05-20）。

> **API Verified (2026-05-20, VS1-03 spike)**: 经 `prototypes/accesskit-spike` 在 Godot 4.6.2-stable build `71f334935` 实测（详见 `docs/spikes/accesskit-godot-4.6.md`）：
> - **Control 真实暴露 7 个 `accessibility_*` 属性**：`accessibility_name`（String）、`accessibility_description`（String）、`accessibility_live`（int: Off/Polite/Assertive）、`accessibility_controls_nodes` / `accessibility_described_by_nodes` / `accessibility_labeled_by_nodes` / `accessibility_flow_to_nodes`（NodePath[]）
> - **`accessibility_role` 不存在于 Control**：role 由 Control 子类（Button / Label / LineEdit / ...）在引擎 C++ 层硬编码上报。游戏代码**无法也无需** override；`set("accessibility_role", ...)` 是静默 no-op
> - **`DisplayServer.AccessibilityRole` 枚举确实公开（46 个值）**，但用途是 `DisplayServer.window_set_*` 等窗口级 API + 引擎内部子类声明，**不通过 Control 属性暴露给游戏代码**
> - **ROLE_LABEL / ROLE_GROUP 不存在**：实际值分别为 `ROLE_STATIC_TEXT` (=4) 和（推测）`ROLE_CONTAINER` (=5) / `ROLE_PANEL` (=6)
> - **`tr()` 翻译强制**：Windows Narrator 字面朗读 `accessibility_name` 字符串原值（下划线被读为 "underscore"），未翻译的 i18n key 直接导致屏阅器乱码

```gdscript
# 示例：res://ui/main_menu.gd
extends FocusRouter

func _ready() -> void:
    super._ready()
    _setup_accesskit()

func _setup_accesskit() -> void:
    # Role 由 Button / Label / LineEdit 子类自动报告 — 不要手动设置（属性不存在）
    %StartButton.accessibility_name = tr("MENU_START_GAME")
    %ContinueButton.accessibility_name = tr("MENU_CONTINUE")
    self.accessibility_name = tr("MENU_MAIN_TITLE")
    # 可选：屏阅器用户请求详情时读 description
    %StartButton.accessibility_description = tr("MENU_START_GAME_DESC")
```

**契约**：
- 全 Button/LineEdit/Slider/CheckBox 必须有 `accessibility_name`（**强制经 `tr()` 国际化** —— 屏阅器字面朗读原始字符串，未翻译的 i18n key 会被读出下划线）
- Container 节点（VBoxContainer 等）若作为逻辑分组需 `accessibility_name`
- **Role 由 Control 子类自动报告，禁止手动赋值** —— `Control.accessibility_role` 属性不存在；任何 `set("accessibility_role", ...)` 是静默 no-op
- FoldableContainer 的自动 role 真实值待 D-5 实作时另测（候选 `ROLE_CONTAINER` / `ROLE_PANEL`；**非 `ROLE_GROUP` —— 该值不存在**）

### D-5: FoldableContainer 使用 — Settings 章节

**决策**：Settings menu 使用 FoldableContainer 实现 Audio / Accessibility / Controls 三章节折叠。

```
SettingsMenu (FocusRouter)
  └─ VBoxContainer
       ├─ FoldableContainer ("Audio") — 默认展开
       │    └─ HSlider × N
       ├─ FoldableContainer ("Accessibility") — 默认折叠
       │    ├─ HSlider (ui_scale 75-150)
       │    └─ OptionButton (colorblind_mode)
       └─ FoldableContainer ("Controls") — 默认折叠
            └─ Button (open_remap_menu)
```

**契约**：默认展开 Audio；点击 header 切换；AccessKit 自动暴露；手柄方向键导航。

### Architecture Diagram

```
┌────────────────────────────────────────────────┐
│ F8 Input Abstraction (script singleton)        │
│   FocusMode enum + focus_mode_changed signal   │
│   _input(event) → detect input → emit          │
└─────────────┬──────────────────────────────────┘
              │ focus_mode_changed (via ADR-0003)
              ▼
┌────────────────────────────────────────────────┐
│ P1 UI Framework                                │
│   FocusRouter (extends Control)                │
│   ThemeLoader (static)                         │
└─────────────┬──────────────────────────────────┘
              │ 继承 + 调用
              ▼
┌────────────────────────────────────────────────┐
│ UI Screens (extends FocusRouter)               │
│   MainMenu / PauseMenu / SettingsMenu /        │
│   JournalUI / RouteMapUI                       │
│   _ready(): theme + _setup_accesskit           │
└────────────────────────────────────────────────┘
```

### Key Interfaces

```gdscript
# F8 Input Abstraction — Node autoload (specialist fix: extends Node, 非 extends Object)
class_name InputAbstraction extends Node
enum FocusMode { POINTER, KEYBOARD_GAMEPAD }
signal focus_mode_changed(new_mode: FocusMode)
func _ready() -> void          # autoload 自动初始化
func _input(event: InputEvent) # Node 虚方法，引擎自动调用
func current_focus_mode() -> FocusMode

# P1 UI Framework
class_name FocusRouter extends Control  # 继承即用
class_name ThemeLoader extends Object
enum ThemeVariant { SCALE_75, SCALE_100, SCALE_150 }
static func load_theme(screen_name: String, variant: ThemeVariant) -> Theme
static func get_current_variant() -> ThemeVariant

# AccessKit (Godot 4.6 Control 属性 — 实测 2026-05-20，详见 docs/spikes/accesskit-godot-4.6.md)
Control.accessibility_name: String                    # ARIA 主标签（必填，强制 tr() 翻译）
Control.accessibility_description: String             # 扩展描述（可选）
Control.accessibility_live: int                       # Off=0 / Polite=1 / Assertive=2 — ARIA live region
Control.accessibility_controls_nodes: NodePath[]      # aria-controls 关系
Control.accessibility_described_by_nodes: NodePath[]  # aria-describedby 关系
Control.accessibility_labeled_by_nodes: NodePath[]    # aria-labelledby 关系
Control.accessibility_flow_to_nodes: NodePath[]       # 屏阅器朗读流向覆写
# Role 不在 Control 属性中：由子类（Button / Label / LineEdit / ...）硬编码上报
# DisplayServer.AccessibilityRole 枚举公开但仅供窗口级 API 用，46 个 ROLE_* 值
```

## Alternatives Considered

### Alternative 1: 分散式手动 focus 处理（每 screen 自行监听）

- **Description**: 不提供 FocusRouter 基类；每个 UI screen 自行监听 F8.focus_mode_changed 并手动调整 Control.focus_mode
- **Pros**: 灵活，无强制继承层级；每 screen 可自定义 focus 切换逻辑
- **Cons**: 5 个 UI screen 重复代码；易遗漏（新 screen 实现者可能忘记订阅）；测试覆盖难（每 screen 独立测试）
- **Rejection Reason**: 一致性优先于灵活性 —— FoolableContainer 之类的特殊 case 可以用 FocusRouter override 解决，不需要分散式

### Alternative 2: 单一全局 Theme + override

- **Description**: 唯一 res://ui/theme.tres，所有 UI screen 引用同一 Theme；per-screen 差异通过 Theme.set_type_variation() override
- **Pros**: 一致性强，单点修改；asset 极简（1 个 Theme 文件）
- **Cons**: Journal 28px / menu 24px / subtitle 32px 差异需大量 override（每 Label 类型变体），管理复杂；UI scaling 75-150% 仍需运行时 Theme 修改或 scale，与本决策核心问题相同
- **Rejection Reason**: accessibility-requirements.md Per-Feature Matrix 20 系统差异需求大，全局 Theme override 路径不可维护

### Alternative 3: Theme.set_font_size() 运行时修改 + UI scaling 通过 CanvasLayer.scale

- **Description**: 单一 Theme，运行时通过 Theme.set_font_size() 修改基础字号；UI scaling 通过 root CanvasLayer.scale 全局缩放
- **Pros**: 实现简单；asset 仅 1 个 Theme
- **Cons**: (1) CanvasLayer.scale 会影响布局计算（Container 节点 minimum_size 不会同步缩放）；(2) Theme 运行时修改触发所有引用 Control 重绘 —— 性能不可预测；(3) Godot 4.x Theme.set_font_size() 修改通知机制递归到全部子 Control
- **Rejection Reason**: 性能不可预测 + 布局边界 case 多（Steam Deck 7" 实机已知 CanvasLayer.scale 在某些 Container 节点产生 1px 偏差）

### Alternative 4: 跳过 AccessKit（仅满足 Standard tier 最低要求）

- **Description**: 不集成 AccessKit；`accessibility_name` 全部不填；仅依赖 menu 字号 + 对比度满足 Standard tier
- **Pros**: 实现工作量减少（每 screen 省 ~30 行 _setup_accesskit 代码）
- **Cons**: 放弃 above-Standard 承诺；屏幕阅读器用户无法导航 menu；与 accessibility-requirements.md L41 "AccessKit menu 屏阅（Above-Standard in-scope）" 直接冲突
- **Rejection Reason**: 上一步刚承诺 above-Standard AccessKit，本 ADR 不应回退；集成成本极低（Godot 4.5+ 原生免费）

## Consequences

### Positive

- accessibility-requirements.md Standard tier 工程承诺落地（含 2 above-tier AccessKit + reduced motion 接口预留）
- Dual-focus 抽象层隔离 Godot 4.6 引擎变化 —— 未来引擎升级若 dual-focus API 再次变化，仅需修改 F8
- 3 套 Theme 预生成性能可预测（无运行时 Theme 修改）
- FocusRouter 基类强制一致性：新 UI screen 实现者无法漏掉 focus 切换
- AccessKit 集成扩展至 above-Standard tier，0 额外引擎成本（Godot 4.5+ 原生）

### Negative

- Asset 膨胀：5 screens × 3 Theme variants = 15 个 .tres 文件需维护（字号/对比度同步修改成本）
- FocusRouter 继承强制：未来若 UI screen 需用 PanelContainer / Window 等非 Control 根节点，需重构（缓解：本项目 UI 全为 Control 根，无此场景）
- AccessKit `accessibility_name` 填充工作量：每 UI screen ~30 行 _setup_accesskit 样板代码（缓解：可在 P1 UI Framework 提供 helper 函数 setup_button_accesskit(button, key)）
- UI scaling 不支持运行时热切换：玩家改 UI Scale 后需重进 menu 生效（accessibility-requirements.md L76 接受此 trade-off）

### Risks

- **Risk 1**: Godot 4.6 dual-focus API 在小版本（4.6.x）中可能调整 —— `Control.focus_mode` 语义变化
  - **Mitigation**: F8 抽象层隔离；version-pin Godot 4.6.0 至 release 验证后再升小版本；engine-reference 每升级重新审计
- **Risk 2**: AccessKit 在 Steam Deck SteamOS 下行为未验证 —— Godot 4.5 AccessKit 在 Linux 屏阅器（Orca）兼容性未知
  - **Mitigation**: Pre-Production 阶段 Steam Deck 实机测试 Orca 屏阅；若不兼容，回退 PC Windows NVDA/Narrator 为主要支持目标
- **Risk 3**: FoldableContainer 在手柄方向键导航下 header 折叠/展开行为未验证（4.5 新节点）
  - **Mitigation**: Verification Required #5 已包含手柄导航测试；若失败，回退普通 Container + 自实现折叠按钮
- **Risk 4**: ThemeLoader 在 PCK 加载延迟下 _ready() 阻塞 —— Theme.tres 文件加载若 > 1 帧，UI 首次显示闪烁
  - **Mitigation**: F6 GameFlow._ready() 中预加载所有 Theme variants 到内存缓存；ThemeLoader.load_theme 从缓存返回

## GDD Requirements Addressed

| GDD System | Requirement | How This ADR Addresses It |
|------------|-------------|--------------------------|
| systems-index #19 UI Framework | 共享 UI 框架，所有 screen 复用 | FocusRouter 基类 + ThemeLoader 静态类作为共享框架（D-2, D-3） |
| systems-index #17 Journal Book UI | 28px 文本（叙事核心载体） | journal_100.tres 28px base + 3 缩放变体（D-3） |
| systems-index #18 Route Map UI | 节点色码需 shape 备份（色盲安全） | AccessKit `accessibility_name` 暴露节点状态 + Theme 色码不依赖（D-4） |
| systems-index #3 Input Abstraction | Dual-focus 抽象 | F8 FocusMode enum + focus_mode_changed signal（D-1） |
| accessibility-requirements.md Visual | 字号 24/28/32px @ 1080p + 4.5:1/7:1 对比度 | 3 套 Theme 预生成，每套硬编码字号 + 对比度（D-3） |
| accessibility-requirements.md Visual | UI scaling 75-150% | ThemeVariant SCALE_75/100/150 三档预生成（D-3） |
| accessibility-requirements.md Motor | 全输入重映射 + Steam Deck 手柄完整可玩 | F8 FocusMode.KEYBOARD_GAMEPAD + FocusRouter 自动 grab_focus（D-1, D-2） |
| accessibility-requirements.md Platform | Godot 4.5 AccessKit menu 屏阅 | 全 menu Control 节点 `accessibility_name`（role 由子类自动报告）（D-4） |
| accessibility-requirements.md Per-Feature Matrix UI Framework | dual-focus + Theme + a11y | 本 ADR D-1..D-5 全覆盖 |

## Performance Implications

- **CPU**: 
  - F8 _input(event) 检测：每帧 ~10ns，可忽略
  - FocusRouter _apply_focus_mode 递归：每次 focus 切换 ~0.1ms（5 screens × 平均 20 Control）
  - 性能预算：UI 帧总开销 < 0.5ms（远低于 ADR-0001 16.6ms 帧预算）
- **Memory**: 
  - 15 个 Theme .tres × 10KB = 150KB（accessibility-requirements.md L48 已承诺 ≤ 2GB Steam Deck，可忽略）
  - FocusRouter 实例：每 screen ~1KB（subscriber registry）
- **Load Time**: 
  - F6 GameFlow._ready() 中预加载 15 个 Theme：~50ms（一次性，启动期）
  - UI screen _ready() ThemeLoader 缓存命中：< 1ms
- **Network**: N/A（单机游戏）

## Migration Plan

本 ADR 是 greenfield —— 项目当前无 UI 代码。无 migration 需要。

实施顺序：
1. F8 Input Abstraction 实现（F6 GameFlow._ready() 末段集成）
2. P1 UI Framework FocusRouter + ThemeLoader 实现
3. 创建 15 个 Theme .tres 资源（asset 工作）
4. 5 个 UI screen 实现（依次：main_menu → pause_menu → settings_menu → journal → route_map）
5. 每 screen 完成后立即跑 AccessKit 测试（NVDA/Narrator）

## Validation Criteria

- 5 个 BLOCKING 测试全部通过（见 Engine Compatibility Verification Required）
- Steam Deck 7" 实机 100% Theme 字号 1m 距离可读（manual test）
- NVDA / Narrator 可导航全 menu（manual test）
- UI scaling 75% 与 150% 间切换无布局崩坏（manual test）
- 鼠标 + 手柄同时连接时 dual-focus 正确切换（manual test）
- 色盲模式 3 模式下 Route Map UI 节点状态可识别（manual test，accessibility-requirements.md test plan）

## Related Decisions

- ADR-0002 Autoload Load Order — F6 GameFlow._ready() 启动 F8.init()
- ADR-0003 Priority Listener Bus — F8.focus_mode_changed signal 通过 bus 分发
- ADR-0011 Content/i18n Pipeline — `accessibility_name` 强制使用 tr() 国际化 key（屏阅器字面朗读，未翻译会读出下划线）
- design/accessibility-requirements.md — Standard tier 工程承诺源
- architecture.md §5.7 F8 Input Abstraction Provisional 接口 — 本 ADR 锁定为正式
- architecture.md §5.10 Engine API 风险汇总 — 本 ADR 覆盖 dual-focus / AccessKit / FoldableContainer 3 项 HIGH risk

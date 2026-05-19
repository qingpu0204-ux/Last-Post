# ADR-0014: 2D Warm Glow Implementation (PointLight2D + CanvasModulate + Reduced Motion Slider)

## Status
Accepted (2026-05-19 — v11 architecture-review BLOCKING #1 已修订：`unregister_priority_listener(handle: int)` 单参签名 + 4 个 int handle 储存，详见 D-3 Specialist Fix #2)

## Date
2026-05-18

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Rendering (2D) |
| **Knowledge Risk** | HIGH — 4.5/4.6 post-LLM-cutoff; 4.6 glow rework changes processing order |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`, `docs/engine-reference/godot/modules/rendering.md`, `docs/engine-reference/godot/breaking-changes.md` (Rendering 4.6 glow rework) |
| **Post-Cutoff APIs Used** | (1) Godot 4.6: Glow now processes BEFORE tonemapping (was after) — existing glow setups will look different; adjust WorldEnvironment.glow_intensity + glow_blend_mode. (2) Godot 4.5: Shader Baker available to pre-compile warm glow shaders and eliminate startup hitching. (3) PointLight2D / CanvasModulate — 4.0+ stable 2D APIs, no post-cutoff changes. |
| **Verification Required** | (1) BLOCKING `tests/unit/visual/test_lighting_hour_lut.gd` — 24 档 LUT 色温值覆盖 0..23 hour，Tween 在 hour_tick 后 1 frame 内启动；(2) BLOCKING `tests/unit/visual/test_priority_bus_registration.gd` — Lighting 必须通过 register_priority_listener(&"hour_tick", ..., NORMAL) 订阅，**不可**用 plain `.connect()`（hour_tick 是 ADR-0003 D-5 opt-in only signal）；(3) BLOCKING `tests/unit/visual/test_reduced_motion_slider.gd` — glow_intensity_multiplier = 0.2 时 PointLight2D.energy 波动幅度 ≤ 0.2 × baseline，最小值 = 0.1（强制下限）；(4) BLOCKING `tests/unit/visual/test_pointlight2d_shared_texture.gd` — 全 warm-glow PointLight2D 共享 `radial_warm_glow.png`（lint 检测）；(5) MANUAL art-director 视觉检查 — 每个时辰 PointLight2D 色温 + 炉火 halo bleed 与 art-bible Section 2 24-scene mood palette 对照；(6) MANUAL Steam Deck 帧率测试 — 全 PointLight2D 激活时 60 FPS 稳定 (≤ 500 draw calls / frame，technical-preferences 预算) |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0012 Time-Calendar Charter（hour_changed / dusk_arrived / walk_home_begin 9 typed signals — LightingSystem 订阅这些信号）; ADR-0013 UI Architecture（reduced motion slider 通过 Settings menu 暴露 — 需 FoldableContainer Accessibility 章节）; ADR-0003 Priority Listener Bus（LightingSystem 以 NORMAL=100 通过 bus 订阅 hour_changed） |
| **Enables** | P4 Lighting System epic (#8 systems-index) |
| **Blocks** | Lighting System epic — 需本 ADR Accepted 才能开始实现 |
| **Ordering Note** | 本 ADR 依赖 ADR-0012（9 signals 已锁定）和 ADR-0013（slider 暴露已锁定）；所有三个依赖均已 Proposed 或 Accepted，实现路径无阻塞 |

## Context

### Problem Statement

art-bible 核心视觉规则是 **"一切都必须发光 (Everything Must Glow)"**（art-bible Visual Identity Anchor）：

> "画面中必须始终存在**至少一个温暖光源作为情感焦点**。光不是场景的装饰，光是构图本身。"

这要求 P4 Lighting 系统能够：
1. 实时响应 DayManager 的时辰变化（hour_changed / dusk_arrived）调整光照色温和强度
2. 实现 2D 暖光效果（像素艺术 + 情感光氛）
3. 遵守 accessibility-requirements.md 承诺的 reduced motion 暖光降幅（可调滑块）

**技术背景**：
- 本项目是 **2D 像素游戏**。WorldEnvironment.glow_* 是 3D Forward+ 后处理，不直接作用于 2D 精灵，除非开启 `rendering/2d/hdr_mode = enabled` — 这会增加 VRAM 开销且在 Steam Deck 上有兼容风险（2D HDR mode 是 4.x 较新功能）
- Godot 4.6 breaking change：glow 在 tonemapping 之**前**处理（之前是之后），调整 glow_intensity / glow_blend_mode 参数
- **2D 原生光照 API（PointLight2D / CanvasModulate）无 post-cutoff breaking change** — 是本项目最安全的路径

**accessibility-requirements.md** 承诺（Visual 章节）：
- "暖光波动 reduced motion 模式 — art-bible 核心视觉但波动可能诱发不适；提供完整滑块"
- glow_intensity_multiplier 范围 0–100%，reduced motion 预设 20%

### Constraints

- **2D 游戏**：避免 WorldEnvironment 3D glow + 2D HDR（兼容风险 + VRAM 开销）
- **Steam Deck**: ≤ 500 draw calls / frame（technical-preferences 预算）；PointLight2D 数量需控制
- **性能**: 60 FPS 目标；PointLight2D shadow rendering 代价高，默认不启用 shadow
- **art-bible 视觉规则**：每场景至少 1 个温暖光源（3000-3500K），昼夜色温变化（早晨冷白 → 黄昏橙红 → 深夜蓝紫）
- **ADR-0008 Determinism**: 光照参数可调但不入档（纯视觉 carve-out，accessibility-requirements.md 承诺只写 ConfigFile 不写 SaveData）

### Requirements

- 响应 DayManager hour_changed signal → 24 档 LUT 色温 Tween
- 响应 dusk_arrived signal → 黄昏高饱和橙红峰值
- 响应 walk_home_begin/end signal → 归家暖光强化
- CanvasModulate 控制全局 2D 色调（环境光色温）
- PointLight2D 控制局部光源（炉火 / 路灯 / 窗口）
- 完整 glow_intensity_multiplier 滑块（0-100%，Settings Accessibility 章节）
- ConfigFile 持久化（ADR-0013 D-3 ThemeLoader 同 channel user://settings.cfg）
- 不入 SaveData（ADR-0008 visual carve-out）

## Decision

采用 **PointLight2D + CanvasModulate 双层 2D 暖光架构**，24 档 LUT Tween 响应 hour_changed，glow_intensity_multiplier 完整滑块实现 reduced motion。

### D-1: 双层 2D 光照架构

**Layer 1 — CanvasModulate（全局色调）**：
- 每个场景根节点挂一个 CanvasModulate 节点
- LightingSystem 订阅 hour_tick（priority bus opt-in），Tween CanvasModulate.color 在 24 档 LUT 之间插值
- LUT 定义 24 个时辰的环境色温（Color 值），art-bible 视觉检查验证

**Layer 2 — PointLight2D（局部光源）**：
- 每个暖光来源（炉火 / 路灯 / 窗口 / 月光）对应一个 PointLight2D 节点
- **共享纹理强制要求**（specialist refinement）：所有 warm-glow PointLight2D 节点必须使用同一个 `res://assets/visual/radial_warm_glow.png` 纹理作为 light texture，启用 Godot 4.6 PointLight2D 批渲染。不同纹理会破坏批处理 → Steam Deck draw call 预算溢出风险
- 软衰减纹理尺寸 = 2-3× 精灵尺寸（pixel art 暖光晕染标准做法 — 弥补 PointLight2D 无法 bleed beyond 精灵边界的限制）
- LightingSystem 订阅 hour_tick，Tween PointLight2D.energy 随时辰调整亮度
- phase_changed → dusk 阶段 PointLight2D.energy 峰值（黄昏橙红强化）
- walk_home_started → 家中炉火 PointLight2D.energy 强化（归家情感焦点）

**Layer 3 — glow_intensity_multiplier（reduced motion 控制）**：
- 所有 PointLight2D.energy Tween 的目标值 × glow_intensity_multiplier（0.1–1.0）
- ConfigFile 持久化，Settings Accessibility 章节暴露 HSlider（10-100%，默认 100%）
- reduced motion 无障碍预设 = 20%（accessibility-requirements.md §Visual reduced motion）
- **最小值 = 10%**（不允许完全黑暗 — 违反 art-bible 铁律）

### D-2: 24 档 LUT 色温定义

```gdscript
# res://systems/visual/lighting_lut.gd
class_name LightingLUT extends Object

# 24 档 LUT — index = hour (0..23)
# Color(r, g, b, a) — a = CanvasModulate intensity multiplier
const HOUR_LUT: Array[Color] = [
    Color(0.15, 0.18, 0.35, 0.85),  # 00:00 深夜冷蓝紫
    Color(0.12, 0.15, 0.32, 0.80),  # 01:00
    Color(0.10, 0.12, 0.28, 0.75),  # 02:00 最暗
    Color(0.12, 0.14, 0.30, 0.78),  # 03:00
    Color(0.15, 0.17, 0.35, 0.82),  # 04:00 黎明前
    Color(0.30, 0.25, 0.38, 0.88),  # 05:00 黎明灰紫
    Color(0.55, 0.42, 0.35, 0.90),  # 06:00 日出暖橙
    Color(0.75, 0.65, 0.50, 0.92),  # 07:00 早晨暖黄
    Color(0.88, 0.82, 0.68, 0.95),  # 08:00 上午明亮
    Color(0.92, 0.88, 0.75, 0.97),  # 09:00
    Color(0.95, 0.92, 0.80, 0.98),  # 10:00 正午偏冷白
    Color(0.96, 0.93, 0.82, 1.00),  # 11:00 正午
    Color(0.95, 0.92, 0.80, 1.00),  # 12:00 正午峰值
    Color(0.93, 0.90, 0.78, 0.99),  # 13:00 午后开始暖
    Color(0.90, 0.85, 0.70, 0.97),  # 14:00
    Color(0.88, 0.80, 0.62, 0.95),  # 15:00 午后暖橙
    Color(0.85, 0.72, 0.50, 0.93),  # 16:00 黄昏前
    Color(0.80, 0.60, 0.38, 0.90),  # 17:00 黄昏橙红峰值 (dusk)
    Color(0.65, 0.45, 0.28, 0.85),  # 18:00 日落
    Color(0.45, 0.32, 0.22, 0.80),  # 19:00 暮色
    Color(0.30, 0.22, 0.28, 0.78),  # 20:00 夜幕
    Color(0.20, 0.18, 0.32, 0.82),  # 21:00
    Color(0.15, 0.16, 0.33, 0.84),  # 22:00
    Color(0.13, 0.16, 0.34, 0.85),  # 23:00
]
```

```gdscript
# 24 档 PointLight2D.energy LUT — index = hour
const ENERGY_LUT: Array[float] = [
    0.4, 0.4, 0.3, 0.3, 0.4,         # 00-04 深夜（路灯/月光低能量）
    0.5, 0.7, 0.9, 1.0, 1.0,         # 05-09 黎明 → 早晨（光源活跃）
    0.8, 0.7, 0.7, 0.7, 0.8,         # 10-14 正午（环境亮，光源对比降低）
    0.9, 1.0, 1.2, 1.2, 1.0,         # 15-19 黄昏峰值期
    0.7, 0.5, 0.4, 0.4               # 20-23 夜晚（路灯主导）
]

# 黄昏 phase 峰值色温与能量（dusk 比 17:00 LUT 值更强烈，单独定义）
const DUSK_COLOR: Color = Color(0.78, 0.55, 0.32, 0.92)
const DUSK_ENERGY: float = 1.4

# 归家：炉火峰值能量（walk_home_started 触发）
const HOME_HEARTH_ENERGY: float = 1.6
```

> **注**: LUT 数值为初稿，必须通过 art-director 视觉检查（art-bible Section 2 mood palette 验证）后才能 Accepted。Validation Criteria #3 要求 art 视觉审查。Energy Tween 期间 PointLight2D 共享 `radial_warm_glow.png` 纹理（D-1 强制要求），保留 Godot 4.6 批渲染优化。

### D-3: LightingSystem 实现

> **Specialist Fix #1 (2026-05-18)**: 原草案 D-3 使用 `DayManager.hour_changed.connect()` — BLOCKING：
> (1) 信号名错误 — 权威 ADR-0012 D-2 命名为 `hour_tick`（不是 `hour_changed`），`phase_changed` 包含 dusk（不是 `dusk_arrived`），`walk_home_started/_completed`（不是 `walk_home_begin/_end`）
> (2) `hour_tick` 是 ADR-0003 D-5 锁定的 opt-in priority listener bus signal，plain `.connect()` 不收到回调；必须用 `register_priority_listener` API
> (3) 帧序契约要求 Lighting 是 NORMAL=100 listener — 直接 connect 无法表达优先级
> — godot-specialist validation 2026-05-18
>
> **Specialist Fix #2 (2026-05-19, architecture-review v11)**: D-3 `_exit_tree()` BLOCKING：
> 调用 `unregister_priority_listener(&"hour_tick", _on_hour_tick)` 用了 (signal_name, callable) 签名，
> 但 ADR-0003 D-2 唯一签名是 `unregister_priority_listener(handle: int)`。运行时会出错。
> 修复：在 `_ready()` 内保存 4 个 int handle（`_h_hour_tick / _h_phase_changed / _h_walk_home_started / _h_walk_home_completed`），
> `_exit_tree()` 内对每个 handle 调 `unregister_priority_listener(handle)`。
> — architecture-review v11 cross-ADR conflict resolution

```gdscript
# res://systems/visual/lighting_system.gd (P4 — Presentation Layer)
class_name LightingSystem extends Node

# 每个场景根节点挂 LightingSystem 实例，或作为 autoload
@onready var canvas_modulate: CanvasModulate = %CanvasModulate
@onready var hearth_light: PointLight2D = %HearthLight      # 炉火
@onready var window_lights: Array[PointLight2D] = []        # 窗口（按场景）
@onready var street_lamp: PointLight2D = %StreetLamp        # 路灯（夜间）

var _glow_multiplier: float = 1.0  # 0.0 - 1.0，来自 ConfigFile
var _current_tween: Tween  # 单 tween + parallel mode 管理所有 light 动画

# ADR-0003 priority listener handles — 必须保存以便 _exit_tree 对称 unregister
# unregister_priority_listener(handle: int) 是唯一签名（ADR-0003 D-2）
var _h_hour_tick: int = -1
var _h_phase_changed: int = -1
var _h_walk_home_started: int = -1
var _h_walk_home_completed: int = -1

func _ready() -> void:
    _load_glow_multiplier()
    # 通过 ADR-0003 Priority Listener Bus 订阅 — 不可用 .connect()
    # Lighting 是 NORMAL=100 listener；hour_tick 是 opt-in only signal
    # register_priority_listener 返回 int handle，必须保存供 unregister 使用
    var P := DayManager.ListenerPriority
    _h_hour_tick = DayManager.register_priority_listener(&"hour_tick", _on_hour_tick, P.NORMAL)
    _h_phase_changed = DayManager.register_priority_listener(&"phase_changed", _on_phase_changed, P.NORMAL)
    _h_walk_home_started = DayManager.register_priority_listener(&"walk_home_started", _on_walk_home_started, P.NORMAL)
    _h_walk_home_completed = DayManager.register_priority_listener(&"walk_home_completed", _on_walk_home_completed, P.NORMAL)

func _exit_tree() -> void:
    # 对称 unregister — ADR-0003 R-1 + ADR-0002 hot-reload 契约
    # ADR-0003 D-2 唯一签名是 unregister_priority_listener(handle: int)
    if _h_hour_tick != -1:
        DayManager.unregister_priority_listener(_h_hour_tick)
    if _h_phase_changed != -1:
        DayManager.unregister_priority_listener(_h_phase_changed)
    if _h_walk_home_started != -1:
        DayManager.unregister_priority_listener(_h_walk_home_started)
    if _h_walk_home_completed != -1:
        DayManager.unregister_priority_listener(_h_walk_home_completed)

func _on_hour_tick(hour: int) -> void:
    var target_color: Color = LightingLUT.HOUR_LUT[hour]
    var target_energy: float = LightingLUT.ENERGY_LUT[hour] * _glow_multiplier
    _apply_lighting(target_color, target_energy, 2.0)  # 2 秒渐变

func _on_phase_changed(from_phase: int, to_phase: int) -> void:
    # DayPhase.dusk = 3（ADR-0010 D-4，待 ADR-0010 锁定 enum 值）
    # 黄昏峰值覆盖 hour_tick handler 的 Tween target
    if to_phase == DayManager.DayPhase.dusk:
        _apply_lighting(LightingLUT.DUSK_COLOR, LightingLUT.DUSK_ENERGY * _glow_multiplier, 1.0)

func _on_walk_home_started(day: int) -> void:
    # 归家：炉火强化（覆盖当前 phase Tween 目标）
    if hearth_light:
        _apply_lighting_partial(hearth_light, LightingLUT.HOME_HEARTH_ENERGY * _glow_multiplier, 3.0)

func _on_walk_home_completed(day: int) -> void:
    # 回到当前 hour 正常值
    _on_hour_tick(DayManager.current_hour)

func set_glow_multiplier(value: float) -> void:
    _glow_multiplier = clamp(value, 0.1, 1.0)  # 最小 10%（art-bible 铁律保护）
    var settings := ConfigFile.new()
    settings.load("user://settings.cfg")
    settings.set_value("accessibility", "glow_intensity", _glow_multiplier * 100.0)
    settings.save("user://settings.cfg")
    # 立即应用到所有 PointLight2D
    _on_hour_tick(DayManager.current_hour)

func _load_glow_multiplier() -> void:
    var settings := ConfigFile.new()
    var err := settings.load("user://settings.cfg")
    if err == OK:
        _glow_multiplier = clamp(settings.get_value("accessibility", "glow_intensity", 100.0) / 100.0, 0.1, 1.0)
    # 否则默认 1.0（已声明）

func _apply_lighting(target_color: Color, target_energy: float, duration: float) -> void:
    # 单 _current_tween 用 parallel mode 同时驱动 CanvasModulate + 所有 PointLight2D
    if _current_tween:
        _current_tween.kill()
    _current_tween = create_tween().set_parallel(true)
    _current_tween.tween_property(canvas_modulate, "color", target_color, duration)
    if hearth_light:
        _current_tween.tween_property(hearth_light, "energy", target_energy, duration)
    if street_lamp:
        _current_tween.tween_property(street_lamp, "energy", target_energy, duration)
    for w in window_lights:
        _current_tween.tween_property(w, "energy", target_energy, duration)

func _apply_lighting_partial(light: PointLight2D, target_energy: float, duration: float) -> void:
    # walk_home_started 专用 — 只调整单个 light（不打断 _current_tween 全局动画）
    var t := create_tween()
    t.tween_property(light, "energy", target_energy, duration)
```

**ADR-0003 契约对齐**（与 registry `interfaces.priority_listener_bus` 一致）：
- Lighting 在 priority bus 注册为 NORMAL=100 listener
- 订阅 4 个 signal：`hour_tick`（opt-in）+ `phase_changed` + `walk_home_started` + `walk_home_completed`
- 不订阅 `day_started` / `day_ended` / `season_*` / `late_night_*`（视觉无需响应）
- `_exit_tree()` 对称 unregister（ADR-0003 R-1 hot-reload 契约）

### D-4: Settings Menu Slider 集成（依赖 ADR-0013 D-5 FoldableContainer）

Settings menu Accessibility FoldableContainer 中添加：

```gdscript
# HSlider: glow_intensity (0-100%, default 100%)
# Label: "Warm Glow Intensity"
# 低预设按钮: "Reduced Motion (20%)" — 点击设 20%
# 变更时调用 LightingSystem.set_glow_multiplier(value / 100.0)
```

### Architecture Diagram

```
┌─────────────────────────────────────────┐
│ F1 DayManager (Foundation)              │
│   hour_tick(hour: int) — opt-in only    │
│   phase_changed(from, to: DayPhase)     │
│   walk_home_started(day: int)           │
│   walk_home_completed(day: int)         │
└─────────────────┬───────────────────────┘
                  │ register_priority_listener (NORMAL=100, opt-in)
                  │ via ADR-0003 Priority Listener Bus
                  ▼
┌─────────────────────────────────────────┐
│ P4 LightingSystem (Presentation Layer)  │
│   _glow_multiplier (from ConfigFile)    │
│   LightingLUT (HOUR_LUT + ENERGY_LUT)   │
│                                         │
│   → Tween CanvasModulate.color          │
│   → Tween PointLight2D.energy × mult   │
│   (单 _current_tween + parallel mode)   │
└────────────┬────────────────────────────┘
             │
   ┌─────────┴──────────┐
   ▼                    ▼
CanvasModulate      PointLight2D × N
(全局色温)          (炉火/路灯/窗口)
                   全部共享 radial_warm_glow.png
                   (4.6 批渲染要求)

┌─────────────────────────────────────────┐
│ Settings UI (ADR-0013 FoldableContainer)│
│   HSlider glow_intensity 10-100%        │
│   → LightingSystem.set_glow_multiplier()│
└─────────────────────────────────────────┘
```

### Key Interfaces

```gdscript
class_name LightingSystem extends Node

# Public API
func set_glow_multiplier(value: float) -> void  # 0.0 - 1.0; 持久化到 ConfigFile
func get_glow_multiplier() -> float

# Signals consumed via ADR-0003 register_priority_listener (NORMAL=100)
# DayManager.hour_tick(hour: int) — opt-in only signal (ADR-0003 D-5)
# DayManager.phase_changed(from, to: DayPhase)
# DayManager.walk_home_started(day: int)
# DayManager.walk_home_completed(day: int)

# Internal (no external API)
# LightingLUT.HOUR_LUT: Array[Color]  # 24 entries
# LightingLUT.ENERGY_LUT: Array[float]  # 24 entries
# LightingLUT.DUSK_COLOR: Color
# LightingLUT.DUSK_ENERGY: float
# LightingLUT.HOME_HEARTH_ENERGY: float

class_name LightingLUT extends Object
# All const, no public methods
```

## Alternatives Considered

### Alternative 1: WorldEnvironment glow + 2D HDR mode

- **Description**: 开启 `rendering/2d/hdr_mode = enabled`，使用 WorldEnvironment.glow_* 对 2D 层应用 Forward+ glow 后处理
- **Pros**: 全屏 glow 效果更均匀；4.6 glow rework 的 screen blending 对暖光视觉有利
- **Cons**: (1) 2D HDR mode 在 Steam Deck SteamOS (Vulkan) 兼容性未验证；(2) VRAM 增加（HDR framebuffer double precision）；(3) 4.6 glow 在 tonemapping 之前处理 = existing art 需重新调整；(4) 跨平台一致性风险（D3D12 Windows vs Vulkan Steam Deck glow 输出差异）
- **Rejection Reason**: Steam Deck 兼容性风险 + VRAM 开销在 ≤ 2GB 预算下不可接受；PointLight2D 方案在 2D 像素艺术风格下视觉效果已足够且更可控

### Alternative 2: 自定义 per-sprite shader（screen-space blur glow）

- **Description**: 每个发光精灵（炉火 / 路灯）使用自定义 .gdshader 实现 bloom 效果；screen-space pass 实现全局 blur
- **Pros**: 最大视觉控制；像素艺术特有的发光效果（可控制 glow 像素粒度）
- **Cons**: (1) shader 开发工作量 2-3 周；(2) Shader Baker（4.5）可缓解启动 hitching 但增加 build 复杂度；(3) ADR-0007 CI lint 需扩展 shader 文件扫描；(4) Pre-Production gate blocker 不允许 2-3 周的 shader 开发
- **Rejection Reason**: 时间成本不符合 Pre-Production gate 紧迫性；PointLight2D 方案可快速验证核心视觉 + Vertical Slice 所需效果，shader 优化可作为 Production 中期 ADR 补丁

### Alternative 3: 纯 CanvasModulate（无 PointLight2D）

- **Description**: 仅用 CanvasModulate 全局色温变化，无局部光源
- **Pros**: 最简单，0 额外 draw call
- **Cons**: 违反 art-bible 铁律："至少一个温暖光源作为情感焦点" — 全局色调不能替代局部光源焦点；炉火 / 窗口 glow 是核心叙事元素
- **Rejection Reason**: 与 art-bible Visual Identity Anchor 直接冲突，不可接受

## Consequences

### Positive

- art-bible "Everything Must Glow" 铁律落地：每个场景有 CanvasModulate 全局色温 + ≥1 PointLight2D 局部焦点
- 24 档 LUT 复用 ADR-0012 hour_changed signal，0 额外计时逻辑
- glow_intensity_multiplier 完整滑块满足 accessibility-requirements.md Standard tier reduced motion 承诺
- ADR-0008 visual carve-out：光照参数不入 SaveData，不影响确定性（ConfigFile 独立存储）
- 0 post-cutoff API 风险：PointLight2D / CanvasModulate 4.0+ 全程稳定

### Negative

- N 个 PointLight2D 节点增加 draw calls：每场景 3-5 个 PointLight2D = +3-5 draw calls。需控制在 500 draw calls 预算内（Steam Deck）。
- LUT 初稿数值需 art-director 视觉检查（24 个 Color 值的精确调整），技术实现后还需 art pass
- 无 PointLight2D shadow（默认 shadow_enabled = false）— 无投影效果；高 fidelity 投影需额外 shadow pass

### Risks

- **Risk 1**: PointLight2D 过多导致 draw calls 超预算（Steam Deck ≤ 500）
  - **Mitigation**: 每场景 PointLight2D 数量上限 = 8；超过 8 合并为 CanvasModulate 全局色调处理；Verification Required #4 Steam Deck 实机测试
- **Risk 2**: 24 档 LUT 色温值需要多次 art 迭代，可能在 Vertical Slice 前仍未稳定
  - **Mitigation**: LUT 参数化（不 hardcode 到 ADR），art-director 通过编辑器 inspector 调整；D-2 中 LUT 是初稿，Production 中允许 art 修订
- **Risk 3**: walk_home_started 炉火强化与 hour_tick 同帧触发竞争（ADR-0012 phase_changed → dusk 在 walk_home_started 之前 emit）
  - **Mitigation**: walk_home_started handler 用 `_apply_lighting_partial` 单独 Tween 炉火节点（不打断 `_current_tween` 全局动画）；`_current_tween.kill()` 仅在 `_apply_lighting` 重置时调用
- **Risk 4**: glow_intensity_multiplier = 0（完全关闭暖光）可能导致极暗场景，违反 art-bible 铁律
  - **Mitigation**: slider 最小值 = 10%（不允许完全关闭），D-3 `set_glow_multiplier` 用 `clamp(value, 0.1, 1.0)` 强制下限；accessibility-requirements.md Known Limitations 记录此约束

## GDD Requirements Addressed

| GDD System | Requirement | How This ADR Addresses It |
|------------|-------------|--------------------------|
| art-bible Visual Identity Anchor | "一切都必须发光" — 每场景至少一个温暖光源 | PointLight2D (炉火/路灯/窗口) 在每场景作为情感焦点光源（D-1） |
| art-bible Section 2 | 昼夜色温曲线（早晨冷白 → 黄昏橙红 → 深夜蓝紫） | 24 档 LUT Tween 响应 hour_changed（D-2） |
| art-bible Section 2 | 黄昏橙红峰值（3500K 高饱和） | phase_changed → dusk handler 独立峰值色温（D-3） |
| art-bible Section 4 | 归家暖光强化（炉火、家窗光） | walk_home_started/_completed handler 炉火 PointLight2D.energy 强化（D-3） |
| accessibility-requirements.md Visual | 暖光 reduced motion 模式（完整滑块） | glow_intensity_multiplier 0-100% HSlider（D-4）；最小值 10% 防止违反 art-bible |
| systems-index #8 Lighting System | 响应 Time & Calendar，实现暖光效果 | LightingSystem 通过 ADR-0003 bus 订阅 ADR-0012 signals（D-3） |

## Performance Implications

- **CPU**: CanvasModulate Tween + PointLight2D.energy Tween：~0.05ms/frame（Tween 轻量，1 hour 切换 1 次 = 极少触发）
- **Memory**: LightingLUT 24 Color × 4 float = ~384 bytes；可忽略
- **Draw Calls**: 每场景 3-8 个 PointLight2D = +3-8 draw calls。全游戏预算 ≤ 500 draw calls (Steam Deck) — Lighting 占 ~1.5%，可接受
- **VRAM**: PointLight2D 使用标准 2D 渲染管线，无 HDR framebuffer overhead — Steam Deck ≤ 2GB 预算内
- **Load Time**: 无额外加载（LightingLUT 是常量，无文件 I/O）
- **Network**: N/A

## Migration Plan

本 ADR 是 greenfield（项目无 Lighting 代码）。无 migration 需要。

实施顺序：
1. 实现 `res://systems/visual/lighting_lut.gd`（LUT 初稿，art 待验证）
2. 实现 `res://systems/visual/lighting_system.gd`
3. 在 Settings menu Accessibility FoldableContainer 增加 glow_intensity HSlider（依赖 ADR-0013 D-5）
4. 在每个场景添加 CanvasModulate + PointLight2D 节点
5. art-director 视觉检查 LUT 24 个色温值（Validation Criteria #3）

## Validation Criteria

1. ✅ BLOCKING: `test_lighting_hour_lut.gd` — 24 档 LUT 覆盖 0..23，Tween 在 hour_changed 后 1 frame 内启动
2. ✅ BLOCKING: `test_reduced_motion_slider.gd` — glow_multiplier = 0.2 时 energy 波动幅度 ≤ 0.2 × baseline
3. 🎨 MANUAL (art-director): 每个时辰 CanvasModulate.color 与 art-bible Section 2 mood palette 对照确认
4. 🖥️ MANUAL (Steam Deck): 全 PointLight2D 激活时 60 FPS 稳定，draw calls ≤ 500
5. ✅ MANUAL: glow_intensity_multiplier 最小值 = 10%（不允许完全黑暗）

## Related Decisions

- ADR-0012 Time-Calendar Charter — 9 typed signals（LightingSystem 的事件源）
- ADR-0013 UI Architecture + Accessibility — FoldableContainer Accessibility 章节暴露 glow slider
- ADR-0003 Priority Listener Bus — NORMAL=100 订阅 hour_changed
- ADR-0008 Determinism Charter — visual carve-out（光照参数不入 SaveData）
- art-bible `design/art/art-bible.md` — Visual Identity Anchor + Section 2 mood palette
- accessibility-requirements.md `design/accessibility-requirements.md` — Visual 章节 reduced motion 承诺

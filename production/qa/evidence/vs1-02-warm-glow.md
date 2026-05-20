# VS1-02 暖光 Spike — Evidence

> **Status**: ✅ **PASS — 整体方向定型**（2026-05-20）
> **Story**: `production/stories/vs1-02-warm-glow-spike.md`
> **Prototype**: `prototypes/warm-glow-spike/`
> **Engine**: Godot 4.6.2-stable build `71f334935` · Forward+ · Windows D3D12

## Hypothesis Under Test

Godot 4.6 Forward+ + CanvasModulate + Light2D + WorldEnvironment glow 能做出符合
art-bible §1 "Everything Must Glow" 铁律的暖光感。

## Build Config

| 项 | 值 |
|---|---|
| Viewport | 960 × 540 |
| Renderer | Forward+ · D3D12 (Windows 4.6 default) |
| Glow pipeline | 4.6 new path (pre-tonemap, screen blend) |
| 实现路径 | CanvasModulate + PointLight2D + WorldEnvironment.glow（art-bible §1 line 832 钦定）|

## Day 1 — 窗户透光（Window Glow）

### Before / After 调参对比

#### v01 — 调参前 baseline（11:13）

![Window Glow v01 — 起点](vs1-02-window-glow-v01.png)

`texture_scale=2.4 / energy=1.8 / glow_strength=1.2 / glow_bloom=0.35`

**AD 反馈**："光晕范围大了点，可以小点" → 调一档。

#### v02 — AD 接受版（11:30）

![Window Glow v02 — AD 接受](vs1-02-window-glow-v02.png)

`texture_scale=1.7 / energy=1.6 / glow_strength=1.0 / glow_bloom=0.3`

**AD verdict (Day 1)**: ✅ **soft PASS — 整体方向对**

## Day 2 — 路灯 + 家内油灯

3 个材质共享同一 glow baseline（intensity=1.2 / strength=1.0 / bloom=0.3 /
hdr_threshold=0.85），各自调 PointLight2D 的 color / energy / texture_scale +
CanvasModulate 的环境底色，做出 3 种不同情绪。

### 路灯（Streetlight）

![Streetlight v01](vs1-02-streetlight-v01.png)

| 旋钮 | 值 | 锚 |
|---|---|---|
| `StreetLight.color` | `#FF9A3D` 炉火橙 | art-bible §4.1 钨丝色温 |
| `StreetLight.energy` | 1.7 | 户外略高 |
| `StreetLight.texture_scale` | 2.0 | 户外开阔，半径稍大 |
| `CanvasModulate.color` | rgb(0.36, 0.34, 0.34) | 偏冷暮色基调 |
| 远景 | `SkyBg=#344558` 深暮蓝 | art-bible §4.1 冷色组（傍晚天空） |
| 地面反射 | `#FF9A3D` @ alpha 0.55 | 湿石板暖光池 |

### 家内油灯（Interior Lamp）

![Interior Lamp v01](vs1-02-interior-lamp-v01.png)

| 旋钮 | 值 | 锚 |
|---|---|---|
| `OilLampLight.color` | `#FFE8A0` 灯芯黄 | art-bible §4.1 暖光组核心 |
| `OilLampLight.energy` | 2.0 | 最暗环境里要更突出 |
| `OilLampLight.texture_scale` | 1.3 | 最小半径，亲密感 |
| `CanvasModulate.color` | rgb(0.22, 0.18, 0.14) | art-bible §3.3 ⑤a "黑暗环抱" |
| `WallBg` | rgb(0.10, 0.08, 0.06) | 几乎全黑深褐大面积 |

### AD verdict（Day 2 / 综合）

✅ **PASS — 整体方向对**

3 个场景给出的暖光体感符合 art-bible §1 铁律：
- 每张画面里都有至少 1 个温暖光源做情感焦点 ✅
- 暖光是画面里最亮 / 最饱和的地方 ✅
- 光晕"溢出"周围像素但不糊画面 ✅
- 窗光 / 路灯 / 油灯三者**色温 + 半径 + 强度差异**符合 art-bible §3.3 场景情绪
  分配（窗户=被托住 / 路灯=方向感 / 油灯=最深的静）✅
- 背景秋色低饱和 + 暖光为焦的对比成立 ✅

**AD 现场观察**："都挺可以的，反正整体方向对，但是效果细微调整也得在后面"
—— 即抽象 demo 验证了**渲染管线方向**，**最终旋钮锁值**留给 E 组实装真场景时
做二次评审。

## Findings

### F1 · 抽象 demo 不能完全替代真场景验收 🔑

用 ColorRect 几何块的极简布置可以判断"暖光方向是否走偏"（PASS / FAIL），但**不能
锁定**最终旋钮值。真正的暖光强度 / 扩散范围 / glow 阈值必须在**真实像素美术 +
完整场景构图**里再做一轮微调。

- **影响**：本 spike 输出的旋钮值是 **starting baseline**，不是 production 锁值
- **要求**：E 组 implementation 阶段必须留 ≥ 0.5d 给"实装第一个真场景时的旋钮
  微调 + re-screenshot 二次评审"
- **写入**：本 finding 同步进 ADR-0014 amendment 候选（performance-analyst 跑
  Steam Deck profiling 后一并修订）

### F2 · 4.6 glow 跑通的 baseline 旋钮组（v0.2）

```
WorldEnvironment.environment 共用值：
  background_mode = BG_CANVAS (3)
  glow_enabled = true
  glow_intensity = 1.2
  glow_strength = 1.0
  glow_bloom = 0.3
  glow_blend_mode = SCREEN (1)
  glow_hdr_threshold = 0.85
  glow_hdr_scale = 2.0
  tonemap_mode = FILMIC (2)
  adjustment_contrast = 1.05
  adjustment_saturation = 1.05
```

**结论**：4.6 新 glow pipeline（pre-tonemap, screen blend）下，从 4.5 旧配方迁移
**不需要全推翻**，但 strength / bloom / hdr_threshold 三个旋钮需要重调。
Day 1 v01→v02 的调整证明 30% 范围内的微调就能从"过曝"回到"对的体感"。

### F3 · 三材质差异化的旋钮模式

发现 **3 个材质共享同一 glow baseline + 各自只动 PointLight2D + CanvasModulate**
的模式可行 —— 不需要每个场景一套独立 Environment。这对 E 组实装的工程意义：

| 场景级 | 一套共享 Environment 资源 |
|---|---|
| 单光源级 | PointLight2D 的 color / energy / texture_scale + 各自渐变贴图 |
| 氛围级 | CanvasModulate.color 决定整张画面冷暖偏移 |

→ 写入 E 组 implementation 接口要求：暖光资源用 `LightingProfile`（待命名）
Resource 封装 (PointLight2D config + CanvasModulate color)，3 种 preset
（窗 / 路灯 / 油灯）+ 每场景挑一个 + 真场景实装期再微调。

### F4 · Steam Deck profiling 待跑（follow-up）

本 spike 在 Windows D3D12 跑通；Steam Deck（GLES3 / GLES2 fallback 或 Vulkan）
**未实测**。AC #5 "Steam Deck（或最低性能档代理设备）跑 1 次截图" 在 solo+AI
模式下降级为 follow-up：

- **Owner**: performance-analyst
- **Trigger**: ADR-0014 amendment 启动时（VS1-02 done 后第一个 work session）
- **Risk**: HDR + glow 在 GLES3 / GLES2 fallback 下表现差异大，可能需要 fallback
  路径（Compatibility renderer + 简化 glow / 预烘焙）

## Files

- `prototypes/warm-glow-spike/`（独立 Godot 工程，3 场景 + autoload）
  - `project.godot`
  - `scenes/window_glow.tscn`
  - `scenes/streetlight.tscn`
  - `scenes/interior_lamp.tscn`
  - `scripts/screenshot_helper.gd`（autoload；F1/F2/F3 切场景 + S 截图 + ESC 退出）
  - `README.md`
- `production/qa/evidence/`
  - `vs1-02-window-glow-v01.png`（调参前 baseline）
  - `vs1-02-window-glow-v02.png`（调参后 AD 接受）
  - `vs1-02-streetlight-v01.png`
  - `vs1-02-interior-lamp-v01.png`

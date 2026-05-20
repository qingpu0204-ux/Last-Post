# Warm Glow Spike (VS1-02)

Sprint 1 视觉铁律验证 — VS Top Risk #2。

## Hypothesis Under Test

**Godot 4.6 Forward+ 渲染下，能否用 CanvasModulate + Light2D + WorldEnvironment glow 做出符合 art-bible §1 "Everything Must Glow" 铁律的暖光感**。

铁律具体：
1. 画面里至少有 1 个温暖光源作为情感焦点
2. 暖光是画面里最亮 / 最饱和的地方
3. 暖光"溢出"到周围像素但不糊画面（参考 HD-2D / Octopath CotC）
4. art-bible §4.1 暖光组 6 色为唯一暖光取色范围

## 4.6 关键风险

Godot 4.6 **glow 处理时机从 tonemapping 之后改到之前**（4.5 → 4.6 breaking change）。
旧 LLM 知识 / 网上 tutorial 的 glow 配方在 4.6 会"看起来不一样"。本 spike 主要价值就是**摸出在 4.6 跑通的 glow intensity / strength / bloom 起点值**。

## How to Run

```bash
# Godot 编辑器打开
"/path/to/Godot_v4.6.2-stable_win64.exe" --path prototypes/warm-glow-spike --editor

# 直接跑主场景
"/path/to/Godot_v4.6.2-stable_win64.exe" --path prototypes/warm-glow-spike
```

或编辑器内：菜单 Project → Open Project → 选 `prototypes/warm-glow-spike/project.godot`。

## In-Game 控制

| 键 | 动作 |
|---|---|
| **S** | 截图存到 `screenshots/[场景名]_[时间戳].png` |
| **ESC** | 退出 |

## Day 1 EOD 交付（2026-05-20）

**只做 1 个材质（窗户透光）**，提交 AD 早判断 — FAIL 早升级（story line 44）。

- 主场景：`scenes/window_glow.tscn`
- 调参旋钮（按优先级排序，每改 1 项截图前后对比）：
  1. `WindowLight.energy` — **最敏感**（暖光强度）
  2. `Env_glow.glow_intensity` / `glow_strength` / `glow_bloom` — 4.6 新 glow pipeline 起点值，预计需 ±50% 重调
  3. `WindowLight.texture_scale` — 光晕扩散范围
  4. `CanvasModulate.color` — 环境氛围底色 / 黄昏冷暖偏移
  5. `WindowPane.color` — 窗户本体色（与 art-bible §4.1 暖光组 6 色对照）

## Day 2（待 AD verdict 后再开）

- `scenes/streetlight.tscn` — 路灯（暖钨丝）
- `scenes/interior_lamp.tscn` — 家内灯（油灯 / 台灯）
- 3 张截图汇总到 `production/qa/evidence/vs1-02-warm-glow.md` + AD verdict

## Status

✅ **Concluded — PASS, 2026-05-20**

## Findings

详见 `production/qa/evidence/vs1-02-warm-glow.md`。核心 4 条：
- **F1**：抽象 demo 不能完全替代真场景验收 — 输出值是 starting baseline，E 组实装时必须留 ≥ 0.5d 二次评审
- **F2**：Godot 4.6 glow 跑通的 baseline 旋钮组（intensity=1.2 / strength=1.0 / bloom=0.3 / hdr_threshold=0.85）
- **F3**：3 材质共享同一 Environment + 各自动 PointLight2D + CanvasModulate 的模式可行（建议 E 组用 LightingProfile Resource 封装）
- **F4**：Steam Deck profiling 未实测，降级为 ADR-0014 amendment follow-up（performance-analyst）

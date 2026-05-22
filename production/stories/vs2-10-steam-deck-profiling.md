# VS2-10: ADR-0014 Steam Deck profiling 初步

## Meta

| Field | Value |
|-------|-------|
| **ID** | VS2-10 |
| **Sprint** | 2 |
| **Priority** | nice-to-have |
| **Estimate** | 1.0d |
| **Owner** | performance-analyst |
| **Dependencies** | VS1-02（warm-glow spike · F4 finding） |

## User Story

As a technical director,
I want a Steam Deck baseline profiling report,
so that we know the Godot 4.6 + 2D lighting rendering path is within performance budget before investing further in visual features.

## Context

VS1-02 warm-glow spike（`prototypes/warm-glow-spike/`）在 Windows D3D12 跑通了 CanvasModulate + PointLight2D + WorldEnvironment.glow 三材质，但 **Steam Deck 实机未实测**（F4 finding）。

ADR-0014 Validation Criteria #6 要求：
> MANUAL Steam Deck 帧率测试 — 全 PointLight2D 激活时 60 FPS 稳定 (≤ 500 draw calls / frame)

本 story 在无 Steam Deck 实机条件下，先用 Godot `--headless --verbose` profiling + 开发者机器 baseline 建立参考值。

## Scope

**In scope**:
1. 用 `prototypes/walkable-scene/` 跑 Godot headless profiling（FPS / draw call / VRAM 估算）
2. 对比 `prototypes/warm-glow-spike/`（有 glow）vs `prototypes/walkable-scene/`（无 glow）的渲染开销
3. 写出 `docs/spikes/steam-deck-baseline.md`，与 VS1-02 F4 finding 交叉引用

**Out of scope**:
- Steam Deck 实机 profiling（无实机）
- Godot profiler GUI 抓帧分析（headless 环境）
- 动态场景 profiling（目前 prototype 静态场景）

## Acceptance Criteria

| # | AC | Gate |
|---|---|------|
| AC-1 | `docs/spikes/steam-deck-baseline.md` 存在，含 (a) 测试方法论 / (b) FPS baseline / (c) draw call 估算 / (d) VRAM 估算 / (e) 与 VS1-02 F4 交叉引用 / (f) Steam Deck 上限估算 | BLOCKING |
| AC-2 | 与 VS1-02 F4 finding 交叉引用：确认 PointLight2D 共享纹理对 draw call 的影响 | BLOCKING |
| AC-3 | 给出 ≥3 个 actionable finding（含 severity / recommendation） | BLOCKING |

## Evidence

（待完成后填入）

## Notes

- Godot 4.6 `--verbose` 输出包含 `FPS` / `Video Memory` / `Draw calls` 基础信息
- walkable-scene prototype 有 3 个场景（home / street / grandma），含 PlayerController 移动
- Steam Deck LCD GPU：RDNA 2 CUs ×4，bandwidth 88 GB/s，4 GB VRAM（与系统共享）
- technical-preferences 预算：60 FPS / ≤ 500 draw calls / ≤ 2 GB RAM

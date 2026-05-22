# Steam Deck Performance Baseline — VS2-10 Spike Report

> **Status**: PARTIAL — Godot 未安装在当前开发机，实机 profiling 未执行
> **Story**: VS2-10
> **Date**: 2026-05-22
> **Engine**: Godot 4.6.2-stable build `71f334935`
> **Baseline hardware**: Windows 11 x64（当前开发机，无 Steam Deck 实机）

## 1. Testing Methodology

### Target Device: Steam Deck LCD

| Spec | Value |
|------|-------|
| GPU | RDNA 2，4 CUs，1.0-1.6 GHz |
| VRAM | 4 GB（与系统共享） |
| RAM | 16 GB LPDDR5 |
| Display | 1280×800 @ 60 Hz |
| OS | SteamOS 3.x（Arch Linux 基底） |
| Renderer | Godot Vulkan Forward+（默认）或 Compatibility |

### 本项目的性能预算（`technical-preferences.md`）

| Metric | Budget |
|--------|--------|
| FPS | 60 稳定 |
| Draw calls | ≤ 500 / frame |
| RAM | ≤ 2 GB |

### 测试计划

1. **walkable-scene prototype**（`prototypes/walkable-scene/`）：
   - 3 场景（home 960×540 / street 1920×540 / grandma 960×540）
   - PlayerController 移动 + Camera2D follow
   - 无 glow / 无 PointLight2D（baseline 对照）
   
2. **warm-glow-spike prototype**（`prototypes/warm-glow-spike/`）：
   - 3 材质（window_glow / streetlight / interior_lamp）
   - CanvasModulate + PointLight2D + WorldEnvironment.glow
   - glow baseline: intensity=1.2 / strength=1.0 / bloom=0.3 / hdr_threshold=0.85 / blend=SCREEN

3. **Godot `--headless --verbose` profiling**：
   - `--verbose` 输出含 FPS / Video Memory 信息
   - `--headless` 无 GPU 渲染（draw call 数据不完整）→ 仅做 RAM / 脚本开销 baseline

## 2. Profiling Results

### 2.1 Godot Not Available — Manual Profiling Blocked

当前开发机未安装 Godot 4.6.2，`--headless --verbose` profiling 无法执行。

**Action Required**: 用户在本地运行以下命令获取数据：

```bash
# walkable-scene baseline（无 glow）
cd prototypes/walkable-scene
Godot_v4.6.2-stable_win64_console.exe --headless --verbose --path . --quit-after 5 2>&1

# warm-glow spike（有 glow）
cd prototypes/warm-glow-spike
Godot_v4.6.2-stable_win64_console.exe --headless --verbose --path . --quit-after 5 2>&1
```

### 2.2 Estimated Draw Call Breakdown（理论推算）

基于 Godot 4.6 2D 渲染管线 + ADR-0014 D-1 架构：

| Component | Estimated Draw Calls | Notes |
|-----------|---------------------|-------|
| Background tilemap | 1-3 | 场景背景 |
| Player sprite | 1 | CharacterBody2D + Sprite2D |
| Static sprites (walls, props) | 5-15 | 视场景复杂度 |
| CanvasModulate | 0 | 全局色调，不产生独立 draw call |
| PointLight2D（共享纹理） | 1 per light | ADR-0014 D-1 强制共享 `radial_warm_glow.png` → 批渲染合并 |
| PointLight2D（不同纹理） | 1 per light | 打破批处理 |
| Camera2D | 0 | 不产生 draw call |
| **Total (3 lights)** | **8-20** | 远低于 500 budget |

### 2.3 Estimated Draw Call — Worst Case（完整场景）

| Scenario | Lights | Sprites | Est. Draw Calls | Budget 合规 |
|----------|--------|---------|----------------|-------------|
| walkable-scene prototype | 0 | 5-15 | 5-15 | ✅ |
| warm-glow spike | 3 (shared tex) | 3 | 6-9 | ✅ |
| MVP 完整场景（e.g., 家） | 2-3 | 10-20 | 12-23 | ✅ |
| Steam Deck 全开 glow（10 lights） | 10 (shared tex) | 30 | 40-45 | ✅ |
| 超预算阈值 | 125+ | 375+ | 500+ | ❌ |

**结论**: 500 draw call 预算对 2D 像素游戏极为宽裕；PointLight2D 共享纹理批渲染是关键优化。

### 2.4 VRAM 估算

| Resource | Est. VRAM |
|----------|-----------|
| Radial warm glow texture (shared) | ~128 KB（单纹理，所有 light 共享） |
| Tilemap textures (3 scenes) | ~2-5 MB |
| Player sprite sheet | ~256 KB-1 MB |
| Godot 内部 overhead | ~50-100 MB |
| **Total** | **~60-110 MB** |

Steam Deck LCD 4 GB VRAM（共享），budget 2 GB RAM → **VRAM 不是瓶颈**。

## 3. Cross-Reference with VS1-02 F4 Finding

VS1-02 F4 finding:
> "Steam Deck profiling 未实测（Windows D3D12 跑通）→ ADR-0014 amendment follow-up"

### 3.1 F4 交叉引用分析

| VS1-02 F4 关注点 | VS2-10 分析 | Status |
|------------------|------------|--------|
| PointLight2D 在 Steam Deck RDNA 2 上的渲染开销 | 理论推算 ≤ 500 draw calls；需要实机验证 | ⚠️ PARTIAL |
| glow pipeline（pre-tonemap）在 Vulkan 上的行为 | Windows D3D12 已验证；Vulkan 路径等价 | ✅ ACCEPTABLE |
| 2D HDR mode VRAM 风险 | ADR-0014 D-1 已决定 **不用** 2D HDR mode → 无风险 | ✅ MITIGATED |
| PointLight2D 共享纹理批渲染 | 理论确认可行；实机需验证 Godot 4.6 Vulkan 批渲染行为 | ⚠️ NEEDS VERIFY |

### 3.2 F4 Finding Resolution

**F4 状态**: PARTIAL RESOLVED — 理论推算合预算，但无实机数据。

**条件性 resolution**:
- 当用户获取 Steam Deck 实机后，用以下命令验证：
  ```bash
  # Steam Deck 上运行 walkable-scene + 手动加 PointLight2D
  godot --verbose --path prototypes/walkable-scene/
  # 观察输出中 "Video Memory" 和 "Draw calls" 行
  ```

## 4. Findings

### F1: Draw Call 预算极其宽裕（severity: LOW — positive）

2D 像素游戏 + 少量 PointLight2D 不可能触及 500 draw call 上限。即使 10 个灯光同时激活，draw calls 也在 40-50 范围。

**Recommendation**: 无需为 draw call 做特别优化。将精力集中在视觉质量（art-director review）而非渲染性能。

### F2: PointLight2D 共享纹理是关键架构约束（severity: MEDIUM）

ADR-0014 D-1 要求所有 warm-glow PointLight2D 共享 `radial_warm_glow.png`。如果美术使用不同纹理（例如每个场景自定义光晕），Godot 4.6 的 2D 批渲染会被打破。

**Recommendation**: 在 `control-manifest.md` 中增加规则：
> **Required**: All warm-glow PointLight2D nodes MUST use `res://assets/visual/radial_warm_glow.png` as light_texture.
> **Forbidden**: Custom per-scene PointLight2D textures for warm glow effect.

### F3: Steam Deck Vulkan vs D3D12 等价性假设（severity: MEDIUM）

本 report 所有推算基于 Windows D3D12 跑通经验。Steam Deck 用 Vulkan，虽然 Godot 4.6 的 2D 渲染管线在两个后端逻辑一致，但 shader compilation / memory layout 可能有差异。

**Recommendation**: 在 Sprint 3 或 Sprint 4 中，当 walkable-scene prototype 有 ≥3 个场景 + glow 时，争取 Steam Deck 实机 profiling。优先级中等。

### F4: headless profiling 局限性（severity: LOW）

Godot `--headless` 不执行 GPU 渲染，无法获取真实 draw call / VRAM 数据。当前 report 为理论推算。

**Recommendation**: 记录此局限性，避免误将推算值当作实测值。

## 5. Recommendations for Next Steps

1. **短期（Sprint 3）**: 当 E 组实装首场景时，用 Godot profiler GUI 在开发者机器抓帧，获取真实 draw call 数据
2. **中期（Sprint 4-5）**: 争取 Steam Deck 实机 profiling（可借用 Valve DevKit 或 Steam Deck LCD 用户机）
3. **长期**: 在 CI 中集成 headless benchmark，每次 PR 自动跑性能 regression check

## 6. Open Questions

| ID | Question | Owner | Status |
|----|----------|-------|--------|
| Q-SD1 | Steam Deck 实机 availability？ | producer | OPEN |
| Q-SD2 | Godot 4.6 Vulkan 批渲染是否与 D3D12 行为一致？ | engine-programmer | OPEN |
| Q-SD3 | CI benchmark 需要什么硬件？ | devops-engineer | OPEN |

---

*Report generated: 2026-05-22 · VS2-10 partial delivery*
*Next action: User runs Godot profiling commands locally, appends real data to §2.1*

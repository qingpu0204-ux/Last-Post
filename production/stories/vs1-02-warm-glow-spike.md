# VS1-02 — E 暖光 shader spike（Godot 4.6 Forward+）

| Field | Value |
|---|---|
| Type | Visual/Feel |
| Priority | Must Have |
| Estimate | 2.0 工作日 |
| Status | done ✅ 2026-05-20 |
| Owner | godot-shader-specialist + art-director |
| Sprint | 1 |
| Dependencies | — |

## GDD / ADR References
- `design/art/art-bible.md` 暖光铁律（§ 关于光 / 色温 / 边缘软度）
- ADR-0014 渲染管线 + Steam Deck 性能约束
- VS milestone §2 E 组验收 + §6 Top Risk #2

## 上下文 / Why
"暖光" 是支柱 2 视觉铁律。如果 Godot 4.6 Forward+ 渲染下做不出符合 art-bible 的暖光感，整个 VS 视觉立柱崩塌。必须 Sprint 1 早判。

## Acceptance Criteria
1. 在 `prototypes/warm-glow-spike/` 建立独立 Godot 4.6 工程
2. 实现 3 个暖光材质 demo：
   - 窗户透光（夜 / 黄昏室内透出）
   - 路灯（暖钨丝）
   - 家内灯（油灯 / 台灯）
3. 同一参考场景（黄昏时刻 + 简单几何）渲染 3 张 screenshot 写入 `production/qa/evidence/vs1-02-warm-glow.md`
4. 每材质有主动发光源（emissive > 0）+ 合理 falloff
5. 在 Steam Deck（或最低性能档代理设备）跑 1 次截图（ADR-0014 profiling 前置）
6. art-director 在 evidence 文件写 verdict：
   - "暖到位（PASS）" → 暖光做法定型，进入 E 组实现
   - "偏冷需迭代（CONCERNS）" → 1 轮迭代
   - "重做（FAIL）" → 升级 art-director + godot-shader-specialist 联合

## Test Evidence
- **Type**: Visual/Feel → 无自动化测试
- **Evidence path**: `production/qa/evidence/vs1-02-warm-glow.md`（含 3 screenshot + AD verdict）
- **Sign-off gate**: BLOCKING — AD verdict 未写不能 mark done

## Implementation Notes
- Godot 4.6 Forward+ 默认 — 不要切 Compatibility（除非性能严重不达标）
- 注意 Godot 4.6 的 glow rework（VERSION.md 提到的高风险变更）— 暖光感很大程度依赖 glow / bloom，先看 4.5→4.6 migration doc 暖光相关章节
- 不要追求材质复杂度 —— 这是铁律验证，目标是"AD 看一眼说对"
- 第 1 天 EOD 出 1 个材质交 AD 早判断，FAIL 早升级
- **视觉参考**：HD-2D 风格，特别参考 **Octopath Traveler: Champions of the Continent（大陆的霸者）** —— 手游版的 bloom / emissive / 灯光节流调参与本项目 Steam Deck 性能档量级一致。详见 `design/art/art-bible.md` § 9.5（暖光技术参考）。第 1 天 EOD 出窗户透光材质时，找一张 CotC 夜晚城镇截图作为 AD 评审参考基准。

## Files to Create / Modify
- `prototypes/warm-glow-spike/` 新建独立 Godot 工程（不污染 src/）
- `production/qa/evidence/vs1-02-warm-glow.md`（新建）

## Risk Mitigation
若 AD verdict = FAIL：
1. 升级到 art-director + godot-shader-specialist 联合 session
2. 评估是否切 Compatibility 渲染或改用预烘焙
3. 极端情况：触发 ADR-0014 amendment，VS art-bible 暖光实现路径修订

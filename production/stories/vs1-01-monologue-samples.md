# VS1-01 — G 独白样稿验证（5 段）

| Field | Value |
|---|---|
| Type | Visual/Feel（创作评审） |
| Priority | Must Have |
| Estimate | 3.0 工作日 |
| Status | ready-for-dev |
| Owner | writer + narrative-director |
| Sprint | 1 |
| Dependencies | — |

## GDD / ADR References
- `design/gdd/systems-index.md` G 组（#14 内心独白 + #17 日志 + #15 纪念物件）
- VS milestone §2 G 组验收 + §6 Top Risk #1
- VS milestone CD 调整 #1（路径变体差异化措辞）+ #3（回调 F "被记住的细节"）

## 上下文 / Why
G 组是 VS 唯一的"幻想交付载体"。如果独白模板写不出"末日余温 / 人际温度"，整个 VS 概念失败。Sprint 1 第 1 周必须验证此风险。

## Acceptance Criteria
1. 5 段样稿全部写入 `design/narrative/monologue-samples-s1.md`：
   - 递信后即时独白 ×3（对应 3 封信）
   - 归家总结独白 ×2（对应 2 个路径变体）
2. 至少 2 段对应不同路径变体，措辞可辨差异（不是仅替换名词 — 要差在意象 / 节奏 / 视角）
3. 至少 1 段含 F 居民"被记住的细节"hook（即使 F 未实现，预留 `{{remembered_detail}}` 占位 + 注释说明）
4. 每段标注：触发上下文（信件 ID / 路径变体）+ 字数 + 预期阅读时长
5. creative-director 在文件 header 写 verdict：
   - "幻想可交付（PASS）" → 进入 G 组实现
   - "需迭代（CONCERNS）" → 1 次返工机会
   - "不可交付（FAIL）" → 触发 Risk Mitigation：砍至 2 段 + 模板，VS scope 修订

## Test Evidence
- **Type**: Visual/Feel → 无自动化测试
- **Evidence path**: `design/narrative/monologue-samples-s1.md`（含 CD verdict header）
- **Sign-off gate**: BLOCKING — verdict 未写不能 mark done

## Implementation Notes
- 主观语言警示：核心幻想词（余温 / 温度 / 末日）必须有具体落点（某句意象 / 某个动词），CD review 会逐句点
- 第 2 天 EOD 出 ≥2 段交中期 review，避免到 D+3 才发现方向错
- 不要追求文学性圆熟 —— 这是模板验证，不是终稿；过度打磨等于偷工作量

## Files to Create / Modify
- `design/narrative/monologue-samples-s1.md`（新建）

## Risk Mitigation
若 CD verdict = FAIL：
1. 立即停止追加 → 不进 buffer
2. 砍至 2 段 + 1 个文本模板（带变量插槽）
3. 触发 VS scope 修订：G 组验收降级为"模板驱动 + 2 段手写"

# Narrative Arc Registry

*Created: 2026-05-15*
*Owner: narrative-director*
*Source decision: `design/decisions/letter-data-d1-d7.md` § D7*

> 命名弧（named arc）= 跨收信人 / 跨主题的叙事弧。LetterResource 的 `arc_id` 字段引用此处的弧 ID。空 `arc_id` 则 fallback 为 `recipient_id`（单收信人弧）。

## 注册规则

- **命名约定**：`arc_{slug}`，snake_case
- **必填字段**：涉及收信人列表、设计意图、预期信件数、owner
- **新增需审批**：narrative-director；写进版本迁移记录
- **编辑器软 lint**：letter 的 `arc_id` 非空且不在本注册表 → WARNING（允许草稿期使用，不阻断加载）
- **校验**：letter 的 `recipient_id` 必须出现在所属弧的"涉及收信人"列表内

## Registered Arcs

> 草稿期，待 narrative-director 写到具体信件时陆续填入。以下为示例格式。

### 示例（待替换为真实弧）

#### `arc_mountain_top_relocation`

- **涉及收信人**: TBD（预期 2–3 户山顶居民）
- **设计意图**: 山顶集体下山搬迁的多线故事，承载 Pillar 2（地形即叙事）与小镇衰退主线
- **预期信件数**: 6–10 封
- **owner**: narrative-director
- **状态**: PROPOSED（未投入写作）

#### `arc_osmanthus_year_1968`

- **涉及收信人**: TBD
- **设计意图**: 某个具体年份的集体回忆，承载 Pillar 5（家会记住）与 `nostalgia` 标签的密度
- **预期信件数**: 3–5 封
- **owner**: narrative-director
- **状态**: PROPOSED

---

> **MVP 阶段规模约束**：建议命名弧 ≤ 3 条，覆盖 ≤ 40% 信件。剩余信件用默认单收信人弧（`arc_id` 留空）。命名弧过多会让 Journal Book 的弧 timeline 视图变碎。

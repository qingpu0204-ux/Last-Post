# VS2-04: F Resident Profile GDD VS1-01 findings 回填

> **Status**: done
> **Priority**: must-have
> **Sprint**: 2
> **Estimate**: 1.5d
> **Owner**: game-designer + narrative-director
> **Depends on**: VS1-01 (monologue-samples-s1.md MVCS 锁定)

## Story

作为 Resident Profile GDD 的**数据填充**，
I want VS1-01 锁定的 MVCS 6 角色的 profile 字段 + postman×recipient 关系矩阵初始值回填到 GDD 中，
so that LetterDataSystem 的 `postman_relationship_note_key` 有上游真值源，下游系统（Route Planning / Letter Delivery / Inner Monologue）有可实例化的居民数据可引用。

## Context

VS1-01 monologue-samples-s1.md 锁定了 MVCS（最小可写人物集）6 角色 + 3 封信件。
resident-profile.md GDD 已 APPROVED（schema / 状态机 / 信号 / API 全定），但缺少：
1. MVCS 角色的具体 profile 字段值（subtext / writer_voice / key_images / theme_tags / family_relations / home_location）
2. postman×recipient 关系矩阵 6 条初始 entry（每条 ≥30 字 note）
3. home_location 的 LocationID 提案（scene-management D2 锁声明"由本 GDD 联合决定"）

本 story 不写 .tres 资源文件（实现期），只在 GDD 中锁定数据。

## Acceptance Criteria

### AC #1 — MVCS 居民 Profile 表
- 在 resident-profile.md 新增 "§ MVCS Resident Profiles" 节
- 包含 6 角色的完整 profile 字段：id / display_name_key / home_location / subtext_about_them_key(≥40字) / writer_voice_note_key(≥30字) / key_image_keys / theme_tags / family_relations / leaves_day / leaves_trigger_by_letter / leave_reason_key

### AC #2 — Postman×Recipient 关系矩阵
- 6 条 (the_postman, resident_id) entry
- 每条含 relationship_tone enum + note_key(≥30字 i18n 文本)
- note 与 monologue-samples-s1.md 的邮差视角一致

### AC #3 — LocationID 提案
- 为 MVCS 居民提议 home_location LocationID 值
- 标注为 "Proposed — scene-management D2 待锁定"
- 与 scene-management.md 已声明的 enum 值（POST_OFFICE / FAMILY_HOME / MOUNTAIN_TOP / RIVER_BANK / LI_HOUSE_DOOR）对齐

### AC #4 — GDD 内部一致性
- family_relations 互指正确（A→B 的 spouse 在 B→A 有 mirror）
- theme_tags 与 monologue-samples-s1.md 意象系统一致
- leaves_day / leaves_trigger_by_letter 与 GDD § Formulas R1 示例一致

## Evidence

| 项 | 值 |
|---|---|
| 实现文件 | `design/gdd/resident-profile.md`（691 行 → 870 行，+179 行 MVCS 数据） |
| 新增节 | `§ MVCS Resident Profiles（VS1-01 锁定）` — 6 角色 profile + 关系矩阵 + LocationID 提案 |
| 居民数 | 6（ayan / ayan_friend / grandma / grandson / wife / husband） |
| subtext_about_them_key | 6 条，全部 ≥40 字 ✅ |
| writer_voice_note_key | 6 条，全部 ≥30 字 ✅ |
| family_relations 互指 | grandma↔grandson (parent/child) ✅ / wife↔husband (spouse, public 不对称) ✅ / ayan_friend→ayan (friend, L9 warning ack) ✅ |
| Postman×Recipient 矩阵 | 6 entry（the_postman × 6 residents）/ 每条 ≥30 字 note / tone 枚举复用 letter-data 6 enum ✅ |
| LocationID 提案 | LI_HOUSE_DOOR（已声明）+ GRANDMA_HOUSE / ABANDONED_HOUSE（Proposed walking）+ ABROAD / FRONT_LINE（Proposed 叙事标记） |
| AC #1（MVCS 表）| ✅ 6 角色 × 15 字段 |
| AC #2（关系矩阵）| ✅ 6 entry，note 与 monologue 视角一致 |
| AC #3（LocationID）| ✅ 9 个 LocationID 汇总，5 个 Proposed |
| AC #4（内部一致性）| ✅ family_relations 双向验证 + theme_tags 对齐 monologue 意象 |
| 新增 Open Question | Q-RP6（ABROAD / FRONT_LINE 叙事性 LocationID 的 scene-management 处理方式） |
| 实耗 | ~15 min（1.5d 时盒 / 大量节余） |

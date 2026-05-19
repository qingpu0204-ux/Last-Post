# Letter Data System — Review Log

## Review — 2026-05-14 — Verdict: MAJOR REVISION NEEDED

**Scope signal**: L (Foundation 系统、7 下游、4 公式、8 状态机；可能催生 1 个新 ADR：PackedScene 加载策略 / Effect 多态序列化)
**Specialists**: game-designer, systems-designer, narrative-director, qa-lead + creative-director（资深综合）
**Blocking items**: 13 | **Recommended**: 11 | **Nice-to-have**: 7
**Prior verdict resolved**: First review (无前置)

### Summary

GDD 的架构骨架对（多态 effect 列表、状态机、i18n + 热重载纪律），5 Pillar 的数据映射意图清晰，**不需要推倒重来**。但是项目"叙事 DNA 容器"在三个层面带伤：(a) **schema 根级未收口**（LetterTag 受控字典从未定义、状态机 3 个缺口 `delivered_unread→expired` / `unreachable` / `_orphans`、`PackedScene dialogue_scene` 内嵌 .tres 威胁 Steam Deck 2GB 内存）；(b) **AI 散文燃料不足且规则可被绕过**（"散文 token > enum token"用 7 字 subtext 即可满足；AC 禁英文 enum 字符串在中文构建里是空头检查）；(c) **Pillar 5 载体（Journal Book）在 schema 里无字段落点**。Creative-director 还指出主评审员盲点：可访问性 + 字号联动要求信件正文携带版式元数据（手写体/印刷体/字号上限/TTS 允许），缺位即 Steam Deck + 可访问性双承诺的隐形违约。

由于本 GDD 是设计顺序 #1 + 7 个下游系统的契约源，**不接受 APPROVED-with-conditions**。修订聚焦 4 件事：schema 收口 / 散文燃料 / Journal 字段 / 版式元数据。预计一轮修订即可结。

### 13 个阻塞项（修订前必须解决）

**Schema / 数据结构（6）**
1. `LetterTag` 受控字典从未定义 — 写作者写不了第一封信
2. 状态机 3 缺口：`delivered_unread→expired` 转移漏定 / `unreachable` 不在 States 表 / `_orphans` 隔离桶无路径
3. L2 过期判定漏 `returned_to_office` 状态
4. L1 + `expired→archived` 在秋末矛盾；L3 `delivered_at_timestamp` 来源未指定破坏确定性 AC（追加 `letter.id` lex 作终极仲裁）
5. `PackedScene dialogue_scene` 内嵌 .tres → 改为 `String` 路径 + 懒加载（Steam Deck 内存阻塞）
6. `monologue_polish_status` 是创作流水线状态却进运行时 Resource → 移到创作 sidecar + 在 sidecar 建模 `polished → needs_refresh`

**叙事 / AI 燃料（2）**
7. **[最高优先级，creative-director 升级]** AI 散文燃料不足；需要每字段最低字数（subtext ≥40字 / postman_reads ≥30字 / recipient_state_note ≥25字 / postman_carries_forward ≥30字）
8. AC line 419 中文 enum 过滤是空头检查 → 替换为提示词级语义守护 + 写作者人工 polish 关卡

**Game Design（2）**
9. `requires_letter_ids` AND-only 是反 Pillar 1 的"看不见的失败" → 错过分支须产替代 Keepsake/Monologue 钩子，或把 Q5 OR 逻辑升级为锁前必决
10. `arc_position` × `is_terminal_letter` × `is_first_letter_to_recipient` 字段重叠允许矛盾态 → 合并为派生 `recipient_arc_role`

**QA（1，含多条）**
11. 11 条 AC 不可独立测试 + 9 个 AC 覆盖缺口（qa-lead 已给每条具体改写：热重载、grace 时序、IM 列表排序、突变 assert、enum 过滤、orphan 阈值的 `≤` vs `>`、性能基准机型、确定性 N=10 SHA-256 等；缺口包括 `blocks_letter_ids` / `unreachable` / `_orphans` / 主信号 / `read_by_player` / 帧序 / 循环检测 / IM 排序 / `delivered_unread→delivered` 触发源）

**Creative-director 升级 / 新增（2）**
12. **[creative-director 从建议升级]** Journal Book 字段缺失（journal_excerpt_key / keepsake_link_id / reread_unlocks_monologue_id）→ Pillar 5 的载体在 schema 无落点
13. **[creative-director 新增，4 专家盲点]** 可访问性 / 版式元数据缺位 → 信件正文需携带 `presentation` 子结构（手写体/印刷体/字号上限/TTS 允许 / 大字号 fallback 策略）

### 11 个建议项（不阻塞但重要）

- 7 桶 EmotionalTone 会塌缩（wistful/bittersweet/resigned 在秋日告别弧语义重合）→ 改 5 桶或 2 轴 valence × activation
- `letter_writer_voice` 4 enum 必然撞车（鸽巢）→ 移到 ResidentProfile 作 `sender_voice_signature_key`
- `postman_relationship_to_recipient` 6 enum 扁平化 Pillar 3 → 加 `postman_relationship_note_key`（这扇门、这一天）
- `key_images` 对 AI 不透明 → 外置 `content/key_images/{id}.md` 提供感官描述
- `arc_position` 没指明哪条弧 → 加 `arc_id`（默认=recipient_id）
- `prior_letter_refs` 易混 → 改名 `echoes_letter_ids` + 软 lint
- IM 还会要的字段：`time_of_day_delivered` / `weather_at_delivery_snapshot` / `recipient_response_register`
- `delivered_unread → in_postman_bag` 中止+跨午夜帧序歧义 → 规定中止先于 `day_ended` 结算
- Inspector 6 数组字段写作摩擦 → 自定义 EditorPlugin 或分组子资源
- `LetterEffect` 抽象基类 → 用 Godot 4.5+ `@abstract` 或写到 ADR
- `version: int` 无迁移握手（**creative-director 从阻塞降级到建议**）→ `MIN_SUPPORTED_VERSION` 常量 + 启动断言即可

### 7 个 Nice-to-have

- L4 空 effects 列表返回空数组（加 trivial AC）
- L1 边界：`current_day == available_day` 精确测试
- L2 `expires_day == available_day` 进 CI 而非仅编辑器
- `weather_override_intensity_floor=3` + 7 桶 → 文档化预期触发率（~30%）
- L4 `LetterUnlockEffect` 末位 → 同日 unlock 次晨可见（确认 Pillar 1 意图并显式声明）
- `is_terminal_letter` + `is_first_letter_to_recipient` 由派生而非作者填（与阻塞 #10 合并解决）
- 加 `sender_writing_circumstance_key`（写信时的处境，与 subtext 不同）

### 一处专家分歧（已合并解决，creative-director 认可）

`monologue_polish_status` 位置 —— game-designer 主张完全移出 LetterResource；narrative-director 想保留+加 `needs_refresh`。**合并方案**：移到创作 sidecar 并在 sidecar 内建模刷新路径。creative-director 终审认可，无需重新仲裁。

### Dependency Graph 状态

- ✗ time-calendar.md / save-load.md / resident-profile.md（声明的 3 个上游）—— 全部不存在
- ✗ 7 个下游 GDD —— 全部不存在（预期：本 GDD 是设计顺序 #1）

`/consistency-check` 必须在上游 3 份 GDD 落地后立即运行，验证双向声明一致性。

---

## Review — 2026-05-15 — Verdict: NEEDS REVISION

**Scope signal**: L（未变）
**Specialists**: game-designer, systems-designer, narrative-director, qa-lead + creative-director（终审）
**Blocking items**: 5 | **Recommended**: 12 | **Nice-to-have**: 6
**Prior verdict resolved**: 部分 —— 13 阻塞中 8 实质修复 / 5 部分修复或引入新缺陷

### Summary

作者 4 批修订是**实质性的**（LetterTag 字典、状态机三缺口、L2 returned_to_office、L3 lex 仲裁、PackedScene→String、sidecar polish 流水线、提示词级语义守护、Pillar 5 Journal Book、PresentationConfig、派生 recipient_arc_role 全部到位），骨架立住了。但修订沿袭一个常见失败模式：**schema 表面积膨胀快于不变量收口**——5 处新加的字段（arc_id / on_prereq_missed_effects / aliases / PresentationConfig caps / journal_excerpt_key fallback）都带未定义边缘，其中 3 处直接和 N=10 SHA-256 这个本 GDD 的脊梁契约冲突。4 个专家在 arc_id 问题上独立命中是真实信号；narrative-director 的 Pillar 侵蚀（journal fallback / uneasy-心结）和 silently-dropped postman_relationship_note_key 是 Pillar 2/3/5 的可执行性退化。

预计 6–9 小时单趟可结。结后用 `--depth lean` 验收，**不必再开第三轮 4 专家评审**——time-calendar GDD 本身会反向压力测试本轮的秋末顺序修法。

### 5 个真实阻塞（修订前必须解决）

**B1 [systems-designer + qa-lead] Determinism 基石塌陷**
- line 375 序列化字段集漏 `delivered_at_timestamp` → L3 仲裁键跨存档漂移 → N=10 SHA-256 AC 永远过不了
- AC line 553 元组缺 `ordered_signal_emission_log` → 不能检测 line 500 信号顺序回归
- 衍生：秋末 day_started 时 L1 vs unreachable(prereq miss) vs autumn carve-out 顺序未定；同帧 L3 lex 仲裁无 AC
- 修法：schema Runtime State 加 `delivered_at_timestamp: int` + 写进 line 375；改写 line 553 元组；新增 2 条 AC

**B2 [game-designer + systems-designer + qa-lead] on_prereq_missed_effects Pillar 1 兜底不可执行**
- 默认空数组 + 写作纪律未列强制 → 写作者跳过 = Pillar 1「温柔接住失败」沉默退化
- schema 接受 LetterUnlockEffect 进 missed list（链已断、语义不通）
- line 219 触发条件「requires not all satisfied」过宽（误触发 pending 状态）
- line 215/219 都是 `locked → unreachable` 但触发不同（读如重复行）
- AC line 532 只覆盖 day_started 路径，不覆盖 blocks_letter_ids
- 修法：编辑器 lint「requires 非空 → on_prereq_missed_effects 至少 1 条」；禁 LetterUnlockEffect 进 missed list；line 219 改为 `prereq ∈ {expired, unreachable}`；合并 215/219；扩 AC 覆盖 blocks 路径

**B3 [4 专家独立命中] arc_id 静默降级**
- 单封信用 arc_id → 静默降级 standalone（写作者意图丢失）
- 同收信人内 arc_id 混合 → 静默拆分多桶
- arc-registry.md 文件根本不存在（虚引用）
- arc_id 派生跨混合状态无 AC
- **用户选定路径 (b)**：保留字段，inline arc-registry 表格进本 GDD（≥3 信用才升级独立文件），加两条 hard lint（单信 arc_id 警告 / 同 recipient 混合 arc_id 警告），新增 AC 覆盖混合弧派生

**B4 [narrative-director] Pillar 侵蚀：Journal fallback + uneasy 语义错配**
- 中文信件结构「寒暄→近况→真意→收束」，「取首 60 字」永远落在寒暄 → Pillar 5 反向偏置
- `uneasy`（英 = 忐忑/轻度焦虑）≠ `心结`（中 = 多年情感淤积）→ 5 桶分布塌成 4 桶 + 垃圾收集桶
- **用户选定 (a)**：journal_excerpt_key 升强制字段 ≥30 字，删 auto-fallback
- **用户选定 (a)**：EmotionalTone uneasy → unresolved（与「心结」中文准确对齐）

**B5 [narrative-director + systems-designer] postman_relationship_note_key 静默丢失 + aliases 迁移握手未定义**
- prior recommendation #46 未采纳也未留决策痕迹 → Pillar 3 邮差视角削弱（6 enum 在 25 信 × 10 收信人下高度撞车）
- aliases 字段 line 55 / AC line 542 声称「自动迁移」但算法零定义（collision / 优先 / 持久 / _orphans 交互全空）
- **用户选定 (a)**：恢复 postman_relationship_note_key 在 ResidentProfile（sender×recipient 矩阵）；本 GDD 加引用 + Cross-References 表项
- aliases 加 5 行迁移握手 spec 子节

### 12 个推荐项（不阻塞但应一并修）

- R1 PresentationConfig fallback 无 AC（font_size_cap_pt 超过时 large_font_fallback 行为）
- R2 `returned_to_office → expired` 转移行漏写在状态表（RB-9）
- R3 LetterTag 12 字典：3 对冗余 + 2 类目混层；25 信 × 12×≥3 数学过紧 —— 砍到 9 或调分布
- R4 `reread_unlocks_monologue_id` 默认仅 terminal 过窄（Q6 应裁定）
- R5 `unreachable` 撞合两种语义 —— 加 `unreachable_reason` enum
- R6 AC line 524/526 重复 —— 合并
- R7 性能 AC（548-549）补 test harness 路径 + P 统计
- R8 sidecar `needs_refresh` 自动标记 AC
- R9 字数地板 + sidecar `polished` 关卡补语义密度勾选
- R10 `MIN_SUPPORTED_VERSION` 实际未在 GDD 出现 —— 补
- R11 `weather_override_intensity_floor` 强制点未指定（L3 内 vs 写作纪律）
- R12 Inspector 分组承诺（缓解 30+ 字段平铺的写作者疲劳）

### 6 个 Nice-to-have

- L4 空 effects 列表 trivial AC
- L1 `current_day == available_day` 边界 AC
- L2 `expires_day == available_day` 等值检测进 CI
- on_prereq_missed_effects L4-mirror 显式文档化
- intensity 1-2 在文档显式说明「参与独白色调但不染色天气」
- AC line 536 「至末尾标点优先」加无标点 fallback

### 专家分歧（终审已裁）

1. **MVP 信件砍量（25→15-18 / 18-20 / 不动）** —— 裁定本 GDD 范围外，是 producer 决策，加 Production Budget 引用即可，**不阻塞 schema**
2. **arc_id 完全 defer vs 就地修复** —— 用户裁定路径 (b)：保留 + inline registry + lint
3. **`reread_unlocks_monologue_id` Pillar 1 隐患 vs Pillar 5 峰值时刻** —— Recommended 不是 Blocker（R4），下次衡
4. **on_prereq_missed_effects 3 个角度** —— 合并为单 B2，五子修法清单

### 用户决策锁定（2026-05-15）

| Key | Choice | 理由 |
|---|---|---|
| B3 arc_id 路径 | (b) 保留 + inline registry + lint | 保留跨收信人弧能力 |
| B4-a journal_excerpt_key fallback | (a) 升强制字段 ≥30 字 | Pillar 5 不能被默认 fallback 反向偏置 |
| B4-b uneasy 重命名 | (a) unresolved | 与中文「心结」准确对齐 |
| B5 postman_relationship_note_key | (a) 恢复在 ResidentProfile | Pillar 3 邮差视角不能静默削弱 |

### Dependency Graph 状态（unchanged）

- ✗ time-calendar.md / save-load.md / resident-profile.md —— 全部不存在
- ✗ design/narrative/arc-registry.md —— 本轮新引入虚引用，将由 B3 修订 inline 进本 GDD 化解
- ✗ 7 个下游 GDD —— 全部不存在（预期）

### 后续

下一会话按 B1→B5 + R 系列共 6 批分批修订（详见 `production/session-state/active.md`），每批 show diff → 等批准 → 写文件 → 更新 active.md。全部修订完成后跑 `/design-review design/gdd/letter-data-system.md --depth lean`（单会话约 10 分钟）验收，不必再开第三轮 4 专家评审。

---

## Review — 2026-05-15 (lean) — Verdict: APPROVED

**Scope signal**: L（未变）
**Specialists**: Main reviewer only（lean mode；项目偏好"经历 2 轮全量评审已收敛，第三轮用 lean 验收即可"）
**Blocking items**: 0 | **Recommended**: 4 | **Nice-to-have**: 2
**Prior verdict resolved**: Yes —— 二次评审 5 阻塞 + 10 推荐均实质性收口

### Summary

B1-B6 共 6 批修订完成。5 个二次评审阻塞全部闭环：B1 Determinism（delivered_at_timestamp 进 schema + Save 序列化集 + AC 元组扩为五元组含两条 ordered log + 2 条新边缘 AC）/ B2 Pillar 1 兜底（字段触发源/默认/禁止内容显式 + § 7 lint + § 6 白名单 + 4 条新 AC）/ B3 arc_id 路径 (b)（2 条 hard lint + 派生混合行为 + § 5b inline registry + 2 条新 AC）/ B4 Journal + EmotionalTone（journal_excerpt_key 升强制 ≥30 字 + 删 fallback + uneasy → unresolved）/ B5 note_key + aliases（note_key 强制 ≥30 字 + ResidentProfile 矩阵契约 + § 5c 5 行 Save Migration spec + 5 条新 AC）。10 个推荐项 + 4 个 NTH 一并落地（unreachable_reason enum / MIN_SUPPORTED_VERSION / Inspector grouping / Performance harness 路径 + P95/P99 / sidecar needs_refresh AC / polish 关卡语义密度 / WeatherFloor 强制点 / returned_to_office→expired 转移行 / AC 重复合并 / PresentationConfig fallback AC）。

### 4 个推荐项（不阻塞实现）

- **R-A** Header bullet 3 历史字段名 `relationship_arc_node` → 已重写为 narrative metadata 字段集引用（修订时一并补）
- **R-B** transition 表新增三行 unreachable 转移行未显式声明 `unreachable_reason` 写入值；建议 Letter Delivery GDD 启动前补 mapping note
- **R-C** `locked / available_at_office → unreachable (blocked)` 不覆盖 `in_postman_bag`；blocks-while-in-bag 边缘需在 Letter Delivery GDD 启动周对齐（强制 unreachable vs 允许送达）
- **R-D** Header Status: Designed → Approved 2026-05-15（修订时一并补）

### 2 个 Nice-to-have

- aliases 数组无大小上限说明；letter 总数 ≤ 25 时膨胀风险可忽略，但建议加一句注释
- § 5b Arc Registry 表当前为空；可加一行 example 帮写作者理解列结构

### 本次会话内已落地的 housekeeping

- R-A 已修（letter-data-system.md header line 12）
- R-D 已修（Status / Last Updated / Last Verified 同步为 Approved 2026-05-15）

### 三轮评审收敛轨迹

| 轮 | Verdict | 阻塞 | 推荐 | NTH |
|---|---|---|---|---|
| 2026-05-14（首轮） | MAJOR REVISION NEEDED | 13 | 11 | 7 |
| 2026-05-15（二轮） | NEEDS REVISION | 5 | 12 | 6 |
| 2026-05-15（三轮 lean） | **APPROVED** | 0 | 4 | 2 |

### Dependency Graph 状态（unchanged）

- ✗ time-calendar.md / save-load.md / resident-profile.md / 7 下游 GDD —— 全部不存在（预期）
- arc-registry.md 虚引用已由 § 5b inline 表化解（B3）

### 后续

进入 `/design-system time-calendar`（设计顺序 #2）。`/consistency-check` 在 time-calendar / save-load / resident-profile 三上游 GDD 完成后立即运行，验证双向声明一致性（含 ResidentProfile sender×recipient 矩阵契约 + Save 序列化集含 delivered_at_timestamp + unreachable_reason）。


---

## Followup — 2026-05-15 — Signal rename in time-calendar B1

time-calendar GDD B1 修订（D1 锁定时）将原 `hard_fade_started` / `hard_fade_completed` / `hard_fade_threshold` 重命名为 `walk_home_started` / `walk_home_completed` / `walk_home_threshold`，因 D1 把 24:00 行为从"强制传送 + 强制黑屏"改为"迪发果带你回家步行过场"。letter-data GDD 中的 hard_fade 引用是非正式说明性（line 200/206 等），下次修订（如有）顺手统一即可，不影响已 APPROVED 状态。Letter Delivery GDD 启动时直接用新名 `walk_home_*` 订阅。

---

## Review — 2026-05-16 — Verdict: APPROVED (lean re-verification of cross-review v2 fixes)
Scope signal: L
Specialists: Main reviewer only (lean mode)
Blocking items: 0 | Recommended: 4 | Nice-to-have: 2
Prior verdict resolved: Yes — 三轮 APPROVED 2026-05-15 + cross-review v2 fixes (B-1 / W-1+W-2 / W-3 / WARN-A) 全部正确落入本 GDD（§ Save/Load Serialization 完整 / L579 dialogue_resume_required t=0 改绑 SceneManager.transition_completed / L643 serialize() P95 ≤ 0.7ms AC 已加 / 旧称 § L.4 → § Save/Load Serialization 单点保留 rename note）。
Summary: 4 项推荐（R-1 unreachable_reason 序列化 5-tuple → 6-tuple 三处补 / R-2 § L.4 旧称仅注释保留无需进一步动作 / R-3 cross-lock 验 time-calendar 公开 current_season_state 读 API / R-4 dialogue 内部 cursor 非本 serializer 职责显式 non-dep） + 2 NTH（L301 enum 列示遗漏 returned_to_office、§ 5b Arc Registry 仍空）。**用户决策：Accept as-is, move on**——4 项推荐均非阻塞，留待下次维护扫尾。systems-index 已由 Needs Revision → Approved（2026-05-16）。

### 四轮评审收敛轨迹

| 轮 | Verdict | 阻塞 | 推荐 | NTH |
|---|---|---|---|---|
| 2026-05-14 (1st) | MAJOR REVISION NEEDED | 13 | 11 | 7 |
| 2026-05-15 (2nd) | NEEDS REVISION | 5 | 12 | 6 |
| 2026-05-15 (3rd lean) | APPROVED | 0 | 4 | 2 |
| 2026-05-16 (4th lean, post cross-review v2) | **APPROVED** | 0 | 4 | 2 |

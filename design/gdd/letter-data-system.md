# Letter Data System (信件数据系统)

> **Status**: Approved 2026-05-15（三次 design-review --depth lean APPROVED）
> **Author**: user + game-designer + narrative-director + systems-designer (delegated)
> **Last Updated**: 2026-05-15
> **Last Verified**: 2026-05-15
> **Implements Pillar**: Pillar 2 (Every Letter is a Whole Person) — primary · Pillar 5 (The Home Remembers) — supports keepsake triggers · Pillar 3 (The Postman Has a Soul) — supports Inner Monologue inputs

> **Locked design constraints (from Phase 2 entry)**:
> 1. **文本外置 + 热重载** — Letter body text MUST live outside the engine resource (e.g. `content/letters/[id]_zh.md`); reloadable without recompiling.
> 2. **i18n 友好** — Schema reserves i18n keys for every user-facing string field; MVP ships Chinese only but no hardcoded text in the resource.
> 3. **AI 元数据字段** — Schema carries explicit narrative metadata fields sufficient for Inner Monologue's AI-assisted draft pipeline（详见 § Detailed Design § 2 Schema 表中的 Narrative Metadata 分组：theme_tags / emotional_tone / key_images / subtext / postman_reads / arc_id / recipient_state_note_key / postman_relationship_note_key 等）。

## Summary

Letter Data System（信件数据系统）是《末班邮差》的叙事数据底座——一个 schema + 状态机系统，承载 20–25 封信件的内容引用、叙事元数据与运行时生命周期。它本身不与玩家直接交互，但 7 个下游系统（路线规划、递信对话、内心独白、纪念物件、情感天气、路径微叙事、路线地图 UI）都从它读取所需字段。设计目标：写作者填表负担最小、AI 草稿生成最大化燃料、状态机对存档/热重载零容错。

> **Quick reference** — Layer: `Foundation` · Priority: `MVP` · Key deps: `None (upstream)` · Downstream: `Route Planning, Letter Delivery & Dialogue, Inner Monologue, Keepsake, Weather (Emotional), Path Events, Route Map UI`

## Overview

Letter Data System（信件数据系统）是《末班邮差》的**叙事数据底座**。它本身是一个 schema（**数据结构定义** + **生命周期状态机**）系统：规定每封信由哪些字段组成（编号、寄件人、收信人、正文文件路径、可领取日、过期日、情感基调标签、潜台词、关键意象、是否触发纪念物件等），并追踪每封信在一次游戏中的状态流转（未开放 → 可在邮局领取 → 在邮差包里 → 已送达 → 已过期/已退回）。

玩家从不直接"看见"这个系统。他们看见的是"今早邮局柜台上有 3 封新信"、"老李接信时手抖了一下"、"晚上写日志时想起那枚铜钱"——这些场景背后，**七个下游系统**（Route Planning 路线规划、Letter Delivery & Dialogue 递信对话、Inner Monologue 内心独白、Keepsake 纪念物件、Emotional Weather 情感天气、Path Events 路径微叙事、Route Map UI 路线地图界面）都从 Letter Data 读它们需要的字段。

这一层必须最先定稳，因为它是项目的**叙事 DNA 容器**（DNA container —— 装着剧情核心信息的格子）：信件没有「潜台词」字段，独白就只能复读正文；信件没有「情感基调」标签，情感天气就触发不了夜雨；信件没有「触发纪念物件 ID」字段，Pillar 5（设计基石 5：「家会记住」）就实现不了。Letter Data 不负责"信里写什么"（那是写作的事），它负责"信里**带哪些钩子**让其他系统能挂上去"。

## Player Fantasy

**Letter Data System 本身没有玩家幻想。** 它是纯基础设施 / 数据层（pure infrastructure / data layer）——玩家从不直接与它互动。它**使能**（enable）的玩家幻想全部住在下游三个系统里：

- **Letter Delivery & Dialogue（递信对话）** —— 「我作为邮差，把这封信递到这个人手里，他/她会开口说话」
- **Inner Monologue（内心独白）** —— 「今天的几封信住在我心里，今晚我写下它们让我感觉到的东西」
- **Keepsake（纪念物件）** —— 「这封信留下的某个具体东西，现在住在我家里」

这种"无 fantasy"是**主动设计选择**，不是疏忽：把 Letter Data 限定在数据层、不让它越界做玩家体验，能让上述三个下游系统各自拥有清晰的情感舞台不被污染。

如果未来某次修订发现 Letter Data 需要自己的 fantasy（例如玩家能在某个 UI 里翻阅「信件档案」作为冥想活动），这一节应重新打开。MVP 阶段它故意保持空白。

## Detailed Design

### Core Rules

1. **Letter Identity & Storage（信件身份与存储）**
   - 每封信由一个 `LetterResource`（Godot Resource 子类，存为 `.tres` 文件）描述。所有信件资源放在 `data/letters/`。
   - 信件**正文文本永不存入 .tres**，外置为 `content/letters/{id}_{locale}.md`，路径由 `id` 派生（单一真值源）。正文按需加载，支持热重载——写作者在外部编辑器改 .md，游戏运行时下一次访问会重读。
   - 所有 user-facing string 字段为 `i18n_key`（指向 `content/i18n/letters_{locale}.po` 或同等格式），机器可读字段（enum、tag id、resource ref）保持英文 ID 不翻译。

2. **Schema —— LetterResource 字段表**

| 分组 | 字段 | 类型 | 用途 |
|---|---|---|---|
| **Identity** | `id` | StringName | 唯一不可变，存档键 |
| | `aliases` | Array[StringName] | 历史 id 缓冲，用于改名兼容 |
| | `version` | int | schema 版本，存档迁移用。**MIN_SUPPORTED_VERSION 常量**（GDScript const，初值 = 1）由 LetterDataSystem 在加载期断言：`assert(letter.version >= MIN_SUPPORTED_VERSION, "letter <id> version too old")`；MIN 值升级时必须同步迁移所有低版本 letter 资源 |
| | `sender_id` | StringName | → ResidentProfile |
| | `recipient_id` | StringName | → ResidentProfile |
| **Scheduling** | `available_day` | int | 秋季第几天解锁 |
| | `expires_day` | int | -1 = 永不过期 |
| | `route_priority_hint` | enum {casual, normal, important} | Route Map UI 提示 |
| | `route_hint_zone` | StringName | 送达前模糊位置揭示 |
| | `pickup_required_at` | StringName | 默认 office；特殊来源 |
| | `requires_letter_ids` | Array[StringName] | 必须先送的信 |
| | `blocks_letter_ids` | Array[StringName] | 送达后哪些信变不可达 |
| **Content Refs** | `body_text_key` | StringName (i18n) | 正文路径由 id 派生 |
| | `dialogue_scene_path` | String | 对话场景资源路径（如 `res://scenes/dialogue/letter_01.tscn`），运行时懒加载（避免 .tres 内嵌导致 Steam Deck 内存爆炸） |
| | `ambient_audio_cue` | StringName \| NONE | 对话场景音效 |
| **Narrative Metadata** | `theme_tags` | Array[LetterTag] | 1–3 个受控标签（见下方 LetterTag 字典） |
| | `emotional_tone` | enum {tender, wistful, resigned, quietly_hopeful, unresolved} | 5 桶秋色调色板（中文：温柔/怅惘/释然/静默希望/心结）。`unresolved` 中文锚为「心结」（多年情感淤积、未解开但已不再追问的状态），与英文「unresolved」语义对齐；之前的 `uneasy`（轻度焦虑/忐忑）为误译，已废弃 |
| | `emotional_intensity` | int 1–5 | 强度修饰 |
| | `key_images` | Array[StringName] | ≥1 个具体感官锚点（铜钱/枯叶/炉火...） |
| | `subtext` | i18n_key | 寄信人的潜台词（信里）；**最低 40 字**（中文字符计） |
| | `postman_reads` | i18n_key | 邮差站门口读出的（门外）；**最低 30 字** |
| | `arc_id` | StringName | 默认空 → fallback 为 recipient_id（视作"以收信人为弧"的隐式弧）；非空指定跨收信人命名弧（见下方 § 5b 内联 Arc Registry 表）。**两条 hard lint**：(1) 单封信使用某 `arc_id` ≠ 空（同 arc_id 全集 \|=1）→ 编辑器 lint 警告 "single-letter arc <id>，确认是否真要命名弧"（≥3 信才升级独立 registry 文件）；(2) 同一 `recipient_id` 下出现混合 `arc_id`（部分非空 + 部分空，或两个不同非空值）→ 编辑器 lint 警告 "mixed arc_id within recipient <rid>，可能将单一对话拆成多桶"。两条都是警告级（不阻 buildable），但写作者必须显式 ack |
| | `recipient_arc_role` *(派生)* | enum {standalone, first, middle, terminal} | 由 LetterDataSystem 在加载期派生（见下方 Derived Fields），**写作者不填**——避免三字段冲突态 |
| | `recipient_state_note_key` | i18n_key | 收信人当下处境（一句话）；**最低 25 字** |
| | `letter_writer_voice` | enum {direct, formal, fragmented, poetic} | 信件语气 |
| | `postman_carries_forward` | i18n_key | 邮差带去下一条街的东西（连接组织）；**最低 30 字** |
| | `postman_relationship_to_recipient` | enum {respect, pity, owe, avoid, fond, neutral} | 邮差与收信人的关系定调（粗略 routing，给 AI 散文管线做大类筛选） |
| | `postman_relationship_note_key` | i18n_key | **强制字段，最低 30 字**（按中文字符计）。指向 ResidentProfile sender×recipient 矩阵中的具体关系笔记（"这扇门、这一天"——邮差对此人此时的具体感觉）。**理由**：6 enum 在 25 信 × 10 收信人下高度撞车（同 enum 信件视角同质化），note_key 给散文燃料提供独一无二的私人语境，支撑 Pillar 3「邮差有灵魂」。enum 给 AI 大类、note_key 给 AI 细节，两者并存不冗余 |
| | `echoes_letter_ids` | Array[StringName] | 软引用 / 主题回响（≠ `requires_letter_ids` 硬门槛）；与 requires 重叠时软 lint 警告 |
| **Presentation** | `presentation` | PresentationConfig | 版式 + 可访问性元数据（见下方 PresentationConfig 子结构） |
| **Journal Book** | `journal_excerpt_key` | i18n_key | **强制字段**。玩家家中 Journal Book 翻阅时的摘录文本，**最低 30 字、最多 80 字**（按中文字符计）。**无 auto-fallback**——理由：中文信件结构「寒暄→近况→真意→收束」，"取首 60 字"永远落在寒暄而错过真意，反向偏置 Pillar 5（家会让你重新听到当时没听清的）。写作者必须显式挑选信中最值得被"家"记住的一句或两句 |
| | `keepsake_link_id` | StringName \| NONE | 关联纪念物件 ID（用于 Journal Book 双向跳转：信 ↔ 物件）；与 KeepsakeEffect.keepsake_id 一致或留空 |
| | `reread_unlocks_monologue_id` | StringName \| NONE | 玩家在 Journal Book 中**重读**此信解锁的额外独白 ID（Pillar 5: 家会让你重新听到当时没听清的）；空 = 重读不解锁额外内容 |
| **On-Delivery Effects** | `on_delivered_effects` | Array[LetterEffect] | 多态效果列表（见下） |
| | `on_prereq_missed_effects` | Array[LetterEffect] | 当本信进入 unreachable 状态瞬间触发的"未完成痕迹"效果列表（恰好一次）。**触发源**：(a) available_day 到达时 requires_letter_ids 中**任一**前置 ∈ {expired, unreachable}；(b) 任一 delivered 信件的 `blocks_letter_ids` 包含本信。**默认空数组**——但 `requires_letter_ids` 或 `blocks_letter_ids` 任一非空时编辑器 lint 强制至少 1 条（见 § 7 写作纪律）。**禁止内容**：不允许包含 `LetterUnlockEffect`（链已断、语义不通；编辑器拒绝构建）。`recipient_left` 触发的 unreachable **不**触发本列表（recipient_left 不是 prereq miss） |
| **Runtime State** | `state` | enum LetterState | 见状态机 |
| | `delivered_on_day` | int \| -1 | 送达日 |
| | `delivered_at_timestamp` | int \| -1 | 送达瞬间的 in-game seconds since day_started 快照（DayManager 在 `letter_delivered` 信号触发时写入）；L3 仲裁键 + 必入存档 |
| | `unreachable_reason` | enum {none, recipient_left, prereq_missed, blocked} | 当 state=unreachable 时记录原因（none = 非 unreachable 状态）。**必入存档**（用于 Journal Book UI 区分"无人可送"/"错过分支"/"被链路阻塞"三种文案；下游 Keepsake/Inner Monologue 也按此分支）。`recipient_left` 不触发 on_prereq_missed_effects；`prereq_missed` / `blocked` 触发 |
| | `read_by_player` | bool | 在档案中翻过 |
| | `dialogue_completed` | bool | 对话场景演完 |

3. **LetterTag 受控主题字典**

   `theme_tags` 字段引用以下 12 个受控标签。机器 ID 为英文 snake_case（不翻译），UI 显示中文。改字典即破坏跨信件主题统计——**不是普通调参**，需走设计评审。

   | # | 中文 | 英文 ID | 适用场景 |
   |---|---|---|---|
   | 1 | 告别 | `farewell` | 临别信、搬走、永别 |
   | 2 | 抵抗遗忘 | `against_forgetting` | 想被记住、留下痕迹 |
   | 3 | 未说出口 | `unspoken` | 一辈子没说的话 |
   | 4 | 和解 | `reconciliation` | 修补旧关系 |
   | 5 | 旧债 | `old_debt` | 金钱债、人情债、心债 |
   | 6 | 思念远人 | `longing` | 给离开的人 |
   | 7 | 家人之间 | `family_bond` | 父母子女、兄弟姐妹 |
   | 8 | 邻里恩情 | `neighborly_kindness` | 山中小镇互助网 |
   | 9 | 秘密 | `secret` | 此信不可让第三人知 |
   | 10 | 后悔 | `regret` | 当年错过、做错的事 |
   | 11 | 托付 | `entrustment` | 把某件事/某个人托付给收信人 |
   | 12 | 旧日时光 | `nostalgia` | 回忆共同往事、镇子的过去 |

   **写作纪律**：
   - 每封信打 1–3 个标签；超过 3 个说明主题不聚焦
   - 全游戏目标分布：每个标签至少出现 3 封信（避免死标签）
   - 新增标签需 narrative-director 审批 + 版本迁移记录

4. **PresentationConfig 子结构（版式 + 可访问性）**

   每封信通过 `presentation: PresentationConfig` 字段携带版式与可访问性元数据。**强制字段，但默认值满足 90% 场景**——写作者通常无需主动填。

   ```gdscript
   class_name PresentationConfig extends Resource

   @export var font_style: FontStyle = FontStyle.PRINTED
       # HANDWRITTEN | PRINTED | TYPEWRITER

   @export_range(14, 32) var font_size_cap_pt: int = 22
       # 玩家字号超此值触发 large_font_fallback；22pt 是 Steam Deck 800x1280 甜点

   @export var tts_allowed: bool = true
       # 屏幕阅读器是否可朗读

   @export var tts_disabled_reason_key: StringName = &""
       # tts_allowed=false 时显示给玩家的 i18n key

   @export var large_font_fallback: FallbackStrategy = FallbackStrategy.AUTO_PRINTED
       # AUTO_PRINTED | SIMPLIFIED_LAYOUT | NO_CHANGE

   @export var has_visual_elements: bool = false
       # 含手绘 / 夹页 / 视觉标记

   enum FontStyle { HANDWRITTEN, PRINTED, TYPEWRITER }
   enum FallbackStrategy { AUTO_PRINTED, SIMPLIFIED_LAYOUT, NO_CHANGE }
   ```

   **触发字号 fallback 的语义**：玩家在 Settings 调大字号 → 字号 ≤ `font_size_cap_pt` 时正常缩放；> cap 时按 `large_font_fallback` 处理。

   **写作场景**：
   - 王大爷颤抖手写 → `font_style = HANDWRITTEN`
   - 小芳从城里打字机回信 → `font_style = TYPEWRITER`
   - 信末有桂花涂鸦 → `tts_allowed = false` + `has_visual_elements = true`

5. **Derived Fields（派生字段，写作者不填，运行时计算）**

   `recipient_arc_role` 派生规则：

   ```
   arc = letters where l.arc_id == this.arc_id
                  or (this.arc_id == "" and l.recipient_id == this.recipient_id)
   sequence = sort(arc, by available_day ASC, tiebreak by id lex ASC)

   role = standalone   if |sequence| == 1
        | first        if this == sequence[0]
        | terminal     if this == sequence[-1]
        | middle       otherwise
   ```

   重新派生时机：load 时 + 任何 letter 资源被改/删/增之后。**确定性保证**：N 次派生结果相同（lex 仲裁兜底）。

   **混合 arc_id 边缘行为**（非阻塞，但语义需写作者明确）：
   - 若同一 recipient_id 下既有 `arc_id="grandma_thread"` 又有 `arc_id=""`（即默认 fallback 为 recipient_id）：两组分别求 arc，得到两条独立弧，各自派生 first/middle/terminal。空 arc_id 那组不会"吸进"命名弧——它们 fallback 的 arc 标识是 recipient_id 字符串本身，与 "grandma_thread" 不等。这通常**不是写作者意图**，因此触发字段表 lint #2。
   - 若 arc_id 集合 \|==1\| 且仅 1 信使用：role=standalone，但触发字段表 lint #1（"为何不直接 fallback？"）。
   - 若一个 letter 的 arc_id 命中 § 5b inline registry 表中**未声明**的 id：编辑器警告 "arc_id <id> 未在 inline registry 中声明"，仍允许 buildable（registry 表是软文档而非硬 schema），但 narrative-director 阶段必须回填。

5b. **Arc Registry（inline 命名弧表，软文档）**

   跨收信人的命名弧（多封信讲同一条横跨多人的故事线）需在此表内显式登记，写作者引用 `arc_id` 时以此表为权威。**触发升级阈值**：当某 arc_id 累计被 ≥3 封信引用，narrative-director 应将该 arc 移到独立文件 `design/narrative/arcs/{arc_id}.md` 并写完整 arc 弧线说明（首信/收束信/横向连接）。本表仅记录"已开始萌芽但未到独立文件门槛"的 arc。

   | arc_id | 中文名 | 简短意图 | 当前引用数 | 状态 |
   |---|---|---|---|---|
   | _（MVP 起步阶段空表，待写作者填）_ | | | | |

   **维护规则**：
   - 新增 arc_id 必须在此表登记或独立文件存在，二选一；裸 arc_id 触发编辑器警告（派生规则 lint #3）。
   - "当前引用数" 由编辑器加载期统计填回（写作者无需手填），≥3 时编辑器提示升级独立文件。
   - 删除 arc_id 必须 narrative-director 审批 + 走 schema migration（aliases 字段对 letter 改名生效，但 arc_id 改名需手动 search-replace 全量 letter 资源）。

5c. **Save Migration via Aliases（存档迁移握手）**

   `aliases: Array[StringName]` 字段使写作期改名（letter id 重命名）对玩家存档无感。**算法 5 条**（编辑器加载期 + 运行时存档加载共用）：
   1. **real-id 优先**：若存档条目的 letter id 直接命中当前资源集某 letter 的 `id` 字段 → 直接绑定（不查 aliases）。
   2. **alias 解析次之**：若 step 1 未命中，扫所有 letter 资源的 `aliases` 数组，命中某 letter L 的 alias → 绑定到 L，存档运行时改写为 L.id（持久化）；下次保存写入新 id，但 alias 仍保留在资源中（跨多次存档稳定）。
   3. **\_orphans 隔离最后**：若 step 1+2 都未命中 → 进 `_orphans` 桶（与 § Edge Cases 一致），按 `orphan_save_threshold` 决定继续/拒绝加载。
   4. **Alias collision 编辑器拒绝**：若两个 letter 的 aliases 中出现同一 StringName，或 alias 与某 letter 的当前 id 冲突 → 编辑器加载期拒绝构建并报告冲突的 (alias, letter_a, letter_b)。**理由**：collision 状态下 alias 解析非确定，破坏 N=5 重放。
   5. **迁移时 runtime state 完整 carry over**：alias 解析成功后，存档中该条目的 (state, delivered_on_day, delivered_at_timestamp, read_by_player, dialogue_completed) 全部复制到新 id 绑定上，不重置任何字段。

6. **LetterEffect 多态效果**
   - `LetterEffect` 是抽象 Resource 基类。
   - MVP 已知子类：
     - `KeepsakeEffect { keepsake_id: StringName }` —— 触发纪念物件出现
     - `PathChangeEffect { path_event_id: StringName, permanent: bool }` —— 触发路径微叙事变化
     - `WeatherOverrideEffect { tone: EmotionalTone, intensity: int }` —— 当夜情感天气
     - `LetterUnlockEffect { letter_ids: Array[StringName] }` —— 主动解锁后续信件
   - 未来新增效果类型 = 加一个 Resource 子类，**不改 LetterResource schema**。
   - 写作者在 Godot inspector 里通过下拉选择子类、填字段，无需改代码。
   - **`on_prereq_missed_effects` 白名单**：仅允许 `KeepsakeEffect` / `PathChangeEffect` / `WeatherOverrideEffect` 三类（"温柔的痕迹"语义）。**禁止** `LetterUnlockEffect`——前置已失败的链不应反过来解锁更多信件，链路语义错位；编辑器加载期检测，违规标记 not-buildable。

7. **Authoring Discipline（写作纪律）**
   - **强制字段**（每封信必填）：id, sender_id, recipient_id, available_day, body_text_key, dialogue_scene_path, theme_tags（≥1）, emotional_tone, key_images（≥1 具体物）, presentation（默认值即可）, **journal_excerpt_key（≥30 字、≤80 字）**。其余字段为可选但鼓励。
   - **散文燃料保底**：每个 prose 字段必须满足最低字数（subtext ≥40 / postman_reads ≥30 / recipient_state_note_key ≥25 / postman_carries_forward ≥30，按中文字符计）；编辑器加载期校验，不达标拒绝标记可构建。**理由**: 7 字 subtext 给 AI 的燃料不足，会塌缩成复读正文；保底字数确保 AI 永远有足够"潜台词原料"——这是 Pillar 2「每封信都是一个完整的人」的硬约束。
   - **Pillar 1 兜底强制**：当 letter 的 `requires_letter_ids` 或 `blocks_letter_ids` 任一非空时，`on_prereq_missed_effects` 必须 ≥ 1 条（编辑器加载期 lint，不达标 not-buildable）。**理由**：这两个字段是"分支可被错过"的唯一来源，错过却没痕迹 = Pillar 1「温柔接住失败」沉默退化。空 missed list 不能靠默认值偷渡，必须由写作者显式留下钩子（即便只是一个简单的 KeepsakeEffect 让"未送出去的信"在家中留下空白信封）。**白名单**见 § 6。
   - **提示词级语义守护**：组装 AI 提示词时，所有 enum 值（emotional_tone / letter_writer_voice / etc.）**绝不**作为字符串字面量入提示词，必须语义化为中文片段（如 `emotional_tone=wistful` → "这封信的色调是『怅惘』，强度 4/5"）。单元测试断言最终提示词字符串不含任何英文 enum id。
   - **写作者人工 polish 关卡**：AI 草稿是燃料不是成品。写作者必须人工润色至 sidecar `status=polished` 才能进发布——这是任何机械 enum 过滤之上的最终语义守护（中文构建里 AI 不当落英文术语的最后一道闸）。
   - **发布门**：每封信对应的 sidecar `content/letters/{id}.status.yml` 的 `status` 必须为 `polished` 或 `locked` 才能进发布构建（详见决定档 D4 + 工具 `tools/check_monologue_status.gd`）。
   - **Inspector 分组承诺**：本 schema 多个 Array 字段（aliases / requires_letter_ids / blocks_letter_ids / theme_tags / key_images / echoes_letter_ids / on_delivered_effects / on_prereq_missed_effects）在 Godot Inspector 中必须通过 `@export_group("Identity")` / `@export_group("Scheduling")` / `@export_group("Narrative")` / `@export_group("Effects")` 分组（4 组）减少写作者视觉摩擦；若 4.6 inspector 限制使分组无效，则降级为自定义 EditorPlugin（spike 决定路线，以 ADR 记录）。

### States and Transitions

> **Normative reference**: 本节 LetterState 9 状态 + 18 转移由 ADR-0010 D-1 升级为工程合同（state machine charter）；`delivered → 任何未送达状态` 不可逆边界 + `delivered_unread → delivered` 仅由 `DialogueScene.scene_finished` 信号触发（ADR-0010 D-2）均为 charter 锁；本 GDD 表格是 charter 的设计层映射，**任何状态/转移/触发器变更必须先修订 ADR-0010**。

| State | 进入条件 | 退出条件 | 描述 |
|---|---|---|---|
| `locked` | 初始 | day ≥ available_day | 日历未到 |
| `available_at_office` | available_day 到 + requires_letter_ids 全 delivered | 拾取 \| 过期 | 在邮局柜台 |
| `in_postman_bag` | 玩家在邮局拾取 | 抵达门 \| 一日结束 \| 过期 | 邮差包里 |
| `delivered_unread` | 收信人开门接信，对话开始 | 对话完成 \| 中途离开 | 已交手未演完 |
| `delivered` | 对话场景完成 | 秋末归档 | 完全送达 |
| `returned_to_office` | day_ended 时仍在 bag | 次日 day_started | 退回邮局可再领 |
| `expired` | day > expires_day 仍未送达 | 秋末归档 | 仍可在档案查看 |
| `archived` | 秋末或弧结束 | 终态 | 只读，对下游不再发信号 |
| `unreachable` | recipient_left signal / prereq miss / blocked | 秋末归档 | 收信人离开镇子或链路断裂，无法送达；档案可读，下游不重触发；具体语义由 `unreachable_reason` 区分（none/recipient_left/prereq_missed/blocked） |

| From → To | Trigger | Owner |
|---|---|---|
| locked → available_at_office | DayManager.day_started + 满足解锁条件 | LetterDataSystem |
| available_at_office → in_postman_bag | PickupAction（玩家在柜台拾取） | Letter Delivery |
| available_at_office → expired | day > expires_day at day_end | LetterDataSystem |
| in_postman_bag → delivered_unread | DialogueScene.on_door_knock_accepted | Letter Delivery |
| delivered_unread → delivered | DialogueScene.scene_finished | Letter Delivery |
| delivered_unread → in_postman_bag | DialogueScene.aborted（玩家中途离开） | Letter Delivery |
| in_postman_bag → returned_to_office | day_ended while in bag | LetterDataSystem |
| returned_to_office → available_at_office | next day_started | LetterDataSystem |
| in_postman_bag → expired | day > expires_day at day_end | LetterDataSystem |
| returned_to_office → expired | day > expires_day at day_ended（退回后再过期） | LetterDataSystem |
| delivered → archived | 秋末或 arc closed | LetterDataSystem |
| expired → archived | 秋末 | LetterDataSystem |
| delivered_unread → expired | day > expires_day at day_ended（玩家存档于对话中跨日） | LetterDataSystem |
| delivered_unread → returned_to_office | day_ended 且对话未恢复 | LetterDataSystem |
| locked → unreachable | recipient_left(recipient_id) signal | LetterDataSystem |
| available_at_office → unreachable | recipient_left signal | LetterDataSystem |
| in_postman_bag → unreachable | recipient_left signal | LetterDataSystem |
| unreachable → archived | 秋末 | LetterDataSystem |
| locked → unreachable (prereq_missed) | available_day 到达 + requires_letter_ids 中**任一** ∈ {expired, unreachable} | LetterDataSystem |
| locked / available_at_office → unreachable (blocked) | 任一 delivered letter 的 `blocks_letter_ids` 含本信 id；触发瞬间求值 | LetterDataSystem |

**禁止转移 / 边界规则**：
- `delivered` → 任何"未送达"状态 = **不可逆**
- 帧序约束：DayManager.tick → LetterDataSystem.day_tick → 玩家输入启用（避免拾取与日变同帧竞争）
- 同日两封信都触发 emotional_weather override：tiebreak 顺序 (emotional_intensity DESC, delivered_at_timestamp DESC) —— 与 L3 公式 + Edge Cases 同款（晚送达赢）
- 存档落在 `delivered_unread`：加载时通过信号 `dialogue_resume_required(letter_id)` 让 Save 系统协调重新进入对话场景
- `_orphans` 桶规则：load 时存档引用了不存在的 letter id（写作期资源删除）→ 该条目隔离到 `_orphans` 桶（SaveSystem 内部 Array），不参与状态机 / 信号 / L1 / L2 求值；命中阈值 `orphan_save_threshold` 时拒绝加载并报告。**`_orphans` 不是 LetterState 枚举值**，是 SaveSystem 层的隔离容器。

### Interactions with Other Systems

**信号总线（signal bus）**：LetterDataSystem 发出 `letter_state_changed(id, from, to)`，附带便利派生信号 `letter_picked_up(id)` / `letter_delivered(id)` / `letter_expired(id)` / `letter_unreachable(id)`。

| 下游系统 | 读取字段 | 写入字段 | 订阅信号 |
|---|---|---|---|
| **Route Planning** | id, recipient_id, available_day, expires_day, route_priority_hint, route_hint_zone, state | — | letter_state_changed |
| **Letter Delivery & Dialogue** | id, recipient_id, dialogue_scene_path, body_text_key, ambient_audio_cue, state | state, delivered_on_day, dialogue_completed, read_by_player | letter_picked_up |
| **Inner Monologue** | 所有叙事元数据字段 + delivered_on_day | read_by_player（如在日志中翻开） | day_ended |
| **Keepsake** | on_delivered_effects (KeepsakeEffect), state, delivered_on_day | — | letter_delivered |
| **Emotional Weather** | on_delivered_effects (WeatherOverrideEffect), emotional_intensity, delivered_on_day | — | letter_delivered |
| **Path Events** | on_delivered_effects (PathChangeEffect), state | — | letter_delivered, letter_picked_up |
| **Route Map UI** | id, recipient_id, route_hint_zone, route_priority_hint, state | — | letter_state_changed |
| **Journal Book UI** | id, state, journal_excerpt_key, keepsake_link_id, reread_unlocks_monologue_id, read_by_player, delivered_on_day | read_by_player | letter_state_changed, letter_delivered, letter_unreachable |

**架构原则**：
- **LetterDataSystem 独占所有 letter 状态写权限**。其他系统通过 mutation API（如 `LetterDataSystem.mark_delivered(letter_id)`）请求修改，不直接改 Resource。这避免任意系统扣写状态导致存档损坏。
- `ResidentProfile` 的 `recipient_id` 是只读引用，本系统不持有 Resident 数据。
- `on_delivered_effects` 在 `letter_delivered` 信号触发**之后**有序遍历执行，顺序：Keepsake → PathChange → WeatherOverride → LetterUnlock（确保 Keepsake 先生成，再让 Path 反应，再让 Weather 染色，最后解锁后续信件）。**`on_prereq_missed_effects` 在 `letter_unreachable` 信号触发之后按相同 EFFECT_PRIORITY 顺序遍历执行**。

### Save / Load Serialization

> **Cross-lock**: 实现 save-load.md Rule 2.1 (typed sub-Resource) + Rule 7.5 (per-system 0.7ms budget) + Rule 6 (orphan_count protocol)。save-load 引用本节锚点为 `letter-data § Save / Load Serialization`（替代旧称 § L.4，2026-05-16 cross-review v2 W-1+W-2 修订）。

**Typed Resource container**:

```gdscript
class_name LetterDataSaveData
extends Resource

const CURRENT_VERSION: int = 1
const MIN_SUPPORTED_VERSION: int = 1

@export var version: int = CURRENT_VERSION
@export var per_letter_state: Dictionary  # { letter_id (StringName): PerLetterState }
```

**Per-letter runtime state fields**（每封 letter 一份；静态 LetterRegistry 字段不进存档）:
- `state: LetterState` enum (locked / available_at_office / in_postman_bag / delivered_unread / delivered / expired / unreachable / archived)
- `delivered_on_day: int`（-1 = 未递）
- `delivered_at_timestamp: int`（in_game_seconds 快照；letter_delivered 时由 time-calendar 现值快照写入；L3 仲裁使用）
- `dialogue_completed: bool`
- `read_by_player: bool`

**API contracts**:
- `LetterDataSystem.serialize() -> LetterDataSaveData`：返回当前 per_letter_state 完整快照；**主线程同步 P95 ≤ 0.7 ms**（save-load Rule 7.5 hard ceiling；CI baseline +20% 回归阈值）
- `LetterDataSystem.deserialize(data: LetterDataSaveData) -> int`：返回 `orphan_count`（per_letter_state 中引用了 LetterRegistry 已删除 letter_id 的条目数）；SaveSystem 据此触发 Rule 6 orphan overflow modal
- `LetterDataSystem.reload_letter_registry()`（dev-only）：只重读静态 LetterRegistry .tres，**不**重置 runtime per_letter_state（save-load Rule 8.4 跨锁）
- `LetterDataSystem.reset_to_initial()`：清空 runtime per_letter_state 回到 day=1 初始（新游戏 / quarantine 后；save-load Rule 10.3 跨锁）

**Version protocol**（与 time-calendar Rule 7 + scene-management Rule 7 双锚点同款）:
- `version < MIN_SUPPORTED_VERSION` → 拒绝加载
- `version > CURRENT_VERSION` → 拒绝加载
- `MIN_SUPPORTED_VERSION ≤ version < CURRENT_VERSION` → migrator 链推升

**Save Migration via Aliases**: 见 § Detailed Design / Save Migration via Aliases（letter_id 改名通过 alias 表向后兼容旧档；本节不重复）。

## Formulas

Letter Data 是数据系统不是数值系统，无传统平衡公式（damage / xp 等）。但有 4 个**离散判定/排序规则**必须按公式格式定下来避免实现歧义。

### L1: Letter Availability Predicate（信件可领判定）

```
is_available(letter, current_day, all_letters) =
    current_day >= letter.available_day
    AND all(l.state in {delivered, archived}
            for l in all_letters
            if l.id in letter.requires_letter_ids)
    AND letter.state == locked
```

| 变量 | 类型 | 范围 | 描述 |
|---|---|---|---|
| `current_day` | int | 1–25（秋季总日数） | DayManager 当前日 |
| `letter.available_day` | int | 1–25 | schema 字段 |
| `letter.requires_letter_ids` | Array[StringName] | 0–N 项 | schema 字段 |
| `letter.state` | enum | LetterState | 当前状态 |

**Output**: bool。在 `day_started` 时为每封 `locked` 状态的信件求值，若为 true 则转 `available_at_office`。
**秋末特例**: 在 day=`autumn_total_days` 的 `day_ended` 之后，所有仍 `locked` 信件直接转 `archived`，**不再求 L1**（避免"刚解锁就归档"的零体验状态）。
**Example**: 信件 `farewell_03` 的 available_day=14, requires=[`farewell_01`,`farewell_02`]。当 current_day=15 且两封前置已 delivered → 返回 true。

### L2: Letter Expiry Predicate（过期判定）

```
should_expire(letter, current_day) =
    letter.expires_day != -1
    AND current_day > letter.expires_day
    AND letter.state in {available_at_office, in_postman_bag, returned_to_office, delivered_unread}
```

| 变量 | 类型 | 范围 | 描述 |
|---|---|---|---|
| `current_day` | int | 1–25 | DayManager 当前日 |
| `letter.expires_day` | int | -1（不过期）或 1–25 | schema 字段 |
| `letter.state` | enum | LetterState | 当前状态 |

**Output**: bool。在 `day_ended` 求值，若 true 则转 `expired`。
**Example**: letter expires_day=10, current_day=11, state=`in_postman_bag` → true → 转 expired。
**边界**: expires_day=-1 永远返回 false；已 `delivered` 的信永不过期。

### L3: Emotional Weather Tiebreak（情感天气仲裁）

当日送达的多封信若都携带 `WeatherOverrideEffect`，选哪一封覆盖夜晚天气：

```
chosen_letter = argmax(
    candidates,
    key = (l.emotional_intensity, l.delivered_at_timestamp, neg_lex(l.id))
)
where candidates = {
    l ∈ all_letters :
        l.state == delivered
        AND l.delivered_on_day == current_day
        AND l.on_delivered_effects contains WeatherOverrideEffect
}
```

| 变量 | 类型 | 范围 | 描述 |
|---|---|---|---|
| `l.emotional_intensity` | int | 1–5 | 主排序键，强度高赢 |
| `l.delivered_at_timestamp` | int (in-game seconds since day_started) | 0–86400 | 次排序键，**同日最晚送达赢**；由 DayManager 在 `letter_delivered` 信号触发瞬间快照，**写入 LetterResource Runtime State 并随存档序列化**（确保 N=5 重放仲裁结果跨存档一致） |
| `l.id` | StringName | letter id | 终极仲裁键，前两键完全相同时（仅同帧多信场景），按 id 字典序**较小**者胜（`neg_lex` 即取负字典序使 argmax 选最小 id）——确保 N 次重放结果一致 |

**Output**: 单个 LetterResource 或 NONE（候选集为空时）。
**Example**: 当日送达 `letter_05` (intensity=4, ts=09:30) 与 `letter_07` (intensity=4, ts=14:20)，两封都有 WeatherOverrideEffect → 选 `letter_07`（同强度晚送达者赢）。
**设计理由**: "晚送达者赢" 反映"最后印象覆盖前面印象"的情感真实——夜晚总是被白天最后一件重要的事染色。
**确定性保证**: 三键仲裁后必有唯一胜者，无随机性；CI 中可重放 N 次得到完全相同结果（见 AC § Determinism）。

### L4: Effect Execution Order（效果执行顺序）

```
ordered_effects(letter) =
    stable_sort(letter.on_delivered_effects,
                key = lambda e: EFFECT_PRIORITY[type(e)])
```

```
EFFECT_PRIORITY = {
    KeepsakeEffect:        1,    # 先生成纪念物件（家中物体世界更新）
    PathChangeEffect:      2,    # 再让路径反应（场景世界更新）
    WeatherOverrideEffect: 3,    # 再染色（环境氛围更新）
    LetterUnlockEffect:    4,    # 最后解锁后续信件（数据世界更新）
}
```

| 变量 | 类型 | 范围 | 描述 |
|---|---|---|---|
| `letter.on_delivered_effects` | Array[LetterEffect] | 0–N | schema 字段 |
| `EFFECT_PRIORITY` | tuning constant dict | const | 见 Section G Tuning Knobs |

**Output**: 有序 Array[LetterEffect]。
**稳定排序**: 同类型 effect 保留作者输入顺序（writer 在 inspector 里的填写次序）。
**Example**: letter 的 effects = [LetterUnlockEffect, KeepsakeEffect, WeatherOverrideEffect] → 排序后 = [KeepsakeEffect, WeatherOverrideEffect, LetterUnlockEffect]。

## Edge Cases

按格式：**If [条件]：[确切处理]。[如非显然，附理由]**

- **If 信件过期但仍在邮差包里（expires_day 过了，玩家把它揣到下一日）**：state → `expired`；当夜回家写日志时触发 Inner Monologue 的"未送出去的信"分支（钩子，由 Inner Monologue GDD 实现）。**不惩罚玩家**——失败状态被温柔接住（呼应 Pillar 1）。
- **If 当日两封信都触发 WeatherOverrideEffect**：按 L3 公式仲裁（emotional_intensity DESC, delivered_at_timestamp DESC）。
- **If 玩家在 `delivered_unread` 状态时存档**：保留 `delivered_unread` 状态。加载时 LetterDataSystem 在 SaveSystem `state_loaded` 信号后扫到 `delivered_unread + dialogue_completed=false`，启动 grace timer（默认 2.0s，参见 § Tuning Knobs `letter_dialogue_resume_grace_seconds`）→ SceneManager.transition_to(letter.dialogue_scene_path, FADE_DISSOLVE) → **transition_completed 后**发出 `dialogue_resume_required(letter_id)` 信号（**t=0 anchor = `SceneManager.transition_completed`**，**不**绑「load 完成」—— ADR-0009 D-2 + gdd-cross-review WARN-A 修订项）；is_residual=true 时整段路径不执行（ADR-0008 D-5 边界）。
- **If 收信人因剧情离开镇子（小镇越来越空），其未送达信件还在 locked/available**：信件由 ResidentProfile 的"角色离开"事件转入特殊状态 `unreachable`（作为存档标记），LetterDataSystem 不再轮询。可生成"无人可送"的纪念物件钩子（Keepsake 系统决定）。
- **If letter B 的 `requires_letter_ids` 包含已 expired/unreachable 的 A**：在 B 的 `available_day` 到达瞬间，B 转入 `unreachable`（不进入 `available_at_office`），并按 EFFECT_PRIORITY 顺序触发 `on_prereq_missed_effects` 全部 effects 恰好一次。**理由**: 把"看不见的失败"转化为"温柔的痕迹"——错过分支留下 keepsake/monologue/path_change，呼应游戏 DNA "家会记住你替它记住的一切"，并对称记住"你没做到的事"（决定档 D2）。
- **If `requires_letter_ids` 存在循环（A requires B, B requires A）**：编辑器加载期验证拒绝；构建阶段 CI 检测。**永不**到运行时。
- **If `on_delivered_effects` 中某个 `keepsake_id` 不存在（writer 拼错）**：load-time validator 给警告；运行时跳过该 effect 并写日志，**游戏不崩**。
- **If 两个 LetterResource 拥有同样 `id`（writer 复制粘贴出错）**：editor 启动时检测，拒绝加载，明确报错给写作者。
- **If 正文 `.md` 文件丢失或读取失败**：界面退路显示占位 `[missing: letters/01_zh.md]`，写错误日志。游戏继续可玩。
- **If 热重载发生在对话场景展示正文中途**：当前显示的文本**保持原样**（已读入内存）。下次访问该 body_text_key 时才生效。**理由**: 防止玩家阅读中文本跳变破坏沉浸。
- **If 存档引用的 letter `id` 在当前资源集中找不到**（开发期 letter 资源被删）：load 时把该存档条目 quarantine（隔离）到 `_orphans` 桶并写警告日志；游戏不崩，玩家可继续。
- **If 玩家在档案中翻阅 `archived` 状态的信**：可读全部内容，但下游系统**不重触发**（keepsake 不重生成，weather 不重染色）。归档即只读。
- **If `available_day >= expires_day` 且 `expires_day != -1`**：editor 验证拒绝（信件刚出现就过期是 schema 错误），向 writer 报错。
- **If 任意 letter 的 sidecar `status` 为 `ai_draft` 或 `needs_refresh` 出现在发布构建中**：CI 步骤 `check_monologue_status.gd` 检测、**拒绝构建**。**理由**: AI 草稿 / 待刷新独白绝不能出现在玩家面前（Pillar 2 与写作纪律的硬约束）。
- **If 玩家在一日内同时拾取超过 5 封信**：MVP 不限制信件包容量（设计上不应出现"包满了"的资源管理感）；若未来出现性能问题（Path Events 触发过多），由 Tuning Knob `max_pickup_per_day` 调节。
- **If 玩家完成全部 25 天但仍有 letters 处于 `locked`（剧情分支错过）**：秋末归档时这些 letter 转 `archived`。NewGame+（未来功能）可重新解锁。MVP 不做 NG+，但 schema 已留接口。

## Dependencies

### 上游依赖（This system depends on）

| System | 关系 | 性质 | 软/硬 |
|---|---|---|---|
| **Time & Calendar（时间与日历）** | This → 上游 | 订阅 `day_started` / `day_ended` 信号，驱动 L1（可领判定）和 L2（过期判定） | **Hard** — 没有日历，状态机停摆 |
| **Save / Load（存档系统）** | This → 上游 | 序列化运行时字段（state, delivered_on_day, **delivered_at_timestamp**, dialogue_completed, read_by_player）；sidecar 状态**不**进存档（运行时不读）。**`delivered_at_timestamp` 必入序列化集**——L3 仲裁仅靠 (intensity, timestamp, lex) 三键确定性，跨存档丢失 timestamp 即破坏 N=5 SHA-256 AC | **Hard** — 没有 SaveSystem，所有进度丢失 |
| **Resident Profile（居民侧写）** | This → 上游 | `sender_id` / `recipient_id` 是 ResidentProfile 的引用键。**ResidentProfile 必须维护 sender×recipient 关系矩阵**：每对 (邮差, recipient_id) 提供一个 `postman_relationship_note_key` 文本（≥30 字，描述邮差对此人的私人观感、共同往事、未说出口的看法）。letter `postman_relationship_note_key` 字段引用此矩阵中的某条目；矩阵缺该 (邮差, recipient_id) 对 → 编辑器加载期 not-buildable。运行时矩阵缺失走 placeholder fallback（与原条款一致，不崩） | **Soft** — 静态 ID 引用；运行时 ResidentProfile 缺失时使用 placeholder fallback（不崩） |

> **注**: systems-index 把 Letter Data 标为"无上游依赖"——那是从**纯数据 schema** 视角看。从**运行时**视角，本系统订阅 Time & Calendar 信号、使用 Save/Load 框架、引用 ResidentProfile ID，因此存在三条软/硬依赖。两种视角都对：schema 设计可独立完成，但实现时必须协调三个上游。

### 下游依赖（This system is depended on by）

| System | 关系 | 性质 | 软/硬 |
|---|---|---|---|
| **Route Planning（路线规划）** | 下游 → This | 读字段决定每日规划候选 + 优先级排序 | Hard |
| **Letter Delivery & Dialogue（递信对话）** | 下游 → This | 读字段触发对话场景；写状态字段 | Hard |
| **Inner Monologue（内心独白）** | 下游 → This | 读全部叙事元数据生成晚日志 | Hard |
| **Keepsake（纪念物件）** | 下游 → This | 订阅 letter_delivered + 读 KeepsakeEffect | Hard |
| **Emotional Weather（情感天气）** | 下游 → This | 订阅 letter_delivered + 读 WeatherOverrideEffect | Hard |
| **Path Events（路径微叙事）** | 下游 → This | 订阅 letter_delivered/picked_up + 读 PathChangeEffect | Hard |
| **Route Map UI（路线地图界面）** | 下游 → This | 读字段在地图上显示信件标记 + 区域提示 | Hard |
| **Journal Book UI（家中信件档案）** | 下游 → This | 读 journal_excerpt_key / keepsake_link_id / reread_unlocks_monologue_id + 状态字段；写 read_by_player | Hard |

### 接口边界（Interface Contracts）

详见 Section: Interactions with Other Systems。要点回顾：

- LetterDataSystem 是**事件发布者**：发出 `letter_state_changed` 主信号 + `letter_picked_up` / `letter_delivered` / `letter_expired` 派生便利信号
- LetterDataSystem 是**状态独占写者**：下游通过 mutation API（如 `mark_delivered(letter_id)`）请求修改，不直接改 Resource。这是防止任意系统扣写状态导致存档损坏

### 双向一致性提醒

本 GDD 完成后，每个下游 GDD 必须在它自己的 Dependencies 节中列出 "depends on Letter Data System"。`/consistency-check` 与 `/review-all-gdds` 会扫这一对一致性。

### 不依赖的边界（Explicit non-dependencies）

为防止后续被错误地塞职责，明确**本系统不负责**：

- 信件**正文写作内容**——是写作团队的职责，不在 schema 层
- **对话场景内的分支选择 / UI**——属于 Letter Delivery & Dialogue
- **AI 草稿生成本身**——属于 Inner Monologue System；本系统只**提供**元数据燃料
- **纪念物件的视觉/位置/动画**——属于 Keepsake System
- **天气视觉/音效**——属于 Weather & Season System；本系统只**触发**情感天气

## Tuning Knobs

| 参数 | 当前值 | 安全范围 | 升高的影响 | 降低的影响 |
|---|---|---|---|---|
| `autumn_total_days` | 25 | 18–35 | 游戏更长，需要更多信件 + 独白；超 30 玩家审美疲劳风险 | 内容更紧密，节奏赶；低于 18 信件无法分散展开 |
| `max_pickup_per_day` | unlimited | 3–8 或 unlimited | 玩家可一日跑光全镇，破坏 Pillar 1（慢下来）；性能压力↑ | 强制玩家选择，但增加资源管理感（破坏 Pillar 1） |
| `EFFECT_PRIORITY` 字典 | {Keepsake:1, Path:2, Weather:3, Unlock:4} | 顺序保留即可 | 调整顺序会改变玩家感知到的"事件因果链"——例如把 Weather 提前到 Keepsake 前会让物件出现时已染色 | 同上 |
| `expires_day_grace_hours` | 0（day_end 即过期） | 0–24 | 玩家有缓冲，过期更宽容；超 24 等于不过期 | 严苛，但游戏不应有焦虑（注意 Pillar 1） |
| `orphan_save_threshold` | 50 | 10–200 | 容忍更多缺失信件，存档更鲁棒 | 严格，缺失即报错——只在开发期开 |
| `weather_override_intensity_floor` | 3 | 1–5 | 低于此强度不触发情感天气，避免廉价覆盖 | 任何信件都能染色，可能让情感天气变常态而失重 |
| `monologue_polish_required_in_release` | true | bool | （唯一选项）任何 ai_draft 不能进发布构建 | （未来若 AI 工作流稳定后可考虑放开，但当前必须 true） |
| `default_route_priority_hint` | normal | enum | 设计层默认值；具体值由 writer 在每信级别覆盖 | 同上 |
| `letter_body_text_cache_ttl` | 0（不缓存，每次读盘） | 0–3600 秒 | 减少 IO，但热重载延迟 | 实时反映写作者修改 |
| `letter_dialogue_resume_grace_seconds` | 2.0 | 0.5–5.0 | 加载后玩家有更多反应时间再进入对话 | 立即进对话，可能过快让玩家措手不及 | grace 应用于 `SceneManager.transition_completed` 之前段（ADR-0009 D-2 timer 参数锁：process_always=true / ignore_time_scale=true，不受 ESC pause / time_scale 影响） |

### 互相影响的旋钮提示

- `max_pickup_per_day` ↔ `autumn_total_days`：天数变短若同时不限拾取，玩家可在 7 天打完全场，破坏弧线节奏。两者必须同步调
- `weather_override_intensity_floor` ↔ writer 在 `emotional_intensity` 字段的标定校准：如果 floor=4，写作者必须知道有相当一部分信件不会触发情感天气（不是所有重要信件都该染色）
- `EFFECT_PRIORITY` 顺序若调整，相关下游 GDD（Keepsake、PathEvents、Weather）的"我会在 letter_delivered 后第 N 个收到信号"的假设必须同步更新

### 受控字典（受文化品味约束，不应随便改）

下面的"旋钮"虽然技术上可调，但调整会**改变游戏底色**，**不是**普通运行时调参，需要走设计评审：

- `EmotionalTone` 枚举集（5 桶：tender/wistful/resigned/quietly_hopeful/unresolved；中文：温柔/怅惘/释然/静默希望/心结）—— 改一个就影响全部已写信件；`unresolved` 中文锚为「心结」，对应多年情感淤积，**不**等同英文 uneasy（已废弃）
- `LetterTag` 主题标签字典（见 Detailed Design § 3，12 标签）—— 改了破坏跨信件主题统计
- `recipient_arc_role` 枚举（派生字段，不可手填）—— 改 enum 值会破坏 Inner Monologue 的弧线感
- `arc_id` 命名弧注册表（见 § Detailed Design § 5b inline Arc Registry）—— 跨收信人命名弧的受控集，新增需 narrative-director 审批；累计 ≥3 信引用时升级为独立文件 `design/narrative/arcs/{arc_id}.md`
- `PresentationConfig` 的 enum（FontStyle / FallbackStrategy）—— 改了影响全部已写信件版式

## Visual/Audio Requirements

**N/A** —— 本系统是纯数据 schema，无可视化输出。视觉/音效需求由消费它的下游系统各自的 GDD 承担：

- **Letter Delivery & Dialogue** —— 对话场景视觉、收信人开门动画、信件展开 UI、对白音效
- **Keepsake** —— 纪念物件家中出现的视觉/音效
- **Emotional Weather** —— 情感天气的 shader 与环境音
- **Route Map UI** —— 信件标记图标、过期/优先级视觉提示
- **Journal Book UI** —— 信件档案翻阅界面

> 📌 Letter Data 不需要 `/asset-spec`。下游 GDD 完成后，对每个下游系统独立运行 `/asset-spec`。

## Game Feel

**N/A** —— 本系统不与玩家直接交互，没有可感知的"手感"维度。Game Feel 由下游 Letter Delivery & Dialogue（递信瞬间的对白节奏、信件展开的视觉重量）与 Path Events（路过时的微叙事呈现节奏）承担。本节留空是设计选择，不是疏忽。

## UI Requirements

**N/A** —— 本系统不渲染 UI。Letter 数据在玩家界面的呈现由消费者各自的 UX spec 与 GDD 定义：

- **Route Map UI** —— 信件在地图上的标记图标、`route_priority_hint` 视觉差异、`route_hint_zone` 模糊揭示
- **Journal Book UI** —— 已 delivered / archived 信件的档案翻阅、`read_by_player` 状态指示
- **Postman's Bag HUD**（待 UX 决定）—— 已拾取信件的小图标提示（如有）

> 📌 **UX Flag**：当上述任一 UI 系统进入 Pre-Production 阶段，先运行 `/ux-design` 为它创建 UX spec，再写 epic/stories。Letter Data 本身不需要 UX spec。

## Cross-References

> **现状说明**：Letter Data 是设计顺序第 1 个 GDD。它**被**下游引用，但它**自己**目前不引用任何已存在 GDD（因为它的上游 GDD —— Time & Calendar、Save/Load、Resident Profile —— 都还没写）。本节随这三份 GDD 完成后回填。

| This Document References | Target GDD | Specific Element Referenced | Nature |
|---|---|---|---|
| `day_started` / `day_ended` 信号（用于 L1、L2 求值） | `design/gdd/time-calendar.md`（待写） | 信号触发时机与单调性保证 | State trigger |
| 存档序列化所有 runtime state 字段 | `design/gdd/save-load.md`（待写） | Serialization API、迁移机制 | Data dependency |
| `sender_id` / `recipient_id` 引用居民 ID | `design/gdd/resident-profile.md`（待写） | 居民 ID 字符串集合 | Data dependency |
| `postman_relationship_note_key` 引用 sender×recipient 矩阵条目 | `design/gdd/resident-profile.md`（待写） | sender×recipient 关系矩阵的 note_key 字段集（每对 ≥30 字） | Data dependency |

**反向（下游引用本 GDD）**：将由对应下游 GDD 在它们各自的 Cross-References 节中声明。`/review-all-gdds` 的 Phase 2c 会校验这种双向一致性。

## Acceptance Criteria

### Schema & Storage

- **GIVEN** 一个 `LetterResource`，id=`letter_01`，**WHEN** 系统加载它，**THEN** 正文从 `content/letters/letter_01_zh.md` 读取（**不**从 .tres）
- **GIVEN** 写作者在游戏运行时修改 `content/letters/letter_01_zh.md`，`letter_body_text_cache_ttl=0`，玩家当前**不在**该信件的对话场景中，**WHEN** 玩家下一次打开该信件 UI，**THEN** 显示新文本；**且**当前正在显示的其他文本不受影响（无屏幕闪烁）
- **GIVEN** `LetterResource` 缺少强制字段（如 `theme_tags` 为空数组），**WHEN** editor 校验运行，**THEN** editor 报错并拒绝标记此信件可构建
- **GIVEN** 两个 `LetterResource` 文件拥有相同 `id`，**WHEN** editor 启动，**THEN** 加载被拒绝并显示 duplicate-id 错误
- **GIVEN** 一封 letter 的 `arc_id="grandma_thread"`，但全资源集中**只有这一封**使用该 arc_id，**WHEN** editor 加载校验运行，**THEN** 该 letter 的 `recipient_arc_role` 派生为 `standalone`，**且**编辑器输出 lint 警告 "single-letter arc 'grandma_thread'，确认是否真要命名弧"（buildable 不被阻塞）
- **GIVEN** 同一 recipient_id="grandma" 下有 letter A.arc_id="grandma_thread"、letter B.arc_id="grandma_thread"、letter C.arc_id=""（即 fallback 为 recipient_id），三信 available_day 依次为 5/8/12，**WHEN** 派生运行，**THEN** A.role=first, B.role=terminal（命名弧 \|seq\|=2）；C.role=standalone（独立 fallback 弧 \|seq\|=1）；**且**编辑器输出 lint 警告 "mixed arc_id within recipient 'grandma'，可能将单一对话拆成多桶"
- **GIVEN** letter L 的 `journal_excerpt_key` 字段为空字符串、或解析的 i18n 文本字数 < 30，**WHEN** editor 校验运行，**THEN** L 标记为 not-buildable，错误信息 "journal_excerpt_key required, min 30 chars (current: N)"
- **GIVEN** letter L 的 `journal_excerpt_key` 解析的 i18n 文本字数 > 80，**WHEN** editor 校验运行，**THEN** L 标记为 not-buildable，错误信息 "journal_excerpt_key exceeds 80-char max (current: N)"
- **GIVEN** letter L 的 `presentation.font_size_cap_pt=22`、`large_font_fallback=AUTO_PRINTED`，玩家 Settings 字号 = 28pt（超 cap），L.font_style=HANDWRITTEN，**WHEN** UI 渲染 L 正文，**THEN** 渲染时强制切换为 PRINTED 字体（自动印刷体），不缩放手写体；并不影响其他字段（intensity / tone）
- **GIVEN** 同上但 `large_font_fallback=SIMPLIFIED_LAYOUT`，**WHEN** UI 渲染，**THEN** 行距/行宽简化（具体策略由 Letter Delivery & Dialogue UX spec 决定），字体保留 HANDWRITTEN；fallback=NO_CHANGE 时按字号上限 cap 显示但保持字体（可能视觉拥挤）
- **GIVEN** 某 letter L 的 `version=0`，`MIN_SUPPORTED_VERSION=1`，**WHEN** LetterDataSystem 启动加载，**THEN** 加载断言失败，dev build 中止；release build 写 error log 并将 L 隔离到 \_orphans 桶

### State Machine

- **GIVEN** letter 处于 `locked`，available_day=5，无 requires_letter_ids，**WHEN** `day_started` 在 day=5 触发，**THEN** state → `available_at_office`
- **GIVEN** letter 处于 `available_at_office`，**WHEN** 玩家在邮局柜台拾取，**THEN** state → `in_postman_bag` 且 `letter_picked_up(id)` 信号触发**恰好一次**
- **GIVEN** letter 处于 `in_postman_bag`，**WHEN** 递信对话场景完成，**THEN** state 经 `delivered_unread` → `delivered`，且 `letter_delivered(id)` 信号触发**恰好一次**
- **GIVEN** letter 处于 `delivered`，**WHEN** 任何系统试图将状态改回 `in_postman_bag`，**THEN** 该修改被拒绝并写错误日志
- **GIVEN** letter 处于 `in_postman_bag`，day = expires_day+1，**WHEN** `day_ended` 触发，**THEN** state → `expired` 且 `letter_expired(id)` 触发
- **GIVEN** 在 `delivered_unread` 状态写下的存档，`letter_dialogue_resume_grace_seconds=2.0`，**WHEN** 该存档被加载且 SceneManager 完成 dialogue scene transition，**THEN** `dialogue_resume_required(letter_id)` 信号在 **`SceneManager.transition_completed` 后 2.0 ± 0.1 秒**内触发恰好一次（不早于 1.9s，不晚于 2.1s）；t=0 基准为 `transition_completed`，**不是** `SaveSystem.load_completed`（避免 scene `_ready()` 之前发出导致信号丢失；2026-05-16 cross-review v2 WARN-A 修订）
- **GIVEN** letter L 状态从 X 转到 Y（X≠Y），**WHEN** 状态转移完成，**THEN** `letter_state_changed(L.id, X, Y)` 主信号触发恰好一次，**且**早于任何便利派生信号（picked_up / delivered / expired / unreachable）；接收顺序：state_changed → derived signal → effects
- **GIVEN** letter L 处于 locked/available_at_office/in_postman_bag，**WHEN** `recipient_left(L.recipient_id)` 信号触发，**THEN** L.state → unreachable 且 `letter_unreachable(L.id)` 触发恰好一次；on_prereq_missed_effects **不**触发（recipient_left 不是 prereq miss）
- **GIVEN** letter 处于 `delivered_unread`，**WHEN** `DialogueScene.scene_finished` 信号触发（**仅此信号**），**THEN** state → delivered；其他系统调用 mark_delivered() 在 delivered_unread 状态下被**拒绝**
- **GIVEN** letter L 处于 delivered/archived/unreachable，read_by_player=false，**WHEN** 玩家在 Journal Book UI 中打开该信件并停留 ≥ 1 秒，**THEN** read_by_player=true（持久化到存档）；后续重读不重复触发副作用
- **GIVEN** day=N 的 day_ended 帧，**WHEN** 系统 tick 推进到 day=N+1 的 day_started，**THEN** 帧内执行顺序严格为：`DayManager.day_started` → `LetterDataSystem.day_tick`（L1/L2 + 状态转移）→ 玩家输入启用；**禁止**在 day_tick 完成前接受玩家拾取动作

### Formulas

- **GIVEN** letter B 的 requires=[letter_A]，letter_A 处于 `expired`，**WHEN** L1 在 `day_started` 求值，**THEN** L1 返回 false（B 仍 locked）
- **GIVEN** letter expires_day=10，state=`in_postman_bag`，current_day=11，**WHEN** L2 在 `day_ended` 求值，**THEN** L2 返回 true 且 state → `expired`
- **GIVEN** 当日两封信都触发 WeatherOverrideEffect，emotional_intensity 都=4，**WHEN** L3 求值，**THEN** 选 delivered_at_timestamp 较晚的那封
- **GIVEN** letter 的 `on_delivered_effects` 作者填写顺序为 [LetterUnlockEffect, KeepsakeEffect, WeatherOverrideEffect]，**WHEN** L4 排序并执行，**THEN** 顺序为 [Keepsake, Weather, Unlock]
- **GIVEN** letter A 的 `blocks_letter_ids=[letter_B]`，A 已 delivered，B 仍 locked，**WHEN** B 的 available_day 到达 + B.requires_letter_ids 满足，**THEN** B 转 `unreachable`（不进 available_at_office）且 `letter_unreachable(B.id)` 触发恰好一次
- **GIVEN** letter A.requires=[B]，letter B.requires=[A]（直接循环），**WHEN** editor 加载或 CI 校验运行，**THEN** 校验失败并报告循环路径 `[A → B → A]`；letters 标记为 not-buildable
- **GIVEN** letter A.requires=[B]，B.requires=[C]，C.requires=[A]（间接 3 环），**WHEN** 校验运行（DFS），**THEN** 同样失败并报告完整循环路径
- **NTH** **GIVEN** letter L 的 `on_delivered_effects = []`（空数组），**WHEN** L4 排序与执行运行，**THEN** 返回空数组，不调用任何 effect handler，不写 effect_invocation_log
- **NTH** **GIVEN** letter L 的 available_day=10，无 requires，state=locked，**WHEN** day_started 在 `current_day == 10`（边界等值）触发，**THEN** L1 返回 true，L 转 available_at_office（验证 `>=` 而非 `>`）
- **NTH** **GIVEN** letter L 的 expires_day=10，state=in_postman_bag，**WHEN** day_ended 在 `current_day == 10`（等值）触发，**THEN** L2 返回 false（`current_day > expires_day` 严格大于），L 不过期；CI 必须包含此等值边界用例

### Interactions

- **GIVEN** Inner Monologue 订阅 `day_ended`，**WHEN** 当日有信件 delivered 后 day_ended 触发，**THEN** Inner Monologue 收到当日已 delivered 的完整 letter 列表，**按 (delivered_at_timestamp ASC, letter.id lex ASC) 排序**（确保独白叙述按送达顺序回顾，N 次重放结果一致）
- **GIVEN** Keepsake 订阅 `letter_delivered`，**WHEN** 携带 KeepsakeEffect 的信件 delivered，**THEN** Keepsake 系统**恰好一次**收到信号，并能从 effect 中读到 `keepsake_id`
- **GIVEN** 下游系统在 dev build 中直接写 `LetterResource.state` 字段（绕过 mutation API），**WHEN** state setter 检测到调用者不是 LetterDataSystem，**THEN** `assert(false, "Letter.state writer must be LetterDataSystem")` 抛错并中止 dev build（release build 写 error log 但不中止）

### Authoring Discipline

- **GIVEN** 一次发布构建中任何 letter 的 sidecar `*.status.yml` 的 `status ∉ {polished, locked}`（即处于 ai_draft / needs_refresh / 其他中间态），**WHEN** `tools/check_monologue_status.gd` 在构建管线运行，**THEN** 构建中止并列出违规 letter id（详见决定档 D4）；仅 `polished` 与 `locked` 准入发布
- **GIVEN** AI 提示词模板组装运行，**WHEN** 任意 letter 注入提示词，**THEN** 最终提示词字符串**不包含**任何 EmotionalTone / FontStyle / FallbackStrategy / 其他英文 enum id 字面量；所有 enum 都已语义化为中文片段（单元测试断言）
- **GIVEN** letter L 已有 sidecar `status=polished`，写作者修改 `content/letters/L_zh.md` 正文 ≥ 1 字，**WHEN** 编辑器/构建工具检测到正文 hash 变化，**THEN** sidecar `status` 自动改写为 `needs_refresh`，并写入 `last_polished_at` 时间戳供写作者审阅；下次发布构建被构建闸阻断直至重新人工 polish
- **GIVEN** 写作者在 sidecar 中将 `status` 标为 `polished`，**WHEN** 编辑器校验运行，**THEN** 必须包含 polish checklist 勾选 4 项："散文燃料 ≥ 字数下限 / 提示词级语义守护已检 / 中文意象未被 AI 削平 / 收信人语境未被通用化"——任一未勾 → 状态退回 `ai_draft`
- **GIVEN** letter L 的 `on_delivered_effects` 包含 `WeatherOverrideEffect(intensity=2)`，`weather_override_intensity_floor=3`，**WHEN** 当日 L 送达后 L3 仲裁求值，**THEN** L 不进入候选集（intensity < floor）；编辑器加载期对此组合输出软警告 "WeatherOverrideEffect.intensity=2 below floor=3，将被静默忽略" 提示写作者校准
- **NTH** **GIVEN** letter L 的 `emotional_intensity ∈ {1, 2}`，**WHEN** Inner Monologue 读取 L，**THEN** L 仍参与晚日志色调（情感色彩之一），但因 `weather_override_intensity_floor=3` 不染色当夜天气；本行为是设计意图（不是 bug），写作者可显式选择"低强度参与独白但不上升到天气"

### Prose Fuel Discipline（散文燃料保底）

- **GIVEN** letter L01 的 subtext 字数 < 40, **WHEN** editor 校验运行, **THEN** 该 letter 标记为 not-buildable，并输出错误 "subtext below 40-char minimum (current: N)"
- **GIVEN** letter 的 4 个 prose 字段全部 ≥ 各自下限, **WHEN** editor 校验运行, **THEN** letter 标记为 buildable
- **GIVEN** letter B 的 requires=[A]，A 处于 expired，B 的 available_day 到达，**WHEN** day_started 触发，**THEN** B.state → unreachable, `letter_unreachable(B.id)` 信号触发恰好一次, on_prereq_missed_effects 按 EFFECT_PRIORITY 顺序触发恰好一次
- **GIVEN** letter A 的 `blocks_letter_ids=[letter_B]`，A 已 delivered，B 状态 ∈ {locked, available_at_office}，B 自身有 `on_prereq_missed_effects=[KeepsakeEffect(...)]`，**WHEN** A.delivered 后 LetterDataSystem 处理 blocks 边，**THEN** B.state → unreachable, `letter_unreachable(B.id)` 触发恰好一次, B.on_prereq_missed_effects 按 EFFECT_PRIORITY 顺序触发恰好一次（即便 B 当时并非由 day_started 路径进入 unreachable）
- **GIVEN** letter B 的 `requires_letter_ids` 非空、`on_prereq_missed_effects` 为空数组，**WHEN** editor 校验运行，**THEN** B 标记为 not-buildable，错误信息 "on_prereq_missed_effects required when requires_letter_ids or blocks_letter_ids non-empty"
- **GIVEN** letter B 的 `on_prereq_missed_effects` 含 `LetterUnlockEffect`，**WHEN** editor 校验运行，**THEN** B 标记为 not-buildable，错误信息 "LetterUnlockEffect not allowed in on_prereq_missed_effects (link already broken)"

### Journal Book Integration

- **GIVEN** letter L 的 keepsake_link_id=`coin_001`，**WHEN** 玩家在 Journal Book 中查看 L，**THEN** UI 显示"跳转至纪念物件"按钮；点击后跳转到 Keepsake 详情页（双向跳转）
- **GIVEN** letter L 的 reread_unlocks_monologue_id=`mono_05`，L.state=delivered，read_by_player=true，**WHEN** 玩家**再次**打开 L 并停留 ≥ 5 秒，**THEN** `monologue_unlock(mono_05)` 信号触发恰好一次（重读触发，非首读）

### Hot Reload & Save Migration

- **GIVEN** 某 letter `id` 在 .tres 中被改名，原 id 在 `aliases` 数组中，**WHEN** 旧存档加载，**THEN** 存档自动迁移到新 id，无数据丢失（runtime state 五元组 `(state, delivered_on_day, delivered_at_timestamp, read_by_player, dialogue_completed)` 完整 carry over）
- **GIVEN** 存档条目的 letter id 同时直接命中某 letter L_real 的 `id`、又出现在另一 letter L_alias 的 `aliases` 数组中，**WHEN** 存档加载解析，**THEN** 优先绑定到 L_real（real-id 胜 alias），不进入 \_orphans 桶；不触发任何 collision 错误
- **GIVEN** 两个 letter 资源 L_a 与 L_b 的 `aliases` 数组中出现同一 StringName "old_id_x"，**WHEN** editor 加载校验运行，**THEN** 加载被拒绝，错误信息列出冲突 (alias="old_id_x", letter_a, letter_b)
- **GIVEN** 某 letter L 的 `aliases` 包含 "legacy_07"，但当前另一 letter L_other 的 `id` 字段也为 "legacy_07"，**WHEN** editor 校验运行，**THEN** 加载被拒绝，错误信息 "alias 'legacy_07' on letter L collides with id of letter L_other"
- **GIVEN** letter L 的 `postman_relationship_note_key` 引用 ResidentProfile 矩阵中**不存在**的 (邮差, L.recipient_id) 条目，**WHEN** editor 校验运行，**THEN** L 标记为 not-buildable，错误信息 "postman_relationship_note_key: missing entry for recipient '<rid>' in ResidentProfile relationship matrix"
- **GIVEN** letter L 的 `postman_relationship_note_key` 解析的 i18n 文本字数 < 30，**WHEN** editor 校验运行，**THEN** L 标记为 not-buildable，错误信息 "postman_relationship_note_key below 30-char minimum (current: N)"
- **GIVEN** 某 letter 资源被删除而存档仍引用，`orphan_save_threshold=50`，**WHEN** 存档加载，**THEN** 缺失数 **≤ 50** 时警告并继续，孤儿条目进入 `_orphans` 桶；缺失数 **> 50** 时**拒绝加载**并列出全部缺失 id
- **GIVEN** 存档加载时某 letter id 不存在于资源集，**WHEN** 该条目隔离到 `_orphans` 桶，**THEN** 该条目**不**参与后续任何 L1/L2 求值、信号触发、effect 执行（`_orphans` 是 SaveSystem 隔离容器，非 LetterState 枚举值）

### Performance / Non-Functional

- **GIVEN** 系统加载 25 封 letter（MVP 全量），运行于 **Steam Deck (LCD, AMD Custom APU 0405, 16GB LPDDR5)** 基准机型，测试 harness 位于 `tests/performance/letter_data/test_l1_evaluation.gd`，**WHEN** `day_started` 触发对全部 locked 信件求 L1，**重复 100 次**，**THEN** **P95 ≤ 2ms**、P99 ≤ 3ms（中位与平均不作为门槛——确保最坏情况帧无掉帧）
- **GIVEN** 玩家首次访问某 letter 的 body_text，运行于 Steam Deck 基准机型 (eMMC/NVMe)，测试 harness 位于 `tests/performance/letter_data/test_body_text_load.gd`，**WHEN** 磁盘 I/O 发生，**重复 100 次冷读**（每次清缓存），**THEN** **P95 ≤ 16ms（一帧）**、P99 ≤ 33ms（两帧），不导致对话 UI 卡顿
- **GIVEN** day_ended 触发 SaveSystem.save_now()，运行于 Steam Deck 基准机型，测试 harness 位于 `tests/performance/letter_data/test_serialize.gd`，**WHEN** `LetterDataSystem.serialize()` 被调用（25 封 letter 的 per_letter_state 全量快照），**重复 100 次**，**THEN** 主线程同步 **P95 ≤ 0.7 ms**、P99 ≤ 1.0 ms（与 save-load Rule 7.5 hard ceiling 锁；CI baseline +20% 回归阈值；2026-05-16 cross-review v2 跨锁 AC）

### Determinism / Reproducibility

- **GIVEN** 同一组玩家操作序列（拾取、对话完成、存档、加载）+ 同一份 letter 资源集，**WHEN** 重复执行 **N=5 次**，**THEN** 每次得到相同的 state 流转序列、相同的信号发射顺序与相同的 effect 触发顺序；**测试方式**：序列化每次执行后的元组 `(per_letter_state, delivered_on_day, delivered_at_timestamp, ordered_signal_emission_log, ordered_effect_invocation_log)` 并求 **SHA-256**，5 次哈希必须**完全相同**。**关键纪律**：两条 log 数组**保留发射 / 调用先后顺序**（按时间戳追加），**不允许**为去重或可读性按 id 字典序排序——排序即破坏顺序回归检测
- **GIVEN** day=`autumn_total_days` 的 day_started 帧，存在 letter L1（满足 L1）、letter L2（前置已 expired，将转 unreachable）、letter L3（仍 locked、不满足解锁），**WHEN** day_tick 执行，**THEN** 顺序严格为：(1) L1 求值并将 L1 转 available_at_office；(2) L2 转 unreachable 并按 EFFECT_PRIORITY 触发 on_prereq_missed_effects；(3) **不**对 L3 执行秋末 carve-out（秋末 carve-out 在 day=autumn_total_days 的 **day_ended** 之后，非 day_started）；信号顺序与上述完全一致
- **GIVEN** 当日两封信 letter_X 与 letter_Y 同帧 delivered（同一 letter_delivered tick 内），emotional_intensity 相同、delivered_at_timestamp 相同，皆携带 WeatherOverrideEffect，**WHEN** L3 仲裁运行，**THEN** 选 id 字典序**较小**者；N=5 重放结果一致
- **GIVEN** time-calendar `Season.residual` 子态激活（saved.is_residual=true 加载 OR 玩家点 [走进余烬]），**WHEN** 任何下游尝试调 LetterDataSystem 写 API（letter_delivered、L1/L2 求值、状态转移、effect 触发），**THEN** 全部进入 **read-only 拒绝模式**——LetterDataSystem 检测 `DayManager.current_season_state == residual` 后拒绝任何 letter mutation 并日志告警；letter 状态保持 season_ended 之后的 carve-out frozen 结果；**只读 API**（get_state / get_delivered_log / journal 查询）正常工作。**理由**：cross-GDD review S4 — residual 是"凭吊"而非"延续"，letter-data 必须自带写保护防止下游（Letter Delivery、未来 NG+ 等）误改 letter 状态。本 AC 与 time-calendar Rule 6 line 252 "letter-data 不被打扰" 显式契约镜像

## Open Questions

| 问题 | Owner | Deadline | 当前判断 |
|---|---|---|---|
| Q2: `max_pickup_per_day` 设上限（5 / 8）还是保持 unlimited？ | game-designer 与 Path Events GDD 联合 | Path Events GDD 完成时 | 当前倾向 unlimited（Pillar 1 反资源管理）；若 Path Events 触发密度造成性能/叙事过载，再设硬上限 |
| Q4: Hot reload 在 dialogue 进行中是否需要更精细的策略（如：信件主体文本不变，但元数据立即生效）？ | systems-designer + writer | Letter Delivery GDD 完成时 | 当前一刀切"对话中所有变化下次访问才生效"；若 writer 实践中觉得迭代效率太低，再细分 |
| Q6: `reread_unlocks_monologue_id` 的覆盖率目标？全部 delivered 信件都该有重读独白吗？还是仅关键弧节点？ | narrative-director | Journal Book GDD 启动前 | 当前判断：仅 arc 收束信（`recipient_arc_role=terminal`）默认带；其他可选 |

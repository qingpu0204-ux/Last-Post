# Resident Profile System (居民侧写系统)

> **Status**: In Design — 2026-05-16 起稿
> **Author**: user + game-designer + narrative-director
> **Last Updated**: 2026-05-16
> **Implements Pillar**: Pillar 2 (每一封信都是一个完整的人) — primary · Pillar 3 (邮差有灵魂) — primary（sender×recipient 关系矩阵）· Pillar 4 (地形即叙事) — supports（home_location 空间锚）· Pillar 1 / Pillar 5 — indirect

> **Locked design constraints (from Phase 2 entry — letter-data 已硬约定，本 GDD 必须满足)**:
> 1. **`id: StringName` 唯一不变** — letter `sender_id` / `recipient_id` 引用键；建议同 letter-data 一并支持 `aliases: Array[StringName]` 兼容未来重命名。
> 2. **sender×recipient 关系矩阵** — 每对 (邮差, recipient_id) 提供 `postman_relationship_note_key` i18n 文本（≥30 字）；letter-data 编辑器加载期按此校验 not-buildable（letter-data § Dependencies + AC L634）。
> 3. **`recipient_left(recipient_id)` 信号** — 触发 letter→unreachable（letter-data 状态机 transition L249-251 + Edge Case L426）。
> 4. **运行时缺失走 placeholder fallback 不崩** — Soft 依赖契约（letter-data L448）。
> 5. **`home_location` 字段** — 类型 `LocationID` enum（scene-management D2 锁；Route Planning + Path Events 空间叙事的锚）。
> 6. **typed Resource + 外置 i18n + 热重载** — 与 letter-data 同形（user-facing string 全走 i18n_key；机器 ID 英文不翻译）。
> 7. **MVP 居民数：10 vs 12 待 Phase 4 § Detailed Design D-decision 锁定** — game-concept Aesthetics 表 (10) 与 Pillar 2 design test (12) 数字不一致，本 GDD 写定。
> 8. **AI 元数据字段** — schema 携带足够 narrative metadata 支撑 Inner Monologue AI 草稿管线（与 letter-data 同设计意图：每个居民是"完整的人"而非"对话工具"）。

## Summary

Resident Profile System（居民侧写系统）是《末班邮差》的另一座叙事数据底座——与 Letter Data 并列。它装载约十几位山中小镇居民的身份、家在哪扇门后面、与邮差的私人过往、以及他们可能在某一天就不在了这件事。它本身不与玩家直接交互，但 5 个下游系统（路线规划、递信对话、内心独白、路径微叙事、信件数据系统）都从它读它们需要的字段。

> **Quick reference** — Layer: `Foundation` · Priority: `MVP` · Key deps: `None (upstream root)` · Downstream: `Letter Data, Letter Delivery & Dialogue, Route Planning, Inner Monologue, Path Events, Keepsake (indirect)`

## Overview

Resident Profile（居民侧写）是《末班邮差》里**"谁住在这座镇子上"**的真值源。

玩家从不直接"看见"这个系统。他们看见的是："王大爷家的门朝东开、上午十点他在院子里晒被子"、"小芳家在河边、每次走过她家的木栈道会咯吱一声"、"老李家上周三还在、这周三门上挂了张白纸——他走了"。这些场景背后，**Resident Profile 提供两类语境**：

1. **空间语境** —— 每位居民有一个 `home_location`，指向 Scene Management 已锁定的 `LocationID` enum 上的某一个点。这是 Route Planning 决定走哪条路、Path Events 在路上画微叙事、Route Map UI 在地图上标点的空间锚。
2. **关系语境** —— 一张 **sender × recipient 关系矩阵**：每对 (邮差, 某位居民) 配一段 ≥30 字的私人笔记（"这扇门、这一天，邮差对此人此时此地的具体感觉"）。这是 Letter Data 在 letter `postman_relationship_note_key` 字段上引用的真值源，也是 Inner Monologue 用 AI 草拟晚日志时的"邮差视角"燃料。

它装的不是"信里写了什么"——那是 Letter Data 的事——而是"信里那些名字背后，是怎样的几个人，住在什么地方"。两套数据并列叙事根：**没有 Letter Data，信就是空壳**；**没有 Resident Profile，信寄给的是 ID 而不是人**。

**为什么这一层必须最先定稳**：Letter Data 在 schema 阶段就硬声明了对 Resident Profile 的引用——letter 的 `sender_id` / `recipient_id` 必须命中某位 resident 的 `id`，letter 的 `postman_relationship_note_key` 必须命中关系矩阵某条目，否则编辑器加载期拒绝构建（letter-data § Dependencies AC L634）。Resident Profile 没写定，Letter Data 没法填实例数据。Route Planning / Path Events / Inner Monologue 同理依赖空间语境与关系语境。

**实现层约束**：本系统的 serialize() 同步预算属于 **ADR-0001 Feature tier**：主线程同步 P95 + 2σ ≤ 0.3 ms（详见 `docs/architecture/adr-0001-save-load-end-to-end-budget.md` D-1 / D-3 / V-2）。这是紧约束——~12 位居民 + 关系矩阵 typed Resource 在 0.3 ms 内能不能装下，是 Section C / D / H 必须算清的工程帐；如果超 0.3 ms 必须走 ADR-0001a 重调分层，**不允许偷改阈值**。

Resident Profile 不负责"居民说了什么"（那是写作 + Letter Delivery 对话场景的事），它负责"**谁是谁、住在哪、邮差对他/她是什么感觉**"。

## Player Fantasy

Resident Profile 的玩家幻想是 **"这座镇子上住着真的几个人，他们各自有自己的门、自己的脾气、自己的可能离开"**——不是 NPC 名单，是**邻居名单**。

这个 fantasy 分两条腿站立：玩家**直接感受到**居民作为"个体"的存在感，**间接地**让对话、独白、路上的微叙事拥有"对得上的脸"。

### 直接 fantasy（Resident Profile 自己负责的部分）

- **"这扇门后面是这个人"** —— 玩家在走出邮局规划路线时，看到地图上的标点不是"任务点 #3"，而是"王大爷家"；走到那扇门前停下来，门牌上是他名字。这是 `home_location` 把抽象 LocationID 染上**人名**的瞬间。
- **"今天他不在了"** —— 某位居民触发 `recipient_left` 后，下次路过那扇门是门上挂了纸/锁了门/院子里没人。这不是任务系统标"已完成"，是**镇子在变空**的物理可感。
- **"我对这个人有具体的感觉"** —— 邮差对每位居民的私人笔记（关系矩阵 ≥30 字）不是任务前置文本，是**邮差心里那段没说出口的话**。玩家在 Inner Monologue 晚日志读到它，是"哦——原来邮差对老李是这样想的"那种穿透。

### 间接 fantasy（Resident Profile 让下游能做到的部分）

- **"敲门前的停顿"**（Letter Delivery & Dialogue 承担）—— 玩家敲门前听门后声响、想自己怎么开口。Resident Profile 装载的"邮差对此人的关系语境"是让这次敲门有重量的燃料。
- **"今晚日志里他住进了我心里"**（Inner Monologue 承担）—— AI 草拟邮差晚日志时，把今天送的每封信的 recipient 拉出来用 ta 的 resident profile 染色。没有 profile，独白只能复读信里写了什么；有 profile，独白才能写"我对他的感觉"。
- **"路过她家时多看一眼"**（Path Events 承担）—— 路径微叙事知道这条路经过哪几位居民的家门，能在路上画"小芳家窗台多了盆花"这种世界呼吸感。

### 反 fantasy 边界（**主动设计选择，不是疏忽**）

以下几件事 Resident Profile **不做**——它们是相邻系统的舞台，混进来会脏：

- **不做"任务发布"** —— 居民不是任务 NPC。他们有故事，但故事住在 Letter Data 的信里，不是 resident 的 quest_giver 字段里。如果某天发现 resident 需要 quest_state 字段，先回头检查是不是 letter `requires_letter_ids` 没用好。
- **不做"好感度数字"** —— 邮差与居民的关系是 ≥30 字私人笔记 + 6 enum 粗略 routing，**不是 0-100 数值**。这是 Pillar 2 design test 的硬约束：30 个角色每人一句话不如 12 个角色每人有完整侧写——一个数字会把"完整的人"塌缩成"刷好感任务"。
- **不做"居民日程模拟"** —— Resident Profile **不**追踪"老李上午 10 点在院子里晒被子"这种实时位置/日程。居民在场感由 Letter Delivery 对话场景的小动作呈现，不由本系统驱动 AI behaviour。
- **不做"居民对话内容"** —— "居民说了什么"全部归 Letter Delivery & Dialogue 与写作团队；Resident Profile 只装"他/她是谁"。

### Pillar 锚

- **Pillar 2 「每一封信都是一个完整的人」** —— 主：本系统是"完整的人"的载体（侧写字段集 + 关系矩阵 + 弧线接口）
- **Pillar 3 「邮差有灵魂」** —— 主：sender × recipient 关系矩阵装着"邮差对此人的具体看法"，是 Inner Monologue「邮差视角」的真值源
- **Pillar 4 「地形即叙事」** —— 次：home_location 把每位居民钉在山中小镇的某一处地理上，让 Route Planning + Path Events 可以做"住在山顶的人和河边的人有不同的命运"
- **Pillar 1 / 5** —— 间接（节奏 / 家中纪念物件由相邻系统承担）

## Detailed Design

### Core Rules

1. **Resident Identity & Storage（居民身份与存储）**
   - 每位居民由一个 `ResidentProfile`（Godot Resource 子类，存为 `.tres` 文件）描述。所有居民资源放在 `data/residents/`。
   - 居民数：**MVP 12 位**（D-RP1 锁；超出 12 触发编辑器警告而非阻断，但走 narrative-director 审批）。
   - 用户可见字符串字段全部为 `i18n_key`（指向 `content/i18n/residents_{locale}.po`）；机器 ID 用英文 snake_case StringName 不翻译。
   - 居民"档案文本"（侧写正文、家世背景、邮差私人笔记）**永不存入 .tres**，外置为 `content/residents/{id}_{locale}.md`，路径由 `id` 派生（单一真值源）。按需加载，支持热重载——与 letter-data § 1 同形。

2. **Schema —— ResidentProfile 字段表**（D-RP3 [B] 中等密度 + AI 燃料）

| 分组 | 字段 | 类型 | 用途 |
|---|---|---|---|
| **Identity** | `id` | StringName | 唯一不可变，存档键、letter `sender_id` / `recipient_id` 引用目标 |
| | `aliases` | Array[StringName] | 历史 id 缓冲，用于改名兼容（与 letter-data § 5c 同形 5 条算法） |
| | `version` | int | schema 版本（CURRENT_VERSION=1，MIN_SUPPORTED_VERSION=1，加载期断言；与 letter-data / time-calendar / scene-management 同款双锚点协议） |
| | `display_name_key` | i18n_key | 玩家可见姓名（如 "王大爷" / "小芳" / "老李"） |
| | `home_location` | LocationID enum | 引用 scene-management D2 锁定的 LocationID（如 `LI_HOUSE_DOOR` / `MOUNTAIN_TOP_HUT`）；Route Planning / Path Events / Route Map UI 空间锚 |
| | `status` | enum ResidentStatus | 见 § States and Transitions（present / left / deceased / archived） |
| **AI 燃料** | `subtext_about_them_key` | i18n_key | **强制字段，≥40 字**（按中文字符计）。邮差心里这个人是怎样的、有什么没说出口的看法。Inner Monologue AI 草稿管线的主燃料 |
| | `key_image_keys` | Array[StringName] | ≥1 个具体感官锚点（"老李手里那枚铜钱" / "小芳家窗台的桂花" / "王大爷院里那把藤椅"）。letter `key_images` 字段可在 ResidentProfile 上做命中检查（写作者可引用居民已有的意象，保持跨信件意象一致） |
| | `writer_voice_note_key` | i18n_key | **强制字段，≥30 字**。写作者给本居民的语气备忘——表演者备注，AI 草拟时的"调性 hint"。例："说话慢、爱叹气、句末带"哎"" |
| **Narrative Metadata** | `theme_tags` | Array[LetterTag] | 0–3 个受控标签（复用 letter-data § 3 的 12 标签字典）；居民的"主题色"，与他相关的信件大概率落在这些主题上（**hint 性质，非硬约束**） |
| | `family_relations` | Array[ResidentRelationLink] | 居民×居民关系条目（D-RP4 [B] 锁；见下方子结构） |
| | `arc_id` | StringName \| NONE | 默认空 → 该居民为独立弧；非空命名跨居民弧（与 letter-data § 5 / 5b arc_id 协议**同款** registry） |
| **Schedule（生命线）** | `leaves_day` | int \| -1 | 该居民在哪一天清晨触发 `recipient_left`；-1 = 该轴不触发（D-RP5 [C] 双轴第一轴） |
| | `leaves_trigger_by_letter` | Dictionary[StringName → int] | { letter_id → day_offset }；某封 letter 送达后第 day_offset 天触发 leave（D-RP5 [C] 双轴第二轴；letter-data 零侵入：resident-profile 自己订阅 `letter_delivered` 信号实现） |
| | `leave_reason_key` | i18n_key | **强制字段当 leaves_day != -1 或 leaves_trigger_by_letter 非空时，≥25 字**。该居民为何离开（搬走/去世/进城投奔子女/不明）。Inner Monologue 当夜独白燃料 |
| **Runtime State**（不在静态 .tres，进 SaveData） | （见 § Save / Load Serialization） | | |

3. **PostmanRegistry（邮差注册表，单实例 + 多 sender schema 预留）**

   D-RP2 锁：MVP 单邮差 `the_postman`，但 schema 通过独立 `data/postmen/the_postman.tres` 资源 + `PostmanProfile` 类承载，便于未来扩展。**MVP 阶段 PostmanProfile 字段最小化**：

   | 字段 | 类型 | 用途 |
   |---|---|---|
   | `id` | StringName | 唯一不变，固定值 `&"the_postman"`（MVP） |
   | `display_name_key` | i18n_key | "邮差" / 玩家选名（预留） |
   | `version` | int | 同居民双锚点协议 |

   多 sender 时机：当 MVP 后想引入"第二位邮差"（NG+ 多视角、DLC、角色切换），新增一个 .tres 即可；关系矩阵的 `sender_id` 字段已支持任意值。本 GDD 不实现切换机制（不在 MVP scope），仅锁 schema。

4. **PostmanRelationMatrix（邮差→居民 关系矩阵，D-RP6 稀疏 Array of triples）**

   独立资源 `data/postman_relations/the_postman_to_residents.tres`（类 `PostmanRelationMatrix extends Resource`）：

   ```gdscript
   class_name PostmanRelationMatrix extends Resource

   @export var version: int = 1   # 双锚点协议
   @export var entries: Array[RelationEntry]

   class_name RelationEntry extends Resource
   @export var sender_id: StringName       # = &"the_postman"（MVP）
   @export var recipient_id: StringName    # → ResidentProfile.id
   @export var note_key: i18n_key          # ≥30 字（letter-data L80 硬契约）
   @export var relationship_tone: enum {respect, pity, owe, avoid, fond, neutral}
                                           # 复用 letter-data postman_relationship_to_recipient 6 enum
   ```

   **写作纪律**：
   - MVP 锁定：12 居民 × 1 邮差 = **12 条 entry**，每对 (the_postman, resident_id) 必须有一条 entry。
   - 缺某对 entry：编辑器加载期 lint 警告（**non-fatal**——letter-data L448 软依赖契约要求运行时 placeholder fallback；编辑器仍允许构建，但 letter 引用该对的 `postman_relationship_note_key` 时会被 letter-data 自己的校验拒绝构建）。
   - 同对 (sender_id, recipient_id) 出现两条 entry：编辑器加载期**拒绝**构建（关系语境非确定，破坏 N=5 重放）。
   - `note_key` 解析的 i18n 文本字数 < 30：编辑器加载期 lint 警告（与 letter-data prose 燃料保底纪律同款），写作者必须 ack。

5. **ResidentRelationMatrix（居民→居民 关系，D-RP4 [B] 稀疏建模，作为 ResidentProfile 字段而非独立资源）**

   每个 `ResidentProfile.family_relations: Array[ResidentRelationLink]` 装载该居民对**其他居民**的关系：

   ```gdscript
   class_name ResidentRelationLink extends Resource
   @export var kind: enum {parent, child, sibling, spouse, former_lover, friend, neighbor, owes, owed_by, estranged, unknown}
   @export var target_resident_id: StringName    # → ResidentProfile.id
   @export var note_key: i18n_key                # 可选，0+ 字；空 = 仅用 kind enum，不附私人语境
   @export var public: bool = true               # false = 该关系属"邮差/玩家从某些信件中才得知"（Inner Monologue 可分阶段揭示）
   ```

   **写作纪律**：
   - 关系**单向声明，双向不强制**：A 上写 "B 是我哥哥" 不会自动在 B 上写 "A 是我弟弟"——但编辑器 lint 检测明显单向缺失（spouse / sibling / parent-child 这种结构性双向应成对），警告级。
   - 关系**软约束**：编辑器**不**强制 family_relations 非空（独居老人合法）。
   - 跨 letter 一致性：letter 的 `theme_tags=family_bond` 与 sender/recipient 的 family_relations 矩阵无直接 lint 联动（写作者负责），但 `/consistency-check` 会扫一致性提示。

6. **Leave Trigger 双轴（D-RP5 [C]，letter-data 零侵入实现）**

   `recipient_left(resident_id)` 信号触发源：

   1. **日历轴（leaves_day）**：在 `day_started` 时，遍历所有 `status == present` 的居民，对 `leaves_day != -1 AND current_day >= leaves_day` 的居民触发 `recipient_left(id)` 并将 status 转 `left`。**单调性**：同一居民只触发一次。
   2. **letter 轴（leaves_trigger_by_letter）**：ResidentDataSystem 订阅 letter-data 的 `letter_delivered(letter_id)` 信号——收到后扫所有居民，若某居民 `leaves_trigger_by_letter` 含该 letter_id，则该居民会在 `delivered_on_day + day_offset` 那天的 `day_started` 触发 `recipient_left(id)`。**实现**：本系统内部维护一张 `_scheduled_leaves: Dictionary[StringName → int]` 缓冲；day_started 时优先扫该缓冲，再扫静态 leaves_day。

   **两轴叠加规则**：
   - 两轴指向同一 resident：以**更早**的触发日为准；另一轴静默丢弃。
   - letter 轴的 `delivered_on_day + day_offset` 落在过去（玩家延迟送信导致）：**当夜立即触发**（不是补触发更早日期，而是在收到信号的次日 day_started 触发，且记录 `actual_leave_day = current_day` 用于 Inner Monologue 文本）。
   - day_offset 必须 ≥ 0；负值编辑器加载期拒绝构建。

   **letter-data 零侵入**：本规则**不要求 letter-data 新增 LetterEffect 子类**；所有触发逻辑由 resident-profile 监听已有 `letter_delivered` 信号实现。letter-data 已 APPROVED 状态不动。

7. **Save / Load Serialization（与 letter-data § Save / Load Serialization 同款，ADR-0001 Feature tier 0.3 ms 硬约束）**

   typed Resource container：

   ```gdscript
   class_name ResidentProfileSaveData extends Resource
   const CURRENT_VERSION: int = 1
   const MIN_SUPPORTED_VERSION: int = 1

   @export var version: int = CURRENT_VERSION
   @export var per_resident_state: Dictionary    # { resident_id (StringName): PerResidentState }
   @export var scheduled_leaves: Dictionary       # { resident_id: int (target_day) }  ← letter 轴缓冲
   ```

   **Per-resident runtime state**（每位居民一份；静态 schema 字段不进存档）：
   - `status: ResidentStatus` enum（present / left / deceased / archived）
   - `actual_leave_day: int`（-1 = 未离开；触发时由 day_started 写入；Inner Monologue 文案区分"计划离开"vs"信件触发离开"用）
   - `leave_reason_resolved: enum {none, calendar, by_letter:<letter_id>}`（哪个轴触发了 leave；Inner Monologue / 文案分支用）

   **API contracts**：
   - `ResidentDataSystem.serialize() -> ResidentProfileSaveData`：返回 per_resident_state + scheduled_leaves；**主线程同步 P95 + 2σ ≤ 0.3 ms**（ADR-0001 D-1 / D-3 / V-2 锁，CI baseline +20% 回归阈值）
   - `ResidentDataSystem.deserialize(data) -> int`：返回 `orphan_count`（per_resident_state 中引用了 ResidentRegistry 已删除 resident_id 的条目数，供 save-load Rule 6 orphan overflow modal 用）
   - `ResidentDataSystem.reset_to_initial()`：清空 runtime state 回到 day=1（新游戏 / quarantine 后）
   - `ResidentDataSystem.reload_resources()`（dev-only）：只重读静态 ResidentRegistry + Postman + RelationMatrix，**不**重置 runtime per_resident_state（save-load Rule 8.4 跨锁）

   **Version protocol**（与 letter-data / time-calendar / scene-management 双锚点协议同款）。

   **预算预判（Section H 测试硬约束准备）**：12 居民 × runtime state 4 字段 + 12 关系条目（静态 RelationMatrix 不进存档）+ scheduled_leaves Dictionary ≤ 12 entries —— 估算 ~50 字段写入。Godot Variant.set/get 单次 ~0.001 ms，估算总 ~0.05 ms 入预算的 16%。**结论**：0.3 ms 预算应有约 5× 安全余裕，但 Section H 必须有 perf test 锁死，不靠估算。

8. **Placeholder Fallback（letter-data L448 软依赖契约的对面实现）**

   运行时某 letter 引用了不存在的 resident_id 或 RelationMatrix 缺某对 entry 时：

   - ResidentDataSystem 返回 **PlaceholderResident**（id=`<unknown_resident>`, display_name_key=`&"resident.placeholder.unknown_name"`, home_location=`FAMILY_HOME` 兜底）。
   - PostmanRelationMatrix 缺某对 entry 时返回 **PlaceholderRelationEntry**（note_key=`&"relation.placeholder.no_context"`，relationship_tone=`neutral`）。
   - **dev build 同时 push_warning**；release build 仅写 log 不告警玩家。
   - **letter-data 校验照常按硬契约 not-buildable**——placeholder 仅用于"已 build 通过但运行时数据被外部破坏"的容错路径。

9. **Lint & Authoring Discipline（写作纪律汇总）**

   编辑器加载期 lint 表（与 letter-data § 7 同形）：

   | # | 触发条件 | 严重度 |
   |---|---|---|
   | L1 | 居民数 > 12 | warning（narrative-director 审批） |
   | L2 | ResidentProfile.subtext_about_them_key 文本 < 40 字 | not-buildable |
   | L3 | ResidentProfile.writer_voice_note_key 文本 < 30 字 | not-buildable |
   | L4 | leaves_day != -1 或 leaves_trigger_by_letter 非空时 leave_reason_key < 25 字 | not-buildable |
   | L5 | PostmanRelationMatrix 缺某对 entry | warning（运行时 placeholder fallback；letter 引用该 note_key 时被 letter-data 拒绝） |
   | L6 | PostmanRelationMatrix 同对 entry 重复 | not-buildable（破坏 N=5 重放） |
   | L7 | PostmanRelationMatrix entry.note_key 文本 < 30 字 | warning |
   | L8 | ResidentRelationLink.target_resident_id 不存在 | not-buildable |
   | L9 | 单向结构性关系（spouse/sibling/parent-child 未成对） | warning |
   | L10 | leaves_trigger_by_letter 引用不存在的 letter_id | not-buildable |
   | L11 | leaves_trigger_by_letter day_offset < 0 | not-buildable |
   | L12 | 同 id 居民资源两份 | not-buildable（与 letter-data § 7 同形） |
   | L13 | aliases collision（与 letter-data § 5c 同形 4 条算法） | not-buildable |
   | L14 | arc_id 引用未在 inline registry 声明（与 letter-data § 5 / 5b 同款） | warning |

10. **Inspector 分组承诺**（与 letter-data § 7 末条同形）

    ResidentProfile 资源在 Godot 4.6 Inspector 中通过 `@export_group("Identity")` / `@export_group("AI Fuel")` / `@export_group("Narrative Metadata")` / `@export_group("Schedule")` 四组减少写作者视觉摩擦；若 4.6 inspector 限制使分组无效则降级 EditorPlugin（spike 决定路线，记 ADR）。

### States and Transitions

ResidentProfile 的 runtime state 由 `status: ResidentStatus` enum 表达（4 状态）：

| State | 进入条件 | 退出条件 | 描述 |
|---|---|---|---|
| `present` | 初始（day=1 起） | `recipient_left` 任一触发轴命中 \| `recipient_deceased` 触发 \| 秋末归档 | 在镇上，可送信、对话、出现于 Path Events |
| `left` | `leaves_day` 或 `leaves_trigger_by_letter` 任一触发 | 秋末归档（不可回退） | 离开镇子（搬走/进城/不明）。letter 引用此 resident 触发 unreachable 转移；Path Events 走"门上挂纸"分支 |
| `deceased` | （MVP 不在游戏内主动转移；由 letter 触发的 leave 在 `leave_reason_resolved` 里区分；预留状态供未来叙事） | 秋末归档 | 去世。**MVP**：`deceased` 与 `left` 走同一对外 `recipient_left` 信号——下游不区分；区分仅在 Inner Monologue 文案层用 `leave_reason_key` 实现。预留独立 status 字段是为未来 NG+ 可能加入的"已离世 vs 已搬走"场景区分 |
| `archived` | 秋末（`Season.season_ended` + day_ended 之后）或 NG+ 重启 | 终态 | 只读，对下游不再发信号；Journal Book UI 可读 |

| From → To | Trigger | Owner |
|---|---|---|
| `present` → `left` (calendar 轴) | `day_started` + `current_day >= leaves_day` AND status==present | ResidentDataSystem |
| `present` → `left` (letter 轴) | `_scheduled_leaves[id] == current_day` AND status==present，由 `day_started` 扫描；scheduled_leaves 由 `letter_delivered(letter_id)` 处理回填 | ResidentDataSystem |
| `present` → `deceased` | （MVP 不主动转移；仅写作者通过外部脚本/编辑器初始 status 字段设定为 `deceased` 启动时） | （manual / future） |
| `present` / `left` / `deceased` → `archived` | `season_ended` 信号触发后的 day_ended | ResidentDataSystem |

**禁止转移 / 边界规则**：

- `left` / `deceased` / `archived` → `present` = **不可逆**（NG+ 重启会重设 runtime state 回 day=1，但 NG+ 不在 MVP scope）。
- `recipient_left(resident_id)` 信号触发 **idempotency**：同一 resident 在同一存档生命周期内**最多触发一次**——内部 guard：转移到 `left` 时先检查 status，若已非 `present` 则静默丢弃 trigger 并写 debug log（防止 letter 轴 + 日历轴双触发同帧 emit 两次信号）。
- 帧序约束：`DayManager.day_started` → `LetterDataSystem.day_tick` (HIGHEST=0) → `ResidentDataSystem.day_tick` (NORMAL=100) → 玩家输入启用。**ResidentDataSystem 必须在 letter-data 之后跑**——因为 letter 轴 leave 在前一日 `letter_delivered` 时已被 scheduled_leaves 缓冲，本日 day_started 时 letter-data 先处理 L1 / L2 状态转移（如 expired），resident-profile 再扫 scheduled_leaves。priority NORMAL=100，与 weather / keepsake / inner-monologue 同 priority，但**无帧序依赖**（其他 NORMAL=100 不读 resident status）。
- 同帧多 resident 触发 leave：按 `resident_id` 字典序触发 `recipient_left` 信号，确保 N=5 重放一致。
- **存档落在 `present` 但 scheduled_leaves 含某 resident 且 target_day < current_day（玩家延迟很久才读档）**：加载后下次 day_started 立即触发 `recipient_left`（不补 emit 过去日期），actual_leave_day 写入当前 current_day，leave_reason_resolved 写入 `by_letter:<letter_id>`；不补发更早日期。**理由**：补发会让 letter-data 已经处于 `delivered` 后又收到迟到的 unreachable，状态机失序；当前实现把所有迟到归一到"今天才意识到"的语义，玩家在 Inner Monologue 看到"我才知道老李走了"。

**信号契约（ResidentDataSystem 发出）**：

| 信号 | payload | 触发时机 | 频率约束 |
|---|---|---|---|
| `resident_status_changed(id: StringName, from: ResidentStatus, to: ResidentStatus)` | id + 旧状态 + 新状态 | 任何 status 转移完成后立即发，**早于**任何便利派生信号 | 每次 status 转移恰好一次 |
| `recipient_left(id: StringName)` | 仅 resident_id | `status` 从 `present` 转到 `left` 或 `deceased` 后立即发（在 `resident_status_changed` 之后） | 同一 resident 整个游戏 ≤ 1 次（idempotency guard） |
| `recipient_archived(id: StringName)` | 仅 resident_id | `status` 转到 `archived` 后立即发 | 同一 resident 整个游戏恰好 1 次（秋末） |

letter-data 已订阅 `recipient_left`（letter-data 状态机 transition L249-251 + Edge Case L426）→ letter 转 `unreachable`。本系统**不**直接调 letter-data API——letter-data 自己监听信号并按其 § Detailed Design § 6 unreachable_reason=`recipient_left` 分支处理。

### Interactions with Other Systems

**信号总线（signal bus）**：ResidentDataSystem 发出 `resident_status_changed(id, from, to)`，便利派生信号 `recipient_left(id)` / `recipient_archived(id)`（详见 § States and Transitions 信号契约表）。订阅 letter-data 的 `letter_delivered(letter_id)`、time-calendar 的 `day_started` / `day_ended` / `season_ended`。

| 下游系统 | 读取字段 | 写入字段 | 订阅信号 |
|---|---|---|---|
| **Letter Data** | resident.id（命中检查）、resident.status（letter→unreachable 触发源）、resident.aliases | — | resident_status_changed, recipient_left |
| **Route Planning** | resident.id, resident.display_name_key, resident.home_location, resident.status, resident.theme_tags（路线优先级 hint） | — | recipient_left（左转居民从规划候选移除）, resident_status_changed |
| **Letter Delivery & Dialogue** | resident.display_name_key, resident.home_location（敲门坐标 cue）、PostmanRelationMatrix entry（开门前的"邮差心里这个人"情绪铺垫）、ResidentProfile.writer_voice_note_key | — | recipient_left（送达中途居民离开 → 中止对话） |
| **Inner Monologue** | 所有 AI 燃料字段（subtext_about_them_key / key_image_keys / writer_voice_note_key）、PostmanRelationMatrix entry、family_relations、leave_reason_key、actual_leave_day、leave_reason_resolved | — | recipient_left, day_ended（夜日志触发） |
| **Path Events** | resident.home_location, resident.status, resident.theme_tags | — | recipient_left（"门上挂纸"分支触发）, resident_status_changed |
| **Route Map UI** | resident.id, resident.display_name_key, resident.home_location, resident.status | — | resident_status_changed |
| **Journal Book UI** | 同 Inner Monologue + PostmanRelationMatrix（玩家可在档案里翻"邮差对这个人的看法"） | — | resident_status_changed, recipient_left |
| **Keepsake** | （间接）通过 letter 携带的 KeepsakeEffect 触发；本系统不被 Keepsake 直读 | — | （无） |

**架构原则**：

- **ResidentDataSystem 独占所有 resident status 写权限**。下游系统通过 mutation API 请求修改（如 `ResidentDataSystem.mark_left(resident_id, reason)`），不直接改 Resource。**MVP**：mutation API 仅 dev-only 内部使用（写作者调试用），运行时 status 转移**全部由内部 day_tick 驱动**，无外部 caller。
- **静态 schema 资源（ResidentProfile / PostmanProfile / PostmanRelationMatrix）只读**。下游系统通过 `ResidentDataSystem.get_profile(id) → ResidentProfile` 等 getter 访问，**禁止**通过 ResourceLoader 直接 load .tres（确保未来加缓存/热重载/placeholder fallback 时单一入口）。
- **letter-data ↔ resident-profile 双向耦合**：
  - letter-data → resident-profile：letter `sender_id` / `recipient_id` / `postman_relationship_note_key` 引用 resident 数据（**编辑器期校验**：letter-data 自己的 lint 已强制 not-buildable）。
  - resident-profile → letter-data：本系统订阅 `letter_delivered` 信号缓冲 scheduled_leaves；触发 `recipient_left` 让 letter→unreachable（letter-data 已订阅）。
  - **无循环依赖**：letter-data 不订阅 `recipient_status_changed` 的回写（letter-data 的 `letter_unreachable` 是 letter-data 自己发的，不依赖 resident-profile 回写 letter 状态）；resident-profile 不 mutation letter 状态。
- **time-calendar ↔ resident-profile**：本系统订阅 `day_started` / `day_ended` / `season_ended`，priority **NORMAL=100**（ADR-0001 Feature tier）。**不**订阅 hour_tick（居民数据无小时粒度变化）。
- **save-load ↔ resident-profile**：本系统的 `serialize() / deserialize() / reset_to_initial() / reload_resources()` 由 save-load 协调调用；遵循 save-load Rule 6（orphan overflow 协议）、Rule 8.4（hot reload 资源层 vs runtime 层分离）、Rule 10.3（new game quarantine 后 reset）。

**接口契约总表**（被 architecture phase / control-manifest 直接引用）：

| API | Caller | 频率 | 同步预算 |
|---|---|---|---|
| `get_profile(id) → ResidentProfile \| PlaceholderResident` | Route Planning / Letter Delivery / Inner Monologue / Path Events / Route Map UI / Journal Book UI | 每次需要 resident 数据 | ≤ 0.05 ms（Dictionary lookup） |
| `get_postman() → PostmanProfile` | Inner Monologue / Letter Delivery | 每次组装 AI 提示词 | ≤ 0.01 ms |
| `get_relation(sender_id, recipient_id) → RelationEntry \| PlaceholderRelationEntry` | Inner Monologue / Letter Delivery / Journal Book UI | 每次组装 AI 提示词 / 渲染档案 UI | ≤ 0.05 ms（Array linear scan ≤ 12 条） |
| `get_family_relations(id) → Array[ResidentRelationLink]` | Inner Monologue / Journal Book UI | 偶尔（独白涉及亲缘时） | ≤ 0.05 ms |
| `serialize() → ResidentProfileSaveData` | Save System | 每 day_ended 一次 | **P95 + 2σ ≤ 0.3 ms**（ADR-0001 D-1） |
| `deserialize(data) → int orphan_count` | Save System | 加载存档时一次 | ≤ 5 ms（与 load 耗时同帧不严格 budget） |
| `mark_left(id, reason)` | （dev-only / 内部 day_tick） | 每 resident leave 时一次 | ≤ 0.1 ms（含信号 emit） |

**Non-Interactions（明确不耦合的边界）**：

- 本系统**不**与 Weather & Season System 交互。情感天气由 letter 触发，不由 resident。
- 本系统**不**与 Keepsake System 直接交互。Keepsake 由 letter `on_delivered_effects.KeepsakeEffect` 触发；resident leave 不直接生成 keepsake（若想"未送出的信" → keepsake 由 letter 的 `on_prereq_missed_effects` 实现，与本系统无关）。
- 本系统**不**与 Trigger / Zone System、Lighting、Audio、Player Controller、Camera、Input 任何 Core 层交互。它是纯数据 + 信号订阅。

## Formulas

Resident Profile 是数据系统，无传统平衡公式，但有 4 个**离散判定/排序规则**必须按公式格式定下来避免实现歧义。

### R1: Leave Trigger Resolution（双轴 leave 判定）

决定某 resident 在某 day_started 是否触发 `recipient_left`：

```
should_leave(resident, current_day, scheduled_leaves) =
    resident.status == present
    AND (
        (resident.leaves_day != -1 AND current_day >= resident.leaves_day)
        OR
        (resident.id in scheduled_leaves AND scheduled_leaves[resident.id] <= current_day)
    )
```

| 变量 | 类型 | 范围 | 描述 |
|---|---|---|---|
| `current_day` | int | 1–25（autumn_total_days） | DayManager 当前日 |
| `resident.status` | enum ResidentStatus | {present, left, deceased, archived} | 当前 status |
| `resident.leaves_day` | int | -1（never）或 1–25 | 静态 schema 字段（calendar 轴） |
| `scheduled_leaves` | Dictionary[StringName → int] | size 0–12 | 运行时缓冲（letter 轴）；key=resident.id, value=target_day |

**Output**: bool。在 `day_started` 时对每位 status=present 居民求值，true 即触发 leave。
**触发轴标记**：当返回 true 时，按以下规则记录 `leave_reason_resolved`：
- 仅 calendar 轴命中（leaves_day 命中且 id 不在 scheduled_leaves）→ `calendar`
- 仅 letter 轴命中（id 在 scheduled_leaves 且 leaves_day 未命中或 leaves_day > scheduled_leaves[id]）→ `by_letter:<letter_id_of_first_trigger>`
- 两轴同帧都命中（同一 current_day 满足两个条件）→ 取**更早**触发的轴：min(leaves_day, scheduled_leaves[id])；并列时 calendar 优先（写作者意图通常更显式）

**Example**:
- resident `old_li`：leaves_day=15, scheduled_leaves[old_li]=12，current_day=12 → should_leave=true，leave_reason_resolved = `by_letter:<...>`（letter 轴更早）
- resident `xiao_fang`：leaves_day=-1, scheduled_leaves 不含她，current_day=20 → should_leave=false（永久居住）

**秋末特例**: 在 `current_day == autumn_total_days` 的 day_ended 之后，所有 status=present 居民转 `archived`，**不再求 R1**（避免"今天才离开明天就归档"零体验）。

### R2: Scheduled Leave Buffer Update（letter_delivered 信号处理）

当 ResidentDataSystem 收到 `letter_delivered(letter_id)` 信号时：

```
for each resident r in all_residents where r.status == present:
    if letter_id in r.leaves_trigger_by_letter:
        day_offset = r.leaves_trigger_by_letter[letter_id]
        target_day = letter.delivered_on_day + day_offset
        if r.id not in scheduled_leaves OR target_day < scheduled_leaves[r.id]:
            scheduled_leaves[r.id] = target_day
```

| 变量 | 类型 | 范围 | 描述 |
|---|---|---|---|
| `letter_id` | StringName | letter 资源 id | 已 delivered 的信件 |
| `letter.delivered_on_day` | int | 1–25 | 该信送达日（letter-data Schema） |
| `r.leaves_trigger_by_letter` | Dictionary[StringName → int] | 0+ 条 | 该居民的 letter→day_offset 字典 |
| `day_offset` | int | ≥ 0 | 送达后第几天触发 |
| `scheduled_leaves` | Dictionary[StringName → int] | runtime 缓冲 | 全局 letter 轴 leave 表 |

**Output**: 写入 scheduled_leaves（idempotent —— 同 letter_id 重复 emit 信号只取首次结果，**且**只在 target_day 比已有更早时更新，确保 R1 取更早轴的语义）。
**Example**: 当 `letter_05` 在 day=10 delivered，`old_li.leaves_trigger_by_letter[letter_05]=3` → scheduled_leaves[old_li] = 13。

### R3: Multi-Resident Same-Frame Leave Order（同帧多 resident leave 排序）

当某 day_started 帧内 R1 对多位 resident 同时返回 true：

```
ordered_leavers = sort(triggered_residents, key = lambda r: r.id, order = lex_asc)
for r in ordered_leavers:
    mark_left(r.id, leave_reason_resolved)
    # 信号顺序：resident_status_changed(r.id, present, left) → recipient_left(r.id)
```

| 变量 | 类型 | 范围 | 描述 |
|---|---|---|---|
| `triggered_residents` | Array[ResidentProfile] | 0–12 条 | 同帧 R1 = true 的居民集合 |
| `r.id` | StringName | resident_id | 字典序仲裁键 |

**Output**: 有序信号序列，N=5 重放结果一致。
**Example**: 同帧 `old_li` 与 `wang_dage` 都触发 → 顺序 `old_li` → `wang_dage`（字典序）；两次 `recipient_left` 信号按此顺序 emit；letter-data 自己的 letter→unreachable 处理也按此顺序进。
**设计理由**: letter-data L3 同款"id 字典序"仲裁原则，确保 SHA-256 重放回归测试可比。

### R4: Profile / Relation Lookup with Fallback

`get_profile(id)` 与 `get_relation(sender_id, recipient_id)` 的查找算法：

```
get_profile(id):
    # Step 1: real-id 优先（与 letter-data § 5c 算法 step 1 同款）
    if id in resident_registry: return resident_registry[id]
    # Step 2: alias 解析
    for r in all_residents:
        if id in r.aliases: return r
    # Step 3: placeholder fallback
    log_warning("Missing resident: " + str(id))
    return PlaceholderResident

get_relation(sender_id, recipient_id):
    for entry in postman_relation_matrix.entries:
        if entry.sender_id == sender_id AND entry.recipient_id == recipient_id:
            return entry
    log_warning("Missing relation: " + sender_id + " → " + recipient_id)
    return PlaceholderRelationEntry
```

| 变量 | 类型 | 范围 | 描述 |
|---|---|---|---|
| `id` | StringName | resident_id 或 alias | 查找键 |
| `resident_registry` | Dictionary[StringName → ResidentProfile] | 12 entries（MVP） | 静态注册表，加载期一次性建表 |
| `postman_relation_matrix.entries` | Array[RelationEntry] | 12 entries（MVP） | 静态稀疏矩阵 |

**Output**: ResidentProfile 或 RelationEntry；缺失时返回 placeholder（不抛错，不崩）。
**复杂度**: get_profile 平均 O(1) Dictionary lookup（alias 路径退化 O(N×alias_count)，N=12 时可接受）；get_relation O(N=12) linear scan。两者都在接口契约表 0.05 ms 内。
**Example**: 旧存档引用 resident id `old_li_v0`，但 v1 schema 把 id 重命名为 `old_li_resident`，aliases=[`old_li_v0`] → get_profile(`old_li_v0`) 通过 step 2 命中 `old_li_resident`。

**设计层注释**：本系统**无**balance 数值公式（无 XP / 等级 / 击杀奖励 / 经济曲线）。R1–R4 全是结构性算法，输出由输入唯一决定，确定性 100%，N=5 SHA-256 重放可验。

## Edge Cases

按格式：**If [条件]：[确切处理]。[如非显然，附理由]**

### A. Leave 双轴冲突 / 时序边界

- **If 同一 resident 的 leaves_day=10 与 scheduled_leaves[id]=10（两轴同帧并列）**：按 R1 触发轴标记，**calendar 优先**记为 `calendar`（写作者意图通常更显式）。**理由**：写作者填了 leaves_day 是主观选择；scheduled_leaves 是 letter 副作用，应当不抢戏。
- **If letter 轴触发的 target_day 落在已 `archived` 状态之后（玩家在秋末读旧档导致 scheduled_leaves 含过期 target_day）**：该 scheduled_leaves entry 在加载期静默丢弃，resident 状态保持 `archived` 不变，**不**触发 `recipient_left`、**不**发任何 status 信号（已过秋末归档窗口）。**理由**：archived 是终态；玩家在 Journal Book 看 resident 仍为 archived 即正常，不需要补录"今天才离开"语义。
- **If 同帧 R1 对 12 位居民全部返回 true（极端写作者把全部 leaves_day=1）**：按 R3 字典序触发 12 次 `recipient_left`。letter-data 同帧收到 12 个信号 → 自身按 letter id 字典序处理 unreachable 转移。性能预算：12×0.1ms = 1.2ms，单帧可承受（远低于 16.6ms 帧预算）。**理由**：极端情形不阻塞 / 不掉帧。
- **If `recipient_left` 信号 emit 但 letter-data 监听器抛错（编辑器期未捕获的 bug）**：dev build 中断；release build push_error 但**不中止 day_tick**——其他系统的 leave handler 继续执行。**理由**：单点故障不应让一整天的 day_started 全部失败。

### B. 数据 / Schema 错误

- **If 两个 ResidentProfile 拥有相同 id（writer 复制粘贴出错）**：editor 启动时检测，**拒绝加载**，明确报错给写作者（与 letter-data § 7 同形 L12 lint）。
- **If aliases 数组中出现与另一 resident 的 id 或 aliases 冲突**：editor **拒绝加载**，错误信息列出冲突 (alias, resident_a, resident_b)（与 letter-data § 5c step 4 同形）。
- **If ResidentProfile 缺强制字段（subtext_about_them_key 空 / writer_voice_note_key < 30 字 / leave_reason_key 该填未填）**：editor lint L2/L3/L4 标记 not-buildable（与 § Core Rules L9 同形）。
- **If ResidentRelationLink.target_resident_id 不存在**：editor lint L8 not-buildable。
- **If leaves_trigger_by_letter 引用不存在的 letter_id 或 day_offset < 0**：editor lint L10/L11 not-buildable。
- **If `home_location` 引用不存在的 LocationID enum 值**：editor 拒绝构建（StringName/enum 不可被 placeholder 化）；不在 lint 表是因为 Godot 编译期就拒绝赋值非法 enum，是引擎兜底层。

### C. 关系矩阵边界

- **If PostmanRelationMatrix 完全为空（写作者从未填）**：editor lint L5 警告（不阻 buildable），但所有 letter 引用 `postman_relationship_note_key` 都会被 letter-data 自己的校验拒绝构建 → 实际效果等价 not-buildable。**理由**：letter-data 是硬约束源，本系统让 lint 走 warning 是为了允许"先建居民后建关系"的写作工作流。
- **If 某 letter `sender_id != "the_postman"`（写作者笔误写其他 id）**：letter-data 的 `sender_id` 字段引用必须命中本系统 resident_registry 或 postman_registry。MVP 单邮差，仅 `the_postman` 在 postman_registry。若 letter sender 引用了一个 resident id（如 `old_li`）→ 通过居民注册表命中合法 ResidentProfile，但 letter "邮差是 the_postman" 的语义被破坏。**当前处理**：letter-data 编辑器期不分 sender 类型，不拒绝该构建；resident-profile 在 get_postman(sender_id) 接口约定只接受 `the_postman` —— 若 caller 传居民 id，return PlaceholderResident 并 push_warning。**这是已知 schema 弱点**（letter sender 字段未硬区分 postman vs resident）；记为 Open Question Q-RP1。
- **If 同一 resident 的 family_relations 包含自我引用（target_resident_id == self.id）**：editor lint **拒绝**（无意义并触发递归读取风险）。
- **If family_relations 之间出现明显结构性单向缺失（A 写 B 是 spouse 但 B 未声明 A）**：lint L9 warning，写作者必须 ack。**理由**：结构性关系不双向是合法叙事选择（"A 暗恋 B 但 B 不知道"），不能强制；但绝大多数情况是写作者忘记，给警告。

### D. Save / Load 边界（与 save-load Rule 6 / 8.4 / 10.3 跨锁）

- **If 存档引用的 resident id 在当前资源集中找不到（开发期 resident 被删）**：deserialize 把该条目隔离到 `_orphans` 桶（与 letter-data § 5c step 3 同形），返回 `orphan_count` 让 save-load Rule 6 决定 orphan overflow modal。**`_orphans` 不参与 R1 / R2 / 信号 / status 转移**。
- **If 存档的 scheduled_leaves 含已删除 resident id**：同上，进 `_orphans`。
- **If 存档的 scheduled_leaves 含已删除 letter id（letter_id 已不在 letter-data 资源集中）**：本系统**不**校验 letter_id 存在性——letter-data 自己的 orphan 协议会处理 letter 侧；本侧 scheduled_leaves 保留 target_day，next day_started 时若该 resident 仍存在则正常触发 leave，`leave_reason_resolved.by_letter` 字段保留旧 letter_id（玩家在 Journal Book 看到的可能是"老李因为某封我不再记得的信走了"——这是 graceful degradation，不是 bug）。
- **If 存档 schema version > CURRENT_VERSION**：deserialize 拒绝加载（与双锚点协议同款，由 save-load Rule 5 layered recovery 路由）。
- **If 存档 schema version < MIN_SUPPORTED_VERSION**：deserialize 拒绝加载，玩家选 [开始新游戏 + quarantine 旧档] 或 [取消]。

### E. 运行时数据腐烂 / 引擎边界

- **If 静态资源（ResidentProfile / PostmanRelationMatrix）在游戏运行中被外部脚本/插件意外修改**：本系统不实时检测；只在 `reload_resources()` 调用时（dev-only F5）才重读。**理由**：静态资源运行时只读契约（§ Core Rules R7 API），外部修改属 dev 行为，release build 不该触发。
- **If 热重载（reload_resources）发生在某 resident 正被 Letter Delivery 对话场景使用中**：当前显示的字段值**保持原样**（已读入对话场景内存）。下次 get_profile() 才看到新值。**理由**：与 letter-data § Edge Cases L432 同形——阅读中跳变破坏沉浸。
- **If get_profile() / get_relation() 接口被调用频率 > 1000 次/帧（极端情形）**：性能仍可接受（O(1) + O(12) linear），但建议 caller 缓存 reference 而非每帧重查。**这是非硬约束的优化建议**，记入 Section G Tuning。

### F. 跨 GDD 握手失败

- **If time-calendar 未注册 `season_ended` 信号或时序契约破坏**：本系统的"秋末归档"行为不触发，所有 resident 卡在最后状态。**降级行为**：本系统提供一个 dev-only fallback `force_archive_all()` 给 godot-specialist 在 testbed 中手动触发；release build 由 time-calendar 自己的 AC 保证不会破坏契约。
- **If letter-data `letter_delivered` 信号未发或 payload 不含 letter_id**：scheduled_leaves 永远不更新，letter 轴 leave 永不触发。**降级**：calendar 轴 leave 仍正常工作；玩家只是看不到"信件触发居民离开"分支。**这是单向降级**（不影响 calendar 轴）。

### G. 写作者 / 内容边界

- **If 写作者把 12 位居民全部 leaves_day=-1（无人离开）**：游戏合法运行，但 Pillar 1 「镇子越来越空」的情感弧线不发生。**不阻断 buildable**；记为软警告"全无 leaves_day 配置 — 确认是否要让全部 resident 留到秋末"。
- **If 写作者把 leaves_day=1（首日就走）**：合法但破坏 Pillar 2 「完整的人」——首日就走的人玩家来不及认识。**不阻断**；记入 narrative-director phase 的写作 checklist（"leaves_day < 5 慎用"）。
- **If 某 resident 没有任何 letter 把它列为 sender 或 recipient（孤立居民）**：合法（路过路上的"邻居"），但该居民永远不会被 letter 系统触达。Path Events / Route Planning 仍读它的 home_location 用于"路过她家"等微叙事。**不阻断**；narrative-director phase 应回顾。

## Dependencies

### 上游依赖（This system depends on）

| System | 关系 | 性质 | 软/硬 |
|---|---|---|---|
| **Time & Calendar（时间与日历）** | This → 上游 | 订阅 `day_started` / `day_ended` / `season_ended` 信号；R1 leave 判定以 current_day 为输入；秋末归档由 season_ended 触发。priority **NORMAL=100**（ADR-0001 Feature tier listener）。 | **Hard** — 没有日历，leave 永不触发，整个系统失活 |
| **Save / Load（存档系统）** | This → 上游 | 序列化 ResidentProfileSaveData（per_resident_state + scheduled_leaves）；调用方为 SaveSystem。预算 P95 + 2σ ≤ 0.3 ms（ADR-0001 D-1）。 | **Hard** — 没有 SaveSystem，所有进度丢失（含 scheduled_leaves 缓冲） |
| **Scene Management（场景管理）** | This → 上游 | `home_location` 字段类型 LocationID enum 直接引用 scene-management D2 锁定的 enum 集合；本系统不调用 SceneManager API，仅引用其 enum 值集。 | **Soft** — 静态 enum 引用；运行时 scene-management 缺失不影响 resident-profile 数据加载（但 Route Planning / Path Events 等下游会失能） |
| **Letter Data（信件数据）** | This → 上游（信号订阅） | 订阅 `letter_delivered(letter_id)` 信号驱动 R2 scheduled_leaves 更新（letter 轴 leave）。 | **Soft** — 没有 letter-data 信号源，letter 轴 leave 不工作；calendar 轴 leave 仍正常 |

> **注**：systems-index 把 Resident Profile 标为"无上游依赖"——那是从**纯叙事数据**视角看（与 Letter Data 并列叙事根）。从**运行时**视角，本系统订阅 Time & Calendar 信号、使用 Save/Load 框架、引用 Scene Management enum、订阅 Letter Data 信号，因此存在四条软/硬依赖。两种视角都对：schema 设计可独立完成（letter-data 已可在没有 resident-profile GDD 的前提下 APPROVED），但实现时必须协调四个上游。

### 下游依赖（This system is depended on by）

| System | 关系 | 性质 | 软/硬 |
|---|---|---|---|
| **Letter Data（信件数据）** | 下游 → This | letter `sender_id` / `recipient_id` 命中检查 + `postman_relationship_note_key` 引用 PostmanRelationMatrix；订阅 `recipient_left` 触发 letter→unreachable | Hard |
| **Route Planning（路线规划）** | 下游 → This | 读 home_location 决定每日规划候选 + status 过滤已 left 居民 | Hard |
| **Letter Delivery & Dialogue（递信对话）** | 下游 → This | 读 display_name_key / home_location / 关系矩阵 / writer_voice_note_key 拉起对话场景 | Hard |
| **Inner Monologue（内心独白）** | 下游 → This | 读全部 AI 燃料字段 + 关系矩阵 + family_relations + leave_reason_key 生成晚日志 | Hard |
| **Path Events（路径微叙事）** | 下游 → This | 读 home_location + status + theme_tags 决定路上微叙事 | Hard |
| **Route Map UI（路线地图）** | 下游 → This | 读 display_name_key + home_location + status 在地图上标点 | Hard |
| **Journal Book UI（家中信件档案）** | 下游 → This | 读 AI 燃料 + 关系矩阵 + family_relations + status 渲染居民详情页 | Hard |
| **Keepsake System** | 下游 → This | （间接）通过 letter 携带 KeepsakeEffect 触发；本系统不被 Keepsake 直读 | Soft / 无直接耦合 |

### 接口边界（Interface Contracts）

详见 § Detailed Design § Interactions with Other Systems 接口契约总表。要点回顾：

- ResidentDataSystem 是**事件发布者**：发出 `resident_status_changed` 主信号 + `recipient_left` / `recipient_archived` 派生便利信号
- ResidentDataSystem 是**状态独占写者**：下游通过 mutation API 请求修改（MVP 阶段 mutation API 仅 dev-only / 内部 day_tick 使用），不直接改 Resource
- 静态 schema 资源**只读**：下游通过 `get_profile()` / `get_relation()` / `get_postman()` / `get_family_relations()` 访问；禁止直接 ResourceLoader load

### 双向一致性提醒

本 GDD 完成后，每个下游 GDD 必须在它自己的 Dependencies 节中列出 "depends on Resident Profile System"，并在 `/consistency-check` 时验证。letter-data 已 APPROVED——其 § Dependencies L448-449 已声明本系统为软依赖（含关系矩阵契约），双向一致 ✓。

### 不依赖的边界（Explicit non-dependencies）

为防止后续被错误地塞职责，明确**本系统不负责**：

- 居民**对话内容 / 对白脚本** —— 是 Letter Delivery & Dialogue + 写作团队的职责
- 居民**视觉外观 / 立绘 / 开门动画** —— 由 Letter Delivery 或 Resident Visuals（未来 GDD，本 MVP 不写）承担
- 居民**实时位置 / 日程模拟 / AI behaviour** —— 不做（反 fantasy 边界，见 Section B）
- **路线规划 / 路径优先级** —— 属 Route Planning
- **天气视觉/音效** —— 属 Weather & Season
- **AI 草稿生成本身** —— 属 Inner Monologue System；本系统只**提供**元数据燃料
- **家中纪念物件的视觉/位置** —— 属 Keepsake System；本系统不直接触发 keepsake

## Tuning Knobs

| 参数 | 当前值 | 安全范围 | 升高的影响 | 降低的影响 |
|---|---|---|---|---|
| `mvp_resident_count` | 12 | 8–18 | 内容产能压力↑（每位居民需 ≥3 字段 prose + 关系矩阵条目 + AI 燃料）；Pillar 2 完整侧写难维持 | 镇子感空，弧线张力下降；< 8 时"邻里恩情" tag 难承载 |
| `subtext_about_them_min_chars` | 40 | 30–60 | 写作者负担↑，但 AI 燃料更稳；> 60 易被写成水文 | < 30 时 AI 草拟塌缩成复读 letter 正文（呼应 letter-data § 7 prose 燃料保底） |
| `writer_voice_note_min_chars` | 30 | 20–60 | 同上 | 同上 |
| `leave_reason_min_chars` | 25 | 20–60 | 离开剧情更厚 | < 20 时 Inner Monologue 收尾文案空 |
| `relation_note_min_chars` | 30 | 20–60 | 关系矩阵质量上升；写作负担↑ | < 20 时邮差视角 AI 燃料退化（letter-data L80 硬契约下限） |
| `family_relations_max_per_resident` | 8 | 3–15 | 上限放宽允许复杂家族；UI 渲染 Journal Book 详情页压力↑ | < 3 时小家庭关系无法表达 |
| `placeholder_fallback_warn_in_release` | false | bool | true = release 玩家看到 dev warning（不推荐） | false（推荐）= 仅写日志 |
| `serialize_p95_budget_ms` | **0.3** | **0.2–0.5（受 ADR-0001 锁）** | > 0.3 ms → 违反 ADR-0001 V-2，**禁止此动作**；必须走 ADR-0001a 调分层比例 | < 0.3 ms 留余裕，但实测能否到要 perf test 验证 |
| `mark_left_signal_emit_budget_ms` | 0.1 | 0.05–0.5 | 单 resident leave 信号延迟，下游响应迟钝 | < 0.05 ms 可能不稳，依赖 GDScript signal 实现 |
| `orphan_warning_threshold` | 50 | 10–200 | 与 save-load `orphan_save_threshold` 同款；放宽容忍 | 严格，dev 期开 |

### 互相影响的旋钮提示

- `mvp_resident_count` ↔ `relation_note_min_chars`：居民越多，关系矩阵条目越多（12 居民 × 1 邮差 = 12 条；若未来多邮差 N×12）；每条 ≥30 字。两者同时升高时写作产能压力非线性增长。
- `serialize_p95_budget_ms` ↔ `mvp_resident_count` ↔ `family_relations_max_per_resident`：三者共同决定 0.3 ms serialize 是否能装下。当前估算 12 居民 × 4 runtime 字段 + 12 scheduled_leaves = ~50 字段写入 ≈ 0.05 ms（5× 余裕）；若居民数升 18 + max_relations 升 15 → ~150 字段 ≈ 0.15 ms（仍可），但任何升高都必须重跑 perf test（Section H AC）。
- `subtext_*_min_chars` 系列 ↔ AI 草稿质量：四个 prose 字段下限同时升高时 Inner Monologue AI 提示词燃料密度上升，但写作迭代成本同步↑。建议作为 narrative-director phase 写作 checklist 的总配额，而非单独调每个。

### 受控字典（不应随便改）

以下"旋钮"虽然技术上可调，但调整会**改变游戏底色**或**破坏跨 GDD 锁**，**不是**普通运行时调参，需走 `/architecture-decision` + `/propagate-design-change`：

- `ResidentStatus` enum 集合（present / left / deceased / archived） —— 改动会破坏 4 处下游对 status 字段的开关分支（letter-data unreachable_reason 子集、Inner Monologue 文案分支、Path Events 门口装饰、Route Planning 候选过滤）
- `ResidentRelationLink.kind` enum 集合（11 值：parent / child / sibling / spouse / former_lover / friend / neighbor / owes / owed_by / estranged / unknown） —— 改动会让所有已写居民的 family_relations 字段被迫迁移
- `RelationEntry.relationship_tone` enum 集合（6 值，复用 letter-data postman_relationship_to_recipient） —— **与 letter-data 同锁**，必须同步改
- `LocationID` enum 集合（scene-management D2 锁） —— 不在本系统调整范围，引用即受锁

## Visual/Audio Requirements

**N/A** —— 本系统是纯数据 schema，无可视化输出。视觉/音效需求由消费它的下游系统各自的 GDD 承担：

- **Letter Delivery & Dialogue** —— 居民开门视觉、对话场景中居民立绘 / 表情、对白音效
- **Path Events** —— 居民"门上挂纸 / 锁了门 / 院子里没人" 等离开后的视觉变化、环境音变化
- **Route Map UI** —— 居民标记图标、status 视觉差异（present 实心 / left 灰色 / archived 描边）
- **Journal Book UI** —— 居民详情页排版、肖像 / 占位图、family_relations 可视化（树/网）
- **Inner Monologue** —— 居民出现在晚日志文本中的排版（如人名加重、关系矩阵 note 内嵌）

> 📌 Resident Profile 不需要 `/asset-spec`。下游 GDD 完成后，对每个下游系统独立运行 `/asset-spec`。

## UI Requirements

**N/A** —— 本系统不渲染 UI。Resident 数据在玩家界面的呈现由消费者各自的 UX spec 与 GDD 定义：

- **Route Map UI** —— 居民标记位置 / status 视觉、route_hint_zone 区域揭示
- **Journal Book UI** —— 居民详情页（display_name / 肖像 / subtext / 关系矩阵 note / family_relations / 已知 letters / status）
- **Letter Delivery 对话场景** —— 居民身份卡 / writer_voice 表演 hint 视觉化（可选）
- **Settings 调试面板**（dev-only） —— 列出全部居民 + 强制 mark_left 按钮（不进 release）

> 📌 **UX Flag**：当 Journal Book UI 或 Route Map UI 进入 Pre-Production 阶段，先运行 `/ux-design` 为它创建 UX spec，再写 epic/stories。Resident Profile 本身不需要 UX spec。

## Cross-References

| This Document References | Target GDD | Specific Element Referenced | Nature |
|---|---|---|---|
| `day_started` / `day_ended` / `season_ended` 信号（R1 求值 + 秋末归档触发） | `design/gdd/time-calendar.md`（Approved） | DayManager 信号触发时机 + ListenerPriority NORMAL=100 | State trigger |
| 存档序列化所有 runtime state 字段 + scheduled_leaves | `design/gdd/save-load.md`（Approved） | Rule 7 typed sub-Resource schema + Rule 6 orphan_count 协议 + Rule 8.4 hot reload 分层 + Rule 10.3 new game quarantine | Data dependency |
| `home_location` LocationID enum 引用 | `design/gdd/scene-management.md`（Approved） | scene-management D2 锁定的 LocationID enum 集 | Schema dependency |
| `letter_delivered(letter_id)` 信号订阅 + `recipient_left` 信号 emit | `design/gdd/letter-data-system.md`（Approved） | letter-data 状态机 transition L249-251 + Edge Case L426 + § Dependencies L448 (sender×recipient 矩阵契约) + AC L634 | Bidirectional signal contract |
| ADR-0001 Feature tier serialize ≤ 0.3 ms 预算 + V-2 测试规约 | `docs/architecture/adr-0001-save-load-end-to-end-budget.md`（Proposed） | D-1 (分层预算) + D-3 (P95+2σ) + V-2 (perf test harness 规范) | Architecture lock |

**反向（下游引用本 GDD）**：将由对应下游 GDD 在它们各自的 Cross-References 节中声明。`/review-all-gdds` 的 Phase 2c 会校验这种双向一致性。letter-data 已在其 § Cross-References L551-552 引用本 GDD 的 sender×recipient 矩阵契约 ✓。

## Acceptance Criteria

### Schema & Storage

- **GIVEN** 一个 `ResidentProfile`，id=`old_li`，**WHEN** 系统加载它，**THEN** display_name_key / subtext_about_them_key / writer_voice_note_key 等 i18n key 字段从 `content/i18n/residents_zh.po` 解析（**不**从 .tres）
- **GIVEN** 两个 `ResidentProfile` 文件拥有相同 `id`，**WHEN** editor 启动，**THEN** 加载被拒绝并显示 duplicate-id 错误（lint L12）
- **GIVEN** ResidentProfile L 的 subtext_about_them_key 解析文本字数 < 40，**WHEN** editor 校验运行，**THEN** L 标记为 not-buildable，错误信息 "subtext_about_them_key below 40-char minimum (current: N)"（lint L2）
- **GIVEN** ResidentProfile L 的 writer_voice_note_key 解析文本字数 < 30，**WHEN** editor 校验，**THEN** L 标记 not-buildable（lint L3）
- **GIVEN** ResidentProfile L 的 leaves_day != -1 且 leave_reason_key 字数 < 25，**WHEN** editor 校验，**THEN** L 标记 not-buildable（lint L4）
- **GIVEN** 某 `ResidentProfile.version=0`、MIN_SUPPORTED_VERSION=1，**WHEN** ResidentDataSystem 启动加载，**THEN** dev build 加载断言失败中止；release build 写 error log 并将 L 隔离到 `_orphans` 桶
- **GIVEN** 居民总数 > 12，**WHEN** editor 校验，**THEN** lint L1 输出 warning（不阻 buildable，但 narrative-director 必须 ack）

### State Machine

- **GIVEN** resident R.status=present，R.leaves_day=10，scheduled_leaves 不含 R，**WHEN** day_started 在 day=10 触发，**THEN** R.status → left, leave_reason_resolved=`calendar`, `resident_status_changed(R.id, present, left)` 信号触发恰好一次，**且**早于 `recipient_left(R.id)` 信号
- **GIVEN** R.status=present，R.leaves_day=-1，scheduled_leaves[R.id]=10（letter 轴），**WHEN** day_started 在 day=10 触发，**THEN** R.status → left, leave_reason_resolved=`by_letter:<letter_id>`, recipient_left 触发恰好一次
- **GIVEN** R.status=present，R.leaves_day=10，scheduled_leaves[R.id]=8，**WHEN** day_started 在 day=8 触发，**THEN** R.status → left, leave_reason_resolved=`by_letter:<letter_id>`（letter 轴更早）；day=10 不再二次触发（idempotency guard）
- **GIVEN** R.status=present，R.leaves_day=10，scheduled_leaves[R.id]=10（同帧并列），**WHEN** day_started 在 day=10 触发，**THEN** R.status → left, leave_reason_resolved=`calendar`（calendar 优先），recipient_left 触发恰好一次
- **GIVEN** R.status=left，**WHEN** 任何系统试图调 mark_left(R.id) 或 day_tick 重新评估 R，**THEN** 该转移被静默丢弃并写 debug log，状态保持 `left`，**不**重复 emit `recipient_left`
- **GIVEN** day=`autumn_total_days` 的 day_ended 之后 season_ended 触发，存在 R.status=present，**WHEN** ResidentDataSystem 处理 season_ended 信号，**THEN** R.status → archived，`recipient_archived(R.id)` 触发恰好一次，且**不**触发 recipient_left（archived 直接从任何状态进，跳过 left）
- **GIVEN** 同帧多 resident（R_a, R_b, R_c）按 R3 公式都返回 true，按字典序为 R_c < R_a < R_b，**WHEN** day_started 处理 leave 批量，**THEN** mark_left 调用顺序与信号 emit 顺序严格为 R_c → R_a → R_b
- **GIVEN** day=N 的帧序，**WHEN** ResidentDataSystem 处理 day_started，**THEN** 帧内执行严格在 LetterDataSystem.day_tick (HIGHEST=0) 之后、玩家输入启用之前；priority NORMAL=100 注册到 DayManager

### Formulas (R1-R4)

- **GIVEN** R.leaves_day=15，scheduled_leaves[R.id]=12，current_day=12，**WHEN** R1 求值，**THEN** 返回 true，leave_reason_resolved=`by_letter`（letter 轴 12 < 15）
- **GIVEN** R.leaves_day=10，scheduled_leaves 不含 R，current_day=11，**WHEN** R1 求值，**THEN** 返回 true，leave_reason_resolved=`calendar`
- **GIVEN** R.leaves_day=-1, scheduled_leaves 不含 R, current_day=25，**WHEN** R1 求值，**THEN** 返回 false（永久居住）
- **GIVEN** R.status=left，**WHEN** R1 求值，**THEN** 返回 false（status guard）
- **GIVEN** letter L delivered_on_day=10，R.leaves_trigger_by_letter[L.id]=3，scheduled_leaves 之前不含 R，**WHEN** ResidentDataSystem 收 letter_delivered(L.id) 处理 R2，**THEN** scheduled_leaves[R.id] = 13
- **GIVEN** scheduled_leaves[R.id] 已 = 15，letter L 触发 day_offset=3，delivered_on_day=10 → target_day=13，**WHEN** R2 比较，**THEN** scheduled_leaves[R.id] 更新为 13（取更早），不保留 15
- **GIVEN** scheduled_leaves[R.id] 已 = 13，letter L' 触发 day_offset=5，delivered_on_day=10 → target_day=15，**WHEN** R2 比较，**THEN** scheduled_leaves[R.id] 保持 13（不更新，因 15 > 13）
- **GIVEN** 同帧 R_a, R_b, R_c（id 字典序 alpha, beta, gamma）三位居民 R1 公式都返回 true，**WHEN** R3 排序，**THEN** mark_left 顺序严格 alpha → beta → gamma；recipient_left 信号 emit 顺序严格相同；N=5 重放 SHA-256 一致
- **GIVEN** get_profile("unknown_resident_id") 调用，资源集中无匹配 id 也无 alias 命中，**WHEN** R4 fallback 路径触发，**THEN** 返回 PlaceholderResident，push_warning 一次（dev build），release build 仅 log
- **GIVEN** ResidentProfile R 重命名 id 从 `old_li_v0` 到 `old_li_resident`，aliases=[`old_li_v0`]，**WHEN** get_profile(`old_li_v0`) 调用，**THEN** R4 step 2 命中 aliases 返回 R 实例

### Interactions（跨系统）

- **GIVEN** letter L delivered，L.recipient.id=R，R.status=present，**WHEN** letter-data 发 letter_delivered(L.id)，**THEN** ResidentDataSystem.R2 处理（如 R.leaves_trigger_by_letter 含 L.id 则更新 scheduled_leaves；否则无副作用）
- **GIVEN** R.status=present 转 left，**WHEN** ResidentDataSystem 发 recipient_left(R.id)，**THEN** letter-data 收到信号后扫所有 letter，把 status ∈ {locked, available_at_office, in_postman_bag} 且 recipient_id == R 的 letter 转 unreachable, unreachable_reason=`recipient_left`, on_prereq_missed_effects **不**触发（letter-data Edge Case L426 锁）
- **GIVEN** Inner Monologue 订阅 day_ended，当夜涉及 R 的 letter 已 delivered，**WHEN** day_ended 触发，**THEN** Inner Monologue 调 ResidentDataSystem.get_profile(R.id) + get_relation(the_postman, R.id) + get_family_relations(R.id) 拉取 AI 燃料 → 单次 ≤ 0.15 ms（3 次 0.05 ms 接口契约）
- **GIVEN** Route Planning 在 day_started 后构建当日候选，**WHEN** 调 get_profile(rid) 过滤 status==present，**THEN** 已 left 的居民不进候选；性能 12 居民 × 0.05 ms = 0.6 ms 全扫
- **GIVEN** dev build 中下游系统直接通过 ResourceLoader load 某 ResidentProfile.tres 绕过 get_profile API，**WHEN** ResidentDataSystem 检测（gdscript-specialist 在 code review 阶段 grep 强制），**THEN** dev build CI fail；release 不可能（编译期已禁）

### Save / Load Serialization（与 ADR-0001 + save-load Rule 6 / 8.4 / 10.3 跨锁）

- **GIVEN** 系统加载 12 居民（MVP 全量）+ scheduled_leaves 含 0–12 entries，运行于 **Steam Deck (LCD, AMD Custom APU 0405, 16GB LPDDR5)** 基准机型，测试 harness 位于 `tests/perf/resident_profile_serialize_test.gd`，**WHEN** `ResidentDataSystem.serialize()` 被调用，**重复 ≥200 次**，**THEN** **主线程同步 P95 + 2σ ≤ 0.3 ms**（ADR-0001 D-1 / D-3 / V-2 锁，CI baseline +20% 回归阈值；样本量 ≥200 由 ADR-0001 V-2 锁；baseline.json 第一次接入时建 baseline）
- **GIVEN** 上述 perf test 实测超 0.3 ms，**WHEN** CI 运行，**THEN** PR 被卡，**禁止**通过提高 0.3 ms 阈值绕过；必须走 ADR-0001a 重新评估分层比例
- **GIVEN** 存档 ResidentProfileSaveData.version > CURRENT_VERSION (=1)，**WHEN** deserialize 运行，**THEN** 拒绝加载并由 save-load Rule 5 layered recovery 路由
- **GIVEN** 存档 ResidentProfileSaveData.version < MIN_SUPPORTED_VERSION (=1)，**WHEN** deserialize 运行，**THEN** 拒绝加载，玩家选 quarantine + 新游戏
- **GIVEN** 存档 per_resident_state 含 5 个引用了已删除 resident_id 的条目，orphan_warning_threshold=50，**WHEN** deserialize 运行，**THEN** 5 条进 `_orphans` 桶，return orphan_count=5（≤ 50 阈值）；save-load Rule 6 不弹 modal
- **GIVEN** 存档 per_resident_state 含 60 个孤儿引用，**WHEN** deserialize 返回 orphan_count=60，**THEN** save-load Rule 6 触发 orphan overflow modal
- **GIVEN** 存档 scheduled_leaves 含已删除 resident_id (R)，**WHEN** deserialize，**THEN** 该 entry 丢入 `_orphans`（与 per_resident_state 同处理），不参与后续 R1 求值
- **GIVEN** 存档 scheduled_leaves 含已删除 letter_id（letter resource 已不存在），但 resident 还在，**WHEN** deserialize 处理，**THEN** scheduled_leaves[R.id] 保留 target_day；下次 day_started 若 R.status==present 且 target_day ≤ current_day → 正常触发 leave，leave_reason_resolved 字段保留旧 letter_id（graceful degradation；Section E 跨锁）
- **GIVEN** dev-only F5 `reload_resources()` 被触发，**WHEN** 重读静态资源（ResidentRegistry / PostmanProfile / RelationMatrix），**THEN** runtime per_resident_state + scheduled_leaves **保持原值不重置**（save-load Rule 8.4 跨锁）
- **GIVEN** 玩家从主菜单选 [开始新游戏]，**WHEN** ResidentDataSystem.reset_to_initial() 被 save-load 调用，**THEN** per_resident_state 全部 status=present，scheduled_leaves 清空，leave_reason_resolved 全 none（save-load Rule 10.3 跨锁）

### Authoring Discipline

- **GIVEN** PostmanRelationMatrix 缺某对 (the_postman, R.id) entry，**WHEN** editor 校验，**THEN** lint L5 warning（不阻 buildable）；letter 引用该对的 postman_relationship_note_key 时被 letter-data 自己拒绝构建
- **GIVEN** PostmanRelationMatrix 同对 (sender_id, recipient_id) 有两条 entry，**WHEN** editor 校验，**THEN** lint L6 not-buildable
- **GIVEN** ResidentRelationLink.target_resident_id 不存在，**WHEN** editor 校验，**THEN** lint L8 not-buildable
- **GIVEN** R 的 family_relations 含 spouse target=B，B 的 family_relations 不含 spouse target=R，**WHEN** editor 校验，**THEN** lint L9 warning（写作者 ack 即可 build）
- **GIVEN** R.leaves_trigger_by_letter 引用不存在的 letter_id，**WHEN** editor 校验，**THEN** lint L10 not-buildable
- **GIVEN** R.leaves_trigger_by_letter 任一 day_offset < 0，**WHEN** editor 校验，**THEN** lint L11 not-buildable
- **GIVEN** R.aliases 含与另一 resident 的 id 或 aliases 冲突的 StringName，**WHEN** editor 校验，**THEN** lint L13 not-buildable
- **GIVEN** AI 提示词模板组装运行，**WHEN** Inner Monologue 把 ResidentProfile 注入提示词，**THEN** 最终提示词字符串**不包含**任何 ResidentStatus / RelationLink.kind / relationship_tone 等英文 enum id 字面量；所有 enum 都已语义化为中文片段（与 letter-data § 7 同款单元测试断言）

### Determinism / Reproducibility

- **GIVEN** 同一组玩家操作序列（拾取、对话、存档、加载）+ 同一份 resident + letter 资源集，**WHEN** 重复执行 **N=5 次**，**THEN** 每次得到相同的 status 流转序列、相同的 recipient_left 信号 emit 顺序、相同的 scheduled_leaves 状态。**测试方式**：序列化每次执行后的元组 `(per_resident_state, scheduled_leaves, ordered_signal_emission_log)` 求 SHA-256，5 次哈希必须**完全相同**（与 letter-data Determinism AC 同款）
- **GIVEN** 当日两位 resident 同帧 R1 都触发 true，id 字典序 R_alpha < R_beta，**WHEN** R3 排序运行，**THEN** mark_left + 信号 emit 顺序严格 alpha → beta；N=5 重放结果一致

### Residual Read-Only Compatibility（与 time-calendar Rule 6 跨锁）

- **GIVEN** time-calendar `Season.residual` 子态激活（saved.is_residual=true 加载 OR 玩家点 [走进余烬]），**WHEN** 任何下游尝试调 ResidentDataSystem 写 API（mark_left / R1 求值 / R2 处理 / status 转移），**THEN** 全部进入 **read-only 拒绝模式**——ResidentDataSystem 检测 `DayManager.current_season_state == residual` 后拒绝任何 mutation 并 log 告警；resident status 保持 season_ended carve-out frozen 结果；**只读 API**（get_profile / get_relation / get_family_relations / get_postman）正常工作。**理由**：与 letter-data § AC L650 同形契约镜像——residual 是"凭吊"而非"延续"，resident-profile 必须自带写保护

### Performance / Non-Functional（其余接口契约）

- **GIVEN** get_profile(id) 调用，命中 resident_registry，**WHEN** 重复 ≥1000 次，**THEN** P95 ≤ 0.05 ms（Dictionary lookup）
- **GIVEN** get_relation(sender_id, recipient_id) 调用，**WHEN** 重复 ≥1000 次（每次扫 12 条 entries），**THEN** P95 ≤ 0.05 ms（Array linear scan O(N=12)）
- **GIVEN** mark_left(R.id, reason) 调用，含 status 转移 + 双信号 emit，**WHEN** 重复 ≥200 次，**THEN** P95 ≤ 0.1 ms

## Open Questions

| 问题 | Owner | Deadline | 当前判断 |
|---|---|---|---|
| **Q-RP1**: letter-data `sender_id` 字段未硬区分 postman vs resident（写作者笔误把居民 id 当邮差 id 时编辑器不拒绝）。需要在 letter-data 增加 sender 类型 lint，或在 resident-profile get_postman() 接口加强校验，或两侧都加。 | game-designer + letter-data 同步 | resident-profile APPROVED 后立即同步 letter-data 评审 | 当前倾向：在 resident-profile get_postman() 上加严格校验 + letter-data 编辑器 lint 检测 sender_id 是否在 postman_registry。两侧都修，零侵入 letter-data 已 APPROVED 状态（属于增强而非破坏） |
| **Q-RP2**: 居民"实时位置 / 日程模拟"反 fantasy 边界（Section B）能否完全坚持到 Letter Delivery & Dialogue 完工？该 GDD 可能发现对话场景需要"今天下午老李在镇口" 这种空间叙事 hint，迫使 resident 加 schedule 字段。 | narrative-director + game-designer | Letter Delivery & Dialogue GDD 评审时 | 当前坚持反 fantasy 边界；若 Letter Delivery 需要 spatial schedule，建议作为 Letter Delivery 自己的 schema 字段，不污染 ResidentProfile |
| **Q-RP3**: NG+ 是否会重设全部 resident state（status / scheduled_leaves）？影响 reset_to_initial() 的语义边界。 | game-designer | NG+ MVP 决策时（MVP 不含 NG+，至少 Pre-Production 后期） | 当前判断：NG+ 走完整 reset_to_initial()；保留 schema 的 aliases 兼容旧档名；NG+ 不在 MVP scope |
| **Q-RP4**: 居民可有的 `theme_tags` 个数下限是否 ≥1（与 letter-data § 3 同款）还是允许 0？目前 schema 写"0–3"允许 0；narrative-director 应回顾。 | narrative-director | 全部 GDD 完成后 narrative pass | 当前 0–3：允许"没有强主题色"的"路人居民"；narrative pass 时可能改为 ≥1 |
| **Q-RP5**: `RelationEntry.relationship_tone` 6 enum 是否够用？letter-data 同款 enum 已锁，但 resident-profile 写关系矩阵时可能发现不够（如"既敬又怕"复合调）。 | narrative-director | 写第 5 封 letter + 5 条 relation entry 时回顾 | 当前坚持 6 值；不够时增 enum 需走 propagate-design-change 同步 letter-data |


---

## MVCS Resident Profiles（最小可写人物集 — VS1-01 锁定）

> **Status**: VS2-04 回填（2026-05-20）
> **来源**: monologue-samples-s1.md MVCS + monologue M1–M5 意象系统
> **约束**: 本节所有数据为 design-level 冻结值，实现期转为 data/residents/*.tres + content/residents/*_zh.md

### MVCS 居民总表

| # | id | display_name_key | home_location | status | leaves_day | leaves_trigger_by_letter | theme_tags |
|---|---|---|---|---|---|---|---|
| 1 | ayan | resident.ayan.name | LocationID.LI_HOUSE_DOOR | present | -1 | -- | warm_light, threshold |
| 2 | ayan_friend | resident.ayan_friend.name | LocationID.ABROAD | left | -1 | -- | distance, separation |
| 3 | grandma | resident.grandma.name | LocationID.GRANDMA_HOUSE | present | -1 | -- | vegetable_garden, illiteracy |
| 4 | grandson | resident.grandson.name | LocationID.FRONT_LINE | left | -1 | -- | letter, youth |
| 5 | wife | resident.wife.name | LocationID.ABANDONED_HOUSE | left | -1 | -- | absence |
| 6 | husband | resident.husband.name | LocationID.FRONT_LINE | left | -1 | -- | apology, birthday |

> **LocationID 备注**: ABANDONED_HOUSE / GRANDMA_HOUSE / ABROAD / FRONT_LINE 为 MVCS 阶段提议值，标注为 **Proposed — scene-management D2 待锁定**。其中 ABROAD / FRONT_LINE 为叙事性 Location（非可行走场景），scene-management 实现时需决定：(a) 作为 LocationID enum 值但无 walking 场景映射（仅作空间标记），或 (b) 用 home_location = POST_OFFICE 兜底，非行走居民不参与 Route Planning。**Open Question Q-RP6**。

### Profile 详细字段

#### 1. 阿岩（ayan）

| 字段 | 值 |
|---|---|
| **id** | ayan |
| **display_name_key** | resident.ayan.name → 解析为 "阿岩" |
| **home_location** | LocationID.LI_HOUSE_DOOR（scene-management D2 已声明） |
| **status** | present |
| **subtext_about_them_key**（≥40 字） | 阿岩在半扇门后面活了很多年，腿被打断以后更是。他不跟人说话，也不请人进门。但每次我去送信，门会开一寸。不是为了让我进来，是为了让我知道他还活着。他倒卖物资，什么值钱卖什么，唯独那盏灯——他从来不卖。屋里那盏灯，永远亮着。 |
| **writer_voice_note_key**（≥30 字） | 说话极简，常用反问句；语气硬但不带恶意。偶尔沉默比开口更有重量。 |
| **key_image_keys** | half_door, broken_leg, inside_light |
| **theme_tags** | warm_light, threshold |
| **family_relations** | 空（独居；发小在海外） |
| **leaves_day** | -1（永久居民） |
| **leaves_trigger_by_letter** | 空 |
| **leave_reason_key** | — |
| **arc_id** | 空（独立弧） |
| **emotional_tone** | wistful（怅惘）— 与信 1 emotional_tone 一致 |

#### 2. 阿岩的发小（ayan_friend）

| 字段 | 值 |
|---|---|
| **id** | ayan_friend |
| **display_name_key** | resident.ayan_friend.name → 解析为 "阿岩的发小" |
| **home_location** | LocationID.ABROAD（**Proposed — 非可行走叙事标记**） |
| **status** | left（已逃亡国外） |
| **subtext_about_them_key**（≥40 字） | 阿岩的发小，同村长大，后来逃去了国外。信里说他过得不好——不知道是哪种不好，可能是吃不饱，也可能是想家。邮戳上的国家名这一带的人都认得，那意味着那个方向已经不太平了。他还能写信回来，说明还活着。这在这个年头，已经算好消息。 |
| **writer_voice_note_key**（≥30 字） | 语速快，字迹潦草。像在追着什么写，怕写慢了就来不及。 |
| **key_image_keys** | foreign_postmark, hasty_handwriting |
| **theme_tags** | distance, separation |
| **family_relations** | friend → ayan (public: true) |
| **leaves_day** | -1（永远不在镇上） |
| **leaves_trigger_by_letter** | 空 |
| **leave_reason_key** | — |
| **arc_id** | 空 |
| **emotional_tone** | resigned（释然）— 过得不好但还在写信 |

#### 3. 老奶奶（grandma）

| 字段 | 值 |
|---|---|
| **id** | grandma |
| **display_name_key** | resident.grandma.name → 解析为 "老奶奶" |
| **home_location** | LocationID.GRANDMA_HOUSE（**Proposed — scene-management D2 待锁定**） |
| **status** | present |
| **subtext_about_them_key**（≥40 字） | 老奶奶不识字，但她每次都先把择菜的手在围裙上擦干净，然后摸信封。她不识字不代表她不懂。她懂的是——孙娃儿还记得她。每次我念完信，她不说别的，只说谢谢。声音很轻，但很稳。菜地里的白菜长得比什么都好，那是她的回信方式。 |
| **writer_voice_note_key**（≥30 字） | 说话慢，句末常带"哎"；声音轻但稳，像风吹不散的东西。 |
| **key_image_keys** | vegetable_garden, apron, reading_aloud |
| **theme_tags** | vegetable_garden, illiteracy |
| **family_relations** | parent → grandson (public: true)（孙子参战未归） |
| **leaves_day** | -1（永久居民） |
| **leaves_trigger_by_letter** | 空 |
| **leave_reason_key** | — |
| **arc_id** | 空 |
| **emotional_tone** | tender（温柔）— 代念的温度 |

#### 4. 孙子（grandson）

| 字段 | 值 |
|---|---|
| **id** | grandson |
| **display_name_key** | resident.grandson.name → 解析为 "孙子" |
| **home_location** | LocationID.FRONT_LINE（**Proposed — 非可行走叙事标记**） |
| **status** | left（参战未归） |
| **subtext_about_them_key**（≥40 字） | 孙子参战前写了这封信，落款日期是去年冬天。信走了多久才到，没人算得清。他在信里说伙食不错让奶奶别担心，但他大概不知道奶奶不识字——信需要邮差来念。他说"别担心我"，这是战场上年轻人唯一能说的话。 |
| **writer_voice_note_key**（≥30 字） | 字迹工整但用力过重，像在纸上刻字。年轻人的认真。 |
| **key_image_keys** | heavy_strokes, new_year_date |
| **theme_tags** | letter, youth |
| **family_relations** | child → grandma (public: true) |
| **leaves_day** | -1（战前就已离开） |
| **leaves_trigger_by_letter** | 空 |
| **leave_reason_key** | — |
| **arc_id** | 空 |
| **emotional_tone** | quietly_hopeful（静默希望）— "别担心我"背后的希望 |

#### 5. 妻子（wife）

| 字段 | 值 |
|---|---|
| **id** | wife |
| **display_name_key** | resident.wife.name → 解析为 "妻子" |
| **home_location** | LocationID.ABANDONED_HOUSE（**Proposed — scene-management D2 待锁定**） |
| **status** | left（逃亡两年余） |
| **subtext_about_them_key**（≥40 字） | 妻子搬走两年了，也许更久。巷尾的空屋门没锁——早就没锁了。灶台上一只锈锅，墙上一只空钩子。她大概不知道丈夫写了那封道歉信，信卡在分拣机夹缝多年才被发现。即使她收到，也来不及了——战前的道歉，在战争之后抵达。 |
| **writer_voice_note_key**（≥30 字） | （仅通过信件间接呈现）沉默型人格；离开是冷静的决定而非冲动。 |
| **key_image_keys** | rusty_pot, empty_hook, drawer |
| **theme_tags** | absence |
| **family_relations** | spouse → husband (public: false)（邮差从信中推知） |
| **leaves_day** | -1（两年前已离开） |
| **leaves_trigger_by_letter** | 空 |
| **leave_reason_key** | — |
| **arc_id** | 空 |
| **emotional_tone** | unresolved（心结）— 道歉信未达 |

#### 6. 丈夫（husband）

| 字段 | 值 |
|---|---|
| **id** | husband |
| **display_name_key** | resident.husband.name → 解析为 "丈夫" |
| **home_location** | LocationID.FRONT_LINE（**Proposed — 非可行走叙事标记**） |
| **status** | left（估计已上战场） |
| **subtext_about_them_key**（≥40 字） | 丈夫在战前写了这封道歉信，信的开头一句是"上次吵架，是我先固执的"。字写得很慢很稳，每一笔都像怕弄醒什么人。他提到了生日蛋糕、抽屉第二格的礼物。他不知道信卡在分拣机多年，不知道妻子已经搬走。这封信的重量不在于写了什么，在于写的时候他还以为一切会回来。 |
| **writer_voice_note_key**（≥30 字） | 字迹慢且稳；用词直白但有温度。像在写一封他确定会被读到的信。 |
| **key_image_keys** | slow_strokes, birthday_cake, drawer_second_slot |
| **theme_tags** | apology, birthday |
| **family_relations** | spouse → wife (public: true)（信中直接道歉） |
| **leaves_day** | -1（战前就已离开） |
| **leaves_trigger_by_letter** | 空 |
| **leave_reason_key** | — |
| **arc_id** | 空 |
| **emotional_tone** | tender（温柔）— 道歉信的温度 |

### Postman×Recipient 关系矩阵（MVCS 初始值）

> 每条 entry 的 note_key 从 monologue-samples-s1.md 的邮差视角提取，
> relationship_tone 复用 letter-data postman_relationship_to_recipient 6 enum。

| # | sender_id | recipient_id | relationship_tone | note_key（≥30 字 i18n 文本） |
|---|---|---|---|---|
| 1 | the_postman | ayan | respect | 阿岩不说谢谢，我也从来不等。他开门一寸，我看一眼腿，他看一眼信。我们之间不需要多说什么——半扇门就是我们打招呼的方式。他活得很硬，我尊重这种硬。 |
| 2 | the_postman | ayan_friend | pity | 发小的信走了那么远才到，信封上全是转手的邮戳。我不认识这个人，但阿岩认识。我每次把信递进去，都在想——这封信比我跑过的任何路都远。 |
| 3 | the_postman | grandma | fond | 老奶奶每次都先把围裙擦干净。她不识字，但她知道信是好的。我蹲在门槛上给她念信，这成了我每周最安静的几分钟。她的菜地比什么都长得好。 |
| 4 | the_postman | grandson | pity | 这孩子参战前写的信，落款是去年冬天。信走了多久才到，没人算得清。他让奶奶别担心——但他大概不知道奶奶不识字，信要靠我来念。 |
| 5 | the_postman | wife | neutral | 空屋的门没锁。灶台上有锈锅，墙上有空钩子。这封信地址对不上，人也早不在了。我不知道她搬去了哪里——这一带搬走的人，都没有留下地址。 |
| 6 | the_postman | husband | owe | 这封道歉信卡在分拣机夹缝多年才被发现。我替一个不在了的人道歉，替一个不在了的人说生日快乐。这不在我的工作范围内，但有些信，不该留在机器里。 |

### family_relations 互指验证

| A→B | B→A | 一致性 |
|---|---|---|
| ayan_friend → ayan (friend) | ayan → ayan_friend（隐式，未显式声明——ayan 独居，发小在国外） | lint L9 warning（非对称 friend；写作者 ack） |
| grandma → grandson (parent) | grandson → grandma (child) | 双向对称 |
| wife → husband (spouse, public=false) | husband → wife (spouse, public=true) | 双向对称（public 不对称合法） |

### LocationID 提案汇总

| LocationID enum 值 | 关联居民 | 场景类型 | scene-management 状态 |
|---|---|---|---|
| LI_HOUSE_DOOR | ayan | walking（可行走门口） | **已声明**（scene-management.md Rule 2） |
| GRANDMA_HOUSE | grandma | walking（可行走门口） | **Proposed** — scene-management D2 待锁定 |
| ABANDONED_HOUSE | wife | walking（空屋，可进入） | **Proposed** — scene-management D2 待锁定 |
| ABROAD | ayan_friend | 叙事标记（非行走） | **Proposed** — 需 scene-management 决定（Q-RP6） |
| FRONT_LINE | grandson, husband | 叙事标记（非行走） | **Proposed** — 需 scene-management 决定（Q-RP6） |
| POST_OFFICE | — | walking（邮局） | **已声明** |
| FAMILY_HOME | 拾（邮差） | walking（邮差家） | **已声明** |
| MOUNTAIN_TOP | — | walking | **已声明** |
| RIVER_BANK | — | walking | **已声明** |

### Open Questions 新增

| 问题 | Owner | Deadline | 当前判断 |
|---|---|---|---|
| **Q-RP6**: ABROAD / FRONT_LINE 等叙事性 LocationID 如何在 scene-management 中处理？ | game-designer + godot-specialist | scene-management D2 锁定时 | 倾向 (a)：保留 enum 值，SceneManager LOCATION_PATHS 不映射即自动跳过 |

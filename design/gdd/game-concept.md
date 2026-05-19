# Game Concept: 末班邮差 (Last Post)

*Created: 2026-05-13*
*Status: Draft*

---

## Elevator Pitch

> 你是一座越来越空的山中小镇最后一个邮差。每天从邮局出发，徒步送几封信给日渐稀少的居民。你会听到他们的故事，也会在每晚回家的日志里，慢慢听到自己的心。四季过完，你陪这个镇子走完了一个秋天。

---

## Core Identity

| Aspect | Detail |
| ---- | ---- |
| **Genre** | 温暖向叙事探索 / Walking Narrative / Slice-of-Life |
| **Platform** | PC (Steam) |
| **Target Audience** | 25-45 岁独立叙事游戏爱好者，深度文艺向玩家（见下方 Player Profile） |
| **Player Count** | Single-player |
| **Session Length** | 30-90 分钟（一个游戏日约 30 分钟，玩家可随意停在"回家写日志"后） |
| **Monetization** | Premium（一次性买断） |
| **Estimated Scope** | Medium（4-6 个月全职等效 / 9-12 个月业余等效，独立开发者） |
| **Comparable Titles** | Spiritfarer, 去月球, Unpacking, 风来之国 (Eastward) |

---

## Core Fantasy

> **"这个小镇的记忆，现在住在我心里。"**

你是一个被留下的人，被托付做一件**温柔而重要的事** —— 把信送到该去的地方。在一个正在消失的地方，你的存在本身就是**抵抗遗忘**的动作。

这个游戏不提供权力幻想，不提供技能精通，不提供建造自由。它提供的是一种极为稀缺的游戏体验：**"我在一个安静的地方，陪一些正在消失的人，度过了一段有重量的时间。"**

玩家获得的不是"胜利感"，而是**"被某段经历真的打动过"的那种心里发热的感觉**。

---

## Unique Hook

**它像《Spiritfarer》，AND ALSO 你不只是倾听者，你是这座镇子的记忆本身。**

具体体现在三个层面：

1. **内心独白即核心玩法** —— 玩家每晚回家写的日志不是剧情点缀，它是游戏真正的情感出口。邮差听到的故事会改变他/她自己。
2. **地形即叙事** —— 镇子的物理布局本身在讲故事。山顶住的人和河边住的人有不同的命运。路线规划是玩法的骨架。
3. **家会记住你替它记住的一切** —— 每一封重要的信件完成，家中会自动出现一个纪念物件（一枚硬币、一张照片、一片干花）。玩家不主动建造，但经历会让家慢慢变厚。

---

## Player Experience Analysis (MDA Framework)

### Target Aesthetics (What the player FEELS)

| Aesthetic | Priority | How We Deliver It |
| ---- | ---- | ---- |
| **Sensation**（感官愉悦） | 3 | 暖意像素 + 秋色调 + 炉火声 + 秋雨环境音 |
| **Fantasy**（幻想） | 5 | "被留下的邮差"身份 + 山中小镇的文学感 |
| **Narrative**（叙事） | 1（主） | 10 个居民 × 20+ 封信 × 30+ 段内心独白 |
| **Challenge**（挑战） | N/A | 不追求挑战 |
| **Fellowship**（社交） | N/A | 单机游戏，无社交 |
| **Discovery**（发现） | 2（次） | 镇子地理 + 居民隐藏故事 + 邮差自己的秘密 |
| **Expression**（表达） | 6 | 路线规划是轻度创造，但非核心 |
| **Submission**（放松） | 4 | 慢节奏、无惩罚、可随时停下的冥想感 |

### Key Dynamics（Emergent player behaviors）

- 玩家会**在敲门前停顿**，仔细听门后的声响
- 玩家会**自然地记住**某条小路，某个路过的窗户后面是谁
- 玩家会**重新规划路线**只为了多路过某个居民家
- 玩家会**反复阅读**自己写下的日志，重温某一天的情感
- 玩家会**把纪念物件和特定的一天联系起来** —— 就像现实中人把物件和回忆绑定一样

### Core Mechanics（Systems we build）

1. **路径策展系统 (Path Curation)** —— 玩家每天从邮局出发，**不是仅仅"选哪条路"**，而是"路本身会发生事"。镇子有物理地形（山高、水深、距离），且每条路上散布着**Path Events（路径上的微叙事）**：今天小路口多了一只猫、明天那家门口的红灯笼破了、后天石板上多了一条裂缝。这些不是 quest，是**世界的呼吸**。玩家重复走同一条路不是因为机制强迫，而是因为他想看看今天有什么不一样。
   *设计责任*：地理由 Resident Profile + Route Planning 联合定义；Path Events 系统由 Resident Profile + Letter Delivery 联合产生（详见 systems-index）。
   *设计来源*：2026-05-14 路线规划原型玩测发现 "纯路线规划机制" 不足以承载乐趣 —— 必须由路径上的微叙事补足（详见 prototypes 路径下的 REPORT.md）。
2. **递信与倾听系统** —— 走到收信人门前，触发对话场景。每封信揭示一个人物的片段
3. **内心独白系统** —— 每日回家触发独白，基于当天发生的事件变量生成文本。AI 辅助生成草稿，人工打磨。
   *示例（伪代码模板）：*
   ```
   变量 = { 当天天气, 送信对象列表, 收件人状态, 已触发纪念物件, 上次提及的居民 }
   模板片段 = "今天{当天天气}。{对象}的门{是否敞开}。
              我想起{上次提及的居民}的{某事}。"
   ```
   完整模板粒度、变量集合、AI 边界详见未来的 Inner Monologue System GDD。
4. **纪念物件系统** —— 关键事件触发，家中自动出现新物件，可查看并重触发相关独白
5. **天气与季节系统** —— 秋季 4-5 种天气（晴/阴/雨/雾/初雪）影响行走速度和视觉氛围，但不惩罚玩家。**含「情感天气系统」—— 天气会响应叙事节奏（沉重信件触发夜雨等），详见 [art-bible Section 2.2](../art/art-bible.md)。**

---

## Player Motivation Profile

### Primary Psychological Needs Served

| Need | How This Game Satisfies It | Strength |
| ---- | ---- | ---- |
| **Autonomy**（自主） | 路线规划 + 不强制任何信件顺序 + 可选择忽略线索 | Core |
| **Competence**（胜任） | 越来越熟悉镇子地形 + 越来越懂居民 + 越来越懂邮差自己 | Supporting |
| **Relatedness**（关联） | 和 10+ 个居民建立拟社交关系 + 和邮差本人建立强共情 | Core |

### Player Type Appeal (Bartle Taxonomy)

- [x] **Explorers**（探索者）主要 — 镇子地理、居民故事、邮差自我
- [x] **Socializers**（社交者）次要 — 和 NPC 建立情感连接（拟社交）
- [x] **Achievers**（成就者）轻度 — 集齐纪念品 / 完整通关
- [ ] **Killers/Competitors** — 无

### Quantic Foundry 12 细项动机

- **Story**（故事驱动）⭐⭐⭐⭐⭐
- **Discovery**（探索驱动）⭐⭐⭐⭐
- **Community**（社交驱动 / 虚拟关系）⭐⭐⭐
- **Completion**（完成主义）⭐⭐⭐
- **Design**（创造驱动 / 路线规划）⭐⭐
- 刻意避开：Competition / Excitement / Destruction / Challenge

### Flow State Design

- **Onboarding curve**：第 1 天只有 2 封信，收信人都在邮局步行 5 分钟内。第 2 天引入"需要规划"的情境。第 3 天引入天气。渐进揭示
- **Difficulty scaling**：游戏**没有机制难度曲线**。挑战来自"情感投入程度"—— 玩家越关心这些人，游戏越有重量
- **Feedback clarity**：日志完整度 + 纪念物件数量 + 认识居民数 可视化呈现
- **Recovery from failure**：**游戏没有失败状态**。信可以晚送、可以不送、可以送错。所有后果都被温柔地接住

---

## Core Loop

### Moment-to-Moment (30 seconds)

```
走路 → 听到环境音（风声/脚步/远处犬吠）→ 看到地标或居民 → 驻足/继续 → 敲门 → 递信 → 听故事
```

**核心动作的"手感"**：走在石板路上的节奏感。镜头紧跟邮差，近景山镇的秋色在身边流过。偶尔邻居经过会低声说一句话 —— 不是任务提示，是生活的背景音。

### Short-Term (5-15 minutes) —— 一封信的完整生命

```
邮局拿信 → 看日志了解收信人 → 规划路线 → 徒步抵达 → 敲门 → 对话场景 → 记下一句话 → 下一封
```

**玩家的决策**：今天先送谁？走山路还是绕远路？要不要冒雨继续？—— 规划是诗意的（"今天走北路？"），不是焦虑的。

### Session-Level (30-120 minutes) —— 一个游戏日

```
清晨从家出发 → 白天送 3-5 封信 → 傍晚回邮局 / 小屋 → 喝茶 / 点灯 → 写日志 → 纪念物件生成 → 睡
```

**仪式感**：早晨在窗边看看天气，傍晚点亮炉火、翻一翻今天写的东西。"家"是每天回来的锚点，让玩家有"睡一觉再继续"的自然节奏。

### Long-Term Progression —— 一季（秋）

- **地理熟悉度**：一开始看地图，第 7 天后闭着眼睛都知道李奶奶家在哪
- **居民认知**：初识 → 第二次接触 → 信件完成后的"深度侧写"
- **日志厚度**：20-25 游戏日后，玩家有一本属于自己的"秋天记事"
- **纪念物件墙**：家里从空荡荡到被回忆填满
- **隐藏线索**：3-5 封信埋"这个镇子到底发生了什么"的钩子，为未来季节留空间

### Retention Hooks

- **Curiosity**：下一封信会揭开谁的故事？今晚的独白会写什么？
- **Investment**：已经认识了 7 个居民，关心剩下 3 个是谁
- **Social**：无（单机）
- **Mastery**：无（非掌握型游戏）
- **Completion**：集齐纪念物件 / 拼出镇子的完整故事

---

## Game Pillars

### Pillar 1: 慢下来，比走完更重要 (Slowness over Completion)

这个游戏的所有节奏，都鼓励玩家停下、看一眼、感受一下，而不是冲进下一个目标。

*Design test*：当我们在"自动跑路 vs 强制走路"之间犹豫时，这个 pillar 说我们选**强制走路**（但要让走路本身美）。

### Pillar 2: 每一封信都是一个完整的人 (Every Letter is a Whole Person)

这游戏里没有"NPC"。每个收信人都是一个有过去、有顾虑、有矛盾的人。哪怕只出场一次的人也是。

*Design test*：当我们在"30 个角色每人一句话 vs 12 个角色每人有完整侧写"之间犹豫时，这个 pillar 说我们**只做 12 个**。

### Pillar 3: 邮差不是工具人，邮差有灵魂 (The Postman Has a Soul)

内心独白不是叙事点缀，而是核心玩法。邮差听到的故事会改变他/她自己，玩家是来陪邮差走完这一段路的。

*Design test*：当我们在"加一个新的玩法系统 vs 让邮差的内心独白多一层"之间犹豫时，这个 pillar 说我们**先服务邮差**。

### Pillar 4: 地形即叙事 (Geography is Storytelling)

镇子的物理布局本身在讲故事。山顶住的人和河边住的人有不同的命运。绕远路看到的风景和走捷径错过的东西不一样。

*Design test*：当我们在"用对话框讲一段背景 vs 把它做进玩家会路过的环境"之间犹豫时，这个 pillar 说我们**做进环境**。

*Design responsibility*：镇子的物理布局由 **Resident Profile** + **Route Planning** 两份 GDD 联合定义（Resident Profile 决定谁住在哪里、Route Planning 决定路径与地形难度）。Scene Management GDD 仅负责场景切换的技术实现，不负责叙事布局。

### Pillar 5: 家会记住你替它记住的一切 (The Home Remembers What You've Remembered)

玩家的家是一个会因为玩家的经历而悄悄变化的空间。每一段故事都在家中留下痕迹。

*Design test*：当我们在"把故事的情感出口放在对话框里 vs 放在家中的物件里"之间犹豫时，这个 pillar 说我们**放在家中**。

### Anti-Pillars (What This Game Is NOT)

- **NOT a Puzzle Game**：我们不会强迫玩家"必须破案"或"必须发现真相"。所有线索都是可错过的、可慢慢拼的。强制解谜会逼玩家跳出沉浸（违反 Pillar 1）
- **NOT a Survival Game**：我们不会做体力条、饥饿、寒冷伤害、装备耐久。天气会**影响**走路（变慢、视线差），但不会**惩罚**玩家。生存机制把"路线规划"变成"资源管理"，会破坏冥想感（违反 Pillar 1）
- **NOT a Building Game — But the Home Changes With You**：玩家不能主动搭建、装修、升级家。但关键事件触发时，家中会**自动出现**纪念物件，玩家可查看但不可自由摆放。这保留了 Pillar 5 的情感出口，同时不让建造抢走"听故事"的心智带宽

---

## Visual Identity Anchor

> 📌 **方向名：暖意像素 (Warm Pixel)**

### 一条视觉铁律（The Single Rule）

**"一切都必须发光 (Everything Must Glow)"**

光是画面的情感核心。炉火、窗内的灯、路灯、夕阳。如果一个场景没有温暖光源，就违反视觉锚点。

### 支撑视觉原则

1. **高对比像素 + 暖黄光晕**
   - 设计测试：任何室内场景都至少有一盏发光光源（炉、灯、窗内映光）
2. **低饱和秋色为底（铜黄 / 铁红 / 松绿 / 暖灰）**
   - 设计测试：冷色（蓝、紫、青）只用于夜晚 / 雨天 / 记忆场景
3. **像素分辨率统一（16×16 人物，32×32 物件）**
   - 设计测试：不同场景放在一起不会显得比例混乱

### 色彩哲学

| 场景 | 色调 |
| ---- | ---- |
| **白天** | 暖灰底 + 秋色点缀 |
| **傍晚** | 深琥珀 + 橙黄灯光渗透 |
| **雨天** | 冷灰底 + 温暖的窗光作为情感焦点 |
| **室内** | 永远有一盏灯，永远比外面暖 |

### 参考作品
- 星露谷的像素光感
- 风来之国的色调
- Celeste 的光晕 shader

此视觉锚点是后续 `/art-bible` 的起点。

---

## Inspiration and References

| Reference | What We Take From It | What We Do Differently | Why It Matters |
| ---- | ---- | ---- | ---- |
| **Spiritfarer** | 温柔告别主题 + 家园变化 + 低压节奏 | 不做战斗和资源收集；完全聚焦在"倾听" | 证明"情感优先"的游戏有稳定受众 |
| **去月球 (To the Moon)** | 小规模 + 高情感密度 + 故事驱动 | 非线性路线规划 + 内心独白作为玩法 | 证明小团队能用少量资产做出深度叙事 |
| **Unpacking** | 无对白 + 物件讲故事 | 有对话和独白，但物件依然是情感锚点 | 验证 Pillar 5（家会记住）的市场可行性 |
| **Disco Elysium** | 内心独白作为核心玩法 | 不做 CRPG 数值；保持温柔调性 | 证明"内心独白"可以主导玩法 |
| **风来之国 (Eastward)** | 像素 + 中式小镇美学 + 叙事 | 单机单线程；镇子更小更密 | 视觉和叙事参照系 |

**Non-game inspirations**：
- 电影《海街日记》—— 慢节奏、女性视角、家庭感
- 电影《情书》（岩井俊二）—— 信件主题、温柔伤感
- 小说《岛上书店》—— 孤岛社区、小人物群像
- 纪录片《人生果实》—— 日常生活的诗意
- 宫泽贤治的童话 —— 温暖伤感基调的原型

---

## Target Player Profile

### Primary Player

| Attribute | Detail |
| ---- | ---- |
| **Age range** | 25-45 |
| **Gaming experience** | Mid-core（曾深度接触游戏，如今时间有限） |
| **Time availability** | 工作日 30-60 分钟晚间游戏，周末 2-3 小时 |
| **Platform preference** | Steam PC（笔记本 + 桌面都有） |
| **Current games they play** | Spiritfarer / 去月球 / Stardew Valley / Disco Elysium / Outer Wilds |
| **What they're looking for** | "能让我一个晚上完全放松、又被真的打动"的游戏 |
| **What would turn them away** | 时间压力、强制战斗、不尊重玩家时间的设计 |

### Secondary Player

"我玩不了硬核游戏了但我依然爱故事"的玩家：
- 30+ 岁的职场人
- 文学 / 电影爱好者
- 学生党里的文艺青年
- 从《极乐迪斯科》/《去月球》/《Spiritfarer》找到安慰的人

### NOT For

- 硬核动作 / 反应挑战玩家
- PvP / 竞技爱好者
- 开放世界自由流玩家（GTA、BOTW 型）
- Roguelike / 数值党
- 儿童玩家（主题偏成人）

---

## Technical Considerations

| Consideration | Assessment |
| ---- | ---- |
| **Recommended Engine** | **Godot 4.6** —— 2D 像素开发极佳，开源免费，社区丰富，符合新人友好 + 单机叙事场景的所有需求 |
| **Key Technical Challenges** | (1) 路线规划的地形感（需要物理地形 + 路径系统）；(2) 环境光晕 shader；(3) 日志文本的变量化生成 |
| **Art Style** | Pixel 2D（480×270 渲染分辨率 / 20 像素人物，详见 art-bible Section 8） |
| **Art Pipeline Complexity** | Low-Medium（像素风工具链成熟，但 10+ 角色 + 12+ 地点 + 20+ 物件需要时间） |
| **Audio Needs** | **MVP**: 仅环境音（雨/风/炉火/钟）+ 脚步 + UI 音效；**Target tier**: 1-3 首主题曲（详见 Scope Tiers） |
| **Networking** | None |
| **Content Volume** | 20-25 游戏日 / 5-8 小时主线 / 20-25 封信 / 30+ 段独白 / ~30,000-50,000 字文本 |
| **Procedural Systems** | 内心独白的模板变量化（基于当天事件参数拼出不同表达），其他均手工编写 |

---

## Risks and Open Questions

### Design Risks

- **路线规划的"好不好玩"** —— 需要原型验证。如果地形感不够，规划会变成无意义的点选
- **内心独白会不会假** —— 最大的情感风险。AI 辅助加速可行，但每一段情感的真伪判断全在作者身上
- **纪念物件会不会变成"收集任务"** —— 需要确保物件首先是"被触发"，而不是"被追求"

### Technical Risks

- **暖黄光晕 shader 的实现** —— 第一次做游戏的人需要时间学习（2-3 周）
- **变量化独白的模板设计** —— 需要写作系统设计，不是纯写作
- **存档系统的复杂度** —— 要保存路线、信件状态、独白、物件、天气 —— 比想象复杂

### Market Risks

- **温暖叙事赛道虽有 Spiritfarer / 去月球等成功案例，但也竞争激烈** —— 没有足够独特的"hook"会被淹没
- **中文原创叙事 + Steam 出海** —— 需要较强的本地化策略（Stretch 目标）

### Scope Risks

- **"数月"时间表含糊** —— 推荐第一轮只做秋季 MVP（约 4-6 个月全职等效）
- **写作是最大瓶颈** —— 3-5 万字高质量文本对第一次做的人是巨大挑战
- **美术 10+ 角色 × 各种状态的像素动画** —— 单人画完需要 2-3 个月

### Open Questions

- Q1：路线规划到底多深？—— 需要 prototype 一张镇子地图 + 3 封信的路径选择
- Q2：独白的模板粒度是多少？—— 需要先写 5 段样稿，测试"AI 生成后人工打磨"的工作流
- Q3：秋季之外的三季要不要埋钩子？—— 需要先决定是不是"开放结尾"vs "下一作直接续"

---

## MVP Definition

**Core hypothesis**: "玩家会在一个慢节奏、无战斗、以内心独白为核心的秋季山中小镇邮差模拟中，投入 5-8 小时并产生情感共鸣。"

**Required for MVP**:

1. 一个可行走的秋季小镇（12-15 个地点，带物理地形 + 基础光晕 shader）
2. 10 个居民，每人有完整的侧写和至少一封核心信件
3. 20-25 封信件的完整文本 + 对应的对话场景
4. 路线规划系统（选顺序 / 看天气 / 决定是否送 / 走哪条路）
5. 日志系统 + 30+ 段内心独白
6. 家的核心功能（炉、窗、日志桌、纪念物件墙）
7. 秋季 4 种天气系统
8. 15 个纪念物件的触发和展示

**Explicitly NOT in MVP** (defer to later):

- 其他三个季节（春/夏/冬）
- 配乐（只有环境音和主旋律）
- 本地化（只做中文）
- 成就系统
- 自由放置纪念物件的互动
- 分支结局（MVP 只有一个结尾）

### Scope Tiers

| Tier | Content | Features | Timeline |
| ---- | ---- | ---- | ---- |
| **MVP** | 1 季 / 10 居民 / 20 封信 / 15 物件 | 核心循环 + 日志 + 天气 | 4-6 月全职 |
| **Vertical Slice** | MVP + 首尾调好的 1 条完整叙事弧 | 上 + 1 首主题曲 | +2 周 |
| **Target** | MVP + 5 封隐藏信 + 5 条副线 + 声音设计 + 成就 | 上 + 环境音完整 + 成就 | +1-2 月 |
| **Full Vision** | 4 季 × 每季 15-20 封信 + 本地化 + 原创配乐 | 全部 + 多语言 + 完整 OST | +12-18 月（续作级别） |

---

## Next Steps

- [ ] 运行 `/setup-engine` 配置 Godot 4.6 引擎与版本感知参考文档
- [ ] 运行 `/art-bible` 基于视觉锚点"暖意像素"扩写完整艺术圣经
- [ ] 运行 `/design-review design/gdd/game-concept.md` 验证概念完整性
- [ ] 运行 `/map-systems` 将概念分解成系统（路线规划、对话、日志、纪念物件、天气等）
- [ ] 对每个系统运行 `/design-system` 分别编写系统 GDD
- [ ] 运行 `/review-all-gdds` 做跨系统一致性检查
- [ ] 运行 `/gate-check` 验证准备好进入架构阶段
- [ ] 运行 `/create-architecture` 产出架构蓝图和 Required ADR 清单
- [ ] 运行 `/architecture-decision (×N)` 记录关键技术决定
- [ ] 运行 `/create-control-manifest` 编译为可执行规则表
- [ ] 运行 `/architecture-review` 验证架构覆盖
- [ ] 运行 `/ux-design` 为主菜单、HUD、日志界面等做 UX spec
- [ ] 运行 `/prototype route-planning` 验证路线规划玩法（最高风险）
- [ ] 运行 `/playtest-report` 记录原型玩测
- [ ] 运行 `/create-epics` 映射系统为 epics
- [ ] 运行 `/create-stories` 拆解为可实现 stories
- [ ] 运行 `/sprint-plan new` 规划第一个冲刺

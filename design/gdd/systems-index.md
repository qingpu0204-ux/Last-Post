# Systems Index: 末班邮差 (Last Post)

> **Status**: Approved
> **Created**: 2026-05-14
> **Last Updated**: 2026-05-18
> **Source Concept**: design/gdd/game-concept.md
> **Art Bible**: design/art/art-bible.md
> **Review Mode**: Lean — CD-SYSTEMS / TD-SYSTEM-BOUNDARY / PR-SCOPE skipped

---

## Overview

《末班邮差》是一个 2D 像素叙事游戏 —— 玩家扮演山中小镇的最后一个邮差，每天送几封信、听居民的故事、回家写日志。其机械架构是**叙事系统重 + 玩法系统简**：没有战斗、没有数值成长、没有网络。22 个 MVP 系统（含 2 个 infrastructure 模块来自 ADR-0003 / ADR-0011）围绕一个核心循环组织：**路径策展 → 行走 → 递信对话 → 回家 → 内心独白 → 纪念物件**。

最大的设计脊梁是**信件数据系统**（5+ 个下游依赖）和**时间与日历**（4 个下游依赖）—— 这两个 schema 必须最早定稳。最大的设计风险是**内心独白系统**（写作模板 + AI 辅助流程未验证）和**Path Events 系统**（2026-05-14 路线规划原型玩测后新增 —— 是这个游戏"想再走一次"的真正引擎）。

> **2026-05-14 修订**：Route Planning 原型玩测发现"纯路线规划机制"不足以承载乐趣。新增 **Path Events 系统（#20）**，作为"路径上的微叙事"承载玩家重复行走的动机。详见 `prototypes/route-planning/REPORT.md` 与 art-bible Section 6.5.1。Route Planning 系统的角色从"主玩法"降级为"主玩法的脚手架"，真正的乐趣由 Path Events + Letter Delivery 联合产生。

---

## Systems Enumeration

| # | System Name | Category | Priority | Status | Design Doc | Depends On |
|---|---|---|---|---|---|---|
| 1 | Player Character Controller (玩家角色控制器) | Core | MVP | Not Started | — | Input Abstraction |
| 2 | 2D Camera System (2D 摄像机系统) | Core | MVP | Not Started | — | Player Controller, Scene Management |
| 3 | Input Abstraction Layer (输入抽象层) | Core | MVP | Not Started | — | — |
| 4 | Scene Management (关卡/场景管理) | Core | MVP | **Approved** | [scene-management.md](scene-management.md) · [review log](reviews/scene-management-review-log.md) · [decisions](../decisions/scene-management-d1-dN.md) | Save System |
| 5 | Time & Calendar (时间与日历) | Core | MVP | **Approved** | [time-calendar.md](time-calendar.md) · [review log](reviews/time-calendar-review-log.md) | — |
| 6 | Trigger / Zone System (触发器/区域系统) | Core | MVP | Not Started | — | Scene Management, Player Controller |
| 7 | Save / Load System (存档/加载) | Persistence | MVP | **Approved** | [save-load.md](save-load.md) · [review log](reviews/save-load-review-log.md) · [decisions](../decisions/save-load-d1-d8.md) · [cross-review v2](gdd-cross-review-2026-05-16-v2.md) | — |
| 8 | Lighting System / Warm Glow (光照系统/暖光) | Core | MVP | Not Started | — | Time & Calendar |
| 9 | Audio System (音频系统) | Audio | MVP | Not Started | — | Time & Calendar |
| 10 | Route Planning System (路线规划系统) | Gameplay | MVP | Not Started | — | Letter Data, Resident Profile, Time & Calendar |
| 11 | Letter Delivery & Dialogue (递信与对话系统) | Gameplay | MVP | Not Started | — | Trigger, Letter Data, Resident Profile |
| 12 | Letter Data System (信件数据系统) | Narrative | MVP | Approved | [letter-data-system.md](letter-data-system.md) · [review log](reviews/letter-data-system-review-log.md) · [cross-review v2](gdd-cross-review-2026-05-16-v2.md) | — |
| 13 | Resident Profile System (居民侧写系统) | Narrative | MVP | **Approved** | [resident-profile.md](resident-profile.md) · [review log](reviews/resident-profile-review-log.md) | — |
| 14 | Inner Monologue System (内心独白系统) | Narrative | MVP | Not Started | — | Letter Data, Resident Profile, Time & Calendar, Weather |
| 15 | Keepsake / Memento System (纪念物件系统) | Gameplay | MVP | Not Started | — | Letter Data, Inner Monologue, Save System |
| 16 | Weather & Season System (天气与季节系统，含情感天气) | Gameplay | MVP | Not Started | — | Time & Calendar, Lighting, Audio, Letter Data |
| 17 | Journal Book UI (日志本 UI) | UI | MVP | Not Started | — | UI Framework, Inner Monologue, Time & Calendar |
| 18 | Route Map UI (路线地图 UI) | UI | MVP | Not Started | — | UI Framework, Letter Data, Route Planning, Weather |
| 19 | UI Framework (UI 框架，共享) | UI | MVP | Not Started | — | Input Abstraction |
| 20 | Path Events System (路径微叙事) | Gameplay | MVP | Not Started | — | Letter Data, Resident Profile, Time & Calendar, Scene Management, Route Planning |
| 21 | Event Bus / Priority Listener (事件总线/优先级监听器) | Infrastructure | MVP | **Approved (ADR-0003)** | — *(ADR-only — 纯架构模式)* | — |
| 22 | Content Pipeline (内容管线 / i18n CSV) | Infrastructure | MVP | **Approved (ADR-0011)** | — *(ADR-only — build-time + tr() runtime)* | — |
| — | Chapter Cutscene System (章节过场) | Narrative | Vertical Slice | Deferred | — | UI Framework, Audio |
| — | Onboarding / Tutorial (新手引导) | Meta | Target | Deferred | — | All MVP systems |
| — | Localization Framework (本地化) | Meta | Full Vision | Deferred | — | UI Framework |
| — | Achievement System (成就) | Meta | Target | Deferred | — | Save System |

---

## Categories

| Category | Description | Systems in this Project |
|---|---|---|
| **Core** | Foundation systems everything depends on | Player Controller, Camera, Input, Scene Mgmt, Time & Calendar, Trigger, Lighting |
| **Infrastructure** | 跨层架构机制，玩家无感但所有系统依赖（仅 ADR 规范，无 GDD） | Event Bus, Content Pipeline |
| **Gameplay** | The systems that make the game fun | Route Planning, Letter Delivery & Dialogue, Keepsake, Weather |
| **Persistence** | Save state and continuity | Save / Load |
| **UI** | Player-facing information displays | Journal Book UI, Route Map UI, UI Framework |
| **Audio** | Sound and music systems | Audio System |
| **Narrative** | Story and dialogue delivery | Letter Data, Resident Profile, Inner Monologue, (Chapter Cutscene deferred) |
| **Meta** | Systems outside core loop | (All deferred) |

**Removed** from default template: Progression, Economy — this game has no XP, no leveling, no currency, no inventory.

---

## Priority Tiers

| Tier | Definition | Target Milestone | Systems |
|---|---|---|---|
| **MVP** | Required for the core loop to function — one playable autumn | First playable build | All 22 above |
| **Vertical Slice** | Required for one complete polished area | Vertical slice demo | Chapter Cutscene |
| **Target** | Game-concept Target tier features | Target release | Onboarding, Achievement, full Audio design |
| **Full Vision** | Polish, accessibility, export | Beta / Release | Localization, accessibility extensions |

---

## Dependency Map

### 🪨 Foundation Layer (no dependencies)

1. **Input Abstraction Layer** — all controls flow from here
2. **Save / Load System** — serialization framework, all stateful systems use it
3. **Time & Calendar** — drives weather, narrative, UI; itself just a tick state machine
4. **Letter Data System** — static data + state machine; read by 5 downstream
5. **Resident Profile System** — static data + known-facts tracking; read by 3 downstream

### 🧱 Core Layer (depends on Foundation)

1. **Player Character Controller** — Input Abstraction
2. **Scene Management** — Save System (scene state)
3. **Trigger / Zone System** — Scene Mgmt, Player Controller
4. **Lighting System** — Time & Calendar (base temperature)
5. **Audio System** — Time & Calendar (ambient switching)

### 🎮 Feature Layer (depends on Core)

1. **2D Camera** — Player Controller, Scene Mgmt
2. **Weather & Season** — Time & Calendar, Lighting, Audio, Letter Data
3. **Route Planning** — Letter Data, Resident Profile, Time & Calendar
4. **Letter Delivery & Dialogue** — Trigger, Letter Data, Resident Profile
5. **Inner Monologue** — Letter Data, Resident Profile, Time & Calendar, Weather
6. **Keepsake** — Letter Data, Inner Monologue, Save System

### 🖼️ Presentation Layer (UI wrappers)

1. **UI Framework** — Input Abstraction
2. **Journal Book UI** — UI Framework, Inner Monologue, Time & Calendar
3. **Route Map UI** — UI Framework, Letter Data, Route Planning, Weather

### ✨ Polish Layer (deferred to later milestones)

(Chapter Cutscene, Onboarding, Localization, Achievement — see Deferred Systems)

---

## Recommended Design Order

Combining dependency sort + Pillar importance.

| Order | System | Priority | Layer | Effort | Agent(s) | 备注 |
|---|---|---|---|---|---|---|
| 1 | Letter Data System | MVP | Foundation | M | game-designer + narrative-director | 5 个下游依赖 |
| 2 | Time & Calendar | MVP | Foundation | S | game-designer | 4 个下游依赖 |
| 3 | Resident Profile System | MVP | Foundation | M | game-designer + narrative-director | 与信件数据并列 |
| 4 | Save / Load System | MVP | Foundation | M | game-designer + godot-specialist | 序列化基础 |
| 5 | Input Abstraction Layer | MVP | Foundation | S | godot-specialist | Steam Deck 兼容 |
| 6 | Player Character Controller | MVP | Core | S | godot-gdscript-specialist | 走路 + 朝向 |
| 7 | Scene Management | MVP | Core | M | godot-specialist | 12-15 地点切换 |
| 8 | Trigger / Zone System | MVP | Core | S | godot-gdscript-specialist | 敲门 / 进门 / 回家 |
| 9 | Lighting System (Warm Glow) | MVP | Core | M | godot-shader-specialist + art-director | 暖光 shader 是核心视觉 |
| 10 | Audio System | MVP | Core | S | audio-director + godot-specialist | 简单调度即可 |
| 11 | Weather & Season System | MVP | Feature | **L** | game-designer + technical-artist | 含情感天气，规则复杂 |
| 12 | Route Planning System | MVP | Feature | **L** | game-designer + level-designer | **最大设计 + 最高风险** |
| 13 | Letter Delivery & Dialogue | MVP | Feature | M | narrative-director + game-designer | 对话场景设计 |
| 14 | Inner Monologue System | MVP | Feature | **L** | narrative-director + writer | **最大写作风险** |
| 15 | Keepsake / Memento System | MVP | Feature | M | game-designer + art-director | 触发 + 摆放 + 重温 |
| 15.5 | **Path Events System** ⭐ | MVP | Feature | **L** | game-designer + narrative-director + art-director | **2026-05-14 新增 —— 玩家"想再走一次"的真正引擎** |
| 16 | 2D Camera System | MVP | Feature | S | godot-gdscript-specialist | parallax + 跟随 |
| 17 | UI Framework (Shared) | MVP | Presentation | M | godot-specialist + ux-designer | 字体 / 对话框 / 菜单 |
| 18 | Journal Book UI | MVP | Presentation | M | ux-designer + narrative-director | 翻页书 + 逐字浮现 |
| 19 | Route Map UI | MVP | Presentation | M | ux-designer + game-designer | 手绘地图 + 不显示玩家位置 |

**Effort sum**: S=6, M=10, L=4 → 约 **35-45 个设计会话**。

---

## Circular Dependencies

**未发现循环依赖。**

差点会成环的关系（已通过单向设计解决）：
- **Inner Monologue ↔ Weather**：天气可能触发独白变体；独白生成时读取天气
- **Resolution**：方向单向 —— **天气先决定**（每日早晨基于剧情触发情感天气），**独白只读取**当晚天气状态。是 Weather → Monologue，非双向

---

## High-Risk Systems

| System | Risk Type | Risk Description | Mitigation |
|---|---|---|---|
| **Path Events System** ⭐ | Design + Narrative | "想再走一次"的核心引擎；事件密度、永久变化 vs 重复触发的比例容易失衡 | 需要先在 GDD 阶段定 5-10 个具体 Path Event 范例，再做内容批量化 |
| **Route Planning System** | Design | 原型已证明纯机制不足以承载乐趣；必须依赖 Path Events 提供叙事密度 | 与 Path Events 联合设计，不再独立推进 |
| **Inner Monologue System** | Design | 模板化 + AI 辅助是否能产出真情感未知；写错会让整个游戏假 | GDD 写完后先做 5 段独白样稿，验证 AI 工作流 |
| **Weather & Season (Emotional Weather)** | Design | 情感天气触发频率与时机容易踩坑（太频繁 = 廉价，太稀缺 = 玩家错过） | 与 Inner Monologue 同期原型验证 |
| **Lighting System (Warm Glow)** | Technical | Godot 4.6 的 CanvasModulate + Light2D 在像素游戏的暖光效果需实测 | 原型阶段写一个 demo shader，验证视觉与性能 |
| **Letter Data System** | Architectural | 5 个下游依赖；schema 早期定错会导致大量返工 | 设计 GDD 时与依赖系统设计师同步评审 |

---

## Progress Tracker

| Metric | Count |
|---|---|
| Total systems identified | 24 (20 MVP + 4 deferred) |
| Design docs started | 5 |
| Design docs reviewed | 5 (Letter Data + Time & Calendar + Scene Management + Save/Load + Resident Profile — 都 APPROVED) |
| Design docs approved | 5 |
| MVP systems designed | 5 / 20 |
| Vertical Slice systems designed | 0 / 1 |

---

## Next Steps

- [ ] **Start with `/design-system letter-data-system`** — the schema is the project's backbone
- [ ] After Letter Data done, parallel-design Time & Calendar + Resident Profile
- [ ] After all 5 Foundation systems are designed, move to Core layer
- [ ] Run `/design-review design/gdd/[system].md` in a fresh session after each GDD
- [ ] Run `/prototype route-planning` early (before designing Route Planning GDD's full details) — validate the core hypothesis
- [ ] Run `/review-all-gdds` once all MVP GDDs are written
- [ ] Run `/gate-check pre-production` when ready to move to architecture

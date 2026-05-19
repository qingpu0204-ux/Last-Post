# Cross-GDD Review Report — 2026-05-16

> **Skill**: /review-all-gdds (full scope, inline lean — 2 GDDs 不值得 spawn parallel agents)
> **GDDs reviewed**: 2
> **Verdict**: **PASS** (1 WARNING + 2 INFO，全部承接给未写下游 GDD)

## Scope

| GDD | Status | Last Reviewed |
|---|---|---|
| letter-data-system.md | Approved | 2026-05-15 (lean, APPROVED) |
| time-calendar.md | Approved | 2026-05-16 (lean, APPROVED) |

Pillars 锚：P1 慢下来 / P2 每封信完整的人 / P3 邮差有灵魂 / P4 地形即叙事 / P5 家会记住
Anti-Pillars：NOT Puzzle / NOT Survival / NOT Building（家自动出现纪念物件）
Registry baseline：4 formulas + 8 constants（含 2026-05-16 新增 3 个受控字典 day_phase_palette / season_palette / listener_priority_palette）

## Phase 2 — Consistency

**0 BLOCKING / 0 WARNING**

| Sub | Result |
|---|---|
| 2a Dependency bidirectionality | ✅ letter-data § Dep line 409 ↔ time-calendar § Dep 下游表 |
| 2b Rule contradictions | ✅ day_started/ended 单调性、priority listener 顺序、秋末 carve-out 时序全部对齐 |
| 2c Stale references | ✅ time-calendar AC line 1081 自带 grep 监控 |
| 2d Tuning Knob ownership | ✅ autumn_total_days 双源已显式锁、其他 knob 单源 |
| 2e Formula compatibility | ✅ L3 ts ↔ in_game_seconds [0,86400] 零修改对接 |
| 2f AC cross-check | ✅ 镜像而非冲突 |

## Phase 3 — Design Theory

**0 BLOCKING / 0 WARNING**

| Sub | Result |
|---|---|
| 3a Progression loop competition | ✅ 单主循环、无 XP 无 leveling |
| 3b Player attention budget | ✅ 两 GDD 都是 passive infrastructure |
| 3c Dominant strategy | ✅ NOT Puzzle/Survival 锁住策略表面 |
| 3d Economic loops | ✅ 无货币、25 天硬限故意有限 |
| 3e Difficulty curve | ✅ 静态 infrastructure |
| 3f Pillar alignment | letter-data → P2/P5；time-calendar → P1/P2/P5；anti-pillar 三条均不违反 |
| 3g Player fantasy coherence | letter-data 无 fantasy（设计明示）；time-calendar 3 fantasy 全对齐 P1+P5 |

## Phase 4 — Cross-System Scenarios

走完 4 个场景。

### S1: day=10 dusk 送达带 WeatherOverrideEffect 信件
- 时序：letter_delivered → ts=43200 → letter-data L3 排队 → day_ended 仲裁
- 失败模式：**无**

### S2: day=25 day_ended 触发瞬间（季节结束）
- 时序：HIGHEST=letter-data L2 → NORMAL → LOWEST=Save → emit day_ended → 同帧 season_ended HIGHEST=letter-data carve-out → emit season_ended → ending cinematic
- 失败模式 (ℹ️ INFO)：**Save 会触发两次** — 第一次 day_ended LOWEST（is_residual=false），第二次玩家点 [走进余烬] 后才写 is_residual=true。这是隐式时序，**Save/Load GDD 编写时需显式 AC**。

### S3: in_game_seconds=86399 玩家发起 dialogue 走过 86400
- 时序：dialogue 冻结时间 → walk_home_started 发但 dialogue grace 延后 → dialogue 内 letter_delivered 若发生，ts 快照=86400（Rule 5 line 207 锁）→ L3 接受
- 失败模式 (ℹ️ INFO)：time-calendar AC line 1050 把"walk_home 后禁发 letter_delivered" punt 给 Letter Delivery GDD 自验。**Letter Delivery GDD 编写时必须自带 AC**。

### S4: load saved.is_residual=true 存档（[重启余烬] 入口）
- 时序：deserialize → is_residual=true + current_day=25 → 进 Season.residual → DayLifecycle 冻结 → letter-data 保持 carve-out frozen
- 失败模式 (⚠️ WARNING — 唯一非 INFO)：**letter-data 在 residual 子态下"frozen"保证是隐式的**。time-calendar Rule 6 line 252 说 "letter 不再状态转移"；letter-data carve-out 后状态=archived → 自然无 deliver。但 letter-data **无显式 AC 锁住 "residual 子态下 letter mutation read-only"**。一旦未来 Letter Delivery GDD 误在 residual 下打开 dialogue 入口，可能写坏 letter 状态。
  - **Resolution (2026-05-16)**: letter-data 加 1 条 AC（详见本会话 § S4 Patch）。

## GDDs Flagged for Revision

| GDD | Issue | Type | Priority | Resolution |
|---|---|---|---|---|
| letter-data-system.md | S4 residual 子态 letter state 写保护无显式 AC | Cross-System Scenario | Warning | 本会话 + AC + line 锚定（2026-05-16） |

## Carry-forward 责任清单（下游 GDD 启动时必须显式承接）

| 下游 GDD | 承接 AC |
|---|---|
| Save/Load System | S2 — Save 二次写入时序（day_ended LOWEST + ending choice 后 is_residual update）must be explicit AC |
| Letter Delivery System | S3 — walk_home_started 后禁发 letter_delivered（新对话拦截，已在 dialogue 由 dialogue grace 接住）must be explicit AC |
| Letter Delivery System | S4 — residual 子态下 dialogue 入口禁用 must be explicit AC（letter-data 这一侧的写保护本日已补） |

## Verdict & Real-Risk Note

**PASS**。本轮 review 在 2 GDD 阶段价值有限——矩阵稀疏，真正跨系统张力会在 Letter Delivery / Inner Monologue / Path Events 写完后浮现。本 report 作为 baseline，下次 4+ GDD 时再跑全量。

## Next Steps

1. ✅ letter-data S4 AC 补 (this session, post-review)
2. 推荐进入 Foundation 层下一系统：`/design-system save-load`（S2 二次写入责任承接 + letter-data/time-calendar 都需要它的 typed Resource 序列化）
3. 或：`/design-system input-abstraction-layer`（time-calendar Rule 2 #5 + Q4 punt 给它的 Settings 暴露）

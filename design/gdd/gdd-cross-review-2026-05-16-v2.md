# Cross-GDD Review Report — v2 (post scene-management + save-load)

**Date**: 2026-05-16
**GDDs Reviewed**: 4 (letter-data-system / time-calendar / scene-management / save-load)
**Prior baseline**: `design/gdd/gdd-cross-review-2026-05-16.md` (letter-data + time-calendar only)
**Verdict**: **CONCERNS** — 1 Blocking · 4 Warnings · 4 Info

---

## Consistency Issues (Phase 2)

### 🔴 Blocking

#### B-1: serialize() 预算冲突 — time-calendar 1.0ms vs save-load 0.7ms 硬上限

- `save-load.md` Rule 7.5 (L728) + F1 (L1241) + Tuning Knobs (L1529 **锁死**): 每系统 serialize() ≤ **0.7 ms**（无 ADR 不可绕过）
- `time-calendar.md` Interactions matrix (L586) Save/Load 行声明 ≤ **1.0 ms**
- `scene-management.md` (L223): 0.5 ms ✓ 合规
- **Fix**: time-calendar Rule 7 + Interactions matrix L586 收紧到 ≤ 0.7 ms + 增 P95 AC。纳入 save-load APPROVED 后 mini-batch。

### ⚠️ Warnings

#### W-1: letter-data 缺 `LetterDataSaveData` typed Resource schema 块
- save-load Rule 2.1 (L145) 声明 `@export var letter_data: LetterDataSaveData`
- letter-data § Dependencies 上游 (L410) 只用散文描述序列化字段，未给出 `class_name LetterDataSaveData extends Resource` 块
- 对照：time-calendar Rule 7 (L287-301) + scene-management Rule 7 (L125) 均有完整 typed Resource
- **Fix**: letter-data 增 § Save / Load Serialization 子节，照同款 typed Resource + MIN_SUPPORTED_VERSION / CURRENT_VERSION 双锚点

#### W-2: save-load 引用 "letter-data § L.4" — letter-data 无此小节编号
- save-load L1140 / L1472 引用 "letter-data § L.4"；letter-data AC 是命名小节制（Schema & Storage / State Machine / ...），无 L.x 编号
- L.x 编号实际是 scene-management 的（L.4 Save / Load Serialization at L424）
- **Fix**: 与 W-1 一并做 —— letter-data 加 typed Resource 子节时一并起 § L.4 anchor

#### W-3: SceneManager day_ended HIGHEST listener 在 scene-management 未声明
- save-load Rule 3.2 (L261): "step 2 HIGHEST=0 scene-manager 标记当前 walking 场景为 between_days 快照源"
- scene-management Interactions matrix (L220) DayManager 行 priority 列为 `—`（未注册）
- **Fix（推荐 a）**: (a) 从 save-load Rule 3.2 删该行（between_days 快照可走 state machine），或 (b) scene-management 增矩阵行 + AC

#### WARN-A: `dialogue_resume_required` 信号 t=0 基准歧义
- letter-data L542: 信号在 "load 完成 2.0 ± 0.1s 后"
- 但 "load 完成" 由 save-load 定义（deserialize done）≠ scene-management 的 dialogue scene `_ready()`；若 `change_scene_to_packed` > 0.1s，信号可能在 `_ready()` 之前发出 → drop or double-trigger
- **Fix**: letter-data L542 AC 把 t=0 改绑 `SceneManager.transition_completed`（dialogue 路径专用）。Letter Delivery GDD 写时消费

---

## Game Design Issues (Phase 3)

### Pillar Alignment

| GDD | Pillars Served | Drift |
|---|---|---|
| letter-data | P2 主 / P5 / P3 (schema-only fantasy) | ✓ 无 |
| time-calendar | P1 (22:00 软警告 + walk-home) / P2 / P5 (25 day finite arc) | ✓ 无 |
| scene-management | P1 (温柔保护 + 无形的稳) / P2 (敲门仪式) | ✓ 无 |
| save-load | P1 (温柔接住失败) / P5 (家会记住) | ✓ 无 |

### Player Fantasy Coherence
四 GDD 共用词汇（页 / 信封 / 桌 / 灯）构成单一情感契约 ——「家是有限容器，温柔接住，从不要求管理」。Fantasies 互补而非竞争。

- time-calendar 的"潮汐式 25 日有限期" → save-load 单存档槽位的情感载荷
- letter-data 的 schema 字段 `keepsake_trigger` / `reread_unlocks_monologue_id` → save-load "桌上昨天放下的物件还在原处" 节奏感的字面机制
- scene-management 的 walk-home CINEMATIC → time-calendar 24:00 fantasy 的物理体现
- save-load 节奏感 3 ("已回到昨天那一页") → 借用 day-as-page + 旧信封 跨 GDD 词汇

### Cognitive Load Assessment
典型一天玩家面：~3 deliberate click + ~2s ambient + 1× 3.2s cinematic。远低于 P1 红线。**系统时间分段**（time-calendar 管 bookends / scene-mgmt 管 in-between / letter-data 管 dialogue 时刻 / save-load 管 invisible gap）— 无注意力争夺。

> Anti-pillar 检查：均通过。time-calendar 25 日有限期是"有限故有重量"非生存计时；scene-mgmt + save-load 均显式拒绝建造/管理隐喻。

---

## Cross-System Scenario Issues (Phase 4)

### Scenarios walked
- A. 玩家在 dialogue 中按 ESC / quit
- B. day_ended → walk_home cinematic → save → 加载次日
- C. residual state (post-ending)

### A. ESC during dialogue — ✓ clean
- scene-mgmt L295 解耦 `letter_delivered` 与 scene change，state preserved 契约三方一致
- 唯一问题已纳入 **WARN-A**

### B. day_ended → walk_home → save → load — ✓ 基本 clean

- Priority bus (HIGHEST=0/NORMAL=100/LOWEST=999) 在 save-load L269 / scene-mgmt L225-230 / time-calendar Rule 8 三方镜像一致
- walk_home CINEMATIC handoff 干净；day_ended 不自动 fire，玩家点 [写日志] 触发（P1 保留）
- ✅ save-load Rule 9.5 (L880+) `_post_day_ended` hook 解决前次评审 S2 时序问题

**ℹ️ INFO-2**: WorkerThreadPool I/O 230ms 未硬绑到 `between_days_hold_seconds=1.0s`。若 worst-case write 超 1.0s，next day_started 触发时 save 在飞行 → 行为未定义。建 AC："save in-flight at next day_started → release: silent ignore (per G.1); dev: warn".

**ℹ️ INFO-3**: scene-mgmt L107 "save 完成" 措辞应放宽为 "save_now() returned (PENDING 可)"，否则 FAIL_VALIDATION 可能死锁 between_days fade.

### C. Residual state — ✓ 设计稳健

- ✅ Triple-layer write protection (letter-data L612 / time-calendar Rule 6 L252 / save-load Rule 9 L843+) — defense-in-depth as designed
- ✅ 书桌前 facing 朝窗外 spawn 是 P5 视觉镜像
- ✅ scene-mgmt L119 居民门 trigger disable → 阻断 Scenario A 触发 post-ending

**ℹ️ INFO-4**: scene-mgmt 缺 "residual 进入路径禁调 save_now()" 镜像 AC（save-load Rule 9.2 已 gate；建 defense-in-depth 镜像）。

**ℹ️ INFO-5**: `current_season_state == residual` (letter-data L612) vs `is_residual` (save-load L843) 命名一致性需实现期确认（doc-level，不是 logic-level）。

---

## Prior-Review Carry-Forward Resolution

| Prior Issue (2026-05-16 v1) | Status |
|---|---|
| S2 — Save 二次写入时序 (day_ended LOWEST + ending choice 后 is_residual update) | ✅ **Resolved** by save-load Rule 9.5 (L880+) |
| S3 — walk_home_started 后禁发 letter_delivered | ⏳ 仍需 Letter Delivery GDD 带（scene-mgmt L295 部分解耦） |
| S4 — residual 子态 dialogue 入口禁用 | ✅ letter-data L612 + scene-mgmt L119 联合解决 |

---

## Sub-Phase Summary Matrix

| Sub | Result |
|---|---|
| 2a Dependency bidirectionality | ✅ 四 GDD 互相 cross-declare 验证 |
| 2b Rule contradictions | ⚠️ W-3 (SceneManager day_ended HIGHEST 未注册) |
| 2c Stale references | ⚠️ W-1 (`LetterDataSaveData` 未定义) + W-2 (§ L.4 anchor) |
| 2d Tuning knob ownership | ✅ `walk_home_cinematic_duration_seconds=2.0s` 跨 time-calendar + scene-management + registry 三方一致 |
| 2e Formula compatibility | 🔴 B-1 (per-system serialize budget) |
| 2f AC cross-check | ✅ 主体 mirror 清楚（S2/S4 已结） |
| 3a/3c/3d/3e | N/A (no economy / progression / combat surface) |
| 3b Cognitive load | ✅ 远低于 P1 红线 |
| 3f Pillar alignment | ✅ 四 GDD 全部对齐，无 drift |
| 3g Fantasy coherence | ✅ 共享词汇 + 互补结构 |
| Phase 4 scenarios | ✅ A/B/C 通；WARN-A + 4 INFO |

---

## GDDs Flagged for Revision

| GDD | Issue | Type | Severity |
|---|---|---|---|
| time-calendar.md | Rule 7 / Interactions L586 serialize ≤ 1.0ms 与 save-load 0.7ms 硬上限矛盾 | Rule contradiction | 🔴 Blocking |
| letter-data-system.md | 缺 `LetterDataSaveData` typed Resource + § L.4 anchor 不存在 | Stale/missing ref | ⚠️ Warning |
| save-load.md (或 scene-management.md) | Rule 3.2 SceneManager HIGHEST=0 day_ended listener 在 scene-management 未注册 | Rule contradiction | ⚠️ Warning |
| letter-data-system.md | L542 `dialogue_resume_required` t=0 应绑 `SceneManager.transition_completed` | Rule clarification | ⚠️ Warning |

---

## Latent Risk (informational)

**0.7ms × 8 systems = 5.6ms** 超过 save-load 主线程 5.0ms 总上限。当 resident-profile / keepsake / weather / inner-monologue / journal-book 五系统落地，触发 ADR 冲突。建议在 resident-profile 设计启动前预先 ADR：收紧到 0.5 ms/system 或扩 save-load 总预算。

---

## Verdict: **CONCERNS**

**Required before architecture begins**:
1. Fix B-1 (time-calendar serialize 预算)
2. Fix W-1 + W-2 (letter-data typed Resource + § L.4 anchor) — 一并做
3. Fix W-3 (推荐方案 a: 删 save-load Rule 3.2 该行)
4. Fix WARN-A (letter-data L542 t=0 改绑) — 可推迟到 Letter Delivery GDD 启动时同步

INFO 2/3/4/5 为加固型建议，非阻塞。

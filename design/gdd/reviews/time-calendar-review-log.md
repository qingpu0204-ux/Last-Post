# Time & Calendar System — Review Log

## Review — 2026-05-15 — Verdict: MAJOR REVISION NEEDED

Scope signal: **L** (Large)
Specialists: game-designer, systems-designer, qa-lead, godot-specialist, performance-analyst, creative-director
Depth: full
Blocking items: **17** (3 pillar-level + 8 foundation correctness + 3 perf contract + 2 QA + 1 godot architecture)
Recommended: **11**
NTH: **7**
Specialist disagreements: **3**
Prior verdict resolved: First review

### Summary

GDD bones are sound — letter-data 5-touchpoint contract honored, 25-day autumn pillar well-served, frame-order contract thoughtful. But the design has three pillar-level violations and a cluster of foundation-correctness defects that 8 downstream GDDs will copy. Three pillar redesigns (D1 end-of-day mechanism / D2 time_scale default / D3 day-25 post-game state) + three architecture decisions (D4 event granularity / D5 subscriber-order / D6 hygiene cleanup batch) required before re-review.

### Top blocking findings

1. **[game-designer B2]** 24:00 hard fade + auto-teleport + ESC-disabled is PUNITIVE, violates Pillar 1 (温柔接住失败). Mid-dialogue forced fail. Lines 184-212 / 643 / AC 870-872.
2. **[game-designer B1]** time_scale=48 (30min/day) contradicts game-concept's 30-90min session promise. Line 96 / 733.
3. **[game-designer B5]** Day-25 强制开新档 contradicts genre convention (Spiritfarer/To the Moon/Outer Wilds). Edge Case 657 / AC 885.
4. **[systems-designer B1]** F4 line 612 has 4 wrong constants (`late_night_warning_threshold = 79200` should be 57600; safe range 75600-82800 mislabeled "20h-21h"). Implementer copying from F4 will emit warning 6 hours late.
5. **[systems-designer B2]** F3 lines 562-568 unreachable `night` branch + dead hour 25-30 in `[22,30]→late_night`. Off-by-one trap.
6. **[systems-designer B4]** `MIN_SUPPORTED_VERSION` referenced (665, 753) but never defined; logic also inverted.
7. **[systems-designer B5]** F1 clamp + Rule 8 step ordering bug — single-frame delta jump fires hard_fade_started before late_night_warning, hour_tick after fade.
8. **[systems-designer B6]** F4 per-day reset (warning_emitted/pulse_count/last_pulse_at) not explicitly listed in Rule 8 day_started handler.
9. **[systems-designer B3]** Pulse silence gap: 4 pulses then 7.5 real-min silence before hard_fade. Contradicts Pillar 1.
10. **[godot-specialist B1]** Non-ASCII method names `_on_player_出门`/`_on_player_写日志` fragile through editor/debugger/export pipeline.
11. **[godot-specialist B2]** Autoload subscription-order not formally guaranteed; deferred-connect bypasses it. letter-data correctness rests on this. Recommend explicit `register_priority_listener` API.
12. **[performance-analyst B1]** Self-budget AC excludes 10-subscriber synchronous fan-out; need phase_changed end-to-end P95 ≤ 2.0ms / hour_tick ≤ 1.0ms / per-subscriber budgets in matrix.
13. **[performance-analyst B2]** Q1 (line 903) is BLOCKING decision (fan-out granularity), not open question — Lighting/Audio GDDs author against this interface.
14. **[performance-analyst B3]** Lag-spike multi-emit no per-frame cap; worst-case 4 hour_tick × 10 subscribers = 40ms spike during soft-warning window.
15. **[qa-lead]** Perf AC must promote NTH → BLOCKING for per-frame system.
16. **[qa-lead]** 11 missing ACs + 9 RESTATE + 1 DROP (AC20) + 5/12 edge cases lack first-class ACs.

### Genuine specialist disagreements

- **D-1**: "Fix F4 math" (systems-designer) vs "Rethink hard fade" (game-designer). creative-director: rethink mechanism first; half of pulse/clamp issues dissolve.
- **D-2**: Collapse 6 phases→4 (game-designer) vs collapse 24 hour_tick→6 phase_changed (performance-analyst). creative-director: keep 6 phases, hour_tick opt-in only.
- **D-3**: Implicit signal-order vs explicit priority API. creative-director: add priority API for letter-data only.

### Senior verdict (creative-director)

> Of 17 blocking items, only three (game-designer B1/B2/B5) truly threaten player experience — the rest are foundation hygiene (invisible if right, catastrophic if wrong). Bones are good — letter-data contract honored, autumn pillar well-served. But end-of-day mechanism violates Pillar 1, session budget contradicts game-concept, F4 ships four wrong constants, Day-25 lockout contradicts genre convention. More than "revise," less than "redesign."

### Locked path forward

D-decisions in order: D1 end-of-day mechanism → D2 time_scale default → D3 day-25 post-game → D4 event granularity → D5 subscriber-order contract → D6 hygiene batch (F4 / F3 / MIN_SUPPORTED_VERSION / clamp ordering / ASCII methods / per-day reset explicit / perf budget end-to-end / qa-lead 11 missing AC + 9 restate + AC20 drop + Perf-AC promote + RECOMMENDED batch).

After D1-D5 locked, batch revision plan modeled on letter-data B1-B6 (show diff → approve → write → update active.md). Then `/design-review --depth lean` for verification.

---

## Review — 2026-05-15 — Verdict: NEEDS REVISION (Minor)

Scope signal: **L** (sustained from initial — Foundation 系统、9 下游契约、4 公式、priority listener API 架构原语)
Specialists: none (lean depth — single-session analysis)
Depth: **lean**
Blocking items: **2** | Recommended: **7** | NTH: **1**
Prior verdict resolved: **Yes** — all 17 BLOCKING + 11 RECOMMENDED + 7 NTH from first-round full review (2026-05-15) addressed via B1-B5 修订批次

### Summary

5 轮 D6-driven 修订（B1 D1+D6a / B2 D2+D3 / B3 D4+D5 / B4 D6 cleanup / B5 D6b perf + D6c coalesce）解决了首轮所有 17 阻塞项：Pillar 1 walk-home cinematic 替代 punitive fade、time_scale 默认 24 + Settings 滑条、Day-25 [走进余烬]/[现在结束] + safety nets、F4 / F3 / MIN_SUPPORTED_VERSION / Rule 8 tick 顺序全部修正、Godot 4.6 typed signals + Resource、priority listener API + ListenerPriority enum、hour_tick opt-in 与 coalesce、端到端 perf budget + CI baseline + 20% regression 阈值、~50 ACs 横跨 7 簇。

但 lean review 发现 2 个 BLOCKING 是 B1-B5 修订 leftover stale references（非新设计问题）：
1. **B-1**: F2 hour 公式产 6..30 与 Rule 4 + F3 锁的 [6,24] 矛盾（in_game_seconds=86400 时 F3 无 phase 映射）
2. **B-2**: § Interface Contracts 表 `serialize() → Dictionary` 与 Rule 7 升级后 `→ TimeCalendarSaveData` typed Resource 矛盾；Save/Load AC 1053 也同样残留 Dictionary 格式

加 7 RECOMMENDED + 1 NTH 都是文档表面 stale references（Pillar header 24:00 fade / Rule 3 autoload 顺序 / "2 字段" / [22,30] / hour=6..29 / AC header "24 条" / corner case D6c 注）。

### Locked path forward

Mini-batch B6（~30min，新会话）按 B-1 → B-2 → R-1..R-7 → N-1 顺序修；每项 5-10 行 doc 更新。完成后跑 `/design-review design/gdd/time-calendar.md --depth lean` 二次验收，期望 **APPROVED**（参照 letter-data 第三轮收敛模式）。

### Senior verdict

无 specialist disagreements（lean depth 无 specialist spawning）。Review 由主会话 single-session analysis 完成。

### 后续

进入 mini-batch B6 修订 → 二次 lean review APPROVED → 升级 systems-index 状态为 Approved → 进入下一个设计系统（按 systems-index 设计顺序 #6 或运行 /consistency-check 验证 time-calendar 与 letter-data 双向声明一致性）。

---

## Review — 2026-05-16 — Verdict: APPROVED
Scope signal: L
Specialists: none (lean depth — single-session analysis)
Blocking items: 0 (3 leftover stale-refs 已批量修完) | Recommended: 0 (R-a 已合修) | NTH: 0 (N-a 已合修)

### Findings

B6 mini-batch 10 项 diff 写入后跑 lean 复审，发现 3 项 B6 同簇 stale-ref 漏网（implementer-fatal，全部 5-行内文字清理）：

1. **B-1 leftover**: Rule 4 line 153 派生公式 `hour = 6 + int(in_game_seconds / 3600)` 没加 min(24, ...) clamp，与已修的 F2 + Rule 4 line 156 文字 claim + F3 phase 表 [22,24] 矛盾
2. **B-2 leftover**: Rule 7 line 315 下游读者段仍写 `serialize() → Dictionary`，与已修的 Interface Contracts + AC 1053 + Rule 7 内部 line 304 矛盾
3. **F3 var table line 717**: `hour | int | 6–30` stale，应同步 6-24

附 1 R + 1 NTH 合并修：
- R-a: Summary line 19 + Overview line 32 + Rule 2 line 100 "hard fade" 术语 → walk-home cinematic（3 处同改）
- N-a: Dep Interface line 851 "11 个信号" → "9 typed signal + 1 priority listener bus (hour_tick)"

### Locked status

5 项 diff 全部写入并 self-verify grep 通过。GDD 已实现可对接：
- F2 / Rule 4 派生公式 / F3 var table 三处 hour clamp 一致
- Interface Contracts / Rule 7 内部 / Rule 7 下游读者 / Save AC 四处 typed Resource 一致
- Pillar header / Summary / Overview / Rule 2 设计理由四处 walk-home cinematic 术语一致
- Dep 接口边界信号数对齐 Rule 8 typed signals enum 块

剩余 `hard_fade_*` 提及（line 190/197/203/1103）均为「**原 X 重命名**」历史回溯锚 + Q2 RESOLVED 历史项，有意保留。

### Senior verdict

lean depth 无 specialist spawning。Review 由主会话 single-session analysis 完成；B6 修订簇收敛模式与 letter-data 第三轮一致（leftover stale-refs 一次清扫即 APPROVED）。

### 后续

systems-index 升级 Time & Calendar 为 Approved。下一步建议跑 `/consistency-check` 验证 time-calendar 与 letter-data 双向声明一致性，或进入下一个设计系统（按 systems-index 设计顺序 — Foundation 层剩余 Scene Mgmt / Input Abstraction / Save-Load 等）。

---

## Review — 2026-05-16 — Verdict: APPROVED (cross-review v2 B-1 verification)

Scope signal: **L** (sustained)
Specialists: none (lean depth — single-session analysis)
Blocking items: 0 | Recommended: 0 | NTH: 0
Prior verdict resolved: **Yes** — cross-review v2 B-1 mini-batch fix（time-calendar.md L586 ≤1.0ms→≤0.7ms + L1054 后插入 P95 ≤ 0.7 ms AC + CI baseline +20% 回归阈值）已写入并自洽。

### Findings

cross-review v2 B-1 二次复审：2 处 diff 全部到位且内部一致——

1. **L586 § Interactions matrix Save/Load 行**：callback P95 `≤ 0.7 ms` + cross-ref save-load Rule 7.5 hard ceiling ✓
2. **L1055 新增 AC Save/Load 簇**：GIVEN day_ended → serialize() 同步主线程 P95 ≤ 0.7 ms + CI baseline +20% 回归 ✓

内部一致性检查：
- L586 ↔ Rule 8 § Perf Budget L453 day_ended P95 ≤ 4.0ms（letter-data 2ms + Save 0.7ms + 其他 ≤1.3ms 余裕收紧仍自洽）
- L1055 ↔ Interface Contracts L624 typed Resource 返回 + Rule 7 L304 API 类型一致
- Tuning Knobs § CI baseline anchor L908-913 已含 baseline.json + 20% 阈值机制——与新 AC 锚一致
- 历史 review B6 leftover stale-refs（F2 hour clamp / typed Resource / walk-home 术语）全部已收敛

### Latent risk（非阻塞本 GDD，归 save-load ADR）

`0.7ms × 8 hard listeners = 5.6ms` 触超 save-load Rule 7.5 端到端 5ms hard ceiling 0.6ms。time-calendar 内部契约本身一致，溢出风险归属 **save-load 端到端预算 ADR**（resident-profile 启动前预审），不阻塞本 GDD 实现对接。

### 后续

- systems-index 已升级 Time & Calendar → **Approved**（2026-05-16）
- letter-data / save-load 各自 cross-review v2 mini-batch fix（W-1+W-2 / W-3 / WARN-A）建议新会话分别跑 `/design-review --depth lean` 二次复审
- 三 GDD 全 APPROVED 后再处理 save-load 端到端预算 latent risk（独立 ADR）

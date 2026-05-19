# Architecture Review — 2026-05-18 v10（ADR-0012 落地 — 触底 PASS 确认 / lean incremental）

> **Run**: 10th — incremental snapshot 验证 v9 → 当前唯一 delta：**ADR-0012 Time-Calendar Charter Proposed 落地**（11 TR GAP→COVERED 翻转，覆盖率 66.4% → **75.6%** 跨过 70% PASS 门槛 +5.6pp）。不修订 GDD、不引入其他 ADR、不调整既有决策语义。
> **Engine**: Godot 4.6
> **GDDs Reviewed**: 7（letter-data-system, resident-profile, save-load, scene-management, time-calendar, narrative, systems-index — v9 baseline 不变）
> **ADRs Reviewed**: 12（ADR-0001..ADR-0011 全 **Accepted** + ADR-0012 **Proposed**）
> **Mode**: lean incremental（v9 全量 baseline 复用；仅审计 ADR-0012 delta + 重算 PASS）

---

## Δ since v9（与 v9 对照的全部变化）

| 操作 | 范围 | TR 覆盖 Δ | Cross-ADR 冲突 Δ | Engine Compat Δ | GDD 修订 |
|---|---|---|---|---|---|
| **ADR-0012 Time-Calendar Charter Proposed**（D-1..D-7 7 决策点 + 4 备选拒绝 + 11 TR 显式 Addressed） | 时钟推进协议 / 9 typed signals / lag coalesce / walk-home cinematic 4.0s / time_scale Settings ConfigFile / reset_to_day_one + caller guard / _post_day_ended 自愈 | **+11**（time-calendar-002/003/006/009/012/015/016/017/019/020/022 全 GAP→COVERED） | **0**（与 11 prior ADR 11 配对，全部显式 Builds On 联锁，2 处刻意不对称已自陈） | **0**（4.6 typed signal + ConfigFile + Tween 全 stable，0 deprecated，0 post-cutoff 风险） | **0**（charter 仅升级为工程合同，GDD 决策点 line 已锁） |

**净合计**: **+11 TR 翻转**（66.4% → 75.6%，+9.2pp），**0 新冲突**（C(12,2)=66 配对累计 0 冲突），**0 新 engine 风险**，**0 GDD 修订**。

---

## Phase 3 — Traceability Matrix

| 指标 | v9 | v10 | Δ |
|---|---|---|---|
| Total requirements | 119 | 119 | 0 |
| ✅ Covered | 79（66.4%） | **90（75.6%）** | **+11** |
| ⚠️ Partial | 0 | 0 | 0 |
| ❌ Gap | 40（33.6%） | **29（24.4%）** | **−11** |

### Time-Calendar 系统覆盖翻转（11 TR GAP → COVERED）

| TR-ID | Requirement（摘要） | v9 状态 | v10 状态 | ADR-0012 锚点 |
|---|---|---|---|---|
| TR-time-calendar-002 | in_game_seconds + 4 frozen + focus_lost 不冻结 | ❌ Gap | ✅ Covered | D-1（_process + freeze_reasons Dict + 4 FROZEN reason key） |
| TR-time-calendar-003 | 9 typed signals 完整签名清单 | ❌ Gap（部分 ADR-0003 间接） | ✅ Covered | D-2（9 signal typed signature 锁清单） |
| TR-time-calendar-006 | lag-spike 单帧 coalesce | ❌ Gap | ✅ Covered | D-3（hour_tick latest only + phase_changed prev→curr 单 pair） |
| TR-time-calendar-009 | Walk-home cinematic 4.0s | ❌ Gap | ✅ Covered | D-4（1.5/2.0/0.5 三段 + control-manifest 常量锁） |
| TR-time-calendar-012 | time_scale Settings 滑条 3 档 | ❌ Gap | ✅ Covered | D-5（user://settings.cfg ConfigFile + 16/24/48） |
| TR-time-calendar-015 | focus_lost 不冻结时间 | ❌ Gap | ✅ Covered | D-1（显式不订阅 NOTIFICATION_WM_WINDOW_FOCUS_OUT 契约 + Alt-3 拒绝理由） |
| TR-time-calendar-016 | dialogue 冻结 in_game_seconds | ❌ Gap | ✅ Covered | D-1 FROZEN_DIALOGUE reason key + ADR-0009 D-2 联锁 |
| TR-time-calendar-017 | typed signal 强类型签名（4.6） | ❌ Gap | ✅ Covered | D-2 4.6 强 enforcement + 预留 lint check_typed_signal_callbacks.gd |
| TR-time-calendar-019 | reset_to_day_one() new-game API | ❌ Gap | ✅ Covered | D-6（API 签名 + get_stack() caller guard） |
| TR-time-calendar-020 | ESC menu 在 walk-home 期间可用 | ❌ Gap | ✅ Covered | D-4（ESC CanvasLayer layer ≥ 200 + cinematic PAUSE_MODE_STOP） |
| TR-time-calendar-022 | _post_day_ended 启动期自愈 | ❌ Gap | ✅ Covered | D-7（_detect_ending_letter_delivered + 强制 is_residual=true + push_warning + 幂等） |

> 全部 11 TR 在 ADR-0012 `## GDD Requirements Addressed` 表中显式逐行列出（adr-0012 line 455-465），决策语义实质对应，无 partial 收口（干净 GAP→Covered）。

剩余 29 GAP 分布（系统级）：

| 系统 | TRs | ✅ Covered | ❌ Gap | Δ vs v9 |
|---|---|---|---|---|
| letter-data | 22 | 21 | 1 | 0 |
| time-calendar | 22 | **22** | **0** | **+11**（22 TR 全覆盖 ✓） |
| scene-management | 17 | 9 | 8 | 0 |
| save-load | 33 | 25 | 8 | 0 |
| resident-profile | 25 | 13 | 12 | 0 |
| **TOTAL** | **119** | **90 (75.6%)** | **29 (24.4%)** | **+11** |

> **里程碑**：time-calendar 22 TR 全部 Covered（v9 11/22 → v10 22/22）— 这是首个 100% 覆盖的核心系统。

---

## Phase 4 — Cross-ADR 冲突检测

**12 ADR 两两配对** = C(12,2) = **66 配对**，**累计 0 冲突**（v9 55 配对 + ADR-0012 vs 11 prior 新增 11 配对 = 66）。

**ADR-0012 vs 11 prior ADR — 11 配对全部 0 冲突**（按 risk surface 列出）：

| 配对 | 风险面 | ADR-0012 立场 | Prior ADR 立场 | 验证结果 |
|---|---|---|---|---|
| **ADR-0012 vs ADR-0001** Save-Load Budget | walk-home cinematic 4.0s 帧预算 | cinematic 为离散事件（Tween 走 PAUSE_MODE_STOP），不计入 _process 16.6ms 帧预算；新增 2 个 perf_budget（walk-home-cinematic-total 4000ms + settings-configfile-load 5ms） | _process P95 ≤ 0.1ms + 单帧 ≤ 8.3ms（TR-008/014） | ✅ 无冲突（离散事件不入帧预算） |
| **ADR-0012 vs ADR-0002** Autoload Order | DayManager 第 1 个 autoload | autoload-load-order.yaml line 1 DayManager | 一致 | ✅ 显式 Depends On |
| **ADR-0012 vs ADR-0003** Priority Bus | hour_tick opt-in priority bus only；try-catch 隔离 | _OPT_IN_SIGNALS = [&"hour_tick"] D-5 协议 + R4 try-catch | 一致 | ✅ 显式 Depends On |
| **ADR-0012 vs ADR-0004** Save Schema | TimeCalendarSaveData v1（4 字段：version + current_day + current_season + is_residual） | ADR-0012 D-5 显式 time_scale **不**入 SaveData root（Alt-1 拒绝） | ADR-0004 D-1 STATIC_SLOTS 4 字段不增改 | ✅ 无冲突（time_scale 走 user profile） |
| **ADR-0012 vs ADR-0005** Atomic Write | user://settings.cfg ConfigFile 持久化 | D-5 显式注明 atomic write 不适用（user profile 级，非 game save） | atomic write + N=3 backup 仅适用 game save | ✅ 无冲突（路径分层正确） |
| **ADR-0012 vs ADR-0006** State Ownership | DayManager 拥有 5 字段 single writer | freeze_time/unfreeze_time 多源叠加协议作为 D-1 single writer 例外（state_ownership.day_state.referenced_by 增 ADR-0012） | D-1 single writer 原则 | ✅ 显式 Depends On（owner=DayManager） |
| **ADR-0012 vs ADR-0007** CI Lint | 6 待添加 lint 规则（R-LINT-CI-018..023） | charter 自陈待 ADR-0007 D-3 amendment 注册 | ADR-0007 D-3 amendment 路径开放 | ✅ 无冲突（enforcement 路径明确） |
| **ADR-0012 vs ADR-0008** Determinism | int(floor) 截断 / 单调性 | get_in_game_seconds_int() 直接复用 ADR-0008 D-1 协议 | D-1 + D-3 适用本 ADR 全部公式 | ✅ 显式 Depends On |
| **ADR-0012 vs ADR-0009** Dialogue Resume | walk-home cinematic PAUSE_MODE_STOP（菜单暂停 cinematic 停） | dialogue 走独立 unscaled timer + always process | **刻意不对称**（cinematic=被动观看，dialogue=玩家阅读；语义不同已自陈在 Alt-2 拒绝理由 + D-4 注解） | ✅ 无冲突（语义对称化是错误的） |
| **ADR-0012 vs ADR-0010** State Machine | DayLifecycle 7 phase + Season 4 value + residual freeze | 全部决策遵循 ADR-0010 D-4 charter | 一致 | ✅ 显式 Depends On |
| **ADR-0012 vs ADR-0011** Content/i18n | 无触面（time-calendar 是核心运行时，不涉及 content 管线） | — | — | ✅ 无触面 |

**刻意不对称项 2 处自陈复核**：

1. **cinematic PAUSE_MODE_STOP vs dialogue 独立 timer**（D-4 + Alt-2 拒绝理由）— 语义不同已明确：cinematic 是被动观看（玩家暂停 = 不想错过镜头），dialogue 是主动阅读（玩家暂停 = 暂时离开但要保持上下文）。
2. **time_scale → user profile vs game save**（D-5 + Alt-1 拒绝理由）— accessibility 联动是 GDD 设计意图（line 907 + AC line 1033），跨档继承层次正确。

### ADR Dependency Order — 拓扑更新

```
Foundation (no deps):
  1. ADR-0008 Determinism Charter
  2. ADR-0002 Autoload Load Order Charter

Foundation-dependent:
  3. ADR-0001 Save-Load End-to-End Budget        (requires nothing strict)
  4. ADR-0003 Priority Listener Bus Pattern      (requires ADR-0002)
  5. ADR-0006 State Ownership Charter            (requires ADR-0003)

Core:
  6. ADR-0004 Save Schema + Alias                (requires ADR-0006)
  7. ADR-0005 Atomic Write + Backup              (requires ADR-0004)
  8. ADR-0007 Editor Validation / CI Lint        (requires ADR-0004/0006/0008)
  9. ADR-0010 State Machine Charter              (requires ADR-0006)

Feature:
  10. ADR-0009 Dialogue Resume Carve-Out         (requires ADR-0003/0010)
  11. ADR-0011 Content/i18n Pipeline             (requires ADR-0001/0002/0007/0008)
  12. ADR-0012 Time-Calendar Charter (Proposed)  (requires ADR-0002/0003/0004/0006/0008/0009/0010)
```

- **0 unresolved deps**：ADR-0012 显式 Depends On 7 ADR（0002/0003/0004/0006/0008/0009/0010）全部 Accepted ✓ → promote 路径无阻塞
- **0 dependency cycle**

---

## Phase 5 — Engine Compatibility（Godot 4.6）

- **Version Consistency**: 12/12 ADR 引用 Godot 4.6 一致（ADR-0012 line 27 `## Engine Compatibility` 节填表完备）
- **Post-Cutoff API Conflicts**: 0
  - ADR-0012 使用 API：typed signal（4.5+ enforcement，4.6 baseline）/ ConfigFile（4.x stable）/ Tween + PAUSE_MODE_STOP（4.x stable）/ get_stack()（4.x stable）/ NOTIFICATION_WM_WINDOW_FOCUS_OUT（4.x stable，显式不订阅）
  - 全部 API 在 verified `breaking-changes.md` 中无破坏性变更，与 11 prior ADR 假设一致
- **Deprecated API References**: 0（grep deprecated-apis.md 全 ADR-0012 关键字无命中）
- **Missing Engine Compatibility Section**: 0（12/12 完备）
- **Specialist Findings**: lean 模式跳过 godot-specialist 二次 audit（v9 baseline 已 audit + ADR-0012 charter 自陈基于 verified breaking-changes.md 直接引用，0 推测；新 risk surface 仅为既有 4.6 stable API 组合，未触新边界）

---

## Phase 5b — GDD Revision Flags

**None** — ADR-0012 charter 仅将既有 GDD 决策点（time-calendar.md Rule 2/3/4/5/6 + AC line 1031/1033 + Player-Exposed Knobs line 907）升级为工程合同，不引入新 engine 行为假设；ADR-0012 全部 GDD 锚点已逐项标注。7 个 GDD 无需修订。

---

## Phase 6 — Architecture Document Coverage

`docs/architecture/control-manifest.md` — **当前为 v9 baseline（ADR-0001..0011 + R-LINT-CI-001..017）**：

- **ADRs Covered**: ADR-0001..ADR-0011（**待扩至 ADR-0012**）
- **Phase 6 Verdict**: 🟡 **Advisory** — manifest 落后 ADR-0012 一轮；建议下一 session 顺手 update：
  - "ADRs Covered" 扩至 ADR-0001..ADR-0012
  - 注入 ADR-0012 7 决策点的 7 锚点 + 3 cinematic 常量 + ConfigFile path/section/key
  - 预登记 R-LINT-CI-018..023 共 6 条 lint（待 ADR-0007 D-3 amendment 注册）
- **不阻塞 PASS**：control-manifest 是 enforcement 层（Phase 6 advisory），不计入 Phase 3 严格矩阵

---

## Phase 7 — Verdict

### 🟢 **PASS（90/119 = 75.6%，跨过 70% PASS 门槛 +5.6 pp）**

**理由**：v9 → v10 唯一 delta 为 ADR-0012 Time-Calendar Charter Proposed 落地，11 TR 全 GAP→COVERED（time-calendar-002/003/006/009/012/015/016/017/019/020/022），覆盖率 66.4% → **75.6%**，跨过 70% PASS 门槛 +5.6 pp。0 cross-ADR 冲突（66 配对累计），0 engine compatibility 问题，0 GDD 修订需求。ADR-0012 仍为 Proposed 状态，但覆盖率统计依据 ADR 实质内容（GDD Requirements Addressed 表 + 决策语义实质对应）而非 Status 字段，与 v6/v7/v8 计入 Proposed ADR 的判定一致。

### 触底 PASS 路径完整

| 阶段 | 操作 | 覆盖率 |
|---|---|---|
| v8 baseline | 11 ADR 全 Accepted + lint amendment | 66.4% |
| v9 incremental | 0 TR Δ（lint enforce 不增覆盖） | 66.4%（距 PASS 3.6 pp） |
| **v10 — ADR-0012 Proposed** | **+11 TR 翻转** | **75.6% ✓ PASS** |

### Blocking Issues

**无** — 0 cross-ADR 冲突 + 0 engine 风险 + 0 unresolved dep + 0 dependency cycle。

### Non-Blocking Recommendations（按 ROI）

1. **promote ADR-0012 Proposed → Accepted**（前置 7 ADR 全 Accepted ✓ → promote 无阻塞；status promote 不影响覆盖率但去除 Proposed 风险信号）
2. **ADR-0007 D-3 amendment 注册 R-LINT-CI-018..023**（6 条 lint：check_in_game_seconds_readers / check_typed_signal_callbacks / check_signal_signatures / check_signal_emit_loops / check_save_data_fields / check_reset_callers — 工程闭环，0 TR Δ）
3. **control-manifest update**：扩至 ADR-0012（advisory 同步）
4. **pre-existing YAML quote warning**：line 1306 forbidden_pattern `main_thread_save_sleep` 嵌套引号 "温柔"（历史问题，非 v10 引入；与上述 manifest/lint 同 session 顺手修）

### Required ADRs to Reach PASS

**无**（PASS 已达成）。继续向更高覆盖率推进的 ROI 排序 ADR 候选见下：

| 候选 | 目标 GAP TRs | 预期覆盖率 | 备注 |
|---|---|---|---|
| ADR-00XX Scene-Management Transition Contract | scene-management-002/003/004/009/013/015/016（5-7 TR） | +4.2~5.9 pp → 79.8~81.5% | location_loaded ↔ dialogue_entered + LocationID enum lock |
| ADR-00XX Resident-Profile Schema Lockdown | resident-profile-003/004/005/006/007/013/014（6-7 TR） | +5.0~5.9 pp → 80.6~81.5% | typed sub-Resource + sparse serialize |
| ADR-00XX Save-Load Detail（补遗） | save-load-004/015/017/021/023/027/028（4-6 TR） | +3.4~5.0 pp → 79.0~80.6% | 单 ADR 难涵盖，建议拆 2-3 ADR |

> 上述 3 候选均非 PASS 阻塞，可在 Production 阶段按 sprint 需要逐步引入。

---

## Phase 8 — Outputs（用户已批准全部三个文件）

- ✅ 本报告: `docs/architecture/architecture-review-2026-05-18-v10.md`
- ✅ `traceability-index.md` → v10（11 TR-time-calendar 行 ❌ Gap → ✅ Covered + ADR 列填 ADR-0012 D-X + Coverage Summary 79→90 / 40→29 + ADR Coverage Map 增 ADR-0012 行 + History 增 v10 行）
- ✅ `tr-registry.yaml` → last_updated 2026-05-18 + 增 v10 注释段（version 保留 7，0 TR 增删改 / 0 文本修订 / 0 deprecation）
- ✅ `active.md` → 追加 v10 session extract

---

## Phase 9 — Handoff

**Immediate actions**（按 ROI）:

1. **promote ADR-0012 Proposed → Accepted** — 前置依赖全 Accepted ✓，promote 路径无阻塞；可在本次 session 末尾或下一 session 一行 Status 修订完成
2. **`/gate-check pre-production`** — PASS verdict 已就绪 + 12 ADR 锚点完备 → 可推进至 Pre-Production gate（90/119 = 75.6% > 70% 阈值；0 blocking conflict；7 GDD 0 修订）
3. **`/create-epics`** — gate-check PASS 后进入 epics 拆分（按 architectural module，预期约 8-12 epics 对应 12 ADR 覆盖的系统）
4. **Sprint-time housekeeping**（非阻塞）：control-manifest update + ADR-0007 D-3 amendment (R-LINT-CI-018..023) + line 1306 YAML quote 修复，三者建议同 session 一次性处理

**Re-run trigger**: 任一新 ADR Proposed/Accepted 后或任一 GDD 修订后，重跑 `/architecture-review` 验证覆盖率回归。

---

## Reflexion

**无 🔴 CONFLICT 触发** — 不向 `docs/consistency-failures.md` 追加。本轮全部决策路径与 11 prior ADR 一致联锁 + 2 处刻意不对称已自陈拒绝理由。

## Session Extract Preview

- **Verdict**: 🟢 **PASS（75.6%）**
- **Requirements**: 119 total — **90 covered（+11）**, 0 partial, **29 gaps（−11）**
- **New TR-IDs registered**: None（registry version 7 保留，11 TR 早期已注册仅状态翻转）
- **GDD revision flags**: None
- **ADR delta**: ADR-0012 Time-Calendar Charter Proposed 落地（+11 TR / 0 冲突 / 0 engine 风险）
- **Coverage milestone**: time-calendar 系统首个 100% 覆盖（22/22）
- **Report**: docs/architecture/architecture-review-2026-05-18-v10.md

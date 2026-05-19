# Architecture Review — 2026-05-17 (v5, 6th run)

> **Mode**: full（增量评审 — v4 基线之上 ADR-0008 Proposed 新落地 + N=5 收口）
> **Engine**: Godot 4.6（pinned 2026-02-12）
> **Trigger**: `/architecture-decision determinism-charter` 完成 → ADR-0008 Proposed 落盘后回归 review
> **Prior reviews**: v1（10.1% / FAIL）、v2（18.5% / CONCERNS）、v3（43.7% / CONCERNS）、v4（48.7% / CONCERNS）
> **Inputs loaded**: 5 GDDs APPROVED + tr-registry.yaml v4（119 active TRs，本轮 2 条 requirement 文本修订：N=10 → N=5，IDs 不变） + 8 ADRs（ADR-0001..0007 Accepted ✓ + ADR-0008 Proposed） + registry/architecture.yaml v3（含 ADR-0008 新增 4 forbidden_patterns + 2 api_decisions + 1 interface） + engine-reference/godot/{VERSION, breaking-changes, deprecated-apis, current-best-practices, modules/×7}
> **Lean specialist consultation**: 沿用 v3/v4 约定，未额外 spawn specialist（ADR-0008 落盘期 godot-specialist 引擎兼容性审计已完成并入 ADR — D-2 String() / D-6 HashingContext + 5 Risks 增补）

---

## Verdict: 🟢 **CONCERNS（继续收敛 +2.6 pp，距 PASS 18.7 pp）**

- **61 covered (51.3%)** / 3 partial (2.5%) / 55 gaps (46.2%) — 较 v4 净 +3 covered、−1 partials、−2 gaps
- **0 cross-ADR 冲突**（8 ADR 两两 = 28 配对全锁定一致；ADR-0008 全程 normative reference + defense-in-depth 互补，零内容重叠）
- **0 engine compatibility 问题**（8/8 ADR 有 Engine Compatibility 节；ADR-0008 godot-specialist 5 Risks 已纳入；Post-Cutoff APIs: None — 引用的 HashingContext / StringName / Dictionary 迭代顺序均为 4.0 GA）
- **0 GDD revision flags（处理后）** — 本轮发现的 ADR↔GDD N count 不一致已在评审过程中通过修订 GDD + tr-registry 收口（用户决策："改 GDD/registry 为 N=5"）
- **8 ADR 落盘**：ADR-0001..0007 Accepted ✓ / ADR-0008 Proposed（v5 新增）
- **v4 attribution 修正**：TR-resident-profile-021 由 ADR-0007 R-LINT-EDITOR-011..024（lint）回退至 ADR-0008 D-6（重放协议语义）；ADR-0007 净覆盖修正为 5 项

### Verdict 收敛说明

v4 → v5 增量：ADR-0008（Determinism Charter）覆盖项目级确定性 7 个子规则（D-1 输入禁令 / D-2 仲裁 / D-3 迭代顺序 / D-4 帧序契约 / D-5 residual freeze / D-6 重放 harness 语义层 / D-7 forbidden patterns slot），收口 2 项长期 partial（TR-time-cal-010 / TR-resident-017），新覆盖 2 项 gap（TR-letter-data-006 / TR-letter-data-016），并通过 v4 attribution 修正使 TR-resident-profile-021 回归正确归属（ADR-0008 D-6）。

仍未达 70% PASS 门槛——剩余 gap 集中在 **Dialogue Resume / State Machine / Content-i18n / ADR-0007 余量 lint** 4 类语义契约 + 散落 GDD-detail。完成 Wave H（Dialogue Resume + State Machine + Content/i18n）后预期 ≈ 65–70%；加上 ADR-0008 D-7 → ADR-0007 D-2 R-DET-* 微修订与 ADR-0004/0006 微修订后 ≈ 70–75%。

---

## Phase 1 — Inputs

| 类别 | 数量 / 路径 |
|---|---|
| GDD APPROVED | 5（letter-data, time-calendar, scene-management, save-load, resident-profile）— 本轮 2 份修订（letter-data + resident-profile），仅 N=10 → N=5 文本替换，无设计变更 |
| ADRs | 8（ADR-0001 ~ ADR-0008；ADR-0008 本次新增 Proposed） |
| TR Registry | `tr-registry.yaml` v4 — 119 active TRs，**2 条 requirement 文本修订**（IDs 不变）：TR-letter-data-016 / TR-resident-profile-021 由 N=10 改为 N=5 |
| Architecture Registry | `docs/registry/architecture.yaml` v3（含 ADR-0008 新增 4 forbidden_patterns + 2 api_decisions + 1 interface） |
| Engine Reference | `docs/engine-reference/godot/`（VERSION 4.6 / breaking-changes / deprecated-apis / current-best-practices / 7 modules） |
| `consistency-failures.md` | 不存在 — 跳过 reflexion log append |
| `architecture.md` | 不存在 — Phase 6 跳过 |

---

## Phase 2 — TR Registry 状态

- 与 v4 同样 119 active / 0 deprecated 实体
- **本次 review 不触发 TR 新增 / 重命名 / deprecated mark**
- **本次 review 触发 2 条 requirement 文本修订**（同 ID 文字微调，对齐 ADR engineering 契约）：
  - TR-letter-data-016: "N=10 重放 SHA-256 ... 10 次哈希完全相同" → "N=5 重放 SHA-256 ... 5 次哈希完全相同"
  - TR-resident-profile-021: 同形修订
- registry version bump 3 → 4，last_updated 同日

---

## Phase 3 — Traceability Matrix

### Coverage by System（v5）

| 系统 | TRs | ✅ Full | ⚠ Partial | ❌ Gap | Δ vs v4 (covered) |
|---|---|---|---|---|---|
| letter-data | 22 | 13 | 0 | 9 | +2（TR-006 gap→full + TR-016 gap→full） |
| time-calendar | 22 | 9 | 0 | 13 | +1（TR-010 partial→full） |
| scene-management | 17 | 4 | 1 (TR-006) | 12 | 0 |
| save-load | 33 | 25 | 0 | 8 | 0 |
| resident-profile | 25 | 10 | 2 (TR-017, TR-023) → 重判后 1 (TR-023) | 14 → 12 | +1 净（TR-017 partial→full；v4 TR-021 修正为 ADR-0008 covered） |
| **TOTAL** | **119** | **61 (51.3%)** | **3 (2.5%)** | **55 (46.2%)** | **+3 covered net（+5 gross / −2 v4 修正）** |

### ADR-by-ADR Coverage 归属（v5）

| ADR | Status | 实际覆盖 TR-IDs（去重） | 计数 |
|---|---|---|---|
| ADR-0001 | Accepted ✓ | save-load-006/008/024/029/030, time-calendar-008/014, letter-data-008, scene-management-008/014, resident-profile-010/018 | 12 |
| ADR-0002 | Accepted ✓ | time-calendar-001, scene-management-001, save-load-001/032 | 4 |
| ADR-0003 | Accepted ✓ | letter-data-004/012, time-calendar-004/005/013/021, scene-management-005, save-load-005/030, resident-profile-016/020 | 11 |
| ADR-0004 | Accepted ✓ | save-load-002/011/012/031, letter-data-009/010/011, resident-profile-009/011/024/025, time-calendar-007, scene-management-008 | 13 |
| ADR-0005 | Accepted ✓ | save-load-007/009/010/013/014/020/032 | 7 |
| ADR-0006 | Accepted ✓ | letter-data-003/015/021, scene-management-011, resident-profile-019/022, save-load-003/019/022/025/033 | 11 |
| ADR-0007 | Accepted ✓ | save-load-016/018/019/026, letter-data-013, **(v5 修正：剔除 resident-profile-021)** | **5（v4 报告 6 → v5 修正 5）** |
| **ADR-0008** | **Proposed（v5 新增）** | **letter-data-006（gap→full）, letter-data-016（gap→full）, time-calendar-010（partial→full）, resident-profile-017（partial→full）, resident-profile-021（v4 attrib 修正：lint→hash protocol）** | **5 净新增 covered** |

> **v4 attribution 修正记录**：v4 报告把 TR-resident-profile-021（"N=5 重放 SHA-256 确定性"）计入 ADR-0007 R-LINT-EDITOR-011..024（resident-profile L1-L14 lint 流水线）；但 TR-021 文本是**重放 hash 协议**而非 **lint 流水线**——后者属于另一独立需求面。v5 把 TR-021 重判为 ADR-0008 D-6（fixture 范围 + canonical_form + N=5 hash 契约）覆盖，ADR-0007 净覆盖回退至 5 项；项目总 covered 计数不变（v4 已计入 1 项）。

### ADR-0008 严格收口判定

| TR-ID | v4 状态 | ADR-0008 收口规则 | v5 状态 | 判定理由 |
|---|---|---|---|---|
| TR-time-calendar-010 | ⚠ partial | D-5 residual signal-emit freeze（hour_tick / phase_changed / day_started / day_ended / late_night_* / walk_home_* 全不发射；season_started 仅 residual 激活瞬间一次） | **✅ covered** | ADR Consequences 明示收口；与 ADR-0006 D-5 形成 defense-in-depth（write-deny + signal-freeze 两道闸门） |
| TR-resident-profile-017 | ⚠ partial | D-1（输入禁令） + D-2（R3 字典序仲裁 charter 化） + D-3（fan-out sorted keys） | **✅ covered** | R1-R4 公式形成完整 deterministic envelope；ADR Consequences 明示收口 |
| TR-letter-data-006 | ❌ gap | D-1 + D-2（L3 三键仲裁 charter 化） + D-3 | **✅ covered** | L1-L4 全四公式 deterministic envelope；与 R1-R4 同款契约 |
| TR-letter-data-016 | ❌ gap | D-6 fixture 范围（含 ordered_signal_emission_log + ordered_effect_invocation_log）+ canonical_form + SHA-256 N=5 契约 | **✅ covered** | TR-016 已修订为 N=5（v5 收口）；fixture 范围与 TR 元组完全对齐 |
| TR-resident-profile-021 | ✅ covered（v4 ADR-0007 — **v5 修正为错误归属**） | D-6 fixture 范围（含 scheduled_leaves + ordered_signal_emission_log）+ N=5 契约 | **✅ covered（重新归属至 ADR-0008）** | TR-021 文本为重放协议 not lint；ADR-0008 D-6 是正确 owner |

### 剩余 Partial（3 项）

| TR-ID | 系统 | 仍缺什么 | 候选 ADR |
|---|---|---|---|
| TR-scene-management-006 | WalkingSceneSnapshot autoload-held（不进 SaveData root）显式 reference | ADR-0006 D-1 隐含但 ADR-0004 STATIC_SLOTS 未显式 cross-ref | **ADR-0004 D-1 加 1 行 normative reference**（小修订） |
| TR-resident-profile-023 | reload-only-static API 内部协议（语义层） | ADR-0007 仅 grep 调用点 | **ADR-0006 D-3 末段** 或 **control-manifest** |
| (none — 第 3 项已归零) | — | — | — |

注：v4 partial 列表 4 项 → v5 收 2 项（time-cal-010 + resident-017）。剩余 2 项均为微修订级（≤ 5 行 markdown），不需新 ADR。

### Top Gap Clusters（55 项 gap 分布）

| 集群 | 数量 | 候选 ADR | Engine Risk |
|---|---|---|---|
| Dialogue resume 协议 / carve-out | ~5 | Dialogue Resume ADR | MEDIUM |
| State machine 通用契约（letter / postman / residual 三处状态机） | ~4 | State Machine Charter ADR | LOW |
| Content/i18n pipeline（.po 工作流、locale 回退） | ~4 | Content/i18n ADR | LOW |
| ADR-0007 余量 lint（letter-data-017 / save-load-017 / scene-management-002 / resident-profile-003） | ~4 | ADR-0007 D-2 微修订 | LOW |
| ADR-0008 D-7 → ADR-0007 D-2 R-DET-* 微修订 | 0（注：D-7 forbidden patterns 已在本 ADR 锁语义；待 ADR-0007 D-2 注册 R-DET-001..004 lint 条目实现工程闭环） | ADR-0007 微修订 | LOW |
| 其余 GDD-detail（journal_excerpt 字数、postman 矩阵、Steam Deck 性能等） | ~38 | control-manifest + dev-story 间接覆盖 | — |

---

## Phase 4 — Cross-ADR Conflict Detection + Dependency Order

### 冲突检测（8 ADR 两两 = 28 配对）

🟢 **0 conflicts**。ADR-0008 全程 normative reference + 互补，零内容重叠：

| 维度 | Canonical Owner | ADR-0008 行为 |
|---|---|---|
| 帧序契约（priority bus） | ADR-0003 | D-4 normative reference，0 重定义 |
| Listener priority palette | ADR-0003 | D-4 引用，0 重定义 |
| Save root schema 形状 (STATIC_SLOTS) | ADR-0004 D-1 | D-6 fixture 字段顺序由 STATIC_SLOTS 决定（依赖关系，非冲突） |
| Atomic write phase 布局 | ADR-0005 | 不接触 |
| Residual write-deny（mutator 拒写） | ADR-0006 D-5 | D-5 互补：ADR-0006 锁 write 层 + ADR-0008 锁 signal 层 = defense-in-depth |
| Determinism harness 工程契约（runner / 报告格式） | ADR-0007 D-6 | D-6 normative reference 工程契约，本 ADR 锁语义层 fixture 范围 |
| Determinism forbidden patterns lint 注册 | ADR-0007 D-2 | D-7 提供 forbidden 列表，待 ADR-0007 D-2 微修订注册 R-DET-* lint |
| Determinism formula 语义（RNG / wall-clock / tie-break / iteration） | **ADR-0008（新 canonical owner）** | D-1/D-2/D-3 全权 |

### Dependency Order — Topological（含 ADR-0008）

```
Foundation (no deps):
  1. ADR-0001  Save-Load End-to-End Performance Budget  [Accepted ✓]

Core (depends on Foundation):
  2. ADR-0003  Priority Listener Bus Pattern             [Accepted ✓]
  3. ADR-0004  Save Schema + Version + Alias             [Accepted ✓]

Feature (depends on Core):
  4. ADR-0002  Autoload Load Order                        [Accepted ✓]
  5. ADR-0005  Atomic Write + Backup + Quarantine        [Accepted ✓]
  6. ADR-0006  State Ownership Charter                    [Accepted ✓]

Tooling / CI gate (depends on Foundation + Feature contracts):
  7. ADR-0007  Editor Validation / CI Lint Rules         [Accepted ✓]

Cross-cutting determinism semantics (depends on Core + Feature + Tooling):
  8. ADR-0008  Determinism Charter                        [Proposed — 依赖 ADR-0003 ✓ + ADR-0006 ✓ + ADR-0007 ✓ → 0 unresolved]
```

🟢 **0 cycles detected**。

### Unresolved Dependencies & Promote 解锁

| ADR | 阻塞理由 | 解锁路径 |
|---|---|---|
| **ADR-0008** | **0 unresolved**（前置 ADR-0003/0006/0007 全 Accepted ✓） | **可立即 promote 至 Accepted（Wave G）** |

### Recommended Promote Wave（v5 更新）

```
Wave A-F (v3-v4 完成):  ADR-0001..0007 → 全 Accepted ✓
Wave G (建议立即):       ADR-0008 → Accepted（无前置阻塞，覆盖 5 TR + 收口 2 partial）
Wave H+ (新写):
  - /architecture-decision dialogue-resume-carve-out  → ~5 TR
  - /architecture-decision state-machine-charter      → ~4 TR
  - /architecture-decision content-i18n-pipeline      → ~4 TR
微修订（与 promote 解耦，可任意时序）:
  - ADR-0004 D-1 加 normative reference → ADR-0006 D-1（收 TR-scene-management-006 partial→full）
  - ADR-0006 D-3 末段锁 reload-only-static API 协议（收 TR-resident-profile-023 partial→full）
  - ADR-0007 D-2 注册 R-DET-001..004 lint（实施 ADR-0008 D-7 → 工程闭环）
```

完成 Wave G 后预期覆盖率 = **51.3%**（promote 不增覆盖；解锁工程下游）
完成 Wave G + 微修订（含 R-DET-*）后预期 ≈ **53%**
完成 Wave H 全部（Dialogue / State Machine / Content-i18n）后预期 ≈ **70–75%**（PASS 门槛达成）

---

## Phase 5 — Engine Compatibility Audit

### Version & Section 完整性

| ADR | Engine 节 | 版本 | Knowledge Risk | Post-Cutoff APIs Used | Verification |
|---|---|---|---|---|---|
| ADR-0001 | ✓ | Godot 4.6 | HIGH | None | CI baseline.json + V-1~V-6 |
| ADR-0002 | ✓ | Godot 4.6 | MEDIUM | None | V-1~V-4 |
| ADR-0003 | ✓ | Godot 4.6 | HIGH | typed signals (4.5+), Callable, Array[Variant] (4.4+ GA) | BLOCKING ×5 + ADVISORY ×2 |
| ADR-0004 | ✓ | Godot 4.6 | HIGH | None | BLOCKING ×6 + ADVISORY |
| ADR-0005 | ✓ | Godot 4.6 | HIGH | None（显式避绕 4.4 FileAccess.store_* 改返回值） | BLOCKING ×6 + ADVISORY |
| ADR-0006 | ✓ | Godot 4.6 | LOW | None | BLOCKING ×4 + ADVISORY |
| ADR-0007 | ✓ | Godot 4.6 | LOW | None | 3 verification |
| **ADR-0008** | **✓** | **Godot 4.6** | **LOW** | **None**（HashingContext / StringName / Dictionary insertion-order / Time 单调时钟均为 4.0 GA） | **3 verification（headless HashingContext 字节级稳定 / Dictionary 迭代顺序跨编辑器 ↔ headless 一致 / StringName 字典序与 String() 等价）** |

### Deprecated API Cross-Check

🟢 **无 ADR 引用 deprecated API**。

ADR-0008 关键防御：D-2 强制 `String(name_a) < String(name_b)` 显式转换，避开 4.6 文档未明确的 StringName `<` 比较语义；D-3 跨系统 fan-out 强制 `dict.keys().sorted()` 即使 Godot 4.6 已保证 Dictionary insertion-order，作为防御性纪律。

### Post-Cutoff API 一致性

🟢 **无 ADR 间不一致假设**。

ADR-0008 godot-specialist 落盘期审计已纳入 5 Risks（StringName 排序未文档化 / Dictionary 跨平台 / utf8_buffer 编码 / wall-clock 双记账 / headless dummy driver）+ R-DET-002 lint 防御。

---

## Phase 5b — GDD Revision Flags（处理后）

🟢 **0 flags 残留**。

本轮 review 过程中发现 1 个 ADR↔GDD 数值不一致（用户已决策处理）：

| GDD | 假设（v4 之前） | 现实（ADR-0007/0008 D-6） | Action（v5 已执行） |
|---|---|---|---|
| design/gdd/letter-data-system.md §V-2 + Determinism AC | "N=10 重放 SHA-256" | "N=5 重放 SHA-256" | ✅ 全文替换 N=10 → N=5（5 处）+ tr-registry TR-letter-data-016 同步 |
| design/gdd/resident-profile.md §V-2 + Determinism AC | "N=10 重放 SHA-256" | "N=5 重放 SHA-256" | ✅ 全文替换 N=10 → N=5（13 处）+ tr-registry TR-resident-profile-021 同步 |

无设计变更（仅 N count 数字校准 + ADR engineering 契约对齐）。systems-index 不需 "Needs Revision" 标记。

---

## Phase 6 — `architecture.md`

不存在，跳过。

---

## Phase 7 — Output

### Top Blocking Issues（CONCERNS 级别，非 blocker）

无强制 blocker。建议但非强制：

1. **promote ADR-0008 → Accepted（Wave G）** — 0 前置阻塞；解锁后 control-manifest 可注册 R-DET-* slot
2. **ADR-0007 D-2 微修订**：注册 R-DET-001..004 lint 条目（实施 ADR-0008 D-7 → 工程闭环）
3. **ADR-0004 D-1 微修订**：1 行 normative reference → ADR-0006 D-1（收 TR-scene-management-006 partial→full）
4. **ADR-0006 D-3 末段微修订**：锁 reload-only-static API 内部协议（收 TR-resident-profile-023 partial→full）
5. **Wave H 启动**：3 个新 ADR（dialogue-resume-carve-out / state-machine-charter / content-i18n-pipeline）→ +13 covered → 距 PASS 门槛仅 ~5 pp

### Required Next ADRs（覆盖率 ROI 优先）

```
Wave H1 (~5 TR):  /architecture-decision dialogue-resume-carve-out
                  → letter-data-014/018, scene-management-010/017, time-calendar-018
Wave H2 (~4 TR):  /architecture-decision state-machine-charter
                  → letter-data-005, time-calendar-011, scene-management-012, resident-profile-015
Wave H3 (~4 TR):  /architecture-decision content-i18n-pipeline
                  → letter-data-001/002, resident-profile-001/002
```

---

## Phase 8 — Output Plan

### 写盘范围（用户已批准 [A]）

1. ✅ `docs/architecture/architecture-review-2026-05-17-v5.md` — 本报告
2. ✅ `docs/architecture/traceability-index.md` — 同步至 v5（4 partial→3 partial、+ ADR-0008 列、history append）
3. ✅ `production/session-state/active.md` — 追加 v5 Session Extract 片段
4. ✅ `design/gdd/letter-data-system.md` — N=10 → N=5（5 处替换）
5. ✅ `design/gdd/resident-profile.md` — N=10 → N=5（13 处替换）
6. ✅ `docs/architecture/tr-registry.yaml` — 2 条 requirement 文本修订 + version 3→4 + last_updated 注释

`docs/consistency-failures.md` 不存在 — 跳过 reflexion log append。

---

## v4 → v5 Delta 一览

| 维度 | v4 | v5 | Δ |
|---|---|---|---|
| Covered | 58（48.7%） | **61（51.3%）** | **+3（+2.6 pp）** |
| Partial | 4（3.4%） | 3（2.5%） | -1 |
| Gap | 57（47.9%） | 55（46.2%） | -2 |
| Accepted ADRs | 7 | 7 | 0 |
| Proposed ADRs | 0 | 1（ADR-0008） | +1 |
| Cross-ADR conflicts | 0 | 0 | 0 |
| Engine compat issues | 0 | 0 | 0 |
| GDD revision flags | 0 | 0（处理后） | 0 |
| TR registry version | 3 | 4 | +1（2 文本修订，0 ID 变更） |

### 覆盖率轨迹

```
11.7% (v0) → 10.1% (resident-profile +25 TR) → 18.5% (v2) → 43.7% (v3) → 48.7% (v4) → 51.3% (v5)
                                                                                          ↑
                                                                          +2.6 pp（ADR-0008 Proposed + N=5 收口 + v4 attribution 修正）
```

### 距 PASS（70%）路径

- 现状：51.3%（距 70% = 18.7 pp = 22 TR）
- Wave G（promote ADR-0008）：51.3%（不变；promote 不增覆盖）
- + ADR-0007 D-2 R-DET-* 微修订：~52%
- + ADR-0004/0006 微修订（2 partial 收口）：~53%
- + Wave H1+H2+H3（13 TR）：~64%
- + 散落 GDD-detail 收口（control-manifest 落地后间接覆盖 ~6-8 TR）：**~70–75% PASS**

---

## Verdict 终评

🟢 **CONCERNS — 距 PASS 18.7 pp**

- ADR-0008 落盘 + N=5 收口 + v4 attribution 修正：3 个动作合计 +2.6 pp，符合 ADR-0008 Acceptance 评估的 "+5 covered" 轨迹（其中 2 项为 partial 收口、3 项为新 covered，1 项为 v4 修正回流抵消 1）
- 8 ADR 全部进入 implementation-ready 路径（7 Accepted + 1 Proposed 0 阻塞）
- 剩余 partial 全部为微修订级（≤ 5 行 markdown / 1 lint 注册）
- 距 PASS 门槛仅 3 个新 ADR + 5 处微修订
- 推荐立即执行：promote ADR-0008（Wave G）+ ADR-0007 D-2 R-DET-* 微修订（工程闭环）


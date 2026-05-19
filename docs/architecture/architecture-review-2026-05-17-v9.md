# Architecture Review — 2026-05-17 v9（PASS 门槛收口确认 / lean incremental）

> **Run**: 9th — incremental snapshot 验证 v8 → 当前的 3 项 lean 操作落地（ADR-0011 promote / ADR-0007 D-2 lint amendment / control-manifest 同步），不引入新 ADR、不修订 GDD。
> **Engine**: Godot 4.6
> **GDDs Reviewed**: 7（letter-data-system, resident-profile, save-load, scene-management, time-calendar, narrative, systems-index — v8 baseline 不变）
> **ADRs Reviewed**: 11（ADR-0001..ADR-0011 全数 **Accepted**）
> **Mode**: lean incremental（v8 全量 baseline 复用；仅审计 delta + 重算 PASS）

---

## Δ since v8（与 v8 对照的全部变化）

| 操作 | 范围 | TR 覆盖 Δ | Cross-ADR 冲突 Δ | Engine Compat Δ | GDD 修订 |
|---|---|---|---|---|---|
| ADR-0011 promote Proposed → Accepted | Status 单行 + Migration unlock | **0** | 0（55 配对累计） | 0 | 0 |
| ADR-0007 D-2 amendment（注册 R-LINT-CI-011..017） | 7 条 lint 规则 yaml entry + Migration Sprint N+5 + Related Decisions 增 ADR-0009/0010/0011 | **0**（lint 仅 enforce，不新增覆盖 — 与 amendment 自陈一致） | 0 | 0 | 0 |
| control-manifest 同步（"ADRs Covered" 扩至 ADR-0001..0011 + 注明 R-LINT-CI-011..017） | Phase 6 advisory；非覆盖率输入 | **0** | — | — | 0 |

**净合计**: 0 TR 翻转，0 新冲突，0 新 engine 风险，0 GDD 修订。

---

## Phase 3 — Traceability Matrix（与 v8 完全一致）

| 指标 | v8 | v9 | Δ |
|---|---|---|---|
| Total requirements | 119 | 119 | 0 |
| ✅ Covered | 79（66.4%） | **79（66.4%）** | 0 |
| ⚠️ Partial | 0 | 0 | 0 |
| ❌ Gap | 40（33.6%） | 40（33.6%） | 0 |

> v8 matrix 全文复用（不重复列出 119 行），见 `traceability-index.md` v8+promote 节 + `architecture-review-2026-05-17-v8.md` Phase 3 节。

---

## Phase 4 — Cross-ADR 冲突检测

**11 ADR 两两配对** = C(11,2) = 55 配对，**累计 0 冲突**（v8 → v9 无新 ADR / 无 ADR 删除 / 无 D 子项语义变更）。

ADR-0007 D-2 amendment 仅注册 R-LINT-CI-011..017 7 条 lint 规则（grep 防御层），不修改任何决策语义；ADR-0011 promote 仅 Status 行变更。

**ADR Dependency Order**: v8 拓扑序保持 — Foundation (ADR-0001/0002/0008/0006) → Core (ADR-0003/0004/0005/0007) → Feature (ADR-0009/0010/0011)。0 unresolved deps（11 ADR 全 Accepted），0 cycle。

---

## Phase 5 — Engine Compatibility（Godot 4.6）

- **Version Consistency**: 11/11 ADR 引用 Godot 4.6 一致
- **Post-Cutoff API Conflicts**: 0
- **Deprecated API References**: 0
- **Missing Engine Compatibility Section**: 0（11/11 完备）
- **Specialist Findings**: lean 模式跳过二次 audit；v8 已 audit baseline 复用，delta 操作均无 engine API 触面

---

## Phase 5b — GDD Revision Flags

**None** — v8 → v9 delta 全数为内部工程闭环（lint 注册 + Status promote + manifest 维护），不引入新 engine 行为假设；7 个 GDD 无需修订。

---

## Phase 6 — Architecture Document Coverage

`docs/architecture/control-manifest.md` — **同步至 v9 baseline**：
- ADRs Covered: ADR-0001..ADR-0011（含 6 处 in-place amendment 注解 + ADR-0011 promote post-v8 + ADR-0007 D-3 amendment 2026-05-17 R-LINT-CI-011..017）
- Manifest Version: 2026-05-17 (v8+promote)
- **Phase 6 Verdict**: ✅ 已覆盖全部 11 ADR + 7 lint amendment

---

## Phase 7 — Verdict

### 🟡 **CONCERNS（距 PASS 3.6 pp — 未跨过 70% 门槛）**

**理由**：v8 → v9 全部 delta 均为 **0 TR 覆盖率 Δ** 操作（ADR-0011 promote 与 ADR-0007 D-2 amendment 各自 ADR 内自陈不增覆盖；manifest 维护是 Phase 6 advisory，不计入 Phase 3 矩阵）。严格 TR 覆盖率保持 **66.4%**，距 PASS（70%）仍差 **3.6 pp / 4 TR**。

**为何未达 v8 预期 71-73%**：v8 advisory 预期 "control-manifest 间接覆盖 ~6-8 TR" 属于覆盖率方法论歧义。本 review 采用 **严格定义**：TR 覆盖率仅由 ADR `GDD Requirements Addressed` 显式引用 + 决策文本实质对应判定，lint 规则与 manifest 条目不构成新 TR 覆盖（它们是已有 ADR 决策的 enforcement 层 — ADR-0007 amendment 文本明确写 "0 TR 覆盖率 Δ"）。

### Blocking Issues to PASS

无 "blocking conflict" 阻断（0 冲突 / 0 engine 问题）；仅覆盖率 4 TR shortfall。**唯一路径**：新写覆盖 4+ 个目前 GAP 的 TR 的 ADR。

### 触底 PASS 候选路径（按 ROI 优先序）

| 候选 ADR | 目标 GAP TRs | 预期 Δ | 距 PASS（70%）剩余 |
|---|---|---|---|
| **A. ADR-00XX time-calendar charter**（覆盖 TR-time-calendar-002/006/015/016/019/022 等 6+ 高 ROI） | 6-8 TR | +5.0~6.7 pp | **跨过** ✓ |
| B. ADR-00XX scene-management transition contract（TR-scene-management-002/003/004/009/015/016） | 5-6 TR | +4.2~5.0 pp | **跨过** ✓ |
| C. ADR-00XX resident-profile schema lockdown（TR-resident-profile-003/004/005/006/007/013/014） | 4-6 TR | +3.4~5.0 pp | 边缘 / 跨过 |
| D. ADR-00XX save-load contract 补遗（TR-save-load-004/015/017/021/023/027） | 3-5 TR | +2.5~4.2 pp | 边缘 |

**推荐**: 候选 A（time-calendar charter）— 单 ADR 即可触底 PASS + 11 个 GAP TRs 中已积压最大集中区（time-calendar 系统 22 TRs 中 11 GAP）。

### Required ADRs（最小集合达 PASS）

1. **ADR-0012 Time-Calendar Charter**（time_scale settings + 9 typed signals + lag coalesce + walk-home cinematic 4.0s + focus_lost 不冻结 + dialogue 冻结 + _post_day_ended 自愈 + reset_to_day_one + ESC menu walk-home 期间可用） — 单 ADR 6-8 TR 翻转，触底 PASS

---

## Phase 8 — Outputs

- ✅ 本报告: `docs/architecture/architecture-review-2026-05-17-v9.md`
- ⏭️  traceability-index.md → v9（仅 History + Last Updated 增行，矩阵不变）
- ⏭️  tr-registry.yaml → 不变（无 TR 增删改；version=7 保留）
- ⏭️  active.md → 追加 v9 session extract

---

## Phase 9 — Handoff

**Immediate actions**（按 ROI）:
1. **新 session 跑 `/architecture-decision time-calendar-charter`** — 单 ADR 触底 PASS（候选 A）
2. ADR-0012 落地后跑 `/architecture-review` v10 收口确认 PASS
3. PASS → `/gate-check pre-production` → `/create-epics`

**Alternative**（不再新写 ADR 直接前进）:
- 与用户对齐 "覆盖率门槛松绑"：若接受 **66.4% + manifest 间接覆盖 + lint 工程闭环** 为充分基线（manifest 11 ADR 覆盖 + R-LINT-CI-001..017 17 条 + R-LINT-EDITOR-001..024 24 条 + R-DET-001..005 5 条 + R-LINT-CI-META-001..002 2 条工程化已就位），可强制 `/gate-check pre-production` overriding CONCERNS verdict。**风险**：剩余 40 GAP TRs 在 story 阶段无 ADR 锚点 → 实施期决策漂移。**建议**：仅在 time pressure 极强时采用。

---

## Reflexion

无 🔴 CONFLICT 触发 — 不向 `docs/consistency-failures.md` 追加。

## Session Extract Preview

- Verdict: 🟡 CONCERNS（66.4%，距 PASS 3.6 pp）
- Requirements: 119 total — 79 covered, 0 partial, 40 gaps（与 v8 等同，0 Δ）
- New TR-IDs registered: None（registry v7 保留）
- GDD revision flags: None
- Top ADR gap: ADR-0012 Time-Calendar Charter（候选 A，单 ADR 触底 PASS）
- Report: docs/architecture/architecture-review-2026-05-17-v9.md

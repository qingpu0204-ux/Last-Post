# Architecture Review — 2026-05-17 (v7, 8th run)

> **Mode**: full（增量评审 — v6 / v6+promote 基线之上 ADR-0010 Accepted 新落地）
> **Engine**: Godot 4.6（pinned 2026-02-12）
> **Trigger**: `/architecture-decision state-machine-charter` 完成 → ADR-0010 Accepted 落盘 + 3 GDD propagate-design-change（normative reference 各 1 行 → ADR-0010 D-1/D-3/D-4）
> **Prior reviews**: v1（10.1% / FAIL）→ v2（18.5%）→ v3（43.7%）→ v4（48.7%）→ v5（51.3%）→ v5+amend（52.9%）→ v6（57.1%）→ v6+promote（57.1% / 9 ADR Accepted）
> **Inputs loaded**: 5 GDDs APPROVED（letter-data + scene-management + time-calendar 本 PR 各加 1 行 normative reference，无设计变更）+ tr-registry.yaml v5（119 active TRs）+ 10 ADRs（全 Accepted ✓）+ engine-reference/godot/{VERSION 4.6 / breaking-changes / deprecated-apis / current-best-practices / 8 modules}+ active.md（v6+promote+ADR-0010 baseline）
> **Lean specialist consultation**: 沿用 v3..v6 约定，未额外 spawn specialist（ADR-0010 创建期 godot-specialist engine compat audit 已落；charter 提炼非新 API 引用，Knowledge Risk LOW）

---

## Verdict: 🟢 **CONCERNS（继续收敛 +3.4 pp，距 PASS 9.5 pp）**

- **72 covered (60.5%)** / 0 partial / 47 gaps (39.5%) — 较 v6+promote 净 +4 covered、−4 gaps
- **0 cross-ADR 冲突**（ADR-0010 × 9 prior 9 个新 pair 全锁定一致；10 ADR 两两 = **45 配对**累计 0 冲突）
- **0 engine compatibility 问题**（10/10 ADR 有 Engine Compatibility 节；ADR-0010 charter 提炼非新 API 引用；Post-Cutoff APIs Used: None；Knowledge Risk LOW）
- **0 GDD revision flags**（同 PR propagate-design-change 已落 — letter-data-system.md 9 状态表上方 + scene-management.md § States and Transitions + time-calendar.md Rule 6 各 1 行 normative reference）
- **10 ADR 全 Accepted ✓**：ADR-0001..0010 — 已无 Proposed 风险信号；implementation-ready 信号全释放
- **TR registry**: 0 文本修订建议 / 0 ID 变更 / 0 deprecation；version bump 5 → 6（仅 last_updated + 注释）

### Verdict 收敛说明

v6+promote → v7 增量：ADR-0010（State Machine Charter）以 Pattern A（charter 提炼现有不变量）模式覆盖 3 个 state machine 的跨系统协同合同：
- **D-1** LetterState 9 态 + 18 转移完整表 + delivered 不可逆硬契约
- **D-2** delivered_unread → delivered 仅由 DialogueScene.scene_finished 触发（外部 mark_delivered 在 delivered_unread 状态被拒）
- **D-3** SceneManager 5 态 + 6 转移 + 重入保护 + transition_failed fallback FAMILY_HOME
- **D-4** DayLifecycle 7 态 + Season 4 值（MVP autumn）+ is_residual tri-state 跨 3 SM freeze 协同硬契约
- **D-5** 跨 state machine 帧序契约（提炼自 ADR-0001 D-2 + ADR-0003 R8 + ADR-0009 D-2 的 union，无新规则）

收口 4 项长期 GAP（letter-data-005 + scene-management-007/012 + time-calendar-011），未引入新 partial。

仍未达 70% PASS 门槛 — 剩余 47 gap 集中在 **Content/i18n / 散落 GDD-detail** 2 类。完成 Wave H3（Content/i18n Pipeline，~4 TR）+ control-manifest 刷新（间接覆盖 ~6-8 TR）+ ADR-0007 D-2 amendment 注册 R-LINT-CI-011..015（5 lint，0 TR Δ）后预期 ≈ 70-72% PASS（边缘命中）。

---

## Phase 1 — Inputs

| 类别 | 数量 / 路径 |
|---|---|
| GDD APPROVED | 5（letter-data, time-calendar, scene-management, save-load, resident-profile）— 本轮 letter-data + scene-management + time-calendar 同 PR propagate-design-change 各加 1 行 normative reference → ADR-0010 D-1/D-3/D-4，0 设计变更 |
| ADRs | 10（ADR-0001 ~ ADR-0010）— **全 Accepted ✓**；ADR-0009 v6+promote 阶段已 promoted；ADR-0010 v7 新增 Accepted |
| TR Registry | `tr-registry.yaml` v5 — 119 active TRs，本轮 0 新增 / 0 文本修订 / 0 deprecation |
| Architecture Registry | `docs/registry/architecture.yaml` v3（ADR-0010 同 PR 已同步 +1 interface state_machine_charter + 1 api_decision dialogue_scene_finished_unique_trigger + 3 forbidden_patterns + 4 referenced_by 增 ADR-0010） |
| Engine Reference | `docs/engine-reference/godot/`（VERSION 4.6 / breaking-changes / deprecated-apis / current-best-practices / 8 modules） |
| `consistency-failures.md` | 不存在 — 跳过 reflexion log append |
| `architecture.md` | 不存在 — Phase 6 跳过 |
| `control-manifest.md` | 存在（Manifest Version 2026-05-17，ADRs Covered: ADR-0001..0008）— 未含 ADR-0009/0010，建议下一轮 `/create-control-manifest update` 刷新 |

---

## Phase 2 — TR Registry 状态

- v5 → v7：119 active / 0 deprecated 实体不变
- **本次 review 不触发 TR 新增 / 重命名 / 文本修订 / deprecation**
- registry version bump 5 → 6，last_updated 2026-05-17（仅注释更新，0 ID 变更 / 0 文本修订）

> **理由**：ADR-0010 charter 提炼现有 GDD 不变量（letter-data L221-L262 9 状态表 / scene-management L182-L216 5 态表 / time-calendar Rule 6 + Rule 7），未引入任何新 TR；4 个 GAP→Covered 翻转的 TR（letter-data-005 / scene-management-007/012 / time-calendar-011）文本本就已对齐 ADR-0010 D-1/D-3/D-4 内容。

---

## Phase 3 — Traceability Matrix

### Coverage by System (v7)

| 系统 | TRs | ✅ Full | ⚠ Partial | ❌ Gap | Δ vs v6+promote (covered) |
|---|---|---|---|---|---|
| letter-data | 22 | 16 | 0 | 6 | +1（TR-005 GAP→full via ADR-0010 D-1） |
| time-calendar | 22 | 11 | 0 | 11 | +1（TR-011 GAP→full via ADR-0010 D-4） |
| scene-management | 17 | 9 | 0 | 8 | +2（TR-007 GAP→full via D-3+D-5；TR-012 GAP→full via D-3） |
| save-load | 33 | 25 | 0 | 8 | 0 |
| resident-profile | 25 | 11 | 0 | 14 | 0 |
| **TOTAL** | **119** | **72 (60.5%)** | **0 (0%)** | **47 (39.5%)** | **+4 covered net（−4 gaps）** |

### ADR-by-ADR Coverage 归属（v7）

| ADR | Status | 实际覆盖 TR-IDs（去重） | 计数 |
|---|---|---|---|
| ADR-0001 | Accepted ✓ | save-load-006/008/024/029/030, time-calendar-008/014, letter-data-008, scene-management-008/014, resident-profile-010/018 | 12 |
| ADR-0002 | Accepted ✓ | time-calendar-001, scene-management-001, save-load-001/032 | 4 |
| ADR-0003 | Accepted ✓ | letter-data-004/012, time-calendar-004/005/013/021, scene-management-005, save-load-005/030, resident-profile-016/020 | 11 |
| ADR-0004 | Accepted ✓ | save-load-002/011/012/031, letter-data-009/010/011, resident-profile-009/011/024/025, time-calendar-007, scene-management-006/008 | 14 |
| ADR-0005 | Accepted ✓ | save-load-007/009/010/013/014/020/032 | 7 |
| ADR-0006 | Accepted ✓ | letter-data-003/015/021, scene-management-011, resident-profile-019/022/023, save-load-003/019/022/025/033 | 12 |
| ADR-0007 | Accepted ✓ | save-load-016/018/019/026, letter-data-013 | 5 |
| ADR-0008 | Accepted ✓ | letter-data-006/016, time-calendar-010, resident-profile-017/021 | 5 |
| ADR-0009 | Accepted ✓ | letter-data-014/018, scene-management-010/017, time-calendar-018 | 5 |
| **ADR-0010** | **Accepted ✓ (新)** | **letter-data-005, scene-management-007/012, time-calendar-011** | **4** |

> 共享 TR：TR-save-load-030 由 ADR-0001 D-2 + ADR-0003 R8 共同覆盖；TR-save-load-032 由 ADR-0002 D-3 + ADR-0005 D-7 共同覆盖；TR-time-calendar-010 由 ADR-0006 D-5 + ADR-0007 R-LINT-EDITOR-015 + ADR-0008 D-5 三层 defense-in-depth 覆盖；TR-letter-data-006 由 ADR-0008 D-1 + D-2 + D-3 覆盖。
>
> **总覆盖去重核对**：12+4+11+14+7+12+5+5+5+4 = 79（含跨 ADR 重复）→ 去重后实际 covered TR 数 = **72**（与 Coverage by System 表 ✅ Full 列加总一致：16+11+9+25+11=72）。

### ADR-0010 翻转 4 TR 验证

| TR-ID | v6 状态 | v7 状态 | ADR-0010 锁定路径 |
|---|---|---|---|
| TR-letter-data-005 | ❌ Gap | ✅ Covered | D-1 9 状态 enum + 18 转移完整表（letter-data 18 实际转移精确化）+ delivered 不可逆硬契约 + D-2 delivered_unread → delivered 仅 DialogueScene.scene_finished 触发 |
| TR-scene-management-007 | ❌ Gap | ✅ Covered | D-3 5 态 + D-5 跨 SM 帧序契约联锁（walking 路径与 dialogue 路径在 SceneManager 5 态分支中互斥；D-5 帧序表确保互斥时序） |
| TR-scene-management-012 | ❌ Gap | ✅ Covered | D-3 5 态 enum + 6 转移完整表 + 重入保护硬契约 + transition_failed fallback FAMILY_HOME 硬契约 |
| TR-time-calendar-011 | ❌ Gap | ✅ Covered | D-4 DayPhase 7 态 + Season 4 值（MVP autumn）+ is_residual tri-state charter；residual freeze 跨 3 SM 协同硬契约 |

---

## Phase 4 — Cross-ADR 冲突检测 + 依赖排序

### Cross-ADR 冲突（ADR-0010 × 9 prior = +9 新配对，累计 45 配对）

| 配对 | 检测点 | 结论 |
|---|---|---|
| ADR-0010 × ADR-0001 | D-5 帧序表 vs day_ended 帧预算 | **一致** — D-5 跨 SM 帧序表是 ADR-0001 D-2 + ADR-0003 R8 + ADR-0009 D-2 的 union，无新规则 |
| ADR-0010 × ADR-0002 | autoload 拓扑 | **无交集**（ADR-0010 不涉及 autoload 列表 / 启动顺序） |
| ADR-0010 × ADR-0003 | priority bus palette + 同 priority 内顺序 | **一致** — D-5 同 priority 内顺序 undefined contract 锁定相同 palette 与 ADR-0003 R8 / scene-management L173 / time-calendar L597 |
| ADR-0010 × ADR-0004 | save schema | **无交集**（ADR-0010 不改 SaveData root / sub-Resource / version） |
| ADR-0010 × ADR-0005 | atomic write / backup / quarantine | **无交集** |
| ADR-0010 × ADR-0006 | state ownership | **联锁** — 每个 SM 的 owner 由 ADR-0006 D-1 锁（letter_state→LetterDataSystem / scene_state→SceneManager / day_state→DayManager），ADR-0010 D-1/D-3/D-4 charter 提炼自这些 owners；is_residual write-deny 与 D-4 freeze 镜像一致 |
| ADR-0010 × ADR-0007 | lint 规则 | **无冲突 / advisory** — D-2/D-4 仅 ADVISORY 建议下一轮在 ADR-0007 D-2 amendment 注册 R-LINT-CI-013（mark_delivered 调用方 grep）+ R-LINT-CI-014（dialogue path 在非 dialogue scene grep）+ R-LINT-CI-015（residual mutator grep）；本 ADR 不引入这些 lint 规则本身 |
| ADR-0010 × ADR-0008 | residual freeze 语义 | **联锁** — D-4 跨 3 SM frozen 是 ADR-0008 D-5 信号发射 freeze 的状态机层映射（语义层联动；3 SM 同时 frozen 是 single charter 而非 3 处镜像） |
| ADR-0010 × ADR-0009 | dialogue resume 帧序 | **联锁** — D-2 + D-3 + D-5 dialogue resume 帧序提炼自 ADR-0009 D-2 工程入口契约，无新规则；ADR-0009 promote 是 ADR-0010 的前置依赖（已满足） |

**结论**：0 cross-ADR 冲突；3 处显式联锁（ADR-0006 / ADR-0008 / ADR-0009）；10 ADR 两两 = **45 配对累计 0 冲突**（v6 36 + 本轮 +9 = 45）。

### ADR Dependency Graph（topological sort）

```
Foundation (no deps):
  1. ADR-0001 Save-Load End-to-End Performance Budget        Accepted ✓

Wave A:
  2. ADR-0003 Priority Listener Bus Pattern (← 0001)         Accepted ✓

Wave B / C:
  3. ADR-0002 Autoload Load Order Charter (← 0003)           Accepted ✓
  4. ADR-0004 Save Schema + Version + 5-Step Alias (← 0001)  Accepted ✓ (amended post-v5)

Wave D / E:
  5. ADR-0005 Atomic Write + Backup + Quarantine (← 0001+0004)  Accepted ✓
  6. ADR-0006 State Ownership Charter (← 0002+0003)             Accepted ✓ (amended post-v5)

Wave F:
  7. ADR-0007 Editor Validation / CI Lint Rules (← 0002+0004+0006) Accepted ✓ (amended post-v5)

Wave G:
  8. ADR-0008 Determinism Charter (← 0003+0006+0007)        Accepted ✓ (promoted post-v5)

Wave H1:
  9. ADR-0009 Dialogue Resume Carve-Out (← 0003+0004+0006+0008)   Accepted ✓ (promoted post-v6)

Wave H2 (本轮新增):
 10. ADR-0010 State Machine Charter (← 0003+0006+0008+0009)      Accepted ✓ (新)
```

- **0 unresolved dependencies**（10/10 全 Accepted ✓）
- **0 dependency cycles**
- **Recommended Implementation Order**: 与 topological sort 一致；所有前置依赖均已 Accepted，下游 stories 可在 ADR-0010 Accepted 后立即引用 D-1..D-5 编写 acceptance criteria

---

## Phase 5 — Engine Compatibility Cross-Check

### 检查矩阵

| 检查项 | 结果 | 备注 |
|---|---|---|
| Engine version 一致 | ✅ PASS | 10/10 ADR 全部声明 Godot 4.6（pinned 2026-02-12） |
| Engine Compatibility section 存在 | ✅ PASS | 10/10 ADR 全部存在 |
| Post-Cutoff APIs Used 一致 | ✅ PASS | 9/10 标记 None（含 ADR-0010）；ADR-0003 显式列出 4.5+ typed signal + 4.4+ typed array — 已在创建期 godot-specialist audit 通过 |
| Deprecated API 实际引用 | ✅ PASS | 0 actual usage —— grep 命中均为 "明令禁用 / forbidden / Never use" 上下文（control-manifest 索引清单 + ADR-0003/0007/0008 reference 节） |
| Stale version refs | ✅ PASS | 全部 4.6 |
| Post-cutoff API 冲突 | ✅ PASS | ADR-0010 不引入任何 post-cutoff API（仅 enum / match / signal.emit / typed signal 4.0+ 全程稳定） |

### Engine Specialist Consultation（lean review mode）

沿用 v3..v6 约定，未额外 spawn godot-specialist。理由：
- ADR-0010 创建期 godot-specialist audit 已落（charter authoring 阶段）；charter 提炼现有 GDD 不变量，Knowledge Risk LOW（不引入任何 4.4+ post-cutoff API）
- ADR-0009 在 v6+promote 阶段附 6 CR + 4 R audit log（CR-1..CR-6 修订已落 + R-6..R-9 risk 增补）
- 本次 review 是增量验证（ADR-0010 落地 + ADR-0009 promote 状态收敛），无新 ADR 创建
- 未来若新增 H3 content-i18n-pipeline ADR（涉及 4.5 CSV plural form + 4.5 AccessKit）需要重新 spawn godot-specialist

---

## Phase 5b — GDD Revision Flags

**0 revision flags**（同 PR propagate-design-change 已落，per active.md L406-L408）：
- `letter-data-system.md` 9 状态表上方 → 引 ADR-0010 D-1 + D-2
- `scene-management.md` § States and Transitions → 引 ADR-0010 D-3
- `time-calendar.md` Rule 6 → 引 ADR-0010 D-4

ADR-0010 是 charter 提炼层（不引入新 API、不改 GDD 数值），3 GDD 各 1 行 normative reference 已收口。

---

## Phase 6 — Architecture Document Coverage

`docs/architecture/architecture.md` 不存在 — 跳过 Phase 6（与 v1..v6 一致）。

> **Manifest Coverage 副观察**（advisory，非 Phase 6）: `docs/architecture/control-manifest.md` 头部仍写 "ADRs Covered: ADR-0001..ADR-0008"，未含 ADR-0009/0010；为预期状态（manifest 在 ADR-0008 amend 后刷新；ADR-0009 + ADR-0010 是 v6 之后落地）。下一步建议运行 `/create-control-manifest update` 同步至 10 ADR + 5 amendments + 跨 SM charter 提炼出的 4 个不变量 + D-5 帧序契约。

---

## Phase 7 — Architecture Review Report

### Traceability Summary

- **Total requirements**: 119
- ✅ **Covered**: 72 (60.5%)
- ⚠ **Partial**: 0 (0%)
- ❌ **Gaps**: 47 (39.5%)

### Coverage Gaps（47 项；按 ADR 候选聚类）

| 候选 ADR / 来源 | Gap TRs | 计数 | 优先级 |
|---|---|---|---|
| **Content/i18n Pipeline ADR**（Wave H3） | letter-data-001/002/017/020/022, resident-profile-001/002 | ~7 | HIGH（~70% 触底命中） |
| **Sub-Resource sparse / serialize sub-budget**（散落 ADR-0001 V-1 / ADR-0004 D-1） | letter-data-007, save-load-015, resident-profile-005/006/007/008 | ~6 | MEDIUM（control-manifest 间接覆盖） |
| **CanvasLayer 层级硬契约**（散落 control-manifest） | scene-management-009/013/015/016, save-load-027 | ~5 | MEDIUM（control-manifest 间接覆盖） |
| **Time-Calendar D-level 详节**（散落 control-manifest + dev-story） | time-calendar-002/003/006/009/012/015/016/017/019/020/022 | ~11 | LOW（多数 dev-story 落地间接覆盖） |
| **Resident-Profile schema 详节**（散落 control-manifest + lint） | resident-profile-003/004/008/012/013/014/015 | ~7 | LOW |
| **Save-Load detail**（散落 control-manifest + dev-story） | save-load-004/015/017/021/023/027/028 | ~7 | LOW |
| **Letter-Data ending-trigger 自愈** | letter-data-019 | ~1 | LOW |
| **Scene-Management cinematic 序列** | scene-management-002/003/004 | ~3 | LOW |

### Cross-ADR Conflicts

**0** — 10 ADR 两两 = 45 配对累计 0 冲突；3 处显式联锁（ADR-0006 / ADR-0008 / ADR-0009 with ADR-0010）

### ADR Dependency Order

10/10 全 Accepted ✓，0 unresolved deps，0 cycles（详 Phase 4）

### GDD Revision Flags

**None** — all GDD assumptions consistent with verified engine behaviour and accepted ADRs.

### Engine Compatibility Issues

**None** — 详 Phase 5

### Architecture Document Coverage

`architecture.md` not present — skipped. Control manifest covers ADR-0001..0008，建议下一轮刷新至 10 ADR。

---

### Verdict: 🟢 **CONCERNS（继续收敛 +3.4 pp，距 PASS 9.5 pp）**

- 8 路 review 历史下 verdict 评估的 "+4 covered" 轨迹
- 10 ADR 全 Accepted ✓ → 已无 Proposed 风险信号
- 0 cross-ADR 冲突 / 0 engine compatibility 问题 / 0 GDD revision flags（处理后）
- 距 PASS 门槛 ≤ 12 项 TR：
  - + Wave H3（content-i18n-pipeline ~7 TR）→ ~66.4%
  - + ADR-0007 D-2 amendment R-LINT-CI-011..015（5 lint，0 TR Δ）→ ~66.4%
  - + control-manifest 刷新间接覆盖 ~6-8 TR → ~71-73% PASS（边缘命中）

### Blocking Issues

**无**（CONCERNS 非 FAIL；10 ADR 全 Accepted，无任何 promote 阻塞）。

### Required ADRs（Prioritised）

1. **`/architecture-decision content-i18n-pipeline`** — Wave H3，预期覆盖 ~7 TR（letter-data-001/002/017/020/022 + resident-profile-001/002 i18n 协议 + 资源加载 + 性能 budgets + 工具链）→ 距 PASS 5.9 pp
2. **`/create-control-manifest update`** — manifest 刷新（同步至 10 ADR + 5 amendments + ADR-0010 4 个不变量 + D-5 帧序契约）；间接覆盖 ~6-8 TR + 触底 70% PASS 门槛
3. **ADR-0007 D-2 amendment** — 注册 R-LINT-CI-011..015 共 5 条 lint 规则（0 TR Δ，工程闭环 lint 防御网；与 control-manifest 刷新一起处理）

---

## Phase 8 — Handoff

### 推荐次轮动作（按 ROI）

1. **`/architecture-decision content-i18n-pipeline`**（Wave H3，~7 TR → ~66.4%）— 单 ADR 最大 ROI 增量
2. **`/create-control-manifest update`**（manifest 刷新；间接覆盖 ~6-8 TR → ~70-72% PASS 边缘命中）
3. **ADR-0007 D-2 amendment**（与 control-manifest 刷新一起处理；注册 R-LINT-CI-011..015 共 5 条 lint）
4. 全部完成后跑一次 `/architecture-review`（v8）收口确认 PASS，再 `/create-epics`

### Re-run 触发条件

- 每次新 ADR 写盘后 → 跑 `/architecture-review` 验证覆盖率提升
- 每次 GDD propagate-design-change 后 → 跑 `/architecture-review consistency` 验证残留 conflict
- Wave H3 完成 + control-manifest 刷新后 → 跑 `/architecture-review full` 评估是否触底 PASS
- Note: 不要在本会话跑 `/architecture-review`（reviewing agent 必须独立于 authoring context；在新 session 跑） — 本次 v7 已在 ADR-0010 创建后的新 session 执行，符合约定

---

## Companion Files Updated

- `docs/architecture/traceability-index.md` → v7（Coverage Summary 同步至 60.5% / 10 ADR Accepted / Coverage by System 4 TR 翻转 + ADR-0010 行 + History v7 行）
- `docs/architecture/tr-registry.yaml` → v6（仅 last_updated + 注释；0 ID 变更 / 0 文本修订 / 0 deprecation）
- `production/session-state/active.md` → 追加 Session Extract — /architecture-review 2026-05-17 (v7)

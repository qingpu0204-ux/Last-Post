# Architecture Review — 2026-05-17 (v4, 5th run)

> **Mode**: full（增量评审 — v3 基线之上 ADR-0007 Proposed 新落地）
> **Engine**: Godot 4.6（pinned 2026-02-12）
> **Trigger**: `/architecture-decision editor-validation-ci-lint` 完成 → ADR-0007 Proposed 落盘后回归 review
> **Prior reviews**: v1（10.1% / FAIL）、v2（18.5% / CONCERNS）、v3（43.7% / CONCERNS）
> **Inputs loaded**: 5 GDDs APPROVED + tr-registry.yaml v3（119 active TRs，无新增） + 7 ADRs + registry/architecture.yaml v2（含 ADR-0007 新增 3 forbidden_patterns + 1 interface + 2 api_decisions） + engine-reference/godot/{VERSION, breaking-changes, deprecated-apis, current-best-practices, modules/×7}
> **Lean specialist consultation**: 沿用 v2/v3 约定，未额外 spawn specialist（ADR-0007 落盘期 godot-specialist 引擎兼容性审计已完成并入 ADR）

---

## Verdict: 🟢 **CONCERNS（继续收敛 +5.0 pp，距 PASS 21.3 pp）**

- **58 covered (48.7%)** / 4 partial (3.4%) / 57 gaps (47.9%) — 较 v3 净 +6 covered、−2 partials、−4 gaps
- **0 cross-ADR 冲突**（7 ADR 两两 = 21 配对全锁定一致；ADR-0007 全程 enforce-only，零重定义）
- **0 engine compatibility 问题**（7/7 ADR 有 Engine Compatibility 节；godot-specialist 1 BLOCK + 1 CONCERN 已纳入 ADR-0007）
- **0 GDD revision flags**（ADR-0007 通过 `gdd_anchor` 字段反向引用，不改 GDD）
- **7 ADR 落盘**：ADR-0001 Accepted ✓ / ADR-0003 Accepted ✓ / ADR-0002 + 0004 + 0005 + 0006 + 0007 Proposed

### Verdict 收敛说明

v3 → v4 增量：ADR-0007（Editor Validation / CI Lint Rules）完整覆盖 5 个工程域规则（letter-data L1-L10、resident-profile L1-L14、save-load 4 lint、time-cal 1 lint、scene-mgmt autoload 双轨），同时通过 R-DET-HARNESS-001 提前锁定 Determinism ADR 的工程契约依赖。

仍未达 70% PASS 门槛——剩余 gap 集中在 **Determinism / Dialogue Resume / State Machine / Content-i18n** 4 类语义契约 ADR，加上 promote-only 流程（Wave B-F）。完成 Wave G（Determinism ADR）后预期 ≈ 53%；G–J 全部完成后 ≈ 70–75%。

---

## Phase 1 — Inputs

| 类别 | 数量 / 路径 |
|---|---|
| GDD APPROVED | 5（letter-data, time-calendar, scene-management, save-load, resident-profile） |
| ADRs | 7（ADR-0001 ~ ADR-0007；ADR-0007 本次新增 Proposed） |
| TR Registry | `tr-registry.yaml` v3 — 119 active TRs，**无新增 / 无 deprecated mark**（5 GDD 自 v3 后未修订） |
| Architecture Registry | `docs/registry/architecture.yaml` v2 + ADR-0007 新增（3 forbidden_patterns、1 interface lint_rules_yaml_registry、2 api_decisions） |
| Engine Reference | `docs/engine-reference/godot/`（VERSION 4.6 / breaking-changes / deprecated-apis / current-best-practices / 7 modules） |
| `consistency-failures.md` | 不存在 — 跳过 reflexion log append |
| `architecture.md` | 不存在 — Phase 6 跳过 |

---

## Phase 2 — TR Registry 状态

- 与 v3 完全相同：119 active / 0 deprecated 实体
- **本次 review 不触发 TR 新增 / 重命名 / deprecated mark**
- registry 仅 bump `last_updated` 注释行至 v4 review date

---

## Phase 3 — Traceability Matrix

### Coverage by System（v4）

| 系统 | TRs | ✅ Full | ⚠ Partial | ❌ Gap | Δ vs v3 (covered) |
|---|---|---|---|---|---|
| letter-data | 22 | 11 | 0 | 11 | +1（TR-013 gap→full） |
| time-calendar | 22 | 8 | 1 (TR-010) | 13 | 0 |
| scene-management | 17 | 4 | 1 (TR-006) | 12 | 0 |
| save-load | 33 | **25** | 0 | 8 | **+4**（TR-016/026 partial→full + TR-018/019 gap→full） |
| resident-profile | 25 | 10 | 2 (TR-017, TR-023) | 13 | +1（TR-021 gap→full） |
| **TOTAL** | **119** | **58 (48.7%)** | **4 (3.4%)** | **57 (47.9%)** | **+6 covered** |

### ADR-by-ADR Coverage 归属（v4）

| ADR | Status | 实际覆盖 TR-IDs（去重） | 计数 |
|---|---|---|---|
| ADR-0001 | Accepted ✓ | save-load-006/008/024/029/030, time-calendar-008/014, letter-data-008, scene-management-008/014, resident-profile-010/018 | 12 |
| ADR-0002 | Proposed | time-calendar-001, scene-management-001, save-load-001/032 | 4 |
| ADR-0003 | Accepted ✓ | letter-data-004/012, time-calendar-004/005/013/021, scene-management-005, save-load-005/030, resident-profile-016/020 | 11 |
| ADR-0004 | Proposed | save-load-002/011/012/031, letter-data-009/010/011, resident-profile-009/011/024/025, time-calendar-007, scene-management-008（schema 形状） | 13 |
| ADR-0005 | Proposed | save-load-007/009/010/013/014/020/032 | 7 |
| ADR-0006 | Proposed | letter-data-003/015/021, scene-management-011, resident-profile-019/022, save-load-003/019/022/025/033 | 11 |
| **ADR-0007** | **Proposed（v4 新增）** | **save-load-016（partial→full）, save-load-026（partial→full）, save-load-018, save-load-019, letter-data-013, resident-profile-021** | **6 净新增 covered** |
|  |  | + 二次 enforce：time-calendar-001（属 ADR-0002）, save-load-020（属 ADR-0005） | 0 计数 |

### ADR-0007 严格收口判定

| TR-ID | v3 状态 | ADR-0007 收口规则 | v4 状态 | 判定理由 |
|---|---|---|---|---|
| TR-save-load-016 | partial | R-LINT-CI-007（STATIC_SLOTS↔@export GUT 反射） | **covered** | 需求本质就是 CI lint；lint 落地即契约 |
| TR-save-load-026 | partial | R-LINT-CI-009（UX 禁词 grep） | **covered** | 需求本质就是 grep；grep 落地即契约 |
| TR-save-load-018 | gap | R-LINT-CI-006（slot snake_case rename grep） | **covered** | 需求本质就是 CI lint |
| TR-save-load-019 | gap | R-LINT-CI-008（user://save 字面量 grep） | **covered** | 需求本质就是 grep |
| TR-letter-data-013 | gap | R-LINT-EDITOR-001..010（10 条编辑器期 lint 流水线） | **covered** | 需求即 "编辑器加载期校验流水线"；ADR-0007 D-2 注册全 10 条 |
| TR-resident-profile-021 | gap | R-LINT-EDITOR-011..024（14 条 lint L1-L14） | **covered** | 需求即 L1-L14 lint；ADR-0007 D-2 注册全 14 条 |
| TR-time-calendar-010 | partial | R-LINT-EDITOR-015（校验 ResidualPhaseConfig.emit_signals_on_advance=false） | **仍 partial** | ADR-0007 lint 仅校验声明式 config flag；"运行时实际不发射" 的语义契约需 **ADR-0006 D-5 显式扩展** 或 **Determinism ADR** 锁定 |
| TR-resident-profile-023 | partial | R-LINT-CI-010（grep `ResourceLoader.load.*ResidentProfile` 必在 ResidentDataSystem.gd 内） | **仍 partial** | ADR-0007 仅 grep 调用点；reload_resources/reset_to_initial 的内部协议（重读什么、清除什么、与 ADR-0004 sub-Resource 关系）属 **ADR-0006 D-3 末段** 或控制清单 |
| TR-time-calendar-001 | covered (ADR-0002) | R-LINT-EDITOR-014 + R-LINT-UNIT-001 | covered（双重锁） | 计数不变 |
| TR-save-load-020 | covered (ADR-0005) | R-LINT-CI-005（debug_* 必在 OS.is_debug_build() 守卫） | covered（双重锁） | 计数不变 |

### 剩余 Partial（4 项）

| TR-ID | 系统 | 仍缺什么 | 候选 ADR |
|---|---|---|---|
| TR-time-calendar-010 | residual signal 不发射的**运行时语义** | ADR-0007 仅锁 config 声明，未锁 runtime 行为 | **Determinism ADR** 或 **ADR-0006 D-5 显式扩展** |
| TR-scene-management-006 | WalkingSceneSnapshot autoload-held（不进 SaveData root）显式 reference | ADR-0006 D-1 隐含但 ADR-0004 STATIC_SLOTS 未显式 cross-ref | **ADR-0004 D-1 加 1 行 normative reference**（小修订） |
| TR-resident-profile-017 | R1-R3 leave 双轴 / idempotent / 字典序排序 deterministic | 尚无 Determinism ADR | **Determinism ADR** |
| TR-resident-profile-023 | reload-only-static API 内部协议（语义层） | ADR-0007 仅 grep 调用点 | **ADR-0006 D-3 末段** 或 **control-manifest** |

### Top Gap Clusters（57 项 gap 分布）

| 集群 | 数量 | 候选 ADR | Engine Risk |
|---|---|---|---|
| 公式 deterministic（R1-R3, L1-L7, 日历计算 modulo） | ~5 | Determinism ADR | LOW |
| Dialogue resume 协议 / carve-out | ~4 | Dialogue Resume ADR | MEDIUM |
| State machine 通用契约（letter / postman / residual 三处状态机） | ~5 | State Machine Charter ADR | LOW |
| Content/i18n pipeline（.po 工作流、locale 回退） | ~4 | Content/i18n ADR | LOW |
| 其余 GDD-detail（journal_excerpt 字数、postman 矩阵等） | ~39 | control-manifest 收口（非 ADR-class） | — |

---

## Phase 4 — Cross-ADR Conflict Detection + Dependency Order

### 冲突检测（7 ADR 两两 = 21 配对）

🟢 **0 conflicts**。ADR-0007 全程 enforce-only，每个新维度均显式声明 canonical owner 指向其他 ADR：

| 维度 | Canonical Owner | ADR-0007 行为 |
|---|---|---|
| day_ended 整帧 P99 8.3 ms | ADR-0001 D-2 | 复用 V-1 CI baseline |
| Listener priority palette | ADR-0003 | 引用 + 0 重定义 |
| Autoload list / 加载偏序 | ADR-0002 D-1/D-2 | R-LINT-EDITOR-014 + R-LINT-UNIT-001 enforce 顺序 |
| Save root schema 形状 (STATIC_SLOTS) | ADR-0004 D-1 | R-LINT-CI-006/007 enforce 列表 |
| Atomic write phase 布局 | ADR-0005 | 不接触；仅 R-LINT-CI-005 enforce release-build debug API 守卫 |
| Residual write-deny | ADR-0006 D-5 | R-LINT-EDITOR-016 / R-LINT-CI-013 enforce slot 预留（D-2 注册占位） |
| Deserialize 协议（5-step alias） | ADR-0004 D-3 | R-LINT-CI-012 enforce alias 漂移检测 |
| Determinism harness **工程契约** | **ADR-0007 D-6（新 canonical owner）** | N=5、SHA-256、fixture 路径、报告格式 |
| Determinism 公式 **语义** | (TODO Determinism ADR) | ADR-0007 显式声明不锁；预留 R-DET-* slot |

### Dependency Order — Topological（含 ADR-0007）

```
Foundation (no deps):
  1. ADR-0001  Save-Load End-to-End Performance Budget  [Accepted ✓]

Core (depends on Foundation):
  2. ADR-0003  Priority Listener Bus Pattern             [Accepted ✓]
  3. ADR-0004  Save Schema + Version + Alias             [Proposed — 仅依赖 ADR-0001 ✓，可直接 promote]

Feature (depends on Core):
  4. ADR-0002  Autoload Load Order                        [Proposed — 依赖 ADR-0003 ✓，可 promote]
  5. ADR-0005  Atomic Write + Backup + Quarantine        [Proposed — 依赖 ADR-0001 ✓ + ADR-0004]
  6. ADR-0006  State Ownership Charter                    [Proposed — 依赖 ADR-0002 + ADR-0003 ✓]

Tooling / CI gate (depends on Foundation + Feature contracts):
  7. ADR-0007  Editor Validation / CI Lint Rules         [Proposed — 内容已就绪；promote 待 ADR-0002 或 0004 或 0006 任一首次 Accepted]
```

🟢 **0 cycles detected**。

### Unresolved Dependencies & Promote 解锁

| ADR | 阻塞理由 | 解锁路径 |
|---|---|---|
| ADR-0002 | 已解锁 — ADR-0003 Accepted | 直接 promote（**Wave C**） |
| ADR-0004 | 已解锁 — ADR-0001 Accepted | **ROI 最高的 promote 候选（Wave B）** |
| ADR-0005 | 等待 ADR-0004 Accepted | promote ADR-0004 后立即解锁（Wave E） |
| ADR-0006 | 等待 ADR-0002 Accepted | promote ADR-0002 后立即解锁（Wave F） |
| **ADR-0007** | **等待 0002/0004/0006 任一 Accepted**（ADR-0007 Ordering Note 显式声明：避免 lint 锁未核准契约） | **Wave B 或 C 完成后立即可 promote（Wave D）** |

### Recommended Promote Wave（v4 更新）

```
Wave A (v3 完成):   ADR-0003 → Accepted ✓
Wave B (建议立即):  ADR-0004 → Accepted（无前置阻塞，覆盖 13 TR）
Wave C (并列 B):   ADR-0002 → Accepted（无前置阻塞，覆盖 4 TR）
Wave D (待 B|C):   ADR-0007 → Accepted（v4 新增；解锁条件已就绪）
Wave E (待 B):     ADR-0005 → Accepted（依赖 ADR-0004）
Wave F (待 C):     ADR-0006 → Accepted（依赖 ADR-0002）
Wave G (新写):     /architecture-decision determinism-charter（收口 TR-time-cal-010 / TR-resident-017 余下 partial）
Wave H–J:          dialogue-resume-carve-out / state-machine-charter / content-i18n-pipeline
```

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
| **ADR-0007** | **✓** | **Godot 4.6** | **LOW** | **None**（`@tool` / `EditorPlugin` / `EditorInspectorPlugin` / `_validate_property` / `--headless --script` 全 4.0+ 稳定；`project.godot` autoload 段格式自 4.0 未变） | **3 verification（EditorInspectorPlugin._parse_begin 渲染 / lint_runner extends SceneTree exit code / Linux runner libfontconfig1+libxcursor1 依赖）** |

### Deprecated API Cross-Check

🟢 **无 ADR 引用 deprecated API**。

ADR-0007 关键防御：D-2 注册占位 R-LINT-FORBIDDEN-* 对 4.5 弃用的 String-based `connect("signal", obj, "method")` 模式做兜底 grep（与 ADR-0003 typed-signal 契约对齐）。

### Post-Cutoff API 一致性

🟢 **无 ADR 间不一致假设**。

ADR-0007 显式注释三类 godot-specialist 落地审计风险：
1. **R5 类**（API 实际行为）：`Resource._get_configuration_warnings()` 不存在 → 改 `validate() -> PackedStringArray` 普通方法
2. **R6 类**（headless --script 静默 no-op）：`lint_runner.gd extends SceneTree` 必须
3. **Linux runner 依赖**（4.5+ AccessKit 子系统）：`libfontconfig1` + `libxcursor1` apt install

### Stale Version References

🟢 **无**。7 ADR 全部明确 Godot 4.6。

### Engine Specialist Consultation

本次 review 沿用 v2/v3 约定 — 不再额外 spawn specialist subagent。ADR-0007 落盘期 godot-specialist 引擎兼容性审计已完成（产出 1 BLOCK + 1 CONCERN，全数纳入 ADR）。

---

## Phase 5b — GDD Revision Flags

🟢 **None — 0 GDD revision flags**。

逐项核对（v4 新增 ADR-0007）：

- ADR-0007 完全通过 `lint_rules.yaml::gdd_anchor` 字段**反向**引用 GDD 锚点，不修订 GDD 原文假设
- letter-data §7 编辑器加载期校验、resident-profile L1-L14、time-calendar Rule 1、save-load Rule 2.3/2.10/9 全部已是 ADR-0007 规则集的 source-of-truth；ADR-0007 D-7 失败 UX 文案显式指回 GDD 锚点
- 之前 v3 已验证的 6 维（性能预算、autoload 顺序、listener palette、save schema、atomic write、state ownership）全部一致

---

## Phase 6 — Architecture Document Coverage

`docs/architecture/architecture.md` 不存在 —— 跳过。预期在 Wave B-F 全部完成（ADR-0007 promote 后约 8 ADR 落地状态）后通过 `/create-architecture` 编纂统一架构文档。

---

## Required ADRs（按 ROI 优先级 v4 更新）

| 序 | 动作 | 类型 | 预期 Δ 覆盖 | Engine Risk |
|---|---|---|---|---|
| 1 | **promote ADR-0004 Proposed → Accepted** | 流程 | 0（已计入） | — |
| 2 | **promote ADR-0002 Proposed → Accepted** | 流程 | 0（已计入） | — |
| 3 | **promote ADR-0007 Proposed → Accepted**（待 1 或 2） | 流程 | 0（已计入） | — |
| 4 | **promote ADR-0005**（依赖 1） | 流程 | 0（已计入） | — |
| 5 | **promote ADR-0006**（依赖 2） | 流程 | 0（已计入） | — |
| 6 | **/architecture-decision determinism-charter** → Determinism ADR | 新写 | ~5（letter-data-006/016, resident-profile-017 完整化, time-calendar-009, time-cal-010 partial→full） | LOW |
| 7 | **/architecture-decision dialogue-resume-carve-out** → Dialogue ADR | 新写 | ~4（letter-data-014/018/019, scene-management-010） | MEDIUM |
| 8 | **/architecture-decision state-machine-charter** → State Machine ADR | 新写 | ~5（letter-data-005, time-calendar-011, scene-management-012, save-load-025 完整化, resident-profile-015） | LOW |
| 9 | **/architecture-decision content-i18n-pipeline** → Content/i18n ADR | 新写 | ~4（letter-data-001/002, resident-profile-001/002） | LOW |
| 10 | **ADR-0004 D-1 微修订**：加 1 行 normative reference → ADR-0006 D-1（WalkingSceneSnapshot autoload-held） | 微修 | TR-scene-management-006 partial→full（+1） | — |
| 11 | **ADR-0006 D-3 末段** 显式锁 reload-only-static API 协议 | 微修 | TR-resident-profile-023 partial→full（+1） | — |

完成 Wave B–F 后预期覆盖率 ≈ **48.7%**（promote 不增覆盖；解锁工程下游）
完成 Wave G（Determinism）+ 微修 10/11 后预期 ≈ **55%**
完成 Wave G–J 全部 + 微修后预期 ≈ **70–75%**（PASS 门槛达成）

---

## Blocking Issues

CONCERNS 级别，无 blocker。建议但非强制：

1. promote ADR-0004 → Accepted（ROI 最高，无前置阻塞 — Wave B）
2. promote ADR-0002 → Accepted（解锁 ADR-0006 链 — Wave C）
3. promote ADR-0007 → Accepted（Wave D — 待 Wave B 或 C 完成）

---

## Next Action（用户选择）

- **A**：promote ADR-0004 + ADR-0002 至 Accepted（解锁 Wave D-F；本次会解锁 ADR-0007 的 promote 路径）
- **B**：`/architecture-decision determinism-charter` → Determinism ADR（直接收口 2 个剩余 partial + 5 个 gap）
- **C**：先做 ADR-0004 / ADR-0006 微修订（10/11 行 normative reference）—— 几行 markdown 收口 2 partial
- **D**：跑 `/gate-check pre-production`（当前 48.7% 距 70% 门槛仍有 21.3 pp 差，预计 FAIL）

## v3 → v4 校正记录

- v4 新增 ADR-0007 Proposed，净 +6 covered（其中 4 partial→full 中严格判定有 2 项仍属 partial：TR-time-cal-010 / TR-resident-023，因 ADR-0007 仅提供 enforcement 层而非语义契约）
- 此前 v3 partial 列表（6 项）现为 4 项（time-cal-010 / scene-mgmt-006 / resident-017 / resident-023）
- registry/architecture.yaml v2 由 ADR-0007 落盘期同步新增 6 条目（3 forbidden + 1 interface + 2 api_decisions）
- TR Registry 内容、版本号、Active TR 数（119）相对 v3 完全无变化

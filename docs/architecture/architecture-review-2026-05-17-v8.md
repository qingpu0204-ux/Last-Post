# Architecture Review — 2026-05-17 (v8, 9th run)

> **Mode**: full（增量评审 — v7 基线之上 ADR-0011 Content/i18n Pipeline Proposed 新落地）
> **Engine**: Godot 4.6（pinned 2026-02-12）
> **Trigger**: `/architecture-decision content-i18n-pipeline` 完成 → ADR-0011 Proposed 落盘（lean 模式：TD-ADR 跳过；engine compat 节基于 verified breaking-changes.md 直接引用，未 spawn godot-specialist 二次 audit）+ registry v3→v4 同步 + 0 GDD 修订（所有引用名称 1:1 一致）
> **Prior reviews**: v1（10.1% / FAIL）→ v2（18.5%）→ v3（43.7%）→ v4（48.7%）→ v5（51.3%）→ v5+amend（52.9%）→ v6（57.1%）→ v6+promote（57.1%）→ v7（60.5% / 10 ADR Accepted）
> **Inputs loaded**: 5 GDDs APPROVED + tr-registry.yaml v6（119 active TRs）+ 11 ADRs（10 Accepted + ADR-0011 Proposed）+ engine-reference/godot/ + active.md baseline
> **Lean specialist consultation**: 沿用 v3..v7 约定，未额外 spawn specialist（ADR-0011 创建期采 lean 模式；MEDIUM Knowledge Risk 仅在 Alt-4 reject 路径，accept 路径全 LOW）

---

## Verdict: 🟢 **CONCERNS（继续收敛 +5.9 pp，距 PASS 3.6 pp — 进入命中区）**

- **79 covered (66.4%)** / 0 partial / 40 gaps (33.6%) — 较 v7 净 +7 covered、−7 gaps
- **0 cross-ADR 冲突**（ADR-0011 × 10 prior 10 个新 pair 全锁定一致；11 ADR 两两 = **55 配对**累计 0 冲突）
- **0 engine compatibility 问题**（11/11 ADR 有 Engine Compatibility 节）
- **0 GDD revision flags**（ADR-0011 与 letter-data / resident-profile / save-load 现有命名 1:1 一致）
- **10/11 ADR Accepted + 1 Proposed**（ADR-0011 待 promote；4 前置依赖 ADR-0001/0002/0007/0008 ✓ 全 Accepted → 0 unresolved，路径无阻塞）
- **TR registry**: 0 文本修订 / 0 ID 变更 / 0 deprecation；version bump 6 → 7

### Verdict 收敛说明

v7 → v8 增量：ADR-0011（Content / i18n Pipeline）以 lean review 模式覆盖 letter-data + resident-profile 两大 Foundation 系统的 5 个跨 ADR 协议尚未技术锁定的关键问题：

- **D-1** 内容仓库目录契约（content/{letters,residents,i18n}/ 三子目录 + {id}_{locale}.md 路径派生 + sidecar 命名 + writer/programmer 路径不交叉）
- **D-2** 文本加载 + 缓存协议（body .md 永久缓存 ≤ 100KB + i18n_key 直调 tr()/TranslationServer，不引入 I18nService 包装层）
- **D-3** 热重载协议（dev-only：reload_letter_registry() / reload_resources() 双 API 同形 + OS.is_debug_build() 守卫 + runtime per_state 不动）
- **D-4** 构建期 sidecar 扫描门（R-LINT-CI-016 status 校验 + R-LINT-CI-017 i18n_key 全解析，挂入 ADR-0007 lint_runner.gd）
- **D-5** 性能预算（Steam Deck baseline：body-text first-load P95 ≤ 16ms / cached ≤ 0.1ms / L1 ≤ 2ms / serialize ≤ 0.7ms）

收口 7 项长期 GAP（letter-data-001/002/017/020/022 + resident-profile-001/002），未引入新 partial。

距 PASS 70% 门槛 ≤ 5 项 TR — 剩余 40 gap 集中在 散落 GDD-detail / Sub-Resource sparse / CanvasLayer 层级 3 类。完成 promote ADR-0011 + /create-control-manifest update + ADR-0007 D-3 amendment 注册 R-LINT-CI-011..017 共 7 条 lint 后预期 ≈ **71-73% PASS（命中区）**。


---

## Phase 1 — Inputs

| 类别 | 数量 / 路径 |
|---|---|
| GDD APPROVED | 5（letter-data, time-calendar, scene-management, save-load, resident-profile）— 本轮 **0 GDD 修订**（ADR-0011 与现有命名 1:1 一致；Migration Plan 步骤 4 propagate 为后续 ADVISORY 任务） |
| ADRs | 11（ADR-0001 ~ ADR-0011）— 10 Accepted ✓ + 1 Proposed（ADR-0011）；4 前置依赖 ADR-0001/0002/0007/0008 ✓ 全 Accepted |
| TR Registry | tr-registry.yaml v6 — 119 active TRs，本轮 0 新增 / 0 文本修订 / 0 deprecation |
| Architecture Registry | docs/registry/architecture.yaml v3 → v4（ADR-0011 同 PR 已同步 +1 interface + 2 api_decisions + 1 forbidden_pattern + 1 performance_budget） |
| Engine Reference | docs/engine-reference/godot/ — ADR-0011 显式引用 breaking-changes.md L21-22（Localization）/ L36-37（Accessibility）/ L52（FileAccess.store_* 返 bool）+ modules/ui.md（live translation preview） |
| consistency-failures.md | 不存在 — 跳过 reflexion log append |
| architecture.md | 不存在 — Phase 6 跳过 |
| control-manifest.md | 存在（Manifest Version 2026-05-17，ADRs Covered: ADR-0001..0008）— **未含 ADR-0009/0010/0011**，下一步建议运行 /create-control-manifest update 同步至 11 ADR |

---

## Phase 2 — TR Registry 状态

- v6 → v8：119 active / 0 deprecated 实体不变
- **本次 review 不触发 TR 新增 / 重命名 / 文本修订 / deprecation**
- registry version bump 6 → 7，last_updated 2026-05-17（仅注释更新，0 ID 变更）

> **理由**：ADR-0011 GDD Requirements Addressed 表精确覆盖 7 个既有 TR（letter-data-001/002/017/020/022 + resident-profile-001/002），所有 TR 文本本就已对齐 ADR-0011 D-1..D-5 内容。未引入任何新 TR / 重命名 / 文本修订。

---

## Phase 3 — Traceability Matrix

### Coverage by System (v8)

| 系统 | TRs | ✅ Full | ⚠ Partial | ❌ Gap | Δ vs v7 (covered) |
|---|---|---|---|---|---|
| letter-data | 22 | 21 | 0 | 1 | +5（TR-001/002/017/020/022 全 GAP→full） |
| time-calendar | 22 | 11 | 0 | 11 | 0 |
| scene-management | 17 | 9 | 0 | 8 | 0 |
| save-load | 33 | 25 | 0 | 8 | 0 |
| resident-profile | 25 | 13 | 0 | 12 | +2（TR-001/002 全 GAP→full） |
| **TOTAL** | **119** | **79 (66.4%)** | **0 (0%)** | **40 (33.6%)** | **+7 covered net（−7 gaps）** |

### ADR-by-ADR Coverage 归属（v8）

| ADR | Status | 实际覆盖 TR-IDs（去重） | 计数 |
|---|---|---|---|
| ADR-0001 | Accepted ✓ | save-load-006/008/024/029/030, time-calendar-008/014, letter-data-008, scene-management-008/014, resident-profile-010/018 | 12 |
| ADR-0002 | Accepted ✓ | time-calendar-001, scene-management-001, save-load-001/032 | 4 |
| ADR-0003 | Accepted ✓ | letter-data-004/012, time-calendar-004/005/013/021, scene-management-005, save-load-005/030, resident-profile-016/020 | 11 |
| ADR-0004 | Accepted ✓ (amended post-v5) | save-load-002/011/012/031, letter-data-009/010/011, resident-profile-009/011/024/025, time-calendar-007, scene-management-006/008 | 14 |
| ADR-0005 | Accepted ✓ | save-load-007/009/010/013/014/020/032 | 7 |
| ADR-0006 | Accepted ✓ (amended post-v5) | letter-data-003/015/021, scene-management-011, resident-profile-019/022/023, save-load-003/019/022/025/033 | 12 |
| ADR-0007 | Accepted ✓ (amended post-v5) | save-load-016/018/019/026, letter-data-013 | 5 |
| ADR-0008 | Accepted ✓ (promoted post-v5) | letter-data-006/016, time-calendar-010, resident-profile-017/021 | 5 |
| ADR-0009 | Accepted ✓ (promoted post-v6) | letter-data-014/018, scene-management-010/017, time-calendar-018 | 5 |
| ADR-0010 | Accepted ✓ (post-v6) | letter-data-005, scene-management-007/012, time-calendar-011 | 4 |
| **ADR-0011** | **Proposed (新)** | **letter-data-001/002/017/020/022, resident-profile-001/002** | **7** |

> ADR-0011 7 TR 全为干净 GAP→Covered 翻转（v7 baseline 全 Gap，无 partial / 无重复归属）。

### ADR-0011 翻转 7 TR 验证

| TR-ID | v7 状态 | v8 状态 | ADR-0011 锁定路径 |
|---|---|---|---|
| TR-letter-data-001 | ❌ Gap | ✅ Covered | D-1 仓库契约（content/letters/{id}_{locale}.md 路径模板）+ D-2 缓存策略（按需 + 永久缓存）+ D-3 reload_letter_registry dev-only |
| TR-letter-data-002 | ❌ Gap | ✅ Covered | D-1 仓库契约（content/i18n/letters_zh.po）+ D-2 i18n_key 解析（tr() 直连 TranslationServer）+ D-4 R-LINT-CI-017 build-time 校验 |
| TR-letter-data-017 | ❌ Gap | ✅ Covered | D-4 R-LINT-CI-016 + check_monologue_status.gd 算法 status ∉ {polished, locked} → quit(1) + reject_build failure_mode |
| TR-letter-data-020 | ❌ Gap | ✅ Covered | D-3 OS.is_debug_build() 守卫 + _letter_body_text_cache.clear() + LetterRegistry .tres 重读 + per_letter_state runtime 不动 + R-3 双层防御 |
| TR-letter-data-022 | ❌ Gap | ✅ Covered | D-5 性能预算表（body-text first-load P95 ≤ 16ms / cached read ≤ 0.1ms / L1 ≤ 2ms / serialize ≤ 0.7ms + P99 1.5x + Steam Deck 真机 fixture） |
| TR-resident-profile-001 | ❌ Gap | ✅ Covered | D-1 仓库契约（content/residents/{id}_{locale}.md + section 三段 YAML front-matter）+ D-2 同形缓存（_resident_body_text_cache）+ D-3 reload_resources dev-only |
| TR-resident-profile-002 | ❌ Gap | ✅ Covered | D-1 仓库契约（content/i18n/residents_zh.po）+ D-2 i18n_key 解析（与 letter-data 同形）+ D-4 R-LINT-CI-017 同款 build-time 校验覆盖 residents_zh.po |


---

## Phase 4 — Cross-ADR 冲突检测 + 依赖排序

### Cross-ADR 冲突（ADR-0011 × 10 prior = +10 新配对，累计 55 配对）

| 配对 | 检测点 | 结论 |
|---|---|---|
| ADR-0011 × ADR-0001 | D-5 body-text first-load 16ms 挂入 foundation tier 子预算 | **联锁一致** — ADR-0011 Depends On 表显式声明 ADR-0001 perf budget tier；预算分解符合 ADR-0001 D-1 资格封闭原则 |
| ADR-0011 × ADR-0002 | autoload 拓扑 | **联锁一致** — ADR-0011 D-2 + D-3 复用现有 letter-data + resident-profile 两个 autoload；显式 Constraints 段写明"不新增 autoload"（与 forbidden_pattern extra_autoload_without_adr 一致） |
| ADR-0011 × ADR-0003 | priority bus / listener palette | **无交集** — ADR-0011 内容层不涉及 day_ended/season_ended 等 priority listener 注册 |
| ADR-0011 × ADR-0004 | save schema | **无交集** — ADR-0011 显式 Constraints 段"不重读 main.res"（与 save-load Rule 8 D8 锁联锁）；hot reload 仅作用于内容资源（.tres / .md / .po），与存档迁移正交 |
| ADR-0011 × ADR-0005 | atomic write / backup / quarantine | **无交集** — ADR-0011 不写存档文件 |
| ADR-0011 × ADR-0006 | state ownership | **无交集** — i18n 静态资源只读，不涉及 mutation 写权限边界；letter-data + resident-profile autoload 已是 owner |
| ADR-0011 × ADR-0007 | lint 规则 | **联锁（mutual reference 非循环）** — ADR-0011 D-4 注册 R-LINT-CI-016（check_monologue_status.gd）+ R-LINT-CI-017（check_i18n_keys.gd）到 ADR-0007 lint_rules.yaml + lint_runner.gd；ADR-0011 Ordering Note 显式声明"挂接点已在 ADR-0007 D-2 amendment 待办列表声明，本 ADR 写完后 ADR-0007 D-3 amendment 一次性锁定"；非循环依赖 |
| ADR-0011 × ADR-0008 | determinism / gameplay-state 边界 | **联锁一致** — ADR-0011 D-3 显式声明"reload 路径不能影响确定性"（不读 mtime / wall-clock）；hot reload 仅在 dev console 命令显式触发；Steam Deck SD 卡 IO 不可在游戏循环内做 mtime 检查；与 ADR-0008 D-1 gameplay-state 路径解耦 |
| ADR-0011 × ADR-0009 | dialogue resume | **无交集** — ADR-0011 内容层；ADR-0009 状态机协议层 |
| ADR-0011 × ADR-0010 | state machine | **无交集** — ADR-0011 内容层；ADR-0010 状态机 charter 层 |

**结论**：0 cross-ADR 冲突；4 处显式联锁（ADR-0001 perf budget tier + ADR-0002 autoload 锁 + ADR-0007 lint runner mutual reference + ADR-0008 D-1 gameplay-state 边界）；11 ADR 两两 = **55 配对累计 0 冲突**（v7 45 + 本轮 +10 = 55）。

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

Wave H2:
 10. ADR-0010 State Machine Charter (← 0003+0006+0008+0009)      Accepted ✓ (post-v6)

Wave H3 (本轮新增):
 11. ADR-0011 Content/i18n Pipeline (← 0001+0002+0007+0008)      Proposed (新)
```

- **ADR-0011 Depends On**: ADR-0001 (perf budget tier) + ADR-0002 (autoload 锁) + ADR-0007 (lint runner host) + ADR-0008 D-1 (gameplay-state 路径)
- **4 前置依赖全 Accepted ✓ → 0 unresolved dependencies**
- **0 dependency cycles**
- **Promote 路径无阻塞**：ADR-0011 Proposed → Accepted 可立即执行
- **Stories 下游影响**：ADR-0011 仍 Proposed 时，引用其的 stories 自动 BLOCKED（per docs/CLAUDE.md "stories referencing a Proposed ADR are auto-blocked"）；promote 即解除

---

## Phase 5 — Engine Compatibility Cross-Check

### 检查矩阵

| 检查项 | 结果 | 备注 |
|---|---|---|
| Engine version 一致 | ✅ PASS | 11/11 ADR 全部声明 Godot 4.6（pinned 2026-02-12） |
| Engine Compatibility section 存在 | ✅ PASS | 11/11 ADR 全部存在 |
| Post-Cutoff APIs Used 一致 | ✅ PASS | ADR-0011 列出 TranslationServer.translate/set_locale (4.0 GA, LOW) / FileAccess.get_as_text (LOW) / ResourceLoader.load (LOW) / CSV plural form (4.5+ MEDIUM — **ADR Alt-4 拒绝使用**)；与 ADR-0003 之前列出的 typed signal 4.5+ + typed array 4.4+ 无冲突 |
| Deprecated API 实际引用 | ✅ PASS | 0 actual usage |
| Stale version refs | ✅ PASS | 全部 4.6 |
| Post-cutoff API 冲突 | ✅ PASS | ADR-0011 Knowledge Risk MEDIUM 仅落在 Localization 域 4.5 引入 CSV plural form + AccessKit live preview（accept 路径不依赖；reject 路径 Alt-4 已显式拒绝）；4.6 D3D12 默认与本域无关 |

### Engine Specialist Consultation（lean review mode）

沿用 v3..v7 约定，未额外 spawn godot-specialist。理由：

- ADR-0011 创建期采 lean 模式（TD-ADR 跳过；engine compat 节基于 verified breaking-changes.md 直接引用）
- Knowledge Risk MEDIUM 仅在 Alt-4 拒绝路径（CSV plural form 4.5+），accept 路径全 LOW（TranslationServer / FileAccess / ResourceLoader 4.0 GA 稳定）
- R-2 mitigation 已含 build-time R-LINT-CI-017 阻断 missing key（抵御 4.6 TranslationServer 行为偏移导致 runtime 漏译）
- ADR-0011 Verification Required 4 项含 Steam Deck 真机 perf-profile baseline + dev-only 守卫 grep + 缓存内存上限验证

**Advisory（future consultation）**：若未来 H4 阶段 ADR 需依赖 4.5 CSV plural form 或 AccessKit live preview，需重新 spawn godot-specialist 做 deep audit。

---

## Phase 5b — GDD Revision Flags

**0 revision flags** — ADR-0011 与 letter-data / resident-profile / save-load 现有命名 1:1 一致：

- `letter-data-system.md` § 1 文本外置 + 热重载 / Edge L425-432 / Tuning Knob L499：ADR-0011 D-1/D-2/D-3 沿用原 GDD 描述，无设计变更
- `resident-profile.md` § 1 typed Resource + 外置 i18n + 热重载 / Edge Cases L469-470：ADR-0011 D-1/D-2/D-3 沿用原 GDD 描述
- `save-load.md` Rule 8 (Hot Reload + Dev Channel)：ADR-0011 D-3 reload_* API 由 SaveSystem.reload_resources 协调调用（与 Rule 8.4 联锁）

> **Advisory（非 revision flag）**：ADR-0011 Migration Plan 步骤 4 提议未来 propagate-design-change 为 letter-data-system.md / resident-profile.md § Dependencies 段加链接 "→ ADR-0011 D-1..D-5" + body 文本字段表注明 "resolution: ADR-0011 D-2"。这是补充 traceability 的文档同步任务，非 blocking；与 ADR-0007 D-3 amendment + control-manifest update 一并处理。


---

## Phase 6 — Architecture Document Coverage

`docs/architecture/architecture.md` 不存在 — 跳过 Phase 6（与 v1..v7 一致）。

> **Manifest Coverage 副观察**（advisory，非 Phase 6）: `docs/architecture/control-manifest.md` 头部仍写 "ADRs Covered: ADR-0001..ADR-0008"，未含 ADR-0009/0010/0011；为预期状态（manifest 在 ADR-0008 amend 后刷新；ADR-0009/0010/0011 是 v6 之后落地）。下一步建议运行 `/create-control-manifest update` 同步至 11 ADR + 5 amendments + ADR-0010 4 个不变量 + ADR-0011 5 个不变量（content/i18n 仓库契约 + 永久缓存 + dev-only reload + build-gate sidecar 扫描 + Steam Deck 性能预算）。

---

## Phase 7 — Architecture Review Report

### Traceability Summary

- **Total requirements**: 119
- ✅ **Covered**: 79 (66.4%)
- ⚠ **Partial**: 0 (0%)
- ❌ **Gaps**: 40 (33.6%)

### Coverage Gaps（40 项；按 ADR 候选聚类）

| 候选 ADR / 来源 | Gap TRs | 计数 | 优先级 |
|---|---|---|---|
| **Sub-Resource sparse / serialize sub-budget**（散落 ADR-0001 V-1 / ADR-0004 D-1） | letter-data-007, save-load-015, resident-profile-005/006/007/008 | ~6 | MEDIUM（control-manifest 间接覆盖） |
| **CanvasLayer 层级硬契约**（散落 control-manifest） | scene-management-009/013/015/016, save-load-027 | ~5 | MEDIUM（control-manifest 间接覆盖） |
| **Time-Calendar D-level 详节**（散落 control-manifest + dev-story） | time-calendar-002/003/006/009/012/015/016/017/019/020/022 | ~11 | LOW（多数 dev-story 落地间接覆盖） |
| **Resident-Profile schema 详节**（散落 control-manifest + lint） | resident-profile-003/004/008/012/013/014/015 | ~7 | LOW |
| **Save-Load detail**（散落 control-manifest + dev-story） | save-load-004/015/017/021/023/027/028 | ~7 | LOW |
| **Letter-Data ending-trigger 自愈** | letter-data-019 | ~1 | LOW |
| **Scene-Management cinematic 序列** | scene-management-002/003/004 | ~3 | LOW |

> v8 较 v7 gap 大幅收敛：letter-data 自 7 gap → 1 gap（仅 TR-019 ending-trigger 自愈 1 项剩余）；resident-profile 自 14 gap → 12 gap（content/i18n 2 项 GAP→full）。其余 3 系统（time-calendar / scene-management / save-load）gap 不变（ADR-0011 不直接覆盖）。

### Cross-ADR Conflicts

**0** — 11 ADR 两两 = 55 配对累计 0 冲突；4 处显式联锁（ADR-0001/0002/0007/0008 with ADR-0011）

### ADR Dependency Order

11 ADR 中：10 Accepted ✓ + 1 Proposed（ADR-0011），4 前置依赖全 Accepted ✓，0 unresolved deps，0 cycles（详 Phase 4）。**ADR-0011 promote 路径无阻塞**。

### GDD Revision Flags

**None** — ADR-0011 与现有 GDD 命名 1:1 一致；Migration Plan propagate 步骤为 ADVISORY 非 blocking。

### Engine Compatibility Issues

**None** — 详 Phase 5（11/11 ADR 有 Engine Compatibility 节；0 deprecated 实际引用；0 stale version；0 post-cutoff 冲突）。

### Architecture Document Coverage

`architecture.md` not present — skipped. Control manifest covers ADR-0001..0008，建议下一轮刷新至 11 ADR。

---

### Verdict: 🟢 **CONCERNS（继续收敛 +5.9 pp，距 PASS 3.6 pp — 进入命中区）**

- 9 路 review 历史下 verdict 评估的 "+7 covered" 轨迹（v7 → v8 单 ADR 最大 ROI 增量已实现）
- 10/11 ADR Accepted ✓ + 1 Proposed → 仅 ADR-0011 1 项 Proposed 风险信号待解除
- 0 cross-ADR 冲突 / 0 engine compatibility 问题 / 0 GDD revision flags（处理后）
- 距 PASS 门槛 ≤ 5 项 TR：
  - + promote ADR-0011 → Accepted（0 TR Δ，解除 Proposed + 解锁 stories auto-block）→ 66.4%
  - + `/create-control-manifest update`（间接覆盖 ~6-8 TR → ~71-73% PASS 边缘命中）
  - + ADR-0007 D-3 amendment R-LINT-CI-011..017（7 lint，0 TR Δ；ADR-0009 残留 2 + ADR-0010 残留 3 + ADR-0011 新增 R-LINT-CI-016/017 = 7）

### Blocking Issues

**无**（CONCERNS 非 FAIL；ADR-0011 Proposed 状态非 blocking 评审，但 blocking 下游 stories；promote 可立即执行因 4 前置依赖全就绪）。

### Required ADRs（Prioritised — 不再需新 ADR；剩余路径为 promote + manifest + amendment）

1. **promote ADR-0011 Proposed → Accepted** — 0 增覆盖但去除 Proposed 风险信号 + 解锁 Epic Letter Delivery / Epic Resident Profile MVP / Epic Build Pipeline 三条下游 stories auto-block；前置 ADR-0001/0002/0007/0008 ✓ 全 Accepted 就绪
2. **`/create-control-manifest update`** — manifest 刷新至 11 ADR + 5 amendments + ADR-0010 4 个不变量 + ADR-0011 5 个不变量；间接覆盖 ~6-8 TR → ~71-73% PASS 边缘命中
3. **ADR-0007 D-3 amendment** — 一次性注册 R-LINT-CI-011..017 共 7 条 lint（ADR-0009 R-LINT-CI-011/012 return_to_location_id grep + current_scene_id Variant 域校验 / ADR-0010 R-LINT-CI-013/014/015 mark_delivered 调用方 + dialogue path 在非 dialogue scene + residual mutator / ADR-0011 R-LINT-CI-016/017 check_monologue_status.gd + check_i18n_keys.gd）；0 TR Δ，工程闭环 lint 防御网
4. 全部完成后跑 `/architecture-review` (v9) 收口确认 PASS，再 `/create-epics`

---

## Phase 8 — Handoff

### 推荐次轮动作（按 ROI）

1. **promote ADR-0011 Proposed → Accepted**（首选；0 增覆盖但解锁 stories 路径 + 11/11 ADR 全 Accepted ✓ 信号）
2. **`/create-control-manifest update`**（manifest 刷新；间接覆盖 ~6-8 TR → ~71-73% PASS 边缘命中）
3. **ADR-0007 D-3 amendment**（与 control-manifest 刷新一起处理；注册 R-LINT-CI-011..017 共 7 条 lint）
4. 全部完成后跑一次 `/architecture-review`（v9）收口确认 PASS，再 `/create-epics`

### Re-run 触发条件

- 每次新 ADR 写盘 / promote / amendment 后 → 跑 `/architecture-review` 验证覆盖率 / 状态收敛
- `/create-control-manifest update` 完成后 → 跑 `/architecture-review full` 评估是否触底 70% PASS
- Note: 不要在本会话跑 `/architecture-review`（reviewing agent 必须独立于 authoring context；在新 session 跑）— 本次 v8 已在 ADR-0011 创建后的新 session 执行，符合约定

---

## Companion Files Updated

- `docs/architecture/traceability-index.md` → v8（Coverage Summary 同步至 66.4% / 10 ADR Accepted + 1 ADR Proposed / Coverage by System 7 TR 翻转 + ADR-0011 行 + History v8 行）
- `docs/architecture/tr-registry.yaml` → v7（仅 last_updated + 注释；0 ID 变更 / 0 文本修订 / 0 deprecation）
- `production/session-state/active.md` → 追加 Session Extract — /architecture-review 2026-05-17 (v8)

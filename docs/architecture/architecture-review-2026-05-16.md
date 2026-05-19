# Architecture Review Report — 2026-05-16

> **Mode**: `/architecture-review` full
> **Engine**: Godot 4.6（VERSION.md pinned 2026-02-12，4.4–4.6 post-cutoff HIGH risk）
> **GDDs Reviewed**: 4 APPROVED（letter-data-system / time-calendar / scene-management / save-load）+ 1 In-Design 跳过（resident-profile skeleton）
> **ADRs Reviewed**: 1（ADR-0001 save-load-end-to-end-budget, **Status: Proposed**）
> **Architecture document**: 不存在（待创建）

---

## Phase 1 — 输入加载汇总

- letter-data-system.md 658 行 / time-calendar.md 1108 行 / scene-management.md 471 行 / save-load.md 1885 行
- ADR-0001 220 行 + docs/registry/architecture.yaml 263 行
- engine-reference/godot/VERSION.md（4.4 MEDIUM / 4.5–4.6 HIGH risk 已警告）
- .claude/docs/technical-preferences.md（forbidden_patterns / allowed_libraries 仍为空）
- consistency-failures.md 不存在（不追加 reflexion log）
- tr-registry.yaml 仅含 example 注释（首次正式填充由本评审完成）

---

## Phase 2 — Technical Requirements 抽取（94 条 TR）

完整列表见同步生成的 `docs/architecture/tr-registry.yaml`。本节仅给出 per-system 计数与 domain 分布：

| 系统 | TR 数 | 主要 domain |
|---|---|---|
| letter-data | 22 | State Machine / Persistence / Signal Architecture / Editor Validation / Determinism / Asset Pipeline |
| time-calendar | 22 | Time Model / Frame Order / Signal Architecture / Performance / Cutscene / State Protection |
| scene-management | 17 | Scene Transition / UI Architecture / Persistence / State Machine / Memory |
| save-load | 33 | Persistence / Threading / Error Recovery / CI / Performance / State Machine / UX Language |
| **合计** | **94** | — |

---

## Phase 3 — Traceability Matrix

### Covered（11 条 / 11.7%）

| TR-ID | 系统 | 简要 | ADR 覆盖位置 |
|---|---|---|---|
| TR-letter-data-008 | letter-data | serialize() P95 ≤ 0.7 ms（Foundation tier） | ADR-0001 D-1 + V-1 |
| TR-time-calendar-008 | time-calendar | serialize ≤ 0.7 ms / day_ended ≤ 4.0 ms | ADR-0001 D-1 + D-2 |
| TR-time-calendar-014 | time-calendar | lag-spike P99 < 8.3 ms 半帧 | ADR-0001 D-2 |
| TR-scene-management-008 | scene-management | serialize ≤ 0.5 ms（含于 Foundation 0.7 上限内） | ADR-0001 D-1 |
| TR-save-load-006 | save-load | 主线程同步 ≤ 5.0 ms 硬上限 | ADR-0001 D-2 + Constraints |
| TR-save-load-007 | save-load | WorkerThreadPool fire-and-forget I/O | ADR-0001 Key Interfaces + registry api_decisions |
| TR-save-load-008 | save-load | task_id 保留 + wait_for_task_completion(R-1) | ADR-0001 R-1 + registry forbidden_patterns |
| TR-save-load-024 | save-load | CI baseline + 20% 回归 + P99 ≤ 8.3 | ADR-0001 V-1/V-2/V-3 + R-2 |
| TR-save-load-028 | save-load | 禁用 legacy call_deferred(\"emit_signal\", ...) | ADR-0001 Key Interfaces + registry forbidden_patterns |
| TR-save-load-029 | save-load | 双层 serialize 预算（Foundation 0.7 / Feature 0.3） | ADR-0001 D-1 |
| TR-save-load-030 | save-load | day_ended 整帧 P95 ≤ 6.45 / P99 ≤ 8.3 | ADR-0001 D-2 |

### Partial（1 条 / 1.1%）

| TR-ID | 系统 | 简要 | 问题 |
|---|---|---|---|
| TR-time-calendar-021 | time-calendar | is_residual 切换在 `_post_day_ended` 钩子（LOWEST 之后） | ADR-0001 D-2 隐式假设但未显式锁；建议拆出 ADR-0008 |

### Gaps（82 条 / 87.2%）

完整 gap 列表见 `docs/architecture/traceability-index.md`。所有 letter-data 状态机 / signal bus / mutation API / editor 校验 / alias 迁移；time-calendar autoload-first / priority listener API / typed signals / cinematic / season state machine / focus_lost；scene-management 整套 transition API / LocationID enum / WalkingSceneSnapshot / CanvasLayer 层级 / fallback；save-load atomic write / N=3 backup / quarantine / 4 类损坏恢复 / 7 态状态机 / 启动期 4 步自检 / dev_dump / 文案合规 — 全部为 GAP。

---

## Phase 4 — Cross-ADR Conflict Detection

仅 1 个 Proposed ADR，无可对比对象。

### ADR Dependency Ordering

- ADR-0001 `Depends On: None`，无未解决依赖、无循环。
- ADR-0001 `Status: Proposed`：依赖它的下游（resident-profile Section A、未来所有 stateful 系统）暂被阻塞，建议尽快走 Accepted。

### Recommended ADR Implementation Order

```
Foundation（无依赖）：
  1. ADR-0001 — Save-Load End-to-End Performance Budget（已 Proposed，需 Accepted）
（其余 Foundation ADR 待 ADR-0002/0003/0004/0005 创建后填入）
```

---

## Phase 5 — Engine Compatibility 审计

| 项 | 结果 |
|---|---|
| Engine version 一致性 | ADR-0001 Godot 4.6 与 VERSION.md 一致 ✅ |
| Engine Compatibility 节完整性 | 1 / 1（覆盖率 100%） |
| Post-Cutoff API 使用 | ADR-0001 `Post-Cutoff APIs Used: None`；仅 4.x 全程稳定 API ✅ |
| 4.5 `Object.duplicate_deep()` | ADR-0001 R-3 显式声明不强制使用，未来 fast-path 需各 GDD 自承担 ✅ |
| Deprecated API 引用 | 未发现（deprecated-apis.md 不存在，N/A） |
| Stale Version References | 无 |
| Post-Cutoff API Conflicts | 无（仅 1 ADR） |

### Engine Specialist Consultation

仅 1 个 ADR + 已声明无 post-cutoff API，专家 spawn 边际价值低。**跳过本轮 spawn**。建议在以下时点再做：

1. ADR-0001 进入 Accepted 之前，由 godot-specialist 验证 `WorkerThreadPool.add_task` 4.6 签名 + `wait_for_task_completion` 行为
2. 实现 `reload_resources()` 之前，验证 save-load Q-RL-1：Godot 4.6 `ResourceLoader.clear_cache()` 准确签名（4.5 起 ResourceLoader API 有变化，VERSION.md 已声明 HIGH risk）

---

## Phase 5b — GDD Revision Flags

**No GDD revision flags** — ADR-0001 的所有引擎假设与已锁 GDD 完全对齐。事实上 ADR-0001 起草动机正是消除 save-load Rule 7.5 + Rule 7.1 之间的数学不自洽，已通过 propagate-design-change 同步更新 save-load.md AC-7.7a/b/c + Rule 7.1 phase A 表 + Rule 7.5 双 tier 区分 + Rule 3.2 ADR-0001 D-2 注脚。

无需更新 systems-index.md Status 字段。

---

## Phase 6 — Architecture Document Coverage

`docs/architecture/architecture.md` **不存在** —— 整个项目无主架构文档。

- 当前架构信息散落在：
  - `docs/registry/architecture.yaml`（state ownership 空 / interfaces 空 / 5 项 perf budget / 1 项 api_decisions / 2 项 forbidden_patterns — 已部分填充）
  - `docs/architecture/adr-0001-*.md`（仅 save-load 性能预算）
  - 各 GDD § Detailed Design / § Interactions（事实上的"局部架构"）
- 系统索引 24 个系统（20 MVP + 4 deferred）仅 4 APPROVED，无任何 layer 划分图、初始化依赖图、事件总线全局视图。

---

## Phase 7 — Verdict

### 🔴 **VERDICT: FAIL**

### Blocking Issues（必须解决才能升级到 Pre-Production）

按 Foundation/Core 层缺口优先级排序：

1. **Foundation 层 ADR 大面积缺失** —— 87% TR 无架构支撑：
   - **ADR-0002 缺失**：autoload load order 契约（DayManager 必为第 1，三上游 < SaveSystem < game-flow）
   - **ADR-0003 缺失**：priority listener bus 模式 + ListenerPriority palette {HIGHEST=0, NORMAL=100, LOWEST=999} 在 DayManager / SceneManager 重复实现
   - **ADR-0004 缺失**：typed Resource save schema + dual-anchor version + alias migration（save-load Rule 2 / letter-data § Save / Load Serialization / time-calendar Rule 7 / scene-management Rule 7 D6 共享语义）
   - **ADR-0005 缺失**：atomic write + N=3 backup + quarantine 协议（save-load Rule 4-6 + Rule 10）
   - **ADR-0006 缺失**：state ownership charter（letter-data 是状态独占写者 / time-calendar 是时间独占持有者 / scene-management 持有 LocationID/PATHS）
2. **architecture.md 缺失** —— 无项目级架构蓝图
3. **registry state_ownership / interfaces 空数组** —— 后续 ADR 创建时无法做基线检查
4. **ADR-0001 仍是 Proposed** —— resident-profile 已经 reference 它，建议 promote 到 Accepted

### Required ADRs（按优先级 Top-7）

| Order | ADR Title | Layer | Engine Risk |
|---|---|---|---|
| 1 | ADR-0002: Autoload Load Order + Global Service Architecture | Foundation | LOW |
| 2 | ADR-0003: Priority Listener Bus Pattern + ListenerPriority Palette | Foundation | LOW |
| 3 | ADR-0004: Typed Resource Save Schema + Dual-Anchor Version + Alias Migration | Foundation | MEDIUM（4.5+ duplicate_deep / Resource subtype API 变化） |
| 4 | ADR-0005: Atomic Write + N=3 Rolling Backup + Quarantine Protocol | Foundation | MEDIUM（DirAccess.rename_absolute 跨平台 + Steam Cloud 未来风险） |
| 5 | ADR-0006: State Ownership Charter + Mutation API Discipline | Foundation | LOW |
| 6 | ADR-0007: Editor-Time Validation Pipeline + CI Lint Rules | Core | LOW |
| 7 | ADR-0008: Residual Sub-State Write Protection + is_residual Switch Timing | Feature | LOW |

后续仍需：determinism / N=10 reproducibility ADR、UX language contract / CanvasLayer hierarchy ADR、scene transition style + 内存管理 ADR、performance budget 全局聚合（拓展 ADR-0001）、editor-time CI rules ADR。

---

## Phase 9 — Handoff

1. **Immediate actions**:
   - Promote ADR-0001 到 Accepted（已具备充分内容，resident-profile 已 reference）
   - 开新会话起 `/architecture-decision autoload-load-order`（最 cross-cutting，影响所有 stateful 系统启动顺序）
   - 开新会话起 `/architecture-decision priority-listener-bus-pattern`（DayManager + SceneManager 已各自实现，需统一 ADR 锁）
2. **Gate guidance**: ADR-0002/0003/0004/0005 全部 Accepted 后才能跑 `/gate-check pre-production`。当前距离 Pre-Production 还远（覆盖率 12%）。
3. **Rerun trigger**: 每写一个新 ADR 后跑一次 `/architecture-review single-gdd [path]` 增量评审；不必每次 full review。

---

## 附录 A — Coverage 指标

- 总 TR 数: 94
- ✅ Covered: 11（11.7%）
- ⚠️ Partial: 1（1.1%）
- ❌ Gap: 82（87.2%）
- ADR 总数: 1（Proposed）
- 待写 ADR (Top-7 Foundation/Core): 6 个

## 附录 B — 文件锚点

- 本报告: `docs/architecture/architecture-review-2026-05-16.md`
- TR Registry: `docs/architecture/tr-registry.yaml`（首次正式填充 94 条）
- Traceability Matrix: `docs/architecture/traceability-index.md`
- Existing ADR: `docs/architecture/adr-0001-save-load-end-to-end-budget.md`
- Architecture Registry: `docs/registry/architecture.yaml`（5 perf budget + 1 api_decision + 2 forbidden_patterns 已填）

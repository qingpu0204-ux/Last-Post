# Architecture Review — 2026-05-17 (v2, 3rd run)

> **Mode**: full（lean engine consultation — no specialist spawn，沿用前次约定）
> **Engine**: Godot 4.6（pinned 2026-02-12）
> **Trigger**: ADR-0003 Priority Listener Bus 落盘 + `docs/registry/architecture.yaml` v1→v2 同步
> **Prior review**: `architecture-review-2026-05-17.md`（119 TRs / 12 covered / FAIL）
> **Inputs loaded**: 5 GDDs（letter-data, time-calendar, scene-management, save-load, resident-profile）+ 2 ADRs（ADR-0001 Accepted, ADR-0003 Proposed）+ tr-registry.yaml（119 active TRs）

## Verdict: 🟡 **CONCERNS**

- **22 covered (18.5%)** / 1 partial (0.8%) / 96 gaps (80.7%) —— 覆盖率较前次 +8.4 pp（10.1% → 18.5%）
- **0 cross-ADR 冲突**；**0 engine compatibility 问题**；**0 GDD revision flags**
- ADR-0001 已 Accepted；ADR-0003 Proposed 但依赖已全部解锁（可申请 promote）
- 仍未达 70% PASS 门槛 —— 7 个 ADR 待写（ADR-0002/0004/0005/0006/0007/0008 + Determinism ADR）

### Verdict 收敛说明（FAIL → CONCERNS）

前次 FAIL 主要阻塞是「核心契约 ADR 全缺」：性能预算 + 信号分发模式两个根契约都没落盘。本次 ADR-0003 (priority listener bus) Proposed + ADR-0001 (save-load budget) Accepted 后，**所有 Foundation/Core 层硬契约已至少有 Proposed 落盘**。剩余 5 个 ADR (0002/0005/0006/0007/0008) 均是基于这两个根 ADR 的 derivative —— 不再属于"基础契约缺失"，归入 CONCERNS 更精确。

## Coverage by System

| 系统 | TRs | ✅ Covered | ⚠ Partial | ❌ Gap | Δ covered |
|---|---|---|---|---|---|
| letter-data | 22 | 3 (TR-008/004/012) | 1 (TR-022) | 18 | +2 |
| time-calendar | 22 | 6 (TR-008/014/004/005/013/021) | 0 | 16 | +4（含 TR-021 partial→full） |
| scene-management | 17 | 2 (TR-008/005) | 0 | 15 | +1 |
| save-load | 33 | 8 (TR-006/007/008/024/028/029/030 + TR-005) | 0 | 25 | +1 |
| resident-profile | 25 | 3 (TR-010/016/020) | 0 | 22 | +2 |
| **TOTAL** | **119** | **22 (18.5%)** | **1 (0.8%)** | **96 (80.7%)** | **+10 covered, -1 partial** |

> 说明：ADR-0003 实际新增覆盖 11 TR，但其中 TR-save-load-030 已由 ADR-0001 D-2 计入（双 ADR 共同支撑同一 TR——非冲突，是预算契约的 listener-tier 锁定关系），故净 +10 covered。TR-time-calendar-021 由 partial 升级为 full（ADR-0003 R8 + `_post_day_ended` 钩子精确定义 is_residual 切换时机）。

## ADR-0003 覆盖的 11 TR（精确清单）

| # | TR-ID | 来源 GDD | ADR-0003 锚点 |
|---|---|---|---|
| 1 | TR-letter-data-004 | letter-data | DayManager.register_priority_listener API（HIGHEST=0） |
| 2 | TR-letter-data-012 | letter-data | R1/R2 + ListenerPriority.HIGHEST=0 |
| 3 | TR-time-calendar-004 | time-calendar | R5 + `_OPT_IN_SIGNALS` 常量 |
| 4 | TR-time-calendar-005 | time-calendar | Key Interfaces / Critical Detailed Rules 1-3 |
| 5 | TR-time-calendar-013 | time-calendar | R4 + GDScript engine-error-swallow 工程契约 |
| 6 | TR-time-calendar-021 | time-calendar | R8 + `_post_day_ended` 钩子精确时机（partial → full） |
| 7 | TR-scene-management-005 | scene-management | R6 + 双 host 镜像 API |
| 8 | TR-save-load-005 | save-load | LOWEST=999 + R2 priority asc 顺序 |
| 9 | TR-save-load-030 | save-load | Constraints 节继承 ADR-0001 D-2（与 ADR-0001 共同覆盖） |
| 10 | TR-resident-profile-016 | resident-profile | NORMAL=100 订阅 API（自身派生信号不走 bus） |
| 11 | TR-resident-profile-020 | resident-profile | NORMAL=100 帧序在 HIGHEST 之后 + opt-in 白名单不含 hour_tick |

## Cross-ADR Conflicts — Phase 4

**🟢 无冲突**。ADR-0001 与 ADR-0003 在以下维度均锁定一致：

| 维度 | ADR-0001 (D-2) | ADR-0003 (Constraints) | 状态 |
|---|---|---|---|
| day_ended 整帧 P99 硬上限 | 8.3 ms | 8.3 ms（显式继承） | 🟢 锁定 |
| HIGHEST tier P99 预算 | 1.5 ms | 1.5 ms | 🟢 锁定 |
| NORMAL tier P99 预算 | 2.0 ms | 2.0 ms | 🟢 锁定 |
| LOWEST SaveSystem tier 硬上限 | 5.0 ms | 5.0 ms | 🟢 锁定 |
| `_post_day_ended` hook P99 | 0.5 ms | 0.5 ms | 🟢 锁定 |

- **依赖声明**：ADR-0003 `Depends On: ADR-0001`（Accepted 状态已 promote）—— 依赖解锁
- **无数据所有权重叠**：ADR-0001 owns budget；ADR-0003 owns dispatch pattern + priority palette
- **无 listener priority palette 冲突**：ADR-0003 是 palette 的 canonical owner
- **无循环依赖**

## ADR Dependency Order — topologically sorted

```
Foundation (no deps):
  1. ADR-0001  Save-Load End-to-End Performance Budget        [Accepted ✓]
Core (depends on Foundation):
  2. ADR-0003  Priority Listener Bus Pattern                   [Proposed — dep 已解锁，可 promote]
Feature layer (待写):
  3. ADR-0002  Autoload Load Order                              (requires ADR-0003 host 拓扑)
  4. ADR-0004  Save Schema + Version + Alias Migration         (requires ADR-0001 tier 归属)
  5. ADR-0005  Atomic Write + N=3 Backup + Quarantine          (requires ADR-0004 schema)
  6. ADR-0006  State Ownership Charter                          (requires ADR-0003 帧序契约)
  7. ADR-0007  Editor Validation / CI Lint Rules
  8. ADR-0008  Residual Write Protection                        (requires ADR-0006)
  9. (potential) Determinism ADR                                (resident-profile R1-R4 公式)
```

**⚠ Unresolved dependency**：ADR-0003 状态为 Proposed —— 任何依赖 ADR-0003 的下游 ADR（ADR-0002/0006）不能进 Accepted。**建议优先 promote ADR-0003 至 Accepted**（registry v2 + 11 TR 已就位，无技术阻塞；前置 ADR-0001 已 Accepted）。

**🟢 No cycles detected**。

## Engine Compatibility — Phase 5

### Version & Section Audit

| ADR | Engine Section | Engine Version | Post-Cutoff APIs | Deprecated APIs |
|---|---|---|---|---|
| ADR-0001 | ✓ | 4.6 | None（全 4.x 稳定 API） | 无引用 |
| ADR-0003 | ✓ | 4.6 | typed signals (4.5+ GA) / StringName / Callable / Array[Variant] (4.4+ GA) | 无引用（显式禁用 `legacy_call_deferred_string_signal_form`） |

**🟢 引擎一致性 PASS**：版本号一致、无 deprecated API、无 stale 版本引用、无 post-cutoff API 冲突。

### ADVISORY（实现期再验证）

- ADR-0003 R-5 "engine-error-swallow" 行为：GDScript 4.6 无原生 try/catch，依赖 `Callable.is_valid()` 前置 + push_error 回退路径。BLOCKING test `tests/unit/time_calendar/test_priority_bus_isolation.gd` 须在 dev-story 阶段实测（覆盖 null deref、除 0、push_error 三类异常）。

### Engine Specialist Consultation

本次延续前次 lean 模式约定，**未** spawn godot-specialist 二审。判定依据：
- ADR-0001 / ADR-0003 引用的 Post-Cutoff API 均为 4.5/4.6 已 GA 条目，`current-best-practices.md` 已有对应章节
- 无 D3D12 / Jolt / AccessKit / IK 等 HIGH RISK 模块涉及
- 整体范围仍是契约描述层，未触及具体引擎子系统实现细节

若 ADR-0005（Atomic Write）落盘后需调用 4.4+ `DirAccess.rename_absolute` 等 file IO 新 API，下次 review 必须 spawn godot-specialist 二审。

## GDD Revision Flags — Phase 5b

**🟢 无修订旗标**。

ADR-0003 落盘前已与 5 个 APPROVED GDD 做了 byte-for-byte 命名一致性核对（session-state 记录）：
- 12 个 priority bus signal 名（day_started/day_ended/season_ended/hour_tick/scene_changed/...）
- enum 名 `ListenerPriority` + 三档常量（HIGHEST=0, NORMAL=100, LOWEST=999）
- API 签名 `register_priority_listener(signal, callable, priority) → handle` + `unregister_priority_listener(handle)`
- `_post_day_ended` 钩子名

所有 GDD 假设与 Godot 4.6 已验证行为一致，无需修订。

## Architecture Document Coverage — Phase 6

`docs/architecture/architecture.md` 不存在 —— 跳过。Pre-production 阶段尚未到「create-architecture」节点，预期在所有 8 ADR 完成后再统一编纂。

## Required ADRs（按优先级）

| 序 | 动作 | 类型 | 预期覆盖 TR | Engine Risk |
|---|---|---|---|---|
| 1 | **promote ADR-0003 Proposed → Accepted** | 流程 | 已计入 11 | — |
| 2 | **/architecture-decision save-schema-version-alias → ADR-0004** | 新写 | ~10 (resident-profile 009/024/025 + letter-data/save-load schema 类) | MEDIUM |
| 3 | **/architecture-decision autoload-order → ADR-0002** | 新写 | ~3-5（5 系统共享前提） | LOW |
| 4 | **/architecture-decision atomic-write-backup-quarantine → ADR-0005** | 新写 | ~5 (save-load 009/010/013/014) | MEDIUM |
| 5 | **/architecture-decision state-ownership-charter → ADR-0006** | 新写 | ~3 (letter-data-003 / save-load-033 / resident-profile-019) | LOW |
| 6 | **/architecture-decision editor-validation-ci-lint → ADR-0007** | 新写 | ~5 | LOW |
| 7 | **/architecture-decision residual-write-protection → ADR-0008** | 新写 | ~7（五系统镜像契约） | LOW |
| 8 | **(可选) Determinism ADR** | 新写 | ~4 (letter-data-006/016 + resident-profile-017/021) | LOW |

完成 ADR-0004 + ADR-0002 + ADR-0005 + ADR-0006 后预期覆盖率 ≈ **55-60%**；完成全 8 ADR 预期 ≥ **70% PASS**。

## Blocking Issues

CONCERNS 级别，无 blocker。建议但非强制的下一步：

1. promote ADR-0003 → Accepted（解锁 ADR-0002 / ADR-0006 的 Accepted 路径）
2. 起草 ADR-0004（最高 ROI，~10 TR）

## Next Action

User 选择：
- **A**：`/architecture-decision save-schema-version-alias` → ADR-0004（推荐，最高 ROI）
- **B**：promote ADR-0003 至 Accepted（流程动作，回填 Status 行）
- **C**：`/architecture-decision autoload-order` → ADR-0002（简单 + 解锁更多 ADR 链）

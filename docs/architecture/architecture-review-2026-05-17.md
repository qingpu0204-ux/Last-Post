# Architecture Review — 2026-05-17

> **Mode**: full（lean engine consultation — no specialist spawn）
> **Engine**: Godot 4.6（pinned 2026-02-12）
> **Trigger**: resident-profile.md APPROVED + /consistency-check PASS 后的 traceability 二刷
> **Prior review**: `architecture-review-2026-05-16.md`（94 TRs / 11 covered / FAIL）

## Verdict: 🔴 **FAIL**

- 119 TRs / **12 covered (10.1%)** / 2 partial / 105 gaps
- ADR 数：1 (Proposed) — 无 ADR vs ADR 冲突
- 覆盖率较前次 11.7% **微降**（分母扩大 26.6%，命中数 +1）—— 预期模式：新增 GDD 主要落入"待 ADR-NNNN"区
- 最大阻塞：**ADR-0001 仍 Proposed**；ADR-0002 ~ ADR-0008 七个共享契约 ADR 全部未写

## Coverage by System

| 系统 | TRs | ✅ Covered | ⚠️ Partial | ❌ Gap |
|---|---|---|---|---|
| letter-data | 22 | 1 | 1 | 20 |
| time-calendar | 22 | 2 | 1 | 19 |
| scene-management | 17 | 1 | 0 | 16 |
| save-load | 33 | 7 | 0 | 26 |
| **resident-profile（新增）** | **25** | **1** | **0** | **24** |
| **TOTAL** | **119** | **12 (10.1%)** | **2 (1.7%)** | **105 (88.2%)** |

## Resident-Profile 新增 25 TR

详见 `tr-registry.yaml` `TR-resident-profile-001` 至 `TR-resident-profile-025`。
仅 1 条命中现有 ADR：
- **TR-resident-profile-010**（serialize() P95+2σ ≤ 0.3 ms Feature tier）→ ADR-0001 D-1 + V-2 ✅

其余 24 条等待：
- ADR-0003 Priority Listener Bus（TR-020, TR-016）
- ADR-0004 Save Schema（TR-009, TR-024, TR-025, TR-011）
- ADR-0006 State Ownership Charter（TR-019）
- ADR-0007 Editor Validation/CI Lint（TR-013）
- ADR-0008 Residual Write Protection（TR-022）
- Determinism ADR（TR-017, TR-021）
- 系统内部（无跨系统冲突）：TR-001 ~ 008, 011, 012, 014, 015, 018, 023

## Cross-ADR Conflicts

无（仅 1 ADR）。

## Engine Compatibility

- ADR-0001 Engine Compatibility 表 ✓ Godot 4.6
- 无 deprecated API 引用
- Post-cutoff API：`WorkerThreadPool` / `DirAccess.rename_absolute` / `signal.emit.call_deferred()` / typed `Dictionary[K,V]` / typed `Array[T]` 全部 4.6 GA ✓

resident-profile.md 工程标注问题（非引擎不兼容，实现期由 godot-gdscript-specialist 解决）：
- L120-134 内嵌 `class_name RelationEntry extends Resource`：Godot 4.6 `class_name` 是顶层关键字，需改为内嵌 `class RelationEntry: extends Resource` 或拆独立 .gd 文件

## GDD Revision Flags

**无** —— 5 GDD 假设全部与 Godot 4.6 已验证行为一致。

## Required ADRs（按优先级）

1. **promote ADR-0001 Proposed → Accepted**（流程动作；resident-profile 已实际引用）
2. **ADR-0003 Priority Listener Bus Pattern** — 覆盖 ~12 TR 跨 5 系统（最高 ROI）
3. **ADR-0004 Typed Resource Save Schema + Version Protocol + Alias Migration** — 覆盖 ~10 TR
4. **ADR-0002 Autoload Load Order** — 简单但 5 系统共享前提
5. **ADR-0005 Atomic Write + N=3 Backup + Quarantine** — save-load 5 条 TR
6. **ADR-0006 State Ownership Charter**
7. **ADR-0007 Editor Validation / CI Lint Rules**
8. **ADR-0008 Residual Write Protection** — 五系统镜像契约

完成 ADR-0002 ~ ADR-0008 后覆盖率预期 ≥ **70%**，可达 PASS。

## Next Action

User 选择：`/architecture-decision priority-listener-bus`（在新会话中触发）。

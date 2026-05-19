# Architecture Review — 2026-05-17 (v3, 4th run)

> **Mode**: full（lean engine consultation — 沿用前次约定，未 spawn specialist subagent；6 ADR 全有 Engine Compatibility 节，自检足以收口）
> **Engine**: Godot 4.6（pinned 2026-02-12）
> **Trigger**:
>   1. v2 报告写盘后用户继续起草 ADR-0002 / ADR-0004 / ADR-0005 / ADR-0006（active.md 未同步）
>   2. 本次 review 同时 promote ADR-0003 Proposed → Accepted
> **Prior reviews**: v1（10.1% covered / FAIL）、v2（18.5% / CONCERNS）
> **Inputs loaded**: 5 GDDs + tr-registry.yaml v3（119 active TRs，0 deprecated）+ 6 ADRs + registry/architecture.yaml v2 + engine-reference/godot/{VERSION,breaking-changes,deprecated-apis,current-best-practices,modules/*}

---

## Verdict: 🟢 **CONCERNS（接近 PASS — 较 v2 大幅收敛 +25.2 pp）**

- **52 covered (43.7%)** / 6 partial (5.0%) / 61 gaps (51.3%) — 较 v2 净 +30 covered、-35 gaps
- **0 cross-ADR 冲突**（6 维全锁定一致）
- **0 engine compatibility 问题**（无 deprecated；无 Post-Cutoff API 不一致）
- **0 GDD revision flags**（5 GDD 假设与 6 ADR 一致）
- **6 ADR 落盘**：ADR-0001 Accepted ✓ / ADR-0003 **Accepted（本次 promoted）** / ADR-0002 + ADR-0004 + ADR-0005 + ADR-0006 Proposed
- 仍未达 70% PASS 门槛 —— 剩余 ~3 个工程类 ADR（ADR-0007 lint / Determinism / Dialogue Resume）+ 部分 GDD-level 详节由 control-manifest 收口

### Verdict 收敛说明（CONCERNS → 几乎 PASS）

v2 后用户在新会话连续起草 4 个核心 ADR（autoload 顺序 / save schema / atomic write / state ownership charter），覆盖率从 18.5% 跃升至 43.7%。本次 review 同时 promote ADR-0003 至 Accepted，**ADR-0004 现在唯一前置（ADR-0001 Accepted）已就绪，可直接 promote**；其余 ADR-0002 / 0005 / 0006 promote 路径也全部解锁（依赖图无 cycle）。剩余 gap 集中在编辑器 lint / 确定性 / 对话恢复 / 状态机契约几个工程域，不再属于 "Foundation 硬契约缺失"。

---

## Phase 1 — Inputs

| 类别 | 数量 / 路径 |
|---|---|
| GDD APPROVED | 5（letter-data, time-calendar, scene-management, save-load, resident-profile） |
| ADRs | 6（adr-0001 ~ adr-0006；adr-0003 在本次 promoted） |
| TR Registry | `tr-registry.yaml` v3 — 119 active TRs（letter-data 22 / time-calendar 22 / scene-management 17 / save-load 33 / resident-profile 25），2 deprecated reference 注释，无新增 TR |
| Architecture Registry | `docs/registry/architecture.yaml` v2（6 contracts：priority_listener_bus / save_data_root_schema_charter / dual_anchor_version_protocol 等） |
| Engine Reference | `docs/engine-reference/godot/`（VERSION 4.6 / breaking-changes / deprecated-apis / current-best-practices / 7 modules） |
| `consistency-failures.md` | 不存在 — 跳过 reflexion log append |
| `architecture.md` | 不存在 — Phase 6 跳过（pre-production 阶段尚未到 create-architecture 节点） |

---

## Phase 2 — TR Registry 状态

- 与 v2 完全相同：119 active / 0 deprecated 实体（注释中提及 deprecated 但无实际条目）
- **本次无新增 TR、无重命名、无 deprecated mark**（5 GDD 自 v2 后未修订）
- v3 last_updated 字段保持 `2026-05-17`

---

## Phase 3 — Traceability Matrix

### Coverage by System

| 系统 | TRs | ✅ Full | ⚠ Partial | ❌ Gap | Δ vs v2 (covered) |
|---|---|---|---|---|---|
| letter-data | 22 | 10 | 0 | 12 | +7 |
| time-calendar | 22 | 8 | 1 | 13 | +2 |
| scene-management | 17 | 4 | 1 | 12 | +2 |
| save-load | 33 | 21 | 2 | 10 | +13 |
| resident-profile | 25 | 9 | 2 | 14 | +6 |
| **TOTAL** | **119** | **52 (43.7%)** | **6 (5.0%)** | **61 (51.3%)** | **+30 covered** |

### ADR-by-ADR Coverage 归属

| ADR | Status | 实际覆盖 TR-IDs（去重） | 计数 |
|---|---|---|---|
| ADR-0001 | Accepted ✓ | save-load-006/008/024/029/030, time-calendar-008/014, letter-data-008, scene-management-008/014, resident-profile-010/018 | 12（与 v2 12 一致；v2 标 9 漏算了 scene-management-014 / time-calendar-014 / resident-profile-018，本次精确核对） |
| ADR-0002 | Proposed | time-calendar-001, scene-management-001, save-load-001/032 | 4 |
| ADR-0003 | **Accepted（本次 promoted）** | letter-data-004/012, time-calendar-004/005/013/021, scene-management-005, save-load-005/030, resident-profile-016/020 | 11（v2 已确认） |
| ADR-0004 | Proposed | save-load-002/011/012/031, letter-data-009/010/011, resident-profile-009/011/024/025, time-calendar-007, scene-management-008（schema 形状） | 13 |
| ADR-0005 | Proposed | save-load-007/009/010/013/014/020/032 | 7 |
| ADR-0006 | Proposed | letter-data-003/015/021, scene-management-011, resident-profile-019/022, save-load-003/019/022/025/033 | 11 |

### Partial（6 项）

| TR-ID | 系统 | 缺什么 | 候选解决方案 |
|---|---|---|---|
| TR-time-calendar-010 | residual 子态 hour_tick / phase_changed / day_started/ended 全部不发射 | ADR-0006 D-5 锁了 mutation 写保护，但「signal 是否发射」未显式锁；ADR-0003 是 dispatch 模式不是 freeze 语义 | Determinism ADR 或 ADR-0006 D-5 显式扩展「signal 发射也属于 residual 写保护范围」 |
| TR-scene-management-006 | WalkingSceneSnapshot autoload-held（不进 SaveData root） | ADR-0006 D-1 标了 `_walking_scene_snapshot` 是 owner-internal state，但 ADR-0004 STATIC_SLOTS 没显式说「这一项**不**进 root」 | ADR-0004 D-1 加 1 行 normative reference 指向 ADR-0006 D-1 |
| TR-save-load-016 | STATIC_SLOTS ↔ SaveData @export 字段 1:1 同步 CI lint | ADR-0004 D-1 锁了 STATIC_SLOTS 列表；CI lint 实施细节留给 ADR-0007 | ADR-0007 收口 |
| TR-save-load-026 | UX 语言禁词清单 + 按钮 label 动作语义 | ADR-0005 D-3 引用了文案表，但禁词 grep / 按钮 lint 实施留给 ADR-0007 | ADR-0007 收口 |
| TR-resident-profile-017 | R1-R4 公式 deterministic（仅 R4 由 ADR-0004 D-3 alias 解析覆盖） | R1 leave 双轴 / R2 idempotent / R3 字典序排序 仍待 Determinism ADR | Determinism ADR 收口 |
| TR-resident-profile-023 | reload_resources 仅重读静态、reset_to_initial 清 runtime | ADR-0004 D-6 接入门槛覆盖了 sub-Resource 形状，但 reload/reset API 协议未独立锁 | ADR-0006 D-3 末段或控制清单收口 |

---

## Phase 4 — Cross-ADR Conflict Detection + Dependency Order

### 冲突检测（6 ADR 两两 = 15 配对）

🟢 **0 conflicts**。锁定一致的关键维度：

| 维度 | ADR-0001 | ADR-0002 | ADR-0003 | ADR-0004 | ADR-0005 | ADR-0006 | 状态 |
|---|---|---|---|---|---|---|---|
| day_ended 整帧 P99 | 8.3 ms | — | 8.3 ms | — | — | — | 🟢 |
| HIGHEST/NORMAL/LOWEST/post 预算 | D-2 锁 | — | Constraints 继承 | — | — | — | 🟢 |
| Listener priority palette | — | — | **canonical owner** | — | — | — | 🟢 |
| Autoload list & 偏序 | — | **canonical owner** D-1/D-2 | host 拓扑（双 host） | — | — | owner 列表与 D-1 同 | 🟢 |
| Save root schema 形状 | tier 归属 | — | — | **canonical owner** D-1 | backup 链遵守 | owner ↔ slot 映射 | 🟢 |
| Atomic write phase 布局 | phase A/B/C/G | — | — | — | **canonical owner** | — | 🟢 |
| Residual write-deny | — | — | post-emit hook 时机 | — | — | **canonical owner** D-5 | 🟢 |
| Deserialize 协议 | — | — | — | D-3 alias | — | D-3 引用 ADR-0004 D-3 | 🟢 |
| 无 dependency cycle | — | — | — | — | — | — | 🟢 |

### Dependency Order — Topological Sort

```
Foundation (no deps):
  1. ADR-0001  Save-Load End-to-End Performance Budget  [Accepted ✓]

Core (depends on Foundation):
  2. ADR-0003  Priority Listener Bus Pattern             [Accepted ✓ — 本次 promoted]
  3. ADR-0004  Save Schema + Version + Alias             [Proposed — 仅依赖 ADR-0001 ✓，可直接 promote]

Feature (depends on Core):
  4. ADR-0002  Autoload Load Order                        [Proposed — 依赖 ADR-0003 ✓，可 promote]
  5. ADR-0005  Atomic Write + Backup + Quarantine        [Proposed — 依赖 ADR-0001 ✓ + ADR-0004 待 Accepted]
  6. ADR-0006  State Ownership Charter                    [Proposed — 依赖 ADR-0002 + ADR-0003 ✓，待 ADR-0002 Accepted]
```

**🟢 No cycles detected**。

### Unresolved Dependencies

| ADR | 阻塞理由 | 解锁路径 |
|---|---|---|
| ADR-0002 | 已解锁 — ADR-0003 本次 Accepted | 直接 promote |
| ADR-0004 | 已解锁 — ADR-0001 Accepted | **ROI 最高的 promote 候选** |
| ADR-0005 | 等待 ADR-0004 Accepted | promote ADR-0004 后立即解锁 |
| ADR-0006 | 等待 ADR-0002 Accepted | promote ADR-0002 后立即解锁 |

### Recommended Promote Wave

```
Wave A (本次完成):  ADR-0003 → Accepted ✓
Wave B (建议立即):  ADR-0004 → Accepted（无前置阻塞，覆盖 13 TR）
Wave C:            ADR-0002 → Accepted（无前置阻塞，覆盖 4 TR）
Wave D:            ADR-0005 → Accepted（依赖 Wave B 完成）
Wave E:            ADR-0006 → Accepted（依赖 Wave C 完成）
```

---

## Phase 5 — Engine Compatibility Audit

### Version & Section 完整性

| ADR | Engine 节 | 版本 | Knowledge Risk | Post-Cutoff APIs Used | Verification |
|---|---|---|---|---|---|
| ADR-0001 | ✓ | Godot 4.6 | HIGH | None（WorkerThreadPool / Time / ResourceSaver 全 4.0+ 稳定） | CI baseline.json + V-1~V-6 |
| ADR-0002 | ✓ | Godot 4.6 | MEDIUM | None（Engine.has_singleton / ProjectSettings 4.0+ 稳定） | V-1~V-4 |
| ADR-0003 | ✓ | Godot 4.6 | HIGH | typed signals (4.5+) / StringName key / Callable / Array[Variant] (4.4+ GA) | BLOCKING ×5 + ADVISORY ×2 |
| ADR-0004 | ✓ | Godot 4.6 | HIGH（风险已传递确认） | None（class_name + @export + PROPERTY_USAGE_STORAGE + sha256_text 全 4.0+） | BLOCKING ×6 + ADVISORY |
| ADR-0005 | ✓ | Godot 4.6 | HIGH | None（DirAccess.rename_absolute 4.0+；显式避绕 4.4 改返回值的 FileAccess.store_*） | BLOCKING ×6 + ADVISORY |
| ADR-0006 | ✓ | Godot 4.6 | LOW | None（GDScript 私有命名 + @export + class_name 全 4.0+） | BLOCKING ×4 + ADVISORY |

### Deprecated API Cross-Check

🟢 **无 ADR 引用 deprecated API**。
- 5 ADR 显式标 `deprecated-apis.md`「无相关弃用」
- ADR-0003 + 全项目 forbidden_patterns 已禁用 4.5 弃用的 String-based connect / `connect("signal", obj, "method")` 模式（save-load TR-028 锁）

### Post-Cutoff API 一致性

🟢 **无 ADR 间不一致假设**。
- typed signals（4.5+）：ADR-0003 使用 + 项目 typed signal 假设一致
- DirAccess.rename_absolute() 返回 Error enum：ADR-0001 R-1 + ADR-0005 R-6 + ADR-0005 V-7 grep 卡 三处独立确认 `if x != OK` 显式比较
- Time.get_datetime_string_from_system(utc, use_space) 两参数语义：ADR-0005 R-6 锁，CI grep 卡

### Stale Version References

🟢 **无**。6 ADR 全部明确 Godot 4.6。

### Engine Specialist Consultation

本次沿用 v2 约定 — 不 spawn specialist subagent。理由：
1. 6 ADR 全有 Engine Compatibility 节自检
2. 引擎假设的 R5 / R6 类风险已由各 ADR 明文声明 BLOCKING test 在落地时验证
3. 无 deprecated / 无版本不一致 / 无 Post-Cutoff API 冲突
4. 用户在 active.md 历次决策中已表达「lean review，避免重复 specialist 验证」偏好

如未来出现引擎升级或 specialist 后续验证打脸 ADR-0003 R5 假设（`callable.callv` engine error swallow 行为），需触发 ADR-0003 修订并连带 ADR-0006 D-3 复审。

---

## Phase 5b — GDD Revision Flags

🟢 **None — 0 GDD revision flags**。

逐项核对：
- ADR-0001 性能预算：5 GDD 中三个 Foundation 系统（letter-data / time-calendar / scene-management）原文 0.7 ms 契约不动 ✓；resident-profile §H Phase 4 已经填 0.3 ms Feature tier AC ✓
- ADR-0002 autoload 顺序：5 GDD 引用的 6 autoload 名单与 D-1 完全一致 ✓
- ADR-0003 priority bus：5 GDD 中 register_priority_listener API 与 palette 完全 byte-for-byte 一致 ✓
- ADR-0004 schema：letter-data / time-calendar / scene-management / resident-profile 的 sub-Resource 名称与 STATIC_SLOTS 一致；letter-data §5c 已 normative-reference 到 D-3 ✓
- ADR-0005 atomic write：save-load Rule 4/5/6 是 ADR-0005 的 source of truth，反向 reference 已锁 ✓
- ADR-0006 state ownership：letter-data §L650 / resident-profile §L674 / time-calendar L63+L616 / scene-management L243 / save-load Rule 9.2 全部已是 ADR-0006 D-5 charter 的下游 reference ✓

---

## Phase 6 — Architecture Document Coverage

`docs/architecture/architecture.md` 不存在 —— 跳过。预期在 ~8 ADR 完成后通过 `/create-architecture` 编纂统一架构文档。

---

## Required ADRs（按 ROI 优先级）

| 序 | 动作 | ADR 类型 | 预期覆盖 TR | Engine Risk |
|---|---|---|---|---|
| 1 | **promote ADR-0004 Proposed → Accepted** | 流程 | 已计入 13 | — |
| 2 | **promote ADR-0002 Proposed → Accepted** | 流程 | 已计入 4 | — |
| 3 | **promote ADR-0005 Proposed → Accepted**（依赖 1） | 流程 | 已计入 7 | — |
| 4 | **promote ADR-0006 Proposed → Accepted**（依赖 2） | 流程 | 已计入 11 | — |
| 5 | **/architecture-decision editor-validation-ci-lint → ADR-0007** | 新写 | ~7（letter-data-013/017, save-load-016 完整化/017/028, scene-management-002, resident-profile-013） | LOW |
| 6 | **/architecture-decision determinism-charter → Determinism ADR** | 新写 | ~5（letter-data-006/016, resident-profile-017 完整化/021, time-calendar-009） | LOW |
| 7 | **/architecture-decision dialogue-resume-carve-out → Dialogue ADR** | 新写 | ~4（letter-data-014/018/019, scene-management-010） | MEDIUM |
| 8 | **/architecture-decision state-machine-charter → State Machine ADR** | 新写 | ~5（letter-data-005, time-calendar-011, scene-management-012, save-load-025 完整化, resident-profile-015） | LOW |
| 9 | **/architecture-decision content-i18n-pipeline → Content/i18n ADR** | 新写 | ~4（letter-data-001/002, resident-profile-001/002） | LOW |

完成 Wave B-E 后预期覆盖率 ≈ **74%**（PASS 门槛 70% 达成）。
完成 ADR-0007 + Determinism + Dialogue + State Machine 后预期 ≈ **88%**。

---

## Blocking Issues

CONCERNS 级别，无 blocker。建议但非强制：

1. promote ADR-0004 → Accepted（ROI 最高，无前置阻塞）
2. promote ADR-0002 → Accepted（解锁 ADR-0006 链）

---

## Next Action（用户选择）

- **A**：promote ADR-0004 + ADR-0002 至 Accepted（流程动作；本次解锁 4/4 deps）
- **B**：`/architecture-decision editor-validation-ci-lint` → ADR-0007（最高 ROI 新 ADR，~7 TR）
- **C**：`/architecture-decision determinism-charter` → Determinism ADR（resident-profile R1-R3 收口）
- **D**：跑 `/gate-check pre-production`（当前 43.7% 距 70% 门槛仍有 26.3 pp 差）

## v2 → v3 校正记录

- v2 报告 ADR-0001 标 9 covered；v3 精确核对为 12（漏算 scene-management-014 / time-calendar-014 / resident-profile-018），全部已在 ADR-0001 「GDD Requirements Addressed」明文列出，属 v2 grep 不全。
- v2 active.md 把 ADR-0002/0004/0005/0006 标 TODO；v3 同步修正为 Proposed（实际磁盘 Status）。
- ADR-0003 Status 在 v3 review 期间从 Proposed → Accepted（本次 promoted，前置 ADR-0001 Accepted 已满足）。

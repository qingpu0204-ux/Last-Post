# ADR-0001: Save-Load End-to-End Performance Budget (Tiered Serialize + Listener Total)

## Status
Accepted (promoted 2026-05-17 — resident-profile.md 已实际引用 D-1/D-3/V-2 满足前置；ADR-0003 priority-listener-bus 已 enables 并依赖此 Accepted 状态)

## Date
2026-05-16

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Core (Threading / WorkerThreadPool / Frame Budget) |
| **Knowledge Risk** | HIGH（4.5 / 4.6 post-LLM-cutoff，本 ADR 未依赖任何 4.4+ 新增 API；godot-specialist 已轻度验证） |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`, `breaking-changes.md`（无相关 Core 破坏性变更影响本决策） |
| **Post-Cutoff APIs Used** | None — 仅依赖 `WorkerThreadPool.add_task` / `call_deferred` / `ResourceSaver.save` / `Time.get_ticks_usec`，均为 4.x 全程稳定 API。注：4.5 新增 `Object.duplicate_deep()` 列为未来 fast-path 候选，本 ADR 不强制使用（见 R-3） |
| **Verification Required** | CI baseline `tests/perf/save_perf_test.gd` 必须在 fixture Day 30 上同时验证 Foundation tier ≤ 0.7 ms P95 与 Feature tier ≤ 0.3 ms P95；day_ended 整帧 P99 < 8.3 ms；样本量 ≥ 200 次（见 R-2 — Windows QPC 抖动补偿） |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | None（项目首个 ADR） |
| **Enables** | resident-profile.md（Section A Overview 可引用本 ADR）；weather / inner-monologue / journal-book / keepsake 任一未来 stateful 系统 GDD |
| **Blocks** | resident-profile.md Phase 4 续写需在本 ADR 至少进入 Proposed 后才能 Section A 引用 |
| **Ordering Note** | 后续任何 stateful 系统接入 SaveData root 之前，必须显式申报其 tier 归属（Foundation 0.7 ms / Feature 0.3 ms），并在自身 GDD Acceptance Criteria 中加 perf AC 条目 |

## Context

### Problem Statement

save-load.md Rule 7.5 当前锁定「每个 stateful 系统 `serialize()` 主线程同步 ≤ 0.7 ms，未来新系统**不动态压缩老系统预算**」。该规则与 save-load Rule 7.1「主线程同步阶段总预算 ≤ 5.0 ms（硬上限）」+ phase A「Serialize 上游状态 ≤ 2.0 ms 目标」组合**数学上不自洽**：

| 已 / 将接入 SaveData root 的 stateful 系统 | 来源 | 当前 serialize 契约 |
|---|---|---|
| LetterDataSystem | letter-data Save/Load 跨锁 | ≤ 0.7 ms |
| DayManager | time-calendar Rule 7 | ≤ 0.7 ms |
| SceneManager | scene-management Rule 7 | ≤ 0.7 ms |
| ResidentProfile（设计中） | resident-profile.md Paused | TBD |
| Weather（未来） | systems-index.md | TBD |
| InnerMonologue（未来） | systems-index.md | TBD |
| JournalBook（未来） | systems-index.md | TBD |
| Keepsake（未来） | systems-index.md | TBD |

最坏情况 8 × 0.7 ms = **5.6 ms** 已超 5.0 ms 总上限 0.6 ms；按 systems-index 全展开 9 系统 = **6.3 ms** 超 1.3 ms。Rule 7.5「不动态压缩」与「未来系统按 0.7 ms 接入」组合保证了**第 8 个系统接入即破契约**。

同时，save-load Rule 3.2 列出 day_ended 单帧帧序为 HIGHEST=0 (letter-data) → NORMAL=100 (其它 stateful 推进) → LOWEST=999 (SaveSystem)，但**全帧总耗时**仅在 time-calendar Rule 8「lag-spike P99 < 8.3 ms 半帧」隐式约束下，未做正式预算分配。如果 SaveSystem 占满 5.0 ms 同步阶段，留给 HIGHEST + NORMAL listeners 的预算只剩 ≤ 3.3 ms，需明文化。

### Constraints

- save-load Rule 7.1 phase A/B/C/G 主线程同步阶段 ≤ 5.0 ms 硬上限**不可放宽**（已锁玩家可感知阈值与 Pillar 1 协同）
- time-calendar Rule 8 lag-spike P99 < 8.3 ms 半帧契约**不可放宽**
- letter-data / time-calendar / scene-management 三个已 APPROVED 的 0.7 ms serialize 契约**不可压缩**（避免 propagate-design-change 链式回弹）
- 项目目标平台 Steam Deck（technical-preferences.md），帧预算 16.6 ms / 60 FPS 不可降级
- Engine = Godot 4.6 + GDScript（2D），WorkerThreadPool / call_deferred API 限制下，phase A serialize 必须主线程同步（Rule 7.1 异步边界已锁）

### Requirements

- 必须容纳 systems-index.md 已列出的 ~9 个 stateful 系统全部接入 SaveData root
- 必须保留「新系统接入不压缩老系统」的稳定性承诺
- 必须给 day_ended priority listener 链条明文总预算
- 必须可通过 CI baseline 测试机械化校验（不能依赖人工目测）

## Decision

采用**两层 serialize 预算阶梯**（tiered serialize budget），并明文化 **day_ended 整帧 priority listener 总预算分配**。

### D-1: Tiered Serialize Budget Ladder

| Tier | P95 Serialize 上限 | 资格条件 | 归属系统 |
|---|---|---|---|
| **Foundation** | ≤ 0.7 ms | 系统是 letter-data L1/L2/L3 仲裁直接依赖 OR 是 day_ended priority bus / SaveData root 协议本身的拥有者 | letter-data, time-calendar (DayManager), scene-management (SceneManager) |
| **Feature** | ≤ 0.3 ms | 所有其它接入 SaveData root 的 stateful 系统 | resident-profile, weather, inner-monologue, journal-book, keepsake, 以及未来同类 |

- Foundation tier 资格**封闭**：当前三系统终生有效，**不再新增 Foundation tier 系统**（除非配新 ADR 显式扩容）
- Feature tier 上限 0.3 ms 是**单系统硬契约**，不允许「借支」
- 容量校核：3 × 0.7 + 6 × 0.3 = **3.9 ms** P95 serialize 总耗时，留 1.1 ms 给 phase B/C/G + 安全余量

### D-2: day_ended 整帧 Priority Listener 总预算

| 帧序段 | 占用 listener | P95 预算 | P99 硬上限 |
|---|---|---|---|
| HIGHEST=0 listeners（不含 SaveSystem） | letter-data L2 + 未来同优先级 | ≤ 1.0 ms | ≤ 1.5 ms |
| NORMAL=100 listeners（不含 SaveSystem） | inner-monologue / fade 起步 / 未来同优先级 | ≤ 1.5 ms | ≤ 2.0 ms |
| LOWEST=999 SaveSystem（phase A+B+C+G） | save-load Rule 7.1 | ≤ 3.65 ms 设计目标 / ≤ 5.0 ms 硬上限 | ≤ 5.0 ms |
| `_post_day_ended` 钩子 | DayManager（is_residual 切换等） | ≤ 0.3 ms | ≤ 0.5 ms |
| **day_ended 整帧合计** |  | **≤ 6.45 ms** 设计目标 | **≤ 8.3 ms 硬上限**（与 time-calendar Rule 8 lag-spike 对齐） |

### D-3: Feature Tier 接入门槛（明文化）

未来任意 stateful 系统接入 SaveData root 必须满足全部：

1. 在自身 GDD 中显式申报 tier（Foundation 需新 ADR / Feature 默认 0.3 ms）
2. 在 GDD Acceptance Criteria 中加一条 BLOCKING perf AC：`serialize() P95 ≤ 0.3 ms`（Feature tier）
3. 提交时附带 `tests/perf/<system>_serialize_test.gd` 单元测试（样本量 ≥ 200，含 P50/P95/P99 + stddev）
4. 第一次接入 PR 必须更新 `tests/perf/save_baseline.json`，并通过 CI 20% 回归阈值检查

### Key Interfaces

- **不引入新接口**。沿用 save-load Rule 7 已锁的 `serialize() -> <SystemSlug>SaveData` / `deserialize(data)` 双面契约
- **新增静态校验项**（godot-specialist code review 规则）：
  - 在 `SaveData` root 新增 `@export var <slug>` 字段的 PR 必须 grep 到对应 perf 测试文件存在
  - lint 表达式：每个 SaveData @export 字段须在 `tests/perf/save_perf_test.gd` 中有同名 P95 断言
- **实现风格惯例**（4.6 idiomatic）：
  - 异步结果上报使用 `save_completed.emit.call_deferred(result)`（**不**使用 legacy `call_deferred("emit_signal", "save_completed", result)`，4.5+ 起官方更倾向类型安全 signal 调用形式）
  - WorkerThreadPool task_id 必须保留并在 SaveSystem 退出时 `wait_for_task_completion(task_id)`（防回调悬空，见 R-1）

### Architecture Diagram

```
day_ended emit (DayManager)
  │
  ├─ [t = 0.0 ms] HIGHEST=0 listeners (≤ 1.0 ms)
  │     └─ letter-data L2 evaluate
  │
  ├─ [t ≤ 1.0 ms] NORMAL=100 listeners (≤ 1.5 ms)
  │     └─ inner-monologue / fade init
  │
  ├─ [t ≤ 2.5 ms] LOWEST=999 SaveSystem (≤ 5.0 ms)
  │     ├─ phase A serialize ── Foundation tier (3 × 0.7 = 2.1 ms)
  │     │                    └─ Feature tier   (6 × 0.3 = 1.8 ms)  共 3.9 ms
  │     ├─ phase B build root SaveData         (≤ 1.5 ms)
  │     ├─ phase C WorkerThreadPool.add_task   (≤ 0.1 ms)
  │     └─ phase G save_completed.emit.call_deferred() (≤ 0.05 ms)
  │
  └─ [t ≤ 7.5 ms] _post_day_ended hook (≤ 0.3 ms)
        └─ is_residual flip / scene transition

Total day_ended frame: ≤ 6.45 ms target / ≤ 8.3 ms ceiling
WorkerThreadPool (off main thread): write .tmp → backup rotate → atomic rename (≈ 50-200 ms)
```

## Alternatives Considered

### Alternative A: 抬高主线程同步硬上限到 7.5 ms
- **Description**: 把 save-load Rule 7.1 的 5.0 ms 改为 7.5 ms，保留 Rule 7.5 的「每系统 0.7 ms 不压缩」
- **Pros**: 不动任何 GDD 跨锁；让 ~10 个系统都用 0.7 ms 装得下
- **Cons**: 7.5 ms 同步阶段 + 1.0 ms HIGHEST + 1.5 ms NORMAL = day_ended 整帧 10 ms，**超 time-calendar Rule 8 lag-spike 上限 8.3 ms**（半帧）；玩家 Steam Deck 上「完成日志」瞬间可能感知到 1 帧（~17 ms）顿点；未做 Steam Deck 实测前无法确信「温柔接住」基调不被破坏
- **Rejection Reason**: 与 time-calendar Rule 8 直接冲突；冲突解法是放宽 lag-spike 上限，但那是 Pillar 1 协同的另一条已 APPROVED 锁，连环放宽风险过大

### Alternative C: 拆时序 — 核心同步 + 特性 next-frame deferred
- **Description**: phase A 仅 serialize Foundation tier；Feature tier 在 fade 开始后 1–3 帧内通过 `call_deferred` 串行追加 serialize；引入新枚举 `SaveResult.PARTIAL_OK`
- **Pros**: 主线程 phase A 仅 2.1 ms，预算最弹性
- **Cons**: 引入 1–3 帧「拔电源丢特性状态」窗口（违反 D2 单一存档槽的语义一致性）；save-load Rule 3.4 / 4 / 6 / 7 全部要重写 async 边界；CI baseline 要拆两层 P95；G.1 上游 bug 静默契约要扩展到 deferred-tier；复杂度增长 +60%，对一个独立叙事游戏 over-engineering
- **Rejection Reason**: 违反「单一存档槽 = 玩家从不看见 partial 状态」的 Pillar 5 工程契约

### Alternative D: 锁 SaveData root 槽上限 ≤ 5
- **Description**: 硬封顶 SaveData root ≤ 5 个 stateful 系统槽；新特性必须合并进现有 owner（weather → time-calendar，journal-book → letter-data）
- **Pros**: 运行期最简
- **Cons**: 设计期 owner 责任变模糊（letter-data 同时持有信件 + 日志 = 系统职责膨胀）；resident-profile 是否独占 1 槽要现场仲裁；GDD 切分语义被预算反向绑架，违反 systems-index.md 设计期切分初衷
- **Rejection Reason**: 让运行期预算决定设计期 owner 划分，因果倒置；未来特性合并的设计成本 > 分层预算的工程成本

## Consequences

### Positive

- letter-data / time-calendar / scene-management 三个 APPROVED 的 0.7 ms 契约**完全不动**，无 propagate-design-change 涟漪
- 三 Foundation + 六 Feature 共 9 系统装入预算，留 ≥ 1.1 ms 主线程安全余量 + 0.8 ms day_ended 整帧安全余量
- day_ended 整帧 P99 8.3 ms 与 time-calendar Rule 8 lag-spike 严格对齐，**两条 APPROVED 锁不再隐式冲突**
- Feature tier 0.3 ms 强制约束反向促使新系统设计期就考虑 dirty-flag / 增量 serialize / 数据稀疏化，长期复利

### Negative

- resident-profile.md 设计期被压在 0.3 ms：~12 居民 + 关系矩阵 typed Resource 在 P95 0.3 ms 内 serialize 是**紧约束**，可能需要：稀疏关系矩阵 / 居民上限 / 静态 ID 预扁平化。这是设计期工作量增加
- inner-monologue / journal-book 等富文本系统 0.3 ms 同样紧；可能需要「独白文本走 letter-data registry 借渠 / 仅 serialize 玩家选择 ID 而非全文」
- godot-specialist code review 规则增加一条静态 lint（grep 校验 perf 测试存在），CI 时间略增

### Risks

- **R-1（WorkerThreadPool 回调悬空）**：fire-and-forget 派发后若 SaveSystem 在 task 完成前被释放（场景切换 / 退出游戏），回调 Callable 指向已析构对象会触发崩溃或静默丢失结果。**Mitigation**：SaveSystem.`_exit_tree()` 与 `NOTIFICATION_WM_CLOSE_REQUEST` 内必须 `WorkerThreadPool.wait_for_task_completion(task_id)`；task_id 由 phase C `add_task()` 返回值保留在 `_in_flight_task_ids: Array[int]`，OK 信号上报后移除。godot-specialist code review 静态检查项。
- **R-2（Windows QPC 抖动导致 P95 假阳性）**：`Time.get_ticks_usec()` 微秒精度本身够，但 Windows 上 QPC 抖动 ±10–50 μs 相对 0.3 ms 目标是 ~15% 噪声。100 次采样的 P95 在 GDScript 解释器抖动下假阳性风险高。**Mitigation**：`tests/perf/save_perf_test.gd` 样本量 ≥ 200；baseline.json 同时记录 P50/P95/P99 + stddev；CI 回归门槛使用 **P95 + 2σ** 而非裸 P95；首次 baseline 建立后跑 3 次连续 CI 取均值锚定。
- **R-3（4.5 duplicate_deep 误用）**：4.5 新增 `Object.duplicate_deep()` 看似可作 Feature tier serialize fast-path，但产物仍是 Resource 树（不是 save-friendly Dictionary），反序列化语义与现行 `serialize() -> <SystemSlug>SaveData` typed Resource 协议**不完全对齐**。**Mitigation**：若未来某 Feature tier 系统尝试用 duplicate_deep() 作 fast-path，必须在该系统 GDD Save/Load 节显式说明产物类型与 deserialize 路径；不允许默认 fallback 到 duplicate_deep()。
- **R-4（Feature tier 0.3 ms 实测不够）**：resident-profile / journal-book 等首次实测可能 P95 超 0.3 ms。**Mitigation**：触发本 ADR 的 superseding ADR-0001a（重调分层比例），不允许「把 0.3 偷偷改成 0.5」绕过；该路径写入 D-3 接入门槛文档。
- **R-5（HIGHEST/NORMAL listeners 实测超 D-2 表）**：letter-data L2 + inner-monologue 等首次实测可能超 1.0 / 1.5 ms。**Mitigation**：`tests/perf/day_ended_frame_test.gd` 是新增 BLOCKING test，必须在第一个 NORMAL listener 落地时同步编写；超限触发 listener owner GDD 走 quick-design 优化。
- **R-6（Foundation tier 扩容请求）**：未来可能出现「这个系统也是 Foundation」的扩容申请。**Mitigation**：D-1 明文化「Foundation tier 封闭」；任何申请必须走新 ADR，不允许在 Feature GDD 内自我升级。

## GDD Requirements Addressed

| GDD System | Requirement | How This ADR Addresses It |
|------------|-------------|--------------------------|
| save-load.md | Rule 7.5「每系统 serialize() ≤ 0.7 ms」+「不压缩老系统预算」 | 用 Foundation 0.7 ms 保留三老系统契约；新增 Feature 0.3 ms tier 容纳 6 个未来系统，数学上自洽 |
| save-load.md | Rule 7.1 phase A「Serialize 上游状态 ≤ 2.0 ms」 | phase A 实际预算更新为 3.9 ms（Foundation 2.1 + Feature 1.8），仍在 5.0 ms 总上限内；GDD Rule 7.1 phase A 目标改为 ≤ 4.0 ms |
| save-load.md | AC-7.7「每个 stateful 系统 serialize() P95 ≤ 0.7 ms」 | 拆为 AC-7.7a (Foundation ≤ 0.7 ms) + AC-7.7b (Feature ≤ 0.3 ms) |
| time-calendar.md | Rule 8 lag-spike P99 < 8.3 ms 半帧 | day_ended 整帧 P99 ≤ 8.3 ms 与本契约严格对齐，本 ADR 不放宽 |
| letter-data-system.md | Save/Load Serialization ≤ 0.7 ms 跨锁 AC（待加） | 明文归类为 Foundation tier，0.7 ms 契约不变 |
| scene-management.md | Rule 7 serialize ≤ 0.7 ms | 明文归类为 Foundation tier，0.7 ms 契约不变 |
| resident-profile.md | Phase 4 Section A 待写 Overview | Overview 可引用本 ADR；resident-profile 归类为 Feature tier，serialize ≤ 0.3 ms 是 Section H 必加 AC |

## Performance Implications

- **CPU**: day_ended 整帧 P95 目标 6.45 ms / P99 上限 8.3 ms（不变；与现状协同）
- **Memory**: 无影响
- **Load Time**: 无影响
- **Network**: N/A（单机叙事走路游戏）

## Migration Plan

1. **本 ADR Accepted 之后**：用 `/propagate-design-change ADR-0001` 扫描并更新 save-load.md Rule 7.1 / 7.5 / AC-7.7（拆 a/b）/ Rule 3.2 帧序表注脚
2. **resident-profile 续写时**：Section H Acceptance Criteria 加 AC-resident-profile-perf：`serialize() P95 ≤ 0.3 ms`
3. **letter-data / time-calendar / scene-management**：在各自 GDD Dependencies 节加一行注脚「Foundation tier per ADR-0001」
4. **systems-index.md**：在每个未来 stateful 系统旁加 tier 标记（默认 Feature）
5. **tests/perf/save_perf_test.gd**：拆 P95 断言为 Foundation / Feature 双套；新增 `tests/perf/day_ended_frame_test.gd`；样本量提到 ≥ 200，加 stddev 与 P95+2σ 回归门槛

## Validation Criteria

- **V-1**：`tests/perf/save_perf_test.gd` 在 fixture Day 30 上 Foundation tier 三系统每个 serialize() **P95 + 2σ ≤ 0.7 ms**（样本量 ≥ 200）
- **V-2**：同测试 Feature tier 任一系统 serialize() **P95 + 2σ ≤ 0.3 ms**（样本量 ≥ 200）
- **V-3**：`tests/perf/day_ended_frame_test.gd` 整帧 P99 ≤ 8.3 ms
- **V-4**：Steam Deck 实机抽样（≥ 5 次 day_ended）人工目测无可感知「完成日志按钮」延迟（advisory，非 BLOCKING）
- **V-5**：CI baseline.json schema 扩展为含 `foundation_tier_p95_ms[3]` 与 `feature_tier_p95_ms[N]`，每条目同时记录 `stddev_us`
- **V-6**：godot-specialist code review checklist 加：①SaveData @export 字段 ↔ perf 测试同名断言存在 ②SaveSystem.`_exit_tree()` / quit 通知中调用 `WorkerThreadPool.wait_for_task_completion(task_id)`

## Related Decisions

- save-load.md（主受影响 GDD）
- time-calendar.md Rule 8（lag-spike 协同锁）
- letter-data-system.md Save/Load Serialization 跨锁
- scene-management.md Rule 7
- resident-profile.md（Section H 未来 AC 引用本 ADR）

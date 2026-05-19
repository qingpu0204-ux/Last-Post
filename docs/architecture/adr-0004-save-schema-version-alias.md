# ADR-0004: Save Schema Charter — Typed Resource Root + Dual-Anchor Version + 5-Step Alias Migration

## Status
Accepted (2026-05-17, promoted from Proposed — v4 architecture review；前置 ADR-0001 Accepted 已就绪；0 cross-ADR 冲突 / 0 engine 问题 / 0 GDD revision flags；ROI 最高 13 TR)

**Amended (2026-05-17, post-v5)**: D-1 末段追加"运行时镜像（autoload-held，不进 root）"normative reference 项（指向 ADR-0006 D-1 + scene-management.md § Rule 4），收口 TR-scene-management-006 partial→covered。无规则变更。

## Date
2026-05-17

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Core / Persistence (Resource serialization + schema versioning) |
| **Knowledge Risk** | HIGH（4.5 / 4.6 post-LLM-cutoff；本 ADR **不**引入任何 4.4+ 新 API，所用 API 已在 ADR-0001 specialist 验证过 — 风险已传递确认） |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`, `current-best-practices.md`（Resource @export 持久化节）, `breaking-changes.md`（无 Persistence 域影响本决策的破坏性变更）, `deprecated-apis.md`（无相关弃用 API） |
| **Post-Cutoff APIs Used** | None — 仅依赖 `class_name X extends Resource` / `@export` / `PROPERTY_USAGE_STORAGE` / `String.sha256_text()` / `ResourceLoader.load(..., "", CACHE_MODE_REPLACE)`，全部为 4.0+ 全程稳定 API |
| **Verification Required** | (1) BLOCKING `tests/unit/save_load/test_dual_anchor_version.gd` —— 4 路径：`<MIN` 拒绝 / `>CURRENT` 拒绝 / `MIN≤v<CURRENT` 走 migrator 链 / `==CURRENT` 直接 deserialize；(2) BLOCKING `tests/unit/save_load/test_alias_resolution_5_steps.gd` —— 5 步算法每条规则一个 case；(3) BLOCKING `tests/unit/save_load/test_schema_fingerprint.gd` —— 字段加减 → fingerprint 改变 → dev build 软警告；(4) BLOCKING `tests/unit/save_load/test_migrator_idempotent.gd` —— 同 migrator step 连续调用 2 次结果与 1 次相同；(5) BLOCKING editor lint `tests/editor/test_alias_warning_threshold.gd` —— aliases.size() > 16 时 push_warning 一次（不 reject）；(6) ADVISORY `godot-specialist` code review checklist 加：所有 typed sub-Resource 类必须显式声明 `MIN_SUPPORTED_VERSION` / `CURRENT_VERSION` 双常量 |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0001 Accepted（D-3 接入门槛要求新系统申报 Foundation/Feature tier；tier 概念由 ADR-0001 D-1 定义） |
| **Enables** | ADR-0005 Atomic Write + N=3 Backup + Quarantine（backup 内容必须遵守本 ADR 锁定的 root schema）；resident-profile.md / weather / inner-monologue / journal-book / keepsake 任一未来 stateful 系统 GDD 接入 SaveData root |
| **Blocks** | 5 个已 APPROVED GDD 的 implementation epics 中所有 schema / alias / version 相关 stories（save-load TR-save-load-002/003/004，letter-data §5c TR-letter-data-009/010/011，resident-profile TR-resident-profile-009/024/025，time-calendar Rule 7 TR，scene-management Rule 7 D6 TR） |
| **Ordering Note** | 本 ADR 必须早于 ADR-0005 进入 Accepted（ADR-0005 backup 链协议依赖 schema 形状已锁）；resident-profile Phase 4 续写 Section H Acceptance Criteria 需引用本 ADR D-3 接入门槛 |

## Context

### Problem Statement

5 份 APPROVED GDD 各自独立镜像了同一份**「typed Resource sub-Resource + 双锚 version + alias 改名兼容」存档协议**：

| GDD | 镜像位置 | 镜像内容 |
|---|---|---|
| save-load.md | Rule 2 SaveData Root + Rule 6 Migrator | root 容器形状、双锚 version、schema_fingerprint、STATIC_SLOTS 命名硬契约 |
| letter-data-system.md | § Save Migration via Aliases (5 步算法) | aliases 数组 + 5 步 alias 解析（real-id 优先 / alias 解析 / _orphans / collision reject / runtime state carry over） |
| resident-profile.md | R4 (5 步算法 — 与 letter-data § 5c "同形") | 同上 5 步 |
| time-calendar.md | Rule 7 D6 cleanup | typed sub-Resource `TimeCalendarSaveData` + MIN/CURRENT 双锚 |
| scene-management.md | Rule 7 D6 | typed sub-Resource `SceneManagerSaveData` + MIN/CURRENT 双锚 |

**漂移风险**：5 处镜像没有任何 ADR 把它固化为工程合同。如果某 designer 在 letter-data §5c 把第 3 步 _orphans 行为改成"静默丢弃"，resident-profile R4 的镜像不会自动同步；编辑期校验（ADR-0001 R-3 Foundation tier letter-data 验证）就会与运行期 alias 解析行为分裂。

**遗留收口项**（save-load.md Q-MIG-1 显式列出）：跨多版本 migrator 链（如 v1→v3 = v1→v2 + v2→v3）的中间步骤抛异常时的回滚 spec 待 ADR。MVP CURRENT_VERSION=1 不触发，但**第二次 schema-break PR 之前**必须锁。

**架构 review 定位**（`docs/architecture/architecture-review-2026-05-17-v2.md` 第 75/132/152 行）：本 ADR 解决约 **10 个 TR**（resident-profile 009/024/025 + letter-data/save-load/time-calendar/scene-management 同形 schema 类），是当前最高 ROI 的待写 ADR。

### Constraints

- **不可放宽的硬契约**（已锁，不可破）：
  - save-load Rule 2 已锁 SaveData root 字段集合（`version` / `schema_fingerprint` / `saved_at_iso` + 三 typed sub-Resource 槽 `letter_data` / `time_calendar` / `scene_manager`）
  - 三 Foundation tier 系统的 sub-Resource class 命名 `LetterDataSaveData` / `TimeCalendarSaveData` / `SceneManagerSaveData`（save-load Rule 2.1 + 三上游 GDD 锁，rename = schema-break）
  - letter-data § 5c **5 步 alias 算法**已 APPROVED，本 ADR 仅升级为 project-wide charter，**不**改算法语义
  - resident-profile R4 与 letter-data § 5c 必须**始终同形**（resident-profile R4 注脚明确"与 letter-data §5c 同形"）
  - schema_fingerprint 算法（save-load Rule 2.3 / Formula F3）已锁：SHA256 16 hex chars / `STATIC_SLOTS` 静态列表 / 不参与 D5 错误恢复
  - ADR-0001 D-3 接入门槛：任何新 stateful 系统接入 SaveData root 必须显式申报 Foundation 0.7 ms / Feature 0.3 ms tier 归属
- **跨 GDD 一致性约束**：5 GDD 中已硬编码的 `MIN_SUPPORTED_VERSION` / `CURRENT_VERSION` 双常量命名不可改动；常量类型必须为 `const ... : int`（GDScript 静态类型）
- **Engine 限制**：Godot 4.6 GDScript `Resource` + `@export` 在 hot reload 后 instance 字段会重置（ADR-0001 引擎层已确认），所以 deserialize 必须**重新构造**，不能 in-place patch
- **TR 覆盖目标**：架构 review 对本 ADR 的覆盖率预期 ~10 TR（review-2026-05-17-v2 第 132 行）

### Requirements

- 必须把 5 处 GDD 镜像的 charter 提升为**唯一 source of truth**：未来任何 GDD 修订该协议必须先改本 ADR
- 必须收口 Q-MIG-1（多跳 migrator 失败语义），且选项必须支持未来 CURRENT_VERSION ≥ 3 时不需要重新设计
- 必须给 alias 数组**编辑期可机械化校验**的 collision 规则
- 必须留**接入门槛清单**：未来 stateful 系统 GDD Approved 时，作者打勾即可知道是否已满足本 ADR 全部接入条件
- 必须可通过 CI 测试机械化校验（不能依赖人工 code review）

## Decision

锁定 **5 大 charter 锚点 + 1 接入门槛清单**，作为 project-wide 工程合同。本 ADR 不复制 GDD 已写好的内容，而是把 5 GDD 镜像中**唯一**且**全部**的工程契约抽到此处；GDD 保留各自的设计语义（如 letter-data 的 _orphans 视觉处理、time-calendar 的 is_residual 切换时机）。

### D-1: SaveData Root Container Shape（root 容器形状硬契约）

**charter 锁**（save-load Rule 2 已写，本 ADR 升级为不可绕过的工程合同）：

```gdscript
class_name SaveData
extends Resource

const MIN_SUPPORTED_VERSION: int = 1   # 升级 = 团队主动放弃旧档迁移成本，必须新 ADR
const CURRENT_VERSION: int = 1         # 每次 schema-break 推 +1

# Header（root 直属字段）
@export var version: int = CURRENT_VERSION
@export var schema_fingerprint: String = ""
@export var saved_at_iso: String = ""

# STATIC_SLOTS（每个 stateful 系统一个 typed sub-Resource 字段）
@export var letter_data: LetterDataSaveData
@export var time_calendar: TimeCalendarSaveData
@export var scene_manager: SceneManagerSaveData
# 未来 stateful 系统按 D-3 接入门槛追加（永远 append 在尾部，永不重排）
```

- **slot 命名规则**：`<system_slug_snake_case>` —— `letter_data` / `time_calendar` / `scene_manager`（已锁，rename = schema-break = CURRENT_VERSION 推 +1 + migrator）
- **slot 顺序**：永远 append 在尾部，**永不重排**（重排不影响字段语义但破坏 schema_fingerprint 稳定性 → 误触软警告）
- **删除 slot**：禁止直接删除字段（破坏 ResourceLoader 反序列化）；老系统下线必须保留 `@export var <slug>: <Type>` 但在 deserialize 时忽略，并在第二次 CURRENT_VERSION 推进时显式删除（两阶段提交）
- **每个 sub-Resource 内部 schema** 由 owning GDD 全权拥有，本 ADR **从不**重新定义
- **运行时镜像（autoload-held，不进 root）**：autoload 持有的运行时缓冲（典型：scene-management.md `WalkingSceneSnapshot` Rule 4）**不**作为 sub-Resource 进入 STATIC_SLOTS。它们的 ownership 与 lifecycle 由 ADR-0006 D-1 State Ownership Matrix 锁定（owner = autoload 自身；非 SaveData root 字段；不参与 schema_fingerprint 计算）。**Normative reference**：ADR-0006 D-1（owner-internal state 不进 root）+ scene-management.md § Rule 4（WalkingSceneSnapshot autoload 持有，不进磁盘 save）。理由：跨场景 dialogue 返回信息属"会话内瞬时镜像"，存档加载后由 letter-data dialogue_resume_required 协议重建（letter-data §L142），无需进入 save schema。

### D-2: Dual-Anchor Version Protocol（双锚版本协议）

**charter 锁**（save-load Rule 2.2 已写，本 ADR 升级为工程合同 + 收口跨系统语义）：

每个 typed sub-Resource class 必须声明双常量：

```gdscript
const MIN_SUPPORTED_VERSION: int = 1
const CURRENT_VERSION: int = 1
@export var version: int = CURRENT_VERSION
```

| 比较 | 行为 | 玩家可感知 |
|---|---|---|
| `loaded.version > CURRENT_VERSION` | **拒绝加载** + PENDING_PLAYER_CHOICE modal | "这份存档来自更新后的游戏版本。要把它移到一边，开新的吗？" |
| `loaded.version < MIN_SUPPORTED_VERSION` | **拒绝加载** + PENDING_PLAYER_CHOICE modal | "这份存档来自较早的版本，无法读出。要把它移到一边，开新的吗？" |
| `MIN ≤ loaded.version < CURRENT` | 链式 migrator 推升到 CURRENT（D-4） | 无可见反馈，正常加载 |
| `loaded.version == CURRENT` | 直接 deserialize + schema_fingerprint 软校验 | 无可见反馈 |

**双锚分别归属规则**：
- root `SaveData` 持自己的 MIN/CURRENT，**与 sub-Resource 各自的 MIN/CURRENT 独立递推**
- 任一 sub-Resource schema-break 不强制推 root MIN/CURRENT；root MIN/CURRENT 仅在**STATIC_SLOTS 集合改变 / fingerprint 算法变 / migrator 链协议变**时推
- MIN_SUPPORTED_VERSION **永远只升不降**，每次升必须**新 ADR + 团队签字放弃旧档迁移**（不允许通过 PR 静默升级）

### D-3: 5-Step Alias Resolution Algorithm（5 步 alias 改名兼容算法）

**charter 锁**（letter-data § 5c + resident-profile R4 已写同形 5 步，本 ADR 升级为 charter 唯一 source of truth）：

任何持有 `aliases: Array[StringName]` 字段的 typed Resource 必须实现以下 5 步解析（编辑器加载期 + 运行时存档加载共用）：

```text
INPUT:  saved_id (StringName, 来自存档)
OUTPUT: target_resource (current resource set 中绑定到的对象) | _orphans 桶

Step 1: real-id 优先
  IF saved_id directly matches some resource R.id IN current resource set
  THEN bind to R, RETURN R
  (即便 saved_id 同时出现在另一资源的 aliases 中也不查；real-id 永远胜)

Step 2: alias 解析次之
  IF Step 1 未命中
  AND saved_id IN some resource L.aliases
  THEN bind to L
       存档运行时改写 saved_id = L.id（持久化）
       L.aliases 不动（跨多次存档稳定）
       RETURN L

Step 3: _orphans 隔离
  IF Step 1 + Step 2 都未命中
  THEN 把 (saved_id, runtime_state) 放入 _orphans 桶
       不静默丢弃；orphan_count 进入 SaveSystem orphan_count 协议（save-load Rule 6.3）
       返回 NULL（调用方按 GDD 各自的 _orphans 视觉/语义处理）

Step 4: Alias collision 编辑器拒绝（启动期校验）
  IF 任意两个资源的 aliases 中出现同一 StringName
  OR 任意资源的 alias 与另一资源的当前 id 冲突
  THEN editor 加载期拒绝构建
       error message: "alias '<name>' on resource '<R_a>' collides with [id|alias] of resource '<R_b>'"
  理由：collision 状态下 alias 解析非确定，破坏 N 重放（letter-data N=10 / resident-profile 接口契约）

Step 5: 迁移时 runtime state 完整 carry over
  Step 2 alias 解析成功后
  存档中该条目的全部 runtime state 字段（按 owning GDD schema）
  完整复制到新 id 绑定上，不重置任何字段
  letter-data: (state, delivered_on_day, delivered_at_timestamp, read_by_player, dialogue_completed)
  resident-profile: (status, met, traits_unlocked, ...)
  未来系统: 由 owning GDD 在 sub-Resource schema 中显式列出 carry-over 字段集合
```

**Alias 数组上限（charter advisory）**：单个 resource 的 `aliases.size() > 16` 时编辑器加载期 push_warning 一次（**不** reject），警告内容："resource '<id>' has <N> aliases (recommended ≤ 16). Consider GC after migration window closes."

  - 软警告等级**不阻塞** editor build，因为 alias 永久保留是 charter 锁定的 (见 D-3 末段 lifecycle 注)
  - 警告但不 reject：避免对某些故事敏感的 letter（写作期反复改名）造成开发体验摩擦

**Alias 生命周期**：永久保留（不 GC）。理由：保证跨 5+ 版本的旧存档迁移仍 100% 可靠；.tres 体积增长可接受（项目生命周期内 letter ≤ 25 / resident ≤ 12，aliases 平均 ≤ 16，最坏总体积 ~640 项 StringName，完全在内存预算内）。

### D-4: Migrator Chain Failure Semantics — Idempotent + Immutable（Q-MIG-1 收口）

**charter 锁**（save-load.md Q-MIG-1 显式留给本 ADR，**首次明文化**）：

每个 stateful 系统的 migrator 链必须满足两个工程合同：

**M-1 Pure Function Contract（纯函数合同）**：
```gdscript
func migrate_v_n_to_v_n_plus_1(input: <SubResource>) -> <SubResource>:
    # 必须返回 NEW Resource instance（input 不被修改）
    # 必须 idempotent：连续调用 2 次结果 == 1 次结果
    # 不允许触发任何全局副作用（不 emit signal / 不写文件 / 不读其他系统状态）
```

**M-2 Chain Atomicity（链原子性）**：
- 多跳链 v_n → v_{n+1} → ... → CURRENT 由 SaveSystem.deserialize 顶层串调
- **任意一跳 step 抛异常 → 整链立刻中止 → 顶层捕获 → 回滚到原始 v_n 输入 root → 量化为 SaveResult.FAIL_VALIDATION**
- 顶层不保留任何"半迁移"中间状态；走 save-load Rule 6 backup fallback 路径
- 玩家可感知反馈："这份存档迁移过程出错，迁移已取消、不会留下一半状态" + 回主菜单 / [尝试加载备份]

**为什么选 immutable 而不是 all-or-nothing snapshot**：
- snapshot 方案需在每跳前 dump 一份 root 镜像（内存翻倍 + 时间成本）
- immutable 让每跳失败都自然回到入口（input 未被修改 = 天然 snapshot）
- 强制 owning GDD 编写时不能图省事 in-place mutate，长期 ROI 高
- 测试可机械化（test_migrator_idempotent.gd 直接断言 input == input_after_migrate）

**M-3 多跳测试要求**：当 CURRENT_VERSION 推到 ≥ 3 时（即首次出现真正多跳），**owning GDD 的 sprint 必须包含**一条 BLOCKING test：
```gdscript
# 用 v1 fixture 走完 v1→v2→v3 链，断言：
# (1) 最终结果 == 直接给 v3 fixture 反序列化的结果
# (2) 中间任意一跳人工抛异常 → 回到入口 v1（input 不变）+ 顶层 FAIL_VALIDATION
```

### D-5: Schema Fingerprint Soft Warning（schema_fingerprint 软警告契约）

**charter 锁**（save-load Rule 2.3 + Formula F3 已写，本 ADR 升级为工程合同）：

```text
KEYS_root  = { "root::" + f.name | f ∈ root.@export, f.name ≠ "schema_fingerprint" }
KEYS_subs  = { slot + "::" + f.name | slot ∈ STATIC_SLOTS, f ∈ root[slot].@export, root[slot] ≠ null }
KEYS_all   = sort(KEYS_root ∪ KEYS_subs)
fingerprint = SHA256( join("|", KEYS_all) ).hex().substr(0, 16)
```

- **写入时**：保存路径在 atomic write 前计算 fingerprint 写入 `root.schema_fingerprint`
- **加载时**：deserialize 后比较 `loaded.schema_fingerprint != compute_fingerprint(loaded_class)`
  - **dev build**：弹黄色 toast「Schema fingerprint 不匹配：可能有字段加减未推 version。已照常加载。」+ 日志详写 expected vs actual
  - **release build**：写一行 warning log，玩家无感，照常加载（不阻塞）
- **不参与 D5 错误恢复路径**（fingerprint 仅算 main.res 一次性，不写 backup 链）
- **STATIC_SLOTS 列表**与 root `@export` 字段集合必须手动同步：每次 root 加 slot 时在同一 PR 内同步更新 STATIC_SLOTS 常量（godot-specialist code review checklist 卡）

**为什么是软警告而不是硬错误**：硬错误（version mismatch）走双锚点（D-2）；fingerprint 解决的是**程序员失误**（加字段忘推 version），面向开发者的静默警报，不应面向玩家暴露——release build 的玩家不需要看到「指纹不匹配」这种工程语言。

### D-6: 接入门槛清单（New System Onboarding Checklist）

**charter 锁**（首次明文化）：任何新 stateful 系统 GDD 接入 SaveData root 之前必须满足：

| # | 项 | 验证方式 | 阻塞级别 |
|---|---|---|---|
| 1 | 系统 GDD 已 APPROVED | `/design-review` 输出 PASS | BLOCKING |
| 2 | typed sub-Resource class 已定义（命名 `<SystemName>SaveData extends Resource`） | godot-specialist code review | BLOCKING |
| 3 | 双常量 `MIN_SUPPORTED_VERSION` / `CURRENT_VERSION` 已声明（const int） | grep 匹配 | BLOCKING |
| 4 | sub-Resource 内 `@export var version: int = CURRENT_VERSION` 已声明 | grep 匹配 | BLOCKING |
| 5 | tier 归属已申报（Foundation 0.7 ms / Feature 0.3 ms，per ADR-0001 D-1） | GDD Acceptance Criteria 显式写明 | BLOCKING |
| 6 | save-load.md Rule 2.1 SaveData root 已 append 对应 slot 字段（命名 `<system_slug>` snake_case） | save-load.md PR diff | BLOCKING |
| 7 | save-load.md STATIC_SLOTS 常量已同步追加 | grep 匹配 | BLOCKING |
| 8 | systems-index.md 在该系统旁加 tier 标记（默认 Feature） | grep 匹配 | BLOCKING |
| 9 | sub-Resource 内若有 `id` / `aliases` 类字段：必须实现 D-3 5 步 alias 解析（且 carry-over 字段集合显式列出） | unit test 5 cases pass | BLOCKING |
| 10 | tests/perf/save_perf_test.gd 已加该 tier 对应的 P95 + 2σ 断言 | CI run | BLOCKING |

**未通过此清单的系统不允许把数据写入 SaveData root**——godot-specialist code review 阶段卡死（grep 上述 10 项 → 任一未满足 → reject）。

### Architecture Diagram

```text
                    ┌─────────────────────────────────────────────────────┐
                    │           SaveData (Root, ADR-0004 D-1)             │
                    │  version + schema_fingerprint + saved_at_iso        │
                    │  ────────────── STATIC_SLOTS ──────────────         │
                    │  letter_data: LetterDataSaveData     (Foundation)   │
                    │  time_calendar: TimeCalendarSaveData (Foundation)   │
                    │  scene_manager: SceneManagerSaveData (Foundation)   │
                    │  resident_profile: ResidentProfileSaveData(Feature) │
                    │  <future system slot>                       (...)   │
                    └────────────────────────┬────────────────────────────┘
                                             │
                    ┌────────────────────────┴─────────────────────────────┐
                    │  各 sub-Resource 内部 schema by owning GDD            │
                    │  双锚 version (D-2) — MIN_SUPPORTED + CURRENT         │
                    │  ─────────────────────────────────────────────────   │
                    │  版本比较 → 4 路径分支                                │
                    │   ├── > CURRENT       → 拒绝 + modal                  │
                    │   ├── < MIN           → 拒绝 + modal                  │
                    │   ├── MIN ≤ v < CURR  → migrator chain (D-4)          │
                    │   └── == CURRENT      → 直接 deserialize + fingerprint(D-5) │
                    └──────────────────────────────────────────────────────┘

         如果 sub-Resource 含 id/aliases：
         ┌──────────────────────────────────────────────────────────────┐
         │   5-Step Alias Resolution (D-3, charter)                      │
         │   1. real-id 优先                                              │
         │   2. alias 解析次之 (改写 saved_id = L.id 持久化)              │
         │   3. _orphans 隔离 (orphan_count → save-load Rule 6.3)         │
         │   4. collision 编辑器拒绝 (build-time)                         │
         │   5. runtime state 完整 carry over                             │
         └──────────────────────────────────────────────────────────────┘
```

### Key Interfaces

```gdscript
# 1. 任何 typed sub-Resource 必须满足的形状（D-1 + D-2 + D-6）
class_name <SystemName>SaveData
extends Resource

const MIN_SUPPORTED_VERSION: int = <int>   # D-6 #3
const CURRENT_VERSION: int = <int>         # D-6 #3
@export var version: int = CURRENT_VERSION # D-6 #4
@export var <fields>: <typed>              # owning GDD 定义

# 2. Migrator step 的纯函数契约（D-4 M-1）
static func migrate_v_n_to_v_n_plus_1(input: <SubResource>) -> <SubResource>:
    # input 不被修改；返回新 instance；idempotent
    var output := <SubResource>.new()
    # ... 字段映射 + 默认值填充 ...
    output.version = <n+1>
    return output

# 3. Alias 解析（D-3）—— 只在持有 id+aliases 字段的 system 中实现
func resolve_alias(saved_id: StringName) -> Variant:
    # Step 1: real-id 优先
    var hit := find_by_id(saved_id)
    if hit != null:
        return hit
    # Step 2: alias 解析
    for r in all_resources():
        if saved_id in r.aliases:
            return r
    # Step 3: _orphans
    return null  # 调用方按 _orphans 协议处理

# 4. SaveData root fingerprint（D-5）—— 由 SaveSystem 单一持有
static func compute_fingerprint(root: SaveData) -> String:
    var keys: Array[String] = []
    for prop in root.get_property_list():
        if prop.usage & PROPERTY_USAGE_STORAGE and prop.name != "schema_fingerprint":
            keys.append("root::" + String(prop.name))
    for slot in STATIC_SLOTS:
        var sub: Resource = root.get(slot)
        if sub != null:
            for prop in sub.get_property_list():
                if prop.usage & PROPERTY_USAGE_STORAGE:
                    keys.append(slot + "::" + String(prop.name))
    keys.sort()
    return "|".join(keys).sha256_text().substr(0, 16)
```

## Alternatives Considered

### Alternative 1: 薄 ADR — 仅 normative reference 指向 GDD
- **Description**：ADR 只列 5 GDD 的章节锚点（save-load Rule 2、letter-data §5c 等），声明它们是 charter，不复制内容
- **Pros**：避免 ADR 与 GDD 内容重复；维护成本低
- **Cons**：未解决核心 problem（GDD 局部修订仍可让 5 处镜像漂移）；无法收口 Q-MIG-1（GDD 没写）；无法定义 D-6 接入门槛清单（GDD 是设计语义层，不该写工程接入流程）
- **Rejection Reason**：违反 ADR 作为"工程合同"的核心定位，本 ADR 的 problem 就是 5 处镜像缺统一锚点

### Alternative 2: 让 letter-data 当 canonical owner，其它 GDD 引用
- **Description**：把 5 步 alias 算法定义在 letter-data § 5c 不动，让其他 GDD 注脚说"与 letter-data § 5c 同形"
- **Pros**：现状已是这样（resident-profile R4 现状就是这样写的）；零改动成本
- **Cons**：违反 ADR-0001 已建立的"工程契约 ≠ 设计文档"分层（设计文档可以由 designer 在 PR 中改，ADR 必须走 `/architecture-decision` 流程）；letter-data 作者可以单方面改 5 步算法，破坏 resident-profile 的隐式依赖
- **Rejection Reason**：把工程合同放在设计文档中是结构错误，ADR-0003 已用同款论证拒绝过类似选项

### Alternative 3: All-or-Nothing Snapshot for migrator chain
- **Description**：每跳 migrator 前在内存 deep-copy 一份 root snapshot；任一步失败则替换回 snapshot
- **Pros**：直观；不要求 migrator 作者自律
- **Cons**：内存翻倍（root 含 ~9 个 sub-Resource，每个数百字段）；需在 4.6 Object.duplicate_deep() 与 4.5- 兼容路径之间分支（违反 ADR-0001 R-3 已显式排除 4.5+ fast-path 的策略）；CURRENT_VERSION ≥ 3 才触发但每次 save 都付内存成本
- **Rejection Reason**：D-4 选 idempotent + immutable 把成本压到代码合同层（编译期/code review 即可校验），运行期零成本

### Alternative 4: 从 CURRENT_VERSION ≥ 3 才开始定义 migrator 链协议（推迟）
- **Description**：MVP CURRENT_VERSION=1，等真正出现 schema-break 时再开 ADR
- **Pros**：避免过早决策
- **Cons**：第二次 schema-break PR 时必然在压力下决策，且 letter-data / resident-profile 的 alias carry-over 字段集合**现在就需要锁定**（不能等 v2 时再锁，否则 v1→v2 迁移代码会写错 carry-over 边界）
- **Rejection Reason**：架构 review-2026-05-17-v2 第 75 行明确把 ADR-0004 列为 Wave 1 priority；现在写 + ~10 TR 覆盖率比未来抢救的工程成本低 1 个数量级

## Consequences

### Positive

- **5 GDD 镜像收敛到唯一 source of truth**：未来任何 schema / alias / version 修订必须走 `/architecture-decision`，自动通知 5 个 owning GDD（propagate-design-change 链路）
- **Q-MIG-1 收口**：第二次 schema-break PR 不再有空白决策时刻
- **TR 覆盖率提升 ~10 项**：resident-profile 009/024/025 + letter-data §5c TR + save-load Rule 2/6 TR + time-calendar/scene-management Rule 7 TR
- **D-6 接入门槛清单**让未来 stateful 系统 GDD 作者可以**自查**是否准备好接入，避免 godot-specialist code review 时往返多轮
- **D-4 idempotent + immutable** 让 migrator 测试可机械化（fuzz 可生成）

### Negative

- **owning GDD 作者多一次 cross-reference 心智成本**：写 schema 时既要看 owning GDD 设计语义，也要看本 ADR 工程合同（D-1~D-6）
- **D-4 强制纯函数 migrator** 排除了一些便捷写法（如直接 mutate input.field += 1）；编写 migrator 时必须显式 `output := SubResource.new()` 然后逐字段拷贝
- **D-6 接入门槛 10 项清单**让新 stateful 系统接入流程从"写 sub-Resource 然后接 SaveData root"延长到"先 GDD APPROVED → 申报 tier → 同步 5 处文件 → 写 unit test → 通过 godot-specialist code review"

### Risks

- **R-1：D-3 5 步 alias 算法在 godot-specialist 验证发现引擎层不可实现**
  - **概率**：极低（letter-data 已 approved；4.6 `StringName` + `Array[StringName]` 全程稳定 API；letter-data review log 已确认无 4.5+ 依赖）
  - **缓解**：本 ADR Validation Required 列表中 alias-resolution-5-steps test 是 BLOCKING；CI 红即触发新 ADR 修订
- **R-2：D-4 idempotent + immutable 在 GDScript 中性能开销超出预期**（每跳 new 一份 sub-Resource）
  - **概率**：低（CURRENT_VERSION ≥ 3 才触发，且只在 deserialize 路径，不在 save 主路径；ADR-0001 phase A serialize 5.0 ms 不受影响）
  - **缓解**：M-3 强制 owning GDD 在 v3 sprint 内加 perf test；如真超预期可引入 Alt-3 的 snapshot 路径作为 escape hatch（新 ADR）
- **R-3：D-5 schema_fingerprint 在 dev build 频繁 toast 导致开发者忽略**（"狼来了"效应）
  - **概率**：中（开发期高频改字段是常态）
  - **缓解**：toast 含「修复方法：推 sub-Resource CURRENT_VERSION + 写 migrator」一行明确指引；toast 显示去重（同一 fingerprint mismatch 一次会话内只弹一次）
- **R-4：alias.size() ≤ 16 警告阈值在长寿项目中（CURRENT_VERSION ≥ 5）成为 false positive**
  - **概率**：低-中（项目预期 letter ≤ 25，平均 alias 4-8）
  - **缓解**：D-3 明确警告**不阻塞** editor build；如未来阈值过低可由新 ADR 上调（不是 schema-break）
- **R-5：D-5 fingerprint 包含 Resource 基类继承字段噪声**（godot-gdscript-specialist 验证结论）
  - **概率**：1（必然 — `get_property_list()` 行为如此）
  - **影响**：每个 sub-Resource 都会贡献一组重复的 Resource 基类键（`resource_local_to_scene` / `resource_name` 等），不影响 fingerprint 正确性（确定性 + Godot 4.6 内稳定），仅是确定性噪声
  - **缓解**：保留当前算法（已锁），未来若要切换到更纯净的 `prop.usage & PROPERTY_USAGE_SCRIPT_VARIABLE` 过滤（仅命中脚本中显式声明的 var/@export），按 D-2 root MIN/CURRENT 推升处理（fingerprint 算法变更 = root schema-break）

## GDD Requirements Addressed

| GDD System | Requirement | How This ADR Addresses It |
|------------|-------------|--------------------------|
| save-load.md | Rule 2 — SaveData Root Schema（D1 typed Resource root + 双锚 version + schema_fingerprint） | D-1 锁 root 形状 + STATIC_SLOTS 命名 + slot 顺序硬契约；D-2 锁双锚 version 4 路径分支；D-5 锁 fingerprint 软警告 |
| save-load.md | Rule 6 — Migrator Chain | D-4 锁多跳链 idempotent + immutable + all-or-nothing 顶层原子；M-3 锁 v3 触发的 BLOCKING test |
| save-load.md | Q-MIG-1（明文留给本 ADR） | D-4 直接收口，给出工程合同 + 测试要求 |
| save-load.md | Rule 6.3 — orphan_count 协议 | D-3 Step 3 _orphans 隔离明文化（不静默丢弃） |
| letter-data-system.md | § Save Migration via Aliases（5 步算法） | D-3 升级为 charter；letter-data § 5c 改为 normative reference 指向本 ADR D-3 |
| letter-data-system.md | aliases 数组上限（review log 遗留问题） | D-3 末段锁 ≤ 16 软警告（不 reject）；alias 永久保留 |
| resident-profile.md | R4（5 步算法 — 与 letter-data § 5c 同形） | D-3 让"同形"显式可机械校验：两者都引用本 ADR D-3，任何修订自动同步 |
| resident-profile.md | TR-resident-profile-009 / 024 / 025（schema 类） | D-1 sub-Resource 形状 + D-2 双锚 + D-3 alias resolution + D-6 接入门槛 全覆盖 |
| time-calendar.md | Rule 7 D6 — typed sub-Resource | D-1 STATIC_SLOTS 锁 `time_calendar` slot；D-2 双锚 version；D-6 接入门槛回填式确认 Foundation tier |
| scene-management.md | Rule 7 D6 — typed sub-Resource | D-1 STATIC_SLOTS 锁 `scene_manager` slot；D-2 双锚 version；D-6 接入门槛回填式确认 Foundation tier |

## Performance Implications

- **CPU**：
  - D-3 alias 解析每条目 O(N×alias_count)，N=letter≤25 / resident≤12，alias 上限 16 → 单次最坏 400 次 StringName 比较 ≪ 0.01 ms（letter-data review 已实测）
  - D-4 migrator 链：每跳 new 一份 sub-Resource + 字段拷贝；CURRENT=1 时不触发；v2/v3 估算 ≤ 0.5 ms 单跳（不在 ADR-0001 phase A serialize 主路径，仅 deserialize 路径）
  - D-5 fingerprint：load 路径一次 SHA256 over ~50 keys × 平均 12 字符 ≈ 600 字节输入 → ≤ 0.05 ms（已被 ADR-0001 phase B build 1.1 ms 预算覆盖）
- **Memory**：永久 alias 保留 ~640 项 StringName ≈ 数十 KB，可忽略；migrator immutable 模式每跳临时翻倍 sub-Resource 内存 ≤ 数十 KB，仅 deserialize 路径瞬时
- **Load Time**：alias 解析 + fingerprint 全部在 ADR-0001 phase B build (1.1 ms P95) 预算内
- **Network**：N/A（单机叙事走路游戏）

## Migration Plan

1. **本 ADR Accepted 之后**：用 `/propagate-design-change ADR-0004` 扫描并通知 5 个 owning GDD：
   - save-load.md Rule 2.1/2.2/2.3/Rule 6/Q-MIG-1 加注脚 "锁定于 ADR-0004 D-x"
   - letter-data § 5c 改为 normative reference 指向本 ADR D-3
   - resident-profile R4 改为 normative reference 指向本 ADR D-3
   - time-calendar Rule 7 D6 加注脚 "Foundation tier per ADR-0001 + sub-Resource shape per ADR-0004 D-1/D-2"
   - scene-management Rule 7 D6 同上
2. **resident-profile Phase 4 续写**：Section H Acceptance Criteria 加 AC-resident-profile-schema：满足 ADR-0004 D-6 全部 10 项接入门槛
3. **letter-data 现状对账**：当前 letter-data § 5c 已实现 5 步算法 + alias collision；本 ADR Accepted 后，letter-data 不需要代码改动，只需 GDD 章节改为 reference
4. **未来新 stateful 系统**（resident-profile / weather / inner-monologue / journal-book / keepsake）：在 GDD APPROVED 后，作者自检 D-6 清单，全部 10 项满足后才允许 PR 把数据写入 SaveData root
5. **tests/unit/save_load/** 新增 5 个 BLOCKING test 文件（见 Validation Required）

## Validation Criteria

- **V-1**：`tests/unit/save_load/test_dual_anchor_version.gd` 4 路径全 PASS（>CURRENT 拒绝 / <MIN 拒绝 / MIN≤v<CURRENT 走 migrator / ==CURRENT 直接 deserialize）
- **V-2**：`tests/unit/save_load/test_alias_resolution_5_steps.gd` 5 case 全 PASS（real-id 优先 / alias 解析 / _orphans 隔离 / collision reject / runtime state carry over）
- **V-3**：`tests/unit/save_load/test_schema_fingerprint.gd`：字段加减 → fingerprint 改变 → dev build 软警告 emit；release build 静默 log
- **V-4**：`tests/unit/save_load/test_migrator_idempotent.gd`：同 step 连续调用 2 次结果 == 1 次（per migrator step）
- **V-5**：`tests/editor/test_alias_warning_threshold.gd`：`aliases.size() > 16` 时 push_warning emit 一次（**不** push_error，**不**阻塞 editor build）
- **V-6**：godot-specialist code review checklist 加：
  - 所有 typed sub-Resource 类必须显式声明 `MIN_SUPPORTED_VERSION` / `CURRENT_VERSION` 双 const int
  - 所有 migrator step 必须 `static func`（不允许实例方法 — 防止隐式 self 状态依赖）
  - SaveData root `STATIC_SLOTS` 常量必须与 root `@export` 字段集合**1:1 一致**（grep `@export var.*: .*SaveData` 的字段名必须与 STATIC_SLOTS 的字符串集合相同）
- **V-7**：当 CURRENT_VERSION ≥ 3 触发时，owning GDD sprint 必须含 BLOCKING multi-hop migrator chain test（M-3）
- **V-8**：架构 review 复跑显示 ~10 TR 状态从 GAP → COVERED（resident-profile 009/024/025 + letter-data/save-load/time-calendar/scene-management schema 类 TR）

## Related Decisions

- **ADR-0001 Save-Load End-to-End Performance Budget**（前置 — D-6 接入门槛 #5 引用其 tier 归属定义）
- **ADR-0003 Priority Listener Bus Pattern**（同期 Proposed — 不直接耦合，但 SaveSystem 是其 LOWEST=999 listener，schema 形状与 listener 帧序两件事互不影响）
- **ADR-0005 Atomic Write + N=3 Backup + Quarantine**（被本 ADR enable — backup 链协议依赖本 ADR 锁的 root schema）
- **save-load.md** Rule 2 / Rule 6 / Q-MIG-1（主受影响 GDD）
- **letter-data-system.md** § Save Migration via Aliases（D-3 升级为 charter）
- **resident-profile.md** R4 + Section H（D-3 + D-6 主受影响）
- **time-calendar.md** Rule 7 D6（D-1 + D-2 主受影响）
- **scene-management.md** Rule 7 D6（D-1 + D-2 主受影响）

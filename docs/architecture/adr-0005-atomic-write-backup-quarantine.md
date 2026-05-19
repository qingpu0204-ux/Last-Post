# ADR-0005: Save Persistence Charter — Atomic Write + N=3 Backup + Layered Recovery + Quarantine

## Status
Accepted (2026-05-17, promoted from Proposed — v4 architecture review；前置 ADR-0001 + ADR-0004 Accepted 已就绪；0 cross-ADR 冲突 / 0 engine 问题 / 0 GDD revision flags)

## Date
2026-05-17

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Core / Persistence (FileIO + atomic rename + Resource serialization) |
| **Knowledge Risk** | HIGH（4.4 改了多个 `FileAccess.store_*` 返回类型，4.5/4.6 后续无相关变化；本 ADR 主要 API 路径不依赖被改方法，但需 godot-specialist 二次确认） |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`, `breaking-changes.md`（4.4 FileAccess store_* 返回值变更）, `current-best-practices.md`（FileAccess + DirAccess 节）, `deprecated-apis.md`（无相关弃用） |
| **Post-Cutoff APIs Used** | None — 仅依赖 `DirAccess.rename_absolute()` / `DirAccess.remove_absolute()` / `DirAccess.make_dir_recursive_absolute()` / `FileAccess.file_exists()` / `ResourceSaver.save(...,FLAG_COMPRESS)` / `ResourceLoader.load(..., "", CACHE_MODE_REPLACE)` / `SceneTree.create_timer(seconds).timeout`，全部为 4.0+ 全程稳定 API。本 ADR **不**调用 4.4 改了返回值的 `FileAccess.store_*` 方法（ResourceSaver 内部封装，业务代码无感）。**签名提示**：`DirAccess.rename_absolute()` 返回 `Error` enum（OK=0，非零为 ERR_*），**不是 bool** —— 必须 `if rename_err != OK` 显式比较，禁止 `if not rename_err`（同款陷阱见 ADR-0001 R-1 单实例守门 Error/bool 区分；godot-gdscript-specialist 验证锁） |
| **Verification Required** | (1) BLOCKING `tests/unit/save_load/test_atomic_write_5_steps.gd` —— Rule 4.3 失败矩阵 7 行每行一个 case；(2) BLOCKING `tests/unit/save_load/test_rename_retry.gd` —— rename 失败 → 50ms timer → 重试 1 次 → 成功/再失败 两路径；(3) BLOCKING `tests/unit/save_load/test_backup_rotation.gd` —— F4 倒序滚动公式（B_3 ← B_2 ← B_1 ← main，删除 B_4）；(4) BLOCKING `tests/unit/save_load/test_layered_recovery_4_classes.gd` —— FORMAT_CORRUPT / VERSION_INCOMPATIBLE / ORPHAN_OVERFLOW / ALL_BACKUPS_CORRUPT 四类损坏分别走 D-3 表对应分支；(5) BLOCKING `tests/unit/save_load/test_quarantine_rename_not_copy.gd` —— 磁盘 delta ≈ 0 + 耗时 < 1 ms；(6) BLOCKING `tests/integration/save_load/test_startup_self_check.gd` —— 启动期 Rule 1 step 2 扫 .tmp 残留 + step 3 扫超额 backup；(7) ADVISORY `tests/perf/save_perf_test.gd` —— phase D atomic rename + retry 路径 P95 ≤ 0.5 ms（不含 50ms timer 等待） |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0001 Accepted（主线程同步阶段 5.0 ms 硬上限是本 ADR atomic write 步骤布局的前置；phase A/B/C/G 划分让 atomic rename 必须落在 G 阶段 ≤ 0.05 ms）；ADR-0004 Proposed/Accepted（backup 内容 = SaveData root 形状必须先锁，否则 backup 协议无定义） |
| **Enables** | resident-profile / weather / inner-monologue / journal-book / keepsake 任一未来 stateful 系统的 Story 落地（它们 deserialize/serialize 都要走 SaveSystem 公开 API，atomic write + backup + recovery 是它们的隐含工程基底） |
| **Blocks** | save-load epics 中所有 Rule 4 / Rule 5 / Rule 6 相关 stories（save-load.md 已有 ~15 BLOCKING AC：AC-4.1~4.6 / AC-5.1~5.6 / AC-6.1~6.9 / AC-12.B1/B2/F3/I1/I2 中本 ADR 域内部分） |
| **Ordering Note** | 本 ADR 必须早于「未来 Steam Cloud ADR」（暂未编号）进入 Accepted；本 ADR 的 D-6 已为 Cloud ADR 预留 `main.res only` 同步范围，Cloud ADR 上线时只需引用本 ADR D-6 |

## Context

### Problem Statement

save-load.md **Rule 4（Atomic Write Protocol）+ Rule 5（Backup N=3 Rolling）+ Rule 6（Layered Error Recovery）** 三处工程兜底已 APPROVED 并在 GDD 中以 `[BLOCKING AC]` 共 ~15 条机械化校验，但**没有任何 ADR 把它固化为不可绕过的工程合同**。Pillar 1（温柔接住失败）的实现完全依赖这三事**全部正确**：

- 任一 PR 把 atomic write 简化为「直接写 main.res」 → 写入中断时旧档被清零 → 玩家进度丢失
- 任一 PR 把 N=3 backup 压到 N=1 → 单次 backup 也损坏 → 只能 quarantine + new game → 玩家"丢一周进度"
- 任一 PR 在某错误路径漏掉 quarantine 直接 overwrite → 玩家旧档被静默吞掉 → 「家会记住」契约破坏

而 save-load.md 是设计文档（可由 designer 在 PR 中改），不是工程契约（必须走 `/architecture-decision` 流程）—— 这就是 ADR-0001 已建立的「工程契约 ≠ 设计文档」分层论证。

**遗留收口项**（save-load.md Q-CLOUD-1 显式列出）：Steam Cloud 引入时 `backup_*.res` 是否同步、`quarantine/` 是否同步、cloud sync 是否破 atomic rename 不变量。本 ADR 必须**预约**同步范围，让未来 Cloud ADR 启动时不需要在压力下决策。

**架构 review 定位**（`docs/architecture/architecture-review-2026-05-17-v2.md` 第 75 行）：本 ADR 是 Wave 1 第 5 项，依赖 ADR-0004 schema 已锁；预期解决 ~10 TR（save-load Rule 4/5/6 类）。

### Constraints

- **不可放宽的硬契约**（已锁，不可破）：
  - save-load Rule 4（Atomic Write Protocol）5 步 + Rule 4.3 失败矩阵 7 行已 APPROVED
  - save-load Rule 5（Backup N=3 + 公式 F4 倒序滚动）已 APPROVED；`BACKUP_COUNT = 3` 是 Tuning Knob (H.4) 但 [1, 9] 范围由 technical-director ADR 控制
  - save-load Rule 6（Layered Error Recovery）4 类损坏分类 + LoadResult enum 7 值 + QuarantineReason enum 6 值已 APPROVED
  - save-load Rule 6.5（温柔文案契约）禁用词清单 + 文案表 7 行已 APPROVED（Pillar 1 语言契约）
  - ADR-0001 Phase D atomic rename ≤ 0.05 ms（phase G "信号 emit / 状态切换"实际包含 atomic rename，因为 rename 是 OS-level metadata-only operation）
  - ADR-0004 锁的 SaveData root 形状是 backup 内容的唯一允许形状（backup_*.res 与 main.res 同 schema 同 version 同 deserialize 路径）
- **Engine 限制**：
  - Godot 4.6 `DirAccess.rename_absolute()` 在 Windows 是 `MoveFileEx(MOVEFILE_REPLACE_EXISTING)`，原子性由 OS 保证；POSIX rename 同款原子保证
  - 4.4 `FileAccess.store_*` 返回类型变更**不影响**本 ADR（业务代码全程通过 `ResourceSaver.save` 调用，不直接 store_*）
  - 主线程 sleep 50ms 不可接受（破 ADR-0001 5.0 ms 预算 + 60 FPS 帧率）—— rename 重试必须 deferred via `SceneTree.create_timer().timeout`
- **Pillar 1 语义约束**：玩家从不应看到「错误」「失败」「损坏」「丢失」「删除」「覆盖」「替换」字样（Rule 6.5 锁）——本 ADR 量化的所有失败路径必须有对应 D5 温柔文案

### Requirements

- 必须把 save-load Rule 4 / Rule 5 / Rule 6 三处升级为**唯一 source of truth**：未来任何工程层修订必须先改本 ADR
- 必须收口 Q-CLOUD-1（Steam Cloud 同步范围），让未来 Cloud ADR 不需要重新决策
- 必须给 atomic rename 失败一条**不破 ADR-0001 主线程预算**的重试路径
- 必须明确 quarantine 是 rename-not-copy（zero-copy 移动，磁盘 delta ≈ 0）—— 让玩家「我的旧档不会被偷偷复制到别处」语义可机械验证
- 必须可通过 CI 测试机械化校验（不能依赖人工 code review）
- 必须保留**单进程模型** MVP（不加多进程锁），但为 Cloud ADR 预留扩展点

## Decision

锁定 **6 大 charter 锚点**，作为 project-wide 工程合同。本 ADR **不复制** GDD 中已写好的逐字段语义（如 Rule 6.5 文案表逐行），而是把 5 处 GDD 镜像中**唯一**且**全部**的工程合同抽到此处。

### D-1: Atomic Write 5-Step Protocol（原子写入 5 步硬契约）

**charter 锁**（save-load Rule 4 已写，本 ADR 升级为不可绕过的工程合同）：

```text
Step 1: serialize 上游（phase A，主线程同步，≤ 2.0 ms ADR-0001 phase A）
   for each system in STATIC_SLOTS:
     sub_resource := system.serialize()  # tier 0.7/0.3 ms by ADR-0001 D-1
   exception → SaveResult.FAIL_VALIDATION，旧 main.res 完整不动

Step 2: 装配 SaveData root（phase B，主线程同步，≤ 1.5 ms）
   root := SaveData.new()
   root.<slot> := sub_resource  # for each STATIC_SLOTS slot
   root.version := SaveData.CURRENT_VERSION
   root.saved_at_iso := Time.get_datetime_string_from_system(true)
   root.schema_fingerprint := SaveData.compute_fingerprint(root)  # ADR-0004 D-5
   root.save_uuid := <UUID v4>  # 单档生命周期 UUID

Step 3: 写 main.res.tmp（phase C，主线程同步，≤ 0.1 ms 调度）
   write_err := ResourceSaver.save(root, "user://save/main.res.tmp", ResourceSaver.FLAG_COMPRESS)
   if write_err != OK:
     SaveResult.FAIL_DISK_FULL（OUT_OF_MEMORY） / FAIL_PERMISSION（权限）/ FAIL_UNKNOWN
     旧 main.res 完整 + .tmp 不完整或不存在 → Rule 1 启动期清残留

Step 4: backup rotate（phase D，主线程同步，≤ 0.5 ms）
   _rotate_backups_from_current_main()  # 公式 F4 倒序，详见 D-2
   exception → dev red toast；release 静默继续 Step 5（旧 main 仍完整）

Step 5: atomic rename（phase G，主线程同步，≤ 0.05 ms）
   var rename_err: Error = DirAccess.rename_absolute(
     ProjectSettings.globalize_path("user://save/main.res.tmp"),
     ProjectSettings.globalize_path("user://save/main.res")
   )
   if rename_err != OK:
     → 走 D-5 rename retry 路径（一次 50ms deferred 重试）
   else:
     SaveResult.OK + signal save_completed(OK) call_deferred
```

> ⚠️ **签名提示（godot-gdscript-specialist 验证锁）**：`DirAccess.rename_absolute()` 返回 `Error` enum（OK=0，非零值为各类 ERR_*），**不是 bool**。`if not rename_err` 会错走分支（OK=0 时 `not 0` = true）。必须用 `if rename_err != OK` 显式比较；同款陷阱见 ADR-0001 R-1 单实例守门 Error/bool 区分。

**Step 5 OS 原子性保证**（不可放宽）：
- Windows：`MoveFileEx(MOVEFILE_REPLACE_EXISTING)` 在 NTFS 上原子，FAT32 不保证（但 user:// 在 Windows 默认 NTFS）
- POSIX：`rename(2)` 同 fs 内原子；user:// 跨 fs 场景不存在（同一 user data dir）
- 在 rename **那一瞬间之前**，旧 main.res 始终完整存在；rename 失败 → 旧档原封不动 + .tmp 残留下次 Rule 1 step 2 清理

### D-2: Backup N=3 Rolling Protocol（N=3 滚动 backup 硬契约）

**charter 锁**（save-load Rule 5 + Formula F4 已写）：

```text
BACKUP_COUNT := 3   # H.4 Tuning Knob 锁；扩容 [1, 9] 需 technical-director ADR 批准

# 公式 F4（pre = rotation 之前；post = rotation 之后）
B_4 (pre)        → ⌀ (deleted)            # 超额 backup 清除
B_{n+1} (post)   = B_n (pre)              for n ∈ {0, 1, 2}
B_0 (post)       = main.res.tmp           # Step 5 atomic rename 后

# 展开（必须倒序执行）
backup_003 (post) ← backup_002 (pre)
backup_002 (post) ← backup_001 (pre)
backup_001 (post) ← main.res    (pre)
main.res    (post) ← .tmp        (atomic rename in Step 5)
```

**倒序执行硬契约**：必须**先删除最旧的 003**，然后 002 升 003，然后 001 升 002，然后 main 升 001。任何顺序逆转都会导致链中覆盖丢失（顺序执行 001→002 会把当前 001 复制到 002，导致 002/001 都是相同内容）。每步用 `DirAccess.file_exists()` 守卫；空洞跳过。

**I/O 总量约束**：≤ 4 次 OS metadata-only rename，**不**复制内容（rename 是 metadata-only operation）；总耗时 < 1 ms。

**backup 不参与如下流程**（save-load Rule 5 已锁，本 ADR 重申）：
- ❌ schema_fingerprint 计算（fingerprint 仅算 main.res 一次性，ADR-0004 D-5）
- ❌ Steam Cloud 同步（D-6 锁）
- ❌ 玩家可见 UI（仅 D5 自动恢复路径用，玩家不需要"选择 backup"）
- ❌ hot reload（D8 已锁）

### D-3: Layered Error Recovery — 4 Classes of Corruption（D5 分层错误恢复）

**charter 锁**（save-load Rule 6 已写，本 ADR 升级为不可放宽的分类规则）：

| 损坏类 | 触发条件 | LoadResult | 工程动作 | 玩家感知 |
|---|---|---|---|---|
| **FORMAT_CORRUPT** | `ResourceLoader.load()` 抛异常 / 返 null / 返非 SaveData 类型 / sub-Resource = null（按 AC-12.B2 归类） | OK_FROM_BACKUP（成功）/ FAIL_ALL_BACKUPS_CORRUPT（失败） | 自动尝试 backup_001 → 002 → 003，第一个 deserialize 成功的 apply | 成功：温柔 toast「已回到第 N 天那一页。」/ 全失败：modal「这份存档暂时没法读出，要新开一段吗？」 |
| **VERSION_INCOMPATIBLE** | `loaded.version > CURRENT_VERSION` OR `loaded.version < MIN_SUPPORTED_VERSION` (ADR-0004 D-2) | PENDING_PLAYER_CHOICE | **不**自动回 backup（backup 也是同一 version），直接弹 modal | modal: too new 文案 / too old 文案（Rule 6.5 表 row 2/3） |
| **ORPHAN_OVERFLOW** | `Σ orphan_count from sub-resources > orphan_overflow_threshold (=5)` (save-load Rule 6.3 + F5) | PENDING_PLAYER_CHOICE | **不**自动回 backup（backup 同 schema，orphan 同样溢出），直接弹 modal | modal: 「这份存档里有些角色/信件已经不在了，要继续读还是新开一段？」（Rule 6.5 表 row 4）|
| **ALL_BACKUPS_CORRUPT** | main + backup_001 + backup_002 + backup_003 全 deserialize 失败 | FAIL_ALL_BACKUPS_CORRUPT | 自动 quarantine_current_save(ALL_BACKUPS_CORRUPT) + 弹 modal | modal: 「这份存档暂时没法读出，要新开一段吗？」（Rule 6.5 表 row 5）；旧 main.res 已移到 quarantine/ 永久保留 |

**FORMAT_CORRUPT 单一归类硬锁**（D-3 charter 决策）：以下所有情况**全归 FORMAT_CORRUPT**单一状态走 backup fallback，**不**细分 4 子类：
- ResourceLoader.load() 抛异常（任何引擎层异常）
- ResourceLoader.load() 返回 null
- ResourceLoader.load() 返回非 SaveData 类型（type mismatch）
- 任一 sub-Resource @export 字段为 null（AC-12.B2 显式归类）
- 0 字节文件（AC-12.B1 显式归类）
- sub-Resource 类型变（int → String，AC-12.I1 显式归类）

**理由**：4 子类各自不同的 modal 文案会增加 writer 维护负担；玩家从 Pillar 1 角度看只需要"被温柔接住"，不需要知道具体损坏类型 —— 引擎语言（如 "TRUNCATED" / "DECODE_ERROR"）冒泡到玩家是反 Pillar 1 的"冷退"风险。

**fingerprint mismatch 不在此列**（ADR-0004 D-5 已锁）：fingerprint mismatch 是程序员失误（加字段忘推 version），dev build 黄 toast；release build 静默 log；**不**触发 backup 回滚 / 不触发 quarantine。

### D-4: Quarantine Rename-Not-Copy（quarantine 零拷贝 + 永久保留硬契约）

**charter 锁**（save-load Rule 6 + AC-6.7 + H.4 `quarantine_retention_days = -1` 已写）：

**quarantine 工程合同**：
1. **rename 不 copy**：`DirAccess.rename_absolute(main.res, "user://save/quarantine/<filename>")` —— OS-level metadata-only move，磁盘 delta ≈ 0，耗时 < 1 ms（AC-6.7 BLOCKING test）
2. **文件名格式**：`quarantine/<save_uuid_short>_<timestamp>_<reason>.res`（save-load Rule 6 + F6）
   - `save_uuid_short` 截 6 位（H.4 `save_uuid_short_length = 6` 锁，不建议改）
   - `timestamp` ISO-8601 紧凑形式（YYYYMMDDhhmmss）
   - `reason` 来自 QuarantineReason enum（NEW_GAME_REQUESTED / VERSION_TOO_NEW / VERSION_TOO_OLD / ALL_BACKUPS_CORRUPT / ORPHAN_OVERFLOW_DECLINED / DEV_FORCE_QUARANTINE）
3. **quarantine 永久保留**：`quarantine_retention_days = -1`（H.4 锁；Polish 期可考虑 365 天软上限但需新 ADR）；**不**自动 GC，**不**计入 backup 链
4. **load_latest() 永不读 quarantine**：grep `user://save/quarantine` 在非 quarantine_current_save 函数体外出现 → godot-specialist code review reject（AC-6.8 BLOCKING）
5. **quarantine 触发路径** = 6 种 QuarantineReason，全部走同一函数 `quarantine_current_save(reason)`，不允许其他路径直接操作 user://save/quarantine/

**为什么 rename-not-copy 是工程合同而非实现细节**：玩家可感知差异 = 「我的旧档**没有**在某处被复制成两份」+ 「磁盘空间没有翻倍」+ 「[新游戏] 二次确认到 quarantine 完成 < 1 秒」。任何 PR 把 rename 改成 read-write copy → 三件事全失，但 GDD 中 AC-6.7 是 implementation-level test，不是不可绕过的合同；本 ADR 升级为 charter。

### D-5: Rename Retry Semantics（rename 失败一次 deferred 重试）

**charter 锁**（首次明文化）：Step 5 atomic rename 失败的常见原因是 Windows 上 AV / 索引服务 / 指纹软件短暂锁定文件 mtime。立即放弃过早；主线程 sleep 50ms 破 ADR-0001 预算。**采用 deferred 重试**：

```gdscript
# Step 5 实现
func _atomic_rename_with_retry(tmp: String, final: String) -> bool:
    var first_err: Error = DirAccess.rename_absolute(
        ProjectSettings.globalize_path(tmp),
        ProjectSettings.globalize_path(final)
    )
    if first_err == OK:
        return true
    # 失败 → 50ms deferred 重试 1 次
    # _async_in_flight 保持 true（ADR-0001 R-1 单实例守门）
    # UI 显示「正在保存...」(Rule 3.4 不阻塞玩家继续点击 [完成日志]，但 [新游戏] 等改写存档操作 disable)
    await get_tree().create_timer(0.05).timeout
    var second_err: Error = DirAccess.rename_absolute(
        ProjectSettings.globalize_path(tmp),
        ProjectSettings.globalize_path(final)
    )
    if second_err == OK:
        return true
    # 仍失败 → 走 SaveResult.FAIL_PERMISSION（最常见原因）；
    # .tmp 残留下次启动 Rule 1 step 2 清理；旧 main.res 完整不动
    return false
```

**重试 1 次 + 50ms deferred 的设计参数**：
- 重试 1 次：实测 AV / 索引服务锁定窗口 ≤ 100 ms（业界经验）；2 次重试是 ROI 拐点之外
- 50ms 间隔：覆盖 NTFS 文件锁释放典型时长（10-30ms），留一倍余量
- deferred 而非 sleep：ADR-0001 D-1 phase G ≤ 0.05 ms 预算保留；50ms timer 走 SceneTree 不堵主线程；玩家在这 50ms 内 UI 仍可响应（除"改写存档"类操作 disable）
- 不重试 `FAIL_DISK_FULL` / `FAIL_PERMISSION` 之外的错误：disk full 重试无意义；permission 错误若已重试一次仍失败说明是真权限问题（系统级，玩家需手动处理）

**重试期间的状态语义**：
- `_async_in_flight = true` 直到第 2 次 rename 完成或失败
- `save_completed` 信号在最终结果（OK or FAIL_PERMISSION）时 emit 一次（不在第 1 次失败时 emit）
- 重试期间 `save_now()` 第二次调用返回 FAIL_VALIDATION（ADR-0001 R-1 单实例守门）

### D-6: Steam Cloud Sync Pre-commitment（Q-CLOUD-1 收口）

**charter 锁**（save-load Q-CLOUD-1 留给本 ADR 启动时预约，**首次明文化**）：

未来 Steam Cloud ADR 的同步范围**预定**为以下硬约束：

| 文件 | Cloud 同步 | 理由 |
|---|---|---|
| `user://save/main.res` | ✅ 同步 | 玩家换机继续游戏的核心载体；单文件 ≤ 1 MB（H.4 `STORAGE_BUDGET_MB = 1` 锁）；同步成本可忽略 |
| `user://save/backup_*.res` | ❌ **不**同步 | backup 是**本机**兜底语义（"上次崩溃可回退"），同步会 quadruple cloud 占用且玩家换机时不需要"对方机器的 backup 链" |
| `user://save/quarantine/` | ❌ **不**同步 | quarantine 是**本机**「玩家选择保留的旧档」语义；同步会污染 cloud 并破坏 D-4 永久保留契约（Cloud 配额不允许永久保留） |
| `user://save/main.res.tmp` | ❌ **不**同步 | atomic write 中间产物；同步会破坏 atomic 保证（Cloud 抢先同步半档） |
| `user://save/dev_dump.tres` | ❌ **不**同步 | dev-only 调试副本（D8 锁），release 不存在 |

**未来 Cloud ADR 启动时的硬契约**：
1. 必须**先**引用本 ADR D-6 同步范围作为 baseline
2. 偏离 baseline 必须用新 ADR 显式 supersede 本 ADR D-6
3. Cloud sync 必须**在 main.res 完整写入后**触发（即 Step 5 atomic rename 成功 + save_completed 信号 emit 之后）；不允许在 atomic write 中段触发 Cloud 同步
4. Cloud sync 失败**不**触发本地 rollback；玩家在「本机存档完整」与「Cloud 暂时未同步」之间保持本机优先

**为什么 main.res only 而非 main + backups**：
- 玩家换机：只需「上次完整存档」，不需"上次的上次"——backup 链是工程兜底，不是玩家心智模型
- Cloud 占用：单 main.res ≤ 1 MB；如同步全 backup 链 = 4 MB 配额，这对叙事走路游戏完全没必要
- 跨机一致性：backup 同步引入"两台机器的 backup 链如何 merge"问题（atomic write 不变量在跨机 cloud sync 下不再成立）—— 不引入 = 不需要解决

### D-7: 启动期 4 步自检（Startup Self-Check Protocol）

**charter 锁**（save-load Rule 1 已写）：

```text
SaveSystem._ready() 启动期 4 步自检（main thread sync）：

Step 1: 目录就位
   if not DirAccess.dir_exists_absolute("user://save"):
     DirAccess.make_dir_recursive_absolute("user://save")
   if not DirAccess.dir_exists_absolute("user://save/quarantine"):
     DirAccess.make_dir_recursive_absolute("user://save/quarantine")

Step 2: 扫 .tmp 残留（D-1 atomic write 协议要求）
   for path in DirAccess.get_files_at("user://save"):
     if path.ends_with(".tmp"):
       DirAccess.remove_absolute("user://save/" + path)
   log: "[SaveSystem] cleaned <N> stale .tmp files"

Step 3: 扫超额 backup（D-2 N=3 协议要求）
   var backup_files := []
   for path in DirAccess.get_files_at("user://save"):
     if path.match("backup_*.res"):
       backup_files.append(path)
   if backup_files.size() > BACKUP_COUNT:
     # 按 modified time 升序删除最旧的，直到 size == BACKUP_COUNT
     backup_files.sort_by_mtime_asc()
     while backup_files.size() > BACKUP_COUNT:
       DirAccess.remove_absolute("user://save/" + backup_files.pop_front())

Step 4: 首次 has_valid_save() 探测
   var probe := ResourceLoader.load("user://save/main.res", "", CACHE_MODE_REPLACE)
   _has_valid_save_cached := probe != null and probe is SaveData
   # 不解析 sub-Resource、不写任何状态；仅缓存结果供主菜单同步查询
```

**4 步顺序硬契约**：必须严格按 1→2→3→4 顺序，不允许并行（Step 1 创目录是 Step 2/3 的前置；Step 4 探测是 Step 3 自愈后的最终状态）。耗时预算 ≤ 50 ms（autoload `_ready()` 不计入主线程帧预算，但需 ≤ 100 ms 以避免主菜单显示延迟）。

### Architecture Diagram

```text
                          save_now() 入口（day_ended LOWEST=999 listener）
                                      │
              ┌───────────────────────┼───────────────────────────────┐
              │                       │ ADR-0001 主线程同步 ≤ 5.0 ms   │
              │                       │                                │
   ┌──────────┴──────────┐  ┌────────┴────────┐                       │
   │ Phase A serialize    │→ │ Phase B build    │                       │
   │ ≤ 2.0 ms             │  │ root + finger    │                       │
   │ (3 Foundation + N    │  │ ≤ 1.5 ms         │                       │
   │  Feature, ADR-0001)  │  │                  │                       │
   └──────────────────────┘  └────────┬─────────┘                       │
                                      │                                  │
                              ┌───────┴────────┐                        │
                              │ Phase C ResourceSaver.save │            │
                              │ → main.res.tmp ≤ 0.1 ms    │            │
                              └───────┬────────────────────┘            │
                                      │                                  │
                              ┌───────┴────────┐                        │
                              │ Phase D backup rotate (F4 倒序) │       │
                              │ ≤ 0.5 ms                       │       │
                              └───────┬────────────────────────┘       │
                                      │                                  │
                              ┌───────┴────────┐                        │
                              │ Phase G atomic rename │                 │
                              │ .tmp → main.res        │                 │
                              │ first try ≤ 0.05 ms    │                 │
                              └───┬───┬────────────────┘                 │
                                  │   │ 失败                              │
              成功：save_completed(OK)│   │                                │
                                  │   ▼                                  │
                                  │ ┌─────────────────────┐              │
                                  │ │ D-5 deferred retry  │              │
                                  │ │ 50ms timer → retry 1×│              │
                                  │ │ (不堵主线程)         │              │
                                  │ └────┬────────┬────────┘              │
                                  │      │ ok    │ fail                  │
                                  │      ▼       ▼                       │
                                  │  save_completed(OK)  save_completed(FAIL_PERMISSION) │
                                  │                                                       │
                                  └───────────────────────────────────────────────────────┘
                                                      │
                                                      ▼
                                              UI Rule 3.4 modal/toast
                                              (Rule 6.5 文案契约)


Layered Recovery (D-3) on load_latest():

main.res ──load──┬──ok──→ apply
                 │
                 ├──FORMAT_CORRUPT──→ try backup_001 ──→ ... ──→ try backup_003
                 │                    │ ok: OK_FROM_BACKUP toast「已回到第 N 天那一页」
                 │                    │ all fail: ALL_BACKUPS_CORRUPT → quarantine + modal
                 │
                 ├──VERSION_INCOMPATIBLE──→ PENDING_PLAYER_CHOICE modal (ADR-0004 D-2)
                 │
                 └──ORPHAN_OVERFLOW──→ PENDING_PLAYER_CHOICE modal (Rule 6.3 + F5)


Quarantine (D-4): 6 reasons → all → quarantine_current_save(reason)
   → DirAccess.rename_absolute(main.res, quarantine/<uuid>_<ts>_<reason>.res)
   → 永久保留 (retention_days=-1)


Steam Cloud (D-6) 预约: ✅ main.res / ❌ everything else
```

### Key Interfaces

```gdscript
# 1. Atomic write 5 步入口（D-1）
func save_now() -> SaveResult:
    if _async_in_flight: return SaveResult.FAIL_VALIDATION
    if DayManager.is_residual: return SaveResult.FAIL_VALIDATION
    _async_in_flight = true
    # ... Step 1-4 同步 ...
    var ok := await _atomic_rename_with_retry(tmp_path, final_path)  # D-5
    _async_in_flight = false
    if ok: save_completed.emit.call_deferred(SaveResult.OK)
    else: save_completed.emit.call_deferred(SaveResult.FAIL_PERMISSION)
    return SaveResult.PENDING  # 实际结果由 save_completed 信号送达

# 2. Layered recovery 入口（D-3）
func load_latest() -> LoadResult:
    var result := _try_load("user://save/main.res")
    if result.ok: return LoadResult.OK
    if result.is_format_corrupt:
        for i in range(1, BACKUP_COUNT + 1):
            var bp := "user://save/backup_%03d.res" % i
            var bp_result := _try_load(bp)
            if bp_result.ok:
                load_completed.emit(LoadResult.OK_FROM_BACKUP)
                return LoadResult.OK_FROM_BACKUP
        # 全 corrupt
        quarantine_current_save(QuarantineReason.ALL_BACKUPS_CORRUPT)
        load_completed.emit(LoadResult.FAIL_ALL_BACKUPS_CORRUPT)
        return LoadResult.FAIL_ALL_BACKUPS_CORRUPT
    if result.is_version_incompatible:
        load_completed.emit(LoadResult.PENDING_PLAYER_CHOICE)
        return LoadResult.PENDING_PLAYER_CHOICE
    # ... orphan_overflow 路径 ...

# 3. Quarantine 唯一入口（D-4）
func quarantine_current_save(reason: QuarantineReason) -> String:
    var dest := "user://save/quarantine/%s_%s_%s.res" % [
        _current_save_uuid.substr(0, 6),
        Time.get_datetime_string_from_system(true).replace(":", "").replace("-", ""),
        QuarantineReason.keys()[reason].to_lower()
    ]
    DirAccess.rename_absolute(
        ProjectSettings.globalize_path("user://save/main.res"),
        ProjectSettings.globalize_path(dest)
    )
    return dest
```

## Alternatives Considered

### Alternative 1: 薄 ADR — 仅 normative reference 指向 GDD Rule 4/5/6
- **Description**：ADR 只列 GDD 章节锚点，不复制内容
- **Pros**：维护成本低
- **Cons**：未解决核心 problem（GDD 是设计文档可被 PR 静默修改）；无法收口 Q-CLOUD-1；无法定义 D-5 rename retry 这种**新**工程契约
- **Rejection Reason**：与 ADR-0004 同款论证（工程契约 ≠ 设计文档分层）

### Alternative 2: 拆分为 ADR-0005 atomic+backup + ADR-0006 layered recovery
- **Description**：本 ADR 只锁 D-1 + D-2 + D-7；D-3 + D-4 + D-5 拆到 ADR-0006
- **Pros**：单 ADR 行数更短
- **Cons**：D-3（FORMAT_CORRUPT 单一归类）依赖 D-1 的 .tmp 残留语义；D-4（quarantine rename-not-copy）与 D-1 共用 DirAccess.rename_absolute 工具函数；分割会让两 ADR 反复 cross-reference，反增维护成本
- **Rejection Reason**：六大锚点本质是同一 charter（持久化兜底层），分割后第一个 propagate-design-change 同时改两 ADR 是必然事件

### Alternative 3: rename 失败立即 FAIL_PERMISSION（不重试）
- **Description**：D-5 不要，rename 失败一次就放弃
- **Pros**：实现极简；无 deferred state machine
- **Cons**：实测 Windows AV / 索引锁定造成的「假性失败」不重试 → 玩家 day 进度白丢；Pillar 1 「温柔接住失败」对**可重试的失败**理应重试
- **Rejection Reason**：50ms deferred timer 工程成本极低（一行 `await get_tree().create_timer(0.05).timeout`），ROI 极高

### Alternative 4: rename 失败主线程 sleep 50ms 重试
- **Description**：直接 `OS.delay_msec(50)` + 重试
- **Pros**：实现简单
- **Cons**：破 ADR-0001 主线程预算 5.0 ms（50 ms 是预算的 10×）；主线程 sleep 让游戏卡 50ms（60 FPS 下 = 3 帧黑屏）
- **Rejection Reason**：D-5 deferred timer 实现成本相同但不破 ADR-0001 / 不卡帧

### Alternative 5: backup N=3 改为 N=1（仅 backup_001）
- **Description**：压缩到单 backup 减少磁盘占用与 rotation 复杂度
- **Pros**：F4 公式从 4 步简化为 2 步；I/O 减少
- **Cons**：N=1 时如果 backup 损坏（罕见但可能 = 玩家硬盘坏块）→ 直接 ALL_BACKUPS_CORRUPT modal；N=3 提供 3 重保险，磁盘成本仅 ~3 MB（H.4 `STORAGE_BUDGET_MB ≤ 1` 单档 × 4 = 4 MB）
- **Rejection Reason**：游戏定位 = 「家会记住」叙事走路游戏，玩家投入数小时-十数小时，3 MB 磁盘换 3 重保险 ROI 极高

## Consequences

### Positive

- **save-load Rule 4/5/6 升级为唯一 source of truth**：未来任何持久化兜底层修订必须走 `/architecture-decision`
- **Q-CLOUD-1 收口**：未来 Cloud ADR 启动时不需要重新决策同步范围
- **D-5 rename retry 让 Pillar 1 在 AV / 索引服务场景下也能温柔接住**（实测 Windows 上常见的 transient rename 失败）
- **D-3 FORMAT_CORRUPT 单一归类**让 writer 维护负担从 4 套 modal 文案降到 1 套
- **D-4 quarantine rename-not-copy** 让玩家「我的旧档不会被偷偷复制」语义可机械验证
- **TR 覆盖率提升 ~10 项**（save-load Rule 4 / 5 / 6 类 BLOCKING AC）

### Negative

- **D-5 deferred retry 引入 await 状态机**：save_now() 从同步函数变为 async-ish（返 PENDING + signal 送达），调用方不能直接 `if save_now() == OK`，必须订阅 save_completed
- **D-3 单一归类**牺牲了 dev build 调试粒度（dev 看不到 TRUNCATED vs DECODE_ERROR 区分）；缓解：dev console 提供 `debug_print_state()` 输出原始 ResourceLoader 错误
- **D-6 Cloud 同步范围预约**让未来 Cloud ADR 不能"轻量级评估"——必须显式引用或 supersede

### Risks

- **R-1：Godot 4.6 `DirAccess.rename_absolute()` 在 Windows 11 上某些边界场景非原子**（特别是 OneDrive 同步路径下的 user://）
  - **概率**：低（Steam 默认 user:// 不在 OneDrive 路径下）
  - **缓解**：BLOCKING test_atomic_write_5_steps.gd 在 Windows / Linux / macOS CI 各跑一次；如发现 Windows OneDrive 边界，新 ADR 加 `assert(not is_onedrive_path(user_dir))` 启动期检查
- **R-2：D-5 deferred retry 50ms 在 100Hz/144Hz 玩家屏幕上仍可见 UI 卡顿**（save 期间「正在保存...」UI）
  - **概率**：中（高刷新率玩家可见）
  - **缓解**：Rule 3.4 已锁 [完成日志] 按钮 disable + 温柔 toast「正在保存...」；50ms 不进入帧预算（deferred via SceneTree timer），玩家其他交互正常响应
- **R-3：D-2 backup_*.res 文件损坏后 self-healing**（Step 3 启动期清理超额 backup 时遇到 0 字节文件）
  - **概率**：低（DirAccess.remove_absolute 不区分文件内容）
  - **缓解**：Rule 1 step 3 仅按 modtime + filename 排序删除，不读内容；损坏文件被等同正常 backup 处理（删除时不解析）
- **R-4：D-4 quarantine 永久保留导致 quarantine 目录无限膨胀**（玩家反复 [新游戏]）
  - **概率**：低（玩家典型生命周期 < 10 次 [新游戏]）
  - **缓解**：H.4 `quarantine_dir_size_warn_mb = 100` dev console 启动期日志警告；Polish 期可考虑 365 天软上限但需新 ADR；不在 release build 触达玩家
- **R-5：D-6 Cloud ADR 启动时硬件背景变化导致 main.res only 假设过时**（未来 Cloud 配额改变 / 新 Cloud 协议）
  - **概率**：低（Steam Cloud 协议稳定 ≥ 5 年）
  - **缓解**：D-6 显式预约「supersede 路径」——Cloud ADR 可显式覆盖本 ADR D-6 而不需要返工本 ADR D-1~D-5
- **R-6：D-1 Step 2 调用 `Time.get_datetime_string_from_system(true)` 的位置参数语义易被误读**（godot-gdscript-specialist 验证结论）
  - **概率**：中（参数位置陷阱）
  - **影响**：第 1 个 bool 参数语义为 `utc`，**不是** `use_space`；当前调用恰好 = `utc=true + use_space=false (默认) → "YYYY-MM-DDTHH:MM:SS"`（紧凑 T 分隔符是 use_space 默认 false 的副作用，不是 ADR 显式控制）。如未来某 PR 把 utc 改 false（想用本地时间），分隔符仍是 T，看似无变化；但若把 true 误读为 use_space=true 而改写为 false，会得到 space 分隔符破坏文件名 timestamp 假设
  - **缓解**：godot-specialist code review checklist 加：`Time.get_datetime_string_from_system` 调用必须显式两参数 `(utc, use_space)`，不允许仅传一个位置参数；本 ADR Migration Plan step 2 测试代码示例使用显式两参数

## GDD Requirements Addressed

| GDD System | Requirement | How This ADR Addresses It |
|------------|-------------|--------------------------|
| save-load.md | Rule 4 — Atomic Write Protocol | D-1 锁 5 步 + Step 5 OS 原子保证；D-5 锁 rename 失败 deferred retry 路径 |
| save-load.md | Rule 4.3 — 失败矩阵 7 行 | D-1 隐含覆盖（each Step 异常路径），AC-4.6 BLOCKING test 直接对应 |
| save-load.md | Rule 5 — Backup N=3 Rolling + Formula F4 | D-2 锁 BACKUP_COUNT=3 + F4 倒序公式 + 元数据 only 约束 |
| save-load.md | Rule 6 — Layered Error Recovery | D-3 锁 4 类损坏分类 + FORMAT_CORRUPT 单一归类 + 4 行工程动作表 |
| save-load.md | Rule 6.5 — 温柔文案契约（Pillar 1 语言锁） | D-3 表 3 列「玩家感知」直接引用 Rule 6.5 文案表 row 2-5；本 ADR 不复制文案，仅锁哪个损坏类 → 哪行文案 |
| save-load.md | Rule 6.7 — quarantine rename 不复制 | D-4 升级为不可绕过的工程合同 + AC-6.7 BLOCKING test |
| save-load.md | Rule 6.8 — quarantine 文件不被 load_latest 触达 | D-4 grep 卡 + AC-6.8 BLOCKING test |
| save-load.md | Rule 1 — 启动期 4 步自检 | D-7 升级为不可绕过的工程合同 + 顺序硬契约 |
| save-load.md | Q-CLOUD-1（明文留给本 ADR） | D-6 收口 Cloud 同步范围预约（main.res only） |

## Performance Implications

- **CPU**：
  - D-1 5 步全程 ≤ 5.0 ms（ADR-0001 phase A+B+C+D+G 拆分内）
  - D-2 backup rotation：4 次 OS metadata-only rename ≤ 1 ms（不复制内容）
  - D-3 backup fallback：每次 ResourceLoader.load 一次 ≤ 0.5 ms（小文件 ≤ 1 MB）；最坏 4 次（main + 3 backup）≤ 2 ms，仅 load_latest 路径
  - D-4 quarantine：1 次 OS rename < 1 ms
  - D-5 deferred retry：第 2 次 rename 不计入主线程预算（SceneTree timer）
  - D-7 启动期：≤ 50 ms（autoload _ready 不计入帧预算）
- **Memory**：
  - backup_*.res 不进内存（仅在 D-3 fallback 时按需 load）
  - .tmp 文件存在期 < 5.0 ms 一帧内（atomic write 完成后 rename 消除）
- **Disk**：
  - 单档 ≤ 1 MB（save-load H.4 `STORAGE_BUDGET_MB`）；4 档（main + 3 backup） ≤ 4 MB
  - quarantine 永久保留：玩家典型生命周期 < 10 个 quarantine 文件 = ≤ 10 MB
  - Steam Cloud（D-6 预约 main.res only）：≤ 1 MB / 玩家
- **Load Time**：D-7 启动期 ≤ 50 ms 不影响主菜单显示
- **Network**：D-6 Cloud sync 在 main.res rename 完成后异步触发（未来 Cloud ADR 实现），不进入 save_now() 主线程路径

## Migration Plan

1. **本 ADR Accepted 之后**：用 `/propagate-design-change ADR-0005` 扫描并通知 save-load.md 主受影响 GDD：
   - Rule 1（启动期自检）加注脚 "锁定于 ADR-0005 D-7"
   - Rule 4（atomic write 5 步）加注脚 "锁定于 ADR-0005 D-1"
   - Rule 4.3（失败矩阵）加注脚 "由 ADR-0005 D-1 BLOCKING test_atomic_write_5_steps.gd 验证"
   - Rule 5（backup N=3）加注脚 "锁定于 ADR-0005 D-2"
   - Rule 6（layered recovery）加注脚 "锁定于 ADR-0005 D-3"
   - Rule 6.5（文案契约）加注脚 "Pillar 1 语言锁；ADR-0005 D-3 通过 4 类损坏分类引用"
   - Q-CLOUD-1 改写为 "由 ADR-0005 D-6 预约：MVP 仅同步 main.res"
   - Q-RECOVER-1 保留（quarantine 恢复 UI 是 Polish 期玩家测试反馈后的 game-design 决策，不属于本 ADR 工程层）
2. **tests/unit/save_load/** 新增 6 个 BLOCKING test 文件（见 Validation Required）
3. **tests/integration/save_load/** 新增 1 个 BLOCKING test（启动期自检 4 步）
4. **letter-data / time-calendar / scene-management / resident-profile** 不需要改动（本 ADR 是 SaveSystem 层契约，对上游 stateful 系统透明）

## Validation Criteria

- **V-1**：`tests/unit/save_load/test_atomic_write_5_steps.gd` 5 步全 PASS + Rule 4.3 失败矩阵 7 行全 PASS
- **V-2**：`tests/unit/save_load/test_rename_retry.gd` 2 路径 PASS（first try ok / first fail + retry ok / both fail → FAIL_PERMISSION）
- **V-3**：`tests/unit/save_load/test_backup_rotation.gd` F4 倒序公式 PASS（4 步顺序 + 空洞跳过 + I/O metadata-only）
- **V-4**：`tests/unit/save_load/test_layered_recovery_4_classes.gd` 4 类损坏分别 PASS（FORMAT_CORRUPT 6 sub-cases + VERSION_INCOMPATIBLE 2 sub-cases + ORPHAN_OVERFLOW + ALL_BACKUPS_CORRUPT）
- **V-5**：`tests/unit/save_load/test_quarantine_rename_not_copy.gd` 磁盘 delta ≈ 0 + 耗时 < 1 ms PASS（AC-6.7 BLOCKING）
- **V-6**：`tests/integration/save_load/test_startup_self_check.gd` D-7 4 步顺序 PASS（含 .tmp 残留 / 超额 backup self-heal）
- **V-7**：godot-specialist code review checklist：
  - grep `user://save/quarantine` 在非 `quarantine_current_save` 函数体外出现 → reject
  - grep `OS.delay_msec` 在 SaveSystem 文件内出现 → reject（不允许主线程 sleep）
  - grep `_async_in_flight = false` 在 D-5 retry 路径中段出现 → reject（必须在最终结果送达后才置 false）
  - grep `DirAccess.rename_absolute` 调用方必须仅是 SaveSystem 内部
  - grep `if not .*rename_absolute` 或 `if .*rename_absolute.*:` 的 bool 风格判定 → reject（必须 `Error` enum 显式比较 `if X != OK` / `if X == OK`，R-1 + R-6 锁）
  - grep `Time.get_datetime_string_from_system\(` 必须有两个参数（utc, use_space），不允许仅传 1 个位置参数 → reject（R-6 锁）
- **V-8**：架构 review 复跑显示 ~10 TR 状态从 GAP → COVERED（save-load Rule 4 / 5 / 6 类）
- **V-9**：CI 跨平台（Windows / Linux / macOS）跑 V-1 + V-3 PASS（验证 OS-level rename 原子性 R-1）

## Related Decisions

- **ADR-0001 Save-Load End-to-End Performance Budget**（前置 — phase A/B/C/D/G 划分是本 ADR D-1 5 步布局的前置）
- **ADR-0003 Priority Listener Bus Pattern**（间接关联 — SaveSystem 是 day_ended LOWEST=999 listener）
- **ADR-0004 Save Schema Charter**（前置 — backup 内容 = SaveData root 形状必须先锁）
- **未来 Steam Cloud ADR**（被本 ADR D-6 enable + 预约同步范围）
- **save-load.md** Rule 1 / Rule 4 / Rule 5 / Rule 6 / Rule 6.5 / Q-CLOUD-1（主受影响 GDD）

# Save / Load System — D-decisions (D1-D8)

> **Status**: Locked 2026-05-16
> **GDD**: `design/gdd/save-load.md` (in design)
> **Author**: 用户 + game-designer
> **Review mode**: Lean
> **Dependencies (Approved 上游 contract 来源)**:
> - `design/gdd/letter-data-system.md` § Dependencies + § L.4 Save 序列化 AC
> - `design/gdd/time-calendar.md` Rule 7 Save Serialization (TimeCalendarSaveData typed Resource)
> - `design/gdd/scene-management.md` Rule 7 D6 (SceneManagerSaveData typed Resource)
> - `design/gdd/gdd-cross-review-2026-05-16.md` § Carry-forward 责任 (S2 二次写入 AC)

---

## D1 — SaveData root 容器形状

**锁定方案**: **[A] typed Resource 嵌 sub-Resources**

```gdscript
class_name SaveData extends Resource

const MIN_SUPPORTED_VERSION: int = 1
const CURRENT_VERSION: int = 1

@export var version: int = CURRENT_VERSION
@export var schema_fingerprint: String = ""   # SHA-256 短哈希 (前 16 位) of sub-Resource version 拼接
@export var saved_at_iso: String = ""          # ISO 8601 时间戳 (玩家可见档案信息)

# Stateful sub-systems (MVP 已知)
@export var time_calendar: TimeCalendarSaveData
@export var scene_manager: SceneManagerSaveData
@export var letter_data: LetterDataSaveData
# 未来下游（GDD 完成后陆续加 @export 字段）：
# @export var resident_profile: ResidentProfileSaveData
# @export var keepsake: KeepsakeSaveData
# @export var weather: WeatherSaveData
# @export var inner_monologue: InnerMonologueSaveData
# @export var journal_book: JournalBookSaveData
```

**理由**:
- 与三份 Approved GDD（letter-data B6 / time-calendar B4 / scene-management D6）锁定的 typed Resource 方向一致，不倒退到 Dictionary aggregate
- Pillar 5 "家会记住" → 单一记忆文件契合"家是整体"的隐喻
- 单点故障由 D4 atomic + D6 backup 兜底
- 新增系统 = 加一个 `@export` + version+1，强制走 schema migration 双锚点协议（grep 友好）

**实施约束**:
- `MIN_SUPPORTED_VERSION` / `CURRENT_VERSION` 是 grep 监控锚点（与 letter-data / time-calendar / scene-management 同款语义）
- `schema_fingerprint` 算法: 把所有 sub-Resource 的 `CURRENT_VERSION` 按字段名字典序拼接 → SHA-256 → 取前 16 位十六进制；写入时计算并存，读取时重算校验
- 拒绝方案 [B] Dictionary aggregate（与 Approved GDD typed Resource 决定冲突）
- 拒绝方案 [C] 多文件分片（跨文件原子性复杂度爆炸；MVP 无增量保存需求）

---

## D2 — Slot 策略

**锁定方案**: **[A] 单 auto-save slot**

**主菜单按钮集（仅 4 + 2 条件）**:
- `[继续]` — 加载 main.res
- `[新游戏]` — 二次确认对话框 "这将覆盖当前的秋天，确定吗？" → 旧档移到 `user://save/quarantine/main_YYYYMMDDHHMMSS.res` → 开新档
- `[设置]` / `[退出]`
- `[继续观看 ending]` — 条件: 玩家在 ending cinematic 中尚未点选两按钮且已退出（time-calendar D3 line 249）
- `[重启余烬]` — 条件: `saved.time_calendar.is_residual == true`（time-calendar D3 line 250）

**理由**:
- 与 Spiritfarer / 去月球 / Unpacking 等参考游戏的玩家心智一致
- Pillar 1 "温柔接住失败" + "无焦虑"在主菜单层就此具象（玩家从不思考"我要存哪个 slot"）
- 与本游戏"无失败"内核完美对齐（无回档重试设计需求）
- D6 backup 滚动在系统层无感兜底

**实施约束**:
- 不暴露 manual save 按钮
- 不暴露 quicksave 概念
- "新游戏覆盖"行为: 旧档不删除，移到 quarantine（与 D5 协议一致）

---

## D3 — 文件位置 + 格式 + 校验

**锁定方案**: **[A] `user://save/main.res` + 二进制 + `schema_fingerprint` + dev `.tres` 调试副本**

**目录结构**:
```
user://save/
├── main.res                   # 主存档（二进制 Resource）
├── backup_001.res             # day=N-1（D6）
├── backup_002.res             # day=N-2
├── backup_003.res             # day=N-3
├── main.res.tmp               # D4 atomic 写入临时文件（启动时清理）
├── quarantine/                # D5 损坏档隔离 + [新游戏] 旧档保留
│   └── main_YYYYMMDDHHMMSS.res
└── dev_dump.tres              # dev build only：每次 save 后写文本副本（不参与读，仅供 QA）
```

**格式**: `.res` 二进制 Resource（Godot `ResourceSaver.save()` / `ResourceLoader.load()` 原生支持）

**校验**: `schema_fingerprint` 软警告（不阻塞加载，仅 log warning）；字节级 hash 不做

**dev/QA 调试通道**:
- dev build 编译开关 `SAVE_DEBUG_DUMP=true` 时，每次 save 后额外写 `dev_dump.tres` 文本副本
- release build 编译开关关闭，不输出 `.tres`
- `dev_dump.tres` 不参与读，不进 backup 滚动

**拒绝方案 [B] .tres 文本**: 玩家手贱打开可读所有未送 letter 内容 → 致命破坏发现感
**拒绝方案 [C] 不校验**: 无法检测"文件没坏但字段集偏移"场景

---

## D4 — Atomic write 协议

**锁定方案**: **[A] 显式 temp + rename**

**协议**:
```gdscript
func _write_atomic(data: SaveData) -> SaveResult:
    var tmp_path := "user://save/main.res.tmp"
    var final_path := "user://save/main.res"

    var save_err := ResourceSaver.save(data, tmp_path)
    if save_err != OK:
        _log_error("FAILED_WRITE", save_err)
        DirAccess.remove_absolute(tmp_path)  # 清理半档
        return SaveResult.FAILED_WRITE

    var rename_err := DirAccess.rename_absolute(tmp_path, final_path)
    if rename_err != OK:
        _log_error("FAILED_RENAME", rename_err)
        # 保留 .tmp 供启动时重试
        return SaveResult.FAILED_RENAME

    return SaveResult.OK
```

**启动清理**: SaveSystem._init() 扫 `user://save/*.tmp` 全部删除

**理由**:
- POSIX rename / Windows MoveFileEx 在所有现代 OS 上是原子操作
- 不依赖 Godot 4.6 `ResourceSaver` 内置原子假设（HIGH 知识空白）
- 失败回滚契约可证伪

**拒绝方案 [B] 信任默认**: Godot 4.6 原子性未验证；本 GDD 不建立在未验证假设上
**拒绝方案 [C] WAL**: MVP 不需要数据库级复杂度

---

## D5 — 错误恢复 / 损坏档 UI

**锁定方案**: **[A] 分层恢复 + 玩家选择**

**4 种损坏类型分层处理表**:

| 损坏类型 | 检测点 | 系统自动动作 | 玩家 UI |
|---|---|---|---|
| **format corrupt** | `ResourceLoader.load(main.res)` 返回 null 或抛错 | 按 backup_001 → 002 → 003 顺序尝试加载；找到第一个可用 | 弹温柔 UI："本日存档损坏，已回到 day=N-K"；按钮 [继续] / [开新游戏（不覆盖损坏档）] |
| **version < MIN_SUPPORTED** | `data.version < SaveData.MIN_SUPPORTED_VERSION` | 不动 main.res；不尝试 backup（同版本大概率全旧）；不覆盖 | 弹"存档来自过旧版本，无法加载"；按钮 [开新游戏（不覆盖旧档）] / [退出（保留旧档供未来升级）] |
| **version > CURRENT** | `data.version > SaveData.CURRENT_VERSION` | 不动 main.res；不覆盖 | 弹"存档来自更新版本，请升级游戏"；按钮 [退出] / [开新游戏（不覆盖旧档）] |
| **schema_fingerprint mismatch** | 算出的 fingerprint ≠ data.schema_fingerprint | log warning + 仍尝试加载（向后兼容设计）；若任何 sub-Resource deserialize 抛错 → 走 format corrupt 路径 | 不弹 UI（软警告，仅 dev/QA log） |
| **`_orphans` 超阈值** | letter-data § L.4 自处理（orphan_save_threshold=50） | 拒绝加载 + 列缺失 id | 弹"存档与当前内容不匹配（缺失 N 封信件）"；按钮 [开新游戏（不覆盖旧档）] / [退出] |

**核心原则**:
- "温柔接住" —— 不让玩家面对硬崩
- **旧档绝不被新游戏覆盖**（除非玩家显式选 [覆盖]）—— 旧档移到 `user://save/quarantine/main_YYYYMMDDHHMMSS.res`
- backup 滚动仅在 format corrupt 时自动介入；其他三类错误不触发自动回滚（version 不兼容的 backup 大概率也不兼容）

---

## D6 — Backup 策略

**锁定方案**: **[A] N=3 滚动**

**滚动规则**（D4 写成功后立即执行，I/O 异步）:
```
旧 backup_003 → 删除
旧 backup_002 → 重命名为 backup_003
旧 backup_001 → 重命名为 backup_002
旧 main.res（即上一次成功档）→ 重命名为 backup_001
新 main.res（本次写入）→ 已就位
```

**语义**: main = day=N（本次保存），backup_001 = day=N-1，backup_002 = day=N-2，backup_003 = day=N-3

**磁盘占用估算**: 每档 50-200 KB（取决于 letter / scene / 未来下游数据量），N=3 + main 总 ≤ 1 MB

**D5 format corrupt 回滚顺序**: 001 → 002 → 003；第一个 deserialize 成功的档采纳；全失败 → 走 [开新游戏] UI

**启动时清理**: SaveSystem._init() 扫 `user://save/backup_*.res`，超过 003 的（如旧版本残留 backup_004+）删除

---

## D7 — 异步边界 + 序列化预算

**锁定方案**: **[A] 主线程 ≤ 5ms（serialize + root build）+ I/O 异步（WorkerThreadPool）+ CI baseline +20%**

**Frame Order**（DayManager day_ended 后 LOWEST=999 priority listener 内）:
```
主线程同步阶段（≤ 5.0 ms 总预算）:
  1. 调每个下游 serialize() → typed sub-Resource
     - time_calendar (≤ 1.0 ms)
     - scene_manager (≤ 0.5 ms)
     - letter_data   (≤ 2.0 ms — letter 数 ≤ 30 上界)
     - 每个未来下游 (≤ 0.5 ms 上界)
  2. 构造 SaveData root + 算 schema_fingerprint (≤ 0.1 ms)
  3. emit save_started 信号
异步阶段（WorkerThreadPool，fire-and-forget）:
  4. ResourceSaver.save(tmp_path)
  5. DirAccess.rename_absolute(tmp_path, main.res)
  6. backup rotate (D6)
  7. dev build：写 dev_dump.tres
  8. emit save_completed(SaveResult, error_detail) 信号
```

**Perf 预算表**（GDD § Performance + Tuning Knobs 钩子）:

| 阶段 | 预算 | 来源 |
|---|---|---|
| TimeCalendarSaveData serialize | ≤ 1.0 ms | time-calendar Rule 7 |
| SceneManagerSaveData serialize | ≤ 0.5 ms | scene-management Rule 7 |
| LetterDataSaveData serialize | ≤ 2.0 ms | 本 GDD |
| 每个未来下游 serialize | ≤ 0.5 ms | 本 GDD |
| SaveData root build + fingerprint | ≤ 0.1 ms | 本 GDD |
| **主线程总预算** | **≤ 5.0 ms** | 本 GDD（lag-spike 8.3ms 半帧的 60%） |
| 文件 I/O wall-clock | ≤ 100 ms | 不阻塞主线程，仅 UX feedback 监控 |
| CI baseline.json 回归阈值 | +20% | 与 time-calendar B5 同款 |

**SaveResult enum**:
```gdscript
enum SaveResult {
    OK,
    FAILED_SERIALIZE,   # step 1 任一下游 serialize 抛错
    FAILED_BUILD,       # step 2 root build 抛错
    FAILED_WRITE,       # step 4 ResourceSaver.save 失败
    FAILED_RENAME,      # step 5 rename 失败
    WARNING_BACKUP_ROTATE,  # step 6 backup rotate 失败但 main 已成功
}
```

**所有失败都不静默吞错**: 每种 SaveResult 进 log + 通过 `save_completed(result, system_id)` 信号传递；step 1-5 失败 → 旧档不动，下一日继续

**Worker thread 知识空白** ⚠️: Godot 4.6 `WorkerThreadPool.add_task()` 与 `ResourceSaver.save()` 的线程安全契约需在 architecture 阶段 ADR 验证

---

## D8 — Steam Cloud + Hot reload

### D8a — Steam Cloud: **[Cloud-A] MVP 不做**

- MVP 仅本地 `user://`；Steam 商店页"云存档"特性留空
- Target tier 阶段引入（与 Achievement 系统同期）
- 实施路径：Target tier 时本系统 deserialize 已支持 typed Resource → Steam Cloud 仅是文件传输层，schema 不变
- **理由**: Steam Cloud 增加跨设备冲突 UI（"云端档 vs 本地档"）→ 与 Pillar 1 简单存档心智冲突；单机叙事游戏跨设备同步价值低于动作游戏

### D8b — Hot reload: **[HR-A] 资源热重载 / 存档不重载**

- 编辑器运行时改 letter `.tres`：下次访问生效（letter-data Edge Case 395 已锁）
- 编辑器运行时改 scene `.tscn`：SceneManager 下次 transition 时加载新版（scene-management 隐含）
- 存档（main.res）**不**重新加载，玩家保持当前 runtime state
- dev build 提供 `SaveSystem.reload()` 控制台命令；release build 不暴露
- **letter-data Q4 `hot reload 细粒度策略`** 仍挂 Letter Delivery GDD —— 本 GDD 不抢决定，仅锁"存档不参与热重载"

---

## Cross-Reference Update Plan（GDD 写入 § Cross-References）

| 本 GDD 引用 | 目标 GDD | 元素 | 性质 |
|---|---|---|---|
| TimeCalendarSaveData typed Resource schema | time-calendar.md Rule 7 line 287 | 字段集 + version 协议 + 序列化时机 | Data contract（已锁） |
| SceneManagerSaveData typed Resource schema | scene-management.md Rule 7 line 122-142 | 字段集 + return_to_location_id 协议 | Data contract（已锁） |
| LetterDataSaveData runtime state 5 元组 | letter-data-system.md § Dep line 410 + § Save Migration via Aliases | state/delivered_on_day/delivered_at_timestamp/read_by_player/dialogue_completed + aliases/_orphans 协议 | Data contract（已锁） |
| listener_priority_palette HIGHEST/NORMAL/LOWEST | time-calendar.md D5 + registry | Save System = LOWEST=999 | Cross-system invariant |
| `dialogue_resume_required` 协议 | letter-data § Edge Case + scene-management Rule 7 | load 后协调进入 dialogue scene | Frame order contract |
| residual 子态 read-only 写保护（S2 carry-forward） | gdd-cross-review-2026-05-16.md § Carry-forward | `is_residual=true` 时拒绝 letter / scene / time mutation 写入存档 | Behavioral AC mirror |
| autumn_total_days = 25 | letter-data + time-calendar | day=N 范围校验上界 | Constant cross-lock |

## Registry Update Plan（Phase 5 注册）

新增 entries（待 Phase 5 用户批准后写入 `design/registry/entities.yaml`）:
- `save_data_root_schema` (constant) — SaveData typed Resource 顶层字段集 + 双锚点版本协议
- `save_result_enum` (constant) — SaveResult { OK, FAILED_SERIALIZE, FAILED_BUILD, FAILED_WRITE, FAILED_RENAME, WARNING_BACKUP_ROTATE }
- `save_main_thread_budget_ms` (constant) — 5.0 ms（CI baseline 锚点）
- `save_backup_rolling_n` (constant) — 3
- `save_atomic_write_protocol` (constant) — temp + rename 协议描述

referenced_by 补充（已存在 entries）:
- `scene_manager_save_schema` → add `design/gdd/save-load.md`（实施方）
- `listener_priority_palette` → add `design/gdd/save-load.md`（LOWEST=999 订阅 day_ended）
- `walk_home_cinematic_duration_seconds` → 本 GDD 不直接引用，跳过

---

## 下一步

1. Skeleton `design/gdd/save-load.md` 创建（12 节 + 头部锁定 constraints block）
2. Section A (Overview) 起步
3. 全 12 节完成后 → `/design-review design/gdd/save-load.md --depth lean`（lean review mode）

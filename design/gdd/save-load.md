# Save / Load System (存档/加载系统)

> **Status**: In Design
> **Author**: 用户 + game-designer + godot-specialist (Phase C/D specialists TBD)
> **Last Updated**: 2026-05-16
> **Implements Pillar**: Pillar 1（慢下来 / 温柔接住失败）+ Pillar 5（家会记住）
> **Layer**: Foundation | **Priority**: MVP | **Effort**: M
> **Review Mode**: Lean (CD-GDD-ALIGN 跳过 — 与 letter-data / time-calendar / scene-management 三 GDD lean review 同款)

> **Quick reference** — Layer: `Foundation` · Priority: `MVP` · Key deps: `None (root)` · Downstream: `所有 stateful 系统（letter-data / time-calendar / scene-management Approved；resident-profile / keepsake / weather / inner-monologue / journal-book 未来）`

> **Locked design constraints**（D1-D8 见 `design/decisions/save-load-d1-d8.md`）:
> 1. **D1 — typed Resource root**: `class_name SaveData extends Resource`，每个 stateful 系统一个 `@export` sub-Resource 字段；MIN_SUPPORTED_VERSION + CURRENT_VERSION + schema_fingerprint + saved_at_iso 在 root
> 2. **D2 — 单 auto-save slot**: 主菜单仅 [继续] / [新游戏（二次确认 + 旧档移 quarantine）] / [继续观看 ending] / [重启余烬]；无 manual save / quicksave
> 3. **D3 — 路径+格式+校验**: `user://save/main.res` 二进制 + schema_fingerprint 软警告 + dev build `dev_dump.tres` 调试副本
> 4. **D4 — Atomic write**: `.tmp` 临时写 + `DirAccess.rename_absolute()` 原子换名；启动扫 `*.tmp` 残留
> 5. **D5 — 分层恢复**: format corrupt 自动回 backup / version 不兼容拒绝 + 玩家选 / orphan 超阈值玩家选；**旧档绝不静默覆盖**，移 `quarantine/`
> 6. **D6 — Backup N=3 滚动**: backup_001 (N-1) / backup_002 (N-2) / backup_003 (N-3)；磁盘占用 ≤ 1MB
> 7. **D7 — 异步边界**: 主线程同步 serialize+build (≤ 5.0 ms 预算 / lag-spike 8.3ms 半帧 60%) + I/O 异步 (WorkerThreadPool fire-and-forget) + CI baseline +20% 回归阈值；SaveResult enum 6 值；任何失败旧档不动
> 8. **D8 — MVP 范围**: Steam Cloud 推迟 Target tier；hot reload 仅资源层 (letter `.tres` / scene `.tscn`)，存档 (main.res) 不参与热重载

## Overview

存档/加载系统（Save / Load）是《末班邮差》的**记忆基础设施**——它把玩家每一天经历过的事（送了哪封信、家里多了哪枚硬币、第几天看到了第一场霜）作为一份持久的状态保存在磁盘上，让玩家可以离开游戏、第二天打开继续，并相信"这个秋天还在原处"。

它在工程层承担三个核心职责：
1. **聚合所有 stateful 子系统的状态**——通过 `class_name SaveData extends Resource` typed Resource root（D1）把 letter-data / time-calendar / scene-management（以及未来的 resident-profile / keepsake / weather / inner-monologue / journal-book）的 `serialize()` 输出嵌入同一个 `.res` 文件，单一记忆载体契合"家是整体"的隐喻；
2. **保证存档不丢、不坏、不被静默覆盖**——通过 `.tmp + rename` atomic write（D4）+ N=3 滚动 backup（D6）+ `MIN_SUPPORTED_VERSION` / `CURRENT_VERSION` 双锚点版本协议 + 分层错误恢复（D5）四层兜底，让"存档损坏"这种工程事故对玩家最多表现为"已回到 day=N-1"的温柔通知，而非"进度丢失"的崩溃；
3. **遵守玩家边界的存档时机**——仅在 `day_ended` 触发后 LOWEST=999 priority listener 内（time-calendar D4 锁）进行，主线程 ≤ 5ms 同步阶段（serialize + root build）+ WorkerThreadPool I/O 异步（D7），不打断玩家"写完日志看炉火"的瞬间。

最大的设计责任是**承担两个 Pillar 的工程具象**：
- **Pillar 1（慢下来 / 温柔接住失败）** —— 任何存档失败都"温柔接住"（弹温柔 UI 而非崩溃，旧档绝不静默覆盖，移 `user://save/quarantine/` 保留）；玩家从不需要思考"我要不要存档""我存对了吗"
- **Pillar 5（家会记住）** —— 单一存档槽（D2）+ 单一 root.res 文件 = "这个秋天就是你的秋天"，没有第二个 slot 让玩家分心 / 焦虑；存档 IS 家的记忆本身

> **依赖现状**：letter-data、time-calendar、scene-management 三份 Approved GDD 已各自定义了 typed sub-Resource（LetterDataSaveData / TimeCalendarSaveData / SceneManagerSaveData）并约定写入 SaveData root 的命名子键。本 GDD 作为它们的下游聚合方，**不重新定义任何上游 schema**，仅锁定 root 容器形状 + 跨系统协议 + 工程兜底层。

## Player Fantasy

> **极小 fantasy 派 / 间接派**：玩家不会想起 Save 系统的存在，但游戏可以离开很久再回来这件事，本身就是这个系统在替玩家承担的全部 fantasy。

**核心承诺**："家替你记住了你不忍心丢的东西。这件事在背后悄悄发生，你不必道谢，也不必检查。"

这个系统不追求玩家"使用感"，追求三个**间接节奏感**——通过工程可靠性传递出的情感承诺，让玩家在 3 个具体瞬间体会到"游戏不会丢我、家在等我、事情没被覆盖"。

### 节奏感 1：[继续] 按钮亮着的那一秒

玩家关游戏睡觉，第二天打开 —— 主菜单上 [继续] 是亮的，那盏灯一直在等。点进去，桌上昨天放下的物件还在原处；上一封没寄出的回信仍摊开在写字台上，墨迹干了，但句子还在那里等接着写。

→ **工程具象**：D2 单 auto-save slot + D7 主线程 ≤5ms 同步序列化保证 [继续] 始终指向上一次 day_ended 的完整快照。

### 节奏感 2：点 [完成日志] 后的下一帧

玩家在 day_ended 时点 [完成日志] —— 屏幕没有"正在保存..."的进度条打断，下一帧场景直接继续，灯熄了，屋子安静下来。存档发生在玩家看不见的地方，玩家从不需要"等"。

→ **工程具象**：D7 主线程 ≤5ms 同步阶段 + WorkerThreadPool 异步文件 I/O；玩家点击瞬间到下一可玩帧 < 16.6ms（60 FPS 半帧内）。

### 节奏感 3：断电后的那一句温柔通知

极少数玩家断电 / 进程崩溃后重启，看到的不是"存档损坏"红色错误，而是一句温柔的话："已回到昨天那一页。"——昨天写的信还在，昨天走过的路还在，只是少走了今天清晨的一小段。旧的存档没有被悄悄抹掉，它在某个看不见的角落保留着，像家里没扔的旧信封。

→ **工程具象**：D4 atomic write（防半档）+ D6 N=3 滚动 backup（兜底回滚）+ D5 分层错误恢复 UI（温柔文案）+ quarantine/ 旧档保留（"没扔的旧信封"）。

### Pillar 映射

- **主 → Pillar 5（家会记住你替它记住的一切）**：单一存档槽 + 单一 root.res 文件 = "这个秋天就是你的秋天"；存档 IS 家的记忆本身
- **次 → Pillar 1（慢下来 / 温柔接住失败）**：玩家不被"管理存档"的负担打断；任何工程失败都温柔接住，从不让玩家面对"进度丢失"的崩溃感

### 反 fantasy 边界

本系统**不**追求以下任何玩家心智，主动拒绝：
- ❌ "我应该多存几个 slot 备份" —— D2 锁定单 slot
- ❌ "我应该先 manual save 再去做这个尝试" —— 无 manual save UI
- ❌ "存档很慢，我等一下" —— D7 锁定异步 I/O
- ❌ "我的存档可能丢" —— D4+D6 锁定四层兜底，让玩家可以**不担心**

## Detailed Design

### Core Rules

#### Rule 1 — SaveSystem Identity（autoload 单例契约 + 启动期自检）

- SaveSystem 是 Godot **autoload（自动加载单例 —— Godot 启动时实例化、生命周期等于整个进程的全局节点）**，类名 `SaveSystem`
- 全局唯一实例，所有跨场景存档读写都从此单例发出；脱离场景树存在，场景切换不影响其状态
- **autoload 加载顺序契约**：
  - **DayManager 必须早于 SaveSystem**（time-calendar Rule 8 锁定 — DayManager 首位）
  - **letter-data / time-calendar / scene-management（以及未来所有 stateful 系统的 typed sub-Resource 持有方）必须早于 SaveSystem** —— SaveSystem `_ready()` 时调用各上游的 `serialize() / deserialize()`，要求上游已就位
  - **SaveSystem 必须早于 game-flow 主流程脚本**（主菜单 [继续] 按钮亮灭需要 SaveSystem 先报告是否存在有效存档）
  - 违反顺序由 godot-specialist 在 `project.godot` lint 检查（CI 卡）

#### 公开 API（实现层必须遵守的最小契约）

| API | 签名 | 用途 | 调用方 |
|---|---|---|---|
| `save_now() -> SaveResult` | 同步触发完整存档流程（serialize + atomic write + backup rotate） | day_ended LOWEST=999 listener 内调用 | DayManager.day_ended 总线 |
| `load_latest() -> LoadResult` | 加载 `user://save/main.res`；失败按 D5 分层恢复策略回落 backup / quarantine | 主菜单 [继续] 点击 / 引擎启动自检 | game-flow / 主菜单 |
| `has_valid_save() -> bool` | 仅探测，不加载；用于 [继续] 按钮亮灭 | 主菜单初始化 | 主菜单 |
| `quarantine_current_save(reason: QuarantineReason) -> String` | 把当前 `main.res` 移到 `user://save/quarantine/<timestamp>_<reason>.res`，返回新路径 | [新游戏] 二次确认 / version 不兼容玩家选 quarantine | 主菜单 / 错误恢复 UI |
| `reload_resources() -> void` | dev-only：letter `.tres` / scene `.tscn` 资源层热重载（**不**重读 main.res，D8 锁） | dev console 命令 | 开发者 |
| `get_last_save_result() -> SaveResult` | 上次 save_now() 的结果枚举（Inspector + 调试） | 任何观察方 | 调试 / QA |

- `SaveResult` enum 6 值定义见 Rule 7（async boundary 节）；`LoadResult` / `QuarantineReason` 见 Rule 6（layered recovery 节）
- **公开 API 之外不允许任何外部直接写文件到 `user://save/`** —— 由 godot-specialist 在 code review 卡（grep `user://save` 在非 save_system.gd 出现 → reject）

#### 启动期自检（`_ready()` 必跑流程）

SaveSystem `_ready()` 必须按顺序执行以下 4 步，**任何一步失败不阻塞游戏启动**，仅写日志 + 上报 `has_valid_save()`：

1. **目录就位**：确保 `user://save/`、`user://save/quarantine/` 两个目录存在（不存在则 `DirAccess.make_dir_recursive_absolute()` 创建）
2. **扫 `.tmp` 残留**（D4 atomic write 协议要求）：枚举 `user://save/*.tmp` —— 任何残留视为上次进程在 atomic rename 之前崩溃 → **直接删除**（旧 `main.res` 仍完整，无需恢复）；日志记一行 `[SaveSystem] cleaned N stale .tmp files`
3. **扫超额 backup**（D6 N=3 滚动协议要求）：枚举 `user://save/backup_*.res` —— 超过 3 个时按修改时间最旧的删除（D6 描述为"程序员失误的保险丝"，正常路径不应触发）
4. **首次 has_valid_save() 探测**：尝试 `ResourceLoader.load("user://save/main.res")` —— 仅检查存在性 + format 完整性，**不解析 sub-Resource、不写任何状态**；结果缓存供主菜单 `has_valid_save()` 同步查询

- **设计理由**：
  - autoload 单例 —— 与 DayManager / SceneManager 同款全局服务模式（cross-system 一致性）
  - 启动期 4 步自检 —— 实现 Pillar 1「温柔接住失败」的**第一道兜底**：玩家上一次崩溃时若处于 atomic write 中段，下一次启动会自动清残留，玩家看到的还是上一个完整 `main.res`，从不被"上次崩溃残留文件"惊吓
  - 公开 API 表 —— 6 个入口刻意收窄，**没有 `save_partial()` / `save_letter()` / `save_async()` 分裂入口**，避免下游系统绕过 day_ended 时机偷写（Pillar 5 单一存档槽的语义保护）

- **Pillar 联系**：
  - Pillar 5（家会记住）—— 单一 SaveSystem autoload + 单一 save_now() 入口 = "整个家共享一个记忆点，没有半档、没有分片"
  - Pillar 1（温柔接住失败）—— 启动期残留扫描 + 不阻塞启动 = 玩家从不被"上次没干净退出"的细节打扰

- **示例 corner case**：
  - 玩家 day_ended 写到一半断电 → 重启 → SaveSystem `_ready()` 扫到 `main.res.tmp` 残留 → 删除残留 → `main.res` 仍是上一日 day_ended 完成档 → 主菜单 [继续] 亮 → 玩家进入看到的是「昨天的昨天那一页」，少了今天清晨那一小段（节奏感 3 的工程实现）

- **下游读者怎么用**：
  - **任何 stateful 系统**（letter-data / time-calendar / scene-management / future …）：不要自己写文件到 `user://`，把状态通过 `serialize() -> XxxSaveData` 暴露给 SaveSystem 聚合即可
  - **主菜单**：在 `_ready()` 直接 `if SaveSystem.has_valid_save(): show_continue_button()`，无须 await
  - **DayManager**：注册 LOWEST=999 priority listener 到 `day_ended` 总线，handler 内调 `SaveSystem.save_now()`（Rule 3 会详细 spec 该 listener 的帧序）
  - **dev console**：`SaveSystem.reload_resources()` 是 dev-only 的资源热重载入口（**不重载 main.res**，D8 锁）

#### Rule 2 — SaveData Root Schema（D1 typed Resource root + 版本协议 + schema_fingerprint）

##### 2.1 Root Resource 形状

```gdscript
class_name SaveData extends Resource

# ──────── 版本与完整性元数据（root 级 4 字段）────────
@export var version: int = CURRENT_VERSION              # 写入时的 schema 版本号
@export var schema_fingerprint: String = ""             # sub-Resource 字段集合的指纹（见 2.3）
@export var saved_at_iso: String = ""                   # ISO 8601 UTC，仅展示用，不参与逻辑
@export var save_uuid: String = ""                      # 单档生命周期 UUID（quarantine / log 追踪用）

# ──────── Stateful 子系统切片（每个 Approved GDD 一个槽）────────
@export var letter_data: LetterDataSaveData            # letter-data § Save / Load Serialization 锁
@export var time_calendar: TimeCalendarSaveData        # time-calendar Rule 7 锁
@export var scene_manager: SceneManagerSaveData        # scene-management Rule 7 锁

# ──────── 未来 stateful 系统预留槽（设计期 nullable，实现期逐个填）────────
# @export var resident_profile: ResidentProfileSaveData  # 占位，未 Approved 前为 null
# @export var keepsake: KeepsakeSaveData
# @export var weather: WeatherSaveData
# @export var inner_monologue: InnerMonologueSaveData
# @export var journal_book: JournalBookSaveData

const CURRENT_VERSION: int = 1
const MIN_SUPPORTED_VERSION: int = 1
```

- **每个 sub-Resource 槽对应一个 Approved GDD 的 typed sub-Resource**，sub-Resource 内部 schema 由该 GDD 全权拥有；本 GDD **从不重新定义 sub-Resource 字段**
- 槽位命名硬契约：`<system_slug_snake_case>` —— `letter_data` / `time_calendar` / `scene_manager`（已锁，永不重命名；rename 等价于 schema-break）
- 新增 stateful 系统流程：(1) 该系统 GDD Approved 且产出 typed sub-Resource → (2) 本 GDD 加 `@export var <slug>: XxxSaveData` 字段 + 推 version + 续 migrator（见 Rule 6）→ (3) systems-index 更新

##### 2.2 双锚点版本协议（MIN_SUPPORTED_VERSION + CURRENT_VERSION）

| 关系 | 含义 | 行为 |
|---|---|---|
| `loaded.version > CURRENT_VERSION` | 存档比当前游戏版本新（玩家降级了游戏） | **拒绝加载**，D5 走"version 不兼容玩家选 quarantine"流程 |
| `loaded.version < MIN_SUPPORTED_VERSION` | 存档太旧（早于本游戏支持的最低迁移版本） | **拒绝加载**，玩家选 quarantine（旧档绝不静默覆盖） |
| `MIN_SUPPORTED_VERSION ≤ loaded.version < CURRENT_VERSION` | 存档可迁移 | 走 Rule 6 链式 migrator 升级到 CURRENT_VERSION，加载继续 |
| `loaded.version == CURRENT_VERSION` | 同版本 | 直接 deserialize，校 schema_fingerprint（见 2.3） |

- **设计理由**：双锚点 = 兼容窗口显式声明。MIN_SUPPORTED 永远只升不降（升 = 团队主动放弃旧档迁移成本，需 ADR 批准）；CURRENT 每次 schema-break 推一格
- **MIN_SUPPORTED_VERSION 升级流程**：写一份 ADR 列出"放弃迁移的版本范围 + 受影响玩家估算 + quarantine 文案"，technical-director + creative-director 双签
- 与 time-calendar Rule 7 / letter-data § Save / Load Serialization 一致 —— 整个项目 typed Resource 版本协议统一用此双锚点（cross-system 一致性）

##### 2.3 schema_fingerprint 算法（Soft Warning 软警告）

**目的**：捕捉「version 没推但字段集合实际变了」这种程序员失误（比如有人加了字段忘了推 CURRENT_VERSION），不阻塞加载、只在 dev build 出黄色警告。

```gdscript
# 伪代码：在 save_now() 写入前计算
static func compute_fingerprint(root: SaveData) -> String:
    var keys: Array[String] = []
    # 1. 收集 root 自身所有 @export 字段名（排除 fingerprint 自身）
    for prop in root.get_property_list():
        if prop.usage & PROPERTY_USAGE_STORAGE and prop.name != "schema_fingerprint":
            keys.append("root::" + prop.name)
    # 2. 对每个 sub-Resource 槽，递归收集字段名
    for slot in ["letter_data", "time_calendar", "scene_manager"]:  # 静态列表，新增系统时手动加
        var sub = root.get(slot)
        if sub == null: continue
        for prop in sub.get_property_list():
            if prop.usage & PROPERTY_USAGE_STORAGE:
                keys.append(slot + "::" + prop.name)
    # 3. 排序后哈希
    keys.sort()
    return keys.reduce(func(acc, k): return acc + "|" + k, "").sha256_text().substr(0, 16)
```

- **加载时校验**：`loaded.schema_fingerprint != compute_fingerprint(loaded_class)`：
  - **dev build**：弹黄色 toast「Schema fingerprint 不匹配：可能有字段加减未推 version。已照常加载。」+ 日志详写 expected vs actual
  - **release build**：仅日志一行，不打扰玩家（D3 锁定 — 软警告策略）
- **不参与** D5 错误恢复路径 —— fingerprint mismatch **不**触发 backup 回滚、**不**触发 quarantine
- **设计理由**：硬错误（version mismatch）走双锚点；软错误（字段漂移未推 version）走 fingerprint。两者分层：前者面向**玩家**做温柔托底，后者面向**开发者**做静默警报
- **字段集合静态列表**（compute_fingerprint 里的 `["letter_data", "time_calendar", "scene_manager"]`）必须与 root `@export` 字段同步 —— 由 godot-specialist 在 code review 卡（diff `class SaveData` 时 grep 该列表）

##### 2.4 saved_at_iso 与 save_uuid 用途澄清

| 字段 | 用途 | 不用于 |
|---|---|---|
| `saved_at_iso` | UI 展示：主菜单 [继续] 按钮下方副标"上次：2026-10-12 21:34"；Inspector 调试可读 | **不用于任何逻辑判断**（不比大小、不参与排序、不参与 fingerprint） |
| `save_uuid` | quarantine 时拼文件名（`quarantine/<uuid>_<reason>.res`）；崩溃日志 / 玩家反馈追踪 | **不用于 letter-data delivered_at_timestamp 同步**（那是 day index，不是 wall clock） |

- 两字段都是「**人能读、机器不读**」—— 跨时区 / 系统时钟回拨 / 玩家改本机时间都**不影响**游戏逻辑（letter-data L.3 用 day index 仲裁，不依赖 wall clock）

- **Pillar 联系**：
  - Pillar 5 —— 单一 root + 每个子系统一个 typed 槽 = 「家的记忆是一个整体，不是散乱的笔记」；schema_fingerprint 让"记忆"的边界清晰
  - Pillar 1 —— 双锚点版本协议让"游戏更新后存档读不出来"这种灾难场景变成"温柔询问玩家是否 quarantine"

- **示例 corner case**：
  - 程序员 A 给 letter-data 加了字段 `last_intensity` 但忘了把 letter-data 自己的 `LetterDataSaveData.VERSION` 推 +1 → save-load `version` 没变但 fingerprint 变了 → dev build 加载老档时弹黄 toast → A 看到 toast → 推 version + 写 migrator
  - 玩家从 v2 降级到 v1 游戏 → 加载时 `loaded.version=2 > CURRENT=1` → 拒绝 + UI："这份存档来自更新后的版本，是否安全移到 quarantine/ 保留？" + 两按钮 [移到 quarantine 并开始新游戏] / [取消]

- **下游读者怎么用**：
  - **stateful 系统 GDD 作者**：你的 sub-Resource 内部字段你全权决定；只对外承诺 `serialize() -> XxxSaveData` 返回一个 typed Resource 实例 + 自己维护 sub-Resource 的 `VERSION` 常量
  - **未来新系统接入**：照 2.1 占位注释加一行 `@export var <slug>: XxxSaveData`，推 root `CURRENT_VERSION` + 写 migrator + 更新 fingerprint 静态列表
  - **save 时机** / **save 失败行为** —— 在 Rule 3 / Rule 6 / Rule 7

#### Rule 3 — Save Trigger Contract（D7 LOWEST=999 priority listener + 帧序契约）

##### 3.1 唯一存档时机

**`SaveSystem.save_now()` 只在一个时机被调用：DayManager.day_ended 信号的 LOWEST=999 priority listener 内**。

```gdscript
# SaveSystem._ready() 注册（autoload 顺序在 DayManager 之后，见 Rule 1）
DayManager.register_priority_listener(
    "day_ended",
    DayManager.ListenerPriority.LOWEST,   # = 999，全项目最低
    Callable(self, "_on_day_ended_save")
)

func _on_day_ended_save(day_index: int) -> void:
    save_now()   # 立即返回 PENDING（乐观），真实结果由 save_completed 信号异步上报
    # save_completed(result: SaveResult) 在 _ready() 时已 connect 到 _on_save_completed
    # _on_save_completed 内 != OK / OK_FROM_BACKUP → _emit_save_failed_ui(result)
```

- **没有 manual save / quicksave / auto-save-on-interval**（D2 锁）
- **没有 day_started 时存档**、**没有场景切换时存档**、**没有 ESC menu 关闭时存档**、**没有 quit-to-desktop 时存档**
  - 设计理由：所有这些时机都属于「玩家正在做事的当下」，存档发生 = 暴露存档行为 = 破坏 Pillar 5「家在背后悄悄记得」的隐形契约
  - quit-to-desktop 不存：玩家中途 quit → 重启回到上一次 day_ended → 当日进度作废（节奏感 3 的工程约束）
- **唯一例外**：dev console `SaveSystem.save_now()` 直接调用（QA / 调试用，release build 中入口不暴露）

##### 3.2 day_ended 帧序契约（与 time-calendar Rule 8 协同）

`day_ended` 信号触发时，**同一帧内**按 priority 顺序调用所有 listener。SaveSystem 是 **LOWEST=999**，即最后一个执行：

| 帧序 step | priority | 监听方 | 任务 |
|---|---|---|---|
| 1 | HIGHEST=0 | letter-data | 推进 per_letter_state（expired / unreachable 转移） |
| 2 | NORMAL=100 | resident-profile / keepsake / weather / inner-monologue / journal-book（未来） | 自己的状态推进 |
| 3 | NORMAL=100 | UI 层 | 写日志 UI 关闭 / 屏幕开始 fade（与存档异步并行） |
| 4 | **LOWEST=999** | **SaveSystem** | **save_now()** —— 此刻所有上游已就位，状态稳定 |

> **ADR-0001 D-2 整帧总预算注脚**：HIGHEST=0 listeners P95 ≤ 1.0 ms / P99 ≤ 1.5 ms；NORMAL=100 listeners P95 ≤ 1.5 ms / P99 ≤ 2.0 ms；LOWEST=999 SaveSystem 沿用 Rule 7.1（P95 设计 3.65 ms / P99 硬上限 5.0 ms）；`_post_day_ended` 钩子 P95 ≤ 0.3 ms / P99 ≤ 0.5 ms。**整帧 P95 ≤ 6.45 ms 设计目标 / P99 ≤ 8.3 ms 硬上限**（与 time-calendar Rule 8 lag-spike 对齐）。BLOCKING 测试入口 `tests/perf/day_ended_frame_test.gd`（AC-7.7c）。

> **2026-05-16 cross-review v2 W-3 修订**：原 step 2 "scene-manager HIGHEST=0 标记 between_days 快照源" 已删除。scene-management `between_days` 快照走自身 state machine（scene-management Rule 4 / Rule 5 自治），不挂 day_ended priority bus。SceneManager 不在 day_ended priority listener 列表中。

- **设计理由**：SaveSystem 必须**最后**执行，否则可能把"上游还没推进完"的中间态写进档（例：letter-data 还没把 expired 信件转移到归档表就被序列化 → 玩家加载后看到信件状态错位）
- 与 time-calendar Rule 8 `ListenerPriority` enum（HIGHEST=0 / NORMAL=100 / LOWEST=999）完全对齐 —— 不引入新 priority 值
- **同 priority 的 listener 之间帧序未定义**（time-calendar Rule 8 锁定），但 LOWEST=999 在本项目目前只有 SaveSystem 一家，**实际帧序确定**

##### 3.3 主线程预算与玩家可感知契约

- `save_now()` **主线程同步阶段** ≤ **5.0 ms**（详细 budget 拆分见 Rule 7）—— serialize + root build + atomic rename 调用入口
- 后续 I/O（实际磁盘 write + fsync + rename 完成）走 **WorkerThreadPool fire-and-forget**（Rule 7）
- **玩家可感知合约**：玩家点击 [完成日志] → SaveSystem 同步阶段 5ms 内完成 → 下一帧 UI 立刻继续（屏幕 fade / 灯熄 / 屋子静音）→ 玩家**从不看到「正在保存…」进度条**（节奏感 2 的工程实现）
- **如果同步阶段超 5ms**（CI baseline 监控 + 20% 回归阈值，Rule 7）—— 视为性能回归，**不阻塞玩家**，但 CI 卡 PR

##### 3.4 save_now() 失败时的 day_ended 后续行为

`save_now()` 返回非 OK 的 SaveResult 时（详细 enum 见 Rule 7）：

| SaveResult | 玩家可见行为 | 后续 day_ended 流程 |
|---|---|---|
| `OK` | 无 UI | 继续 between_days fade-out / fade-in / 次日 pre_day |
| `FAIL_DISK_FULL` | 弹温柔 modal「磁盘空间不足，本日进度未存。建议清理后从主菜单 [继续]。」+ 按钮 [我去清理] / [继续游玩，下次再试] | 继续游玩 = 玩家可以再玩一天，下次 day_ended 重试；退出游戏 = 当日进度丢失（与"中途 quit"等价） |
| `FAIL_PERMISSION` | 弹温柔 modal「无法写入存档目录。请检查游戏权限。」+ [打开存档目录] / [继续游玩] | 同上 |
| `FAIL_UNKNOWN` | 弹温柔 modal + 引导玩家发送崩溃日志 | 同上 |
| `FAIL_VALIDATION` | dev build 红 toast（schema build 失败，编码 bug，永不上线 release）；release 不可能触发 | dev: log + 继续；release: 视为 FAIL_UNKNOWN |

> **G.1 上游 bug 静默契约**（Edge Case G.1 锁）：当 FAIL_VALIDATION 由「同帧 day_ended 重复 emit」+ 单实例守门触发时（即 _async_in_flight=true 命中），**release build silent ignore 不弹 modal**（上游 DayManager bug 不应惊扰玩家）；dev build 仍 push_warning + 红 toast。该分支判别由 SaveSystem 内部 `_last_validation_reason` 字段记录，handler 据此选择是否 emit UI。

- **核心契约**：**day_ended 流程从不被 save 失败阻塞** —— 玩家继续 between_days fade，下一日继续开始；存档失败只影响"这一日是否被记录"，不影响"明天还能不能继续玩"
- 旧档**绝不被覆盖**（D4 atomic write 保证 + D5 quarantine 兜底）—— 失败 = 旧档原封不动 = 玩家从主菜单 [继续] 总是回到上一次成功 day_ended

- **Pillar 联系**：
  - Pillar 1 —— save 失败不阻塞 day_ended 流程 = 玩家"今晚也能正常上床睡觉"，工程事故对玩家最多是次日早晨发现"原来昨晚那一天没存上"
  - Pillar 5 —— LOWEST=999 帧序锁 = "家是最后一个看完所有事情的人"，所有子系统都汇报完再让家把它们写进记忆

- **示例 corner case**：
  - 玩家 day_ended → letter-data 处理 5 封 expired 信件（HIGHEST=0）→ 各子系统推进（NORMAL=100）→ UI fade 开始（NORMAL=100，与存档并行）→ SaveSystem save_now()（LOWEST=999）→ 同步 4.2ms 完成 → WorkerThreadPool 异步 write 230ms 后落盘 → 玩家这 230ms 已在看 fade，无感知

- **下游读者怎么用**：
  - **DayManager**：保持 day_ended 总线行为，priority 顺序由 Rule 8 锁定；SaveSystem 是 LOWEST=999 的客户
  - **任何 stateful 系统**：所有"day 结束时的状态推进"必须在 HIGHEST=0 或 NORMAL=100 完成；**绝不能**注册到 LOWEST=999（与 SaveSystem 同 priority，帧序 undefined，可能在 SaveSystem 之后才推进，导致存档错位）
  - **letter-data**：当前 GDD 已在 HIGHEST=0，符合契约；**scene-management** 走自身 state machine（不挂 day_ended priority bus，见 Rule 3.2 W-3 锚点 L267）
  - **UI 层**：fade / 日志关闭 UI 等可以注册到 NORMAL=100 与 save 异步并行 —— save 走 WorkerThreadPool 不阻塞主线程

#### Rule 4 — Atomic Write Protocol（D4 锁 — .tmp 临时写 + rename 原子换名 + 失败回滚）

##### 4.1 设计理由：为什么需要 atomic write（原子写入）

「Atomic write（原子写入）」= 写文件操作要么**完全成功**、要么**完全没发生**，**绝不出现"半档"中间态**。

直接 `FileAccess.open("user://save/main.res", WRITE)` 的危险路径：

```
旧 main.res（完整）→ open WRITE 打开 → 文件被截断为 0 字节 → 写一半 → 进程崩溃 / 断电
                                                                  ↓
                                                       main.res 现在是损坏的半档
                                                       旧档已被覆盖、不可恢复
```

玩家可见后果：下次启动 → 主菜单 [继续] 亮（文件存在）→ 点进去崩溃 / 错位 → "我的存档丢了"。

→ **D4 锁定方案**：写 `main.res.tmp` 临时文件 → 完成后用 OS 级 `DirAccess.rename_absolute()` **原子换名**为 `main.res`。在 rename 那一瞬间之前，旧 `main.res` 始终完整存在；rename 是 OS 级 atomic（POSIX rename / Win32 MoveFileEx），要么成功（新档生效）要么失败（旧档原封不动）。

##### 4.2 写入流程（save_now() 主线程同步阶段 + WorkerThreadPool 异步阶段）

**signal 契约**：SaveSystem 持有 `signal save_completed(result: SaveResult)`，所有调用方（包括 day_ended listener）在 `_ready()` 时 connect 一次，异步结果通过该信号上报。`save_now()` 立即返回 `SaveResult.PENDING`（乐观），不阻塞主线程。

```gdscript
signal save_completed(result: SaveResult)   # 异步真实结果，全局唯一

# ──────── 主线程同步阶段（≤ 5.0 ms，Rule 7）────────
func save_now() -> SaveResult:
    # Step 1: serialize 所有 stateful 系统（调用 letter-data / time-calendar / scene-manager 各自的 serialize()）
    var root := SaveData.new()
    root.version = SaveData.CURRENT_VERSION
    root.saved_at_iso = Time.get_datetime_string_from_system(true)  # UTC
    root.save_uuid = _get_or_create_save_uuid()
    root.letter_data = LetterDataSystem.serialize()
    root.time_calendar = DayManager.serialize()
    root.scene_manager = SceneManager.serialize()
    root.schema_fingerprint = SaveData.compute_fingerprint(root)

    # Step 2: 派发到 WorkerThreadPool（fire-and-forget，主线程立即返回 PENDING）
    WorkerThreadPool.add_task(Callable(self, "_async_write_pipeline").bind(root))
    _last_save_result = SaveResult.PENDING
    return SaveResult.PENDING

# ──────── 异步阶段（WorkerThreadPool 内，不阻塞主线程）────────
func _async_write_pipeline(root: SaveData) -> void:
    # Step 3: 写 main.res.tmp
    var tmp_path := "user://save/main.res.tmp"
    var final_path := "user://save/main.res"
    var write_err := ResourceSaver.save(root, tmp_path, ResourceSaver.FLAG_COMPRESS)
    if write_err != OK:
        _async_post_result(_classify_write_error(write_err))   # FAIL_DISK_FULL / FAIL_PERMISSION / ...
        return

    # Step 4: rotate backups (Rule 5 详 spec) —— main.res 现在还是旧档
    _rotate_backups_from_current_main()

    # Step 5: atomic rename — main.res.tmp → main.res
    var dir := DirAccess.open("user://save/")
    var rename_err := dir.rename_absolute(
        ProjectSettings.globalize_path(tmp_path),
        ProjectSettings.globalize_path(final_path)
    )
    if rename_err != OK:
        # rename 失败 = 旧 main.res 仍完整，新 .tmp 残留（下次启动 Rule 1 step 2 清理）
        _async_post_result(SaveResult.FAIL_UNKNOWN)
        return

    # Step 6: 全部成功，上报 OK
    _async_post_result(SaveResult.OK)

# _async_post_result() 内部 call_deferred 把 emit signal 送回主线程
func _async_post_result(result: SaveResult) -> void:
    _last_save_result = result
    call_deferred("emit_signal", "save_completed", result)
```

- `SaveResult.PENDING` = 7 个 enum 值之一（Rule 7 正式定义为 0..6 中的一项）
- 调用方约定：监听 `save_completed` 信号而**不**判断 `save_now()` 返回值（PENDING 不携带真实成败信息）

##### 4.3 失败矩阵 — 每一步崩溃都不破坏旧档

| 崩溃 / 失败点 | 文件系统状态 | 玩家可见 | 下次启动恢复路径 |
|---|---|---|---|
| Step 1 serialize 抛异常 | 旧 `main.res` 完整 / 无 `.tmp` | dev: 红 toast；release: FAIL_UNKNOWN modal | 直接读旧 `main.res` |
| Step 3 写 .tmp 失败（磁盘满） | 旧 `main.res` 完整 / `.tmp` 不完整或不存在 | FAIL_DISK_FULL modal | Rule 1 启动期扫 `.tmp` 残留 → 删除；读旧 `main.res` |
| Step 3 写 .tmp 中途断电 | 旧 `main.res` 完整 / `.tmp` 半档 | 无（玩家断电了） | Rule 1 启动期扫 `.tmp` → 删除；读旧 `main.res` |
| Step 4 backup rotate 失败 | 旧 `main.res` 完整 / `.tmp` 完整 / backup 链可能错乱 | dev toast（backup 链异常）；release 静默继续 rename | rename 成功后下次启动 Rule 1 step 3 自愈超额 backup |
| Step 5 rename 之前断电 | 旧 `main.res` 完整 / `.tmp` 完整 | 无 | 启动期清 `.tmp`（保守策略，不复用 .tmp） |
| Step 5 rename 失败 | 旧 `main.res` 完整 / `.tmp` 完整 | FAIL_UNKNOWN modal | 同上 |
| Step 5 rename 成功后崩溃 | 新 `main.res` 完整 / 无 `.tmp` | OK 已上报 | 直接读新 `main.res` |

- **不变量（Invariant）**：**任何时刻 `user://save/main.res` 要么不存在、要么是某一个完整成功的存档**。从不出现"半档 main.res"
- **保守 .tmp 处理**：即使 `.tmp` 看起来完整（rename 之前断电的情形），启动期也**直接删除**而非"尝试用它做 rename"——理由：Rule 1 启动期无法判断 .tmp 是否真完整（未做内容校验），保守删除 = 玩家最多损失今天一天，不冒险加载半档

##### 4.4 跨平台 rename atomicity 备注

- **Windows (NTFS)**：`MoveFileEx` with `MOVEFILE_REPLACE_EXISTING` 是 atomic（Win32 doc 保证）
- **Linux (ext4/btrfs/xfs)**：POSIX `rename(2)` 是 atomic（POSIX.1-2008 保证）
- **macOS (APFS/HFS+)**：POSIX `rename(2)` 是 atomic
- **Steam Cloud sync 介入**：D8 锁定 Steam Cloud 推迟到 Target tier，本 MVP 不处理；未来引入时需评估 cloud sync 是否打破 atomicity（已写入 Open Questions 跨锁）
- **网络盘 / 同步盘（Dropbox / OneDrive）**：玩家自行映射 `user://` 到同步盘的极端情况 —— Godot `user://` 默认在 `%APPDATA%/Godot/app_userdata/<project>/`（Windows）或 `~/.local/share/godot/app_userdata/<project>/`（Linux），玩家手动改路径是 unsupported corner case，不在 MVP 兜底范围

##### 4.5 与 Rule 1 启动期自检的呼应

- Rule 1 step 2「扫 `.tmp` 残留 → 直接删除」是本 Rule 4 atomic write 协议的**配套清理**
- 二者绑定：本 Rule 改 atomic write 步骤 = 必须同步检查 Rule 1 step 2 的清理策略是否仍正确（schema-break 等价物）

- **Pillar 联系**：
  - Pillar 1（温柔接住失败）—— atomic write 是"任何工程事故都不让玩家面对进度丢失"的核心实现；不变量保证了"温柔"是 OS 级硬契约，不是希望
  - Pillar 5（家会记住）—— 旧档永不被覆盖之前新档先完整 = "家不会先忘了昨天再记今天"

- **示例 corner case**：
  - 玩家 day_ended 触发 save_now() → 同步阶段 4.1ms 完成 → 主线程返回继续 fade → 后台 WorkerThreadPool 写 `.tmp` 写到一半（玩家此时已在看 fade 动画）→ 用户拔电源 → 重启 → SaveSystem `_ready()` 扫到 `main.res.tmp` 残留 → 删除 → 旧 `main.res` 完整 → 主菜单 [继续] 亮 → 玩家进入「昨天的昨天」，少了今天清晨那一小段（节奏感 3）

- **下游读者怎么用**：
  - **任何 stateful 系统**：你不用关心 atomic write —— 只管 `serialize() -> XxxSaveData` 返回 typed Resource；写盘 / rename / 回滚由 SaveSystem 全权负责
  - **QA / 测试**：模拟 atomic write 失败的标准方法 = 在 dev console 让 SaveSystem inject 失败注入（`SaveSystem.debug_inject_fail(SaveResult.FAIL_DISK_FULL)`），验证旧档完整 + UI 文案正确（见 AC 簇）
  - **错误恢复 UI（D5 详 spec 在 Rule 6）**：所有 atomic write 失败统一走 Rule 3.4 的 SaveResult 表 UI，不引入新 UI 路径

#### Rule 5 — Backup Rotation（D6 锁 — N=3 滚动备份 + I/O 顺序契约）

##### 5.1 Backup 命名 + 语义

`user://save/` 下永久最多存在 **4 个有效存档文件**：

| 文件名 | 语义 | 写入时刻 |
|---|---|---|
| `main.res` | 当前 day N（最新成功 save 的快照） | 每次 save_now() |
| `backup_001.res` | N-1 day（上一次成功 save 的快照） | 每次 save_now() 内 rotate |
| `backup_002.res` | N-2 day | 同上 |
| `backup_003.res` | N-3 day | 同上 |

- 文件总数硬上限 **4 个**（main + 3 backup）；磁盘占用 ≤ 1 MB（典型档 ~80 KB × 4 + 元数据）
- **backup 用于 D5 分层错误恢复**：format corrupt main → 自动回滚到 backup_001（玩家失 1 day）；backup_001 也 corrupt → 玩家选 backup_002（失 2 day）；以此类推
- backup 文件**结构与 main.res 完全相同**（都是 SaveData typed Resource），可以直接被 ResourceLoader 加载、被 letter-data / time-calendar / scene-manager deserialize

##### 5.2 Rotation 流程（save_now() Step 4 详 spec）

Rule 4 Step 4 调用的 `_rotate_backups_from_current_main()` 内部执行：

```gdscript
func _rotate_backups_from_current_main() -> void:
    # 时序前提：此刻 main.res 仍是旧档（Step 5 rename 还没发生）
    var dir := DirAccess.open("user://save/")
    # 注意：以下 5 步必须按倒序执行，否则 _002 会被 _003 覆盖丢失
    # Step 4a: backup_003 直接删除（如存在）— 这是要被淘汰的 N-4
    if dir.file_exists("backup_003.res"):
        dir.remove("backup_003.res")
    # Step 4b: backup_002 → backup_003
    if dir.file_exists("backup_002.res"):
        dir.rename("backup_002.res", "backup_003.res")
    # Step 4c: backup_001 → backup_002
    if dir.file_exists("backup_001.res"):
        dir.rename("backup_001.res", "backup_002.res")
    # Step 4d: main.res → backup_001  （旧 main 降级为 N-1 备份）
    if dir.file_exists("main.res"):
        dir.rename("main.res", "backup_001.res")
    # 此时 user://save/ 下：backup_001/002/003 + main.res.tmp，main.res 暂不存在
    # 接下来 Step 5 会 rename main.res.tmp → main.res 完成切换
```

- **关键时序**：rotation 在 `.tmp` 写入完成后、`.tmp → main.res` rename 之前 —— 保证旧 main.res（仍是上一次成功 save）被降级为 backup_001 而**不是直接被新档覆盖**
- 倒序执行（003 先删 → 002 升 003 → 001 升 002 → main 升 001）避免链中覆盖丢失
- 整个 rotation 全部走 OS 级 `rename`，**不复制文件内容** —— I/O 极快（4 次 metadata-only rename，<1ms 总计）

##### 5.3 Rotation 失败的容错策略

- **任何 rename 失败不抛异常、不中断流程**：每步用 `if dir.file_exists()` 守卫 + 失败仅 log（不上报 SaveResult，不阻塞 main.res 写入）
- **设计理由**：backup 是兜底的兜底。即使 backup 链一时错乱（比如 backup_002 不存在但 backup_003 存在），**新 main.res 仍能成功写入** = 玩家当前进度仍被保护。下一次启动 Rule 1 step 3「扫超额 backup」会自愈：超过 3 个 backup 时按 mtime 最旧的删
- **failure 场景示例**：
  - 玩家手动删了 backup_002.res（好奇心驱使）→ 下次 save → Step 4c 守卫跳过（file_exists=false）→ Step 4d 仍正常把 main → backup_001 → 写新 main → 结果：backup_001 是 N-1，backup_002 不存在，backup_003 是 N-3。**链有空洞，但每个文件仍可独立加载**
- D5 错误恢复（Rule 6）从 backup 加载时按 `001 → 002 → 003` 顺序尝试，空洞自动跳过

##### 5.4 Bootstrap 期（前 3 天）的 backup 链状态

| Day | 当前 save 后状态 |
|---|---|
| Day 1 完成 day_ended | main.res（D1） + 无 backup |
| Day 2 完成 day_ended | main.res（D2） + backup_001=D1 |
| Day 3 完成 day_ended | main.res（D3） + backup_001=D2 + backup_002=D1 |
| Day 4 完成 day_ended | main.res（D4） + backup_001=D3 + backup_002=D2 + backup_003=D1 |
| Day 5+ 完成 day_ended | main + 3 个 backup（始终为 N-1/N-2/N-3） |

- Bootstrap 期 backup 链不完整是**正常状态**，不报错、不警告
- Rule 6 错误恢复在 Day 2 时若 main 损坏只能回 backup_001（D1）—— 单 backup 即最大兜底深度

##### 5.5 Backup 不参与的事项

- **不参与 Steam Cloud sync**（D8 锁，未来扩展时单独评估是否同步 backup_*.res）
- **不参与 schema_fingerprint 计算**（fingerprint 仅算 main.res 一次性）
- **不被玩家可见 UI 直接列举** —— 玩家在主菜单看到的只有 [继续]（指向 main.res），backup 是工程兜底，**对玩家透明**（Pillar 5：玩家无须知道家用什么方式记得，只感受到家记得）
- **不在 day_started / 场景切换 / 任何其他时机被读取** —— backup 只在 Rule 6 错误恢复路径被访问

- **Pillar 联系**：
  - Pillar 1 —— N=3 滚动 = "温柔的三重网"：连续 3 天 main.res 全部损坏才会真正丢档（极小概率），玩家从不感知这层兜底
  - Pillar 5 —— backup 对玩家透明 + 文件名工程化 = "家用自己的方式记得，不让你看见它的笔记本"

- **示例 corner case**：
  - 玩家 Day 10 main.res 因磁盘坏道损坏 → 主菜单 [继续] 点击 → Rule 6 检测 format error → 自动回 backup_001（Day 9 状态）→ UI 温柔通知「已回到 day=9」→ 玩家失去 day 10 的进度（节奏感 3）
  - 玩家手贱删了 user://save/ 里的 backup_002 → 下次 save 正常 rotate（Step 4c 跳过空洞）→ Day N+1 时 backup_002 重新被 backup_001 升上来 = 链自愈

- **下游读者怎么用**：
  - **任何 stateful 系统**：不需要关心 backup 存在；backup 内的 typed Resource 与 main.res 同 schema 同 version 同 deserialize 路径
  - **D5 错误恢复（Rule 6）**：按 001 → 002 → 003 顺序尝试加载，遇到 file_exists=false 跳过、遇到 deserialize 失败跳过、全失败走 quarantine
  - **QA**：测试 backup 兜底的标准方法 = day_ended 后直接 dev console 把 main.res 删掉，重启验证回滚到 backup_001
  - **Steam Cloud（未来）**：评估时需考虑 backup_*.res 是否需同步；建议**只同步 main.res**（backup 是本机兜底，云端冲突时简化）—— 留 Open Question

#### Rule 6 — Layered Error Recovery（D5 锁 — 4 种损坏类型分层处置 + quarantine 旧档保留）

##### 6.1 4 种损坏类型与 4 种处置策略

「损坏（corruption）」= load_latest() 加载 `user://save/main.res` 时遇到的任何非"完整成功 deserialize"路径。按严重程度从轻到重分为 4 类：

| 损坏类型 | 触发条件 | 处置策略 | 玩家可见 |
|---|---|---|---|
| **format corruption（格式损坏）** | `ResourceLoader.load()` 直接失败 / sub-Resource 类型断言失败 / typed array 类型错位 | **自动回滚 backup**：按 backup_001 → 002 → 003 顺序尝试，第一个成功的即用；全失败 → 走 quarantine | 自动回滚成功：温柔 toast「已回到第 N 天那一页」；全失败：modal 选 quarantine |
| **version too new（存档比游戏新）** | `loaded.version > CURRENT_VERSION` | **拒绝加载 + 玩家选**：[移到 quarantine 并开始新游戏] / [取消（不加载，回主菜单）] | 弹 modal："这份存档来自更新后的游戏版本。要把它移到一边，开新的吗？" |
| **version too old（存档比游戏老）** | `loaded.version < MIN_SUPPORTED_VERSION` | **拒绝加载 + 玩家选**：[移到 quarantine 并开始新游戏] / [取消] | 弹 modal："这份存档来自较早的版本，无法读出。要把它移到一边，开新的吗？" |
| **orphan overflow（孤儿引用超阈值）** | letter-data / scene-manager 解析时发现 ≥ Threshold 个孤儿引用（refers 已删除的 letter_id / location_id） | **玩家选**：[尝试加载 + 隔离孤儿] / [移到 quarantine 并开始新游戏] | 弹 modal："这份存档引用了一些不存在的内容，可能游戏文件被修改过。要尝试读取吗？" |

- **Threshold** = `orphan_overflow_threshold` Tuning Knob（默认 5，详 Tuning Knobs 节）—— 少量孤儿（< 5）自动隔离不打扰玩家；超阈值触发玩家询问

##### 6.2 LoadResult / QuarantineReason enum

```gdscript
enum LoadResult {
    OK,                          # 直接成功，main.res 完整
    OK_FROM_BACKUP,              # main.res 损坏，从 backup_NNN 成功恢复
    OK_WITH_MIGRATION,           # version < CURRENT，链式 migrator 升级成功
    OK_WITH_ORPHAN_QUARANTINE,   # 少量孤儿（< Threshold），自动隔离继续加载
    PENDING_PLAYER_CHOICE,       # version mismatch / orphan overflow，等玩家点 modal
    FAIL_NO_SAVE,                # main.res 与所有 backup 都不存在（首次游戏）
    FAIL_ALL_BACKUPS_CORRUPT,    # main.res + 全 backup 都损坏 / 旧版本，无任何可加载档
}

enum QuarantineReason {
    NEW_GAME_OVERWRITE,          # D2 玩家点 [新游戏] 二次确认通过
    VERSION_TOO_NEW,
    VERSION_TOO_OLD,
    ORPHAN_OVERFLOW_REJECTED,    # 玩家在 orphan 询问中选 quarantine
    ALL_BACKUPS_CORRUPT,         # 自动 quarantine（所有档损坏 = 走最后兜底）
    MANUAL_DEV,                  # dev console 触发
}
```

##### 6.3 load_latest() 流程（伪代码）

```gdscript
func load_latest() -> LoadResult:
    # 路径 1：main.res 优先尝试
    if FileAccess.file_exists("user://save/main.res"):
        var main_result := _try_load_path("user://save/main.res")
        match main_result.outcome:
            VALID_AT_VERSION:
                _apply_to_all_systems(main_result.root)
                return LoadResult.OK
            VALID_NEEDS_MIGRATION:
                var migrated := _run_migrators(main_result.root)
                _apply_to_all_systems(migrated)
                return LoadResult.OK_WITH_MIGRATION
            VERSION_TOO_NEW:
                _emit_player_choice_modal(QuarantineReason.VERSION_TOO_NEW)
                return LoadResult.PENDING_PLAYER_CHOICE
            VERSION_TOO_OLD:
                _emit_player_choice_modal(QuarantineReason.VERSION_TOO_OLD)
                return LoadResult.PENDING_PLAYER_CHOICE
            FORMAT_CORRUPT:
                pass   # 落到路径 2：尝试 backup

    # 路径 2：按 001 → 002 → 003 尝试 backup（只在 format corrupt / main 不存在时进入）
    for n in [1, 2, 3]:
        var path := "user://save/backup_%03d.res" % n
        if not FileAccess.file_exists(path): continue
        var bk_result := _try_load_path(path)
        if bk_result.outcome == VALID_AT_VERSION:
            _apply_to_all_systems(bk_result.root)
            _emit_recovery_toast(n)   # 「已回到第 N-? 天那一页」
            return LoadResult.OK_FROM_BACKUP
        if bk_result.outcome == VALID_NEEDS_MIGRATION:
            var migrated := _run_migrators(bk_result.root)
            _apply_to_all_systems(migrated)
            _emit_recovery_toast(n)
            return LoadResult.OK_FROM_BACKUP   # 仍标记 from backup（玩家失天数）

    # 路径 3：main + 全 backup 都不可用
    if not _any_save_file_existed():
        return LoadResult.FAIL_NO_SAVE   # 首次游戏，正常路径
    # 否则：曾经有档但全损坏 → 走 quarantine 兜底
    quarantine_current_save(QuarantineReason.ALL_BACKUPS_CORRUPT)
    return LoadResult.FAIL_ALL_BACKUPS_CORRUPT
```

- **orphan overflow 检测时机**：在 `_apply_to_all_systems()` 调用各子系统 `deserialize()` 时，由 letter-data / scene-manager 自行返回孤儿计数，SaveSystem 聚合 → 超 Threshold 时回退到玩家选 modal（具体协议下移到 letter-data Rule TBD + scene-management Rule 6 的 LocationID DEPRECATED 协议；本 Rule 只锁聚合 + 触发 modal 行为）

##### 6.4 Quarantine 协议（旧档绝不静默覆盖）

`quarantine_current_save(reason)` 行为（Rule 1 公开 API）：

1. 在 `user://save/quarantine/` 下创建文件名 `<saved_at_iso_safe>_<save_uuid_short>_<reason>_seq<NN>.res`（其中 `save_uuid_short` = save_uuid 前 6 字符；`NN` = 2 位补零递增序号，由 `_next_seq()` 扫目录决定，见 F6）（例：`20261012T213400Z_a8f3b2_VERSION_TOO_NEW_seq01.res`）。**理由**：F6 锁 — 防同秒 / 同 uuid / 同 reason 文件名碰撞导致旧 quarantine 档被覆盖（D5 不变量）
2. 把 `main.res` 通过 `DirAccess.rename()` 移过去（**rename 不复制**，原子操作，零数据丢失风险）
3. 不动 backup_*.res（backup 留在原处，下次 [继续] 仍可能用上）
4. 返回新路径字符串供日志 / 玩家反馈使用

- **quarantine 目录无上限自动清理**（MVP 范围）：玩家手动删 / 或未来 Tuning Knob `quarantine_retention_days` 控制；默认永久保留
- **设计理由**：旧档保留是 Pillar 1 的核心承诺 —— "家不会先丢掉旧的再放新的"；玩家事后翻 `quarantine/` 目录能看见所有被替换的存档，像家里没扔的旧信封
- **quarantine 文件不被 load_latest() 路径触达** —— 是单向流出，永不被自动读回（避免误恢复已废弃版本）

##### 6.5 玩家可见 UI 文案合约

| 场景 | UI 类型 | 文案 | 按钮 |
|---|---|---|---|
| OK_FROM_BACKUP（自动恢复成功） | 温柔 toast（屋内淡入 2s 后消失） | "已回到第 N 天那一页。" | 无（自动消失） |
| OK_WITH_ORPHAN_QUARANTINE | dev: 蓝 toast；release: 无 | dev: "已隔离 K 个失效引用" | 无 |
| PENDING_PLAYER_CHOICE（version too new） | modal（屋内深色蒙层） | "这份存档来自更新后的游戏版本。要把它移到一边，开新的吗？" | [移到一边，新开始] / [取消] |
| PENDING_PLAYER_CHOICE（version too old） | modal | "这份存档来自较早的版本，无法读出。要把它移到一边，开新的吗？" | [移到一边，新开始] / [取消] |
| PENDING_PLAYER_CHOICE（orphan overflow） | modal | "这份存档引用了一些不存在的内容，可能游戏文件被修改过。要尝试读取吗？" | [尝试读取，隔离失效] / [移到一边，新开始] |
| FAIL_ALL_BACKUPS_CORRUPT | modal（极少触发） | "我没能从这份存档里读到任何完整的东西。它被小心收起来了。" | [开始新游戏] |
| FAIL_NO_SAVE（首次游戏） | 无（主菜单 [继续] 灰不可点） | — | — |

- 文案细节由 narrative-director 在 UI Requirements 节最终签字；本 Rule 给契约 + 临时占位文案
- **绝不出现的词**：error / 错误 / failed / corrupt / 损坏 / lost / 丢失（Pillar 1 的"温柔"语言契约）

- **Pillar 联系**：
  - Pillar 1 —— 4 类损坏 4 种处置 = 「工程事故对玩家的表面" 损坏"全部转写成自然语言里的"回到那一页 / 移到一边 / 开新的"」
  - Pillar 5 —— quarantine 旧档保留 = 「家从不丢东西，旧的会留着」；玩家可以事后翻看（甚至发反馈时附上 quarantine 文件）

- **示例 corner case**：
  - 玩家 Day 8 main.res 损坏（磁盘坏道）+ backup_001 也损坏（同坏道）+ backup_002 OK（Day 6）→ 自动回滚到 Day 6 → toast「已回到第 6 天那一页。」→ 玩家失 2 天进度
  - 玩家从 dev branch (version=2) 切回 stable branch (version=1) → 加载 → version too new → modal 询问 → 玩家点 [移到一边，新开始] → main.res 移到 `quarantine/20261012T213400Z_xxx_VERSION_TOO_NEW.res` → 主菜单回到 [新游戏] 单选状态
  - 玩家手动删了游戏目录的某封信 `.tres`（mod 实验）→ 加载时 letter-data 报 1 个孤儿 → 阈值 5 未达 → 自动隔离 → 玩家无感知（仅 dev toast）

- **下游读者怎么用**：
  - **letter-data / scene-manager**：在 `deserialize()` 返回值里携带 `orphan_count: int` 让 SaveSystem 做阈值判断；具体孤儿语义在各自 GDD 定义
  - **主菜单 UI 层**：监听 `SaveSystem.load_completed(result: LoadResult)` 信号；PENDING_PLAYER_CHOICE 时显示对应 modal，按钮回调调 `SaveSystem.quarantine_current_save(reason)`
  - **migrator 函数**：每个版本升级写 `_migrate_v1_to_v2(root) -> SaveData` 等链式函数，SaveSystem 自动按 version 顺序串调用（具体在 Rule 6.x 补充节 OR 留到实际 v2 时 ADR；当前 MVP version=1，无 migrator）
  - **未来 cloud sync**：quarantine 不同步（本机兜底语义）；冲突解决留 Open Question

#### Rule 7 — Async Boundary & Perf Budget（D7 锁 — 主线程 ≤5ms + WorkerThreadPool I/O + SaveResult 6 值 + CI 回归阈值）

##### 7.1 异步边界（async boundary）契约

**「异步边界」= 哪些工作必须在主线程，哪些可以下放到工作线程。** 划分原则：触碰**游戏对象状态**（serialize、读 SceneTree、读 stateful 系统状态）的工作必须主线程；只触碰**字节流 / 磁盘 / 文件系统**的工作可以工作线程。

| 阶段 | 线程 | 内容 | 预算 |
|---|---|---|---|
| **A. Serialize 上游状态** | **主线程** | 调 LetterDataSystem.serialize() / DayManager.serialize() / SceneManager.serialize() + Feature tier 系统 serialize() | ≤ 4.0 ms（ADR-0001 分层预算容纳：Foundation 3 × 0.7 + Feature 6 × 0.3 = 3.9 ms） |
| **B. Build root SaveData** | **主线程** | new SaveData + 装配 sub-Resource 槽 + 计算 schema_fingerprint + 填 saved_at_iso / save_uuid | ≤ 1.5 ms |
| **C. WorkerThreadPool 派发** | 主线程 | `WorkerThreadPool.add_task()` 入队 root 引用 | ≤ 0.1 ms |
| **D. 写 main.res.tmp** | **工作线程** | ResourceSaver.save(root, tmp_path, FLAG_COMPRESS) | I/O bound（典型 50-200ms，不在主线程预算） |
| **E. Backup rotation** | **工作线程** | 4 次 DirAccess.rename | < 1 ms（OS metadata only） |
| **F. Atomic rename .tmp → main** | **工作线程** | DirAccess.rename_absolute | < 1 ms |
| **G. Post result（emit signal）** | 主线程 | call_deferred("emit_signal", "save_completed", result) | ≤ 0.05 ms |

- **主线程总预算（A + B + C + G）** = **4.0 + 1.5 + 0.1 + 0.05 = 5.65 ms 设计上限 / 5.0 ms 硬上限**（ADR-0001 容量校核：实际 3.9 + 1.5 + 0.1 + 0.05 = 5.55 ms，仍偶可超 5.0 ms 时需触发 R-4 superseding ADR）
- **5.0 ms 硬上限的理由**：60 FPS 帧预算 16.6 ms，与 time-calendar Rule 8 「lag-spike < 8.3 ms 半帧」契约协同；save 阶段 ≤5ms 后仍有 11 ms 给 fade / UI / 其他帧任务
- **day_ended 整帧总预算**：HIGHEST + NORMAL + SaveSystem + `_post_day_ended` 合计 P95 ≤ 6.45 ms / P99 ≤ 8.3 ms（与 time-calendar Rule 8 lag-spike 对齐，详见 ADR-0001 D-2）

##### 7.2 SaveResult enum（6 值正式定义）

```gdscript
enum SaveResult {
    PENDING,            # = 0  save_now() 已派发，异步结果未到（Rule 4 协议）
    OK,                 # = 1  完整成功（atomic rename 完成）
    FAIL_DISK_FULL,     # = 2  ResourceSaver / rename 返回磁盘满
    FAIL_PERMISSION,    # = 3  权限拒绝写入 user://save/
    FAIL_VALIDATION,    # = 4  serialize 阶段任一上游 deserialize 失败 / schema build 异常（dev 期 bug，release 不可触发）
    FAIL_UNKNOWN,       # = 5  其他 OS / FS 异常
}
```

- D7 原描述「SaveResult 6 值」**正确**；本节澄清: 6 值 = `PENDING / OK / FAIL_DISK_FULL / FAIL_PERMISSION / FAIL_VALIDATION / FAIL_UNKNOWN`
- **OK_FROM_BACKUP 属 LoadResult 域**（Rule 6.2 已含），不在 SaveResult 内；Rule 3.4 失败表对应行已删
- 与 Rule 3.4 失败 UI 表对齐：6 值对应 6 行 UI 行为

##### 7.3 CI Baseline + 20% 回归阈值

```text
tests/perf/save_baseline.json (CI 持续更新)
{
  "save_main_thread_p50_ms": 2.3,
  "save_main_thread_p95_ms": 3.7,
  "save_main_thread_p99_ms": 4.5,
  "serialize_phase_p95_ms": 1.4,
  "build_phase_p95_ms": 1.1,
  "async_total_p95_ms": 180,
  "measured_godot_version": "4.6.stable",
  "measured_at": "2026-05-XX"
}
```

- **回归阈值**：任何 PR 让 P95（95 百分位 —— 100 次测量中第 95 位的数值）相对 baseline 上升 > 20% → **CI 卡 PR**（与 time-calendar Rule 8 § Perf Budget 同款契约）
- **测量方法**：`tests/perf/save_perf_test.gd` 执行 100 次 save_now() 同步阶段（serialize + build + 派发）+ 记录每次主线程耗时 → 排序取 P50/P95/P99 → 与 baseline.json 比对
- **测量数据集**：fixture 模拟 Day 30（中等深度存档）—— letter-data 100 封信 + scene-manager 1 location + time-calendar 1 season 状态
- **baseline 更新流程**：性能优化 PR 可主动降低 baseline（带 reviewer ok）；新功能 PR 若 P95 上升 > 20% 必须证明合理 + 走 ADR 签字才能 bump baseline
- **lag-spike 半帧契约**：单次 save P99 < 8.3 ms（time-calendar Rule 8 锁的半帧值），超过即视为 spike → CI 卡

##### 7.4 WorkerThreadPool 使用细节

- `WorkerThreadPool` = Godot 4 内置的工作线程池 autoload（无需自建 Thread），生命周期等于进程
- **任务派发方式**：`WorkerThreadPool.add_task(callable, high_priority := false, description := "save_main_res")` —— 单任务，无需 await
- **不使用 `add_group_task`** —— save 是单任务，不切分 chunk
- **线程内禁用的 Godot API**：禁触 SceneTree / Node / Viewport / Input（线程不安全）；只允许调 ResourceSaver / DirAccess / FileAccess / Time（线程安全 API 集合）
- **线程异常处理**：任务函数内 try/except 包裹所有 I/O，未捕获异常等价 FAIL_UNKNOWN 上报；不允许线程崩溃静默
- **fire-and-forget 语义**：派发后主线程不持有任务句柄、不 await、不 cancel；任务进度对主线程不可见，唯一通信 = `call_deferred("emit_signal", "save_completed", result)`

##### 7.5 Save 过程中的并发约束

- **单 save_now() 实例**：DayManager.day_ended 只能 emit 一次/帧（time-calendar Rule 5 锁），不存在并发 save_now() 调用
- **save 期间 load_latest() 不可调用**：玩家不可能在 day_ended → 下一日 pre_day 之间打开主菜单点 [继续]（中间无入口）；dev console 触发的并发由开发者自负
- **如有并发**（dev console 强压）：第二个 save_now() 直接返回 `SaveResult.FAIL_VALIDATION`（不入队、不打断进行中的任务）—— 由 SaveSystem 内部 `_is_async_in_flight: bool` 标志位守卫

- **Pillar 联系**：
  - Pillar 1（温柔接住失败）—— 主线程 5ms + 异步 I/O = 玩家 60 FPS 不掉帧，看 fade 看得舒服；CI 回归阈值保证这条契约不腐化
  - Pillar 5（家会记住）—— async 边界让"家记的过程"完全隐形，玩家从不看见"正在保存..."进度条（节奏感 2 的工程实现）

- **示例 corner case**：
  - Day 30 玩家 day_ended → save_now() 主线程 4.2ms（serialize 2.1 + build 1.5 + 派发 0.1 + 信号 0.0）→ 主线程返回 → fade 开始 → 工作线程 165ms 后 atomic rename 完成 → emit save_completed(OK) → 主线程 _on_save_completed handler 仅写 `_last_save_result = OK`，无 UI（OK 静默）
  - dev 试图在工作线程内调 `get_tree().reload_current_scene()` → 线程崩溃 / SceneTree 异常 → CI 静态检查应拦截（grep `get_tree\(\)` in `_async_*`）—— 该 lint 是 godot-specialist code review 项

- **下游读者怎么用**：
  - **Foundation tier 系统**（letter-data / time-calendar / scene-management，ADR-0001 D-1 锁）：`serialize()` 必须主线程同步、且 P95 ≤ 0.7 ms（**Foundation tier 资格封闭，不再新增**）
  - **Feature tier 系统**（resident-profile / weather / inner-monologue / journal-book / keepsake / 未来同类，ADR-0001 D-1）：`serialize()` 必须主线程同步、且 P95 ≤ 0.3 ms（单系统硬契约，不允许借支）
  - **letter-data serialize() P95** 当前需满足 ≤ 0.7 ms（letter-data § Save / Load Serialization 性能 AC 待加，本 GDD 跨锁）
  - **CI 集成**：`tests/perf/save_perf_test.gd` 由 godot-gdscript-specialist 编写，run on every PR；baseline.json 进 git；样本量 ≥ 200，记录 P50/P95/P99 + stddev，回归门槛使用 P95 + 2σ（ADR-0001 R-2 — Windows QPC 抖动补偿）
  - **新增**：`tests/perf/day_ended_frame_test.gd` 测整帧 P99 ≤ 8.3 ms（ADR-0001 D-2 + V-3）
  - **未来新系统接入 SaveData root**：必须申报 tier 归属（默认 Feature），加 BLOCKING perf AC，附 `tests/perf/<system>_serialize_test.gd`，更新 baseline.json；Foundation tier 升级需走新 ADR（ADR-0001 D-3 接入门槛）

#### Rule 8 — Hot Reload & Dev Channel（D8 锁 — 资源热重载 / 存档冷 + dev_dump.tres 调试副本 + dev-only API）

##### 8.1 边界定义：哪些热重载、哪些冷

「热重载（hot reload）」= 编辑器修改文件后**不重启游戏**就让运行中的游戏看到新内容。「冷重载」= 必须重启进程或重新加载存档才能看到新内容。

| 资产 / 数据 | 类型 | 热 / 冷 | 理由 |
|---|---|---|---|
| `letters/*.tres`（信件 Letter Resource） | 资源 | **热** | 内容编辑 / 调字段 / 调 UI 演示常态，dev 体验关键 |
| `scenes/*.tscn`（场景） | 资源 | **热** | art / level 调整快速预览 |
| `entities.yaml`（受控字典 registry） | 资源 | **热**（dev only） | 字典扩展期高频改动 |
| 主题 / shader / 字体 | 资源 | **热** | 视觉 polish 期高频改动 |
| `user://save/main.res`（玩家存档） | **存档** | **冷** | 存档是玩家进度，热重载 = 状态被替换 = 玩家看到"莫名其妙的回退" |
| `user://save/backup_*.res` | 存档 | **冷** | 同上 |
| `user://save/dev_dump.tres`（调试副本） | 存档**镜像**（非主存档） | **可读不可写** | dev 期 Inspector 可视化用，不参与游戏逻辑 |

- **核心边界**：资源（设计期内容）热 / 存档（玩家状态）冷
- **设计理由**：热重载存档会让 dev 期意外引入"看见过的状态突然变了"，破坏 stateful 系统的 invariant（letter-data delivered_at_timestamp 的稳定性 / time-calendar is_residual 的单调性）；冷重载 = dev 改完手动 `SaveSystem.load_latest()` 或重启游戏，可控

##### 8.2 dev_dump.tres 调试副本（D8b 锁）

dev build 中，每次 `save_now()` 成功 atomic rename 后**额外**写一份 `user://save/dev_dump.tres`（文本格式 ResourceSaver，非二进制）：

```gdscript
# Rule 4 Step 6 之后追加（仅 dev build）：
if OS.is_debug_build():
    ResourceSaver.save(root, "user://save/dev_dump.tres")   # text 格式
```

- **作用**：Inspector / git diff / 玩家反馈附件中可读纯文本格式查看存档内容；不参与 load_latest()
- **不进入** atomic write 协议、不进入 backup rotation、不参与 schema_fingerprint —— 是「写入后镜像」，纯调试用途
- **release build 不写**（OS.is_debug_build() = false）
- **不被 git 追踪**：`user://` 默认在玩家本地 APPDATA，不进 repo；dev 把 dev_dump 复制到 repo 内做 fixture 是手动 opt-in（仅 `tests/fixtures/save_*/` 路径下允许）
- **dev_dump.tres 不可作为 source-of-truth**：dev 即使手改 dev_dump.tres，下次 save_now() 会被覆盖；要持久修改必须改 main.res（且通常意味着用 SaveSystem 提供的 dev API，见 8.3）

##### 8.3 Dev-only API（不进 release build）

```gdscript
# 仅 OS.is_debug_build() == true 时注册到 dev console
SaveSystem.reload_resources()                       # 强制 letter / scene 资源层重 import（不动 main.res）
SaveSystem.dev_dump_now() -> String                 # 立即写 dev_dump.tres，返回路径
SaveSystem.debug_inject_fail(SaveResult, save: bool = true)  # 下次 save / load 注入失败（QA 测试）
SaveSystem.debug_corrupt_main_res(mode: CorruptMode) -> void # dev 故意破坏 main.res 触发恢复流（mode: TRUNCATE / RANDOM_BYTES / DELETE / TRUNCATE_ZERO / NULL_SUB_RESOURCE / FINGERPRINT_DRIFT / CLASS_RENAME — 后 4 mode 由 Edge Cases 簇 A.5/B.1/B.2/I.1/I.4 引入）
SaveSystem.debug_force_quarantine(reason: QuarantineReason) -> String  # 手动触发 quarantine
SaveSystem.debug_print_state() -> String            # dump root 关键字段到 console
```

- **debug_* API release build 完全删除**（不仅 disable，是源码层 `if OS.is_debug_build():` 守卫 + 严格 grep 防泄漏）
- **godot-specialist code review 项**：任何 PR 引入 `SaveSystem.debug_*` 调用 if 不在 `_debug_*` / `tests/` / dev console 内 → reject
- **QA 测试集成**：debug_inject_fail + debug_corrupt_main_res 是 Rule 6 错误恢复路径的标准 QA 工具（详 AC 簇）

##### 8.4 资源热重载具体流程（reload_resources()）

```gdscript
func reload_resources() -> void:
    # 不动 main.res；只重新 import letter / scene / theme 等资源
    # 1. 让 ResourceLoader 重读 .tres / .tscn 文件
    ResourceLoader.clear_cache()  # 4.6 API — 待 godot-specialist 验证准确签名（Open Question）
    # 2. 通知 letter-data 重读 LetterRegistry（不重置 per_letter_state runtime）
    LetterDataSystem.reload_letter_registry()
    # 3. 通知 scene-manager 重读 LOCATION_PATHS（不重置 WalkingSceneSnapshot）
    SceneManager.reload_location_paths()
    # 4. 发 resources_reloaded 信号供其他 dev tool 监听
    emit_signal("resources_reloaded")
```

- **runtime state 永不被 reload_resources() 重置**：每个 stateful 系统的 reload 方法只重读**静态资源 registry**，不动**运行时 per_letter_state / current_day / current_scene_id**
- **新加资源**（letter / scene）热重载即可见；**删除资源**热重载后 letter-data / scene-manager 应识别为"孤儿"（运行时 per_letter_state 仍引用删除的 letter_id），属于 Rule 6 orphan overflow 路径触发条件
- **不重启游戏 = 不调用 load_latest()** —— main.res 不参与 hot reload

##### 8.5 跨锁与 Open Question

- **Carry-forward 跨锁**：letter-data 与 scene-management 当前 GDD 未显式列出 `reload_letter_registry()` / `reload_location_paths()` 方法。本 Rule 8.4 引入这两个 dev-only API 作为新跨锁要求 —— 在 AC 阶段添加 carry-forward 注，要求两个 GDD 下次 review 时各加 1 条 AC：reload_xxx_registry 只读静态，不重置 runtime state
- **Open Question Q-RL-1**：Godot 4.6 `ResourceLoader.clear_cache()` 准确签名待 godot-specialist 验证（4.5 起 ResourceLoader API 有变化，参考 docs/engine-reference/godot/VERSION.md 知识缺口警告）
- D8 锁定 Steam Cloud 推迟 Target tier —— 本 Rule 不处理云同步引入的 hot reload 复杂度
- migration（version 升级）**不参与** hot reload —— migration 是 load 路径的一次性事件，与 dev 期资源 reload 正交

- **Pillar 联系**：
  - Pillar 5（家会记住）—— 存档冷 = 玩家状态在 dev 期对玩家"看起来稳定"；资源热 = dev 调 letter 文案 / 调 scene 视觉时玩家状态保持，"家"自身不被打扰
  - Pillar 1（温柔接住失败）—— dev_dump.tres 让 QA 反馈 issue 时能附上人读副本，加速 debug，让玩家提交的"奇怪状态"问题被温柔接住

- **示例 corner case**：
  - dev 调 letter L23 的 expiry_days 字段后保存 .tres → 在游戏内调 `SaveSystem.reload_resources()` → letter-data L23 的 LetterRegistry entry 已更新 / 但 per_letter_state[L23] 仍是 runtime 实际值 → 玩家无感知，dev 看到新 expiry_days 立刻生效
  - dev 想测 main.res 损坏恢复 → dev console: `SaveSystem.debug_corrupt_main_res(CorruptMode.TRUNCATE)` → 重启游戏 → load_latest() 检测 format corrupt → 自动回 backup_001 → toast 显示 → dev 验证 Rule 6 路径
  - QA 玩家发 bug：附上 dev_dump.tres + 反馈 → dev 直接 cat dev_dump.tres 查看 letter 列表 / scene 状态 / day_count，无需 binary parser

- **下游读者怎么用**：
  - **letter-data / scene-management（carry-forward）**：实现 `reload_letter_registry()` / `reload_location_paths()` 方法只重读静态资源，runtime state 永不重置；godot-specialist 在 code review 卡此规则；AC 阶段加 1 条 AC 镜像
  - **dev console**：所有 `SaveSystem.debug_*` API 在 dev console autocomplete 出现，release 不出现
  - **QA**：debug_inject_fail / debug_corrupt_main_res 是测试 Rule 6 错误恢复路径的标准入口，对应 AC 簇
  - **未来 v2 migration**：migration 路径与 hot reload 正交，本 Rule 不预留 hook

#### Rule 9 — Residual State Write Protection（gdd-cross-review 2026-05-16 S2 carry-forward）

##### 9.1 背景：什么是 residual（余烬子态）

time-calendar Rule 6 锁定的 post-game 状态：玩家走完 ending 后选 [走进余烬] 进入 `is_residual=true` 状态。在 residual 子态下：

- 时间不再推进（DayManager.is_residual=true 拒绝 hour_tick / day_started / day_ended）
- letter-data 不再接受新信件 delivered 信号（letter-data § Determinism residual 写保护 AC）
- 玩家可以走、可以看，但**不能改变家的状态**

residual 是「秋天结束后这个家在你心里的影子」—— Pillar 1 拒绝"玩家结束后还能继续刷状态"的诱惑，Pillar 5 让结局之后的 state 永远停在结局那一刻。

##### 9.2 SaveSystem 在 residual 下的硬契约

`SaveSystem.save_now()` 在 residual 下行为：

```gdscript
func save_now() -> SaveResult:
    if DayManager.is_residual:
        # residual 期间不允许写存档 —— 状态已冻结，任何 save 都是冗余写
        _last_save_result = SaveResult.FAIL_VALIDATION   # dev: 红 toast 提示编程错误
        push_warning("[SaveSystem] save_now() called in residual state — ignored")
        return SaveResult.FAIL_VALIDATION
    # 正常流程继续...
```

- **residual 状态下 save_now() = no-op + 上报 FAIL_VALIDATION**（不入 WorkerThreadPool，不动 main.res，不动 backup）
- **设计理由**：玩家走 ending → 点 [走进余烬] → DayManager 锁 is_residual=true → 此后任何 day_ended 都不再 emit（time-calendar Rule 6 锁），save_now() **理论上不会被触发**。本 Rule 是**深度防御（defense in depth）**：即便编程错误让某个 day_ended 误 emit，SaveSystem 也会守门拒写
- 主菜单 [重启余烬] 入口 = load_latest() 回到 is_residual=true 的存档 + 再次进入余烬场景；[继续观看 ending] = load_latest() 进入 ending 场景重播 —— 二者都**不触发 save_now()**

##### 9.3 残档（residual save）的特殊语义

玩家**进入 residual 那一刻**的存档（time-calendar Rule 6 锁定该刻 day_ended 时 is_residual 从 false 切到 true，触发最后一次 save）：

- main.res 内 time_calendar.is_residual=true，letter_data 等子状态冻结在 ending 那一刻
- backup_001 = 进入 ending 之前最后一日的 N-1 状态（is_residual=false）
- backup_002 = N-2，依此类推

这份 residual main.res 是**单向状态**：

- 玩家从主菜单点 [继续] → load_latest() → 进入 residual 场景 → save_now() 守门拒绝（9.2）→ main.res 永不被新档覆盖
- 玩家点 [新游戏] → 二次确认 → main.res 移到 quarantine（D2 + D5 协议，Rule 10 详 spec）→ residual 档以"旧信封"形式保留
- 玩家点 [重启余烬] / [继续观看 ending] → load main.res → 进入对应场景 → 不写

**=> residual main.res 一旦写入即不可被同档号覆盖**（除非走 quarantine 流程）

##### 9.4 与 letter-data § Determinism / time-calendar Rule 6 的镜像 AC

- letter-data § Determinism 末已加 1 条 AC「residual 子态 read-only 写拒绝」（gdd-cross-review S4 已 resolve）
- time-calendar Rule 6 line 252 已锁 is_residual 子态写保护
- **本 Rule 9 是聚合层的镜像**：SaveSystem 作为状态写入的最后一道闸门，在 is_residual 下硬拒
- AC 阶段会显式补 1 条 AC：「DayManager.is_residual=true 时 save_now() 返回 FAIL_VALIDATION，main.res mtime 不变，backup 链不变」

##### 9.5 is_residual 切换时序契约（time-calendar Carry-forward 修正）

**问题**：如果 DayManager 在 day_ended emit **之前**就把 is_residual 从 false 切到 true，那么 LOWEST=999 监听器（SaveSystem）执行 save_now() 时 9.2 守门会拒绝 → **玩家走 ending 那一日不会被 save** → 重启回 backup_001（N-1 day） → 玩家被迫重玩 ending 一遍。这是不可接受的体验 bug。

**修正方案（B 已批准 2026-05-16）**：

```text
Day N: 玩家点 [完成日志] → DayManager 触发 day_ended（is_residual 仍 false）
     ↓ HIGHEST=0  letter-data 推进 expired/unreachable
     ↓ NORMAL=100 其他子系统推进（scene-management 走自身 state machine，不挂 priority bus；见 Rule 3.2 W-3 锚）
     ↓ NORMAL=100 UI fade 开始
     ↓ LOWEST=999 SaveSystem.save_now() ← is_residual 仍 false，正常写入 main.res
     ↓
     [全部 listener 完成]
     ↓
     DayManager._post_day_ended 钩子 → 此刻才把 is_residual 切到 true
     ↓
     主菜单后续 [继续] = 加载这份带 is_residual=true 的 main.res（letter_data / time_calendar 等子状态停在 ending 那一刻）
```

- **结论**：is_residual 切换时机 = day_ended 全部 priority listener（包括 LOWEST=999 SaveSystem）完成之后的 `_post_day_ended` 钩子内
- **Carry-forward 跨锁** → **time-calendar Rule 6 / Rule 8** 需在下次 review 时同步：
  - Rule 6 「[走进余烬] 触发 is_residual=true」的时序细节加注：「is_residual 切换发生在 day_ended LOWEST=999 之后的 _post_day_ended 钩子，确保进入 residual 那一日被 save」
  - Rule 8 帧序伪代码加 step：LOWEST=999 SaveSystem 之后追加 `_post_day_ended` 钩子（含 is_residual 切换 + ending → residual 场景切换）
- **save-load AC 阶段**新增 1 条 BLOCKING AC：「玩家走 ending → 点 [走进余烬] → 重启游戏 → [继续] → 进入 residual 场景（is_residual=true），letter_data / time_calendar 状态停在 ending 那一刻；不回退到 backup_001 重玩 ending」

##### 9.6 边界与例外

- **dev console `SaveSystem.save_now()` 直接调用** —— 在 residual 下**同样**返回 FAIL_VALIDATION（dev console 不绕过 residual 守门），如需写 residual 状态的调试副本走 `dev_dump_now()`（Rule 8.3，dev_dump 独立路径，不受守门影响）
- **debug_force_quarantine()** 在 residual 下**允许**（玩家可以 quarantine 自己的 residual 档开新游戏，与正常游戏路径一致）—— quarantine 是 rename move 操作而非 save_now()，**不经 9.2 守门**
- **load_latest() 不受守门影响** —— residual 是写保护，不是读保护

- **Pillar 联系**：
  - Pillar 1 —— residual 拒写 = "结局之后家不再变，玩家放下"；从工程上让"结局是结局"的承诺不被刷状态打破
  - Pillar 5 —— residual main.res 永不被覆盖（除非 quarantine）= "那个秋天结束的样子永远留着，你想回来看就回来看"

- **示例 corner case**：
  - 玩家走 ending → 点 [走进余烬] → DayManager 触发最后 day_ended（is_residual 仍 false） → SaveSystem save_now() 成功写入 main.res → DayManager `_post_day_ended` 钩子切 is_residual=true → 玩家进入 residual 场景 → 此后任何点击 / 行动**不会**触发 day_ended（time-calendar Rule 6 锁）→ SaveSystem 永远不会被调（即使被调也会被守门）
  - 玩家走完 ending 后断电 → 重启 → 主菜单 [继续] → load main.res（is_residual=true）→ 进入 residual 场景 —— 不需要重玩 ending
  - 编程错误：某 dev 在 residual 场景内调 `SaveSystem.save_now()` → 9.2 守门 → FAIL_VALIDATION + push_warning → dev console 看到 warning → 修 bug
  - 玩家 residual 状态下点主菜单 [新游戏] → 二次确认 → quarantine（Rule 10）→ residual 档移 quarantine/ → 玩家开新档；residual 档仍可从 `user://save/quarantine/<...>_NEW_GAME_OVERWRITE.res` 找回

- **下游读者怎么用**：
  - **time-calendar（carry-forward 必修）**：is_residual 切换时序必须在 day_ended 流程**结束后**（LOWEST=999 SaveSystem 完成之后），不在 emit 之前。time-calendar Rule 6 / Rule 8 下次 review 加注；详见 9.5
  - **letter-data**：letter-data § Determinism 已含 residual 写保护 AC，与本 Rule 镜像
  - **dev console**：在 residual 下 save_now() 拒写，必要时用 dev_dump_now() 留人读副本
  - **AC 阶段**：本 GDD AC 簇加 3 条：(1)「residual 下 save_now() 返回 FAIL_VALIDATION」(2)「residual 下 main.res mtime / backup 链不变」(3)「走 ending 那一日的 save 完整 = 重启后 [继续] 直接进 residual 场景，不重玩 ending」

#### Rule 10 — New Game Quarantine Protocol（D2 + D5 共享 — 旧档绝不静默覆盖 + 二次确认 + quarantine 保留）

##### 10.1 触发场景：玩家点 [新游戏]

D2 锁定：主菜单按钮集合 = `{[继续] / [新游戏] / [继续观看 ending] / [重启余烬]}`。其中 [新游戏] 在以下三种状态下行为不同：

| 主菜单当前状态 | [新游戏] 按钮可见性 | 点击行为 |
|---|---|---|
| 无任何存档（FAIL_NO_SAVE） | 可见且可点 | 直接开始新游戏（无二次确认，无 quarantine） |
| 有正常存档（is_residual=false） | 可见且可点 | **二次确认 modal** → 通过 → quarantine 旧档 → 开始新游戏 |
| 有 residual 存档（is_residual=true） | 可见且可点 | **二次确认 modal**（措辞略不同） → 通过 → quarantine 旧档 → 开始新游戏 |

- [新游戏] 在所有非"首次游戏"状态下都需二次确认 + quarantine —— 这是 Pillar 1 的硬契约：玩家**绝不应**因点错按钮而失去既有秋天

##### 10.2 二次确认 modal 文案合约

| 旧档状态 | modal 文案 | 按钮 |
|---|---|---|
| 普通存档 | "你已经有一个秋天在路上。如果开始新的，这个秋天会被小心收起来，等你想看的时候还能找到。" | [开始新的] / [取消] |
| residual 存档（已走完 ending） | "你已经走完一个秋天。如果开始新的，那个秋天会被小心收起来，等你想回去看的时候还能找到。" | [开始新的] / [取消] |

- 两段文案都强调「**收起来 + 还能找到**」—— 暗示玩家旧档没被删，可以从 `user://save/quarantine/` 找回（节奏感 3「没扔的旧信封」语境）
- **绝不出现的词**：删除 / 覆盖 / 丢失 / 替换（Pillar 1 温柔语言契约）
- **button label 注意**：[开始新的] 不是 [确定] —— 要让按钮文案明确包含"破坏性动作"的语义而非 OK 默认（防误点）
- 文案最终由 narrative-director 在 UI Requirements 节签字；本 Rule 给契约 + 占位

##### 10.3 Quarantine 触发流程（玩家选 [开始新的]）

```gdscript
func handle_new_game_confirmed() -> void:
    # Step 1: 把当前 main.res 移到 quarantine/
    var quarantine_path := SaveSystem.quarantine_current_save(QuarantineReason.NEW_GAME_OVERWRITE)
    # quarantine_current_save 内部：DirAccess.rename main.res → quarantine/<iso>_<uuid_short>_NEW_GAME_OVERWRITE_seq<NN>.res（F6 命名）
    # 注意：backup_*.res 不动（玩家既已选 quarantine 旧档，backup 也是旧档体系，留在原处即可
    #       下次新游戏 day_ended 第一次 save 时会被 rotate 进 backup_001 → 002 → 003 自然淘汰）

    # Step 2: 重置所有 stateful 系统的 runtime state
    LetterDataSystem.reset_to_initial()
    DayManager.reset_to_day_one()
    SceneManager.reset_to_initial_location()
    # 其他子系统逐个 reset...

    # Step 3: 进入新游戏初始场景（FAMILY_HOME 书桌前 — scene-management D5 锁）
    SceneManager.transition_to(LocationID.FAMILY_HOME, TransitionStyle.FADE_BLACK)

    # Step 4: 等待玩家第一次出门 → 触发首日 day_started → 后续 day_ended 第一次 save 写新 main.res
```

- **关键时序**：quarantine（Step 1）发生在 reset（Step 2）**之前** —— 保证 quarantine 内文件捕获了玩家旧档完整状态，而非 reset 后的空档
- **quarantine 是 rename，不是 copy** —— 零数据丢失风险，零额外磁盘占用
- **新游戏首日 day_ended 的第一次 save**：走 Rule 4 atomic write 正常路径，rotate backups 时旧 backup_001 → backup_002 → backup_003 → 旧 backup_003 被删（D6 滚动），逐渐被新游戏 backup 替换

##### 10.4 Quarantine 文件不参与的事项（与 Rule 6.4 一致）

- **不被 load_latest() 自动触达** —— 玩家想回到旧档必须手动从文件管理器把 `quarantine/<...>.res` 复制 / 重命名为 `user://save/main.res`（**这是 unsupported 路径但物理可行**，dev / 高级玩家可用）
- **不被 backup rotation 触达** —— quarantine 文件永久保留，直到玩家手动删
- **不参与 schema_fingerprint** —— 是单向流出，永不读回
- **MVP 范围内不提供"从 quarantine 恢复"UI** —— 玩家理论需求出现概率极低（点 [新游戏] 后悔），文件管理器路径已足够；Open Question 留给 polish phase 决定是否增加恢复 UI

##### 10.5 边界与例外

- **首次游戏（FAIL_NO_SAVE）点 [新游戏]**：不二次确认、不 quarantine（无档可 quarantine）—— 直接进 reset + 初始场景
- **dev console 强制新游戏**：`SaveSystem.debug_force_quarantine(QuarantineReason.MANUAL_DEV)` + 手动调子系统 reset，与玩家 [新游戏] 路径等价但不弹 modal
- **load_latest() 失败 (FAIL_ALL_BACKUPS_CORRUPT)**：UI 上玩家看到的是 [开始新游戏] 单按钮（Rule 6.5 文案契约），点击行为 = quarantine（已自动发生在 load 路径）+ reset + 进初始场景，与本 Rule 10.3 共享 reset 步骤
- **quarantine 期间断电**：rename 是 OS atomic，要么 main.res 在原地（断电前）要么在 quarantine（断电后），不会半档；下次启动 [继续] 行为正确（main 在 = 加载旧档；main 移走 = FAIL_NO_SAVE 显示 [新游戏] 单按钮）

- **Pillar 联系**：
  - Pillar 1 —— 二次确认 + quarantine 旧档 = "玩家绝不被自己的点击伤害"；点错 [新游戏] 也能从 quarantine/ 找回那个秋天
  - Pillar 5 —— quarantine 文件命名带 timestamp + uuid + reason = "家把每个被替换的秋天都按时间收起来了"，玩家事后翻就像翻自家旧信封盒

- **示例 corner case**：
  - 玩家玩到 Day 25 + 想开新档：主菜单点 [新游戏] → modal 询问 → [开始新的] → main.res 移到 `quarantine/20261012T210000Z_a8f3b2_NEW_GAME_OVERWRITE_seq01.res`（F6 命名）→ 子系统 reset → 进初始场景 → 第二次 day_ended 时 → 新 backup_001 = Day 1，旧 backup_001（Day 24）被推到 backup_002，依此类推；旧档实际状态 = quarantine 1 个 + backup_001/002/003 仍是旧游戏 N-1/N-2/N-3
  - 玩家走完 ending 后想开新档：流程同上，文案略不同（10.2 第二行）；residual 档进 quarantine 后玩家可从 [新游戏] 后再点 [继续观看 ending] 吗？**否** —— [继续观看 ending] 按钮在新游戏开档后基于 main.res 状态判断，新档非 residual 时按钮不可见
  - 玩家手抖点 [新游戏] → 看到 modal 醒悟 → 点 [取消] → 主菜单回到原状态，旧档完全不动

- **下游读者怎么用**：
  - **任何 stateful 系统（carry-forward 必修）**：必须实现 `reset_to_initial()` / 等价方法，被 SaveSystem `handle_new_game_confirmed()` Step 2 调用；reset 必须把 runtime state 完全清回首次游戏状态（不是 default fields，是首次进游戏的初始值）
  - **letter-data / time-calendar / scene-management（carry-forward）**：当前 GDD 已含初始化逻辑（`LetterDataSystem._ready()` 默认 / `DayManager` day_count=0 / `SceneManager` 初始 LocationID=FAMILY_HOME），需补充显式 `reset_to_initial()` 方法供 SaveSystem 调用 —— 三个 GDD 下次 review 时各加 1 条 AC
  - **主菜单 UI 层**：[新游戏] 按钮 onclick handler 调 SaveSystem 内部入口（具体函数名由 main-menu UI spec 定义），二次确认 modal + Step 1-4 流程由 SaveSystem 编排
  - **AC 阶段**：本 GDD AC 簇加 4 条：(1)「[新游戏] 在有档时弹二次确认」(2)「[开始新的] → main.res 移到 quarantine/，文件名格式正确」(3)「reset 完成后无任何旧 runtime state 泄漏到新游戏」(4)「点 [取消] 不动任何文件」

### States and Transitions

#### D.1 状态机概念定位（State Machine Scope）

**SaveSystem 状态机描述**：SaveSystem 自身**对 `user://save/main.res` 的认知**与**当前正在做的工作**。它不描述游戏整体的 in-game / 主菜单切换（那是 game-flow 与 scene-management 的责任）。SaveSystem 状态机**与 time-calendar DayLifecycle 正交**：DayLifecycle 描述「时间在推进什么 phase」，SaveSystem 状态机描述「记忆在被读 / 写 / 等待」。

**设计原则**：每个状态对应**一个 player-perceivable invariant（玩家可感知的不变量）**+ **一组合法 transition（合法迁移）**。state 不挂在 WorkerThreadPool 异步任务上 —— Rule 4 的 fire-and-forget（派发后不管）决定了 SaveSystem 主线程状态在 `save_now()` 派发后**立即**回到 IDLE_*，async I/O 完成 / 失败通过 `save_completed` 信号回报，**不**阻塞状态机。

#### D.2 State Table（7 显式状态）

| State | Entry condition（如何进入） | Exit transitions（如何离开） | Invariants（不变量） | Player-visible（玩家看到什么） |
|---|---|---|---|---|
| **BOOT** | autoload `_ready()` 启动那一帧 | Rule 1 step 4 完成后自动 → IDLE_NO_SAVE / IDLE_VALID | `_async_in_flight=false` / `_last_save_result=PENDING` 初值 / `user://save/*.tmp` 已清理 | 主菜单尚未显示（启动 splash） |
| **IDLE_NO_SAVE** | BOOT 探测 has_valid_save=false / quarantine 完成后 / FAIL_ALL_BACKUPS_CORRUPT 后 | 玩家点 [新游戏] → 直接 reset → IDLE_VALID（首日 day_ended 后） | main.res 不存在；backup 链可能存在但不被自动读 | 主菜单 [继续] **灰**不可点 / [新游戏] **可点** |
| **IDLE_VALID** | LOADING 成功 OR BOOT 探测 has_valid_save=true OR SAVING 完成 | 玩家点 [继续] → LOADING；day_ended LOWEST=999 → SAVING；玩家点 [新游戏] → quarantine → IDLE_NO_SAVE | main.res 完整可加载 / time_calendar.is_residual=false（已 LOAD 时确认） / `_async_in_flight=false` | 主菜单 [继续] **亮** |
| **IDLE_RESIDUAL** | LOADING 完成且 deserialize 出 time_calendar.is_residual=true OR `_post_day_ended` 钩子切 is_residual 后 | 玩家点 [新游戏] → quarantine → IDLE_NO_SAVE；玩家点 [重启余烬] → LOADING（重读同档）→ IDLE_RESIDUAL | main.res 完整 / time_calendar.is_residual=true / **save_now() 守门拒写**（Rule 9.2） / `_last_save_result` 永远不再变更 | 主菜单 [继续] / [继续观看 ending] / [重启余烬] 可见；in-game 余烬场景内时间不推进 |
| **SAVING** | day_ended LOWEST=999 listener 调 save_now() OR dev console save_now() | 主线程同步阶段（≤5ms）完成后立即 → IDLE_VALID（async 任务派发后状态机不再挂在异步上） | 主线程预算 ≤5ms / `_async_in_flight=true` / 期间不接受第二次 save_now()（返 FAIL_VALIDATION） / main.res / backup 链此刻**仍是旧状态**（rename 在 async） | 玩家**完全看不到** —— fade 已开始，没有进度条 |
| **LOADING** | 玩家点 [继续] OR [重启余烬] OR [继续观看 ending] OR BOOT 自动 load（如未来策略） | VALID_AT_VERSION → IDLE_VALID / IDLE_RESIDUAL；VALID_NEEDS_MIGRATION → 链式 migrator → IDLE_VALID/RESIDUAL；FORMAT_CORRUPT → 尝试 backup → 成功 → IDLE_VALID + toast；VERSION_MISMATCH / ORPHAN_OVERFLOW → AWAITING_PLAYER_CHOICE；FAIL_ALL_BACKUPS_CORRUPT → quarantine → IDLE_NO_SAVE | 期间 save_now() 不可调（Rule 7.5） / main.res 只读不写 / sub-Resource deserialize 顺序由 SaveSystem 主导 | 主菜单短暂"读取中"（< 200ms 不可见） / 极端情况后弹温柔 toast |
| **AWAITING_PLAYER_CHOICE** | LOADING 期间遇到 VERSION_TOO_NEW / VERSION_TOO_OLD / ORPHAN_OVERFLOW（≥ Threshold） | 玩家点 [移到一边，新开始] → quarantine → IDLE_NO_SAVE；玩家点 [取消] → IDLE_VALID（main.res 不动）；玩家点 [尝试读取，隔离失效]（仅 orphan）→ resume LOADING → IDLE_VALID/RESIDUAL | main.res / backup 链此刻完全只读 / 不允许任何写操作 / dev console save_now() 也被守 | 主菜单深色蒙层 modal（Rule 6.5 文案） / 玩家必须做选择才能继续 |

#### D.3 ASCII State Diagram

```text
                       ┌─────────┐
                       │  BOOT   │  (autoload _ready, Rule 1 4-step self-check)
                       └────┬────┘
            has_valid_save? │
                ┌───────────┴───────────┐
                │ false                 │ true
                ▼                       ▼
        ┌──────────────┐         ┌──────────────┐
        │ IDLE_NO_SAVE │◄───────►│ IDLE_VALID   │◄────────┐
        └──────┬───────┘         └──┬─────────┬─┘         │
               │ [新游戏]            │ [继续]   │ day_ended │ save 完成
               │  reset to Day 1     │          │ LOWEST    │ (sync ≤5ms)
               │  → 首日 day_ended   ▼          ▼ =999      │
               │  → SAVING           ┌────────────┐         │
               │                     │  LOADING   │         │
               │                     └─┬────────┬─┘         │
               │                       │        │           │
               │       VALID/MIGRATED  │        │ VERSION/  │
               │       is_residual=    │        │ ORPHAN    │
               │       false           │        │           │
               │                       │        ▼           │
               │                       │ ┌─────────────────┐│
               │                       │ │ AWAITING_       ││
               │                       │ │ PLAYER_CHOICE   ││
               │                       │ └─┬──────────────┬┘│
               │                       │   │ [移到一边]    │ │
               │                       │   │              │ │
               │ ALL_BACKUPS_CORRUPT   │   │ [取消]        │ │
               │ → quarantine          │   │              │ │
               │                       │   │ [尝试读取]    │ │
               ▼                       ▼   ▼              │ │
        ┌──────────────┐         ┌────────────────┐       │ │
        │ (loop back)  │         │ IDLE_VALID     │───────┘ │
        └──────┬───────┘         │ or             │         │
               │                 │ IDLE_RESIDUAL  │─────────┘
               │                 └────────┬───────┘
               │                          │ is_residual=true
               │                          │ (post_day_ended hook
               │                          │  OR LOAD 时 deserialize)
               │                          ▼
               │                  ┌────────────────┐
               │                  │ IDLE_RESIDUAL  │
               │ [新游戏]          │ (save 守门)    │
               └◄─────────────────┤                │
                  quarantine      └─────┬──────────┘
                                        │ [重启余烬] / [继续观看 ending]
                                        │ → LOADING（重读同档）
                                        └────────► LOADING
```

> **图例**：`[文字]` = 玩家点击的主菜单按钮 / `日志斜体事件` = 系统触发；圆圈状态名与 D.2 表格一一对应；BOOT 仅一帧不可重入。

#### D.4 Transition Table（关键 13 条）

| # | From → To | Trigger | Guard | Side effect |
|---|---|---|---|---|
| T1 | BOOT → IDLE_NO_SAVE | Rule 1 step 4 探测 | `has_valid_save()=false` | 主菜单 [继续] 灰 |
| T2 | BOOT → IDLE_VALID | Rule 1 step 4 探测 | `has_valid_save()=true` | 主菜单 [继续] 亮（is_residual 未知） |
| T3 | IDLE_NO_SAVE → SAVING | 首日 day_ended LOWEST=999 | `_async_in_flight=false` | Rule 4 同步阶段；rotate backups（首日空操作） |
| T4 | IDLE_VALID → SAVING | day_ended LOWEST=999 | `is_residual=false` AND `_async_in_flight=false` | Rule 4 同步阶段；rotate backups |
| T5 | IDLE_RESIDUAL → SAVING | 编程错误（理论不可达） | **守门 false** → 直接返 FAIL_VALIDATION，不进 SAVING | push_warning，状态保持 IDLE_RESIDUAL |
| T6 | SAVING → IDLE_VALID | 主线程同步阶段完成（≤5ms） | 同步阶段未抛异常 | `_async_in_flight=true` 留给 async；返 PENDING |
| T7 | IDLE_VALID → LOADING | 玩家点 [继续] | 无 | 主菜单短暂"读取中" |
| T8 | LOADING → IDLE_VALID | deserialize 成功 + `time_calendar.is_residual=false` | format ok / version 匹配或 migrate ok / orphan < Threshold | apply_to_all_systems |
| T9 | LOADING → IDLE_RESIDUAL | deserialize 成功 + `time_calendar.is_residual=true` | 同上 | apply_to_all_systems + 进 residual 场景 |
| T10 | LOADING → AWAITING_PLAYER_CHOICE | VERSION_TOO_NEW / VERSION_TOO_OLD / ORPHAN_OVERFLOW | — | 弹 Rule 6.5 modal |
| T11 | AWAITING_PLAYER_CHOICE → IDLE_NO_SAVE | 玩家点 [移到一边，新开始] | — | quarantine_current_save() + reset_all |
| T12 | AWAITING_PLAYER_CHOICE → IDLE_VALID | 玩家点 [取消] | — | main.res 不动；状态回到主菜单 |
| T13 | IDLE_VALID / IDLE_RESIDUAL → IDLE_NO_SAVE | 玩家点 [新游戏] + 二次确认通过（Rule 10） | — | quarantine_current_save(NEW_GAME_OVERWRITE) + reset_all |

> 省略的次要 transition（dev-only / 自愈）：BOOT → BOOT 不可重入；LOADING 期间 main.res 损坏走 backup 链是 LOADING **内部逻辑**不外露状态变化；`_post_day_ended` 钩子切 is_residual 在 SAVING → IDLE_VALID 完成后**同帧**额外切到 IDLE_RESIDUAL（Rule 9.5），算 T6 的 follow-up，**不**单列 transition。

#### D.5 State × Save Trigger 矩阵（哪些状态下 save_now() 可调）

| State | day_ended LOWEST=999 触发 save_now() | dev console 直接调 save_now() | 说明 |
|---|---|---|---|
| BOOT | 不可达（DayManager 未就位） | 不可达 | autoload 顺序硬契约（Rule 1） |
| IDLE_NO_SAVE | 首日 day_ended 触发 ✓ | ✓ | 首日 = 写入第一份 main.res |
| IDLE_VALID | ✓ | ✓ | 正常 save 路径 |
| IDLE_RESIDUAL | **守门 false → FAIL_VALIDATION** | **守门 false → FAIL_VALIDATION** | Rule 9.2 |
| SAVING | 不可达（day_ended 一帧只 emit 一次 — time-calendar Rule 5） | **`_async_in_flight=true` → FAIL_VALIDATION** | Rule 7.5 单实例守 |
| LOADING | 不可达（玩家在主菜单不会触发 day_ended） | **守门 false → FAIL_VALIDATION** | Rule 7.5 |
| AWAITING_PLAYER_CHOICE | 不可达 | **守门 false → FAIL_VALIDATION** | Rule 7.5 |

#### D.6 Invariants 总览

1. **唯一可变文件不变量**：除 SAVING 状态主线程同步阶段 + WorkerThreadPool async 写阶段 + AWAITING → IDLE_NO_SAVE transition 内的 quarantine rename 之外，`user://save/` 下任何文件**不被修改**
2. **状态确定性不变量**：任意时刻 SaveSystem 处于 7 态之一且唯一；不允许同时 SAVING + LOADING
3. **主线程预算不变量**：BOOT / SAVING / LOADING 进入到下一 IDLE_* 之间的**主线程同步耗时** ≤ 5ms（CI baseline 监控）
4. **Residual 单调不变量**：一旦进入 IDLE_RESIDUAL，**唯一**离开路径 = [新游戏] → IDLE_NO_SAVE；不存在 IDLE_RESIDUAL → IDLE_VALID 的回退（与 time-calendar Rule 6 锁的 is_residual 单调性同款）

#### D.7 Pillar 联系

- **Pillar 1（慢下来 / 温柔接住失败）** —— LOADING 失败永远收敛到一个明确状态（IDLE_VALID 经 backup 回滚 / AWAITING_PLAYER_CHOICE 让玩家选 / IDLE_NO_SAVE 兜底 quarantine）；**没有"undefined state"**让玩家面对死锁
- **Pillar 5（家会记住）** —— 7 态合一个 main.res，没有"半活半死的存档槽"；IDLE_RESIDUAL 单向不可回退 = 「秋天结束就是结束」的工程具象

### Interactions with Other Systems

#### I.1 上游依赖矩阵（SaveSystem 调用谁）

SaveSystem 是聚合层，**不被任何系统调用**用于业务逻辑（仅被主菜单 UI 调读 / 写入口）。它**调用上游**的方式仅有三类：(a) 在 SAVING 状态主线程同步阶段调上游 `serialize() -> XxxSaveData` 收集状态；(b) 在 LOADING 状态调上游 `deserialize(XxxSaveData)` 注入状态；(c) carry-forward 新增的 `reload_xxx_registry()` / `reset_to_initial()` dev/quarantine 入口。

| 上游系统 | SaveSystem 调用的方法 | 调用时机 | 主线程预算（P95） | 失败行为 |
|---|---|---|---|---|
| **DayManager**（time-calendar Rule 7） | `serialize() -> TimeCalendarSaveData` | SAVING 主线程同步 step 1 | ≤ 0.7 ms | 任一异常 → `SaveResult.FAIL_VALIDATION`（dev 红 toast；release 兜底 modal） |
| DayManager | `deserialize(data: TimeCalendarSaveData)` | LOADING apply_to_all_systems | ≤ 0.7 ms | 类型不匹配 → `LoadResult` FORMAT_CORRUPT 路径回 backup |
| DayManager | `reset_to_day_one()` *(carry-forward 新增)* | T11/T13 quarantine 后 | ≤ 0.5 ms | 不允许失败（reset 必须可靠） |
| DayManager | `register_priority_listener("day_ended", LOWEST=999, ...)` | SaveSystem `_ready()` | 一次性注册 | 注册失败 → autoload 顺序错（CI lint 卡） |
| DayManager | `is_residual: bool` *(读属性)* | SAVING T5 守门 + LOADING T8/T9 分支 | < 0.01 ms | 不可失败（基础属性） |
| **LetterDataSystem**（letter-data § Save / Load Serialization） | `serialize() -> LetterDataSaveData` | SAVING 主线程同步 step 1 | ≤ 0.7 ms（letter-data 跨锁 AC 待加） | 同 DayManager |
| LetterDataSystem | `deserialize(data: LetterDataSaveData) -> {orphan_count: int}` | LOADING apply_to_all_systems | ≤ 0.7 ms | orphan_count ≥ Threshold → AWAITING_PLAYER_CHOICE |
| LetterDataSystem | `reload_letter_registry()` *(carry-forward dev-only)* | dev console `SaveSystem.reload_resources()` | n/a（dev only） | log warning，不阻塞 |
| LetterDataSystem | `reset_to_initial()` *(carry-forward 新增)* | T11/T13 quarantine 后 | ≤ 0.5 ms | 不允许失败 |
| **SceneManager**（scene-management Rule 7） | `serialize() -> SceneManagerSaveData` | SAVING 主线程同步 step 1 | ≤ 0.7 ms | 同上 |
| SceneManager | `deserialize(data: SceneManagerSaveData) -> {orphan_count: int}` | LOADING apply_to_all_systems | ≤ 0.7 ms | 同上 |
| SceneManager | `reload_location_paths()` *(carry-forward dev-only)* | dev console | n/a | log warning |
| SceneManager | `reset_to_initial_location()` *(carry-forward 新增)* | T11/T13 quarantine 后 | ≤ 0.5 ms | 不允许失败 |
| SceneManager | `transition_to(LocationID.FAMILY_HOME, FADE_BLACK)` | T11/T13 quarantine + reset 后 | ≤ 0.5 ms（同步派发） | 失败 → 错误恢复 modal |

> **未来 stateful 系统接入流程**：每个 GDD Approved 时按相同 5 行模板（serialize / deserialize / reload_xxx_registry / reset_to_initial / 任何专属 read-only 属性）登记到本矩阵 + 推 SaveData root CURRENT_VERSION + 续 migrator + 更新 fingerprint 静态列表（Rule 2.3）。

#### I.2 下游消费矩阵（谁调 SaveSystem）

| 下游系统 | 调用的 SaveSystem API | 调用时机 | 同步 / 异步 | 关键约束 |
|---|---|---|---|---|
| **主菜单 UI** | `has_valid_save() -> bool` | 主菜单 `_ready()` | 同步（缓存结果） | 决定 [继续] 按钮亮灭；不阻塞 UI 渲染 |
| 主菜单 UI | `load_latest() -> LoadResult` | 玩家点 [继续] / [重启余烬] / [继续观看 ending] | **同步派发 + 异步信号** | LoadResult.PENDING_PLAYER_CHOICE 时 UI 弹 modal |
| 主菜单 UI | `quarantine_current_save(reason)` | 玩家二次确认 [开始新的] 通过 | 同步（rename ≤ 1ms） | 仅 IDLE_VALID / IDLE_RESIDUAL 状态调用 |
| 主菜单 UI | （订阅）`signal load_completed(result: LoadResult)` | 一次性 connect | 异步 | LOADING → AWAITING / IDLE_* transition 反馈 |
| **DayManager（priority listener bus）** | `save_now() -> SaveResult` | day_ended LOWEST=999 callback | 同步派发（返 PENDING） | 仅在 IDLE_VALID / IDLE_NO_SAVE 状态有效；IDLE_RESIDUAL 守门 |
| DayManager listener bus | （订阅）`signal save_completed(result: SaveResult)` | SaveSystem `_ready()` 自 connect 到 `_on_save_completed` | 异步 | 失败时由 SaveSystem 自己弹 Rule 3.4 modal |
| **dev console** | `reload_resources()` / `dev_dump_now()` / `debug_inject_fail()` / `debug_corrupt_main_res()` / `debug_force_quarantine()` / `debug_print_state()` | dev 输入 | 同步 | release build 完全删除（Rule 8.3） |
| **QA / 性能测试** | `save_now()` 在 fixture 上重复 100 次 | `tests/perf/save_perf_test.gd` | 同步循环 | CI baseline P95 监控（Rule 7.3） |
| **崩溃日志 / 玩家反馈** | `get_last_save_result() -> SaveResult` + `dev_dump.tres` 文件 | 玩家发反馈时附带 | 同步读 | 仅读不写，不影响状态机 |

#### I.3 与 letter-data / time-calendar / scene-management 的状态耦合点

| 耦合点 | SaveSystem 一侧 | 上游一侧 | 锁定来源 |
|---|---|---|---|
| **typed sub-Resource schema** | SaveData root 的 `letter_data` / `time_calendar` / `scene_manager` 字段类型 | letter-data § Save / Load Serialization / time-calendar Rule 7 / scene-management Rule 7 D6 各自定义 typed Resource class | Rule 2.1 |
| **LOWEST=999 priority listener** | save_now() 注册到 day_ended 总线 | DayManager.ListenerPriority enum HIGHEST=0 / NORMAL=100 / LOWEST=999 | Rule 3.2 + time-calendar Rule 8 |
| **is_residual 单调切换时序** | SaveSystem 在 `_post_day_ended` 钩子之前完成 SAVING | DayManager 在 `_post_day_ended` 钩子内才把 is_residual 切到 true | Rule 9.5（carry-forward → time-calendar Rule 6/8 同步修订） |
| **reload_xxx_registry runtime 不污染**（carry-forward） | SaveSystem.reload_resources() 调上游 reload | 上游各自 reload 只读静态 registry，不重置 runtime state | Rule 8.4（letter-data / scene-management 下次 review 各加 1 AC） |
| **reset_to_initial runtime 完全清空**（carry-forward） | SaveSystem.handle_new_game_confirmed() Step 2 调上游 reset | 上游各自 reset 把 runtime state 清回首次游戏初值 | Rule 10.3（三上游下次 review 各加 1 AC） |
| **orphan_count 协议** | LOADING deserialize 时聚合各上游 orphan_count，超 Threshold → AWAITING | letter-data / scene-manager 各自 deserialize 返回 `{orphan_count: int}` | Rule 6.3（letter-data Rule TBD / scene-management Rule 6 LocationID DEPRECATED 协议） |
| **autoload 加载顺序** | SaveSystem 在 DayManager + 三上游之后、game-flow 之前 | 各上游 autoload 先 _ready() 完毕 | Rule 1 + project.godot CI lint |

#### I.4 Non-Interactions（明确不耦合的边界）

为防止误解，以下系统**不**与 SaveSystem 直接交互（设计期硬契约）：

| 系统 | 为什么不耦合 |
|---|---|
| **InputHandler（输入抽象）** | SaveSystem 不读输入；day_ended 已经是抽象后的事件信号，玩家点击 [完成日志] → time-calendar 处理输入 → emit day_ended → SaveSystem 监听 |
| **AudioManager / VFX** | save / load 无音画反馈（Pillar 5 隐形契约）；只有错误 modal 走 UI 层标准音效，不由 SaveSystem 触发 |
| **GamePillarMonitor / Analytics**（如未来引入） | SaveResult 不上报远端；本地日志由 SaveSystem 自己 print，不进 telemetry pipeline |
| **Steam Cloud**（D8 推迟） | MVP 不直接交互；Target tier 引入时单独走 ADR 评估 atomic rename + cloud sync 兼容性 |
| **场景内任何 Node**（NPC / 物件 / UI 元素） | 任何场景节点**禁止**直接读写 `user://save/`；其状态必须通过所属 stateful 系统的 typed sub-Resource 表达 |

#### I.5 Interface Contracts（公开 API 总表 — 实现层最小契约）

| API | 签名 | 调用方 | 状态机前置条件 |
|---|---|---|---|
| `save_now()` | `func save_now() -> SaveResult` | DayManager day_ended listener / dev console | 当前 ∈ {IDLE_NO_SAVE, IDLE_VALID}；IDLE_RESIDUAL 返 FAIL_VALIDATION（Rule 9.2） |
| `load_latest()` | `func load_latest() -> LoadResult` | 主菜单 [继续] / [重启余烬] / [继续观看 ending] | 当前 ∈ {IDLE_NO_SAVE, IDLE_VALID, IDLE_RESIDUAL}；其他状态拒绝 |
| `has_valid_save()` | `func has_valid_save() -> bool` | 主菜单 _ready() | 任意状态可调；BOOT 期间返 false |
| `quarantine_current_save(reason)` | `func quarantine_current_save(reason: QuarantineReason) -> String` | 主菜单 [新游戏] 二次确认 / 错误恢复 modal | 当前 ∈ {IDLE_VALID, IDLE_RESIDUAL, AWAITING_PLAYER_CHOICE} |
| `handle_new_game_confirmed()` | `func handle_new_game_confirmed() -> void` | 主菜单 [新游戏] 二次确认 [开始新的] 回调 | 同上；内部串调 quarantine + reset_all + transition |
| `reload_resources()` | `func reload_resources() -> void` *(dev-only)* | dev console | 任意状态；release build 不存在 |
| `get_last_save_result()` | `func get_last_save_result() -> SaveResult` | 调试 / QA / 玩家反馈附件 | 任意状态可读 |
| `signal save_completed(result: SaveResult)` | 信号 | 全局唯一 | SAVING async 完成时 emit；UI 层 connect 在 _ready |
| `signal load_completed(result: LoadResult)` | 信号 | 全局唯一 | LOADING transition 完成时 emit；主菜单 UI connect |
| `signal resources_reloaded()` | 信号 | dev tool 监听 | reload_resources() 末尾 emit；release build 无 emit |

> **API 之外不允许任何外部直接写文件到 `user://save/`** — 由 godot-specialist code review 卡（grep `user://save` in 非 `save_system.gd` 出现 → reject，Rule 1 已锁）

#### I.6 Pillar 联系

- **Pillar 5（家会记住）** —— 上下游矩阵的对称性 = 「每个 stateful 系统都通过同样的 5 行接口接入家的记忆」；没有"特殊系统"破坏一致性
- **Pillar 1（温柔接住失败）** —— Non-Interactions 的明确切线 = 「玩家不会因为 audio / vfx / 场景节点偷写存档而出现奇怪的状态泄漏」；只有 SaveSystem 一家管 user://save/

## Formulas

> save-load 是基础设施层，formula 集中在**主线程预算**、**回归阈值**、**校验 / 命名空间唯一性**。无典型 game-design 数学。

### F1 — Main Thread Budget Decomposition（主线程预算分解）

**用途**：定义 `save_now()` 主线程同步阶段的预算切片，并显式给出 jitter（抖动） / GC pause（垃圾回收停顿）吸收的 headroom（余量）。

**变量**：

| 名 | 含义 | 设计目标 (P95) | 硬上限 |
|---|---|---|---|
| `t_serialize_p95` | A 阶段：调上游 serialize() | 1.4 ms | 2.0 ms |
| `t_build_p95` | B 阶段：装配 SaveData root + fingerprint | 1.1 ms | 1.5 ms |
| `t_dispatch_p95` | C 阶段：WorkerThreadPool.add_task | 0.05 ms | 0.1 ms |
| `t_signal_p95` | G 阶段：call_deferred emit_signal | 0.02 ms | 0.05 ms |
| `t_main_thread_p95` | 主线程总耗时 | 2.57 ms (Σ) | 5.0 ms |
| `headroom` | 余量（jitter / GC / engine variance 吸收） | = 5.0 - Σ_design = 2.43 ms | — |

**公式**：

```text
t_main_thread_p95 = t_serialize_p95 + t_build_p95 + t_dispatch_p95 + t_signal_p95
headroom = T_HARD_CEILING_MS - t_main_thread_p95            # T_HARD_CEILING_MS = 5.0
constraint: t_main_thread_p95 ≤ T_HARD_CEILING_MS           # CI 卡死
```

**例算**（baseline.json 实测）：`2.3 + 1.1 + 0.05 + 0.02 = 3.47 ms ≤ 5.0 ms ✓ / headroom = 1.53 ms`。

**边界**：`t_serialize_p95` 由所有上游 serialize() P95 求和组成，每个上游硬契约 ≤ 0.7 ms（Rule 7.5 跨锁）；新系统接入推 root CURRENT_VERSION 时必须申报自己的 0.7 ms 切片，不允许动态压缩老系统预算。

### F2 — CI Perf Regression Threshold（CI 性能回归阈值）

**用途**：定义"性能回归"的工程门槛 + lag-spike（卡顿尖刺）半帧伴生约束。

**公式**（双轨同时满足才能合并）：

```text
P95_ratio = P95_current / P95_baseline
constraint_1 (regression):  P95_ratio ≤ 1.20      # CI 卡 PR
constraint_2 (lag-spike):   P99_current ≤ 8.3 ms  # 半帧 60 FPS — Rule 7.3 + time-calendar Rule 8 锁
```

**变量**：`P95_current` / `P99_current` = 当前 PR 在 100 次 save_now() 同步阶段测量的百分位（P95 = 第 95 位 / P99 = 第 99 位）；`P95_baseline` 来自 `tests/perf/save_baseline.json` 上次 accepted PR 写入。

**例算**：baseline P95=3.7ms，PR P95=4.2ms → ratio=1.135 ≤ 1.20 ✓；同时 P99=4.9ms ≤ 8.3ms ✓ → PR 通过。

**边界**：性能优化 PR 可主动降低 baseline（reviewer ok 后）；新功能 PR 若 P95 上升 > 20% 必须走 ADR 签字才能 bump baseline。

### F3 — Schema Fingerprint（Schema 指纹算法）

**用途**：捕捉「字段加减但忘推 version」的程序员失误（Rule 2.3）。

**公式**：

```text
KEYS_root  = { "root::" + f.name | f ∈ root.@export, f.name ≠ "schema_fingerprint" }
KEYS_subs  = { slot + "::" + f.name | slot ∈ STATIC_SLOTS, f ∈ root[slot].@export, root[slot] ≠ null }
KEYS_all   = sort(KEYS_root ∪ KEYS_subs)
fingerprint = SHA256( join("|", KEYS_all) ).hex().substr(0, 16)
```

其中 `STATIC_SLOTS = ["letter_data", "time_calendar", "scene_manager"]`（Rule 2.3 静态列表，新增系统时手动加）。

**碰撞分析（collision analysis — 两个不同 schema 撞同一 fingerprint 的概率）**：输出 16 hex chars = **64 bits**。生日攻击域（birthday-attack domain — 概率论上预期出现碰撞所需样本量）≈ 2^32（~43 亿）才出现 ~50% 碰撞概率，远超项目内 schema 漂移检测所需（项目生命周期内 schema 变更 < 1000 次）→ **intra-project collision risk negligible**。

**边界**：`STATIC_SLOTS` 列表与 root `@export` 字段集合手动同步（diff `class SaveData` 时 grep 卡）；fingerprint 不参与 D5 错误恢复路径，仅 dev build 出软警告。

### F4 — Backup Rotation Index Mapping（Backup 链滚动公式）

**用途**：每次 save_now() 倒序滚动 backup 链（Rule 5.2）。

**公式**（pre = rotation 之前；post = rotation 之后；B_0 = main.res）：

```text
B_4 (pre)        → ⌀ (deleted)
B_{n+1} (post)   = B_n (pre)        for n ∈ {0, 1, 2}
B_0 (post)       = main.res.tmp     # Rule 4 Step 5 atomic rename 后
```

**展开**：`backup_003 (post) ← backup_002 (pre)` / `backup_002 (post) ← backup_001 (pre)` / `backup_001 (post) ← main.res (pre)` / `main.res (post) ← .tmp`。

**边界**：必须**倒序**执行（先删 003 → 002 升 003 → 001 升 002 → main 升 001），否则链中覆盖丢失。每步用 `if dir.file_exists()` 守卫，空洞跳过；I/O 总量 ≤ 4 次 OS metadata-only rename，< 1ms。

### F5 — Orphan Overflow Trigger（孤儿溢出触发条件）

**用途**：LOADING 时聚合各上游 `orphan_count` 决定是否进 AWAITING_PLAYER_CHOICE（Rule 6.1）。

**公式**：

```text
orphan_count_i_clamped = clamp(orphan_count_i, 0, MAX_PER_SYSTEM)   # MAX_PER_SYSTEM = 1000
total_orphans          = Σ_i orphan_count_i_clamped                  # i ∈ {letter_data, scene_manager, ...}
if total_orphans ≥ orphan_overflow_threshold:                        # default θ = 5
    → AWAITING_PLAYER_CHOICE (Rule 6.1)
else:
    → OK_WITH_ORPHAN_QUARANTINE (静默隔离)
```

**变量**：`orphan_count_i` 由各上游 `deserialize()` 返回（letter-data Rule TBD / scene-management Rule 6 LocationID DEPRECATED 协议）；`orphan_overflow_threshold` 是 Tuning Knob。

**边界**：`MAX_PER_SYSTEM=1000` 防恶意上游返 `INT_MAX` 卡死聚合 + 不影响正常路径（典型档孤儿 0-2 个）。

### F6 — Quarantine Filename Uniqueness（Quarantine 文件名唯一性 — BLOCKING fix）

**用途**：保证 D5「旧档绝不静默覆盖」契约，防同秒 / 同 uuid / 同 reason 文件名碰撞导致旧 quarantine 档被覆盖。

**问题**：Rule 6.4 / 10.3 原命名 `<ISO_seconds>_<save_uuid>_<reason>.res`。dev console 连续 `debug_force_quarantine(MANUAL_DEV)` 同秒触发两次 → 文件名完全相同 → 第二次 rename 覆盖第一次 → **旧 quarantine 档丢失**（违反 D5）。

**Fix（命名 spec 微修，回写 Rule 6.4 + 10.3）**：

```text
filename = "{iso_seconds}_{save_uuid_short}_{reason}_seq{NN}.res"
其中 NN = next_unused_seq(quarantine_dir, {iso_seconds}, {save_uuid_short}, {reason})
       = lowest int ≥ 1 such that file_with_seq_NN does not exist
```

**算法**（quarantine_current_save 内部）：

```gdscript
func _next_seq(dir: DirAccess, prefix: String) -> int:
    var n := 1
    while dir.file_exists("%s_seq%02d.res" % [prefix, n]):
        n += 1
    return n
```

**变量**：`save_uuid_short` = `save_uuid` 前 6 字符；`NN` = 2 位补零序号（1..99）。

**例**：第一次 `20261012T213400Z_a8f3b2_NEW_GAME_OVERWRITE_seq01.res` / 第二次同秒 `..._seq02.res`。

**碰撞概率**：`NN` 上限 99 → 同秒同 reason 同 uuid 触发 100 次以上 quarantine 才会 wrap-around；正常路径不可达（quarantine 后 uuid 重置），dev 连压 100 次会触发 push_warning。

**等级**：**BLOCKING** —— 已回写 Rule 6.4 + 10.3 命名 spec（同 GDD 内同步）。

### F7 — Backup Chain Self-Heal Depth（Backup 链空洞自愈深度，NTH）

**用途**：量化玩家手动删 backup 后链空洞自愈速度（Rule 5.3 描述性补充）。

**公式**：

```text
effective_backup_depth(t) = 3 - holes(t)                # holes ∈ {0, 1, 2, 3}
holes(t+1) = max(0, holes(t) - 1)                       # 每次 day_ended save_now() 链向下推进自动填一洞
days_to_full_recovery = holes(t)                        # = 当前空洞数
```

**例**：玩家删 backup_002 + backup_003（剩 main + backup_001）→ holes=2 → 需 2 个 day_ended 才完全恢复 N=3 兜底深度；期间 effective_backup_depth=1 / 2 / 3 单调上升。

**等级**：**NTH** —— descriptive，不影响实现正确性。

### Pillar 联系

- **Pillar 1（温柔接住失败）** —— F1+F2 = 主线程预算 + CI 阈值让"温柔"成为工程硬契约；F6 = 旧档绝不被静默覆盖在文件名层面闭环
- **Pillar 5（家会记住）** —— F3 fingerprint = "家自查记忆边界"；F4 backup chain = "家用三层网兜住记忆"

## Edge Cases

> 格式：每条 = **触发条件** → **期望行为** → 等级 + 测试入口。BLOCKING = 必须实现期覆盖；NTH = 描述性 / 工程兜底。

### 簇 A — Atomic Write 失败

- **A.1** Step 3 写 .tmp 失败（磁盘满）→ 旧 main.res 完整，.tmp 不完整或不存在 → SaveResult.FAIL_DISK_FULL + Rule 3.4 modal → **BLOCKING** / GUT mock + `debug_inject_fail(FAIL_DISK_FULL)`
- **A.2** WorkerThreadPool 派发后任务**从未被调度**（线程池饱和 / 进程异常）→ `_async_in_flight=true` 永久挂起，下次 day_ended 全被守门拒 → SaveSystem 内置 **30s watchdog** 检测 in-flight 超时 → 强制 reset flag + emit `save_completed(FAIL_UNKNOWN)` + dev red toast → **BLOCKING** / 集成测试 mock 派发后 sleep 35s
- **A.3** Step 5 rename 失败但 Step 4 backup rotation 已完成（main 已被改名 backup_001）→ 此刻 main.res 不存在 / .tmp 完整 / backup_001 是上一次成功档 → **启动期 Rule 1 step 4** 检测 main.res 不存在但 backup_001 存在 → 不自动 promote，照原逻辑 has_valid_save=false 报 FAIL_NO_SAVE，让玩家从 [继续] 触发 LOADING → 走 Rule 6 路径 2 backup_001 加载成功 → 玩家失今日进度 → **BLOCKING（与 Rule 5.2 时序协议交叉澄清）** / GUT fault injection
- **A.4** Step 5 rename 之前断电 → 旧 main.res 完整 + .tmp 完整 → 启动期清 .tmp（Rule 1 保守策略）→ **BLOCKING** / 物理拔电 manual playtest
- **A.5** ResourceSaver 返 OK 但实际写入 0 字节（驱动谎报）→ 启动期 Rule 1 step 4 加 size sanity check（< 100 bytes 视 corrupt）→ **NTH**

### 簇 B — Load 错误恢复

- **B.1** main.res 存在但 0 字节 → 归 **FORMAT_CORRUPT** 进 backup 路径 → **BLOCKING** / fixture 0-byte 文件
- **B.2** main.res deserialize 后某 sub-Resource = null（letter_data=null 但 time_calendar OK）→ 归 **FORMAT_CORRUPT**（不归 OK_WITH_ORPHAN_QUARANTINE）→ **BLOCKING** / fixture partial-null 文件
- **B.3** main + 全 backup 都损坏 → 自动 quarantine_current_save(ALL_BACKUPS_CORRUPT) + 弹 Rule 6.5 末行 modal → **BLOCKING** / debug_corrupt 全部
- **B.4** main.res 不存在但 backup 存在 → 直接走路径 2 加载 backup_001 → toast「已回到第 N 天那一页」→ **BLOCKING** / 删 main + GUT
- **B.5** version > CURRENT 玩家点 [取消] → main.res 不动，状态回 IDLE_VALID（同档可被未来更新版本读出）→ **BLOCKING** / fixture v999

### 簇 C — Backup 链异常

- **C.1** 玩家手动删 backup_002 → 链空洞但每文件可独立加载，下次 save 自愈（F7）→ **BLOCKING** / GUT 删文件 + 验证 next save
- **C.2** Bootstrap 期 Day 1-3 backup 链不完整 → Rule 5.4 表 → 不报错不警告 → **BLOCKING** / GUT 多日推进
- **C.3** 玩家把 backup_002 重命名为 backup_001（若先删旧 001）→ 链假装完整但 backup_001 实际是 N-2 → toast 显示数字略偏 → **NTH**（玩家自找）

### 簇 D — Residual 子态

- **D.1** `_post_day_ended` 钩子内崩溃 → main.res 已写但 is_residual 字段=false（钩子在 SaveSystem 完成之后切，但钩子崩溃前未持久化）→ 重启 [继续] 读出 is_residual=false → **玩家发现 ending 后第二天还能继续推进**（违反 Pillar 5）→ **DayManager 启动期自愈**：检测 letter_data 含 ending-trigger letter 已 delivered 且 is_residual=false → 自动修正 is_residual=true + push_warning → **BLOCKING（跨锁 carry-forward → time-calendar Rule 6 / Rule 8 + letter-data ending-trigger letter 标记契约）** / GUT 模拟钩子异常
- **D.2** IDLE_RESIDUAL 状态 day_ended 误触（编程错误）→ Rule 9.2 守门返 FAIL_VALIDATION + dev push_warning，状态不变 → **BLOCKING** / GUT
- **D.3** [新游戏] 在 IDLE_RESIDUAL 二次确认 modal 显示中断电 → 重启 main.res 仍是 residual 档（modal 在 quarantine 之前）→ **BLOCKING（NTH 实质，但需 AC 覆盖）** / manual playtest
- **D.4** 主菜单 [继续观看 ending] / [重启余烬] 点击 → load_latest() 重读同 main.res（is_residual=true）→ 不写 → IDLE_RESIDUAL → **BLOCKING** / GUT

### 簇 E — Hot Reload + Dev Channel

- **E.1** dev 调 letter L23 expiry_days 字段 + reload_resources() → registry 更新但 per_letter_state[L23] runtime 不变 → **NTH**
- **E.2** dev 改 dev_dump.tres 文本字段后下次 save_now() 被覆盖（dev_dump 不可作 source-of-truth）→ **NTH**
- **E.3** dev console 在 IDLE_RESIDUAL 调 save_now() → 守门返 FAIL_VALIDATION（与 D.2 同款守门，但来自 dev 路径）→ **NTH**

### 簇 F — New Game Quarantine

- **F.1** [开始新的] Step 1 quarantine 成功 / Step 2 reset 中途崩溃 → 重启 main.res 不存在 + 子系统 runtime 未持久化 → 等价 FAIL_NO_SAVE，主菜单 [新游戏] 单按钮 → **NTH**（行为正确 + 旧档在 quarantine/ 安全）/ AC 覆盖
- **F.2** 玩家 modal 显示后点 [取消] → main.res 不动 → IDLE_VALID/RESIDUAL 保持 → **BLOCKING** / GUT
- **F.3** dev console 同秒连压 `debug_force_quarantine` 100 次 → F6 _seqNN 上限 99 + push_warning → **BLOCKING** / GUT 100 次循环

### 簇 G — 并发与时序（concurrency & ordering）

- **G.1** 同帧 day_ended 重复 emit（DayManager 上游 bug）→ 第一次进 SAVING / 第二次被 Rule 7.5 守门 → **dev: push_warning + 红 toast；release: silent ignore（不弹 FAIL_VALIDATION modal，因为是上游 bug 不该惊扰玩家）** → **BLOCKING（澄清 Rule 3.4 表的 dev/release 分支，已回写 Rule 3.4）** / GUT mock 重复 emit
- **G.2** SAVING 期间玩家点 [新游戏]（dev console 路径）→ 主菜单 UI 层应在 SAVING 状态 disable 所有按钮 + **D.5 矩阵补「quarantine in SAVING = 守门返 reject」** → **BLOCKING（carry-forward → 主菜单 UX spec）** / GUT
- **G.3** autoload 顺序违反（CI lint 漏检）→ SaveSystem `_ready()` 调 DayManager.is_residual 时 DayManager 未就位 → null 引用 → **try-guard + fallback `is_residual=false` + push_warning + 启动期 4 步自检照样跑** → **BLOCKING** / GUT 改 project.godot 顺序

### 簇 H — 文件系统极端

- **H.1** 杀毒软件锁 main.res（Win Defender 实时扫描）→ rename 返 ERR_BUSY → **retry-with-backoff 3 次 100ms** 仍失败 → 归 FAIL_UNKNOWN → **NTH**
- **H.2** user://save/ 被云同步盘扫描占用 → DirAccess.open 失败 → 归 FAIL_PERMISSION（文案泛化覆盖 busy 情形）→ **NTH**
- **H.3** 只读盘 / quota exceeded → 归 FAIL_PERMISSION → **NTH**

### 簇 I — Schema 漂移与 Migrator

- **I.1** version 同但 fingerprint mismatch 且 sub-Resource 类型变了（int → String）→ deserialize 抛异常 → 走 FORMAT_CORRUPT → backup 同 version 同样损坏 → **Rule 6 路径 2 全 backup 失败时直接走 quarantine + 弹 Rule 6.5 末行 modal** → **BLOCKING** / fixture
- **I.2** Migrator v1→v2 抛异常 → **migrator 必须 atomic**：要么返完整新 root 要么 throw 不动原 root → SaveSystem 捕获 throw → 归 FORMAT_CORRUPT → backup 路径 → **BLOCKING** / 单元测试
- **I.3** 跨多版本链（v1→v3 = v1→v2 + v2→v3）中间步抛异常 → 链式调用顺序 + 失败回滚 spec **留 ADR**（MVP version=1 暂未触发，但 schema 设计期锁协议）→ **BLOCKING（留 ADR / Open Question Q-MIG-1）**
- **I.4** Godot 引擎升级后 sub-Resource 类型 class_name 改 → ResourceLoader 找不到类 → FORMAT_CORRUPT → 已被 6.3 覆盖 → **NTH**

### 簇 J — 玩家行为异常

- **J.1** 玩家 LOADING 期间连点 [继续]（< 200ms 多次）→ **主菜单 UI 层 disable [继续] 按钮直到 load_completed signal 到达**（UI 契约硬锁，不依赖 SaveSystem 守门）→ **BLOCKING（carry-forward → 主菜单 UX spec）** / manual playtest 快速点击
- **J.2** 玩家改本机系统时钟到过去 → saved_at_iso UTC 倒退 → Rule 2.4 字段不参与逻辑 → 行为正确 → **NTH**
- **J.3** 主菜单期间杀进程（Alt+F4）→ 无任何写动作 → 行为正确 → **NTH**

### 簇 K — Async I/O 竞态（race conditions）

- **K.1** WorkerThreadPool 任务派发后玩家 quit-to-desktop → 任务中断 → .tmp 残留 → 启动期清 → 旧 main 完整 → 玩家失今日进度 → **BLOCKING（NTH 实质，需 AC 覆盖 quit 边界）** / manual quit during fade
- **K.2** save_completed(OK) 异步到达时主线程已切到 IDLE_RESIDUAL（D.1 carry-forward 钩子完成）→ handler 应忽略已过时 result，不覆盖 _last_save_result → **加状态版本号 / state token 防 stale signal**：每次状态切换 inc `_state_token`，handler 比对到达时 token = 派发时 token 才接受 → **BLOCKING** / GUT mock async
- **K.3** save_completed(FAIL) 异步到达，主线程已切 IDLE_NO_SAVE（quarantine 已发生）→ silent drop（**不**弹 modal）→ handler 检查当前状态 ∈ {IDLE_VALID, IDLE_RESIDUAL, SAVING} 才 emit UI → **BLOCKING** / GUT

### 测试矩阵建议（实现期落地引用）

| 边界 | 自动化（GUT/集成）| Manual playtest | Dev fault injection |
|---|---|---|---|
| A.1-A.5 / B.1-B.5 | ✓（mock FS / fixture） | A.4 物理拔电 | debug_inject_fail / debug_corrupt_main_res |
| C.1-C.3 | ✓ | — | rm backup_xxx |
| D.1（钩子崩溃自愈） | ✓ | D.3 modal 拔电 | — |
| F.3 / G.1-G.3 | ✓ | — | dev console |
| I.1-I.3 | ✓（fixture v1/v2） | — | CorruptMode.FINGERPRINT_DRIFT 新增 |
| J.1 | — | ✓（快速点击 [继续]） | — |
| K.1-K.3 | ✓（mock async） | K.1 quit during fade | — |

**新增 dev API**（已回写 Rule 8.3）：`CorruptMode` enum 加 `TRUNCATE_ZERO` / `NULL_SUB_RESOURCE` / `FINGERPRINT_DRIFT` / `CLASS_RENAME` 共 4 mode。

### Carry-forward 跨锁汇总（本节新增）

1. **D.1 → time-calendar Rule 6 / Rule 8 + letter-data**：DayManager 启动期自愈检测「letter_data 含 ending-trigger letter delivered 且 is_residual=false」→ 自动修正 is_residual=true。需 letter-data 提供「该 letter 是否为 ending-trigger」的标记 API；time-calendar Rule 6 / Rule 8 加自愈 spec
2. **G.2 + J.1 → 主菜单 UX spec**：主菜单 UI 在 SAVING / LOADING / AWAITING_PLAYER_CHOICE 状态下 disable 所有按钮（[继续] / [新游戏] / [继续观看 ending] / [重启余烬]）；连点防御 = 监听 `load_completed` / `save_completed` 信号 enable
3. **I.3 → Open Question Q-MIG-1**：跨多版本 migrator 链失败回滚 spec 留 ADR，MVP version=1 不触发
4. **CorruptMode 新增 4 mode → Rule 8.3 dev API 已回写**

## Dependencies

### 上游依赖（save-load **依赖**谁）

| 上游 | 接口 | 依赖性质 | 备注 |
|---|---|---|---|
| **time-calendar (DayManager autoload)** | `register_priority_listener("day_ended", LOWEST=999, ...)` / `is_residual: bool` / `serialize() -> TimeCalendarSaveData` / `deserialize(...)` / `reset_to_day_one()` *(carry)* / `_post_day_ended` 钩子契约 | **硬依赖** —— save_now() 唯一触发源 + residual 守门读 + typed sub-Resource | time-calendar Rule 7 / Rule 8 / Rule 6 锁；carry-forward D.1 自愈协议待补 |
| **letter-data (LetterDataSystem autoload)** | `serialize() -> LetterDataSaveData` / `deserialize(data) -> {orphan_count}` / `reload_letter_registry()` *(carry)* / `reset_to_initial()` *(carry)* / ending-trigger letter 标记 *(carry, D.1)* | **硬依赖** —— typed sub-Resource | letter-data § Save / Load Serialization / Rule TBD orphan_count 协议；letter-data ≤ 0.7ms serialize P95 跨锁 AC 待加 |
| **scene-management (SceneManager autoload)** | `serialize() -> SceneManagerSaveData` / `deserialize(data) -> {orphan_count}` / `reload_location_paths()` *(carry)* / `reset_to_initial_location()` *(carry)* / `transition_to(LocationID, TransitionStyle)` | **硬依赖** —— typed sub-Resource + 新游戏 reset 后场景切换 | scene-management Rule 6 / Rule 7 D6 锁 |
| **Godot 4.6 引擎 API** | `ResourceSaver.save() with FLAG_COMPRESS` / `ResourceLoader.load()` / `ResourceLoader.clear_cache()` *(Q-RL-1 待验证)* / `DirAccess.rename_absolute()` / `DirAccess.file_exists/rename/remove` / `WorkerThreadPool.add_task()` / `FileAccess` / `Time.get_datetime_string_from_system(true)` / `Time.get_unix_time_from_system()` (F6 _seqNN) / `OS.is_debug_build()` / `OS.has_feature()` | **硬依赖** —— 引擎层 atomic rename + 工作线程池 | docs/engine-reference/godot/VERSION.md 4.6；4.5 起 ResourceLoader API 有变化（Q-RL-1） |
| **godot-specialist code review 规则** | grep `user://save` 在非 save_system.gd 出现 → reject / autoload 顺序 lint / 工作线程禁触 SceneTree 静态检查 | **流程依赖** —— 工程契约靠 review 卡 | Rule 1 / Rule 7.4 / Rule 8.3 |

### 下游依赖（**谁依赖** save-load）

| 下游 | 调用接口 | 依赖性质 | 备注 |
|---|---|---|---|
| **主菜单 UI**（MVP，UX spec 待设计） | `has_valid_save()` / `load_latest()` / `quarantine_current_save()` / `handle_new_game_confirmed()` / 订阅 `save_completed` / `load_completed` 信号 | **硬依赖** —— [继续] 亮灭 + 4 按钮 onclick 路径 | carry-forward G.2 + J.1：UI 在 SAVING/LOADING/AWAITING 状态 disable 按钮 |
| **game-flow 主流程脚本** | autoload 顺序在 SaveSystem 之后 | 硬依赖 —— 启动顺序 | Rule 1 |
| **dev console**（dev build 限定） | `reload_resources()` / `dev_dump_now()` / `debug_inject_fail()` / `debug_corrupt_main_res()` / `debug_force_quarantine()` / `debug_print_state()` | **dev 依赖** —— release 完全删除 | Rule 8.3 + CorruptMode 4 新 mode |
| **CI 性能测试 runner** | `tests/perf/save_perf_test.gd` 调 `save_now()` 100 次 + 比对 baseline.json | 流程依赖 | F1 + F2 + Rule 7.3 |
| **QA fault injection** | debug_inject_fail / debug_corrupt_main_res 按 Edge Cases 测试矩阵触发 | dev 依赖 | Section F 测试矩阵 |
| **未来 stateful 系统**（resident-profile / keepsake / weather / inner-monologue / journal-book） | 推 SaveData root CURRENT_VERSION + 加 `@export var <slug>` 字段 + 实现 5 行接口模板（serialize / deserialize / reload_xxx_registry / reset_to_initial） + 申报 ≤ 0.7ms serialize P95 | **设计期硬依赖** —— 接入流程锁定 | Rule 2.1 + I.1 上游矩阵末备注 |

### Non-Dependencies（明确**不**依赖）

| 系统 / 概念 | 为什么不依赖 |
|---|---|
| **InputHandler** | save_now() 由 day_ended 信号驱动，不读输入；任何"玩家点击"都先经 time-calendar / 主菜单 UI 转译 |
| **AudioManager / VFX** | save / load 无音画反馈（Pillar 5 隐形契约）；错误 modal 走 UI 层标准音效，不由 SaveSystem 触发 |
| **Analytics / Telemetry**（如未来引入） | SaveResult 不上报远端，本地日志由 SaveSystem 自己 print |
| **Steam Cloud / Steam SDK** | D8 推迟 Target tier；MVP 不集成；未来引入需 ADR 评估 atomic rename + cloud sync 兼容性 |
| **场景节点（NPC / 物件 / UI 元素）** | 任何场景节点禁止直接读写 `user://save/`；状态必须经所属 stateful 系统的 typed sub-Resource 表达 |
| **Save migration runtime（v1 only）** | MVP CURRENT_VERSION=1，无 migrator 函数；未来 v2 时单独 ADR（Q-MIG-1） |

### 双向依赖声明合规检查

按设计文档规则「Dependencies must be bidirectional — if system A depends on B, B's doc must mention A」核对：

| 上游 | 上游 GDD 是否声明 save-load 为下游 | 状态 |
|---|---|---|
| time-calendar | Dependencies § 下游 10 已含 save-load + Rule 7 typed Resource 声明 | ✓ |
| letter-data | Dependencies § Save/Load 上游声明 + § L.4 typed Resource 声明 | ✓（letter-data ≤ 0.7ms serialize AC 跨锁待加） |
| scene-management | Rule 7 D6 typed Resource provisional contract for save-load | ✓ |

> 三上游 GDD 已在各自 Approved 节声明本系统为下游，本节作为聚合方反向声明完整对齐。

### Pillar 联系

- **Pillar 5（家会记住）** —— 三上游 + 一引擎 + 五未来系统 = 「家的记忆是所有 stateful 系统的总和」；依赖图收敛到一个 SaveData root
- **Pillar 1（温柔接住失败）** —— Non-Deps 明确切线 = 「玩家不会因为 audio / vfx / 场景节点偷写存档而出现奇怪的状态泄漏」

## Tuning Knobs

### H.1 工程预算 Knobs（CI 监控锚点）

| Knob | 默认 | 安全范围 | 影响 | 谁可调 / 改动门槛 |
|---|---|---|---|---|
| `T_HARD_CEILING_MS` | 5.0 | [3.0, 8.3] | 主线程同步硬上限；超 = 单帧 lag-spike → CI 卡 | technical-director ADR；不允许 release 期 bump |
| `t_serialize_p95_target` | 1.4 ms | [0.7, 2.0] | A 阶段子预算 | 性能优化 PR 可降；新功能 PR 升 > 20% 触发 F2 卡 |
| `t_build_p95_target` | 1.1 ms | [0.5, 1.5] | B 阶段子预算 | 同上 |
| `t_dispatch_p95_target` | 0.05 ms | [0.01, 0.1] | C 阶段子预算 | 同上 |
| `t_signal_p95_target` | 0.02 ms | [0.01, 0.05] | G 阶段子预算 | 同上 |
| `regression_threshold_ratio` | 1.20 | [1.10, 1.50] | F2 CI 回归卡门槛 | technical-director ADR；polish 期可松到 1.30 |
| `p99_lag_spike_ceiling_ms` | 8.3 | 锁死 = time-calendar Rule 8 半帧契约 | F2 lag-spike 卡 | **不可调**（与 time-calendar 同步锁） |
| `serialize_per_system_ceiling_ms` | 0.7 | 锁死 | 每个 stateful 系统 serialize() 硬上限 | 新系统接入 ADR |

### H.2 文件系统 / 兜底 Knobs

| Knob | 默认 | 安全范围 | 影响 | 谁可调 |
|---|---|---|---|---|
| `BACKUP_COUNT` | 3 | [1, 9] | Rule 5.1 滚动 backup 数；越大磁盘越占 | technical-director ADR；建议保 3（磁盘 ≤ 1MB） |
| `orphan_overflow_threshold` | 5 | [1, 50] | Rule 6.1 / F5 触发 AWAITING_PLAYER_CHOICE 阈值 | game-designer + qa-lead；polish 期玩家测试后调 |
| `MAX_PER_SYSTEM` (orphan clamp) | 1000 | [100, 10000] | F5 防恶意上游卡死聚合 | technical-director ADR |
| `async_watchdog_timeout_ms` | 30000 | [5000, 60000] | Edge A.2 in-flight 超时 reset；过短 = 慢盘误报 | technical-director ADR |
| `retry_with_backoff_count` | 3 | [1, 10] | Edge H.1 杀毒锁文件重试次数 | godot-specialist |
| `retry_with_backoff_interval_ms` | 100 | [50, 500] | Edge H.1 重试间隔 | 同上 |
| `size_sanity_min_bytes` | 100 | [50, 500] | Edge A.5 0 字节驱动谎报检测下限 | godot-specialist |

### H.3 Schema / 命名空间 Knobs

| Knob | 默认 | 安全范围 | 影响 | 谁可调 |
|---|---|---|---|---|
| `CURRENT_VERSION` | 1 | int ≥ 1 | Rule 2.2 双锚点；每次 schema-break 推 +1 | 上游 GDD Approved + ADR 推 |
| `MIN_SUPPORTED_VERSION` | 1 | 1 ≤ x ≤ CURRENT_VERSION | Rule 2.2 兼容窗口下界；只升不降 | technical-director + creative-director 双签 ADR |
| `save_uuid_short_length` | 6 | [4, 12] | F6 quarantine 文件名 uuid 截取长度 | 不建议改（会破文件名一致性） |
| `seq_max` | 99 | [99, 999] | F6 _seqNN 上限；超即 push_warning | dev-only 路径触发，不建议改 |
| `fingerprint_length_hex` | 16 | [8, 32] | F3 schema_fingerprint 输出长度 | 不建议改（碰撞概率已足够） |
| `STATIC_SLOTS` *(受控列表)* | `["letter_data", "time_calendar", "scene_manager"]` | 新增系统时手动加 | F3 fingerprint 静态列表 + Rule 2.1 root 槽 | 上游新 GDD Approved 时同步 |

### H.4 Quarantine 保留策略 Knobs

| Knob | 默认 | 影响 | 谁可调 |
|---|---|---|---|
| `quarantine_retention_days` | -1（永久保留） | Rule 6.4 末锁 / Rule 10.4 — 玩家事后翻回旧档语境 | game-designer；Polish 期可考虑 365 天软上限（极端硬盘空间问题） |
| `quarantine_dir_size_warn_mb` | 100 | dev console 启动期日志警告（非阻塞） | technical-director |

### H.5 不可调 list（设计期硬锁）

以下值**不可作为运行时 Tuning Knob 暴露**，改动 = schema-break 或 Pillar 违反：

- **save 时机** = 唯一 day_ended LOWEST=999（Rule 3.1）—— 任何"manual save / quicksave / auto-save-on-interval"都违反 Pillar 5
- **存档槽数** = 1（D2 锁）—— 不开放多 slot 选项
- **atomic write 协议** = .tmp + rename（Rule 4）—— 不可换为直接覆盖 / 不可关闭
- **单 main.res 文件** = 不允许拆分多文件分片存档（schema 一致性）
- **dev_dump.tres 路径** = 锁死 `user://save/dev_dump.tres`（Rule 8.2）—— 不可改路径避免与 main 路径混淆
- **autoload 顺序** = DayManager + 三上游 < SaveSystem < game-flow（Rule 1）—— project.godot CI lint 卡

### H.6 跨锁 Knobs（与其他 GDD 共享）

| Knob | 当前 GDD | 跨锁 GDD | 协议 |
|---|---|---|---|
| `p99_lag_spike_ceiling_ms = 8.3` | 本 GDD F2 | time-calendar Rule 8 § Perf Budget | 锁死同值；任何一方改需双方 ADR 双签 |
| `serialize_per_system_ceiling_ms = 0.7` | 本 GDD F1 + I.1 | letter-data § Save / Load Serialization / time-calendar Rule 7 / scene-management Rule 7 | 每上游硬契约 ≤ 0.7ms serialize P95；新系统接入 ADR |
| `orphan_overflow_threshold = 5` | 本 GDD F5 | letter-data Rule TBD（orphan_count 协议） / scene-management Rule 6（LocationID DEPRECATED 协议） | 三方共享聚合阈值 |
| `STATIC_SLOTS` 列表 | 本 GDD H.3 | 三上游 GDD（letter_data / time_calendar / scene_manager 三 sub-Resource class 命名） | 槽名硬契约，rename = schema-break |

### H.7 Player-Exposed Knobs（玩家可见）

**无**。本系统是基础设施层，所有 knob 都是工程 / 设计期值，玩家 Settings 菜单**不**暴露任何 save-load knob。

> 设计理由：玩家不应被「我要不要存档」「存档间隔多长」等问题打扰（Pillar 1 + Pillar 5 隐形契约）。任何想"控制存档行为"的玩家诉求都暗示 Pillar 违反，应回到设计层重新审视。

### Pillar 联系

- **Pillar 1（温柔接住失败）** —— H.5 不可调 list 锁死了"玩家不被存档管理打扰"的硬约束；H.7 无玩家暴露 = 玩家彻底放手
- **Pillar 5（家会记住）** —— H.6 跨锁 knob 让多个系统共享同一记忆契约；H.4 quarantine 永久保留 = "家不丢东西"

## Visual/Audio Requirements

> **核心原则（Pillar 5）**：save / load **本身**没有可见 / 可听反馈。**玩家应感觉不到 SaveSystem 的存在**。本节钩子契约几乎全是「**否定式**」：明确**不**触发什么音画。

### I.1 Visual 钩子契约

| 时机 | 玩家可见 | 反例（**不**应出现） |
|---|---|---|
| `save_now()` 主线程同步阶段（≤5ms） | **完全无视觉反馈** | ❌ "正在保存..." 进度条 / loading spinner / save icon 闪烁（节奏感 2 工程实现） |
| WorkerThreadPool async I/O 进行中 | **完全无视觉反馈** | ❌ 任务栏图标变化 / 屏幕角落 indicator |
| `save_completed(OK)` 信号 | **无 UI** | ❌ "已保存" toast / 绿色 check 图标 |
| `save_completed(FAIL_*)` 信号 | Rule 3.4 modal（温柔文案，深色蒙层）+ Pillar 1 语言契约 | ❌ 红色"错误"图标 / "崩溃""失败""丢失"字眼（Rule 6.5 锁） |
| `load_latest()` 期间 | 主菜单短暂"读取中"（< 200ms 不可见）；超 200ms 显示渐入 spinner | ❌ "Loading..." 文字（用图标替代，避免技术感） |
| `OK_FROM_BACKUP` 自动恢复 | 屋内淡入 toast「已回到第 N 天那一页。」2s 后消失（Rule 6.5）；视觉风格 = 温柔的小卡片，不打断场景 | ❌ 弹窗 / 阻塞 modal / 警告色调 |
| `AWAITING_PLAYER_CHOICE` modal | 主菜单深色蒙层 + Rule 6.5 文案 + 两按钮 | ❌ 屏幕震动 / 红色边框 / 紧迫感动画 |
| 进入 `IDLE_RESIDUAL` 场景（首次） | 由 scene-management 处理；SaveSystem 不触发任何视觉 | ❌ "Game Saved (Final)" 之类的提示 |

### I.2 Audio 钩子契约

| 时机 | 玩家可听 | 反例 |
|---|---|---|
| 任何 save 路径 | **完全静音** | ❌ "保存成功"音效 / 磁盘音 / 写字音（Pillar 5 隐形契约） |
| 任何 load 路径（OK / OK_FROM_BACKUP） | **完全静音**（场景音响接管） | ❌ "Loaded" 提示音 / chime |
| `OK_FROM_BACKUP` toast 渐入 | 仅 UI 层标准 toast 音（极轻，与正常 toast 同款），由 UI 层 AudioManager 触发，**不由 SaveSystem 触发** | ❌ SaveSystem 自己 play 音效 |
| `AWAITING_PLAYER_CHOICE` modal 弹出 | UI 层标准 modal 音（极轻），同上由 UI 层触发 | ❌ 警告音 / 错误音 |
| `FAIL_*` modal | UI 层标准 modal 音；不引入特殊 fail 音 | ❌ 重低音 / 警报音（Pillar 1 温柔语言契约的听觉版） |

### I.3 Asset Spec 钩子（与 art-bible 对接）

| 资产 | 用途 | art-bible 接入 |
|---|---|---|
| **温柔 toast 卡片**（OK_FROM_BACKUP / 文案 < 30 字） | Rule 6.5 / I.1 表 | art-bible UI / 玻璃卡片层；与 letter-data toast / time-calendar walk-home toast **同一资产族** |
| **深色蒙层 modal**（AWAITING / FAIL） | Rule 6.5 / Rule 10.2 / I.1 表 | art-bible 对话 modal **同一资产族** |
| **dev red toast**（FAIL_VALIDATION / push_warning） | Rule 3.4 / Edge G.1 dev 分支 | art-bible dev tools 风格（仅 dev build 可见，可视觉风格自由，不进 release） |

### I.4 Pillar 联系

- **Pillar 5（家会记住）** —— 静音 + 无视觉反馈 = 玩家从不知道家在记什么；记忆是隐形的
- **Pillar 1（温柔接住失败）** —— 失败 modal 资产族复用对话 modal = 错误信息看起来像家里的便笺，不像系统报错

## UI Requirements

### J.1 主菜单按钮契约（与主菜单 UX spec 跨锁）

主菜单按钮可见性 / 可点性是 SaveSystem 状态机的**直接 UI 投影**：

| State | [继续] | [新游戏] | [继续观看 ending] | [重启余烬] |
|---|---|---|---|---|
| BOOT | 灰 | 灰 | 灰 | 灰 |
| IDLE_NO_SAVE | **灰** | **可点** | 不可见 | 不可见 |
| IDLE_VALID | **可点** | **可点**（→ 二次确认） | 不可见 | 不可见 |
| IDLE_RESIDUAL | **可点**（→ residual 场景） | **可点**（→ 二次确认 + residual 文案） | **可点** | **可点** |
| SAVING | （主菜单不可达） | （不可达） | （不可达） | （不可达） |
| LOADING | **disable**（连点防御 J.1） | **disable** | **disable** | **disable** |
| AWAITING_PLAYER_CHOICE | **disable**（modal 蒙层下） | **disable** | **disable** | **disable** |

> **carry-forward → 主菜单 UX spec**：UI 在 LOADING / AWAITING / SAVING 状态 disable 全部按钮；监听 `save_completed` / `load_completed` enable

### J.2 CanvasLayer 层级硬契约（与 scene-management UI 节同款）

| Layer | 内容 | 来源 |
|---|---|---|
| 100 (default) | 场景内容 / 主菜单背景 | scene-management |
| 200 | toast 层（OK_FROM_BACKUP 等温柔提示） | UI 层 |
| 300 | modal 层（AWAITING / FAIL / Rule 10 二次确认） | UI 层 |
| 400 (dev only) | dev red toast / push_warning 视觉 | dev tools |

> save-load **不直接持有任何 CanvasLayer 节点** —— 所有 UI 通过信号 → UI 层订阅 → UI 层渲染。SaveSystem 是 autoload 单例，无 visual node。

### J.3 文案契约（Rule 6.5 + Rule 10.2 + Pillar 1）

**已锁文案占位**（narrative-director 在 polish 期最终签字，本节为占位 + 语言契约）：

| 触发 | 文案占位 |
|---|---|
| OK_FROM_BACKUP toast | 「已回到第 N 天那一页。」 |
| version too new modal | 「这份存档来自更新后的游戏版本。要把它移到一边，开新的吗？」 |
| version too old modal | 「这份存档来自较早的版本，无法读出。要把它移到一边，开新的吗？」 |
| orphan overflow modal | 「这份存档引用了一些不存在的内容，可能游戏文件被修改过。要尝试读取吗？」 |
| FAIL_ALL_BACKUPS_CORRUPT modal | 「我没能从这份存档里读到任何完整的东西。它被小心收起来了。」 |
| FAIL_DISK_FULL modal | 「磁盘空间不足，本日进度未存。建议清理后从主菜单 [继续]。」 |
| FAIL_PERMISSION modal | 「无法写入存档目录。请检查游戏权限。」 |
| FAIL_UNKNOWN modal | 「出了点小意外，本日进度未存。详情可见日志，明天再来一次。」 |
| [新游戏] 二次确认（普通） | 「你已经有一个秋天在路上。如果开始新的，这个秋天会被小心收起来，等你想看的时候还能找到。」 |
| [新游戏] 二次确认（residual） | 「你已经走完一个秋天。如果开始新的，那个秋天会被小心收起来，等你想回去看的时候还能找到。」 |

**绝不出现的词**：error / 错误 / failed / corrupt / 损坏 / lost / 丢失 / 删除 / 覆盖 / 替换。

### J.4 按钮文案契约（防误点）

| 按钮 | label | 反例（**禁用**） |
|---|---|---|
| 二次确认通过 | [开始新的] | ❌ [确定] / [OK] / [继续] |
| 二次确认取消 | [取消] | — |
| version mismatch 通过 | [移到一边，新开始] | ❌ [覆盖旧档] / [删除并重启] |
| orphan overflow 尝试 | [尝试读取，隔离失效] | ❌ [继续] / [忽略错误] |
| FAIL_DISK_FULL | [我去清理] / [继续游玩，下次再试] | ❌ [重试] / [稍后] |

### J.5 Pillar 联系

- **Pillar 1** —— 按钮 label 包含动作语义（[开始新的] 而非 [确定]）= 防误点；文案禁用词列表 = 工程事故被语言层"接住"
- **Pillar 5** —— 主菜单 4 按钮可见性矩阵 = 状态机的玩家可见投影；玩家从主菜单看到的就是家此刻能做什么

## Acceptance Criteria

> 格式：`AC-X.Y [BLOCKING/NTH] <断言> — 测试入口；触发；期望`。BLOCKING = 实现期必过；NTH = Polish 期描述性。引用 Rule N / F N / Edge X.Y 不再重复设计。

### AC 簇 1 — Identity / Autoload / Bootstrap（Rule 1）

- **AC-1.1** [BLOCKING] SaveSystem 注册为 Godot autoload 单例 `class_name SaveSystem`，全局唯一可达 — 测试入口：GUT；触发：`get_node("/root/SaveSystem")`；期望：返非 null 且与类引用同实例。
- **AC-1.2** [BLOCKING] autoload 加载顺序：DayManager + LetterDataSystem + SceneManager < SaveSystem < game-flow — 测试入口：CI lint（解析 `project.godot` autoload 段）；触发：每 PR；期望：顺序违规 → CI 卡。
- **AC-1.3** [BLOCKING] `_ready()` 4 步自检按 1→2→3→4 顺序执行且任一步失败不抛 — 测试入口：GUT；触发：mock `user://save/` 不可创建；期望：步 1 失败仍 emit ready 信号，`has_valid_save()` 返 false 且日志含 4 条 step 行。
- **AC-1.4** [BLOCKING] step 2 扫 `*.tmp` 残留 → 直接删除 + 日志 `[SaveSystem] cleaned N stale .tmp files` — 测试入口：GUT；触发：fixture 预置 2 个 `.tmp`；期望：启动后 0 个 `.tmp`，日志 N=2。
- **AC-1.5** [BLOCKING] step 3 扫超额 backup（>3）按 mtime 最旧删 — 测试入口：GUT；触发：fixture 5 个 `backup_*.res`；期望：启动后剩 3 个，被删 2 个 mtime 最早。
- **AC-1.6** [BLOCKING] 公开 API 共 6 个（save_now / load_latest / has_valid_save / quarantine_current_save / reload_resources / get_last_save_result）+ 3 信号；不存在 `save_partial / save_letter / save_async` — 测试入口：GUT 反射；期望：API 名集合精确匹配。
- **AC-1.7** [BLOCKING] 非 `save_system.gd` 文件 grep 出现 `user://save` 字面量 → CI reject — 测试入口：CI grep；期望：违例文件输出 + exit 非 0。
- **AC-1.8** [BLOCKING] `has_valid_save()` 在 BOOT 期间被调返 false（非阻塞、非异常）— 测试入口：GUT；期望：返 false，无 push_error。

### AC 簇 2 — Root Schema / Versioning / Fingerprint（Rule 2 + F3）

- **AC-2.1** [BLOCKING] `SaveData extends Resource` 含 4 元数据 + 3 sub-Resource 槽 — 测试入口：GUT 反射 `get_property_list()`；期望：精确字段集合。
- **AC-2.2** [BLOCKING] 槽名 snake_case 锁死，rename 任一槽 → CI lint 卡 — 测试入口：CI；期望：rename PR exit 非 0。
- **AC-2.3** [BLOCKING] `loaded.version > CURRENT_VERSION` → PENDING_PLAYER_CHOICE + VERSION_TOO_NEW modal，main.res 不动 — 测试入口：GUT fixture v999；期望：modal emit + 文件 mtime/size 不变。
- **AC-2.4** [BLOCKING] `loaded.version < MIN_SUPPORTED_VERSION` → PENDING_PLAYER_CHOICE + VERSION_TOO_OLD modal — 测试入口：GUT fixture v0；期望：同上。
- **AC-2.5** [BLOCKING] `MIN ≤ version < CURRENT` → 链式 migrator → OK_WITH_MIGRATION — 测试入口：GUT fake migrator；期望：fake migrator 调用次数 = `CURRENT - loaded`。
- **AC-2.6** [BLOCKING] `compute_fingerprint()` 确定性：固定 fixture 多次调用返同值 — 测试入口：GUT 单元测试；期望：fingerprint 完全确定。
- **AC-2.7** [BLOCKING] dev build：fingerprint mismatch → 黄 toast + 日志，**不**触发 backup / quarantine — 测试入口：GUT；期望：load 仍成功，toast emit。
- **AC-2.8** [BLOCKING] release build：fingerprint mismatch → 仅日志一行，无 UI — 测试入口：GUT release flag；期望：UI 信号未 emit。
- **AC-2.9** [BLOCKING] `saved_at_iso` / `save_uuid` 不参与任何比较 / 排序 / fingerprint — 测试入口：grep + GUT；触发：mutate 二字段；期望：load 行为不变。
- **AC-2.10** [BLOCKING] `STATIC_SLOTS` 列表与 `SaveData` `@export` 集合一致 — 测试入口：GUT 反射对比；期望：差集 = ∅。

### AC 簇 3 — Save Trigger / day_ended LOWEST=999（Rule 3）

- **AC-3.1** [BLOCKING] SaveSystem 注册 `day_ended` listener 唯一一次，priority = LOWEST(999) — 测试入口：GUT 反射 listener 表；期望：精确 1 条 LOWEST listener。
- **AC-3.2** [BLOCKING] day_ended emit → save_now() 最后执行（在 HIGHEST=0 / NORMAL=100 之后）— 测试入口：GUT 多 listener 计 order；期望：SaveSystem callback 序号 == listener 总数。
- **AC-3.3** [BLOCKING] save_now() 立即返 SaveResult.PENDING — 测试入口：GUT；期望：返值 = PENDING 且 `_async_in_flight=true`。
- **AC-3.4** [BLOCKING] 主线程同步阶段 P95 ≤ 5.0 ms（100 次循环）— 测试入口：`tests/perf/save_perf_test.gd`；期望：P95 ≤ baseline × 1.20 且 ≤ 5.0 ms。
- **AC-3.5** [BLOCKING] 不存在 manual save / quicksave / interval auto-save 入口 — 测试入口：CI grep；期望：仅 day_ended + dev console 路径调 save_now()。
- **AC-3.6** [BLOCKING] FAIL_* → 弹 Rule 3.4 modal，**day_ended 后续 fade / pre_day 不被阻塞** — 测试入口：GUT + debug_inject_fail；期望：信号链照常完成 + modal emit。
- **AC-3.7** [BLOCKING] 失败后旧 main.res mtime / size / SHA256 完全不变 — 测试入口：GUT；期望：文件三特征 == 之前快照。

### AC 簇 4 — Atomic Write Protocol（Rule 4）

- **AC-4.1** [BLOCKING] save 流程严格 6 步（serialize → build → dispatch → write .tmp → rotate → atomic rename）— 测试入口：GUT mock；期望：步骤序列匹配。
- **AC-4.2** [BLOCKING] 不变量：任意时刻 `user://save/main.res` 要么不存在，要么完整可被 `ResourceLoader.load()` 解析 — 测试入口：fault injection；期望：无半档。
- **AC-4.3** [BLOCKING] `.tmp` 写入失败 → 旧 main.res 完整 + emit FAIL_DISK_FULL/PERMISSION — 测试入口：GUT mock ERR_FILE_NO_SPACE；期望：旧档不变、result 正确。
- **AC-4.4** [BLOCKING] rename 之前断电 → 重启清 .tmp + main.res 仍是上一日 — 测试入口：集成测试 SIGKILL；期望：启动后状态正确。
- **AC-4.5** [BLOCKING] rename 后崩溃 → 新 main.res 完整 + .tmp 已不存在 — 测试入口：GUT；期望：sample 文件 = 新档。
- **AC-4.6** [BLOCKING] 失败矩阵 7 行（Rule 4.3 表）每行有 GUT 测试 — 测试入口：GUT；期望：7 个测试函数全 pass。
- **AC-4.7** [BLOCKING] save_completed 信号由 `call_deferred` emit 到主线程，不在工作线程内直接 emit — 测试入口：GUT 监听信号 thread_id；期望：emit 来自主线程。

### AC 簇 5 — Backup Rotation（Rule 5 + F4 + F7）

- **AC-5.1** [BLOCKING] rotation 倒序：删 003 → 002→003 → 001→002 → main→001 — 测试入口：GUT 5 文件 fixture；期望：rotation 后链文件序号正确，无内容丢失。
- **AC-5.2** [BLOCKING] 文件总数硬上限 = 4（main + 3 backup）— 测试入口：GUT 长跑 10 次 save；期望：每次 save 后 ≤ 4。
- **AC-5.3** [BLOCKING] rotation 失败不抛、不中断主流程；新 main.res 仍能写入 — 测试入口：GUT mock rename 失败；期望：save_completed=OK、链可能空洞。
- **AC-5.4** [BLOCKING] Bootstrap 期 Day 1-3 backup 链不完整为正常状态，无 push_error — 测试入口：GUT 推 3 日；期望：D1 main only、D2 main+001、D3 main+001+002。
- **AC-5.5** [BLOCKING] backup 链空洞下一次 save 自愈（F7 holes 单调降 1）— 测试入口：GUT；期望：1 day 后 holes 减 1。
- **AC-5.6** [BLOCKING] backup_*.res 不参与 hot reload / fingerprint / Steam Cloud / 玩家可见 UI — 测试入口：grep + GUT；期望：仅 Rule 6 load_latest 路径访问。
- **AC-5.7** [BLOCKING] rotation I/O ≤ 4 次 metadata-only rename，P95 < 1 ms — 测试入口：perf test。

### AC 簇 6 — Layered Error Recovery（Rule 6 + F5）

- **AC-6.1** [BLOCKING] LoadResult enum 7 值 + QuarantineReason enum 6 值精确匹配 Rule 6.2 — 测试入口：GUT 反射。
- **AC-6.2** [BLOCKING] main.res FORMAT_CORRUPT → 自动尝试 backup 001→002→003，第一个成功的 apply + OK_FROM_BACKUP toast — 测试入口：GUT debug_corrupt_main_res(TRUNCATE)；期望：load 成功 + toast「已回到第 N 天那一页」。
- **AC-6.3** [BLOCKING] main + 全 backup 损坏 → 自动 quarantine(ALL_BACKUPS_CORRUPT) + FAIL_ALL_BACKUPS_CORRUPT modal — 测试入口：GUT 全 corrupt；期望：modal emit + main.res 已移到 quarantine/。
- **AC-6.4** [BLOCKING] FAIL_NO_SAVE → 主菜单 [继续] 灰，**不**弹 modal — 测试入口：GUT 空 user://save/；期望：has_valid_save=false + 无 UI。
- **AC-6.5** [BLOCKING] orphan total ≥ threshold(5) → AWAITING_PLAYER_CHOICE；< threshold → OK_WITH_ORPHAN_QUARANTINE 静默 — 测试入口：GUT mock orphan_count；期望：边界 4/5/6 分别行为正确。
- **AC-6.6** [BLOCKING] orphan_count 聚合 clamp 到 [0, MAX_PER_SYSTEM=1000] — 测试入口：GUT mock 上游返 INT_MAX；期望：聚合 ≤ 3 × 1000。
- **AC-6.7** [BLOCKING] quarantine 是 rename 不复制 — 测试入口：GUT；期望：磁盘 delta ≈ 0；耗时 < 1 ms。
- **AC-6.8** [BLOCKING] quarantine 文件不被 load_latest() 自动触达 — 测试入口：grep；期望：load 路径无 `quarantine/` 字面量访问。
- **AC-6.9** [BLOCKING] Rule 6.5 文案表 7 行均不出现禁用词（error/失败/损坏/丢失/删除/覆盖/替换）— 测试入口：GUT 字符串扫描；期望：命中 = 0。
- **AC-6.10** [BLOCKING] `[取消]` 按钮 → main.res 不动，状态回 IDLE_VALID/RESIDUAL — 测试入口：GUT；期望：文件三特征不变。

### AC 簇 7 — Async Boundary / Perf Budget（Rule 7 + F1 + F2）

- **AC-7.1** [BLOCKING] 主线程总耗时 ≤ 5.0 ms 硬上限 P95 — 测试入口：perf test 100 次。
- **AC-7.2** [BLOCKING] CI 卡 PR 当 `P95_ratio > 1.20` — 测试入口：CI；期望：CI exit 非 0 + reason 含 ratio。
- **AC-7.3** [BLOCKING] P99 ≤ 8.3 ms（半帧 60 FPS）— 测试入口：perf test。
- **AC-7.4** [BLOCKING] SaveResult enum 6 值精确为 {PENDING, OK, FAIL_DISK_FULL, FAIL_PERMISSION, FAIL_VALIDATION, FAIL_UNKNOWN} — 测试入口：GUT 反射。
- **AC-7.5** [BLOCKING] WorkerThreadPool 任务内禁触 SceneTree / Node / Viewport / Input — 测试入口：CI grep `get_tree\(\)` 在 `_async_*`。
- **AC-7.6** [BLOCKING] 单实例守门：`_async_in_flight=true` 期间第二次 save_now() 返 FAIL_VALIDATION — 测试入口：GUT。
- **AC-7.7a** [BLOCKING] Foundation tier 三系统（letter-data / time-calendar / scene-management）serialize() P95 + 2σ ≤ 0.7 ms（ADR-0001 D-1 + V-1，样本 ≥ 200）— 测试入口：perf test 分系统。
- **AC-7.7b** [BLOCKING] Feature tier 任一系统（resident-profile / weather / inner-monologue / journal-book / keepsake / 未来同类）serialize() P95 + 2σ ≤ 0.3 ms（ADR-0001 D-1 + V-2，样本 ≥ 200）— 测试入口：perf test 分系统。
- **AC-7.7c** [BLOCKING] day_ended 整帧 P99 ≤ 8.3 ms（ADR-0001 D-2 + V-3，与 time-calendar Rule 8 lag-spike 对齐）— 测试入口：`tests/perf/day_ended_frame_test.gd`。
- **AC-7.8** [BLOCKING] WorkerThreadPool 任务内未捕获异常 → emit save_completed(FAIL_UNKNOWN)，不静默崩 — 测试入口：GUT mock 抛。
- **AC-7.9** [BLOCKING] save_baseline.json 入 git 且每次 accepted PR 更新 — 测试入口：CI artifact。

### AC 簇 8 — Hot Reload / Dev Channel（Rule 8）

- **AC-8.1** [BLOCKING] dev build save 成功后额外写 `dev_dump.tres`（文本格式）— 测试入口：GUT dev flag；期望：文件存在 + 可被人读。
- **AC-8.2** [BLOCKING] release build **不**写 dev_dump.tres — 测试入口：GUT release；期望：路径不存在。
- **AC-8.3** [BLOCKING] dev_dump.tres 不进 atomic write / backup rotation / fingerprint — 测试入口：grep。
- **AC-8.4** [BLOCKING] 所有 `debug_*` API release build 源码层删除 — 测试入口：CI grep + release build 反射；期望：debug_* 方法不可达。
- **AC-8.5** [BLOCKING] `reload_resources()` 调用 → letter / scene 静态 registry 重读，runtime per_letter_state / current_scene_id 不变 — 测试入口：GUT；期望：runtime state SHA == 调用前 SHA。
- **AC-8.6** [BLOCKING] `reload_resources()` 不触达 main.res — 测试入口：GUT；期望：main.res mtime 不变。
- **AC-8.7** [NTH] CorruptMode enum 含 7 mode：TRUNCATE / RANDOM_BYTES / DELETE / TRUNCATE_ZERO / NULL_SUB_RESOURCE / FINGERPRINT_DRIFT / CLASS_RENAME — 测试入口：GUT。

### AC 簇 9 — Residual Write Protect（Rule 9）

- **AC-9.1** [BLOCKING] `DayManager.is_residual=true` 时 save_now() 返 FAIL_VALIDATION + push_warning，不入 WorkerThreadPool — 测试入口：GUT；期望：result=FAIL_VALIDATION + `_async_in_flight=false`。
- **AC-9.2** [BLOCKING] residual 守门期间 main.res mtime / size / backup 链完全不变 — 测试入口：GUT。
- **AC-9.3** [BLOCKING] dev console 路径 save_now() 在 residual 下同样守门拒写 — 测试入口：GUT dev 调。
- **AC-9.4** [BLOCKING] `_post_day_ended` 钩子在 LOWEST=999 SaveSystem 完成**之后**才切 is_residual=true — 测试入口：GUT 帧序计时；期望：save_completed signal 到达时 is_residual 仍 false。
- **AC-9.5** [BLOCKING] 玩家走 ending → 重启 → [继续] → 直接进入 residual 场景，**不**回 backup_001 重玩 ending — 测试入口：集成测试 ending playthrough；期望：load 后 is_residual=true。
- **AC-9.6** [BLOCKING] residual 下 `[继续观看 ending]` / `[重启余烬]` 调 load_latest 重读同档，**不**触发 save_now — 测试入口：GUT；期望：mtime 不变 + save_now 调用次数 = 0。
- **AC-9.7** [BLOCKING] residual 下 `debug_force_quarantine` **允许**（不被 9.2 守门拦）— 测试入口：GUT。

### AC 簇 10 — New Game Quarantine（Rule 10 + F6）

- **AC-10.1** [BLOCKING] [新游戏] 在有档时弹二次确认 modal（普通 / residual 文案二选一）— 测试入口：GUT。
- **AC-10.2** [BLOCKING] [开始新的] → quarantine_current_save → reset_to_initial 全上游 → transition FAMILY_HOME — 测试入口：GUT；期望：4 步顺序、main.res 已移、所有 runtime state 清空。
- **AC-10.3** [BLOCKING] quarantine 文件名 = `{iso}_{uuid_short=6}_{REASON}_seq{NN}.res` — 测试入口：GUT 正则匹配。
- **AC-10.4** [BLOCKING] F6 _seqNN 同前缀已存在则 NN++（防同秒同 reason 同 uuid 覆盖）— 测试入口：GUT 同秒压 3 次；期望：seq01/seq02/seq03 三文件共存。
- **AC-10.5** [BLOCKING] _seqNN 触达 99 → push_warning + 仍写入 seq99 — 测试入口：GUT 100 次；期望：第 100 次 push_warning emit。
- **AC-10.6** [BLOCKING] [取消] → main.res / backup / quarantine 三处文件全部不动 — 测试入口：GUT。
- **AC-10.7** [BLOCKING] 首次游戏（FAIL_NO_SAVE）点 [新游戏] 不弹二次确认、不 quarantine — 测试入口：GUT。
- **AC-10.8** [BLOCKING] quarantine 是 rename 原子操作 — 测试入口：GUT。

### AC 簇 11 — State Machine Determinism（Section D）

- **AC-11.1** [BLOCKING] 状态机 7 态完全实现 + 任意时刻处于唯一态 — 测试入口：GUT；期望：`current_state` getter 返集合内一值。
- **AC-11.2** [BLOCKING] D.4 transition 表 13 条全部可触发 + 不存在表外迁移 — 测试入口：GUT 13 用例；期望：未列 transition 触发 → push_error。
- **AC-11.3** [BLOCKING] D.5 矩阵：每个 (state × trigger) 单元格行为与表精确一致 — 测试入口：GUT 7×2 矩阵；期望：14 cell 行为正确。
- **AC-11.4** [BLOCKING] Invariant：BOOT / SAVING / LOADING → 下一 IDLE_* 的主线程同步耗时 ≤ 5 ms — 测试入口：perf test。
- **AC-11.5** [BLOCKING] Residual 单调：一旦进入 IDLE_RESIDUAL，**唯一**离开 = [新游戏] → IDLE_NO_SAVE — 测试入口：GUT 反射所有 transition；期望：无 RESIDUAL → VALID 路径。
- **AC-11.6** [BLOCKING] BOOT 不可重入 — 测试入口：GUT；期望：二次调 _ready() → no-op 或 push_warning。

### AC 簇 12 — Edge Cases 镜像（Section F 11 簇关键）

- **AC-12.A2** [BLOCKING] WorkerThreadPool 任务永不调度 → 30s watchdog 强制 reset `_async_in_flight` + emit FAIL_UNKNOWN + dev red toast — 测试入口：GUT mock pool block 35s。
- **AC-12.A3** [BLOCKING] rename 失败但 rotation 已完成 → 启动期 has_valid_save=false → [新游戏] 触达 → LOAD 路径回 backup_001 — 测试入口：GUT fault inject。
- **AC-12.A4** [BLOCKING] rename 之前物理拔电 → 启动清 .tmp + main 完整 — 测试入口：manual playtest。
- **AC-12.B1** [BLOCKING] main.res 0 字节 → 归 FORMAT_CORRUPT 走 backup — 测试入口：GUT。
- **AC-12.B2** [BLOCKING] sub-Resource = null → 归 FORMAT_CORRUPT（不归 OK_WITH_ORPHAN_QUARANTINE）— 测试入口：GUT。
- **AC-12.C1** [BLOCKING] 手删 backup_002 → 链空洞 + 下次 save 自愈 — 测试入口：GUT。
- **AC-12.D1** [BLOCKING] `_post_day_ended` 钩子崩溃 → 重启 DayManager 自愈检测 ending-trigger letter delivered + is_residual=false → 修正 is_residual=true + push_warning — 测试入口：GUT 模拟钩子异常。
- **AC-12.D3** [BLOCKING] residual [新游戏] modal 显示中断电 → 重启 main.res 仍是 residual 档 — 测试入口：manual。
- **AC-12.F3** [BLOCKING] dev 同秒连压 debug_force_quarantine 100 次 → seq01..seq99 + 第 100 push_warning — 测试入口：GUT 循环。
- **AC-12.G1** [BLOCKING] 同帧 day_ended 重复 emit → 第二次 release silent ignore / dev push_warning + red toast — 测试入口：GUT。
- **AC-12.G3** [BLOCKING] autoload 顺序违反 → try-guard fallback `is_residual=false` + push_warning，启动 4 步自检照样跑 — 测试入口：GUT mock。
- **AC-12.I1** [BLOCKING] version 同但 sub 类型变（int→String）→ 抛异常 → FORMAT_CORRUPT → backup 同损坏 → 走 quarantine — 测试入口：GUT fixture。
- **AC-12.I2** [BLOCKING] migrator 抛异常 → 视为 FORMAT_CORRUPT；migrator 必须 atomic — 测试入口：GUT；期望：原 root 不被部分变更。
- **AC-12.K1** [BLOCKING] WorkerThreadPool 派发后玩家 quit-to-desktop → 任务中断 + .tmp 残留 → 启动清 + 旧 main 完整 → 玩家失今日进度 — 测试入口：manual quit-during-fade。
- **AC-12.K2** [BLOCKING] 过时 save_completed signal（state token 不匹配）→ silent drop，不覆盖 `_last_save_result` — 测试入口：GUT mock。
- **AC-12.K3** [BLOCKING] save_completed(FAIL) 到达时已 IDLE_NO_SAVE → 不弹 modal — 测试入口：GUT。

### AC 簇 13 — Cross-System Carry-forward（Determinism / 跨系统）

- **AC-13.1** [BLOCKING] letter-data / scene-management 实现 `reload_xxx_registry()` 仅重读静态资源、runtime state 不变 — 测试入口：跨 GDD GUT。
- **AC-13.2** [BLOCKING] letter-data / time-calendar / scene-management 实现 `reset_to_initial*()` 把 runtime 完全清回首次游戏值 — 测试入口：GUT；期望：reset 后 SHA == 全新游戏 SHA。
- **AC-13.3** [BLOCKING] letter-data 提供 ending-trigger letter 标记 API（D.1 carry-forward）— 测试入口：跨 GDD；期望：API 存在 + 返 bool。
- **AC-13.4** [BLOCKING] 上游 `serialize()` 返 typed sub-Resource 实例（非 Dictionary）— 测试入口：GUT 反射；期望：`is XxxSaveData` 真。
- **AC-13.5** [BLOCKING] 上游 `deserialize()` 返 `{orphan_count: int}` — 测试入口：GUT。
- **AC-13.6** [BLOCKING] 任何场景节点 / NPC / UI 元素**不**直接读写 `user://save/`（仅 SaveSystem）— 测试入口：CI grep。
- **AC-13.7** [BLOCKING] 双向依赖声明合规：三上游 GDD Dependencies 节均含 save-load 为下游 — 测试入口：手工 + grep。

### AC 簇 14 — UI / Pillar 文案合规（Section J + Pillar 1）

- **AC-14.1** [BLOCKING] J.1 主菜单按钮可见性矩阵（7 state × 4 btn）行为与表一致 — 测试入口：UI 集成 + GUT；期望：28 cell 全 pass。
- **AC-14.2** [BLOCKING] LOADING / AWAITING / SAVING 状态下主菜单全部按钮 disable — 测试入口：UI test 200ms 内多次点 [继续]；期望：仅首次有效。
- **AC-14.3** [BLOCKING] J.3 文案表 10 行禁用词扫描命中 = 0 — 测试入口：CI grep。
- **AC-14.4** [BLOCKING] J.4 按钮 label 包含动作语义：[开始新的] / [移到一边，新开始] / [尝试读取，隔离失效] / [我去清理] —— 禁用 [确定] / [OK] / [继续] / [重试] — 测试入口：CI 字符串匹配。
- **AC-14.5** [BLOCKING] CanvasLayer 层级：toast=200 / modal=300 / dev=400；SaveSystem 不持有任何 CanvasLayer 节点 — 测试入口：UI 反射。
- **AC-14.6** [BLOCKING] save / load 路径完全静音；toast / modal 音由 UI 层 AudioManager 触发，不由 SaveSystem 触发 — 测试入口：grep AudioManager 调用；期望：save_system.gd 内 0 命中。
- **AC-14.7** [BLOCKING] save_completed(OK) 不触发任何视觉 / 听觉反馈 — 测试入口：UI test；期望：信号到达后 frame 内无 UI emit。
- **AC-14.8** [BLOCKING] OK_FROM_BACKUP toast 资产族 = letter-data toast / time-calendar walk-home toast 同款 — 测试入口：art-bible 资产 ID。
- **AC-14.9** [NTH] LOADING 超 200 ms 才显示渐入 spinner（非"Loading..."文字）— 测试入口：UI test。
- **AC-14.10** [BLOCKING] H.7 玩家 Settings 菜单不暴露任何 save-load knob — 测试入口：UI 反射 Settings；期望：keyword 命中 = 0。

### NTH（Polish 期描述性）

- **AC-N.1** [NTH] dev_dump.tres 文本可被人读 — 测试入口：手工。
- **AC-N.2** [NTH] Edge A.5 ResourceSaver 谎报 OK 但 0 字节 → 启动期 size sanity (< 100 bytes) 视 corrupt — 测试入口：GUT。
- **AC-N.3** [NTH] Edge C.3 玩家 rename backup → toast 数字略偏 → 玩家自找 — 测试入口：手工。
- **AC-N.4** [NTH] Edge H.1 杀毒锁文件 → retry 3 × 100ms 仍失败归 FAIL_UNKNOWN — 测试入口：GUT mock ERR_BUSY。
- **AC-N.5** [NTH] Edge J.2 玩家改本机时钟 → saved_at_iso 乱序 → 不影响逻辑 — 测试入口：GUT mock 时钟。
- **AC-N.6** [NTH] F7 effective_backup_depth 自愈监控指标在 dev console 可读 — 测试入口：dev console。
- **AC-N.7** [NTH] quarantine_dir_size > 100 MB → dev console 启动期日志警告 — 测试入口：GUT。

**AC 总计**：BLOCKING ~95 条 / NTH 7 条；覆盖 Rule 1-10 + F1-F7 + Edge 11 簇 + State Machine + UI/Pillar 合规。

## Open Questions

- **Q-RL-1**（Rule 8.4 + Dependencies）：Godot 4.6 `ResourceLoader.clear_cache()` 准确签名待 godot-specialist 验证（4.5 起 ResourceLoader API 有变化，本项目知识缺口在 docs/engine-reference/godot/VERSION.md 已声明）。**Owner**：godot-specialist；**截止**：dev-story 实现 reload_resources() 之前；**回退方案**：若 4.6 已删该 API，改用 `ResourceLoader.load(..., CACHE_MODE_REPLACE)` per-resource 重新加载。
- **Q-MIG-1**（Rule 6 + Edge I.3）：跨多版本 migrator 链（如 v1→v3 = v1→v2 + v2→v3）的失败回滚 spec 待 ADR。MVP CURRENT_VERSION=1 不触发，但 schema 设计期需锁协议。**Owner**：technical-director + creative-director；**截止**：第二次 schema-break PR 之前（CURRENT_VERSION 推到 2 时）；**关键问题**：链中第 N 步抛异常是否回滚到入口 root / 是否允许部分迁移落档 / migrator 是否要求 idempotent。
- **Q-CLOUD-1**（Rule 4.4 + Rule 5.5 + Rule 6.4）：Steam Cloud 引入时（Target tier）`backup_*.res` 是否同步、`quarantine/` 是否同步、cloud sync 是否破 atomic rename 不变量。**Owner**：technical-director；**截止**：Steam Cloud ADR 启动时；**建议初版**：仅同步 main.res，backup/quarantine 留本机兜底语义。
- **Q-UX-1**（carry-forward G.2 + J.1）：主菜单 UX spec 未来需正式锁定 SAVING / LOADING / AWAITING 三态下 4 按钮 disable 行为 + spinner 渐入时序（200 ms 阈值）+ modal 蒙层透明度 / 颜色。**Owner**：UX 负责人 + narrative-director（文案）；**截止**：主菜单 UX spec 启动时。
- **Q-RECOVER-1**（Rule 10.4）：MVP 是否提供"从 quarantine 恢复"UI（玩家点错 [新游戏] 后悔的回滚路径）。**Owner**：game-designer；**截止**：Polish 期玩家测试反馈后决定；**MVP 默认**：仅文件管理器手动路径，不提供 UI。

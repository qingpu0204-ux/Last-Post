# Control Manifest

> **Engine**: Godot 4.6（pinned 2026-02-12）
> **Last Updated**: 2026-05-18
> **Manifest Version**: 2026-05-18 (v9)
> **ADRs Covered**: ADR-0001, ADR-0002 (amended 2026-05-18 +InputAbstraction), ADR-0003, ADR-0004, ADR-0005, ADR-0006, ADR-0007, ADR-0008, ADR-0009, ADR-0010, ADR-0011, **ADR-0012**, **ADR-0013**, **ADR-0014**（v9 新增 3 ADR：time-calendar charter / UI architecture + accessibility / 2D warm glow；ADR-0002 amendment 同步：autoload 6 → 7 + InputAbstraction index=5 + boot budget 120 → 125 ms）
> **Status**: Active — regenerate with `/create-control-manifest update` when ADRs change

`Manifest Version` 是本清单生成日期。Story 文件创建时嵌入此日期；`/story-readiness` 比较 story 嵌入版本与本字段以检测 stale story。本字段始终与 `Last Updated` 同日，分别面向不同 consumer。

本清单是**程序员的 quick-reference**，从全部 Accepted ADR、技术偏好、引擎参考文档抽取规则。**ADR 解释 *why*；本 manifest 给 *what*。** 每条规则附 source ADR 路径，需要背景请回查 ADR。

**适用边界（必读）**：所有 D-1..D-7 类 determinism 规则适用范围为 **gameplay-state 写入路径**（即 SaveData root 经 `serialize()` 入档的字段或其推导链路）。纯 UI / 视觉 / 音效 / 写作期工具链豁免，详见各 carve-out 条目。

---

## 索引

- [Foundation Layer Rules](#foundation-layer-rules) — autoload / save-load / 事件总线 / 状态拥有权 / 启动期 / dialogue resume / state machine charter / content i18n
- [Core Layer Rules](#core-layer-rules) — gameplay-state 确定性 / RNG / 时间源 / 仲裁 / 迭代顺序 / state machine 转移触发器
- [Feature Layer Rules](#feature-layer-rules) — 接入门槛 / Feature tier 预算 / dev tool 豁免 / ResidentProfile 公开 API
- [Presentation Layer Rules](#presentation-layer-rules) — CanvasLayer 子节点 / 视觉 carve-outs / 4.6 dual-focus / i18n 直连 tr()
- [Global Rules (All Layers)](#global-rules-all-layers) — 命名 / 性能预算 / 许可库 / 弃用 API / 跨切约束

---

## Foundation Layer Rules

*适用：autoload 列表 + 启动顺序、event bus / priority listener、save-load 持久化协议、state ownership、scene management 运行时镜像、dialogue resume 工程入口、state machine 不变量、content/i18n 仓库与缓存协议*

### Required Patterns

#### Autoload 拓扑（ADR-0002）

- **autoload 列表恰为 7 项，顺序锁死** `[DayManager, SceneManager, LetterDataSystem, ResidentProfile, SaveSystem, InputAbstraction, GameFlow]` — source: ADR-0002 D-1 (amended 2026-05-18)
- **DayManager 必须 index = 0** — source: ADR-0002 D-2 + time-calendar Rule 8 D5
- **SceneManager 必须 index ∈ {1..4}（在 DayManager 之后、SaveSystem 之前）** — source: ADR-0002 D-2
- **LetterDataSystem / ResidentProfile 必须早于 SaveSystem** — source: ADR-0002 D-2 + save-load Rule 1
- **SaveSystem 必须晚于 4 个 stateful autoload（DayManager / SceneManager / LetterDataSystem / ResidentProfile）** — source: ADR-0002 D-2 + ADR-0005 D-7
- **InputAbstraction 必须 index = 5（在 SaveSystem 之后、GameFlow 之前）** — source: ADR-0002 D-2 (5) + ADR-0013 D-1 (amended 2026-05-18)
- **GameFlow 必须 index = 6（last；amended 由 5 → 6）** — source: ADR-0002 D-2 + save-load Rule 1
- **autoload `_ready()` 调用顺序与 project.godot [autoload] section 顺序一致** — source: ADR-0002 D-3
- **autoload 启动期总耗时 ≤ 125 ms（dev fixture）/ ≤ 200 ms（Steam Deck）** — source: ADR-0002 D-3 / V-7 (amended 2026-05-18)
- **新加 stateful 系统必须在 ResidentProfile 与 SaveSystem 之间插入（index = 4）+ 更新 ADR-0002** — source: ADR-0002 D-1
- **新加非 stateful 工程层必须在 SaveSystem 与 GameFlow 之间插入（与 InputAbstraction 同段）+ 更新 ADR-0002** — source: ADR-0002 D-1 (amended 2026-05-18)
- **第三方 plugin / addon 引入的 autoload 必须独立 ADR 评估** — source: ADR-0002 D-1
- **不新增 autoload**（ADR-0011 与 forbidden_pattern `extra_autoload_without_adr` 联锁；content/i18n 解析复用现有 letter-data + resident-profile autoload）— source: ADR-0011 Constraints

#### Priority Listener Bus（ADR-0003）

- **DayManager + SceneManager 各自持有一份独立 `_listeners` 注册表（双 host 拓扑），跨 host 不共享 listener 列表** — source: ADR-0003 Bus Hosts
- **register API 签名必须 byte-for-byte 一致**：`register_priority_listener(signal_name: StringName, callable: Callable, priority: int = ListenerPriority.NORMAL) -> int`（返回 handle）— source: ADR-0003 Key Interfaces
- **ListenerPriority palette 数值锁死**：`HIGHEST = 0` / `NORMAL = 100` / `LOWEST = 999` — source: ADR-0003 Key Interfaces
- **opt-in 信号白名单**：`hour_tick` 是唯一 opt-in 信号；emit 时只走 priority listener 列表，**不**触发普通 Godot signal — source: ADR-0003 Critical Rule 1
- **try/catch 隔离**：用 `Callable.is_valid()` + Godot 引擎自身 callback 错误吞没机制实现；listener 抛异常不阻断后续 listener — source: ADR-0003 Critical Rule 3
- **handle 失效时再 unregister 静默 no-op（hot reload safe）** — source: ADR-0003 Key Interfaces
- **`_post_day_ended` 钩子在 day_ended 全部 priority listener 完成后、同帧返回前执行（DayManager 私有，不开放第三方注册）** — source: ADR-0003 Critical Rule 4
- **listener 必须自身幂等（同帧多次合法 emit 不阻止）** — source: ADR-0003 R-3
- **同优先级内顺序未定义；需严格顺序时显式分配独立 priority 值（如 NORMAL_EARLY=80 / NORMAL=100 / NORMAL_LATE=120）+ 在调用方 ADR 中固化** — source: ADR-0003 Critical Rule 2 + ADR-0010 D-5
- **hot reload 单 autoload 时必须先 `unregister_priority_listener` 再 `register`** — source: ADR-0002 Verification


#### Save Schema（ADR-0004）

- **每个 typed sub-Resource 必须声明双常量 `MIN_SUPPORTED_VERSION` / `CURRENT_VERSION`（const int）+ `@export var version: int = CURRENT_VERSION`** — source: ADR-0004 D-2
- **slot 命名 `<system_slug_snake_case>`（`letter_data` / `time_calendar` / `scene_manager` 已锁，rename = schema-break）** — source: ADR-0004 D-1
- **STATIC_SLOTS 常量必须与 root `@export` 字段集合 1:1 一致（grep 校验）** — source: ADR-0004 D-5 + ADR-0007 R-LINT-CI-007
- **slot 顺序永远 append 在尾部，永不重排** — source: ADR-0004 D-1
- **5 步 alias 解析**：① real-id 优先 ② alias 解析（改写 saved_id = L.id 持久化，`L.aliases` 不动）③ `_orphans` 隔离（不静默丢弃）④ collision 编辑器拒绝 ⑤ runtime state 完整 carry over — source: ADR-0004 D-3
- **migrator step 必须 `static func` + 纯函数（input 不被修改 / 不 emit signal / 不写文件 / 不读其他系统）+ idempotent（连续 2 次 == 1 次）** — source: ADR-0004 D-4 M-1
- **多跳 migrator 链中任一步抛异常 → 整链中止 → 回滚到原始 v_n 输入 root → 量化为 `SaveResult.FAIL_VALIDATION`（不保留半迁移中间状态）** — source: ADR-0004 D-4 M-2
- **`schema_fingerprint = SHA256( join("|", sort(KEYS_root ∪ KEYS_subs)) ).hex().substr(0,16)`；写入时计算、加载时软校验（dev 黄 toast / release 静默 log，不阻塞）** — source: ADR-0004 D-5
- **删除 slot 必须两阶段提交：第一次保留字段 deserialize 时忽略 + 第二次 CURRENT_VERSION 推进时显式删除（直接删字段破坏 ResourceLoader 反序列化）** — source: ADR-0004 D-1
- **`MIN_SUPPORTED_VERSION` 永远只升不降；每次升必须新 ADR + 团队签字** — source: ADR-0004 D-2
- **运行时镜像（autoload-held，不进 root）**：`WalkingSceneSnapshot` 等 autoload 持有的瞬时镜像不作为 sub-Resource 进入 STATIC_SLOTS；ownership 由 ADR-0006 D-1 锁，不参与 schema_fingerprint 计算 — source: ADR-0004 D-1（amendment 2026-05-17）+ ADR-0006 D-1 + scene-management Rule 4
- **跨版本 schema 推进（删字段 / 改类型）走 D-2 双锚 + D-4 M-1 migrator 路径**，绕过两阶段提交；同版本内字段消除仍走两阶段提交 — source: ADR-0004 D-4 + ADR-0009 D-1 边界说明

#### Save Persistence（ADR-0005）

- **atomic write 5 步顺序**：(A) serialize 上游 → (B) 装配 SaveData root → (C) 写 main.res.tmp → (D) backup rotate → (G) atomic rename .tmp → main.res — source: ADR-0005 D-1
- **`DirAccess.rename_absolute()` 返回 `Error` enum（OK=0），必须 `if rename_err != OK` 显式比较**（`if not rename_err` 在 OK=0 时错走分支）— source: ADR-0005 D-1 + R-6
- **rename 失败 1 次 deferred 50ms timer 重试；`_async_in_flight` 保持 true 直到最终结果送达；`save_completed` 信号仅在最终结果时 emit 一次** — source: ADR-0005 D-5
- **backup F4 倒序滚动**：先删最旧 003 → 002→003 → 001→002 → main→001（任何顺序逆转破坏链）；必须 `DirAccess.file_exists()` 守卫；空洞跳过 — source: ADR-0005 D-2
- **backup 总 I/O 仅 metadata-only rename，不 copy 内容；总耗时 < 1 ms** — source: ADR-0005 D-2
- **`BACKUP_COUNT = 3`，扩容 [1, 9] 需 technical-director ADR 批准** — source: ADR-0005 D-2
- **layered recovery 4 类损坏分类（FORMAT_CORRUPT / VERSION_INCOMPATIBLE / ORPHAN_OVERFLOW / ALL_BACKUPS_CORRUPT），各走对应 D-3 表分支；FORMAT_CORRUPT 单一归类（不细分子类）** — source: ADR-0005 D-3
- **quarantine = `DirAccess.rename_absolute()` 不 copy；磁盘 delta ≈ 0；耗时 < 1 ms** — source: ADR-0005 D-4
- **quarantine 文件名 `quarantine/<save_uuid_short(6)>_<YYYYMMDDhhmmss>_<reason>.res`；6 种 QuarantineReason 全部走 `quarantine_current_save(reason)` 单一函数** — source: ADR-0005 D-4
- **quarantine 永久保留（`quarantine_retention_days = -1`）；不自动 GC；不计入 backup 链** — source: ADR-0005 D-4
- **load_latest() 永不读 `user://save/quarantine/`** — source: ADR-0005 D-4
- **启动期 4 步自检顺序硬契约**：(1) 创建 save / quarantine 目录 → (2) 扫 .tmp 残留 → (3) 扫超额 backup（按 mtime 升序删最旧）→ (4) 探测 has_valid_save() 写 cache — source: ADR-0005 D-7
- **Steam Cloud 同步范围预约**：仅 `main.res` 同步；`backup_*.res` / `quarantine/` / `.tmp` / `dev_dump.tres` 不同步 — source: ADR-0005 D-6
- **Cloud sync 必须在 atomic rename 成功 + `save_completed` 信号 emit 之后触发；不允许在 atomic write 中段触发** — source: ADR-0005 D-6
- **`Time.get_datetime_string_from_system()` 必须传两个参数（utc, use_space），不允许仅传 1 个位置参数** — source: ADR-0005 V-7

#### State Ownership（ADR-0006）

- **owner internal state 字段必须 `_` prefix（GDScript private 命名）** — source: ADR-0006 D-2
- **公开属性必须 getter only**（`var x: ... : get: return _x` 不定义 `set:`）— source: ADR-0006 D-2
- **mutator 必须行为命令式**（`letter_delivered(id)` 而非 `set_state(id, DELIVERED)`）— source: ADR-0006 D-2
- **批量查询返回 deep copy**（防止下游 mutate 返回值后修改 owner 内部）— source: ADR-0006 D-2
- **`<Owner>.deserialize()` 调用方仅允许 SaveSystem 内部** — source: ADR-0006 D-3
- **`<Owner>.reset_to_initial()` 调用方仅允许 `SaveSystem.handle_new_game_confirmed()`** — source: ADR-0006 D-3
- **每个 owner mutator 必须含 D-5 residual 守门 first line**（`if DayManager.current_season_state == Season.residual: push_warning(...); return`）— source: ADR-0006 D-5
- **dev console / `debug_*` 方法必须含 `if not OS.is_debug_build(): push_error(...); return` 守门 first line** — source: ADR-0006 D-6
- **export preset 必须排除 `dev_console.gd` / `debug_*.gd` 全部文件** — source: ADR-0006 V-7
- **`reload_resources()` 必须 reload-only-static**：只重读不可变静态资源（registry / matrix / config Resource）；不得清空或重写 runtime per-entity state；不得重发 `state_loaded` / `state_reset` signal；不得调用 deserialize / reset_to_initial 内部步骤；不得改 schema_fingerprint 输入字段 — source: ADR-0006 D-3（amendment 2026-05-17）

#### 跨系统读 state 模板（ADR-0006 D-4）

- **允许模式 1**：直读 read-only property（`var day := DayManager.current_day`）— 一次性读
- **允许模式 2**：公开方法 query（`if LetterDataSystem.is_delivered(id):` / `if SceneManager.is_in_dialogue():`）— 复杂查询；is_in_dialogue() 是 ADR-0009 D-4 公开 query 方法（无 `_` prefix） — source: ADR-0009 CR-6
- **允许模式 3**：subscribe priority listener — 需要 state 变化通知 + 帧序保证
- **允许模式 4**：deep copy 批量查询（`get_all_letter_states_copy()`）— dev tool / debug overlay


#### Determinism Foundation（ADR-0008 D-3..D-5）

- **单系统内部迭代**（owner 自己读写）可直接 `for k in dict:` — source: ADR-0008 D-3
- **跨系统 fan-out 必须 `for k in dict.keys().sorted():` 或显式 `sort_custom`** — source: ADR-0008 D-3
- **Hash 输入路径必须 sorted keys**（SHA-256 N=5 fixture 计算）— source: ADR-0008 D-3 + D-6
- **StringName key 排序路径必须 `dict.keys().map(func(k): return String(k)).sorted()` 后取回**（避免 StringName 排序未文档化）— source: ADR-0008 D-3
- **DayManager 在 `is_residual=true` 时 freeze 信号**：`hour_tick` / `phase_changed` / `day_started` / `day_ended` / `late_night_warning` / `late_night_pulse` / `walk_home_started` / `walk_home_completed` 全不发射；`season_started` / `season_ended` 仅 residual 激活瞬间允许发射一次 — source: ADR-0008 D-5
- **`_signal_emit_guard()` 在 DayManager 所有 emit 调用前调（`if _is_residual: return; emit_signal(...)`）** — source: ADR-0008 D-5
- **N=5 SHA-256 重放 fixture canonical_form 必须包含**：schema_version + time_calendar (current_day/season/is_residual) + letter_data (sorted by id) + resident_runtime_state (sorted by id) + scene_state(current_location_id, residual_overlay_active)；**排除** `_orphans` 桶 / WalkingSceneSnapshot / Performance 数据 — source: ADR-0008 D-6
- **Hash 计算必须用 `HashingContext.new()` + `start(HashingContext.HASH_SHA256)` + `update(canonical_json.to_utf8_buffer())` + `finish().hex_encode()`** — source: ADR-0008 D-6

#### Dialogue Resume Carve-Out（ADR-0009）

- **SceneManagerSaveData v2 schema 锁死 4 字段**：`version: int` / `current_scene_id: int (LocationID only)` / `spawn_point: Vector2` / `facing: Vector2`；CURRENT_VERSION=2；DELETED `return_to_location_id` — source: ADR-0009 D-1
- **`current_scene_id` 必须 `int (LocationID enum)`，不再是 `Variant`**（v1 schema 装过 dialogue path String，v2 类型收紧）— source: ADR-0009 D-1
- **v1 schema 类必须永久保留**为独立 `class_name SceneManagerSaveDataV1 extends Resource`，位于 `src/core/save/legacy/scene_manager_save_data_v1.gd`；CURRENT_VERSION 推 +1 后该类只读不写；删除文件需新 ADR 显式 supersede — source: ADR-0009 D-1（CR-1 audit）+ R-6
- **v1 → v2 migrator** `migrate_v1_to_v2(v1: SceneManagerSaveDataV1) -> SceneManagerSaveData`：v1.current_scene_id is int 时直接复制；is String（dialogue path）时映射 FAMILY_HOME fallback；丢弃 v1.return_to_location_id（由 letter-data state 恢复） — source: ADR-0009 D-1
- **Idempotent 定义**：dispatcher 层（已 v2 不再走 migrator；版本检测幂等），**非函数本体可重入**（`migrate(migrate(x))` 是类型错误） — source: ADR-0009 D-1（CR-1 audit）
- **dialogue resume t=0 anchor = `SceneManager.transition_completed`**（dialogue path 专用），**不**是 `SaveSystem.load_completed`（gdd-cross-review WARN-A 修订项） — source: ADR-0009 D-2
- **dialogue_resume_required(letter_id) 信号在 dialogue scene `_ready()` 之后才 emit**（通过 transition_completed 锚保证 DialogueScene 已就位） — source: ADR-0009 D-2
- **grace timer 4 参数显式锁**：`get_tree().create_timer(grace_seconds, true /* process_always */, false /* process_in_physics */, true /* ignore_time_scale */)`；默认 grace 2.0s（letter-data Knob L499，范围 0.5-5.0）— source: ADR-0009 D-2（CR-3 audit）+ R-7
- **ESC 取消 grace → 调用方主动 `await` 中断 + 重启**（不依赖 timer pause/resume；timer 自身受 process_always 守门不受 paused 影响） — source: ADR-0009 D-2
- **dialogue resume 路径必须含 `if DayManager.is_residual: return` 守门**（ADR-0008 D-5 边界 + ADR-0010 D-4 freeze 跨锁） — source: ADR-0009 D-2 §6
- **dialogue exit return location 唯一路径**：`var return_loc := ResidentProfile.get(letter.recipient_id).home_location`（LocationID enum；不依赖 SaveData root） — source: ADR-0009 D-3
- **新游戏 / 正常 dialogue 入退 / dialogue resume 三场景共用同一 `exit_dialogue` 实现**（统一路径，避免双码） — source: ADR-0009 D-3
- **ResidentProfile.home_location 是静态不变量**（resident-profile.md Locked Constraint #5；`recipient_left` 触发后字段不变） — source: ADR-0009 D-3
- **walk_home_started 在 dialogue 中由 DayManager 拦截挂起**（`_pending_walk_home_started = true`），dialogue_exited 信号触发后释放 emit — source: ADR-0009 D-4
- **walk_home 挂起期间 `in_game_seconds` 保持 86400 冻结**（time-calendar Rule 5 锁，本 ADR 重申） — source: ADR-0009 D-4
- **walk_home 挂起期间不允许 letter_delivered emit**（time-calendar Rule 5 line 209 锁，本 ADR 重申） — source: ADR-0009 D-4
- **`SceneManager.is_in_dialogue() -> bool` 公开 query 方法**（无 `_` prefix；ADR-0006 D-2 read-only 公开 API 模板）；DayManager `emit_walk_home_started` 内部**唯一**调用方 — source: ADR-0009 D-4（CR-6 audit）+ R-9

#### State Machine Charter（ADR-0010）

- **LetterState 9 状态 enum** 锁死：`LOCKED / AVAILABLE_AT_OFFICE / IN_POSTMAN_BAG / DELIVERED_UNREAD / DELIVERED / RETURNED_TO_OFFICE / EXPIRED / ARCHIVED / UNREACHABLE`；owner=LetterDataSystem — source: ADR-0010 D-1
- **LetterState 18 转移表锁死**（T-01..T-18b 详见 ADR-0010 D-1 表）；不引入新转移须新 ADR — source: ADR-0010 D-1
- **DELIVERED 不可逆**：DELIVERED → 任何"未送达"状态 = 工程合同禁止；ARCHIVED 是终态（只读，不发信号） — source: ADR-0010 D-1
- **`_orphans` 不是 LetterState 枚举值**（SaveSystem 隔离容器，不算入 9 状态） — source: ADR-0010 D-1
- **delivered_unread → delivered 仅由 `DialogueScene.scene_finished` 信号触发**；外部 `mark_delivered()` 在 delivered_unread 状态下 push_error 拒绝 — source: ADR-0010 D-2
- **SceneManagerState 5 态 enum**：`IDLE / FADING_OUT / LOADING / CINEMATIC_PAYLOAD / FADING_IN`；6 转移表锁死；owner=SceneManager — source: ADR-0010 D-3
- **`transition_to(...)` 重入保护**：`state != IDLE` 时再次调用 → 忽略后调 + log warning，**返回当前进行中过渡的** `transition_completed` signal；**不入队**（避免重叠 fade 视觉撕裂） — source: ADR-0010 D-3
- **`transition_failed(reason: String)` 信号 + fallback `_safe_fallback_scene`（默认 FAMILY_HOME）+ 强制 fade-in**；dev assert 中止 / release 写 error log 继续；**玩家永远不被卡在黑屏**（Pillar 1） — source: ADR-0010 D-3
- **DayPhase 7 态 enum**：`MORNING / FORENOON / AFTERNOON / EVENING / DUSK / NIGHT / LATE_NIGHT`；owner=DayManager — source: ADR-0010 D-4
- **Season 4 值 enum**：`AUTUMN / WINTER / SPRING / SUMMER`，**MVP 仅 AUTUMN 有效** — source: ADR-0010 D-4
- **is_residual: bool tri-state charter**：normal=false / 秋末瞬间 / post-ending=true；在 `_post_day_ended` 钩子内**唯一**切换 — source: ADR-0010 D-4 + ADR-0006 D-5 + save-load Rule 9.5
- **residual freeze 3 SM 协同硬契约**：is_residual=true 时 LetterState 全部 frozen + DayLifecycle phase 锁死 + hour_tick / day_started / day_ended 永不再发射 + SceneManager dialogue transition 拒绝（residual_overlay_active=true）+ 居民门 trigger disable + 不发 dialogue_entered — source: ADR-0010 D-4 + ADR-0008 D-5 + ADR-0009 D-2 §6
- **Cross-SM frame order = ADR-0001 D-2 + ADR-0003 R8 + ADR-0009 D-2 的 union**，0 新规则；如需严格顺序在 ADR 中分配独立 priority 数值（90/110） — source: ADR-0010 D-5


#### Content / i18n Pipeline（ADR-0011）

- **内容仓库目录契约**：固定 `content/` 根目录 + 3 子目录 `content/letters/{id}_{locale}.md` + `content/letters/{id}.status.yml` + `content/residents/{id}_{locale}.md` + `content/i18n/{letters,residents,ui}_{locale}.po` — source: ADR-0011 D-1
- **`{id}` 严格 snake_case StringName，与 .tres 资源 `id` 字段 1:1 对应**（路径派生 = 单一真值源） — source: ADR-0011 D-1
- **`_zh` locale 后缀小写 ISO 639-1**；MVP 仅 zh，未来 en / ja 加列时不变路径模板 — source: ADR-0011 D-1
- **写作者只动 *.md + *.po + *.status.yml；programmer 只动 *.tres schema；两条路径不交叉** — source: ADR-0011 D-1
- **Body 文本缓存协议**：letter-data autoload 私有字段 `_letter_body_text_cache: Dictionary[StringName, String]`；resident-profile 同形 `_resident_body_text_cache`；缓存永久驻留至游戏退出（生命期 = autoload 生命期） — source: ADR-0011 D-2
- **`get_body_text()` 公开 API 签名**：letter-data `get_body_text(letter_id: StringName) -> String`；resident-profile `get_body_text(resident_id: StringName, section: StringName) -> String`（section ∈ {profile, family, postman_note}） — source: ADR-0011 D-2
- **i18n_key 解析路径**：调用方直接 `var subject := tr(letter.subject_key)`；**不**引入 I18nService 包装层（Alt-1 reject）— source: ADR-0011 D-2
- **Missing i18n_key 在 build-time 阻断**（R-LINT-CI-017 build-gate）；runtime tr() 返 key 本身视为已被 build-time 拦截 — source: ADR-0011 D-2 + D-4
- **i18n_key 字段命名规范**：`*_key` 后缀（subject_key / display_name_key / 等）；R-LINT-CI-017 正则校验 — source: ADR-0011 D-1 + R-5
- **Hot reload `reload_letter_registry()` / `reload_resources()`**：first line `if not OS.is_debug_build(): push_error(...); return`；然后 `_letter_body_text_cache.clear()` + `_letter_registry = load(...)` + `TranslationServer.reload_translations()`；**runtime per_state（per_letter_state / per_resident_state）一律不动** — source: ADR-0011 D-3
- **Hot reload 触发器 = dev console F5 hotkey**（注册在项目设置 `application/run/main_scene`）；**不**走 file watcher（Godot 4.6 运行进程拿不到编辑器 watcher；自建 OS 轮询破坏 ADR-0008 D-1 确定性） — source: ADR-0011 D-3
- **Build-gate sidecar 扫描 R-LINT-CI-016**：`tools/check_monologue_status.gd extends SceneTree` 扫 `content/letters/*.status.yml`；status ∉ {polished, locked} → quit(1) + push_error 列出违例 letter id + 当前 status；failure_mode = reject_build；scope = release — source: ADR-0011 D-4
- **Build-gate i18n_key 校验 R-LINT-CI-017**：`tools/check_i18n_keys.gd extends SceneTree` 加载所有 LetterResource / ResidentProfile .tres → 列举 `*_key` 字段值 → 对每个 key 调 `TranslationServer.translate(key)` 在每个目标 locale 下检查返回值 ≠ key 本身；任一未解析 → quit(1) + push_error 列出 key + 缺失 locale；failure_mode = reject_build；scope = release + dev — source: ADR-0011 D-4
- **CI 入口**：`godot --headless --script tools/lint_runner.gd -- --tier=ci`（R-LINT-CI-016/017 挂入 ADR-0007 既有 lint_runner.gd） — source: ADR-0011 D-4

#### Time-Calendar Charter（ADR-0012）

- **时钟推进协议**：`_in_game_seconds: float` 累加 `delta * _time_scale`；4 frozen 条件（`FROZEN_MENU_OPEN` / `FROZEN_DIALOGUE` / `FROZEN_POST_WALK_HOME` / `FROZEN_WRITING_JOURNAL`）任一激活即冻结；`_is_residual=true` 时永久冻结 — source: ADR-0012 D-1
- **`get_in_game_seconds_int() -> int` 唯一公开 getter**：`return int(floor(_in_game_seconds))`；下游**禁止**直读 `_in_game_seconds` float 或 `int(_in_game_seconds)` truncate — source: ADR-0012 D-1 + ADR-0008 D-1
- **focus_lost 不冻结**：DayManager **不订阅** `NOTIFICATION_WM_WINDOW_FOCUS_OUT` / `get_tree().auto_accept_quit` 任何 focus/window 事件 — source: ADR-0012 D-1
- **9 typed signals 完整签名清单**（Godot 4.6 强类型 enforcement）：`day_started(int)` / `day_ended(int)` / `season_started(Season)` / `season_ended(Season)` / `phase_changed(DayPhase, DayPhase)` / `late_night_warning(int)` / `late_night_pulse(int)` / `walk_home_started(int)` / `walk_home_completed(int)` + `hour_tick(int)` opt-in only（ADR-0003 D-5）— source: ADR-0012 D-2
- **typed signal 下游 `.connect()` 必须 typed Callable**：`func _on_day_started(day: int) -> void:` 强制 type hint；4.6 typed mismatch 是 runtime error — source: ADR-0012 D-2
- **lag-spike 单帧 coalesce 协议**：`hour_tick` latest only（跨多 hour 边界仅 emit 最新 hour）；`phase_changed` 仅发 (prev_phase, curr_phase) 单 pair（不发中间 phase）— source: ADR-0012 D-3
- **walk-home cinematic 4.0s 三段锁**：fade-to-black **1.5s** + walk silhouette **2.0s** + fade-from-black **0.5s** = 总计 **4.0s**；常量 `CINEMATIC_FADE_OUT_SEC` / `CINEMATIC_WALK_SEC` / `CINEMATIC_FADE_IN_SEC` 外部锁，改值需 ADR amendment — source: ADR-0012 D-4
- **ESC 菜单在 cinematic 期间可用**：cinematic Tween `pause_mode = Node.PAUSE_MODE_STOP`，菜单冻结期间 cinematic 暂停，关闭后续播 — source: ADR-0012 D-4
- **time_scale Settings 滑条 3 档**：慢=16.0（90 min/日）/ 中=24.0（60 min，默认）/ 快=48.0（30 min）；范围硬约束 16.0–72.0（GDD Tuning Knobs）；72.0 仅 dev console 边界 — source: ADR-0012 D-5
- **time_scale 持久化 user://settings.cfg**（**非** game save）：跨档继承；切换立即生效不重置 `_in_game_seconds` — source: ADR-0012 D-5
- **`reset_to_day_one()` caller guard**：仅 SaveSystem.start_new_game() / SaveSystem._handle_corrupted_save_recovery() 两处合法调用；其它误调 push_warning + return — source: ADR-0012 D-6
- **`_post_day_ended(day: int)` 启动期自愈**：检测 ending-trigger letter delivered 且 `_is_residual=false` 异常组合 → 强制 `_is_residual=true` + push_warning；幂等（每次 `_post_day_ended` 都跑） — source: ADR-0012 D-7

#### Input Abstraction（ADR-0013 D-1）

- **InputAbstraction 必须 extends Node autoload**（**不可** `extends Object` + `static func`）：`_input(event: InputEvent)` 是引擎对场景树 Node 成员调用的虚方法，Object 子类永远不会收到引擎 input 回调 — source: ADR-0013 D-1 specialist fix
- **FocusMode enum 双值**：`POINTER`（鼠标/触摸为主）/ `KEYBOARD_GAMEPAD`（键盘/手柄为主）；任意 frame 只激活一个 — source: ADR-0013 D-1
- **focus_mode_changed signal**：`signal focus_mode_changed(new_mode: FocusMode)` typed；emit 时全 UI 同步切换 — source: ADR-0013 D-1
- **ConfigFile 持久化 last_focus_mode**：`user://settings.cfg` section `[input]` key `last_focus_mode`；下次启动恢复 — source: ADR-0013 D-1
- **InputAbstraction autoload `_ready()` 自动初始化**：不需要 GameFlow 显式调用 init() — source: ADR-0013 D-1

### Forbidden Approaches

- **Never plain `signal.connect(callable)` on priority 化 signal** — 破坏帧序契约 — source: ADR-0003 + ADR-0006 D-4 forbidden_patterns.plain_connect_for_priority_bus_signals
- **Never legacy `call_deferred("emit_signal", "save_completed", result)`** — 用 `save_completed.emit.call_deferred(result)`（4.5+ idiomatic）— source: ADR-0001 Key Interfaces / ADR-0003
- **Never string-based `connect("signal", obj, "method")`** — 已 4.0 弃用 — source: deprecated-apis.md / ADR-0003
- **Never 直接索引赋值 owner internal state**（如 `LetterDataSystem._letter_states[id] = ...`）— source: ADR-0006 D-1 forbidden_patterns.direct_cross_system_state_write
- **Never 缓存 owner state 第二份副本**（如某子系统自己存一份 current_location_id）— source: ADR-0006 D-1 / D-4
- **Never 反射写 internal `<Owner>.set("_<field>", ...)`**（dev_console.gd / GUT test 豁免）— source: ADR-0006 V-7
- **Never polling owner internal field**（`if DayManager._current_phase == ...:`）— 绕过 read-only API + 破坏 listener API 约定 — source: ADR-0006 D-4
- **Never `<Owner>.set_<state_name>(new_value)`**（任何接受 raw state 值的 setter）— source: ADR-0006 D-2
- **Never `var x: ... : set:` 形式 setter property** — source: ADR-0006 D-2
- **Never `mutate_<state_name>(callback)`**（callback 接受 ref 后下游可任意写）— source: ADR-0006 D-2
- **Never 暴露 internal Dictionary / Array 引用**（必须 deep copy 后返回）— source: ADR-0006 D-2
- **Never residual 子态下任何 mutator 推进**（DayManager.advance_day / SceneManager.transition_to / LetterDataSystem.* / ResidentProfile.*）— source: ADR-0006 D-5
- **Never `if not rename_err` bool 风格判定 `Error` enum** — OK=0 时 `not 0` = true 错走 — source: ADR-0005 R-6
- **Never 主线程 `OS.delay_msec()` sleep**（破 ADR-0001 phase G ≤ 0.05 ms 预算；用 deferred timer）— source: ADR-0005 V-7
- **Never `_async_in_flight = false` 在 D-5 retry 路径中段**（必须在最终结果送达后才置 false）— source: ADR-0005 V-7
- **Never `DirAccess.rename_absolute()` 调用方为 SaveSystem 之外** — source: ADR-0005 V-7
- **Never `user://save/quarantine` 在非 `quarantine_current_save` 函数体外出现** — source: ADR-0005 V-7
- **Never CanvasLayer 类节点（`_fade_layer` / `_esc_menu` / `_loading_indicator` / `_input_block_layer`）作为独立 autoload** — 它们是 SceneManager 的子节点 — source: ADR-0002 D-1 + ADR-0009 D-2
- **Never PriorityListenerBus 独立 autoload**（双 host 拓扑明确拒绝；ADR-0003 Alternative 2 已 reject）— source: ADR-0002 D-1
- **Never listener 内 reemit 同 signal**（递归 emit 检测后 push_error + return）— source: ADR-0003 R-1
- **Never `Resource._get_configuration_warnings()` 做编辑期校验** — Node 专属虚方法（4.6 仍如此），Resource 子类必须用普通方法 `validate() -> PackedStringArray` — source: ADR-0007 D-4
- **Never `--script` 入口脚本 not extending SceneTree / MainLoop** — Godot 4.6 `--headless --script` 静默 no-op — source: ADR-0007 D-5
- **Never 直接 `delete` slot 字段** — 破坏 ResourceLoader 反序列化；必须两阶段提交 — source: ADR-0004 D-1
- **Never `return_to_location_id` 出现在代码库任何位置**（D-1 删除后；R-LINT-CI-011 grep 守门待 ADR-0007 D-3 amendment 注册）— source: ADR-0009 D-1 + V-6
- **Never `current_scene_id: Variant` 出现在 SceneManagerSaveData 之外**（v1 schema 类例外）；类型必须 `int (LocationID)` — source: ADR-0009 D-1 + V-6
- **Never dialogue path 字符串进 SaveData root**（任何 PR 试图把 dialogue path / dialogue 信息装进 root 必须新 ADR 显式 supersede ADR-0009 D-1） — source: ADR-0009 D-1
- **Never 删除 `SceneManagerSaveDataV1` 类**（即使 MVP 期无 v1 存档；R-6 mitigation）— source: ADR-0009 D-1
- **Never `create_timer()` 使用默认参数做 dialogue grace**（必须显式 4 参数；ESC pause-independent；ignore_time_scale 防 Engine.time_scale 漂移） — source: ADR-0009 D-2 + R-7
- **Never `Input.action_press/release` 全局拦截做 grace input lock**（侵入式；用 `_input_block_layer` CanvasLayer layer=190） — source: ADR-0009 D-2 §5
- **Never `set_default_cursor_shape` 当 grace input lock 实施**（视觉提示但实际仍接收输入） — source: ADR-0009 D-2 §5
- **Never `_current_dialogue_letter_id` 被 SceneManager 之外的系统 polling**（is_in_dialogue() public query 是唯一允许跨 autoload 读取路径；调用方限 DayManager.emit_walk_home_started） — source: ADR-0009 R-9 + V-6
- **Never 反向 LetterState 转移 DELIVERED → 任何未送达状态**（不可逆硬契约） — source: ADR-0010 D-1
- **Never 外部系统在 DELIVERED_UNREAD 状态调 `mark_delivered()`**（push_error 拒绝；仅 DialogueScene.scene_finished 内部 hook 触发） — source: ADR-0010 D-2
- **Never `transition_to(...)` 在 state != IDLE 时入队**（忽略后调 + 返回当前 transition_completed signal；不重叠 fade） — source: ADR-0010 D-3
- **Never 在 `_post_day_ended` 钩子之外切换 is_residual**（save-load Rule 9.5 唯一切换点 + ADR-0006 D-5 单写） — source: ADR-0010 D-4
- **Never 假设 `_orphans` 是 LetterState 枚举值**（SaveSystem 隔离容器，非 9 状态之一） — source: ADR-0010 D-1
- **Never 新增 I18nService autoload 包装层**（Alt-1 reject；违反 ADR-0002 + forbidden_pattern `extra_autoload_without_adr`）— source: ADR-0011 Alternatives
- **Never LRU 有限缓存 + stat-based read-through 替代永久缓存**（Alt-2 reject；Steam Deck FAT32 SD 卡 stat 1-5ms 抵销 P95 16ms 预算；stat 读 mtime 在 ADR-0008 D-1 灰区） — source: ADR-0011 Alternatives
- **Never Editor filesystem watcher 自动 reload**（Alt-3 reject；运行中游戏进程拿不到编辑器 watcher；自建 OS 轮询破坏 ADR-0008 D-1 确定性） — source: ADR-0011 Alternatives
- **Never CSV plural form (4.5+) 替代 .po 翻译表**（Alt-4 reject；MVP 单 locale + 无 plural；写作者已熟悉 .po；4.5 live preview MEDIUM risk）— source: ADR-0011 Alternatives
- **Never 重读 `main.res`**（save-load Rule 8 D8 锁；hot reload 仅作用于内容资源 .tres / .md / .po，与存档迁移正交） — source: ADR-0011 Constraints + save-load Rule 8 D8
- **Never 在游戏循环内做 mtime 检查**（Steam Deck FAT32 SD 卡 1-5ms 不可控延迟）— source: ADR-0011 Constraints
- **Never `reload_letter_registry()` / `reload_resources()` 不带 `OS.is_debug_build()` 守卫**（release build 防泄漏 + forbidden_pattern `debug_api_release_leak` 双层防御）— source: ADR-0011 D-3 + R-3
- **Never i18n_key resolution failure at runtime**（玩家不应看到原始 `letter_01_subject` 字符串；R-LINT-CI-017 build-time 阻断）— source: ADR-0011 forbidden_patterns
- **Never `tr()` 返回 key 本身作为玩家可见文案**（应在 build-time R-LINT-CI-017 已被阻断）— source: ADR-0011 D-2
- **Never `extends Object` + `static func _input()` 拦截输入**（Object 子类不在场景树，引擎不调用 `_input()` 虚方法；必须 `extends Node` autoload）— source: ADR-0013 D-1 specialist fix
- **Never `_in_game_seconds` float 直读或 `int(_in_game_seconds)` truncate**（必须走 `get_in_game_seconds_int()` 公开 getter；`int()` truncate 在负值未定义）— source: ADR-0012 D-1
- **Never typed signal 签名漂移**（如 `signal day_started(day: int, season: Season)` 多参数）— ADR-0012 D-2 锁 9 signal 签名 schema；改签名需 ADR amendment — source: ADR-0012 D-2
- **Never `hour_tick` 同帧多次 emit**（coalesce 协议：单帧跨多 hour 边界仅 emit latest）— source: ADR-0012 D-3
- **Never time_scale 写进 SaveData root**（必须 user://settings.cfg，跨档继承）— source: ADR-0012 D-5
- **Never `reset_to_day_one()` 在 SaveSystem 之外调用**（caller guard + push_warning 双锁）— source: ADR-0012 D-6
- **Never DayManager 订阅 `NOTIFICATION_WM_WINDOW_FOCUS_OUT`**（focus_lost 不冻结时间）— source: ADR-0012 D-1
- **Never walk-home cinematic 三段时长被实施者修改**（1.5/2.0/0.5 外部常量锁，改值需 ADR amendment）— source: ADR-0012 D-4
- **Never i18n_key resolution failure at runtime**（forbidden_pattern；玩家不应看到原始 `letter_01_subject` 字符串；R-LINT-CI-017 build-time 阻断） — source: ADR-0011 forbidden_patterns
- **Never `tr()` 直接调返回 key 本身作为玩家可见文案**（应在 build-time R-LINT-CI-017 已被阻断；运行时若出现是 lint 漏报） — source: ADR-0011 D-2

### Performance Guardrails

- **day_ended 整帧合计**：P95 ≤ 6.45 ms 设计目标 / P99 ≤ 8.3 ms 硬上限（与 time-calendar Rule 8 lag-spike 对齐）— source: ADR-0001 D-2
- **HIGHEST=0 listeners**（不含 SaveSystem）：P95 ≤ 1.0 ms / P99 ≤ 1.5 ms — source: ADR-0001 D-2
- **NORMAL=100 listeners**（不含 SaveSystem）：P95 ≤ 1.5 ms / P99 ≤ 2.0 ms — source: ADR-0001 D-2
- **LOWEST=999 SaveSystem**（phase A+B+C+G）：P95 ≤ 3.65 ms 设计目标 / 主线程同步 ≤ 5.0 ms 硬上限 — source: ADR-0001 D-2
- **`_post_day_ended` 钩子**：P95 ≤ 0.3 ms / P99 ≤ 0.5 ms — source: ADR-0001 D-2
- **Foundation tier `serialize()` P95 + 2σ ≤ 0.7 ms**（letter-data / time-calendar / scene-management 三系统）— source: ADR-0001 D-1
- **Phase 划分**：A serialize ≤ 2.0 ms / B 装配 ≤ 1.5 ms / C 写 .tmp ≤ 0.1 ms / D backup rotate ≤ 0.5 ms / G atomic rename ≤ 0.05 ms — source: ADR-0001 D-2 + ADR-0005 D-1
- **启动期 4 步自检 ≤ 50 ms**（autoload `_ready()` 不计入主线程帧预算，但 ≤ 100 ms 避免主菜单显示延迟）— source: ADR-0005 D-7
- **autoload 启动期总耗时 ≤ 125 ms（dev fixture）/ ≤ 200 ms（Steam Deck）** — source: ADR-0002 V-7 (amended 2026-05-18)
- **DayManager._process(delta) P95 ≤ 0.1 ms**（单帧 lag-spike _process 总耗时 < 8.3 ms 半帧硬契约）— source: ADR-0012 D-1 + time-calendar TR-008/TR-014
- **Body-text first-load P95 ≤ 16ms**（Steam Deck FAT32 SD 卡冷启动后首次 `get_body_text`；100 次循环 fixture） — source: ADR-0011 D-5
- **Body-text cached read P95 ≤ 0.1ms**（同上场景缓存命中） — source: ADR-0011 D-5
- **L1 evaluation P95 ≤ 2ms**（LetterDataSystem.evaluate_route_level1）— source: ADR-0011 D-5
- **P99 阈值 = 1.5x P95**（24ms / 0.15ms / 3ms / 1.05ms 非 blocking 但 polish 阶段优化目标）— source: ADR-0011 D-5
- **永久缓存内存上限 ≤ 100KB**（25 letter × ~1KB md + 12 resident × 3 段 × ~1KB ≈ 61KB；TranslationServer .po 表 ≤ 50KB；加总 ≤ 150KB） — source: ADR-0011 D-2

---

## Core Layer Rules

*适用：gameplay-state 算法路径（写入 SaveData root 字段或其推导链路）+ 跨系统状态机转移触发器。**纯 UI / 视觉 / 音效 / 写作期工具链豁免**——见 carve-outs。*

### Required Patterns

#### 时间源（ADR-0008 D-1 + ADR-0012 D-1）

- **gameplay-state 时间源唯一为 `DayManager.get_in_game_seconds_int()`**（受冻结条件 + time_scale 控制；返回 `int(floor(_in_game_seconds))`）— source: ADR-0008 D-1 + ADR-0012 D-1
- **gameplay-state 算法用 `DayManager` 单调时间，不用 `delta`**（视觉插值可用 delta，但 delta 不入 gameplay-state）— source: ADR-0008 D-1
- **Dialogue 期间 `_in_game_seconds` 冻结于 86400**（time-calendar Rule 5；dialogue grace 跨日时 letter L3 仲裁不受对话阅读时长污染） — source: time-calendar Rule 5 + ADR-0009 D-4 + ADR-0012 D-1

#### 仲裁算法（ADR-0008 D-2）

- **canonical tie-break 三层结构**：`sort(candidates, by = (primary_key DESC, secondary_key DESC, tertiary_id_lex_asc ASC))`；取 `[0]` — source: ADR-0008 D-2
- **ID 字典序比较必须显式 `String(a) < String(b)`** — StringName 直接 `<` 未文档化，未来 Godot 版本可能漂移 — source: ADR-0008 D-2 + R-DET-005
- **三层 key 全相等时必须 `assert`**（视为数据违例 — duplicate id 已被 ADR-0007 R-LINT-EDITOR lint 卡住），不静默选第一 — source: ADR-0008 D-2

#### 仲裁的适用面

- **letter-data L3 emotional weather override 仲裁** — source: letter-data §L3 + ADR-0008 D-2
- **resident-profile R3 同帧多 leaver 排序** — source: resident-profile §R3 + ADR-0008 D-2
- **未来任意「多候选取一」场景**：必须显式声明 primary/secondary key，最终用 `_id_lex_lt` 兜底 — source: ADR-0008 D-2

#### State Machine 转移触发器（ADR-0010）

- **LetterState 18 转移由 LetterDataSystem 单写**（与 ADR-0006 D-1 single-writer 一致）；T-01..T-18b 转移表是 stories AC 的直接来源 — source: ADR-0010 D-1
- **T-04 (DELIVERED_UNREAD → DELIVERED) 唯一触发器 = `DialogueScene.scene_finished` 信号**；T-04 是 18 转移中唯一存在外部 mutation API 路径的转移，需 lint 守门（R-LINT-CI-013 mark_delivered 调用方 grep 待 ADR-0007 D-3 amendment 注册） — source: ADR-0010 D-2
- **SceneManager 6 转移由 SceneManager 单写**；S-01..S-06 转移表 + 重入保护 + transition_failed fallback FAMILY_HOME 是 stories AC 的直接来源 — source: ADR-0010 D-3
- **DayLifecycle phase / Season / is_residual 三层状态机由 DayManager 单写**；is_residual 切换在 `_post_day_ended` 钩子内（save-load Rule 9.5 carry-forward + ADR-0008 D-5 freeze 语义） — source: ADR-0010 D-4

### Forbidden Approaches

- **Never gameplay-state 写路径调用 RNG**：`randf()` / `randi()` / `RandomNumberGenerator` / `Math.random*` — Pillar"家会记住你替它记住的一切"明确拒绝随机性 — source: ADR-0008 D-1 + ADR-0007 R-DET-001
- **Never gameplay-state 公式读 wall-clock**：`Time.get_datetime_dict_from_system()` / `Time.get_unix_time_from_system()` / `OS.get_system_time_*`（玩家挂机回来 letter 状态意外漂移）— source: ADR-0008 D-1 + ADR-0007 R-DET-002
- **Never gameplay-state 公式读引擎 ticks**：`Time.get_ticks_msec()` / `Time.get_ticks_usec()`（src/perf/ 豁免）— source: ADR-0008 D-1 + ADR-0007 R-DET-003
- **Never `OS.get_ticks_msec()`** — 已 4.0 弃用，用 `Time.get_ticks_msec()`；且 Time.get_ticks_msec 在 gameplay-state 路径下也禁用 — source: deprecated-apis.md + ADR-0008 D-1
- **Never gameplay-state 算法用 `delta`**（process / physics_process 入参）— source: ADR-0008 D-1
- **Never 跨系统 fan-out 用 `for k in dict:`**（必须 sorted keys）— source: ADR-0008 D-3 + R-DET-004
- **Never 依赖 StringName 直接 `<` 比较**（未文档化语义；用 `String(a) < String(b)`）— source: ADR-0008 D-2 + R-DET-005
- **Never 三层仲裁 key 全相等时静默选第一**（必须 `assert` — duplicate id 是数据违例）— source: ADR-0008 D-2

### Carve-outs（明示豁免，不在 gameplay-state 写入路径上）

- **写作期 dev tool**（编辑器 plugin、placeholder generator）：可用 RNG，因运行在 EditorPlugin 上下文不在 release build — source: ADR-0008 D-1
- **Performance harness**（V-2 测试规约 ticks 测量）：可用 ticks_msec，因测量值不入 SaveData — source: ADR-0008 D-1
- **视觉抖动 / 镜头摇晃 / 粒子效果 / 视觉插值**：可用 RNG + delta（write_access 边界外）— 详见 [Presentation Layer](#presentation-layer-rules)

---

## Feature Layer Rules

*适用：未来接入 SaveData root 的 stateful 系统（resident-profile / weather / inner-monologue / journal-book / keepsake / 等）；dev tool；其它非 Foundation 系统。*

### Required Patterns

#### 接入门槛 10 项（ADR-0004 D-6）

新 stateful 系统接入 `SaveData root` 之前**必须全部满足**（任一未满足 → godot-specialist code review reject）：

1. **系统 GDD 已 APPROVED**（`/design-review` 输出 PASS）— source: ADR-0004 D-6
2. **typed sub-Resource class 已定义**（命名 `<SystemName>SaveData extends Resource`）— source: ADR-0004 D-6
3. **双常量 `MIN_SUPPORTED_VERSION` / `CURRENT_VERSION` 已声明（const int）** — source: ADR-0004 D-6
4. **sub-Resource 内 `@export var version: int = CURRENT_VERSION` 已声明** — source: ADR-0004 D-6
5. **tier 归属已申报**（Foundation 0.7 ms / Feature 0.3 ms，per ADR-0001 D-1）— source: ADR-0004 D-6 + ADR-0001 D-3
6. **save-load.md Rule 2.1 SaveData root 已 append 对应 slot 字段（命名 `<system_slug>` snake_case）** — source: ADR-0004 D-6
7. **STATIC_SLOTS 常量已同步追加** — source: ADR-0004 D-6
8. **systems-index.md 在该系统旁加 tier 标记（默认 Feature）** — source: ADR-0004 D-6
9. **若 sub-Resource 含 `id` / `aliases` 字段：必须实现 D-3 5 步 alias 解析**（且 carry-over 字段集合显式列出）— source: ADR-0004 D-6
10. **`tests/perf/save_perf_test.gd` 已加该 tier 对应的 P95 + 2σ 断言** — source: ADR-0004 D-6 + ADR-0001 D-3

#### Tier 归属

- **默认归 Feature tier**（serialize() P95 ≤ 0.3 ms）— source: ADR-0001 D-1
- **Foundation tier 资格封闭**（letter-data / time-calendar / scene-management 三系统终生有效，不再新增；扩容必须新 ADR）— source: ADR-0001 D-1

#### Dev tool（豁免边界）

- **dev console / debug API 必须**：方法名以 `debug_` 前缀；first line `if not OS.is_debug_build(): push_error(...); return`；export preset 排除整文件 — source: ADR-0006 D-6
- **写作期 dev tool 可用 RNG / wall-clock / ticks_msec**（运行在 EditorPlugin 上下文不入 release build）— source: ADR-0008 D-1 carve-out
- **dev console 在 residual 下仍可调用 mutator**（QA 测试 residual 路径需要；release build 不存在）— source: ADR-0006 D-5

#### ResidentProfile 公开 API（ADR-0009 D-3 衍生）

- **`ResidentProfile.get_door_spawn_point(recipient_id: StringName) -> Vector2`**：read-only 推导自 `home_location` 对应物理场景的门口 trigger zone 中心点；GDScript 4.6 value type，按值复制天然隔离 owner — source: ADR-0009 D-3
- **`ResidentProfile.home_location` 是静态不变量**（resident-profile.md Locked Constraint #5；`recipient_left` 触发后字段不变）；与 ADR-0006 D-1 owner-internal state 锁联 — source: ADR-0009 D-3

### Forbidden Approaches

- **Never 在 Feature tier 系统设计中绕过接入门槛 10 项中任意一条** — source: ADR-0004 D-6
- **Never 在 Feature GDD 内部声明自己为 Foundation tier**（资格封闭，必须新 ADR 显式扩容）— source: ADR-0001 D-1
- **Never dev console / `debug_*` 方法泄漏到 release build**（验证：grep `OS.is_debug_build()` 仅限 dev_console.gd / 各 owner debug_* 方法 + export preset 排除）— source: ADR-0006 V-7

### Performance Guardrails

- **Feature tier `serialize()` P95 + 2σ ≤ 0.3 ms**（单系统硬契约，不允许借支）— source: ADR-0001 D-1
- **resident-profile API P95**：`get_profile / get_relation / get_postman / get_family_relations` 各 ≤ 0.05 ms / `mark_left` ≤ 0.1 ms（含信号 emit）/ `deserialize` ≤ 5 ms — source: resident-profile TR-018 + ADR-0001

---

## Presentation Layer Rules

*适用：rendering / 音频 / UI / VFX / shaders / 动画。视觉效果不入 SaveData，可用 RNG + delta + ticks_msec（write_access 边界外）。i18n 调用走 tr() 直连 TranslationServer。*

### Required Patterns

#### UI Architecture（ADR-0013）

- **FocusRouter 基类继承**：所有 UI screen（main / pause / settings / journal / route map）继承 `FocusRouter extends Control` — source: ADR-0013 D-2
- **FocusRouter 自动订阅 `InputAbstraction.focus_mode_changed`**：`_ready()` 自动连接 + `_apply_focus_mode()` 响应切换 — source: ADR-0013 D-2
- **POINTER → FOCUS_CLICK；KEYBOARD_GAMEPAD → FOCUS_ALL + grab_focus 第一 Button** — source: ADR-0013 D-2
- **Theme 策略：per-screen 独立 × 3 套预生成**（75% / 100% / 150%）：`journal_75/100/150.tres` / `menu_75/100/150.tres` / `route_map_75/100/150.tres` / `subtitle_75/100/150.tres` / `hud_100.tres` — source: ADR-0013 D-3
- **ThemeLoader.load_theme(screen_name, variant)**：每 UI screen `_ready()` 调用；Settings UI Scale slider 改 ConfigFile，下次进入 screen 生效（不支持运行时热切换）— source: ADR-0013 D-3
- **AccessKit 集成**：全 Button/LineEdit/Slider/CheckBox 必须有 `accessible_name`（tr() 国际化 key）+ `accessible_role` — source: ADR-0013 D-4
- **FoldableContainer 使用**：Settings menu 使用 FoldableContainer 实现 Audio / Accessibility / Controls 三章节折叠；默认展开 Audio — source: ADR-0013 D-5

#### 2D Warm Glow Lighting（ADR-0014）

- **双层 2D 光照架构**：Layer 1 = CanvasModulate（全局色调）+ Layer 2 = PointLight2D（局部光源：炉火 / 路灯 / 窗口）+ Layer 3 = glow_intensity_multiplier（reduced motion 控制）— source: ADR-0014 D-1
- **共享纹理强制要求**：所有 warm-glow PointLight2D 节点必须使用同一个 `res://assets/visual/radial_warm_glow.png` 纹理作为 light texture，启用 Godot 4.6 PointLight2D 批渲染 — source: ADR-0014 D-1 specialist refinement
- **LightingSystem 订阅 4 个 signal via ADR-0003 Priority Listener Bus**：`hour_tick`（opt-in only）+ `phase_changed` + `walk_home_started` + `walk_home_completed`；priority = NORMAL=100 — source: ADR-0014 D-3
- **`_exit_tree()` 对称 unregister**：4 个 signal 全部 unregister（ADR-0003 R-1 hot-reload 契约 + ADR-0002 D-4）— source: ADR-0014 D-3
- **24 档 HOUR_LUT + ENERGY_LUT**：`LightingLUT.HOUR_LUT: Array[Color]`（24 entries）+ `LightingLUT.ENERGY_LUT: Array[float]`（24 entries）+ `DUSK_COLOR` / `DUSK_ENERGY` / `HOME_HEARTH_ENERGY` 常量 — source: ADR-0014 D-2
- **单 `_current_tween` + parallel mode**：管理所有 light 动画（CanvasModulate + 所有 PointLight2D 同时 Tween）— source: ADR-0014 D-3
- **glow_intensity_multiplier 滑块**：Settings Accessibility 章节 HSlider（10-100%，默认 100%）；ConfigFile 持久化 `user://settings.cfg` section `[accessibility]` key `glow_intensity`；最小值 = 10%（不允许完全黑暗 — art-bible 铁律）— source: ADR-0014 D-1
- **reduced motion 无障碍预设 = 20%** — source: ADR-0014 D-1

#### Legacy（v8 保留）

- **`_fade_layer` / `_esc_menu` / `_loading_indicator` / `_input_block_layer` 必须作为 SceneManager 的子节点**（`add_child` in SceneManager `_ready()`，**不**作为独立 autoload）— source: ADR-0002 D-1 + scene-management Rule 7 + ADR-0009 D-2
- **CanvasLayer 层级硬契约**：`_input_block_layer.layer = 190` < `_esc_menu.layer = 200`（ESC 仍接收输入；grace 期间玩家 movement 输入屏蔽但 ESC 可用）；dialogue UI layer 由 dialogue 实施 sprint 决定（< 190） — source: ADR-0009 D-2 §5
- **i18n 调用走 `tr()` 直连 TranslationServer**（无 I18nService 包装层；与 Godot 4.6 idiomatic 一致 + 利用 4.5 live translation preview 编辑器特性） — source: ADR-0011 D-2
- **视觉抖动 / 镜头摇晃 / 粒子效果可用 RNG**（write_access 边界外，不入档）— source: ADR-0008 D-1 carve-out
- **视觉插值可用 `delta`**（process / physics_process 入参）— source: ADR-0008 D-1 carve-out
- **自定义焦点行为时考虑 4.6 dual-focus 系统**：鼠/触摸 vs 键盘/手柄分离焦点；视觉反馈可能因输入方式而异 — source: current-best-practices.md（Godot 4.6 UI）
- **使用 `Compositor` + `CompositorEffect` 做后处理（4.3+），不用手动 viewport chain** — source: deprecated-apis.md
- **大窗口 + 可调字号是核心可访问性需求**（叙事走路游戏；Steam Deck 兼容） — source: technical-preferences.md

### Forbidden Approaches

- **Never `Texture2D` 类型用于 shader parameter**（4.4 起改为 `Texture` 基类）— source: deprecated-apis.md / breaking-changes.md
- **Never 字符串做 signal connect**（`connect("signal", obj, "method")` 4.0 弃用，用 typed `signal.connect(callable)`）— source: deprecated-apis.md
- **Never `$NodePath` 在 `_process()` 内**（每帧 path lookup；用 `@onready var` 缓存）— source: deprecated-apis.md
- **Never 视觉系统直接读 / 写 owner state**（必须走 [Foundation 跨系统读 state 模板](#跨系统读-state-模板adr-0006-d-4) 4 种允许模式）— source: ADR-0006 D-4
- **Never i18n_key resolution failure at runtime**（玩家不应看到原始 `letter_01_subject` 字符串；R-LINT-CI-017 build-time 阻断；运行时若出现是 lint 漏报）— source: ADR-0011 forbidden_patterns
- **Never 分散式手动 focus 处理**（每 screen 自行监听 `InputAbstraction.focus_mode_changed`；必须继承 FocusRouter 基类）— source: ADR-0013 Alternative 1 reject
- **Never 单一全局 Theme + override**（Journal 28px / menu 24px / subtitle 32px 差异需大量 override；必须 per-screen 独立 Theme）— source: ADR-0013 Alternative 2 reject
- **Never Theme.set_font_size() 运行时修改 + CanvasLayer.scale 做 UI scaling**（性能不可预测 + 布局边界 case；必须预生成 3 套 Theme）— source: ADR-0013 Alternative 3 reject
- **Never 跳过 AccessKit**（放弃 above-Standard 承诺；必须全 menu Control 节点填充 accessible_name/role）— source: ADR-0013 Alternative 4 reject
- **Never WorldEnvironment glow + 2D HDR mode**（Steam Deck 兼容性风险 + VRAM 开销；必须 PointLight2D 方案）— source: ADR-0014 Alternative 1 reject
- **Never 自定义 per-sprite shader（screen-space blur glow）**（MVP 时间成本不符合 Pre-Production gate；shader 优化可作为 Production 中期 ADR 补丁）— source: ADR-0014 Alternative 2 reject
- **Never 纯 CanvasModulate（无 PointLight2D）**（违反 art-bible 铁律："至少一个温暖光源作为情感焦点"）— source: ADR-0014 Alternative 3 reject
- **Never PointLight2D 多纹理**（破坏 Godot 4.6 批渲染；所有 warm-glow PointLight2D 必须共享 `radial_warm_glow.png`）— source: ADR-0014 D-1 specialist refinement
- **Never glow_intensity_multiplier < 10%**（art-bible 铁律：不允许完全黑暗）— source: ADR-0014 D-1

---

## Global Rules (All Layers)

### Naming Conventions

| Element | Convention | Example | Source |
|---|---|---|---|
| Classes | PascalCase | `PlayerController`, `LetterDataSystem`, `SceneManagerSaveDataV1` | technical-preferences.md + ADR-0009 D-1 |
| Variables | snake_case | `move_speed`, `_letter_states` | technical-preferences.md |
| Internal state（owner private） | `_` prefix + snake_case | `_current_day`, `_letter_states`, `_pending_walk_home_started`, `_letter_body_text_cache`, `_in_game_seconds`, `_frozen_reasons`, `_glow_multiplier` | ADR-0006 D-2 + ADR-0009 D-4 + ADR-0011 D-2 + ADR-0012 D-1 + ADR-0014 D-3 |
| Public query method | snake_case 无 `_` prefix | `is_in_dialogue()`, `is_delivered(id)`, `get_body_text(id)`, `get_in_game_seconds_int()`, `current_focus_mode()` | ADR-0006 D-2 + ADR-0009 CR-6 + ADR-0011 D-2 + ADR-0012 D-1 + ADR-0013 D-1 |
| Signals/Events | snake_case past tense | `health_changed`, `letter_state_changed`, `day_started`, `dialogue_resume_required`, `transition_failed`, `focus_mode_changed` | technical-preferences.md + ADR-0010 D-3 + ADR-0013 D-1 |
| Files | snake_case matching class | `player_controller.gd`, `letter_data_system.gd`, `scene_manager_save_data_v1.gd` | technical-preferences.md + ADR-0009 D-1 |
| Scenes/Prefabs | PascalCase matching root node | `PlayerController.tscn`, `DialogueScene.tscn` | technical-preferences.md |
| Constants | UPPER_SNAKE_CASE | `MAX_HEALTH`, `BACKUP_COUNT`, `MIN_SUPPORTED_VERSION`, `CURRENT_VERSION`, `STATIC_SLOTS` | technical-preferences.md + ADR-0004 |
| Save sub-Resource class | `<SystemName>SaveData` | `LetterDataSaveData`, `TimeCalendarSaveData`, `SceneManagerSaveData` | ADR-0004 D-1 |
| Legacy sub-Resource class（schema 推 +1 后保留） | `<SystemName>SaveDataV<N>` | `SceneManagerSaveDataV1` | ADR-0009 D-1 |
| Save root slot 字段 | snake_case `<system_slug>` | `letter_data`, `time_calendar`, `scene_manager` | ADR-0004 D-1 |
| Content path id | snake_case StringName | `letter_01`, `old_li` | ADR-0011 D-1 |
| Content locale 后缀 | 小写 ISO 639-1 | `_zh`, `_en`, `_ja` | ADR-0011 D-1 |
| i18n_key 字段 | `<semantic_name>_key` | `subject_key`, `display_name_key`, `leave_reason_key` | ADR-0011 D-1 |
| State enum host | PascalCase + `extends Object` | `LetterState`, `SceneManagerState`, `DayPhase`, `Season`, `FocusMode` | ADR-0010 D-1/D-3/D-4 + ADR-0013 D-1 |
| State enum value | UPPER_SNAKE_CASE | `LOCKED`, `DELIVERED_UNREAD`, `IDLE`, `FADING_OUT`, `MORNING`, `AUTUMN`, `POINTER`, `KEYBOARD_GAMEPAD` | ADR-0010 D-1/D-3/D-4 + ADR-0013 D-1 |
| Frozen reason constant | UPPER_SNAKE_CASE `FROZEN_*` | `FROZEN_MENU_OPEN`, `FROZEN_DIALOGUE`, `FROZEN_POST_WALK_HOME`, `FROZEN_WRITING_JOURNAL` | ADR-0012 D-1 |
| Cinematic timing constant | UPPER_SNAKE_CASE `CINEMATIC_*_SEC` | `CINEMATIC_FADE_OUT_SEC`, `CINEMATIC_WALK_SEC`, `CINEMATIC_FADE_IN_SEC` | ADR-0012 D-4 |

### Performance Budgets

| Target | Value | Source |
|---|---|---|
| Framerate | 60 FPS | technical-preferences.md |
| Frame budget | 16.6 ms | technical-preferences.md |
| Draw calls | ≤ 500 / frame | technical-preferences.md |
| Memory ceiling | ≤ 2 GB RAM（Steam Deck 保守值） | technical-preferences.md |
| day_ended 整帧 P99 | ≤ 8.3 ms（半帧 lag-spike 上限） | ADR-0001 D-2 + time-calendar Rule 8 |
| Save Foundation tier serialize | P95 + 2σ ≤ 0.7 ms | ADR-0001 D-1 |
| Save Feature tier serialize | P95 + 2σ ≤ 0.3 ms | ADR-0001 D-1 |
| Atomic write phase G | ≤ 0.05 ms | ADR-0005 D-1 |
| Save startup self-check | ≤ 50 ms | ADR-0005 D-7 |
| Cloud `STORAGE_BUDGET_MB` | ≤ 1（main.res only） | ADR-0005 D-6 + save-load H.4 |
| Body-text first-load P95 | ≤ 16 ms（Steam Deck FAT32 SD） | ADR-0011 D-5 |
| Body-text cached read P95 | ≤ 0.1 ms | ADR-0011 D-5 |
| L1 evaluation P95 | ≤ 2 ms | ADR-0011 D-5 |
| Content cache 总内存 | ≤ 100 KB（letter + resident body）+ ≤ 50 KB（TranslationServer .po） | ADR-0011 D-2 |
| Dialogue resume grace | 2.0s 默认（letter-data Knob L499，范围 0.5-5.0） | ADR-0009 D-2 |
| Walk-home cinematic | 4.0s（fade 1.5 + walk 2.0 + fade-from 0.5） | time-calendar TR-009 + ADR-0012 D-4 |
| DayManager._process P95 | ≤ 0.1 ms（单帧 lag-spike < 8.3 ms 半帧硬契约） | ADR-0012 D-1 + time-calendar TR-008/TR-014 |
| time_scale 3 档 | 慢=16.0（90 min/日）/ 中=24.0（60 min，默认）/ 快=48.0（30 min） | ADR-0012 D-5 |
| time_scale 范围 | 16.0–72.0（72.0 仅 dev console 边界，非玩家可达） | ADR-0012 D-5 |
| glow_intensity_multiplier | 10-100%（默认 100%；reduced motion 预设 20%；最小 10% art-bible 铁律） | ADR-0014 D-1 |

### Approved Libraries / Addons

- **GUT (Godot Unit Test)** — GDScript 原生测试框架；最小覆盖率 70% — source: technical-preferences.md
- **AccessKit (4.5+ 内置)** — Control 节点屏幕阅读器集成；可访问性合规 — source: current-best-practices.md + ADR-0013 D-4
- **SDL3 gamepad driver (4.5+ 内置)** — 跨平台手柄；本项目部分支持手柄 + Steam Deck — source: current-best-practices.md / technical-preferences.md
- **TranslationServer (Godot built-in)** — i18n 解析唯一入口；不引入 I18nService wrapper — source: ADR-0011 D-2
- **FoldableContainer (4.5+ 内置)** — Settings menu 可折叠章节（accordion 风格）— source: ADR-0013 D-5
- **CanvasModulate (Godot built-in)** — 全局 2D 色调控制（环境光色温）— source: ADR-0014 D-1
- **PointLight2D (Godot built-in)** — 局部 2D 光源（炉火 / 路灯 / 窗口）；共享纹理批渲染 — source: ADR-0014 D-1

### Forbidden APIs (Godot 4.6)

以下 API 在 Godot 4.6 下不允许使用——agent 提议时必须用 "Use Instead" 列替换：

#### Nodes & Classes

| Deprecated | Use Instead | Since | Source |
|---|---|---|---|
| `TileMap` | `TileMapLayer` | 4.3 | deprecated-apis.md |
| `VisibilityNotifier2D` | `VisibleOnScreenNotifier2D` | 4.0 | deprecated-apis.md |
| `VisibilityNotifier3D` | `VisibleOnScreenNotifier3D` | 4.0 | deprecated-apis.md |
| `YSort` | `Node2D.y_sort_enabled` | 4.0 | deprecated-apis.md |
| `Navigation2D` / `Navigation3D` | `NavigationServer2D` / `NavigationServer3D` | 4.0 | deprecated-apis.md |
| `EditorSceneFormatImporterFBX` | `EditorSceneFormatImporterFBX2GLTF` | 4.3 | deprecated-apis.md |

#### Methods & Properties

| Deprecated | Use Instead | Since | Source |
|---|---|---|---|
| `yield()` | `await signal` | 4.0 | deprecated-apis.md |
| `connect("signal", obj, "method")` | `signal.connect(callable)` | 4.0 | deprecated-apis.md |
| `instance()` / `PackedScene.instance()` | `instantiate()` / `PackedScene.instantiate()` | 4.0 | deprecated-apis.md |
| `get_world()` | `get_world_3d()` | 4.0 | deprecated-apis.md |
| `OS.get_ticks_msec()` | `Time.get_ticks_msec()`（gameplay-state 路径仍禁用此 API） | 4.0 | deprecated-apis.md + ADR-0008 D-1 |
| `duplicate()` for nested resources | `duplicate_deep()` | 4.5 | deprecated-apis.md |
| `Skeleton3D.bone_pose_updated` signal | `skeleton_updated` | 4.3 | deprecated-apis.md |
| `AnimationPlayer.method_call_mode` | `AnimationMixer.callback_mode_method` | 4.3 | deprecated-apis.md |
| `AnimationPlayer.playback_active` | `AnimationMixer.active` | 4.3 | deprecated-apis.md |

#### Patterns

| Deprecated Pattern | Use Instead | Source |
|---|---|---|
| String-based `connect()` | Typed signal connections | deprecated-apis.md |
| `$NodePath` in `_process()` | `@onready var` cached reference | deprecated-apis.md |
| Untyped `Array` / `Dictionary` | `Array[Type]`, typed variables | deprecated-apis.md |
| `Texture2D` 在 shader parameter | `Texture` 基类（4.4 起） | deprecated-apis.md |
| 手动 post-process viewport chain | `Compositor` + `CompositorEffect` | deprecated-apis.md |
| `create_timer()` 默认参数做 dialogue grace | 显式 4 参数 `(s, true, false, true)` | ADR-0009 D-2 |
| File watcher 自动 hot reload | dev console F5 hotkey + `OS.is_debug_build()` 守卫 | ADR-0011 D-3 |
| I18nService autoload 包装层 | `tr()` 直连 TranslationServer | ADR-0011 D-2 |
| LRU + stat-based read-through 缓存 | 永久缓存 `_letter_body_text_cache` | ADR-0011 D-2 |

### Cross-Cutting Constraints

- **Engine 锁**：Godot 4.6 + GDScript（不引入额外语言做 lint，避免 dev 环境分裂）— source: technical-preferences.md / ADR-0007
- **Rendering 锁**：2D Forward+ 默认（必要时切 Compatibility）— source: technical-preferences.md
- **Physics 锁**：Godot 2D Physics（GodotPhysics2D）—— 本项目 2D，无需 Jolt — source: technical-preferences.md
- **Platform 锁**：PC (Steam) + Steam Deck 兼容；键鼠主，手柄部分支持，无触屏 — source: technical-preferences.md
- **Locale 锁（MVP）**：仅 zh；路径模板 `_zh / _en / _ja` 预留，但 .po 表只 zh；Beta 阶段扩多语言时需补 _en 文件 + lint 规则更新 — source: ADR-0011 D-1 + Negative
- **大窗口 + 可调字号是核心可访问性需求**（叙事走路游戏）— source: technical-preferences.md
- **Test 框架锁**：GUT；最小覆盖 70%（核心：路线规划 / 信件状态 / 日志生成 / 纪念物件触发）— source: technical-preferences.md
- **CI 命令锁**：`godot --headless --no-header --rendering-driver opengl3 --audio-driver Dummy --script tools/ci/lint_runner.gd` + `tests/gdunit4_runner.gd`；Linux runner 需 `libfontconfig1` + `libxcursor1` 依赖 — source: ADR-0007 D-5 + coding-standards.md
- **`extends SceneTree` 是 `--headless --script` 入口脚本的硬契约**（4.6 仍如此；否则静默 no-op）— source: ADR-0007 D-5
- **ripgrep 没有 `gdscript` type**：必须 `rg --glob "*.gd"`；`rg --type gdscript` 是硬错误 — source: current-best-practices.md
- **Test 必须 deterministic**：no random seeds, no time-dependent assertions；Test 必须 isolation；Test 不允许 hardcoded data（boundary value 测试除外）；Test 不允许 external API / DB / file I/O — source: coding-standards.md
- **Save D-6 fixture 排除字段**：`_orphans` 桶 / WalkingSceneSnapshot / Performance 数据均不进 SHA-256 hash 输入 — source: ADR-0008 D-6
- **Engine.has_singleton / get_singleton_list / ProjectSettings.get_setting("autoload/<name>")** 是 autoload 自检唯一允许 API — source: ADR-0002
- **Writer / Programmer 路径不交叉**：writer 只动 `content/letters/*.md` + `content/i18n/*.po` + `content/letters/*.status.yml`；programmer 只动 `*.tres` schema + `src/*.gd`；两条路径独立 PR review — source: ADR-0011 D-1
- **user://settings.cfg 单一 user-profile 持久化通道**：time_scale（ADR-0012 D-5）+ glow_intensity（ADR-0014 D-1）+ ui_scale（ADR-0013 D-3）+ last_focus_mode（ADR-0013 D-1）全部写 ConfigFile section，**不**写 SaveData root（跨档继承）— source: ADR-0012 D-5 + ADR-0013 D-1/D-3 + ADR-0014 D-1
- **9 typed signals 完整签名清单**（ADR-0012 D-2）：`day_started(int)` / `day_ended(int)` / `season_started(Season)` / `season_ended(Season)` / `phase_changed(DayPhase, DayPhase)` / `late_night_warning(int)` / `late_night_pulse(int)` / `walk_home_started(int)` / `walk_home_completed(int)` + `hour_tick(int)` opt-in only（ADR-0003 D-5）；下游 `.connect()` 必须 typed Callable — source: ADR-0012 D-2

### Engine Compatibility Notes

- **Quaternion 默认值变化**（4.6）：从 zero 改为 identity；多数代码不受影响但理论 breaking — source: breaking-changes.md
- **Glow 处理顺序变化**（4.6）：现在 BEFORE tonemapping（旧版 after），现存 glow 可能视觉不同；调整 WorldEnvironment 的 intensity / blend — source: breaking-changes.md
- **D3D12 是 Windows 默认 backend**（4.6，旧 Vulkan）— source: breaking-changes.md / current-best-practices.md
- **Quaternion / Glow / D3D12 三项 4.6 变化对本项目（2D 叙事走路）影响低**，但触及时须验证
- **GDScript 4.6 不支持 user-level `try/except`**（与 4.3/4.5 一致）；ADR-0003 用 `Callable.is_valid()` + Godot 自身 callback 错误吞没机制实现等价隔离 — source: ADR-0003 + godot-specialist 验证
- **Godot 4.6 `class_name` 全局唯一**：删除字段触发 schema-break 时必须 v1 类作为独立 `class_name <X>V1` 保留；v1 .tres 反序列化必须落到 v1 类签名再经 migrator 转 v2，**禁止**让 v1 .tres 直接 `load()` 到 v2 类（字段错位） — source: ADR-0009 D-1（CR-1 audit）
- **Godot 4.6 `SceneTree.create_timer()` 默认 process_always=false**：玩家 ESC 触发 `get_tree().paused = true` 会冻结 timer；dialogue grace 等需 pause-independent 倒计时的场景必须显式 `create_timer(s, true, false, true)` — source: ADR-0009 D-2（CR-3 audit）
- **Godot 4.6 TranslationServer 4.5+ live preview 编辑器特性**：直连 `tr()` 才能展示；wrapper 包装层会破坏该特性 — source: ADR-0011 D-2

---

## Manifest Maintenance

- **Re-generate**：当任意 ADR Status 变更（Proposed → Accepted / Accepted → Superseded / 任何 amendment）时，运行 `/create-control-manifest update`
- **Story 嵌入 Manifest Version**：story 文件创建时记录上方 `Manifest Version` 字段值；`/story-readiness` 检测 stale story（v9 → 任何 v8 之前生成的 story 标 stale）
- **传播变更**：本 manifest 修订 + Forbidden 新增 → 通知团队；查阅每条规则 source ADR 的 Migration Plan 节确认实施时序
- **v9 新增规则摘要**（2026-05-18）：ADR-0002 amendment（autoload 7 项 + InputAbstraction index=5 + boot 125 ms）+ ADR-0012（time-calendar charter：9 typed signals + 4 frozen reasons + coalesce + walk-home 4.0s + time_scale ConfigFile + reset_to_day_one caller guard + _post_day_ended self-heal）+ ADR-0013（UI architecture：InputAbstraction Node autoload + FocusRouter + ThemeLoader 3 套预生成 + AccessKit + FoldableContainer）+ ADR-0014（2D warm glow：CanvasModulate + PointLight2D 双层 + 24 档 LUT + LightingSystem NORMAL=100 listener + 共享纹理批渲染 + glow_multiplier 10-100%）

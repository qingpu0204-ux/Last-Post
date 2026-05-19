# ADR-0012: Time-Calendar Charter — DayManager 时钟推进 / 9 typed signals / lag-spike coalesce / walk-home cinematic / time_scale settings / reset_to_day_one / _post_day_ended 自愈

## Status

Accepted（2026-05-18，promoted post-v10 — `/architecture-review` v10 PASS @ 75.6% 触底确认；7 prerequisite ADR ADR-0002/0003/0004/0006/0008/0009/0010 全 Accepted ✓ → 0 unresolved deps；C(12,2)=66 配对累计 0 cross-ADR 冲突；0 engine compatibility 问题；0 GDD 修订）

## Date

2026-05-18

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Core（autoload / signal bus / 时钟推进 / Settings 持久化） |
| **Knowledge Risk** | HIGH（4.5+ typed signal 收紧 + 4.6 Core 微调） |
| **References Consulted** | `docs/engine-reference/godot/breaking-changes.md`、`docs/engine-reference/godot/modules/audio.md`、`docs/engine-reference/godot/VERSION.md` |
| **Post-Cutoff APIs Used** | typed signal 强签名（4.5+ 强制） — `signal day_started(day: int)` 等 9 个；`@export` typed Resource（4.4+ 稳定）；`OS.is_debug_build()`（pre-cutoff，稳定）；`ConfigFile`（pre-cutoff，稳定）。**不使用** Variadic 参数 / `@abstract` / Stencil buffer / SDL3 等 4.5+ 新 feature。 |
| **Verification Required** | (1) typed signal `.connect()` 在 4.6 严格匹配签名 — Lambda 必须 typed；(2) `Engine.get_process_frames()` 与 `_process(delta)` 帧对齐 — coalesce 单帧聚合不跨帧；(3) `NOTIFICATION_WM_WINDOW_FOCUS_OUT` 不调用 `set_process(false)` — focus_lost 不冻结时间；(4) `ConfigFile` 写入 `user://settings.cfg` 在 Steam Deck 已验证读写权限 |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0002（Autoload Load Order — DayManager 第 1 个 autoload） / ADR-0003（Priority Listener Bus — `hour_tick` opt-in / try-catch 隔离） / ADR-0004（Save Schema — TimeCalendarSaveData typed Resource v1） / ADR-0006（State Ownership — DayManager 拥有 `_in_game_seconds` / `_current_day` / `_current_phase` / `_current_season` / `_is_residual`） / ADR-0008（Determinism — int(floor) 截断 / single failure 不破坏单调性） / ADR-0009（Dialogue Resume — walk-home cinematic dialogue grace 协议） / ADR-0010（State Machine Charter — DayLifecycle 7 phase + Season 4 value + residual freeze 跨 3 SM） |
| **Enables** | ADR-0007 D-X amendment（R-LINT-CI-018+：time_scale 范围检查 / `_post_day_ended` 自愈触发器静态扫描）— optional 后续 / control-manifest update（time-calendar D-rules 锁入 manifest） |
| **Blocks** | Epic time-calendar-implementation（DayManager autoload 实施 + Settings UI 滑条 + walk-home cinematic 实施 — 全部依赖本 charter） / Epic letter-data-state-machine（letter-data L3 仲裁 ts 精度依赖本 charter D-1 int(floor) 协议 + dialogue freeze） |
| **Ordering Note** | 本 ADR 是 **time-calendar 系统的 charter ADR**（与 ADR-0011 charter content/i18n 同 pattern；ADR-0009 dialogue resume carve-out 是 time-calendar 横切补丁，本 ADR 是 time-calendar 主体）。Sprint N+5 与 ADR-0011 并行实施可行（无文件交集）。 |

## Context

### Problem Statement

`time-calendar` 系统是项目最底层 Foundation 系统（Layer 0）—— DayManager autoload 必须第 1 个加载、是项目唯一时间源、驱动 letter-data L1/L2/L3 三大公式、决定 walk-home cinematic 节奏、是 ESC 菜单 / dialogue / writing_journal / walk-home 4 个 frozen condition 的协议起点。当前 22 个 TR 中 **11 个仍为 GAP**（架构 review v9 标识为最大积压区），其中 7 个是 D-rule 级关键决策点（time_scale 推进协议、9 typed signals 完整签名、lag-spike coalesce 协议、walk-home cinematic 4.0s 三段拆解、time_scale Settings 滑条、reset_to_day_one() new-game API、_post_day_ended 启动期自愈）。

无 charter 后果：
- letter-data 实施期 L3 仲裁 ts 精度可能用 `int()` 截断（应为 `int(floor())`）→ 跨 -0.5 / +0.5 边界舍入差 1（破坏单调性，letter A vs B 仲裁错位）
- walk-home cinematic 三段时长被实施者主观决定（fade 0.8 / walk 2.5 / fade-from 0.7 都可能）→ 整体 4.0s 漂移，破坏 art-bible「24:00 这一刻有物质性」
- time_scale Settings 滑条放在 game save 还是 user profile 不锁 → 玩家切档发现节奏偏好被吞，破坏 accessibility 联动
- _post_day_ended 启动期自愈缺位 → save-load Edge D.1（ending letter delivered + is_residual=false 异常组合）启动卡死或玩家进入"假活"状态（letter-data frozen 但 day 仍推进）

### Constraints

- **Engine**: Godot 4.6 typed signal 严格签名（4.5+ enforcement）
- **Performance**: DayManager._process(delta) P95 ≤ 0.1 ms（TR-008 已锁）；单帧 lag-spike _process 总耗时 < 8.3 ms 半帧硬契约（TR-014 已锁）
- **Save Schema**: TimeCalendarSaveData v1（4 字段：version + current_day + current_season + is_residual）已 ADR-0004 D-1 锁；本 ADR 不增改 schema
- **Backward Compat**: ADR-0009 dialogue resume carve-out / ADR-0010 state machine charter / ADR-0006 state ownership / ADR-0003 priority listener bus 已锁的接口/协议必须不破坏
- **Settings 持久化**: time_scale 必须放 user profile（非 game save），跨档继承 — accessibility 与 letter-data 设计意图联锁
- **Determinism**: ADR-0008 D-1/D-3 int(floor) + 单调性约束适用于本 ADR 全部公式

### Requirements

- D-1 in_game_seconds 推进协议 + 4 frozen 条件 + focus_lost 不冻结显式约束（TR-002/015/016）
- D-2 9 typed signals 完整签名清单 + Godot 4.6 强类型 enforcement（TR-003/017）
- D-3 lag-spike 单帧 coalesce 协议（hour_tick latest + phase_changed oldest→newest，TR-006）
- D-4 walk-home cinematic 4.0s 三段拆解（fade 1.5 + walk 2.0 + fade-from 0.5）+ ESC 菜单兼容（TR-009/020）
- D-5 time_scale Settings 滑条 3 档（16/24/48）+ user profile 持久化 + 立即生效不重置 seconds（TR-012）
- D-6 reset_to_day_one() new-game API（TR-019）
- D-7 _post_day_ended 启动期自愈（ending-trigger delivered 且 is_residual=false → 强制修正 + warning，TR-022）

## Decision

### D-1 时钟推进 + 4 frozen 条件 + focus_lost 不冻结（TR-002/015/016）

**协议**:

```gdscript
# DayManager.gd
var _in_game_seconds: float = 0.0           # float 累加，亚秒精度供 lighting 平滑插值
var _time_scale: float = 24.0               # 默认；从 user profile 读取（D-5）
var _frozen_reasons: Dictionary = {}        # {reason_key: bool} — 多源冻结合并

func _process(delta: float) -> void:
    if _is_residual:
        return                              # ADR-0010 D-4 + ADR-0006 D-5 residual freeze
    if _frozen_reasons.size() > 0:
        return                              # 任意 frozen 条件激活即冻结
    _in_game_seconds += delta * _time_scale
    if _in_game_seconds >= 86400.0:
        _in_game_seconds = 86400.0          # clamp，walk-home cinematic 触发由 D-4 接管
    _detect_phase_and_hour_transitions()    # 见 D-3 coalesce 协议

# Frozen 条件 4 项 — 显式 reason key（不允许字符串字面量直写）
const FROZEN_MENU_OPEN: StringName = &"menu_open"
const FROZEN_DIALOGUE: StringName = &"dialogue_active"
const FROZEN_POST_WALK_HOME: StringName = &"post_walk_home"
const FROZEN_WRITING_JOURNAL: StringName = &"writing_journal"

func freeze_time(reason: StringName) -> void:
    _frozen_reasons[reason] = true

func unfreeze_time(reason: StringName) -> void:
    _frozen_reasons.erase(reason)
```

**Read-out 协议**（ADR-0008 D-1 联锁 — letter-data L3 ts 精度）:
```gdscript
func get_in_game_seconds_int() -> int:
    return int(floor(_in_game_seconds))     # 截断至 int，单调性硬契约
```
任何下游读取 ts（letter delivered_at_timestamp / inner-monologue 排序 ts / save snapshot ts）**必须**走 `get_in_game_seconds_int()`，禁止直读 `_in_game_seconds` float 或 `int(_in_game_seconds)`（后者 truncate 行为在负值未定义）。

**focus_lost 不冻结**（D6 cleanup 锁 + TR-015）:
- DayManager **不订阅** `NOTIFICATION_WM_WINDOW_FOCUS_OUT`
- DayManager **不订阅** `get_tree().auto_accept_quit` / `Engine.physics_jitter_fix` 任何 focus / window 事件
- **Why**: focus_lost 自动冻结允许玩家 alt-tab 挂机刷时间绕过 walk_home 节奏意图；不冻结防止"游戏放后台空挂、回来发现 in_game_seconds 已耗尽" — 后者权衡更轻（玩家只需 ESC 主动暂停）

**dialogue freeze 协议**（TR-016 + ADR-0009 D-2 联锁）:
- SceneManager 进入 dialogue 状态时调 `DayManager.freeze_time(FROZEN_DIALOGUE)`
- SceneManager 离开 dialogue 状态时调 `DayManager.unfreeze_time(FROZEN_DIALOGUE)`
- ESC 菜单同时打开 dialogue 时 `_frozen_reasons` 累加两个 key（任意一个 unfreeze 不解冻另一个）

**Risks**:
- R-1 下游误用 `_in_game_seconds` float 或 `int()` 直接截断 → ADR-0007 amendment 增 lint：`tools/check_in_game_seconds_readers.gd` 静态扫描所有 `DayManager.in_game_seconds` 引用必须经 `get_in_game_seconds_int()` 公开 getter

### D-2 9 typed signals 完整签名清单 + Godot 4.6 强类型 enforcement（TR-003/017）

**完整 signal 清单**（Godot 4.6 typed signature，4.5+ 强签名 enforcement）:

```gdscript
# DayManager.gd — 9 typed signals
signal day_started(day: int)
signal day_ended(day: int)
signal season_started(season: Season)         # Season enum: autumn / winter_locked / spring_locked / season_ended（ADR-0010 D-4）
signal season_ended(season: Season)
signal phase_changed(from_phase: DayPhase, to_phase: DayPhase)   # DayPhase enum 6 值（GDD Rule 4：morning / forenoon / afternoon / dusk / late_night / night）
signal late_night_warning(hour: int)          # 22:00 软警告
signal late_night_pulse(hour: int)            # 23:00 单 pulse
signal walk_home_started(day: int)            # 24:00 cinematic 起
signal walk_home_completed(day: int)          # 4.0s 后；触发 at_home_late_night 状态切换

# hour_tick 是 opt-in priority listener bus signal（ADR-0003 D-5 锁；不在此处 declare 普通 signal）
# DayManager 内部维护 _OPT_IN_SIGNALS = [&"hour_tick"]，emit 时只走 priority listener 列表
```

**Godot 4.6 强类型 enforcement**（TR-017）:
- 所有 9 signal **必须** typed signature；`signal day_started(day)` 无 type hint 是 lint 失败（R-LINT-EDITOR-016 已 ADR-0007 锁）
- 下游 `.connect()` 接收的 Callable **必须** typed Lambda 或 typed func；4.6 不再容忍 `func _on_day_started(day): ...`（无 type）— 必须 `func _on_day_started(day: int) -> void:`
- typed mismatch 在 4.6 是 **runtime error**（4.5 仅 warning），CI lint `tools/check_typed_signal_callbacks.gd` 静态扫描所有 `register_priority_listener("day_started", ...)` 与 `.connect()` 调用点的 Callable 签名必须 typed

**与 ADR-0003 联锁**:
- 9 signal 中 `day_started` / `day_ended` / `season_ended` / `phase_changed` 同时走普通 Godot signal **和** priority listener bus（ADR-0003 D-1）
- `hour_tick` 仅 priority listener bus（ADR-0003 D-5 + `_OPT_IN_SIGNALS` 常量锁）
- `late_night_warning` / `late_night_pulse` / `walk_home_started` / `walk_home_completed` / `season_started` 仅普通 Godot signal（无 priority 排序需求）

**Risks**:
- R-2 typed signal 签名漂移（如新人加 `signal day_started(day: int, season: Season)` 多参数）→ ADR-0007 amendment 锁 signal 签名 schema：CI lint `tools/check_signal_signatures.gd` 比对 `.gd` 文件 signal 声明 vs charter 锚点表

### D-3 lag-spike 单帧 coalesce 协议（TR-006）

**协议**（GDD Rule 4 line 787 已设计层锁定，本 ADR 升级为工程合同）:

```gdscript
# DayManager._process 内 phase / hour 边界检测
func _detect_phase_and_hour_transitions() -> void:
    var prev_hour: int = _last_emitted_hour
    var prev_phase: DayPhase = _last_emitted_phase
    var curr_hour: int = _derive_hour_from_seconds(_in_game_seconds)
    var curr_phase: DayPhase = _derive_phase_from_hour(curr_hour)

    # hour_tick coalesce: 单帧跨多 hour 边界仅 emit latest（跳过中间值）
    if curr_hour != prev_hour:
        _emit_priority_signal(&"hour_tick", [curr_hour])    # latest hour
        _last_emitted_hour = curr_hour

    # phase_changed coalesce: 单帧跨多 phase 边界仅 emit (oldest→newest) 单 pair
    if curr_phase != prev_phase:
        phase_changed.emit(prev_phase, curr_phase)          # oldest_known → newest
        _last_emitted_phase = curr_phase
```

**契约要点**:
- **hour_tick**: latest only — 例 in_game_seconds 35900 → 39950（单帧跨 hour=10 与 hour=11 两个边界）→ emit `hour_tick(11)`，**不发** `hour_tick(10)`
- **phase_changed**: 仅发 (prev_phase, curr_phase) 单 pair —  例 morning → afternoon（跨 forenoon）→ emit `phase_changed(morning, afternoon)`，**不发** `phase_changed(morning, forenoon)` + `phase_changed(forenoon, afternoon)` 两次
- **理由**: 卡顿后游戏不应出现 LUT 关键帧快速闪动 / Audio 多次 bank 切换；玩家看到的是从卡顿前状态直接跳到卡顿后状态，视觉/听觉是单次平滑切换（GDD Rule 4 已设计意图锁）
- **Lighting 实现注**: 接到 hour_tick(11) 后用差值 (hour=10 → hour=11) 做插值即可；若需严格走过 hour=10 关键帧（极少数艺术需求），订阅 in_game_seconds 自己采样而非依赖 hour_tick

**day_started / day_ended 不 coalesce**:
- 这两个信号由玩家显式触发（[出门] / [写日志] 按钮），不可能由 lag-spike 引发；不在 coalesce 协议范围内
- 若实施期发现"单帧跨日"异常（如 reset_to_day_one() 同帧 day_ended + day_started），按 ADR-0006 D-1 + ADR-0010 D-3 单一写入者协议处理（顺序：day_ended → save → day_started），不走 coalesce

**Risks**:
- R-3 实施者用单独 hour_tick(10) + hour_tick(11) 两次 emit 替代 coalesce → CI lint `tools/check_signal_emit_loops.gd` 扫描 `_process` 路径内对 `hour_tick` 的多次 emit（同帧 > 1 次为 lint failure）

### D-4 walk-home cinematic 4.0s 三段拆解 + ESC 菜单兼容（TR-009/020）

**三段时长锁**:

| 阶段 | 时长 | 视觉 | 玩家可感知 |
|---|---|---|---|
| Fade-to-black | **1.5s** | 屏幕从当前场景 fade 至全黑 | 当前场景平静淡出（暖光衰减视觉记忆） |
| Walk silhouette | **2.0s** | 全黑 + 角色与迪发果剪影由屏幕右向左走过 | 听到脚步音 + 远处虫鸣（Pillar 1 温柔接住） |
| Fade-from-black | **0.5s** | 屏幕从全黑 fade 至 at_home_late_night 场景 | 已到家门口，控制权恢复 |
| **总计** | **4.0s** | — | — |

**触发协议**:
```gdscript
# DayManager._process 检测到 in_game_seconds >= 86400.0 时
if not _walk_home_active and not _is_residual:
    _walk_home_active = true
    walk_home_started.emit(_current_day)         # SceneManager 接管 cinematic 渲染
    freeze_time(FROZEN_POST_WALK_HOME)           # 进入冻结，4.0s 后到家
    # SceneManager 跑 1.5 + 2.0 + 0.5 三段后 emit 完成事件
    # walk_home_completed 在 SceneManager fade-from 完成时由其调用 DayManager.complete_walk_home()
```

**ESC 菜单兼容协议**（TR-020）:
- ESC 菜单在 walk-home cinematic 期间**可用**（菜单层 CanvasLayer layer ≥ 200 覆盖在 fade/cinematic 视觉之上）
- ESC 打开时调 `freeze_time(FROZEN_MENU_OPEN)`；4.0s 计时器走 `Engine.get_process_delta_time()` 但 SceneManager cinematic Tween/AnimationPlayer **必须** `process_mode = Node.PROCESS_MODE_ALWAYS` 在菜单暂停时仍跑动画完成度计算 — **修正：** menu_open 期间 cinematic 暂停（SceneTween `pause_mode = Node.PAUSE_MODE_STOP`），菜单关闭后从被打断处续播
- **澄清**：cinematic 的 4.0s 时长走 SceneTree.create_timer + Tween + AnimationPlayer（PAUSE_MODE_STOP），菜单冻结期间 cinematic 暂停，**不**像 ADR-0009 dialogue 那样独立 unscaled timer。理由：walk-home 是叙事 cinematic，玩家暂停后应等同暂停（Pillar 1 温柔，不让玩家觉得 "我开了菜单结果错过镜头"）；ADR-0009 dialogue 是玩家阅读期，timer 走独立通道是因为对话 UI 自己在 dialogue 层

**与 ADR-0009 dialogue grace 协议联锁**:
- 若 in_game_seconds 跨过 86400 时玩家正处于 dialogue（dialogue 已 freeze_time(FROZEN_DIALOGUE)）→ in_game_seconds clamp 于 86400，walk_home_started **不**立即发射；dialogue 结束 unfreeze 后 DayManager._process 检测 _in_game_seconds >= 86400 触发 walk_home（ADR-0009 D-4 grace 协议；TR-018 已覆盖）

**Risks**:
- R-4 cinematic 三段时长被实施者 art-team 调成 1.0/2.5/0.5 → control-manifest 锁三段常量 `CINEMATIC_FADE_OUT_SEC = 1.5` / `CINEMATIC_WALK_SEC = 2.0` / `CINEMATIC_FADE_IN_SEC = 0.5`（external constants），改值需 ADR amendment
- R-5 ESC 菜单在 cinematic 期间不可用导致玩家被关 4 秒 → 已显式契约 `ESC 可用 + cinematic 暂停` 双锁

### D-5 time_scale Settings 滑条 + user profile 持久化（TR-012）

**滑条 3 档**（GDD Player-Exposed Knobs 已锁，本 ADR 升级为工程合同）:

| 档位 | time_scale | 一日 wall-clock | 用途 |
|---|---|---|---|
| 慢 | 16.0 | 90 min | accessibility 联动（高字号 / TTS / reading pace 慢） |
| 中（默认） | 24.0 | 60 min | Spiritfarer 同量级，推荐 |
| 快 | 48.0 | 30 min | Vertical Slice 风格，路线压力大 |

**持久化协议**:
```gdscript
# Settings 写入 user://settings.cfg（ConfigFile）— 非 game save
const SETTINGS_PATH := "user://settings.cfg"
const SECTION := "time_calendar"
const KEY_TIME_SCALE := "time_scale"

func save_time_scale_preference(scale: float) -> void:
    var cfg := ConfigFile.new()
    cfg.load(SETTINGS_PATH)                       # 容忍首次不存在
    cfg.set_value(SECTION, KEY_TIME_SCALE, scale)
    cfg.save(SETTINGS_PATH)

func load_time_scale_preference() -> float:
    var cfg := ConfigFile.new()
    var err := cfg.load(SETTINGS_PATH)
    if err != OK:
        return 24.0                               # 默认
    return cfg.get_value(SECTION, KEY_TIME_SCALE, 24.0)
```

**关键不变量**:
- time_scale **跨 game save 继承**（user profile 级，与具体存档解耦）— 玩家偏好不被吞
- 切换**立即生效不重置 in_game_seconds**（推进速率变化、累计值不动）— GDD AC line 1032 锁
- 滑条仅 3 档（16/24/48），不暴露任意 float — UI 滑条 step=8.0 + min=16 + max=48 + 3 个 snap 点
- 范围硬约束 16.0–72.0（GDD § Tuning Knobs line 665）— Settings 滑条只暴露 16/24/48；72.0 仅供 dev console / lint 边界（非玩家可达）

**Risks**:
- R-6 实施者把 time_scale 写进 SaveData root → 违 ADR-0006 D-5 + ADR-0008 D-1 联锁；CI lint `tools/check_save_data_fields.gd` 已锁 SaveData root schema（TimeCalendarSaveData 仅 4 字段：version + current_day + current_season + is_residual）— time_scale 不在 schema 中是被动锁
- R-7 切换 time_scale 时实施者重置 _in_game_seconds = 0.0 → 单元测试 `test_time_scale_change_preserves_seconds` 强制覆盖（GUT 框架 ADR-0007 已锁）

### D-6 reset_to_day_one() new-game API（TR-019）

**API 签名**:
```gdscript
# DayManager.gd — public API
func reset_to_day_one() -> void:
    """
    清回首次游戏初值。仅 SaveSystem.start_new_game() 调用；其它路径调用 push_warning + 拒绝。
    """
    if not _is_caller_save_system():
        push_warning("reset_to_day_one() called outside SaveSystem; ignored")
        return
    _in_game_seconds = 0.0
    _current_day = 1
    _current_phase = DayPhase.MORNING
    _current_season = Season.AUTUMN
    _is_residual = false
    _frozen_reasons.clear()
    _walk_home_active = false
    _last_emitted_hour = -1                       # 强制下一帧 emit hour_tick(6)
    _last_emitted_phase = DayPhase.NIGHT          # sentinel，强制下一帧 emit phase_changed(night, morning)
    # 不发 day_started — 由玩家点 [出门] 触发 day_started(1)
```

**调用守门**:
- `_is_caller_save_system()` 用 `get_stack()` 检测调用栈中是否含 SaveSystem.gd（GDScript 4.6 stack trace 4.5+ 已可用 — `Script Backtracing` 4.5 release 锁）
- 仅 SaveSystem.start_new_game() / SaveSystem._handle_corrupted_save_recovery() 两处合法调用点
- 其它误调用（如菜单 [新游戏] 按钮直调）→ push_warning + return；不 crash 不抛异常（Pillar 1 温柔）

**与 ADR-0006 联锁**:
- DayManager 是 _in_game_seconds / _current_day / _current_phase / _current_season / _is_residual 的 single writer；reset_to_day_one() 是这 5 个字段唯一允许 mutator 之外的 batch 写入路径
- residual_write_deny 协议（ADR-0006 D-5）对 reset_to_day_one() **不适用**（该 API 是新游戏路径，逻辑上先于 residual 状态）

**Risks**:
- R-8 reset_to_day_one() 在游戏进行中误触发 → caller 守门 + push_warning 双锁；CI lint `tools/check_reset_callers.gd` 静态扫描所有 `reset_to_day_one()` 调用点必须在 SaveSystem.gd 内

### D-7 _post_day_ended 启动期自愈（TR-022）

**协议**:
```gdscript
# DayManager.gd
func _post_day_ended(day: int) -> void:
    """
    在 day_ended LOWEST=999 listener（含 SaveSystem.save_now()）全部完成后触发。
    职责：is_residual 切换决策 + 启动期自愈检测。
    """
    # 启动期自愈（save-load Edge D.1 carry-forward）
    if _detect_ending_letter_delivered() and not _is_residual:
        push_warning("[DayManager] _post_day_ended self-heal: ending-trigger letter delivered but is_residual=false; force is_residual=true")
        _is_residual = true
        # SaveSystem 拿到下一次 day_ended 才会再次 save；本次自愈仅修内存状态
        # 玩家在下次 day_ended 前若崩溃，下次启动会再次自愈（幂等）

func _detect_ending_letter_delivered() -> bool:
    """检测 letter-data 中是否含 ending-trigger letter 处于 delivered/archived 状态"""
    if not LetterDataSystem:
        return false
    return LetterDataSystem.has_ending_letter_in_terminal_state()
```

**触发时机**（save-load Rule 9.5 + ADR-0003 priority bus 联锁）:
1. day_ended(N) emit → priority listeners HIGHEST=0 (LetterDataSystem) → NORMAL=100 → LOWEST=999 (SaveSystem) 全部完成
2. DayManager._post_day_ended(N) 调用（钩子，非 signal — ADR-0003 D-7 protected hook 协议）
3. _post_day_ended 内：先检测自愈，再 is_residual 切换（详见 GDD Rule 9 + save-load Rule 9.5）

**与 letter-data ending-trigger 协议联锁**:
- LetterDataSystem.has_ending_letter_in_terminal_state() 是公开 query API（read-only，ADR-0006 D-2）
- ending-trigger letter 由 GDD letter-data § ending-trigger 锁（特定 letter ID metadata `is_ending_trigger: true`）
- 自愈仅修 _is_residual 字段；不补发任何 signal（避免连锁副作用）

**幂等性**:
- 自愈每次 _post_day_ended 都会跑（不只启动期）—保证多日跨档 / 异常崩溃后下次 day_ended 必然修正
- _is_residual 已 true 时跳过（短路）
- push_warning 仅在首次修正发出（用 _last_self_heal_day 去重）

**Risks**:
- R-9 自愈逻辑误触发（如 LetterDataSystem mock 测试中误返回 true）→ 单元测试 `test_post_day_ended_self_heal_idempotent` + `test_post_day_ended_no_self_heal_when_already_residual` 双覆盖
- R-10 自愈与 ADR-0009 dialogue resume carve-out 协议冲突（dialogue 期间 day_ended 延迟）→ 不冲突，dialogue 结束才走 day_ended 流程，_post_day_ended 在 LOWEST 之后跑（同 letter-data carve-out 节奏）

### Architecture Diagram

```
┌─────────────────────────────────────────────────────────────────────┐
│ DayManager (autoload #1, ADR-0002)                                  │
│ ┌─────────────────────────────────────────────────────────────────┐ │
│ │ _process(delta):                                                │ │
│ │   if _is_residual: return                  (ADR-0010 D-4)       │ │
│ │   if _frozen_reasons.size() > 0: return    (D-1 4 reasons)      │ │
│ │   _in_game_seconds += delta * _time_scale                       │ │
│ │   if _in_game_seconds >= 86400.0:                               │ │
│ │     _in_game_seconds = 86400.0                                  │ │
│ │     if not _walk_home_active: trigger_walk_home() (D-4)         │ │
│ │   _detect_phase_and_hour_transitions()     (D-3 coalesce)       │ │
│ └─────────────────────────────────────────────────────────────────┘ │
│                                                                     │
│ 9 typed signals (D-2):                                              │
│   day_started(int) / day_ended(int)        ─┐                       │
│   season_started(Season) / season_ended    ─┤  Priority bus + plain │
│   phase_changed(DayPhase, DayPhase)        ─┘  Godot signal (R3)    │
│   late_night_warning(int) / late_night_pulse(int)  plain only       │
│   walk_home_started(int) / walk_home_completed(int) plain only      │
│   hour_tick(int) [_OPT_IN_SIGNALS, ADR-0003 R5]    priority only    │
│                                                                     │
│ Public API:                                                         │
│   get_in_game_seconds_int() -> int         (D-1 + ADR-0008)         │
│   freeze_time(reason: StringName) / unfreeze_time(reason)           │
│   reset_to_day_one() -> void               (D-6 + caller guard)     │
│   register_priority_listener(...)          (ADR-0003 D-1)           │
│                                                                     │
│ Hooks (protected, internal):                                        │
│   _post_day_ended(day: int)                (D-7 + save-load 9.5)    │
└─────────────────────────────────────────────────────────────────────┘
        │
        ├── frozen by → SceneManager.dialogue_state (FROZEN_DIALOGUE)
        ├── frozen by → MenuController.esc_open    (FROZEN_MENU_OPEN)
        ├── frozen by → JournalScene.active        (FROZEN_WRITING_JOURNAL)
        ├── frozen by → walk_home post-trigger     (FROZEN_POST_WALK_HOME)
        │
        ├── time_scale loaded from → user://settings.cfg (D-5)
        │
        └── self-heal calls → LetterDataSystem.has_ending_letter_in_terminal_state()
                              ↓
                              if true and not _is_residual: force _is_residual = true
```

### Key Interfaces

| 接口 | 类型 | 锚点 ADR | 锚点 GDD |
|---|---|---|---|
| `DayManager.get_in_game_seconds_int() -> int` | public read-only | ADR-0008 D-1 / ADR-0006 D-2 | time-calendar Rule 2 |
| `DayManager.freeze_time(reason: StringName)` / `unfreeze_time(reason)` | public mutator | ADR-0006 D-1 single writer 例外（多源叠加协议） | time-calendar Rule 2 |
| `DayManager.reset_to_day_one() -> void` | public mutator + caller guard | ADR-0006 D-1 | time-calendar AC line 1031 |
| `DayManager._post_day_ended(day: int)` | protected hook | ADR-0003 D-7 + save-load Rule 9.5 | time-calendar Rule 9 + save-load Edge D.1 |
| 9 typed signals 完整签名 | Godot 4.6 typed | ADR-0003 D-1 + D-5 + ADR-0007 R-LINT-EDITOR-016 | time-calendar Rule 3 + 4 + 5 + 6 |
| `_OPT_IN_SIGNALS = [&"hour_tick"]` | DayManager 内部常量 | ADR-0003 D-5 + R-LINT-EDITOR-001..024 | time-calendar Rule 4 |
| `CINEMATIC_FADE_OUT_SEC = 1.5` / `CINEMATIC_WALK_SEC = 2.0` / `CINEMATIC_FADE_IN_SEC = 0.5` | external constants | control-manifest 锁 | time-calendar Rule 5 |
| Settings ConfigFile path `user://settings.cfg` section `[time_calendar]` key `time_scale` | persistence | ADR-0005 atomic write 不适用（user profile 级，非 game save） | time-calendar Rule 2 + Player-Exposed Knobs |


## Alternatives Considered

### Alternative 1: time_scale 进 SaveData root（每存档独立时间偏好）

- **Description**: TimeCalendarSaveData v1 schema 增 `time_scale: float` 第 5 字段；玩家不同存档可设不同 time_scale
- **Pros**: 不同 saves 切换可保留各自偏好；schema 自包含
- **Cons**: 违 GDD Player-Exposed Knobs line 907 + AC line 1033（time_scale 跨档继承 — accessibility 联动玩家通常一次性偏好不应每档重设）；破坏 ADR-0006 D-1 single writer 协议（time_scale 既需 setter 又需 SaveData 序列化路径）；schema migration 成本（v1 -> v2）
- **Rejection Reason**: accessibility 联动是设计意图，user profile 级是正确层；schema migration 成本不值

### Alternative 2: walk-home cinematic 独立 unscaled timer（同 ADR-0009 dialogue grace 协议）

- **Description**: walk-home 4.0s 走 SceneTree.create_timer + PROCESS_MODE_ALWAYS，菜单暂停时 cinematic 继续
- **Pros**: 与 ADR-0009 dialogue grace 协议结构对称（独立 timer + always process）
- **Cons**: walk-home 是叙事 cinematic（玩家被动观看），dialogue 是玩家阅读（玩家主动控制）；语义不同；玩家暂停后 cinematic 继续 = 错过镜头（破坏 Pillar 1 温柔意图）；art-team 4.0s 节奏设计前提是玩家完整观看
- **Rejection Reason**: 语义不对称是正确的；dialogue 与 walk-home 不应套同协议

### Alternative 3: focus_lost 自动冻结时间（防止后台空挂）

- **Description**: 订阅 NOTIFICATION_WM_WINDOW_FOCUS_OUT，自动调 freeze_time(FROZEN_FOCUS_LOST)
- **Pros**: 防止 后台空挂时间被消耗 的边缘 case
- **Cons**: 允许玩家 alt-tab 挂机刷时间绕过 walk_home 节奏意图；GDD Detailed Rules Rule 2 line 91 已显式锁 focus_lost 不冻结
- **Rejection Reason**: GDD 已显式设计意图锁；后台不冻结 + ESC 主动暂停权衡更轻

### Alternative 4: hour_tick / phase_changed 不 coalesce（按真实跨界全部 emit）

- **Description**: lag-spike 单帧跨多 hour 边界时按顺序 emit hour_tick(10) -> hour_tick(11)；phase_changed 同
- **Pros**: 下游 lighting / audio 可严格走过每个关键帧；语义完整
- **Cons**: 卡顿后 LUT 关键帧快速闪动 / Audio 多次 bank 切换；玩家可感知 卡顿后游戏抽搐；Pillar 1 温柔违反；GDD Rule 4 line 787 已设计层锁 coalesce
- **Rejection Reason**: 玩家体验优先于语义完整；少数严格关键帧需求由订阅者自己采样 in_game_seconds 实现

## Consequences

### Positive

- 22 个 time-calendar TR 中 11 个 GAP TR 收口（TR-002/003/006/009/012/015/016/017/019/020/022 — 其中 TR-003/017 typed signal 通过 D-2 显式锚定从 partial 升 covered）
- charter ADR pattern（同 ADR-0011）— 单 ADR 集中锁定整个系统的 D-rule 决策点，避免 detail-level fragmentation
- ADR-0007 lint amendment 路径已锁（R-1..R-10 风险全部映射到 lint 规则）— 实施期防御层就位
- Settings 持久化 user profile 路径锁定 — accessibility 联动设计意图工程层落地
- self-heal 协议幂等 + 调用守门 — 启动期异常组合的 假活 风险消除

### Negative

- ADR 体量较大（7 D 子项 + 4 alternatives + 10 risks + 完整 signal 签名表）— 实施者认知负担略高
- _post_day_ended 钩子是 protected（不走 signal）增加跨 autoload 调试难度 — 由 ADR-0003 D-7 protected hook 协议联锁缓解
- walk-home cinematic 4.0s 三段常量需 control-manifest 二次锁 — 一次性维护成本

### Risks

- R-1..R-10 已分布在各 D 子项末尾，全部映射到 ADR-0007 lint amendment / 单元测试覆盖路径
- R-additional：本 ADR 与 ADR-0011 charter 同 sprint 实施时，content/i18n（ADR-0011）与 time/calendar（ADR-0012）是独立子目录无文件交集，并行可行 — 但二者均触及 SaveData 边界（ADR-0011 只读 i18n_key、ADR-0012 写 current_day/season/is_residual），实施 sprint 应先实施 ADR-0012 再 ADR-0011（time-calendar 是更底层 Foundation 层）

## GDD Requirements Addressed

| GDD System | Requirement | How This ADR Addresses It |
|------------|-------------|--------------------------|
| time-calendar.md | TR-time-calendar-002（in_game_seconds 推进 + 4 frozen + focus_lost 不冻结） | D-1 _process 协议 + 4 FROZEN reason key + focus_lost 显式不订阅契约 |
| time-calendar.md | TR-time-calendar-003（9 typed signals 完整签名清单） | D-2 9 signal typed signature 清单 + Godot 4.6 强类型 enforcement |
| time-calendar.md | TR-time-calendar-006（lag-spike 单帧 coalesce） | D-3 hour_tick latest only + phase_changed 单 pair (oldest->newest) 协议 |
| time-calendar.md | TR-time-calendar-009（walk-home cinematic 4.0s） | D-4 三段拆解 1.5/2.0/0.5 + control-manifest 常量锁 |
| time-calendar.md | TR-time-calendar-012（time_scale Settings 滑条） | D-5 ConfigFile user profile 持久化 + 3 档滑条 + 立即生效不重置 seconds |
| time-calendar.md | TR-time-calendar-015（focus_lost 不冻结时间） | D-1 显式不订阅 NOTIFICATION_WM_WINDOW_FOCUS_OUT 契约 |
| time-calendar.md | TR-time-calendar-016（dialogue 冻结 in_game_seconds） | D-1 FROZEN_DIALOGUE reason key + ADR-0009 D-2 联锁 |
| time-calendar.md | TR-time-calendar-017（typed signal 强类型签名 4.6） | D-2 4.6 强 enforcement + CI lint check_typed_signal_callbacks.gd |
| time-calendar.md | TR-time-calendar-019（reset_to_day_one new-game API） | D-6 API 签名 + caller guard via get_stack() |
| time-calendar.md | TR-time-calendar-020（ESC menu 在 walk-home 期间可用） | D-4 ESC 菜单 CanvasLayer layer >= 200 + cinematic PAUSE_MODE_STOP 协议 |
| time-calendar.md | TR-time-calendar-022（_post_day_ended 启动期自愈） | D-7 _detect_ending_letter_delivered 检测 + 强制 is_residual=true + push_warning |

**预期 TR 翻转**: 11 个 TR 全 GAP -> COVERED（22 个 time-calendar TR 中 GAP 从 11 -> 0）

**覆盖率影响**: 79/119 (66.4%) -> 90/119 (75.6%)（+9.2 pp，跨过 PASS 70% 门槛 5.6 pp）

## Performance Implications

- **CPU**: DayManager._process P95 <= 0.1 ms（TR-008 已锁，本 ADR D-1/D-3 实现走简单 float 加法 + 整数比较，预算充足）；coalesce 协议本身不增 CPU（仅减少 emit 次数）
- **Memory**: _frozen_reasons Dictionary 多源叠加，max 4 entries（4 frozen reason 上限），可忽略；ConfigFile 单文件 < 1 KB
- **Load Time**: ConfigFile.load() 启动期一次性读取，< 5 ms（SteamDeck baseline，pre-cutoff 稳定 API）
- **Network**: N/A（单机游戏）

## Migration Plan

**Sprint N+5（与 ADR-0011 并行；先后顺序：ADR-0012 先）**:

1. DayManager.gd 实现：
   - D-1 _process + freeze/unfreeze + get_in_game_seconds_int + 4 FROZEN reason key
   - D-2 9 typed signal declaration（含 _OPT_IN_SIGNALS 锁 hour_tick）
   - D-3 _detect_phase_and_hour_transitions coalesce
   - D-6 reset_to_day_one() + caller guard via get_stack()
   - D-7 _post_day_ended hook + _detect_ending_letter_delivered
2. SceneManager.gd 协作：
   - D-4 walk-home cinematic 三段（1.5/2.0/0.5）+ Tween/AnimationPlayer PAUSE_MODE_STOP
   - dialogue 状态切换调 freeze_time(FROZEN_DIALOGUE) / unfreeze
3. Settings UI：
   - D-5 滑条 3 档（16/24/48）+ ConfigFile 读写
4. ADR-0007 amendment（D-X：R-LINT-CI-018..023）：
   - check_in_game_seconds_readers.gd（R-1）
   - check_typed_signal_callbacks.gd（R-2）
   - check_signal_signatures.gd（R-2 续）
   - check_signal_emit_loops.gd（R-3）
   - check_save_data_fields.gd（R-6 — schema 锁，已存在则增字段检查）
   - check_reset_callers.gd（R-8）
5. control-manifest update：
   - 锁 CINEMATIC_FADE_OUT_SEC / CINEMATIC_WALK_SEC / CINEMATIC_FADE_IN_SEC 三常量
   - 锁 SETTINGS_PATH / SECTION / KEY_TIME_SCALE 三 ConfigFile 路径常量
   - 锁 4 FROZEN reason key（FROZEN_MENU_OPEN / FROZEN_DIALOGUE / FROZEN_POST_WALK_HOME / FROZEN_WRITING_JOURNAL）

**Backward Compat**:
- ADR-0009 dialogue resume / ADR-0010 state machine charter / ADR-0006 state ownership / ADR-0003 priority listener bus 全部前置 ADR 已锁接口本 ADR 不破坏
- TimeCalendarSaveData v1 schema 不变（time_scale 不进 SaveData root）

## Validation Criteria

**Unit tests（GUT 框架，ADR-0007 已锁 70% 覆盖率）**:
- test_in_game_seconds_advances_by_time_scale — D-1 推进协议
- test_focus_lost_does_not_freeze_time — D-1 + TR-015
- test_dialogue_freeze_and_unfreeze — D-1 + TR-016
- test_4_frozen_reasons_stack — D-1 多源叠加
- test_int_floor_truncation_negative_safety — D-1 + ADR-0008 D-1
- test_9_typed_signals_strict_signature — D-2 + TR-003/017
- test_lag_spike_hour_tick_coalesce_latest_only — D-3
- test_lag_spike_phase_changed_single_pair — D-3
- test_walk_home_cinematic_4_0_seconds_total — D-4
- test_esc_menu_pauses_walk_home_cinematic — D-4 + TR-020
- test_dialogue_grace_postpones_walk_home — D-4 + ADR-0009 D-4
- test_time_scale_change_preserves_seconds — D-5
- test_time_scale_persists_across_game_saves — D-5
- test_reset_to_day_one_caller_guard — D-6
- test_post_day_ended_self_heal_idempotent — D-7
- test_post_day_ended_no_self_heal_when_already_residual — D-7

**Integration tests**:
- 跨日（day_ended -> save -> day_started）多日推进 ts 单调性（letter-data L3 仲裁前置）
- ending letter delivered + is_residual=false 异常组合启动后下次 day_ended 自愈（D-7 + save-load Edge D.1）
- ESC 菜单在 walk-home cinematic 任意时间点打开/关闭后续播完成（D-4 + TR-020）

**Performance baselines（CI bench）**:
- DayManager._process P95 <= 0.1 ms
- 单帧 lag-spike _process 总耗时 < 8.3 ms
- ConfigFile.load() startup <= 5 ms

**Architecture review v10 PASS criteria**:
- TR-time-calendar-002/003/006/009/012/015/016/017/019/020/022 全 COVERED
- 总覆盖率 >= 70%（预期 75.6%）
- 0 cross-ADR 冲突保持（C(12,2)=66 配对累计）
- 0 engine compatibility 问题
- 0 GDD revision 修订（本 ADR 全部决策点 GDD line 已锁，仅升级为工程合同）

## Related Decisions

- ADR-0001 Save-Load End-to-End Performance Budget — DayManager 性能预算源
- ADR-0002 Autoload Load Order — DayManager 第 1 个 autoload
- ADR-0003 Priority Listener Bus — hour_tick opt-in / register_priority_listener API / try-catch 隔离
- ADR-0004 Save Schema — TimeCalendarSaveData v1 typed Resource
- ADR-0006 State Ownership Charter — DayManager 拥有 5 字段 single writer
- ADR-0007 Editor Validation / CI Lint Rules — 本 ADR risks R-1..R-10 全部映射到 lint amendment 路径
- ADR-0008 Determinism Charter — int(floor) + 单调性 + single failure 不破坏
- ADR-0009 Dialogue Resume Carve-Out — walk-home cinematic dialogue grace（TR-018 已覆盖）
- ADR-0010 State Machine Charter — DayLifecycle 7 phase + Season 4 value + residual freeze 跨 3 SM
- ADR-0011 Content/i18n Pipeline — 同 sprint 并行实施可行（无文件交集）
- design/gdd/time-calendar.md — canonical GDD（22 TR 全部锚点）
- design/gdd/save-load.md — Rule 9.5 carry-forward / Edge D.1 carry-forward
- design/gdd/letter-data-system.md — L3 仲裁 ts 精度 + ending-trigger letter metadata

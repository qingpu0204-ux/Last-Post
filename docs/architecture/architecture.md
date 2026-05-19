# 末班邮差 (Last Post) — Master Architecture

## Document Status

- **Version**: 1 (completed 2026-05-18)
- **Last Updated**: 2026-05-18
- **Engine**: Godot 4.6 (pinned 2026-02-12)
- **GDDs Covered**: game-concept.md · systems-index.md (22 MVP) · letter-data-system.md · resident-profile.md · save-load.md · scene-management.md · time-calendar.md
- **ADRs Referenced**: ADR-0001 ~ ADR-0012（全 12 Accepted ✓）
- **Companion Files**: traceability-index.md · tr-registry.yaml (v7) · control-manifest.md · architecture-review-2026-05-18-v10.md
- **Technical Director Sign-Off**: 2026-05-18 — APPROVED WITH CONDITIONS（lean mode；conditions 详见 §10）
- **Lead Programmer Feasibility**: SKIPPED — review mode = lean

---

## 1. Engine Knowledge Gap Summary

**Engine**: Godot 4.6（Released Jan 2026） · **LLM Training Cutoff**: ~Godot 4.3

### HIGH RISK Domains（项目触及）

| Domain | 变化 | 触及系统 | 状态 |
|---|---|---|---|
| **UI Dual-Focus（4.6）** | mouse/touch focus 与 keyboard/gamepad focus 分离 | F8 Input、P1 UI Framework、P2/P3 UI 屏幕 | ⚠️ 0 ADR 覆盖 — 见 §7 Required New ADRs |
| **Accessibility / AccessKit（4.5）** | Control 接入屏幕阅读器 | P1/P2/P3 + a11y tier | ⚠️ 0 ADR 覆盖 — 待 design/accessibility-requirements.md + ADR |
| **i18n CSV Plural（4.6）** | CSV 原生 plural + context，不依赖 Gettext | F9 Content Pipeline、Fe2/Fe3 | ✓ ADR-0011 covered（建议 minor amendment 显式注明 plural） |
| **Glow Rework（4.6）** | Glow 在 tonemapping 之前 + screen blend | P4 Lighting/Warm Glow | ⚠️ 0 ADR 覆盖 — 见 §7 |

### MEDIUM RISK Domains（项目触及）

| Domain | 变化 | 触及系统 | 状态 |
|---|---|---|---|
| **FileAccess.store_*（4.4）** | 返回 void → bool | F5 SaveSystem | ✓ ADR-0005 atomic write 假定 bool（建议 amendment 显式） |
| **duplicate_deep()（4.5）** | 嵌套 Resource 深拷贝 | F5 SaveSystem | ✓ ADR-0006 state ownership 建议 amendment 注明 |
| **NavigationServer2D（4.5）** | 独立 2D server | Fe1 Route Planning | ⚠️ 0 ADR — Route Planning GDD 未写时再评估 |
| **Typed signal（4.5）** | signal foo(p: Type) | F1/F7 + ALL | ✓ ADR-0003/0012 + control-manifest lint 已锁 |

### 不触及（HIGH 但 N/A）

- Jolt 3D physics（项目 2D）· IK system（无骨骼 IK）· D3D12（透明）· SSR / SMAA / Shader Baker（视情）

---

## 2. System Layer Map

20 个 systems-index MVP 系统（含 2 Infrastructure = 22） + Godot 4.6 Platform，映射到 5 层。依赖方向**只能向下，禁止同层循环或向上**。

```
┌──────────────────────────────────────────────────────────────┐
│ PRESENTATION LAYER  — UI / 视觉 / 音频                        │
│   P1 UI Framework [#19]              ⚠️HIGH dual-focus+AccessKit│
│   P2 Journal Book UI [#17]           ⚠️HIGH                    │
│   P3 Route Map UI [#18]              ⚠️HIGH                    │
│   P4 Lighting / Warm Glow [#8]       ⚠️HIGH glow rework        │
│   P5 Audio System [#9]               LOW                       │
├──────────────────────────────────────────────────────────────┤
│ FEATURE LAYER  — gameplay 系统                                │
│   Fe1 Route Planning [#10]           MEDIUM NavigationServer2D │
│   Fe2 Letter Delivery & Dialogue [#11] ⚠️HIGH i18n (ADR-0011)  │
│   Fe3 Inner Monologue [#14]          ⚠️HIGH i18n + 模板插值    │
│   Fe4 Keepsake / Memento [#15]       LOW                       │
│   Fe5 Weather & Season [#16]         LOW                       │
│   Fe6 Path Events [#20]              LOW                       │
├──────────────────────────────────────────────────────────────┤
│ CORE LAYER  — 玩家 / 摄像机 / 触发                            │
│   C1 Player Controller [#1]          LOW                       │
│   C2 2D Camera [#2]                  LOW                       │
│   C3 Trigger / Zone [#6]             LOW                       │
├──────────────────────────────────────────────────────────────┤
│ FOUNDATION LAYER  — autoload / bus / 持久化 / 内容管线         │
│   F1 DayManager (Time & Calendar) [#5]   ADR-0002/0012         │
│   F2 SceneManager [#4]               ADR-0002/0009/0010        │
│   F3 LetterDataSystem [#12]          ADR-0002/0011             │
│   F4 ResidentProfile [#13]           ADR-0002/0011             │
│   F5 SaveSystem [#7]                 ADR-0001/0004/0005 ⚠️MED  │
│   F6 GameFlow (orchestrator)         ADR-0002                  │
│   F7 Priority Listener Bus [#21]     ADR-0003                  │
│   F8 Input Abstraction [#3]          ⚠️HIGH dual-focus 4.6     │
│   F9 Content Pipeline [#22]          ADR-0011 ⚠️HIGH plural    │
├──────────────────────────────────────────────────────────────┤
│ PLATFORM LAYER  — Godot 4.6 runtime                            │
│   SceneTree · RenderingServer · AudioServer · NavigationServer2D│
│   FileAccess · OS · Time · TranslationServer · ConfigFile      │
└──────────────────────────────────────────────────────────────┘
```

### 层归属理由

- **Foundation 层**：autoload + 跨切基础设施。9 模块其中 6 是 autoload（ADR-0002 顺序锁），3 是 script-level singleton/pattern（F7 Bus / F8 Input / F9 Content）。
- **Core 层**：纯运行时玩法基础设施，不含 gameplay 语义。3 模块（Player / Camera / Trigger）。
- **Feature 层**：6 个 gameplay 系统，组合 Core + Foundation 实现核心循环。
- **Presentation 层**：仅消费上游信号渲染输出，0 gameplay state owner（ADR-0006 state ownership 已锁）。
- **Lighting / Warm Glow 归 Presentation**：尽管 systems-index 标 Core 类别，架构上它纯响应 DayManager 信号渲染视觉，无 state owner 角色，归 Presentation 更符合 ADR-0006。

### Foundation 层启动拓扑（ADR-0002 锁定）

```
F1 DayManager (autoload index=0)
  └→ F2 SceneManager
       └→ F3 LetterDataSystem
            └→ F4 ResidentProfile
                 └→ F5 SaveSystem  (依赖 4 个 stateful upstream — ADR-0005 D-7)
                      └→ F6 GameFlow (index=5, last)

F7 Priority Listener Bus  ← static singleton, 0 deps（class-level）
F8 Input Abstraction      ← Node autoload（extends Node），_ready() 自动初始化；ADR-0013 specialist fix: 必须为 Node autoload 才能接收 _input() 回调
F9 Content Pipeline       ← build-time（编译期）+ TranslationServer（runtime；F6 _ready 中 set_locale）
```

---

## 3. Module Ownership

### Foundation Layer

| 模块 | Owns | Exposes | Consumes | Engine APIs (4.6) |
|---|---|---|---|---|
| **F1 DayManager** | in_game_seconds:int、9 typed signals 队列 + opt-in hour_tick、time_scale | day_started/_ended, season_started/_ended, phase_changed, late_night_warning/_pulse, walk_home_started/_completed, hour_tick (opt-in via ADR-0003 D-5), set_time_scale(), reset_to_day_one() | _process(delta)、SaveData.time_anchor | Node._process, typed signal LOW, ConfigFile LOW |
| **F2 SceneManager** | 当前场景引用、场景栈、scene_change signal | change_scene(path), push_overlay(), pop_overlay(), scene_changed, current_scene_id | await SceneTree.process_frame、SaveData.scene_anchor | SceneTree.change_scene_to_packed/_file(), PackedScene.instantiate() LOW |
| **F3 LetterDataSystem** | Dictionary[String, LetterDataResource] 内容仓 | get_letter(id), iter_letters_for_day(d), letter_state_changed | F9 tr()、ADR-0011 build 产物 | ResourceLoader.load() LOW、tr() ⚠️HIGH 4.6 CSV plural |
| **F4 ResidentProfile** | Dictionary[String, ResidentResource] 居民数据 | get_resident(id), iter_residents(), relationship_changed | F9 tr() | 同 F3 |
| **F5 SaveSystem** | SaveData root Resource、N=3 backup 链、quarantine 目录 | save_async(), load(slot), quarantine(slot), save_completed/_failed | ALL stateful autoload state | FileAccess.store_*() ⚠️**MED 4.4 返回 bool**、ResourceSaver.save()、duplicate_deep() ⚠️MED 4.5 |
| **F6 GameFlow** | 启动 → menu → game → save → quit 顶层状态机 | start_new_game(), quit_to_menu(), phase_changed | F1/F2/F5 全订阅 | SceneTree.quit(), get_tree().paused LOW |
| **F7 Event Bus (Priority Listener)** | listener registry、优先级排序队列 | subscribe(signal, callable, priority), unsubscribe(), emit_prioritized() | — *(static singleton)* | typed signal + Callable LOW |
| **F8 Input Abstraction** | action 映射、dual-focus 状态 | is_action_pressed(action), focus_mode_changed | InputMap project setting | Input LOW、**⚠️HIGH 4.6 dual-focus** |
| **F9 Content Pipeline** | letters.csv / residents.csv / dialogue.csv 编译期管线 + TranslationServer 缓存 | tr(key)、build-time validator | letters/ 源文件 → compiled/ | TranslationServer LOW、tr() ⚠️HIGH 4.6 plural |

### Core Layer

| 模块 | Owns | Exposes | Consumes | Engine APIs |
|---|---|---|---|---|
| **C1 Player Controller** | velocity、面向方向、is_walking | move(dir), position_changed | F8 Input、C3 Trigger | CharacterBody2D.move_and_slide(), AnimationPlayer LOW |
| **C2 2D Camera** | viewport offset、zoom、follow target | follow(node), shake() | C1 Player、F2 Scene | Camera2D LOW |
| **C3 Trigger / Zone** | Area2D 集合、当前内部对象表 | body_entered/_exited signal、zone_id | C1 collision | Area2D LOW |

### Feature Layer（骨架 — 待对应 GDD 完善）

| 模块 | Owns（暂定） | Consumes |
|---|---|---|
| **Fe1 Route Planning** | 当日路径 plan、节点序列 | F3、F4、F1、Fe5 |
| **Fe2 Letter Delivery & Dialogue** | dialogue runtime state、letter handover queue | F3、F4、C3、ADR-0009 |
| **Fe3 Inner Monologue** | 模板插值结果、当日上下文变量 | F1、F3、F4、Fe5、ADR-0011 |
| **Fe4 Keepsake / Memento** | 家中物件列表（持久） | F3 letter state、Fe3、F5 |
| **Fe5 Weather & Season** | 当前天气 enum、季节 enum | F1（season 从 date 派生） |
| **Fe6 Path Events** | 当日 path event 表（基于 RNG seed） | F3、F4、F1、F2、Fe1（ADR-0008 确定性） |

### Presentation Layer（骨架）

| 模块 | Owns（暂定） | Consumes | Engine APIs |
|---|---|---|---|
| **P1 UI Framework** | 通用 Control 模板、Theme | F8 dual-focus | Theme、FoldableContainer ⚠️HIGH 4.5、Control.focus_* ⚠️HIGH 4.6 |
| **P2 Journal Book UI** | 日志 UI 节点树、翻页动画 | Fe3、F1、F3 | RichTextLabel、AccessKit ⚠️HIGH 4.5 |
| **P3 Route Map UI** | 地图 UI 节点、路径预览 | Fe1、F3、Fe5 | TileMapLayer（注意 4.3 替换 TileMap）、Control |
| **P4 Lighting / Warm Glow** | 灯光节点、glow 参数曲线 | F1 dusk/hour 信号 | CanvasModulate、PointLight2D、WorldEnvironment.glow_* ⚠️**HIGH 4.6 rework** |
| **P5 Audio System** | bus 路由、ducking 规则、SFX 池 | F1、F2 | AudioStreamPlayer*、AudioServer LOW |

### Dependency Diagram

```
                     ┌──────── Presentation ────────┐
                     │  P1 UI  P2 Journal  P3 Map   │
                     │  P4 Glow         P5 Audio    │
                     └──┬──────┬───────────┬────────┘
                        │      │           │
                  ┌─────▼──────▼───────────▼─────┐
                  │  Feature: Fe1..Fe6           │
                  └─────┬──────┬───────────┬─────┘
                        │      │           │
                  ┌─────▼──────▼───────────▼─────┐
                  │  Core: C1 Player  C2 Cam  C3 │
                  └─────┬──────────────────┬─────┘
                        │                  │
   ┌────────────────────▼──────────────────▼───────────┐
   │  Foundation (autoload 顺序锁: F1→F2→F3→F4→F5→F6) │
   │  F7 Event Bus ⟷ ALL                              │
   │  F8 Input  →  ALL  (via F7 signals)               │
   │  F9 Content Pipeline → F3/F4/Fe2/Fe3              │
   └────────────────────┬──────────────────────────────┘
                        │
                  ┌─────▼──────────────────────┐
                  │  Platform: Godot 4.6 APIs  │
                  └────────────────────────────┘
```

---

## 4. Data Flow

*(Phase 3 — written below)*

### 4.1 Frame Update Path（每帧，目标 60 FPS / 16.6ms 预算）

```
1. F8 Input.poll()                    [SYNC]
2. F7 Event Bus 派发 input action      [SYNC priority order]
3. C1 Player._physics_process()        → move_and_slide() → emit position_changed
4. C2 Camera._process(delta)           → follow target
5. F1 DayManager._process(delta)       → in_game_seconds += delta*time_scale
                                         若跨小时 → emit hour_tick (opt-in only) via priority bus
                                         若跨 phase 边界 → emit phase_changed (普通 signal + bus)
6. Fe6 Path Events listener            ← position_changed + hour_tick (若 opt-in 注册)
   P4 Lighting listener                ← hour_tick / phase_changed (NORMAL=100 priority listener)
7. P4 Lighting listener Tween         → CanvasModulate.color + PointLight2D.energy
8. Godot Forward+ 2D render frame      [Platform 层]
```

**阈值**：步骤 1-7 必须完成在 16.6ms 内（ADR-0001 D-1 预算）。F1 lag coalesce（ADR-0012 D-3）保证 frame skip 后只 emit **一次** hour_tick (latest hour)。

### 4.2 Event / Signal Path（ADR-0003 Priority Listener Bus）

```
Producer 模块
  └── emit typed_signal(args: Type)        [SYNC]
       │
       ▼
  F7 Event Bus
    1. lookup subscribers by signal name
    2. sort by priority DESC（Foundation > Core > Feature > Presentation）
    3. for each subscriber: callable.call(args)   [SYNC, sequential]
       │
       ▼
  Listener n（典型顺序）
    Foundation listener  →  state mutation（owners only，ADR-0006）
    Core listener        →  runtime state update
    Feature listener     →  gameplay reaction
    Presentation listener →  UI / 视觉 / 音频更新
```

**约束**（ADR-0003 锁定）：
- 仅 typed signal（lint R-LINT-CI-014/015 强制）
- listener 内禁止 emit 同名 signal（防止重入）
- 跨 thread emit 必须用 `call_deferred`（仅 F5 save thread 有此需要）

### 4.3 Save / Load Path（ADR-0001 / 0004 / 0005 / 0006）

#### Save（async，触发：F1 day_ended 或显式 save）

```
Main Thread:                          Save Thread (WorkerThreadPool):
F5.save_async()
  1. 收集 owners 状态（ADR-0006）：
     F1.serialize_time() → time_anchor
     F2.serialize_scene() → scene_anchor
     F3.serialize_letter_states() → letter_states[]
     F4.serialize_relationships() → relationships[]
     Fe4.serialize_keepsakes() → keepsakes[]
  2. 装配 SaveData root Resource
  3. duplicate_deep() 快照（4.5 API ⚠️）
  4. handoff snapshot → ─────────────→  5. ResourceSaver.save(snapshot, "slot.tmp.tres")
                                         6. FileAccess.store_*() 检 bool ⚠️4.4
                                         7. 原子 rename slot.tmp → slot.tres
                                         8. 旋转 N=3 backup（slot.tres → slot.bak1 → bak2 → bak3）
                                         9. call_deferred(_on_save_done)
  10. emit save_completed         ←──────┘
```

**预算**（ADR-0001）：P95 总耗时 < 200ms；main thread 阻塞 ≤ 1 帧（步骤 1-3）。

#### Load（同步，慢 → fast bail）

```
F5.load(slot):
  1. 试读 slot.tres
     失败 → walk backup chain（bak1 → bak2 → bak3）
     全失败 → quarantine slot 到 quarantine/，回退 fresh state
  2. 检查 schema version（ADR-0004 dual-anchor: header + body）
     mismatch → 5-step alias migration（ADR-0004 D-3..D-5）
  3. 按 autoload 顺序回填 owners：F1 → F2 → F3 → F4 → F5 → F6
  4. emit save_loaded → subscribers 重水合
  5. F2.change_scene_to(saved.scene_anchor.path)
```

### 4.4 Initialization Order（ADR-0002 锁定）

```
游戏进程启动
  ├── Phase A: Engine boot
  │     Godot 4.6 runtime → SceneTree → autoload registry
  │
  ├── Phase B: Static singletons（class-level，0 deps）
  │     F7 Event Bus（静态）
  │     F9 Content Pipeline registry（class-level）
  │
  ├── Phase C: Autoload _ready() 顺序（ADR-0002 D-1/D-2）
  │     [0] F1 DayManager._ready()       → load time_scale from ConfigFile
  │     [1] F2 SceneManager._ready()     → 初始化 scene stack（空）
  │     [2] F3 LetterDataSystem._ready() → ResourceLoader 加载 letters/
  │     [3] F4 ResidentProfile._ready()  → ResourceLoader 加载 residents/
  │     [4] F5 SaveSystem._ready()       → 检测 quarantine、扫描 slots
  │     [5] F6 GameFlow._ready()         → TranslationServer.set_locale()
  │                                        → F8.init() 注册 InputMap actions
  │                                        → 决定: load_last_save() 或 menu
  │
  └── Phase D: First frame
        F6 → F2.change_scene_to(menu OR last_scene)
        F1 开始 _process(delta) tick
```

**禁止**（control-manifest Foundation Layer Rules）：
- autoload index 错位 → CI lint R-LINT-CI-001 失败
- F1._ready() 中调用 F2/F3/...（依赖未就绪）
- F5._ready() 中触发 save（read 未完成）

### 4.5 跨 Thread 边界审计

| 边界 | 发生处 | 保护机制 |
|---|---|---|
| Main → Save WorkerThread | F5.save_async() | duplicate_deep() 不可变快照（无共享可变状态） |
| Save WorkerThread → Main | save_completed signal | call_deferred(_on_save_done) — 切回主线程 |

**全项目仅此 1 个 thread 边界**。其它系统全部 main-thread only（ADR-0008 determinism + ADR-0010 state machine）。

---

## 5. API Boundaries

*(Phase 4 — written below; GDScript 4.6 伪代码表达公开契约)*

### 5.1 F1 DayManager — 时间唯一源 (ADR-0012)

```gdscript
class_name DayManager extends Node

# Signals (9 typed，ADR-0012 锁定)
signal day_started(day: int)
signal day_ended(day: int)
# Signals (9 typed，ADR-0012 D-2 锁定 — 权威清单)
signal day_started(day: int)
signal day_ended(day: int)
signal season_started(season: Season)
signal season_ended(season: Season)
signal phase_changed(from_phase: DayPhase, to_phase: DayPhase)
signal late_night_warning(hour: int)
signal late_night_pulse(hour: int)
signal walk_home_started(day: int)
signal walk_home_completed(day: int)
# Opt-in signal (priority bus only, plain .connect() 无效 — ADR-0003 D-5)
signal hour_tick(hour: int)              # latest only (D-3 lag coalesce)
signal time_scale_changed(new_scale: float)
signal post_day_ended_self_heal          # ADR-0012 D-7 自愈
signal reset_to_day_one_done

# Public API
var in_game_seconds: int                 # 单调递增，秒粒度（ADR-0012 D-1）
var current_day: int
var current_hour: int
var time_scale: float                    # 持久化到 ConfigFile (ADR-0012 D-6)

func set_time_scale(scale: float) -> void
func reset_to_day_one() -> void          # ADR-0012 D-7
func serialize_time() -> Dictionary

# Invariants
# I1: 仅 DayManager 自己 mutate in_game_seconds（ADR-0006 owner-only）
# I2: 任何 frame 内 hour_tick emit ≤ 1 次（ADR-0012 D-3 lag coalesce — latest only）
# I3: phase_changed → dusk 一天最多 emit 一次，且必早于 day_ended
```

### 5.2 F2 SceneManager — 场景生命周期 (ADR-0002/0009/0010)

```gdscript
class_name SceneManager extends Node

signal scene_changed(from_id: String, to_id: String)
signal overlay_pushed(overlay_id: String)
signal overlay_popped(overlay_id: String)

var current_scene_id: String

func change_scene(scene_path: String, transition: Transition = Transition.FADE) -> void
func push_overlay(scene_path: String) -> void   # ADR-0009 dialogue resume 入口
func pop_overlay() -> void
func serialize_scene() -> Dictionary

# Invariants
# I1: scene_changed.from_id 在 emit 时已是 old scene
# I2: change_scene 在 await SceneTree.process_frame 后完成
# I3: push_overlay 不卸载底层场景（ADR-0009 dialogue resume 必需）
```

### 5.3 F3 LetterDataSystem / F4 ResidentProfile — 内容仓 (ADR-0011)

```gdscript
class_name LetterDataSystem extends Node

signal letter_state_changed(letter_id: String, new_state: LetterState)

func get_letter(id: String) -> LetterDataResource
func iter_letters_for_day(day: int) -> Array[LetterDataResource]
func mark_delivered(letter_id: String) -> void
func serialize_letter_states() -> Array[Dictionary]

# Invariants
# I1: LetterDataResource 是 read-only 内容；状态在独立 letter_states[] 数组
# I2: get_letter() 在 _ready() 完成前调用 → assert 失败（ADR-0002 init order）
```

F4 类似：`get_resident(id)` / `iter_residents()` / `mark_relationship(id, delta)` / `serialize_relationships()`。

### 5.4 F5 SaveSystem — 持久化协议 (ADR-0001/0004/0005)

```gdscript
class_name SaveSystem extends Node

signal save_completed(slot: int, duration_ms: int)
signal save_failed(slot: int, reason: String)
signal save_loaded(slot: int)
signal quarantine_triggered(slot: int, reason: String)

func save_async(slot: int = 0) -> void               # ADR-0001 P95<200ms
func load(slot: int) -> bool                          # sync, returns success
func quarantine(slot: int, reason: String) -> void
func list_slots() -> Array[Dictionary]

# Invariants
# I1: save_async 在 main thread 阻塞 ≤ 1 帧（ADR-0001 D-1）
# I2: 同时只有 1 个 save 进行中；第 2 个调用排队
# I3: load() 失败时 SaveData 保持原值，emit save_failed
```

### 5.5 F6 GameFlow — 顶层状态机 (ADR-0002 + ADR-0010)

```gdscript
class_name GameFlow extends Node

enum Phase { BOOT, MENU, IN_GAME, PAUSED, SAVING, QUITTING }

signal phase_changed(from: Phase, to: Phase)

var current_phase: Phase

func start_new_game() -> void
func load_last_save() -> void
func quit_to_menu() -> void
func request_save() -> void

# Invariants (ADR-0010)
# I1: BOOT → MENU → IN_GAME → {PAUSED, SAVING, QUITTING}
# I2: SAVING 完成后必返回 IN_GAME 或继续 QUITTING
```

### 5.6 F7 Event Bus — 跨切通信 (ADR-0003)

```gdscript
class_name EventBus extends Object   # static singleton

static func subscribe(sig: Signal, callable: Callable, priority: int) -> void
static func unsubscribe(sig: Signal, callable: Callable) -> void
static func emit_prioritized(sig: Signal, args: Array) -> void

# Invariants
# I1: priority 越大越先调用；同 priority 按注册顺序
# I2: callable.call() 同步执行；listener 内禁止 emit 同 sig（重入检测）
# I3: 跨 thread emit 用 call_deferred
```

### 5.7 F8 Input Abstraction — 输入 + Dual-Focus (ADR-0013 已锁定)

```gdscript
# F8 InputAbstraction — Node autoload (extends Node)
# specialist fix: extends Object + static func _input() 无效
# _input() 是 Node 虚方法，须 extends Node 并注册为 autoload
class_name InputAbstraction extends Node

enum FocusMode { POINTER, KEYBOARD_GAMEPAD }    # ⚠️HIGH 4.6 dual-focus

signal focus_mode_changed(new_mode: FocusMode)

func _ready() -> void                            # autoload 自动初始化
func _input(event: InputEvent) -> void           # Node 虚方法，引擎自动调用
func current_focus_mode() -> FocusMode

# Invariants
# I1: 任意一个 frame 只激活一个 FocusMode
# I2: 鼠标移动 → POINTER；键盘/手柄输入 → KEYBOARD_GAMEPAD
# I3: UI Control.focus_mode 由 P1 FocusRouter 根据 current_focus_mode() 动态调整
```

### 5.8 F9 Content Pipeline — i18n (ADR-0011)

```gdscript
# Runtime: 直接用 Godot 全局 tr(key)，无包装层
# Build-time: tools/content-pipeline/build.gd 编译 letters_*.csv → compiled/translations_*.csv
# CSV columns: key | en | zh-CN | zh-CN_one | zh-CN_other | context   （4.6 plural 原生）

static func validate_csv(csv_path: String) -> Array[String]    # 返回 error list（空 = OK）
```

### 5.9 Core / Feature / Presentation 层 API 摘要

```
C1 Player:  signal position_changed(pos: Vector2) ; func move(dir: Vector2) -> void
C2 Camera:  func follow(target: Node2D) -> void ; func shake(amplitude: float) -> void
C3 Trigger: signal body_entered(zone_id: String, body: Node2D)
Fe1 RoutePlanning: signal route_chosen(plan: RoutePlan) ; func get_plan() -> RoutePlan
Fe2 LetterDelivery: signal letter_handed(letter_id, resident_id) ; ADR-0009 resume 入口
Fe3 InnerMonologue: signal monologue_ready(text: String) ; func generate(ctx)
Fe4 Keepsake: signal keepsake_added(item_id: String)
Fe5 Weather: signal weather_changed(new: Weather) ; func current() -> Weather
Fe6 PathEvents: signal event_triggered(event_id, position: Vector2)
P1 UIFramework: ThemedControl 基类、FocusRouter（响应 F8.focus_mode_changed）
P2/P3/P4/P5: 仅 listener，无对外 API
```

### 5.10 Engine API 显式风险汇总

| 接口位置 | 引擎 API | 风险 | 处置 |
|---|---|---|---|
| F5.save_async() | FileAccess.store_* | MED 4.4 bool 返回 | invariant I3 强制检查 |
| F5.save_async() | duplicate_deep() | MED 4.5 新 API | 显式调用，禁用 duplicate(true) |
| F3/F4 | tr() | HIGH 4.6 plural | F9 build-time validator |
| F8 FocusMode | Control.focus_mode/Input.* | HIGH 4.6 dual-focus | 待 ADR-0013 |
| P4 Lighting | WorldEnvironment.glow_* | HIGH 4.6 rework | 待 ADR-0014 |
| P1 ThemedControl | FoldableContainer/AccessKit | HIGH 4.5 | 待 ADR-0013 |
| P3 RouteMapUI | TileMapLayer (4.3) | LOW 已知替换 | control-manifest 已禁 TileMap |

### 5.11 `user://settings.cfg` ConfigFile Section Ownership

所有 user-profile 偏好（不进 SaveData）共享 `user://settings.cfg`；section + key 命名空间所有权如下（v11 architecture-review 锁定）：

| Section | Key | Owner ADR | Owner Module | 说明 |
|---|---|---|---|---|
| `[time_calendar]` | `time_scale` | ADR-0012 D-5 | F1 DayManager | 时间缩放（默认 24.0；3 档预设 16/24/48） |
| `[input]` | `last_focus_mode` | ADR-0013 D-1 | F8 InputAbstraction | 上次 FocusMode（POINTER / KEYBOARD_GAMEPAD） |
| `[accessibility]` | `ui_scale` | ADR-0013 D-3 | P1 ThemeLoader | UI 缩放百分比（75/100/150） |
| `[accessibility]` | `glow_intensity` | ADR-0014 D-3 | P4 LightingSystem | 暖光强度倍率（10-100，最小 10 防止 art-bible 违反） |

**契约**：
- 同一 section 多 key 允许（如 `[accessibility]` 由 ADR-0013 + ADR-0014 共写）；不同 owner 必须使用不同 key
- 任何新 ADR 引入 settings.cfg 写入必须在此表注册并指定 section + key + owner
- 读写规则：`ConfigFile.load()` → `get_value(section, key, default)` → `set_value()` → `save()`
- 不放任何加密 / hash / 玩家数据完整性敏感信息（那些归 SaveData 管）

---

## 6. ADR Audit

*(Phase 5 — written below; 复用 v10 architecture-review PASS 75.6% 结论 + Phase 1-4 新决策一致性回检)*

### 6.1 12 ADR 质量矩阵

| ADR | Title | Engine Compat | Engine Ver | Post-cutoff Flag | GDD Linkage | 与 §2-5 冲突 | Valid |
|---|---|---|---|---|---|---|---|
| ADR-0001 | Save-Load End-to-End Budget | ✅ | 4.6 | ✅ | ✅ (12 TR) | None | ✅ |
| ADR-0002 | Autoload Load Order | ✅ | 4.6 | ✅ | ✅ (4 TR) | None | ✅ |
| ADR-0003 | Priority Listener Bus | ✅ | 4.6 | ✅ typed signal | ✅ (11 TR) | None | ✅ |
| ADR-0004 | Save Schema + Alias | ✅ | 4.6 | ✅ | ✅ (14 TR) | None | ✅ |
| ADR-0005 | Atomic Write + Backup | ✅ | 4.6 | ⚠️ FileAccess bool 隐含 | ✅ (7 TR) | None | ✅ amendment 建议 |
| ADR-0006 | State Ownership | ✅ | 4.6 | ⚠️ duplicate_deep 隐含 | ✅ (12 TR) | None | ✅ amendment 建议 |
| ADR-0007 | Editor Validation / CI Lint | ✅ | 4.6 | ✅ | ✅ (5 TR) | None | ✅ |
| ADR-0008 | Determinism Charter | ✅ | 4.6 | ✅ | ✅ (5 TR) | None | ✅ |
| ADR-0009 | Dialogue Resume Carve-Out | ✅ | 4.6 | ✅ | ✅ (5 TR) | None | ✅ |
| ADR-0010 | State Machine Charter | ✅ | 4.6 | ✅ | ✅ (4 TR) | None | ✅ |
| ADR-0011 | Content/i18n Pipeline | ✅ | 4.6 | ⚠️ CSV plural 4.6 隐含 | ✅ (7 TR) | None | ✅ amendment 建议 |
| ADR-0012 | Time-Calendar Charter | ✅ | 4.6 | ✅ | ✅ (11 TR) | None | ✅ |

**结论**：12/12 全 valid，0 冲突，0 stale。仅 3 处 minor amendment（纯文档显式化，0 行为变化）。

### 6.2 TR Coverage 回溯

| 系统 | TR Total | Covered | Gap | 备注 |
|---|---|---|---|---|
| letter-data | 22 | 21 | 1 | gap: TR-letter-data-019（写入路径）— 留待 Production |
| time-calendar | 22 | 22 | 0 ✓ | ADR-0012 首个 100% 覆盖系统 |
| scene-management | 17 | 9 | 8 | gap 集中于过渡动画、overlay 嵌套、debug overlay |
| save-load | 33 | 25 | 8 | gap 集中于 UI 反馈、cloud sync、autosave UX |
| resident-profile | 25 | 13 | 12 | gap 集中于关系演化（需 ADR-0018） |
| **TOTAL** | **119** | **90 (75.6%)** | **29** | PASS 阈值 70% +5.6 pp |

### 6.3 与 §2-5 新决策一致性

| 新决策 | ADR 覆盖 | 备注 |
|---|---|---|
| 5 层 layer map | 部分（ADR-0002 + ADR-0003 隐含层级） | 本次首次显式 codify |
| Lighting/Warm Glow 归 Presentation | 无 | 新决策，不冲突 |
| F7 Event Bus 静态 singleton | ✅ ADR-0003 | 一致 |
| F8 Input 在 F6 末段 init | 无 | 新决策 — 待 ADR-0013 |
| F9 在 F6 _ready 调 set_locale | ✅ ADR-0011 implied | 一致 |
| Save-thread 仅 1 处 thread 边界 | ✅ ADR-0001 + ADR-0008 | 一致 |
| duplicate_deep 使用 | ADR-0006 implied | 建议 amendment |
| 22 systems-index（+2 Infrastructure） | 无 | 新决策，不冲突 |

---

## 7. Required New ADRs

*(Phase 6 — written below; 按层 + 优先级排序)*

### 7.1 🔴 Must have before Pre-Production gate（2 项 — 阻塞）

| ADR # | Title | 覆盖 TR | 决策点 | 引擎风险 |
|---|---|---|---|---|
| **ADR-0013** | UI Architecture + Accessibility Tier (含 Input & Dual-Focus) | 待注册（UI/F8 GDD 未写） | F8 InputAbstraction Node autoload + FocusMode 切换 + FocusRouter 基类 + Theme 3 套预生成 (75/100/150) + AccessKit 集成 + FoldableContainer。**依赖** `design/accessibility-requirements.md`（gate-check blocker） | HIGH 4.6 dual-focus + 4.5 AccessKit + 4.5 FoldableContainer |
| **ADR-0014** | 2D Warm Glow Implementation | 待注册（Lighting GDD 未写） | CanvasModulate + PointLight2D 双层 vs WorldEnvironment.glow vs 自定义 shader；24 档 LUT；reduced motion slider | HIGH 4.6 glow before tonemap + screen blend |

> **Note (2026-05-19)**: 原 ADR-0015 (UI Architecture + Accessibility) 内容已并入 ADR-0013 (从 Input & Dual-Focus 单一主题扩展为 UI Architecture + Accessibility Tier 整体)。ADR-0015 不再单独存在。

### 7.2 🟡 Should have during Production（系统 GDD 写完后）

| ADR # | Title | 关键 |
|---|---|---|
| ADR-0016 | Route Planning Engine | NavigationServer2D vs grid pathfinding；与 Path Events 协作 |
| ADR-0017 | Inner Monologue Template Engine | 模板插值、AI 草稿 + 人工 round-trip、tr() 集成 |
| ADR-0018 | Resident Relationship Model | 关系数值、演化触发、save schema 扩展（resident-profile 12 gap 主要来源） |
| ADR-0019 | Weather & Season Coupling | DayManager → season → Lighting/Audio 联动 |
| ADR-0020 | Keepsake Trigger & Persistence | letter delivery → keepsake 触发、save schema 扩展 |

### 7.3 🟢 Minor Amendments（建议，0 行为变化）

| 编号 | 改动 |
|---|---|
| A1 | ADR-0005 amendment — 显式注明 FileAccess.store_* 必须检 bool 返回（4.4） |
| A2 | ADR-0006 amendment — 显式注明 SaveData root duplicate 用 duplicate_deep()（4.5） |
| A3 | ADR-0011 amendment — 显式注明 CSV plural form 用 4.6 原生（不再 Gettext） |

### 7.4 🟢 Defer to Implementation（无需 ADR）

- 暖光像素 dithering、季节滤镜等具体 shader 技术
- AudioBus 路由细节
- 具体动画曲线参数

### 7.5 推荐 ADR 写入顺序

```
gate-check pre-production 阻塞链：
  1. design/accessibility-requirements.md（先于 ADR-0013）
  2. ADR-0013 UI Architecture + a11y (含 Input & Dual-Focus)
  3. ADR-0014 2D Warm Glow
  → 触发 /create-control-manifest update
  → 重跑 /architecture-review（预期覆盖率 +0~5pp，3 系统首次有 TR 注册）
  → 重跑 /gate-check pre-production
```

---

## 8. Architecture Principles

*(Phase 7 — written below; 5 条治理原则)*

1. **Owner-Only State Mutation（ADR-0006 升华）** — 任何 gameplay state 字段都有唯一 owner module；非 owner 只能 read。这是项目的"防腐"主线，跨 ADR-0001/0004/0006/0008 都基于它。

2. **Foundation 必须 deterministic（ADR-0008 升华）** — F1-F9 的所有写入路径必须可重放：禁 `randf()` 直用、禁系统时间、禁 hash collection 迭代、禁 Dictionary 顺序依赖。Presentation 层例外（视觉 carve-out）。

3. **Signal-First Cross-Module Communication（ADR-0003 升华）** — 模块间通信默认 typed signal via Priority Listener Bus。直接函数调用仅限**同层 + 同 owner family**（如 F1 自己内部）。

4. **Engine API Compatibility 必须显式声明** — 任何使用 4.4+ 后变化的 API 在 ADR / control-manifest / docstring 中必须带版本注释 + 风险等级。lint 规则 R-LINT-CI-018+ 待补强制。

5. **Save 是唯一 main thread 例外** — 全项目仅 F5.save_async() 跨 main → worker thread；其它系统 main-thread only。任何引入新 thread 的提案需新 ADR + 重审 ADR-0008 determinism 影响。

---

## 9. Open Questions

*(决策推迟到对应层实现前)*

| 问题 | 阻塞层 | 决策 deadline |
|---|---|---|
| Q1 NavigationServer2D vs 自实现 grid pathfinding？ | Feature (Fe1 Route Planning) | ADR-0016 写入前 |
| Q2 Inner Monologue 的 AI 草稿生成 pipeline 是 build-time 还是 runtime？ | Feature (Fe3) | ADR-0017 写入前 |
| Q3 Path Events 的"今日事件表"是否纳入 SaveData？ | Feature (Fe6) | 待 Path Events GDD + ADR-0020 |
| Q4 季节切换的视觉过渡是 1 帧硬切还是数秒 Tween？ | Presentation (P4) | ADR-0014 写入时一并决 |
| Q5 Steam Deck 手柄 partial 支持的具体范围？ | Foundation (F8) | ADR-0013 写入时决 |
| Q6 a11y tier 是 Standard 还是 Comprehensive？ | UI 全栈 | accessibility-requirements.md 写入时决 |

---

## 10. Technical Director Sign-Off

*(Phase 7b — TD self-review against gate TD-ARCHITECTURE)*

### 4 项 self-review

- [✅] **Layer 决策有完整 ADR + GDD 锚点**：5 层全部映射到 14 ADR + 5 GDD（time-calendar/scene-management/save-load/letter-data/resident-profile）。Foundation 层 9 模块全有 ADR 覆盖（部分隐含），Core/Feature/Presentation 部分模块覆盖于 ADR-0013/0014（Proposed → 待 Accepted）。
- [✅] **跨 ADR 一致性**：v11 architecture-review C(14,2)=91 配对发现 1 BLOCKING（ADR-0014 vs ADR-0003 unregister API 签名）已修订；ADR-0013 D-4 AccessKit API 命名按 PR #90867 合入命名采纳并加 verification note。
- [✅] **Engine 风险显式标注**：4 处 HIGH（dual-focus / AccessKit / glow / i18n plural）+ 4 处 MEDIUM 全部在 §1 / §3 / §5.10 显式声明并指向 amendment 或新 ADR。
- [⚠️] **可实施性**：Foundation + Core 层即可实施（12 ADR + control-manifest 已落地）；Feature/Presentation 层 ADR-0013/0014 已 Proposed + 2 BLOCKING 已修订（v11 review），待 godot-specialist 在 Godot 4.6 编辑器中验证 AccessKit API 命名后 promote → Accepted。

**Verdict**: APPROVED WITH CONDITIONS（lean mode；LP-FEASIBILITY 跳过）

**Conditions（Pre-Production gate 阻塞链）**:
1. 写 `design/accessibility-requirements.md`（gate-check FAIL 项 — 已完成 2026-05-18）
2. ADR-0013 UI Architecture + a11y (含 Input & Dual-Focus) — Proposed 2026-05-18，v11 修订 2026-05-19，待 AccessKit API verification → Accepted
3. ADR-0014 2D Warm Glow — Proposed 2026-05-18，v11 修订 2026-05-19（unregister API 已 fix）→ Accepted 待 Steam Deck profiling
4. 触发 `/create-control-manifest` update + 重跑 `/architecture-review` + 重跑 `/gate-check pre-production`

**Lead Programmer Feasibility**: SKIPPED — review mode = lean（per skill Phase 7b）

---

## 11. Handoff

### 推荐执行顺序（gate-check FAIL → PASS 路径）

```
Step 1.  写 design/accessibility-requirements.md（Standard tier 推荐，叙事走路游戏 + Steam Deck） ✅ 完成 2026-05-18
Step 2.  /architecture-decision "UI Architecture + Accessibility Tier"  → ADR-0013（含原 ADR-0015 内容）✅ Proposed 2026-05-18 + v11 修订 2026-05-19
Step 3.  /architecture-decision "2D Warm Glow Implementation"           → ADR-0014 ✅ Proposed 2026-05-18 + v11 修订 2026-05-19
Step 4.  /create-control-manifest                                       → 扩至 ADR-0013/0014 ✅ v9 完成 2026-05-18
Step 5.  /architecture-review（lean incremental）                       → v11 完成 2026-05-19 (🟡 CONCERNS, 2 BLOCKING 已修订)
Step 7.  /gate-check pre-production                                     → 预期 PASS（解锁 Pre-Production）
Step 8.  /create-epics layer: foundation                                → Foundation epics
```

### Companion Files 状态

| 文件 | 状态 | 备注 |
|---|---|---|
| `docs/architecture/architecture.md` | ✅ **本文件** | 11 sections，Phase 0-7 + 7b 完成 |
| `docs/architecture/traceability-index.md` | ✅ v10 stable | 119 TR / 90 covered / 75.6% PASS |
| `docs/architecture/tr-registry.yaml` | ✅ v7 stable | 119 active TR，0 deprecation |
| `docs/architecture/control-manifest.md` | ⚠️ v9 baseline | 待扩至 ADR-0012 + 新 ADR-0013/0014/0015 |
| `docs/architecture/architecture-review-2026-05-18-v10.md` | ✅ stable | PASS 75.6% verdict |

### Minor Amendments 待办（非阻塞）

- A1 ADR-0005: FileAccess.store_* bool 检查显式
- A2 ADR-0006: duplicate_deep() 显式
- A3 ADR-0011: CSV plural 4.6 显式

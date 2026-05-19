# ADR-0010: State Machine Charter — Cross-System Invariants for LetterState / SceneManager / DayLifecycle

## Status
Accepted (2026-05-17, lean review mode — TD-ADR gate skipped per `production/review-mode.txt`)

## Date
2026-05-17

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Core / State Machine（跨系统状态机契约 — 不变量 + 转移触发器锁 + residual freeze 协同） |
| **Knowledge Risk** | LOW（不引入任何 4.4+ post-cutoff API；纯 GDScript enum + match + signal + Godot 4.6 typed signal，全程 4.0 GA） |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`, `breaking-changes.md`（无 state machine / GDScript core 域影响本决策的破坏性变更）, `current-best-practices.md`（GDScript 4.5+ typed signal + `@abstract`）, `deprecated-apis.md`（无相关弃用） |
| **Post-Cutoff APIs Used** | None — 仅依赖 `enum` / `match` / `signal.emit()` / typed signal 签名（Godot 4.6 typed signal 全 4.0+ 全程稳定） |
| **Verification Required** | (1) BLOCKING `tests/unit/state_machine/test_letter_state_transitions.gd` —— LetterState 18 转移表全覆盖 + 禁止转移（delivered → 任何未送达状态）触发 push_error；(2) BLOCKING `tests/unit/state_machine/test_scene_manager_5_states.gd` —— SceneManager 5 态转移表 + 重入 transition_to 在非 idle 态 → log warning + 返回当前 transition_completed signal；(3) BLOCKING `tests/unit/state_machine/test_day_lifecycle_residual_freeze.gd` —— is_residual=true 时所有 mutator API 拒绝 + 信号 day_started/day_ended/hour_tick 0 次发射；(4) BLOCKING `tests/unit/state_machine/test_dialogue_scene_finished_transition.gd` —— delivered_unread → delivered 仅由 DialogueScene.scene_finished 信号触发；外部 mark_delivered() 调用在 delivered_unread 状态被拒绝；(5) BLOCKING `tests/unit/state_machine/test_residual_letter_freeze.gd` —— is_residual=true 时 letter 全部状态 frozen（即便玩家走过原会触发 letter 事件的位置，state 不转移） |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0003 Accepted（priority listener bus — 转移触发的所有 priority 信号走 bus）；ADR-0006 Accepted（state ownership charter — 每个 state machine 的 owner 是 charter 的前置：letter_state→LetterDataSystem / scene_state→SceneManager / day_state→DayManager）；ADR-0008 Accepted（D-5 residual freeze 边界是本 ADR 跨 state machine 协同 freeze 的语义来源）；ADR-0009 Accepted（dialogue resume 协议是 LetterState delivered_unread + SceneManager 5 态 + DayLifecycle is_residual 三者最具体的联锁示例） |
| **Enables** | Letter Delivery & Dialogue GDD（DialogueScene.scene_finished 触发器锁是 dialogue UI 实现的前置）；future Path Events ADR（state machine 边界对 event trigger 的影响清晰化后才能稳定推进）；control-manifest 刷新（本 ADR 提炼出的不变量直接进 manifest Forbidden / Required） |
| **Blocks** | letter-data 实施 epic（LetterState 18 转移表是 stories AC 的直接来源）；scene-management 实施 epic（5 态 + transition_failed signal 是 stories AC 的直接来源）；time-calendar 实施 epic（DayLifecycle 7 态 + Season 4 值 + residual freeze 跨锁是 stories AC 的直接来源） |
| **Ordering Note** | 本 ADR 在 Wave H 内是第二步（H1=ADR-0009 dialogue-resume / H2=本 ADR / H3=content-i18n-pipeline）；Accepted 后立即触发 control-manifest 刷新（提炼 Forbidden / Required 行）；不触发 propagate-design-change（5 个 state machine GDD 已写明，本 ADR 是 charter 提炼非新规则） |

## Context

### Problem Statement

5 份 GDD 各自写明了一个 state machine，但**没有任何 ADR 把跨 state machine 的协同不变量锁定为工程合同**：

| State Machine | GDD 位置 | 状态 / 转移 | Owner |
|---|---|---|---|
| **LetterState** | letter-data § Detailed Design L221-L262 | 9 状态（locked / available_at_office / in_postman_bag / delivered_unread / delivered / returned_to_office / expired / archived / unreachable）+ 18 转移 | LetterDataSystem |
| **SceneManager State** | scene-management § Rule + L182-L216 | 5 态（idle / fading_out / loading / cinematic_payload / fading_in）+ 6 转移 + transition_failed 信号 | SceneManager |
| **DayLifecycle / Season** | time-calendar Rule 6 L226-L256 + Rule 7 L262-L295 | DayPhase enum 7 态（morning..late_night）+ Season enum 4 值（MVP 仅 autumn 有效）+ `is_residual: bool` 标志 | DayManager |

**跨 state machine 协同不变量**（5 GDD 共同表达但未 ADR 锁定）：

1. **delivered 不可逆** — letter-data L257：`delivered` → 任何"未送达"状态 = **不可逆**；这是 LetterState 唯一硬不可逆边界（其他不可逆 archived 是终态）
2. **DialogueScene.scene_finished 是唯一触发器** — letter-data L582：`delivered_unread → delivered` 仅由 `DialogueScene.scene_finished` 信号触发；其他系统调用 mark_delivered() 在 delivered_unread 状态下被**拒绝**。这条规则散落在 letter-data L.4 AC，但**未升级为工程合同**
3. **residual freeze 跨锁** — time-calendar Rule 6 L246-L252 + letter-data S4 写保护 + ADR-0008 D-5：`is_residual=true` 时 LetterState 全部 frozen + DayLifecycle phase 锁死 + day_started/ended/hour_tick 永不再发射 + scene-management residual_overlay_active=true 拒绝 dialogue transition。**3 个 state machine 共同 frozen** 是单一 charter 但无文档显式列出
4. **同 priority 内顺序 undefined** — scene-management L173 + time-calendar L597：同 priority 内顺序 undefined contract；如需严格顺序在 ADR 中分配独立数值（90/110）。这是**跨 state machine 共同的帧序协议**，但未在任何 ADR 中提炼为 charter
5. **重入保护** — scene-management L288：`transition_to(...)` 在 `state != idle` 时再次被调用 → 忽略 + log warning，返回当前 transition_completed signal；letter-data L256：禁止转移 = **不可逆**；time-calendar Rule 9.2：is_residual 拒绝 mutator。**3 个 state machine 共同的重入保护策略未统一**

**漂移风险**：5 GDD + 3 owner + 18+6+多个转移 + 4 个跨锁不变量 = 任何 PR 调一个转移触发器（如把 `mark_delivered` 让其他系统调）都会**静默破坏 LetterState 不变量**：

- mark_delivered 可被外部调 → letter 在玩家未看完对话时被标 delivered → Pillar 5 仪式感破坏（"我还没读完信"）
- residual freeze 不一致 → 玩家走过门口 trigger zone → letter 状态机仍转移 → ending 后多了一封"已送达"信 → Pillar 1 温柔接住失败
- SceneManager 重入保护被绕过 → 同帧两次 transition_to → fade 重叠视觉撕裂

### Constraints

- 不引入新 state（5 GDD 已锁全部 state）
- 不引入新 transition（GDD 转移表已锁；只把 owner + trigger 显式为工程合同）
- 不引入 StateMachine 基类/Mixin（用户决策 Pattern A — Charter 提炼现有不变量）
- 与 ADR-0006 D-1/D-2/D-5 + ADR-0008 D-5 + ADR-0009 D-2/D-4 100% 一致（不重新设计）
- delivered 不可逆 + DialogueScene.scene_finished 触发器锁 + residual freeze 跨锁 必须升级为工程合同（lint 可检测）

### Requirements

- 必须列出 3 个 state machine 的完整 state set + transition table + owner
- 必须锁定每个不可逆边界为 charter（lint 可检测的 forbidden pattern）
- 必须列出 residual freeze 跨 3 SM 的协同不变量
- 必须锁定每个状态转移的唯一触发器（避免外部系统通过 mutation API 绕过）
- 必须与 ADR-0009 dialogue resume 工程契约联锁（delivered_unread + dialogue_completed=false）

## Decision

**B 路线 — Pattern A Charter 提炼现有不变量**：3 个 state machine 的状态集 / 转移表 / owner / 触发器 / 跨 SM freeze 不变量全部升级为工程合同；不引入 StateMachine 基类，不重新设计现有 state。

### D-1: LetterState — 9 States + 18 Transitions Charter

**charter 锁**（letter-data § Detailed Design 升级为工程合同）：

```gdscript
class_name LetterState extends Object  # enum host

enum State {
    LOCKED,
    AVAILABLE_AT_OFFICE,
    IN_POSTMAN_BAG,
    DELIVERED_UNREAD,
    DELIVERED,
    RETURNED_TO_OFFICE,
    EXPIRED,
    ARCHIVED,
    UNREACHABLE,
}
```

**完整 18 转移表**（owner = LetterDataSystem 全部 — 与 ADR-0006 D-1 single-writer 一致）：

| # | From | To | Trigger | Owner |
|---|---|---|---|---|
| T-01 | LOCKED | AVAILABLE_AT_OFFICE | `DayManager.day_started` + L1 解锁条件满足 | LetterDataSystem |
| T-02 | AVAILABLE_AT_OFFICE | IN_POSTMAN_BAG | PickupAction（玩家在柜台拾取） | LetterDataSystem (via Letter Delivery) |
| T-03 | IN_POSTMAN_BAG | DELIVERED_UNREAD | `DialogueScene.on_door_knock_accepted` | LetterDataSystem (via Letter Delivery) |
| T-04 | **DELIVERED_UNREAD** | **DELIVERED** | **`DialogueScene.scene_finished`（仅此信号 — D-2 hardlock）** | **LetterDataSystem** |
| T-05 | DELIVERED_UNREAD | IN_POSTMAN_BAG | `DialogueScene.aborted`（玩家中途离开） | LetterDataSystem (via Letter Delivery) |
| T-06 | IN_POSTMAN_BAG | RETURNED_TO_OFFICE | `day_ended` while in bag | LetterDataSystem |
| T-07 | RETURNED_TO_OFFICE | AVAILABLE_AT_OFFICE | next `day_started` | LetterDataSystem |
| T-08 | IN_POSTMAN_BAG | EXPIRED | `day > expires_day` at `day_ended` | LetterDataSystem |
| T-09 | RETURNED_TO_OFFICE | EXPIRED | `day > expires_day` at `day_ended`（退回后再过期） | LetterDataSystem |
| T-10 | DELIVERED | ARCHIVED | 秋末或 arc closed | LetterDataSystem |
| T-11 | EXPIRED | ARCHIVED | 秋末 | LetterDataSystem |
| T-12 | DELIVERED_UNREAD | EXPIRED | `day > expires_day` at `day_ended`（玩家存档于对话中跨日） | LetterDataSystem |
| T-13 | DELIVERED_UNREAD | RETURNED_TO_OFFICE | `day_ended` 且对话未恢复 | LetterDataSystem |
| T-14 | LOCKED | UNREACHABLE | `recipient_left(recipient_id)` signal | LetterDataSystem |
| T-15 | AVAILABLE_AT_OFFICE | UNREACHABLE | `recipient_left` signal | LetterDataSystem |
| T-16 | IN_POSTMAN_BAG | UNREACHABLE | `recipient_left` signal | LetterDataSystem |
| T-17 | UNREACHABLE | ARCHIVED | 秋末 | LetterDataSystem |
| T-18a | LOCKED | UNREACHABLE (prereq_missed) | `available_day` 到达 + `requires_letter_ids` 中**任一** ∈ {EXPIRED, UNREACHABLE} | LetterDataSystem |
| T-18b | LOCKED / AVAILABLE_AT_OFFICE | UNREACHABLE (blocked) | 任一 delivered letter 的 `blocks_letter_ids` 含本信 id | LetterDataSystem |

**唯一性硬契约**（delivered 不可逆 — D-1 加锁）：
- **DELIVERED → 任何未送达状态 = 不可逆**（letter-data L257 升级为工程合同）
- **ARCHIVED 是终态**（只读，对下游不再发信号）
- **`_orphans` 不是 LetterState 枚举值**（letter-data L261 + L637）— `_orphans` 是 SaveSystem 隔离容器，本 charter 不算入 9 状态

### D-2: DialogueScene.scene_finished as the Sole Trigger for delivered_unread → delivered

**charter 锁**（letter-data L582 升级为工程合同）：

```gdscript
# LetterDataSystem 内部
func mark_delivered(letter_id: StringName) -> void:
    var letter := _per_letter_state[letter_id]
    if letter.state != LetterState.State.DELIVERED_UNREAD:
        # 非 delivered_unread 状态可由其他系统正常调用
        _apply_state_transition(letter_id, letter.state, LetterState.State.DELIVERED)
        return
    # delivered_unread → delivered 路径：只接受 DialogueScene.scene_finished
    push_error("[LetterDataSystem] mark_delivered() rejected — DELIVERED_UNREAD → DELIVERED 仅由 DialogueScene.scene_finished 触发，不可由外部 mutation API 调用")
    return

func _on_dialogue_scene_finished(letter_id: StringName) -> void:
    # DialogueScene 的唯一权威 hook
    var letter := _per_letter_state[letter_id]
    if letter.state != LetterState.State.DELIVERED_UNREAD:
        push_warning("[LetterDataSystem] dialogue_scene_finished 在非 DELIVERED_UNREAD 状态触发：%s" % LetterState.State.keys()[letter.state])
        return
    _apply_state_transition(letter_id, LetterState.State.DELIVERED_UNREAD, LetterState.State.DELIVERED)
    letter.dialogue_completed = true
```

**唯一性硬契约**：
- **delivered_unread → delivered 仅由 `DialogueScene.scene_finished` 触发**（letter-data L582）
- 任何系统在 delivered_unread 状态调 `mark_delivered()` → push_error 拒绝
- 与 ADR-0009 D-2 dialogue resume 工程入口契约联锁：dialogue scene 是 delivered_unread 转 delivered 的**物理位置**（resume 后玩家看完才点 delivered）

**lint 路径**（建议 ADR-0007 D-2 下一轮注册）：
- R-LINT-CI-013: grep `mark_delivered` 调用方仅在 LetterDataSystem 内部 + DialogueScene 节点（non-letter-data 调用方需要审查）

### D-3: SceneManager 5-State + Transition Reentry Protection

**charter 锁**（scene-management Rule § Detailed Design 升级为工程合同）：

```gdscript
class_name SceneManagerState extends Object  # enum host

enum State {
    IDLE,
    FADING_OUT,
    LOADING,
    CINEMATIC_PAYLOAD,
    FADING_IN,
}
```

**完整 6 转移表**（owner = SceneManager 全部）：

| # | From | To | Trigger | Owner |
|---|---|---|---|---|
| S-01 | IDLE | FADING_OUT | `transition_to(...)` 调用 | SceneManager |
| S-02 | FADING_OUT | LOADING | fade out tween 完成 | SceneManager |
| S-03 | LOADING | CINEMATIC_PAYLOAD | 新场景加载完毕 + `style==CINEMATIC` | SceneManager |
| S-04 | LOADING | FADING_IN | 新场景加载完毕 + `style!=CINEMATIC` | SceneManager |
| S-05 | CINEMATIC_PAYLOAD | FADING_IN | `payload.duration` 耗尽 OR 玩家 ESC 跳过 | SceneManager |
| S-06 | FADING_IN | IDLE | fade in tween 完成 → emit `transition_completed` | SceneManager |

**重入保护硬契约**（scene-management L288 升级为工程合同）：
- `transition_to(...)` 在 `state != IDLE` 时再次被调用 → **忽略后调 + log warning**，返回当前进行中过渡的 `transition_completed` signal
- **不入队**（避免重叠 fade 视觉撕裂；调用方应 `await` 上一次完成）

**transition_failed 错误恢复硬契约**（scene-management L289 升级为工程合同）：
- `change_scene_to_packed` 加载失败 → 进入 `_safe_fallback_scene`（FAMILY_HOME 默认）+ emit `transition_failed(reason: String)` + 强制 fade-in
- dev build assert 中止 + dump location id；release build 继续运行 + 写 error log
- **玩家永远不被卡在黑屏**（Pillar 1 温柔接住）

### D-4: DayLifecycle + Season + is_residual Tri-State Charter

**charter 锁**（time-calendar Rule 6/7 升级为工程合同）：

```gdscript
# time-calendar enum trio
enum DayPhase {
    MORNING,
    FORENOON,
    AFTERNOON,
    EVENING,
    DUSK,
    NIGHT,
    LATE_NIGHT,
}

enum Season {
    AUTUMN,    # MVP 唯一有效
    WINTER,
    SPRING,
    SUMMER,
}

# DayManager 持有
var current_phase: DayPhase                 # mutator: advance_phase()
var current_season: Season = Season.AUTUMN  # MVP 永远 autumn
var is_residual: bool = false               # post-ending [走进余烬] 后 true
```

**Day → Season → Residual 三层状态机协同**：

```
正常游戏：
  current_day=1..autumn_total_days, current_phase 7 态轮转, is_residual=false
  ├─ day_started(d) emit @ 玩家点 [出门]
  ├─ phase_changed(old, new) emit @ in_game_seconds 跨 phase 边界
  ├─ hour_tick(h) emit @ in_game_seconds 跨整点（opt-in priority listener bus）
  └─ day_ended(d) emit @ in_game_seconds=86400 OR walk_home 完成

秋末（current_day == autumn_total_days）：
  day_ended(autumn_total_days) → letter-data carve-out → season_ended(autumn) → ending cinematic

post-ending [走进余烬]：
  is_residual=true（_post_day_ended 钩子内切换；ADR-0006 D-5）
  ├─ phase 锁死于 day_ended 时刻的值
  ├─ hour_tick 不发射
  ├─ day_started / day_ended 永不再发射
  ├─ letter-data 全部状态 frozen（letter 不再状态转移）
  └─ scene-management residual_overlay_active=true（拒绝 dialogue transition）
```

**residual freeze 跨 3 SM 协同硬契约**（D-4 加锁）：
- **is_residual=true 时 LetterState 全部 frozen**：letter 状态不转移，即便玩家走过原会触发 letter 事件的位置（time-calendar Rule 6 L252）
- **is_residual=true 时 DayLifecycle 全部 frozen**：phase 锁死 / hour_tick 不发射 / day_started/ended 永不再发射（time-calendar Rule 6 L245）
- **is_residual=true 时 SceneManager dialogue transition 拒绝**：residual_overlay_active=true 拒绝 dialogue transition + 居民门 trigger disable + 不发 dialogue_entered（scene-management Rule 6 + ADR-0009 D-2 第 6 项）
- **3 SM frozen 同时生效**（与 ADR-0008 D-5 信号发射 freeze 语义层联锁）

### D-5: Cross-State-Machine Frame Order Contract

**charter 锁**（time-calendar Rule 8 + scene-management L173 升级为工程合同）：

```
day_ended(d) 帧序（ADR-0001 D-2 + ADR-0003 R8 联锁）:
  HIGHEST=0   LetterDataSystem._on_day_ended()
              └─ T-06/08/09/12/13 转移评估（in_postman_bag / delivered_unread / returned_to_office）
  NORMAL=100  其他下游订阅
  LOWEST=999  SaveSystem._on_day_ended()
              └─ save_now() 触发
  _post_day_ended 钩子（time-calendar Rule 9.5）
              └─ is_residual carry-forward 检查 + 切换

day_started(d) 帧序:
  HIGHEST=0   LetterDataSystem._on_day_started()
              └─ T-01/T-07 转移评估（locked → available / returned → available）
              └─ T-18a/b 转移评估（unreachable prereq_missed / blocked）
  NORMAL=100  其他下游订阅

dialogue resume 帧序（ADR-0009 D-2 工程入口契约）:
  T+0          SaveSystem.load_latest 完成 + state_loaded emit
  T+0          LetterDataSystem._on_state_loaded()
               └─ 扫 delivered_unread + dialogue_completed=false → _pending_dialogue_resume
  T+0          if is_residual: 拒绝（D-4 freeze）
               else: grace timer 2.0s 启动
  T+grace      SceneManager.transition_to(letter.dialogue_scene_path, FADE_DISSOLVE)
  T+grace+fade SceneManager.transition_completed emit (plain signal, t=0 anchor)
               └─ DialogueScene._ready() 就位
               └─ emit dialogue_entered + dialogue_resume_required
```

**同 priority 内顺序 undefined**（scene-management L173 + time-calendar L597 升级）：
- 同 priority 内顺序 undefined contract（与 DayManager 同款）
- 如出现需要严格顺序 → 在 ADR 中分配独立 priority 数值（90/110）

### Architecture Diagram

```text
┌────────────────────────────────────────────────────────────────────────┐
│                  State Machine Charter — 3 SM Cross-Lock              │
└────────────────────────────────────────────────────────────────────────┘

   ┌─ DayManager ─────────────┐  ┌─ LetterDataSystem ───────────────┐
   │ DayPhase 7 态            │  │ LetterState 9 态 + 18 转移        │
   │ Season 4 值（MVP autumn） │  │ delivered 不可逆 (D-1)            │
   │ is_residual: bool         │  │ delivered_unread → delivered      │
   │ ↓ day_started/ended/      │  │   仅 DialogueScene.scene_finished │
   │   hour_tick (priority bus)│  │   触发 (D-2)                      │
   │ ↓ is_residual=true:       │◀─┤                                   │
   │   全 freeze (D-4)         │  │ ↓ is_residual=true: 全 frozen     │
   └──────────┬────────────────┘  └──────────────┬────────────────────┘
              │                                   │
              │ priority bus 协议（ADR-0003）      │
              │ frame order: HIGHEST=0 → 999      │
              ▼                                   ▼
   ┌─ SceneManager ──────────────────────────────────────────────────┐
   │ SceneManagerState 5 态 + 6 转移                                  │
   │ transition_to 重入保护 (D-3): state!=IDLE → ignore + log warning │
   │ transition_failed: fallback FAMILY_HOME（D-3）                   │
   │ is_residual=true: dialogue transition 拒绝 (D-4)                 │
   └─────────────────────────────────────────────────────────────────┘
```

### Key Interfaces

```gdscript
# LetterState enum host
class_name LetterState extends Object
enum State { LOCKED, AVAILABLE_AT_OFFICE, IN_POSTMAN_BAG, DELIVERED_UNREAD,
             DELIVERED, RETURNED_TO_OFFICE, EXPIRED, ARCHIVED, UNREACHABLE }

# SceneManagerState enum host
class_name SceneManagerState extends Object
enum State { IDLE, FADING_OUT, LOADING, CINEMATIC_PAYLOAD, FADING_IN }

# DayPhase + Season enum hosts（time-calendar 已锁，本 ADR 引用）
class_name DayPhase extends Object
enum Phase { MORNING, FORENOON, AFTERNOON, EVENING, DUSK, NIGHT, LATE_NIGHT }

class_name Season extends Object
enum Value { AUTUMN, WINTER, SPRING, SUMMER }

# 转移触发器锁（D-2）
class_name LetterDataSystem extends Node
func mark_delivered(letter_id: StringName) -> void:
    # delivered_unread 状态下拒绝；其他状态正常
    # 仅 DialogueScene.scene_finished 内部 hook 可触发 delivered_unread → delivered
```

## Alternatives Considered

### Alternative B: 推进可复用 StateMachine 基类 / Mixin

- **Description**: 新增 `class_name StateMachine extends Node`（PriorityListenerMixin 同款），提供 `register_transition` / `enter_state` / `exit_state` API；LetterDataSystem / SceneManager / DayManager 各自继承使用
- **Pros**: 提高 testability（单元测试可 mock StateMachine 验证转移）；统一日志格式；future state machine（如 Path Events）开箱即用
- **Cons**:
  1. **3 个现有 state machine 已运行**（LetterDataSystem 与 SceneManager 与 DayManager 已经各自实现 enum + match 转移代码逻辑），改用基类需要 3 处 refactor；非 charter 提炼层面的工作
  2. **Pattern A 的不变量 lint 等价**：用 grep + match 表 lint 完全等价于基类提供的 API；StateMachine 基类不带来 lint 优势
  3. 引入额外抽象层（"为什么这个转移走基类而不是直接 match"）；与 GDD 直接读取 enum + 转移表的简洁性冲突
- **Rejection Reason**: charter 提炼现有不变量已足够锁定漂移风险；基类抽象不对应任何现有未解决的工程问题；用户决策 Pattern A

### Alternative C: Charter + 全局帧序表

- **Description**: 除 charter 之外还推进一个全局帧序表（letter 事件 → scene 过渡 → day_ended 的项 ID 序列），作为 residual 进入 + dialogue resume 实际帧序依据
- **Pros**: 全局帧序表对调试 priority 漂移有帮助；为未来 Path Events 提供帧序锚点
- **Cons**:
  1. **ADR-0001 D-2 + ADR-0003 R8 + ADR-0009 D-2 已分别锁定**所需的具体帧序契约；全局表是这三处的 union，没有新规则
  2. 引入文档维护开销（每次新 listener 加入需要更新全局表）；与现有 ADR 各自写帧序契约的模式重叠
  3. control-manifest 落地后会自然提炼出 frame order 行；本 ADR 推进会是 control-manifest 的预编
- **Rejection Reason**: charter D-5 已包含 cross-SM frame order contract（提炼自 3 个 ADR，无新规则）；全局帧序表的功能由 control-manifest 承接更自然

## Consequences

### Positive

- **3 个 state machine 不变量升级为工程合同**：delivered 不可逆 / DialogueScene.scene_finished 唯一触发器 / residual freeze 跨 3 SM / SceneManager 重入保护 4 项硬契约 lint 可检测
- **跨 SM 协同明文化**：is_residual=true 时 3 SM 同时 frozen 是 single charter 而非 3 处镜像
- **4 TR 收口**：letter-data-005（9 状态 LetterState）+ scene-management-007（location_loaded 与 dialogue_entered 互斥发射 — 由 D-3 5 态 + D-5 帧序联锁）+ scene-management-012（5 态 + transition_failed signal）+ time-calendar-011（DayLifecycle + Season）= **+4 covered**，预期 57.1% → ~60.5%（距 PASS 9.5 pp）
- **ADR-0009 dialogue resume 联锁强化**：D-2 锁 DialogueScene.scene_finished 触发器后，dialogue resume 路径（grace 2.0s → transition_to → transition_completed）的"dialogue 完成 = letter delivered"语义被工程合同保证
- **Pillar 5 强化**：delivered 不可逆 + 唯一触发器 → 玩家"我读完了告别信"的物理动作（点完 dialogue 末尾）唯一对应"信件 delivered"状态；不可被外部系统在玩家未读完时静默标记
- **control-manifest 预编**：本 ADR 提炼的 4 个不变量 + 帧序契约直接进 manifest Forbidden / Required 行

### Negative

- **3 处文档同步成本**：Accepted 后建议在 letter-data-system.md L221-L262 + scene-management.md L182-L216 + time-calendar.md Rule 6/7 各加 normative reference 指向本 ADR D-1/D-3/D-4（≤ 5 行 markdown × 3，0 设计变更）— 由 propagate-design-change skill 自动处理
- **lint 路径增量**：D-2 + D-4 引入 3 条新 grep 检查（mark_delivered 调用方 / dialogue path 在非 dialogue scene 调用 / residual 期间 mutator 调用），建议下一轮在 ADR-0007 D-2 注册 R-LINT-CI-013/014/015；本 ADR 不引入这些 lint 规则本身（只在 Verification Required 标 ADVISORY）
- **不引入 StateMachine 基类**意味着未来 Path Events 等新 state machine 仍各自手写 enum + match；如果后续 state machine 数量增长 > 5，可能需要重新评估 Alternative B

### Risks

- **R-1（MEDIUM）：DialogueScene.scene_finished 触发器锁后，如果 DialogueScene 实施期改用其他信号名（如 dialogue_completed_signal）→ D-2 lint 失效**
  - **Mitigation**: 信号名 `scene_finished` 是 Letter Delivery & Dialogue GDD 的命名锁；本 ADR enables 该 GDD，建议 GDD 写明时引用本 ADR D-2；test_dialogue_scene_finished_transition.gd 验证

- **R-2（MEDIUM）：18 转移表中 T-04 是唯一被 D-2 加锁的转移；其他 17 个转移触发器是否也应锁？**
  - **Mitigation**: 17 个其他转移触发器全部由 LetterDataSystem 内部触发（day_ended/day_started/recipient_left/blocks_letter_ids 求值等），**不存在被外部系统调用的 mutation API 路径**；T-04 是唯一存在外部 mutation API（mark_delivered）路径的转移，故只需锁 T-04

- **R-3（LOW）：is_residual=true 时 3 SM frozen 协同 — 如果 SaveSystem load 时 is_residual=false 被错误设置为 true，state machine 会立即 frozen → 玩家无法继续游戏**
  - **Mitigation**: ADR-0008 D-5 + save-load Edge D.1 已锁 carry-forward 自愈检测（`_post_day_ended` 启动期检测 letter_data 含 ending-trigger letter delivered 且 is_residual=false → 自动修正）；本 ADR D-4 协同假设 carry-forward 自愈已生效

- **R-4（LOW）：SceneManager 重入保护下 transition_to 在 state==FADING_OUT 时调用 → 返回当前 transition_completed signal — 调用方 await 后能否安全继续？**
  - **Mitigation**: scene-management L288 已锁"调用方应 await 上一次完成"为契约；test_scene_manager_5_states.gd Step 4 验证 await 后 state==IDLE

- **R-5（LOW）：跨 SM 帧序在 ADR-0001/0003/0009 已分别锁定，本 ADR D-5 是否引入冲突？**
  - **Mitigation**: D-5 帧序表是 ADR-0001 D-2 + ADR-0003 R8 + ADR-0009 D-2 的 union，**0 新规则**；本 ADR Cross-Reference 三处 ADR 的具体段；test_cross_sm_frame_order.gd 仅验证 union 一致性

## GDD Requirements Addressed

| GDD System | Requirement | How This ADR Addresses It |
|---|---|---|
| `letter-data-system.md` | TR-letter-data-005: 9 状态 LetterState 状态机 + ~17 转移；delivered 不可逆 | **D-1** 9 状态 enum + 18 转移完整表（letter-data 18 实际转移精确化）+ delivered 不可逆硬契约；**D-2** delivered_unread → delivered 仅 DialogueScene.scene_finished 触发 |
| `scene-management.md` | TR-scene-management-012: SceneManager 5 态状态机（idle/fading_out/loading/cinematic_payload/fading_in）+ transition_failed(reason) 信号 | **D-3** 5 态 enum + 6 转移完整表 + 重入保护硬契约 + transition_failed fallback FAMILY_HOME 硬契约 |
| `scene-management.md` | TR-scene-management-007: location_loaded 与 dialogue_entered 互斥发射（B1 锁） | **D-3** 5 态 + **D-5** 跨 SM 帧序契约联锁（walking 路径与 dialogue 路径在 SceneManager 5 态分支中互斥；D-5 帧序表确保互斥时序） |
| `time-calendar.md` | TR-time-calendar-011: DayLifecycle 7 态 + Season 5 态状态机（MVP autumn 唯一） | **D-4** DayPhase 7 态 + Season 4 值（MVP autumn）+ is_residual: bool tri-state charter；residual freeze 跨 3 SM 协同硬契约 |

## Performance Implications

- **CPU**: 0 — charter 提炼现有 enum + match 实现，不引入新运行时开销；D-5 帧序表是 ADR-0001/0003/0009 已统计预算的 union
- **Memory**: 0 — enum 定义已在 GDD 中存在，本 ADR 仅 charter 显式化
- **Load Time**: 0 — 不引入新加载路径
- **Network**: N/A（单机 Steam 游戏）

## Migration Plan

- 本 ADR 不引入新代码路径，仅升级 GDD 中已存在的 enum + 转移表 + 不变量为工程合同
- Accepted 后立即触发 `propagate-design-change`：
  - `letter-data-system.md` § Detailed Design L221-L262：在 9 状态表上方添加 normative reference → ADR-0010 D-1
  - `scene-management.md` § Rule + L182-L216：在 5 态表上方添加 normative reference → ADR-0010 D-3
  - `time-calendar.md` Rule 6/7：在 Season + residual 段添加 normative reference → ADR-0010 D-4
- 不触发任何代码 refactor（charter 提炼已有实现）
- 不触发 schema 推进（不改 LetterDataSaveData / SceneManagerSaveData / TimeCalendarSaveData）

## Validation Criteria

- 5 BLOCKING tests 全部绿（见 Engine Compatibility § Verification Required）
- letter-data 实施 epic 中 18 转移表 acceptance criteria 全部对应 D-1 表中行
- scene-management 实施 epic 中 5 态 acceptance criteria 全部对应 D-3 表中行
- time-calendar 实施 epic 中 residual freeze acceptance criteria 验证 D-4 跨 3 SM 协同
- ADR-0007 D-2 在下一轮 amendment 注册 R-LINT-CI-013（mark_delivered 调用方 grep）+ R-LINT-CI-014（dialogue path 在非 dialogue scene grep）+ R-LINT-CI-015（residual mutator grep）

## Related Decisions

- **ADR-0003 Priority Listener Bus Pattern**（前置 — 转移触发的所有 priority 信号走 bus；D-5 帧序契约依赖）
- **ADR-0006 State Ownership Charter**（前置 — 每个 state machine 的 owner 是 charter 的前置）
- **ADR-0008 Determinism Charter**（前置 — D-5 residual freeze 边界是 D-4 跨 3 SM freeze 协同的语义来源）
- **ADR-0009 Dialogue Resume Carve-Out**（前置 — dialogue resume 协议是 LetterState delivered_unread + SceneManager 5 态 + DayLifecycle is_residual 三者最具体联锁示例）
- **未来 Letter Delivery & Dialogue GDD**（被本 ADR enable — DialogueScene.scene_finished 触发器锁是 dialogue UI 实现的前置）
- **未来 control-manifest 刷新**（被本 ADR enable — 4 个不变量 + D-5 帧序表直接进 manifest Forbidden / Required 行）
- **letter-data-system.md** § Detailed Design L221-L262（主受影响 GDD）
- **scene-management.md** § Rule + L182-L216（主受影响 GDD）
- **time-calendar.md** Rule 6 + Rule 7 + Rule 8（主受影响 GDD）
- **save-load.md** Rule 9.5 _post_day_ended carry-forward（关联 — D-4 residual freeze 协同假设）
- **resident-profile.md** § Section A read DayManager state（关联 — D-4 residual freeze 跨 4 系统协同）

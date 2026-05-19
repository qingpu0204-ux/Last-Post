# Time & Calendar System (时间与日历系统)

> **Status**: Designed (waiting for /design-review)
> **Author**: user + game-designer
> **Created**: 2026-05-15
> **Last Updated**: 2026-05-15
> **Implements Pillar**: Pillar 1 (Failures Are Held Tenderly) — 一日的温柔关闭机制（22:00 软警告 + 24:00 walk-home cinematic，迪发果带你回家）· Pillar 2 (Every Letter is a Whole Person) — 驱动信件 schema 状态机的日变信号 · Pillar 5 (The Home Remembers) — 25 天有限性 = 玩家旅程的总长度

> **Locked design constraints (from D1-D6, see `design/decisions/time-calendar-d1-d6.md`)**:
> 1. **D1 — 单调虚拟 24h 时钟 + wall-clock 缩放** — 一日 0–86400 in-game seconds 连续推进；缩放 1 real sec → 48 in-game sec
> 2. **D2 — 玩家控制边界 + time_scale 滑条** — day_started=玩家点 [出门]；day_ended=玩家点 [写日志]；默认 time_scale=24, Settings 提供慢/中/快 (12/24/48)
> 3. **D3 — 软警告 + walk-home cinematic + post-game residual** — 22:00 软提示 → 24:00 walk-home cinematic（迪发果送回家、单 pulse 环境 carry）→ 秋末 ending 后 [走进余烬]/[现在结束] 双按钮 + `is_residual: bool` 序列化
> 4. **D4 — phase_changed 默认 + hour_tick opt-in priority listener** — 下游订阅 phase_changed 即可；需要 24-step 暖光精度时 opt-in hour_tick；存档仅在 day_ended 后
> 5. **D5 — 显式 priority API + Single-Season MVP** — 下游通过 `DayManager.register_priority_listener(signal, callable, ListenerPriority.X)` 注册；autumn 唯一有效，schema 预留多 season enum 位
> 6. **D6 — Cleanup hygiene + perf budget + lag-spike coalesce** — typed signals/enum；端到端 perf budget (lag-spike <8.3ms 半帧 + CI baseline)；hour_tick 多 hour 跨界 coalesce 为单 emit

## Summary

Time & Calendar System（时间与日历系统）是《末班邮差》的**最底层 Foundation 系统之一**——一个 autoload singleton（`DayManager`）+ 一组发射顺序与序列化协议。它驱动整个 25 天秋季的节奏：发射 `day_started` / `day_ended` 信号让下游 8 个系统对齐日变；维护一日内 0–86400 in-game seconds 时钟以满足 letter-data L3 仲裁的 ts 精度；在 22:00/24:00 提供"温柔关闭一日"的软警告 + walk-home cinematic（迪发果带你回家）机制。

> **Quick reference** — Layer: `Foundation` · Priority: `MVP` · Key deps: `None (root)` · Downstream: `Letter Data, Inner Monologue, Save/Load, Lighting, Audio, Weather, Route Planning, Path Events`

## Overview

Time & Calendar System（时间与日历系统）是《末班邮差》的**最底层 Foundation 系统之一**——一个 autoload singleton（**DayManager**，常驻全局的单例脚本节点）+ 一组发射顺序与序列化协议，驱动整个 25 天秋季的节奏。

它的 3 个核心职责：
1. **发射 `day_started` / `day_ended` 信号**让下游 8 个系统（Letter Data 信件数据、Inner Monologue 内心独白、Save/Load 存档、Lighting 光照、Audio 音频、Weather 天气、Route Planning 路线规划、Path Events 路径微叙事）对齐日变；
2. **维护一日内 0–86400 in-game seconds 时钟**以满足 letter-data L3（情感天气仲裁）的 ts（**timestamp，时间戳**）精度需求；
3. **提供 22:00 软警告 + 23:00 单次 pulse + 24:00 步行回家过场（迪发果带你回家）的"温柔关闭一日"机制**——24:00 不强制传送，玩家通过一段 fade-to-black + walk-home 动画剪影（1-2s）回到家门口；与 Pillar 1（温柔接住失败）一致。

一日 = 30 分钟 wall-clock real-time（**wall-clock**，墙上挂钟，即玩家的现实时间），按 1 real sec → 48 in-game sec 缩放为 24 in-game hours（virtual clock 0–86400 seconds）。一日由玩家**主动**触发 day_started（家门口点 [出门]）开始，由玩家主动触发 day_ended（家中桌前点 [写今天的日志]）结束。中间进程连续推进，但 24:00 walk-home cinematic 之后 in-game time 冻结于 86400。

系统不直接渲染任何 UI 或视觉，只发射信号 + 暴露 read-only 状态。所有"看见时间"的呈现（暖光渐变、UI hour 显示、环境音切换）由下游系统订阅本系统的 `phase_changed` / `hour_tick` 派生信号实现。

这一层必须最先定稳，因为 letter-data L1（可领判定）/ L2（过期判定）/ L3（情感天气仲裁）三个公式都直接依赖 day_started / day_ended / `delivered_at_timestamp`，时机或单调性出错会让整个信件状态机失序。

## Player Fantasy

玩家不会"看到"日历，但会**强烈感知到时间在自己身上流过**——这是 Time & Calendar 在 letter-data（纯不可见数据层）之外多承担的一份玩家体验责任。

三个具体的"时间感"幻想：

1. **"天色一直在动"** —— in-game time 不是离散 phase（**phase**，时段，如早晨/午后）跳变，是连续推进。玩家从邮局出来时是上午光，走到河边可能已是午后，回家时已黄昏——光与音的渐变让玩家**感觉到一天正在被自己用掉**。这是 art-bible 支撑原则 3「秋色为底，暖光为焦」在时间维上的具象——暖光不是装饰，是**时间在画面里的形状**。

2. **"22:00 的那种轻轻的提醒"** —— 不是 UI 弹窗"你必须回家"，是环境音变冷（鸟鸣消失、虫声起）、暖光逐步衰减、屏幕边缘隐约的暗角——像家里有人在远处轻声说"该回了"。这种幻想是 Pillar 1（**温柔接住失败**）在时间维度的具象：**时间不是 deadline（最后期限），是关怀**。

3. **"今天到此为止的安心感"** —— 24:00 不是惩罚式黑屏，是**迪发果（陪伴你的小狗）轻轻把你带回家的过场**。屏幕暗下时，玩家看到的是自己的角色与迪发果一起步行回家的剪影（1-2s walk-home cinematic），而不是被瞬间传送。到家门口控制权恢复，玩家进家、坐下、点 [写今天的日志]——这一刻有一种"这一天结束了"的物质性。过场不告诉玩家"你超时了"，而是说"该回家了，迪发果在等你"——把这一日**收起来**，让玩家有"被接住、被带回"的安全感（Pillar 1 在时间维上的具象）。

**这三个 fantasy 与 letter-data "无 fantasy" 的区别**：letter-data 是纯数据 schema，玩家完全看不见；time-calendar 玩家**会感知到**（光、音、fade）。所以 time-calendar 的 fantasy 责任是有限但真实的——它**不**负责具体的视觉表现（那是 Lighting / Audio GDD 的事），但它负责**保证那些表现被时间锚住**：发射 phase_changed 信号让 Lighting 知道何时插值；发射 hour_tick 让 Audio 知道何时换环境音；提供 22:00 / 24:00 阈值让"温柔关闭"得以发生。

如果未来某次修订发现需要更主动的时间幻想（如玩家可主动暂停时间、加速时间），这一节应重新打开。MVP 阶段它故意保持极小——time 在背景，不在前台。

## Detailed Design

### Core Rules

#### Rule 1 — DayManager Identity & Lifecycle（DayManager 身份与生命周期）

**规则**:
- DayManager 是项目中**唯一的时间源**——一个常驻的 autoload singleton（**autoload**，Godot 引擎的全局自动加载脚本机制；**singleton**，单例，全局唯一实例），脚本路径 `src/core/day_manager.gd`，autoload 名 `DayManager`。
- 任何代码读取"今天是第几天 / 现在是几点 / in-game seconds 是多少"必须通过 DayManager 公开 API，**禁止**直接 `Engine.get_process_frames()` 或 `Time.get_ticks_msec()` 自己算时间——会破坏 wall-clock pause（菜单 / 对话冻结）一致性。
- DayManager 持有 4 个 read-only 公开属性：`current_day: int`（1..autumn_total_days）、`in_game_seconds: int`（0..86400）、`current_phase: DayPhase`、`current_season: Season`（MVP 永远 `autumn`）。
- DayManager 不持久化全部运行时状态——只 `current_day` 与 `current_season` 进存档（详见 Rule 7）；`in_game_seconds` / `current_phase` 不进存档（D4 锁定：只在 day_ended 后存档，那时 in_game_seconds 已无意义）。
- DayManager 在游戏首次启动时自动初始化为 `current_day=1, in_game_seconds=0, current_phase=morning, current_season=autumn`；从存档加载时恢复 `current_day` + `current_season`，其它字段重置为初值（等待玩家点 [出门] 触发 day_started）。

**设计理由**: 集中化时间源是分布式系统设计的常识——多源时间会导致 letter-data L3 ts、lighting hour、weather hour 三套不一致。Godot autoload 是这类全局服务的标准载体，比节点引用稳定（不依赖场景树）。

**与 Pillar 联系**: Pillar 2 要求 letter 状态机零容错——单一时间源是这种零容错的前置条件。

**示例 corner case**: 玩家在 dialogue 场景中（dialogue 应冻结时间），如果某 NPC 脚本自己用 `Time.get_ticks_msec()` 做动画，那个动画会继续动——但 in-game time 已停（DayManager 暂停 tick）。这是错的。规则强制所有时间相关代码走 DayManager.in_game_seconds。

**下游读者该怎么用**:
- Letter Data: `LetterDataSystem._on_letter_delivered(id)` 内 `letter.delivered_at_timestamp = DayManager.in_game_seconds`
- Lighting: 订阅 `DayManager.hour_tick` 信号做暖光插值
- Audio: 订阅 `DayManager.phase_changed` 切换环境音 bank

---

#### Rule 2 — Wall-Clock → In-Game Time 时间缩放

**规则**:
- 时间缩放系数 `time_scale: float = 24.0` 默认（D2 锁；Player-Exposed Knob，详见 § Tuning Knobs 与 § Player-Exposed Knobs）
- 推进公式（每帧调用）：
  ```
  in_game_seconds += delta_real_sec × time_scale
  ```
  其中 `delta_real_sec` 是 Godot `_process(delta)` 的 delta（real-time 秒数）。
- in_game_seconds 内部以 `float` 累加（亚秒精度供 lighting 平滑插值用），但任何 read-out 给下游的快照值（如 `delivered_at_timestamp`）**必须** `int(floor(in_game_seconds))` 转 int——letter-data L3 ts 字段已锁定 int。
- 默认 1 real sec → 24 in-game sec → 60 min real wall-clock = 86400 in-game sec = 24 in-game hours。Settings 滑条可切到慢(16, 90min/day) / 快(48, 30min/day) 两档（D2 锁，详见 § Player-Exposed Knobs）。
- 缩放在以下条件**冻结**（delta 不累加）：
  1. 玩家暂停（菜单 ESC 弹出）
  2. dialogue 场景激活（letter delivery 对话进行中）
  3. 24:00 walk_home 之后（in_game_seconds 冻结于 86400，详见 Rule 5）
  4. 独白 / 写日志场景激活（day_ended 后到下一日 day_started 前）
- **不冻结**条件（明示，D6 cleanup 锁）：窗口最小化 / 失焦（focus_lost）**不冻结时间**。理由：focus_lost 自动冻结会让"挂机刷时间"绕过 walk_home 节奏意图；不冻结则防止"游戏放后台空挂、回来发现 in_game_seconds 已耗尽"——后者权衡更轻（玩家只需用 ESC 主动暂停）。Settings 暴露开关由 Input Abstraction Layer GDD 后续设计（关闭 Q4）

**设计理由**: D2 锁定默认 time_scale=24（一日 60min wall-clock），与 game-concept Session Length "30-90min/session" 中位对齐，避免原 48（30min/day = 12.5h 总）与项目 25 天总时长冲突造成玩家匆忙。Spiritfarer / To the Moon 同量级 SoSo 是 ~30h 总，本作 25h 总（24 × 25 days = 25h wall-clock）相当。Settings 暴露 3 档滑条（慢/中/快）让玩家依据 accessibility 偏好（如可调字号联动 reading pace）选择节奏。冻结条件防止 dialogue 中 letter 被仲裁不公（玩家阅读对话时间不应计入 L3 ts）。

**与 Pillar 联系**: 缩放配合 D3 walk-home cinematic 给玩家"时间是有限的"感知——这是 Pillar 5（家会记住）的前置：有限时间才让记忆有重量。

**示例 corner case**: 玩家在 dialogue 中阅读 5 分钟（real）然后送达——这 5 分钟不应推 in_game_seconds 前进。否则 letter A 的 ts 会比 letter B（无 dialogue）大 14400，破坏 L3 仲裁的"按物理顺序晚送达赢"语义。

**下游读者该怎么用**:
- Save / Load 不需要序列化 `in_game_seconds`（Rule 7）
- Lighting / Audio 订阅 hour_tick / phase_changed，不直接读 in_game_seconds

---

#### Rule 3 — Day Lifecycle Signals（day_started / day_ended）

**规则**:
- `day_started(day: int)` 信号在玩家家门口点击 [出门] 按钮、走到邮局门口（trigger zone，**触发器区域**）后发射；in_game_seconds 重置为 0；current_phase 重置为 `morning`。
- `day_ended(day: int)` 信号在玩家家中桌前点击 [写今天的日志] 后发射；in_game_seconds **冻结**于当前值（不重置——独白生成需要读 ts 排序当日已 delivered 信件，详见 letter-data AC line 580）。
- **单调性约束**：`day_started(N+1)` 必然在 `day_ended(N)` 之后；中间没有任何其他 day_started / day_ended 发射。**这是 letter-data L1/L2 求值正确性的硬契约**——letter-data 评审 line 547 已锁定。
- **帧序约束**（letter-data 已锁）：单帧内顺序为 `DayManager.tick_advance_day → LetterDataSystem.on_day_started → 玩家输入启用`。letter-data 通过 `DayManager.register_priority_listener("day_started", _on_day_started, ListenerPriority.HIGHEST)` 锁定首位触发（D5 priority API；详见 Rule 8）；autoload 加载顺序仅要求 DayManager 第一，其余下游顺序无关。
- day_started 的 day 参数 = 即将进入的日 ID（如从 day=3 进入 day=4，发 `day_started(4)`）。
- day_ended 的 day 参数 = 即将结束的日 ID（如 day=3 结束发 `day_ended(3)`）。
- **发射顺序**（按 letter-data § Detailed Design § 2 transition 表行 235/241/242 反推）：
  - day_ended(N) 触发后，LetterDataSystem 处理 expire / returned_to_office / archived；其它下游处理独白、保存
  - day_started(N+1) 触发后，LetterDataSystem 处理 L1 解锁判定，然后是其它下游

**设计理由**: 玩家控制边界（D2）使节奏个性化；单调性约束是 letter-data 状态机正确性的前提（重发会导致信件二次过期）。

**与 Pillar 联系**: Pillar 1 "温柔" 在边界层就此具象——day_ended 不是计时器响、是玩家自己说"今天到此"。

**示例 corner case**: 玩家在 day=5 的 day_started 后立刻 ESC 退出主菜单（不 save）→ 重启读档 → 因 D4（只在 day_ended 后存）→ 读到的是 day=5 的 day_started 之前的存档（即 day=4 day_ended 后的存档）→ 重新进入会再次发射 day_started(5)。这是预期行为。

**下游读者该怎么用**:
- Letter Data: 订阅 day_started 跑 L1，订阅 day_ended 跑 L2
- Inner Monologue: 订阅 day_ended 触发独白生成
- Save System: 订阅 day_ended 触发 save

---

#### Rule 4 — Hour & Phase Derivation（小时与时段派生）

**规则**:
- DayPhase enum: `night` / `morning` / `forenoon` / `afternoon` / `dusk` / `late_night`（6 阶段）
- Hour 阈值表（hour 由 in_game_seconds 派生）：

| Phase | 中文 | Hour 范围 | in_game_seconds 范围 |
|---|---|---|---|
| `morning` | 清晨 | 6–9 | 0–14399 |
| `forenoon` | 上午 | 10–13 | 14400–28799 |
| `afternoon` | 午后 | 14–17 | 28800–43199 |
| `dusk` | 黄昏 | 18–21 | 43200–57599 |
| `late_night` | 入夜 | 22–24 | 57600–86400 |
| `night` | 深夜 | （MVP 不使用；保留供未来季节扩展） | — |

- **派生公式**：
  ```
  hour = min(24, 6 + int(in_game_seconds / 3600))  # day_started 起点 hour=6；24:00 clamp 与 F2 一致
  phase = phase_lookup(hour)                     # 见上表
  ```
  in_game_seconds 取值 0..86400 对应 hour 6..24（hour=24 仅在 walk_home_started 瞬间到达）。UI 显示 hour 时取 `display_hour = hour % 24`（24 → 0）。

- **派生信号 / 派生 callable**：
  - `hour_tick(hour: int)` —— **D4 锁：opt-in priority listener bus**（不是普通 Godot signal）。每跨过整 hour 阈值（in_game_seconds 跨过 3600 倍数）触发；**只对显式调用 `DayManager.register_priority_listener("hour_tick", callable, priority)` 的模块发射**。Plain `.connect()` 无效。**多 hour 跨界合并**（D6c 锁）：若单帧跨过 ≥ 1 个 hour 边界，仅发射单次 hour_tick(latest_hour)；跳过中间 hour 值。设计动机：opt-in 让"是否承担每 hour 回调成本"成为模块的显式选择；coalesce 防止 lag-spike 后 LUT/audio 闪烁
  - `phase_changed(from: DayPhase, to: DayPhase)` —— 普通 Godot signal（plain `.connect()` 可用）+ 支持 priority listener API；phase 跨界时发射；用于 Audio bank 主题切换、UI 显示当前时段名。**默认 6 phase = 5 跨界/日**（D4 锁）
  - 谁需要 opt-in hour_tick：Lighting 若要 24-step LUT 关键帧才 opt-in；Audio / UI / Path Events 用 phase_changed 即可（不需要 hour 粒度）

- **三层映射约定**（修订）：
  - **`in_game_seconds`**：仲裁排序层（letter-data L3 ts 直读，0..86400 与 letter-data schema 完全兼容）
  - **`hour`**：渲染插值层（hour=6 对应 in_game_seconds=0；偏移 +6 让玩家从 6:00 起步）
  - **`DayPhase`**：玩家可感知层（6 段，UI 与 Audio 用）
  - **三者由本规则的派生函数严格映射**——任何下游不得自己另算 phase 或自定义 hour 偏移
  - **letter-data 兼容性**：`delivered_at_timestamp = in_game_seconds` 直读（不带 +21600 偏移），与 letter-data 已锁 schema 完全对齐

- **day_started 时**: in_game_seconds = 0、hour = 6、phase = `morning`；`night` enum 值在 MVP 永不通过 F3 派生进入（walk_home 期间 phase 保持 `late_night`，视觉夜色由 Lighting 表达）

**设计理由**: 6 阶段 phase 是 art-bible Section 6.5 "白天行走 / 夜晚写日志" 暗示的两段式细化——但拆 6 段而非简单拆 3-4，因暖光插值需要更细粒度的关键帧（dusk → late_night 转色温变化大，需独立 phase）。in_game_seconds 起点 0（不带偏移）是为了让 letter-data L3 ts schema 的 0..86400 range **零修改**对接——hour 偏移 +6 仅在 DayManager 内部一行代码完成，下游不感知。

**与 Pillar 联系**: phase 6 段对齐 art-bible 支撑原则 3 "秋色为底，暖光为焦" 的渐变曲线——这是 Pillar 5（家会记住）在视觉维上的前置。

**示例 corner case**: 玩家在 hour=17:59:59（in_game_seconds=43199）时通过对话过完 1 in-game 分钟 → in_game_seconds 由 43199 → 43259。hour_tick(18) 与 phase_changed(afternoon, dusk) 必须**同帧**先后发射（hour_tick 先，phase_changed 后），否则 lighting 与 audio 的切换会错位。**多 hour 跨界**（lag spike 或 frozen 解冻后单帧推进 >3600s）：hour_tick coalesce 为单次 emit，hour 参数取 latest；phase_changed 同样仅发跨末态那一次（D6c 锁）。

**下游读者该怎么用**:
- Lighting: **opt-in** 调 `DayManager.register_priority_listener("hour_tick", _on_hour_tick, DayManager.ListenerPriority.NORMAL)` 做 24-step 暖光 LUT（**lookup table**，查找表）插值（若艺术方向用 6 phase 关键帧已足够，可不 opt-in 而走 phase_changed）
- Audio: 订阅 phase_changed 做环境音 bank 切换
- Inner Monologue: 在 day_ended 时读 `DayManager.current_phase` 给独白添 "黄昏归家" / "夜里到家" 不同语境

---

#### Rule 5 — Late Night Cutoff（22:00 软警告 + 23:00 单 pulse + 24:00 步行回家过场）

**规则**:
- 软警告阈值（`late_night_warning_threshold`，Tuning Knob）：默认 `in_game_seconds = 57600`（hour=22）
- Pulse 偏移（`late_night_pulse_offset`，Tuning Knob）：默认 `3600`（1 in-game 小时；pulse 触发于 in_game_seconds = 61200 / hour=23）
- Walk-home 阈值（`walk_home_threshold`，**原 `hard_fade_threshold`，D1 锁定时重命名**）：默认 `in_game_seconds = 86400`（hour=24）
- 软警告事件链（自 in_game_seconds ≥ 57600 起 phase = `late_night`）：
  - `late_night_warning(elapsed_in_phase: int)` 信号一次性发射（仅一次，per day）
  - 经过 `late_night_pulse_offset`（默认 3600 → 23:00）后发射**单次** `late_night_pulse(elapsed_in_phase: int)`（D6a 锁：1 pulse / day，删除原 pulse_count<4 cap）
  - 23:00 → 24:00 期间**不再发射 pulse**——由 Lighting 暖光持续衰减 + Audio 环境音持续转冷做"环境承载"（ambient carry），让玩家感受到"夜在深"而不是"被反复催"
  - 下游订阅：UI 显示软提示文本、Audio 切环境音、Lighting 加深暗角
- Walk-home 过场事件链（in_game_seconds 达到 86400 时）：
  1. `walk_home_started()` 信号发射（**D1 锁定时由 `hard_fade_started` 重命名**）
  2. in_game_seconds clamp 并冻结于 86400（Rule 2 冻结条件 #3）
  3. **不强制传送**玩家 —— 玩家身位保持触发瞬间所在处
  4. 屏幕 fade-to-black `fade_duration_seconds = 1.5s`（Tuning Knob）
  5. fade-to-black 完成后，**步行回家过场**（walk-home cinematic）播放：玩家角色与迪发果（陪伴小狗，diegetic 干预者）一起从触发点步行回家的 1-2s 动画剪影；时长 `walk_home_cinematic_duration_seconds = 2.0s`（Tuning Knob，1.0–3.0）
  6. 过场结束 → 玩家身位由 cinematic 自然过渡到家门口 trigger zone（不是引擎瞬移；过场结束时玩家"已经在家门口了"是叙事承诺）
  7. fade-from-black 0.5s 后 `walk_home_completed()` 信号发射（**原 `hard_fade_completed` 重命名**）；玩家可控
  8. 此时 day_ended **未发射**——玩家仍需进家、坐桌、点 [写今天的日志]
- **Dialogue grace**：若 in_game_seconds 跨过 86400 时玩家正处于 dialogue 场景中，walk-home 过场**延后**至 dialogue 自然或玩家手动退出后再触发（dialogue 期间 in_game_seconds 仍冻结于 86400，不会再推进）
- **ESC 在过场期间可用**：玩家可按 ESC 弹出菜单（菜单层覆盖在 fade/cinematic 视觉之上）；菜单关闭后过场从被打断处续播。**理由**：Pillar 1 "温柔接住失败" 包含 "玩家任何时候都能暂停" 这一可访问性承诺
- 24:00 之后 in-game time 不再推进；letter_delivered（如果发生）的 ts 快照统一为 86400
- bag 内未送达的信件保持原状；next day_started 时由 letter-data 走 `in_postman_bag → returned_to_office` 转移（letter-data § States 已锁）
- **AC 强制点**: walk-home 过场期间（含 dialogue-grace 延期段）禁止任何**新** letter_delivered 发射（Letter Delivery 系统在 walk_home_started 后必须冻结**新对话进入**；当前进行中的对话由 dialogue grace 接住继续完成）

**设计理由**: D1 锁定方案 B：原 A 方案的强制传送 + ESC 禁用违反 Pillar 1 "温柔接住失败"——把"超时"变成了惩罚式打断。修订后用**迪发果带你回家**的 diegetic 过场（在世界里发生的、有叙事归属的过渡）替代瞬移，让"24:00"成为"该回家了"的温柔信号而非"你超时了"的处罚。1 个 pulse 是 D6a 锁：原 4 pulse 在 22-24h 段过密、像反复催促；改为 23:00 单次 + 环境承载更接近"远处家里轻声说该回了"的目标 fantasy（Player Fantasy #2）。letter_delivered 在过场中禁发仍是 L3 ts 一致性的硬约束。

**与 Pillar 联系**: Pillar 1 "失败被温柔接住"——在时间维上具象化为**迪发果带你回家**的过场（不是 game-over，是被陪伴着回到锚点），与 art-bible 支撑原则 1 "家是情感的锚点" + 迪发果作为玩家"温柔的同伴"双重对接。

**示例 corner case**: 玩家在 in_game_seconds=85800（hour=23:50）发起 dialogue，对话进行到 86400 触发瞬间 → DayManager 发射 walk_home_started 但**dialogue grace 接住过场**：dialogue 继续到自然结束 / 玩家选择退出选项 → 退出后 walk-home 过场才播 → letter 已正常 delivered（只要 dialogue 在 in_game_seconds=86399 之前进入，letter ts 已是 ≤ 86399 合法值）。如果 dialogue 是在 in_game_seconds=86400 之后才尝试启动，则被 Letter Delivery 系统在入口处拒绝（不进 dialogue 场景，留在 bag 中等 next day return_to_office）。

**下游读者该怎么用**:
- Letter Delivery: 订阅 walk_home_started 拒绝**新**对话进入（已在进行的对话由 dialogue grace 接住）；订阅 walk_home_completed 重启普通输入
- UI: 订阅 late_night_warning / late_night_pulse 显示软提示（pulse 仅 1 次，UI 应避免持续刷新文字使其变成催促）
- Lighting: 订阅 late_night_warning 起做暗角加深动画；23:00 → 24:00 期间按 in_game_seconds 平滑插值承担 ambient carry（不依赖 pulse 信号）
- Audio: 订阅 late_night_warning 起做环境音转冷；23:00 → 24:00 同上承担 ambient carry
- Save System: 订阅 walk_home_completed **不触发存档**（D4 锁：只在 day_ended 触发后存）

---

#### Rule 6 — Season Lifecycle Signals（season_started / season_ended）

> **Normative reference**: 本 Rule + Rule 7 的 DayPhase 7 态 + Season 4 值 + `is_residual: bool` tri-state + residual freeze 跨 3 SM 协同（LetterState / SceneManager / DayLifecycle 同时 frozen）由 ADR-0010 D-4 升级为工程合同（state machine charter）；residual freeze 与 ADR-0006 D-5 + ADR-0008 D-5 + ADR-0009 D-2 第 6 项联锁；本 GDD 是 charter 的设计层映射，**任何状态/触发器/freeze 协同变更必须先修订 ADR-0010**。

**规则**:
- Season enum: `autumn` / `winter` / `spring` / `summer`（4 值占位，**MVP 仅 autumn 有效**——D5 锁）
- DayManager 持有 `current_season: Season`，永远 `autumn`（MVP）
- 信号：
  - `season_started(season: Season)` —— 首次进玩 OR 从存档加载且 day=1 时发射；MVP 永远是 `season_started(autumn)`
  - `season_ended(season: Season)` —— 在 `current_day == autumn_total_days` 的 day_ended 信号**之后**立即发射；触发 ending cinematic 入口与 letter-data carve-out
  - **不**发射 `season_changed`（MVP 无切季节）——schema 预留位
- season_ended 与 day_ended 同帧顺序：
  ```
  day_ended(autumn_total_days)
    → letter-data 处理 L2 / returned_to_office / ...
    → 其它下游订阅 day_ended
    → season_ended(autumn)
    → letter-data carve-out（locked → archived 批量转换，letter-data § L1 秋末特例）
    → ending cinematic 入口
  ```
- season_ended 之后 ending cinematic 播放，**末尾给玩家两个按钮**（D3 锁）：
  - **[走进余烬]** → Season 状态机进入 `residual` 子态：玩家可在空镇游走、读日志墙、看纪念物件；`in_town_active` 仍可进入但 **phase 锁死**于 day_ended 时刻的值、**hour_tick 不发射**、`day_started` 与 `day_ended` 信号**永远不再发射**、letter-data 不被打扰（letter 状态全部保持 frozen 在 season_ended 后的 carve-out 结果）
  - **[现在结束]** → 退到主菜单；下次进游戏主菜单提示"已通关，开新游戏？"（与原 A 方案一致）
- 主菜单状态相关入口（D3 锁）：
  - 通关后主菜单可见按钮：[新游戏] +（条件）[继续观看 ending] +（条件）[重启余烬]
  - **[继续观看 ending]**：仅当玩家在 ending cinematic 中尚未点选两按钮且已退出（误退或主动退）时显示；点击后回到 ending cinematic 末尾按钮选择状态。**理由**：避免误退永久错过 [走进余烬]（D3 衍生 + Pillar 1 温柔保护）
  - **[重启余烬]**：仅当 `saved.is_residual=true` 时显示（即玩家曾点 [走进余烬]）；点击后 load 该存档直接进入 `Season.residual` 子态，不重看 ending cinematic
- residual 子态退出方式：玩家可随时退到主菜单（ESC → 退出）；后续可通过 [重启余烬] 再进入
- letter-data 同步钩子：`season_ended` 后 letter 状态保持 frozen——即便玩家在 residual 中"走"过原本会触发 letter 事件的位置，letter 不再状态转移（letter-data § Detailed Design 在 D3 衍生时新增 AC 锁定，由本 GDD 通过 Cross-References 通报）
- NewGame+（未来功能）会触发新一轮 `season_started(autumn)`——schema 已支持，MVP 不实现

**设计理由**: D5 锁定 single-season MVP。enum 占位避免后续 schema 迁移。`season_ended → letter-data carve-out` 是 letter-data § Detailed Design L1 秋末特例的 owner——time-calendar 必须**显式提供这个钩子**（letter-data 已锁定其依赖）。

**与 Pillar 联系**: 25 天有限性是 game-concept core fantasy "陪一些正在消失的人，度过了一段有重量的时间" 的物质基础——season_ended 是这种"有限"的具象时刻。

**示例 corner case**: 玩家在 day=24 的 day_ended 时，season_ended 不应发射（day 24 ≠ 25）。玩家在 day=25 day_ended 时 season_ended 必须发射恰好一次（letter-data carve-out 不可重复）。

**下游读者该怎么用**:
- Letter Data: 订阅 season_ended 走 carve-out（letter-data § L1 秋末特例）
- Ending Cinematic（未来 Vertical Slice 系统）: 订阅 season_ended 触发过场
- Save System: season_ended 后的存档标记为"已通关"（玩家可重读但不可继续）

---

#### Rule 7 — Save / Load Serialization

**规则**:
- 序列化进存档的字段（D4 锁：只在 day_ended 后存档）：
  - `current_day: int` —— 玩家进度的核心键
  - `current_season: Season` —— MVP 永远 autumn，但仍写入（NewGame+ 与未来多季节兼容）
  - `is_residual: bool` —— D3 锁：玩家通关后是否选了 [走进余烬]；默认 false；首次写 true 后永久保留（[重启余烬] 入口的 unlock 标志，跨次会话）
- **不**进存档的字段：
  - `in_game_seconds`（D4 锁：只在 day_ended 后存档，那时该字段已无意义）
  - `current_phase`（同理）
  - 任何派生信号的 last_emitted_hour 之类内部状态
- 加载存档恢复后初始状态：
  - `current_day = saved.current_day`
  - `current_season = saved.current_season`
  - `in_game_seconds = 0`
  - `current_phase = morning`
  - **不立即发射 day_started**——等玩家从家中点 [出门] 才发射（D2 锁定玩家控制边界）
  - **若 saved.is_residual=true 且 current_day == autumn_total_days**：load 直接进入 `Season.residual` 子态（不重看 ending cinematic）；DayLifecycle 转移被冻结（at_home_morning ↛ in_town_active 转移被禁用，因 day_started 永不再发）；玩家直接出现在空镇 / at_home_late_night 状态（具体场景由 Scene Mgmt 决定）
- 存档迁移协议（schema version 1）：
  - 序列化载体（D6 cleanup 锁）：`class_name TimeCalendarSaveData extends Resource`，与 letter-data 同款 Resource 序列化策略
  - DayManager 数据序列化到 SaveData root 的 `time_calendar:` 子键
  - `TimeCalendarSaveData` 字段：
    ```gdscript
    class_name TimeCalendarSaveData
    extends Resource

    const MIN_SUPPORTED_VERSION: int = 1   # 低于此版本拒绝加载
    const CURRENT_VERSION: int = 1         # 当前写入版本

    @export var version: int = CURRENT_VERSION
    @export var current_day: int = 1
    @export var current_season: String = "autumn"
    @export var is_residual: bool = false
    ```
  - 版本字段供未来 schema 升级使用；`MIN_SUPPORTED_VERSION` 是 grep 监控锚点（与 letter-data 同款语义）
- API 类型升级（D6 cleanup 锁）：
  - `DayManager.serialize() -> TimeCalendarSaveData`（原 Dictionary 返回类型升级为 typed Resource）
  - `DayManager.deserialize(data: TimeCalendarSaveData) -> void`（参数 typed）
- 与 letter-data 的对接（letter-data § Dependencies 已锁）：letter-data 序列化的 runtime state 包含 `delivered_at_timestamp`，加载时必须从 letter-data 自己的 SaveData 子键恢复——time-calendar 不持有也不验证该字段

**设计理由**: 极小化 time-calendar 序列化面（仅 2 字段）= D4 简单存档边界的直接结果。letter-data 自己负责 ts 序列化（letter-data § Dep 已锁），time-calendar 不重叠职责。

**与 Pillar 联系**: 简单 = 可信。Pillar 1 "温柔接住失败" 在工程层就此具象——存档零容错（少存少错）。

**示例 corner case**: 玩家在 day=10 的 day_ended 后存档退出 → 一个月后回来 → load → current_day=10, current_season=autumn → 玩家进入家场景，时钟显示 6:00 morning，等待玩家点 [出门] → day_started(11) 发射。

**下游读者该怎么用**:
- Save System: 在 day_ended 触发后调用 `DayManager.serialize() → TimeCalendarSaveData` 与 `DayManager.deserialize(data: TimeCalendarSaveData)`
- Letter Data: 自己负责 letter Resource 的 ts 序列化，与 time-calendar 解耦

---

#### Rule 8 — Frame Order Contract（帧序契约）

**规则**:
- **autoload 加载顺序约束**（D5 锁：从"契约"降级为"实践建议"）：
  - `DayManager`（src/core/day_manager.gd）仍是**第 1 个** autoload（确保 `DayManager` global 在任何其它 autoload 的 `_ready()` 之前可用）
  - 其它 autoload 顺序**不再决定**回调顺序——回调顺序由 Priority Listener API 决定（详见下）
  - 历史 contract"LetterDataSystem 必须排在 DayManager 之后才能在 `_ready()` 注册"仍成立（Godot autoload 机制的基本要求），但不再依赖**autoload 顺序与回调顺序一对一**

- **Priority Listener API**（D5 锁）：
  ```gdscript
  # DayManager 内定义的优先级常量
  enum ListenerPriority {
      HIGHEST = 0,    # letter-data 等"必须最先跑"的下游
      NORMAL = 100,   # 默认；大多数下游
      LOWEST = 999    # save 等"必须最后跑"的下游
  }

  # 注册 API
  DayManager.register_priority_listener(
      signal_name: StringName,   # e.g., "day_started", "day_ended", "hour_tick", ...
      callable: Callable,
      priority: int = DayManager.ListenerPriority.NORMAL
  ) -> void

  # 反注册 API（autoload 重启 / hot reload 用）
  DayManager.unregister_priority_listener(signal_name: StringName, callable: Callable) -> void
  ```
  - DayManager 内部按 signal_name → list of (priority, callable) 维护
  - 触发顺序：DayManager 在 emit 普通 signal **之前**先按 priority 升序 (HIGHEST=0 → LOWEST=999) 调用所有 priority listeners
  - 同 priority 内部按注册顺序（**undefined contract**——同 priority 间需要严格顺序时，分配独立 priority 值，如 90 / 110 区分）
  - `hour_tick` 特例：**只**走 priority listener API，不 emit 普通 signal（D4 锁）

- **约定优先级表**（项目级锁定）:

  | 系统 | priority 常量 | 数值 | 理由 |
  |---|---|---|---|
  | LetterDataSystem | `ListenerPriority.HIGHEST` | 0 | L1/L2/carve-out 必须最先跑，给所有人提供 letter 最新状态 |
  | Save System | `ListenerPriority.LOWEST` | 999 | 最后跑，拿到所有人写完后的最终状态再序列化 |
  | 其他下游（Inner Monologue, Lighting, Audio, Weather, Route Planning, Path Events, UI, Letter Delivery） | `ListenerPriority.NORMAL` | 100 | 同 priority 内顺序未定义；如两个 NORMAL listeners 间需严格顺序，需在 ADR 中分配独立 priority 值 |
- **每帧 tick 顺序**（DayManager.\_process(delta) 内部）：
  1. 检查冻结条件（Rule 2 #1-#4），若任一为真则跳过本帧时间推进
  2. 推进 `in_game_seconds += delta × time_scale`
  3. 检测 hour 跨界 → 若跨过 ≥ 1 个 hour 边界，**合并发射单次** hour_tick(latest_hour)（D6c 锁；跳过中间 hour 值）；若未跨过则不发射
  4. 检测 phase 跨界 → 若跨过 ≥ 1 个 phase 边界，**合并发射单次** phase_changed(from=最旧 phase, to=最新 phase)（D6c 锁；跳过中间 phase）；若未跨过则不发射
  5. 检测 late_night_warning / late_night_pulse 阈值 → 发射对应信号 **（必须在 step 6 clamp 之前；否则同帧跨 86400 时 warning/pulse 会被 walk_home 冻结 in_game_seconds 屏蔽）**
  6. 检测 walk_home 阈值 → clamp in_game_seconds 至 86400 并发射 walk_home_started
- **day_started 帧序**（D5 priority API 重写）：
  ```
  player_clicks_出门_button
    → DayManager._on_player_depart():
        current_day += 1
        in_game_seconds = 0
        current_phase = morning
        # F4 per-day 状态显式 reset（D6 cleanup 锁）
        late_night_warning_emitted = false
        late_night_pulse_emitted = false
        # priority listeners 阶段（按 priority 升序）
        call priority_listeners["day_started"][HIGHEST=0]    # LetterDataSystem.on_day_started
            → run L1 for all locked letters
            → run state transitions
        call priority_listeners["day_started"][NORMAL=100..998]  # 其他下游
        call priority_listeners["day_started"][LOWEST=999]   # Save System（若注册了 day_started）
        # 然后 emit 普通 signal（plain .connect() 订阅者）
        emit day_started(current_day)
    → 玩家输入启用（场景从 transition 切到 town）
  ```
- **day_ended 帧序**（D5 priority API 重写）：
  ```
  player_clicks_写日志_button
    → DayManager._on_player_write_journal():
        call priority_listeners["day_ended"][HIGHEST=0]    # LetterDataSystem.on_day_ended
            → run L2 for all expirable letters
            → in_postman_bag → returned_to_office
        call priority_listeners["day_ended"][NORMAL=100..998] # 其他下游（独白启动 coroutine、weather、...）
        call priority_listeners["day_ended"][LOWEST=999]   # Save System.on_day_ended
            → 序列化时拿到所有人最终状态
        emit day_ended(current_day)   # plain signal 给非 priority 订阅者
    → 若 current_day == autumn_total_days:
        call priority_listeners["season_ended"][HIGHEST=0]  # LetterDataSystem carve-out
        call priority_listeners["season_ended"][NORMAL=100..999]
        emit season_ended(autumn)
        ending cinematic 入口
    → 否则: 继续在家中等待玩家点 [出门] 进入下一日
  ```
- **信号订阅顺序**: D5 锁定使用 priority listener API 显式控制顺序；Godot 普通 signal `.connect()` 仍可用（用于不在意顺序的下游），但其触发顺序在 priority listeners **之后**，且同 plain-subscribers 间顺序未定义
- **禁止**: 任何下游在响应 day_started / day_ended 信号期间**重新发射**这两个信号（会导致单调性约束破坏）

**设计理由**: 帧序是分布式事件系统正确性的隐性合同——letter-data L1/L2 求值依赖 day_started/day_ended 触发后的"瞬间"状态。D5 锁定改为**显式 priority API** 替代原"依赖 Godot autoload 加载顺序 → 信号订阅注册顺序"的隐式契约——后者会因 project.godot 误改、热重载、test harness 注入顺序等情况无声破坏。priority API 让顺序成为代码中可读的常量（`ListenerPriority.HIGHEST` 等），任何顺序违例可在编辑器 lint / unit test 中显式断言。D4 hour_tick opt-in 进一步把"承担每 hour 回调成本"变成显式选择——只有真正需要 24-step LUT 的 Lighting 才付出代价。

**与 Pillar 联系**: Pillar 2 "letter 是完整的人" 在工程层的前置——状态机零容错由帧序契约托底。

**示例 corner case**: 某 autoload Y 也响应 day_started，Y 的回调内部调 LetterDataSystem.get_state(letter_id)。Y 若用 `DayManager.register_priority_listener("day_started", _on_day_started, DayManager.ListenerPriority.NORMAL)` 注册，则保证在 LetterDataSystem (HIGHEST=0) 跑完之后才执行——拿到的是 day_started **之后**的新状态。Y 若误用 plain `.connect()` 订阅，仍在 priority listeners 之后跑（设计如此），但 Y 之间的顺序未定义——这是 plain `.connect()` 的明示限制。

**下游读者该怎么用**:
- 任何 autoload 在 `_ready()` 内通过 `DayManager.register_priority_listener(signal_name, callable, priority)` 注册回调；优先用 priority API，仅"不在意顺序" 时才用 plain `.connect()`
- 任何 autoload 不得在 day_started/day_ended 回调内 reemit 这两个信号
- 测试 harness 可调用 `DayManager.test_advance_to_day(N)` 跳过 wall-clock；priority listeners 仍按真实顺序触发，可在 unit test 中显式 assert 顺序
- 反注册 API: `DayManager.unregister_priority_listener(signal_name, callable)`（用于 autoload 重启 / hot reload）

**Godot 4.6 typed signals + 全局 enum 声明**（D6 cleanup 锁）：

```gdscript
class_name DayManager
extends Node

# ── Enums ───────────────────────────────────────
enum DayPhase { NIGHT, MORNING, FORENOON, AFTERNOON, DUSK, LATE_NIGHT }
enum Season { AUTUMN, WINTER, SPRING, SUMMER }
enum ListenerPriority { HIGHEST = 0, NORMAL = 100, LOWEST = 999 }

# ── Typed signals（Godot 4.6 强类型签名）──────────
signal day_started(day: int)
signal day_ended(day: int)
signal season_started(season: Season)
signal season_ended(season: Season)
signal phase_changed(from_phase: DayPhase, to_phase: DayPhase)
signal late_night_warning(elapsed_in_phase: int)
signal late_night_pulse(elapsed_in_phase: int)
signal walk_home_started()
signal walk_home_completed()
# 注：hour_tick 不是 signal（D4 锁），仅通过 register_priority_listener API 触发
```

- 所有下游订阅时**必须**对齐 typed 签名（Godot 4.6 不再容忍 untyped lambda 接 typed signal）
- DayPhase / Season / ListenerPriority enum 在 DayManager 类范围内声明；下游引用为 `DayManager.DayPhase.MORNING` / `DayManager.Season.AUTUMN` / `DayManager.ListenerPriority.HIGHEST` 等

**Perf Budget**（D6b 锁；BLOCKING 验收）:

- **DayManager 自身 P95 ≤ 0.1ms** —— `_process(delta)` 不含 fan-out 的纯时钟推进 + 边界检测耗时
- **phase_changed 端到端 P95 ≤ 2.0ms** —— 所有 priority listeners + plain signal subscribers 串行总时长
- **hour_tick 端到端 P95 ≤ 1.0ms** —— 仅 opt-in 模块（典型只有 Lighting）；若多模块 opt-in 需各自承担分配预算
- **late_night_warning P95 ≤ 0.5ms** / **late_night_pulse P95 ≤ 0.5ms** —— per-day 仅 1-2 次，单次预算紧
- **walk_home_started P95 ≤ 1.0ms** / **walk_home_completed P95 ≤ 1.0ms**
- **day_started P95 ≤ 4.0ms** / **day_ended P95 ≤ 4.0ms** —— letter-data L1/L2 占 ~2ms 大头，其他下游分担剩余 2ms
- **lag-spike 多跨界单帧总耗时 < 8.3ms（半帧 @ 60fps）** —— 即便单帧跨多 hour/phase 边界，coalesce 后 \_process 总耗时不应超过半帧

**CI 基准 + 回归阈值**（D6b 锁）:

- 基准文件：`tests/performance/time_calendar/baseline.json`（首次手动锁定，CI 自动 diff）
- 任何 P95 数值**回归 > 20%** 触发 CI fail（与 letter-data 同款机制）
- Steam Deck 基准机型（LCD, AMD Custom APU 0405, 16GB LPDDR5）作为 CI 目标参考；开发者机器跑相对回归即可
- 实际数值需在 prototype 通跑后由 perf-analyst 通过 `/perf-profile` 校准并锁定 baseline.json

---



### States and Transitions

time-calendar 维护**两个状态机** + **一组派生信号**：(1) DayLifecycle 状态机（一日内 7 个阶段）、(2) Season 状态机（3 个阶段）、(3) DayPhase 派生（6 phase，详见 Rule 4 的 Hour 阈值表，本节不重复）。

#### Table A — DayLifecycle 状态机（一日内）

| State | 中文 | 进入条件 | 退出条件 | in_game_seconds 行为 |
|---|---|---|---|---|
| `at_home_morning` | 在家·清晨 | 游戏首次启动 / load 存档 / `between_days` 过渡完成 | 玩家点 [出门] + 走到邮局门口 trigger zone | 冻结于 0 |
| `in_town_active` | 在镇上·活动 | day_started 发射后 | (a) ts 跨过 57600 → late_night_warning（自动）/ (b) 玩家自然走回家进门 → at_home_late_night | 推进 |
| `in_town_late_night_warning` | 在镇上·入夜软警告 | in_game_seconds ≥ 57600 | (a) ts 跨过 86400 → walk_home_transition（自动；若在 dialogue 则延后） / (b) 玩家自然走回家进门 → at_home_late_night | 推进 |
| `walk_home_transition` | 步行回家过场 | in_game_seconds ≥ 86400（若处于 dialogue 则延后到 dialogue 结束） | walk_home_completed 信号发射 | 冻结于 86400 |
| `at_home_late_night` | 在家·入夜 | (a) walk_home_completed / (b) 玩家自然走回家进门 | 玩家点 [写今天的日志] | 冻结（保留进门时 ts 值） |
| `writing_journal` | 写日志中 | day_ended 发射后 | 独白生成完成 + save 完成 | 冻结于 day_ended 时刻 ts |
| `between_days` | 日间过渡 | writing_journal 完成 | 自动过渡到 next day at_home_morning | 重置为 0 |

#### Table B — DayPhase 派生

> 详见 Rule 4 的 Hour 阈值表与派生公式。DayPhase 是 DayLifecycle 的**视觉/听觉派生层**，不是独立状态机：
>
> - `at_home_morning` 状态下 phase 永远 = `morning`（in_game_seconds 冻结于 0 → hour=6）
> - `in_town_active` 状态下 phase 随 in_game_seconds 推进自动跨 morning/forenoon/afternoon/dusk
> - `in_town_late_night_warning` 状态下 phase 永远 = `late_night`
> - `walk_home_transition` / `at_home_late_night` 状态下 phase 永远 = `late_night`（ts 冻结于 86400 → hour=24+）
> - `writing_journal` 状态下 phase 保留 day_ended 时刻的值（独白可读 phase 给文本染色，例如 dusk 归家 vs late_night 归家）
> - `between_days` 状态下 phase 转 `morning`（ts 重置时同步）
>
> **residual 子态特例**（D3 锁）：当 `Season.is_residual = true`，所有 DayLifecycle 转移被冻结，phase 永远保持 season_ended 触发瞬间的值（典型为 `late_night`，因 day=autumn_total_days 的 day_ended 多发生在 writing_journal 状态）；hour_tick 不发，phase_changed 不发。

#### Table C — Season 状态机

| State | 中文 | 进入条件 | 退出条件 |
|---|---|---|---|
| `pre_season` | 季节前 | 游戏首次启动（首次 New Game）OR 主菜单 | season_started(autumn) 发射 |
| `season_active` | 季节进行中 | season_started 发射后 | day == autumn_total_days 的 day_ended 之后 → season_ended 信号 |
| `season_ended` | 季节结束 | season_ended(autumn) 发射后 | 玩家在 ending cinematic 末尾选 [走进余烬] → `season_ended.residual` ; 选 [现在结束] → `season_ended.concluded` |
| `season_ended.residual` | 季节结束·走进余烬 | 玩家点 [走进余烬]；OR 主菜单 [重启余烬] 加载 `is_residual=true` 存档 | 玩家退出到主菜单（[重启余烬] 入口永久保留） |
| `season_ended.concluded` | 季节结束·现在结束 | 玩家点 [现在结束] | 玩家退出到主菜单（下次进入须开新档；[重启余烬] 入口可能因之前 [走进余烬] 仍可见） |

#### Transitions Table（关键转移）

| From → To | Trigger | Owner |
|---|---|---|
| `pre_season` → `season_active` | 玩家从主菜单 [新游戏] / [继续游戏] 进入游玩场景，且 current_day=1 | DayManager |
| `at_home_morning` → `in_town_active` | 玩家点 [出门] + 走到邮局门口 trigger zone（day_started 发射） | DayManager |
| `in_town_active` → `in_town_late_night_warning` | in_game_seconds 跨过 57600（late_night_warning 信号发射） | DayManager |
| `in_town_active` → `at_home_late_night` | 玩家自然走回家进门（早归家） | Scene Mgmt + DayManager |
| `in_town_late_night_warning` → `walk_home_transition` | in_game_seconds 跨过 86400（walk_home_started 信号发射；若处于 dialogue 则延后到 dialogue 结束） | DayManager |
| `in_town_late_night_warning` → `at_home_late_night` | 玩家自然走回家进门（22:00–24:00 之间归家） | Scene Mgmt + DayManager |
| `walk_home_transition` → `at_home_late_night` | walk_home_completed 信号发射 | DayManager |
| `at_home_late_night` → `writing_journal` | 玩家点 [写今天的日志]（day_ended 发射） | DayManager |
| `writing_journal` → `between_days` | 独白生成完成 + save 完成 | InnerMonologue + Save System |
| `between_days` → `at_home_morning` (next day) | 自动过渡（淡出 → 淡入家场景） | DayManager |
| `season_active` → `season_ended` | day == autumn_total_days 的 day_ended 触发，**之后**立即发射 season_ended | DayManager |
| `season_ended` → `season_ended.residual` | 玩家在 ending cinematic 末尾点 [走进余烬]；is_residual 标志写 true | DayManager + UI |
| `season_ended` → `season_ended.concluded` | 玩家在 ending cinematic 末尾点 [现在结束] | DayManager + UI |
| main_menu → `season_ended.residual` | 玩家从主菜单点 [重启余烬]（仅在 saved.is_residual=true 时可见） | DayManager + Scene Mgmt |
| main_menu → `season_ended` (cinematic 重看) | 玩家从主菜单点 [继续观看 ending]（仅在 ending 中误退后显示） | DayManager + UI |

#### 状态图（ASCII，整日循环 + 季节框架）

```
Season 框架：
                     [pre_season]
                          ↓ first_load OR new_game
                     [season_active]
                          ↓ day == autumn_total_days 的 day_ended 后
                     [season_ended]
                          ↓ 玩家退出
                     [main_menu]


DayLifecycle 循环（season_active 内每一日）：

  [at_home_morning]
        ↓ 玩家点 [出门] + 到邮局门口 trigger
        │ (day_started 发射)
  [in_town_active] ───────────────────┐
        ↓ ts ≥ 57600                  │
        │ (late_night_warning 发射)   │ 玩家自然走回家
  [in_town_late_night_warning] ────┐  │
        ↓ ts ≥ 86400               │  │
        │ (walk_home_started 发射;  │  │
        │  若在 dialogue 则延后)    │  │
  [walk_home_transition]           │  │
        ↓ fade 1.5s + walk 2.0s    │  │
        │ + fade-from-black 0.5s   │  │
        │ (walk_home_completed 发射)│ │
  [at_home_late_night] ←───────────┴──┘
        ↓ 玩家点 [写日志]
        │ (day_ended 发射)
  [writing_journal]
        ↓ 独白完成 + save 完成
  [between_days]
        ↓ 自动过渡（淡出 → 家场景淡入）
  [at_home_morning] (loop, current_day += 1)
```

#### 不变量（Invariants）

- `at_home_morning` 状态下 `in_game_seconds == 0` 永真
- `walk_home_transition` / `at_home_late_night` / `writing_journal` 状态下 `in_game_seconds` 不变（只读）
- `between_days` 状态在玩家不可见的 fade 中完成（≤ 1s wall-clock），不允许玩家输入
- DayLifecycle 任意时刻只在 1 个 state；切换由 DayManager 唯一持有
- Season 状态机与 DayLifecycle 正交——season_ended 信号仅在 day_ended(autumn_total_days) 之后发射，**不**改变 DayLifecycle 状态（玩家此时已在 writing_journal）

---

### Interactions with Other Systems

time-calendar 与 8 个下游系统的接口契约。本节是**门面表**——具体语义由 Rule 1-8 与各下游 GDD 共同约束。

#### 下游系统矩阵

| 下游系统 | GDD 状态 | 订阅信号 / hour_tick opt-in | priority | Max callback cost (P95) | 读 API | 写 API | 关键契约 |
|---|---|---|---|---|---|---|---|
| **Letter Data System（信件数据）** | ✅ APPROVED | day_started, day_ended, season_ended（priority API）；hour_tick 不 opt-in | `HIGHEST` (0) | ≤ 2.0 ms（含 L1+L2+碎片转移；letter-data 自承诺） | `in_game_seconds`（letter_delivered 时快照写入 letter.delivered_at_timestamp） | 无（time-calendar 是只读源） | L1/L2/L3/秋末 carve-out 全靠这里钩子；HIGHEST 保证所有人之前拿到 letter 新状态 |
| **Letter Delivery & Dialogue（递信对话）** | ❌ 未写 | walk_home_started, walk_home_completed（plain .connect 或 priority API 皆可）；hour_tick 不 opt-in | `NORMAL` (100) | ≤ 0.3 ms（callback 仅切冻结标志） | `in_game_seconds`（UI hud 时间显示）, `current_phase` | 无 | walk_home_started 后**必须**冻结新对话进入；禁发 letter_delivered |
| **Inner Monologue System（内心独白）** | ❌ 未写 | day_ended；hour_tick 不 opt-in | `NORMAL` (100) | ≤ 0.5 ms（callback 内启动 coroutine，文本生成不计入） | `current_day`, `current_phase` | 无 | day_ended 后到 between_days 前完成生成；callback 内启动 coroutine 而非阻塞 |
| **Save / Load System（存档）** | ❌ 未写 | day_ended（priority API）；hour_tick 不 opt-in | `LOWEST` (999) | ≤ 0.7 ms（Resource 序列化；文件 I/O 在 callback 之后异步；与 save-load Rule 7.5 hard ceiling 一致） | `DayManager.serialize() → TimeCalendarSaveData` | `DayManager.deserialize(data: TimeCalendarSaveData)` | LOWEST 保证最后跑，拿到所有人写完后的最终状态再序列化；序列化 schema version=1 见 Rule 7 |
| **Lighting / Warm Glow（光照·暖光）** | ❌ 未写 | phase_changed, late_night_warning；**hour_tick opt-in**（24-step LUT 需要） | `NORMAL` (100) | ≤ 0.5 ms（LUT 预热；插值在后续帧） | `in_game_seconds`（亚秒精度，供 LUT 插值） | 无 | 若艺术方向用 6 phase 关键帧足够则**不**opt-in hour_tick（节省 24× 回调成本） |
| **Audio System（音频）** | ❌ 未写 | phase_changed, late_night_pulse；hour_tick 不 opt-in | `NORMAL` (100) | ≤ 0.5 ms（bank 切换 fade-in，主线程仅切引用） | `current_phase` | 无 | 环境音 bank 切换在 phase_changed callback 完成；late_night_pulse 触发"宁静化"环境音 |
| **Weather & Season（天气与季节）** | ❌ 未写 | day_started, day_ended, season_started, phase_changed；hour_tick 不 opt-in | `NORMAL` (100) | ≤ 0.5 ms（枚举切换 + emotional weather 标志位） | `current_phase`, `current_day`, `current_season` | 无 | 情感天气仍由 letter-data L3 仲裁（time-calendar 只提供时间锚） |
| **Route Planning（路线规划）** | ❌ 未写 | day_started；hour_tick 不 opt-in | `NORMAL` (100；依赖 letter-data HIGHEST 已先跑完拿到 letters) | ≤ 0.5 ms（候选 letter 预查询） | `current_day` | 无 | day_started 时通过 LetterDataSystem 拿到当日 available letters |
| **Path Events（路径微叙事）** | ❌ 未写 | day_started, phase_changed；hour_tick 不 opt-in | `NORMAL` (100) | ≤ 0.3 ms（event 触发判定） | `current_day`, `current_phase` | 无 | path event 触发时机可分 phase；event 本身不冻结时间 |

**矩阵补充说明**:
- "priority API" 列：`HIGHEST=0` / `NORMAL=100` / `LOWEST=999` 引用 `DayManager.ListenerPriority` enum（详见 Rule 8）
- "Max callback cost (P95)" 列：D6b 锁的 **per-listener** 预算上限（pre-implementation budget）；实际值在 prototype 跑通后由 perf-analyst 通过 `/perf-profile` 校准锁入 `tests/performance/time_calendar/baseline.json`；总和需对齐 Rule 8 § Perf Budget 的端到端预算（如 phase_changed 端到端 ≤ 2.0ms = sum of 该信号 listeners 的 per-listener 预算 ≤ 2.0ms）
- "hour_tick opt-in" 列：标 "✓"/"opt-in" 即调 `register_priority_listener("hour_tick", ...)`；标 "不 opt-in" 即不订阅 hour_tick（用 phase_changed 代替）
- 同 priority 内顺序未定义；如出现 NORMAL 之间需要严格顺序，在 ADR 中分配独立 priority 数值（如 90 / 110 区分）
- plain Godot signal `.connect()` 与 priority API 并存：前者用于"不在意顺序"的下游（更轻量）；后者用于"需要 priority 顺序保证"的下游

#### 设计声明 1：time-calendar 是事件发布者，不是事件订阅者

time-calendar 只**发**信号，不**订阅**其它系统的任何信号。这与 letter-data "状态独占写者" 的语义对应——分布式系统中"时间源"与"状态权威"必须各自单根，避免循环依赖。**唯一例外**：玩家动作（[出门] / [写日志]）通过 UI 调用 DayManager 的专用 method，但这不是"订阅"，是"主动调用"。

#### 设计声明 2：3 类信号的语义粒度

详细规范见 Rule 4 / Rule 5 / Rule 6，本节回链不重复：

- **Lifecycle 信号**（触发业务状态机转移）：`day_started`, `day_ended`, `season_started`, `season_ended`
- **Phase 派生信号**（触发视觉/听觉插值）：`hour_tick`, `phase_changed`
- **温柔关闭信号**（触发软警告与回家过场视觉）：`late_night_warning`, `late_night_pulse`, `walk_home_started`, `walk_home_completed`

下游订阅时**必须**按粒度匹配——例如 letter-data 只订阅 Lifecycle 信号，不应订阅 phase_changed（letter 状态机不该被视觉粒度驱动）。

#### 设计声明 3：接口边界（Interface Contracts）

time-calendar 提供的所有公开 API 是 **read-only**：

| API | 类型 | 说明 |
|---|---|---|
| `DayManager.current_day` | int (read-only) | 1..autumn_total_days |
| `DayManager.in_game_seconds` | int (read-only) | 0..86400 |
| `DayManager.current_phase` | DayPhase enum (read-only) | morning/forenoon/.../late_night |
| `DayManager.current_season` | Season enum (read-only) | autumn (MVP) |
| `DayManager.serialize()` | TimeCalendarSaveData (typed Resource) | 供 Save System 调用；详见 Rule 7 schema |
| `DayManager.deserialize(data: TimeCalendarSaveData)` | void | 供 Save System 调用；version < MIN_SUPPORTED_VERSION 抛错，> CURRENT_VERSION 拒绝 |
| `DayManager.register_priority_listener(signal_name, callable, priority)` | method | D5 锁：注册 priority listener，按 priority 升序触发（HIGHEST=0 最先；LOWEST=999 最后） |
| `DayManager.unregister_priority_listener(signal_name, callable)` | method | 反注册（autoload 重启 / hot reload 用） |
| `DayManager.ListenerPriority` | enum (HIGHEST=0, NORMAL=100, LOWEST=999) | D5 优先级常量；下游引用此 enum 而非裸数字 |

玩家动作通过专用 method 触发，**不开放为公开 API**（防止其它系统误调破坏单调性）：

| Internal Method | 触发者 |
|---|---|
| `DayManager._on_player_depart()` | UI [出门] 按钮 + 邮局门口 trigger zone |
| `DayManager._on_player_write_journal()` | UI [写今天的日志] 按钮 |

#### 双向一致性提醒

本 GDD 完成后，每个下游 GDD 必须在它自己的 Dependencies 节中列出 "depends on Time & Calendar System"。`/consistency-check` 与 `/review-all-gdds` 会扫这一对一致性。letter-data § Dependencies line 409 已含此条目（hard 依赖）。

---

## Formulas

time-calendar 是基础设施系统，无传统数值平衡公式。但有 4 个**离散判定/派生公式**必须按公式格式定下来避免实现歧义，加 1 个对 letter-data L3 的回链。

### F1: In-Game Seconds Advancement（in_game_seconds 推进）

```
每帧 (DayManager._process(delta)):
    if any(frozen_condition):
        return  # 不推进
    in_game_seconds_float += delta * time_scale
    in_game_seconds = int(floor(in_game_seconds_float))
    if in_game_seconds > walk_home_threshold:
        in_game_seconds = walk_home_threshold  # clamp
        emit walk_home_started()
```

| 变量 | 类型 | 范围 | 描述 |
|---|---|---|---|
| `delta` | float | ~0.0167（60fps）| Godot \_process 提供的 wall-clock delta（real-time 秒数） |
| `time_scale` | float | 16.0–72.0（默认 24.0；Player-Exposed: 慢=16 / 中=24 / 快=48）| Tuning Knob |
| `in_game_seconds_float` | float | 0.0–86400.0 | 内部亚秒精度累加器 |
| `in_game_seconds` | int | 0–86400 | 公开 read-only 值（letter-data L3 ts 直读） |
| `walk_home_threshold` | int | 86400 | Tuning Knob（不可低于 79200=22h，不可高于 86400=24h）|
| `frozen_condition` | bool | — | 见 Rule 2 #1-#4：暂停 / dialogue / walk_home 后 / 写日志 |

**Output**: 推进的 in_game_seconds (int)。
**Example**: 60fps 下 delta=0.0167, time_scale=24（默认）→ `0.0167 × 24 = 0.4008` → 1 秒 wall-clock 推进 24 in-game sec → 60min wall-clock 完成 86400 in-game sec（一日）。
**Example**: 玩家在 dialogue 中 30 秒（real）→ frozen_condition #2 为真 → in_game_seconds 不变。

---

### F2: Hour Derivation（小时派生）

```
hour = min(24, 6 + int(in_game_seconds / 3600))    # 24:00 clamp — walk_home 期间永不越界
display_hour = hour % 24      # UI 显示用，避免 hour=25 显示
```

| 变量 | 类型 | 范围 | 描述 |
|---|---|---|---|
| `in_game_seconds` | int | 0–86400 | F1 输出 |
| `hour` | int | 6–24 | 内部值，hour=6 = 早晨起点，hour=24 = 24h 满（walk_home 触发瞬间，随后冻结） |
| `display_hour` | int | 0–23 | UI 显示用 |

**Output**: hour (int) + display_hour (int)。
**Example**: in_game_seconds=43200 → hour=18, display_hour=18（黄昏）
**Example**: in_game_seconds=86400 → hour=24, display_hour=0（24:00 game time，clamp 后单一稳态值；walk_home 已起、UI 此时已 fade-out）

**hour_tick 触发条件**:
```
if floor(prev_in_game_seconds / 3600) != floor(curr_in_game_seconds / 3600):
    emit hour_tick(hour)
```
即每跨 3600 sec 边界触发**一次**——D6c coalesce 锁：跨多 hour 边界时仍只发单次（hour 参数为 latest hour），不补发中间值。

---

### F3: DayPhase Derivation（时段派生）

```
phase = phase_from_hour(hour) where:
    hour ∈ [6, 9]   → morning
    hour ∈ [10, 13] → forenoon
    hour ∈ [14, 17] → afternoon
    hour ∈ [18, 21] → dusk
    hour ∈ [22, 24] → late_night
    # 注：hour 范围严格 [6, 24]；hour=24 仅在 in_game_seconds=86400 walk_home 触发瞬间出现
    # `night` enum 值保留供未来季节扩展用，MVP 永不通过 F3 进入 night phase；
    # walk_home 期间的视觉"夜色"由 Lighting + Audio 表达，phase 仍保持 late_night
```

| 变量 | 类型 | 范围 | 描述 |
|---|---|---|---|
| `hour` | int | 6–24 | F2 输出（已 clamp） |
| `phase` | DayPhase | enum 6 | 派生时段 |

**Output**: DayPhase enum。
**Example**: hour=14 → phase=afternoon
**Example**: hour=22 → phase=late_night

**phase_changed 触发条件**:
```
if phase_from_hour(prev_hour) != phase_from_hour(curr_hour):
    emit phase_changed(prev_phase, curr_phase)
```

**与 hour_tick 同帧顺序**: hour_tick 必先于 phase_changed 发射（lighting 暖光插值的关键帧基于 hour，phase 切换基于 hour 跨界——hour_tick 先到才能保证 lighting LUT 已就位再换 audio bank）。

---

### F4: Late Night Warning + Single Pulse 调度（D6a 锁）

```
late_night_warning_emitted: bool = False   # per-day 状态
late_night_pulse_emitted: bool = False     # per-day 状态（D6a：单 pulse）

每帧:
    if in_game_seconds >= late_night_warning_threshold AND not late_night_warning_emitted:
        emit late_night_warning(0)
        late_night_warning_emitted = True

    if late_night_warning_emitted AND not late_night_pulse_emitted:
        if in_game_seconds >= late_night_warning_threshold + late_night_pulse_offset:
            emit late_night_pulse(in_game_seconds - late_night_warning_threshold)
            late_night_pulse_emitted = True
```

| 变量 | 类型 | 范围 | 描述 |
|---|---|---|---|
| `late_night_warning_threshold` | int | 57600 (=22h, Tuning Knob，安全 50400–61200) | Rule 5 |
| `late_night_pulse_offset` | int | 3600 (=1 in-game 小时, Tuning Knob，安全 1800–7200) | Rule 5（D6a） |
| `late_night_warning_emitted` | bool | per-day | 软警告已发射，单日仅 1 次 |
| `late_night_pulse_emitted` | bool | per-day | pulse 已发射，单日仅 1 次（D6a：原 0–4 次改为单次） |

**Output**: late_night_warning 信号（每日恰好 1 次）+ late_night_pulse 信号（每日恰好 1 次，触发于 warning 之后 1 in-game 小时）。
**Example**: in_game_seconds 跨过 57600 → late_night_warning(0) emit；继续推进到 61200 (=57600+3600) → late_night_pulse(3600) emit；之后到 86400 → walk_home_started emit（Rule 5），期间无更多 pulse。
**Reset**: day_started 时 late_night_warning_emitted = False, late_night_pulse_emitted = False。

**ambient carry 设计意图**（D6a）: 23:00 → 24:00 这 1 in-game 小时不发射 pulse，而是由 Lighting 暖光的持续衰减 + Audio 环境音的持续转冷承担"夜在深"的玩家感知——避免反复 pulse 给玩家造成"被催促"的负担。

---

### F-L3 Reference: letter-data L3 timestamp ↔ in_game_seconds

这不是 time-calendar 的公式，但**回链**说明对接关系：

- letter-data L3 公式（letter-data line 333）使用 `delivered_at_timestamp: int`，range 0–86400
- letter-data § Dep line 348 锁：该字段由 DayManager 在 letter_delivered 触发瞬间快照，写入 LetterResource 并随存档序列化
- 时间映射：`letter.delivered_at_timestamp = int(floor(DayManager.in_game_seconds))`（直读，无偏移）
- **不变量**: 任何 letter 的 delivered_at_timestamp 必满足 0 ≤ ts ≤ 86400；walk_home 后任何 letter_delivered 的 ts 必 = 86400（time-calendar Rule 5 已锁，但实际 walk_home 后禁发新 letter_delivered）

---

## Edge Cases

12 条按风险层次组织：A. 时间冻结与暂停 / B. 帧序与单调性 / C. 状态机边界 / D. 序列化与加载。

### A. 时间冻结与暂停相关

- **If 玩家在 dialogue 中按 ESC 弹出菜单**：dialogue 已冻结时间（Rule 2 #2）+ 菜单冻结时间（Rule 2 #1）→ 重叠冻结条件，仍单一冻结状态，in_game_seconds 不变；菜单关闭 + dialogue 继续后再次按规则推进。**理由**: 多重冻结条件用 OR（任一为真则冻结），不嵌套不计数。

- **If lag spike 导致单帧 delta × time_scale 跨多个 hour 或 phase 边界**（D6c 锁）：hour_tick 与 phase_changed **合并发射单次**（latest hour / latest phase 跨界对），跳过中间值。例如 in_game_seconds 由 35900 → 39950 跨过 36000 与 39600 两个 hour 边界 → emit hour_tick(11)（不发 hour_tick(10)）。**玩家可感知后果**：卡顿后游戏不会出现 LUT 关键帧的快速闪动 / Audio 多次 bank 切换；玩家看到的是从卡顿前的状态直接跳到卡顿后的状态，视觉/听觉是单次平滑切换。**Lighting 实现注**：接到 hour_tick(11) 后用差值 (hour=10 → hour=11) 做插值即可——若需要严格走过 hour=10 关键帧（极少数艺术需求），应订阅 in_game_seconds 自己采样而非依赖 hour_tick。

- **If 玩家在 walk-home 过场（fade-to-black + walk cinematic）期间按 ESC**：菜单**正常弹出**（覆盖在过场视觉之上），过场被暂停；玩家关闭菜单后过场从被打断处续播。**理由**：D1 锁定 Pillar 1 "温柔接住失败" 含可访问性承诺——玩家任何时候都能暂停；菜单层不破坏过场叙事完整性（关闭菜单即续播）。

### B. 帧序与单调性相关

- **If 某 autoload Y 的 day_started priority listener 抛异常**：letter-data 的 day_started callback 已先执行（priority=HIGHEST 保证），letter 状态已转移；Y 的异常不应回滚 letter 状态。DayManager 不重发 day_started。**理由**: priority listeners 各自独立，单调性不被任一 listener 破坏。Y 的异常由 Y 自己 logging；DayManager 应 try/catch 包住每个 listener 调用，单一 listener 抛异常不阻断后续 priority listeners 执行（D5 衍生工程契约）。

- **If 玩家在 day_started 触发瞬间立刻关闭游戏**：因 D4 锁（只在 day_ended 后存档），关闭时**没有保存**——下次启动 load 到的是 day_ended(N-1) 后的存档，重新进入会再发射 day_started(N)。这是预期行为，无 bug。

- **If autoload 顺序在 project.godot 中被误改（DayManager 不是第一个 autoload）**：编辑器层有 lint（unit test 启动时断言 `DayManager` 是第一个 autoload）。一旦 DayManager 不是第一个 autoload，其它 autoload 的 `_ready()` 在 DayManager 尚未 ready 时会拿到 null。**强制**: `tests/unit/time_calendar/test_autoload_order.gd` 在 CI 启动时跑。**注**：D5 锁定后**其它 autoload 之间的顺序**不再决定回调顺序（由 priority listener API 显式控制），只 DayManager 必须排第一这一项仍是硬契约。

### C. 状态机边界相关

- **If 玩家在 in_town_late_night_warning 状态下走回家**：状态机走 in_town_late_night_warning → at_home_late_night（Transitions Table），不经过 walk_home_transition（玩家自然回家了）。late_night_warning_emitted / late_night_pulse_emitted 标志保持 True，**直到 day_started 才走 reset**。**理由**: 玩家若再次决定出门是不可能的（at_home 状态下 [出门] 按钮已禁用，只剩 [写日志]——具体由 UI Requirements 节落地）。

- **If 玩家在 day=25 day_ended 触发后 ESC 退出主菜单（未选 ending 按钮）**：D4 锁定 day_ended 已触发 save（save 时 is_residual=false，因玩家未点 [走进余烬]）→ 下次进主菜单看到的是 season_ended 状态 → 主菜单显示 [继续观看 ending] 入口让玩家回到 ending cinematic 末尾按钮选择。这避免"误退导致永久错过 [走进余烬]"（D3 + Pillar 1 温柔保护）。

- **If 玩家选 [走进余烬]**：is_residual 写 true，玩家进入空镇 residual 子态；hour_tick / phase_changed / day_started / day_ended 全部不发射，letter-data 状态 frozen；可随时 ESC 退主菜单 → 下次主菜单看到 [重启余烬] 入口（saved.is_residual=true 触发，永久保留）。**玩家可感知行为**：空镇里能走、看物件墙、读日志，但不会有新内容（这是设计意图——"凭吊"而非"延续"）。

- **If 季节 carve-out 期间 letter-data 处理 archived 转换抛异常**：season_ended 已发射；letter-data 自己的异常处理决定如何处理半 archived 的 letters。time-calendar 不参与 letter 状态，但**保证** season_ended 信号发射恰好 1 次（即便 letter-data 内部出错）。**理由**: 信号契约的可靠性独立于订阅者实现质量。

### D. 序列化与加载相关

- **If 存档中 current_day > autumn_total_days**：load 时 DayManager.deserialize 检测到非法值 → quarantine（隔离）该存档（标记 corrupt） + 写警告日志 + 弹出"存档损坏"对话框，让玩家选 [重置到 day=25 通关] / [删除存档]。**理由**: 防止状态机进入无效区域。

- **If 存档 schema version < MIN_SUPPORTED_VERSION（旧档不再支持）**：报错"存档来自过旧版本，无法加载"+ 提示玩家此存档需用旧版游戏恢复。**理由**: 与 letter-data 同款；防止低于最低支持版本的存档强行 load 导致 schema 不匹配引发后续未定义行为。

- **If 存档 schema version > CURRENT_VERSION（未来档，玩家用旧客户端打开）**：报错"存档来自更新版本，无法加载"+ 让玩家升级游戏。**理由**: 防止旧客户端误读新字段。

- **If 玩家手动改 project.godot 把 autumn_total_days 从 25 改为 30 后 load 一个 day=25 的存档**：current_day=25 < 新 autumn_total_days=30，玩家可以继续打 5 天——**这不是 bug**，是 modder 友好行为。但 letter-data 的 letters 若 expires_day 仍≤25 → 全部 archived，5 天里没新 letter → 玩家会看到一个"沉默的秋末"。这是修改 autumn_total_days 必须配套修改 letter content 的连带责任，记录在 Tuning Knobs 章。

---

## Dependencies

### 上游依赖（This system depends on）

| System | 关系 | 性质 | 软/硬 |
|---|---|---|---|
| **Save / Load System（存档系统）** | This → 上游 | 序列化 `current_day` + `current_season` + `is_residual`（TimeCalendarSaveData typed Resource, version=1, 3 字段）；加载时调 deserialize() 恢复 | **Hard** —— 没有 SaveSystem，跨会话进度丢失（但 time-calendar 自己仍可独立运行） |
| **Scene Management（场景管理）** | This → 上游 | 监听玩家进出邮局/家门 trigger zone（day_started 触发条件之一）；walk_home cinematic 结束时由场景管理把玩家放回家门口 trigger zone（cinematic 收尾承诺，非引擎瞬移） | **Soft** —— 没有 Scene Mgmt 时 trigger 走 fallback（按钮直接触发，不需要 trigger zone） |
| **UI Framework（UI 框架）** | This → 上游 | 玩家 [出门] / [写日志] 按钮通过 UI 调 DayManager.\_on_player_depart / \_on_player_write_journal | **Soft** —— 没有 UI 时按 keyboard shortcut 触发（debug） |
| **Input Abstraction Layer（输入抽象层）** | This → 上游 | ESC 暂停信号触发 frozen_condition #1 | **Soft** —— 没有输入抽象时菜单暂停降级为窗口失焦暂停（Godot 内置） |

> **注**: time-calendar 是 Foundation 根之一——它的"上游"严格说是几个 Core 系统的协助，不是逻辑依赖。可以独立测试运行（DayManager 单独 boot 即可推 in_game_seconds）。这与 letter-data "纯数据 schema 视角无上游 / 运行时视角 3 上游" 的二元视角对应。

### 下游依赖（This system is depended on by）

| System | 关系 | 性质 | 软/硬 |
|---|---|---|---|
| **Letter Data System（信件数据）** ✅ APPROVED | 下游 → This | 订阅 day_started / day_ended / season_ended；letter_delivered 时读 in_game_seconds 写入 ts | Hard |
| **Letter Delivery & Dialogue（递信对话）** | 下游 → This | 订阅 walk_home_started/completed；UI 显示当前 hour | Hard |
| **Inner Monologue（内心独白）** | 下游 → This | 订阅 day_ended 触发独白生成；读 current_phase 给文本染色 | Hard |
| **Save / Load System（存档）** | 下游 → This | 订阅 day_ended 触发 save；调 DayManager.serialize/deserialize | Hard（双向 — 见上游表） |
| **Lighting / Warm Glow（光照·暖光）** | 下游 → This | 订阅 hour_tick / phase_changed / late_night_warning；读 in_game_seconds 做亚秒插值 | Hard |
| **Audio System（音频）** | 下游 → This | 订阅 phase_changed / hour_tick / late_night_pulse；读 current_phase 切环境音 | Hard |
| **Weather & Season（天气与季节）** | 下游 → This | 订阅 day_started / day_ended / season_started / phase_changed；读 current_season | Hard |
| **Route Planning（路线规划）** | 下游 → This | 订阅 day_started 加载当日路线候选 | Hard |
| **Path Events（路径微叙事）** | 下游 → This | 订阅 day_started + phase_changed 决定 path event 触发分支 | Hard |
| **Journal Book UI（家中信件档案）** | 下游 → This | 读 current_day 显示档案"截至第 X 天" | Soft |

### 接口边界（Interface Contracts）

详见 Section: Interactions with Other Systems。要点回顾：

- DayManager 是**事件发布者**：发出 9 个 typed signal + 1 个 priority listener bus (`hour_tick`)
  - Lifecycle: `day_started(day)`, `day_ended(day)`, `season_started(season)`, `season_ended(season)`
  - Phase 派生: `hour_tick(hour)`（priority listener bus，opt-in，详见 Rule 4/8）, `phase_changed(from, to)`
  - 温柔关闭: `late_night_warning(elapsed)`, `late_night_pulse(elapsed)`, `walk_home_started()`, `walk_home_completed()`
- DayManager 是**时间独占持有者**：所有时间字段（current_day / in_game_seconds / current_phase / current_season）只能从 DayManager 读，禁止其它系统持有副本
- DayManager 与玩家动作的接口：通过 internal method `_on_player_depart()` / `_on_player_write_journal()` 由 UI 系统调用；**不**作为公开 API

### 双向一致性提醒

本 GDD 完成后，每个下游 GDD 必须在它自己的 Dependencies 节中列出 "depends on Time & Calendar System"。`/consistency-check` 与 `/review-all-gdds` 会扫这一对一致性。letter-data § Dependencies line 409 已含此条目（hard 依赖）。

### 不依赖的边界（Explicit non-dependencies）

为防止后续被错误地塞职责，明确**本系统不负责**：

- **letter 内容 / letter 状态机本身**——属于 Letter Data System；time-calendar 只发 day_started/day_ended/season_ended 钩子
- **L3 仲裁逻辑**——属于 Letter Data System；time-calendar 只提供 `delivered_at_timestamp` 的时钟数值源
- **暖光视觉本身 / 环境音 bank 内容**——属于 Lighting / Audio GDD；time-calendar 只发 hour_tick/phase_changed
- **独白文本生成**——属于 Inner Monologue System；time-calendar 只发 day_ended 钩子并提供 current_phase 上下文
- **存档文件格式 / 持久化路径**——属于 Save System；time-calendar 只提供 serialize/deserialize 数据
- **天气视觉/音效**——属于 Weather & Season System；time-calendar 只提供 season 信号与 phase 派生
- **route 规划算法**——属于 Route Planning System；time-calendar 只发 day_started 钩子
- **path event 内容**——属于 Path Events System；time-calendar 只提供 phase 上下文

---

## Tuning Knobs

| 参数 | 当前值 | 安全范围 | 单位 | 升高的影响 | 降低的影响 |
|---|---|---|---|---|---|
| `time_scale` | 24.0（默认）| 16.0–72.0（Player-Exposed: 16/24/48） | factor | 一日变短，玩家匆忙；time_scale=72 → 一日 = 20min real；可能信件来不及送 | 一日变长，玩家从容；time_scale=16 → 一日 = 90min real；适合慢节奏 / TTS / 高字号玩家 |
| `autumn_total_days` | 25 | 18–35 | days | 游戏更长，需要更多信件 + 独白；超 30 玩家审美疲劳风险 | 内容更紧密，节奏赶；低于 18 信件无法分散展开 |
| `late_night_warning_threshold` | 57600 (=22h) | 50400–61200 (=20h–21h) | in-game seconds | 软警告更晚，玩家更自由；过晚（>61200=22h）则警告无效 | 软警告更早，玩家被催；过早（<50400=20h）则黄昏未到就被催 |
| `walk_home_threshold` | 86400 (=24h) | 79200–86400 (=22h–24h) | in-game seconds | 不能高于 86400（letter-data L3 ts range 锁定 0–86400） | 一日更短；若 < 82800（22:30）则与 late_night_warning 重叠，温柔感破坏 |
| `fade_duration_seconds` | 1.5 | 0.5–3.0 | real seconds | fade 更慢更"重"；超 3.0 玩家失去耐心 | fade 更快更"轻"；低于 0.5 视觉不连贯 |
| `walk_home_cinematic_duration_seconds` | 2.0 | 1.0–3.0 | real seconds | 过场更长，迪发果叙事更突出；超 3.0 玩家失去耐心 | 过场更短，过渡更轻；低于 1.0 失去叙事份量 |
| `late_night_pulse_offset` | 3600 (=1 in-game 小时) | 1800–7200 (=30min–2h) | in-game seconds | pulse 距 warning 越远，"安静段"越长，玩家越从容 | pulse 距 warning 越近，提醒更紧凑 |

### 复合 knob 警告（gotchas）

- `time_scale` ↔ `autumn_total_days`：两个一起调会让 wall-clock 总时长（30min × 25 = 12.5h 默认）剧烈变化。开发后期若发现"一周通关"目标，**调 autumn_total_days 而不是 time_scale**（time_scale 缩放破坏 letter-data L3 ts 物理意义）。
- `time_scale` ↔ `late_night_warning_threshold`：time_scale 提高时，玩家在 wall-clock 中到达 22:00 的速度更快——若不同步降 warning_threshold，玩家会觉得"还没逛多久就被催"。
- `late_night_warning_threshold` ↔ `walk_home_threshold`：两者间距至少保持 ≥ 7200 in-game sec（2 小时游戏内）以保证软警告 + 1 pulse + ambient carry 全部可达；间距 < 3600（1h）违反 Pillar 1 "温柔" 含义。
- `autumn_total_days` ↔ letter content：见 Edge Case 12，autumn_total_days 调高需配套补 letter content 否则末段 silent。

### Player-Exposed Knobs（D2 锁，Settings 暴露给玩家的旋钮）

| Knob | Settings 显示名 | 选项 | 玩家可感知后果 |
|---|---|---|---|
| `time_scale` | 时间节奏 | 慢（16, 90min/day）/ 中（24, 60min/day, 默认）/ 快（48, 30min/day）| 慢=信件读得从容，可触发更多 path event；中=Spiritfarer 同量级，推荐；快=Vertical Slice 体验风格，路线压力大 |

**契约**:
- 玩家在主菜单 Settings 或游戏中 ESC → Settings 切换；切换立即生效（不需要重启）
- 切换不重置 in_game_seconds 累计值（仅改变后续推进速率）
- time_scale 持久化在 user profile（非 game save），与具体存档解耦——玩家偏好跨档继承
- accessibility 联动：游戏中字号调高时建议默认到"慢"档（提示弹窗，不强制；由 UX 设计裁定）

### CI 基准锚点（D6b 锁）

- 基准文件: `tests/performance/time_calendar/baseline.json`
- 锁定字段: `dayManager_process_p95_ms`, `phase_changed_p95_ms`, `hour_tick_p95_ms`, `late_night_warning_p95_ms`, `late_night_pulse_p95_ms`, `walk_home_started_p95_ms`, `walk_home_completed_p95_ms`, `day_started_p95_ms`, `day_ended_p95_ms`, `lag_spike_frame_total_ms`
- 回归阈值: 任一字段 > baseline × 1.20 → CI fail
- baseline 更新流程: 走 `/architecture-decision` ADR + perf-analyst 签字后才能修改 baseline.json

### 不可调（受控字典）

以下 enum / const 改动会影响整个项目，**不在 Tuning Knob 范围**——任何变更需走 `/architecture-decision` ADR：

- `DayPhase` enum 的 6 值（night / morning / forenoon / afternoon / dusk / late_night）—— 改了破坏 art-bible 暖光 LUT 与 audio bank schema
- `Season` enum 的 4 值（autumn / winter / spring / summer）—— 改了破坏 schema 兼容
- `MIN_SUPPORTED_VERSION` 常量（DayManager schema version）—— 改了破坏存档兼容
- `phase_from_hour` 阈值表（[6,9]/[10,13]/[14,17]/[18,21]/[22,24]）—— 改了破坏所有已校准的暖光关键帧

### autumn_total_days 跨系统锁定

> **注**: `autumn_total_days = 25` 与 letter-data § Tuning Knobs 锁定值一致（letter-data 也持有此值作为 letter 状态机的"秋末"边界）。`design/registry/entities.yaml` 在 Phase 5 注册时会把这两个引用归并为单 source。**修改此值时必须同时修改 letter-data 与 time-calendar 两个 GDD**——`/consistency-check` 会扫这对一致性。

---

## Visual/Audio Requirements

time-calendar 与 letter-data 不同，**会**通过信号驱动视觉与音频系统——但它**不渲染任何视觉本身、不播放任何音频本身**。它的视觉/音频责任是提供**钩子与时机契约**，让 Lighting / Audio / UI Framework 各自实现。

### Visual Requirements（time-calendar 提供的视觉钩子）

1. **Hour-based 关键帧时机**（供 Lighting）：
   - 19 个 hour 边界（hour=6..24，每跨 3600 sec 边界）发射一次 `hour_tick(hour)`，**单调不重复**；多 hour 跨界 coalesce 为单 emit（D6c）
   - Lighting 若需 24-step 精度，需 **opt-in** 调 `register_priority_listener("hour_tick", ...)`（D4）；走默认 phase_changed 时按 6 phase 关键帧已够用
2. **Phase 切换时机**（供 Lighting / Audio / UI）：
   - 5 个 phase 跨界各发射一次 `phase_changed(from, to)`
   - lighting / audio 在 phase_changed callback 内做切换；切换的视觉过渡时长由各系统自定（time-calendar 不规定）
3. **Late Night 视觉信号**（供 Lighting / Audio / UI）：
   - `late_night_warning(elapsed)` 一次性触发暗角加深 + 环境音转冷
   - `late_night_pulse(elapsed)` 多次触发：可作为暖光闪烁或 UI 提示文字浮现的节拍
4. **Walk-Home Cinematic 视觉契约**：
   - `walk_home_started()` 触发后 `fade_duration_seconds=1.5s` 内完成 fade-to-black（屏幕透明度 0→1）
   - black 期间播放 `walk_home_cinematic_duration_seconds=2.0s` 步行回家剪影（玩家与迪发果同框走回家）
   - 之后 0.5s 完成 fade-from-black（屏幕透明度 1→0）
   - **总过渡时长 4.0s**（Tuning Knob 可调）；time-calendar 提供时间锚，**不**提供 shader / animation 实现（属于 Lighting + Animation GDD）

### Audio Requirements（time-calendar 提供的音频钩子）

1. **环境音 bank 切换时机**（供 Audio）：
   - 6 phase 各对应一个环境音 bank（`bank_morning` / `bank_forenoon` / ... / `bank_late_night`）
   - phase_changed 信号触发 bank 切换；具体淡入淡出由 Audio GDD 设计
2. **Late Night 音频信号**（供 Audio）：
   - `late_night_warning` 触发：环境音淡入"宁静化变体"（鸟鸣消失、虫声起）
   - `late_night_pulse`：可作为 UI 提示音节拍（柔和的钟声或风铃）
3. **Walk-Home 音频契约**：
   - `walk_home_started` 触发：环境音淡出至静音；可叠加"回家的脚步声"（玩家 + 迪发果双脚步）作为过场配音
4. **Day Lifecycle 音频信号**（供 Audio）：
   - `day_started` / `day_ended` 可作为 stinger（**短小过渡音效**）触发点；Audio GDD 决定是否使用

> **强制约束**: Audio System 不得自行轮询 `in_game_seconds` 来判断切换——必须订阅 phase_changed / hour_tick 信号。理由：单一时间源原则（Rule 1）。

### Visual/Audio 不属于 time-calendar 的部分（明确划界）

- **暖光 LUT 内容 / shader 实现** —— Lighting GDD
- **环境音 bank 内容 / 混音** —— Audio GDD
- **fade-to-black 的 shader / 缓动函数** —— Lighting GDD
- **late_night_pulse 的 UI 文字内容 / 视觉表现** —— UI Framework + Letter Delivery GDD
- **季节切换的视觉过渡（MVP 不存在）** —— Weather & Season GDD

> 📌 time-calendar 不需要 `/asset-spec`。下游 Lighting / Audio / UI GDD 完成后各自运行 `/asset-spec`。

---

## UI Requirements

### time-calendar 自身的 UI 元素

time-calendar 自身**不渲染任何 UI**。它通过信号让 UI Framework 与 HUD 系统决定如何显示时间信息。但有 4 个 UI 钩子契约：

1. **HUD 时间显示**（HUD 持有，订阅 hour_tick / phase_changed）：
   - 显示 `display_hour:00`（或图标式日晷 / 太阳轨迹）
   - 显示当前 phase 的中文名（早晨 / 上午 / 午后 / 黄昏 / 入夜）
   - HUD 可选——若艺术方向决定无 HUD 时间显式数字，仅由暖光 + phase_changed 让玩家感知（art-bible 暗示这种"环境即 HUD"的方向）
2. **Day Indicator**（HUD 持有，订阅 day_started / day_ended）：
   - 显示 "第 X 天 / 共 25 天"，可作为 day_started 时一段动画过渡
3. **Late Night Soft Warning UI**（订阅 late_night_warning / late_night_pulse）：
   - 屏幕边缘暗角加深（CanvasModulate 或 ColorRect overlay）
   - 可选：屏幕上方淡入文字提示"天色已晚"（艺术方向决定）—— 文字内容由 narrative-director / writer 提供，**不写入**本 GDD
4. **Walk-Home Cinematic Overlay**（订阅 walk_home_started / walk_home_completed）：
   - 全屏黑色 ColorRect，alpha 0→1 (`fade_duration_seconds`=1.5s)
   - black 期间播放 walk-home cinematic（玩家与迪发果一起步行回家剪影，`walk_home_cinematic_duration_seconds`=2.0s；具体 sprite/animation 由 Lighting + Animation GDD 实现）
   - 然后 alpha 1→0 (0.5s) fade-from-black
   - 总过渡时长 = 1.5 + 2.0 + 0.5 = 4.0s（Tuning Knob 可调）
   - 过场期间普通玩家输入禁用，**但 ESC 可用**（菜单层覆盖在过场视觉之上，关闭菜单后续播）

### 玩家动作 UI 的对接

time-calendar 不持有 [出门] / [写日志] 按钮 UI 本身——它们由：

- **[出门] 按钮**：家中场景的 UI 元素，由 Scene Mgmt / UI Framework 渲染；玩家点击后 UI 调用 `DayManager._on_player_depart()`
- **[写今天的日志] 按钮**：家中桌前的 UI 元素，同上；玩家点击后调 `DayManager._on_player_write_journal()`
- **[出门] 按钮在 at_home_late_night 状态下禁用**（Edge Case 7）—— UI 持有该规则的实现，订阅 walk_home_completed 与玩家自然回家事件来切换状态

### 不属于 time-calendar 的 UI

- **HUD 的具体艺术风格 / 字体** —— UI Framework + Art Bible
- **Day Indicator 的过渡动画** —— UI Framework
- **暗角 shader 实现** —— Lighting GDD
- **fade ColorRect 的具体节点 / 缓动曲线** —— UI Framework

---

## Acceptance Criteria

~50 条按语义簇组织（B1-B5 修订后扩充；Performance 簇 B5 已 promote 全 BLOCKING）。AC 形式 GIVEN/WHEN/THEN（letter-data 同款）。带 **NTH** 标记的为 Nice-To-Have；其余默认为 BLOCKING 验收。

### Day Lifecycle Signals

- **GIVEN** DayManager 处于 at_home_morning 状态，**WHEN** 玩家点 [出门] 走到邮局门口 trigger，**THEN** day_started(current_day) 信号恰好发射 1 次
- **GIVEN** 玩家点 [写今天的日志]，**WHEN** UI 调 \_on_player_write_journal，**THEN** day_ended(current_day) 信号恰好发射 1 次
- **GIVEN** day_started(N) 已发射，**WHEN** 任何下游 callback 期间，**THEN** day_started 不会重发 + 单调性约束保持（letter-data line 547 同义重述）

### Time Advancement

- **GIVEN** time_scale=24.0（默认）, no frozen_condition active，**WHEN** wall-clock 1 秒过去（60 帧 × 0.0167 delta），**THEN** in_game_seconds 推进 24±1
- **GIVEN** 玩家在 Settings 切换 time_scale 滑条到"快"（=48），**WHEN** 切换确认，**THEN** DayManager.time_scale 立即生效；当前 in_game_seconds **不重置**（推进速率变化、累计值不动）
- **GIVEN** time_scale 在 user profile 持久化，**WHEN** 玩家切换存档（不同 game save）后再启动，**THEN** time_scale 偏好跨档继承（不与具体 game save 绑定）
- **GIVEN** dialogue 场景激活，**WHEN** wall-clock 5 秒过去，**THEN** in_game_seconds 不变
- **GIVEN** lag spike 导致单帧 delta=0.5，in_game_seconds 跨过两个 hour 边界（D6c coalesce 锁），**WHEN** 单帧推进，**THEN** hour_tick **仅发射 1 次**（hour=最新 hour，跳过中间值）；phase_changed 同帧若跨多个 phase 边界也仅发射 1 次（from=最旧 phase, to=最新 phase）
- **GIVEN** lag spike 致单帧跨 hour 边界 + phase 边界 + late_night_warning 阈值，**WHEN** 单帧 \_process 完成，**THEN** 顺序为 hour_tick (latest) → phase_changed (oldest→newest) → late_night_warning（按 Rule 8 tick 步骤 3-5 顺序，且各自仅 1 次）

### Phase Derivation

- **GIVEN** in_game_seconds=43200 (hour=18)，**WHEN** 推进到 43201，**THEN** phase_changed(afternoon, dusk) 发射 1 次（hour_tick(18) 先于 phase_changed）
- **GIVEN** in_game_seconds=14399 (hour=9, phase=morning)，**WHEN** 推进到 14400 (hour=10)，**THEN** hour_tick(10) + phase_changed(morning, forenoon) 同帧顺序发射

### Late Night Cutoff

- **GIVEN** in_game_seconds=57599，**WHEN** 推进到 57600，**THEN** late_night_warning(0) 发射恰好 1 次 + phase_changed(dusk, late_night) 同帧
- **GIVEN** late_night_warning_emitted=true，**WHEN** in_game_seconds 推进到 61200 (=57600+late_night_pulse_offset=3600)，**THEN** late_night_pulse(3600) 发射恰好 1 次
- **GIVEN** late_night_pulse_emitted=true，**WHEN** in_game_seconds 继续推进到 86399（即 23:00 → 24:00 期间），**THEN** late_night_pulse **不再发射**（D6a 单 pulse 锁）
- **GIVEN** in_game_seconds=86399, late_night_warning_emitted=true，**WHEN** 推进到 86400，**THEN** walk_home_started 发射 + in_game_seconds clamped 至 86400 + 推进冻结
- **GIVEN** walk_home_started 已发射且玩家不在 dialogue，**WHEN** fade_duration_seconds(1.5s) + walk_home_cinematic_duration_seconds(2.0s) + 0.5s fade-from-black 过去，**THEN** walk_home_completed 发射；玩家身位由 cinematic 过渡到家门口 trigger zone（非引擎瞬移）
- **GIVEN** walk_home_started 触发瞬间玩家正处于 dialogue 场景，**WHEN** dialogue 自然或玩家手动结束，**THEN** walk-home 过场才开始播放（dialogue grace）；dialogue 期间 in_game_seconds 保持 86400 冻结
- **GIVEN** walk_home_started 已发射，**WHEN** 玩家在 fade-to-black 或 walk cinematic 期间按 ESC，**THEN** 菜单正常弹出 + 过场暂停；菜单关闭后过场从被打断处续播
- **GIVEN** walk_home_started 已发射，**WHEN** 后续任何 wall-clock 时间过去，**THEN** DayManager.in_game_seconds 保持 86400 不变（**Time-Calendar 自身的硬约束**——letter_delivered 是否禁发由 Letter Delivery GDD 自己 AC 验证，不在本 GDD 范围）

### Save/Load

- **GIVEN** day_ended 触发，**WHEN** SaveSystem 调 DayManager.serialize()，**THEN** 返回 TimeCalendarSaveData 实例（typed Resource，version=1, current_day=int, current_season="autumn", is_residual=bool）
- **GIVEN** day_ended 触发，**WHEN** SaveSystem 调 DayManager.serialize()，**THEN** 同步主线程耗时 P95 ≤ 0.7 ms（与 save-load Rule 7.5 hard ceiling 锁；CI baseline +20% 回归阈值；2026-05-16 cross-review v2 B-1 修订）
- **GIVEN** load 一个含 `{current_day: 10, current_season: "autumn", is_residual: false}` 的存档，**WHEN** DayManager.deserialize 调用，**THEN** current_day=10, current_season=autumn, is_residual=false, in_game_seconds=0, current_phase=morning, **不**自动发射 day_started
- **GIVEN** load 一个含 `{current_day: 25, current_season: "autumn", is_residual: true}` 的存档，**WHEN** DayManager.deserialize 调用，**THEN** Season 状态机直接进入 `season_ended.residual`，DayLifecycle 转移被禁用（day_started 不会发射）
- **GIVEN** 存档 current_day=99 (> autumn_total_days=25)，**WHEN** load，**THEN** quarantine + 错误对话框（不 crash）

### Season Lifecycle

- **GIVEN** 首次进玩 + current_day=1，**WHEN** 玩家从主菜单进入游戏场景，**THEN** season_started(autumn) 发射恰好 1 次
- **GIVEN** current_day=24 的 day_ended，**WHEN** day_ended 触发，**THEN** season_ended **不**发射
- **GIVEN** current_day=autumn_total_days(=25) 的 day_ended，**WHEN** day_ended 触发，**THEN** day_ended → letter-data 处理 → season_ended(autumn) 发射恰好 1 次（按 Rule 6 帧序）
- **GIVEN** ending cinematic 末尾的两按钮显示，**WHEN** 玩家点 [走进余烬]，**THEN** Season 状态转入 `season_ended.residual`，save 写入 `is_residual=true`，玩家进入空镇 residual 子态
- **GIVEN** `Season.residual` 子态激活，**WHEN** 玩家从家走出 OR 自由进入 town 区域，**THEN** day_started **不**发射 + hour_tick **不**发射 + phase_changed **不**发射 + letter-data 状态保持 frozen
- **GIVEN** ending cinematic 末尾的两按钮显示，**WHEN** 玩家点 [现在结束]，**THEN** save 写入 `is_residual=false`（若此前不曾为 true），玩家退到主菜单
- **GIVEN** `saved.is_residual=true`，**WHEN** 玩家打开主菜单，**THEN** [重启余烬] 入口可见；点击后 load 该存档直接进入 residual 子态（不重播 ending cinematic）
- **GIVEN** 玩家在 ending cinematic 中（按钮未选）按 ESC 退主菜单，**WHEN** 下次进主菜单，**THEN** 显示 [继续观看 ending] 入口让玩家回到末尾按钮选择（避免误退永久错过 [走进余烬]）

### Frame Order & Determinism

- **GIVEN** day_started(N) 触发，**WHEN** priority listeners 按 priority 升序运行，**THEN** LetterDataSystem (`HIGHEST`=0) 的回调**总是第一个**触发；Save System (`LOWEST`=999) 的回调**总是最后一个**触发
- **GIVEN** 两个下游 X 与 Y 同时注册 day_ended 回调且都用 `NORMAL`=100，**WHEN** day_ended 触发，**THEN** X 与 Y 间顺序未定义（同 priority 内 undefined contract）；测试 harness 不应 assert X 在 Y 之前
- **GIVEN** 下游 Z 用 `register_priority_listener("hour_tick", _on_hour_tick, NORMAL)` 显式 opt-in hour_tick，**WHEN** in_game_seconds 跨过 3600 倍数，**THEN** Z 的回调被调用；其它**未 opt-in** 的下游不收到 hour_tick（plain `.connect("hour_tick", ...)` 永远不触发——D4 锁定 hour_tick 非普通 signal）
- **GIVEN** project.godot autoload 顺序未把 DayManager 放第一位，**WHEN** CI 启动 `tests/unit/time_calendar/test_autoload_order.gd`，**THEN** assert fail + 构建拒绝（DayManager 必须最先 ready；其它 autoload 顺序不再 enforced）
- **GIVEN** 同一帧 ts 跨过 hour 边界 + phase 边界 + late_night_warning 阈值（极端 lag 情况），**WHEN** \_process 完成，**THEN** 触发顺序为 hour_tick priority listeners → phase_changed priority listeners + signal → late_night_warning priority listeners + signal（按 Rule 8 内部 tick 顺序）
- **GIVEN** unit test 注册 day_ended priority listener 用裸数字 priority=50（介于 HIGHEST 0 与 NORMAL 100 之间），**WHEN** day_ended 触发，**THEN** 该 listener 在 letter-data (HIGHEST) 之后、其它 NORMAL listeners 之前触发（验证裸数字 priority 仍按数值升序）
- **GIVEN** day_ended(autumn_total_days) 触发，**WHEN** 单帧内执行所有 priority listeners，**THEN** season_ended 在**同一帧**内紧接 day_ended 后发射（非下一帧）；测试 harness 可断言 frame_number 相等
- **GIVEN** 测试 harness 用同 seed 跑 DayManager 模拟 25 天，**WHEN** 重复执行两次，**THEN** 所有信号发射顺序、in_game_seconds 跨界时间戳、priority listener 触发序列**完全一致**（Determinism 锁）
- **GIVEN** 玩家在 in_town_active 中最小化游戏窗口（focus_lost），**WHEN** 窗口失焦 30 real seconds 后恢复，**THEN** in_game_seconds 已推进 30 × time_scale（不冻结；D6 cleanup 锁 Rule 2 #5）
- **GIVEN** 项目 grep `autumn_total_days` 引用，**WHEN** 检索 design/gdd/ 全目录，**THEN** time-calendar.md 与 letter-data-system.md 引用的数值一致（25），任一处独立修改会被 /consistency-check 与 CI grep 监控捕获
- **GIVEN** load 一个 TimeCalendarSaveData 实例（Resource，不是 Dictionary），**WHEN** DayManager.deserialize(data) 调用，**THEN** 接受 typed 参数；传 Dictionary 应被 Godot 4.6 编译器拒绝

### Performance（BLOCKING — D6b 锁定升级，原 NTH 已 promote）

- **GIVEN** Steam Deck (LCD, AMD Custom APU 0405, 16GB LPDDR5) 基准机型 + 测试 harness `tests/performance/time_calendar/test_day_manager_tick.gd`，**WHEN** DayManager.\_process 运行 100 次（不含 fan-out），**THEN** **P95 ≤ 0.1ms**
- **GIVEN** phase_changed 触发（所有下游 listeners 已注册 + opt-in），**WHEN** 单次 phase 跨界发射，**THEN** 端到端 P95 ≤ 2.0ms（priority listeners + plain signal subscribers 串行总耗时）
- **GIVEN** hour_tick 触发（仅 Lighting opt-in），**WHEN** 单次 hour 跨界发射，**THEN** 端到端 P95 ≤ 1.0ms
- **GIVEN** late_night_warning / late_night_pulse 任一信号触发，**WHEN** 单次发射，**THEN** 端到端 P95 ≤ 0.5ms 各
- **GIVEN** walk_home_started / walk_home_completed 任一信号触发，**WHEN** 单次发射，**THEN** 端到端 P95 ≤ 1.0ms 各
- **GIVEN** day_started 或 day_ended 触发（letter-data + 其他全部下游），**WHEN** priority listeners 串行 + plain signal subscribers 全部跑完，**THEN** 端到端 P95 ≤ 4.0ms 各
- **GIVEN** lag-spike 单帧 delta × time_scale 跨过 ≥ 2 个 hour 边界（已 coalesce），**WHEN** 单帧 \_process 完成（含合并后的 hour_tick + phase_changed + 任一阈值信号），**THEN** 单帧 \_process 总耗时 < 8.3ms（半帧 @ 60fps）；保证不掉帧
- **GIVEN** 多个下游 opt-in hour_tick（非典型情况），**WHEN** hour_tick 触发，**THEN** 端到端总耗时仍 ≤ 1.0ms（若超出，需 ADR 重新分配预算）
- **GIVEN** CI 跑 `tests/performance/time_calendar/`，**WHEN** 与 `tests/performance/time_calendar/baseline.json` 中 P95 数值对比，**THEN** 任一指标回归 > 20% 即 CI fail（与 letter-data 同款机制）

---

## Open Questions

| # | 问题 | 决定时机 |
|---|---|---|
| Q1 | hour_tick 信号的频率是否过高（24 信号/日 × 25 日 = 600/run）会否对 Audio / Lighting 性能造成压力？ | Lighting GDD 启动时联合验证，可降级为 6 phase_changed 关键帧 |
| Q2 | ~~hard_fade 期间 ESC 禁用是否破坏玩家"任何时候都能暂停"的预期？~~ **RESOLVED 2026-05-15 (D1)**: walk_home 过场期间 ESC 可用（菜单覆盖 + 关闭后续播） | — |
| Q3 | NewGame+ 的 season_started 重置是否需要保留前一周目某些状态（如玩家已读 letter ids 用于 NG+ 提示）？ | NG+ 设计阶段（MVP 后） |
| Q4 | ~~wall-clock 暂停的细粒度——focus_lost 是否冻结？~~ **RESOLVED 2026-05-15 (D6 cleanup)**: Rule 2 #5 锁定 focus_lost 不冻结；Settings 暴露开关由 Input Abstraction Layer GDD 后续设计 | — |

---

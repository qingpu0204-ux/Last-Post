# Time & Calendar — D1-D5 决定锁定档

> **Locked**: 2026-05-15
> **Author**: user + game-designer
> **Source skill**: `/design-system time-calendar` Phase 2 设计前决定
> **Downstream**: 这 5 个决定是 GDD 全部 11 节的硬约束。后续任何节若与本档冲突，必须先升级本档（再走 propagate-design-change）。

---

## D1 — 一日（in-game day）的时间模型

**锁定方案**: **B — 单调虚拟 24h 时钟 + wall-clock 缩放**

- 一日 = 0–86400 in-game seconds 的连续推进
- 缩放：1 real sec → 48 in-game sec（30 min real ≈ 24h game，与 game-concept Session Length 30-90min 一致）
- 缩放系数 `time_scale: float = 48.0` 是 Tuning Knob，安全范围 24.0–72.0（拉满变 60min real / 缩到 24 变 15min real）
- 时段（早晨/上午/午后/黄昏/夜晚）由 hour 阈值派生（不是离散 phase 状态）
- L3 `delivered_at_timestamp` 字段直接是 in-game seconds since day_started，0–86400 range（与 letter-data 已锁定 schema 完全兼容）

**理由**: 与 letter-data L3 仲裁 0–86400 范围零冲突；写实感强；暖光逐步过渡；wall-clock 缩放使 dialogue / 菜单冻结时间易实现。

**驳回方案 A**（纯离散 phase）—— 与 letter-data L3 ts 字段语义冲突，需重定义 schema，违反 "letter-data 已 APPROVED 不再动" 原则。

**驳回方案 C**（混合）—— 离散感被掩盖在内部连续时钟下，玩家感知与系统状态错位，UI 隐藏小时反而让玩家失去时间紧迫感。

---

## D2 — day_started / day_ended 信号触发边界

**锁定方案**: **A — 玩家控制边界**

- `day_started`：玩家点击家门口 [出门] 按钮发射；in-game time 进入 6:00（晨起态由动画演出，不计 in-game time 推进）
- `day_ended`：玩家点击 "写今天的日志" 按钮发射；写日志期间 in-game time 冻结
- 中间进程一律在 in-game 24h 内连续推进（受 D3 cutoff 约束）

**理由**:
- 与 game-concept Session Length 30-90min 完美对齐（玩家自定义节奏）
- 玩家个性节奏不被 hour 阈值打断（30 分钟随便逛 vs 90 分钟慢慢逛 都成立）
- 与 Pillar 1 "温柔" 一致（不强制时间到点切场）

**关键依赖**: D3 必须给出 "最晚几点必须回家" 兜底机制，避免一日被无限拖。

---

## D3 — 一日被拖太长怎么办

**锁定方案**: **A — 软警告 + 24:00 hard fade**

- in-game 22:00 起：UI 显示软提示 "天色已晚，该回家了"，环境音逐步转冷（鸟鸣消失、虫声起）
- in-game 23:30：提示加强（暖光衰减、屏幕暗角加深）
- in-game 24:00：**hard fade-to-black**，玩家身位强制传送到家门口；in-game time **冻结于 24:00**（不进入 25:00）
- 此时 day_ended **未发射**——玩家仍需手动进家、坐到桌前、点 [写今天的日志]
- 24:00 之后，in-game time 不再推进（L3 ts 不再更新——任何 24:00 后的 letter_delivered 用 86400 作为 ts 快照）
- 24:00 hard fade 期间 bag 内未送达的信件保持原状（next day_started 走 returned_to_office）

**理由**:
- 保证 in-game time 有限（L3 ts 永不超过 86400，与 letter-data schema 兼容）
- 与 Pillar 1 一致：fade 不是惩罚，是 "今天到此为止" 的温柔关闭
- 不剥夺玩家主控感（玩家仍需主动写日志）

**24:00 之后的 letter_delivered**: 几乎不可能发生（fade 后玩家在家中），但若 corner case 触发，ts = 86400（边界值）。

---

## D4 — 存档边界

**锁定方案**: **A — 只在 day_ended 后存档**

- 唯一存档点：day_ended 信号 → 独白生成完成 → SaveSystem.save() → "明日" 过场
- intra-day 中途退出 = 今天进度丢失，从 day_started 重玩
- in-game time 不进存档（每次 day_started 都从 6:00 起算）
- L3 `delivered_at_timestamp` 仅运行期生效；存档中保留（letter-data schema 已锁），但 next day_started 时该字段对当日新 delivered 信件**重新生成**

**理由**:
- 简单、安全
- L3 仲裁的 N=10 SHA-256 重放 AC 不必担心 "intra-day 存档时的 ts 一致性" 问题
- 与 game-concept "玩家可随意停在'回家写日志'后" 严格一致
- intra-day 存档复杂度 (+30%) 不偿其值（一日仅 30 分钟，丢失成本可接受）

**驳回方案 B/C**: 在 30 分钟 / 日的尺度上引入 intra-day 存档收益微弱、复杂度高、与 D3 hard fade 配合困难（玩家在 fade 中途退出会留下不一致状态）。

---

## D5 — 季节抽象范围

**锁定方案**: **A — Single-Season MVP**

- `Season` 是 enum，**MVP 仅 autumn 有效**
- schema 预留 winter/spring/summer enum 位（不实现，但 enum 占位避免后续 schema 迁移）
- 信号设计：
  - `season_started`：首次进玩 / load 时若 day=1 发射
  - `season_ended`：day=`autumn_total_days`(=25) 的 day_ended 发射 → ending cinematic 入口
  - **不**发射 `season_changed`（MVP 无切季节）
- letter-data "秋末归档" 含义保留——指向 `season_ended` 信号触发瞬间
- 冬季 = ending 静态画面，**不是** Season 状态机的另一节点

**理由**:
- 与 game-concept "一个秋天" 严格一致；MVP 范围明确
- 不为假想未来需求增加复杂度（CLAUDE.md 原则：don't design for hypothetical future requirements）
- enum 占位 = 一行代码成本，远低于全状态机预留

**驳回方案 B/C**: B 写 80% 未使用代码违反 "no premature abstraction"；C 去 season 抽象会让 art-bible / weather GDD 的 "秋季" 词汇失去 type-level 锚点。

---

## 跨决定一致性检查

| 检查项 | 状态 |
|---|---|
| L3 `delivered_at_timestamp` 0–86400 range 与 D1 24h 时钟兼容 | ✅ 直接对应 in-game seconds since day_started |
| D2 玩家控制边界与 D3 hard fade 不冲突 | ✅ D3 仅冻结 in-game time，day_ended 仍由玩家触发 |
| D4 只 day_ended 存档与 D3 fade 配合 | ✅ fade 后玩家在家、但 day_ended 未发射 = 不存档；玩家点写日志才存 |
| D5 single-season 与 letter-data "秋末归档" 含义对齐 | ✅ "秋末" = `season_ended` = day=25 的 day_ended |
| autumn_total_days 默认值 25 与 letter-data Tuning Knobs 锁定值一致 | ✅ entities.yaml 与 letter-data § Tuning Knobs 已锁 25 |

---

## 下游 schema 契约（已对 letter-data APPROVED 版兑现）

| letter-data 已锁定的契约 | time-calendar 兑现方式 |
|---|---|
| `day_started` / `day_ended` 信号单调发射 | DayManager autoload 发射，调用顺序 `DayManager.tick → LetterDataSystem.day_tick → 玩家输入启用` |
| `current_day: int 1..25` | DayManager 持有 `current_day` 公开 read-only 属性 |
| `delivered_at_timestamp: int 0..86400` 由 DayManager 在 letter_delivered 触发瞬间快照 | DayManager 提供 `get_in_game_seconds() → int`；LetterDataSystem 在 letter_delivered hook 内读取写入 letter Resource |
| 帧序：DayManager.tick → LetterDataSystem.day_tick → 输入启用 | autoload 顺序 `DayManager` 排在 `LetterDataSystem` 之前；day_tick 同帧串行 |
| 秋末 day_ended 之后的 carve-out 钩子 | `season_ended` 信号 = day=25 的 day_ended 后立即发射；letter-data 订阅此信号执行 locked → archived 批量转换 |

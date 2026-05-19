# Time & Calendar System — Revision Decisions D1-D6

> **Locked**: 2026-05-15
> **Context**: Post first-round /design-review (full) — MAJOR REVISION NEEDED with 17 blocking items. These decisions resolve the 3 pillar violations + 3 architecture choices + 14 hygiene fixes from creative-director's synthesis.

## D1 — End-of-Day Mechanism — 锁定: B 软上限 + 迪发果步行过场

**违反点**: 当前 24:00 hard fade + 强制传送 + ESC 禁用违反 Pillar 1 (温柔接住失败)。

**锁定方案**: 软上限 + diegetic walk-home cinematic
- 24:00 时**不强制传送**：玩家身位不变，但环境视觉变黑 + 角色自动转入"步行回家"动画过场（1-2s，以迪发果干预表达），控制权在到家门后恢复
- 对话中则等对话完成后才走过场（dialogue grace）
- ESC 在 fade 期间仍可用（仅菜单遮住 fade 画面）
- 治疗 specialist 反对：game-designer B2 / systems-designer B3 部分（pulse 静默问题由 D6a 单独修订）

**影响 GDD 节**: Rule 5（重写 hard fade 章节）、Edge Cases A（line 643）、AC 870-872（重写）、UI Requirements 824（fade overlay 改）、States and Transitions（hard_fade_transition 状态语义改）

**估算工作量**: ~2h

## D2 — time_scale Default — 锁定: D 24 默认 + Settings 慢/中/快 滑条

**违反点**: 当前 time_scale=48 (30min/day = 12.5h 总) 与 game-concept "30-90min session" 上限冲突。

**锁定方案**:
- 默认 `time_scale = 24` (60min/day = 25h 总，与 Spiritfarer ~30h 同量级)
- Settings 暴露 3 档滑条：慢 (16, 90min/day) / 中 (24, 60min/day) / 快 (48, 30min/day)
- 与项目 accessibility 偏好（可调字号等）一致

**影响 GDD 节**: Rule 2（time_scale 默认值改）、Tuning Knobs（time_scale 行升级为 player-facing）、加新子节 "Player-Exposed Knobs"

**估算工作量**: ~0.5h

## D3 — Day-25 Post-Game — 锁定: C ending 中选择

**违反点**: 当前 day-25 强制开新档与 Spiritfarer/To the Moon/Outer Wilds 体验不符。

**锁定方案**:
- season_ended → ending cinematic → 末尾给玩家两个按钮：[走进余烬] / [现在结束]
- [走进余烬]：进入 `Season.residual` 状态，玩家可在空镇游走、读日志、看物件墙；in_town_active 仍可进入但 phase 锁死、hour_tick 不发；不发 day_started、不打扰 letter-data
- [现在结束]：原 A 方案（强制开新档）
- 主菜单加 [重启余烬]（如果之前选过余烬）
- letter-data 加新 AC: "season_ended 后即便玩家进入 residual, letter 状态保持 frozen"

**影响 GDD 节**: Rule 6（season state machine 加 residual 分支）、Table C Season 状态机（加 residual 行）、Save/Load schema（加 `is_residual: bool`）、AC 885（重写）

**估算工作量**: ~3h

## D4 — Event Granularity — 锁定: C 6 phase 默认 + hour_tick opt-in priority listener

**违反点**: 24 hour_tick × 10 subscribers fan-out 是 perf 风险。

**锁定方案**:
- 默认 6 phase + phase_changed (5 跨界信号/日)
- hour_tick 改为 opt-in：只对调用 `DayManager.register_priority_listener(callable)` 的模块发射
- Lighting 如果需要 24-step LUT 关键帧才 opt-in；Audio / UI 不需要 opt-in
- treats specialist 反对：performance-analyst B2 / Q1 关闭

**影响 GDD 节**: Rule 4（hour_tick 章节加 opt-in 描述）、Rule 8（priority listener 帧序）、Interactions 矩阵（每个下游标注是否 opt-in）

**估算工作量**: ~1.5h

## D5 — Subscriber-Order Contract — 锁定: B 全部使用显式 priority API

**违反点**: 当前依赖 Godot autoload 顺序 → subscription 顺序的隐式契约不稳。

**锁定方案**:
- DayManager 提供 `register_priority_listener(callable, priority: int)`
- DayManager 在 emit signal 前先按 priority 顺序调用 priority callbacks
- letter-data 注册为 priority=0（最高）
- 其他下游也按 priority 注册（默认 priority=100）
- 取消依赖 autoload 顺序

**影响 GDD 节**: Rule 8（替换 autoload-顺序契约为 priority-API 契约）、Interactions 矩阵（每行加 priority 列）、AC 21/22（重写）

**估算工作量**: ~1h

## D6 — Cleanup Batch (14 项 hygiene) — 全部批准

### D6a 子决定 — late_night_pulse 节奏 — 锁定: B 减为 1 pulse + 环境 carry

- 22:00 → 1 个 late_night_pulse 在 23:00（in_game_seconds = 64800 = 22h+1h）
- 之后靠 Lighting + Audio 环境渐变（视觉、音效）从 23:00 → 24:00 持续淡入晚意
- 删除 pulse_count<4 cap

### D6b 子决定 — perf budget — 锁定: B 升为 BLOCKING + 端到端预算

- AC line 895 升为 BLOCKING (从 NTH)
- 端到端预算：phase_changed P95 ≤ 2.0ms / hour_tick P95 ≤ 1.0ms / late_night_pulse / late_night_warning P95 ≤ 0.5ms / lag-spike 多跨界单帧 < 8.3ms（半帧）
- DayManager 自身 P95 ≤ 0.1ms（不含 fan-out）
- Interactions 矩阵每行加 "Max callback cost (ms)" 列

### D6c 子决定 — lag-spike multi-emit — 锁定: B 上最 hour 合并

- F1 / Rule 8: 当单帧 delta × time_scale 跨多个 hour 边界时, 合并为单一 hour_tick(latest_hour) 发射, 跳过中间 hour
- 同理 phase_changed 单帧仅发射一次（最新跨界对）
- 玩家可感知后果: 卡顿后游戏不会出现 LUT 闪动 / Audio 多次 bank 切换

### 其他 14 项纯机械修订 — 全部批准

详见上文 D6 cleanup batch 工作量表（14 行）。
- F4 line 612: 4 处常数错修正
- F3 lines 562-568: 删 night 死分支, [22,30] → [22,24]
- Rule 7: 加 `MIN_SUPPORTED_VERSION = 1`, 修复 Edge Case 665 逻辑反转
- Rule 8 lines 294-297: warning/pulse 在 clamp 前
- Rule 8 lines 302-306: day_started handler 显式列出 F4 var reset
- 方法名 ASCII: `_on_player_depart` / `_on_player_write_journal`
- Godot 4.6 typed signals + 全局 enum class
- TimeCalendarSaveData extends Resource
- Rule 2 #5: window-minimize/focus-lost 行为说明 + AC
- AC 大改: 11 个 missing 加 + 9 个 RESTATE 重写 + AC20 drop + perf-AC promote
- 加同帧 season_ended AC
- 加 Determinism AC
- 加 CI 基准文件 + 20% regression 阈值
- autumn_total_days grep 监控提到现在

**估算总工时**: ~5h（D6 cleanup） + ~8h（D1-D5 pillar redesign）= ~13h, 5-6 个 revision 批次

## 修订批次计划（参照 letter-data B1-B6 节奏）

每批 show diff → 等批准 → 写文件 → 更新 active.md。

### B1 — D1 + D6a end-of-day 重设 (~2h)
- 重写 Rule 5 hard fade → 软上限 + 步行过场
- 改 late_night_pulse 为 1 pulse + 环境 carry
- 删 pulse_count<4 cap
- 改 Edge Case A 643, AC 870-872, UI 824, States Table A

### B2 — D2 + D3 time_scale + post-game (~3.5h)
- Rule 2 默认 time_scale=24
- 加 Settings 滑条说明
- Rule 6 加 residual 分支, Table C 加 residual 行
- AC 885 重写

### B3 — D4 + D5 priority API (~2.5h)
- Rule 8 替换 autoload-顺序契约为 priority-API
- hour_tick 改为 opt-in
- Interactions 矩阵每行加 priority 列
- AC 21/22 重写

### B4 — D6 cleanup hygiene (~3h)
- F4 / F3 / MIN_SUPPORTED_VERSION / Rule 8 帧序 / day_started reset / ASCII methods / typed signals / TimeCalendarSaveData / Rule 2 #5 / autumn_total_days grep / 同帧 season_ended AC / Determinism AC

### B5 — D6b perf budget + AC 重写 (~2h)
- 升级 perf AC 为 BLOCKING + 端到端
- Interactions 矩阵加 "Max callback cost"
- 11 个 missing AC 加
- 9 个 RESTATE 重写 + AC20 drop + lag-spike (D6c) coalescing AC

### 终: /design-review --depth lean
- 验证所有 17 blockers 解决
- 期望 verdict: APPROVED（参照 letter-data 第三轮经历）

# VS1-08: DayManager 骨架 + 时段枚举 + 信号脚手架

| Field | Value |
|---|---|
| Sprint | 1 |
| Priority | nice-to-have |
| Status | in-progress |
| Owner | godot-gdscript-specialist |
| Estimate | 1.0d |
| Blocker | VS1-04（CI 首绿，已解锁） |

## Objective

实现 GDD `time-calendar.md` Rule 1-4 的 DayManager autoload 骨架：
- DayPhase / Season / ListenerPriority enum
- in_game_seconds → hour → phase 派生函数
- phase_changed / hour_tick（priority listener bus）信号骨架
- 4 个 read-only 属性（current_day / in_game_seconds / current_phase / current_season）
- _process(delta) 时钟推进 + phase 边界检测
- register / unregister priority listener API

**不实现**：DayLifecycle 状态机（at_home_morning 等 7 态）、late_night_warning/pulse、
walk_home、day_started/day_ended 信号发射、存档序列化。这些留 Sprint 2+。

## Acceptance Criteria

1. **AC #1**: `src/core/day_manager.gd` 文件存在，`class_name DayManager extends Node`，
   作为 autoload 可被其他脚本引用
2. **AC #2**: DayPhase 枚举含 6 值（NIGHT/MORNING/FORENOON/AFTERNOON/DUSK/LATE_NIGHT），
   Season 枚举含 4 值（AUTUMN/WINTER/SPRING/SUMMER），ListenerPriority 含 3 值
3. **AC #3**: `_derive_hour(in_game_seconds: int) -> int` 和
   `_derive_phase(in_game_seconds: int) -> DayPhase` 纯函数，边界正确：
   - in_game_seconds=0 → hour=6, phase=MORNING
   - in_game_seconds=14400 → hour=10, phase=FORENOON
   - in_game_seconds=43200 → hour=18, phase=DUSK
   - in_game_seconds=86400 → hour=24, phase=LATE_NIGHT
4. **AC #4**: `phase_changed` signal 可被普通 .connect() 订阅；phase 跨界时发射
5. **AC #5**: `register_priority_listener(signal_name, callable, priority)` 和
   `unregister_priority_listener(signal_name, callable)` API 可用
6. **AC #6**: GdUnit4 测试覆盖：≥6 个断言全绿，测试 _derive_hour / _derive_phase 边界
7. **AC #7**: 不实现任何 DayLifecycle 态（不碰 States and Transitions 表 A）

## Test Evidence
- **Type**: Logic
- **Test path**: `tests/unit/core/day_manager_test.gd`
- **Sign-off gate**: BLOCKING

## Files to Create / Modify
- `src/core/day_manager.gd`（新建）
- `tests/unit/core/day_manager_test.gd`（新建）
- 可能需 `src/core/`、`tests/unit/core/` 目录（新建）

## Implementation Notes（from GDD Rule 1-4）
- autoload 名 `DayManager`，脚本路径 `src/core/day_manager.gd`
- 所有公开属性 read-only（只提供 getter，不提供 setter）
- _process(delta) 仅在 _is_day_active=true 时推进 in_game_seconds
- hour_tick 是 priority listener bus（不是 plain signal），plain .connect() 无效
- phase_changed 是普通 Godot signal + 支持 priority listener
- 三层映射：in_game_seconds（仲裁）→ hour（渲染）→ DayPhase（可感知）
- hour 偏移 +6：in_game_seconds=0 → hour=6
- 所有 gameplay 值 data-driven，tuning knobs 用 @export

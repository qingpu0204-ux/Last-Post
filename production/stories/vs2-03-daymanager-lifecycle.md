# VS2-03: B DayManager 生命周期对齐

| Field | Value |
|---|---|
| **Status** | done |
| **Sprint** | Sprint 2 |
| **Priority** | Must Have |
| **Estimate** | 0.5d |
| **Dependencies** | VS1-08 (DayManager 骨架) + VS2-02 (late_night 精修) |
| **Owner** | godot-gdscript-specialist |

## Overview

确认 `src/core/day_manager.gd` 的 `_on_player_depart` 和 `_on_player_write_journal` 已完全对齐 GDD time-calendar.md Rule 3 + Rule 8 帧序契约。
补 GdUnit4 测试覆盖 day_started / day_ended 信号发射 + depart 后状态重置 + write_journal 后 _is_day_active 冻结。

## Acceptance Criteria

| AC | Description | Status |
|---|---|---|
| AC #1 | `_on_player_depart` 后 `day_started(day)` 信号发射 1 次，参数为即将进入的日 ID（current_day + 1） | ✅ |
| AC #2 | `_on_player_depart` 后 `in_game_seconds` 重置为 0，`current_phase` 重置为 MORNING | ✅ |
| AC #3 | `_on_player_write_journal` 后 `day_ended(day)` 信号发射 1 次，参数为当前日 ID | ✅ |
| AC #4 | `_on_player_write_journal` 后 `_is_day_active == false`，`_process()` 不再推进 `in_game_seconds` | ✅ |
| AC #5 | 非最后一天 write_journal 不触发 `season_ended` | ✅ |
| AC #6 | ≥4 GdUnit4 断言全绿 | ✅ |

## Implementation Notes

- **无代码修改** — `day_manager.gd` 的 `_on_player_depart()`（line 153-163）和 `_on_player_write_journal()`（line 165-171）已完全符合 GDD Rule 3 + Rule 8
- GDD Rule 3 对齐：depart 后 in_game_seconds=0 + phase=MORNING ✅；write_journal 后 day_ended 发射 + is_day_active=false ✅
- GDD Rule 8 帧序对齐：先 `_call_priority_listeners` 再 `emit` plain signal ✅（depart: line 162→163；write_journal: line 167→168）
- 本次 scope 为**补测试覆盖确认对齐**，不改实现代码

## Test Evidence

| Metric | Value |
|---|---|
| Test file | `tests/unit/core/day_manager_test.gd` |
| New tests added | 4 (day_started_signal_parameter / day_ended_signal_parameter / write_journal_non_last_day / write_journal_freezes) |
| Total tests | 27 (23 from VS2-02 + 4 new) |
| Engine | Godot 4.6.2-stable build `71f334935`, Windows x64 |
| GdUnit4 | v6.2.0-rc0 |

## Closure Evidence

| 项 | 值 |
|---|---|
| 实现文件 | `src/core/day_manager.gd`（172 行，无修改 — 代码已符合 GDD Rule 3 + Rule 8） |
| 测试文件 | `tests/unit/core/day_manager_test.gd`（追加 4 tests → 27 total） |
| GDD Rule 3 对齐 | depart: in_game_seconds=0 + phase=MORNING ✅；write_journal: is_day_active=false + day_ended emit ✅ |
| GDD Rule 8 帧序 | depart: priority_listeners 先 + signal 后 ✅；write_journal: priority_listeners 先 + signal 后 ✅ |
| Signal 参数 | day_started(day=2) ✅ / day_ended(day=N) ✅ |
| 冻结验证 | write_journal 后 _process(1.0) 不推进 in_game_seconds ✅ |
| AC 覆盖 | AC #1（day_started 参数）✅ / AC #2（depart 重置）✅ / AC #3（day_ended 参数）✅ / AC #4（冻结）✅ / AC #5（非最后一天不发 season_ended）✅ / AC #6（≥4 断言）✅ |
| **测试结果** | **27/27 PASSED ✅ · 0 errors / 0 failures / 0 flaky / 0 skipped / 0 orphans · 192ms** |
| Engine 实测 | Godot 4.6.2-stable build `71f334935`，Windows x64 |
| Reports | `reports/report_23/results.xml` + `reports/report_23/index.html` |
| 实耗 | ~10 min（0.5d 时盒 / 大量节余） |

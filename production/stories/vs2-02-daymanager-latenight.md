# VS2-02: B DayManager late_night 精修

| Field | Value |
|---|---|
| **Status** | done |
| **Sprint** | Sprint 2 |
| **Priority** | Must Have |
| **Estimate** | 1.0d |
| **Dependencies** | VS1-08 (DayManager 骨架) |
| **Owner** | godot-gdscript-specialist |

## Overview

对齐 `src/core/day_manager.gd` 的 `_check_late_night_signals` 使其完全符合 GDD Rule 5 + F4：
warning 仅发一次 per day；pulse 在 late_night_pulse_offset 后单次发射；23:00→24:00 不再发 pulse（ambient carry）。
补 GdUnit4 测试覆盖全部约束。

## Acceptance Criteria

| AC | Description | Status |
|---|---|---|
| AC #1 | `_check_late_night_signals` warning 在 `in_game_seconds >= late_night_warning_threshold` 时恰好发射 1 次（`late_night_warning_emitted` flag 防重） | ✅ |
| AC #2 | pulse 在 `in_game_seconds >= late_night_warning_threshold + late_night_pulse_offset` 时恰好发射 1 次（`late_night_pulse_emitted` flag 防重） | ✅ |
| AC #3 | pulse 发射后（23:00→24:00 期间）不再发额外 pulse（ambient carry） | ✅ |
| AC #4 | `_on_player_depart` 重置 `_late_night_warning_emitted` 和 `_late_night_pulse_emitted` 为 false | ✅ |
| AC #5 | lag spike 单帧跨过 warning + pulse 阈值时两者仍各自恰好 1 次 | ✅ |
| AC #6 | `late_night_warning`/`late_night_pulse` signal 参数正确（elapsed 值） | ✅ |
| AC #7 | ≥4 GdUnit4 断言全绿 | ✅ |

## Implementation Notes

- 代码实现 `_check_late_night_signals`（`day_manager.gd:108-119`）已符合 GDD Rule 5 + F4，**无需代码修改**
- GDD Rule 5 对齐：1 warning/day（line 192）+ 1 pulse/day D6a 锁（line 193）+ 23:00→24:00 ambient carry（line 194）
- F4 公式对照：flag 重置于 day_started（line 376-377）+ 信号参数 elapsed 计算（line 117/118）
- 本次 scope 为**补测试覆盖**，不改实现代码

## Test Evidence

| Metric | Value |
|---|---|
| Test file | `tests/unit/core/day_manager_test.gd` |
| New tests added | 5 (test_late_night_warning_*×2, test_late_night_pulse_*×3) |
| Total tests | 24 (19 from VS1-08 + 5 new) |
| Engine | Godot 4.6.2-stable build `71f334935`, Windows x64 |
| GdUnit4 | v6.2.0-rc0 |

## Closure Evidence

| 项 | 值 |
|---|---|
| 实现文件 | `src/core/day_manager.gd`（171 行，无修改） |
| 测试文件 | `tests/unit/core/day_manager_test.gd`（追加 5 tests → 24 total） |
| AC 覆盖 | AC #1-7 全部 PASS |
| 实耗 | ~15 min（1.0d 时盒 / 大量节余） |

# VS2-09: Save/Load 1 槽最小实现（MVP 骨架）

> **Status**: Done
> **Priority**: nice-to-have
> **Owner**: godot-gdscript-specialist
> **Sprint**: 2
> **Estimate**: 1.0d
> **Actual**: ~50 min（含 2 处 Godot 4.6 + GdUnit4 坑修复）
> **Completed**: 2026-05-22

## Overview

最小可用存档系统：SaveData root（3 sub-Resource slot）+ SaveSystem autoload（save_now + load_latest + 启动期自检）+ 3 个 sub-Resource 骨架。对齐 ADR-0001/0004/0005 的数据形状，但不含 atomic write / backup / quarantine / version-migration。

## Scope Boundary

### IN scope
- SaveData root typed Resource（version + schema_fingerprint + saved_at_iso + 3 slot）
- 3 个 sub-Resource 骨架（LetterDataSaveData / TimeCalendarSaveData / SceneManagerSaveData）
- 每个 sub-Resource 的 serialize() -> XxxSaveData / deserialize(data) 接口
- SaveSystem autoload（save_now / load_latest / has_valid_save / 启动期自检）
- SaveSystem 注册 DayManager day_ended LOWEST=999 priority listener → 自动触发 save_now()
- ResourceSaver.save / ResourceLoader.load 直接写/读 main.res（无 atomic rename）
- schema_fingerprint compute（dev build soft warning，release silent log）
- unit tests（SaveSystem + SaveData + sub-Resource serialize/deserialize）

### OUT of scope（留给后续 story / ADR）
- Atomic write（.tmp + rename）→ ADR-0005 D-1 / D-5
- Backup N=3 rolling → ADR-0005 D-2
- Quarantine rename-not-copy → ADR-0005 D-4
- Version migration / migrator chain → ADR-0004 D-2 / D-4
- Alias 5-step resolution → ADR-0004 D-3
- SaveResult enum 6 值（简化为 bool / enum 2 值）
- DayManager is_residual carry-forward
- Steam Cloud → ADR-0005 D-6 预约

## GDD / ADR References

| Ref | Section | What |
|-----|---------|------|
| save-load.md | Rule 1 | SaveSystem Identity + 启动期自检 |
| save-load.md | Rule 2 | SaveData Root Schema（version / fingerprint / slots） |
| ADR-0001 | D-1 | Tiered serialize budget（概念对齐，MVP 不做 perf gate） |
| ADR-0004 | D-1 | SaveData root shape / STATIC_SLOTS / slot 命名 |
| ADR-0004 | D-5 | Schema fingerprint soft warning |
| ADR-0005 | D-7 | 启动期 4 步自检 |

## Acceptance Criteria

| # | AC | Type |
|---|-----|------|
| AC-1 | SaveData root 有 version / schema_fingerprint / saved_at_iso / 3 个 slot 字段（letter_data / time_calendar / scene_manager） | BLOCKING |
| AC-2 | 3 个 sub-Resource 各自有 CURRENT_VERSION / MIN_SUPPORTED_VERSION const + version @export | BLOCKING |
| AC-3 | 3 个 sub-Resource 各自有 serialize() -> Self 和 deserialize(data) 骨架 | BLOCKING |
| AC-4 | SaveSystem 是 autoload，_ready() 执行启动期自检（创建 user://save/ 目录 + has_valid_save 探测） | BLOCKING |
| AC-5 | SaveSystem.save_now() 调用 3 个 sub-Resource serialize → 装配 SaveData root → ResourceSaver.save 写 main.res | BLOCKING |
| AC-6 | SaveSystem.load_latest() 读 main.res → 检查 version → 调 3 个 sub-Resource deserialize → 返回 bool | BLOCKING |
| AC-7 | SaveSystem.has_valid_save() 仅探测不加载，_ready 后同步可用 | BLOCKING |
| AC-8 | SaveSystem 注册 DayManager day_ended LOWEST=999 → save_now() | BLOCKING |
| AC-9 | SaveData.compute_fingerprint() 算法与 ADR-0004 D-5 一致 | BLOCKING |
| AC-10 | GdUnit4 unit tests ≥ 15 个，全绿 | BLOCKING |

## Test Strategy

| Test Type | Files | Coverage |
|-----------|-------|----------|
| Unit: SaveData | tests/unit/data/save_data_test.gd | AC-1, AC-2, AC-9 |
| Unit: sub-Resource serialize | tests/unit/data/save_data_serialization_test.gd | AC-3 |
| Unit: SaveSystem | tests/unit/core/save_system_test.gd | AC-4~8 |
| Unit: integration | tests/unit/core/save_system_integration_test.gd | AC-5+6 round-trip |

## Implementation Notes

- SaveSystem 注册 DayManager 优先级 LOWEST=999（GDD Rule 3 + ADR-0001 D-2 锁）
- MVP 直接 ResourceSaver.save 到 main.res（无 atomic write），后续 story 升级
- schema_fingerprint 在 dev build 用 push_warning 输出，release build 用 print 安静处理
- LetterData 当前 status 是 var（非 @export），serialize 时需要转为 int 存储
- DayManager serialize 只存 _current_day + in_game_seconds + _current_season（最小状态集）

## Definition of Done

- [x] AC-1 ~ AC-10 全部 PASS
- [x] GdUnit4 全绿（0 errors / 0 failures）
- [x] sprint-status.yaml 状态更新为 done
- [x] active.md 收口证据写入

## Closing Evidence

| 项 | 值 |
|---|---|
| 实现文件 | `src/data/save_data.gd`（66 行）+ `src/data/letter_data_save_data.gd`（70 行）+ `src/data/time_calendar_save_data.gd`（30 行）+ `src/data/scene_manager_save_data.gd`（27 行）+ `src/core/save_system.gd`（210 行） |
| 接口扩展 | `DayManager.restore_state()` + `LetterDataSystem.clear_letters()` |
| 测试文件 | `tests/unit/data/save_data_test.gd`（13 tests）+ `tests/unit/data/save_data_serialization_test.gd`（7 tests）+ `tests/unit/core/save_system_test.gd`（12 tests）= **32 个新 test** |
| **测试结果** | **32/32 PASSED ✅** · 0 errors / 0 failures · 全 unit 套件 **147/147** 全绿 · 30s 464ms |
| Engine | Godot 4.6.2-stable build `71f334935`，Windows x64 |
| Test runner | `Godot_v4.6.2-stable_win64_console.exe --headless -s res://addons/gdUnit4/bin/GdUnitCmdTool.gd --ignoreHeadlessMode -a tests/unit -c` |
| Reports | `reports/report_52/results.xml` + `index.html` |
| 关键技术发现（命中 memory `project_godot46_scene_pitfalls`）| (1) **坑 #2 复发**：测试文件必须 `preload("res://...")` 强制识别 class_name；新写的 3 个测试文件全部缺失 → Parse Error: Could not find type "SaveSystem"。修复后 OK。(2) **新坑**：`GDScript.new()` 在测试上下文中如果该 GDScript 自身用 `@export var x: SomeClassName` 引用了其他 class_name，会因 class_name lookup race 而 instantiate 失败。改用 `@export var x: Resource = null` + preload const 解决。(3) **新坑**：`assert_not_null(x)` 不存在 → 用 `assert_object(x).is_not_null()`（GdUnit4 fluent API）。(4) **新坑**：`ResourceSaver.save` 后 `loaded is SaveData` 判定不可靠（class_name 同问题）→ 改用 `loaded.get_script() == _SaveDataScript`。(5) **新坑**：从 Dictionary 取的 `Array` 无法直接赋值给 `Array[StringName]` typed array → 需要手动 typed copy loop。 |
| Out-of-scope（留给后续 story）| atomic write `.tmp + rename` (ADR-0005 D-1) / N=3 backup rotation (D-2) / quarantine (D-4) / version migrator chain (ADR-0004 D-2/D-4) / alias 5-step resolution (D-3) / SaveResult 6 enum / DayManager is_residual carry-forward / Steam Cloud (D-6) |
| 实耗 | ~50 min（1.0d 时盒 / 大量节余） |

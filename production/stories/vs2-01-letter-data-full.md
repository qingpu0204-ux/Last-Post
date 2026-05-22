# VS2-01: A 信件数据 9 状态扩全

## Metadata

| Field | Value |
|-------|-------|
| **ID** | VS2-01 |
| **Sprint** | 2 |
| **Priority** | must-have |
| **Estimate** | 2.0 days |
| **Owner** | godot-gdscript-specialist |
| **Status** | in_progress |
| **Dependencies** | VS1-05 (LetterData 4 态骨架) |
| **GDD Reference** | `design/gdd/letter-data-system.md` § States and Transitions |
| **ADR Reference** | ADR-0010 (state machine charter) |

## Summary

把 `LetterData` 状态机从 Sprint 1 的 4 状态子集（LOCKED → IN_POSTMAN_BAG → DELIVERED → ARCHIVED）扩全到 GDD 的 9 状态 + 18 条合法转移。状态命名对齐 GDD canonical，无需 rename。

## GDD Requirement

**TR-ID**: Letter Data § States and Transitions（9 行状态表 + 18 行转移表）

**GDD § States and Transitions** 定义 9 个 LetterState + 18 条合法转移。Sprint 1 的 VS1-05 实现了 4 状态线性骨架，本 story 将其扩全。

## Story Type

Logic（状态机 + 公式 — 自动化 unit test 为 blocking gate）

## Acceptance Criteria

### AC #1: 9 状态枚举完整

`src/data/letter_data.gd` 的 `Status` enum 包含全部 9 个值：
`LOCKED` / `AVAILABLE_AT_OFFICE` / `IN_POSTMAN_BAG` / `DELIVERED_UNREAD` / `DELIVERED` / `RETURNED_TO_OFFICE` / `EXPIRED` / `ARCHIVED` / `UNREACHABLE`

**验证**: GdUnit4 断言 `Status.keys().size() >= 9`

### AC #2: 18 条合法转移全覆盖

转移表 `_LEGAL_TRANSITIONS`（Dictionary[Status, Array[Status]]）包含 GDD § States and Transitions 的全部 18 条合法转移。每条合法转移 `transition_to()` 返回 true + signal 正确发射。

**转移清单**（18 条）:
1. LOCKED → AVAILABLE_AT_OFFICE
2. AVAILABLE_AT_OFFICE → IN_POSTMAN_BAG
3. AVAILABLE_AT_OFFICE → EXPIRED
4. IN_POSTMAN_BAG → DELIVERED_UNREAD
5. IN_POSTMAN_BAG → RETURNED_TO_OFFICE
6. IN_POSTMAN_BAG → EXPIRED
7. IN_POSTMAN_BAG → UNREACHABLE
8. DELIVERED_UNREAD → DELIVERED
9. DELIVERED_UNREAD → IN_POSTMAN_BAG
10. DELIVERED_UNREAD → EXPIRED
11. DELIVERED_UNREAD → RETURNED_TO_OFFICE
12. RETURNED_TO_OFFICE → AVAILABLE_AT_OFFICE
13. RETURNED_TO_OFFICE → EXPIRED
14. RETURNED_TO_OFFICE → UNREACHABLE
15. DELIVERED → ARCHIVED
16. EXPIRED → ARCHIVED
17. LOCKED → UNREACHABLE
18. UNREACHABLE → ARCHIVED

### AC #3: 非法转移全部拒绝

任何不在 `_LEGAL_TRANSITIONS` 中的转移请求：
- `transition_to()` 返回 false
- 不触发 `status_changed` signal
- 不修改 `status` 字段

**非法转移类型**:
- 反向转移（如 DELIVERED → IN_POSTMAN_BAG）
- 跳级转移（如 LOCKED → DELIVERED）
- 同状态转移（如 LOCKED → LOCKED）
- 从终态 ARCHIVED 出发的任何转移

### AC #4: signal 每次合法转移触发恰好一次

每次合法转移后 `status_changed(old, new)` 被 emit 恰好一次，参数正确。同状态不 emit。

### AC #5: ARCHIVED 终态

ARCHIVED 是终态——所有从 ARCHIVED 出发的转移请求全部返回 false。

### AC #6: GdUnit4 测试覆盖

`tests/unit/data/letter_data_state_test.gd` 包含：
- ≥18 个 GdUnit4 断言
- 9 状态枚举存在性检查
- 全部 18 条合法转移逐一验证
- 非法转移拒绝 + 无 signal 测试
- ARCHIVED 终态测试
- 同状态 idempotent 测试

### AC #7: 命名对齐 GDD

所有枚举值名称直接对齐 GDD `design/gdd/letter-data-system.md` § States and Transitions 的 canonical 命名（大写蛇形）。Sprint 2+ 扩状态不需要 rename PR。

## Test Strategy

**Test Type**: Logic (automated unit test — BLOCKING gate)
**Test Location**: `tests/unit/data/letter_data_state_test.gd`
**Test Runner**: `godot --headless --path . -s addons/gdUnit4/bin/GdUnitCmdTool.gd`
**Minimum Assertions**: 18

## Implementation Notes

### Data-Driven Transfer Table

转移表从 Sprint 1 的 `_LEGAL_NEXT: Dictionary[Status, Status]`（单后继）升级为 `_LEGAL_TRANSITIONS: Dictionary[Status, Array[Status]]`（多后继）。`transition_to()` 方法改用 `Array.has()` 检查，其余逻辑（signal emit、同状态拒绝）不变。

### Backward Compatibility

VS1-05 的 4 条旧转移（LOCKED→IN_POSTMAN_BAG, IN_POSTMAN_BAG→DELIVERED, DELIVERED→ARCHIVED）全部保留在新转移表中。VS1-05 的 8 个测试中 6 个仍适用（需调整 enum 引用），2 个需更新（同状态不 emit、ARCHIVED 终态——旧测试的转移路径变了）。

### Not In Scope

本 story **不实现**以下内容（属于其他 story）:
- `LetterDataSystem` 多信管理骨架（VS2-08）
- `day_started` / `day_ended` 信号驱动的状态转移（VS2-02/03）
- `LetterEffect` 多态效果系统
- 存档序列化（VS2-09）
- `unreachable_reason` 字段（VS2-08 或后续）

## Evidence

| 项 | 值 |
|---|---|
| 实现文件 | `src/data/letter_data.gd`（54 行） |
| 测试文件 | `tests/unit/data/letter_data_state_test.gd`（377 行，32 test cases） |
| 状态枚举 | 9 态：LOCKED / AVAILABLE_AT_OFFICE / IN_POSTMAN_BAG / DELIVERED_UNREAD / DELIVERED / RETURNED_TO_OFFICE / EXPIRED / ARCHIVED / UNREACHABLE |
| 转移表 | `_LEGAL_TRANSITIONS: Dictionary` — 9 key，18 条合法转移 |
| 测试覆盖 | 18 合法转移逐一验证 + 6 非法转移拒绝 + 2 信号正确性 + ARCHIVED 终态 8 方向全拒 + UNREACHABLE 终态 3 方向全拒 + happy path + round trip |
| 自审修正 | 3 处 enum 引用缺 `LetterData.Status.` 前缀已修复 |
| AC 覆盖 | AC #1（9 enum）✅ / AC #2（18 转移）✅ / AC #3（非法拒绝）✅ / AC #4（signal emit）✅ / AC #5（ARCHIVED 终态）✅ / AC #6（≥18 断言）✅ / AC #7（命名对齐 GDD）✅ |
| **测试结果** | **32/32 PASSED ✅ · 0 errors / 0 failures / 0 flaky · 6s921ms** |
| Engine | Godot 4.6.2-stable build `71f334935`，Windows x64 |
| Test runner | `Godot_v4.6.2-stable_win64_console.exe --headless --ignoreHeadlessMode -s addons/gdUnit4/bin/GdUnitCmdTool.gd` |
| Reports | `reports/report_2/results.xml` + `reports/report_2/index.html` |
| 实耗 | ~30 min（2.0d 时盒 / 大量节余） |

# VS2-08: A LetterDataSystem 骨架

> **Status**: done
> **Priority**: should-have
> **Sprint**: 2
> **Estimate**: 1.0d
> **Owner**: godot-gdscript-specialist
> **Depends on**: VS2-01 (LetterData 9 状态), VS2-03 (DayManager 生命周期)

## Story

作为 **LetterDataSystem 的首次实现**，
I want a 骨架 that manages a collection of LetterData instances, subscribes to DayManager signals, and performs basic L1/L2 evaluations,
so that 下游系统 (Letter Delivery, Route Planning, Inner Monologue) 有一个可调用的信件数据管理入口。

## Context

GDD letter-data-system.md 将 LetterDataSystem 定义为「信件数据系统」——
管理 20-25 封信件的运行时生命周期状态机。
VS2-01 已实现单封信的 9 状态 + 18 转移（LetterData Resource）。
VS2-02/03 已实现 DayManager 的 day_started/day_ended 信号。
本 story 把两层组装在一起：多信集合管理 + DayManager 信号驱动的状态自动转移。

## Acceptance Criteria

### AC #1 — 多信 CRUD
- `add_letter(letter: LetterData)` 添加信件到集合
- `get_letter(id: StringName) -> LetterData` 按 id 查询
- `get_all_letters() -> Array[LetterData]` 返回全部信件
- 重复 id 添加拒绝（返回 false，不覆盖）

### AC #2 — 按状态筛选
- `get_letters_by_status(status: LetterData.Status) -> Array[LetterData]` 返回指定状态的全部信件

### AC #3 — DayManager 订阅
- LetterDataSystem 连接 DayManager 的 `day_started` 和 `day_ended` 信号
- `day_started` → 执行 L1（可领判定）：对所有 LOCKED 信件求 is_available
- `day_ended` → 执行 L2（过期判定）：对 eligible 状态信件求 should_expire
- `day_ended` → 对仍在 IN_POSTMAN_BAG 的信件执行 RETURNED_TO_OFFICE 转移

### AC #4 — L1: day_started 触发解锁
- 给定 letter state=LOCKED, available_day=5, 无 requires_letter_ids
- day_started(5) 后 letter state → AVAILABLE_AT_OFFICE
- 给定 letter state=LOCKED, available_day=5, requires=["letter_A"]
- letter_A state=LOCKED（未送达）→ day_started(5) 后 letter 仍 LOCKED

### AC #5 — L2: day_ended 触发过期
- 给定 letter state=IN_POSTMAN_BAG, expires_day=10
- day_ended(11) 后 letter state → EXPIRED
- expires_day=-1（永不过期）→ 不触发过期

### AC #6 — 信号触发
- L1 解锁产生 letter_state_changed 信号
- L2 过期产生 letter_state_changed 信号
- 回退 IN_POSTMAN_BAG → RETURNED_TO_OFFICE 产生 signal

### AC #7 — 测试
- ≥8 GdUnit4 断言全绿
- 覆盖：多信 CRUD + 按状态筛选 + L1 解锁 + L1 前置不满足 + L2 过期 + L2 不过期 + 回退 + 信号

## Scope

本 story 是 **骨架**（skeleton），不是 GDD 全功能实现：
- ✅ 多信 CRUD + 按状态筛选
- ✅ DayManager 信号订阅 + L1/L2 基本求值
- ✅ IN_POSTMAN_BAG → RETURNED_TO_OFFICE 日末回退
- ❌ LetterEffect 执行（LetterEffect 多态 — 留后续 story）
- ❌ Save/Load 序列化（VS2-09）
- ❌ blocks_letter_ids / on_prereq_missed_effects（链路逻辑 — 留后续）
- ❌ recipient_left → UNREACHABLE（依赖 ResidentProfile — 留后续）
- ❌ 秋末归档 carve-out（依赖 season 系统 — 留后续）

## Technical Notes

- LetterDataSystem extends Node，设计为 autoload 或由 SceneManager 管理的节点
- 订阅 DayManager 信号时需在 _ready() 中获取 DayManager 引用
- L1/L2 求值逻辑直接内联在 signal callback 中（骨架阶段不过度抽象）
- LetterData.gd 已有 transition_to() 方法，LetterDataSystem 通过它驱动转移
- 测试中 mock DayManager：直接调用 _on_player_depart / _on_player_write_journal 触发信号

## 收口证据（2026-05-20）

| 项 | 值 |
|---|---|
| 实现文件 | `src/data/letter_data_system.gd`（182 行） |
| LetterData 字段补充 | `available_day` / `expires_day` / `requires_letter_ids`（letter_data.gd 新增 3 个 @export） |
| 测试文件 | `tests/unit/data/letter_data_system_test.gd`（247 行，22 test cases） |
| 信号 | `letter_state_changed`（主信号转发） + `letter_available` / `letter_expired_signal` / `letter_returned`（便利派生） |
| API | `add_letter` / `get_letter` / `get_all_letters` / `get_letters_by_status` / `letter_count` / `set_day_manager` |
| L1 求值 | day_started → 对 LOCKED 信件求 `is_available`（current_day ≥ available_day + 前置满足）→ 转 AVAILABLE_AT_OFFICE |
| L2 求值 | day_ended → 对 eligible 状态信件求 `should_expire`（expires_day != -1 + day > expires_day）→ 转 EXPIRED |
| 日末回退 | day_ended → IN_POSTMAN_BAG → RETURNED_TO_OFFICE 自动转移 |
| 关键修正 | (1) `NodePath ""` 语法错误 → 改 `is_empty()`；(2) 测试中 LOCKED→IN_POSTMAN_BAG 非法转移 → 改走合法路径 LOCKED→AVAILABLE→BAG；(3) `_advance_to_day` 触发 day_ended/day_started 副作用，部分测试需调整断言 |
| AC 覆盖 | AC #1（CRUD：add/get/get_all + 重复拒绝）✅ / AC #2（按状态筛选）✅ / AC #3（DayManager 信号订阅）✅ / AC #4（L1 解锁 + 边界）✅ / AC #5（L2 过期 + 永不过期）✅ / AC #6（4 信号触发验证）✅ / AC #7（22 GdUnit4 断言全绿） |
| **测试结果** | **22/22 PASSED ✅ · 0 errors / 0 failures / 0 flaky / 0 skipped / 0 orphans · 4s 796ms** |
| Engine | Godot 4.6.2-stable build `71f334935`，Windows x64 |
| Reports | `reports/report_34/results.xml` + `reports/report_34/index.html` |
| 实耗 | ~50 min（1.0d 时盒 / 8h，节余 7h；调试 3 处坑：preload→load / 语法 / 状态机非法转移） |
| Out-of-scope（确认未做） | LetterEffect 多态执行 / Save/Load / blocks_letter_ids / on_prereq_missed_effects / recipient_left → UNREACHABLE / 秋末归档 carve-out |

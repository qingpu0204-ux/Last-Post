# VS1-05 — A 信件数据状态机骨架 + GdUnit4 测试

| Field | Value |
|---|---|
| Type | Logic |
| Priority | Must Have |
| Estimate | 1.5 工作日 |
| Status | done ✅ 2026-05-20 |
| Owner | godot-gdscript-specialist |
| Sprint | 1 |
| Dependencies | VS1-04（CI 先绿） |

## GDD / ADR References
- `design/gdd/letter-data-system.md`（已 Approved；§3 Detailed Rules 状态机定义）
- `.claude/docs/coding-standards.md` § Testing Standards / 命名规范

## 上下文 / Why
A 组（信件数据脊梁）是所有 VS 系统组的依赖底座 —— D（路线）/ F（递信）/ G（独白纪念）都消费 LetterData。Sprint 1 先打"1 封信完整状态机 + 测试"骨架，Sprint 2+ 再扩 3 信全量。

## Acceptance Criteria
1. 创建 `src/data/letter_data.gd`：
   - `class_name LetterData extends Resource`
   - 状态枚举 `enum Status { CREATED, IN_TRANSIT, DELIVERED, ARCHIVED }`
   - 必要字段（id / content / status / 其他依 GDD §2 schema）
   - 状态迁移方法 `transition_to(new_status)` — 合法迁移返回 true，非法返回 false
   - signal `status_changed(old, new)`
2. 实例化新 LetterData → 初始 status = CREATED
3. 状态迁移 CREATED → IN_TRANSIT → DELIVERED → ARCHIVED 全部合法且按顺序
4. 非法迁移被拒：
   - ARCHIVED → CREATED（应返回 false，不触发 signal）
   - 跳级 CREATED → DELIVERED（按 GDD 规定 — 若 GDD 允许则不算非法）
5. 合法迁移触发 `status_changed` signal exactly 1 次（参数 old / new 正确）
6. 重复 set 同状态不触发 signal
7. 创建 `tests/unit/data/letter_data_state_test.gd`，≥4 个 GdUnit4 断言全绿，覆盖 CREATED → ARCHIVED 路径

## Test Evidence
- **Type**: Logic
- **Test path**: `tests/unit/data/letter_data_state_test.gd`
- **Sign-off gate**: BLOCKING — 测试不绿不能 mark done
- **Coverage target**: 状态迁移 100%（4 状态 × 转移分支）

## Implementation Notes
- 命名规范：snake_case（letter_data.gd / status_changed signal / 过去时）
- 静态类型必填（`var status: Status` 不要 `var status`）
- 所有 gameplay 值 data-driven —— letter content 不要硬编码进 .gd，从 .tres 资源读
- 依赖 VS1-04 CI 先绿；若 CI 阻塞，本地 `godot --headless` 验证 + 标 follow-up
- 注意 Godot 4.4+ FileAccess 返回类型变化（VERSION.md MEDIUM 风险）— 若用到 file I/O 先看 4.4 migration doc

## Files to Create / Modify
- `src/data/letter_data.gd`（新建）
- `tests/unit/data/letter_data_state_test.gd`（新建）
- 可能需 `src/data/`、`tests/unit/data/` 目录（新建）

## Edge Cases to Cover
- null / empty content 信件的 schema 校验（GDD §5 Edge Cases）
- 重复触发同一状态迁移（idempotent — 不报错但不广播 signal）
- ARCHIVED 状态后任何写操作（status 应保持 ARCHIVED）

# VS1-03 — ADR-0013 AccessKit verification spike

| Field | Value |
|---|---|
| Type | Integration |
| Priority | Must Have |
| Estimate | 1.0 工作日（8h spike） |
| Status | done ✅ 2026-05-20 |
| Owner | godot-specialist |
| Sprint | 1 |
| Dependencies | — |

## GDD / ADR References
- ADR-0013（accessibility 架构 — 含 BLOCKING verification #4）
- `design/accessibility-requirements.md`
- `docs/engine-reference/godot/VERSION.md`（4.5 引入 AccessKit；LLM cutoff 之后）

## 上下文 / Why
ADR-0013 在 Pre-Production gate 时被标 BLOCKING — Godot 4.6 AccessKit API 在 LLM 训练截止后引入，假设可能与实际不符。Sprint 1 必须实测，否则后续 a11y 工作建在沙地上。

## Acceptance Criteria
1. 建立 `prototypes/accesskit-spike/` 测试场景，含 ≥1 Control 节点（Button / Label / LineEdit）
2. 设置 `Control.accessibility_name` 实测 setter/getter 在 Godot 4.6 真实可写
3. 枚举 `DisplayServer.AccessibilityRole.ROLE_*` 至少 BUTTON / LABEL / TEXT_FIELD 3 项实际可用值
4. 用 Windows Narrator（或等价屏幕阅读器）实测 1 个 Control 节点能读出 accessibility_name
5. 写 spike report `docs/spikes/accesskit-godot-4.6.md`，含：
   - API 实际签名（与 ADR-0013 假设对比）
   - 可用 enum 值列表
   - 已知 bug / 限制 / Caveats
   - Verdict: ADR-0013 假设 VERIFIED / NEEDS_AMENDMENT / INVALID
6. 更新 ADR-0013 verification status：BLOCKING → VERIFIED（或触发 ADR amendment 流程）

## Test Evidence
- **Type**: Integration（引擎 API 验证）
- **Evidence path**: `docs/spikes/accesskit-godot-4.6.md` + `prototypes/accesskit-spike/` 工程
- **Sign-off gate**: BLOCKING — spike report verdict 必须明确

## Implementation Notes
- 优先查 4.4→4.5 + 4.5→4.6 migration docs（VERSION.md 列了链接）—— AccessKit 主要在 4.5 引入
- LLM 训练截止 May 2025，假设 Godot 4.6 API 模型不知道 — 不要凭印象写代码，开 Godot 编辑器看实际 autocomplete 和 API doc
- 8h 时盒严格执行：超时立即收尾，把已知信息写入 report，未验证项标 UNKNOWN

## Files to Create / Modify
- `prototypes/accesskit-spike/` 新建测试场景
- `docs/spikes/accesskit-godot-4.6.md`（新建）
- 可能需更新 `docs/architecture/ADR-0013-*.md`（verification status）

## Risk Mitigation
若 verdict = INVALID：
1. ADR-0013 触发 amendment（technical-director 主导）
2. 评估备选方案（Godot 内置 a11y / 自研 / 推迟到 production）
3. 不阻塞 Sprint 1 其他 story —— 但需在 Sprint 2 计划前消化

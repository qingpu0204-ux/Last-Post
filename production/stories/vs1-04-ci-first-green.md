# VS1-04 — CI 首次绿（gdUnit4-action）

| Field | Value |
|---|---|
| Type | Integration |
| Priority | Must Have |
| Estimate | 0.5 工作日 |
| Status | ready-for-dev |
| Owner | godot-gdscript-specialist |
| Sprint | 1 |
| Dependencies | — |
| Blocks | VS1-05, VS1-08 |

## GDD / ADR References
- **GDD**: N/A — CI 基础设施 story，无 gameplay GDD 适用
- **ADR**: N/A — CI runner 通路验证，无架构决策依赖（相邻参考：ADR-0007 editor validation + CI lint）
- `.claude/docs/coding-standards.md` § Testing Standards / CI/CD Rules
- `.claude/docs/technical-preferences.md` § Testing（GdUnit4 + MikeSchulze/gdUnit4-action@v1）

## 上下文 / Why
Sprint 1 后续 Logic story（VS1-05、VS1-08）依赖 CI 真能跑通才能验证测试。本 story 是基础设施 unblock，越早做越好。已经有 `tests/unit/smoke_test.gd` 和 `.github/workflows/tests.yml`，本 story 只验证它们在 GitHub Actions 真 runner 上跑通。

## Acceptance Criteria
1. 把现有改动 push 到 main 分支触发 workflow
2. `MikeSchulze/gdUnit4-action@v1` 自动触发，使用 Godot 4.6
3. 3 个 smoke 断言（test_arithmetic / test_string / test_array）全绿，不 skip
4. Exit code 0 + 测试报告 artifact 上传成功且可下载
5. workflow 总时长 < 5 min（防 runner 异常长）
6. 在 README.md 或 `production/session-state/active.md` 嵌入 green badge markdown
7. 记录 workflow run URL 到 `production/session-state/active.md`

## Test Evidence
- **Type**: Integration（CI pipeline）
- **Evidence**: GitHub Actions run URL + green badge
- **Sign-off gate**: BLOCKING — CI 不绿不能 mark done

## Implementation Notes
- 失败回退方案：本地跑 `godot --headless --script tests/gdunit4_runner.gd` 全绿即 mark "本地 PASS / CI 修复进 Sprint 2"
- 已知风险：gdUnit4-action 兼容 Godot 4.6 状态需 push 后才知（Probability: Low）
- 不要为修 CI 引入额外依赖或复杂 workflow —— 失败先回退、留档、Sprint 2 再修

## Files to Create / Modify
- 现有 `tests/unit/smoke_test.gd`（不改）
- 现有 `.github/workflows/tests.yml`（不改，除非 push 后报错）
- `production/session-state/active.md`（追加 CI run URL + badge）
- `README.md`（追加 CI badge — 若已有 README）

## Risk Mitigation
若 CI 失败：
1. 看 workflow log 定位是 gdUnit4-action 版本 / Godot 版本 / 路径 / 权限
2. 30min 内能修就修；不能修则回退本地验证 + 标 follow-up
3. 不阻塞 VS1-01、02、03（独立路径）；阻塞 VS1-05、08 —— 让它们改用本地验证临时通过

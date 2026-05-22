# Sprint 1 Retrospective（简版 · 补做）

Period: 2026-05-19 — 2026-05-20（计划 10 个工作日 / 2026-05-20 → 2026-06-02）
Generated: 2026-05-22（事后补做，约 2 天后）

> ⚠️ 流程缺口提示：本 retro 在 Sprint 1 结束 2 天后才补做，是 process gap。
> 起自 Sprint 2 retro 复盘时发现 `production/retrospectives/` 与
> `production/sprints/sprint-1-retrospective.md` 均缺，无法对照前轮 action 跟进。
> Sprint 3 起每个 sprint 收尾必跑 `/retrospective sprint-N`。

## Metrics

| 指标 | 计划 | 实际 | Delta |
|---|---|---|---|
| Tasks | 8 (5 must + 2 should + 1 nice) | 8 done | 0 |
| Completion Rate | — | **100%** | — |
| 估算 effort (days) | 11.0 | ~6–8h 实耗（约 1d） | **−10d (~91% 节余)** |
| Bugs Found | — | 0 | — |
| Bugs Fixed | — | 0 | — |
| Unplanned Tasks | — | 0 | — |
| Sprint 1 期 Commits（main 分支） | — | 5（b8a35a9 init / 8e490a3 ci / ff8fa6a VS1-04 / 141916e VS1-03 / c958aeb VS1-01/03/04 收尾） | — |
| 跨度（日历日） | 14d | **2d** | −12d |

## What Went Well

- **VS Top 2 Risk 全部消除**：VS1-01 独白样稿 PASS（CD 书面 sign-off "幻想可交付"）+ VS1-02 暖光 spike PASS（3 个材质 demo + AD 书面铁律判断）—— Sprint 1 的两个核心风险目标（独白可写性 / 暖光可达成性）都拿到了书面证据。
- **VS1-03 AccessKit spike 抓出 ADR-0013 D-4 结构性错误**：意外发现 `Control.accessibility_role` 不存在（role 由子类 C++ 层硬编码上报），任何 `set("accessibility_role", ...)` 静默 no-op。spike 不仅验证假设，还发现了 ADR 的 16 处错误（旧错名 `accessible_*` 全清），ADR-0013 由 BLOCKING → VERIFIED + AMENDED。属于 spike 的真正价值。
- **CI 首次 push 成功**（VS1-04）：MikeSchulze/gdUnit4-action@v1 在 GitHub Actions 跑通；46 秒 < 5min 预算。第一次 run 因 default token 缺 `checks:write` 权限失败，立刻 patch `permissions:` block 后通过 —— 没进入 Sprint 2。
- **`E:/yx/` 路线规划原型 learnings 迁回**（VS1-06）：原假设"路线规划机制本身就是有趣的"在原型阶段证伪，迁回为 "Path Curation — 路径上的微叙事 + 一日变化"。这个 learning 直接重塑 Sprint 2 VS2-05 的设计方向，避免了在错误前提上继续投入。

## What Went Poorly

- **估算严重高估**：8 个 story 估算 11d，实耗约 1d，**高估 ~10 倍**。具体已记录的：VS1-03 8h 时盒/2h 实耗，VS1-06 4h/0.5h，VS1-08 8h/1h。问题是按"传统独立开发者"基线估，没考虑 solo + Claude Code 的实际速度。
- **VS1-04 CI 首跑权限错**（漏配 `permissions:` block）：第一次 push fail，第二次（commit `8e490a3`）修好。属于"知识盲点"型失误，可在 setup-engine 模板里预防。
- **Sprint 1 retro 没在收尾时做**：流程脱节直接导致 Sprint 2 retro 时缺前轮 action 跟进基线。

## Action Items（事后补提）

| # | Action | Owner | Priority | Status |
|---|---|---|---|---|
| 1 | sprint capacity 估算重校准（解决 ~10× 高估问题）| 用户 | High | 转入 Sprint 2 retro 主 action |
| 2 | 每 sprint 收尾必跑 `/retrospective sprint-N` | 用户 | High | Sprint 3 起执行 |
| 3 | GitHub Actions workflow 模板补 `permissions:` block | godot-specialist | Med | Sprint 1 已修；不复发 |
| 4 | active.md 17 条 follow-up（含 ADR-0014 Steam Deck profiling / LightingProfile Resource / engine-reference 增补 / 拾的抽屉 prop 系统等）按 owner 拆票 | producer | Med | 部分已进 Sprint 2（VS2-04 / VS2-10）；其余进 Sprint 3 backlog |

## Velocity Baseline（首个数据点）

| Sprint | Planned (d) | Completed (d) | 实耗 (d) | Rate |
|---|---|---|---|---|
| 1 (current) | 11.0 | 8/8 stories | ~1.0 | **100% complete · 实耗 9% 估算** |

## Summary

Sprint 1 是个目标极清晰的 risk-burn-down sprint，VS Top 2 风险（G 独白 / E 暖光）双书面 sign-off 通过，CI 拉通，AccessKit ADR 校正。**最重要的一个改进：估算与实耗差 10×，必须重校准；retro 必须当 sprint 收尾流程做。**

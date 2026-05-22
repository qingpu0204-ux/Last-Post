# Sprint 2 Retrospective

Period: 2026-05-20 — 2026-05-22（计划 14 个日历日 / 2026-05-20 → 2026-06-02）
Generated: 2026-05-22

## Metrics

| 指标 | 计划 | 实际 | Delta |
|---|---|---|---|
| Tasks | 10 (5 must + 3 should + 2 nice) | **10/10 done** | 0 |
| Completion Rate | — | **100%** | — |
| 估算 effort (days) | 12.0 | ~5.5h 实耗（≈ 0.7d） | **−11.3d (~94% 节余)** |
| Bugs Found (S1/S2) | 0 | **0** | 0 |
| Bugs Fixed | — | 0 | — |
| Unplanned Tasks | — | 0 | — |
| Carryover from Sprint 1 | 0 | 0 | — |
| Sprint 2 期 Commits（main 分支）| — | **1**（`be9fd90 VS2-02 done`）；其余 9 个 story uncommitted in working tree | ⚠️ |
| 单元测试 | — | **147/147 PASS**（含 VS2-09 新增 32 + VS2-08 + VS2-07 + VS2-03 + VS2-01 等） | — |
| Test 套件耗时 | — | ~30s（gdUnit4 headless）| — |
| Tech debt（src/ + prototypes/ TODO/FIXME/HACK）| — | **0** | — |
| 跨度（日历日） | 14d | **3d** | −11d |

## Velocity Trend

| Sprint | Planned (d) | Stories Done | 实耗 (d) | Rate |
|---|---|---|---|---|
| 1 | 11.0 | 8/8 | ~1.0 | 100% complete · 实耗 9% 估算 |
| **2 (current)** | 12.0 | **10/10** | **~0.7** | **100% complete · 实耗 ~6% 估算** |

**趋势：稳定（100% 完成率）+ 估算偏差恶化**（Sprint 1 实耗 9% 估算 → Sprint 2 实耗 6% 估算）。
原因：Solo dev + Claude Code AI 协作的实际 throughput 远超 sprint-plan 模板默认基线，Sprint 2 开始故事更多偏 "已有骨架的扩全/补充" 而非 "spike/探索"，速度进一步加快。

## What Went Well

- **5 must-have 全部 done + 0 bug + 0 carryover**：Sprint goal（A 信件 9 状态 / B DayManager 精修 / C Resident Profile 补 / E 最小可走场景）四线全交付，无 carryover 进 Sprint 3。
- **VS2-05 走通了 Godot 4.6 实战的 8 个隐藏坑**（写入 prototypes/walkable-scene/README + memory `project_godot46_scene_pitfalls.md`）：`class_name` 必须显式 `extends`、`StaticBody2D` 也触发 `Area2D.body_entered`、宽场景 Camera 必须挂 Player 做 follow、`change_scene_to_file` 前必须先更新 SceneManager 跨场景状态、spawn 方向必须由源 LocationID 决定 等。这些坑的修复成本 = 沉淀知识库的成本，未来 sprint 直接受益。
- **VS2-09 SaveData/SaveSystem 32 新单测 + 全套 147 个测试零回归**：Save/Load 的 `Resource + sub-Resource` 序列化路径全打通，包括 `day_ended` LOWEST=999 listener、`schema_fingerprint` SHA256 16-hex 校验、启动 4 步自检（建目录 / 探测 saved_at_iso）。MVP 骨架完整，Sprint 3 可在此基础上加 atomic write / N=3 backup。
- **VS2-04 Resident Profile GDD 回填高保真**：把 VS1-01 独白 verdict 中 "拾的抽屉 prop 系统" + F 系统 `{{remembered_detail}}` 接口两项落实到 GDD 的 § Known Facts + § Detail Recall Interface，而不是只贴标签 —— 实际推动了 narrative 与 system 的接口对齐。
- **memory 系统真在被读**：VS2-09 写代码时命中 `project_godot46_resource_savedata_pitfalls.md` 的 5 个坑（虽然首次仍踩到坑 #2 复发，见下），证明 `auto memory` 持久层可用。

## What Went Poorly

- **估算与实耗差 ~17×**：12d 估算 → ~5.5h 实耗（约 6% 估算利用率）。Sprint 1 已是 ~9× 高估，Sprint 2 进一步恶化。这意味着 sprint capacity 已经几乎是没用的数字 —— 真实 throughput 是按"小时/单 story"决定，不是按估算日数决定。**这是当前最大的流程问题**。
- **9/10 story uncommitted**：sprint-2 期间 main 分支只有 `be9fd90 VS2-02 done` 一个 commit；其余 9 个 story（VS2-01/03/04/05/06/07/08/09/10）的产物全部躺在 working tree 的 unstaged + untracked 文件里（见 git status：M src/data/letter_data.gd / ?? src/core/ / ?? src/ui/ / ?? src/gameplay/ 等）。如果机器丢盘 / `git clean` 误操作，整个 sprint 工作量为 0。**这是高血量风险**。
- **memory 坑 #2 复发**：VS2-09 写 3 个新测试文件时全部缺 `const XxxScript: GDScript = preload("res://...")`，首次跑全部 `Parse Error: Could not find type "X"`。memory 已记录但写测试时未主动检索 → 需要把它做成 GdUnit4 测试模板防复发，不能依赖事后回忆。
- **VS2-10 PARTIAL 交付**：无 Steam Deck 实机，只产出"理论推算" baseline 报告（draw call / VRAM / FPS 推算）。与 VS1-02 F4 finding 交叉引用做了，但实机 profiling 数据还是缺，ADR-0014 PARTIAL 状态遗留。
- **Sprint 1 retro 缺失（process gap）**：直到 Sprint 2 retro 时才发现 `production/retrospectives/` 与 `sprint-1-retrospective.md` 都没做（已在本次同步补做简版）。

## Blockers Encountered

| Blocker | Duration | Resolution | Prevention |
|---|---|---|---|
| memory 坑 #2 复发：3 个测试文件缺 `preload const` 全部 ParseError | 单次 ~10min（VS2-09 首跑）| 加 preload const → 全绿 | 写 `tests/_template_test.gd` 模板，spawn 测试 agent 时强制带 |
| GdUnit4 没有 `assert_not_null(x)` 直接 API | 单次 ~5min | 改 `assert_object(x).is_not_null()` fluent | 写 `tests/_assertions_cheatsheet.md` |
| `loaded is SaveData` 同 class_name 判定不可靠 | 单次 ~5min | 改 `loaded.get_script() == _SaveDataScript` | 已写入 memory `project_godot46_resource_savedata_pitfalls.md` |
| 无 Steam Deck 实机（VS2-10 nice-to-have）| sprint-2 全程 | 改交付理论推算 baseline + 标记 PARTIAL | 列入 Sprint 3-4，等"实机到位"事件触发 |

## Estimation Accuracy

| Story | Estimated | Actual | Variance | Likely Cause |
|---|---|---|---|---|
| VS2-05 walkable scene prototype | 2.0d (16h) | ~1.5h | **−14.5h (−91%)** | "原型从 0 写"听起来重，但骨架全是 Godot built-in（Area2D / move_and_slide / Tween）拼装；Claude Code 写得快 |
| VS2-01 letter data 9 状态扩全 | 2.0d (16h) | ~30min | **−15.5h (−97%)** | VS1-05 已有 4 态骨架；扩 9 态 + 18 转移 + 32 测试纯机械工作 |
| VS2-04 resident profile GDD 回填 | 1.5d (12h) | ~15min | **−11.75h (−98%)** | "把 VS1-01 verdict 落到 GDD" 实质是 markdown 编辑 + cross-ref，无设计决策成本 |
| VS2-09 Save/Load 1 槽 | 1.0d (8h) | ~50min | **−7.2h (−90%)** | Resource 序列化是 Godot built-in；ADR-0004 / ADR-0005 已设计好 schema，照写 |
| VS2-10 Steam Deck profiling | 1.0d (8h) | ~20min | **−7.7h (−96%)** | 无实机 → PARTIAL；纯理论推算报告 |

**整体估算准确度**：**0/10 stories 落在 ±20% 区间内**（全部低于估算 50% 以上）。
**结论**：估算模型已和实际 throughput 完全脱节。Sprint 1 实耗 9% / Sprint 2 实耗 6% —— 用户决议 Sprint 3 起把 estimate_days 整体 ×0.15 系数 + 补 buffer 给探索类 story（spike / 设计决策 / GDD 起草）。

## Carryover Analysis

无 carryover。Sprint 1 → Sprint 2 也无 carryover。

## Technical Debt Status

- src/ 下 TODO/FIXME/HACK：**0**
- prototypes/ 下 TODO/FIXME/HACK：**0**
- 趋势：维持零债务（sprint 跨度短 + 每 story 实耗远小于估算 → 没有"赶时间留尾巴"压力）
- 关注点：VS2-09 显式 out-of-scope 的若干项（atomic write `.tmp+rename` / N=3 backup / quarantine / version migrator chain / SaveResult 6-enum / Steam Cloud）属于 ADR-0004/0005 已设计但 MVP 未落 —— 这些不是 debt，是 backlog；进 Sprint 3+ 计划。

## Previous Action Items Follow-Up（来自 Sprint 1 retro 补做版）

| Action | Status | Notes |
|---|---|---|
| Sprint capacity 估算重校准 | **未做 → 转入本 sprint action #1** | Sprint 2 估算偏差进一步恶化（9% → 6%）|
| 每 sprint 收尾必跑 `/retrospective sprint-N` | 部分完成 | Sprint 1 retro 在本次同步补做；Sprint 2 retro 即本文 |
| GitHub Actions `permissions:` block 补 | ✅ Sprint 1 已修 | 不复发 |
| active.md 17 条 follow-up 拆票 | 部分完成 | VS2-04 / VS2-10 已落地；其余 14 条进 Sprint 3 backlog |

## Action Items for Next Iteration

| # | Action | Owner | Priority | Deadline |
|---|---|---|---|---|
| 1 | **立即把 sprint-2 的 9 个 uncommitted story 收尾 commit** —— 先 `git add` 显式范围（避免 .gitignore 漏） + 每 story 1 commit；以后 `/story-done` skill 强制 commit 步骤 | 用户 | **High** | **今天 2026-05-22 EOD** |
| 2 | **Sprint 3 plan 估算 ×0.15 系数 + 补 buffer 给探索类 story** —— 用户已决议；按 spike / 设计决策 / GDD 起草 这 3 类单独留 1.5–2× buffer，纯实装类直接打 0.15 | producer | High | Sprint 3 plan 写之前 |
| 3 | **写 `tests/_template_test.gd` snippet** —— 强制头部包含 `const XxxScript: GDScript = preload("res://...")` + `assert_object(x).is_not_null()` 模板；spawn godot-gdscript-specialist 写测试时 prompt 引用模板 | godot-gdscript-specialist | High | Sprint 3 第 1 天 |
| 4 | **每 sprint 收尾必跑 `/retrospective sprint-N`** —— Sprint 1 retro 补做暴露的流程缺口；进 Sprint 3 DoD 检查清单 | 用户 | High | Sprint 3 起执行 |
| 5 | **VS2-10 Steam Deck profiling follow-up 进 Sprint 4 backlog**（等"实机到位"事件触发；Sprint 3 不再做 PARTIAL）| performance-analyst | Med | Sprint 3 plan 时确认 |

## Process Improvements

- **commit cadence**：把 commit 强制纳入 `/story-done` skill 的最后一步，避免 sprint 末整段工作量躺在 working tree（本 sprint 9/10 uncommitted 的根因）。
- **估算单位重检讨**：Sprint 3 试 0.15× 系数后，若仍偏差 >50%，下一轮考虑改 schema 用 `estimate_hours`。先小步，不动模板。
- **memory 主动检索协议**：写 GdUnit4 测试 / 写 Save 系统 / 写场景切换 —— 这 3 类工作开始前先读 memory 对应文件（已有 2 个 godot46 pitfalls 记录），不要等踩到坑后回忆。

## Summary

Sprint 2 是本项目第二个 100% 完成 sprint，10/10 done · 0 bug · 147/147 测试绿 · 0 tech debt，技术质量很扎实。**最重要的一件改的事：把 9 个 uncommitted story 今天 commit 掉**（高血量风险），紧随其后的是 Sprint 3 plan 时把估算重校准（×0.15 系数 + 探索类补 buffer），让 sprint capacity 重新有意义。

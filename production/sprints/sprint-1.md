# Sprint 1 -- 2026-05-20 to 2026-06-02（10 工作日）

## Sprint Goal
在 2 周内**消除 VS Top 2 风险**（G 独白模板可行性 + E 暖光 shader 实测达铁律），同时把 A 信件数据脊梁打到 ≥1 完整状态机 + CI 首次绿，为后续 7 组并行实现解锁基础。

## Capacity
- Total days: 10（solo + Claude Code AI，M-F × 2）
- Buffer (20%): 2 days
- Available: 8 days

## Tasks

### Must Have (Critical Path) — 8.0 天
| ID | Task | Agent/Owner | Est. Days | Dependencies | Acceptance Criteria |
|----|------|-------------|-----------|--------------|---------------------|
| VS1-01 | **G 独白样稿验证** — 写 5 段独白模板样稿（递信后 ×3 + 归家 ×2），含路径变体差异化措辞 | writer + narrative-director | 3.0 | — | 5 段样稿写入 `design/narrative/monologue-samples-s1.md`；creative-director sign-off "幻想可交付 / 不可交付"；不通过则砍至 2 段+模板 |
| VS1-02 | **E 暖光 shader spike** — 在 Godot 4.6 Forward+ 实测暖光着色（窗 / 路灯 / 家内灯各 1 个材质 demo） | godot-shader-specialist + art-director | 2.0 | — | `prototypes/warm-glow-spike/` 出 3 个材质 demo + screenshot；art-director 对铁律"暖到位 / 偏冷需迭代"出书面判断 |
| VS1-03 | **ADR-0013 AccessKit verification spike** — Godot 4.6 编辑器内验证 `Control.accessibility_name` + `DisplayServer.AccessibilityRole.ROLE_*` enum 实际可用路径 | godot-specialist | 1.0 | — | 测试场景 + 8h spike report 写入 `docs/spikes/accesskit-godot-4.6.md`；ADR-0013 verification status 由 BLOCKING → VERIFIED 或回滚至备选方案 |
| VS1-04 | **CI 首次绿** — push `smoke_test.gd` 到 main，验证 `MikeSchulze/gdUnit4-action@v1` 在 GitHub Actions 真跑通 | godot-gdscript-specialist | 0.5 | — | CI run 3 断言全绿 + green badge 链接记录在 `production/session-state/active.md` |
| VS1-05 | **A 信件数据状态机骨架** — `LetterData` resource + 状态枚举（created/in_transit/delivered/archived）+ 1 封信完整状态迁移的 GdUnit4 测试 | godot-gdscript-specialist | 1.5 | VS1-04 | `src/data/letter_data.gd` + `tests/unit/data/letter_data_state_test.gd` ≥4 个断言全绿；覆盖 created → archived 路径 |

### Should Have — 1.5 天
| ID | Task | Agent/Owner | Est. Days | Dependencies | Acceptance Criteria |
|----|------|-------------|-----------|--------------|---------------------|
| VS1-06 | **E:/yx 路线规划原型 learnings 迁回** | producer + creative-director | 0.5 | — | `docs/prototypes-learnings/route-planning.md` ≥ 5 条 learning（要点 + 是否进 VS） |
| VS1-07 | **UX patterns §5 对话窗布局初稿** — 把 `design/ux/interaction-patterns.md` §5 Pending 第 1 项展开 | game-designer | 1.0 | VS1-01 | §5.1 对话窗布局含 wireframe ASCII + 焦点流 + a11y 字号要求；ux-review 出 APPROVED / NEEDS REVISION |

### Nice to Have — 1.0 天
| ID | Task | Agent/Owner | Est. Days | Dependencies | Acceptance Criteria |
|----|------|-------------|-----------|--------------|---------------------|
| VS1-08 | **B 时段枚举 + 信号脚手架** — `TimeOfDay` enum + `time_of_day_changed` signal + 单测 | godot-gdscript-specialist | 1.0 | VS1-04 | `src/systems/time_calendar.gd` + 2 断言测试（4 时段循环 + signal 触发） |

## Carryover from Previous Sprint
（无 — Sprint 1 是首个 sprint）

## Risks
| Risk | Probability | Impact | Mitigation |
|------|-------------|--------|------------|
| **VS1-01 独白样稿无法在 3d 内拿到 CD sign-off** | Med | High | 第 2 天 EOD 出 ≥2 段交中期 review；CD CONCERNS 立刻砍至 2 段 + 模板，不进 buffer |
| **VS1-02 暖光 shader 偏冷 / 需重做** | Med | High | 第 1 天 EOD 出 1 个材质让 AD 早判断；不达标升级 art-director + godot-shader-specialist 联合（VS Top Risk #2） |
| **ADR-0013 AccessKit 在 Godot 4.6 API 与 ADR 假设不符** | Low-Med | Med | spike 失败 → 触发 ADR-0013 修正流程；不阻塞 Sprint 1 其他 task |
| **CI 首次 push 触发未知 gdUnit4-action 兼容问题** | Low | Med | VS1-04 单独立项，失败回退到本地 godot --headless 跑测；CI 修复进 Sprint 2 |

## Dependencies on External Factors
- GitHub Actions runner 可用性（VS1-04）
- AccessKit upstream 在 Godot 4.6 build 真实暴露 API（VS1-03）

## Definition of Done for this Sprint
- [ ] 全部 Must Have 完成（VS1-01 ~ 05）
- [ ] VS Top 2 风险（G 独白 + E 暖光）由 creative-director / art-director 各出书面判断
- [ ] QA plan 存在 (`production/qa/qa-plan-sprint-1.md`)
- [ ] 所有 Logic story（VS1-05、VS1-08）有 GdUnit4 unit test 全绿
- [ ] Smoke check 通过 (`/smoke-check sprint`)
- [ ] QA 签字报告：APPROVED 或 APPROVED WITH CONDITIONS (`/team-qa sprint`)
- [ ] 无 S1 / S2 bug
- [ ] 任何偏离 GDD/ADR 处更新设计文档
- [ ] 代码 review 通过并合并 main

> **Scope check**: 本 sprint 全部 story 锚定 VS milestone §2 的 7 组 + Sprint 1 follow-up 清单，未引入额外范围。若后续加 story，跑 `/scope-check vertical-slice`。

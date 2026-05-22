# Sprint 3 — 2026-05-23 to 2026-06-05

## Sprint Goal

完成 D 路线规划 GDD + F 递信对话 GDD 设计 + G 独白系统 GDD 起草 + E 组场景扩展（暖光二次评审 + LightingProfile 封装）

## Capacity

- 总日数：14 天（含 weekend）
- Buffer 20%：3 天
- 可用：11 天
- **估算校准**：按 Sprint 2 retro 决议，实装类 story ×0.15 系数；探索/设计类 story 保持原估算 + 1.5× buffer

---

## Tasks

### Must Have (Critical Path) — 4.8 天（校准后）

| ID | Task | Agent/Owner | Est. Days | Dependencies | Acceptance Criteria |
|----|------|-------------|-----------|--------------|-------------------|
| VS3-01 | **D Route Planning GDD 起草** — `/design-system route-planning`：完成 8 节 GDD（Overview / Player Fantasy / Detailed Rules / Formulas / Edge Cases / Dependencies / Tuning Knobs / Acceptance Criteria）；与 Path Events (#20) 联合设计约束；2 变体范例（"先近后远" vs "按夕阳光线顺序"）；`/design-review` APPROVED | game-designer + level-designer | 2.0 | VS2-08 | `design/gdd/route-planning.md` 存在；8 节完整；design-review APPROVED；2 变体范例含公式 |
| VS3-02 | **F Letter Delivery & Dialogue GDD 起草** — `/design-system letter-delivery-dialogue`：8 节 GDD；敲门 trigger → 对话场景切换 → 递信状态转移 → 对话分支（known-facts 驱动）；2 居民范例（阿岩 / 老奶奶）；`/design-review` APPROVED | narrative-director + game-designer | 2.0 | VS2-01, VS2-04 | `design/gdd/letter-delivery-dialogue.md` 存在；8 节完整；design-review APPROVED；2 居民对话树范例 |
| VS3-03 | **E LightingProfile Resource 封装** — 按 VS1-02 F3 finding，封装 `res://src/rendering/lighting_profile.gd`（class_name LightingProfile extends Resource）：3 个 preset（window / streetlight / interior_lamp）+ PointLight2D config（texture_scale / energy / color）+ CanvasModulate color；GdUnit4 测试 3 preset 加载正确 | godot-specialist + godot-gdscript-specialist | 0.3 (×0.15 = 2.0d 原估算) | VS1-02 | `src/rendering/lighting_profile.gd` 存在；3 preset .tres 文件；GdUnit4 ≥3 断言 |
| VS3-04 | **E 暖光二次评审 — VS2-05 场景实装后 AD review** — 按 VS1-02 F1 finding，把 VS2-05 的 3 场景（家 / 路径 / 李奶奶门口）截图 + art-bible §7.5 暖光铁律逐条对照；art-director review；若不达标调参再评 | art-director + godot-shader-specialist | 0.5 | VS2-05, VS3-03 | `production/qa/evidence/vs3-04-warmglow-review.md` 存在；3 场景截图；AD verdict（PASS / NEEDS ADJUSTMENT）；若 NEEDS ADJUSTMENT 则调参记录 |

### Should Have — 3.15 天（校准后）

| ID | Task | Agent/Owner | Est. Days | Dependencies | Acceptance Criteria |
|----|------|-------------|-----------|--------------|-------------------|
| VS3-05 | **G Inner Monologue GDD 起草** — `/design-system inner-monologue`：8 节 GDD；模板化独白生成规则（路径变体 + 递信结果 + 天气 → 措辞差异）；3 段独白范例（递信后即时 ×2 + 归家总结 ×1）；AI 辅助工作流占位（ADR-0017 Inner Monologue Template 引用）；`/design-review` APPROVED | narrative-director + writer | 2.5 | VS2-01, VS2-03, VS2-04 | `design/gdd/inner-monologue.md` 存在；8 节完整；design-review APPROVED；3 段独白范例含模板变量 |
| VS3-06 | **A LetterDataSystem L1/L2 求值边界测试补充** — VS2-08 已实现 L1（day_started 解锁）+ L2（day_ended 过期）+ 日末回退；补充 GdUnit4 边界测试：（1）available_day 边界（当日 / 次日 / 永不）；（2）expires_day=-1 永不过期；（3）前置依赖链（requires_letter_ids）；（4）回退边界（IN_POSTMAN_BAG 当日未送 → RETURNED_TO_OFFICE） | godot-gdscript-specialist | 0.15 (×0.15 = 1.0d 原估算) | VS2-08 | `tests/unit/data/letter_data_system_test.gd` 新增 ≥8 断言；全套测试 GREEN |
| VS3-07 | **C SaveSystem atomic write + N=3 backup** — 按 ADR-0005 D-1/D-2，实现：（1）atomic write（.tmp + rename）；（2）N=3 backup rotation（main.res / main.res.bak1 / main.res.bak2）；（3）load_latest 优先级（main → bak1 → bak2 → 报错）；GdUnit4 测试 atomic + backup 逻辑 | godot-gdscript-specialist | 0.5 (×0.15 = 3.3d 原估算，但 ADR 已设计 → 降至 0.5) | VS2-09 | `src/core/save_system.gd` 更新；atomic write 实现；N=3 backup rotation；GdUnit4 ≥6 断言 |

### Nice to Have — 1.15 天（校准后）

| ID | Task | Agent/Owner | Est. Days | Dependencies | Acceptance Criteria |
|----|------|-------------|-----------|--------------|-------------------|
| VS3-08 | **engine-reference 增补 4.6 glow baseline + Control AccessKit 7 属性** — 按 VS1-02 F2 + VS1-03 spike findings，写 `docs/engine-reference/godot/modules/rendering.md`（glow baseline 旋钮）+ `docs/engine-reference/godot/modules/ui.md`（Control 7 属性表）；避免后续 LLM 重复摸索 | godot-specialist | 0.15 (×0.15 = 1.0d 原估算) | VS1-02, VS1-03 | `docs/engine-reference/godot/modules/rendering.md` 存在；glow 5 参数表；`ui.md` 存在；Control 7 属性表 |
| VS3-09 | **tests/_template_test.gd snippet** — 按 Sprint 2 retro action #3，写测试模板：强制头部 `const XxxScript: GDScript = preload("res://...")` + `assert_object(x).is_not_null()` fluent API 范例；spawn godot-gdscript-specialist 写测试时引用 | godot-gdscript-specialist | 0.15 (×0.15 = 1.0d 原估算) | — | `tests/_template_test.gd` 存在；含 preload const 模板 + fluent assertion 范例；README 说明 |
| VS3-10 | **Sprint 1 follow-up — accessibility_live 进 G 组约定** — 按 VS1-03 spike 引出，把 `accessibility_live`（Off/Polite/Assertive）用法写入 ADR-0017 Inner Monologue Template（Polite 用于独白浮现，Assertive 用于错误对话）；ADR 起草或 amendment | godot-specialist + narrative-director | 0.5 | VS1-03, VS3-05 | ADR-0017 存在或 ADR-0013 amendment；`accessibility_live` 3 enum 用法明确；G 组独白系统引用 |
| VS3-11 | **Sprint 2 uncommitted stories 收口 commit** — 按 Sprint 2 retro action #1（High priority），把 9 个 uncommitted story（VS2-01/03/04/05/06/07/08/09/10）逐个 `git add` + commit；每 story 1 commit；commit message 格式：`VS2-XX done: [story name]` | 用户 | 0.35 (手动操作，非 AI story) | — | 9 个 commit 推送到 main；`git status` clean；`git log` 显示 9 条 VS2-XX commit |

---

## Carryover from Previous Sprint

（无 — Sprint 2 全部 10/10 done，无未完成项）

---

## Risks

| Risk | Probability | Impact | Mitigation |
|------|------------|--------|------------|
| VS3-01 Route Planning GDD 与 Path Events (#20) 边界模糊 | Med | High | GDD 起草时显式标注"Path Events 留 epic"；2 变体范例用静态 Path Beat 替代动态事件 |
| VS3-02 Letter Delivery GDD 对话分支复杂度爆炸 | Med | Med | 2 居民范例限定 ≤3 分支 per 居民；known-facts 驱动分支不超过 5 个 fact 检查点 |
| VS3-05 Inner Monologue GDD AI 辅助工作流未验证 | High | High | GDD 起草后立即做 5 段独白样稿验证（VS1-01 已有 5 段，复用为 baseline）；不通过砍至 2 段 + 纯文本模板 |
| VS3-04 暖光二次评审不达标需多轮调参 | Low-Med | Med | VS1-02 baseline 已 AD PASS；VS2-05 复用参数；若不达标预留 0.5d buffer 调参 |
| VS3-11 手动 commit 9 个 story 操作失误（git add 范围错误 / .gitignore 漏） | Low | Med | 先 `git status` 确认范围；每 story 单独 add + commit；commit 前 `git diff --cached` 确认 |

---

## Dependencies on External Factors

- **Steam Deck 实机**（VS2-10 PARTIAL 遗留）：Sprint 3 不做实机 profiling；等"实机到位"事件触发后进 Sprint 4 backlog
- **ADR-0017 Inner Monologue Template**：VS3-05 / VS3-10 依赖此 ADR；若不存在需先起草

---

## Definition of Done for this Sprint

- [ ] 全部 Must Have 完成（VS3-01 ~ VS3-04）
- [ ] 所有 Logic story（VS3-03/06/07/09）有 GdUnit4 unit test 全绿
- [ ] QA plan 存在（`production/qa/qa-plan-sprint-3.md`）
- [ ] Smoke check 通过（`/smoke-check sprint`）
- [ ] QA 签字报告：APPROVED 或 APPROVED WITH CONDITIONS（`/team-qa sprint`）
- [ ] 无 S1 / S2 bug
- [ ] 任何偏离 GDD/ADR 处更新设计文档
- [ ] 代码 review 通过并合并 main
- [ ] **Sprint 2 的 9 个 uncommitted story 全部 commit 推送**（VS3-11 完成）
- [ ] **Sprint 3 retrospective 必跑**（`/retrospective sprint-3`）

---

## Estimation Calibration Notes (Sprint 2 Retro 决议)

**背景**：Sprint 1 实耗 9% 估算 / Sprint 2 实耗 6% 估算 → 估算模型与实际 throughput 完全脱节。

**Sprint 3 校准策略**：
1. **实装类 story**（已有骨架 / ADR 已设计 / 纯机械工作）：原估算 ×0.15 系数
   - VS3-03（LightingProfile）：2.0d → 0.3d
   - VS3-06（边界测试）：1.0d → 0.15d
   - VS3-07（atomic write）：3.3d → 0.5d（ADR 已设计，降低系数）
   - VS3-08（engine-reference）：1.0d → 0.15d
   - VS3-09（test template）：1.0d → 0.15d

2. **探索/设计类 story**（GDD 起草 / spike / 设计决策）：保持原估算，不打折
   - VS3-01（Route Planning GDD）：2.0d
   - VS3-02（Letter Delivery GDD）：2.0d
   - VS3-05（Inner Monologue GDD）：2.5d
   - VS3-10（ADR amendment）：0.5d

3. **手动操作类**（用户执行，非 AI）：按实际操作时间估算
   - VS3-11（9 个 commit）：0.35d（~3h 手动 git 操作）

**预期结果**：Sprint 3 总估算 9.1d（校准后）vs 11d 可用 capacity → 利用率 ~83%，更接近实际。

---

> ⚠️ **No QA Plan**: This sprint was started without a QA plan. Run `/qa-plan sprint`
> before the last story is implemented. The Production → Polish gate requires a QA
> sign-off report, which requires a QA plan.

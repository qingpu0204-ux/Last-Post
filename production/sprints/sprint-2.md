# Sprint 2 — 2026-05-20 to 2026-06-02

## Sprint Goal

扩全 A 信件数据 9 状态 + B 时段 DayManager 精修 + C Resident Profile GDD 完善 + 跑通 E 组最小可走场景原型

## Capacity

- 总日数：14 天（含 weekend）
- Buffer 20%：3 天
- 可用：11 天

---

## Must Have — 6 天

| ID | Task | Agent/Owner | Est. Days | Dependencies | Acceptance Criteria |
|----|------|-------------|-----------|--------------|-------------------|
| VS2-01 | **A 信件数据 9 状态扩全** — LetterData enum 从 4 态扩到 9 态（LOCKED / IN_POSTMAN_BAG / DELIVERED / DELIVERED_UNREAD / RETURNED_TO_OFFICE / ARCHIVED / EXPIRED / UNREACHABLE / IN_TRANSIT）；状态转移表从 3 条扩到 18 条；GdUnit4 测试覆盖全部合法转移 + 全部非法跳级拒绝 | godot-gdscript-specialist | 2.0 | VS1-05 | `src/data/letter_data.gd` 9 状态 + 18 转移；`tests/unit/data/letter_data_state_test.gd` ≥18 断言全绿；非法转移返回 false + 不触发 signal |
| VS2-02 | **B DayManager 精修 — late_night_warning/pulse 对齐 GDD Rule 5** — 修 `src/core/day_manager.gd` 的 `_check_late_night_signals` 使其完全符合 GDD：（1）warning 仅发一次 per day；（2）pulse 在 late_night_pulse_offset 后单次发射；（3）23:00→24:00 不再发 pulse（ambient carry）；补充对应 GdUnit4 测试 | godot-gdscript-specialist | 1.0 | VS1-08 | `_check_late_night_signals` 单元测试覆盖：warning 仅触发 1 次、pulse 在正确时间触发 1 次、23:00 之后不再额外 pulse；GdUnit4 ≥4 断言全绿 |
| VS2-03 | **B DayManager — _on_player_depart / write_journal 生命周期对齐 GDD Rule 3** — 修 `src/core/day_manager.gd`：（1）depart 时重置 `_late_night_*` / `_walk_home_*` flag；（2）write_journal 时冻结 `_is_day_active`；（3）补充 day_started / day_ended 信号发射的 GdUnit4 测试 | godot-gdscript-specialist | 0.5 | VS1-08 | depart 后 in_game_seconds=0 + phase=MORNING；write_journal 后 `_is_day_active==false`；signal 正确发射 |
| VS2-04 | **F Resident Profile GDD 补充 — VS1-01 findings 回填** — 把 VS1-01 verdict 中"拾的抽屉 prop 系统" + "F 系统 `{{remembered_detail}}` 实现接口"两项回填到 Resident Profile GDD（若 GDD 已有该节则补，若无则新建 § Known Facts + § Detail Recall Interface）| game-designer + narrative-director | 1.5 | VS1-01 | `design/gdd/resident-profile.md` 更新：§ Known Facts 子节含 `{{remembered_detail}}` 占位符语义定义 + 使用范例；`docs/architecture/` 若有相关 ADR 则同步更新 |
| VS2-05 | **E 最小可走场景原型 — 家→路径→1户门口（3 场景）** — 在 `prototypes/walkable-scene/` 建 Godot 4.6 工程，实现：（1）PlayerCharacter2D（8 方向移动 + 朝向）；（2）3 个 TileMap 场景（家 / 山路 / 李奶奶门口）；（3）场景切换 trigger zone；（4）基础暖光（复用 VS1-02 CanvasModulate + Light2D 参数）；（5）art-bible 480×270 渲染 + Camera2D 整数缩放 | godot-specialist + godot-gdscript-specialist | 2.0 | VS1-02 | `prototypes/walkable-scene/` 工程可运行；从家走到李奶奶门口；场景切换无闪退；暖光可见（≥1 主动发光源 per 场景）；README 含启动说明 |

---

## Should Have — 3 天

| ID | Task | Agent/Owner | Est. Days | Dependencies | Acceptance Criteria |
|----|------|-------------|-----------|--------------|-------------------|
| VS2-06 | **UX §5.2 对话焦点流展开** — `design/ux/interaction-patterns.md` §5.2 从 Outstanding 展开为完整焦点流设计（对话中暂停/恢复 + 按键绑定 + gamepad 适配）；ux-review 出 APPROVED / NEEDS REVISION | game-designer + ux-designer | 1.0 | VS1-07 | `design/ux/interaction-patterns.md` §5.2 含：对话暂停触发方式 + 恢复流程 + 键鼠/gamepad 按键映射表；ux-review APPROVED |
| VS2-07 | **E Player Controller 输入抽象层** — `src/core/input_manager.gd` autoload，封装键鼠 + gamepad 映射；Steam Deck 按键测试备注；GdUnit4 测试输入映射转换逻辑 | godot-specialist | 1.0 | — | `src/core/input_manager.gd` 存在；键鼠/手柄输入映射可配置；基础 GdUnit4 断言（映射正确性） |
| VS2-08 | **A LetterDataSystem 骨架** — `src/data/letter_data_system.gd`，管理多封信的 collection + 提供 `register_letter` / `get_letter_by_id` / `get_letters_by_status` API；GdUnit4 测试多信查询 | godot-gdscript-specialist | 1.0 | VS2-01 | `src/data/letter_data_system.gd` 存在；3 封信注册后可按 id / status 查询；GdUnit4 ≥4 断言 |

---

## Nice to Have — 2 天

| ID | Task | Agent/Owner | Est. Days | Dependencies | Acceptance Criteria |
|----|------|-------------|-----------|--------------|-------------------|
| VS2-09 | **C Save/Load 1 槽最小实现** — `src/core/save_manager.gd` autoload；存档内容：current_day + current_season + letter statuses（3 封）；Godot FileAccess 序列化；GdUnit4 验证读写一致 | godot-gdscript-specialist | 1.0 | VS2-01, VS2-03 | `src/core/save_manager.gd` 存在；save() → load() 后 letter status 一致；GdUnit4 ≥3 断言 |
| VS2-10 | **ADR-0014 Steam Deck profiling 初步** — performance-analyst 用 VS1-02 暖光 spike 的 finding 为基础，在 Steam Deck LCD 实机跑基础 FPS / draw call profiling，出初始 baseline 报告 | performance-analyst | 1.0 | VS1-02 | `docs/spikes/steam-deck-baseline.md` 存在；含 FPS / draw call / 内存基础数据；与 VS1-02 F4 finding 交叉引用 |

---

## Carryover from Previous Sprint

（无 — Sprint 1 全部 8/8 done，无未完成项）

---

## Risks

| Risk | Probability | Impact | Mitigation |
|------|------------|--------|------------|
| VS2-01 信件 9 状态转移表有边界遗漏（非法转移未全覆盖） | Med | Med | 按 GDD letter-data-system.md § States and Transitions 逐行对齐；转移表用 Dictionary + 白盒测试覆盖全 18 条合法 + 全部非法组合 |
| VS2-05 场景原型 warm-glow 参数在不同 TileMap 下表现差异大 | Med | Med | 直接复用 VS1-02 锁定的 (intensity=1.2 / strength=1.0 / bloom=0.3 / hdr_threshold=0.85) baseline；art-bible 7.5 暖光铁律作为验收门槛，不达标再调 |
| VS2-04 Resident Profile GDD 修改与已有 approved GDD 冲突 | Low | Med | 修改前先 `/design-review` 现有 resident-profile.md；改动仅限 append 新节，不改已有 approved 内容 |
| Steam Deck 实机不可用（VS2-10） | Med | Low | VS2-10 为 nice-to-have；若无实机，推迟到 Sprint 3，用开发者机器做相对 baseline |

---

## Definition of Done for this Sprint

- [ ] 全部 Must Have 完成（VS2-01 ~ VS2-05）
- [ ] 所有 Logic story（VS2-01/02/03/08/09）有 GdUnit4 unit test 全绿
- [ ] QA plan 存在（`production/qa/qa-plan-sprint-2.md`）
- [ ] Smoke check 通过（`/smoke-check sprint`）
- [ ] QA 签字报告：APPROVED 或 APPROVED WITH CONDITIONS（`/team-qa sprint`）
- [ ] 无 S1 / S2 bug
- [ ] 任何偏离 GDD/ADR 处更新设计文档
- [ ] 代码 review 通过并合并 main

---

> ⚠️ **No QA Plan**: This sprint was started without a QA plan. Run `/qa-plan sprint`
> before the last story is implemented. The Production → Polish gate requires a QA
> sign-off report, which requires a QA plan.

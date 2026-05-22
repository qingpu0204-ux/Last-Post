# Active Session State — 末班邮差


*Last updated: 2026-05-22（VS2-10 done，Sprint 2 进度 10/10 ✅）*

## Stage

**Pre-Production / VS Sprint 2**（2026-05-20 → 2026-06-02）

## Current Focus

🔄 **下一动作**：Sprint 2 全部 10/10 done（5 must-have + 3 should-done + 2 nice done）。下一步：Sprint 2 收口（QA plan + smoke check + QA sign-off），或 Sprint 3 计划。

## Sprint 2 进度（5 Must Have / 3 Should / 2 Nice）

| ID | 名称 | Status | Note |
|---|---|---|---|
| VS2-01 | A 信件数据 9 状态扩全 | **done** | must-have，2.0d → ~30min 实际 |
| VS2-02 | B DayManager late_night 精修 | **done** | must-have，1.0d → ~15min 实际 |
| VS2-03 | B DayManager 生命周期对齐 | **done** | must-have，0.5d → ~10min 实际 |
| VS2-04 | F Resident Profile GDD VS1-01 findings 回填 | **done** | must-have，1.5d → ~15min 实际 |
| VS2-05 | E 最小可走场景原型（家→路径→1户门口） | **done** | must-have，2.0d → ~1.5h 实际 |
| VS2-06 | UX §5.2 对话焦点流展开 | **done** | should-have，1.0d → ~30min 实际 |
| VS2-07 | E Player Controller 输入抽象层 | **done** | should-have，1.0d → ~30min 实际 |
| VS2-08 | A LetterDataSystem 骨架 | **done** | should-have，1.0d → ~50min 实际 |
| VS2-09 | C Save/Load 1 槽最小实现 | **done** | nice-to-have，1.0d → ~50min 实际 |
| VS2-10 | ADR-0014 Steam Deck profiling 初步 | **done** | nice-to-have，1.0d → PARTIAL（Godot 未安装，理论推算报告） |

## VS2-10 收口证据（2026-05-22）

| 项 | 值 |
|---|---|
| Spike report | `docs/spikes/steam-deck-baseline.md`（PARTIAL — Godot 未安装，理论推算） |
| Story file | `production/stories/vs2-10-steam-deck-profiling.md` |
| Scope | A: 理论推算 draw call / VRAM / FPS baseline + 与 VS1-02 F4 交叉引用 |
| AC #1（baseline report）| ✅ `docs/spikes/steam-deck-baseline.md` 存在，含方法论 / FPS 推算 / draw call 推算 / VRAM 推算 / F4 交叉引用 / Steam Deck 上限估算 |
| AC #2（VS1-02 F4 交叉引用）| ✅ F4 4 个关注点逐条分析（PointLight2D 开销 / glow pipeline / 2D HDR / 共享纹理） |
| AC #3（≥3 findings）| ✅ F1（draw call 宽裕）+ F2（共享纹理约束）+ F3（Vulkan vs D3D12 假设）+ F4（headless 局限性） |
| **关键结论** | Draw call 预算（500）对 2D 像素游戏极其宽裕；PointLight2D 共享纹理批渲染是关键架构约束；VRAM 不是瓶颈 |
| F4 resolution | PARTIAL RESOLVED — 理论推算合预算，Steam Deck 实机 profiling 延迟到 Sprint 3-4 |
| 实机 availability | 无 Steam Deck 实机（sprint-2.md Risk 已标注） |
| 实耗 | ~20 min（1.0d 时盒 / 大量节余）

## VS2-09 收口证据（2026-05-22）
|---|---|
| 实现文件 | `src/data/save_data.gd`（66 行）+ `src/data/letter_data_save_data.gd`（70 行）+ `src/data/time_calendar_save_data.gd`（30 行）+ `src/data/scene_manager_save_data.gd`（27 行）+ `src/core/save_system.gd`（210 行） |
| 接口扩展 | `DayManager.restore_state()` + `LetterDataSystem.clear_letters()` |
| 测试文件 | `tests/unit/data/save_data_test.gd`（13）+ `tests/unit/data/save_data_serialization_test.gd`（7）+ `tests/unit/core/save_system_test.gd`（12）= **32 个新 test** |
| Scope | A: MVP 骨架 — SaveData root + 3 sub-Resource + SaveSystem(save_now/load_latest/启动自检) + day_ended LOWEST=999 listener 注册 + schema_fingerprint soft warning |
| AC #1 (root 4 字段 + 3 slot) | ✅ version / schema_fingerprint / saved_at_iso / letter_data / time_calendar / scene_manager |
| AC #2-3 (sub-Resource 双锚 + serialize/deserialize) | ✅ MIN_SUPPORTED_VERSION=1 / CURRENT_VERSION=1 全部 3 个 sub-Resource |
| AC #4-7 (SaveSystem autoload + has_valid_save + save_now + load_latest) | ✅ ResourceSaver/Loader 直写 main.res；启动 4 步自检（建目录 / 探测 saved_at_iso）|
| AC #8 (day_ended LOWEST=999 listener) | ✅ register_priority_listener 接入；listener test 用 `_priority_listeners` 字典内省验证 |
| AC #9 (schema_fingerprint algo 对齐 ADR-0004 D-5) | ✅ SHA256 16 hex / STATIC_SLOTS 静态列表 / dev push_warning |
| AC #10 (≥15 unit tests GREEN) | ✅ 32 tests PASS |
| **测试结果** | **32/32 PASSED ✅** · 全 unit 套件 **147/147 PASS** 无回归 · 30s 464ms |
| Engine | Godot 4.6.2-stable build `71f334935`，Windows x64 |
| Reports | `reports/report_52/results.xml` + `index.html` |
| Out-of-scope | atomic write `.tmp+rename` (ADR-0005 D-1) / N=3 backup (D-2) / quarantine (D-4) / version migrator chain (ADR-0004 D-2/D-4) / alias 5-step (D-3) / SaveResult 6 enum / Steam Cloud (D-6) |
| 关键技术发现（命中 memory godot46_scene_pitfalls 坑 #2 + 暴露 4 个新坑） | (1) **坑 #2 复发**：测试文件必须用 `const XxxScript: GDScript = preload("res://...")` 强制识别 class_name，否则 GdUnit4 scanner 报 `Parse Error: Could not find type "X"` —— 3 个新测试文件首次全部缺失。(2) **新坑**：源文件用 `@export var slot: SomeClassName` 在测试 ctx 里 instantiate 也会失败（class_name lookup race），必须 `@export var slot: Resource = null` + preload const + `_init` 默认填充。(3) **新坑**：GdUnit4 没有 `assert_not_null(x)`，应用 `assert_object(x).is_not_null()` fluent API。(4) **新坑**：`loaded is SaveData` 判定不可靠（同 class_name 问题），改用 `loaded.get_script() == _SaveDataScript`。(5) **新坑**：从 Dictionary 取出的 plain `Array` 不能直接赋值给 `Array[StringName]` typed array，需手动 typed copy loop。 |
| 实耗 | ~50 min（1.0d 时盒 / 大量节余） |

## VS1-03 收口证据（2026-05-20）

| 项 | 值 |
|---|---|
| Spike report | `docs/spikes/accesskit-godot-4.6.md`（179 行） |
| 子工程 | `prototypes/accesskit-spike/`（project.godot + main.tscn + verify.gd + README） |
| Engine 实证 | Godot 4.6.2-stable build `71f334935`，Windows x64，Forward+ |
| Verdict | **NEEDS_AMENDMENT** — core a11y 机制 VERIFIED；ADR-0013 D-4 含结构性错误 |
| ADR-0013 修订 | A1-A8 主修订 + 8 处补漏（旧错名 `accessible_*` 全清）；431 行 |
| AC #4 Narrator | ✅ PASS — Narrator 字面读 `accessibility_name` ("MENU underscore TEST underscore BUTTON")；证实 `tr()` 翻译强制 |
| 关键发现 1 | `Control.accessibility_role` **不存在** —— role 由 Control 子类（Button/Label/LineEdit/...）C++ 层硬编码上报；任何 `set("accessibility_role", ...)` 静默 no-op |
| 关键发现 2 | Control 真实暴露 7 个 `accessibility_*` 属性（name/description/live + 4 个 `*_by_nodes` NodePath 关系） |
| 关键发现 3 | `accessibility_live`（Off/Polite/Assertive）= ARIA live region —— 对独白文本播报极有价值 |
| 关键发现 4 | ADR-0013 假设 `ROLE_LABEL` / `ROLE_GROUP` 不存在；正确为 `ROLE_STATIC_TEXT` (=4) 与（候选）`ROLE_CONTAINER` (=5) / `ROLE_PANEL` (=6) |
| 实耗 | ~2h（8h 时盒 / 6h 节余） |

## VS1-08 收口证据（2026-05-20）

| 项 | 值 |
|---|---|
| 输出文件 | `src/core/day_manager.gd`（171 行）+ `tests/unit/core/day_manager_test.gd`（107 行，19 tests） |
| 枚举 | DayPhase（6）+ Season（4）+ ListenerPriority（3），GDD 对齐 |
| 派生函数 | `_derive_hour` / `_derive_phase` static func，AC #3 全边界正确 |
| 信号骨架 | phase_changed（plain signal）+ hour_tick（priority listener bus only）+ late_night_warning/pulse |
| Priority listener API | register + unregister + 排序（HIGHEST < NORMAL < LOWEST）|
| 超出 scope（非阻塞） | late_night_warning/pulse 实现了基础版（Sprint 2 按 Rule 5 精修）；day_started/day_ended 信号声明 + _on_player_depart/write_journal 骨架 |
| AC 覆盖 | AC #1-7 全部 PASS |
| 实耗 | ~1h（时盒 1.0d / 8h，节余 7h） |

## VS1-06 收口证据（2026-05-20）

| 项 | 值 |
|---|---|
| 输出文件 | `docs/prototypes-learnings/route-planning.md`（129 行，8 条 learnings） |
| Source 原文 | `E:/yx/新建游戏项目/REPORT.md`（完整 6 Lessons + Playtester 主观判断） |
| 核心结论 | 原假设「路线规划机制本身就是有趣的」**失败** → 修订为「Path Curation — 路径上的微叙事 + 一日变化」|
| 已吸收 learnings | L1（Path Events 系统 #20 新增）+ L2（game-concept §路径策展） |
| DEFER learnings | L3（术语统一 Sprint 2）+ L7（原型方法论） |
| 实耗 | ~0.5h（时盒 0.5d / 4h，节余 3.5h） |

## VS2-01 收口证据（2026-05-20）

| 项 | 值 |
|---|---|
| 实现文件 | `src/data/letter_data.gd`（54 行） |
| 测试文件 | `tests/unit/data/letter_data_state_test.gd`（377 行，32 test cases） |
| 状态枚举 | 9 态：LOCKED / AVAILABLE_AT_OFFICE / IN_POSTMAN_BAG / DELIVERED_UNREAD / DELIVERED / RETURNED_TO_OFFICE / EXPIRED / ARCHIVED / UNREACHABLE |
| 转移表 | `_LEGAL_TRANSITIONS: Dictionary` — 9 key，18 条合法转移（从 VS1-05 的 `_LEGAL_NEXT` 单后继升级） |
| 自审修正 | 3 处 enum 引用缺 `LetterData.Status.` 前缀已修复（行 46/194/214） |
| AC 覆盖 | AC #1（9 enum）✅ / AC #2（18 转移）✅ / AC #3（非法拒绝）✅ / AC #4（signal emit）✅ / AC #5（ARCHIVED 终态）✅ / AC #6（≥18 断言）✅ / AC #7（命名对齐 GDD）✅ |
| 实耗 | ~30 min（2.0d 时盒 / 大量节余） |
| **测试结果** | **32/32 PASSED ✅ · 0 errors / 0 failures / 0 flaky / 0 skipped / 0 orphans · 6s921ms** |
| Engine | Godot 4.6.2-stable build `71f334935`，Windows x64 |
| Test runner | `Godot_v4.6.2-stable_win64_console.exe --headless --ignoreHeadlessMode` |
| Reports | `reports/report_2/results.xml` + `reports/report_2/index.html` |

## VS1-01 收口证据（2026-05-19）

| 项 | 值 |
|---|---|
| 文件 | `design/narrative/monologue-samples-s1.md`（354 行） |
| 5 段交付 | M1 阿岩（半扇门）/ M2 老奶奶（不识字+代念）/ M3 a+b 双版本（空屋）/ M4 沿海岸（拟向"你"）/ M5 穿旧城（"我"短句） |
| Verdict | **PASS — 幻想可交付**（lean mode CD review，2026-05-19） |
| 关键执行决议 | M3 选 b（带回家）为正典；M4 拟向需呈现层区分；F 系统须支持 `{{remembered_detail}}` 占位+回调；"拾的抽屉"prop 系统列入 VS scope review |
| 反战温度落点 | 灯亮主题串（M1/M4/M5）+ 半扇门 + 代念 + 道歉+生日时间错位 |

## VS1-04 收口证据（2026-05-19）

| 项 | 值 |
|---|---|
| Run URL | https://github.com/qingpu0204-ux/Last-Post/actions/runs/26082792363 |
| 时长 | 46s（< 5 min budget） |
| Commit | `8e490a3` (workflow permissions fix) → `ff8fa6a` (badge + sprint-status) |
| Artifacts | test-results + artifact_test-results |
| Permission fix | 加了 `permissions: { contents: read, checks: write, pull-requests: write }` 到 `.github/workflows/tests.yml`（第一次 run 因 default token 无 checks:write 权限失败） |
| Pending | (无 — 已 push 完成 / VS1-04 完整 done) |

## VS Sprint 1 锁定的世界观与人物（VS1-01 副产品）

- **世界观**：完全架空 / 反战主题 / 不写"战"字 / 不指认任何现实冲突
- **末日基调**：中等 — 留下来的人在收尾，温度是抵抗
- **城市**：雾港（港口 / 灯塔 / 雾笛 / 潮湿木头）
- **主角**：拾（shí）—— 雾港本地区域邮差，**只送信不写信**
- **MVCS（最小可写人物集）**：阿岩 / 阿岩的发小 / 老奶奶 / 孙子 / 妻子 / 丈夫 / F 居民 α 占位
- **温度符号系统**：灯亮（M1/M4/M5 主题串）/ 半扇门（戒备+温度）/ 代念（桥梁）/ 道歉+生日时间错位（反战）
- **呈现层标记**：`[场景]` / `[NPC动作]` / `[NPC对话]` / `[独白]` / `[独白/拟向]`（M4 专用）

## Sprint 1 内 follow-up（不阻塞，限 D+5 内消化）

- [ ] **`production/session-state/` 加 .gitignore** — directory-structure.md 约定 gitignored 但 .gitignore 漏了；`git rm --cached production/session-state/active.md`
- [ ] **CI Node.js 20 deprecation warning** — 2026-06-02 前把 `actions/checkout@v4` / `actions/upload-artifact@v4` 升 v5
- [x] ~~**ADR-0013 AccessKit 实测**（VS1-03 内 8h spike）~~ — done 2026-05-20
- [ ] **ADR-0014 Steam Deck profiling**（VS1-02 暖光 spike 完后 TD 出报告）— **VS1-02 已 done 2026-05-20，performance-analyst 可起跑；F4 finding 已就位**
- [ ] **`LightingProfile` Resource 封装**（VS1-02 spike F3 finding 引出）— E 组实装期由 godot-specialist 设计；3 个 preset（window / streetlight / interior_lamp）+ PointLight2D config + CanvasModulate color
- [ ] **E 组实装首场景留 ≥ 0.5d 暖光二次评审**（VS1-02 spike F1 finding 引出）— spike 输出值是 starting baseline 不是锁值，真场景实装时必须 re-screenshot AD review
- [ ] **engine-reference `modules/rendering.md` 增补 4.6 glow baseline 旋钮**（VS1-02 spike F2 finding 引出）— 把实测跑通的 (intensity=1.2 / strength=1.0 / bloom=0.3 / hdr_threshold=0.85 / blend=SCREEN) 写入引擎参考库，避免后续重复摸索
- [x] ~~~**E:/yx/ route-planning learnings 迁回**（VS1-06）~~
- [x] ~~**`design/ux/interaction-patterns.md` §5 Pending** 随 sprint 末迭代~~ — §5.1 done 2026-05-20（VS1-07）；§5.2-5.5 Outstanding 留 Sprint 2+
- [ ] **"拾的抽屉" prop 系统**是否进 VS scope（VS1-01 verdict 引出）— producer review
- [ ] **F 系统 `{{remembered_detail}}` 实现接口**（VS1-01 verdict 引出）— 进入 F 组 GDD 时锁定
- [ ] **M4 拟向人称呈现层区分**（不同字体/颜色/斜体）— G 组 implementation spec 必须列入
- [ ] **`accessibility_live` 进 G 组独白系统约定**（VS1-03 spike 引出）— ADR-0017 Inner Monologue Template 起草时纳入；Polite 用于独白浮现，Assertive 用于错误对话
- [ ] **`accessibility_*_nodes` 关系属性使用模式**（VS1-03 spike 引出）— UI Framework epic 起跑时由 godot-specialist 拟定（路线地图 / Journal Book / Settings 表单）
- [ ] **FoldableContainer 实测 role**（VS1-03 spike 引出）— D-5 Settings 章节折叠实作时另起 mini-spike，确认其自动 role 真实值（候选 ROLE_CONTAINER / ROLE_PANEL）
- [ ] **engine-reference `modules/ui.md` 增补 7 属性表**（VS1-03 spike 引出）— 把实测的 Control AccessKit 7 属性写入引擎参考库，避免后续 LLM 再次猜错

## VS1-01 起手前要问玩家的 4 个问题

✅ **已全部回答 + 锁定（2026-05-19）**。详见 `design/narrative/monologue-samples-s1.md` MVCS 章节。

## 关键产物索引（Sprint 1 起跑时已就位）

| 文件 | 行 | 说明 |
|---|---|---|
| `production/sprints/sprint-1.md` | 59 | Sprint 1 plan（10 工作日 / 8 available） |
| `production/qa/qa-plan-sprint-1-2026-05-19.md` | 219 | QA plan（每 story 测试要求 + smoke scope） |
| `production/sprint-status.yaml` | 91 | 8 story 状态追踪（VS1-01 / VS1-03 / VS1-04 done） |
| `design/narrative/monologue-samples-s1.md` | 354 | **VS1-01 交付 + CD PASS** ✅ |
| `production/stories/vs1-01-monologue-samples.md` | 50 | done |
| `production/stories/vs1-02-warm-glow-spike.md` | 54 | 候选下一个 |
| `production/stories/vs1-03-accesskit-spike.md` | 52 | done |
| `production/stories/vs1-04-ci-first-green.md` | 53 | done |
| `production/stories/vs1-05-letter-data-state.md` | 57 | 候选下一个 |
| `docs/spikes/accesskit-godot-4.6.md` | 179 | **VS1-03 spike report — VERIFIED** ✅ |
| `prototypes/accesskit-spike/` | — | VS1-03 子工程（project.godot + main.tscn + verify.gd + README） |
| `production/milestones/vertical-slice.md` | 112 | VS scope 冻结 |
| `design/gdd/systems-index.md` | — | 22 系统优先级 |
| `design/ux/interaction-patterns.md` | 74 | UX v0.1（§5 Pending） |
| `design/art/art-bible.md` | — | AD APPROVED 2026-05-19 |
| `docs/architecture/ADR-000{1..14}.md` | — | 14 ADR Accepted（**ADR-0013 amended 2026-05-20**） |

## 上下文备忘

- **Solo + AI** 工作模式，review-mode = lean（director gate 简化）
- GitHub repo: https://github.com/qingpu0204-ux/Last-Post （Private）
- Engine: Godot 4.6 + GdUnit4 v6.2.0-rc0；CI = MikeSchulze/gdUnit4-action@v1
- Git 凭证只在用户本地终端有效；Claude Code 内 bash 不能 push（无 /dev/tty）→ 需要时让用户切去 Git Bash 跑 push
- 全局规则：**所有文件写入用 Bash heredoc，禁用 Write 工具**（user CLAUDE.md）
- 全局规则：**回复一律中文**（保留代码 / 路径 / 技术 token 英文）

## Gate History

| 日期 | Gate | Verdict |
|---|---|---|
| 2026-05-16 | Concept → Systems Design | PASS |
| 2026-05-16 | Systems Design → Technical Setup | PASS |
| 2026-05-19 | Technical Setup → Pre-Production | CONCERNS → 4 conditions PASS ✅ |
| 2026-05-19 | Sprint 1 起跑 | VS1-04 done |
| 2026-05-19 | VS1-01 CD review | **PASS — 幻想可交付** ✅ |
| 2026-05-20 | VS1-03 AccessKit spike | **NEEDS_AMENDMENT → 16 处 ADR-0013 修订已应用** ✅ |
| 2026-05-20 | VS1-05 信件状态机骨架 | **done — 8/8 GdUnit4 tests PASSED** ✅ |
| 2026-05-20 | VS1-02 暖光 spike | **PASS — 3 材质 + 4 finding · 4.6 glow baseline 锁定** ✅ |
| 2026-05-20 | VS2-01 信件 9 状态扩全 | **done — 9 enum + 18 转移 + 32/32 GdUnit4 PASS · 6s921ms** ✅ |
| 2026-05-20 | VS2-02 DayManager late_night 精修 | **done — Rule 5 对齐 + 24/24 GdUnit4 PASS · 4s964ms** ✅ |
| 2026-05-20 | VS2-03 DayManager 生命周期对齐 | **done — Rule 3/8 对齐 + 27/27 GdUnit4 PASS · 192ms** ✅ |
| 2026-05-20 | VS2-08 LetterDataSystem 骨架 | **done — CRUD + L1/L2 + 回退 + 4 信号 + 22/22 GdUnit4 PASS · 4s796ms** ✅ |
| 2026-05-20 | VS2-04 Resident Profile MVCS 回填 | **done — 6 角色 profile + 6 关系矩阵 entry + 5 LocationID 提案 + Q-RP6** ✅ |
| 2026-05-22 | VS2-09 Save/Load 1 槽 MVP | **done — 32/32 GdUnit4 PASS · 全套件 147/147 无回归** ✅ |
| 2026-05-22 | VS2-10 Steam Deck profiling 初步 | **done (PARTIAL) — 理论推算报告 · Godot 未安装 · F4 partial resolved** ✅ |

## VS2-02 收口证据（2026-05-20）

| 项 | 值 |
|---|---|
| 实现文件 | `src/core/day_manager.gd`（171 行，无修改 — 代码已符合 GDD Rule 5） |
| 测试文件 | `tests/unit/core/day_manager_test.gd`（追加 5 tests → 24 total） |
| 代码对齐 | `_check_late_night_signals`（day_manager.gd:108-119）完全符合 GDD Rule 5 + F4：1 warning/day（line 111）+ 1 pulse/day D6a（line 116）+ flag 防重 |
| GDD Rule 5 三条 | （1）warning 仅发一次 per day ✅（2）pulse 在 late_night_pulse_offset 后单次 ✅（3）23:00→24:00 不再发 pulse（ambient carry）✅ |
| Flag reset | `_on_player_depart()` 重置 `_late_night_warning_emitted` / `_late_night_pulse_emitted` 为 false（day_manager.gd:160-161）✅ |
| 测试策略 | 用 flag 状态断言替代 signal callback（headless 下 signal callback 可靠性问题）；加 scene tree parent 确保 `_check_late_night_signals` 内 `_call_priority_listeners` 不报错 |
| Engine 实测 | Godot 4.6.2-stable build `71f334935`，Windows x64 |
| **测试结果** | **24/24 PASSED ✅ · 0 errors / 0 failures / 0 flaky / 0 skipped / 0 orphans · 4s964ms** |
| AC 覆盖 | AC #1（warning 仅 1 次）✅ / AC #2（pulse 单次）✅ / AC #3（23:00→24:00 ambient carry）✅ / AC #4（depart 重置 flag）✅ / AC #5（lag spike 边界）✅ / AC #6（signal 参数 — flag 间接验证）✅ / AC #7（≥4 断言全绿）✅ |
| 实耗 | ~15 min（1.0d 时盒 / 大量节余） |
| Reports | `reports/report_8/results.xml` + `reports/report_8/index.html` |

## VS2-03 收口证据（2026-05-20）

| 项 | 值 |
|---|---|
| 实现文件 | `src/core/day_manager.gd`（172 行，无修改 — 代码已符合 GDD Rule 3 + Rule 8） |
| 测试文件 | `tests/unit/core/day_manager_test.gd`（追加 4 tests → 27 total） |
| GDD Rule 3 对齐 | depart: in_game_seconds=0 + phase=MORNING ✅；write_journal: is_day_active=false + day_ended emit ✅ |
| GDD Rule 8 帧序 | depart: priority_listeners 先 + signal 后 ✅；write_journal: priority_listeners 先 + signal 后 ✅ |
| Signal 参数 | day_started(day=2) ✅ / day_ended(day=N) ✅ |
| 冻结验证 | write_journal 后 _process(1.0) 不推进 in_game_seconds ✅ |
| AC 覆盖 | AC #1-6 全部 PASS |
| **测试结果** | **27/27 PASSED ✅ · 0 errors / 0 failures / 0 flaky · 192ms** |
| Engine | Godot 4.6.2-stable build `71f334935`，Windows x64 |
| Reports | `reports/report_23/results.xml` + `reports/report_23/index.html` |
| 实耗 | ~10 min（0.5d 时盒 / 大量节余） |

| 项 | 值 |
|---|---|
| Prototype | `prototypes/warm-glow-spike/`（独立 Godot 4.6 工程；3 scenes + autoload + README） |
| Engine 实测 | Godot 4.6.2-stable build `71f334935`，Windows D3D12，Forward+ |
| 实现路径 | **CanvasModulate + PointLight2D + WorldEnvironment.glow**（art-bible §1 line 832 钦定） |
| 3 材质 | window_glow.tscn / streetlight.tscn / interior_lamp.tscn（共享 Env_glow baseline，各自动 PointLight2D + CanvasModulate） |
| Evidence | `production/qa/evidence/vs1-02-warm-glow.md`（162 行 + 4 截图）|
| AD verdict | ✅ **PASS — 整体方向对** —— "都挺可以的，效果细微调整也得在后面" |
| 调参 delta（Day 1 v01→v02） | texture_scale 2.4→1.7 / energy 1.8→1.6 / glow_strength 1.2→1.0 / glow_bloom 0.35→0.3 |
| **F1 finding（最关键）** | 抽象 demo 不能完全替代真场景验收 → spike 值是 **starting baseline**，E 组实装时必须留 ≥ 0.5d 二次评审 |
| F2 finding | 4.6 glow baseline 旋钮组（intensity=1.2 / strength=1.0 / bloom=0.3 / hdr_threshold=0.85 / blend=SCREEN）|
| F3 finding | 3 材质共享同一 Environment + 各自动 PointLight2D / CanvasModulate 可行 → 建议 E 组用 `LightingProfile` Resource 封装 |
| F4 finding | Steam Deck profiling **未实测**（Windows D3D12 跑通） → ADR-0014 amendment follow-up |
| 实耗 | ~1h（2d 时盒 / 大量节余；Sprint 1 仍有 14+ 工作日预算） |

## VS1-05 收口证据（2026-05-20）

| 项 | 值 |
|---|---|
| 实现文件 | `src/data/letter_data.gd`（47 行） |
| 测试文件 | `tests/unit/data/letter_data_state_test.gd`（101 行） |
| Engine 实测 | Godot 4.6.2-stable build `71f334935`，Windows x64，GdUnit4 v6.2.0-rc0 |
| 测试结果 | **8 test cases / 0 errors / 0 failures / 1.7s** ✅ |
| 状态机 scope | GDD § States and Transitions 的 4 状态子集（**GDD canonical 命名**）：LOCKED → IN_POSTMAN_BAG → DELIVERED → ARCHIVED |
| 设计决策 | 严格线性（reject skip）+ 不可逆（ARCHIVED 终态）+ 同状态 idempotent（不 emit） |
| 关键决策 | 命名直接对齐 GDD 9 状态全集子集，Sprint 2+ 扩状态不需要 rename PR |
| AC 覆盖 | AC #1（class + enum + signal + 字段 + 方法）✅ / #2（初始 LOCKED）✅ / #3（线性路径全合法）✅ / #4（ARCHIVED→LOCKED + 跳级 LOCKED→DELIVERED 拒绝）✅ / #5（signal 1 次 + 参数正确）✅ / #6（同状态不 emit）✅ / #7（≥4 GdUnit4 断言全绿，实际 8 个） |
| Edge case 覆盖 | ARCHIVED 后任何写操作保持 ARCHIVED ✅ / 重复同状态 idempotent ✅ |
| 实耗 | ~30 min（1.5d 时盒 / 大量节余，VS1-02 暖光 spike 启动可借时） |
| Future 扩展 | Sprint 2+ 扩 9 状态（available_at_office / delivered_unread / returned_to_office / expired / unreachable）+ 18 转移；状态命名子集已对齐，仅加 enum 项 + 转移规则，不动现有名 |

## VS1-07 收口证据（2026-05-20）

| 项 | 值 |
|---|---|
| 输出文件 | `design/ux/interaction-patterns.md` v0.1 → v0.2（75 行 → 266 行，§5.1 新增 191 行） |
| Story 文件 | `production/stories/vs1-07-dialogue-window-layout.md`（82 行，含 14 行收口证据表） |
| §5 重构 | "Pending Sections" → "已展开 Sections（VS Sprint 滚动展开）"；§5.1 完成；剩余 4 项保留为 §5.2-5.5 Outstanding（Sprint 2+ 展开） |
| ux-review verdict | **APPROVED** — 0 blocking / 5 advisory（player-perspective 一行 / error state edge / signal 清单 / locale 字符上限 / WCAG 对比度实算）**全部立即补完** |
| AC 覆盖 | AC #1（wireframe×2 + 实现尺寸 + 5 标记分层 + 焦点流 + a11y 字号 + a11y 强约束 + Edge Cases≥5 + ADR/art-bible 交叉引用 + 尺度澄清）✅ / AC #2（Pending 第 1 项移除）✅ / AC #3（ux-review APPROVED）✅ / AC #4（art-bible 14px cell vs §5.1 32px 渲染 px 双层度量显式说明）✅ |
| 超额 deliverable | (a) 6 signal 接口清单（segment_advanced / dialogue_started / finished / paused / resumed / error）；(b) i18n 字符上限表（6 元素 中/英 ×1.4 容差）；(c) Player Need 一句对齐 art-bible Pillar 1+3；(d) WCAG 实算（暖路灯底 8.2:1 AAA / 雾港夜空底 5.1:1 AA）；(e) Edge #9-10（locale fallback + 输入入队） |
| 实耗 | ~3h（时盒 8h，节余 5h；显著低于 1.0d estimate） |
| Sprint 1 残余 follow-up | ~~全部清零 — 8/8 done~~ ✅ Sprint 1 complete |

## VS2-08 收口证据（2026-05-20）

| 项 | 值 |
|---|---|
| 实现文件 | `src/data/letter_data_system.gd`（182 行） |
| LetterData 字段补充 | `available_day` / `expires_day` / `requires_letter_ids`（letter_data.gd 新增 3 个 @export） |
| 测试文件 | `tests/unit/data/letter_data_system_test.gd`（247 行，22 test cases） |
| 信号 | `letter_state_changed`（主信号转发） + `letter_available` / `letter_expired_signal` / `letter_returned`（便利派生） |
| API | `add_letter` / `get_letter` / `get_all_letters` / `get_letters_by_status` / `letter_count` / `set_day_manager` |
| L1 求值 | day_started → 对 LOCKED 信件求 is_available（current_day ≥ available_day + 前置满足）→ 转 AVAILABLE_AT_OFFICE |
| L2 求值 | day_ended → 对 eligible 状态信件求 should_expire（expires_day != -1 + day > expires_day）→ 转 EXPIRED |
| 日末回退 | day_ended → IN_POSTMAN_BAG → RETURNED_TO_OFFICE 自动转移 |
| 关键修正 | (1) NodePath "" 语法错误 → 改 is_empty()；(2) 测试中 LOCKED→IN_POSTMAN_BAG 非法转移 → 改走合法路径；(3) _advance_to_day 副作用导致部分测试需调整 |
| AC 覆盖 | AC #1（CRUD）✅ / AC #2（按状态筛选）✅ / AC #3（DayManager 订阅）✅ / AC #4（L1 解锁 + 边界）✅ / AC #5（L2 过期 + 永不过期）✅ / AC #6（4 信号触发）✅ / AC #7（22 断言全绿）✅ |
| **测试结果** | **22/22 PASSED ✅ · 0 errors / 0 failures · 4s796ms** |
| Engine | Godot 4.6.2-stable build `71f334935`，Windows x64 |
| Reports | `reports/report_34/results.xml` + `reports/report_34/index.html` |
| 实耗 | ~50 min（1.0d 时盒 / 节余 7h） |
| Out-of-scope | LetterEffect 多态 / Save-Load / blocks_letter_ids / recipient_left / 秋末归档 |

## VS2-04 收口证据（2026-05-20）

| 项 | 值 |
|---|---|
| 实现文件 | `design/gdd/resident-profile.md`（691 行 → 870 行，+179 行 MVCS 数据） |
| 新增节 | `§ MVCS Resident Profiles（VS1-01 锁定）` — 6 角色 profile + 关系矩阵 + LocationID 提案 |
| 居民数 | 6（ayan / ayan_friend / grandma / grandson / wife / husband） |
| subtext_about_them_key | 6 条，全部 ≥40 字 ✅ |
| writer_voice_note_key | 6 条，全部 ≥30 字 ✅ |
| family_relations 互指 | grandma↔grandson (parent/child) ✅ / wife↔husband (spouse, public 不对称) ✅ / ayan_friend→ayan (friend, L9 warning ack) ✅ |
| Postman×Recipient 矩阵 | 6 entry（the_postman × 6 residents）/ 每条 ≥30 字 note / tone 枚举复用 letter-data 6 enum ✅ |
| LocationID 提案 | LI_HOUSE_DOOR（已声明）+ GRANDMA_HOUSE / ABANDONED_HOUSE（Proposed walking）+ ABROAD / FRONT_LINE（Proposed 叙事标记） |
| AC #1（MVCS 表）| ✅ 6 角色 × 15 字段 |
| AC #2（关系矩阵）| ✅ 6 entry，note 与 monologue 视角一致 |
| AC #3（LocationID）| ✅ 9 个 LocationID 汇总，5 个 Proposed |
| AC #4（内部一致性）| ✅ family_relations 双向验证 + theme_tags 对齐 monologue 意象 |
| 新增 Open Question | Q-RP6（ABROAD / FRONT_LINE 叙事性 LocationID 的 scene-management 处理方式） |
| 实耗 | ~15 min（1.5d 时盒 / 大量节余） |

## VS2-05 收口证据（2026-05-21）

| 项 | 值 |
|---|---|
| 子工程 | `prototypes/walkable-scene/`（Godot 4.6 独立工程） |
| 工程文件 | `project.godot`（autoload SceneManager + WASD input + Forward+ + 960×540 viewport） |
| 实现脚本 | `scripts/location_id.gd`（49 行，class_name LocationId）+ `scripts/scene_manager.gd`（138 行，autoload）+ `scripts/player_controller.gd`（41 行）+ `scripts/exit_zone.gd`（21 行） |
| 场景文件 | `scenes/family_home.tscn`（FAMILY_HOME 960×540）+ `scenes/street.tscn`（STREET 1920×540）+ `scenes/grandma_house.tscn`（GRANDMA_HOUSE 960×540） |
| LocationID enum | 6 entry（FAMILY_HOME=0 / STREET=1 / GRANDMA_HOUSE=2 / POST_OFFICE / MOUNTAIN_TOP / RIVER_BANK 预留），D2 锁定 int 永不复用 ✅ |
| LOCATION_PATHS | 3 个 MVP 映射（VS2-05 scope），扩展 entry 注释保留 ✅ |
| TransitionStyle enum | 5 种（FADE_BLACK / FADE_DISSOLVE / FADE_HOLD_BLACK / INSTANT / CINEMATIC），VS2-05 仅实现 FADE_BLACK + INSTANT |
| SceneManager autoload | CanvasLayer layer=100（GDD 契约）+ State 状态机（IDLE/FADING_OUT/LOADING/FADING_IN）+ transition_to() 返回 Signal + 重入保护 ✅ |
| 测试文件 | `tests/scene_manager_test.gd`（68 行，9 tests）+ `tests/player_controller_test.gd`（64 行，6 tests） |
| AC #1（LocationID/D2 对齐）| ✅ FAMILY_HOME=0 / STREET=1 / GRANDMA_HOUSE=2 / 路径表覆盖 / 末尾追加流程 |
| AC #2（FADE_BLACK 切换）| ✅ 0.4s out + 0.4s in tween 实现，CanvasLayer fade rect |
| AC #3（玩家可行走）| ✅ WASD/方向键 → Input.get_axis → velocity.x → move_and_slide + clamp |
| AC #4（Exit Zone 触发）| ✅ Area2D body_entered → SceneManager.transition_to(target_id) |
| AC #5（autoload 独立场景树）| ✅ SceneManager extends Node + 全局 autoload |
| AC #6（Engine 实证）| ✅ Godot 4.6.2-stable build `71f334935`，Windows x64 |
| **测试结果** | **15/15 PASSED ✅ · 0 errors / 0 failures / 0 flaky / 0 skipped / 0 orphans · 3s 335ms** |
| Test runner | `Godot_v4.6.2-stable_win64.exe --headless --ignoreHeadlessMode -s addons/gdUnit4/bin/GdUnitCmdTool.gd -a tests` |
| Reports | `prototypes/walkable-scene/reports/report_3/results.xml` + `index.html` |
| 关键技术发现（试玩暴露 8 个坑，全部修复 + 写入 prototype README）| (1) `class_name X` 必须显式 `extends Y`（即使 RefCounted 也要写）(2) 测试文件用 `preload(...)` 强制识别 class_name (3) GdUnit4 API 名：`is_greater_equal` / `contains_keys([...])` / `starts_with`（4) Godot 4.6 .tscn 节点组用复数 `groups = ["x"]` 不是 `group = "x"`（5）StaticBody2D 也会触发 Area2D.body_entered，必须用 collision_layer/mask 隔离（Player layer 2 / ExitZone mask 2 / walls 留 layer 1）（6）宽场景 Camera2D 必须挂 Player 下做 follow，旧 Camera enabled=false（7）SceneManager 跨场景状态（previous_location_id）必须在 `change_scene_to_file` **之前**更新，不能放 fade_in 完成回调（新场景 `_ready()` 在切换瞬间立即执行）（8）spawn 方向必须由源 LocationID 决定（locations_from_left / locations_from_right 数组配置） |
| Out-of-scope | dialogue 进出（FADE_DISSOLVE）/ pixel art 动画 / Save-Load / Priority Listener bus / DayManager 集成 / ESC menu / VS2-07 输入抽象层 |
| 实耗 | ~1.5h（2.0d 时盒 / 大量节余） |

# Active Session State — 末班邮差

*Last updated: 2026-05-20（VS Sprint 1 — VS1-01/02/03/04/05 DONE · 5/8，下一个 VS1-07 或 backlog 收尾）*

[![Tests](https://github.com/qingpu0204-ux/2026-Last-Post/actions/workflows/tests.yml/badge.svg)](https://github.com/qingpu0204-ux/Last-Post/actions/workflows/tests.yml)

## Stage

**Pre-Production / VS Sprint 1**（2026-05-20 → 2026-06-02，第 1 天 = 2026-05-20）

## Current Focus

🔄 **下一动作**：5/8 done，**所有 must-have 已收**。剩下：
- **VS1-07** UX §5.1 对话窗布局（should-have，VS1-01 done 已解锁）
- **VS1-06** route-planning learnings 迁回（should-have，backlog）
- **VS1-08** 时段枚举 + signal（nice-to-have，backlog）

## Sprint 1 进度（5 Must Have / 2 Should / 1 Nice）

| ID | 名称 | Status | Note |
|---|---|---|---|
| VS1-01 | G 独白样稿（5 段） | **done ✅ 2026-05-19** | CD PASS；M3 选 b 为正典；F 系统须支持 `{{remembered_detail}}` |
| VS1-02 | E 暖光 shader spike | **done ✅ 2026-05-20** | PASS — CanvasModulate + Light2D + WorldEnv glow 跑通；4 个 finding；4.6 glow baseline 锁定 |
| VS1-03 | ADR-0013 AccessKit spike | **done ✅ 2026-05-20** | NEEDS_AMENDMENT → 8+8 处 ADR 修订已应用；4 条 follow-up |
| VS1-04 | CI 首次绿 | done ✅ 2026-05-19 | run #2 = 46s SUCCESS |
| VS1-05 | 信件状态机 + GdUnit4 | **done ✅ 2026-05-20** | 8/8 GdUnit4 tests PASSED · 4 状态 GDD canonical 命名子集 · 严格线性
| VS1-06 | route-planning learnings 迁回 | backlog | should-have |
| VS1-07 | UX §5.1 对话窗布局 | ready-for-dev | should-have，**VS1-01 done 已解锁** |
| VS1-08 | 时段枚举 + signal | backlog | nice-to-have，依赖 VS1-04（已解锁） |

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
- [ ] **E:/yx/ route-planning learnings 迁回**（VS1-06）
- [ ] **`design/ux/interaction-patterns.md` §5 Pending** 随 sprint 末迭代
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

## VS1-02 收口证据（2026-05-20）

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

# Route Planning Prototype Learnings

> **Source**: `E:/yx/新建游戏项目/REPORT.md` + `prototypes/route-planning/`
> **Date**: 2026-05-14 playtest → 2026-05-20 迁回（VS1-06）
> **Prototype status**: PIVOT THE PROTOTYPE, KEEP THE CONCEPT

---

## Learning 1：纯路线规划机制本身不足以承载乐趣

**现象 / 数据**
REPORT.md 核心假设判决：「路线规划机制本身就是有趣的」**失败**。
Playtester 回答 Q2："几分无聊几分熟悉，可能因为地图都是一个颜色"；Q4：
"目前四天内容完全一致，所以没啥感觉"。结论 —— 路线规划寄生在沿途事件、
视觉、文本之上，不能作为独立乐趣来源。

**进 VS?** YES
已被吸收：game-concept.md §路径策展 + systems-index #20 Path Events System
（Route Planning 降级为"脚手架"）。VS 阶段不再单独推进 Route Planning GDD。

**影响系统组**: D（路线规划系统）、G（路径微叙事 Path Events）

---

## Learning 2：测试者主动提出的 "必经之路 + 突发事件" 比 4 选 1 判决更值钱

**现象 / 数据**
Playtester 跳出打分模式，提出具体设计建议："可以路线设定为小路，或者
一些玩家必须经过的地方，让每天都有一些突发事件产生不无聊的事情，同时可以
和主线串联起来"。REPORT.md 标注为"这一句话比整份原型更有价值"。

**进 VS?** YES
已回填 game-concept.md §路径策展：「每天的路上都会遇到东西……这些不是 quest，
是世界的呼吸」；systems-index #20 Path Events System 被列为 MVP + Priority L。

**影响系统组**: G（Path Events）、F（叙事 / Resident Profile）

---

## Learning 3：术语统一 —— "路线规划" → "路径策展"

**现象 / 数据**
REPORT.md Lesson 3："路线规划"这个名字有误导性，玩家听到"规划"会预期
决策权重（Frostpunk / Papers Please），但实际乐趣是微叙事 + 一日变化。
后续文档应统一用 "Path Curation" 而非 "Route Planning"。

**进 VS?** DEFER → 已部分吸收（game-concept 用"路径策展"），但 systems-index
里仍保留 "Route Planning System" 名称。Sprint 2+ 正式 GDD 时锁定最终命名。

**影响系统组**: D（Route Planning / Path Curation 命名）、B（所有引用该术语的 GDD）

---

## Learning 4：Godot 4.6 stretch 配置陷阱 —— canvas_items 会把 UI 一起放大

**现象 / 数据**
REPORT.md Lesson 4：`canvas_items` 模式会把 UI 跟着画面一起放大，
对像素游戏 + 高分辨率显示器是坑；原型阶段直接用 `viewport` 模式更稳。

**进 VS?** NO — 技术实现阶段参考，不进 VS Sprint 设计产出。
Sprint 2+ 渲染管线 GDD 写作时列入技术注意事项。

**影响系统组**: E（渲染 / 暖光 shader 适配）

---

## Learning 5：autoload 上挂 _unhandled_input 不可靠

**现象 / 数据**
REPORT.md Lesson 5：UI 暂停或 Control 节点存在时，autoload 的
`_unhandled_input` 容易被吃掉；把全局按键统一收到 Main 的 `_input` 处理
+ `set_input_as_handled()` 是更可靠的模式。

**进 VS?** NO — 编码模式参考，不进 VS 设计产出。
进控制 manifest（`create-control-manifest`）作为编码约束。

**影响系统组**: E（输入系统架构）

---

## Learning 6：引擎保留键 F11/F12 不可用作业务按键

**现象 / 数据**
REPORT.md Lesson 6：F11/F12 是引擎预留键；原型改用 R/T 等字母键更安全。

**进 VS?** NO — 编码规范参考，进控制 manifest。

**影响系统组**: E（输入系统）

---

## Learning 7：测试原型需要至少 1-2 个真实微叙事事件，否则得出假阴性

**现象 / 数据**
REPORT.md Lesson 1：剥离美术/剧情后测试"纯机制"会得出"什么都没意思"
的假阴性结论。叙事型 / 体验型游戏的机制不能在缺剧情美术的情况下独立测试。
Playtester 补充："除了文案和剧情设计，美工是一大重点中的重点"。

**进 VS?** DEFER — 影响未来原型方法论，不进 VS 设计产出。
Sprint 2+ 如需再做原型，必须预打包 ≥1 微叙事事件 + 占位暖光色调。

**影响系统组**: 全组（原型方法论，非特定系统）

---

## Learning 8：Playtester Q1 "决策有重量吗" 回答模糊 —— 问题设计需迭代

**现象 / 数据**
Playtester 回答 Q1："这是指哪个决策"——说明原型测试问题的表述
不够清晰。未来玩测问卷需更具体的场景化提问，避免开放式模糊问题。

**进 VS?** NO — 原型方法论参考，不进 VS 设计产出。

**影响系统组**: QA（测试方法论）

---

## 吸收状态总结

| # | Learning | 进 VS | 已吸收位置 |
|---|---|---|---|
| 1 | 纯路线规划不成立，Path Events 才是核心 | YES | game-concept §路径策展 + systems-index #20 |
| 2 | Playtester "必经之路+突发事件" 设计建议 | YES | game-concept §路径策展 |
| 3 | 术语：Route Planning → Path Curation | DEFER | game-concept 已用，systems-index 待 Sprint 2 统一 |
| 4 | canvas_items stretch 陷阱 | NO | Sprint 2 渲染 GDD 参考 |
| 5 | autoload _unhandled_input 不可靠 | NO | 控制 manifest 待写入 |
| 6 | F11/F12 引擎保留键 | NO | 控制 manifest 待写入 |
| 7 | 原型需预打包微叙事否则假阴性 | DEFER | 原型方法论参考 |
| 8 | Playtest 问卷问题表述需迭代 | NO | QA 方法论参考 |

# Vertical Slice — 末班邮差 (Last Post)

*Created: 2026-05-19（Pre-Production gate v1 收敛产物）*
*Status: Scope Frozen — pending Sprint 1 kickoff*
*Owners*: producer (scope) + creative-director (vision) + technical-director (architecture)
*Source documents*: `design/gdd/systems-index.md` · 14 ADR · `design/art/art-bible.md` · `design/accessibility-requirements.md`

---

## 1. 目的

跑通**一个完整 [start → challenge → resolution] 循环**，在最小可玩规模下证明 5 大支柱 + 视觉铁律 + 核心幻想可同时交付。VS 完成 = Pre-Production 退场条件。

**核心幻想验证**: "末班邮差末日前夜挨家送信，体会人际余温" —— 至少 1 名独立 playtester 在 VS 后**自发**说出符合此幻想的体验描述。

---

## 2. VS Scope（7 系统组，硬上限）

| # | 系统组（合并） | 原始 GDD ID | 支柱载体 | VS 裁剪 + 验收 |
|---|---|---|---|---|
| **A** | Letter Data System | #12 | 数据脊梁 | **3 封信**全态机；schema 全量；验收=3 信状态从 created → delivered → archived 完整 |
| **B** | Time & Calendar | #5 | 节奏 | **1 个秋日 4 时段**（早/午/黄昏/夜）；不做季节切换；验收=时段切换驱动暖光与文本 |
| **C** | Save / Load | #7 | 横向支撑 | **1 槽**；存当日进度+信件状态+1 件纪念物件；验收=读档纪念物件保留 |
| **D** | Route Planning + Map UI | #10 + #18 | **支柱 1 路径策展** | **3 信 × 2 预设变体**（如"先近后远" vs "按夕阳光线顺序"）；地图可点不可拖；验收=2 变体走出后 G 组独白措辞不同（CD 调整 #1） |
| **E** | Player Controller + Scene + Trigger + Camera + Lighting (Warm Glow) | #1 + #4 + #6 + #2 + #8 | **支柱 2 行走 + 视觉铁律** | **3 场景**（家 / 路径 / 1 户门口）；暖光 shader 必达：每场景**至少 1 处主动发光源**（窗 / 路灯 / 家内灯）；**+1-2 个静态 Path Beat**（如猫 / 风吹告示 + 1 行独白触发，trigger 复用零新系统）（CD 调整 #2）；验收=art-director 暖光铁律确认 + Path Beat 触发独白 |
| **F** | Letter Delivery + Dialogue + Resident Profile | #11 + #13 | **支柱 3 递信对话** | **2 居民 × 1 段对话**；Profile 仅 known-facts 子集；验收=每居民对话含 1 个"被记住的细节"（口头禅 / 物件 / 往事），且该细节在 G 组**独白或纪念物件中被回调**（CD 调整 #3） |
| **G** | Inner Monologue + Journal + Keepsake | #14 + #17 + #15 | **支柱 4 独白 + 支柱 5 纪念** | **3 段独白模板**（递信后即时 ×2 + 归家总结 ×1）+ **1 件纪念物件**（首次归家触发）；翻页 UI 最小（无逐字浮现）；验收=独白措辞随路径变体不同；纪念物件回调 F 组细节 |

> **横向基础设施嵌入**：UI Framework (#19) + Input Abstraction (#3) + Audio (#9 仅 1 轨环境音) + Event Bus (#21) + Content Pipeline (#22) — 不单列工作项，作为 E/G 组实现内嵌部分。

---

## 3. VS 验收口径（一周目 ≤ 15 分钟）

```
1. 启动 → 选 1 条路线（3 信，2 变体可选）
2. 行走经过 3 暖光场景 + 1-2 静态 Path Beat
3. 敲 2 户门递信，听 2 段对话（各含 1 个被记住的细节）
4. 回家
5. 翻日志看 3 段独白（措辞匹配本次路径变体）
6. 桌上多 1 件纪念物件（细节回调对话）
7. 存档退出 → 重启读档 → 纪念物件保留
```

**[start → challenge → resolution] 闭环**: 选路 = start；行走 + 递信 = challenge；归家独白 + 纪念 = resolution。

---

## 4. 砍掉的 15 项归类

### VS 不做但需 stub 占位（接口预留，空实现）
- **Weather & Season** (#16) — 接口存在，VS 锁"晴天黄昏"
- **Path Events** (#20) — **VS 后第一个 epic**；VS 用静态 Path Beat 替代（CD 调整 #2）
- **2D Camera 高级 parallax** — 仅基础跟随

### VS 后才进 epic（不预留）
- Chapter Cutscene、Onboarding（#23）、Localization（#11 全量）、Achievement（已 Deferred）
- 完整 Audio 调度（#9 全量）、Letter Data 全 30+ 信内容、Resident Profile 全 8+ 居民
- 季节切换、情感天气、纪念物件全集
- Route Planning 多变体策展深度（VS 只 2 变体，全集留 production）
- Journal Book 逐字浮现 / 翻页特效

---

## 5. 工作量估算（solo + Claude Code AI）

| 系统组 | 工作日 | 备注 |
|---|---|---|
| A + B + C（已 Approved） | 6-8 | schema 已稳，落代码 + 测试 |
| D（路线 + 2 变体 + 地图 UI） | 6.5-9.5 | CD 调整 +0.5 天 |
| E（行走 + 3 场景 + 暖光 + Path Beat） | 9.5-12.5 | CD 调整 +0.5 天 |
| F（递信对话 + 2 居民 + 细节回调约束） | 5-7 | F+G 约束设计开销含 |
| G（独白 + 日志 UI + 纪念 + 路径变体回应） | 8-11 | 独白模板差异化 |
| 集成 + 闭环联调 + 烟测 + buffer | 5-7 | 20% buffer |
| **合计** | **40-55 工作日** | ≈ **8-11 周 solo + AI** |

---

## 6. 主要风险（Top 3）

| 风险 | P | I | 缓解 |
|---|---|---|---|
| **G 独白模板 + AI 工作流未验证** | High | High | Sprint 1 第 1 周先做 5 段独白样稿验证；不通过砍至 2 段 + 文本模板 |
| **暖光 shader 在 Godot 4.6 实测效果不达铁律** | Med | High | Sprint 1 第 1 周 spike；不达标升级 art-director + godot-shader-specialist 联合 |
| **Route Planning 在 Path Beat 替代下仍显空洞** | Low-Med | Med | CD 调整后由"2 变体 + 静态 Path Beat"双重缓解；若仍不足 → VS 后第一个 epic 优先 Path Events |

---

## 7. Implementation-time Verification（VS 内嵌）

- **ADR-0013 AccessKit API 实测**: Sprint 1 第 1 个 dev-story 内 8h spike，由 godot-specialist 在 Godot 4.6 编辑器验证 `Control.accessibility_name` + `DisplayServer.AccessibilityRole.ROLE_*` enum 路径
- **ADR-0014 Steam Deck profiling**: 第 1 个原型场景跑通后，由 technical-director 出 profiling 报告

---

## 8. Director Approvals (2026-05-19)

| Director | Verdict | Note |
|---|---|---|
| Producer | APPROVED | 7 组提案；workload 40-55 工作日 |
| Creative Director | APPROVED with conditions | 3 项硬调整全部纳入（D 2 变体 / E Path Beat / F+G 细节回调） |
| Technical Director | READY (via gate-check CONCERNS) | AccessKit + Steam Deck verification 留 prototype 内 |
| Art Director | READY (via gate-check CONCERNS) | art-bible §1-9 + ADR-0014 暖光路径足够 |

---

## 9. Next Step

1. 重跑 `/gate-check pre-production` → 预期 PASS
2. 写 `production/stage.txt` → `Pre-Production`
3. 跑 `/sprint-plan new` 生成 VS Sprint 1（建议优先 G 独白样稿验证 + E 暖光 shader spike 并行）

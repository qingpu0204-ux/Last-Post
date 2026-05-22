# VS1-07 — UX patterns §5.1 对话窗布局初稿

| Field | Value |
|---|---|
| Type | UI / Visual spec（无代码） |
| Priority | Should Have |
| Estimate | 1.0 工作日（时盒 8h，目标 ~6h） |
| Status | **done ✅ 2026-05-20**（ux-review APPROVED + 5 advisory 全补） |
| Owner | game-designer |
| Sprint | 1 |
| Dependencies | VS1-01 done（独白样稿 5 段呈现层标记锁定） |

## GDD / ADR References
- `design/ux/interaction-patterns.md` §1-§4（已锁原则 / 6 主交互动词 / 焦点高亮）+ §5 Pending 第 1 项（本 story 展开）
- `design/narrative/monologue-samples-s1.md` §呈现层标记（5 类：`[场景]/[NPC动作]/[NPC对话]/[独白]/[独白/拟向]`，M1-M5 全用例）
- `design/accessibility-requirements.md` §字号 / §subtitle-on / §subtitle speaker ID / §reading time
- `design/art/art-bible.md` §7.4 Typography / §7.5 UI 动画 / §7.6 UX 可读性
- `docs/architecture/adr-0013-ui-architecture-accessibility.md`（dual-focus / FocusRouter / accessibility_name + tr() / 3 套 Theme 75-100-150%）
- `docs/architecture/adr-0014-2d-warm-glow.md`（蜡烛金 #FFCD5A 焦点环 / 暖光不能压字幕）
- `docs/architecture/adr-0009-dialogue-resume-carve-out.md`（暂停后 dialogue 恢复点）

## 上下文 / Why
对话窗是 G 独白 + F 递信对话两个核心叙事系统的呈现壳。VS1-01 锁定 5 类呈现层标记后，必须给程序员一份可直接落 Control 节点 + Theme + FocusRouter 的"蓝图"，否则 Sprint 2 F/G 实现起跑时会反复回头改 UI。本 story 不写代码，只产出 spec。

## Acceptance Criteria
1. `design/ux/interaction-patterns.md` §5.1 展开为正式 spec，包含：
   - **Wireframe ASCII × 2**（1920×1080 PC 横版 + 1280×800 Steam Deck 变体）
   - **实现尺寸表**（每个区块的像素坐标 + 尺寸 @1080p + 锚点）
   - **5 类呈现层标记的视觉分层规则**（字体/颜色/位置/装饰，对齐 monologue-samples-s1）
   - **焦点流文字描述**（进入 → 推进 → 暂停-ADR-0009 → 退出，含 dual-focus 行为）
   - **a11y 字号表 × 3 套 Theme**（75/100/150%）
   - **a11y 强约束清单**（drop shadow / 居民名 prefix / accessibility_name + tr() / accessibility_live polite / FocusRouter 接管）
   - **Edge Cases ≥ 5 条**（空段、极长段、过场中暂停、M4 拟向、`{{remembered_detail}}` 占位、Steam Deck 7" Theme）
   - **与 ADR / art-bible 的交叉引用**（更新 §6 表）
2. §5 Pending Sections 列表移除第 1 项；剩余 4 项保留为 §5 Outstanding
3. ux-review 出 **APPROVED** 或 **NEEDS REVISION** 书面 verdict（NEEDS REVISION 视情况进 Sprint 2 follow-up）
4. art-bible §7.4 / a11y §字号 二者尺度差异（pixel-cell 14px vs 渲染屏 32px）在 spec 内有显式换算说明，避免后续读者误读

## Test Evidence
- **Type**: UI / Visual spec
- **Sign-off gate**: ADVISORY — ux-review APPROVED 即可
- **Evidence path**: `production/qa/evidence/`（如 ux-review 输出独立报告）
- **Coverage**: 5 呈现层标记 × 3 套 Theme 字号 × 2 wireframe 变体

## Implementation Notes
- 本 story 仅写 markdown spec，不动 .gd / .tres / .tscn
- ASCII wireframe 用等宽对齐；每区块标 [区块名 W×H @x,y] 注释
- 5 标记视觉分层必须能在灰度 / 单色显示器下区分（不靠颜色单独承载语义 — a11y）
- 居民色 10 居民独立色 + 名字双重区分（具体 10 色由后续 character art 锁定，本 spec 只规定"色相差 ≥30°"约束）
- 字号表三档比例严格 0.75 / 1.00 / 1.50（与 ADR-0013 Theme 三档对齐）
- 暂停行为引用 ADR-0009 dialogue resume — 不在本 spec 内重复定义恢复算法

## Files to Create / Modify
- `design/ux/interaction-patterns.md`（修改 §5 + 新增 §5.1，更新 §6 交叉引用）
- 可能新增 `production/qa/evidence/vs1-07-ux-review-2026-05-20.md`（ux-review 输出）

## Edge Cases to Cover
（列入 §5.1 内，story 此处仅占位）

---

## 收口证据（2026-05-20）

| 项 | 值 |
|---|---|
| 输出文件 | `design/ux/interaction-patterns.md` v0.1 → v0.2（75 行 → 266 行，§5.1 展开 191 行新增） |
| §5 重构 | "Pending Sections" → "已展开 Sections（VS Sprint 滚动展开）"；§5.1 完成；Outstanding 4 项保留为 §5.2-5.5 待 Sprint 2+ 展开 |
| §6 交叉引用更新 | + 5 呈现层标记（指向 monologue-samples-s1）+ ADR-0009 dialogue 暂停恢复（2 行新增） |
| AC #1 wireframe×2 | ✅ §5.1.1（1920×1080 PC）+ §5.1.2（1280×800 Steam Deck） |
| AC #1 实现尺寸表 | ✅ §5.1.3 — 7 区块 × (节点类型 + W×H + 锚点 + Layer) |
| AC #1 5 标记视觉分层 | ✅ §5.1.4 — 5 标记 × (字体/颜色/装饰/位置/屏阅器 prefix)；3 通道独立承载语义（字体/位置/装饰），不靠颜色 |
| AC #1 焦点流 | ✅ §5.1.6 — 探索→对话→推进→末段→fade out + 暂停分支（ADR-0009 dialogue-resume） |
| AC #1 a11y 字号 | ✅ §5.1.5 — 3 套 Theme (75/100/150%) × 6 元素 |
| AC #1 a11y 强约束 | ✅ §5.1.7 — 8 条强制（含 WCAG 8.2:1 AAA / 5.1:1 AA 实算） |
| AC #1 Edge Cases | ✅ §5.1.8 — 10 条（≥5 要求超额 100%） |
| AC #1 ADR/art-bible 交叉引用 | ✅ §6 更新；ADR-0009/0013/0014 + art-bible §4/§7.4/§7.5/§7.6 + accessibility-requirements + monologue-samples-s1 全引用 |
| AC #2 Pending 第 1 项移除 | ✅ 原 §5 Pending 5 项 → 已展开 §5.1 + Outstanding §5.2-5.5 |
| AC #3 ux-review verdict | ✅ **APPROVED**（0 blocking / 5 advisory 全补）— 见本会话 ux-review 输出 |
| AC #4 尺度差异澄清 | ✅ §5.1.5 注释段：art-bible 14px cell size vs §5.1 32px 渲染 px 双层度量显式说明 |
| 超额 deliverable | (a) Signal 接口清单（6 signal，§5.1.9）；(b) Localization 字符上限表（6 元素 中/英×1.4 容差，§5.1.5）；(c) Player-perspective Need 一句（§5.1 Scope 段）；(d) WCAG 对比度实算（§5.1.7 #3）；(e) Edge #9-10（error state + 输入入队） |
| 实耗 | ~3h（时盒 8h，节余 5h；显著低于 1.0d estimate） |
| Sprint 1 follow-up | (无 — 5 advisory 已全补；Open Questions Q1/Q2 列入 §5.1.10 不阻塞，进 Sprint 2 a11y user testing） |

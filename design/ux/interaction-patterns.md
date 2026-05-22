# 末班邮差 — Interaction Pattern Library

*Version: v0.1（骨架）— 2026-05-19*
*Status: Initialized for Pre-Production gate；随 VS 第 1 个 sprint 迭代*
*Scope*: 键鼠主交互（Primary）+ 手柄部分支持（Steam Deck 友好）
*Engine context*: Godot 4.6 — `InputAbstraction` autoload（ADR-0002 amendment）统一动作映射

---

## 1. 设计原则

1. **温度优先**: 任何交互的视觉/触觉反馈必须服从 art-bible §1 铁律「一切都必须发光」—— 高亮、确认、互动焦点均用暖光（蜡烛金 `#FFCD5A` 系）。
2. **走路游戏节奏**: 无 QTE、无连击、无瞄准；输入响应≥ 50 ms 即可，重在**视觉缓冲与情绪过渡**。
3. **双输入对等**: 键鼠是主优化目标，但手柄全程可达（Steam Deck）。任何键鼠独占功能（如悬停 tooltip）必须在手柄给出等价模式（焦点 + 长按）。
4. **可访问性 Standard tier**: 所有可交互元素满足 ADR-0013 焦点环 + 字号缩放 + accessibility_name 暴露。

---

## 2. 主交互动词（VS 必锁 6 个）

| # | 动词 | 含义 | 键鼠 | 手柄 | UI 反馈（视觉 + 音效） |
|---|---|---|---|---|---|
| 1 | **行走** | 角色移动 | WASD / 方向键 | 左摇杆 | 脚步声轨；角色暖光跟随焦点不变 |
| 2 | **互动 / 确认** | 敲门、捡纪念物、对话推进 | E / 鼠标左键（场景对象） / Enter（UI） | A 键 / South | 目标暖光晕脉动 1 次；轻 chime |
| 3 | **查看 / 检视** | 长按看说明、信件详读 | 鼠标悬停 / 长按 E | 长按 A / 右扳机 | 目标轻微 outline glow + 文本浮现 |
| 4 | **返回 / 取消** | 退出对话、关菜单、取消选择 | Esc / 鼠标右键 | B 键 / East | 焦点环淡出；轻退出音 |
| 5 | **打开日志本** | 主菜单外的唯一 UI 入口 | J / Tab | Y 键 / North | 翻页声 + 灯下蜡烛点亮过渡 |
| 6 | **菜单 / 暂停** | 系统菜单 + 存档 | Esc（场景外）/ M | Start / Menu | 渐暗 + 暖光残留 1 灯 |

> **VS 后补**：路线规划 UI 内的 "拖拽路径节点"（暂用"点击 + 确认"替代，简化）；"快进时段"（VS 用 Time & Calendar 自动推进，无玩家加速）。

---

## 3. 焦点与高亮模式

- **场景内可交互对象**：默认 0 描边；进入触发范围 → 暖光晕（`#FFCD5A` α=0.4，呼吸 2s 周期）；按下互动键 → 暖光晕脉动 1 次后回归常态。
- **UI 焦点环**（ADR-0013 强约束）：FOCUS_ALL 模式下任意控件可被键盘/手柄聚焦；焦点环 = 蜡烛金 2px outline + 内描边 1px 加深暖。
- **对话推进**：当前说话人头像微浮（+2px Y），文本逐字浮现（VS 不做逐字效果，整段直出）。

---

## 4. 模式约束（VS 阶段禁项）

- ❌ 无右键菜单（保留鼠标右键 = 返回）
- ❌ 无悬停延迟 tooltip（用查看动词显式触发）
- ❌ 无 drag-and-drop（路线规划用点击式）
- ❌ 无双击（避免与手柄不对等）
- ❌ 无组合键（避免 Steam Deck 不便）

---

## 5. 已展开 Sections（VS Sprint 滚动展开）

### 5.1 对话窗口布局（VS1-07 / 2026-05-20）

**Scope**: 递信对话（F 系统）+ 内心独白（G 系统）共用同一对话窗壳，由 5 类呈现层标记区分内容种类（详见 `design/narrative/monologue-samples-s1.md`）。

**玩家视角的目的（Player Need）**：玩家到达对话时想要 — (a) **看清谁在说话 / 说了什么 / 我心里在想什么**（5 标记视觉分层）；(b) **自己掌控推进节奏**（按 E/A 触发，不自动滚动）；(c) **随时能暂停**（ADR-0009 dialogue-resume）。三项需求服务于 art-bible Pillar 1（慢下来）+ Pillar 3（邮差有灵魂）。

#### 5.1.1 屏幕分区与 Wireframe（1920×1080 PC 横版）

```
+----------------------------------------------------------------------+
|                                                                      |
|                       [游戏画面 / 探索区域]                          |
|                              （1920 × 720）                          |
|                                                                      |
+----------------------------------------------------------------------+
|  [场景条] 雾港老街 · 黄昏    W=1760 H=24 @80,760                     |
+----------------------------------------------------------------------+
|  +--------+  +-----------------------------------------+  +-------+ |
|  |        |  | (NPC动作) 阿岩开了半扇门，没让进         |  |       | |
|  | [头像] |  |                                          |  | 设置  | |
|  | 160×160|  | 阿岩：你也只能送到这儿了吧。            |  | gear  | |
|  | @100,  |  |  ↑ 居民色名签 prefix + 32px 主字幕      |  |40×40  | |
|  | 800    |  |                                          |  |@1840, | |
|  |        |  | [独白] 灯亮了。最后一封要快点送完。    |  | 800   | |
|  |        |  |  ↑ 左侧蜡烛金 2px bar + 28px 字号       |  |       | |
|  +--------+  +-----------------------------------------+  +-------+ |
|              [文本区 W=1440 H=200 @280,800]                         |
|                                                              ▸ E   |
+----------------------------------------------------------------------+
                            ▲ 对话窗壳 W=1760 H=280 @80,760
```

> **关键**：对话期间游戏画面**不暂停渲染**（Pillar 1 慢下来 — 雾笛/灯光继续呼吸），仅冻结玩家移动输入。

#### 5.1.2 Steam Deck 800p 变体（1280×800）

```
+--------------------------------------------------------------+
|                                                              |
|              [游戏画面]  1280×520                            |
|                                                              |
+--------------------------------------------------------------+
| [场景条]  W=1200 H=18 @40,540                                |
+--------------------------------------------------------------+
| +------+ +-------------------------------------+ +--------+ |
| |[头像]| |(NPC动作) ...                        | | 设置   | |
| |120×  | | 阿岩：...                           | | 32×32  | |
| |120   | | (24px subtitle = a11y 字号下限)     | |@1216,  | |
| |@40,  | |                                     | | 540    | |
| |560   | | [独白] ...                          | |        | |
| +------+ +-------------------------------------+ +--------+ |
|          [文本区 W=1040 H=160 @180,560]              ▸ A    |
+--------------------------------------------------------------+
                  ▲ 对话窗壳 W=1200 H=220 @40,540
```

> **Steam Deck 自动加载 75% Theme**（24px subtitle = 物理 16px @ 1m 视距，符合 a11y §字号下限 + Steam Deck Verified）。

#### 5.1.3 实现尺寸表（@1080p / 100% Theme，单位 px）

| 区块 | 节点类型 | W × H | 锚点 (x, y) | Layer |
|---|---|---|---|---|
| 对话窗壳（DialogueRoot） | PanelContainer | 1760 × 280 | 80, 760 | CanvasLayer +5 |
| 场景条（SceneStrip） | Label | 1760 × 24 | 80, 760 | DialogueRoot 顶 |
| 头像区（PortraitFrame） | TextureRect + Border | 160 × 160 | 100, 800 | DialogueRoot 左 |
| 文本区（TextBody） | RichTextLabel (BBCode) | 1440 × 200 | 280, 800 | DialogueRoot 中 |
| 推进提示（AdvanceHint） | HBoxContainer + Label + Icon | 80 × 40 | 1800, 1040 | DialogueRoot 右下 |
| 设置 gear（SettingsGear） | TextureButton | 40 × 40 | 1840, 800 | DialogueRoot 右上 |
| 半透 box（SubtitleBackdrop） | ColorRect α=0.55 #1A140B | 1440 × 200 | 280, 800 | TextBody 之下 |

> **暖光不压字幕**（ADR-0014 + a11y §subtitle）：`SubtitleBackdrop` 在 `TextBody` 之下、`SceneStrip` 之上，alpha 0.55 黑暖底强制隔离场景暖光辐射。

#### 5.1.4 5 类呈现层标记的视觉分层规则

| 标记 | 字体 | 颜色 | 装饰 | 位置 | 屏阅器 prefix |
|---|---|---|---|---|---|
| `[场景]` | 手写感 Cubic 11 **斜体** | 烟褐 `#4A3C2E` | 上下 1px hairline `#4A3C2E` α=0.6 | 场景条独立显示 | `tr("scene_label")` "场景：" |
| `[NPC动作]` | 手写感正体 | 中度褐 `#6B5742` | 圆括号 `（…）`包裹 | 文本区上 1 行，缩进 24px | `tr("npc_action_label")` "动作：" |
| `[NPC对话]` | 手写感正体 | 深褐 `#2B2319` | 居民色名签 prefix（居民色 16×16 圆点 + 名 + 关系） | 文本区主体 | 居民名 + "说：" |
| `[独白]` | 手写感正体 | 深褐 `#2B2319` + 段首蜡烛金 `#B88A3E` underline | 左侧蜡烛金 2px vertical bar | 文本区主体 | `tr("inner_monologue_label")` "心想：" |
| `[独白/拟向]` | 手写感 **斜体** | 同上 + 段首烫金 `#B88A3E` 加深 | 左侧蜡烛金 2px bar + 右上 `→ 你` 16×16 icon | 文本区主体 | `tr("toward_you_label")` "对你说：" |

> **不靠颜色单独承载语义**（a11y）：5 标记的差异在**字体形态（斜/正/带 bar）+ 位置（条/缩进/主体）+ 装饰**三个独立通道，色盲玩家与单色显示器下仍可区分。

#### 5.1.5 字号表（3 套 Theme @1080p）

| 元素 | 75% Theme | **100% Theme（默认）** | 150% Theme | 来源约束 |
|---|---|---|---|---|
| `[NPC对话]` 主字幕 | 24px | **32px** | 48px | a11y `Minimum text size — subtitles` |
| `[独白]` / `[独白/拟向]` | 21px | **28px** | 42px | a11y `Minimum text size — Inner Monologue` |
| `[NPC动作]` | 18px | **24px** | 36px | 与 menu UI 同档 |
| `[场景]` 场景条 | 18px | **24px** | 36px | 与 menu UI 同档 |
| 居民名签 prefix | 18px | **24px** | 36px | a11y `Subtitles — speaker ID` |
| 推进提示 ▸ | 15px | **20px** | 30px | UI 控件 |

> **尺度澄清（避免误读）**：art-bible §7.4 列 "居民对话 14px / 正文 16px" 是**像素字体 cell size**（Cubic 11 raw glyph 高度 11px + 行距 ≈ 14-16px raw cell）。本表的 32px / 28px 等是**渲染到 1080p 屏幕后的有效 px**，由 `Theme.set_default_font_size()` × `Cubic 11 BMFont scale` 得到。两者不矛盾，分别管"字体资源"与"渲染显示"。

##### Localization 字符上限（i18n 约束）

| 文本元素 | 中文上限 | 英文上限（×1.4 扩展容差） | tr() key |
|---|---|---|---|
| 场景条 | ≤ 14 字 | ≤ 20 字符 | `scene_label_*` |
| 居民名签 prefix（含关系） | ≤ 8 字 | ≤ 12 字符 | 各居民独立 key |
| 屏阅器 prefix（"场景：" / "动作：" / "心想：" / "对你说："） | ≤ 4 字 | ≤ 6 字符 | `scene_label` / `npc_action_label` / `inner_monologue_label` / `toward_you_label` |
| 推进提示标签 ▸ E / A（提示文本部分） | 1 字 | ≤ 2 字符 | 隐式：直接显示按键 glyph |
| `[NPC对话]` 主字幕单段 | ≤ 60 字 / 2 行 | ≤ 90 字符 / 2 行 | dialogue 内容 key |
| `[独白]` 主体单段 | ≤ 50 字 / 2 行 | ≤ 75 字符 / 2 行 | monologue 内容 key |

> 超长内容按 edge #2（极长段 >3 行）触发"更多 ▾"展开。英文容差 ×1.4 来自 i18n 通用估值（中→英膨胀 30-40%）。

#### 5.1.6 焦点流（Focus Flow）

```
[探索态]
  └─ 玩家按 E / A 触发 NPC 互动
        ↓ fade in 200ms（art-bible §7.5）
[对话态 — 段 1]
  ├─ DialogueRoot 整段直出（VS 不做逐字效果，§3 已锁）
  ├─ AdvanceHint ▸ 闪现（呼吸 2s 周期 同 §3）
  ├─ FocusRouter（ADR-0013）：
  │    POINTER 模式 → AdvanceHint.focus_mode = FOCUS_CLICK；鼠标 hover 在 SettingsGear 独立焦点（dual-focus）
  │    KEYBOARD_GAMEPAD 模式 → AdvanceHint.focus_mode = FOCUS_ALL；焦点环锁定 AdvanceHint，不被鼠标抢走
  └─ 玩家按 E / A → 段 1 文本区清空 → 切段过渡 100ms → 段 2 渲染
        ↓
[对话态 — 段 2 / N]（重复）
        ↓
[末段] 玩家按 E / A → fade out 200ms → DialogueRoot 隐藏 → 焦点回探索态

[暂停分支 — 任意段]
  玩家按 Esc / B
    └─ ADR-0009 dialogue-resume：
         保存 (dialogue_id, segment_index, segment_text_pos) → 暂停菜单覆盖
         恢复 → 从同段同位置无缝继续，不重播段首
```

#### 5.1.7 a11y 强约束清单（实现强制）

1. `DialogueRoot.accessibility_name = tr("dialogue_window")` —— ADR-0013 D-4 amendment 强制 `tr()`
2. `TextBody.accessibility_live = "polite"` —— 段切换时屏阅器自动播报新内容
3. `SubtitleBackdrop` α ≥ 0.55 —— 强制对比度，避免场景暖光底色冲撞字幕。**WCAG 对比度估算**（深褐文本 `#2B2319` vs 暖底 `#1A140B` α=0.55 叠加在最坏底图上）：
   - 暖路灯底图（RGB ≈ 240, 200, 130）→ 叠加后 ≈ RGB 87, 70, 41 → 与文本对比度 ≈ **8.2:1（AAA）** ✅
   - 雾港夜空底图（RGB ≈ 40, 35, 30）→ 叠加后 ≈ RGB 30, 26, 21 → 与文本对比度 ≈ **5.1:1（AA）** ✅
   - Sprint 2 实测后用实际渲染采样值替换 placeholder（保留 AA 5.1:1 兜底）
4. 居民色名签 10 居民独立色，**两两色相差 ≥ 30°**（色盲安全），且名 + 16×16 圆点双重承载
5. `AdvanceHint` 在 KEYBOARD_GAMEPAD 模式获得 `FOCUS_ALL`，焦点环 = 蜡烛金 2px outline（§3 + ADR-0014）
6. `SettingsGear` 仅 POINTER 模式可见（避免手柄玩家误聚焦），手柄玩家通过暂停菜单进设置
7. UI 动画 fade ≥ 200ms（art-bible §7.5）；reduced motion 模式下 fade 改为瞬切（duration = 0）
8. `[场景]` `[NPC动作]` 文本不接收屏阅器 polite 播报（仅在玩家显式查看时播报，避免 verbose）

#### 5.1.8 Edge Cases

| # | 场景 | 处理 |
|---|---|---|
| 1 | 空段（content 为空字符串） | 跳过段，不渲染空对话框，直接进下一段 |
| 2 | 极长段（>3 行 @100% Theme） | 自动截断为 3 行 + ▸ 替换为 "更多 ▾"；按下展开为可滚动 RichTextLabel；不分页（避免上下文丢失，符合 a11y §reading time） |
| 3 | 过场中按 Esc / B | 触发 ADR-0009 dialogue-resume 暂停（**不允许跳过对话**），恢复后从同段同位置继续 |
| 4 | M4 拟向 "你" 段 | `[独白/拟向]` 斜体 + 右上 `→ 你` icon；屏阅器 prefix `tr("toward_you_label")` "对你说：" |
| 5 | F 系统 `{{remembered_detail}}` 占位 | 渲染前替换；若 detail 为空，G 组在 `monologue_data.tres` 提供 fallback 文本（本 spec 不定义 fallback 内容，仅约束渲染层必须查 fallback） |
| 6 | Steam Deck 7" 自动适配 | 启动时检测分辨率 ≤ 1280×800 → 自动加载 75% Theme + 切到 800p 变体 wireframe；玩家可在设置内手动覆写 |
| 7 | 字号 150% + 长 NPC 名 | 居民名签 prefix 自动 ellipsis 至首个全名词，hover/查看动词显示完整 |
| 8 | 玩家按住推进键不放 | 不快进；推进键为 trigger 而非 hold；hold-to-skip 列入 a11y `Hold-to-press alternatives` Sprint 2 follow-up |
| 9 | `dialogue_data.tres` 加载失败 / locale key 缺失 | 错误状态：(a) locale fallback 链 — 缺失 → 英文 → 显式 `[missing: key_name]`（仅 debug 模式可见，release 直接显示英文）；(b) data corrupt → 跳过该 dialogue 段 + 写 ERROR 级日志 + emit `dialogue_error(dialogue_id, reason)`，玩家无声进入下一段，不阻塞流程 |
| 10 | 极慢渲染（Steam Deck 启动瞬间 + Theme 切换） | 对话窗 fade in 期间收到下一段推进输入 → 入队但不显示；fade in 完成后立即处理队列（避免输入丢失） |

#### 5.1.9 实现 Hint（给 Sprint 2 程序员）

- `DialogueRoot` 节点结构：`PanelContainer > VBoxContainer > [SceneStrip, HBoxContainer > [PortraitFrame, RichTextLabel, AdvanceHint]]` —— 用 SizeFlags 而非硬编码 anchor，便于 75/150% Theme 自动重排
- `RichTextLabel.bbcode_enabled = true` —— 5 标记用 `[color]` `[i]` `[font_size]` BBCode 控制（不要写 5 个独立 Label）
- 居民色 10 色 + 圆点 spritesheet 由 character art 出图，本 spec 只锁结构
- 暂停恢复点存档字段由 ADR-0009 主导，本 spec 不定义 schema

##### Signal 接口（DialogueRoot 必须暴露）

| Signal | 参数 | 触发时机 |
|---|---|---|
| `segment_advanced` | `(index: int, total: int)` | 玩家按 E/A 切到下一段时（含末段→fade out 触发） |
| `dialogue_started` | `(dialogue_id: String)` | DialogueRoot fade in 完成、第 1 段渲染时 |
| `dialogue_finished` | `(dialogue_id: String)` | 末段 fade out 完成、DialogueRoot 隐藏前 |
| `dialogue_paused` | `(resume_token: Dictionary)` | 玩家按 Esc/B 触发暂停时；token = ADR-0009 定义的 (dialogue_id, segment_index, segment_text_pos) |
| `dialogue_resumed` | `(resume_token: Dictionary)` | 暂停菜单退出、对话恢复时 |
| `dialogue_error` | `(dialogue_id: String, reason: String)` | edge #9 触发（数据缺失/损坏） |

#### 5.1.10 Open Questions（不阻塞 ux-review，进 follow-up）

- Q1: M4 拟向 icon `→ 你` 是否需要在屏阅器同步播报，还是仅 prefix 文本承载？(待 a11y user testing)
- Q2: 极长段"更多 ▾"展开是否触发自动播报全文（live = assertive），还是仍 polite 等玩家显式查看？(待 ux-review 决定)

---

### Outstanding Pending Sections（VS 第 2+ sprint 内迭代补全）

- §5.2 日志本翻页交互（页签 / 章节切换 / 搜索）
- §5.3 路线规划 UI 细则（节点选择/确认/重置）
- §5.4 存读档 UI 模式
- §5.5 可访问性附录（按键重映射 UI、字号 slider、reduced motion 触发点）

---

## 6. 与 ADR / art-bible 的交叉引用

| 主题 | 来源 |
|---|---|
| Autoload + 输入抽象 | ADR-0002 (Amended), ADR-0003 |
| UI 焦点 + 无障碍 | ADR-0013 |
| 暖光高亮色 | art-bible §4 + ADR-0014 |
| 字号缩放 | accessibility-requirements.md（Standard tier） |
| 字体（Cubic 11） | art-bible §7.4 |
| 5 呈现层标记 | `design/narrative/monologue-samples-s1.md` §呈现层标记 |
| dialogue 暂停恢复 | ADR-0009 |

---

*此文件为 Pre-Production gate v0.1 骨架 → v0.2 (VS Sprint 1 / 2026-05-20) §5.1 对话窗布局已展开。VS 阶段每个 sprint 末迭代一次，直到 §5 Outstanding 全部展开为正式 spec。*

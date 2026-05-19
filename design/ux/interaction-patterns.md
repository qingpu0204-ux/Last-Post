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

## 5. Pending Sections（VS 第 1-2 sprint 内迭代补全）

- §6 对话窗口具体布局（位置/字号/分行/说话人指示）
- §7 日志本翻页交互（页签 / 章节切换 / 搜索）
- §8 路线规划 UI 细则（节点选择/确认/重置）
- §9 存读档 UI 模式
- §10 可访问性附录（按键重映射 UI、字号 slider、reduced motion 触发点）

---

## 6. 与 ADR / art-bible 的交叉引用

| 主题 | 来源 |
|---|---|
| Autoload + 输入抽象 | ADR-0002 (Amended), ADR-0003 |
| UI 焦点 + 无障碍 | ADR-0013 |
| 暖光高亮色 | art-bible §4 + ADR-0014 |
| 字号缩放 | accessibility-requirements.md（Standard tier） |
| 字体（Cubic 11） | art-bible §7.4 |

---

*此文件为 Pre-Production gate v0.1 骨架。VS 阶段每个 sprint 末迭代一次，直到 §5 全部展开为正式 spec。*

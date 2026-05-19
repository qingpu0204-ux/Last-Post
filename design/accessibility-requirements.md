# Accessibility Requirements: 末班邮差 (Last Post)

> **Status**: Committed
> **Author**: ux-designer + producer (project-stage Technical Setup, blocking Pre-Production gate)
> **Last Updated**: 2026-05-18
> **Accessibility Tier Target**: Standard（含 2 项 above-tier 提升）
> **Platform(s)**: PC (Steam) + Steam Deck Verified target
> **External Standards Targeted**:
> - WCAG 2.1 Level AA（subtitles 部分提升至 AAA 7:1）
> - AbleGamers CVAA Guidelines — 适用部分（无 multiplayer 通信）
> - Xbox Accessibility Guidelines (XAG) — N/A（不发 Xbox）
> - PlayStation Accessibility — N/A（不发 PS）
> - Apple / Google Accessibility — N/A（无移动端）
> - Steam Deck Verified accessibility checklist — Yes（屏幕字号 + 手柄完整支持）
> **Accessibility Consultant**: None engaged（单机 PC 项目无外部审计预算 — 见 §Known Limitations）
> **Linked Documents**: `design/gdd/systems-index.md` · `design/gdd/game-concept.md` · `docs/architecture/architecture.md` §1+§5.7+§5.10 · 待写 ADR-0015 UI Architecture + a11y

> **本文档存在的理由**：每屏 a11y 注解归 UX spec；本文档承载项目级 a11y 承诺、跨系统功能矩阵、测试计划与审计历史。Technical Setup 阶段一次性写入，Pre-Production gate 阻塞项；后续每次 `/gate-check` 后或新 system 加入 systems-index 时增补行。
>
> **优先级冲突仲裁**：feature 与本文档承诺冲突时，**本文档胜** —— 改 feature 不改承诺，除非 producer 批准正式 revision。

---

## Accessibility Tier Definition

### Tier Definitions（参照模板，本项目不重述）

参见 `.claude/docs/templates/accessibility-requirements.md` Tier Definitions 表（Basic / Standard / Comprehensive / Exemplary）。

### This Project's Commitment

**Target Tier**: **Standard**（含 2 项 above-tier）

**Rationale**：

《末班邮差》是 2D 像素叙事走路游戏。**核心玩法**为路径策展 → 行走 → 递信对话 → 回家 → 内心独白 → 纪念物件，**无战斗、无平台跳跃、无 QTE、无 aim、无连击、无网络通信、无 multiplayer 文本**。最严重的运动障碍轴（按键时序、连击精度、瞄准）天然缺席，Basic tier 已覆盖该轴。

**最大 a11y 风险面在视觉与认知**：叙事 + 对话 + 内心独白 + 日志本是四大文本系统，文本量大、阅读时间长、分布在 TV 远观（PC 大屏）与 Steam Deck 7" 小屏两种场景。约 8% 男性 / 0.5% 女性的色觉缺陷（CVD）+ 远视/低视力玩家会直接被字号、对比度、色盲适配三项决定能否游玩。Standard tier 覆盖该全部主线（remap、字幕带说话人、字号缩放、3 色盲模式、reduced motion）。

**Above-tier 提升 2 项**：
1. **AccessKit menu 屏阅（Comprehensive 项）** — Godot 4.5+ 原生免费提供，集成成本极低；项目大量 menu（设置 / 路线图 / 日志本）受益巨大。
2. **暖光像素 reduced motion 模式** — art-bible "Everything Must Glow" 是核心视觉，但其暖光波动 + 像素抖动可能诱发部分玩家不适；提供 80% 降幅模式作为默认提供项。

**Comprehensive 其它项 + Exemplary 全部** 因单机 PC 项目无外部审计预算，按需写入 Known Intentional Limitations。

**Features explicitly in scope（beyond Standard baseline）**：
- AccessKit menu 屏幕阅读器集成（Godot 4.5+）
- 暖光降幅 reduced motion 模式（项目特有）
- 字号下限专门为 Steam Deck 7" 屏幕标定（次像素优化）

**Features explicitly out of scope**：
- 字幕全自定义（字体/颜色/位置） — 提供 2 预设替代
- in-game world 屏幕阅读器（spatial 描述）— AccessKit 仅 Control 节点
- 触觉替代音频提示 — 仅 Steam Deck / Xbox 手柄有 rumble，非 Xbox 手柄无替代


---

## Visual Accessibility

> 本游戏视觉 a11y 是最重要轴：4 大文本系统 + 暖光像素核心视觉 + 双屏（PC TV / Steam Deck 7"）双场景。

| Feature | Target Tier | Scope | Status | Implementation Notes |
|---------|-------------|-------|--------|---------------------|
| Minimum text size — menu UI | Standard | 全部 menu（main / pause / settings / route map / journal book） | Not Started | 24px @ 1080p。Steam Deck 7" 1280×800 实际 ≥ 16px 物理可读。4K 比例缩放。 |
| Minimum text size — subtitles | Standard | 递信对话 + Path Events 描述 | Not Started | 32px @ 1080p。强制 drop shadow + 半透 box（避免暖光底色冲撞）。 |
| Minimum text size — HUD | Standard | 仅时间显示 + 信件计数 | Not Started | 20px @ 1080p。本游戏 HUD 极简。 |
| Minimum text size — Journal Book / Inner Monologue | **Above-Standard** | 日志本全文 | Not Started | 28px @ 1080p（叙事文本主载体，提升至次于 subtitle 的级别）。支持 4 档字号缩放。 |
| Text contrast — UI text | Standard | 全部 UI | Not Started | body 4.5:1 / large 3:1（WCAG AA）。最终调色板需 contrast checker 验证。 |
| Text contrast — subtitles | **AAA** | 字幕显示 | Not Started | 7:1（WCAG AAA）。drop shadow 或 opaque box 默认开启。 |
| Text contrast — Journal / Monologue | **AAA** | 日志/独白文本 | Not Started | 7:1。叙事核心载体，纸面色 + 墨迹色组合需通过验证。 |
| Colorblind mode — Protanopia | Standard | 信件状态色码 + 路线图标记 + 天气图标 | Not Started | 红绿型（约 6% 男性）。当前色码：未送达=灰、待送=橙、已送=绿。改为：未送达=灰+无图标、待送=橙+✉、已送=蓝+✓。 |
| Colorblind mode — Deuteranopia | Standard | 同上 | Not Started | 通常与 Protanopia 共用调色板。Coblis 模拟器验证。 |
| Colorblind mode — Tritanopia | Standard | 同上 | Not Started | 蓝黄型（罕见 ~0.001%）。蓝→紫、黄→橙调整。 |
| Color-as-only-indicator audit | Basic | 全 UI + gameplay | Not Started | 见下方专表。每处必须有 icon / shape / text 备份。 |
| UI scaling | Standard | 全部 UI | Not Started | 75%–150%，默认 100%。HUD 与 menu 独立缩放滑块。Steam Deck 默认 110% 预设。 |
| High contrast mode | **Above-Standard (in-scope)** | menu 必有，HUD 优选 | Not Started | 不透明背景替代半透；中调 UI → 黑白或系统高对比；可交互元素加粗描边。AccessKit 自动联动。 |
| Brightness/gamma controls | Basic | Global | Not Started | 显卡设置中暴露 + 内置参考校准图（暖光房间像素图，正确校准时火炉细节可见）。范围 -50%..+50%。 |
| Screen flash / strobe warning | Basic | 全部过场 + VFX | Not Started | (1) 启动警告页（含光敏性癫痫提示）。(2) 暖光 + 雨夜雷暴 + 季节切换需过 Harding FPA 标准（≤ 3 闪/秒）。(3) **Above-Standard reduced flash mode**：闪幅 -80%。 |
| **Reduced motion mode（项目特有）** | **Above-Standard (in-scope)** | 暖光波动 / 像素抖动 / 镜头跟随 / 雨雪粒子 / 菜单过渡 | Not Started | art-bible "Everything Must Glow" 是核心视觉但波动幅度可能诱发不适。提供：暖光波动 -80% / 像素抖动关闭 / 镜头跟随插值时间 ×2 / 粒子密度 -50% / 菜单过渡淡入淡出代替平移。**禁用项**：玩家行走动画（关闭会破坏可读性）。 |
| Subtitles — on/off | Basic | 全对话 + Path Events 文本 | Not Started | 默认 **ON**（叙事走路游戏字幕是核心，不是辅助）—— 与传统动作游戏 default OFF 相反。首次启动直接显示。 |
| Subtitles — speaker identification | Standard | 全对话 | Not Started | 居民名 + 关系称谓显示在台词前。颜色编码 IF 色相差异 ≥ 30°（验证色盲安全）。10 个居民每人独立颜色 + 名字双重区分。 |
| Subtitles — style customization | **2-preset only**（部分 Comprehensive） | 字幕显示 | Not Started | 仅提供 2 预设：default（暖意像素风格） / high-readability（白底黑字 sans-serif）。完整字体颜色位置自定义列入 Known Limitations。 |
| Subtitles — sound effect captions | Standard | 仅核心叙事 SFX（敲门 / 邮筒声 / 雨声变换 / 火炉声） | Not Started | [SOUND] 大写括号格式。10–15 个 caption 总数（叙事走路游戏 SFX 极少）。 |

### Color-as-Only-Indicator Audit（项目实例）

| Location | Color Signal | What It Communicates | Non-Color Backup | Status |
|----------|-------------|---------------------|-----------------|--------|
| 信件列表（Route Map UI） | 灰/橙/绿 = 未送/待送/已送 | 信件投递状态 | icon ✉/✓/✕ + 状态文字 + 边框样式（实/虚） | Not Started |
| 路径地图节点 | 红 = 未访问、蓝 = 已访问 | 节点访问状态 | shape：未访问 = 空心圆 / 已访问 = 实心方 | Not Started |
| 居民名牌色 | 10 居民独立色 | 说话人识别 | 名字 + 关系称谓双标 | Not Started |
| 天气图标 | 暖黄/灰/蓝灰/白 = 晴/阴/雨/雪 | 当日天气 | icon shape（太阳 / 云 / 雨滴 / 雪花） | Not Started |
| 季节滤镜 UI 提示 | 暖黄/橙/灰/白 = 春夏秋冬 | 当前季节 | 季节名文字（Journal Book 头部）+ icon | Not Started |
| 内心独白情绪色 | 文本底色暖/冷暗示情绪 | 当晚内心状态倾向 | 情绪关键词文字（Journal Book 章节标题） | Not Started |

**Resolution Status**: 6/6 entries 全部识别，0 已修复 — Pre-Production sprint 0 必修项。


---

## Motor Accessibility

> 叙事走路游戏天然无战斗 / 无连击 / 无 QTE / 无 aim — 运动障碍轴大幅缩窄。剩余项集中于：行走持续 hold、Steam Deck 手柄全覆盖、单手键鼠模式。

| Feature | Target Tier | Scope | Status | Implementation Notes |
|---------|-------------|-------|--------|---------------------|
| Full input remapping | Standard | 全部 gameplay 输入（k/m + gamepad） | Not Started | 默认绑定全部可重映射。冲突检测警告。重映射写入 ConfigFile（ADR-0012 D-6 同 channel）。Steam Input 也要对接。 |
| Input method switching | Standard | PC | Not Started | 玩家可随时在 k/m 与 gamepad 间切换；UI prompt icon 自动切换（基于 F8.current_focus_mode() — architecture.md §5.7）。 |
| One-hand mode (单手键鼠) | **Standard** | 行走 + 对话 + UI 导航 | Not Started | 叙事走路游戏天然单手友好（无组合键）。验证：所有操作可以仅用 wasd + 单 mouse / 仅 gamepad 单 thumbstick + 单按钮组合完成。空格交互 = 鼠标左键 = A 键三冗余。 |
| Hold-to-press alternatives | Standard | 行走加速 hold（若有） + 对话推进 hold（若有） | Not Started | "按住快走" → 提供 toggle 模式（点击切换）。当前 GDD 未定义 hold input —— ADR-0013 写入时锁定列表。 |
| Rapid input alternatives | N/A | — | N/A | 无快速连按机制。 |
| Input timing adjustments | N/A | — | N/A | 无 QTE / 无定时输入。Q3 待 ADR-0017 决定 Inner Monologue 是否引入定时对话选择 —— 若引入需补此项。 |
| Aim assist | N/A | — | N/A | 无瞄准。 |
| Auto-sprint / 自动行走 | Standard | 行走系统 | Not Started | "按住前进" 提供 toggle（按一下持续行走，再按停）。Steam Deck 摇杆死区可调。 |
| Platforming / traversal assists | N/A | — | N/A | 无平台跳跃。地形高低通过场景过渡处理（ADR-0009 dialogue resume / ADR-0002 SceneManager），无玩家 jump 输入。 |
| HUD element repositioning | N/A | — | N/A | 本游戏 HUD 极简（仅时辰 + 信件计数），不提供拖动。Comprehensive tier 项目大 HUD 适用，本项目无意义。 |
| **Steam Deck 手柄完整可玩性** | **Above-Standard (in-scope)** | 全 gameplay + 全 menu | Not Started | technical-preferences "Gamepad Support: Partial" 注脚 = "手柄可玩，但以键鼠为优化目标"。a11y 角度此项 lift 为 Standard：手柄必须能完成所有 MVP 内容（路径策展含），否则 Steam Deck 玩家不可玩。dual-focus（ADR-0013）必须确保手柄焦点导航闭环。 |


---

## Cognitive Accessibility

> 叙事 + 多文本系统 + 慢节奏 = 认知负荷分散，但需关注：日志本/独白可重读、教学持久化、目标清晰、暂停随时可用。

| Feature | Target Tier | Scope | Status | Implementation Notes |
|---------|-------------|-------|--------|---------------------|
| Difficulty options | N/A | — | N/A | 无难度概念。慢节奏冥想型，无失败状态。technical-preferences "Challenge: N/A"。 |
| Pause anywhere | Basic | 全 gameplay 状态 | Not Started | **核心承诺**：行走中、对话中、过场中、教学中均可暂停。ADR-0010 state machine I1 已锁 GameFlow.Phase.PAUSED 可从 IN_GAME 进入；ADR-0009 dialogue resume 已锁 dialogue 暂停后恢复点。验证：无任何 state 阻止暂停。 |
| Tutorial persistence | Standard | 所有教学提示 | Not Started | 教学条目可从 menu Help 章节回查。systems-index 标记 Onboarding/Tutorial 为 Target tier deferred —— 但即使 MVP 内的 implicit 教学（首日 NPC 引导）也必须可重读（写入 Journal Book 首页）。 |
| Quest / objective clarity | Standard | 当日信件清单 + Path Events 提示 | Not Started | 当日待送信件清单可从 Route Map UI 2 键内调出（默认绑定 Tab）。Path Events 文本不消失需玩家 dismiss。避免 "向北走" 类推断目标 —— 用居民名 + 街区名定位。 |
| Visual indicators for audio-only information | Standard | 全 gameplay 关键音 | Not Started | 见 §Auditory SFX 审计表。本项目仅 4–5 项关键音（敲门 / 邮筒 / 雨变 / 火炉 / 居民呼喊），全部需视觉等价。 |
| Reading time for UI | Standard | 全自动消失对话框 | Not Started | 任何含可操作信息的 toast / tooltip ≥ 5 秒，或玩家显式确认才消失。Path Events "今天小路口多了一只猫" 类世界呼吸文本不属此类（属环境，可短消失）。 |
| Cognitive load documentation | Comprehensive | 每系统 | Not Started | 见下方 §Per-Feature Matrix。本项目 22 系统中预计 0 个超过 4 同时追踪项（叙事走路游戏认知负荷天然低）。需在 sprint review 中验证。 |
| Navigation assists | Standard | 镇子地图 + 路径策展 | Not Started | Route Map UI 提供：已访问节点持久标记、当前目标居民高亮、上次走过的路径回放。fast travel 不提供（地形即叙事，传送破坏 game-concept pillar 2）—— 此项写入 Known Limitations。 |
| **Reading time pacing assist（项目特有）** | **Standard** | Inner Monologue 自动播放速度 | Not Started | 内心独白默认逐字打字机效果（节奏感）；提供"立即显示完整文本"选项给阅读速度差异大玩家。Journal Book 已有"立即翻页"按钮。 |


---

## Auditory Accessibility

> 7% 玩家听障 + 大量玩家在静音环境（通勤、共住、婴儿）。叙事走路游戏音频含义：环境氛围（雨、火炉、风）+ 情绪暗示（主题音乐随季节）。**关键 SFX 极少** —— 仅敲门 / 邮筒声 / 雨变 / 火炉声 / 居民呼喊（共 5 类）。

| Feature | Target Tier | Scope | Status | Implementation Notes |
|---------|-------------|-------|--------|---------------------|
| Subtitles for all spoken dialogue | Basic | 全 voiced 内容 | Not Started | 100% 覆盖。本项目 voiceover 范围待定（未来若加 VO，全 line 必字幕；默认 text-only）。 |
| Closed captions for gameplay-critical SFX | Standard | §SFX 审计表识别项 | Not Started | 5 类核心音 + caption。叙事 SFX 极少 = 此项工作量极小。 |
| Mono audio option | Standard | Global audio | Not Started | 立体声折叠为单声道，保留通道音量平衡（不简单求和）。Steam Deck 单耳玩家关键。AudioServer.set_bus_layout 配置切换。 |
| Independent volume controls | Basic | Music / SFX / Voice / UI 4 总线 | Not Started | 4 独立滑块（含 UI 音）。0–100%，默认 80% 各独立。Pause menu 也暴露。 |
| Visual representations for directional audio | Standard | 屏外居民呼喊 + 屏外 path event 触发音 | Not Started | 屏边指示器箭头 + 半透 icon。本项目无敌人威胁，指示器仅 information 色（暖意像素风格暖黄），不用红色（避免被错读为 alert）。 |
| Hearing aid compatibility mode | Standard | 高频音频 cue | Not Started | 5 类 SFX 频谱审计：邮筒声若 > 4kHz 需补低频谐波。叙事走路游戏 SFX 不依赖高频鉴别（无敌人 step 等），整体风险低。 |

### Gameplay-Critical SFX Audit（项目 5 项）

| Sound Effect | What It Communicates | Visual Backup | Caption Required | Status |
|-------------|---------------------|--------------|-----------------|--------|
| 敲门声 (knock) | 邮差到达居民门前可触发对话 | Trigger Zone 进入时门前 ✉ icon 高亮 | No — 视觉充分 | Not Started |
| 邮筒投递声 (mailbox) | 信件成功投递确认 | Route Map UI 状态 icon 翻 ✓ + 短动画 | Yes — `[POSTBOX CLICK]` 给 SFX-only 玩家 | Not Started |
| 雨变换声 (rain start/stop) | 天气切换发生 | 屏幕雨粒子 + Journal Book 天气 icon 更新 | No — 视觉充分 | Not Started |
| 火炉燃烧声 (hearth) | 玩家回家进入回写日志状态 | 场景切换 + 房间暖光强度提升 | Yes — `[HEARTH CRACKLE]` 标记进入回家 phase | Not Started |
| 居民呼喊（屏外） | 路径上某居民出现并主动招呼 | 屏边指示器箭头 + 居民名半透显示 | Yes — `[<居民名> CALLS OUT]` | Not Started |

**总数**：5 项音 / 3 项需 caption。叙事走路游戏 SFX 工作量极小化。


---

## Platform Accessibility API Integration

> 仅 Steam (PC + Steam Deck)。Xbox/PS5/iOS/Android 全 N/A。

| Platform | API / Standard | Features Planned | Status | Notes |
|----------|---------------|-----------------|--------|-------|
| Steam (PC) | Steam Input + SDL | 手柄重映射 via Steam Input、字幕支持 | Not Started | Steam Input 允许系统级重映射独立于游戏内重映射。游戏内 k/m 重映射仍需自实现。 |
| **PC (Screen Reader)** | **JAWS / NVDA / Windows Narrator + Godot 4.5 AccessKit** | **menu 导航语音（Above-Standard in-scope）** | Not Started | Godot 4.5+ AccessKit 集成覆盖 Control 节点。验证 engine-reference/godot/modules/ui.md AccessKit 章节。UI 元素需暴露 accessible name + role。**in-game world 屏阅超 v1 范围** — 见 §Known Limitations。 |
| Steam Deck | Steam Deck Verified checklist | 字号 Steam Deck 7" 优化、手柄完整可玩、暂停随时可用 | Not Started | Steam Deck Verified 要求：(1) 字号 1280×800 可读（本项目 24px @ 1080p → 16px @ 800p 通过）；(2) 手柄全功能（已承诺）；(3) 暂停随时（已承诺）。 |
| Xbox / PS5 / iOS / Android | — | N/A | N/A | 不发布这些平台。 |


---

## Per-Feature Accessibility Matrix

> 每个 systems-index 系统的 a11y 影响面。新系统加入 systems-index 时必须增补行。

| System | Visual Concerns | Motor Concerns | Cognitive Concerns | Auditory Concerns | Addressed | Notes |
|--------|----------------|---------------|-------------------|------------------|-----------|-------|
| Letter Data System (#12) | 信件状态色码（灰/橙/绿） | 无 | 信件清单可随时查阅 | 无 | Partial | 色码需 icon + text 备份 |
| Time & Calendar (#5) | 时辰显示字号、季节滤镜色 | 无 | 时间流逝速度 time_scale 可调（ADR-0012 D-6） | 无 | Partial | 季节滤镜需 text + icon 备份 |
| Scene Management (#4) | 场景过渡动画 reduced motion | 无 | 场景切换需明确提示（避免迷失） | 无 | Not Started | reduced motion 模式淡入淡出替代平移 |
| Save / Load (#7) | 存档 UI 对比度 | 无 | 存档槽位清晰标注（日期 + 进度） | 无 | Not Started | 标准 UI 规范覆盖 |
| Route Planning (#10) | 路径地图节点色码、路径线色 | 无（点选式） | 路径策展需清晰目标 + 已访问标记 | 无 | Not Started | 节点 shape 备份、路径线 pattern 备份 |
| Letter Delivery & Dialogue (#11) | 字幕对比度、说话人色码 | 对话推进 hold（若有）需 toggle | 对话可随时暂停、可重读 | 全对话字幕 | Not Started | 字幕 7:1 + 说话人名 + 色盲安全色 |
| Resident Profile (#13) | 居民名牌色（10 人独立） | 无 | 居民关系可从 menu 查阅 | 无 | Not Started | 名牌色 + 名字双重区分 |
| Inner Monologue (#14) | Journal Book 文本字号、情绪底色 | 无 | 打字机速度可调、可立即显示全文 | 无 | Not Started | 28px @ 1080p + 情绪关键词文字备份 |
| Keepsake / Memento (#15) | 物件图标可识别 | 无 | 物件与信件关联可查阅 | 无 | Not Started | 标准 UI 规范覆盖 |
| Weather & Season (#16) | 天气 icon 色码、季节滤镜 | 无 | 天气影响可从 UI 查阅 | 雨声变换需视觉备份 | Not Started | icon shape 备份 + 天气名文字 |
| Path Events (#20) | 事件文本对比度 | 无 | 事件文本不自动消失 | 屏外事件触发音需指示器 | Not Started | 标准字幕规范覆盖 |
| UI Framework (#19) | 全 UI 字号、对比度、缩放 | 全 UI 手柄导航闭环 | 焦点顺序逻辑、无死循环 | 无 | Not Started | ADR-0015 UI Architecture 锁定 |
| Journal Book UI (#17) | 28px 文本、翻页动画 reduced motion | 翻页单键可达 | 日志可随时重读、章节跳转 | 无 | Not Started | 叙事核心载体，字号提升至 28px |
| Route Map UI (#18) | 地图节点色码、路径线色 | 地图缩放、节点点选 | 当前目标高亮、已访问标记 | 无 | Not Started | 同 Route Planning 系统 |
| Lighting / Warm Glow (#8) | **暖光波动 reduced motion（核心）** | 无 | 无 | 无 | Not Started | 项目特有：暖光降幅 -80% 模式 |
| Audio System (#9) | 无 | 无 | 无 | 4 总线独立音量、mono 选项 | Not Started | 标准音频 a11y 覆盖 |
| Player Controller (#1) | 无 | 行走 hold 需 toggle、单手可玩 | 无 | 无 | Not Started | 标准运动 a11y 覆盖 |
| 2D Camera (#2) | 镜头跟随插值 reduced motion | 无 | 无 | 无 | Not Started | reduced motion 插值时间 ×2 |
| Trigger / Zone (#6) | Trigger 进入视觉提示 | 无 | 无 | 无 | Not Started | 门前 icon 高亮 |
| Input Abstraction (#3) | 无 | 全输入重映射、dual-focus | 无 | 无 | Not Started | ADR-0013 锁定 |
| Event Bus (#21) | 无 | 无 | 无 | 无 | N/A | Infrastructure 无玩家可感 a11y 影响 |
| Content Pipeline (#22) | 无 | 无 | 无 | 无 | N/A | Infrastructure 无玩家可感 a11y 影响 |

**Summary**: 20/22 系统有 a11y 影响（2 Infrastructure N/A）；0/20 已 Addressed；20/20 Not Started（Technical Setup 阶段预期）。


---

## Accessibility Test Plan

> 3 类测试：自动化（对比度/字号）、内部手动（模拟器）、用户测试（真实玩家）。

| Feature | Test Method | Test Cases | Pass Criteria | Responsible | Status |
|---------|------------|------------|--------------|-------------|--------|
| Text contrast ratios | Automated — contrast analyzer on all UI screenshots | 全 UI 状态全文本/背景组合 | body ≥ 4.5:1 / large ≥ 3:1 / subtitle+journal ≥ 7:1 | ux-designer | Not Started |
| Colorblind modes | Manual — Coblis simulator on all screenshots with 3 modes | 全 gameplay 截图（exploration / dialogue / route map / journal） | 3 模式下无信息丢失、玩家可完成全目标无色辨 | ux-designer | Not Started |
| Input remapping | Manual — 重映射全输入到非默认、完成教学 + 首日 | 全默认输入重绑定、gameplay 正常、无冲突 | 全操作可达、冲突预防生效、重映射跨重启持久 | qa-tester | Not Started |
| Subtitle accuracy | Manual — 对照 dialogue script、检查全 line | 全 voiced 内容（若有）、字幕时序、说话人识别 | 100% line 字幕、说话人标注、字幕不超 line 结束 3 秒 | qa-tester | Not Started |
| Hold input toggles | Manual — 启用全 toggle、完成全行走 + 对话序列 | 全 hold 输入 toggle 模式 | 全 hold 操作在 toggle 模式可完成、无 gameplay 状态强制 hold | qa-tester | Not Started |
| Reduced motion mode | Manual — 启用模式、导航全 menu + 完成首小时 gameplay | 全 menu 过渡、全 HUD 动画、全镜头跟随、暖光波动 | 无循环动画、无镜头抖动超阈值、全过渡为淡入淡出或 cut、暖光波动 -80% | ux-designer | Not Started |
| Platform screen reader (menu) | Manual — 启用 OS 屏阅、导航全 menu | main / settings / pause / route map / journal book | 全可交互元素有屏阅语音、导航顺序逻辑、无元素 unreachable by D-pad | ux-designer | Not Started |
| Steam Deck 字号可读性 | Manual — Steam Deck 7" 实机、完成首日 | 全 UI 文本 + Journal Book + 字幕 | 1m 距离可读、无需放大、无眼疲劳报告 | ux-designer | Not Started |
| User testing — colorblind | User testing with CVD participants | 全游戏 session with 3 colorblind modes | 参与者完成全内容无请求色澄清、无 session-stopping confusion | producer | Not Started |
| User testing — motor impairment | User testing with one-hand / adaptive controller | 全游戏 session with toggle + extended timing | 参与者完成全 MVP 内容、完成时间在 able-bodied 2× 容差内 | producer | Not Started |
| User testing — low vision | User testing with low vision participants | 全游戏 session with UI scaling 150% + high contrast | 参与者完成全内容、字号充分、对比度充分 | producer | Not Started |


---

## Known Intentional Limitations

> 记录**不包含**的功能 + 理由 + 风险 + 缓解。每项都是风险 —— 诚实评估。

| Feature | Tier Required | Why Not Included | Risk / Impact | Mitigation |
|---------|--------------|-----------------|--------------|------------|
| Screen reader support for in-game world (NPCs, objects, environmental text) | Exemplary | Godot 4.6 AccessKit 集成仅覆盖 Control 节点（menu UI）；扩展至 spatial 2D world 需自定义 spatial audio description system 超 v1 范围 | 影响盲人/低视力玩家独立探索游戏世界能力（可导航 menu 但无法独立行走镇子） | 确保全关键世界信息在 accessible menu 系统重复（Journal Book 记录访问过的居民 + 对话摘要；Route Map UI 文字列表所有节点）；评估 post-launch DLC |
| Full subtitle customization (font/color/background/position) | Comprehensive | 范围缩减 —— 目标 Standard tier。Godot 自定义字体渲染 + 实时 UI 重排需额外 asset pipeline 工作 | 影响聋人/听障 + 阅读障碍玩家特定可读性需求（尤其依赖自定义字体的阅读障碍玩家） | 提供 2 预设字幕样式（default 暖意像素风格 / high-readability 白底黑字 sans-serif）作为部分缓解；记录 post-launch update |
| Tactile/haptic alternatives for all audio cues | Exemplary | 仅 Steam Deck + Xbox 手柄有 rumble API；非 Xbox 手柄（如 PS / Switch Pro）PC 端 rumble 集成超范围 | 影响聋人玩家依赖触觉反馈场景；PC 非 Xbox 手柄玩家无触觉响应 | Steam Deck haptic 集成在 scope（Steam Input API）；Xbox 手柄 rumble 在 scope；评估 post-launch PlayStation DualSense haptic API |
| Fast travel / 传送系统 | N/A（设计选择） | game-concept pillar 2 "地形即叙事" —— 传送破坏核心设计意图（玩家必须行走镇子体验地理叙事） | 影响运动障碍玩家重复行走疲劳；影响认知障碍玩家迷路后返回 | 提供 Route Map UI 清晰标注 + 已访问节点持久化 + 当前目标高亮；镇子尺度小（10 分钟可遍历）；auto-run toggle 减轻持续 hold 疲劳 |
| External third-party accessibility audit (AbleGamers / SpecialEffect) | Exemplary | 单机 PC 项目无外部审计预算（约 $5k–15k USD） | 无专业残障玩家视角验证；可能遗漏关键 a11y 问题 | 内部测试 + 社区 beta 测试邀请残障玩家；launch 后根据社区反馈迭代 |
| Difficulty assist modes (god mode / damage reduction) | N/A（设计选择） | 无难度概念 —— 叙事走路游戏无失败状态、无战斗、无死亡 | 无影响 —— 游戏天然无障碍于此轴 | N/A |


---

## Audit History

> 追踪审计历史 —— a11y 不是一次性认证。

| Date | Auditor | Type | Scope | Findings Summary | Status |
|------|---------|------|-------|-----------------|--------|
| 2026-05-18 | technical-director (self-review) | Internal review | Pre-submission checklist against Standard tier commitment | Document created — 0 items implemented, 20/22 systems identified, test plan defined | In Progress |
| [Placeholder — Pre-Production gate] | ux-designer | Internal review | Visual + Motor + Cognitive sections against ADR-0013/0015 implementation | [TBD] | Not Started |
| [Placeholder — Production sprint review] | qa-tester | Manual testing | Colorblind modes + input remapping + subtitle accuracy | [TBD] | Not Started |
| [Placeholder — Beta testing] | Community beta testers (invite CVD + motor impairment players) | User testing | Full game session with a11y features enabled | [TBD] | Not Started |


---

## External Resources

| Resource | URL | Relevance |
|----------|-----|-----------|
| WCAG 2.1 | https://www.w3.org/TR/WCAG21/ | 对比度 / 字号 / 输入要求基础标准 |
| Game Accessibility Guidelines | https://gameaccessibilityguidelines.com | 游戏特定 checklist 按类别 + 成本组织 |
| AbleGamers Player Panel | https://ablegamers.org/player-panel/ | 用户测试服务 + 残障玩家咨询 |
| Colour Blindness Simulator (Coblis) | https://www.color-blindness.com/coblis-color-blindness-simulator/ | 免费色盲模式截图模拟工具 |
| Accessible Games Database | https://accessible.games | 可访问游戏设计决策研究 + 案例 |
| Steam Deck Verified Checklist | https://partner.steamgames.com/doc/steamdeck/requirements | Steam Deck 认证要求（字号 / 手柄 / 暂停） |
| Godot 4.5+ AccessKit Documentation | https://docs.godotengine.org/en/stable/tutorials/ui/gui_accessibility.html | Godot 原生屏阅集成文档 |


---

## Open Questions

| Question | Owner | Deadline | Resolution |
|----------|-------|----------|-----------|
| Godot 4.6 AccessKit 是否支持动态 HUD accessibility node 更新，还是仅静态 menu？ | ux-designer | Pre-Production gate 前 | Unresolved — 查 engine-reference/godot/modules/ui.md |
| Steam Deck 7" 1280×800 下 24px @ 1080p 缩放至 16px 物理是否通过 1m 可读性测试？ | ux-designer | Pre-Production gate 前 | Unresolved — 需 Steam Deck 实机测试 |
| ADR-0017 Inner Monologue 是否引入 timed dialogue choice？若引入需补 timing multiplier 到本文档 Motor 章节。 | ADR-0017 作者 | ADR-0017 写入时 | Unresolved |
| 暖光波动 reduced motion -80% 的具体实现策略（shader 参数 / Tween amplitude / 粒子密度）？ | ADR-0014 作者 | ADR-0014 写入时 | Unresolved |
| Journal Book 28px 文本在 Steam Deck 是否需要独立 Steam Deck 预设字号（如 24px）？ | ux-designer | Vertical Slice playtest | Unresolved |


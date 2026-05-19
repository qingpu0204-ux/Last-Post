# Letter Data System — Design Decisions D1–D7

*Created: 2026-05-15*
*Context: design-review (2026-05-14) 后 7 个待拍板决定的最终方案*
*Source review log: `design/gdd/reviews/letter-data-system-review-log.md`*

> 这份文档是 GDD 修订前的"决定档"。所有 13 个阻塞项的修订必须**严格遵循**此处方案。修订完成后此文档作为依据归档，不再变更（如有重大改动需新建版本号）。

---

## D1 — `LetterTag` 受控主题字典（12 个）

每封信至少 1 个，至多 3 个。机器 ID 为英文 snake_case（不翻译），UI 显示中文。

| # | 中文标签 | 英文 ID | 适用场景 |
|---|---|---|---|
| 1 | 告别 | `farewell` | 临别信、搬走、永别 |
| 2 | 抵抗遗忘 | `against_forgetting` | 想被记住、留下痕迹 |
| 3 | 未说出口 | `unspoken` | 一辈子没说的话 |
| 4 | 和解 | `reconciliation` | 修补旧关系 |
| 5 | 旧债 | `old_debt` | 金钱债、人情债、心债 |
| 6 | 思念远人 | `longing` | 给离开的人 |
| 7 | 家人之间 | `family_bond` | 父母子女、兄弟姐妹 |
| 8 | 邻里恩情 | `neighborly_kindness` | 山中小镇互助网 |
| 9 | 秘密 | `secret` | 此信不可让第三人知 |
| 10 | 后悔 | `regret` | 当年错过、做错的事 |
| 11 | 托付 | `entrustment` | 把某件事/某个人托付给收信人 |
| 12 | 旧日时光 | `nostalgia` | 回忆共同往事、镇子的过去 |

**写作纪律**：
- 一封信打 1–3 个标签；超过 3 个说明主题不聚焦
- 全游戏目标分布：每个标签至少出现 3 封信（避免死标签）
- 新增标签经 narrative-director 审批，写进版本迁移记录

---

## D2 — 前置依赖：保 AND + `on_prereq_missed_effects`

### Schema 变更

`requires_letter_ids: Array[StringName]` 保持 AND 语义不变。**新增**字段：

```gdscript
@export var on_prereq_missed_effects: Array[LetterEffect] = []
```

### 触发逻辑

GIVEN B 的 `available_day` 到达 + B 的 `requires_letter_ids` 未全部 delivered（包含 expired/unreachable 的前置）
THEN B.state 转入 `unreachable`（评审阻塞 #2 要求新增的状态）
AND `on_prereq_missed_effects` 触发**恰好一次**

### 设计意图

把"看不见的失败"转化为"温柔的痕迹"——错过的分支留下 keepsake / monologue / path_change，呼应游戏 DNA "家会记住你替它记住的一切"，并对称地"记住你没做到的事"。

### 写作约束

- `on_prereq_missed_effects` 是**可选**字段，默认空数组
- 但**有 `requires_letter_ids` 的信件必须被 narrative-director review** 确认是否需要挂痕迹
- Effects 可复用现有子类：`KeepsakeEffect` / `PathChangeEffect` / `MonologueEffect`（新增）

### AC 模板

```
- GIVEN A1 delivered, A2 expired
  WHEN day_started 在 B.available_day=12
  THEN B.state → unreachable
  AND on_prereq_missed_effects 中每个 effect 触发恰好一次
  AND `letter_unreachable(B.id)` 信号触发恰好一次
```

---

## D3 — `emotional_tone` 改 5 桶

替换原 7 桶 enum：

```gdscript
emotional_tone: enum {tender, wistful, resigned, quietly_hopeful, uneasy}
```

| ID | 中文 | 替代原 7 桶 | 对应天气预设 |
|---|---|---|---|
| `tender` | 温柔 | (保留) | 暖橘黄昏 |
| `wistful` | 怅惘 | 吸收 `bittersweet` | 灰雾细雨 |
| `resigned` | 释然 | (保留) | 银白月光 |
| `quietly_hopeful` | 静默希望 | (保留) | 微金晨光 |
| `uneasy` | 心结 | 吸收 `guarded` + `unsettled` | 阴沉起风 |

`emotional_intensity: int 1–5` 字段**保留不变**——5 桶 × 5 档 = 25 组合，与原 2-轴方案表达力等价但 inspector UX 简单得多。

`WeatherOverrideEffect.tone: EmotionalTone` 同步改为 5 桶。

---

## D4 — `monologue_polish_status` Sidecar

### 移除运行时字段

LetterResource 中**删除** `monologue_polish_status: enum` 字段。

### 新增 sidecar 文件

**位置**：`content/letters/{letter_id}.status.yml`（与 `.tres` co-locate）

**格式**：YAML

**Schema**：

```yaml
letter_id: L01
status: polished                    # ai_draft | polished | needs_refresh | locked
inputs_hash: a3f7b9c2...            # SHA-256 of (subtext + key_images + tone + intensity)
polished_at: 2026-05-15T14:30:00Z   # 最近一次手工润色时间戳
polished_by: writer_qp              # 谁润色的（可选）
notes: |                            # 自由文本备注（可选）
  二次润色；"那年桂花"那一句是关键。
```

### 状态机（sidecar 内）

```
ai_draft ──writer 手工润色──> polished
polished ──inputs_hash 不匹配──> needs_refresh   (工具链自动)
needs_refresh ──writer 再润色──> polished
polished ──writer 显式锁定──> locked
locked ──writer 显式解锁──> polished
any ──writer 重新生成 AI──> ai_draft
```

### 工具

`tools/check_monologue_status.gd`（Godot CLI 脚本）：扫描所有 `*.status.yml`，重算 LetterResource inputs hash，不匹配则自动改 status 为 `needs_refresh`。CI 集成。

### 加载策略

Sidecar 文件**绝对不被运行时加载**。仅供：
- 写作工具链（CLI 脚本 / 编辑器插件）
- CI 检查
- narrative-director 运维查询

---

## D5 — `presentation` 子结构（6 字段）

### 新增 Resource：`PresentationConfig.gd`

```gdscript
class_name PresentationConfig extends Resource

@export var font_style: FontStyle = FontStyle.PRINTED
    # HANDWRITTEN | PRINTED | TYPEWRITER

@export_range(14, 32) var font_size_cap_pt: int = 22
    # 玩家字号超过此值触发 large_font_fallback

@export var tts_allowed: bool = true

@export var tts_disabled_reason_key: StringName = &""
    # 当 tts_allowed=false 时显示给玩家的 i18n key

@export var large_font_fallback: FallbackStrategy = FallbackStrategy.AUTO_PRINTED
    # AUTO_PRINTED | SIMPLIFIED_LAYOUT | NO_CHANGE

@export var has_visual_elements: bool = false
    # 含手绘 / 夹页 / 视觉标记

enum FontStyle { HANDWRITTEN, PRINTED, TYPEWRITER }
enum FallbackStrategy { AUTO_PRINTED, SIMPLIFIED_LAYOUT, NO_CHANGE }
```

### 挂载到 LetterResource

```gdscript
@export var presentation: PresentationConfig
    # 强制字段；默认值即合理（印刷体 / 22pt / TTS 开 / 自动印刷体回退 / 无视觉元素）
```

### 默认值的目的

90% 信件写作者无需改默认值。仅以下情况需主动设置：
1. 想让信看起来像手写或打字机字体 → 改 `font_style`
2. 信里有 ASCII 涂鸦 → 关 `tts_allowed` + 设 `tts_disabled_reason_key` + 开 `has_visual_elements`
3. 想强制大字号也保留原版式 → `large_font_fallback = NO_CHANGE`

### AC 模板

```
- GIVEN font_size_cap_pt=22 + large_font_fallback=AUTO_PRINTED
  WHEN 玩家把字号调到 24pt
  THEN 信件渲染切换到印刷体字体资源

- GIVEN tts_allowed=false + tts_disabled_reason_key="letter_tts_unavailable_drawings_zh"
  WHEN 屏幕阅读器尝试朗读
  THEN 朗读拦截，显示 reason_key 文本
```

---

## D6 — `prior_letter_refs` → `echoes_letter_ids`

### 字段改名

```gdscript
# 旧
prior_letter_refs: Array[StringName]

# 新
echoes_letter_ids: Array[StringName]
```

### 字段注释（中文）

> 本信回响 / 致意的之前信件 ID 集合。**软引用，不影响解锁**。供 AI Inner Monologue 提示词燃料 + Journal Book 主题聚类使用。
>
> 区别：`requires_letter_ids` 是**硬门槛**（必须先送达），`echoes_letter_ids` 是**软回响**（错过也无所谓）。

### 软 lint

编辑器加载期检测：

```
WARNING: Letter L05.tres 的 echoes_letter_ids 与 requires_letter_ids
         同时包含 [L02]。这通常是写作者拼错——一封信很少同时是
         "前置门槛"又是"主题回响"。请确认意图。
```

不阻断加载，仅提示。

---

## D7 — `arc_id` 字段 + 注册表

### Schema 新增

```gdscript
@export var arc_id: StringName = &""
    # 空 → 系统默认使用 recipient_id 作为弧标识（单收信人弧）
    # 非空 → 显式跨收信人 / 跨主题命名弧
```

### 命名约定

`arc_{slug}`（snake_case），例：
- `arc_mountain_top_relocation`（山顶搬迁弧）
- `arc_osmanthus_year_1968`（1968 桂花年弧）
- `arc_post_war_decades`（战后岁月弧）

### 注册表

新建 `design/narrative/arc-registry.md`，结构：

```markdown
# Narrative Arc Registry

## arc_mountain_top_relocation
- **涉及收信人**: wang_dage, qian_nainai, lao_wu
- **设计意图**: 山顶三户集体下山搬迁的多线故事
- **预期信件数**: 8–12 封
- **owner**: narrative-director

## arc_osmanthus_year_1968
...
```

### 软 lint

编辑器加载期：
1. 若 `arc_id` 非空且不在注册表 → WARNING（允许草稿期使用）
2. 若 `arc_id` 在注册表，但 letter 的 `recipient_id` 不在该弧的"涉及收信人"列表 → WARNING

### 与 `recipient_arc_role` 关系

阻塞 #10 已合并为派生字段 `recipient_arc_role` (opening/middle/closing/standalone)。其语义现在是"在所属弧内的位置"——所属弧由 `arc_id`（非空时）或 `recipient_id`（默认时）决定。

---

## 修订批次计划

修订时严格按此顺序进入 GDD：

| 批次 | 阻塞项 | 决定依据 |
|---|---|---|
| **Batch 1**（Schema 基础） | #1, D6, D7, #13 | D1, D6, D7, D5 |
| **Batch 2**（状态机） | #2, #3, #4, #5, #6 | D4 |
| **Batch 3**（叙事+燃料） | #7, #8, #9, #10 | D2, D3 |
| **Batch 4**（QA+Journal） | #11, #12 | (无新决定) |

每批完成后：
1. Show diff 给用户
2. 等批准
3. 写入 `design/gdd/letter-data-system.md`
4. 更新 `production/session-state/active.md`

4 批全完成后**新会话**运行 `/design-review design/gdd/letter-data-system.md` 二次评审。

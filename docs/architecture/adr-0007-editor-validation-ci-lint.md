# ADR-0007: Editor Validation / CI Lint Rules

## Status
Accepted (2026-05-17, promoted from Proposed — v4 architecture review；前置 ADR-0002/0004/0006 已 Accepted（Ordering Note 条件超额满足，3/3 而非 1/3）；0 cross-ADR 冲突 / 0 engine 问题 / 0 GDD revision flags)

**Amended (2026-05-17, post-v5)**: D-2 追加 R-DET-001..005 五条 lint 规则注册（落地 ADR-0008 D-7 forbidden patterns + D-2 StringName tie-break 防御）。Migration Plan Sprint N+4、GDD Requirements Addressed、Related Decisions 同步更新。无内容删除 / 无规则变更。

**Amended (2026-05-17, post-v8+manifest)**: D-2 追加 R-LINT-CI-011..017 共 7 条 lint 规则注册（实施 ADR-0009 D-1 / ADR-0010 D-2+D-4 / ADR-0011 D-4 forbidden patterns 工程闭环）。Migration Plan 新增 Sprint N+5 工程闭环节点；GDD Requirements Addressed 增 cross-cutting 行；Related Decisions 增 ADR-0009/0010/0011 引用。0 TR 覆盖率 Δ（lint 注册不增覆盖；为下游 ADR 提供 CI grep 防御层）。无内容删除 / 无规则变更。

## Date
2026-05-17

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Tooling / CI（跨域：编辑器期校验 + CI 静态检查） |
| **Knowledge Risk** | LOW —— `@tool`、`EditorPlugin`、`EditorInspectorPlugin`、`_validate_property`、`--headless --script` 均自 4.0 起稳定；`project.godot` autoload 段格式自 4.0 未变 |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`、`docs/engine-reference/godot/breaking-changes.md`、`docs/engine-reference/godot/deprecated-apis.md`、`docs/engine-reference/godot/current-best-practices.md`、godot-specialist 引擎兼容性审计 (2026-05-17) |
| **Post-Cutoff APIs Used** | None（所有引用 API 在 4.3 及之前已 GA） |
| **Verification Required** | (1) `EditorInspectorPlugin._parse_begin` 在 4.6 上对 Resource 实例调用 `validate()` 普通方法可如期渲染警告条；(2) `lint_runner.gd extends SceneTree + quit(exit_code)` 在 GitHub Actions Ubuntu runner 上 exit code 正确传递；(3) Linux runner 添加 `libfontconfig1`、`libxcursor1` 依赖避免 4.5+ AccessKit 子系统初始化警告污染日志 |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0001 (Accepted)、ADR-0002 (Proposed)、ADR-0004 (Proposed)、ADR-0006 (Proposed) —— 本 ADR 为这些 ADR 的契约提供 enforcement 机制；它们的 Proposed 状态不阻塞本 ADR 进入 Proposed |
| **Enables** | Determinism ADR（本 ADR 为其 CI replay harness 规则预留 lint slot R-DET-HARNESS-001）；ADR-0005 quarantine 路径的 release-build debug API 守卫（R-LINT-CI-005） |
| **Blocks** | Pre-production gate（无本 ADR 则 4 个 partial TR 无法收口；Story `[BLOCKING]` AC-1.2 / AC-2.2 / AC-2.10 无验证入口） |
| **Ordering Note** | 本 ADR 内容与 ADR-0002/0004/0006 解耦：lint 规则集合可在上述 ADR 仍 Proposed 时编写；但本 ADR 的 promote → Accepted 须等 ADR-0002/0004/0006 任一首次 Accepted 后再做（避免 lint 规则锁住未经核准的契约） |

## Context

### Problem Statement

5 个 Foundation GDD（letter-data、resident-profile、time-calendar、scene-management、save-load）累计在 Detailed Rules / Edge Cases / Acceptance Criteria 中散落了 30+ 条 lint / grep / 反射 / project.godot 解析规则，但当前**无统一执行入口、无规则注册中心、无 BLOCKING/WARNING 等级判定**。后果三档：

1. **写作者反馈循环慢**——破坏纪律的 Resource（缺 prose、ai_draft 独白、孤儿 letter_id）只在 PR CI 才被发现，单次循环 10–30 分钟
2. **规则漂移**——GDD 修订后无人同步删除 / 更新对应 lint，6 个月后写作者被陈旧规则误伤
3. **架构契约失守**——ADR-0002 autoload 顺序、ADR-0004 STATIC_SLOTS、ADR-0006 residual_write_deny 仅靠 code review 卡，新人 PR 概率绕过

v3 architecture-review 标记本 ADR 直接收口 4 个 partial TR + 7 个 gap TR：

| TR-ID | 来源 | 当前状态 | 本 ADR 收口路径 |
|-------|------|----------|-----------------|
| TR-save-load-016 | save-load.md L1726 AC-2.10 | partial | D-2 注册 R-LINT-CI-007 STATIC_SLOTS↔SaveData @export GUT 反射 |
| TR-save-load-026 | save-load.md L1480 godot-specialist review | partial | D-2 注册 R-LINT-CI-009 UX 禁词 grep |
| TR-time-calendar-010 | time-calendar.md L795 | partial | D-2 注册 R-LINT-EDITOR-014 + R-LINT-UNIT-001 autoload 顺序双轨 |
| TR-resident-profile-023 | resident-profile.md L641 | partial | D-2 注册 R-LINT-CI-010 reload-only-static API grep |
| TR-save-load-018 | save-load.md L1718 AC-2.2 | gap | R-LINT-CI-006 slot rename |
| TR-letter-data-013 | letter-data.md L114 | gap | R-LINT-EDITOR-001..010 letter-data 流水线 |
| TR-resident-profile-021 | resident-profile.md L213 | gap | R-LINT-EDITOR-011..024 resident-profile L1-L14 流水线 |

### Constraints

- 引擎锁定 Godot 4.6；不引入额外语言（Python / Node）做 lint，避免 dev 环境分裂
- CI runner 已为 Ubuntu Linux + Godot 4.6 headless（与 ADR-0001 V-2 perf baseline 共用 runner）
- 编辑器期 lint **不得阻塞**编辑器启动（写作者必须能打开破损资源去修它），仅做"标红 + not-buildable 标记"
- 不得依赖 git pre-commit hook（新人易绕过、CI 仍是真理之源）

### Requirements

- 必须区分 BLOCKING（玩家可见后果：缺文本、placeholder、AI 草稿、数据矛盾）与 WARNING（写作者纪律提醒：单信弧、单向关系）
- 必须有规则注册中心，支持按 GDD 反向索引（"删除 GDD 第 X 条 rule 时哪些 lint 要同步改？"）
- 必须支持 dev_only 标记（debug_* API 仅 dev build 可用，release 卡）
- 必须能在编辑器内显示哪条 GDD 锚点导致 not-buildable，写作者无需切到 PR 才能定位

## Decision

采用 **两层验证流水线 + 中央规则注册中心 + 显式 severity 模型** 的工程结构。

### D-1: 两层流水线（Tier-1 Editor + Tier-2 CI）

```
┌─────────────────────────────────────────────────────────┐
│  Tier-1: Editor Load-Time Lint  (writer-facing)         │
│  ──────────────────────────────────────────────────     │
│  执行时机: Resource 加载到 Inspector / 编辑器启动        │
│  机制: @tool Resource 子类的 validate() 普通方法 +       │
│         EditorInspectorPlugin._parse_begin() 调 validate │
│         → 在 inspector 顶部插红/黄警告条                  │
│  失败行为: Inspector 显红框 + push_warning + 标记         │
│           is_buildable=false（构建期被 Tier-2 拒绝）      │
│  覆盖: 写作纪律 lint（letter-data L1-L10, resident L1-L14）│
└─────────────────────────────────────────────────────────┘
                          ↓ 漏过编辑器、或工程结构层规则
┌─────────────────────────────────────────────────────────┐
│  Tier-2: CI Headless Lint Runner  (gate)                │
│  ──────────────────────────────────────────────────     │
│  执行时机: 每 PR + 每 push to main                        │
│  机制: godot --headless --script tools/ci/lint_runner.gd │
│         (lint_runner extends SceneTree, quit(fail_count))│
│         + GitHub Actions grep job (forbidden patterns)    │
│  失败行为: exit 非 0、PR 状态 fail、merge 被卡             │
│  覆盖: 工程结构（autoload 顺序 / STATIC_SLOTS / 槽名 /     │
│        forbidden grep / dev API leak / determinism replay）│
└─────────────────────────────────────────────────────────┘
```

**两层重叠**：BLOCKING 写作纪律规则同时跑 Tier-1（写作者立刻看到）和 Tier-2（PR 兜底）。WARNING 仅 Tier-1。工程结构规则仅 Tier-2（编辑器里没有"工程结构"概念）。

### D-2: 规则注册中心 `tools/ci/lint_rules.yaml`

单一 YAML 文件，每条规则一个 entry。schema：

```yaml
- rule_id: R-LINT-EDITOR-001
  description: "letter requires_letter_ids 不得形成循环依赖"
  severity: BLOCKING
  tier: editor               # editor | ci | both
  ci_runner: NA              # 仅 tier=ci|both 必填: gd-script | gh-grep | gut-reflection
  gdd_anchor:
    file: design/gdd/letter-data-system.md
    rule_ref: "§ 7 编辑器加载期校验 / Edge Case L428"
  adr_anchor: NA             # 若规则锁的是 ADR 契约，填 ADR-NNNN D-X
  enforcement_path: src/data/letter_resource.gd::validate()
  not_buildable: true        # 仅 BLOCKING 可设
  player_visible_failure: "未循环检测则 letter 链可能在运行时无限解锁，玩家收到从未送出的信"
  added: 2026-05-17
```

**索引规则**（CI 跑 `lint_runner.gd` 启动时自检）：
- `rule_id` 全局唯一
- `gdd_anchor.file` 必须存在
- `tier=editor` 时 `enforcement_path` 必须指向某 `.gd` 文件的 `validate()` 普通方法（meta-lint 反向 grep 确认存在）
- `tier=ci|both` 时 `ci_runner` 必填且 ∈ {gd-script, gh-grep, gut-reflection}
- 任一 ADR 被 `Superseded` 时，引用它的规则自动 fail-build 直到改 `adr_anchor`

#### D-2 实施注册：R-DET-001..005（ADR-0008 D-7 + D-2 实施微修订，2026-05-17 post-promote）

ADR-0008 Determinism Charter Accepted (2026-05-17) 后，本节追加 5 条 R-DET-* 规则到 lint_rules.yaml，落地：
- R-DET-001..004：ADR-0008 D-7 forbidden patterns 4 条
- R-DET-005：ADR-0008 D-2 StringName tie-break 防御（落地 ADR-0008 R1/R3 mitigation）

```yaml
- rule_id: R-DET-001
  description: "gameplay-state 写路径调用 RNG（randf/randi/RandomNumberGenerator/Math.random*）"
  severity: BLOCKING
  tier: ci
  ci_runner: gh-grep
  gdd_anchor:
    file: design/gdd/letter-data-system.md
    rule_ref: "§ Determinism / Reproducibility（N=5 SHA-256 全等）"
  adr_anchor: ADR-0008 D-1 + D-7
  enforcement_path: "grep -rn 'randf\\|randi\\|RandomNumberGenerator\\.\\|Math.random' src/gameplay/ --include=*.gd"
  not_buildable: true
  player_visible_failure: "确定性破坏：N 次重放结果不一致，存档加载后游戏分支偏移；玩家会发现读档前后 letter 解锁顺序不同"
  added: 2026-05-17

- rule_id: R-DET-002
  description: "gameplay-state 公式读 wall-clock 时间（Time.get_datetime_*/Time.get_unix_time_from_system/OS.get_system_time_*）"
  severity: BLOCKING
  tier: ci
  ci_runner: gh-grep
  gdd_anchor:
    file: design/gdd/time-calendar.md
    rule_ref: "§ Detailed Rules（in_game_seconds 单调时钟为唯一时间源）"
  adr_anchor: ADR-0008 D-1 + D-7
  enforcement_path: "grep -rn 'Time.get_datetime\\|Time.get_unix_time_from_system\\|OS.get_system_time' src/gameplay/ --include=*.gd"
  not_buildable: true
  player_visible_failure: "wall-clock 入档导致存档跨设备 / 跨日期不可重放；玩家挂机后回来发现 letter 状态意外漂移"
  added: 2026-05-17

- rule_id: R-DET-003
  description: "gameplay-state 公式读引擎 ticks 计数（Time.get_ticks_msec/Time.get_ticks_usec）"
  severity: BLOCKING
  tier: ci
  ci_runner: gh-grep
  gdd_anchor:
    file: design/gdd/time-calendar.md
    rule_ref: "§ Detailed Rules（in_game_seconds 单调时钟为唯一时间源）"
  adr_anchor: ADR-0008 D-1 + D-7
  enforcement_path: "grep -rn 'Time.get_ticks_msec\\|Time.get_ticks_usec' src/gameplay/ --include=*.gd"
  not_buildable: true
  player_visible_failure: "ticks 入档导致每次启动游戏 letter 仲裁 / resident leave 顺序不同；存档加载结果不可预期"
  added: 2026-05-17
  exemption: "src/perf/* 路径豁免（V-2 测量值不入 SaveData）"

- rule_id: R-DET-004
  description: "跨系统 fan-out 用 'for k in dict:' 而非 sorted keys（potential 假阳性高，需 code review 配合）"
  severity: WARNING
  tier: ci
  ci_runner: gh-grep
  gdd_anchor:
    file: design/gdd/letter-data-system.md
    rule_ref: "§ Formulas L3 三键仲裁（cross-system fan-out 必须 deterministic）"
  adr_anchor: ADR-0008 D-3 + D-7
  enforcement_path: "grep -rn 'for .* in .*\\.scheduled_leaves\\|for .* in .*\\.per_letter_state\\|for .* in .*\\.per_resident_state' src/ --include=*.gd"
  not_buildable: false
  player_visible_failure: "若是真阳性：跨系统 fan-out 顺序非 deterministic → SHA-256 重放失败；若是假阳性（owner 系统内部）：写作者 commit msg 加 [lint-ack: R-DET-004] 即可"
  added: 2026-05-17

- rule_id: R-DET-005
  description: "StringName 直接 < 比较（未文档化语义；必须显式 String() 转换）"
  severity: BLOCKING
  tier: ci
  ci_runner: gh-grep
  gdd_anchor:
    file: design/gdd/letter-data-system.md
    rule_ref: "§ Formulas L3 三键仲裁（id 字典序作为终极仲裁键）"
  adr_anchor: ADR-0008 D-2（仲裁算法 charter）
  enforcement_path: "grep -rnE '\\.id\\s*<\\s*\\.id|StringName\\b.*<' src/ --include=*.gd"
  not_buildable: true
  player_visible_failure: "未来 Godot 版本若改变 StringName 排序内部实现，letter-data L3 / resident-profile R3 仲裁结果会无声漂移；玩家发现旧存档加载后 letter 仲裁结果与之前不同"
  added: 2026-05-17

# meta-rule reminder:
# - R-DET-001..003 与 ADR-0008 D-1 forbidden API 表格 1:1 对齐
# - R-DET-004 是 D-3 跨系统 sorted keys 协议的 grep 防御层（AST 级精确检测留待 control-manifest）
# - R-DET-005 落地 ADR-0008 R1 (HIGH) 和 R3 (MEDIUM) 的 mitigation 通道
# - 5 条规则 added=2026-05-17，加入 lint_rules.yaml 后由 lint_runner.gd `_run_grep_rules()` 自动调用
```

#### D-2 实施注册：R-LINT-CI-011..017（ADR-0009 / 0010 / 0011 工程闭环 lint 注册，2026-05-17 post-v8+manifest）

ADR-0009 (Dialogue Resume Carve-Out)、ADR-0010 (State Machine Charter)、ADR-0011 (Content/i18n Pipeline) 三 ADR 全数 Accepted (2026-05-17) 后，本节追加 7 条 R-LINT-CI-011..017 规则到 lint_rules.yaml，落地：

- **R-LINT-CI-011..012**：ADR-0009 D-1 (SaveData schema 删 `return_to_location_id` + `current_scene_id: int` 单一类型) 的字段级 grep 防御（V-6 grep 防御要求）
- **R-LINT-CI-013**：ADR-0010 D-2 (`DialogueScene.scene_finished` 为 `delivered_unread → delivered` 唯一触发器) 的调用方白名单 grep
- **R-LINT-CI-014**：ADR-0010 D-2 衍生 + ADR-0009 D-1 (dialogue path 字符串永不进 SaveData root) 的跨文件 grep 防御
- **R-LINT-CI-015**：ADR-0010 D-4 + ADR-0006 D-5 (`is_residual=true` 时所有 mutator 必须拒绝) 的写路径 grep 防御
- **R-LINT-CI-016**：ADR-0011 D-4 (release build sidecar status ∈ {polished, locked}) 的构建期 sidecar 扫描门
- **R-LINT-CI-017**：ADR-0011 D-4 (所有 user-facing `i18n_key` 字段必须在目标 locale .po 解析) 的 TranslationServer 全量检验门

```yaml
# lint_rules.yaml（沿用 R-LINT-CI-016/017 既有 yaml entry 格式：id / tier / description / enforcer / failure_mode / scope；adr_anchor + added 为本 ADR D-2 注册中心补充字段）
- id: R-LINT-CI-011
  tier: ci
  description: "return_to_location_id 字段整库 grep 必须 0 命中（v1 schema 类 SceneManagerSaveDataV1 豁免）"
  enforcer: "grep -rn 'return_to_location_id' src/ --include=*.gd --exclude-dir=schema_v1"
  failure_mode: reject_build
  scope: "release + dev"
  adr_anchor: ADR-0009 D-1 + V-6
  added: 2026-05-17

- id: R-LINT-CI-012
  tier: ci
  description: "current_scene_id: Variant 类型在 SceneManagerSaveData 之外整库 grep 必须 0 命中"
  enforcer: "grep -rnE 'current_scene_id\\s*:\\s*Variant' src/ --include=*.gd --exclude=src/save/scene_manager_save_data.gd"
  failure_mode: reject_build
  scope: "release + dev"
  adr_anchor: ADR-0009 D-1 + V-6
  added: 2026-05-17

- id: R-LINT-CI-013
  tier: ci
  description: "mark_delivered() 调用方仅限 LetterDataSystem 内部 + DialogueScene 节点；其他调用方 grep 必须 0 命中"
  enforcer: "grep -rn 'mark_delivered' src/ --include=*.gd --exclude=src/letter/letter_data_system.gd --exclude=src/scenes/dialogue_scene.gd"
  failure_mode: reject_build
  scope: "release + dev"
  adr_anchor: ADR-0010 D-2 + R-1
  added: 2026-05-17

- id: R-LINT-CI-014
  tier: ci
  description: "dialogue path 字符串（'dialogue:' 前缀或 dialogue scene 路径字面量）在非 dialogue scene 文件中 grep 必须 0 命中（防 dialogue path 字段污染 SaveData root）"
  enforcer: "grep -rnE '\"dialogue:[^\"]+\"|res://scenes/dialogue/' src/ --include=*.gd --exclude-dir=src/scenes/dialogue"
  failure_mode: reject_build
  scope: "release + dev"
  adr_anchor: ADR-0010 D-2 衍生 + ADR-0009 D-1
  added: 2026-05-17

- id: R-LINT-CI-015
  tier: ci
  description: "is_residual=true 状态下 mutator 调用未加 is_residual 守卫（DayManager.advance_* / LetterDataSystem.mark_* / SceneManager.transition_to 调用方需在调用前 if DayManager.is_residual: return；缺守卫 → WARNING 由 code review 二次审查，写作者可加 [lint-ack: R-LINT-CI-015] commit msg 显式确认 owner 系统内部豁免）"
  enforcer: "grep -rnE 'DayManager\\.advance_|LetterDataSystem\\.mark_|SceneManager\\.transition_to' src/ --include=*.gd | xargs -I {} grep -L 'is_residual' {}"
  failure_mode: warning
  scope: "release + dev"
  adr_anchor: ADR-0010 D-4 + ADR-0006 D-5
  added: 2026-05-17

- id: R-LINT-CI-016
  tier: ci
  description: "letter sidecar status must be polished or locked for release build"
  enforcer: "tools/check_monologue_status.gd"
  failure_mode: reject_build
  scope: "release"
  adr_anchor: ADR-0011 D-4
  added: 2026-05-17

- id: R-LINT-CI-017
  tier: ci
  description: "all user-facing i18n_key fields in .tres resources must resolve in target locale .po"
  enforcer: "tools/check_i18n_keys.gd"
  failure_mode: reject_build
  scope: "release + dev"
  adr_anchor: ADR-0011 D-4
  added: 2026-05-17

# meta-rule reminder:
# - R-LINT-CI-011..012 由 ADR-0009 D-1 SaveData schema 删字段引出（V-6 grep 防御要求）
# - R-LINT-CI-013 由 ADR-0010 D-2 单点触发器锁引出（mark_delivered 调用方白名单）
# - R-LINT-CI-014 是 ADR-0010 D-2 衍生（dialogue path 不进 SaveData root），不是 ADR-0009 直接
# - R-LINT-CI-015 是 ADR-0010 D-4 + ADR-0006 D-5 衍生（residual mutator 守卫），WARNING 级别允许 owner 系统内部 ack 豁免
# - R-LINT-CI-016..017 由 ADR-0011 D-4 sidecar/i18n build-gate 引出（外部脚本 enforcer，非 grep）
# - 7 条规则 added=2026-05-17，加入 lint_rules.yaml 后由 lint_runner.gd `_run_grep_rules()`（011..015）+ `_run_external_tools()`（016/017）调用
# - 与 ADR-0011 D-4 yaml 块的关系：ADR-0011 D-4 是 R-LINT-CI-016/017 的 source spec；本 ADR D-2 是中央注册中心（一处定义，多处引用）
```

### D-3: Severity 判定准则

| Severity | 准则（任一满足即定级） | enforcement |
|----------|------------------------|-------------|
| **BLOCKING** | (a) 玩家可见后果：缺文本、占位符字符串、AI 草稿、跨系统数据矛盾、缺信件触发器；(b) 锁 ADR 工程契约：autoload 顺序、STATIC_SLOTS、forbidden API、residual_write_deny；(c) 确定性破坏：CI replay 同输入得不同输出 | not_buildable=true；CI exit≠0；merge 被卡 |
| **WARNING** | (a) 写作纪律提醒，buildable 但写作者必须 ack：单信弧、单向关系、超 12 居民、softprereq 与硬 prereq 重叠；(b) 风格类：journal_excerpt 字数偏少（30 内但 ≥ 25）等 | Inspector 黄色提示；CI 输出但不 fail；要求写作者 commit msg 带 `[lint-ack: R-LINT-XXX]` |

明确反例（**不**列入 lint，避免误伤）：
- 玩家行为分支差异（不同选择导致内容池差异）—— 故意的设计
- "一封信只有一行"（极简文学风格的合法选择）

### D-4: Tier-1 Editor 实现机制

> **重要**：`Resource._get_configuration_warnings()` 是 **Node 专属**虚方法（4.6 仍如此；godot-specialist 审计 2026-05-17 确认）。Resource 子类**不可**依赖该机制。本 ADR 改用普通方法 `validate() -> PackedStringArray` 作为编辑器与 CI 共用的单一真相入口。

**Resource 子类**（LetterResource、ResidentProfile、TimeCalendarConfig 等）继承 `@tool` 并实现：

```gdscript
@tool
class_name LetterResource extends Resource

@export var id: StringName
@export var requires_letter_ids: Array[StringName] = []
@export_multiline var prose_key: String = ""

# ⚠ 普通方法（非 Godot 虚方法），lint runner 与 EditorInspectorPlugin 双向调用
func validate() -> PackedStringArray:
    var warnings: PackedStringArray = []
    if _has_cycle():
        warnings.append("R-LINT-EDITOR-001 BLOCKING: requires_letter_ids 循环 [...]")
    if _prose_below_min():
        warnings.append("R-LINT-EDITOR-005 BLOCKING: prose_key 解析后字数低于 50")
    return warnings

# inspector 字段级条件显隐（保留，用途不同——不做加载期数据校验）
func _validate_property(property: Dictionary) -> void:
    pass
```

**EditorPlugin** `tools/editor_plugins/lint_dashboard/`：
1. 注册自定义 `EditorInspectorPlugin`，在 `_parse_begin(object)` 中：若 `object.has_method("validate")` → 调 `object.validate()` → 拿到 `PackedStringArray` → 在 inspector 顶部按 severity 解析 rule_id 前缀插入红 / 黄警告条
2. dock 面板扫描 `assets/data/**/*.tres` 全集，向每个 `Resource` 实例调 `validate()` 汇总破损资源列表（写作者一眼看完整项目状态）

`is_buildable=false` 标记由 `validate()` 返回的 `PackedStringArray` 中是否含 `"BLOCKING"` 子串决定（Tier-2 lint_runner 复用同一判定）。

### D-5: Tier-2 CI 实现机制

> **重要**：godot 4.6 `--headless --script` 入口脚本必须 `extends SceneTree`（或 `MainLoop`），否则会被静默忽略（godot-specialist 审计 2026-05-17 确认）。

入口三件套：

1. **`tools/ci/lint_runner.gd`**（headless GDScript）：

   ```gdscript
   extends SceneTree   # ← 必须；否则 godot --headless --script 静默 no-op

   func _init() -> void:
       var fail_count := 0
       for path in _scan_all_tres():
           var res = load(path)
           if res != null and res.has_method("validate"):
               var warnings: PackedStringArray = res.validate()
               for w in warnings:
                   if w.begins_with("R-") and w.contains("BLOCKING"):
                       push_error(w + " @ " + path)
                       fail_count += 1
                   else:
                       push_warning(w + " @ " + path)
       fail_count += _run_gut_reflection_rules()   # STATIC_SLOTS↔@export
       fail_count += _run_grep_rules()             # forbidden patterns
       fail_count += _meta_lint_registry()         # rule registry self-check
       quit(fail_count)   # exit code = BLOCKING fail count
   ```

2. **GitHub Actions grep job** —— 跑纯 shell grep 类规则（forbidden 字面量、debug API 泄漏、`autumn_total_days` 一致性）。极快（<5s），失败立刻反馈

3. **`tools/ci/determinism_harness.gd`** —— 对 R-DET-* 类规则跑 N 次 replay 比对（**本 ADR 仅锁工程契约**：harness 调用规约 + 比对规则；具体公式 deterministic 性质留给 Determinism ADR）

CI workflow（`.github/workflows/lint.yml`）：

```yaml
jobs:
  grep-lint:    runs-on: ubuntu-latest, ~5s
  godot-lint:
    runs-on: ubuntu-latest
    steps:
      - run: sudo apt-get install -y libfontconfig1 libxcursor1
      - run: |
          godot --headless --no-header \
                --rendering-driver opengl3 --audio-driver Dummy \
                --script tools/ci/lint_runner.gd
  determinism:  runs-on: ubuntu-latest, replay × 5 比对哈希, ~60s
```

三 job 并行；任一 fail → PR 卡。`opengl3 + Dummy audio` 避免 4.5+ AccessKit / Shader Baker 在 Linux runner 上的初始化警告污染日志。

### D-6: Determinism Harness 规则（本 ADR 承担工程契约部分）

**规则 R-DET-HARNESS-001（BLOCKING, tier=ci）**：CI determinism harness 必须：

1. 加载相同 SaveData 输入 `tests/fixtures/determinism/baseline_save.tres`
2. 跑 `LetterDataSystem.deserialize() → 计算 reachability → serialize()` 完整循环 N=5 次
3. 比较 5 次输出的 SHA-256 哈希 —— 必须全等
4. 任一不等 → 立刻 fail，输出 5 个哈希 + diff 第一处字段

**本 ADR 不锁**：哪些公式必须 deterministic、随机数源策略、map 迭代顺序保证 —— 这些是 Determinism ADR（下一个 ADR）的内容。

本 ADR **仅**锁 harness 的工程契约：N=5、SHA-256 全文比对、fixture 路径、fail 报告格式。

### D-7: 失败 UX

**Tier-1**（写作者面对 Inspector）：
- 红色边框包裹破损 Resource
- Inspector 顶部黄 / 红条显示首行 warning：`R-LINT-EDITOR-005 BLOCKING: prose_key 解析后 < 50 字 (current: 23)。锚点: design/gdd/letter-data-system.md § 6 prose 燃料保底。修法: 编辑 i18n .csv 把 'letter_grandma_03' 写到至少 50 字。`
- 写作者 dock 面板（lint dashboard）按 GDD 分组列出当前破损 Resource 总数

**Tier-2**（PR check）：

```
❌ R-LINT-CI-007 BLOCKING:
   STATIC_SLOTS list ⟷ SaveData @export 字段集合不一致
   STATIC_SLOTS = ["letter_data", "time_calendar", "scene_manager"]
   SaveData @export = ["letter_data", "time_calendar", "scene_manager", "resident_profile"]
   差集: SaveData has "resident_profile" not in STATIC_SLOTS
   锚点: design/gdd/save-load.md L1283 / Rule 2.3
   ADR: ADR-0004 D-1 STATIC_SLOTS 静态列表
   修法: 在 src/save_system/save_data.gd::STATIC_SLOTS 追加 "resident_profile"
```

### Architecture Diagram

```
                   ┌─────────────────────┐
                   │  Writer (Inspector) │
                   └──────────┬──────────┘
                              │ saves .tres
                              ▼
        ┌──────────────────────────────────────────┐
        │  @tool Resource 子类                      │
        │  func validate() -> PackedStringArray    │ ← T-1 入口
        │  + _validate_property (字段显隐)          │
        └────────────────┬─────────────────────────┘
                         │ EditorInspectorPlugin 调 validate()
                         ▼
        ┌──────────────────────────────────────────┐
        │  EditorPlugin: lint_dashboard dock        │
        └────────────────┬─────────────────────────┘
                         │ writer pushes PR
                         ▼
        ┌──────────────────────────────────────────┐
        │  GitHub Actions:                          │
        │   ├─ grep-lint job                        │ ← T-2
        │   ├─ godot-lint job (headless --script    │
        │   │   lint_runner.gd extends SceneTree)   │ ← T-2 调同一 validate()
        │   └─ determinism job (harness × N=5)      │ ← T-2 + R-DET
        └────────────────┬─────────────────────────┘
                         │ exit==0 → merge ok
                         ▼
                       main

        中央真理: tools/ci/lint_rules.yaml
        ↑ 同时被 T-1 (lint_dashboard 读), T-2 (lint_runner 读), 写作者反向索引
```

### Key Interfaces

```gdscript
# tools/ci/lint_runner.gd —— Tier-2 入口
extends SceneTree
func _init() -> void                          # exit code = BLOCKING fail count via quit()

# Resource 子类约定（letter-data / resident-profile / time-calendar 各自实现）
@tool class_name <X>Resource extends Resource
func validate() -> PackedStringArray            # T-1 + T-2 共用入口（普通方法，非虚方法）

# tools/editor_plugins/lint_dashboard/inspector_plugin.gd
class_name LintInspectorPlugin extends EditorInspectorPlugin
func _can_handle(object: Object) -> bool        # 判 has_method("validate")
func _parse_begin(object: Object) -> void       # 调 validate() + 渲染警告条

# tools/ci/determinism_harness.gd
extends SceneTree
func _init() -> void                            # replay N=5, SHA-256 比对, quit(fail_count)
```

## Alternatives Considered

### Alternative B: 单层 CI-only

- **Description**: 放弃编辑器期 lint，所有规则只在 PR / CI 阶段跑
- **Pros**: 实现简单（一个 lint_runner.gd 即可）；规则集中；不需写 EditorPlugin
- **Cons**: 写作者反馈循环 10–30 分钟（push → runner → 看 log）；新人 PR 时一次报 50 条错；写作流程被 PR cycle 切碎；letter prose 不达标这种字段级问题要等 PR 才发现极其挫败
- **Rejection Reason**: 本项目核心创作群体是写作者（letter / monologue / resident profile 占内容总量 70%+），他们不能容忍 PR 反馈循环；编辑器即时反馈是产能必需

### Alternative C: Pre-commit hook 主导

- **Description**: 本地 git hook 跑 lint，CI 仅兜底
- **Pros**: 本地反馈比 PR 快（commit 时即查）
- **Cons**: (1) 新人易绕过（`git commit --no-verify`、未装 hook、Windows / macOS hook 安装不一致）；(2) hook 依赖外部工具版本（python? node?）违反 Constraint "不引入额外语言"；(3) 不解决"写作者在 Inspector 编辑过程中实时看到错误"的核心需求（hook 仅在 commit 时才跑）
- **Rejection Reason**: Tier-1 编辑器 lint 已覆盖"实时反馈"；Tier-2 CI 已覆盖"merge 卡死"；pre-commit 是冗余夹层而非独立价值

### Alternative D: 第三方 GDScript linter（gdtoolkit）

- **Description**: 直接用社区 `gdformat` / `gdlint`（gdtoolkit）替代自研 lint runner
- **Pros**: 开箱即用；社区维护
- **Cons**: (1) gdtoolkit 仅检查代码风格（缩进、命名），无业务规则能力；(2) 跨 Resource 业务规则（cycle / STATIC_SLOTS diff / autoload 顺序）gdtoolkit 不可能内建；(3) 仍需自研业务 lint，多一个工具链复杂度
- **Rejection Reason**: 互补不替代——gdtoolkit 处理代码风格（独立采纳，不在本 ADR 范围）；本 ADR 处理业务规则

## Consequences

### Positive

- 写作者实时反馈（Inspector 红框）—— 创作流不被 PR cycle 阻断
- 30+ GDD 散落规则被收编进单一 YAML，删 / 改 / 索引都有正源
- ADR-0002 / 0004 / 0006 工程契约首次有 enforcement 路径——契约不再仅靠 review 卡
- v3 review 4 个 partial TR + 7 个 gap TR 直接关闭
- Determinism harness 工程契约就位，Determinism ADR 可专注公式而无需重做 harness
- `validate()` 单一普通方法同时服务编辑器与 CI，避免 Node / Resource API 分裂

### Negative

- 一次性建表成本：~30 条规则全数登记 + 5 个 Resource 子类加 `@tool` + EditorInspectorPlugin + lint_runner.gd —— 估 5–8 sprint days
- `@tool` 注解 + `validate()` 在 Resource 重 IO 路径会让 Inspector 编辑略慢（实测必要时降为定时器）
- lint_rules.yaml 与 GDD 双源同步成本——通过 `gdd_anchor` 字段 + /architecture-review 校验缓解
- CI 增加 ~60s 跑时（grep 5s + godot 30s + determinism 60s 并行实际 ~60s）

### Risks

- **R-1**: Resource 子类作者忘记 `@tool` 注解 → `validate()` 在编辑器期不被调用 → **Mitigation**: meta-lint R-LINT-CI-META-001 反向 grep `lint_rules.yaml` 中所有 `tier=editor` 的 `enforcement_path` 文件，确认头部含 `@tool`，未含 → CI fail
- **R-2**: lint_rules.yaml 累积规则越来越多 → 维护负担 → **Mitigation**: /architecture-review 周期性扫"过去 3 个月未触发的规则"建议归档；GDD revision 时强制走 propagate-design-change 同步规则
- **R-3**: 写作者用 `[lint-ack: R-LINT-XXX]` 滥用 ack 绕过 WARNING → **Mitigation**: PR template 要求每个 ack 一行写作意图；review 阶段检查
- **R-4**: CI determinism harness fixture (`baseline_save.tres`) 自身被 schema 演化破坏 → **Mitigation**: ADR-0004 5-step alias 保证 fixture 永远可加载；harness 在 alias 失败时优雅退化为"跳过比对，标 SKIP not BLOCKING"
- **R-5**: 写作者新建 Resource 子类时忘记加 `validate()` 普通方法 → lint 静默不跑 → **Mitigation**: `lint_runner.gd` 自检阶段对所有 `lint_rules.yaml` 中 `tier=editor` 的 `enforcement_path` 反向 grep 确认 `func validate()` 存在，未实现 → CI 直接 fail（meta-lint R-LINT-CI-META-002）

## GDD Requirements Addressed

| GDD System | Requirement | How This ADR Addresses It |
|------------|-------------|--------------------------|
| save-load.md | TR-save-load-016（STATIC_SLOTS↔@export 反射 GUT） | R-LINT-CI-007 注册到 lint_rules.yaml，由 lint_runner.gd `_run_gut_reflection_rules()` 反射跑 |
| save-load.md | TR-save-load-018（slot snake_case rename CI 卡） | R-LINT-CI-006 grep `SaveData.@export var` + 静态白名单比对 |
| save-load.md | TR-save-load-019（user://save 字面量限制） | R-LINT-CI-008 GitHub Actions grep job |
| save-load.md | TR-save-load-020（debug_* API release 守卫） | R-LINT-CI-005 grep `func debug_` 必在 `if OS.is_debug_build()` 守卫内 |
| save-load.md | TR-save-load-026（UX 禁词 grep） | R-LINT-CI-009 grep job + 禁词清单 `tools/ci/ux_blocklist.txt` |
| time-calendar.md | TR-time-calendar-001（DayManager 第一 autoload） | R-LINT-EDITOR-014（编辑器期 ConfigFile.load("res://project.godot")）+ R-LINT-UNIT-001 GUT 双轨 |
| time-calendar.md | TR-time-calendar-010（residual signal 不发射） | R-LINT-EDITOR-015 校验 ResidualPhaseConfig 上 emit_signals_on_advance=false |
| letter-data-system.md | TR-letter-data-013（编辑器加载期校验流水线） | R-LINT-EDITOR-001..010：cycle / dup id / arc 1+2+3 / journal 30-80 / postman 矩阵 / sidecar pub / available>=expires / on_prereq_missed_effects 强制 |
| resident-profile.md | TR-resident-profile-021（14 lint L1-L14） | R-LINT-EDITOR-011..024 完整映射 |
| resident-profile.md | TR-resident-profile-023（reload-only-static API 协议） | R-LINT-CI-010 grep `ResourceLoader.load.*ResidentProfile` 必在 ResidentDataSystem.gd 内 |
| (cross-cutting) | ADR-0008 D-7 forbidden patterns 4 条 | R-DET-001（gameplay_state_rng）+ R-DET-002（wall_clock）+ R-DET-003（ticks_msec）+ R-DET-004（dict iteration WARNING） |
| (cross-cutting) | ADR-0008 D-2 + R1/R3 mitigation | R-DET-005（StringName `<` 比较防御 grep）|
| (cross-cutting) | 实施 ADR-0009 / ADR-0010 / ADR-0011 forbidden patterns 工程闭环 | R-LINT-CI-011（return_to_location_id 0 命中）+ R-LINT-CI-012（current_scene_id Variant 0 命中）+ R-LINT-CI-013（mark_delivered 调用方白名单）+ R-LINT-CI-014（dialogue path 不进 SaveData root）+ R-LINT-CI-015（residual mutator 守卫 WARNING）+ R-LINT-CI-016（sidecar status build-gate）+ R-LINT-CI-017（i18n_key TranslationServer 全量解析门）|
| scene-management.md | autoload 顺序（Rule 1） | R-LINT-EDITOR-014 / R-LINT-UNIT-001 共用 |

## Performance Implications

- **CPU**: Tier-1 `validate()` 每次 Inspector 选中 Resource 跑一次 —— 单条 letter ~1ms（不含 i18n 解析），不影响交互；Tier-2 lint_runner.gd 反射全 .tres 集合 ~5–15s（项目数据量级估算）
- **Memory**: 编辑器 lint dashboard dock 持有 Resource 索引 ~几 MB；运行期零负担（`@tool` 代码 release build 自动剥离）
- **Load Time**: 编辑器启动多 ~200ms 注册 EditorPlugin；运行期游戏启动零影响
- **Network**: NA

## Migration Plan

0. **Sprint N（前导一步）**: 在 control manifest 中固化"所有需 lint 的 Resource 子类必须 `@tool` + 实现 `validate() -> PackedStringArray` 普通方法"，并在 `lint_rules.yaml` `enforcement_path` 字段对应 `script.gd::validate()`
1. **Sprint N**: 落 lint_rules.yaml 骨架 + lint_runner.gd（`extends SceneTree`）自检入口 + 1 条 sentinel 规则（R-LINT-CI-007 STATIC_SLOTS↔@export，最高 ROI）+ EditorInspectorPlugin 骨架
2. **Sprint N+1**: 收口 4 个 partial TR（R-LINT-CI-007 / -009 / -005、R-LINT-EDITOR-014）
3. **Sprint N+2**: letter-data 编辑器流水线 R-LINT-EDITOR-001..010
4. **Sprint N+3**: resident-profile L1-L14 = R-LINT-EDITOR-011..024
5. **Sprint N+4**: determinism harness（**已就绪**：ADR-0008 Accepted 2026-05-17；R-DET-001..005 已注册到本 ADR D-2，落 lint_rules.yaml 即可启用 `_run_grep_rules()` 调用路径；R-DET-HARNESS-001 N=5 SHA-256 重放回归测试可立即开写）
6. **Sprint N+5**: ADR-0009/0010/0011 工程闭环 lint（**已注册**：R-LINT-CI-011..017 共 7 条 — 011/012 V-6 grep 防御 + 013 mark_delivered 调用方白名单 + 014 dialogue path 不进 SaveData root + 015 residual mutator 守卫 WARNING + 016/017 build-gate 外部 enforcer。落 lint_rules.yaml 后 011..015 由 `_run_grep_rules()` 调；016/017 经 `_run_external_tools()` 调 `tools/check_monologue_status.gd` + `tools/check_i18n_keys.gd`，需在 N+5 完成两脚本 BLOCKING fixture 测试 V-2 闭环）

已有源代码：暂无 lint 相关代码，纯新增；不需要旧代码迁移。

## Validation Criteria

- **V-1**: lint_rules.yaml 规则总数 ≥ v3 review 标记的 7 gap + 4 partial = 11；可扩展
- **V-2**: 每条 BLOCKING 规则均有自动测试：构造一个故意破损的 fixture，断言 lint_runner 返回 exit≠0 且报告含正确 rule_id
- **V-3**: PR CI 三 job 总耗时 < 90s（grep 5s + godot 30s + determinism 60s，并行 ~60s + 上下文 30s）
- **V-4**: 写作者用户测试：3 名写作者各故意制造 5 类破损（缺 prose、cycle、单弧、孤儿 sender、ai_draft），检验编辑器红框 + 提示文本是否能让其在 < 2 分钟自行定位修复
- **V-5**: 6 个月后跑 `/architecture-review` 检查 lint_rules.yaml 中是否有"过去 3 个月零触发"的规则——若有需 review 是否过时

## Related Decisions

- ADR-0001 Save-Load End-to-End Performance Budget（CI baseline +20% 回归阈值由本 ADR 未来 perf-baseline lint 类承载 —— 待编号 R-LINT-CI-TBD-perf-baseline，旧 prose 占位 R-LINT-CI-011 已于 2026-05-17 post-v8+manifest amendment 改绑 ADR-0009 D-1）
- ADR-0002 Autoload Load Order Charter（D-1 顺序由本 ADR R-LINT-EDITOR-014 + R-LINT-UNIT-001 enforce）
- ADR-0004 Save Schema Charter（STATIC_SLOTS 由本 ADR R-LINT-CI-007 enforce；slot rename 由 R-LINT-CI-006 enforce；alias 漂移由未来编号 R-LINT-CI-TBD-alias-drift enforce —— 旧 prose 占位 R-LINT-CI-012 已于 2026-05-17 post-v8+manifest amendment 改绑 ADR-0009 D-1）
- ADR-0006 State Ownership Charter（residual_write_deny 由本 ADR R-LINT-EDITOR-016 + 未来编号 R-LINT-CI-TBD-residual-write enforce —— 旧 prose 占位 R-LINT-CI-013 已于 2026-05-17 post-v8+manifest amendment 改绑 ADR-0010 D-2；residual mutator 守卫已由 R-LINT-CI-015 间接覆盖 ADR-0006 D-5）
- ADR-0008 Determinism Charter（D-7 forbidden patterns 4 条 + D-2 StringName 防御 1 条 = R-DET-001..005，由本 ADR D-2 注册到 lint_rules.yaml；R-DET-HARNESS-001 N=5 SHA-256 重放工程契约由本 ADR D-6 提供，ADR-0008 D-6 锁语义层 fixture 范围）
- ADR-0009 Dialogue Resume Carve-Out（D-1 SaveData schema 删 `return_to_location_id` + `current_scene_id: int` 单一类型 = R-LINT-CI-011/012 由本 ADR D-2 注册，V-6 grep 防御要求落地）
- ADR-0010 State Machine Charter（D-2 `DialogueScene.scene_finished` 单点触发器 + D-4 residual freeze 跨 3 SM = R-LINT-CI-013/014/015 由本 ADR D-2 注册；R-LINT-CI-014 是 dialogue path 不进 SaveData root 衍生 grep；R-LINT-CI-015 WARNING 级别允许 owner 系统内部 ack 豁免）
- ADR-0011 Content/i18n Pipeline（D-4 build-gate sidecar/i18n 扫描门 = R-LINT-CI-016/017 由本 ADR D-2 注册中心化；ADR-0011 D-4 是 source spec，本 ADR D-2 是中央注册）
- 后续 Determinism ADR（公式 deterministic 性质由其定义；harness 工程契约由本 ADR D-6 锁）
- design/gdd/save-load.md / time-calendar.md / letter-data-system.md / resident-profile.md / scene-management.md（lint 锚点反向索引到 GDD）



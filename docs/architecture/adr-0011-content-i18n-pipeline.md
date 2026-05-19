# ADR-0011: Content / i18n Pipeline — Sidecar .md Body + .po Translation + Permanent Cache + Dev-Only Reload + Build-Gate Sidecar Scan

## Status

Accepted (2026-05-17, promoted post-v8 — 4 前置依赖 ADR-0001/0002/0007/0008 全 Accepted ✓；architecture-review v8 验证 0 cross-ADR 冲突（55 配对累计）/ 0 engine compatibility 问题 / 0 GDD revision flags / 7 TR GAP→COVERED 翻转（letter-data-001/002/017/020/022 + resident-profile-001/002）；lean review 模式 godot-specialist 二次 audit 跳过，理由：MEDIUM Knowledge Risk 仅在 Alt-4 reject 路径，accept 路径全 LOW；R-2 mitigation 已含 build-time R-LINT-CI-017 阻断 missing key）

## Date

2026-05-17

## Engine Compatibility

| Field | Value |
|-------|-------|
| **Engine** | Godot 4.6 |
| **Domain** | Localization / Resource (跨域：UI 文本 + 资源加载 + 构建工具链) |
| **Knowledge Risk** | MEDIUM — Localization 域 4.5 引入 CSV plural form + AccessKit live preview，4.6 D3D12 默认未涉及本域；ResourceLoader / FileAccess / TranslationServer API 自 4.0 GA 稳定 |
| **References Consulted** | `docs/engine-reference/godot/VERSION.md`、`docs/engine-reference/godot/breaking-changes.md`（Localization 行 21-22 / Accessibility 行 36-37 / FileAccess.store_* 返回 bool 行 52）、`docs/engine-reference/godot/modules/ui.md`（live translation preview） |
| **Post-Cutoff APIs Used** | TranslationServer.translate / set_locale (4.0 GA, LOW)；FileAccess.get_as_text (LOW)；ResourceLoader.load (LOW)；CSV 内置 plural form (4.5+, MEDIUM — 本 ADR 不依赖) |
| **Verification Required** | (1) Steam Deck 基线下 body-text first-load P95 ≤ 16ms (FAT32 SD 卡场景) (2) TranslationServer.translate 命中率 100% (build-time lint 保证) (3) reload_letter_registry / reload_resources dev-only 守卫 grep 防泄漏 (4) `letter_body_text_cache` 永久驻留 ≤ 25KB（25 letter × ≤1KB md）+ resident profile cache ≤ 36KB（12 resident × 3 sidecar × ≤1KB） |

## ADR Dependencies

| Field | Value |
|-------|-------|
| **Depends On** | ADR-0001 (perf budget tier — 本 ADR 新增 body-text first-load P95 ≤ 16ms 子预算)、ADR-0002 (autoload 锁 — 本 ADR 不新增 autoload)、ADR-0007 (lint runner host — `tools/check_monologue_status.gd` 注册为 R-LINT-CI-016 + i18n key 解析校验 R-LINT-CI-017)、ADR-0008 D-1 (gameplay-state 路径禁 wall-clock — reload 路径不能影响确定性)、forbidden_pattern `debug_api_release_leak` (reload_* 必须 OS.is_debug_build 守卫) |
| **Enables** | 后续 H4 散落 GDD-detail 系统 ADR（resident-profile / time-calendar / save-load）借此 i18n 协议落实其各自 user-facing 字符串字段；Inner Monologue 草稿管线（写作者编辑 .md → 游戏热重载）支持的产能基线 |
| **Blocks** | Epic Letter Delivery & Dialogue（信件 UI 必须先有 i18n_key 解析路径）、Epic Resident Profile MVP（侧写 UI 同款依赖）、Epic Build Pipeline（check_monologue_status sidecar 扫描门必须在 lint_runner 上挂入） |
| **Ordering Note** | 本 ADR 与 ADR-0007 是相互引用关系而非循环：ADR-0007 提供 lint_rules.yaml + lint_runner.gd 通用 host，ADR-0011 仅注册 2 条新 lint rule（R-LINT-CI-016/017）。挂接点已在 ADR-0007 D-2 amendment 待办列表声明，本 ADR 写完后 ADR-0007 D-3 amendment 一次性锁定。 |

## Context

### Problem Statement

10/10 ADR Accepted 但 architecture-review v7 Coverage 60.5% 仍未达 70% PASS 门槛。剩余 47 gap 中，Wave H3「Content/i18n Pipeline」是单 ADR 最大 ROI 增量（~7 TR），覆盖 letter-data + resident-profile 两大 Foundation 系统的「user-facing 字符串字段如何解析」「外置 .md 正文文本如何加载与缓存」「reload 协议」「构建期 sidecar 状态扫描」「Steam Deck 性能预算」5 个跨 ADR 协议尚未技术锁定的关键问题。这些协议一旦缺失，writer 团队（独立工作流：编辑 content/letters/*.md 不重启游戏）和 programmer 团队（要求 reload_*() 接口稳定 + dev-only 安全）将无法并行推进。

### Constraints

- **不新增 autoload**（ADR-0002 D-1 + forbidden_pattern `extra_autoload_without_adr`）— 解析路径必须复用 letter-data / resident-profile 已存在的 autoload 或走 class_name 静态工具
- **不重读 main.res**（save-load Rule 8 D8 锁）— hot reload 仅作用于内容资源（.tres / .md / .po），与存档迁移正交
- **release build 防泄漏**（forbidden_pattern `debug_api_release_leak`）— 所有 reload_* 必须 `if OS.is_debug_build()` 守卫 + CI grep
- **确定性**（ADR-0008 D-1）— gameplay-state 推进路径不读 mtime / wall-clock；hot reload 仅在 dev console 命令显式触发
- **Steam Deck SD 卡 IO**（FAT32 / exFAT 单文件 stat 1-5ms 实测）— 不可在游戏循环内做 mtime 检查
- **MVP 中文 only**（systems-index.md L48 Localization 框架 deferred 到 Full Vision）— .po 走单 locale，但字段命名保留 `_zh` 后缀以便 future Beta 扩展

### Requirements

- **TR-letter-data-001**: LetterResource (.tres) 持有 schema 字段；正文文本外置为 `content/letters/{id}_{locale}.md` 按需加载并支持热重载
- **TR-letter-data-002**: 所有 user-facing 字符串字段是 i18n_key（指向 .po 或同等格式）；机器可读字段保持英文 ID 不翻译
- **TR-letter-data-017**: `tools/check_monologue_status.gd` 在构建管线中扫描所有 letter sidecar；status ∉ {polished, locked} 则拒绝构建
- **TR-letter-data-020**: `reload_letter_registry()` dev-only API：只重读静态 LetterRegistry .tres，不重置 runtime per_letter_state
- **TR-letter-data-022**: 性能预算（Steam Deck baseline）：L1 evaluation P95 ≤ 2ms / body-text first-load P95 ≤ 16ms / serialize P95 ≤ 0.7ms（100 次循环）
- **TR-resident-profile-001**: ResidentProfile (.tres) Resource 子类持有 schema 字段；侧写正文 / 家世 / 邮差私人笔记外置为 `content/residents/{id}_{locale}.md` 按需加载并支持热重载
- **TR-resident-profile-002**: 所有 user-facing 字符串字段是 i18n_key（指向 `content/i18n/residents_{locale}.po`）；机器 ID 用英文 snake_case StringName 不翻译

## Decision

本 ADR 锁定 5 个跨域子决策（D-1..D-5）。

### D-1: 内容仓库目录契约（Content Repository Layout）

固定项目内容根目录为 `content/`，下分 4 个子目录，每个目录的所有权与命名约束如下：

```
content/
├── letters/                              # letter-data 系统私域
│   ├── {id}_zh.md                        # 信件正文（MVP 中文 only；_zh 后缀保留扩展空间）
│   └── {id}.status.yml                   # sidecar：{ status: draft|reviewed|polished|locked, last_polished_at: ISO8601, body_hash: sha256[:16] }
├── residents/                            # resident-profile 系统私域
│   └── {id}_zh.md                        # 侧写 / 家世 / 邮差私人笔记三段，YAML front-matter 分段
└── i18n/                                 # 翻译表共享域
    ├── letters_zh.po                     # letter-data 域 user-facing strings（subject / subtext / postman_reads / 等）
    ├── residents_zh.po                   # resident-profile 域（display_name / leave_reason / 等）
    └── ui_zh.po                          # UI 通用文本（按钮 / 错误信息 / 等；范围超 H3）
```

**规则**：
- `{id}` 严格 snake_case StringName，与 .tres 资源 `id` 字段 1:1 对应（路径派生 = 单一真值源）
- `_zh` locale 后缀小写 ISO 639-1；MVP 仅 zh，未来 en / ja 加列时不变路径模板
- 写作者只动 `*.md` + `*.po` + `*.status.yml`；programmer 只动 `*.tres` schema；两条路径不交叉

### D-2: 文本加载与缓存协议（Text Load + Cache Protocol）

**Body 文本（`{id}_{locale}.md`）**：

```gdscript
# letter-data autoload 私有字段
var _letter_body_text_cache: Dictionary = {}  # key: "letter_01_zh", value: String

# 公开 API
func get_body_text(letter_id: StringName) -> String:
    var locale: StringName = TranslationServer.get_locale()
    var cache_key: StringName = StringName("%s_%s" % [letter_id, locale])
    if _letter_body_text_cache.has(cache_key):
        return _letter_body_text_cache[cache_key]
    var path: String = "res://content/letters/%s_%s.md" % [letter_id, locale]
    var file := FileAccess.open(path, FileAccess.READ)
    if file == null:
        push_error("letter body missing: %s" % path)
        return ""
    var text: String = file.get_as_text()
    _letter_body_text_cache[cache_key] = text
    return text
```

**缓存策略**：永久驻留至游戏退出（生命期 = autoload 生命期）。Dev 期 `reload_letter_registry()` 调用清空 `_letter_body_text_cache.clear()` + 重读 LetterRegistry .tres + 下次 `get_body_text` 重新冷读取。Release build 内永不清除。

**为什么永久缓存**：MVP 25 信 × 平均 1KB md ≈ 25KB；resident 12 × 3 段 × 1KB ≈ 36KB；总计 ≤ 100KB 远低于 ADR-0001 内存预算（2GB ceiling 的 0.005%）。LRU 引入换入换出抖动会破坏 P95 16ms 预算；stat-based read-through 在 Steam Deck SD 卡引入 1-5ms 不可控延迟。永久缓存是「内存换确定性」的合理交换。

**i18n_key（user-facing 字符串）**：

```gdscript
# 调用方（letter UI / resident UI）
var subject: String = tr(letter.subject_key)  # 直接调 TranslationServer 单例
```

不引入 I18nService 包装层（节省一层抽象 + 与 Godot 4.6 idiomatic 一致 + 利用 4.5 live translation preview 编辑器特性）。Missing key 行为：`tr()` 内置返 key 本身 — 由 build-time R-LINT-CI-017 解析所有 i18n_key 字段并交叉校验 .po 完整性，build-time 失败优于 runtime 显示「letter_01_subject」原始 key 给玩家。

### D-3: 热重载协议（Hot Reload Protocol — Dev-Only）

**接口签名（letter-data autoload 私有 + 公开 API）**：

```gdscript
# letter-data autoload
func reload_letter_registry() -> void:
    if not OS.is_debug_build():
        push_error("reload_letter_registry() called in release build — banned by ADR-0011 D-3")
        return
    _letter_body_text_cache.clear()                      # body .md 缓存清空
    _letter_registry = load("res://content/letters/letter_registry.tres") as LetterRegistry
    TranslationServer.reload_translations()              # .po 重读
    # 注意：runtime per_letter_state（已交付 / 已读 / 等）一律不动
    push_warning("[dev] letter registry + body cache + i18n reloaded; runtime state untouched")
```

**resident-profile autoload 同形**：`reload_resources()` 名称与 GDD § Edge Cases L469 + TR-resident-profile-023 对齐。两个 API 形成对称协议：

| API | 系统 | dev-only 守卫 | 重读对象 | 不动对象 |
|---|---|---|---|---|
| `reload_letter_registry()` | letter-data | `OS.is_debug_build()` | LetterRegistry .tres + body .md cache + .po | `_per_letter_state`（runtime） |
| `reload_resources()` | resident-profile | `OS.is_debug_build()` | ResidentRegistry / Postman / RelationMatrix .tres + body .md cache + .po | `_per_resident_state`（runtime） |

**触发**：dev console 命令（项目设置 `application/run/main_scene` 中 F5 hotkey 注册），不走 file watcher（Godot 4.6 运行中游戏进程拿不到编辑器 watcher 事件，自建 OS 轮询会破坏 ADR-0008 D-1 确定性）。

### D-4: 构建期 sidecar 扫描门（Build-Gate Sidecar Scan）

`tools/check_monologue_status.gd extends SceneTree` 独立可执行脚本，注册为 ADR-0007 lint_rules.yaml 的 R-LINT-CI-016：

```yaml
# lint_rules.yaml（ADR-0007 D-2 amendment 同步追加）
- id: R-LINT-CI-016
  tier: ci
  description: "letter sidecar status must be polished or locked for release build"
  enforcer: "tools/check_monologue_status.gd"
  failure_mode: reject_build
  scope: "release"

- id: R-LINT-CI-017
  tier: ci
  description: "all user-facing i18n_key fields in .tres resources must resolve in target locale .po"
  enforcer: "tools/check_i18n_keys.gd"
  failure_mode: reject_build
  scope: "release + dev"
```

**check_monologue_status.gd 算法**：
1. 扫 `content/letters/*.status.yml` 全部 sidecar
2. 解析 `status` 字段；不在 `{polished, locked}` 集合 → 写入 `_failures` 数组
3. `_failures.is_empty()` → quit(0)；否则 push_error 列出违例 letter id + 当前 status，quit(1)

**check_i18n_keys.gd 算法**（本 ADR 同时引入）：
1. 加载所有 LetterResource / ResidentProfile .tres
2. 列举 schema 中 type=`i18n_key` 字段值（如 `letter_01_subject_key`）
3. 对每个 key 调 `TranslationServer.translate(key)` 在每个目标 locale 下检查返回值 ≠ key 本身
4. 任一未解析 → quit(1) + push_error 列出 key + 缺失 locale

CI 入口（`.github/workflows/ci.yml` 通过 ADR-0007 lint_runner.gd 路径）：
```bash
godot --headless --script tools/lint_runner.gd -- --tier=ci
```

### D-5: 性能预算与 verification（Performance Budget + Verification）

**新增预算 budget triplet（letter-data 域内，挂入 ADR-0001 foundation tier）**：

| 操作 | P95 预算 | 测量场景 | 测试 fixture |
|---|---|---|---|
| Body-text first-load | 16ms | Steam Deck FAT32 SD 卡冷启动后首次 `get_body_text` | `tests/perf/test_letter_body_first_load.gd`（100 次循环，每次清缓存重读） |
| Body-text cached read | 0.1ms | 同上场景缓存命中 | 同 fixture，第 2..100 轮 |
| L1 evaluation | 2ms | LetterDataSystem.evaluate_route_level1() | TR-letter-data-022 既有 fixture 复用 |
| Serialize | 0.7ms | LetterDataSystem.serialize() | ADR-0001 既有 fixture |

**P99 对应阈值**：1.5x P95（24ms / 0.15ms / 3ms / 1.05ms），非 blocking 但需写入 perf-profile 报告供 polish 阶段优化。

**Verification 触发点**：
- Sprint Polish 阶段一次基线 perf-profile run（Steam Deck 真机）
- ADR-0007 R-LINT-CI lint_runner.gd 不负责 perf（perf 走独立 `/perf-profile` skill）

### Architecture Diagram

```
[Writer Workspace]                    [Game Runtime]                          [Build Pipeline]
                                                                              
content/letters/                      letter-data autoload                    tools/lint_runner.gd
  letter_01_zh.md  ────────read────►  _letter_body_text_cache                   │
  letter_01.status.yml                  └─ get_body_text(id) -> String          ├─R-LINT-CI-016──►check_monologue_status.gd
                                      reload_letter_registry() [dev]           │   └─ reject if status ∉ {polished, locked}
content/residents/                                                              │
  old_li_zh.md     ────────read────►  resident-profile autoload                ├─R-LINT-CI-017──►check_i18n_keys.gd
                                       _resident_body_text_cache                │   └─ reject if any i18n_key not in .po
content/i18n/                                                                   │
  letters_zh.po    ────────read────►  TranslationServer (Godot built-in)       └─R-LINT-CI-018──►check_letter_schema.gd (existing ADR-0007)
  residents_zh.po                       └─ tr(key) -> String                  
                                      reload_translations() [dev]              
                  ▲                                                            
                  │                                                            
                  └────────────dev console F5 trigger───────────────────────────
                  
                  [Static .tres only, not main.res — save-load Rule 8 D8 lock]
```

### Key Interfaces

```gdscript
# letter-data autoload (existing — adds 2 methods)
class_name LetterDataSystem extends Node

func get_body_text(letter_id: StringName) -> String           # NEW
func reload_letter_registry() -> void                          # NEW (dev-only)

# resident-profile autoload (existing — adds 2 methods)
class_name ResidentDataSystem extends Node

func get_body_text(resident_id: StringName, section: StringName) -> String   # NEW; section ∈ {profile, family, postman_note}
func reload_resources() -> void                                              # NEW (dev-only)

# Build-time scripts (independent SceneTree-extending tools)
extends SceneTree
# tools/check_monologue_status.gd — implements R-LINT-CI-016
# tools/check_i18n_keys.gd       — implements R-LINT-CI-017

# i18n call site (any UI)
var label_text := tr(some_resource.subject_key)               # Godot built-in TranslationServer
```

## Alternatives Considered

### Alternative 1: I18nService autoload 包装层

- **Description**: 新增 I18nService autoload，封装 TranslationServer + missing-key fallback + locale switch hook
- **Pros**: 单一入口便于 mocking；可在 missing key 时返游戏内更友好的字符串
- **Cons**: ADR-0002 D-1 + forbidden_pattern `extra_autoload_without_adr` 禁新增 autoload；多一层抽象与 Godot 4.6 idiomatic 不符；4.5 live translation preview 编辑器特性需直连 TranslationServer 才能展示
- **Rejection Reason**: 违反 ADR-0002 autoload 锁；missing key 应在 build time 阻断而非 runtime 美化（D-2 + D-4 R-LINT-CI-017 已覆盖）

### Alternative 2: LRU 有限缓存 + stat-based read-through

- **Description**: body .md 走 LRU N=16 (letter) / 6 (resident)；每次 get 先 stat mtime，变化才重读
- **Pros**: 内存上限可预测；hot reload 自动化无需手动 API
- **Cons**: Steam Deck FAT32 SD 卡单文件 stat 1-5ms 实测 → 抵销 P95 16ms 预算；LRU 换出后冷读取破坏 P95；stat 读 mtime 在 ADR-0008 D-1 灰区（gameplay-state 路径理论不读 wall-clock 但 stat 是文件元数据，规避争议）
- **Rejection Reason**: P95 16ms 预算冲突；ADR-0008 风险灰区；25KB 永久缓存的内存代价不构成实际约束

### Alternative 3: Editor filesystem watcher 自动 reload

- **Description**: 利用 Godot 4.6 编辑器 EditorPlugin 的文件变更回调，自动推 reload 事件给运行中游戏
- **Pros**: 写作者无需 F5 手动触发
- **Cons**: 运行中游戏进程是独立 OS 进程，拿不到编辑器进程的 watcher 事件；需自建 OS 文件系统轮询 → 引入 ADR-0008 确定性争议 + 跨平台路径处理负担
- **Rejection Reason**: 工程代价高 + 确定性风险；F5 手动触发已是 dev workflow 工业标准

### Alternative 4: CSV plural form (4.5+) 替代 .po

- **Description**: 用 Godot 4.5 内置 CSV plural form（不再依赖 gettext）作翻译表
- **Pros**: 4.5 原生支持，无外部工具链依赖
- **Cons**: MVP 只一个 locale + 无 plural 场景，CSV 的优势用不上；写作者已熟悉 .po 格式；现有 Inner Monologue 草稿管线（external editor）与 .po 兼容更好；4.5 是 MEDIUM 风险（live preview）但不需要本 ADR 强行押注
- **Rejection Reason**: 收益场景未到；切换成本高于收益。Beta 阶段若多语言扩展可重评。

## Consequences

### Positive

- **Writer / Programmer 解耦**：两条路径不交叉（D-1 仓库契约），writer 编辑 .md 不阻塞 programmer .tres schema 演进
- **Build-time 阻断 missing key**：玩家永不会在游戏内看到原始 i18n_key（如 `letter_01_subject`）
- **Dev workflow 一致性**：letter-data + resident-profile 的 reload_* API 同形，writer 学习成本低
- **内存可预测**：永久缓存 ≤ 100KB 内可上限，不引入 LRU 抖动
- **Steam Deck 性能预算落地**：body-text first-load P95 16ms 是 letter-data-022 既有要求的精确分解
- **CI 路径复用**：R-LINT-CI-016/017 挂入 ADR-0007 既有 lint_runner.gd，0 新基础设施

### Negative

- **Manual reload F5 摩擦**：writer 每次改 .md 必须切窗 F5，比文件 watcher 自动化多一步操作（dev workflow tradeoff）
- **MVP locale 写死中文**：路径模板支持 `_zh / _en / _ja`，但 `.po` 只 zh；Beta 扩多语言时需补 `_en` 文件 + lint 规则更新
- **永久缓存内存成本**：25 letter × 1KB + 12 resident × 3KB = 61KB 永驻 autoload；实测可忽略但需在 perf-profile 中标注
- **TranslationServer 依赖**：直接调 `tr()` 没有抽象层，Test 时若需 mock i18n 必须 monkey-patch TranslationServer（实践中 GUT fixture 临时 set_locale 即可）

### Risks

- **R-1: 写作者忘记更新 sidecar status 导致 build 反复失败** — Mitigation：check_monologue_status.gd 输出友好错误（列出每个未达标 letter id + 当前 status + 期望 status）；writer 工作流 doc 加 F5 后顺手 `polish` sidecar 步骤
- **R-2: TranslationServer.translate 在 Godot 4.6 行为变化（live preview 副作用）** — Mitigation：godot-specialist engine compat audit 时验证；R-LINT-CI-017 build-time 阻断 missing key 抵御 runtime 偏移
- **R-3: dev-only reload_* 在 release build 泄漏** — Mitigation：双层防御（OS.is_debug_build 守卫 + ADR-0007 既有 R-LINT-CI grep）
- **R-4: SD 卡 IO 抖动突破 P95 16ms 预算** — Mitigation：永久缓存策略（D-2）将 first-load 限定在游戏首次访问该信件那一帧；perf-profile Steam Deck 真机跑 100 次循环验证；若超预算则评估「启动期 lazy preload top-3 letter」补救
- **R-5: i18n_key 字段命名不一致（subject_key vs subject_i18n_key）** — Mitigation：ADR-0011 D-1 仓库契约 + R-LINT-CI-017 解析 schema 时做正则校验 `*_key$` 后缀
- **R-6: `tr()` 直接调用使 testability 下降** — Mitigation：测试 helper `set_test_locale_table(Dictionary)` 临时注入；GUT fixture pattern 已在其他 ADR 沿用

## GDD Requirements Addressed

| GDD System | Requirement | How This ADR Addresses It |
|------------|-------------|--------------------------|
| `letter-data-system.md` | TR-letter-data-001：LetterResource (.tres) 持有 schema 字段；正文文本外置为 content/letters/{id}_{locale}.md 按需加载并支持热重载 | D-1 仓库契约（路径模板 `content/letters/{id}_{locale}.md` 锁定）+ D-2 缓存策略（按需加载 + 永久缓存）+ D-3 热重载（reload_letter_registry dev-only） |
| `letter-data-system.md` | TR-letter-data-002：所有 user-facing 字符串字段是 i18n_key（指向 .po 或同等格式）；机器可读字段保持英文 ID 不翻译 | D-1 仓库契约（`content/i18n/letters_zh.po`）+ D-2 i18n_key 解析协议（`tr()` 直连 TranslationServer）+ D-4 R-LINT-CI-017（build-time 校验 i18n_key 全解析） |
| `letter-data-system.md` | TR-letter-data-017：tools/check_monologue_status.gd 在构建管线中扫描所有 letter sidecar；status ∉ {polished, locked} 则拒绝构建 | D-4 R-LINT-CI-016（lint_rules.yaml 注册 + lint_runner.gd 调起 + reject_build failure_mode） |
| `letter-data-system.md` | TR-letter-data-020：reload_letter_registry() dev-only API：只重读静态 LetterRegistry .tres，不重置 runtime per_letter_state | D-3 接口签名表（`OS.is_debug_build()` 守卫 + `_letter_body_text_cache.clear()` + 重读 LetterRegistry .tres + runtime per_letter_state 不动） |
| `letter-data-system.md` | TR-letter-data-022：Performance budgets on Steam Deck baseline：L1 evaluation P95 ≤ 2ms / body-text first-load P95 ≤ 16ms / serialize P95 ≤ 0.7ms | D-5 性能预算表（4 行预算 + P99 1.5x + Steam Deck 真机 fixture + 100 次循环 verification protocol） |
| `resident-profile.md` | TR-resident-profile-001：ResidentProfile (.tres) Resource 子类持有 schema 字段；侧写正文 / 家世 / 邮差私人笔记外置为 content/residents/{id}_{locale}.md 按需加载并支持热重载 | D-1 仓库契约（`content/residents/{id}_{locale}.md` + section 三段 YAML front-matter）+ D-2 同形缓存（resident-profile autoload `_resident_body_text_cache`）+ D-3 reload_resources dev-only |
| `resident-profile.md` | TR-resident-profile-002：所有 user-facing 字符串字段是 i18n_key（指向 content/i18n/residents_{locale}.po）；机器 ID 用英文 snake_case StringName 不翻译 | D-1 仓库契约（`content/i18n/residents_zh.po`）+ D-2 i18n_key 解析协议（与 letter-data 同形）+ D-4 R-LINT-CI-017（同款 build-time 校验覆盖 residents_zh.po） |

## Performance Implications

- **CPU**: 首次 `get_body_text` 约 16ms（Steam Deck FAT32 SD 卡冷读取一个 ≤1KB md）；后续命中 cache 0.1ms。25 letter × 12 resident 永驻缓存 0 持续 CPU
- **Memory**: 永驻缓存 ≤ 100KB（autoload 生命期）；TranslationServer .po 表 ≤ 50KB。总增 ≤ 150KB，远低于 ADR-0001 2GB ceiling
- **Load Time**: 启动期不预加载 body 文本（lazy）；TranslationServer 启动期一次 .po 解析 ≤ 5ms（≤ 200 keys 估算）。对 ADR-0001 启动 4 步自检无影响
- **Network**: N/A — 本地 IO

## Migration Plan

新建 ADR，无既有代码冲突。落地分 4 步：

1. **目录建立**（writer + programmer 协同）：建 `content/letters/`、`content/residents/`、`content/i18n/` 三个目录 + 各放 1 个示例文件（letter_01_zh.md / letters_zh.po）
2. **autoload API 增强**：letter-data autoload + resident-profile autoload 各加 2 个公开方法（`get_body_text` + `reload_*`）；写 GUT 测试覆盖缓存命中 / dev-only 守卫 / 路径派生
3. **lint 注册**：ADR-0007 lint_rules.yaml 追加 R-LINT-CI-016/017；实现 `tools/check_monologue_status.gd` + `tools/check_i18n_keys.gd`；CI run 一次确认 baseline pass
4. **GDD 同步**：letter-data-system.md / resident-profile.md 在 § Dependencies 段加链接 `→ ADR-0011 D-1..D-5`；body 文本字段表注明「resolution: ADR-0011 D-2」

## Validation Criteria

- **V-1 [BLOCKING]** Steam Deck 真机 perf-profile：body-text first-load P95 ≤ 16ms over 100 loops（fixture: `tests/perf/test_letter_body_first_load.gd`）
- **V-2 [BLOCKING]** R-LINT-CI-016 build-gate：故意把任一 letter sidecar 改成 `status: draft` → CI 应 reject build；改回 `polished` → CI 通过
- **V-3 [BLOCKING]** R-LINT-CI-017 build-gate：故意删除 letters_zh.po 中某个 i18n_key → CI 应 reject build 并指出 key + locale
- **V-4 [BLOCKING]** Release build 守卫 grep：`grep -rn "reload_letter_registry\|reload_resources" src/` 必须 100% 包裹在 `if OS.is_debug_build()` block（ADR-0007 既有 lint 自动化）
- **V-5 [BLOCKING]** Hot reload runtime 隔离：dev console 调 `reload_letter_registry()` 后 `_per_letter_state` Dictionary 引用不变（GUT 测试断言 `_per_letter_state == old_ref`）
- **V-6 [ADVISORY]** Writer workflow walkthrough：writer 实际改 1 封信 .md + sidecar 走 F5 → 游戏内可见新文本 + 启用 build → CI 通过；记录改一封信端到端时间作 polish 阶段 baseline

## Related Decisions

- **ADR-0001** Save-Load End-to-End Performance Budget — 本 ADR D-5 新增 body-text first-load 子预算挂入 foundation tier
- **ADR-0002** Autoload Load Order Charter — 本 ADR D-2 + D-3 复用既有 letter-data + resident-profile 两个 autoload，不新增
- **ADR-0007** Editor Validation / CI Lint Rules — 本 ADR D-4 注册 R-LINT-CI-016/017 到 lint_rules.yaml；ADR-0007 D-3 amendment 待办列表锁定本 ADR 后一次性追加
- **ADR-0008** Determinism Charter — 本 ADR D-3 hot reload 显式不读 mtime / wall-clock，与 D-1 gameplay-state 路径解耦
- **forbidden_pattern `debug_api_release_leak`**（registry api_decisions） — 本 ADR D-3 reload_* 双层防御满足
- **forbidden_pattern `extra_autoload_without_adr`** — 本 ADR 复用既有 autoload，0 新增
- `design/gdd/letter-data-system.md` § 1 文本外置 + 热重载 / Edge L425-432 / Tuning Knob L499 / TR-letter-data-001/002/017/020/022
- `design/gdd/resident-profile.md` § 1 typed Resource + 外置 i18n + 热重载 / Edge Cases L469-470 / TR-resident-profile-001/002
- `design/gdd/save-load.md` Rule 8 (Hot Reload + Dev Channel) — 跨锁：本 ADR `reload_*` API 由 SaveSystem.reload_resources 协调调用（save-load Rule 8.4）

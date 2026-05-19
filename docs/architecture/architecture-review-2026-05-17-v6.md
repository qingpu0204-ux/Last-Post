# Architecture Review — 2026-05-17 (v6, 7th run)

> **Mode**: full（增量评审 — v5+amend 基线之上 ADR-0009 Proposed 新落地）
> **Engine**: Godot 4.6（pinned 2026-02-12）
> **Trigger**: `/architecture-decision dialogue-resume-carve-out` 完成 → ADR-0009 Proposed 落盘 + scene-management/letter-data GDD 同 PR propagate-design-change 后回归 review
> **Prior reviews**: v1（10.1% / FAIL）→ v2（18.5%）→ v3（43.7%）→ v4（48.7%）→ v5（51.3%）→ v5+amend（52.9%）
> **Inputs loaded**: 5 GDDs APPROVED（letter-data + scene-management 本 PR 修订）+ tr-registry.yaml v4（119 active TRs）+ 9 ADRs（ADR-0001..0008 Accepted ✓ + ADR-0009 Proposed）+ engine-reference/godot/{VERSION, breaking-changes, deprecated-apis, current-best-practices, modules/×8} + active.md（v5+amend baseline）
> **Lean specialist consultation**: 沿用 v3/v4/v5 约定，未额外 spawn specialist（ADR-0009 创建期 godot-specialist engine compat audit 已落 CR-1..CR-6 修订 + R-6..R-9 risk 增补）

---

## Verdict: 🟢 **CONCERNS（继续收敛 +4.2 pp，距 PASS 12.9 pp）**

- **68 covered (57.1%)** / 0 partial / 51 gaps (42.9%) — 较 v5+amend 净 +5 covered、−5 gaps
- **0 cross-ADR 冲突**（ADR-0009 × 8 prior 8 个新 pair 全锁定一致；9 ADR 两两 = 36 配对累计 0 冲突）
- **0 engine compatibility 问题**（9/9 ADR 有 Engine Compatibility 节；ADR-0009 godot-specialist 6 CR + 4 R 已纳入；Post-Cutoff APIs: None）
- **0 GDD revision flags**（同 PR propagate-design-change 已落 — letter-data Edge L425/Knob L499 + scene-management Rule 4/Rule 7/L.4 AC/L.8 AC 共 5 处修订）
- **9 ADR 落盘**：ADR-0001..0008 Accepted ✓ + ADR-0009 Proposed（v6 新增；4 个依赖 ADR-0003/0004/0006/0008 全 Accepted ✓ → promotion 路径无阻塞）
- **TR registry 2 处文本修订建议**（IDs 不变）：TR-scene-management-008（5 字段→4 字段）+ TR-scene-management-010（算法描述对齐 ADR-0009 D-2）

### Verdict 收敛说明

v5+amend → v6 增量：ADR-0009（Dialogue Resume Carve-Out）覆盖 dialogue resume / dialogue grace / WalkingSceneSnapshot 三事同源契约的 4 个子规则（D-1 SaveData v1→v2 schema + D-2 letter-data 状态驱动 + transition_completed t=0 anchor + D-3 recipient.home_location 推导 return location + D-4 walk_home signal hold 协议），收口 5 项长期 GAP（letter-data-014/018 + scene-management-010/017 + time-calendar-018），未引入新 partial。

仍未达 70% PASS 门槛 — 剩余 51 gap 集中在 **State Machine / Content-i18n / 散落 GDD-detail** 3 类。完成 Wave H2（State Machine Charter）+ H3（Content/i18n Pipeline）后预期 ≈ 64%；加上 control-manifest 落地后的间接覆盖触底 ≈ 70-72% PASS。

---

## Phase 1 — Inputs

| 类别 | 数量 / 路径 |
|---|---|
| GDD APPROVED | 5（letter-data, time-calendar, scene-management, save-load, resident-profile）— 本轮 letter-data + scene-management 同 PR propagate-design-change 修订（5 处，无设计变更，仅与 ADR-0009 工程契约对齐） |
| ADRs | 9（ADR-0001 ~ ADR-0009；ADR-0009 本次新增 Proposed） |
| TR Registry | `tr-registry.yaml` v4 — 119 active TRs，本轮 0 新增 / 2 文本修订建议（TR-scene-management-008/010）/ 0 deprecation |
| Architecture Registry | `docs/registry/architecture.yaml`（ADR-0009 同 PR 已同步 +1 interface + 2 api_decisions + 1 forbidden_pattern + scene_state state_ownership referenced_by 增 ADR-0009） |
| Engine Reference | `docs/engine-reference/godot/`（VERSION 4.6 / breaking-changes / deprecated-apis / current-best-practices / 8 modules） |
| `consistency-failures.md` | 不存在 — 跳过 reflexion log append |
| `architecture.md` | 不存在 — Phase 6 跳过 |

---

## Phase 2 — TR Registry 状态

- v4 → v6：119 active / 0 deprecated 实体不变
- **本次 review 不触发 TR 新增 / 重命名 / deprecated mark**
- **本次 review 触发 2 条 requirement 文本修订建议**（同 ID 文字微调，对齐 ADR-0009 v2 schema + D-2 路径）：
  - TR-scene-management-008: "5 字段（version / current_scene_id Variant / spawn_point / facing / return_to_location_id）" → "v2 schema 4 字段（version / current_scene_id int / spawn_point / facing），CURRENT_VERSION=2 per ADR-0009 D-1"
  - TR-scene-management-010: "current_scene_id is String && return_to_location_id != -1 → transition_to(dialogue_scene_path, INSTANT)" → "delivered_unread + dialogue_completed=false 触发 grace timer (2.0s) → transition_to(dialogue_scene_path, FADE_DISSOLVE) + transition_completed t=0 anchor (ADR-0009 D-2)"
- registry version bump 4 → 5，last_updated 2026-05-17

> **注**：两条 TR 都仍 **COVERED**（TR-008 由 ADR-0004 D-1 + ADR-0009 D-1 覆盖；TR-010 由 ADR-0009 D-2 覆盖）；文本修订仅是与 v2 schema 对齐，不影响覆盖率统计。

---

## Phase 3 — Traceability Matrix

### Coverage by System (v6)

| 系统 | TRs | ✅ Full | ⚠ Partial | ❌ Gap | Δ vs v5+amend (covered) |
|---|---|---|---|---|---|
| letter-data | 22 | 15 | 0 | 7 | +2（TR-014 GAP→full + TR-018 GAP→full） |
| time-calendar | 22 | 10 | 0 | 12 | +1（TR-018 GAP→full） |
| scene-management | 17 | 7 | 0 | 10 | +2（TR-010 GAP→full + TR-017 GAP→full） |
| save-load | 33 | 25 | 0 | 8 | 0 |
| resident-profile | 25 | 11 | 0 | 14 | 0 |
| **TOTAL** | **119** | **68 (57.1%)** | **0 (0%)** | **51 (42.9%)** | **+5 covered net（-5 gaps）** |

### ADR-by-ADR Coverage 归属（v6）

| ADR | Status | 实际覆盖 TR-IDs（去重） | 计数 |
|---|---|---|---|
| ADR-0001 | Accepted ✓ | save-load-006/008/024/029/030, time-calendar-008/014, letter-data-008, scene-management-008/014, resident-profile-010/018 | 12 |
| ADR-0002 | Accepted ✓ | time-calendar-001, scene-management-001, save-load-001/032 | 4 |
| ADR-0003 | Accepted ✓ | letter-data-004/012, time-calendar-004/005/013/021, scene-management-005, save-load-005/030, resident-profile-016/020 | 11 |
| ADR-0004 | Accepted ✓（Amended post-v5） | save-load-002/011/012/031, letter-data-009/010/011, resident-profile-009/011/024/025, time-calendar-007, scene-management-008 | 13 |
| ADR-0005 | Accepted ✓ | save-load-007/009/010/013/014/020/032 | 7 |
| ADR-0006 | Accepted ✓（Amended post-v5） | letter-data-003/015/021, scene-management-006/011, resident-profile-019/022/023, save-load-003/019/022/025/033 | 13 |
| ADR-0007 | Accepted ✓（Amended post-v5） | save-load-016/018/019/026, letter-data-013 | 5 |
| ADR-0008 | Accepted ✓ | letter-data-006/016, time-calendar-010, resident-profile-017/021 | 5 |
| **ADR-0009** | **Proposed (2026-05-17)** | **letter-data-014/018, scene-management-010/017, time-calendar-018** | **5** |

### 5 TR GAP→COVERED 翻转明细（ADR-0009 直接覆盖）

| TR-ID | Requirement | ADR-0009 路径 | 翻转 |
|---|---|---|---|
| TR-letter-data-014 | dialogue_resume_required(letter_id) 信号 + 2.0±0.1s 延迟（SceneManager.transition_completed 锚） | **D-2** grace timer 4 参数锁（process_always=true / ignore_time_scale=true）+ t=0 anchor on transition_completed | GAP→✅ |
| TR-letter-data-018 | dialogue_scene_path 字符串懒加载（避免 .tres 内嵌 PackedScene） | **D-1** dialogue path 留在 letter-data state（不进 SaveData root，唯一性硬契约）+ **D-2** transition_to(letter.dialogue_scene_path) 运行时 lazy load | GAP→✅ |
| TR-scene-management-010 | dialogue_resume_required load 路径 | **D-2** 完整重写（letter-data state 驱动；t=0 anchor on transition_completed；is_residual block；grace 2.0s）— 算法替换但 intent 满足 | GAP→✅ |
| TR-scene-management-017 | dialogue_scene_path 字符串懒加载（与 letter-data-018 协同） | **D-1** + **D-2** 协同覆盖（schema 不存 path + transition_to 时 lazy load） | GAP→✅ |
| TR-time-calendar-018 | Dialogue grace + walk-home 延后到 dialogue 退出 | **D-4** signal hold 协议（is_in_dialogue() public query + dialogue_exited 信号释放 _pending_walk_home_started） | GAP→✅ |

### 共享 TR 注解

- **TR-save-load-030**：ADR-0001 D-2 + ADR-0003 Constraints 共同覆盖（预算与分发模式契约联锁）
- **TR-save-load-032**：ADR-0002 D-3 + ADR-0005 D-7 共同覆盖（启动期顺序 + 4 步自检的双层契约）
- **TR-scene-management-006**：ADR-0006 D-1 + ADR-0004 D-1（amended）共同覆盖（autoload-held 不进 root 的 normative reference）
- **TR-scene-management-008**：ADR-0004 D-1 + ADR-0009 D-1 共同覆盖（v2 schema 4 字段 + CURRENT_VERSION=2）
- **TR-resident-profile-023**：ADR-0006 D-3 + ADR-0007 R-LINT-CI-010 共同覆盖（reload-only-static 协议）

---

## Phase 4 — Cross-ADR 冲突检测

### ADR-0009 × 8 prior 配对扫描（8 新 pair）

| Pair | 关注点 | 结果 |
|---|---|---|
| ADR-0009 × ADR-0001 | dialogue resume 是否占用 day_ended 帧序预算？ | ✅ 一致 — ADR-0009 dialogue resume 路径在 load_latest 帧内，不走 day_ended priority listener；R-3 已显式锁 grace 2.0s 期间 SaveSystem 不会重入 saving |
| ADR-0009 × ADR-0002 | autoload 顺序是否变更？ | ✅ 无冲突 — ADR-0009 不引入新 autoload；DayManager / SceneManager / LetterDataSystem / ResidentProfile / SaveSystem 顺序未变 |
| ADR-0009 × ADR-0003 | 4 信号（dialogue_entered / dialogue_exited / dialogue_resume_required / walk_home_started）是否走 priority bus？ | ✅ 一致 — ADR-0009 显式声明全 4 信号走 priority bus，遵循 ADR-0003 R1/R2 typed signature + palette |
| ADR-0009 × ADR-0004 | SchemeManagerSaveData v1→v2 schema 推进是否走 ADR-0004 协议？ | ✅ 一致 + 边界已锁 — ADR-0009 D-1 显式声明走 ADR-0004 D-2 双锚 + D-4 M-1 migrator 路径，**绕过 ADR-0004 D-1 两阶段提交**（CR-2 audit 修订项已锁，不构成"同版本删字段"先例） |
| ADR-0009 × ADR-0005 | atomic write / backup 协议是否变更？ | ✅ 无冲突 — ADR-0009 不改 SaveSystem I/O 路径 |
| ADR-0009 × ADR-0006 | WalkingSceneSnapshot 写权限 / ResidentProfile.home_location 静态字段是否破坏 single-writer 契约？ | ✅ 一致 — ADR-0009 D-1 WalkingSceneSnapshot 沿 ADR-0006 D-1 owner-internal state（autoload-held，不进 root）；D-3 ResidentProfile.home_location 在 Locked Constraint #5 锁定为静态字段（recipient_left 后不变），与 ADR-0006 D-1 owner-internal state 一致；唯一外部写路径 `_set_walking_scene_snapshot_from_resume` 是 SceneManager 内部 helper（package-private） |
| ADR-0009 × ADR-0007 | 是否存在新 lint 规则缺口？ | ⚠️ **CONCERN（非冲突）**— ADR-0009 Verification Required 第 (6) 项 ADVISORY 引入 2 条新 grep 检查（`current_scene_id` Variant 类型在 SceneManagerSaveData 之外应为 0；`return_to_location_id` 整库 0 次出现），目前未注册为 R-LINT-CI 规则。**建议下一轮在 ADR-0007 D-2 注册 R-LINT-CI-011/012**（0 覆盖率影响，但形成 ADR-0009 的 lint 防御网） |
| ADR-0009 × ADR-0008 | residual freeze 边界是否一致？ | ✅ 一致 — ADR-0009 D-2 第 6 项 is_residual → block resume + push_warning，显式引用 ADR-0008 D-5 freeze 边界 |

### 9 ADR 累计 36 配对全扫描

- ADR-0001 × 0002..0008（v3/v4/v5/v5+amend 已确认 0 冲突，v6 不变）
- ADR-0002 × 0003..0008（同上）
- ...（28 prior pairs 全部沿用 v5+amend 锁定结论）
- **ADR-0009 × 0001..0008**（8 新 pair，本次扫描结果如上）

**结论**：0 cross-ADR 冲突。

### ADR Dependency Ordering（v6 topological sort）

收集所有 `Depends On` 字段：

| ADR | Depends On | Status | 可实施？ |
|---|---|---|---|
| ADR-0001 | (None) | Accepted ✓ | ✅ Foundation |
| ADR-0002 | (None) | Accepted ✓ | ✅ Foundation |
| ADR-0003 | (None) | Accepted ✓ | ✅ Foundation |
| ADR-0004 | ADR-0001, ADR-0002, ADR-0003 | Accepted ✓ | ✅（依赖全 Accepted） |
| ADR-0005 | ADR-0001, ADR-0002, ADR-0004 | Accepted ✓ | ✅ |
| ADR-0006 | ADR-0003, ADR-0004 | Accepted ✓ | ✅ |
| ADR-0007 | ADR-0003, ADR-0004, ADR-0006 | Accepted ✓ | ✅ |
| ADR-0008 | ADR-0001, ADR-0003, ADR-0007 | Accepted ✓ | ✅ |
| **ADR-0009** | **ADR-0003, ADR-0004, ADR-0006, ADR-0008** | **Proposed** | **✅（4 依赖全 Accepted ✓ — promote 路径无阻塞）** |

**Recommended ADR Implementation Order**:

```
Foundation (no dependencies):
  1. ADR-0001 Save-Load End-to-End Performance Budget
  2. ADR-0002 Autoload Load Order Charter
  3. ADR-0003 Priority Listener Bus Pattern

Depends on Foundation:
  4. ADR-0004 Save Schema Charter (requires ADR-0001/0002/0003)
  5. ADR-0005 Save Persistence Charter (requires ADR-0001/0002/0004)
  6. ADR-0006 State Ownership Charter (requires ADR-0003/0004)
  7. ADR-0007 Editor Validation / CI Lint Rules (requires ADR-0003/0004/0006)
  8. ADR-0008 Determinism Charter (requires ADR-0001/0003/0007)

Feature layer:
  9. ADR-0009 Dialogue Resume Carve-Out (requires ADR-0003/0004/0006/0008) — Proposed
```

**0 unresolved dependency / 0 dependency cycle**。ADR-0009 promote 后立即可进入实施。

---

## Phase 5 — Engine Compatibility 审计

### Version Consistency

- 9/9 ADR 标注 Engine: Godot 4.6 — 一致
- 0 stale version reference

### Post-Cutoff API Consistency

ADR-0009 Post-Cutoff APIs Used: **None** — 仅依赖 4.0 GA 全程稳定 API：
- `signal.emit()` / `Callable` / `SceneTree.create_timer().timeout` — 4.0 GA
- `Resource @export` / `class_name` 全局唯一注册 — 4.0 GA
- `CanvasLayer` + layer 整数属性 — 4.0 GA

无 9 ADR 间 post-cutoff API 冲突假设。

### Deprecated API Check

ADR-0009 全文 grep 0 个 deprecated API（无 `tween_property` / `move_and_slide` 旧签名 / 4.4 前 FileAccess 返回类型等敏感符号）。

### CanvasLayer 层级一致性

ADR-0009 D-2 引入 `_input_block_layer` CanvasLayer layer=190（CR-5 audit 修订项）：

| Layer | 用途 | 来源 |
|---|---|---|
| 100 | `_fade_layer`（场景过渡黑屏） | TR-scene-management-009 |
| 150 | `_loading_indicator` | TR-scene-management-009 |
| **190** | **`_input_block_layer`（grace 期间拦截输入，不遮挡 ESC menu）** | **ADR-0009 D-2** |
| 200 | ESC menu | TR-scene-management-009 |
| ≥ 250 | 更高层 UI | TR-scene-management-009 |

✅ layer=190 落在既有 hierarchy 间隙，与 TR-scene-management-009 一致 — 不遮挡 ESC menu。

### SceneTree Timer 参数

ADR-0009 D-2 第 3 项锁 4 参数（CR-3 audit 修订项 + letter-data Knob L499 同步修订）：
- `process_always=true`（ESC pause 时仍倒计时）
- `ignore_time_scale=true`（不受 time_scale 影响）
- `process_in_physics=false`（_process 主线程内）
- `paused=false`（默认）

✅ Godot 4.6 SceneTreeTimer API 全 4 参数支持，无 deprecation 风险。

### `is_in_dialogue()` 公开 query

CR-6 audit 修订项：从 `_is_in_dialogue()` 改为公开 `is_in_dialogue()` 方法。✅ 与 ADR-0006 D-2 read-only 公开 API 模板一致（无 `_` prefix；read-only；跨 autoload 调用合法）。

### class_name 全局唯一性

R-6 audit 增补：v1 schema 类保留为独立 `SceneManagerSaveDataV1` 在 `src/core/save/legacy/` 目录。✅ Godot 4.6 同 `class_name` 全局唯一注册，独立类名规避冲突；v2 类 `SceneManagerSaveData` 不冲突。

### Missing Engine Compatibility Sections

9/9 ADR 有 Engine Compatibility 节 — 0 个空白。

### Engine Audit 结论

- ADR-0009 Engine Compatibility 节完整（References Consulted / Post-Cutoff APIs Used / Verification Required 全 6 项 BLOCKING tests + 1 ADVISORY checklist）
- 沿用 v5 约定不额外 spawn godot-specialist（ADR-0009 创建期 audit 已完成 6 CR + 4 R）

**0 engine compatibility 问题**。

---

## Phase 5b — Design Revision Flags（Architecture → GDD Feedback）

### 同 PR propagate-design-change 已落（5 处修订）

| GDD | 修订位置 | 修订内容 | 来源 |
|---|---|---|---|
| `letter-data-system.md` | Edge L425 | t=0 锚从「load 完成 2.0±0.1s 后」改为「`SceneManager.transition_completed` 之前 grace 2.0s」 | ADR-0009 D-2 + gdd-cross-review WARN-A |
| `letter-data-system.md` | Knob L499 | grace timer 4 参数显式（process_always=true / ignore_time_scale=true）+ ADR-0008 D-5 边界注 | ADR-0009 D-2 第 3 项 |
| `scene-management.md` | Rule 4 末段 | 新增引用 ADR-0009 D-3（dialogue exit return location 由 recipient.home_location 推导，不进 SaveData root） | ADR-0009 D-3 |
| `scene-management.md` | Rule 7 D6 | v2 schema 4 字段（删 return_to_location_id；current_scene_id Variant→int；CURRENT_VERSION=2）+ v1 schema 类保留协议 + dialogue resume 协议工程入口引用 | ADR-0009 D-1 + D-2 |
| `scene-management.md` | L.4 + L.8 AC | v1 migrator AC + v2 type 收紧 AC | ADR-0009 D-1 |

### v6 残留 GDD revision flags

**0 项**。同 PR propagate-design-change 已 100% 收口；无 GDD 假设与 ADR-0009 verified 行为冲突。

---

## Phase 6 — Architecture Document Coverage

`docs/architecture/architecture.md` 不存在 — Phase 6 跳过（与 v5+amend 一致，至 Wave H 完成后再考虑创建总架构文档）。

---

## Phase 7 — Review Report 总结

### 维度 Delta（v5+amend → v6）

| 维度 | v5+amend | v6 | Δ |
|---|---|---|---|
| Covered | 63（52.9%） | **68（57.1%）** | **+5（+4.2 pp）** |
| Partial | 0（0%） | 0（0%） | 0 |
| Gap | 56（47.1%） | 51（42.9%） | -5 |
| Accepted ADRs | 8 | 8 | 0 |
| Proposed ADRs | 0 | 1（ADR-0009） | +1 |
| Cross-ADR conflicts | 0 | 0 | 0 |
| Engine compat issues | 0 | 0 | 0 |
| GDD revision flags | 0 | 0（处理后） | 0 |
| TR registry version | 4 | 5（建议 bump，2 文本修订） | +1 |

### 覆盖率轨迹

```
11.7% → 10.1% → 18.5% → 43.7% → 48.7% → 51.3% → 52.9% → 57.1% (v6)
                                                              ↑
                                                +4.2 pp（ADR-0009 Proposed + 5 TR 翻转）
```

### 距 PASS（70%）路径

```
57.1% (v6 — 当前) ──────────────────────── 距 PASS 12.9 pp = 16 TR
   │
   ├─ promote ADR-0009 → Accepted        : 57.1% (promote 不增覆盖，仅去除 Proposed 风险)
   ├─ ADR-0007 amend (R-LINT-CI-011/012) : ~57.1% (工程闭环 lint 防御网，0 TR Δ)
   ├─ + Wave H2 (state-machine-charter ~4 TR) : ~60.5%
   ├─ + Wave H3 (content-i18n-pipeline ~4 TR) : ~63.9%
   └─ + control-manifest 间接覆盖 ~6-8 TR     : ~69-72% PASS（边缘命中）
```

PASS 仍需 H2+H3+manifest 三步；与 v5+amend 路径基本一致（H1 已被 ADR-0009 完成）。

---

## Verdict 终评

🟢 **CONCERNS — 距 PASS 12.9 pp（约 16 TR）**

- ADR-0009 落盘 + 5 TR 翻转 + 5 处 GDD propagate-design-change：合计 +4.2 pp，符合 ADR-0009 Acceptance 评估的 "+5 covered" 轨迹
- 9 ADR 全部进入 implementation-ready 路径（8 Accepted + 1 Proposed 0 阻塞，4 依赖全 Accepted）
- 0 cross-ADR 冲突 / 0 engine compatibility 问题 / 0 GDD revision flags（处理后）
- 距 PASS 门槛仅 2 个新 ADR（H2 state-machine-charter + H3 content-i18n-pipeline）+ control-manifest 间接覆盖
- 推荐立即执行：**promote ADR-0009 Proposed → Accepted**（4 依赖全 Accepted，无阻塞）

### Required ADRs（Prioritised）

1. **`/architecture-decision state-machine-charter`** — Wave H2，预期覆盖 ~4 TR（letter-data-005 LetterState / scene-management-012 SceneManager 5-state / 跨系统 state machine 边界）→ 距 PASS 9.5 pp
2. **`/architecture-decision content-i18n-pipeline`** — Wave H3，预期覆盖 ~4 TR（letter-data-001/002 i18n 协议 / 资源加载契约）→ 距 PASS 6.1 pp
3. **`/create-control-manifest` 刷新**（manifest version 2026-05-17 → 后续）— 间接覆盖 ~6-8 TR + 触底 70% PASS 门槛

### Blocking Issues

无（CONCERNS 非 FAIL；ADR-0009 promote 路径无阻塞）。

---

## Phase 8 — Handoff

### 推荐次轮动作（按 ROI）

1. **promote ADR-0009 Proposed → Accepted**（首选，无阻塞；user 已确认）
2. `/architecture-decision state-machine-charter`（Wave H2，~4 TR → ~60.5%）
3. `/architecture-decision content-i18n-pipeline`（Wave H3，~4 TR → ~63.9%）
4. `/create-control-manifest`（manifest 刷新；间接覆盖 ~6-8 TR → ~70% PASS 边缘命中）
5. 全部完成后跑一次 `/architecture-review`（v7）收口确认 PASS，再 `/create-epics`

### Re-run 触发条件

- 每次新 ADR 写盘后 → 跑 `/architecture-review` 验证覆盖率提升
- 每次 GDD propagate-design-change 后 → 跑 `/architecture-review consistency` 验证残留 conflict
- Wave H2+H3 完成后 → 跑 `/architecture-review full` 评估是否触底 PASS


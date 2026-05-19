# Architecture Traceability Index

> **Last Updated**: 2026-05-18（v10 — incremental snapshot 验证 v9 → 当前唯一 delta：**ADR-0012 Time-Calendar Charter Proposed 落地**；**+11 TR 翻转**（time-calendar-002/003/006/009/012/015/016/017/019/020/022 全 GAP→Covered）；严格 TR 覆盖率 66.4% → **75.6%（90/119）**，跨过 PASS（70%）门槛 +5.6 pp；**Verdict: 🟢 PASS** — 0 cross-ADR 冲突（66 配对累计）/ 0 engine compatibility 问题 / 0 GDD 修订；触底 PASS 路径完整：v8 baseline 66.4% → v9 incremental 0 Δ → v10 ADR-0012 +11 翻转 → PASS。Time-calendar 系统首个 100% 覆盖（22/22）。下一步 ROI：promote ADR-0012 → /gate-check pre-production → /create-epics）
>
> **Prior baseline**: 2026-05-17 v9（66.4% — CONCERNS 距 PASS 3.6pp；ADR-0012 候选已识别为单 ADR 触底路径）
> **Engine**: Godot 4.6
> **Source**: `/architecture-review` 10th run（ADR-0012 落地后增量评审 — 触底 PASS 确认）
> **Companion files**: `architecture-review-2026-05-18-v10.md` · `tr-registry.yaml`（v7 — 119 active TRs，0 ID 变更 / 0 文本修订 / 0 deprecation；仅 last_updated 增 v10 注释段）

## Coverage Summary

| 指标 | 数值 |
|---|---|
| Total requirements | 119 |
| ✅ Covered | **90（75.6%）** |
| ⚠️ Partial | 0（0%） |
| ❌ Gap | **29（24.4%）** |
| ADRs accepted | **12（ADR-0001 ~ ADR-0012）** |
| ADRs proposed | **0** |

**Verdict**: 🟢 **PASS（75.6%，跨过 70% 门槛 +5.6 pp）** — ADR-0012 Time-Calendar Charter Proposed 落地 + 11 TR GAP→COVERED 翻转 + 0 GDD 修订（charter 仅升级为工程合同）+ 0 cross-ADR 冲突（C(12,2)=66 配对累计 0 冲突）+ 0 engine compatibility 问题。time-calendar 系统首个 100% 覆盖（22/22）。ADR-0012 7 个 Depends On（ADR-0002/0003/0004/0006/0008/0009/0010）全 Accepted ✓ → promote 路径无阻塞。剩余 29 GAP 集中在 scene-management（8）+ save-load（8）+ resident-profile（12）+ letter-data（1），可在 Production 阶段按 sprint 引入 2-3 ADR 进一步收敛至 ~80%（非 PASS 阻塞）。

> **Phase 6 ADVISORY**：control-manifest.md 当前为 v9 baseline（ADRs Covered ADR-0001..0011 + R-LINT-CI-011..017）；下一 session 顺手 update：扩至 ADR-0012 + 注入 7 决策点锚点 + 3 cinematic 常量 + ConfigFile path/section/key + 预登记 R-LINT-CI-018..023 共 6 条 lint（待 ADR-0007 D-3 amendment 注册）+ 修 line 1306 pre-existing YAML quote warning。

## Coverage by System

| 系统 | TRs | ✅ Covered | ⚠️ Partial | ❌ Gap | Δ vs v9 (covered) |
|---|---|---|---|---|---|
| letter-data | 22 | 21 | 0 | 1 | 0 |
| time-calendar | 22 | **22** | 0 | **0** | **+11**（time-calendar-002/003/006/009/012/015/016/017/019/020/022 全 GAP→full via ADR-0012 D-1..D-7；首个 100% 覆盖系统） |
| scene-management | 17 | 9 | 0 | 8 | 0 |
| save-load | 33 | 25 | 0 | 8 | 0 |
| resident-profile | 25 | 13 | 0 | 12 | 0 |
| **TOTAL** | **119** | **90 (75.6%)** | **0 (0%)** | **29 (24.4%)** | **+11 covered net（−11 gap）** |

## ADR Coverage Map（按 ADR 聚合）

| ADR | Status | 直接覆盖 TR-ID | 数量 |
|---|---|---|---|
| ADR-0001 Save-Load End-to-End Budget | Accepted ✓ | save-load-006/008/024/029/030, time-calendar-008/014, letter-data-008, scene-management-008/014, resident-profile-010/018 | 12 |
| ADR-0002 Autoload Load Order | Accepted ✓ | time-calendar-001, scene-management-001, save-load-001/032 | 4 |
| ADR-0003 Priority Listener Bus | Accepted ✓ | letter-data-004/012, time-calendar-004/005/013/021, scene-management-005, save-load-005/030, resident-profile-016/020 | 11 |
| ADR-0004 Save Schema + Version + Alias | Accepted ✓ (amended post-v5) | save-load-002/011/012/031, letter-data-009/010/011, resident-profile-009/011/024/025, time-calendar-007, scene-management-006/008 | 14 |
| ADR-0005 Atomic Write + Backup | Accepted ✓ | save-load-007/009/010/013/014/020/032 | 7 |
| ADR-0006 State Ownership Charter | Accepted ✓ (amended post-v5) | letter-data-003/015/021, scene-management-011, resident-profile-019/022/023, save-load-003/019/022/025/033 | 12 |
| ADR-0007 Editor Validation / CI Lint Rules | Accepted ✓ (amended post-v5) | save-load-016/018/019/026, letter-data-013 | 5 |
| ADR-0008 Determinism Charter | Accepted ✓ (promoted post-v5) | letter-data-006/016, time-calendar-010, resident-profile-017/021 | 5 |
| ADR-0009 Dialogue Resume Carve-Out | Accepted ✓ (promoted post-v6) | letter-data-014/018, scene-management-010/017, time-calendar-018 | 5 |
| ADR-0010 State Machine Charter | Accepted ✓ (post-v6) | letter-data-005, scene-management-007/012, time-calendar-011 | 4 |
| **ADR-0011 Content/i18n Pipeline** | **Accepted ✓ (promoted post-v8)** | **letter-data-001/002/017/020/022, resident-profile-001/002** | **7** |
| **ADR-0012 Time-Calendar Charter** | **Accepted ✓ (promoted post-v10, 2026-05-18)** | **time-calendar-002/003/006/009/012/015/016/017/019/020/022** | **11** |

> 共享 TR：TR-save-load-030 由 ADR-0001 D-2 + ADR-0003 Constraints 共同覆盖（非冲突，是预算与分发模式的契约联锁）；TR-save-load-032 由 ADR-0002 D-3 + ADR-0005 D-7 共同覆盖；TR-time-calendar-010 由 ADR-0006 D-5 + ADR-0007 R-LINT-EDITOR-015 + ADR-0008 D-5 三层 defense-in-depth；TR-letter-data-006 由 ADR-0008 D-1 + D-2 + D-3 完整覆盖。
>
> ADR-0011 7 TR 全为干净 GAP→Covered 翻转（v7 baseline 全 Gap，无 partial 收口；无重复归属）。

## Letter-Data Matrix（22 条）

| TR-ID | Requirement | ADR | Status |
|---|---|---|---|
| TR-letter-data-001 | LetterResource (.tres) + 外置 i18n/.md + 热重载 | **ADR-0011 D-1（content/letters/{id}_{locale}.md 路径模板）+ D-2（永久缓存）+ D-3（reload_letter_registry dev-only）** | ✅ Covered |
| TR-letter-data-002 | i18n_key + 英文机器 ID 不翻译 | **ADR-0011 D-1（content/i18n/letters_zh.po）+ D-2（tr() 直连 TranslationServer）+ D-4 R-LINT-CI-017** | ✅ Covered |
| TR-letter-data-003 | 独占 letter 状态写权限 + mutation API | ADR-0006 D-1/D-2 | ✅ Covered |
| TR-letter-data-004 | typed signal bus + 4 派生便利信号 | ADR-0003 R1/R2 | ✅ Covered |
| TR-letter-data-005 | 9 状态 LetterState 状态机 + ~17 转移 | ADR-0010 D-1（9 状态 enum + 18 转移完整表 + delivered 不可逆硬契约）+ D-2（DialogueScene.scene_finished 唯一触发器） | ✅ Covered |
| TR-letter-data-006 | L1/L2/L3/L4 公式 deterministic | ADR-0008 D-1 + D-2 + D-3 | ✅ Covered |
| TR-letter-data-007 | LetterDataSaveData typed sub-Resource | — | ❌ Gap（应在 ADR-0004 D-1 STATIC_SLOTS 直接列出） |
| TR-letter-data-008 | serialize() P95+2σ ≤ 0.7 ms Foundation tier | ADR-0001 V-1 | ✅ Covered |
| TR-letter-data-009 | deserialize() 返 orphan_count | ADR-0004 D-3 Step 3 | ✅ Covered |
| TR-letter-data-010 | Aliases 5-step migration 算法 | ADR-0004 D-3 | ✅ Covered |
| TR-letter-data-011 | MIN_SUPPORTED + CURRENT 双锚点 | ADR-0004 D-2 | ✅ Covered |
| TR-letter-data-012 | register_priority_listener HIGHEST=0 | ADR-0003 R1/R2 + palette | ✅ Covered |
| TR-letter-data-013 | 编辑器加载期校验流水线 | ADR-0007 D-2 R-LINT-EDITOR-001..010 | ✅ Covered |
| TR-letter-data-014 | dialogue_resume_required 信号 + 2.0±0.1s 延迟（transition_completed 锚） | ADR-0009 D-2 | ✅ Covered |
| TR-letter-data-015 | residual read-only 写保护 | ADR-0006 D-5 | ✅ Covered |
| TR-letter-data-016 | N=5 SHA-256 重放确定性 | ADR-0008 D-6 | ✅ Covered |
| TR-letter-data-017 | tools/check_monologue_status.gd 构建管线扫描 | **ADR-0011 D-4 R-LINT-CI-016（check_monologue_status.gd + reject_build failure_mode）** | ✅ Covered |
| TR-letter-data-018 | dialogue_scene_path 字符串懒加载 | ADR-0009 D-1 + D-2 | ✅ Covered |
| TR-letter-data-019 | ending-trigger letter 标记 API | — | ❌ Gap |
| TR-letter-data-020 | reload_letter_registry() dev-only | **ADR-0011 D-3（OS.is_debug_build 守卫 + cache.clear + LetterRegistry 重读 + per_letter_state runtime 不动）** | ✅ Covered |
| TR-letter-data-021 | reset_to_initial() 清 runtime | ADR-0006 D-3 | ✅ Covered |
| TR-letter-data-022 | Steam Deck 性能 budgets | **ADR-0011 D-5（4 行预算表 + P99 1.5x + Steam Deck 真机 fixture）** | ✅ Covered |

## Time-Calendar Matrix（22 条）

| TR-ID | Requirement | ADR | Status |
|---|---|---|---|
| TR-time-calendar-001 | DayManager 第 1 个 autoload | ADR-0002 D-1/D-2 | ✅ Covered |
| TR-time-calendar-002 | in_game_seconds + time_scale + 4 frozen | **ADR-0012 D-1**（_process + freeze_reasons Dict + 4 FROZEN reason key + focus_lost 显式不订阅） | ✅ Covered |
| TR-time-calendar-003 | 9 typed signals | **ADR-0012 D-2**（9 signal typed signature 锁清单 + 4.6 强 enforcement） | ✅ Covered |
| TR-time-calendar-004 | hour_tick opt-in priority bus | ADR-0003 R5 + `_OPT_IN_SIGNALS` | ✅ Covered |
| TR-time-calendar-005 | ListenerPriority enum + register API | ADR-0003 Key Interfaces | ✅ Covered |
| TR-time-calendar-006 | lag-spike coalesce | **ADR-0012 D-3**（hour_tick latest only + phase_changed prev→curr 单 pair） | ✅ Covered |
| TR-time-calendar-007 | TimeCalendarSaveData typed Resource | ADR-0004 D-1 STATIC_SLOTS | ✅ Covered |
| TR-time-calendar-008 | DayManager 性能 budgets | ADR-0001 V-1 | ✅ Covered |
| TR-time-calendar-009 | Walk-home cinematic 4.0s | **ADR-0012 D-4**（1.5/2.0/0.5 三段 + ESC menu 兼容 + control-manifest 常量锁） | ✅ Covered |
| TR-time-calendar-010 | residual 子态全部 signal 不发射 | ADR-0006 D-5 + ADR-0007 R-LINT-EDITOR-015 + ADR-0008 D-5 = defense-in-depth | ✅ Covered |
| TR-time-calendar-011 | DayLifecycle 7 态 + Season 5 态状态机 | ADR-0010 D-4 | ✅ Covered |
| TR-time-calendar-012 | time_scale Settings 滑条 | **ADR-0012 D-5**（user://settings.cfg ConfigFile + 16/24/48 三档 + 立即生效不重置 seconds） | ✅ Covered |
| TR-time-calendar-013 | try/catch 包 priority listener 调用 | ADR-0003 R4 | ✅ Covered |
| TR-time-calendar-014 | lag-spike 单帧 _process < 8.3 ms | ADR-0001 V-3 | ✅ Covered |
| TR-time-calendar-015 | focus_lost 不冻结时间 | **ADR-0012 D-1**（显式不订阅 NOTIFICATION_WM_WINDOW_FOCUS_OUT 契约 + Alt-3 拒绝理由） | ✅ Covered |
| TR-time-calendar-016 | dialogue 冻结 in_game_seconds | **ADR-0012 D-1**（FROZEN_DIALOGUE reason key + ADR-0009 D-2 联锁） | ✅ Covered |
| TR-time-calendar-017 | typed signal 强类型签名（4.6） | **ADR-0012 D-2**（4.6 强 enforcement + 预留 lint check_typed_signal_callbacks.gd） | ✅ Covered |
| TR-time-calendar-018 | dialogue grace + walk-home 延后 | ADR-0009 D-4 | ✅ Covered |
| TR-time-calendar-019 | reset_to_day_one() new-game | **ADR-0012 D-6**（API 签名 + get_stack() caller guard 仅 SaveSystem.start_new_game / _handle_corrupted_save_recovery 合法） | ✅ Covered |
| TR-time-calendar-020 | ESC menu 在 walk-home 期间可用 | **ADR-0012 D-4**（ESC CanvasLayer layer ≥ 200 + cinematic PAUSE_MODE_STOP 协议） | ✅ Covered |
| TR-time-calendar-021 | is_residual 切换时序 | ADR-0003 R8 + 钩子 | ✅ Covered |
| TR-time-calendar-022 | _post_day_ended 启动期自愈 | **ADR-0012 D-7**（_detect_ending_letter_delivered + 强制 is_residual=true + push_warning + 幂等） | ✅ Covered |

## Scene-Management Matrix（17 条）

| TR-ID | Requirement | ADR | Status |
|---|---|---|---|
| TR-scene-management-001 | SceneManager autoload，DayManager 之后 | ADR-0002 D-1/D-2 | ✅ Covered |
| TR-scene-management-002 | LocationID enum + LOCATION_PATHS 受控字典 | — | ❌ Gap（ADR-0007 lint 候选） |
| TR-scene-management-003 | LocationID int 值锁定不复用 | — | ❌ Gap |
| TR-scene-management-004 | TransitionStyle enum 5 值 + transition_to API | — | ❌ Gap |
| TR-scene-management-005 | priority bus 同款 palette + register API | ADR-0003 R6 + 双 host 镜像 | ✅ Covered |
| TR-scene-management-006 | WalkingSceneSnapshot autoload-held（不进 SaveData） | ADR-0006 D-1 + ADR-0004 D-1（amended post-v5） | ✅ Covered |
| TR-scene-management-007 | location_loaded 与 dialogue_entered 互斥 | ADR-0010 D-3 + D-5 | ✅ Covered |
| TR-scene-management-008 | SceneManagerSaveData v2 schema 4 字段 + serialize ≤ 0.5 ms | ADR-0001 V-1 + ADR-0004 D-1 + ADR-0009 D-1 | ✅ Covered |
| TR-scene-management-009 | CanvasLayer 层级硬契约 | — | ❌ Gap |
| TR-scene-management-010 | dialogue_resume_required load 路径 | ADR-0009 D-2 | ✅ Covered |
| TR-scene-management-011 | residual_overlay_active 镜像写保护 | ADR-0006 D-5 | ✅ Covered |
| TR-scene-management-012 | SceneManager 5 态状态机 | ADR-0010 D-3 | ✅ Covered |
| TR-scene-management-013 | 8h session memory budgets | — | ❌ Gap |
| TR-scene-management-014 | location_loaded 端到端 P95 < 5 ms | ADR-0001 V-3 day_ended 帧预算 | ✅ Covered |
| TR-scene-management-015 | reload_location_paths / reset_to_initial_location | — | ❌ Gap |
| TR-scene-management-016 | fallback FAMILY_HOME + transition_failed | — | ❌ Gap |
| TR-scene-management-017 | dialogue_scene_path 字符串懒加载 | ADR-0009 D-1 + D-2（与 letter-data-018 协同） | ✅ Covered |

## Save-Load Matrix（33 条）

| TR-ID | Requirement | ADR | Status |
|---|---|---|---|
| TR-save-load-001 | SaveSystem autoload + 加载顺序 | ADR-0002 D-2 | ✅ Covered |
| TR-save-load-002 | SaveData typed Resource root + 4 元数据 + sub slots | ADR-0004 D-1 | ✅ Covered |
| TR-save-load-003 | 公开 API 6 个 + 3 信号 | ADR-0006 D-2 | ✅ Covered |
| TR-save-load-004 | call_deferred emit 信号 | — | ❌ Gap |
| TR-save-load-005 | save_now() = day_ended LOWEST=999 | ADR-0003 LOWEST=999 + R2 | ✅ Covered |
| TR-save-load-006 | save_now() 主线程 ≤ 5.0 ms | ADR-0001 D-1 | ✅ Covered |
| TR-save-load-007 | WorkerThreadPool fire-and-forget | ADR-0005 D-1 | ✅ Covered |
| TR-save-load-008 | task_id 保留 + wait_for_task_completion | ADR-0001 R-1 + V-6 | ✅ Covered |
| TR-save-load-009 | atomic write 协议 | ADR-0005 D-1 | ✅ Covered |
| TR-save-load-010 | N=3 rolling backup + F4 倒序 | ADR-0005 D-2 | ✅ Covered |
| TR-save-load-011 | dual-anchor 版本协议 | ADR-0004 D-2 | ✅ Covered |
| TR-save-load-012 | schema_fingerprint 软警告 | ADR-0004 D-5 | ✅ Covered |
| TR-save-load-013 | 4 类损坏分层恢复 | ADR-0005 D-3 | ✅ Covered |
| TR-save-load-014 | quarantine rename + F6 防碰撞 | ADR-0005 D-4 | ✅ Covered |
| TR-save-load-015 | SaveResult / LoadResult / QuarantineReason enum | — | ❌ Gap |
| TR-save-load-016 | STATIC_SLOTS ↔ @export 同步 CI lint | ADR-0004 D-1 + ADR-0007 D-2 R-LINT-CI-007 | ✅ Covered |
| TR-save-load-017 | 非 save_system.gd grep user://save reject | — | ❌ Gap（ADR-0007 lint 候选） |
| TR-save-load-018 | forbidden manual save / quicksave / interval UI | ADR-0007 D-2 R-LINT-CI-006 | ✅ Covered |
| TR-save-load-019 | residual 写保护 save_now() FAIL_VALIDATION | ADR-0006 D-5 + ADR-0007 R-LINT-CI-008 | ✅ Covered |
| TR-save-load-020 | 30s in-flight watchdog | ADR-0005 R-2 deferred retry | ✅ Covered |
| TR-save-load-021 | state token 防 stale async | — | ❌ Gap |
| TR-save-load-022 | dev-only debug_* APIs + CI grep | ADR-0006 D-6 dev console 豁免 | ✅ Covered |
| TR-save-load-023 | dev_dump.tres 文本镜像 | — | ❌ Gap |
| TR-save-load-024 | CI baseline.json + 20% 阈值 + P95+2σ | ADR-0001 V-5 | ✅ Covered |
| TR-save-load-025 | SaveSystem 7 态状态机 | ADR-0006 D-1 owner state | ✅ Covered |
| TR-save-load-026 | UX 语言禁词 + 按钮 label | ADR-0005 D-3 + ADR-0007 R-LINT-CI-009 | ✅ Covered |
| TR-save-load-027 | CanvasLayer 层级 | — | ❌ Gap |
| TR-save-load-028 | forbidden legacy_call_deferred_string_signal_form | ADR-0001 R-1 + ADR-0003 lint advisory | ✅ Covered |
| TR-save-load-029 | tiered serialize budget | ADR-0001 D-1 | ✅ Covered |
| TR-save-load-030 | day_ended 整帧 priority listener 总预算 | ADR-0001 D-2 + ADR-0003 Constraints | ✅ Covered |
| TR-save-load-031 | orphan_count 聚合 + threshold | ADR-0004 D-3 Step 3 | ✅ Covered |
| TR-save-load-032 | 启动期 4 步自检（_ready） | ADR-0002 D-3 + ADR-0005 D-7 | ✅ Covered |
| TR-save-load-033 | cross-system carry-forward 4 API 模板 | ADR-0006 D-3 | ✅ Covered |

## Resident-Profile Matrix（25 条）

| TR-ID | Requirement | ADR | Status |
|---|---|---|---|
| TR-resident-profile-001 | ResidentProfile (.tres) + 外置 i18n/.md | **ADR-0011 D-1（content/residents/{id}_{locale}.md + 三段 section）+ D-2 同形缓存 + D-3 reload_resources** | ✅ Covered |
| TR-resident-profile-002 | i18n_key + 英文机器 ID 不翻译 | **ADR-0011 D-1（content/i18n/residents_zh.po）+ D-2 同形协议 + D-4 R-LINT-CI-017** | ✅ Covered |
| TR-resident-profile-003 | MVP 12 居民 + lint L1 | — | ❌ Gap（ADR-0007 lint 候选） |
| TR-resident-profile-004 | 4 字段分组 schema | — | ❌ Gap |
| TR-resident-profile-005 | PostmanRegistry 单实例 | — | ❌ Gap |
| TR-resident-profile-006 | PostmanRelationMatrix sparse triples | — | ❌ Gap |
| TR-resident-profile-007 | ResidentRelationLink 稀疏 + 双向 lint | — | ❌ Gap |
| TR-resident-profile-008 | Leave Trigger 双轴 | — | ❌ Gap |
| TR-resident-profile-009 | ResidentProfileSaveData typed sub-Resource | ADR-0004 D-1 + D-6 | ✅ Covered |
| TR-resident-profile-010 | serialize() P95+2σ ≤ 0.3 ms | ADR-0001 D-1 + V-2 | ✅ Covered |
| TR-resident-profile-011 | deserialize() 返 orphan_count（双源聚合） | ADR-0004 D-3 Step 3 | ✅ Covered |
| TR-resident-profile-012 | Placeholder fallback 容错 | — | ❌ Gap |
| TR-resident-profile-013 | 14 lint 编辑器流水线 | — | ❌ Gap（ADR-0007 lint 候选） |
| TR-resident-profile-014 | Inspector @export_group + EditorPlugin fallback | — | ❌ Gap |
| TR-resident-profile-015 | ResidentStatus 4 状态机 | — | ❌ Gap（State Machine ADR 候选 — 暂未独立覆盖） |
| TR-resident-profile-016 | resident_status_changed + 派生信号 | ADR-0003 NORMAL=100 订阅 | ✅ Covered |
| TR-resident-profile-017 | R1-R4 公式 deterministic | ADR-0004 D-3 + ADR-0008 D-1+D-2+D-3 | ✅ Covered |
| TR-resident-profile-018 | API 接口 P95 | ADR-0001 D-1 | ✅ Covered |
| TR-resident-profile-019 | 独占 status 写权限 + 静态 schema 只读 | ADR-0006 D-1/D-2 | ✅ Covered |
| TR-resident-profile-020 | register_priority_listener NORMAL=100 | ADR-0003 palette + opt-in | ✅ Covered |
| TR-resident-profile-021 | N=5 SHA-256 重放确定性 | ADR-0008 D-6 + ADR-0007 D-6 R-DET-HARNESS-001 | ✅ Covered |
| TR-resident-profile-022 | residual 子态写保护 | ADR-0006 D-5 | ✅ Covered |
| TR-resident-profile-023 | reload_resources / reset_to_initial | ADR-0006 D-3（amended post-v5）+ ADR-0007 R-LINT-CI-010 | ✅ Covered |
| TR-resident-profile-024 | Aliases 解析 5-step | ADR-0004 D-3 | ✅ Covered |
| TR-resident-profile-025 | MIN_SUPPORTED + CURRENT 双锚点 | ADR-0004 D-2 | ✅ Covered |

## Known Gaps（按建议路径聚合）

| 待办路径 | 覆盖的 TR-ID | 数量 | Engine Risk |
|---|---|---|---|
| **promote ADR-0011 → Accepted** | 0 增覆盖（解锁 stories auto-block + 11/11 全 Accepted 信号） | 0 | — |
| **`/create-control-manifest update`** 间接覆盖 | 散落 GDD-detail（time-calendar / scene-management / save-load / resident-profile 各 1-2 项 detail 由 manifest 规则锁定间接覆盖） | ~6-8 | LOW |
| **ADR-0007 D-3 amendment** | 0 TR Δ（注册 R-LINT-CI-011..017 共 7 条 lint：ADR-0009 残留 2 + ADR-0010 残留 3 + ADR-0011 新增 2） | 0 | LOW |
| Sub-Resource sparse / serialize sub-budget | letter-data-007, save-load-015, resident-profile-005/006/007/008 | ~6 | LOW（多由 manifest + dev-story 间接覆盖） |
| CanvasLayer 层级硬契约 | scene-management-009/013/015/016, save-load-027 | ~5 | LOW |
| Time-Calendar D-level 详节 | time-calendar-002/003/006/009/012/015/016/017/019/020/022 | ~11 | LOW |
| Resident-Profile schema 详节 | resident-profile-003/004/008/012/013/014/015 | ~7 | LOW |
| Save-Load detail | save-load-004/015/017/021/023/027/028 | ~7 | LOW |
| Letter-Data ending-trigger 自愈 | letter-data-019 | ~1 | LOW |
| Scene-Management cinematic 序列 | scene-management-002/003/004 | ~3 | LOW |

## Superseded Requirements

无。

## History

| Date | TR Count | Covered % | Notes |
|---|---|---|---|
| 2026-05-16 | 94 | 11.7% | Initial / 4 GDD + ADR-0001 only |
| 2026-05-17 | 119 | 10.1% | + resident-profile.md（25 TRs） |
| 2026-05-17 v2 | 119 | 18.5% | + ADR-0003 Proposed |
| 2026-05-17 v3 | 119 | 43.7% | + ADR-0002/0004/0005/0006 Proposed + ADR-0003 Accepted |
| 2026-05-17 v4 | 119 | 48.7% | + ADR-0007 Proposed |
| 2026-05-17 v5 | 119 | 51.3% | + ADR-0008 Proposed |
| 2026-05-17 v5+amend | 119 | 52.9% | + ADR-0008 Accepted + ADR-0007 D-2 R-DET 注册 + ADR-0004/0006 双微修订 |
| 2026-05-17 v6 | 119 | 57.1% | + ADR-0009 Proposed + 5 TR GAP→full + 5 GDD propagate |
| 2026-05-17 v6+promote | 119 | 57.1% | ADR-0009 → Accepted；9/9 全 Accepted |
| 2026-05-17 v7 | 119 | 60.5% | + ADR-0010 Accepted + 4 TR GAP→full + 3 GDD propagate；10/10 全 Accepted；45 配对 0 冲突 |
| **2026-05-17 v8** | **119** | **66.4%** | **+ ADR-0011 Proposed（Content/i18n Pipeline — lean 模式：sidecar .md + .po + 永久缓存 + dev-only reload + build-gate sidecar 扫描）；+7 covered net（letter-data-001/002/017/020/022 + resident-profile-001/002 全部 GAP→full）；0 GDD 修订（命名 1:1 一致）；0 cross-ADR 冲突（55 配对累计）；0 engine compatibility 问题；4 前置依赖 ADR-0001/0002/0007/0008 ✓ 全 Accepted → ADR-0011 promote 路径无阻塞；距 PASS 3.6 pp 进入命中区；ADVISORY：next-up promote ADR-0011 + /create-control-manifest update + ADR-0007 D-3 amendment 注册 R-LINT-CI-011..017 共 7 条 lint** |
| **2026-05-17 v8+promote** | **119** | **66.4%** | **ADR-0011 Proposed → Accepted（promoted post-v8）；覆盖率不变（promote 不增覆盖，仅去除 Proposed 风险信号）；11/11 ADR 全 Accepted ✓；累计 55 cross-ADR 配对锁定 0 冲突；下一步：/create-control-manifest update 间接覆盖 ~6-8 TR → ~71-73% PASS 边缘命中 → ADR-0007 D-3 amendment 注册 R-LINT-CI-011..017 共 7 条 lint → v9 review 收口 PASS → /create-epics** |
| **2026-05-17 v9** | **119** | **66.4%** | **incremental snapshot — 验证 v8 → 当前 3 项 lean 操作落地（ADR-0011 promote / ADR-0007 D-2 amendment R-LINT-CI-011..017 / control-manifest 同步至 11 ADR + 7 lint amendment）；3 项 delta 全数 0 TR Δ（lint enforce 不增覆盖 + promote 仅 Status 行 + manifest Phase 6 advisory）；严格 TR 覆盖率 66.4% 保持；距 PASS（70%）3.6 pp / 4 TR；0 cross-ADR 冲突保持（55 配对累计）；0 engine compatibility 问题；0 GDD 修订；**Verdict: 🟡 CONCERNS** — v8 预期 71-73% 经 v9 澄清为方法论歧义（manifest 间接覆盖不计入 Phase 3 严格矩阵）；触底 PASS 唯一路径：新写 ADR-0012 Time-Calendar Charter 覆盖 6-8 GAP TR（time-calendar 22 TRs 中 11 GAP，最大积压区）；alternative：覆盖率门槛松绑后强制 gate-check overriding CONCERNS** |
| **2026-05-18 v10** | **119** | **75.6%** ✓ | **🟢 PASS — 触底 PASS 确认**（incremental snapshot — 验证 v9 → 当前唯一 delta：ADR-0012 Time-Calendar Charter Proposed 落地）；**+11 TR 翻转**（time-calendar-002/003/006/009/012/015/016/017/019/020/022 全 GAP→Covered via ADR-0012 D-1..D-7）；**Time-calendar 系统首个 100% 覆盖（22/22）**；0 cross-ADR 冲突（C(12,2)=66 配对累计 — 11 prior pairwise 验证显式 Builds On + 2 处刻意不对称已自陈：cinematic PAUSE_MODE_STOP ≠ dialogue 独立 timer / time_scale → user profile ≠ game save）；0 engine compatibility 问题（4.6 typed signal + ConfigFile + Tween 全 stable，0 deprecated，0 post-cutoff）；0 GDD 修订（charter 仅升级为工程合同）；ADR-0012 7 个 Depends On（ADR-0002/0003/0004/0006/0008/0009/0010）全 Accepted ✓ → promote 路径无阻塞；下一步：promote ADR-0012 → /gate-check pre-production → /create-epics；ADVISORY：control-manifest update（扩 ADR-0012）+ ADR-0007 D-3 amendment 注册 R-LINT-CI-018..023 共 6 条 lint + 修 line 1306 pre-existing YAML quote warning 同 session 顺手处理 |
| **2026-05-18 v10+promote** | **119** | **75.6%** ✓ | **ADR-0012 Proposed → Accepted（promoted post-v10）；覆盖率不变（promote 不增覆盖，仅去除 Proposed 风险信号）；12/12 ADR 全 Accepted ✓；累计 C(12,2)=66 cross-ADR 配对锁定 0 冲突；下一步：/gate-check pre-production → /create-epics** |

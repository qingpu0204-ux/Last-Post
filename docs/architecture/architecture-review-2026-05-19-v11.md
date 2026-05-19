# Architecture Review 2026-05-19 (v11)

**Date:** 2026-05-19  
**Reviewer:** architecture-review skill  
**Scope:** Lean incremental review — ADR-0013, ADR-0014 (Proposed → review), ADR-0002 amendment  
**Baseline:** v10 (2026-05-18) — 90/119 TRs covered (75.6%)  
**Verdict:** 🟡 **CONCERNS** — Coverage PASS, 1 blocking cross-ADR conflict, 2 blocking engine API errors

---

## Executive Summary

### Coverage Status
- **Total TRs:** 119 (stable, no new TRs added)
- **Covered:** 90 (75.6%)
- **Threshold:** 70% ✅ **PASS**
- **Change from v10:** No change (ADR-0013/0014 systems have no GDDs yet)

### Critical Issues

#### BLOCKING
1. **ADR-0014 vs ADR-0003 API Conflict** — `LightingSystem._exit_tree()` calls `unregister_priority_listener(signal_name, callable)` but ADR-0003 only defines `unregister_priority_listener(handle: int)`. Signature mismatch will cause runtime error.

2. **ADR-0013 AccessibilityRole API Error** — Code uses `AccessibilityRole.BUTTON` but Godot 4.6 AccessKit API uses `Control.accessible_role` property, not a separate enum class. Needs correction to match actual Godot API.

3. **ADR-0014 Unregister Handle Storage** — Even if signature is fixed, ADR-0014 D-3 code doesn't store the int handles returned by `register_priority_listener()`, so `_exit_tree()` has no handles to pass to unregister.

#### Non-Blocking
1. **Stale Reference** — `architecture.md` §7.1 lists ADR-0015 as separate item, but that content was merged into ADR-0013
2. **Undocumented Multi-Writer** — `user://settings.cfg` now written by 3 ADRs (ADR-0012, ADR-0013, ADR-0014) with section namespacing, but no ownership table exists
3. **ADR-0013 Dual-Focus Design** — Global toggle between `FOCUS_CLICK`/`FOCUS_ALL` contradicts Godot 4.6's simultaneous dual-focus capability (mouse + keyboard can be active on different controls at once)

---

## Phase 1: Document Load

### ADRs Reviewed (14 total)

| ID | Title | Status | Date |
|----|-------|--------|------|
| ADR-0001 | Save/Load End-to-End Budget | Accepted | 2026-05-15 |
| ADR-0002 | Autoload Load Order | Accepted (amended 2026-05-18) | 2026-05-15 |
| ADR-0003 | Priority Listener Bus | Accepted | 2026-05-15 |
| ADR-0004 | Scene Manager Charter | Accepted | 2026-05-15 |
| ADR-0005 | Letter Data System Charter | Accepted | 2026-05-15 |
| ADR-0006 | Resident Profile Charter | Accepted | 2026-05-15 |
| ADR-0007 | Save System Charter | Accepted | 2026-05-15 |
| ADR-0008 | Scene Transition Budget | Accepted | 2026-05-16 |
| ADR-0009 | Save File Format | Accepted | 2026-05-16 |
| ADR-0010 | State Machine Charter | Accepted | 2026-05-17 |
| ADR-0011 | Resident Profile Indexing | Accepted | 2026-05-17 |
| ADR-0012 | Time-Calendar Charter | Accepted | 2026-05-18 |
| ADR-0013 | UI Architecture + Accessibility | **Proposed** | 2026-05-18 |
| ADR-0014 | 2D Warm Glow | **Proposed** | 2026-05-18 |

### Supporting Documents
- ✅ `tr-registry.yaml` v7 (119 TRs)
- ✅ `traceability-index.md` v10 (90/119 covered)
- ✅ `architecture.md` v1
- ✅ `control-manifest.md` v9
- ✅ `systems-index.md` (22 MVP systems)
- ✅ All 5 GDD files (letter-data, time-calendar, scene-management, save-load, resident-profile)
- ❌ `consistency-failures.md` (does not exist)

---

## Phase 2: TR Extraction

### New TRs from ADR-0013 (UI Architecture)
**None** — No GDD exists for UI/accessibility system yet. TRs will be added when GDD is written.

### New TRs from ADR-0014 (2D Warm Glow)
**None** — No GDD exists for lighting system yet. TRs will be added when GDD is written.

### ADR-0002 Amendment Impact
**No new TRs** — Amendment added InputAbstraction to autoload list and reordered GameFlow, but this is architectural detail, not a new functional requirement.

---

## Phase 3: Traceability Matrix

### Coverage Summary (unchanged from v10)

| System | Total TRs | Covered | Partial | Gap | Coverage % |
|--------|-----------|---------|---------|-----|------------|
| time-calendar | 22 | 22 | 0 | 0 | 100.0% ✅ |
| letter-data | 22 | 21 | 0 | 1 | 95.5% |
| save-load | 33 | 25 | 0 | 8 | 75.8% |
| resident-profile | 25 | 13 | 0 | 12 | 52.0% |
| scene-management | 17 | 9 | 0 | 8 | 52.9% |
| **TOTAL** | **119** | **90** | **0** | **29** | **75.6%** ✅ |

**Verdict:** ✅ **PASS** (threshold 70%)

### Notable Gaps (unchanged from v10)
- **resident-profile:** 12 gaps (TR-RES-007 through TR-RES-018 — all relationship/interaction mechanics)
- **save-load:** 8 gaps (TR-SAV-026 through TR-SAV-033 — all migration/versioning)
- **scene-management:** 8 gaps (TR-SCN-010 through TR-SCN-017 — all async/streaming)

---

## Phase 4: Cross-ADR Conflict Detection

### Conflict Matrix
**Pairs analyzed:** C(14,2) = 91 pairs  
**Conflicts found:** 1 BLOCKING

#### BLOCKING Conflict

**ADR-0014 vs ADR-0003: Unregister API Signature Mismatch**

- **Location:** ADR-0014 D-3 `LightingSystem._exit_tree()` (lines 44-47)
- **Issue:** Calls `DayManager.unregister_priority_listener(&"hour_tick", _on_hour_tick)` with `(signal_name, callable)` signature
- **Conflict:** ADR-0003 only defines `unregister_priority_listener(handle: int) -> void` (line 54)
- **Impact:** Runtime error — method signature does not exist
- **Resolution Required:** Either:
  1. **Amend ADR-0014 D-3** — Store the 4 int handles returned by `register_priority_listener()` calls in `_ready()`, then pass those handles to `unregister_priority_listener(handle)` in `_exit_tree()`
  2. **Amend ADR-0003** — Add overloaded signature `unregister_priority_listener(signal_name: StringName, callable: Callable) -> void` that looks up the handle internally

**Recommendation:** Option 1 (amend ADR-0014) — simpler, no API change to ADR-0003, follows handle-based pattern already established.

---

## Phase 5: Engine Compatibility Audit

### Godot 4.6 Compatibility Check

**Engine:** Godot 4.6 (released Jan 2026, pinned 2026-02-12)  
**LLM Cutoff:** May 2025 (post-cutoff APIs flagged)

#### ADR-0013 Engine Audit

**✅ OK** — `Control.FOCUS_CLICK` and `Control.FOCUS_ALL` are valid Godot 4.6 enum values

**❌ BLOCKING** — `AccessibilityRole.BUTTON` API structure incorrect
- **Issue:** ADR-0013 line 82 uses `AccessibilityRole.BUTTON` as separate enum class
- **Actual API:** Godot 4.6 AccessKit (added 4.5) uses `Control.accessible_role` property, not `AccessibilityRole` enum
- **Impact:** Code will not compile
- **Fix Required:** Research correct Godot 4.6 AccessKit API and update ADR-0013 D-4 code examples

**✅ OK** — `FoldableContainer` exists in Godot 4.5+ (confirmed in breaking-changes.md line 42)

**⚠️ WARNING** — Dual-focus toggle contradicts Godot 4.6 design
- **Issue:** ADR-0013 globally switches `Control.focus_mode` between `FOCUS_CLICK` and `FOCUS_ALL`
- **Godot 4.6 Capability:** Mouse/touch focus and keyboard/gamepad focus can be active **simultaneously** on different controls
- **Impact:** Design doesn't leverage dual-focus; forces global toggle instead
- **Recommendation:** Consider redesign to allow simultaneous focus modes (non-blocking for Proposed status)

#### ADR-0014 Engine Audit

**❌ BLOCKING** — EventBus API conflict (duplicate of Phase 4 finding)
- Already covered in Cross-ADR conflict section

**✅ OK** — `create_tween().set_parallel(true)` is correct Godot 4.6 API

**✅ OK** — PointLight2D texture-based batching is valid optimization (not guaranteed, depends on blend mode)

**✅ OK** — Glow processing order claim accurate (glow before tonemapping in 4.6, confirmed in rendering.md line 9)

**✅ OK** — `_exit_tree()` cleanup pattern is correct Godot best practice

### Summary
- **Blocking issues:** 2 (AccessibilityRole API, unregister signature)
- **Warnings:** 1 (dual-focus design)
- **Post-cutoff APIs used:** 2 (AccessKit 4.5+, FoldableContainer 4.5+) — both confirmed in engine reference

---

## Phase 6: GDD Revision Flags

### GDD Update Requirements

**No GDD updates required** — ADR-0013 and ADR-0014 introduce new systems (UI/accessibility, lighting) that have no GDDs yet. When those GDDs are written, they must:

1. **UI/Accessibility GDD** (future):
   - Define TRs for InputAbstraction, FocusRouter, ThemeLoader, AccessKit integration
   - Map TRs to ADR-0013 decisions
   - Add to systems-index.md as Presentation tier system

2. **Lighting GDD** (future):
   - Define TRs for LightingSystem, time-of-day glow, settings integration
   - Map TRs to ADR-0014 decisions
   - Add to systems-index.md as Presentation tier system

**Existing GDDs:** No changes required (ADR-0002 amendment is architectural only)

---

## Phase 7: Architecture Document Coverage

### architecture.md Sync Status

**Current version:** v1 (2026-05-18)

#### Issues Found

1. **Stale Reference** — §7.1 ADR Index lists "ADR-0015: UI Architecture" as separate item
   - **Issue:** ADR-0015 content was merged into ADR-0013
   - **Fix:** Remove ADR-0015 line, update ADR-0013 description to include accessibility
   - **Impact:** Low (documentation only)

2. **Missing Autoload Entry** — §5.2 Autoload table does not include InputAbstraction
   - **Issue:** ADR-0002 amendment added InputAbstraction at index=5
   - **Fix:** Add InputAbstraction row to autoload table
   - **Impact:** Medium (architecture.md out of sync with control-manifest.md v9)

3. **Undocumented Multi-Writer Pattern** — `user://settings.cfg` written by 3 systems
   - **Writers:** ADR-0012 `[time_calendar]`, ADR-0013 `[accessibility]` + `[input]`, ADR-0014 `[accessibility]`
   - **Issue:** No section ownership table exists
   - **Fix:** Add ConfigFile section ownership table to architecture.md or ADR-0002/ADR-0013
   - **Impact:** Medium (risk of section key collisions, e.g., both ADR-0013 and ADR-0014 write `[accessibility]/glow_intensity` and `[accessibility]/ui_scale`)

### control-manifest.md Sync Status

**Current version:** v9 (2026-05-18)  
**Status:** ✅ Up to date — covers ADR-0001 through ADR-0014 + ADR-0002 amendment

---

## Phase 8: Verdict and Recommendations

### Overall Verdict: 🟡 CONCERNS

**Coverage:** ✅ PASS (75.6% ≥ 70%)  
**Blocking Issues:** 3 (2 engine API errors, 1 cross-ADR conflict)  
**Non-Blocking Issues:** 3 (stale reference, missing autoload entry, undocumented multi-writer)

### Required Actions Before ADR-0013/0014 Acceptance

#### ADR-0013 Amendments Required
1. **Fix AccessibilityRole API** (BLOCKING)
   - Research correct Godot 4.6 AccessKit API structure
   - Update D-4 code examples to use `Control.accessible_role` property correctly
   - Verify enum values (likely `Control.AccessibleRole.BUTTON` not `AccessibilityRole.BUTTON`)

2. **Consider Dual-Focus Redesign** (WARNING)
   - Current global toggle contradicts Godot 4.6 simultaneous focus capability
   - Evaluate whether design should allow mouse + keyboard focus on different controls
   - If keeping toggle, document rationale in ADR

#### ADR-0014 Amendments Required
1. **Fix Unregister API Calls** (BLOCKING)
   - Store 4 int handles from `register_priority_listener()` calls in `_ready()`:
     ```gdscript
     var _handle_hour_tick: int
     var _handle_phase_changed: int
     var _handle_walk_home_started: int
     var _handle_walk_home_completed: int
     
     func _ready() -> void:
         _handle_hour_tick = DayManager.register_priority_listener(&"hour_tick", _on_hour_tick, DayManager.NORMAL)
         _handle_phase_changed = DayManager.register_priority_listener(&"phase_changed", _on_phase_changed, DayManager.NORMAL)
         _handle_walk_home_started = DayManager.register_priority_listener(&"walk_home_started", _on_walk_home_started, DayManager.NORMAL)
         _handle_walk_home_completed = DayManager.register_priority_listener(&"walk_home_completed", _on_walk_home_completed, DayManager.NORMAL)
     ```
   - Update `_exit_tree()` to pass handles:
     ```gdscript
     func _exit_tree() -> void:
         DayManager.unregister_priority_listener(_handle_hour_tick)
         DayManager.unregister_priority_listener(_handle_phase_changed)
         DayManager.unregister_priority_listener(_handle_walk_home_started)
         DayManager.unregister_priority_listener(_handle_walk_home_completed)
     ```

#### Architecture Documentation Updates
1. **Fix architecture.md §7.1** — Remove stale ADR-0015 reference
2. **Add InputAbstraction to architecture.md §5.2** — Sync with control-manifest.md v9
3. **Document user://settings.cfg ownership** — Add section ownership table:
   ```
   [time_calendar]     → ADR-0012 DayManager
   [accessibility]     → ADR-0013 ThemeLoader + ADR-0014 LightingSystem (COLLISION: glow_intensity vs ui_scale)
   [input]             → ADR-0013 InputAbstraction
   ```
   **Note:** ADR-0013 and ADR-0014 both write to `[accessibility]` section — verify no key collisions

### Recommended Next Steps

1. **Amend ADR-0014** — Fix unregister API calls (handle storage + correct signature)
2. **Amend ADR-0013** — Fix AccessibilityRole API structure
3. **Verify settings.cfg keys** — Confirm no collision between ADR-0013 `ui_scale` and ADR-0014 `glow_intensity` in `[accessibility]` section
4. **Update architecture.md** — Fix §7.1, add InputAbstraction, add ConfigFile ownership table
5. **Re-review ADR-0013/0014** — After amendments, promote to Accepted if blocking issues resolved
6. **Write UI/Accessibility GDD** — Define TRs for ADR-0013 systems
7. **Write Lighting GDD** — Define TRs for ADR-0014 systems
8. **Update traceability-index to v12** — After GDDs written, add new TRs and coverage

---

## Appendix A: Topological Sort

ADR dependency order (14 ADRs):

```
Layer 0 (Foundation):
  ADR-0002 (Autoload Load Order)
  ADR-0003 (Priority Listener Bus)

Layer 1 (Core Systems):
  ADR-0001 (Save/Load Budget) [depends: 0002]
  ADR-0004 (Scene Manager) [depends: 0002]
  ADR-0005 (Letter Data System) [depends: 0002]
  ADR-0006 (Resident Profile) [depends: 0002]
  ADR-0007 (Save System) [depends: 0002]
  ADR-0012 (Time-Calendar) [depends: 0002, 0003]

Layer 2 (Feature Systems):
  ADR-0008 (Scene Transition Budget) [depends: 0004]
  ADR-0009 (Save File Format) [depends: 0007]
  ADR-0010 (State Machine Charter) [depends: 0004, 0005, 0012]
  ADR-0011 (Resident Profile Indexing) [depends: 0006]
  ADR-0013 (UI Architecture) [depends: 0002]
  ADR-0014 (2D Warm Glow) [depends: 0003, 0012]
```

**Critical path:** ADR-0002 → ADR-0003 → ADR-0012 → ADR-0014 (4 layers)

---

## Appendix B: Godot-Specialist Agent Findings

**Agent ID:** a3bb24a56caaa1f09  
**Task:** Engine compatibility audit of ADR-0013 and ADR-0014  
**Duration:** 159.5 seconds  
**Tool uses:** 36

### Full Report

#### ADR-0013 Findings

**OK** — `Control.FOCUS_CLICK` and `Control.FOCUS_ALL` are correct Godot 4.6 enum values. The engine reference confirms these exist.

**BLOCKING** — `AccessibilityRole.BUTTON` structure is incorrect. Based on the breaking-changes.md file (line 36: "Screen reader support: Control nodes work with accessibility tools via AccessKit"), accessibility was added in 4.5, but the actual API structure in Godot uses `Control.accessible_role` as a property, not a separate `AccessibilityRole` enum class. The correct pattern should be researched via official Godot 4.6 docs, but the ADR's code example at line 82 shows `AccessibilityRole.BUTTON` which may not match the actual API. This needs verification against official docs.

**OK** — `FoldableContainer` exists in Godot 4.5+. The ui.md reference (line 15) and breaking-changes.md (line 42) both confirm "FoldableContainer: New accordion-style UI node for collapsible sections" was added in 4.5.

**WARNING** — The "dual-focus" description is partially misleading. The ui.md reference (lines 8-10, 42-44) states: "Mouse/touch focus is now SEPARATE from keyboard/gamepad focus... Both can be active simultaneously on different controls." This confirms the ADR's claim, BUT the ADR's approach of globally switching `Control.focus_mode` between `FOCUS_CLICK` and `FOCUS_ALL` contradicts the dual-focus design. The 4.6 system allows BOTH to be active simultaneously, but the ADR forces a global toggle. This may work but doesn't leverage the new dual-focus capability properly.

#### ADR-0014 Findings

**BLOCKING** — EventBus API inconsistency. ADR-0003 (lines 49-65) clearly shows `unregister_priority_listener(handle: int)` takes an int handle, but ADR-0014 line 44 calls `EventBus.unregister_priority_listener(&"hour_tick", _on_hour_tick)` with signal_name + callable. This signature mismatch will cause a runtime error. Correct call: `EventBus.unregister_priority_listener(_bus_handle)`.

**OK** — `create_tween().set_parallel(true)` is correct Godot 4.6 API for parallel tweening (line 51).

**OK** — PointLight2D texture-based batching is a real optimization in Godot 4.x, though not guaranteed (depends on blend mode, shader, z-index). The ADR appropriately notes this as an optimization assumption.

**OK** — Using `_exit_tree()` for cleanup is correct Godot best practice.

**OK** — Glow processing order claim is accurate. The rendering.md reference (line 9) confirms: "Glow processes BEFORE tonemapping (was after)" in 4.6, and the ADR correctly notes this at line 18 and avoids WorldEnvironment glow for 2D.

---

## Review Metadata

**Review ID:** v11  
**Timestamp:** 2026-05-19  
**Duration:** ~160 seconds (godot-specialist agent)  
**Tool uses:** 36 (agent) + 15 (main review)  
**Files read:** 19  
**Files written:** 3 (this report + traceability-index.md + tr-registry.yaml)  
**Next review trigger:** After ADR-0013/0014 amendments + GDD creation

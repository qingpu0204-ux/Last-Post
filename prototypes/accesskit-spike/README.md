# AccessKit Spike (VS1-03)

Verifies ADR-0013 D-4 AccessKit API assumptions on real Godot 4.6.

## Run — headless API verification

From repo root:

```bash
godot --headless --path prototypes/accesskit-spike
```

Captures `accessibility_name` / `accessibility_role` / `accessibility_description`
property RW + enumerates `DisplayServer.AccessibilityRole` constants.
Auto-quits after printing. Paste full stdout into spike report.

## Run — GUI Narrator manual test (Windows)

```bash
godot --path prototypes/accesskit-spike
```

1. Window opens with VBox containing Button / Label / LineEdit.
2. Enable Narrator: `Win + Ctrl + Enter`.
3. Tab through the 3 controls.
4. Confirm Narrator speaks the `accessibility_name` set in `verify.gd`
   (`MENU_TEST_BUTTON`, `MENU_TEST_LABEL`, `MENU_TEST_LINEEDIT`).
5. Disable Narrator: `Win + Ctrl + Enter` again.

## Files

- `project.godot` — minimal Godot 4.6 config, Forward+ renderer
- `main.tscn` — Control root with VBox of test widgets
- `verify.gd` — runtime API verification + stdout report

## Verdict location

`docs/spikes/accesskit-godot-4.6.md`

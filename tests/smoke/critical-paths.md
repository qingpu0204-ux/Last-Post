# Smoke Test: Critical Paths

**Purpose**: Run these checks in under 15 minutes before any QA hand-off.
**Run via**: `/smoke-check` (which reads this file)
**Update**: Add new entries when new core systems are implemented.

## Core Stability (always run)

1. Game launches to main menu without crash
2. New game / session can be started from the main menu
3. Main menu responds to all inputs without freezing (keyboard + gamepad)

## Core Mechanic (update per sprint)

<!-- Add the primary mechanic for each sprint here as it is implemented -->
4. [Primary mechanic — update when first core system is implemented]
   <!-- Example for this project: "Player can plan a route on the map and the route preview renders correctly" -->

## Data Integrity

5. Save game completes without error (once save system is implemented)
6. Load game restores correct state (once load system is implemented)
7. Settings (font size, window size) persist across restart

## Performance

8. No visible frame rate drops on target hardware (60fps target)
9. No memory growth over 5 minutes of play (once core loop is implemented)
10. Steam Deck: runs at ≥30fps with default settings (once available for test)

## Accessibility (Standard tier — see design/accessibility-requirements.md)

11. Font scaling slider works without breaking layout
12. All interactive controls reachable via keyboard
13. Color-only information has secondary indicator (icon/text)

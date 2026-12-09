# Last Post (末班邮差)

> You are the last postman of a town that is slowly emptying. Every day you leave the post office on foot, deliver letters to the dwindling residents — listen to their stories, and in the journal you write each night on your way home, slowly hear your own heart. When the four seasons pass, you will have walked this town through one autumn.

[![Tests](https://github.com/qingpu0204-ux/Last-Post/actions/workflows/tests.yml/badge.svg)](https://github.com/qingpu0204-ux/Last-Post/actions/workflows/tests.yml)

**Genre:** Warm narrative exploration / walking narrative / Slice-of-Life · **Single-player** · **Platform:** PC (Steam) · **Engine:** Godot 4.6 / GDScript
**Session length:** About 30 minutes per in-game day; you can stop any time after writing the evening journal · **Price:** Premium, one-time purchase (planned)
**Comparable titles:** Spiritfarer / To the Moon / Unpacking

> Current status: **Pre-Production. Sprint 2 finished 10/10. Sprint 3 is planned, not yet started.** This is not yet a playable full game — the "Progress so far" section below states honestly where it stands.

---

## Core Fantasy

> “这个小镇的记忆，现在住在我心里。”
> "The memory of this town now lives inside me."

You are not a hero. There is no skill tree and no combat. You have been left behind to do one gentle, important thing: deliver letters to where they belong. In a place that is disappearing, your presence itself is an act of resistance against forgetting.

What the player gets is not a sense of victory, but the warm feeling of having been genuinely moved by something.

**Protagonist:** Shi (拾, shí), the district postman of Wugang. He delivers letters; he does not write them.
**World:** Wugang (雾港) — a small town winding down. It has an anti-war theme, but the word "war" is never written, and no real-world conflict is named.

---

## Core Loop

**30 seconds:** Walk → hear ambient sound (wind, footsteps, a dog barking in the distance) → see a landmark or a resident → pause or keep going → knock → deliver a letter → listen to a story.

**One letter (5–15 minutes):** Pick up letters at the post office → read the journal to learn about the recipient → plan a route → walk there → knock → dialogue scene → write down one line → next letter.

**One in-game day (30–90 minutes):** Leave home in the morning → deliver 3–5 letters during the day → return to the post office / cottage in the evening → make tea, light the lamp → write the journal → a new keepsake appears at home → sleep.

**One season (autumn):** 20–25 in-game days. The geography becomes familiar, residents go from strangers to close acquaintances, the journal grows thicker, and the home fills up with memories. There is no fail state — a letter can be delivered late, skipped, or delivered to the wrong place, and every consequence is gently held.

---

## Systems

### Path Curation
Route planning is the backbone of the gameplay, but "just picking a road" was not fun enough on its own — that was the playtest finding. The road itself has things happen on it. The town has real terrain (hills, water, distance), and every road is dotted with Path Events (micro-narratives on the path): today a cat appears at the alley entrance, tomorrow the red lantern at that doorway is torn, the day after a crack appears in the stone pavement. You do not walk the same road again because a mechanic forces you to, but because you want to see what is different today.

### Letter Delivery & Dialogue
Walk to the recipient's door and knock to trigger a dialogue scene. Each letter reveals a fragment of a person. Letters have a complete state machine: LOCKED / AVAILABLE_AT_OFFICE / IN_POSTMAN_BAG / DELIVERED_UNREAD / DELIVERED / RETURNED_TO_OFFICE / EXPIRED / ARCHIVED / UNREACHABLE — 9 states, 18 legal transitions. Planned scale: 10 residents × 20+ letters.

### Inner Monologue
This is the core gameplay, not narrative decoration. Every night you write the journal at home, and the monologue is generated from that day's variables: the weather, who you delivered to, the recipients' states, keepsakes already triggered, and the resident mentioned last time. Sprint 1 delivered 5 monologue samples (A-Yan, the old grandmother, the empty house, along the coast, through the old town), which passed creative review.

### Keepsakes
Home remembers what you remembered for it. Every time you complete an important letter, a keepsake appears at home automatically — a coin, a photograph, a dried flower. You cannot build or place things yourself, but you can view a keepsake and re-trigger its monologue.

### Weather & Season
Autumn has 4–5 kinds of weather: sunny / overcast / rainy / foggy / first snow. Weather affects walking speed and visual atmosphere, but never punishes the player. There is also "emotional weather": the weather responds to the narrative rhythm — for example, a heavy letter triggers night rain.

### Visuals: Warm Pixel
One iron rule: **everything must glow.** The stove fire, the light in a window, the street lamp, the sunset — if a scene has no warm light source, it violates the visual anchor. Low-saturation autumn colours as the base (copper yellow / iron red / pine green / warm grey), 16×16 characters, 32×32 objects.

---

## Progress So Far (as of 2026-05-22, last commit)

**Stage:** Pre-Production / Sprint 2 finished, Sprint 3 planned.

| Sprint | Status |
| --- | --- |
| Sprint 1 | Done. World and characters locked, 5 monologue samples, DayManager and the letter state machine started |
| Sprint 2 | **Done 10/10**: letter data expanded to 9 states, DayManager polished, minimal walkable scene prototype (home → path → 1 household door), Player Controller input abstraction, LetterDataSystem skeleton, Save/Load single-slot minimal implementation |
| Sprint 3 (2026-05-23 → 2026-06-05) | **Planned, not started.** VS3-01 to VS3-11: route-planning GDD, letter-delivery dialogue GDD, LightingProfile encapsulation, warm-glow second review, inner-monologue GDD, LetterDataSystem boundary tests, SaveSystem atomic write + N=3 backup, and more |

**Systems already implemented (with code and tests):**

- `LetterData`: 9-state letter state machine, 32 tests
- `DayManager`: DayPhase (6) / Season (4) / ListenerPriority (3), 19 tests
- `LetterDataSystem`: letter unlock (L1) and expiry (L2) skeleton
- `SaveSystem`: single-slot SaveData + 3 sub-Resources, 32 tests; atomic write and N=3 backup are not done yet (Sprint 3, VS3-07)
- Minimal walkable scene prototype: home → path → 1 household door

**Tests:** Full unit suite **147/147 passing** (at Sprint 2 close-out, Godot 4.6.2-stable, Windows x64). CI runs GdUnit4 tests on every push / PR to `main`.

**Not done yet (stated honestly):** the full content for 10 residents and 20+ letters, the complete monologue system, all 11 tasks in Sprint 3, and any release build. Steam Deck on-device profiling has not been done either (VS2-10 was theoretical only).

See `production/session-state/active.md` and `production/sprint-status.yaml` for details.

---

## How to Run

### Requirements

- Godot 4.6 (developed with Godot 4.6.2-stable)
- Git

### Run the game

```bash
git clone https://github.com/qingpu0204-ux/Last-Post.git
cd Last-Post
```

Open `project.godot` with Godot 4.6 and press F5. This is a Pre-Production prototype, not a complete game.

### Run the tests

Tests use GdUnit4 and cover `tests/unit` and `tests/integration`. CI (`.github/workflows/tests.yml`) runs the same suite with Godot 4.6 on every push / PR to `main`; locally, run them from the GdUnit4 test panel in the Godot editor.

---

## Project Structure

```
project.godot                 # Godot project entry point
src/                          # Game source code (GDScript)
  core/                       # DayManager, SaveSystem, and other core systems
  data/                       # LetterData, SaveData, and other data layers
  gameplay/                   # Gameplay systems (placeholder)
  ui/                         # UI components (placeholder)
assets/                       # Art, audio, VFX, and data files
design/                       # GDDs, narrative docs, and level design
docs/                         # Technical docs and ADRs
tests/                        # GdUnit4 tests (unit / integration)
prototypes/                   # Throwaway prototypes (isolated from src/)
production/                   # Sprint plans, progress, QA, and release tracking
.claude/                      # Development workflow configuration (see credits below)
```

---

## Credits

This project was set up with the [Claude Code Game Studios](https://github.com/Donchitos/Claude-Code-Game-Studios) template: 49 specialised agents, 72 slash commands, 12 hooks, and 11 path-scoped rules, used for design review, sprint management, and QA. The template provides only the workflow — the game's design, narrative, and code are this repository's own.

License: MIT, see [LICENSE](LICENSE).

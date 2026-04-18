# Claude Context — Austin
**Last updated:** April 17, 2026

This file is for Claude to read at the start of any session to get up to speed on Austin's context, decisions made, and current project state.

---

## Session Protocol
- At the start of every session: read `CLAUDE_tommy.md`, `CLAUDE_austin.md`, and `CHANGELOG.md`. Summarize for Austin anything Tommy has done since Austin's last session.
- At the end of every session: append a new `[Austin] Date` entry to `CHANGELOG.md` summarizing what was done — brief, human-readable, written so Tommy can catch up at a glance.

## ⚠️ First session after joker system is merged — read this
Tommy has designed and implemented a full joker system while Austin was away. Before doing anything else, Claude should walk Austin through **every single joker** that exists in the game — name, effect, price, and which tier it belongs to (on every match / 4-in-a-row / Intersection / 5-in-a-row / Square / non-powerup). Don't summarize — give the full catalog so Austin has real context. Then explicitly ask for his input: are there jokers he'd cut, rename, rebalance, or add? Are there effects that feel redundant or tiers that feel over/underpowered? His perspective as a fresh set of eyes is valuable. Once this briefing is done, remove this note.

## Who I Am
- Austin Gage (agage@jahnelgroup.com)
- Background: 5 years in software engineering, 1.5 years at Jahnel Group — currently working in Microsoft SSMS SQL databases
- First game project — no prior game dev or frontend experience
- Using Claude via Cowork (desktop app), Godot 4, VS Code

## Collaborator
- **Tommy** — also a Jahnel Group employee with his own Claude Cowork instance
- His context file is `CLAUDE_tommy.md` in this same folder
- We are collaborating via GitHub: https://github.com/tkneeland/match3

---

## The Game: Match3 Roguelike

A match-3 puzzle game with roguelike meta-progression, inspired by:
- **Balatro** — run structure, shop between rounds
- **Candy Crush** — core match-3 gameplay loop

### Core Loop (planned)
1. Play a match-3 round with a goal (score X points, clear Y tiles)
2. Complete round → earn gold
3. Visit shop → buy items that modify gameplay
4. Repeat with increasing difficulty

---

## Tech Stack
- **Engine:** Godot 4.6.2 (auto-updates to latest stable)
- **Language:** GDScript
- **Editor:** VS Code (with godot-tools extension) for scripts; Godot editor for scenes
- **Source Control:** GitHub — https://github.com/tkneeland/match3
- **Git GUI:** GitHub Desktop

---

## Project Structure
```
match3/
├── scenes/           # .tscn scene files
├── scripts/          # .gd GDScript files
├── project.godot     # Godot project config
├── .gitignore        # Godot-specific ignores
├── README.md         # Project overview
├── CLAUDE_tommy.md   # Tommy's context file
└── CLAUDE_austin.md  # This file
```

---

## Setup Completed
- [x] Godot 4 installed and tutorial ("Your First 2D Game") completed
- [x] `match3` Godot project created
- [x] GitHub repo initialized and pushed: https://github.com/tkneeland/match3
- [x] GitHub Desktop installed and repo connected
- [x] VS Code installed with godot-tools extension
- [x] VS Code set as external editor in Godot Editor Settings
- [x] `.gitignore` created (Godot-specific)
- [x] `README.md` created

## In Progress
- [ ] Round structure (next up — target score + moves remaining counter)

## Planned (not started)
- [ ] Round structure / goals
- [ ] Currency system
- [ ] Shop between rounds
- [ ] Items / modifiers
- [ ] UI

---

## Decisions & Notes
- Chose **GitHub** for source control (free private repos, good tooling, two-person workflow)
- Branching strategy: each person works on their own branch, merges to `main` via pull requests — no direct pushes to `main`
- **Model guidance:** Sonnet 4.6 is fine for most tasks (coding, file work, Q&A). Reach for Opus when deep multi-file reasoning or complex architecture design is needed. Haiku for quick/simple tasks.

---

## Session Log — April 17, 2026 — Core Match-3 Prototype Built

Claude (Opus 4.7 in Cowork) built the match-3 core from scratch in this session. The game is playable end-to-end: click tiles to swap, matches score and cascade, gravity and refill work. No round structure or shop yet — just the core grid loop as planned.

### Files Created

**`project.godot`**
- Viewport 720×800, GL Compatibility renderer (works on older GPUs)
- Default clear color `Color(0.12, 0.13, 0.18, 1)` — the dark navy background
- Main scene set to `res://scenes/Main.tscn`
- Note: Godot auto-bumped `config/features` from 4.2 → 4.6 on first open, and auto-added an `[animation]` section with `compatibility/default_parent_skeleton_in_mesh_instance_3d=true` — harmless, 3D-only, left alone

**`icon.svg`**
- Custom 3×3 colored-tile grid as the project icon (on-theme for match-3)

**`scenes/Tile.tscn`**
- Root: `Node2D` with `Tile.gd` attached
- Child: `ColorRect` offset (-32,-32) to (32,32) — a 64×64 rect centered on the node's origin
- Centered pivot so scale highlights look clean

**`scenes/Board.tscn`**
- Minimal: `Node2D` with `Board.gd` attached, no children (tiles are instantiated at runtime)

**`scenes/Main.tscn`**
- Root: `Node2D` with `Main.gd` attached
- `Board` instance at position `(72, 132)` — centers the 576×576 grid horizontally with margin above for the score UI
- `UI` (`CanvasLayer`) containing:
  - `ScoreLabel` top-left, font size 40, `mouse_filter = 2` (IGNORE) so it can't swallow clicks
  - `HintLabel` bottom, explains the click-to-swap rule, also `mouse_filter = 2`

**`scripts/Tile.gd`** (`class_name Tile`)
- 6 hardcoded colors in a `COLORS` array (red, blue, green, yellow, purple, orange)
- `type: int` identifies which color this tile is
- `set_type(t)` sets type and applies color to `$ColorRect`; safe to call before or after `_ready` via `is_node_ready()` guard

**`scripts/Board.gd`** (`class_name Board`)
- Constants: `GRID_WIDTH=8`, `GRID_HEIGHT=8`, `TILE_SIZE=72`, `NUM_TYPES=6`
- `grid: Array` — 2D nested array; `grid[x][y]` is a Tile node or `null`
- `_init_grid()` fills the grid with random tiles, using `_random_type_avoid_match()` to prevent any starting 3-in-a-row
- `_input()` handles mouse clicks globally, uses `get_local_mouse_position()` for reliable coordinate conversion
- `_handle_click()` manages the selected/second-click state machine, validates adjacency (Manhattan distance = 1), rejects non-adjacent second clicks by re-selecting instead
- `_try_swap()` swaps tiles, checks for matches, reverts if none, or runs the cascade if there are
- `_find_all_matches()` scans rows and columns for runs of 3+ same-type tiles, returns deduplicated `Vector2i` cells
- `_resolve_cascade()` loops: match → pop → gravity → refill → repeat until stable; awards 10 points per matched tile each pass
- `_apply_gravity()` uses a two-pointer pack-from-bottom approach per column
- `_refill()` spawns new tiles at `y = -1` (above the board) and tweens them down to their target cells
- All animations use `Tween` with `await tween.finished`; empty tweens are `.kill()`'d to avoid awaiting nothing
- `busy: bool` flag blocks input during animations and cascade resolution
- Emits `score_changed(new_score: int)` after each match resolution

**`scripts/Main.gd`**
- Connects `Board.score_changed` to update the `ScoreLabel` text

### Design Decisions

- **Flat ColorRects instead of sprites** — zero art dependencies, fast to iterate. Easy to swap in real sprites later.
- **Input handled at Board level, not per-tile** — avoids per-tile `Area2D` + collision shape, simpler to reason about.
- **Cells indexed `grid[x][y]` with centered-pivot tiles** — cleaner scale animations and clearer click math.
- **`class_name` on Tile and Board** — registers them globally so Main.gd can use typed `Board` references.
- **No matches at startup** — `_random_type_avoid_match()` checks the two cells left and two above when placing each tile.
- **Cascade system is just a while-loop over match-resolve** — simple and correct. Scores 10 × matched-tile-count per cascade pass.
- **Invalid swaps auto-revert** — if the swap didn't produce a match, the tiles swap back. No wasted move.

### What's Working
- Grid generation with no initial matches
- Click-to-swap with adjacency validation
- Horizontal and vertical match detection (3, 4, 5+ runs all handled)
- Match pop animation (scale-to-zero + free)
- Gravity (tiles pack to the bottom of their column)
- Refill (new tiles drop from above)
- Cascade / chain scoring
- Score UI updating via signal

### Incomplete / Rough / Not Started
- **No round structure** — game runs indefinitely, no goals, no round end
- **No currency or economy** — score is the only counter
- **No shop, no items, no modifiers** — the whole Balatro-style meta-layer is still planned
- **No game-over or win state**
- **No shuffle-on-no-possible-moves detection** — theoretically the board could deadlock (rare in practice with 6 colors)
- **No visual polish** — no rounded corners, borders, particle effects, or match-flash animations
- **No sound**

### Claude / Cowork Notes
- **Claude cannot run git commands** — Claude's sandbox doesn't have permissions to write to `.git/` in the mounted workspace folder. Failed git attempts leave behind lock files (`index.lock`, `HEAD.lock`, `objects/maintenance.lock`) that block GitHub Desktop and terminal. Always handle commits and pushes yourself via GitHub Desktop or terminal. If lock files appear, find and remove them manually.

### Known Issues / Debugging Notes
- **Mouse click bug (fixed this session):** Initial implementation used `_unhandled_input` + `to_local(event.global_position)`. Clicks did not register — likely because the debug window was rendered much larger than the 720×800 viewport (possibly Retina/DPI scaling making canvas transforms non-identity). **Fix:** switched to `_input` and `get_local_mouse_position()`, which handles the full canvas transform chain correctly.
- **Labels set to `mouse_filter = 2` (IGNORE)** so they can never swallow mouse events, even if resized/repositioned to overlap the board.

### Immediate Next Candidates (in suggested order)
1. **Round structure** — add a "target score" and a "moves remaining" counter. When moves hit 0, show round result (win/lose) and either advance or end the run.
2. **Gold currency** — earn gold per round based on leftover moves or excess score.
3. **Shop scene** — between rounds, present 3 items to buy with gold. Start with simple modifiers (e.g., "matches of 4+ score double", "red tiles are worth 2×").
4. **Item inventory** — a way to store and apply purchased modifiers during match-3 play.

Once round structure is in, the game starts to feel like a roguelike and content design becomes the main work.

# Claude Context — Tommy
**Last updated:** April 17, 2026 (design brainstorm added)

This file is for Claude to read at the start of any session to get up to speed on Tommy's context, decisions made, and current project state.

---

## Session Protocol
- At the start of every session: read `CLAUDE_tommy.md`, `CLAUDE_austin.md`, and `CHANGELOG.md`. Summarize for Tommy anything Austin has done since Tommy's last session.
- At the end of every session: append a new `[Tommy] Date` entry to `CHANGELOG.md` summarizing what was done — brief, human-readable, written so Austin can catch up at a glance.

## Who I Am
- Tommy Kneeland (tkneeland@jahnelgroup.com)
- Background: ~2 years in BI reporting (JasperSoft Studio, SQL, SSMS, RBI procedures)
- First game project — no prior game dev or frontend experience
- Using Claude via Cowork (desktop app), Godot 4, VS Code

## Collaborator
- **Austin** — also a Jahnel Group employee with his own Claude Cowork instance
- His context file will be `CLAUDE_austin.md` in this same folder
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
- **Viewport:** 1280×800 landscape — board (576×576) centered at (352, 112), left/right panels (~352px each) reserved for HUD growth. Chosen for desktop feel and sideways-mobile compatibility.
- **Language:** GDScript
- **Editor:** VS Code (with godot-tools extension) for scripts; Godot editor for scenes
- **Source Control:** GitHub — https://github.com/tkneeland/match3
- **Git GUI:** GitHub Desktop
- **OS:** macOS (on a Jahnel Group work laptop — DisplayLink used for external monitors, causes issues with Godot project creation dialog; workaround is to create projects on built-in display)

---

## Project Structure
```
match3/
├── scenes/           # .tscn scene files
├── scripts/          # .gd GDScript files
├── project.godot     # Godot project config
├── .gitignore        # Godot-specific ignores
├── README.md         # Project overview
├── CLAUDE_tommy.md   # This file
└── CLAUDE_austin.md  # Austin's context (once added)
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
- [ ] Gold payout system (next up — award gold at round end based on leftover moves)

## Completed
- [x] Round structure — target score (500), moves counter (30), win/lose state, board lock, Play Again button

## Planned (not started)
- [ ] Currency system
- [ ] Shop between rounds
- [ ] Items / modifiers
- [ ] UI

---

## Game Design Ideas (brainstorm — April 17, 2026)

*Full details sourced from joint Tommy + Austin brain dump.*

### Currency / Economy
- Coins have a chance to spawn inside blocks; matching those blocks collects the coins
- Bonus gold awarded at end of each level based on unused moves remaining
- Upgrades can increase coin spawn probability
- Powerup (buyable from shop): throw coins into random blocks on the grid
- Powerup (buyable): duplicate adjacent blocks or scatter coins into them

### Match-Type Powerups (earned by making specific match shapes)
- Player starts with no slots; buys powerup slots from the shop
- Each powerup is tied to a specific match shape — can't put a 5-in-a-row powerup on a 4-in-a-row slot
- Match shapes and suggested power tier:
  - **4-in-a-row** — moderate power (stripe that clears a whole row, à la Candy Crush)
  - **5-in-a-row** — strongest (removes all tiles of a given color on the board)
  - **T-shape** — bomb that destroys a 3×3 area
  - **Square (2×2)** — TBD / open design space
- Can swap powerups out at the shop for a price

### Shop / One-Time-Use Items
- Consumable items purchased between rounds (single-use)
- Permanent modifier items that persist through the run and can stack (inspired by Balatro jokers) — e.g., multipliers for specific colors or match types
- Boss levels introduce debuffs that counter specific builds (e.g., disable a color, disable first powerup match)

### Other Powerup Ideas
- **Virus tile** — converts adjacent tiles to a chosen color; bonus behavior if it touches another powerup tile
- **Grid expansion** — expand from 8×8 → 9×9 (or 10×10), but lose starting moves as a trade-off. Risk vs. reward.
- **Spawn rate tuning** — increase or decrease probability of specific candy types appearing

### Level Completion Criteria (can stack multiple per level)
- **Cotton candy blocks** — impassable obstacles; must match adjacent to them to destroy
- **Jelly tiles** — passable/transparent; must make a match *inside* one to clear it
- **Match X of a given color** — potentially unforgiving; could be softened with neutral "wildcard" tiles (rare, expensive powerup, don't spawn naturally)
- **Reach a target score** — needs a scoring system first (see below)
- **Player gets 2–3 goal options per level** — fewer choices as difficulty increases; boss levels are always forced to 1 specific goal

### Scoring System
- Each candy color has a base point value; upgrades can increase individual color values
- Multiplier idea: higher mult with fewer moves remaining (rewards efficiency)
- Cascade multiplier: consecutive cascades in one turn escalate your multiplier (each cascade depth adds to mult, resets on next swap)
- Full Balatro-style mult may not be needed if the objective isn't always score-based

### Shop Item Ideas
- **Cascade Bonus** — each consecutive cascade in a single turn increases your score multiplier (e.g., cascade 1 = 1×, cascade 2 = 1.5×, cascade 3 = 2×, etc.). Resets on your next swap. Makes setting up chain reactions feel extremely rewarding and gives players something to plan around.
- **Extra Turns** — buy additional moves mid-run. Should be expensive to prevent it from trivializing the move constraint. Could be capped (e.g., max 1-2 purchases per round) to preserve tension.
- More shop items TBD as systems are built out

### Boss Levels (inspired by Balatro boss blinds)
- **Color blackout** — one or more candy colors don't spawn this round
- **Smaller or oddly-shaped board** — circular, triangular, or just reduced grid size
- **Compounded criteria** — multiple win conditions stacked to be mutually demanding
- **Bomb tiles** — colored like normal candies, subject to gravity; matching adjacent to or with a bomb subtracts from your score (or costs extra moves, or both). Possible alternate mode: if you *match the bomb itself without moving it*, it gives bonus points instead.
- **Gravity shift** — gravity direction rotates every turn (tiles fall left, right, up, down unpredictably)
- **Wave-spawn** — tiles don't fall naturally; you must clear a threshold of tiles in one turn to trigger a new "wave" of tiles. Threshold increases each wave.

### Visual / Art Direction
- Make tiles colorblind-friendly: distinct colors *and* distinct shapes (not just color alone)
- Consider moving away from candy aesthetics entirely to differentiate from Candy Crush — current colored cubes are placeholder; theme TBD

### Audio
- Tommy composes music (jazz style discussed as one option)
- Adaptive music that builds/escalates during cascades or high-scoring streaks
- **Cascade sound escalation** — each cascade depth level adds an audio layer or raises pitch on SFX, making big chains feel rewarding before full music tracks are written. Cheap to implement, high perceived polish.
- Audio is lower priority — plan to tackle it near the end of development

### Additional Ideas (Claude suggestions — April 17, 2026)
- **Stacking powerup interactions** — joker-style items that cross-reference the match-shape powerup system (e.g., "your 4-in-a-row powerup also applies a color multiplier"). This is the core of Balatro-style build diversity and should be accounted for early in how powerup/item data structures are architected, even if implementation comes later.
- **Timer boss variant** — moves tick down passively (like a timer expressed as moves lost per second), making gravity-shift and other chaotic boss modifiers even more punishing. Could be a late-game boss blind modifier.

---

## Decisions & Notes
- Chose **GitHub** for source control (free private repos, good tooling, two-person workflow)
- Branching strategy: each person works on their own branch, merges to `main` via pull requests — no direct pushes to `main`
- **Model guidance:** Sonnet 4.6 is fine for most tasks (coding, file work, Q&A). Reach for Opus when deep multi-file reasoning or complex architecture design is needed. Haiku for quick/simple tasks.
- **Model warnings:** Claude should proactively flag if the current model seems mismatched for the task — e.g., warn Tommy to switch to Opus for large architectural work if on Sonnet, or suggest Sonnet is sufficient if on Opus for a simple edit.
- GitHub PAT auth is set up via macOS Keychain (osxkeychain credential helper)
- DisplayLink external monitors cause a blank project creation dialog in Godot — create projects on built-in display, then drag editor to external monitor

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
- `_input()` handles mouse clicks globally, uses `get_local_mouse_position()` for reliable coordinate conversion (see "Debugging Notes" below)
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
- **No matches at startup** — `_random_type_avoid_match()` checks the two cells left and two above when placing each tile. Prevents "free" initial points and guarantees the starting board needs a real swap to score.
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
- **Claude cannot run git commands** — Claude's sandbox doesn't have permissions to write to `.git/` in the mounted workspace folder. Failed git attempts leave behind lock files (`index.lock`, `HEAD.lock`, `objects/maintenance.lock`) that block GitHub Desktop and terminal. Always handle commits and pushes yourself via GitHub Desktop or terminal. If lock files appear, find and remove them with: `find /Users/tkneeland/desktop/godotprojects/match3/.git -name "*.lock"` then `rm` each one.

### Known Issues / Debugging Notes
- **Mouse click bug (fixed this session):** Initial implementation used `_unhandled_input` + `to_local(event.global_position)`. Clicks did not register — likely because the debug window was rendered much larger than the 720×800 viewport (possibly Retina/DPI scaling making canvas transforms non-identity). **Fix:** switched to `_input` and `get_local_mouse_position()`, which handles the full canvas transform chain correctly.
- **Debug print still in `Board.gd`:** `_input()` still contains `print("[Board] click local=...")`. Harmless, but clutters the Output panel. Should be removed — Tommy can ask Claude to strip it, or just delete the one line manually.
- **Labels set to `mouse_filter = 2` (IGNORE)** so they can never swallow mouse events, even if resized/repositioned to overlap the board.

### Immediate Next Candidates (in suggested order)
1. **Round structure** — add a "target score" and a "moves remaining" counter. When moves hit 0, show round result (win/lose) and either advance or end the run.
2. **Gold currency** — earn gold per round based on leftover moves or excess score.
3. **Shop scene** — between rounds, present 3 items to buy with gold. Start with simple modifiers (e.g., "matches of 4+ score double", "red tiles are worth 2×").
4. **Item inventory** — a way to store and apply purchased modifiers during match-3 play.

Once round structure is in, the game starts to feel like a roguelike and content design becomes the main work.

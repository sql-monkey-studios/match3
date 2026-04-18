# Claude Context — Tommy
**Last updated:** April 17, 2026 (shop system built)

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
- [ ] Playtest + balance pass on the shop (costs, reward curve, round progression feel)

## Completed
- [x] Round structure — target score (500), moves counter (20), win/lose state, board lock
- [x] Gold payout — 10 gold per leftover move on a win
- [x] RunData singleton — persistent gold, items, round number, target score
- [x] Shop scene — 3 random items, 5g reroll, start-next-round button
- [x] Item pool (launch set) — Extra Turns, Cascade Bonus, Score Burst, 6 Shape Multipliers
- [x] Round progression — target +200 each round, starting moves fixed at 20
- [x] Permanent modifiers applied in Board during scoring (cascade + shape multipliers)
- [x] Consumable Score Burst button wired into HUD

## Planned (not started)
- [ ] UI polish (card hover, sold-out visual state, shop backgrounds)
- [ ] More items (match-shape powerup slots, powerup items, joker-style cross-references)
- [ ] Boss rounds / special blind modifiers
- [ ] Goal variety (currently only "reach target score")
- [ ] Coin tiles + in-round currency spawning
- [ ] Sound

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
- **Extra Turns** — buy +5 moves for the next round only (does not carry forward). Costs 65g — intentionally priced above the value of 5 leftover moves (50g) so it's never a no-brainer.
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
- **Art overhaul is a planned later step** — get the game fully functional first. When the time comes, swap `Tile.gd`'s `_draw()` for `Sprite2D` textures, and replace unicode symbols in HUD/shop with `[img]` BBCode tags. The type integer system (0–5) means nothing else needs to change.

### Audio
- Tommy composes music (jazz style discussed as one option)
- Adaptive music that builds/escalates during cascades or high-scoring streaks
- **Cascade sound escalation** — each cascade depth level adds an audio layer or raises pitch on SFX, making big chains feel rewarding before full music tracks are written. Cheap to implement, high perceived polish.
- Audio is lower priority — plan to tackle it near the end of development

---

## Shop Architecture (decided April 17, 2026 — implement with Opus)

### Run State Singleton
- A GDScript autoload called `RunData.gd` will hold all persistent run state: gold, owned items, current round number, target score for next round
- Every scene reads from and writes to it; it persists until the run ends or the player restarts
- This is the foundation everything else plugs into — get it right before building the shop scene

### Shop Flow
- Separate scene (not an overlay) — visited between rounds after the gold payout
- Flow: play round → win → gold payout → "Enter Shop" button → Shop scene → "Start Next Round" → back to game, harder
- Shop presents 3 randomly selected items from the item pool each visit
- Reroll option available for 5 gold (rerolls all 3 items)

### Round Progression
- Target score increases by +200 each round (round 1 = 500, round 2 = 700, round 3 = 900, etc.)
- Starting moves stays fixed at 20
- Round number tracked in RunData singleton

### Launch Item Pool (start small, expand later)
- **Extra Turns** — buy +5 moves for the next round only (does not carry forward). 65g. Instant effect.
- **Cascade Bonus** — each consecutive cascade in a turn multiplies score (1×, 1.5×, 2×...). Permanent modifier.
- **Shape multipliers** — e.g. "Circle tiles worth 2×", "Triangle tiles worth 2×" etc. — named by shape, one per tile type. Permanent modifiers.
- **Score Burst** — consumable used during a round that instantly adds +100 to your score. Simple to implement, no match system interaction needed. Good representative consumable to have in the pool from day one.
- More items added as systems mature

### Item Structure
- Two categories: **consumables** (one-time use during a round) and **permanent modifiers** (persist whole run, stack)
- Items should be defined as GDScript resources or objects so new ones can be added without touching core logic
- Permanent modifiers need to be checked/applied in Board.gd during scoring — design with that hook in mind

---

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

---

## Session Log — April 17, 2026 (later) — Shop System + Run Progression

Claude (Opus 4.7 in Cowork) built the full shop system foundation in this session — the most architecturally significant chunk yet. The game now has a proper roguelike meta-loop: play a round → earn gold → shop → play a harder round. All four launch items are wired and actually change gameplay.

### Files Created

**`scripts/RunData.gd`** — autoload singleton
- Registered in `project.godot` under `[autoload]` as `RunData="*res://scripts/RunData.gd"`.
- Holds: `gold`, `round_number` (1-based), `permanent_items: Array`, `consumables: Array`, `pending_bonus_moves`.
- Methods: `start_new_run()`, `advance_round()`, `get_target_score()` (= 500 + (round-1)×200), `get_starting_moves()` (= 20 + pending), `consume_pending_bonus_moves()`, `add_gold()`, `spend_gold()`, `count_permanent()`, `count_consumable()`, `consume()`, `apply_purchase(item)`, `owned_permanents_summary()`.
- `apply_purchase` dispatches on the item's `category` — `"instant"` fires effect immediately (Extra Turns), `"consumable"` appends to consumables, `"permanent"` appends to permanent_items (stacks).

**`scripts/Items.gd`** — static item catalog (RefCounted, `class_name Items`)
- Pure data; all items defined as Dictionaries in `Items.catalog()`.
- Launch items:
  - `extra_turns` (40g, instant) — +5 starting moves next round
  - `cascade_bonus` (30g, permanent, stacks) — cascade depth multiplier
  - `score_burst` (15g, consumable) — +100 score in-round
  - `mult_circle`, `mult_square`, `mult_triangle`, `mult_diamond`, `mult_cross`, `mult_hexagon` (25g each, permanent, stacks) — +1× per copy for matches of that shape
- Helpers: `by_id(id)`, `random_selection(n)` (shuffles + picks unique), `shape_multiplier_id_for_type(tile_type)`.
- Add new items by appending to the `catalog()` list — no other code needs to change unless the effect is new.

**`scenes/Shop.tscn`** + **`scripts/Shop.gd`**
- Root: `Control` full-rect, dark-navy `Background` ColorRect.
- Header: `Title`, `Subtitle` ("Round N complete. Prepare for Round N+1."), `GoldLabel` top-right, `ItemsLabel` top-left (shows owned permanents + consumable counts).
- Three identical `Card1/2/3` Panels (280×420), each with NameLabel / TypeLabel / DescLabel / CostLabel / BuyButton.
- Footer: `RerollButton` (5g, all 3 slots replaced), `StatusLabel` (transient feedback like "Purchased: X" or "Not enough gold"), `NextRoundButton` ("Start Round N+1").
- `current_offers: Array` of item dicts — sold slots are set to `{}` so indices stay stable. Buy button disables when gold < cost or slot is sold.
- Buy callbacks use `.bind(i)` rather than lambdas to dodge GDScript 4 loop-capture gotchas.
- On "Start Next Round" → `RunData.advance_round()` → `change_scene_to_file("res://scenes/Main.tscn")`.

### Files Modified

**`scripts/Board.gd`**
- Added `BASE_SCORE_PER_TILE = 10` constant.
- Added `add_score(amount)` public method for Score Burst (emits `score_changed`).
- Rewrote `_resolve_cascade()` to track 0-based `cascade_depth` per swap.
- New `_score_matches(matches, cascade_depth)` applies shape multipliers per-tile and the cascade multiplier per-wave.
- New `_shape_multiplier(tile_type)` reads `RunData.count_permanent()` on the matching shape-boost id; returns `1 + count` (0 copies = 1×, 1 copy = 2×, etc.).
- New `_cascade_multiplier(cascade_depth)` → `1 + 0.5 × stacks × depth` for depth ≥ 1 (depth 0 never bonused — non-chaining swaps aren't penalized).

**`scripts/Main.gd`** — rewritten
- Pulls `target_score` and `starting_moves` from `RunData` at `_ready()`, then calls `RunData.consume_pending_bonus_moves()` so Extra Turns only applies once.
- Gold on win → `RunData.add_gold(leftover × 10)` instead of a local `gold` var.
- On round end the single `PrimaryButton` in the overlay switches text: **win → "Enter Shop"** (loads `Shop.tscn`), **loss → "Start New Run"** (resets RunData, reloads Main).
- `_refresh_items_label()` shows owned permanent items via `RunData.owned_permanents_summary()`.
- `ScoreBurstButton` visible only when player owns ≥1 Score Burst and the round is live.

**`scenes/Main.tscn`**
- Added `RoundLabel` (left panel top), `ItemsLabel` (right panel, auto-wrap), `ScoreBurstButton` (right panel bottom, hidden by default).
- Renamed `RestartButton` → `PrimaryButton` (repurposable text).
- Layout adjusted: Round (y=24), Score (y=68), Moves (y=116) on left; Gold (y=24), Items (y=72-520), Score Burst (y=620-680) on right.

**`project.godot`**
- Added `[autoload]` section with `RunData="*res://scripts/RunData.gd"`.

### How the Pieces Fit

```
App launch → Main.tscn (round 1, RunData defaults)
    ↓ player plays
    ↓ Board emits score_changed during cascades
    ↓ Main detects score >= target → _end_round(true)
    ↓ RunData.add_gold(leftover×10)
    ↓ "Enter Shop" pressed → change_scene_to_file(Shop.tscn)
Shop.tscn (3 random items from Items.catalog())
    ↓ Buy → RunData.apply_purchase(item) + RunData.spend_gold(cost)
    ↓ Reroll (5g) → Items.random_selection(3)
    ↓ "Start Round N+1" → RunData.advance_round() → Main.tscn
Main.tscn (round N+1, target = 500+200×(N), starting_moves = 20 + pending)
```

RunData persists across scene changes because it's an autoload (a Node attached to the scene tree root). On loss, `start_new_run()` wipes everything and reloads Main.

### Design Decisions

- **RunData as the single source of truth.** Main never holds local gold, items, or round state — always reads/writes RunData. This keeps the shop ↔ game transitions trivial.
- **Items as static data, not Resources.** Dictionaries in `Items.catalog()` are fast to add/edit. If/when we need per-item scene/icon files, migrating to `.tres` Resources is straightforward.
- **Instant category for Extra Turns.** Rather than storing Extra Turns as a consumable that auto-applies, the purchase directly bumps `RunData.pending_bonus_moves += 5`. No button, no state to track, applies exactly once.
- **Cascade bonus never scales the first match.** Depth 0 → 1× always. Players aren't punished for a single non-chaining swap; they're rewarded for setting up chains.
- **Shape multipliers stack additively (+1× per copy), not multiplicatively.** 3 copies of "Circle Boost" = 4×, not 8×. Keeps scaling sane; we can revisit if we want more explosive builds.
- **Shop offers 3 unique items, reroll replaces all 3.** Mirrors Balatro. Sold slots stay visible but show "Sold".
- **Cards hard-coded in Shop.tscn instead of instantiated from a subscene.** Simpler for Tommy to tweak layout in the Godot editor. The card-refs dictionary in `Shop.gd` makes the 3 cards iterable without code duplication.

### Tuning Knobs (Where to Change What)

| What | Where |
|---|---|
| Base target score + per-round bump | `RunData.BASE_TARGET_SCORE`, `TARGET_SCORE_PER_ROUND` |
| Starting moves | `RunData.STARTING_MOVES` |
| Gold per leftover move | `Main.GOLD_PER_LEFTOVER_MOVE` |
| Reroll cost | `Shop.REROLL_COST` |
| Items offered per shop visit | `Shop.NUM_OFFERS` |
| Item costs / descriptions / add new items | `Items.catalog()` |
| Cascade bonus formula | `Board._cascade_multiplier()` |
| Shape multiplier formula | `Board._shape_multiplier()` |
| Score Burst amount | hard-coded `100` in `Main._on_score_burst_pressed()` |

### Known Issues / Future Cleanup

- `.uid` files for `RunData.gd`, `Items.gd`, `Shop.gd`, and `Shop.tscn` don't exist yet — Godot will generate them automatically on next project open. No action needed, just expect a one-time dirty state in git.
- If a player wins on their very last move, leftover moves is counted as 1 (pre-decrement) when gold is awarded, because `move_made` fires *after* the cascade that ended the round. Minor — preserves existing behavior from before this session. Flag if we want to "fix" it later; arguably fine as-is.
- Shop has no keyboard navigation, no animations, no card hover feedback. Functional, not polished.
- Game Over (loss) immediately offers a new run. No high-score tracking, no "you reached round N" fanfare.
- The "Out of moves" loss case will never trigger mid-cascade — only after the final swap's cascade fully resolves. That's correct, just worth noting for future feature work.

### Testing Notes for Tommy

- Open the project in Godot, let it re-import (it'll generate .uid files). Then F5 to run.
- Quick sanity tests:
  1. Round 1 should show "Round 1", "Score: 0 / 500", "Moves: 20".
  2. Win → overlay shows "Round 1 cleared!" and "Enter Shop" button.
  3. Shop shows 3 different items, buy any affordable one, watch gold decrement and item appear in Items list.
  4. Reroll (needs 5g) → all 3 cards change.
  5. Start Round 2 → target should read "Score: 0 / 700", moves = 20 (or 25 if you bought Extra Turns).
  6. Buy `cascade_bonus`, create a chain → confirm second+ cascades score more than the first (compare vs. a non-chain match).
  7. Buy a shape multiplier (e.g. `mult_circle`) → match blue circles → score should be ~2× normal.
  8. Buy Score Burst → button appears on right panel → click → +100 score.
  9. Lose a round → overlay offers "Start New Run" → gold and items reset.

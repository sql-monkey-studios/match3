# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Tommy + Austin] April 30, 2026 — Ante system merge, blackout fix, joker slot crash fix

### Merged
- **PR #19** — Full ante system (Stream A + B): bosses, vouchers, HUD ante display, blackout mechanic, win screen, endless mode
- **PR #20** — Blackout boss: immediate bottom-row scoring. `_pop_blackout_bottom_row` now loops with gravity until the bottom row is fully clear before refill, so chains of settling blackout tiles score right away instead of waiting for the next cascade
- **PR #21** (Austin) — Fixed hard crash and missing UI for 6th+ joker slots unlocked via `extra_joker_slot` voucher. Both `Main.gd` and `Shop.gd` now dynamically create missing slots via `_ensure_joker_slot()`; game screen wraps extras to a second row, shop keeps a single centered row

### Ideas added
- **Negative Jokers** added to `FUTURE_IDEAS.md` — rare shop modifier that lets a joker skip the slot limit at increased cost (Balatro-inspired)

---

## [Tommy] April 30, 2026 — Ante system data layer (Stream A)

Laid the data foundation for the full Balatro-style ante system. Austin's Stream B (boss effects + HUD) hooks directly into these contracts.

### Architecture
- `RunData`: `current_boss_id`, `purchased_vouchers`, `bonus_joker_slots`; computed helpers `get_ante()`, `get_round_in_ante()`, `is_boss_round()`
- `advance_round()` now calls `_roll_boss()` whenever the next round is a boss round (round 3 of each ante); clears `current_boss_id` otherwise
- Score targets replaced with ante-based brackets (`ANTE_BASE_TARGETS`): round 1 ×0.8, round 2 ×1.0, boss round ×1.25; endless scaling via ×1.75/ante beyond ante 8
- Obstacle counts now scale with ante: color tiles +3/ante, cotton candy +1/ante, jelly +2/ante
- Win-at-ante-8 hook: `is_boss_round()` on round 24 will trigger — Main needs to check this (Austin's work)

### New Files
- `scripts/Bosses.gd`: static catalog — `gold_drain`, `tight_deadline`, `blackout`
- `scripts/Vouchers.gd`: static catalog — `extra_joker_slot`, `half_price_rerolls`, `raised_interest_cap`; `available()` helper filters already-purchased

### Shop changes
- Post-boss shop shows a `VoucherCard` (added to `Shop.tscn`) and repositions the 3 item cards to a 4-column layout
- Voucher is free, 1 per boss win, non-repeating across the run
- Reroll cost respects `half_price_rerolls` voucher
- Subtitle now shows "Ante X · Round Y/3"
- Joker slots header reflects `bonus_joker_slots` (extra_joker_slot voucher)

### Main
- Interest cap raised to 100g when `raised_interest_cap` voucher is active

---

## [Tommy] April 30, 2026 — Jelly win condition

New fourth win condition. Score N tiles that sit on jelly-covered cells to clear the jelly and win the round.

### Gameplay
- Jelly is a positional ground layer (`jelly_grid: Array` parallel to `grid`) — survives gravity/refill, not tied to tile identity
- 12 cells receive jelly at round start (`BASE_JELLY_COUNT`); each cell starts with 1 layer (`JELLY_LAYERS_DEFAULT`)
- A jelly layer is removed when a tile **on that cell** is scored in a match (vs. cotton candy which requires adjacency)
- Multi-layer support built in: deeper layers render darker in the overlay
- Win condition rolled as 25% each: score / collect_color / cotton_candy / jelly

### Technical
- `RunData`: `jelly_target`, `jelly_destroyed`, constants; 4-way `roll_win_condition()`; save/load
- `Board`: `jelly_grid` initialized in `_init_grid()`; `signal jelly_layer_destroyed`; `spawn_jelly_tiles()`; `_damage_jelly_at()` called after `_pop_matches` each wave
- `JellyLayer.gd`: new Node2D script added as a child of Board in `_ready()`, draws translucent blue rects over jelly cells via `_draw()`
- `Main.gd`: `_on_jelly_layer_destroyed()` handler; `_refresh_jelly_label()`; result overlay text branches; `spawn_jelly_tiles()` on fresh round
- `Main.tscn`: `JellyProgressLabel` RichTextLabel node (clone of cotton candy label)
- `Board.serialize/deserialize`: `jelly_grid` flattened to 1D int array and restored on load
- `DebugMenu`: "Force Win Condition" section with buttons for all 4 types

### Bug fix
- Progress label overlap: `_refresh_color_progress_label`, `_refresh_cotton_candy_label`, and `_refresh_jelly_label` each called `score_label.show()` unconditionally when their type wasn't active, causing the score label to bleed through on top of the progress label. Now each only shows `score_label` when `win_condition_type == "score"`.

---

## [Tommy] April 30, 2026 — Cotton candy win condition + animations

New third win condition type alongside Score and Collect Color. Destroy N cotton candy obstacle tiles to win the round.

### Gameplay
- Cotton candy tiles spawn randomly (8 per round, tunable) at round start; visually distinct soft pink with pulsing halo + rotating swirl animation
- Cannot be swapped by the player; clicking them as source or destination silently rejects the move
- Destroyed via adjacency: any cotton candy tile neighboring a cleared match cell is destroyed and refilled normally
- Adjacency destruction applies across all cascade waves, deduped per wave
- HUD shows "Candy X / Y" progress label (replaces score label in this mode)
- Win/lose overlays updated with candy progress text

### Technical
- `BoardMatcher._is_matchable()` helper — cotton candy tiles treated as obstacles, never appear in match groups, break adjacency runs
- `Board.spawn_cotton_candy_tiles()` public method — called at fresh round start (not on deserialized mid-round saves)
- `Board._destroy_adjacent_cotton_candy()` — N/S/E/W neighbor detection, pops destroyed tiles with animation, emits `cotton_candy_destroyed` signal
- `RunData.cotton_candy_target` and `cotton_candy_destroyed` state vars; both serialized/deserialized for save/continue
- `Tile._draw_cotton_candy()` animated: pulsing outer halo (2 Hz) + rotating swirl (1 rev per ~5s) for visibility

### Playtest Results
All 11 items verified: spawn count, swap rejection, match detection, adjacency destruction across cascades, win/lose triggers, HUD label, save/continue, animations all work as designed.

---

## [Austin] April 22, 2026 — New jokers: Stonks + Patience is Key

### Stonks (common, 30g, on_match)
Investment joker — starts with 0g sell value and gains +1g per match group, carrying over between rounds. Sell button shows the live accumulated value.

### Patience is Key (rare, 130g, passive)
Each unactivated super candy on the board adds +0.25× to the cascade multiplier when scoring. Rewards building up super candies before triggering them. Hovering the joker mid-round shows the live count and current bonus (e.g. "3 super candies → +0.75×"). In the shop, the static description is shown.

### Technical
- `RunData.get_joker_sell_price()` added for dynamic sell prices; used by `sell_joker_at()`, Main.gd, and Shop.gd.
- `Board.count_super_candies()` public helper scans the grid for idle super tiles.
- `Board.PATIENCE_MULT_PER_SUPER = 0.25` const; bonus applied in `_score_wave()` on top of the cascade multiplier.

---

## [Austin] April 22, 2026 — Debug menu

A full debug menu accessible from the Start Menu, Shop, and mid-game (beneath "Save & Quit to Menu"). Controlled by `RunData.DEBUG_MENU_ENABLED: bool` — set to `false` to hide all entry points for release builds.

### Features
- **Gold editor** — SpinBox to set gold to any value; applied immediately on Set or on any navigation action.
- **Round selector** — SpinBox to set round number; from mid-game, Set Round instantly restarts the round. From Start Menu/Shop, applied on Start Game/Go to Shop.
- **Joker picker** — full alphabetical list of all jokers with Add buttons (disabled when owned or slots full) and a Clear All button. Slot count shown in header.
- **Item picker** — full alphabetical list of all items with stackable Add buttons. Permanent and consumable items show a live `×N` count; instant items (Extra Turns, Banked Swap) fire immediately as normal.
- **Go to Shop** — jumps straight to the shop with current debug settings applied.
- **Restart Round / Start Game** — applies all spinbox values and starts a fresh round.
- **Close** — returns to whichever scene opened the menu (Main restores the live board state).

### Technical
- `scenes/DebugMenu.tscn` + `scripts/DebugMenu.gd` — UI built entirely in code. `static var caller` tracks the entry point ("main", "shop", "start_menu").
- `RunData.set_saved_round_state()` added so Main can snapshot the live board before navigating to the debug menu and restore it on Close.
- `RunData.DEBUG_MENU_ENABLED` const gates all button visibility across all three scenes.

---

## [Tommy] April 24, 2026 — Simplify Pass 2: Board.gd decomposition

Board.gd was a 1841-line god object. Pass 2 extracted two focused modules and tightened consumable state.

### New files
- **BoardMatcher.gd** (338 lines) — all match detection as pure static functions. `find_all_matches`, `classify_match_shapes`, `has_valid_move`, `shape_to_joker_category`. `include_squares` is now an explicit param (no internal RunData access). SHAPE_* constants live here.
- **BoardScorer.gd** (38 lines) — `shape_multiplier`, `cascade_multiplier`, `BASE_SCORE_PER_TILE`. Pure formulas; RunData is read but never written.

### Board.gd changes
- Removed all match detection (−253 lines): `_find_all_matches`, `_classify_match_shapes`, `_dsu_*`, helpers, `_has_valid_move`, `_swap_creates_match`, `_type_in_match`, `_type_in_square`. All callers updated to `BoardMatcher.*`.
- Removed `_shape_multiplier` and `_cascade_multiplier` — replaced with `BoardScorer.*` calls. `BASE_SCORE_PER_TILE` moved to BoardScorer; Main.gd updated.
- Consolidated 3 parallel armed-consumable bools (`_cherry_pick_armed`, `_super_cherry_pick_armed`, `_barrel_roll_armed`) into one `_armed_consumable: String`. Shared `_arm_consumable(kind)` helper eliminates the three duplicate arm methods. Public API (`is_cherry_pick_armed` etc.) unchanged.
- Net: Board.gd 1841 → 1442 lines (−399).

### Skipped
- JokerHooks.gd extraction: the on-match dispatch already centralizes 9 joker IDs in 2 helpers; extracting to a static module would force `board._trickle_counter` and `board._apply_magnet()` back-references — worse coupling, not better.

---

_Older entries archived in [`CHANGELOG_ARCHIVE.md`](CHANGELOG_ARCHIVE.md)._

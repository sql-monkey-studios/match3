# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Tommy] May 6, 2026 — RunData.moves_remaining + string discriminator constants

Two cleanup wins from the original review bundled into one PR.

### moves_remaining moved to RunData
- The `Main.moves_remaining` setter that mirrored to `RunData.current_moves_remaining` (added in the May 6 jokers PR) was the kind of code smell CLAUDE.md flags — Main owned the canonical state but Board needed it for Last Stand scoring, so we kept a mirror. Now `RunData.moves_remaining` is the single source of truth. Main reads/writes `RunData.moves_remaining` directly. `current_moves_remaining` is gone.
- Save/load unchanged — `moves_remaining` still lives in `round_state` (Main's `_save_mid_round` writes it; `_ready` restores it). RunData itself doesn't persist it across runs (per-round value).

### String discriminator constants
Three categories of stringly-typed discriminators became named constants. Typos now fail at parse time, and Find Usages on the constant tells you every consumer.

- **Win conditions** (`RunData.WIN_*`): `"score"`, `"collect_color"`, `"cotton_candy"`, `"jelly"`, `"defuse_bombs"`. Hit Main, Board, RunData, DebugMenu.
- **Boss IDs** (`Bosses.BOSS_*`): `"gold_drain"`, `"tight_deadline"`, `"blackout"`, `"bomb_tiles"`. Hit Main, BombDefuseZone, Bosses catalog.
- **Voucher IDs** (`Vouchers.VOUCHER_*`): `"extra_joker_slot"`, `"half_price_rerolls"`, `"raised_interest_cap"`. Hit Main, Shop, RunData, Vouchers catalog.

Catalogs themselves use the constants for `id` and `effect` fields, so adding a new boss/voucher means adding one constant and using it everywhere — no more remembering exactly which spelling was used in which spot.

### Skipped
Joker categories (`"on_match"`, `"shape_4"`, etc.) were also flagged but they're more pervasive and tangled with display/dispatch logic. Deferred to a future PR.

### Numbers
`+27` lines net (mostly the constant definitions themselves), zero behavior change.

---

## [Tommy] May 6, 2026 — JokerHud extraction (Tier C refactor)

The biggest leftover from the four-agent code review: ~250 lines of joker slot HUD + tooltip + sell logic existed in near-verbatim copies between Main and Shop. They were already drifting (Shop's tooltip never got the live Patience-is-Key / Last-Stand math that Main had) and adding any feature meant editing two places.

### What landed
- New `scripts/JokerHud.gd` (extends `RefCounted`). Each scene constructs one in `_ready` and passes it the slot row container, tooltip panel, and labels.
- `JokerHud` owns: slot rendering (read-through to `RunData.joker_slots`), hover tracking with the sticky-bridge zone, tooltip show/hide/positioning, and the Sell button click → `RunData.sell_joker_at` + caller callback.

### Per-scene differences live as constructor params
- **Layout:** `LAYOUT_GRID` (Main wraps every `JOKER_SLOT_LIMIT` columns) vs `LAYOUT_ROW_CENTERED` (Shop centers a single row).
- **Tooltip preference:** `PREFER_ABOVE` (Main) vs `PREFER_BELOW` (Shop). Both flip if the preferred side would clip the viewport.
- **Description suffix provider:** an optional `Callable(jid, joker)` returning extra description text. Main supplies the live Patience/Last-Stand math; Shop leaves it unset.
- **Sold callback:** an optional `Callable(refund, joker)` fired after a sale. Main updates the round's hint + gold labels; Shop refreshes the whole shop (so freed slots re-enable joker buy buttons).

### Round-over guard
Main toggles `_joker_hud.set_enabled(not round_over)` from `_process`. When disabled, `update_tooltip()` no-ops and the tooltip auto-hides.

### Numbers
- `Main.gd`: −219 lines
- `Shop.gd`: −197 lines
- New `JokerHud.gd`: +315 lines
- Net: −101 lines, but the bigger win is single source of truth — adding a future joker with live tooltip math is now one edit, not two.

---

## [Tommy] May 6, 2026 — Shared UI helpers + Sweet Glaze shop bug fix

Extracted small Main↔Shop UI duplicates into `GameUI` and `Jokers` static helpers. Net −52 lines, plus one visible-bug fix.

### Bug fixed
- **Shop's items label was wrong for any Sweet Glaze owner.** Main folds Sweet Glaze's +0.05× per copy into every shape multiplier line and shows all 6 candy types when owned; Shop just rendered "Sweet Glaze" as a flat text line and never folded the +0.05× anywhere. After unifying both label-builders through `GameUI.format_shape_multiplier_lines(counts, font_size)`, Shop now matches Main — same fold-in, same all-6-types display.

### Helpers extracted
- `GameUI.format_shape_multiplier_lines(counts, font_size)` — sorted-descending shape-multiplier BBCode lines with Sweet Glaze fold-in.
- `GameUI.apply_rarity_border(panel, rarity, border_width=2)` — duplicates the panel's stylebox and stamps a rarity-colored border. Falls back to a freshly-built StyleBoxFlat if the inherited stylebox isn't one (Main previously silently no-oped in that case; now it draws correctly).
- `GameUI.paint_negative_border(panel)` — magenta override for negative-modifier jokers; replaces byte-identical helpers in Main and Shop.
- `GameUI.rarity_hex(rarity)` — hex form of `rarity_color()` for inline BBCode; replaces `Shop._rarity_hex`.
- `GameUI.NEGATIVE_HEX` — single source for `#c87df0`, was hardcoded in 3 places.
- `Jokers.slot_tint(category)` — pastel tint per joker category; replaces byte-identical `_joker_slot_tint` in Main and Shop.

### Visual consistency tweak
- Shop's joker SLOTS (the small 60px panels in the HUD strip) used to get a 3px rarity border because Shop reused `_apply_card_border` for both shop cards AND slots. They now use the default 2px slot border, matching Main. Shop CARDS still use 3px (passed explicitly).

### Notes
- `format_shape_multiplier_lines` benefits doubly from PR #27's catalog memoization: it iterates `counts.keys()` calling `Items.by_id`, which is now O(1).

---

## [Tommy] May 6, 2026 — Catalog memoization (Tier B perf)

Static catalogs (`Items.gd`, `Jokers.gd`, `Bosses.gd`, `Vouchers.gd`) used to rebuild their full dict array every `catalog()` / `by_id()` call. `BoardScorer.shape_multiplier()` hit `Items.shape_multiplier_id_for_type()` once per scored tile per cascade wave — and Joker dispatch hit `Jokers.by_id()` repeatedly per match group per wave. So a deep cascade with a few jokers triggered hundreds of catalog rebuilds.

### Changes
- Added `static var _cached_catalog` + `static var _cached_by_id` to all four catalog scripts. Lazy-initialized on first call. Subsequent calls return the cached array / dict by reference. `by_id()` is now an O(1) hashmap lookup.
- Documented the contract: **catalog returns are SHARED REFERENCES — DO NOT MUTATE**. Callers that need to mutate (sort, append, set fields) must call `.duplicate(true)` themselves.
- Fixed the three pre-existing mutators that would have corrupted the cache:
  - `Shop._combined_pool()` was `pool = Items.catalog()` then `pool.append(...)` — appended to cache. Now builds a fresh array of dict duplicates.
  - `Shop._offer_from_id()` returned cached dict directly; downstream `_apply_negative_modifier()` mutates it. Now returns `.duplicate(true)`.
  - `DebugMenu` sort sites `var x = Items.catalog(); x.sort_custom(...)` — sort was in-place on cache. Now `.duplicate()` first.
- Catalog-build code moved into private `_build_catalog()` helpers so `catalog()` itself stays small and obvious.

### Why this matters
Hot-path savings scale with cascade depth × joker count. On a deep cascade with 5 jokers and 4 waves, this avoids ~100 full-array rebuilds per swap. Behavior is unchanged — catalogs are immutable static data.

---

## [Tommy] May 6, 2026 — Critical bug fixes from full-game review

Ran a four-agent code review (reuse / quality / efficiency / architecture) over the entire game and shipped Tier-A fixes. All four are real gameplay bugs the agents caught.

### Bugs fixed
- **Fresh-entry save now happens AFTER side-effects** (`Main.gd:_ready`). The previous order — `save_game()` → spawn bombs / apply banked swaps / spawn cotton candy / spawn jelly — meant a quit-before-first-move reload would re-run every spawn from scratch. Banked swaps doubled, bombs respawned in fresh positions, jelly/cotton-candy layout re-rolled. Now the fresh-entry path applies all side-effects, then snapshots the round via `_save_mid_round()`. Quit-reload sees a populated `round_state` and goes through the mid-round branch.
- **Bomb-bottom-defuse matchless commit honors banked swap + resets streak** (`Board.gd:_try_swap`). The path that lets you push a bomb to the bottom row matchlessly was emitting `move_made` raw — ignoring an armed banked swap and not breaking the streak. Now: streak resets (consistent with Reckless and revert paths) and a banked swap, if armed, absorbs the cost (`move_refunded(+1)` BEFORE `move_made`, per the CLAUDE.md ordering rule).
- **Last Stand off-by-one mid-cascade** (`Board.gd:_score_wave`). `RunData.current_moves_remaining` isn't decremented until after `move_made`, so during the cascade triggered by a swap, Last Stand was reading the pre-swap count and over-paying by one tier. Added `_swap_in_progress` flag set around `_resolve_cascade()` in the success branch; Last Stand subtracts 1 when set. Consumable cascades (Cherry Pick / Barrel Roll) leave the flag false, so they read `current_moves_remaining` as-is — they don't consume a swap.
- **DebugMenu clear handlers no longer leak `bonus_joker_slots`** (`DebugMenu.gd`, `RunData.gd`). "Clear All Jokers" wasn't decrementing for negative jokers, and "Clear All Vouchers" was zeroing `bonus_joker_slots` outright — silently stripping a negative joker of its slot. Added `RunData.recompute_bonus_joker_slots()` which derives the count from `purchased_vouchers` and `joker_modifiers`. Both clear handlers now call it.

### Deferred
The review surfaced larger refactor opportunities (~250 lines of joker-HUD/tooltip duplication between Main and Shop; catalog-rebuild memoization for `Items.catalog()` / `Jokers.catalog()`; stringly-typed discriminators across categories/win-conditions/boss IDs; `Tile._process` per-frame `queue_redraw`). Tracked as Tier B/C — separate branches when we get to them.

---

## [Tommy] May 6, 2026 — Four new jokers + Negative modifier system

Filled out the joker catalog with three quick wins from the FUTURE_IDEAS backlog plus two brand-new movement jokers, and shipped the Negative-modifier system Balatro-style.

### New jokers
- **Last Stand** (passive, uncommon, 110g) — adds +0.10× to the cascade multiplier per swap remaining below 5 (max +0.50× at 0). Reads `RunData.current_moves_remaining`; respects Mult Lock freeze.
- **Dual Match** (on_match, rare, 120g) — when a single swap directly creates 2+ separate match groups (cascade_depth==0), grants +250 base chips and refunds 1 swap.
- **Diagonal Hop** (passive, rare, 140g) — unlocks 1-step diagonal swaps. Matchless diagonals revert as normal unless Reckless is owned.
- **Long Reach** (passive, rare, 140g) — unlocks 2-step straight-line swaps (horizontal or vertical). Synergizes with Diagonal Hop: owning both also unlocks 2-step diagonal swaps. Reckless still works the same way.

### Negative joker modifier
- 8% offer-time roll on any joker in the shop; 2× cost (and 2× sell price). Magenta NEGATIVE badge on shop card + ★-prefix and magenta border in slot HUD.
- **Pattern (matches Balatro):** purchasing bumps `RunData.bonus_joker_slots += 1`, so the slot count check passes naturally and the slot row grows. Selling decrements (clamped at 0). All the existing slot-limit math just works — no special-case branches needed once the slot-grant pattern was right.
- Persisted: `joker_modifiers` dict in main save, `offer_modifiers` array in shop_state so a saved/reloaded shop preserves which cards rolled negative.

### UI polish
- Joker slot `NameLabel` font now dynamically picks 10/9/8pt based on longest single word in the joker name, so "Barnstormer" no longer bleeds into the rarity border. Helper lives in `Jokers.slot_font_size_for(name)`; both Main and Shop slot renderers call it.

### Workflow
- Added Step 5 "Check for synergies (mandatory)" to `.claude/commands/new-feature.md` and a one-liner to CLAUDE.md. Going forward Claude scans the catalog for plausible interactions before reporting a new joker/item done. Triggered by Tommy noticing the Diagonal Hop / Long Reach combo himself instead of Claude proposing it.

### Technical
- `RunData.current_moves_remaining` mirrors `Main.moves_remaining` via a property setter so Board can read it during scoring.
- `Board._is_legal_swap_distance(delta)` centralizes swap legality; replaces the inline adjacency check.

---

## [Austin] May 5, 2026 — Minefield boss

New `bomb_tiles` boss ("Minefield") added as a fourth boss type.

### Mechanic
- Bombs spawn in the top 4 rows with a 10-move countdown timer; 3 bombs at round start, 2 more every 4 swaps
- Bombs fall with gravity and are fully swappable — player can actively push them toward the bottom row
- Getting a bomb to the bottom row defuses it (win condition); timer hitting 0 detonates — destroys a 3×3 area with no score awarded and costs 3 swaps
- If the field ever empties of bombs between spawns, a new one drops immediately
- Win condition: **Defuse Bombs** — boss-only, never rolls in normal rounds; target scales with ante (3 + 2×(ante-1))

### Technical
- `BombDefuseZone.gd` — new Node2D child of Board; draws a pulsing green strip + downward arrows on the bottom row during Minefield rounds
- Bomb tiles render with a countdown number; urgency pulse kicks in at timer ≤ 2
- Direct swap to bottom row defuses without needing a match (uses one swap)
- Full `serialize`/`deserialize` support — timer and position survive debug menu round-trips and save/load
- DebugMenu "Defuse Bombs" force win condition button for testing
- Fixed: defused tile gap now correctly triggers a gravity pass before refill (same fix as blackout)

---

## [Tommy] May 1, 2026 — /wrapup slash command

New `/wrapup` slash command added to `.claude/commands/wrapup.md` — available to both of us automatically (no setup needed after pulling).

Run `/wrapup` at the end of any session to:
- Check for uncommitted changes and clean up merged branches (local + remote)
- Verify CHANGELOG.md has a session entry, archive old entries if the file gets too long
- Cross-reference FUTURE_IDEAS.md against the codebase to find implemented ideas to remove
- Spot-check CLAUDE.md for stale architecture notes
- Output a clean summary report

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

_Older entries archived in [`CHANGELOG_ARCHIVE.md`](CHANGELOG_ARCHIVE.md)._

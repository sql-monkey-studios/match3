# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Austin] May 15, 2026 — Balance pass proposal (doc-only)

Doc-only session preparing for an upcoming balance pass. Tommy will write his own in parallel; we'll compare and merge tomorrow.

- Added `BALANCE_PASS_AUSTIN.md` — opinionated proposed changes to every item, joker, consumable, voucher, boss, and win condition.
- **Pass 1** (price/value table): macro changes — STARTING_MOVES 20→16, cascade-mult cap, endless ramp 1.75×→1.6×, negative chance 8%→12%. Per-entry dollar/value tweaks.
- **Pass 2** (deep dive): code-level traces with EV math. Documented 12 bugs and code-level oddities — polished Magpie quadruples, polished Sniper no-ops, Grizzled cap leaks past pow(), First Strike stacks multiplicatively per copy, Score Mirror compounds across activations, Trickle counter resets per round (description implies rolling), Quick Hands consumed by Sticky/Mulligan free swaps, Connoisseur per-copy stacking exceeds documented cap, Lone Wolf at full loadout = 0 baseline, Big Pop credits cascade-of-consumable but not initial blast.
- Five named exploit chains worked out with full math: "Stash + Polish + Lock" (cascade mult ceiling), "Free Lookahead Wormhole" (infinite swaps), "Greed Spiral" (runaway gold), "First Strike Nuke" (one-wave wins), "Reckless Long-Distance Fishing" (matchless economy).
- Complete tunable-constants reference table — every numerical knob with file:line and proposed-change tags.
- Merged via PR [#53](https://github.com/tkneeland/match3/pull/53). No code changes.

---

## [Tommy] May 14, 2026 — Hide Quit button on web

Tiny polish pass on the start menu for the browser build.

- `scripts/StartMenu.gd` — wrapped the Quit button (and its leading `HSeparator`) in `if not OS.has_feature("web")`. On web the player closes the tab; `get_tree().quit()` is a no-op in browsers anyway.
- The in-game `Save & Quit to Menu` and shop `Quit to Menu` buttons are unchanged — they return to the start menu, which is still useful on web.

---

## [Tommy] May 14, 2026 — Web export + candy icon refactor

Got the game running in browsers as a step toward public playtest on itch.io. CI/CD auto-deploys every push to main.

### Web export
- Added single-threaded Web export preset in `export_presets.cfg` (outputs to `build/web/`). Single-threaded chosen over threaded for broader hosting/device compatibility — perf cost is negligible for a match3.
- Installed Godot 4.6.2 web export templates locally.
- GitHub Actions workflow at `.github/workflows/deploy-web.yml` runs on push to main, exports headless via `barichello/godot-ci:4.6.2`, pushes to itch.io via Butler. Requires `BUTLER_API_KEY` repo secret.
- Added `/build/` to `.gitignore`.

### Candy icon refactor
- First web-build test showed candy shape glyphs (●■▲◆✚⬢) rendering as tofu boxes — Godot's bundled web font doesn't include Unicode geometric shapes (U+25A0–U+25FF).
- Replaced Unicode symbols with SVG image files at `assets/icons/candies/` (circle, square, triangle, diamond, cross, hexagon).
- New helpers in `GameUI.gd`: `shape_icon_path(tile_type)`, `shape_icon_bbcode(tile_type, size)`, `shape_name(tile_type)`.
- Updated 7 call sites across Shop.gd, Main.gd, RoundIntro.gd, GameUI.gd. RichTextLabel sites use `[img=N]` BBCode; the one plain Label (round-result overlay) uses `shape_name` for plain text.
- Foundation for replacing all art with image assets later.

### Lessons learned
- A win-condition bug appeared mid-test where alt picks always defaulted to Score; resolved after rebuild — most likely a browser cache issue.
- Unicode glyphs that work on native (macOS supplies system font fallbacks) silently fail on web. Use images for anything non-ASCII that needs visual identity.

---

## [Austin] May 14, 2026 — FUTURE_IDEAS brainstorm

Documentation-only session. Pulled Tommy's two May 14 packs (items + win conditions), then added four ideas to `FUTURE_IDEAS.md`.

- **Pre-loaded Super** (item idea, Power-ups section) — Permanent item that places a specific super candy on the board at the start of each round. One item variant per match type (4-in-a-row, 5-in-a-row, T-shape, 2×2 square); multiple copies place multiple starting supers. Synergies: Patience is Key, Mult Lock, Echo, Sniper.
- **Candy Crush joker** (legendary, ~$200, Jokers section) — Swapping any candy adjacent to a super activates it; costs 1 swap, NOT treated as matchless (no Reckless penalty, no Buffer trigger). Adjacent tile returns to its cell. Implementation hook at the TOP of `_try_swap`'s matchless branch. Dream combo: Sniper chain.
- **Design Philosophy section** — Two notes: (1) Jokers = gameplay-changing / rule-bending (limited slots, build-defining), items = incremental upgrades (stackable stat boosts). (2) Consider reducing base swap count and letting Loose Pockets serve as the swap-budget tool — creates meaningful shop decisions between scoring jokers and survival.
- **Drag-to-Swap input mode** (Systems section) — Settings toggle: hold-drag-release swap as alternative to click→click. Overlay highlights candidate target cell while dragging. Consumable armed-click flows (`_armed_consumable != ""`) are exempt from drag mode.

---

## [Tommy] May 14, 2026 — Items pack: 19 items

Shipped Tommy's items content pack on `feature/items-pack-tommy`. All 19 items from the May 14 brainstorm implemented across Items.gd, RunData.gd, BoardScorer.gd, Board.gd, Main.gd, Main.tscn, and a new ColorSenseOverlay.gd.

### Score / multiplier items (4)
- **Sugar Rush** (consumable, $22) — Grants 3 charges on purchase. Each charge gives +50% score on the next successful swap, auto-consuming one charge per match. Charges persist across rounds.
- **First Strike** (permanent, uncommon, $55) — First match of every round scores 2×. Round-scoped `RunData.first_strike_used` flag prevents double-fire; cleared at fresh round start.
- **Sweet Spot** (permanent, uncommon, $70) — Tiles in the inner 4×4 of the board (cols/rows 2–5) get +25% per copy, applied per-tile in `_score_wave`. New `BoardScorer.sweet_spot_mult(cell)` static helper. Works in all scoring paths (cascade, Cherry Pick, Detonator, etc.).
- **Compound Sweetness** (permanent, uncommon, $80) — Each successive wave within the same swap cascade gets +5% × copies per wave index. Added as 3rd param to `BoardScorer.cascade_multiplier(depth, lock, wave_index=0)` — backward-compatible default keeps all existing callers untouched.

### Board manipulation (4 consumables)
- **Sticky Candy** (consumable, $22) — Next swap has no match requirement. Fires FIRST in the matchless branch (before Match Mulligan, before Reckless) to properly short-circuit. `RunData.sticky_candy_armed` flag.
- **Swap Anywhere** (consumable, $45) — Two-click flow: click any cell, then any other non-adjacent cell to swap them. Resulting swap must produce a match (standard rules apply). Armed-click state in Board.
- **Sugar Crusher** (consumable, $28) — Destroy a full row or column. Player picks via row/col picker; scores all destroyed non-bomb non-CC tiles without activating supers. Uses two-array iteration pattern to avoid mutation-during-traversal.
- **Cotton Spinner** (consumable, $22) — Spawns 3 cotton candies at random non-bomb, non-CC, non-wildcard cells. Bumps cotton-candy win target when `WIN_COTTON_CANDY` is active.

### Economy item (1 permanent)
- **Cash Cascade** (permanent, uncommon, $75) — End-of-round +1g per cascade depth ≥ 2 reached during the round, scaled by `gold_gain_multiplier()`. Tracked by `RunData.max_cascade_depth_this_round` (updated in `_resolve_cascade` after each `cascade_depth += 1`). Paid out in `Main._end_round(true)`.

### Joker meta (2)
- **Joker Wax** (consumable, $25) — Arms a specific on_match joker (selected via inline picker) to fire twice on the next match only. Uses `RunData.wax_joker_id` flag + `_dispatch_joker_wax_effects()` helper. Joker Polish picker only shows polishable jokers, so Joker Wax uses a custom `_show_joker_wax_picker()` that pre-filters to on_match jokers.
- **Apprentice** (permanent, rare, $130) — Once per round, the leftmost joker's on_match effect fires twice on the first match. Round-scoped `RunData.apprentice_used` flag.

### Info / visibility (1 consumable)
- **Color Sense** (consumable, $15) — Highlights every available match on the board. New `ColorSenseOverlay.gd` (child Node2D of Board, same pattern as BombDefuseZone) with pulsing yellow fill+border. Highlight cleared on the next successful swap.

### Risk / cursed permanents (2)
- **Spice Up** (permanent, uncommon, $40) — +25% flat score multiplier per copy, −1 max swap per round. `RunData.spice_up_mult()` applied in `_score_wave`. Swap penalty baked into `get_starting_moves()`.
- **Greed Token** (permanent, $0 buy-in) — +25% gold from all gold-paying sources, −2 max swaps per round per copy. `RunData.gold_gain_multiplier()` applied at all 6 gold-award sites in Board.gd. Swap penalty baked into `get_starting_moves()`.

### Boss-specific counters (3 consumables)
- **Antidote** (consumable, $35) — Destroys all cotton candy on the board. Does NOT count toward cotton-candy win goal. Cascades after clearing.
- **Blackout Buster** (consumable, $30) — Converts every blackout-color tile to a random non-blackout color, then runs a cascade.
- **Gravity Wedge** (consumable, $25) — Next cascade resolves with gravity direction flipped. One-shot counter to Gravity Shift boss. `RunData.gravity_wedge_armed` checked at start of `_resolve_cascade`; clears after the first cascade.

### Win-condition assists (2)
- **Jelly Solvent** (consumable, $30) — Removes 1 jelly layer from every jellied cell. Massive value vs. Layered Jelly boss (3 layers per cell).
- **Echo** (permanent, rare, $140) — First super-candy activation each round triggers twice. Round-scoped `RunData.echo_used` flag. Joker Polish on a super-creating joker + Echo = 4 dispatches total (Polish doubles inside `_activate_super_candy`; Echo doubles on the outside).

### Architecture
- **`RunData` state vars** (8 new): `sugar_rush_charges`, `first_strike_used`, `echo_used`, `apprentice_used`, `wax_joker_id`, `gravity_wedge_armed`, `sticky_candy_armed`, `max_cascade_depth_this_round`. All wired into `start_new_run()`, `save_game()`, and `load_game()`.
- **`RunData.gold_gain_multiplier()`** — new helper; returns `pow(1.25, copies)`. Applied at all 6 gold-award sites: gold_vein, gold_cube, interest_spike, magpie, jackpot, penny.
- **`RunData.spice_up_mult()`** — returns `1 + 0.25 × copies`. Applied as a flat multiplier in `_score_wave`.
- **`BoardScorer.sweet_spot_mult(cell)`** — new static. Returns `1 + 0.25 × copies` when cell is in the inner 4×4; `1.0` otherwise.
- **`BoardScorer.cascade_multiplier` signature** extended with optional `compound_sweetness_wave_index: int = 0`. Default keeps all existing callers untouched.
- **`RunData.get_starting_moves()`** now subtracts `count_permanent("spice_up") + count_permanent("greed_token") * 2` from the base.
- **`ColorSenseOverlay.gd`** — new file, same Node2D + `_draw()` + `queue_redraw()` pattern as BombDefuseZone. `highlighted_cells: Dictionary` set by Board; pulsing yellow fill + border per cell.
- **Board signals** (11 new): `sugar_rush_used`, `sticky_candy_used`, `swap_anywhere_used`, `sugar_crusher_used`, `joker_wax_used`, `color_sense_used`, `antidote_used`, `blackout_buster_used`, `gravity_wedge_used`, `jelly_solvent_used`, `cotton_spinner_used`.
- **Main.tscn** — 11 new Button nodes added to `UI/ConsumableButtons` VBoxContainer.

### Synergies / interactions
- **Compound Sweetness + Cascade Bonus + Cascade Boost voucher + Mult Lock** — All 4 cascade amplifiers stack. Flag for balance tuning at high investment.
- **Echo + Joker Polish on a super-creating joker** — 4 dispatches total. Polish doubles inside `_activate_super_candy`; Echo doubles on the outside. Intentional but watch for scoring spikes.
- **Echo + Sniper** — First super fires twice AND chains to a nearby super. Biggest power-spike combo in the pack; leave for balance tuning.
- **Apprentice + Joker Polish on the leftmost joker** — Double-fire on a doubled joker on the first match. Both round-scoped so bounded; acceptable.
- **Spice Up + Greed Token together** — Score boost + gold boost at the cost of 3 swaps/round. Intentional tension; each copy tightens the swap budget.
- **Cash Cascade + Cascade Bonus** — Double-dip on cascade builds (score AND gold). Intentional engine-building synergy.
- **Greed Token + Easy Money** — Easy Money gives +1g per dispatch; Greed Token multiplies ALL gold sources. Combined payout at 1 copy each: `(1+1) × 1.25 = 2.5g` per gold-paying joker trigger.
- **Sugar Rush + Mult Lock** — Sugar Rush's +50% applies in `_score_wave` before the cascade multiplier; Mult Lock freezes the wave multiplier. Combined burst on the setup wave.
- **Sticky Candy + free positioning** — Bypasses all matchless logic (Reckless, Match Mulligan, Buffer). Fires first in the matchless branch.
- **Cotton Spinner + Cotton Candy win condition** — Spawning 3 CC tiles bumps the `WIN_COTTON_CANDY` target. Risky if board is flooded; cheap CC credit if starved.

---

## [Tommy] May 14, 2026 — Win conditions pack: 6 new alts

### Conditions shipped
- **Cascade Chain** — triggers on cascade follow-on waves (`cascade_depth > 0`). Base 10, +3/ante. Consumable cascades count. Texture conflict with Drought boss (allowed, not excluded).
- **Super Activation** — single chokepoint in `_activate_super_candy`. Base 4, +1/ante. Joker Polish on a super-creating joker doubles the rate. Universally compatible.
- **Long Match** — counts match groups with ≥4 cells per wave. Square 2×2 counts (size 4). Base 4, +1/ante. Blackout makes the blackout-color hard but doesn't block.
- **Rainbow** — tracks `rainbow_color_counts[0..5]` per wave. Win requires all 6 candy types ≥ K (K = base 3, +1/ante). **Hard-excluded from roll_alt_offer and boss-round pool when BOSS_BLACKOUT or BOSS_MULTI_DEBUFF active.** 6-color BBCode tally widget in HUD.
- **Wave Score** — best single-wave `_score_wave` result this round. Target = ANTE_BASE_TARGETS × 0.25 (no round-in-ante multiplier). Texture conflict with Drought boss (allowed). Perfect synergy with Mult Lock + Cascade Bonus.
- **Big Pop** — max `pop_cells.size()` across all `_resolve_cascade` waves this round. Base 10, +2/ante. Counts score_cells + void_destroys. Cherry Pick / Barrel Roll / consumable-only paths NOT counted (they have their own `_refill` paths). Synergizes with Demolisher, Color Bomb, Void super.

### Architecture / implementation
- All 6 conditions follow the standard plumbing: `WIN_*` constant + `compute_target_for` case + `apply_win_condition` reset + `roll_alt_offer` pool entry + `advance_round` picks tracking + `save_game/load_game` persist/backfill.
- `roll_alt_offer` expanded from 3 to 9 alts. Pool now large enough that `ante_alt_offers_used` prevents repeats within a 2-round ante without exhausting the pool.
- Branching Path voucher Branching Path pool also updated to 9-alt pool with same Blackout exclusion.
- Boss-round random roll pool expanded to all 10 types (9 alts + Score), minus Rainbow on Blackout/Multi-Debuff.
- `is_rainbow_complete()` helper in RunData — checks all 6 color entries ≥ target.
- `bump_cascade_events / bump_supers_activated / bump_long_matches / bump_rainbow_color / update_best_wave_score / update_best_pop_size` — 6 new RunData helpers called directly from Board.
- Win detection for all 6 new conditions hooked into `Main._on_score_changed` (fires after every wave) — no new signals needed.
- 6 new RichTextLabel HUD nodes added to Main.tscn (same position as other alt progress labels — mutually exclusive show/hide).

### Design calls documented
- A 5-in-a-row that creates a super counts BOTH as a Long Match (size 5 ≥ 4) AND a Super Activation when activated — different conditions, both fire independently.
- Cotton Spinner spawns cotton candy tiles (no pop); Antidote clears CC tiles via direct pop, NOT `_pop_matches`; neither affects Big Pop counts.
- Cherry Pick / Barrel Roll / Chromatic Bomb do NOT count for Big Pop or Long Match (consumable cascades, not match groups). They DO count for Cascade Chain (each calls `_resolve_cascade` which can generate cascade events).

### Synergies noted
- Cascade Chain: Cascade Bonus, Cascade Boost, Mult Lock, Connoisseur, Reckless, Free Lookahead.
- Super Activation: every super-creating joker, Sniper, Magpie, Free Lookahead, Joker Polish.
- Long Match: shape multiplier jokers, Long Reach, Diagonal Hop, Patience is Key, Stonks.
- Rainbow: Connoisseur (perfect — unique colors feed cascade mult AND count here), Color Convert. Anti-synergy: Color Hoarder, Color Bomb, Chromatic Bomb.
- Wave Score: Mult Lock, Cascade Bonus, Cascade Boost, Joker Polish on multiplier joker.
- Big Pop: Demolisher, Color Bomb, Area Bomb, Full Cross, Void, Sniper, Magpie.

---

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

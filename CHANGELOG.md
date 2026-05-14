# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Tommy] May 14, 2026 — Voucher pack (12 of 13 implemented)

Shipped the bulk of Tommy's voucher pack from yesterday's parallel implementation plan. 12 of 13 vouchers on `feature/voucher-pack-tommy`; Skip Insurance cut from the PR (needs a survivable-loss path that doesn't exist yet — will revisit once Austin's Saving Grace lands).

### The vouchers (12)
- **Stable Rerolls** ($150) — Reroll cost stops escalating; stays at base 5g per reroll for the run.
- **Rare Magnet** ($175) — Doubles the shop weight of rare jokers/items before each roll.
- **Negative Mirror** ($125) — Doubles `NEGATIVE_OFFER_CHANCE` (8% → 16%).
- **Generous Pension** ($150) — End-of-round leftover swaps pay 12g each (vs vanilla 10g).
- **Pawn Shop** ($150) — Sell refunds 75% of cost instead of 50%, **including negative jokers** (1.5× catalog cost instead of 1× catalog vanilla).
- **Branching Path** ($125) — RoundIntro shows 3 cards instead of 2. Draws 2 distinct alts from the full pool every round (ignores `ante_alt_offers_used` history so Round 2 always shows 2 different types).
- **Steady Hand** ($175) — `effective_picks = 0` in `compute_target_for`; difficulty no longer scales with repeated picks.
- **Modest Goals** ($200) — Final win-condition target multiplied by 0.9 after all other scaling.
- **Cascade Boost** ($150) — Implicit +1 Cascade Bonus stack via `effective_cascade_bonus_stacks()`.
- **Shape Library** ($125) — Halves cost of `shape_multiplier` and `spawn_tilt` items at roll time.
- **Lucky Spawn** ($100) — OR'd into the shiny spawn check so tiles can spawn shiny without Shiny Candy ownership (no double-roll if you own both).
- **Ante Stipend** ($125) — Grants one random common item at the start of each new ante.

### Architecture
- All 12 catalog entries appended to `Vouchers.catalog()`. Constants were pre-staged on `main` yesterday.
- 5 of the 7 pre-staged `effective_*` helpers in `RunData` filled in: `effective_leftover_swap_gold`, `effective_sell_refund_pct`, `effective_negative_chance`, `effective_cascade_bonus_stacks`, `effective_reroll_cost` (Tommy half — Free Reroll stub remains for Austin).
- `Shop._roll_offers` mutates duplicate pool entries (Rare Magnet weight, Shape Library cost). `_combined_pool()` already deep-duplicates so the catalog stays clean.
- `RunData.get_joker_sell_price` rewritten — reads catalog `cost` directly, computes `cost × NEGATIVE_COST_MULT (if negative) × effective_sell_refund_pct()`. Pawn Shop now boosts negatives too (matches literal "75% on all jokers" spec).
- `RoundIntro.gd` extended to support 3-card layout: duplicates the AltCard Panel at runtime, repositions cards at 90/490/890 px. Branching Path draws fresh from full pool each round (doesn't read/write `ante_alt_offers_used`).

### Skip Insurance cut
Spec was "refund 50% of last shop's spend on round loss." But losing a round in this game ends the run via `delete_save()` — there's no continue path for the refund to land at the next shop. All Skip Insurance infrastructure (gold tracking, refund grant in `Shop._ready`, state vars) was removed from this PR. The voucher idea remains in `FUTURE_IDEAS.md` flagged for a future revival once a survivable-loss path exists (e.g. Saving Grace).

### Design choices made this session
- **Branching Path Round 2 with empty alt pool** → BP ignores `ante_alt_offers_used` entirely (draws fresh per round). Trades cross-round non-repeat for guaranteed within-round distinctness.
- **Pawn Shop × negative jokers** → apply the 0.75 boost (negatives now sell for 1.5× catalog cost). Matches the literal spec; previous implementation skipped negatives unnecessarily.
- **Skip Insurance** → cut entirely from this PR.

### Synergies
- **Cascade Boost × Mult Lock** — Boost raises the cascading baseline that Lock snapshots. Powerful.
- **Steady Hand × Branching Path** — Pick the best alt every round with no difficulty penalty. Strong variety enabler.
- **Steady Hand × Modest Goals** — Stack cleanly: always play at 0.9× of base ante target regardless of repeats.
- **Generous Pension × Reckless** — More banked swaps = more 12g end-of-round payout.
- **Rare Magnet × Negative Mirror** — Orthogonal effects, both boost shop variety.
- **Lucky Spawn + Shiny Candy** — OR'd so the chance fires if either is present (no double-rolling).
- **Pawn Shop × Stonks** — Stonks correctly excluded via its own `stonks_value` path.

### Process notes
- Implementation done by a single background Sonnet agent (not 13 parallel agents — they'd have stomped each other on shared files). Two cron-scheduled resume fallbacks were set in case of usage-window stalls but weren't needed.
- Skip-playtest mode initially, then bundled three runtime bug fixes (below) after the user caught them during a real playthrough.

### Bug fixes bundled in this PR (caught during post-implementation playtest)
- **`BoardMatcher._scan_line_runs` regression from the May 13 Wildcard PR (#39)** — the new wildcard-aware loop dropped the OLD code's `_is_matchable(grid[run_start])` guard AND the OLD code's `grid[x].type != grid[run_start].type` comparison. Effect: any tile at `run_start` whose color or matchability didn't match the rest of the run was silently swept into the emitted match group. Two specific symptoms:
  - Unmatchable tile (cotton candy / bomb / blackout-color) at line start, or left at `run_start` after a previous match ended on it, would be popped as part of the next match. This produced the "cotton candy not counting" complaint (CC popped via match path instead of `_destroy_adjacent_cotton_candy`, so the signal never fired).
  - Non-wildcard tile of a *different color* at run_start (e.g. `[B, R, R, R]`) would emit cells `[0,1,2,3]` as a "red match" because `run_color` was set from the first non-wildcard scanned at index `i`, never compared against the B at run_start.
  - Fix is in two parts: (a) added an `rs_matchable` check that force-ends a run whose run_start is unmatchable and gates emission on `rs_matchable`; (b) when run_start is itself a non-wildcard matchable tile, anchor `run_color` from it (the OLD matcher's invariant). Together these restore the property that every cell in an emitted run shares run_start's color, with wildcards allowed to extend without anchoring.
- **Cotton candy destroyed by super effects didn't count toward the win condition** — Color Bomb, Color Sweep, Area Bomb / Demolisher, Row/Column Clearer, and Void all add tiles to `wave.extra_destroys` / `wave.void_destroys` without checking `is_cotton_candy`. Those CCs went into `pop_cells`, got popped silently, and were never credited. Fix: count cotton candies in `pop_cells` BEFORE `_pop_matches` runs, in both pop sites (`_resolve_cascade` and `_execute_super_candy_cherry_pick`), and emit `cotton_candy_destroyed` with the combined direct + adjacency count.
- **DebugMenu voucher row overflow** — `Vouchers.gd` grew from 3 → 15 entries this PR. The voucher row was a plain `HBoxContainer` (no wrap) with 200px buttons + 12px separation, totalling ~3168px wide vs 1280px viewport. Swapped to `HFlowContainer` to match the existing wrapping boss row pattern.

### Debug aid (added during playtest)
- **Animation speed multiplier** — new `RunData.animation_speed_multiplier` (runtime-only, default 1.0) scales all swap/pop/fall/refill tween durations via a `Board._anim()` helper. Exposed in DebugMenu as a SpinBox (0.25× to 8×, step 0.25) plus a Reset 1× button. Lets you crank cascades down to 4–8× speed to visually inspect match-group correctness — used to verify the matcher fix above.

---

## [Tommy] May 13, 2026 — Voucher brainstorm + parallel implementation plan

Captured 13 new voucher ideas (added to `FUTURE_IDEAS.md` after deduping against Austin's 10), wrote a parallel implementation plan for both devs to use Sonnet agents in parallel tomorrow, and staged scaffolding to minimize merge conflicts.

### Added to FUTURE_IDEAS
- **Vouchers (13):** Stable Rerolls, Rare Magnet, Negative Mirror, Generous Pension, Pawn Shop, Branching Path, Steady Hand, Modest Goals, Cascade Boost, Shape Library, Lucky Spawn, Ante Stipend, Skip Insurance.
- **Design notes** block at the top of the Vouchers section: reroll stacking warning, per-ante roster sizing, "don't duplicate joker effects," discount compounding.

### Catalog stats now in README
- New "Content at a glance" block in `README.md` between `<!-- CONTENT-STATS:START -->` / `<!-- CONTENT-STATS:END -->` markers — auto-refreshed by `/wrapup`. Fixed a stale "9 bosses" reference. (Also caught a count error from earlier in the session: 46 jokers, not 47; rarity split 9/21/16, not 23/14/10.)

### Tomorrow's implementation plan
- Created `IMPLEMENTATION_PLAN.md` at repo root — coordination doc for Tommy + Austin to implement the full voucher/item/joker pack in parallel via Sonnet agents. Includes file ownership matrix, per-feature implementation notes, code anchor file:line citations, agent prompts, locked design decisions (Saving Grace = silent restore, Skip Token = instant-win at target, Super Catalyst CUT, reroll vouchers stack with 0g floor).

### Pre-staged scaffolding for tomorrow
- `scripts/Vouchers.gd`: added 23 new voucher ID constants (Tommy's 13 + Austin's 10) so helpers can reference them. Catalog dict entries still belong to the implementation PRs.
- `scripts/RunData.gd`: added 7 voucher-effect helpers (`effective_leftover_swap_gold`, `effective_interest_divisor`, `effective_sell_refund_pct`, `effective_shop_offer_count`, `effective_negative_chance`, `effective_cascade_bonus_stacks`, `effective_reroll_cost`) with vanilla defaults and TODO markers per dev. The reroll-cost helper is the only shared-write zone — Tommy fills Stable Rerolls, Austin fills Free Reroll, both apply in documented order.

### Wrapup process updates
- `.claude/commands/wrapup.md`: added Step 5b to refresh the CONTENT-STATS block in README on every wrapup. Verified the count commands against current source.
- `CLAUDE.md`: added one-line pointer to the CONTENT-STATS block in the Session Protocol section.

---

## [Austin] May 13, 2026 — FUTURE_IDEAS brainstorm: 10 vouchers, 9 items, 6 jokers

Logged a batch of design ideas into `FUTURE_IDEAS.md`. No code changes. The voucher pool got the deepest expansion since `Vouchers.gd` currently only has 3 entries — the thinnest catalog in the game. Pushed direct to main (doc-only, branch protection overridden for this commit).

### Added to FUTURE_IDEAS
- **Vouchers (10):** Crystal Ball, Foresight Permit, Bargain Hunter, Compound Interest, Endowment, Wider Selection, Free Reroll, Quick Hands, Saving Grace, Skip Token.
- **Items (9):** Foresight, Tile Freeze, Match Mulligan, Detonator, Mystery Box, Color Convert, Loose Pockets, Easy Money, Super Catalyst.
- **Jokers (6):** Risk Taker, Color Hoarder, Sniper, Magpie, Buffer, Connoisseur.

Each entry has a one-paragraph spec including approximate cost, category/rarity (for jokers and items), and noted synergies with existing systems (Last Stand, Patience is Key, Half-Price Rerolls, Raised Interest Cap, Drought boss, etc.). Ready to pick from when either of us wants a small implementation task.

---

## [Tommy] May 13, 2026 — Wildcard Candy item + dynamic consumable-button stack

Added the first item from the FUTURE_IDEAS "Power-ups / Match-Spawned Items" section: a rare $42 consumable that lets the player arm a 3-tile placement, converting normal candies into wildcards that count as any color in match detection. Persist until matched. This is the first time a tile flag has needed to mutate the matcher itself (vs. cotton candy / bomb / blackout which just block matching). Also refactored the left-column consumable-button stack into a `VBoxContainer` so visible buttons auto-stack from the top instead of leaving gaps where unowned items would sit.

### The item
- **Wildcard Candy** — Rare consumable, $42. Click the button → cursor goes into a 3-charge "place a wildcard" mode → click 3 normal candies. They become rainbow wildcards. Wildcards count as any color in match detection, persist until matched, fall with gravity normally. Cannot be placed on bombs, super candies, cotton candy, or existing wildcards. The item is consumed on the FIRST placement (matches Chromatic Bomb's "you committed" pattern) — pressing the button again before any placement disarms with a full refund; after the first placement, no cancel.

### Architecture
- `Tile.is_wildcard` flag + `set_wildcard()` setter + `_draw_wildcard()` (rotating rainbow wedges inside a pulsing halo, dark hex outline). Draws at top of `_draw` (above the super glow + shape passes) and short-circuits the normal candy shape — wildcards never show a single underlying color.
- `BoardMatcher` rewritten for wildcards: a new `_scan_line_runs(grid, horizontal)` is the single source of truth for run detection, used by both `find_all_matches` (via `_collect_line_matches`) and `classify_match_shapes`. Tracks `run_color` separately from `run_start` — a wildcard extends a run without anchoring its color, the first non-wildcard sets it, a different non-wildcard breaks it. Pure-wildcard runs DON'T match (need an anchor color to score as). Square 2×2 matches use a new `_resolve_square_color()` helper with the same anchor-required rule. `_is_matchable()` short-circuits to `true` for wildcards (bypassing the blackout-color check, since their underlying `type` is meaningless). Has-valid-move + swap simulator use a new `WILD_COLOR = -2` sentinel + `_run_along()` helper that treats wildcards as "matches any."
- **Non-backtracking.** A wildcard glued to a failed run (e.g. `R W B B B` — the W joins the failed RW run) stays with it; it doesn't re-attach to the BBB. Players place wildcards manually for $30, so the optimal alignment is expected.
- `BoardScorer.shape_multiplier` accepts a `tile_type < 0` for "no resolved color" (neutral 1.0× + Sweet Glaze, no shape boost). `Board._scoring_color_for(cell, tile, cell_colors)` does the wildcard-aware lookup. `_score_wave` now takes an optional `cell_colors: Dictionary` arg mapping `Vector2i -> resolved_color`. The cascade resolver builds this from the `groups` array before scoring + emitting `tiles_scored`.
- `Board._wildcard_charges_remaining` + `arm_wildcard_candy()` + `_handle_wildcard_candy_click()` flow. Two new signals (`wildcard_candy_used`, `wildcard_candy_placement`) — the second fires per click so the HUD can update the countdown.
- `Main.gd`: button now lives inside `$UI/ConsumableButtons` (the new VBoxContainer). Custom refresh shows "Place N candies" countdown while armed instead of the generic "Armed!" text. Left items label shows `Wildcard Candy ×N` in pink-magenta.
- Serialize/deserialize: new `wc` cell key persists the wildcard flag across mid-round saves.

### Consumable-button layout refactor
All 9 left-column consumable buttons (ScoreBurst, FreeLookahead, CherryPick, SuperCherryPick, BarrelRoll, ChromaticBomb, BombDiffuser, Reshuffle, WildcardCandy) moved into a new `ConsumableButtons` `VBoxContainer` at (24, 404)–(304, 800) with 4px separation and `custom_minimum_size.y = 40` on each button. Hidden buttons no longer reserve their slot, so a player who only owns Wildcard Candy sees one button right at the top of the column instead of an isolated button at the bottom. `Main.gd` @onready paths updated to `$UI/ConsumableButtons/...`.

### Synergies / interactions
- **Wildcard + Blackout boss** — Wildcards bypass blackout's `_is_matchable` filter entirely, so they can be used to match the blacked-out color through. Feature, not bug: you bought the counter.
- **Wildcard + Layered Jelly / Cotton Candy spread / Bomb spawning** — Wildcards are skipped by the boss's "pick a tile to convert" passes (bombs, CC spread); they CAN be cleared by adjacent matches (cotton candy adjacency, jelly damage) since those are position-based.
- **Wildcard + super candy anchor** — If a wildcard happens to land on a super-candy anchor cell, it's promoted in-place: `set_wildcard(false)` + `set_type(group.type)` before `mark_super()`. Otherwise the wildcard's draw priority would mask the super's color.
- **Wildcard + Chromatic Bomb** — Chromatic Bomb explicitly skips wildcards (color-agnostic tiles can't be the target of a single-color obliteration).
- **Wildcard + Re-shuffle** — Already skipped (same exclusion list as super / bomb / cotton candy).
- **Wildcard + Cherry Pick / Super Cherry Pick** — Allowed. The wildcard scores neutrally (1.0× shape mult, no color-collection credit) since it never joined a match.
- **Wildcard + Drought boss** — Each scored wildcard counts toward `_wave_cleared` normally. Refills never spawn wildcards (they only come from this item).

---

## [Tommy] May 13, 2026 — Two new bosses: Layered Jelly, Drought

Added two new boss modifiers (now 9 bosses, 7 base + 2 endless-only). Also pruned `FUTURE_IDEAS.md` of ideas already covered by existing systems (standard match powerups → super candy jokers; per-color base values → shape multipliers; coin-embedded tiles → Shiny Candy; per-match gravity → Gravity Shift boss).

### The bosses
- **Layered Jelly** — Forces the Jelly win condition with 3 layers per cell instead of 1. Cell count scales with ante (`5 + (ante - 1)` cells) so total layers = cells × 3. Player must steer matches to the same cells repeatedly — harder than normal jelly via concentration, not raw layer count.
- **Drought** *(BOSS_WAVE)* — New tiles stop falling. Every 6 tiles cleared earns a refill; threshold bumps by 2 per refill. The bank is cumulative across cascades AND swaps (chip away match-by-match), so per the playtest feedback you don't need to land a single monster cascade — just keep clearing tiles and refills arrive as the bank crosses each threshold. Threshold + bank persist across mid-round saves; both reset on Board reload (per-round). A single huge swap CAN still chain multiple refills back-to-back if the bank crosses multiple thresholds.

### Architecture
- `Bosses.BOSS_JELLY` / `Bosses.BOSS_WAVE` constants + catalog entries. Both eligible from ante 1.
- `RunData.JELLY_LAYERS_BOSS = 3` — read by `Board.spawn_jelly_tiles()` which now derives cell count from `jelly_target / layers_per_cell` when the boss is active. `Main._apply_boss_modifiers` forces `WIN_JELLY` + ante-scaled target via `apply_win_condition` then overrides `jelly_target = cells * 3`.
- `Board._wave_threshold` (round-scoped, persisted in `serialize`/`deserialize` so mid-round saves preserve the ramp) + `_wave_cleared_this_cascade` (per-cascade transient, reset at top of every `_resolve_cascade`).
- `_resolve_cascade()` got two surgical changes: (1) the in-cascade `_refill()` call is gated on `not wave_boss_active`, and (2) when the loop's match-search comes back empty, if the wave threshold has been met, a refill fires, the threshold bumps, and the loop continues so refilled tiles can cascade. The wave refill direction matches the cascade's current `gravity_direction` so Gravity Flip super stays consistent.
- New Board signal `wave_state_changed(cleared, threshold, refilled_this_cascade)`. Emitted only at end-of-cascade when wave boss is active.
- New `WaveProgressLabel` UI node + `Main._refresh_wave_label()` for a persistent "🌊 Wave X / N" indicator. Hint label flashes when a refill lands.
- Jelly visuals reworked for boss readability: `JellyLayer` now draws three distinct color tiers (light cyan → medium blue → deep saturated blue) at z=-1 (below tiles, so candies stay visible), and a new sibling `JellyBadgeLayer` draws a numeric layer-count pill at z=+2 (above tiles, so opaque candies like the square shape don't obstruct the number). Single-layer cells get no badge — normal jelly rounds keep their existing clean look. Three call sites that mutate `jelly_grid` route through `Board._refresh_jelly_overlay()` so both layers stay in sync.
- DebugMenu picks up both new bosses automatically (it iterates `Bosses.catalog()`).

### Synergies / interactions
- **Drought + Cherry Pick / Barrel Roll / Chromatic Bomb** — consumable cascades route through their own `_refill` outside `_resolve_cascade`, so consumables still refill the cells they emptied (only the player's match cascades are suppressed). Acceptable: consumables cost gold to buy, so they aren't a free bypass.
- **Drought + Gravity Flip super** — wave refill uses the cascade's current gravity direction, so a Gravity Flip-armed swap that earns a refill spawns tiles from the correct side.
- **Drought + Last Stand / Reckless / Free Lookahead** — all unchanged. Drought only touches refill timing, not swap/score mechanics.
- **Layered Jelly + Cherry Pick** — clearing one tile on a 3-layer cell still only peels 1 layer (per-match-clear, not per-tile). Same as normal jelly.
- **Layered Jelly + Color Bomb / Demolisher / large-radius super effects** — these clear many tiles in one wave, peeling many layers fast. Counts each cleared cell-with-jelly as one layer (existing `_damage_jelly_at` behavior).

---

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

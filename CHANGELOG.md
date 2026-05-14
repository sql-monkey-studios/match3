# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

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

## [Tommy] May 6, 2026 — Three new bosses: Spreading CC, Gravity Shift, Multi-Debuff

Added three new boss modifiers, doubling the boss pool from 4 to 7. Multi-Debuff is gated to endless mode (post-ante-8) since it stacks three penalties simultaneously.

### The bosses
- **Spreading Cotton Candy** — Forces the Cotton Candy win condition. Every 3 match groups (counted across cascades and consumable activations), one random non-CC tile converts to cotton candy AND `cotton_candy_target` ticks up by 1. Per the user's spec, the win bar grows in lockstep with the spread so the player can never just outrun it.
- **Gravity Shift** — Initial cascade gravity alternates between "down" and "right" each successful matched swap. Initial parity is randomized per round so the first swap's direction is unpredictable. Reuses the existing 2-direction `_apply_gravity` (already used by Gravity Flip joker), no new gravity engine needed.
- **Multi-Debuff** *(endless only)* — Stacks Tight Deadline (12 swaps) + Blackout (one color unmatchable) + Gold Drain (5g/swap). Filtered out of `RunData._roll_boss()` for any ante ≤ 8 via a new `Bosses.ENDLESS_ONLY` array + `is_endless_only(id)` static helper.

### Architecture notes
- Three new `Bosses.BOSS_*` constants and catalog entries. `is_endless_only(id)` static helper. `RunData._roll_boss` filters endless-only bosses out for the base 8 antes.
- New Board signal `cotton_candy_target_changed` so Spreading CC's target bumps trigger an immediate label refresh in Main without polling.
- Two new round-scoped Board vars: `_spread_cc_match_count` and `_gravity_shift_swap_index`. Both reset on Board scene reload (per-round) — not persisted across mid-round saves (acceptable: at most one wave's worth of progress lost on resume).
- `_initial_gravity_direction()` helper centralizes the boss-aware gravity start. Existing `wave.gravity_flipped` (from Gravity Flip joker) still applies on top — when the boss already set "right", the joker's flip becomes a no-op (acceptable interaction).
- Boss banner blackout-color note is now driven by `RunData.blackout_color >= 0` instead of `current_boss_id == BOSS_BLACKOUT`, so Multi-Debuff also displays the locked color.
- DebugMenu picks up the new bosses automatically (it iterates `Bosses.catalog()`).

### Synergies / interactions
- Cherry Pick can still adjacency-clear cotton candy during Spreading CC, giving the player a counterplay tool against the spread.
- Gravity Flip joker becomes a partial no-op during the boss's "right" phase — wasted activation but no break.
- Multi-Debuff in endless mode stacks intentionally with whatever items/jokers the player has accumulated. It's meant to be brutal.

---

## [Austin] May 6, 2026 — Player-chosen win conditions + start-of-ante boss reveal

Replaced the random per-round win-condition roll with a two-card RoundIntro screen between Shop and Main. Boss rounds remain random and untouched. The boss for an ante is now rolled at the **start** of the ante so RoundIntro can preview it (full modifier description, not just the name).

### How it plays
- **Card 1: Score** (always present). **Card 2: random alt** from `{collect_color, cotton_candy, jelly}`. The alt offered cannot repeat within the same ante — round 2's alt rolls from whatever round 1 didn't offer.
- **Difficulty curve**: each pick of a condition raises ITS target the next time it appears via `1 + 0.5 × picks` multiplier (Balatro 1×/1.5×/2× cadence). Picks accumulate run-long. Score's multiplier stacks on top of the existing ante curve.
- **collect_color** color is rolled randomly when chosen (player doesn't pick the color).
- **First round of a new run** skips RoundIntro and defaults to Score.

### Architecture
- New `scripts/RoundIntro.gd` + `scenes/RoundIntro.tscn`. Shop's "Next Round" routes through RoundIntro for non-boss rounds; boss rounds go straight to Main.
- New `RunData` fields: `win_condition_picks` (Dictionary), `pending_win_condition` (+color), `ante_alt_offers_used` (per-ante non-repeat tracker), `current_round_chosen_type` (drives the pick-bump in `advance_round`), `ante_boss_id`.
- New `RunData.compute_target_for(type)` and `apply_win_condition(type, color)`. `apply_win_condition` is idempotent — pick-bump is decoupled and runs once per round transition in `advance_round` (only when `current_round_chosen_type` is set), so Restart Round / mid-round saves can't double-bump difficulty.
- `_roll_boss()` now writes to `ante_boss_id`. `current_boss_id` (the active boss for in-round mechanics: Gold Drain swap, bomb timer, BombDefuseZone, Blackout color) is set only on boss-round entry by Main copying `ante_boss_id`. Cleared on non-boss rounds. Without this split, all boss mechanics would fire on the ante's normal rounds.

### Bugs caught and fixed during testing
- Boss modifier applying to every round (root: shared `current_boss_id`).
- BossPreview banner appearing in Shop and over the play board → removed entirely (per Austin: less is more).
- Win-condition state (e.g. cotton_candy 8/8) carrying into the next round and granting an instant win on the first move of the boss round.
- Score target inflating every Restart Round / DebugMenu close because `apply_win_condition` was bumping picks on every fresh-entry call.
- RoundIntro boss banner showing a scrollbar — widened to full width, set `fit_content = true`.

### Save migration
Old saves backfill `win_condition_picks` to all-zero, `ante_alt_offers_used` to `[]`, `pending_win_condition` to `""`, and roll `ante_boss_id` if missing.

### Cleanup pass (post-implementation)
Three-agent simplify review caught a few wins: deleted the now-stale `roll_win_condition()` (its inline targets diverged from `compute_target_for` — boss-round path now uses `apply_win_condition` with a random type for unified scaling), deleted one-line wrapper `get_target_score()`, simplified `apply_win_condition` defaults, collapsed near-duplicate handlers in RoundIntro into `_commit_choice` + `_apply_picks_hint`, collapsed redundant branching in `DebugMenu._on_force_win_condition`. Net `−73 lines` from the cleanup commit.

### DebugMenu
- Force Win Condition now sets `pending_win_condition` (consumed by Main on Restart Round) and treats the choice as a real player pick for bump tracking.
- New "Reset Pick Counts" button.

PR pending.

---

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

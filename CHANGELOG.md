# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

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

## [Austin] May 14, 2026 — Content pack: 8 vouchers + 6 items + 6 jokers (+ post-wrapup polish)

> **Post-wrapup fixes included in the same PR:** Match Mulligan behavior changed from Reckless-counter to commit-at-no-cost; Color Convert redesigned to tile-click targeting; ShapeColorPicker updated to render real Tile vector shapes instead of unicode symbols; `Board._input` changed to `_unhandled_input` so modal overlays correctly block board clicks.

Shipped Austin's half of the IMPLEMENTATION_PLAN.md pack on `feature/content-pack-austin`. 4 items + 4 vouchers deferred to follow-up because of UI surface (Card4 scene work, RoundIntro reroll button, Tile.frozen_remaining + gravity skip, spawn-queue preview overlay). The deferred features stay in `FUTURE_IDEAS.md` with notes on what's blocking them.

### The 8 vouchers
- **Crystal Ball** ($150) — Pre-rolls a `next_ante_boss_id` alongside `ante_boss_id`. RoundIntro's boss preview appends a 🔮 line for the next ante. Refactored `_roll_boss()` into a `_pick_boss_for_ante(ante)` helper so both rolls share the endless-only gate.
- **Bargain Hunter** ($175) — 25% off all item/joker offers (vouchers excluded). New `_apply_bargain_hunter_discount()` helper called from both `Shop._roll_offers` (fresh rolls) and `Shop._offer_from_id` (save restore). Stacks multiplicatively with Shape Library; Negative modifier still applies on top.
- **Compound Interest** ($150) — Filled the pre-staged `effective_interest_divisor()` helper to return 40 vs vanilla 50. Wired into `Main._end_round` interest calc AND the `interest_spike` super effect (same formula by spec — Tommy's existing code hardcoded `/50`, fixed here too).
- **Endowment** ($200) — `Main._ready` fresh-round-entry branch grants 20g when voucher owned.
- **Free Reroll** ($75) — Filled the pre-staged `effective_reroll_cost()` Free Reroll branch: returns 0 when `reroll_count == 0` and voucher owned. Stacks cleanly with Tommy's Stable Rerolls + Half-Price Rerolls per the locked design ordering.
- **Quick Hands** ($125) — New round-scoped `RunData.quick_hands_available` flag; armed in `Main._ready` at fresh round start when voucher owned. `_on_move_made` consumes the flag in lieu of decrementing `moves_remaining`. Edge case: stacks with Banked Swap to grant a net +1 move (banked refunds the cost, QH skips its own decrement) — player-favoring, not a softlock.
- **Saving Grace** ($200) — Silent one-shot auto-restore at the top of `Main._end_round(false)`. New `RunData.saving_grace_used` flag (run-scoped, reset on `start_new_run`). When the player would lose, voucher owned + flag unused: grant +3 swaps, mark used, return without setting `round_over`. Saves mid-round so the restoration persists across quit/resume.
- **Skip Token** ($150) — New `SkipTokenButton` in Main UI (visible only on non-boss rounds with voucher owned + counter < 1). Per the locked design: auto-clears at exactly the target score with 0 leftover-swap-gold (sets `moves_remaining = 0` then nudges `board.score` up to `target_score` before calling `_end_round(true)`). New `RunData.skip_tokens_used_this_ante` counter resets on ante crossover in `advance_round`.

### The 6 items (4 consumables + 2 permanents)
- **Loose Pockets** (permanent, $80) — One-line change in `RunData.get_starting_moves()` adding `count_permanent("loose_pockets")` to the base.
- **Easy Money** (permanent, $55) — +1 gold per gold-paying joker trigger (Penny, Gold Vein, Jackpot, Gold Cube, Interest Spike). 5 dispatch-site edits in `Board.gd`.
- **Match Mulligan** (consumable, $25) — New `RunData.mulligan_armed` flag. Button consumes inventory + sets flag. In `Board._try_swap`'s matchless branch (BEFORE the Reckless check), an armed MM commits the swap at 0 cost regardless of Reckless ownership — the swap stays in place, no decrement, banked swap preserved. Useful for board positioning even on a non-Reckless build.
- **Mystery Box** (consumable, $50) — Rolls a random uncommon item (95%) or rare (5%) from `Items.catalog()`. Filters out shape multipliers, spawn tilts, and Mystery Box itself.
- **Detonator** (consumable, $55) — Cherry Pick clone with "+" shape blast (center + 4 cardinals). Bombs and cotton candy in the + skip silently (consumable stays armed). Supers pop and let the cascade chain re-activate them via existing `wave.extra_destroys` logic.
- **Color Convert** (consumable, $25) — Player picks a destination color via `ShapeColorPicker`, then clicks the exact tile to convert. `board.arm_color_convert(to_color)` stores the target and sets `_armed_consumable = "color_convert"`; `_handle_color_convert_click(cell)` consumes the item, calls `Tile.set_type()`, and runs `_resolve_cascade()`. Skips bombs/supers/cotton candy/wildcards and same-color tiles (no-op click).

### The 6 jokers
- **Risk Taker** (on_match, uncommon, $110) — `_score_wave` multiplies `base_total` by `1.0 + 0.5 × copies` while effective moves ≤ 3 (subtracts 1 during `_swap_in_progress`, matching Last Stand's parity check).
- **Color Hoarder** (on_match, common, $35) — Tracks per-color match count in new Board-scoped `_color_match_count` dict. Once a color hits 5+ matches, every additional match of that color adds +20 base chips per copy.
- **Sniper** (shape_4, common, $60) — On super activation, finds the nearest other on-board super via new `_find_nearest_other_super()` helper and adds it to `wave.extra_destroys`. The existing cascade chain logic at the call site activates it if unactivated, or just pops it otherwise.
- **Magpie** (shape_4, uncommon, $75) — +2 gold per on-board tile matching the super's color × copies (Discount Jackpot). Easy Money adds +1 per copy on top.
- **Buffer** (passive, rare, $130) — New Board-scoped `_buffer_used_this_round` flag (auto-resets on Board reload). Same Reckless-branch hook as Match Mulligan: if flag unused, override Reckless commit and revert. MM takes priority so the player burns the consumable first.
- **Connoisseur** (passive, uncommon, $90) — Tracks distinct colors matched per round in `_connoisseur_colors_seen`. `_score_wave` adds `min(0.3, unique × 0.05) × copies` to the cascade multiplier (per-copy cap at +0.30×, stacks across copies). Respects Mult Lock the same way Last Stand does.

### Deferred (catalog entries removed for this PR)
- **Wider Selection voucher** — `Shop.tscn` has only 3 Card panels; needs runtime Card4 duplicate + layout pass. The `effective_shop_offer_count()` helper still returns 3 with a TODO marker. `Shop._roll_offers` already calls the helper, so a future PR just needs to flip the helper return + add the UI.
- **Foresight Permit voucher** — RoundIntro reroll-alt button. Tommy's Branching Path now ships 3-card layout which makes the integration tricky (per-card reroll? top-level reroll?).
- **Tile Freeze item** — Needs `Tile.frozen_remaining` field + gravity-skip logic. Larger Tile.gd surface.
- **Foresight item** — Needs spawn-queue pre-roll + peek overlay UI. New territory.

All 4 deferred features stay in `FUTURE_IDEAS.md` with notes on what's blocking them. Their voucher ID constants remain in `Vouchers.gd` so future PRs don't need to re-establish naming.

### Architecture
- **`RunData` state vars** (4 new, all save/load wired): `quick_hands_available` (round-scoped, set at round start), `saving_grace_used` (run-scoped, one-shot), `skip_tokens_used_this_ante` (ante-scoped, reset on ante crossover), `mulligan_armed` (round-scoped, cleared at fresh round entry). Plus `next_ante_boss_id` (Crystal Ball pre-roll).
- **`_pick_boss_for_ante(target_ante)` helper** in RunData extracts the endless-only gating logic from the old monolithic `_roll_boss()`. Both Crystal Ball's pre-roll and the standard roll go through it.
- **Match Mulligan fires BEFORE the Reckless check** — it commits the swap at 0 net cost (move_refunded +1 then move_made −1) regardless of whether the player owns Reckless. This makes it a general board-positioning tool, not a Reckless-specific counter. **Buffer** is still a Reckless-counter: its flag only fires inside the Reckless branch and reverts the commit (first matchless of the round is free). Resolution order on a Reckless matchless: MM (0-cost commit, consumes item) → Buffer (revert, flag consumed) → Reckless (2-swap commit).
- **Saving Grace returns early from `_end_round`** before `round_over = true` fires, so all subsequent round-end refresh/disable logic is skipped. Mid-round save fires so the +3 swaps persist across quit/resume.

### Synergies / interactions
- **Quick Hands + Banked Swap** — Player-favoring +1 swap net (banked refunds the cost, QH skips its own decrement). Acceptable; both buffs consumed.
- **Quick Hands + Reckless matchless** — QH only consumes the base move_made decrement (-1); Reckless's -1 extra still fires. So a Reckless matchless with QH costs 1 swap instead of 2.
- **Match Mulligan + Reckless** — MM fires before Reckless: a Reckless matchless commit that would cost 2 swaps becomes a 0-cost commit when MM is armed. Strictly better than the old "MM = revert" semantics.
- **Match Mulligan + Buffer + Reckless** — Resolution order is now MM → Buffer → Reckless. MM commits at 0 cost (consumes the item). Without MM, Buffer's first-of-round reverts the Reckless commit (different behavior from MM — Buffer is the player-passive backstop, MM is the explicit positioning tool).
- **Match Mulligan + Banked Swap** — MM handles its own cost waiver via the `move_refunded(+1)` / `move_made` pair, so a queued banked swap is preserved for the next swap.
- **Crystal Ball + buying mid-ante** — `apply_purchase` rolls `next_ante_boss_id` immediately on purchase so the player sees the next ante's boss in the same ante's remaining shops + RoundIntros, not just from the next ante onward.
- **Bargain Hunter + Shape Library** — Stack multiplicatively. A shape-multiplier item at base 25g costs `25 × 0.5 × 0.75 = 9g`.
- **Bargain Hunter + Negative modifier** — Negative applies AFTER Bargain Hunter (same order as Shape Library). Negative joker cost = `base × 0.75 × NEGATIVE_COST_MULT`.
- **Connoisseur + Mult Lock** — Connoisseur respects the freeze (same `_round_mult_lock <= 0.0` guard as Last Stand).
- **Risk Taker + Last Stand** — Both key off low moves. Multiplicative stacking: Risk Taker scales base chips; Last Stand adds to cascade mult.
- **Easy Money + Joker Polish** — Polished gold joker doubles via `count_joker_copies`; Easy Money's +1 per trigger is paid once per dispatch, not per copy.
- **Skip Token + win condition picks** — Skip bypasses the win condition entirely; `current_round_chosen_type` was set by RoundIntro before Skip is shown, so `advance_round` still bumps the pick count (consistent with playing through the round normally).
- **Sniper + Magpie on same swap** — Sniper's queued super may share Magpie's color; Magpie counts on-board tiles only (not destroyed-in-activation), so its payout is unchanged by Sniper's chain.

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

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

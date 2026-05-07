# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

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

## [Tommy] May 6, 2026 — Joker Polish + copy-aware effect dispatch

Added a consumable that doubles one owned joker for the round, plus the underlying refactor that makes every joker effect copy-aware (most jokers previously hardcoded "presence == 1 copy" and ignored stacking entirely). Polish is the first item that exercises the >1-copies path, but the helper is general — future work like "duplicate a random joker" or copy-stacking shop offers can lean on it.

### Joker Polish item
- **60g, uncommon consumable.** Press the in-game button, modal lists every owned non-excluded joker. Click one → polished for the rest of the round. Round-scoped: cleared at fresh round start by Main, cleared if the polished joker is sold mid-round.
- **Excluded:** Stonks, Mult Lock, Reckless, Diagonal Hop, Long Reach, Shiny Candy. Reasons: binary-unlock passives (no doubling math), or awkward semantics (Stonks sell-value carry-over, Shiny spawn rate touches too many sites for v1).
- **Save/load:** `polished_joker_id` persisted on mid-round saves so a quit during a polished round resumes cleanly.

### `RunData.count_joker_copies(joker_id)` helper
Returns slot count + 1 if it's the polished joker. Single source of truth for "how many copies do I own" — replaces ad-hoc `owned.has(...)` checks that implicitly assumed 1 copy. Going forward: any new joker / item that wants to count copies should call this helper, not iterate `joker_slots` itself.

### Board.gd dispatch sites threaded
The whole point of Polish is that every effect doubles cleanly. The helper got threaded through ~14 sites:

- **Super-effect dispatch** (`_activate_super_candy`): one extra `_dispatch_super_effect` call when the polished id matches the effect id. Covers all 28 super-effect jokers in one line. Idempotent set/dict branches (Row Clearer, Area Bomb, etc.) are naturally safe.
- **Free Lookahead bank rate** (`_activate_super_candy`): `+= 2 * copies` instead of `+= 2`.
- **Streak per-swap** (`_try_swap`): `STREAK_PER_SWAP * copies`, capped by `STREAK_MAX`.
- **Per-group on-match** (`_apply_on_match_per_group`): Penny, Oversize, Lucky Refund, High Roller, Magnet (loop), Trickle (counter increment), Lone Wolf, Portfolio.
- **Per-wave on-match** (`_apply_on_match_per_wave`): Grizzled now compounds via `pow(factor, copies)`.
- **Dual Match** (`_apply_on_match`): bonus chips + refund moves × copies.
- **Score-wave passive multipliers** (`_score_wave`): Patience is Key, Last Stand.

### JokerPicker modal
Built programmatically (mirrors `ShapeColorPicker`). Lists owned non-excluded jokers in slot order, click-outside cancels without consuming the item. Empty list → hint label tells the player.

### Synergies worth knowing
- Score Nuke + Polish = +400 base chips on one super activation. Single largest single-wave swing in the game.
- Free Lookahead + Polish = +4 banked swaps per super candy instead of +2.
- Last Stand + Polish at 0 swaps = +1.0× cascade mult instead of +0.5×.
- Grizzled + Polish at round 9 ≈ ×1.96 cascade mult instead of ×1.4 (compound via `pow`, capped per-copy).
- Sell the polished joker mid-round → polish auto-clears (no ghost effect on a no-longer-owned joker).

PR — opening alongside this changelog entry.

---

## [Tommy] May 6, 2026 — 4 new items (10 catalog entries)

Three new consumables and a 6-color stacking permanent — dispatched in parallel by sonnet design agents that produced specs + draft code, then integrated together with a final synergy sweep.

### What landed
- **Chromatic Bomb** (60g rare consumable): pick a color via overlay, every non-special tile of that color clears and scores as one wave. Routes through `_score_wave` so cascade mults, shape mults, Shiny Candy, and collect-color win progress all fire. Excludes bombs and cotton candy from the sweep so the item can't be used as a backdoor defuse.
- **Bomb Diffuser** (18g uncommon consumable): instantly defuses the bomb with the lowest fuse. Routes through the existing `bomb_defused` signal so `WIN_DEFUSE_BOMBS` counts the defuse and Main's auto-respawn fires. Refunds gracefully if no bombs are on the board.
- **Re-shuffle** (40g uncommon consumable): randomizes every non-special tile's color. Retries up to 20 times to land on a no-immediate-match distribution; falls back to the deadlock resolver if it can't. Preserves bombs / super candies / cotton candy / jelly. Treats blackout color as forbidden everywhere.
- **Spawn Tilt × 6** (Circle / Square / Triangle / Diamond / Cross / Hexagon Tilt — 25g common, mirrors shape-multiplier pattern): each copy adds +5% spawn weight to that color, stacks unlimited. New `Board._weighted_random_type()` helper used by initial fill and refill; no-op fast path when zero copies owned.

### Shared color picker
New `ShapeColorPicker` (RefCounted) builds a modal color-picker overlay programmatically. Used by Chromatic Bomb on use. Renamed from the obvious `ColorPicker` because Godot has a built-in `ColorPicker` Control class that GDScript resolves first.

### Synergies worth knowing
- Chromatic Bomb on Blackout boss: clears the blacked-out color (intentional counter).
- Re-shuffle + Free Lookahead: banked swaps survive the reshuffle (Free Lookahead state isn't tied to tile types).
- Spawn Tilt + collect-color win condition: tilt toward the rolled color and you snowball it.
- Spawn Tilt + Sweet Glaze / shape boost: each multiplies the value of the more-common color.
- Bomb Diffuser outside Minefield: dead weight, by design.

PR [#33](https://github.com/tkneeland/match3/pull/33). +475 / −7 lines across 8 files.

---

## [Tommy] May 6, 2026 — Vouchers cost gold + refresh per ante (Balatro-style)

Vouchers were free post-boss freebies — felt rewarding for the wrong reasons. Now they cost real gold, force a real "voucher OR strong joker" decision, and stay visible in every shop with the offer rolled once per ante.

### Pricing
- **Extra Joker Slot** — 175g (above the priciest joker; permanent slot is the strongest run-long effect)
- **Raised Interest Cap** — 150g (compounds, pays itself back)
- **Half-Price Rerolls** — 125g (situational)

At ~30-50g/round earned, the cheapest voucher is 3-4 rounds of pure saving; the top one is 4-6. Real sacrifice territory — Balatro-style.

### Per-ante refresh
- New `RunData.ante_voucher_id`. Rolled in `start_new_run()` for ante 1; rolled in `advance_round()` whenever round-in-ante wraps to 1 (i.e., player just beat a boss).
- Same voucher visible across all 3 shops in an ante. Skip it round 1, it's still there round 2 + round 3. Beat the boss, fresh roll for the next ante.
- Persisted in save with a backfill: old saves missing `ante_voucher_id` get one rolled at load time, so existing runs aren't penalized.

### Shop UI
- Voucher card always shown (not boss-only). Renamed `_apply_boss_layout` → `_apply_voucher_layout`, always applied.
- Cost label shows `Xg`, buy button disables when broke. Charges gold via `spend_gold()` with refund-on-failure (mirrors item buy).
- Empty-state distinguishes "this ante's voucher already taken — wait for next ante." vs. "All vouchers purchased."
- Dropped the now-unused `voucher_offer_id` param from `RunData.set_shop_state` — voucher lives in RunData itself.
- Subtitle no longer mentions "choose a voucher" (since they're not free anymore).

PR [#31](https://github.com/tkneeland/match3/pull/31). +75 / −38 lines.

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

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

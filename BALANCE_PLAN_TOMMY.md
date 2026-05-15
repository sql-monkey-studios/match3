# Tommy's Balance Implementation Plan

Reconciliation of `BALANCE_PROPOSAL_TOMMY.md` and `BALANCE_PASS_AUSTIN.md` after Austin's decisions on contradictions. **Lands first** — Austin's cost-tuning PR is anchored on top of this work.

## Branch / merge order
- Branch: `feature/balance-pass-tommy-impl` (or continue on `feature/balance-pass-tommy`)
- Lands before Austin's PR to avoid Jokers.gd / Items.gd merge conflicts
- Run `/wrapup` then `/simplify` before opening PR (touches >50 lines GDScript, refactors formulas)

---

## 1. Critical code fixes (CODE_REVIEW_TOMMY F-series)

| ID | Bug | Fix |
|---|---|---|
| F-001 | `BoardScorer.cascade_multiplier` early-returns at `stacks == 0` — Compound Sweetness silently does nothing alone | Remove early-return so Compound Sweetness alone still contributes its wave_index bonus |
| F-002 | `echo_used`, `first_strike_used`, `apprentice_used`, `max_cascade_depth_this_round` reset only in `start_new_run` | Reset all four in `Main._ready` at fresh-round entry alongside polished_joker_id |
| F-003 | Apprentice fires `joker_slots[0]` but `_sort_joker_slots` puts passive jokers first → no-ops with any passive owned | Either: (a) pick first on_match joker explicitly, or (b) exclude passive jokers from index-0 sort when Apprentice is owned. (a) is cleaner. |
| F-004 | `BombDefuseZone._ready` calls `set_process(false)` because Board's `_ready` runs before `Main._ready` sets `current_boss_id` | Either: always-on process check inside `_process`, or have Main re-enable after `_apply_boss_modifiers()` |
| F-006 | RoundIntro Branching Path pool missing `WIN_CASCADE_SCORE` and skips ante-4 gate for `WIN_WAVE_SCORE` | Sync `RoundIntro` voucher-pool builder with `RunData.roll_alt_offer` filters |
| F-007 | Sugar Rush orphan entries on `consumables` stack | Audit Sugar Rush consume path; ensure stack cleanup on round end |
| F-008 | Rainbow description says "5 colors" but tracks 6 | Fix `Jokers.gd` description string |

## 2. Balance bugs (B-series from BALANCE_PROPOSAL_TOMMY.md)

| ID | Bug | Fix |
|---|---|---|
| B1 | Polished Magpie pays 4× instead of 2× | Add `magpie` to `RunData.POLISH_EXCLUDED` OR subtract 1 copy in polish branch of `_dispatch_on_match_effects`. POLISH_EXCLUDED is simpler. |
| B2 | Polished Sniper is a no-op (round-scoped flag already consumed) | Add `sniper` to `RunData.POLISH_EXCLUDED` |
| B3 | Grizzled cap leaks past `pow()` under Polish (can hit ×4.0) | Apply cap AFTER the pow() expansion in dispatch, not on the per-copy bonus |
| B4 | First Strike stacks multiplicatively per copy (2× per copy = 4× at 2 copies) | **Rework to additive**: `first_strike_mult = 1.0 + 0.75 * copies` (1 copy = ×1.75, 2 copies = ×2.50). Caps the exploit. |
| B5 | Score Mirror compounds across activations within a round | Decide: (a) wave-bound it (reset each wave), or (b) document the compound as intentional. Austin recommends wave-bound — pick (a). |
| B6 | Connoisseur per-copy stacking unclear in description | Fix description: "+0.05× per unique color in match, max +0.30× **per copy**" |
| B8 | Streak cap at +10 is per-wave, doesn't scale with ante | Raise cap to `2 * ante` chips |
| B9 | Trickle counter resets per round, not rolling | Persist `trickle_match_counter` in RunData across round transitions. Reset only on `start_new_run`. |
| B10 | Cherry Pick / Barrel Roll cascades credit Cascade Chain but not Big Pop | Decision: keep current — consumable cascades route through their own `_refill` outside `_resolve_cascade`, no Big Pop bump. Document in CLAUDE.md "Non-Obvious Mechanics" section. |
| B11 | Quick Hands voucher consumed by Sticky Candy's "free" swap | Move Quick Hands consume to the actual-cost branch in `_try_swap`, not the matchless-commit branch |
| B12 | Buffer description doesn't mention Reckless dependency | Fix description: "Once per round, ignore the first matchless swap penalty (requires Reckless)" |

## 3. Structural formula changes

- **Free Lookahead → POLISH_EXCLUDED.** Kills the infinite-swap exploit at the source (Austin's call). Cost in Austin's PR drops to $135.
- **Compound Sweetness wave_index cap.** Cap at 5 in `BoardScorer.cascade_multiplier`. Without a cap a single long cascade is unbounded. Per-copy bonus stays 0.05× (no bump despite Tommy's original proposal of 0.06 — keeping it at 0.05 is conservative).
- **Patience is Key idle-super income.** Add: at the end of every wave that scored, pay `+$1 per super-candy still on the board × copies of Patience is Key`. Hook site: end of `_resolve_cascade` wave loop, before `_score_wave`. Gives the joker a passive engine that makes "hold supers" viable independent of Mult-Lock-style explosive payoff.
- **Transmute rework.** Keep cost at $100 but add: each Transmute activation also grants `+1 swap`. Hook site: `_dispatch_super_effect` Transmute branch.
- **Sugar Rush bonus 1.5× → 1.4×.** Single constant change in the per-wave multiplier path. Tommy's tuning call.

## 4. Cost changes tightly coupled to bug fixes

These cost changes pair with the bug fixes above and should land in the same PR:

| Catalog entry | New cost | Pairs with |
|---|---|---|
| Magpie | $90 (was $75) | B1 fix |
| Apprentice | $90 (was $130) | F-003 fix + description clarification |
| Connoisseur | $90 (was $90, no change) | B6 description fix |
| Buffer | $95 (was $130) | B12 description fix |
| Sniper | $60 (unchanged) | B2 POLISH_EXCLUDED |
| Free Lookahead | (left to Austin's PR at $135) | POLISH_EXCLUDED add lands here |

## 5. Files touched

- `scripts/Board.gd` — B1, B2, B3, B4 dispatch fixes, B5 wave-bound, F-001 cap removal, F-003 Apprentice slot logic, B11 Quick Hands consume site, Patience is Key end-of-wave hook, Transmute +1 swap, Sugar Rush 1.4×
- `scripts/Main.gd` — F-002 reset polished_joker_id + echo_used + first_strike_used + apprentice_used + max_cascade_depth_this_round at fresh-round entry, F-004 BombDefuseZone re-enable
- `scripts/BoardScorer.gd` — F-001 early-return removal, Compound Sweetness wave_index cap
- `scripts/BombDefuseZone.gd` — F-004 alternate approach (always-on process)
- `scripts/RunData.gd` — POLISH_EXCLUDED additions (Magpie, Sniper, Free Lookahead), B9 Trickle counter persistence in serialize/deserialize, B8 Streak cap formula
- `scripts/RoundIntro.gd` — F-006 pool sync
- `scripts/Jokers.gd` — Cost updates for Magpie/Apprentice/Buffer, descriptions for B6/B12/F-008, Patience is Key description, Transmute description
- `scripts/Items.gd` — Sugar Rush description update (1.4×)
- `CLAUDE.md` — B10 documentation in "Non-Obvious Mechanics" (consumable cascade Big Pop credit), Patience is Key idle-super behavior, Transmute +1 swap, First Strike additive formula

## 6. Test plan
- Boss-round Minefield entry from menu (F-004 sanity)
- 2× First Strike copies: confirm ×2.50, not ×4.0 (B4)
- Apprentice owned alongside Reckless: confirm Apprentice still fires on an on_match joker (F-003)
- Polished Magpie: confirm payout is 2× base, not 4× (B1)
- Echo + First Strike + Apprentice: confirm all three fire on round 2 of a run (F-002)
- Compound Sweetness alone, no Cascade Bonus: confirm score reflects wave_index bonus (F-001)
- Patience is Key with 2 supers held through a wave: confirm $2/wave income with 1 copy

---

**Out of scope** (Austin's PR territory): pure cost tuning of jokers/items/vouchers, win-condition targets, boss target formulas, macro decisions (M2/M3/M4).

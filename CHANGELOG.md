# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Austin] May 15, 2026 — Bug fixes (Color Sense, feedback widget on web) + build-version badge

Two bug fixes plus an infra add on `feature/bug-fixes-and-feedback`.

### Color Sense fix (`scripts/Board.gd`, `scripts/BoardMatcher.gd`)
The Color Sense consumable's overlay was always empty. Root cause: `use_color_sense` called `BoardMatcher.find_all_matches(grid, include_squares)`, which returns **pre-existing** match groups on the settled board — and a settled board has zero pre-existing matches by definition (they all popped during the prior cascade). The overlay correctly drew, but the cell set fed into it was always empty.

Added `BoardMatcher.find_potential_swap_match_cells`: iterates every legal adjacency, temp-swaps Tile references in place, runs `find_all_matches`, and on a non-empty result collects both the swap-source pair and the resulting match cells. `use_color_sense` now feeds the overlay from this swap-hint set.

### Feedback widget web export fix (`scripts/FeedbackOverlay.gd`)
Tommy's #58 widget worked on desktop but not on the itch.io web build. Root cause: Godot 4's web `HTTPRequest` issues `fetch()` in CORS mode, and Google Forms' `formResponse` endpoint returns no `Access-Control-Allow-Origin` header, so the browser blocked the response. Godot reported `RESULT_CONNECTION_ERROR`, not the `RESULT_SUCCESS + code=0` the optimistic web branch was waiting for — every web submission silently died on the failure path.

On web, bypass `HTTPRequest` and call `fetch()` directly via `JavaScriptBridge.eval` with `mode:'no-cors'`. Form-urlencoded POST is a "simple" CORS request so no preflight is needed, Google records the submission, and the opaque response is fine — we fire-and-forget and optimistically toast success. Native (desktop) path is unchanged.

### Build-version badge (`scripts/RunData.gd`, `scripts/StartMenu.gd`, `scripts/FeedbackOverlay.gd`)
Added `const RunData.VERSION: String = "0.59"`, format `"0.<PR number>"`. StartMenu shows it as `"version 0.59"` pinned bottom-left, mirroring the existing prototype tag on the right. FeedbackOverlay dropped its own `BUILD_VERSION` constant and reads `RunData.VERSION` so the Context payload stays in sync automatically. `/wrapup` gained a Step 4b that queries `gh` for the latest PR/issue number and bumps `VERSION` accordingly — tester reports now map 1:1 to a merged PR.

### FUTURE_IDEAS
Parked the Color Sense rework: turn the consumable into a passive stuck-hint that surfaces 1–2 candidate swaps after idle/matchless time, instead of lighting up every match at once.

### Files touched
- `scripts/Board.gd`, `scripts/BoardMatcher.gd` — Color Sense fix
- `scripts/FeedbackOverlay.gd` — web CORS fix + VERSION threading
- `scripts/RunData.gd` — VERSION constant
- `scripts/StartMenu.gd` — bottom-left version badge
- `CLAUDE.md`, `.claude/commands/wrapup.md` — version-bump convention + Step 4b
- `FUTURE_IDEAS.md` — Color Sense rework note

---

## [Tommy] May 15, 2026 — In-game playtester feedback widget

Added `FeedbackOverlay` autoload (`scripts/FeedbackOverlay.gd`) — a persistent bottom-right "Feedback" button visible across all scenes. Clicking opens a modal with a Type dropdown (Bug / Balance / Confusing UI / Idea / Other), free-text feedback field, and optional tester name. Submitting POSTs to a linked Google Form → Google Sheet pipeline so Claude can read tester reports directly.

Auto-attaches a full run-state snapshot as the Context field on every submission: build version, scene, ante/round, win condition + progress, gold, swaps remaining, active boss, joker slots, permanent items, consumables, vouchers.

Web export: CORS-opaque responses (code=0) treated as success when `HTTPRequest.RESULT_SUCCESS` is returned — Google Forms sends the data regardless of what the browser lets back through.

**⚠️ Known issue for Austin to fix on this branch:** The button position (`x=1158, y=758`) overlaps existing bottom-right UI text. Needs relocation — top-right corner (`y ≈ 12`) is likely clear. The ItemsLabel in Main runs x=940–1256 but only down to y=372, so anything below y=400 in that x range is also a problem area. Check Shop and StartMenu too.

### Files added/changed
- `scripts/FeedbackOverlay.gd` (new — 340 lines)
- `project.godot` — added `FeedbackOverlay` autoload

---

## [Austin] May 15, 2026 — Pre-EA balance pass (Austin's plan landed)

Executed `BALANCE_PLAN_AUSTIN.md` end-to-end on `feature/balance-pass-austin-impl`. Rebased on top of Tommy's structural PR (#56). Pure tuning + boss-formula scaling + win-condition target adjustments — no new mechanics.

### Joker cost changes (`scripts/Jokers.gd`)
- Mult Lock $160 → $135 (endgame capstone shouldn't be priciest; setup cost justifies the lower price)
- Free Lookahead $115 → $135 (pairs with Tommy's POLISH_EXCLUDED add — cost + Polish exclusion together kill the infinite-swap exploit)
- Patience is Key $130 → $100 (Tommy reworked the joker to add idle-super gold income; price drop reflects the change in dominant-strategy framing)
- Portfolio $90 → $75 (mid-range rare; was undertuned vs. Penny on most boards)
- Risk Taker $110 → $80 (trigger window is narrow — only ≤3 swaps remaining — and not worth a rare-tier price)
- Gravity Flip $105 → $130 (catalog-consistency with other rare intersection effects; also the natural Gravity Shift boss counter)
- Magnet $45 → $55 (cascade-fuel chains were too cheap at $45)
- Stonks $30 → $50 with sell floor $5 (free-$30-then-resell-for-$15-profit on round 1 was the cheapest meta-progression piece in the game; entry cost is now real and `RunData.STONKS_SELL_FLOOR = 5` floors `get_joker_sell_price` so re-selling immediately isn't pure profit)
- Lone Wolf: kept at $45 but formula tuned (`LONE_WOLF_BASE 20 → 25`, `LONE_WOLF_PENALTY 5 → 3` in Board.gd) — at full 5-joker capacity the joker now still contributes +13 base chips instead of zeroing out
- Score Spike $65 → $45 (weakest shape-4 effect; pay-to-play tier)
- Gold Vein $80 → $95 (+50g per activation is run-defining economy — real-money cost now)
- Freeze Frame $105 → $80 (niche utility)

### Item cost changes (`scripts/Items.gd`)
- Greed Token: free → $15 (was free-$30-acquisition at round-start because gold_gain_multiplier kicks in immediately on the round 1 starting gold; keeps −2 swap penalty)
- Cherry Pick $13 → $16 (Banked Swap parity)
- Jelly Solvent $30 → $50 (per-layer cost math; was the auto-buy against the Jelly boss)
- Mystery Box $50 → $40
- Color Convert $25 → $15
- Match Mulligan $25 → $18
- Extra Turns $70 → $50
- Sweet Glaze (Global Boost) $32 → $40 (tier bump — all-color boost is stronger than any single-color one)
- Spawn Tilt items (×6, factory default) $25 → $15 each
- Bomb Diffuser $18 → $30 (boss-counter pricing)

### Voucher cost changes (`scripts/Vouchers.gd`)
- Modest Goals $200 → $300 (−10% × 24 rounds is enormous run-long value)
- Endowment $200 → $325 ($20/round × 24 rounds = $480 of value)
- Negative Mirror $125 → $175 (stacks aggressively with Bargain Hunter — double effective negative jokers per shop)

### Boss formula changes (`scripts/Main.gd`, `scripts/Board.gd`)
- **Tight Deadline** (+ Multi-Debuff's swap-reduction piece): `max(8, 13 - ante)` — 12 / 11 / 10 / 9 swaps at antes 1–4, then floored at 8. Was a flat 12.
- **Minefield**: initial bombs `clamp(ante, 1, 3)` — 1 / 2 / 3 at antes 1–3+. Was a flat 3 (overwhelming at ante 1). Target formula `3 + 2*(ante-1)` is unchanged.
- **Drought**: starting threshold `max(4, 6 - max(0, 3 - ante))` — 4 / 5 / 6 at antes 1–3+. Was a flat 6. Added `Board.set_wave_threshold_for_ante(ante)` setter, called from `Main._apply_boss_modifiers`'s BOSS_WAVE branch. Threshold increment (2) is unchanged.
- **Gold Drain** (+ Multi-Debuff): per-round cap of 50g (`Main.GOLD_DRAIN_ROUND_CAP`), tracked via `_gold_drain_this_round` (Main-scoped, resets per-round since Main is per-round scene). 5g/swap unchanged. Stops the boss from bottoming out a long round's whole bank.

### Win-condition target changes (`scripts/RunData.gd`)
- **Rainbow**: `BASE_RAINBOW_PER_COLOR 3 → 4.0`, `RAINBOW_PER_COLOR_PER_ANTE 1 → 0.5` (both became `float`). Formula is `4 + 0.5 × (ante - 1)` per color (rounded after pick-multiplier scaling). Old `3` was easier than the Score target at ante 1 — easy pivot for "free win" picks.
- **Cascade Score**: scale of round Score target bumped from 40% → 50%. Cascade Score was the friendliest alt — a 3-wave cascade contributed 3× a single wave's score for 40% of Score's target. New rate keeps it reachable but no longer dominant.

### Files touched
6 files, +85/−51 lines: `scripts/Jokers.gd`, `scripts/Items.gd`, `scripts/Vouchers.gd`, `scripts/Main.gd`, `scripts/Board.gd`, `scripts/RunData.gd` + CLAUDE.md doc updates for Drought / Minefield / Gold Drain / Rainbow / Cascade Score.

---

## [Tommy] May 15, 2026 — Pre-EA balance pass (Tommy's plan landed)

Executed `BALANCE_PLAN_TOMMY.md` end-to-end on `feature/balance-pass-tommy-impl`. Lands first; Austin's cost-tuning PR rebases on top.

### Critical code fixes (F-series)
- **F-001** — `BoardScorer.cascade_multiplier` no longer early-returns at `stacks == 0`. Compound Sweetness alone now contributes its `wave_index` bonus.
- **F-002** — `Main._ready` now resets `echo_used` / `first_strike_used` / `apprentice_used` / `max_cascade_depth_this_round` at fresh round entry alongside `polished_joker_id`. Previously they were only reset by `start_new_run`, so Echo / First Strike / Apprentice fired once per RUN instead of once per round, and Cash Cascade paid based on the run's all-time deepest cascade.
- **F-003** — Apprentice now scans `RunData.joker_slots` for the first on_match joker rather than blindly using `joker_slots[0]`. The slot-sort puts passives at index 0, so any passive joker silently no-op'd Apprentice while still burning the round-use flag.
- **F-004** — `BombDefuseZone._ready` no longer snapshots `current_boss_id` via `set_process()` — Board's `_ready` runs before Main sets the boss id. `_process` now gates the redraw on the live boss id every frame; `_draw` already short-circuits for non-Minefield rounds.
- **F-006** — `RoundIntro`'s Branching Path pool was missing `WIN_CASCADE_SCORE` and didn't gate `WIN_WAVE_SCORE` by ante. Synced to match `RunData.roll_alt_offer` filters; also added the missing `WIN_CASCADE_SCORE` render case in `_fill_alt_card_nodes`.
- **F-007** — Stacked Sugar Rush purchases left orphan consumable entries after the last charge popped. Drain every `"sugar_rush"` consumable entry when `sugar_rush_charges` hits 0.
- **F-008** — Fixed the "5 colors" → "6 colors" text in Main's round-result overlay + the matching comment in RunData.

### Balance bugs (B-series)
- **B1 / B2 / Free Lookahead** — added `magpie`, `sniper`, `free_lookahead` to `POLISH_EXCLUDED`. Polished Magpie was quadrupling instead of doubling (`count_joker_copies` inside the polish double-loop), polished Sniper was a no-op that still burned the round flag, polished Free Lookahead would create an infinite-swap exploit.
- **B3** — Grizzled cap now applies AFTER the `pow(factor, copies)` expansion, not on the per-copy factor before it. Polished Grizzled can no longer compound past ×2.0.
- **B4** — First Strike reworked to additive: `×(1 + 0.75 × copies)` (1 copy = ×1.75, 2 copies = ×2.50). Was previously `2× per copy` multiplicative (×4 at 2 copies, ×8 at 3).
- **B5** — Score Mirror is now wave-bound. Multiplies the wave's own base score by ×1.25 per activation (applied in `_score_wave` via `wave["score_mirror_mult"]`), instead of mutating the running accumulated `score` and compounding exponentially across the round.
- **B6** — Connoisseur description clarified to "max +0.30× per copy".
- **B8** — Streak cap raised from flat 10 to `STREAK_MAX_BASE × ante` (= 2 × ante). Scales naturally across the run.
- **B9** — Trickle counter moved from Board-scoped `_trickle_counter` to run-scoped `RunData.trickle_match_counter`. Persists across rounds via save/load (Board reloaded each round was wiping the counter, contradicting the joker's "rolling" framing).
- **B10** — Documented in CLAUDE.md that consumable cascades (Cherry Pick / Barrel Roll / Chromatic Bomb) intentionally don't credit Big Pop. No code change.
- **B11** — Quick Hands voucher now consumes inside Board's `_try_swap` success branch only (emits `move_refunded(+1)` before `move_made`, net 0 cost). Removed from `Main._on_move_made`. Matchless commits (Sticky / Mulligan / bomb-defuse) no longer eat the QH charge for swaps that already cost 0.
- **B12** — Buffer description updated to lead with "Requires Reckless."

### Structural reworks
- **Compound Sweetness wave_index cap at 5** — `BoardScorer.COMPOUND_SWEETNESS_WAVE_CAP = 5`. An arbitrarily long cascade can't drive an unbounded multiplier.
- **Patience is Key idle-super income** — at the end of every wave that scored, pays `+$1 per surviving super × copies` (in addition to the existing cascade-mult bonus). Scales by `gold_gain_multiplier()` like every other gold site. Gives Patience builds a passive income engine independent of Mult-Lock-style explosive payoff.
- **Transmute +1 swap** — `_dispatch_super_effect` `transmute` branch always adds `+1` to `wave.moves_refunded` on activation in addition to queuing the from→to recolor. The recolor can whiff; the swap refund gives a guaranteed baseline value per activation.
- **Sugar Rush 1.5× → 1.4×** — single constant in `_score_wave`.

### Cost changes paired with bug fixes
- Magpie $75 → $90 (B1 fix)
- Apprentice $130 → $90 (F-003 fix — the joker actually works now)
- Buffer $130 → $95 (B12 description clarification + corrected scope)

### Files touched
9 files, +184/−84 lines: `scripts/Board.gd` (the bulk), `scripts/BoardScorer.gd`, `scripts/BombDefuseZone.gd`, `scripts/Main.gd`, `scripts/RunData.gd`, `scripts/RoundIntro.gd`, `scripts/Jokers.gd`, `scripts/Items.gd`, `CLAUDE.md`.

---

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Tommy] May 15, 2026 — Web tofu sweep (round 2: checkmarks, emoji, stars)

Follow-up to #60's `⚠`/`✕` fix — swept the rest of the user-facing glyphs above U+00FF that risk tofuing on the itch.io web build.

### Replacements
- **`✓` (U+2713) → `[x]`** in every win-condition sub-goal progress label (11 sites in `Main.gd`). Highest-impact fix: this glyph is appended to the active win-condition's HUD line every round. Done-state stays visually distinct (`Candy  12 / 12 [x]`).
- **`🌊` wave emoji** dropped from both the Drought wave-refill hint and the persistent wave-progress HUD label. Text alone (`Wave  3 / 5`, `Wave refilled! Next threshold: ...`) is clear.
- **`💥` detonation emoji** dropped from the Minefield bomb-detonation hint.
- **`🛡` shield emoji** dropped from the Saving Grace voucher trigger hint.
- **`★ ` negative-joker prefix** dropped from both the joker-slot HUD name (`JokerHud._refresh_slots`) and the tooltip name (`JokerHud._show_tooltip`). The magenta border (`paint_negative_border`) and the "Negative · " category-line prefix already communicate negative status — the star was redundant flavor.
- **`★ YOU WIN! ★`** ante-8 banner → `*** YOU WIN! ***`. ASCII-only celebration glyph.

### What was left alone
- Em-dash `—` (U+2014), middle-dot `·` (U+00B7), bullet `•` (U+2022) — all confirmed rendering in the StartMenu version label and the result/hint text across earlier screenshots. Latin-1 supplement and General Punctuation glyphs are reliably included in Godot's web font.
- Candy-shape Unicode helpers in `GameUI` (`shape_symbol` returning `●■▲◆…`) — `shape_symbol` itself is dead code (no callers), and `shape_icon_bbcode` is the supported web path. Not touched in this PR; flagged as a cleanup candidate.

### Files touched
3 files, +19/−19: `scripts/Main.gd` (11 ✓ sites + ante-8 banner + 4 emoji sites), `scripts/JokerHud.gd` (2 ★ prefix sites), `scripts/RunData.gd` (VERSION 0.60 → 0.61).

---

## [Tommy] May 15, 2026 — Blackout bottom-row overlay + web tofu fixes + feedback button position

Three small UX fixes, all on `feature/blackout-bottom-row-overlay`. The feedback-button reposition was pushed straight to main earlier (commit `04d0182`) before this branch was cut; included in this entry for session record-keeping.

### Feedback button reposition (`scripts/FeedbackOverlay.gd`, pushed to main directly)
The persistent bottom-right "Feedback" button (added in #58) was overlapping the StartMenu version label ("match3 prototype  •  Round 1+") and any other bottom-edge HUD. Added `BUTTON_BOTTOM_INSET = 36.0` and applied it to both the button and the toast position. Button now sits at y=734 (was 758), clearing the 32-px version-label strip with a 4-px gap. Stacking the toast above the button uses the same inset.

### Blackout bottom-row overlay (`scripts/BombDefuseZone.gd`, `CLAUDE.md`)
The Blackout boss already had a working bottom-row auto-pop loop (`Board._pop_blackout_bottom_row` runs in the cascade loop), but the bottom row had no visual indicator — players couldn't see the "clearance zone." Generalized `BombDefuseZone` to also activate during Blackout: extracted `_is_active()` returning true for `BOSS_BOMB_TILES` or `BOSS_BLACKOUT`, and both `_process` / `_draw` gate on it. Same green pulsing strip + arrows as Minefield — visual is identical, so the metaphor reads consistently across both bosses.

### Web tofu fixes (`scenes/Main.tscn`, `scripts/Main.gd`, `scripts/RoundIntro.gd`)
Two glyphs in the boss alert weren't rendering in the itch.io web build (Godot's bundled web font has limited Unicode coverage):
- Close button `✕` (U+2715 dingbat) → `×` (U+00D7 Latin-1 multiplication sign) in `scenes/Main.tscn`. Same look, universally supported.
- Warning prefix `⚠ BOSS` and `⚠ Upcoming Boss` → `[!] BOSS` and `[!] Upcoming Boss` in `Main.gd` and `RoundIntro.gd`. ASCII-only, scans as a warning.

Extended the CLAUDE.md web-font note (line 47) to call out the broader "any glyph above U+00FF risks tofuing on web" rule and document the known-bad set + safe replacements. Updated the F-004 historical note to reflect the new shared `_is_active()` gate.

### Files touched
5 files, +14/−8: `scripts/BombDefuseZone.gd`, `scenes/Main.tscn`, `scripts/Main.gd`, `scripts/RoundIntro.gd`, `CLAUDE.md` (+ direct-to-main `scripts/FeedbackOverlay.gd` button reposition earlier in the session).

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

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Tommy] May 16, 2026 — Advertise /tf in CLAUDE.md

Follow-up to #63. The `/tf` command shipped with that PR (`.claude/commands/tf.md`), but the announcement was only in CHANGELOG.md. Added a one-line bullet to CLAUDE.md's Session Protocol so the always-loaded context surfaces the command for both devs, not just whoever happens to read the changelog. `RunData.VERSION` 0.63 → 0.64.

---

## [Tommy] May 16, 2026 — Tester feedback batch through 2026-05-16 21:43

Addressed both actionable rows in the feedback sheet from 2026-05-15 21:21:38 → 2026-05-16 21:43:05. Branch `feature/tester-feedback-2026-05-16`. Also introduced the new `/tf` slash command (`.claude/commands/tf.md`) that automates this triage flow — pulls the sheet, filters by the memory cutoff, prompts per row with multiple-choice questions.

### Buffer joker gated to Reckless ownership (`scripts/Shop.gd`, `scripts/Jokers.gd`)
Tommy: "the buffer joker makes no sense, does not seem useful." Saw it in the Shop at ante 1 R2 with no jokers owned. Buffer is a 95g rare passive that only does anything when Reckless is also owned — it intercepts Reckless's first matchless-commit each round so the swap reverts (free) instead of being committed. Without Reckless, Buffer is silently dead weight. Fixed in `Shop._combined_pool` by skipping Buffer from the offer pool unless `joker_slots` already contains `reckless`. Rewrote Buffer's description to spell out the dependency and the per-round swap savings.

### Jelly boss layers per cell scale with ante (`scripts/RunData.gd`, `scripts/Board.gd`, `scripts/Main.gd`, `CLAUDE.md`)
Tommy: "the multi layer jelly boss is too hard early game. the player isnt powerful enough yet for it." Ante 1 R3 boss with no jokers and 5 swaps left, stuck at jelly 12/15. Root cause: the constant `JELLY_LAYERS_BOSS = 3` applied flat across all antes — 5 cells × 3 layers = 15 layer-clears with zero engine. Added `RunData.jelly_boss_layers_for_ante(ante) -> clampi(ante, 2, 3)` and routed both the spawn site (`Board.spawn_jelly_tiles`) and the target-computation site (`Main._apply_boss_modifiers` BOSS_JELLY branch) through it. Ante 1 now uses 2 layers per cell (= 10 layer-clears for 5 cells), ante 2+ stays at the previous 3. Mirrors the Minefield bomb-count ramp `clamp(ante, 1, 3)` and the Drought wave-threshold ramp. CLAUDE.md's Layered Jelly blurb updated to reflect the helper.

### Files touched
4 GDScript files + 2 docs: `scripts/Shop.gd`, `scripts/Jokers.gd`, `scripts/RunData.gd`, `scripts/Board.gd`, `scripts/Main.gd`, `CLAUDE.md`. Plus `.claude/commands/tf.md` (new) and the memory cutoff bump in `~/.claude/.../memory/reference_feedback_sheet.md`.

---

## [Tommy] May 15, 2026 — Tester feedback fixes batch 1

Addressed every actionable row in the feedback sheet through 2026-05-15 21:21:38 (test entries skipped, voucher-reroll idea captured in FUTURE_IDEAS.md). All on `feature/feedback-fixes-may15`. Sets up a new wrapup convention: the timestamp cutoff lets future sessions tell which rows have already been processed.

### Score round-in-ante ramp shrunk (`scripts/RunData.gd`, `CLAUDE.md`)
Tommy: Score target jumped from 400 → 500 between R1 and R2 of ante 1 even though he didn't pick Score. Root cause: Score was the only win condition multiplying its target by the round-in-ante factor `[0.8, 1.0, 1.25]` on top of the pick-bump — every other condition only scales by picks. Shrunk to `[0.9, 1.0, 1.1]` so unpicked Score barely drifts within an ante while still leaving a small ramp.

### Super Activation gated by shape-joker ownership (`scripts/RunData.gd`, `scripts/Main.gd`)
Tommy: got offered WIN_SUPER_ACTIVATION at RoundIntro with zero shape jokers. Root cause: `Board._plan_super_candy_spawns` only produces super candies for shape categories the player owns a joker for (line 2074) — without any shape joker, supers literally cannot spawn, making the condition unwinnable. Added `RunData.has_super_source()` (true if any joker is in `shape_4`, `shape_5`, `shape_intersection`, or `shape_square`), and erase WIN_SUPER_ACTIVATION from both `eligible_alt_pool()` (covers RoundIntro + roll_alt_offer) and the boss-round random pool in `Main._consume_pending_win_condition` when it returns false.

### Greed Token interest display (`scripts/Main.gd`)
Tommy: at 75g with Greed Token, the round-end summary said "+10 gold (interest on 75g)" but expected +12 (10 × 1.25 floored). The actual `RunData.add_gold` call already applied `gold_gain_multiplier()`, so the player's gold WAS bumping by 12 — but the result text used the pre-multiplier `interest` value. Folded the multiplier into `interest` itself so what's added and what's displayed match.

### Item hover tooltips (`scripts/Main.gd`, `scripts/Shop.gd`, `scenes/Main.tscn`, `scenes/Shop.tscn`)
Tommy: items in the right-side HUD panel had no descriptions. Wrapped each rendered line in BBCode `[hint=description]…[/hint]` and flipped `mouse_filter` from IGNORE → STOP on both ItemsLabel nodes so RichTextLabel hover detection actually fires. Shape-multiplier rows fold contributions from the color's Boost item + any Sweet Glaze copies into one hint; non-shape items use the catalog `description` field directly. Same treatment applied to Shop's right-side items summary for consistency.

### Spawn-tilt rows show shape icons (`scripts/Main.gd`, `scripts/Shop.gd`)
Tommy: "Square Tilt" etc. rendered as plain text in the HUD items panel, even though Square Boost rows render the actual shape icon. Switched the tilt line format to `<icon> Tilt +N% spawn` using `GameUI.shape_icon_bbcode(tile_type, 22)` — matches the Boost row's visual treatment. Shop offer cards already showed icons via `_refresh_card`, no change needed there.

### Voucher reroll → FUTURE_IDEAS.md
Tommy idea: give players a way to swap out the ante voucher offer (currently the offer is locked once `ante_voucher_id` rolls in `start_new_run` / `advance_round` and shows across all 3 shops in the ante with no way to refresh). Captured under Vouchers as backlog.

### Feedback-sheet processing protocol (`~/.claude/.../memory/reference_feedback_sheet.md`)
Added a "Processing protocol" section + `last_processed_timestamp: 2026-05-15 21:21:38` cutoff to the memory file. Next session reading the sheet should only consider rows with a strictly newer Timestamp. CHANGELOG entries should also call out the timestamp range so the cutoff is recoverable from git if memory is wiped.

### Files touched
6 files, GDScript + scenes: `scripts/RunData.gd` (VERSION bump + `has_super_source` + Score ramp), `scripts/Main.gd` (interest display + boss-round super gate + items HUD rewrite), `scripts/Shop.gd` (items summary rewrite), `scenes/Main.tscn` (ItemsLabel mouse_filter), `scenes/Shop.tscn` (ItemsLabel mouse_filter), `FUTURE_IDEAS.md` (voucher-reroll entry), `CLAUDE.md` (Score ramp note).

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

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

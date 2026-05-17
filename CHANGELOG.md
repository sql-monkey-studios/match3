# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Tommy] May 16, 2026 — Tester feedback batch through 2026-05-16 22:32

Second feedback batch this session. Covers rows from 2026-05-16 21:43:05 → 2026-05-16 22:32:55. Branch `feature/tester-feedback-2026-05-16-2`.

### Cotton Candy boss spawn-vs-win race fixed (`scripts/Board.gd`)
Tommy: "i destroyed the last cotton candy, but it was the same turn that a new one was due to spawn. so, it got destroyed, then a new one spawned, and i had to keep playing. this is unforgiving." Root cause: `_spread_one_cotton_candy` fires inside the match-classification loop (around line 1821), BEFORE `cotton_candy_destroyed.emit` near line 2005. On the wave that destroyed the final cotton candy, the spread would bump `cotton_candy_target` by 1 first and the destroy emit would land at `(target - 1)` instead of `target`, so Main's win check failed. Fixed by deferring the spread accumulator drain: line 1821-1825 now only increments `_spread_cc_match_count` without spawning; the actual `_spread_one_cotton_candy` call moved to right after the destroy emit, gated on `RunData.cotton_candy_destroyed < RunData.cotton_candy_target`. Cleared the final cotton candy this wave → spread is skipped, win triggers immediately.

### Super Activation target lowered (`scripts/RunData.gd`)
Tommy: "super candy boss early game feels too hard." Was actually the WIN_SUPER_ACTIVATION condition, not a boss (Tommy at ante 2 with 2/5 supers, 9 swaps left). Lowered `BASE_SUPER_ACTIVATIONS` 4 → 3 so the ramp becomes ante 1 = 3 / ante 2 = 4 / ante 3 = 5 / etc. `SUPER_ACTIVATIONS_PER_ANTE` unchanged at 1.

### Wild supercandies idea → FUTURE_IDEAS.md
Tommy: "supercandies should be wild. makes play smoother." Logged under Items / Mechanics rework with the full edge-case list (Blackout interaction, collect-color attribution, sweet glaze/shape mult, square anchor color resolution, super-on-super promotion) so the design calls can be made before any code lands. Not in this batch.

### Files touched
2 GDScript files + docs: `scripts/Board.gd`, `scripts/RunData.gd`, `FUTURE_IDEAS.md`, `CHANGELOG.md`, plus the memory cutoff bump in `~/.claude/.../memory/reference_feedback_sheet.md`. `RunData.VERSION` 0.64 → 0.65.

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

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

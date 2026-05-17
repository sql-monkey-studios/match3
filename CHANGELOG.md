# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Tommy] May 17, 2026 — Tester feedback batch through 2026-05-17 00:11

Third tester-feedback batch this session. Covers rows from 2026-05-16 23:03:25 → 2026-05-17 00:11:16. Branch `feature/tester-feedback-2026-05-17`. All five rows are 0.65 builds (the version that just shipped).

### Bomb emoji → `[B]` (`scripts/Main.gd`)
Tommy: "bomb icon in top left HUD for bomb mode in UI doesn't render- another unicode issue?" Yes — `💣` (U+1F4A3 emoji) doesn't render on the itch.io web build. Replaced with ASCII `[B]` in `_refresh_bomb_label`, matching the `[!]` warning pattern used elsewhere.

### Bomb boss target lowered (`scripts/Main.gd`)
Tommy: "bomb boss too storng early game- maybe 2 instead of 3". Tommy ran out of swaps on ante 1 at 1/3 defused. Lowered the `_apply_boss_modifiers` BOSS_BOMB_TILES branch from `bombs_to_defuse = 3 + (ante - 1) * 2` to `2 + (ante - 1) * 2`. Ante 1 = 2 / ante 2 = 4 / ante 3 = 6. Per-ante slope unchanged. Companion to the initial-bomb-count scaling (already `clamp(ante, 1, 3)`).

### Big Pop target lowered (`scripts/RunData.gd`)
Tommy: "big pop way too hard early game". Lowered `BASE_BIG_POP` 10 → 6. Per-ante slope unchanged (2). Ramp: ante 1 = 6 / ante 2 = 8 / ante 3 = 10.

### Sugar Rush activation flow restored (`scripts/Main.gd`, `scripts/RunData.gd`)
Tommy: "sugar rush doesn't work- no way to activate it." Root cause: PR #65 hid the SugarRushButton entirely thinking it was an info-only disabled badge, but it was actually the only activation path. AND `apply_purchase` was granting 3 charges immediately at purchase time, leaving the "1x sugar_rush" inventory entry permanently with no consume path. Two fixes:
- Moved `sugar_rush_charges += 3` OUT of `RunData.apply_purchase` (so buying just adds to inventory, no auto-grant).
- Restored `_refresh_sugar_rush_button` as a real USE button: visible + enabled when `count_consumable("sugar_rush") > 0` AND `sugar_rush_charges == 0`; hidden when charges > 0 (the LeftItemsLabel ×N badge still shows active state). Click handler consumes one from inventory and grants 3 charges, routing through `_on_consumable_used` for the standard refresh + mid-round save. Now consistent with Cherry Pick / Barrel Roll / etc.

### Blackout SCORE-only gate fixed for real (`scripts/Main.gd`, `CLAUDE.md`)
Tommy: "blackout boss is supposed to only have the classic score win condition. i got best cascade." Confirmed PR #65's fix was dead code — `_consume_pending_win_condition` read `RunData.current_boss_id`, but [Main.gd:123](scripts/Main.gd:123) calls it BEFORE [Main.gd:139](scripts/Main.gd:139) copies `ante_boss_id → current_boss_id`. The check always saw `""`. Switched both the Rainbow-erase guard (which had the same bug from #62 era) and the SCORE-force gate to read `RunData.ante_boss_id` instead (set during `_roll_boss` at run start / ante crossing, so reliably populated by round entry). CLAUDE.md Blackout blurb updated with the `ante_boss_id` vs `current_boss_id` caveat.

### Files touched
2 GDScript files + docs: `scripts/Main.gd` (bomb emoji + bomb target + Sugar Rush button/handler + Blackout guards), `scripts/RunData.gd` (BASE_BIG_POP + apply_purchase Sugar Rush removal), `CLAUDE.md`, `CHANGELOG.md`, plus the memory cutoff bump.

---

## [Tommy] May 16, 2026 — Tester feedback batch through 2026-05-16 23:03

Second feedback batch this session, expanded twice mid-flight with additional sheet passes + verbal score-curve feedback. Covers rows from 2026-05-16 21:43:05 → 2026-05-16 23:03:25. Branch `feature/tester-feedback-2026-05-16-2`.

### Cotton Candy boss spawn-vs-win race fixed (`scripts/Board.gd`)
Tommy: "i destroyed the last cotton candy, but it was the same turn that a new one was due to spawn... this is unforgiving." Root cause: `_spread_one_cotton_candy` fires inside the match-classification loop (around line 1821), BEFORE `cotton_candy_destroyed.emit` near line 2005. On the wave that destroyed the final cotton candy, the spread bumped `cotton_candy_target` by 1 first and the destroy emit landed at `(target - 1)` instead of `target`, so Main's win check failed. Fixed by deferring the spread accumulator drain: the match-loop site now only increments `_spread_cc_match_count`; the actual `_spread_one_cotton_candy` call moved to right after the destroy emit, gated on `RunData.cotton_candy_destroyed < RunData.cotton_candy_target`.

### Super Activation target lowered (`scripts/RunData.gd`)
Lowered `BASE_SUPER_ACTIVATIONS` 4 → 3. Ramp now ante 1 = 3 / ante 2 = 4 / ante 3 = 5.

### Rainbow HUD: completed colors disappear + wrap fix (`scripts/Main.gd`)
Tommy: "the 4/4 and [x] split into 2 diff lines" and "can we make it so once a certain candy type requirement is met, it disappears from the list?" Rewrote `_refresh_rainbow_label` to (a) skip color chips whose count >= target, removing them from the rendered list entirely; (b) wrap each remaining chip in `[nobr]...[/nobr]` so a narrow HUD can't split count from its color cell. When all 6 colors complete, label reads "Rainbow complete [x]" until the win check fires.

### LeftItemsLabel hover descriptions (`scripts/Main.gd`, `scenes/Main.tscn`)
Tommy: "when i hover over items that i own during a round of play, their descriptions dont pop up." Right-side ItemsLabel already had `[hint=...]` BBCode from PR #62, but the LEFT-side LeftItemsLabel (consumables, Sugar Rush charges, Sticky / Gravity Wedge / Wax / Polished status, Banked Swaps) rendered plain text. Refactored `_refresh_left_items_label` to wrap each line via a new `_wrap_hint(body, desc)` helper. Catalog items pull `Items.by_id(id).description`; cross-system statuses (Polished / Banked Swaps / Wax) use inline descriptions because they're not single-item entries. Scene-side, switched `LeftItemsLabel.mouse_filter` 2 (IGNORE) → 0 (STOP) to enable hover detection.

### Blackout boss description (`scripts/Bosses.gd`)
Tommy: "the description of blackout should include that you can make them go away if they reach the green zone." Appended "Tiles of that color clear when they fall into the green bottom-row zone." Documents the bottom-row pop mechanic added in PR #60 that wasn't reflected in the catalog description.

### Cascade Chain target lowered (`scripts/RunData.gd`)
Tommy: "cascade chain mode should be a bit easier." Lowered `BASE_CASCADE_EVENTS` 10 → 7. Ramp now ante 1 = 7 / ante 2 = 10 / ante 3 = 13.

### Sugar Rush info-button removed (`scripts/Main.gd`)
Tommy: "sugar rush isn't selectable from the side hud. the button is greyed out." Was WAI — the button was a disabled info badge because Sugar Rush auto-consumes per swap. Simply hid the button entirely; the active charge count already surfaces via LeftItemsLabel.

### Blackout boss restricted to WIN_SCORE (`scripts/Main.gd`)
Tommy: "when blackout gets combined with cotton candy, the user gets locked up pretty quickly, most matches get blocked. i propose that blackout, at least for now, should only be played with the score win condition." Confirmed Tommy's secondary concern — blackout bottom-row pops ALREADY score via `_pop_blackout_bottom_row → _score_wave` ([Board.gd:2984](scripts/Board.gd:2984)) — so just the pool gate is needed. In `_consume_pending_win_condition`, when `current_boss_id == BOSS_BLACKOUT` or `BOSS_MULTI_DEBUFF`, force `WIN_SCORE` regardless of the random pool. Multi-Debuff bundles blackout-color + reduced swaps + gold drain on endless antes so the same gate applies. The earlier `pool.erase(WIN_RAINBOW)` line is now redundant under this branch but kept harmless (Rainbow exclusion also covers any future codepath that doesn't go through this gate).

### Hint-underline UX → FUTURE_IDEAS.md
Tommy: "some of the text in my items left in the top left has those little red-dashed typo underlines under it." Confirmed these are Godot's `RichTextLabel [hint=]` BBCode visual indicator (dotted underline = hoverable). Not a bug, but reads as spellcheck. Logged under a new UI polish section with three options to evaluate (theme override / custom tooltip widget / different BBCode wrapper).

### Score curve smoothed (`scripts/RunData.gd`)
Verbal feedback: ante 1 R1 score target was 450 — Tommy expected 300. Couldn't lower just the first ante without creating a discontinuity at the ante 1 → ante 2 boundary, so rescaled the whole curve: `ANTE_BASE_TARGETS = [500, 900, 1600, 2800, 5000, 8500, 14000, 23000]` → `[334, 600, 1100, 1900, 3300, 5700, 9700, 16000]`. New ante 1 ramp: R1=300, R2=334, R3=367. Ante 2 R1=540, ante 3 R1=990, etc. Inter-ante growth ratio held at ~1.7×. Wave Score and Cascade Score (computed as 0.25× and 0.50× of the same curve) move proportionally.

### Logged to FUTURE_IDEAS.md (not in this batch)
- **Wild supercandies** (Tommy: "supercandies should be wild. makes play smoother.") — under Items / Mechanics rework, with the edge-case list.
- **Easier swap-pool access** (Tommy: "it should be easier for the player to find ways to increase their swap pool.") — under Vouchers/design backlog with a list of available levers.
- **Gold-scaling chips/mult joker** (Tommy: "joker that slightly adds either to your base chips or mult based on how much gold you have.") — under Jokers.
- **"Only one match available" highlight** (Tommy: "if there's only 1 available match to make, maybe highlight it for the player? candy crush does this.") — folded into the Color Sense stuck-hint rework idea.

### Files touched
5 GDScript files + 1 scene + 2 docs: `scripts/Board.gd`, `scripts/RunData.gd`, `scripts/Main.gd` (rainbow HUD + LeftItemsLabel hints + Sugar Rush hide + Blackout boss SCORE gate), `scripts/Bosses.gd`, `scenes/Main.tscn`, `FUTURE_IDEAS.md`, `CHANGELOG.md`, plus the memory cutoff bump in `~/.claude/.../memory/reference_feedback_sheet.md`. `RunData.VERSION` 0.64 → 0.65.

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

# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Tommy] May 18, 2026 — /tf writes resolutions back to feedback sheet

Austin extended the tester feedback sheet with two new columns (`Dev notes` for in-sheet human commentary before triage, `Resolved?` TRUE/FALSE flag). Added a third (`Resolution notes`) and wired `/tf` to write back to it after a feedback batch ships, so the sheet itself becomes a per-row audit trail of what changed in response to each player report — not just the timestamp cutoff in memory.

### Apps Script web app (`tools/feedback_sheet/mark_resolved.gs`)
Bound to the feedback sheet, deployed as an anonymous Web app. POST `{updates: [{timestamp, resolution}, ...]}` flips `Resolved?` to TRUE and writes the resolution string into `Resolution notes` for each matching row. Legacy payload `{timestamps: [...]}` still accepted (no notes). GET returns help text; GET `?debug=1` returns the last POST's parsed body + detected columns + write attempts, stored in `PropertiesService` on every execution — used during bring-up to diagnose why the resolution column appeared to silently skip writes (turned out to be CSV export cache, not a script bug).

### /tf Step 7 + Step 8.5 (`.claude/commands/tf.md`)
Step 7 now captures a one-line CHANGELOG-style resolution note as each row is actioned (under ~120 chars, examples included in the skill doc). Step 8.5 POSTs the batch as `{updates: [{timestamp, resolution}, ...]}` and verifies via cache-busted CSV re-fetch. The skill also reads `Dev notes` during pre-triage now — commentary from Austin or Tommy on a row can change the call (e.g. "won't fix" biases toward Skip).

### Gotchas baked into the reference memory
- **Anonymous POST returns Drive 404 HTML even on success** — Apps Script's redirect lands on a URL that 404s for unauthenticated curl, but the script body already executed server-side. `/tf` must verify via CSV re-read, not by parsing the HTTP response.
- **CSV export caches aggressively** — without a cache-buster (`&_=$(date +%s)`) the export returns stale data for ~30s+ after a write, making fresh writes look like silent failures.

### Files touched
2 files committed: `tools/feedback_sheet/mark_resolved.gs` (new, ~70 lines), `.claude/commands/tf.md` (Step 7 + Step 8.5 + column documentation). Plus `~/.claude/.../reference_feedback_sheet.md` (out-of-repo memory) updated with the endpoint URL, new column descriptions, and both gotchas. No game code touched; no `RunData.VERSION` bump needed beyond the existing 0.70 (which matches the next PR slot).

---

## [Tommy] May 18, 2026 — How to Play modal on the start menu

Added a "How to Play" button to the StartMenu between Continue and Debug Menu. Click it and a centered modal pops up with a one-page primer: the goal (beat 8 antes), a round's loop (swap → match → score → cascade), super candies, the shop, bosses, and a few tips. Background dim catches clicks to close; "Got it" button at the bottom; modal lives on its own CanvasLayer so a second click on the button while it's open is a no-op (guard via `_how_to_play_layer`).

Content kept ASCII / Latin-1 only — emoji and Unicode geometric shapes tofu on the itch.io web build (see CLAUDE.md "more broadly: any glyph above U+00FF risks tofuing" note). Em-dash —, middle-dot ·, bullet •, and × are all confirmed-rendering and used freely.

`RunData.VERSION` 0.67 → 0.70 (skipped 0.69 because PR #69 / `/ship` merged into main during this branch's lifetime; the convention is "VERSION = next-PR-number at wrapup time" and the next number after #69 is #70).

### Files touched
1 GDScript file + version bump + changelog: `scripts/StartMenu.gd` (button + modal + content string), `scripts/RunData.gd` (VERSION).

---

## [Tommy] May 18, 2026 — /ship slash command

New Claude Code slash command at `.claude/commands/ship.md`. Runs the full ship-this-branch flow in one shot: pre-flight (confirm on a feature branch) → wrapup (defer to `/wrapup`) → commit any wrapup edits → push → create/refresh PR → check `mergeStateStatus` and squash-merge with `--delete-branch` → checkout main + pull + delete local branch. Halts on `DIRTY` / `BLOCKED` / wrapup `⚠️ Needs Attention` so manual review isn't bypassed. First test of the command is this very wrapup — dogfooded its own ship.

### Files touched
1 new docs/tooling file: `.claude/commands/ship.md`. No code changes; no VERSION bump expected because the command itself doesn't ship to players.

---

## [Tommy] May 18, 2026 — Wild supercandies

Tommy May 16 feedback ("supercandies should be wild. makes play smoother.") shipped. Every super candy created from a shape match (4-in-a-row, 5-in-a-row, intersection, 2×2 square) is now also a wildcard in match detection — it extends any adjacent color's line via the same pathway as the existing Wildcard Candy item. Recycled the wildcard plumbing in `BoardMatcher` + `_score_wave`; rewrote the line scanner to fix a latent bug exposed by auto-spawned wildcards.

### Tile.mark_super now sets is_wildcard=true (`scripts/Tile.gd`)
`mark_super` flips both `is_super` and `is_wildcard` true; `clear_super` clears both for symmetry. `_draw_wildcard_wedges()` (interior rainbow wedges + white center dot + hex outline) extracted from `_draw_wildcard()` so supers can reuse the wildcard interior without the white halo (which would clash with the yellow super glow). The super branch in `_draw` renders glow + wedges and skips the colored shape glyph entirely — players read the super's effect from the joker description in the hover tooltip (`Board.super_candy_hovered`), not from a shape color. Blackout-color X overlay is now skipped for any wildcard tile.

### Cleaned up super-spawn site (`scripts/Board.gd`)
The conditional wildcard-anchor branch in `_resolve_cascade`'s `spawn_plan` loop simplified — always `set_type(int(info.type))` before `mark_super`. Non-wildcard anchors no-op the set_type (anchor already matched that color); wildcard anchors get the underlying color pinned for the rare chain-activation-out-of-group scoring case. The `set_wildcard(false)` call is gone since `mark_super` flips it back true anyway.

### Spawn-cascade chain (`scripts/Board.gd`)
A freshly-spawned super sitting at its anchor cell may already be aligned with same-color neighbors (treating itself as a wildcard). Without intervention, gravity runs first and pulls the super out of alignment to fill the just-popped holes. Fix: after the `mark_super` loop, run `BoardMatcher.find_all_matches`; if any cell in `spawn_plan` is in the result set, set `defer_gravity_for_spawn = true` and skip gravity + refill for this iteration. `cascade_depth` still increments, so the chain counts as a cascade for scoring / Cash Cascade / Mult Lock / Compound Sweetness. The new match goes through the normal scoring path with the super contributing as a wildcard (resolved color from `cell_colors`).

### BoardMatcher._scan_line_runs rewritten (`scripts/BoardMatcher.gd`)
Tommy bug: column `[X, S, +, +]` — swapped a `+` into the gap, expected `S + +` to match. Didn't. Root cause: the old single-pass greedy scanner glued the wildcard `S` to `X`'s color run, then the first `+` color-mismatched and ended the run. The trailing wildcard stayed with the failed run; the right-side `+ +` was only length 2 and didn't emit. Documented behavior pre-PR: "intentionally non-backtracking" — fine when wildcards were $25 player-placed, broken when they auto-spawn at anchors. Rewrote `_scan_line_runs` as a pivot scanner: each non-wildcard tile pivots and walks left/right collecting wildcards + same-color tiles; first run to emit (length ≥ 3, left-to-right) claims its cells; subsequent pivots skip claimed cells. A wildcard at the boundary of a failed run re-attaches to a valid run on the other side. Pure-wildcard runs still don't match. Trade-off: a wildcard between two valid same-orientation runs of different colors goes to the LEFT run only — keeps scoring color attribution deterministic and avoids `classify_match_shapes` union-find merging cross-color runs into one wonky-color component.

### Carryover synergies (no code change needed)
- **Blackout boss:** wild supers bypass the blackout-color check. Positive — gives players a tool against Blackout.
- **Collect-color / Rainbow win conditions:** wild supers credit toward the GROUP's resolved color via existing `_scoring_color_for` + `cell_colors`, not their underlying type.
- **Sweet Glaze, shape multipliers:** keyed on resolved color through the same path.
- **Sniper / Echo / Mult Lock / Patience is Key:** all read `is_super`, unchanged.
- **Cherry Pick / Barrel Roll / Chromatic Bomb / Re-shuffle / Bomb spawn / Cotton Candy spread:** all skip via `is_super or is_wildcard`. No double-handling.
- **Save/load migration:** old saves with a super marked `wc=false` will (on load) call `mark_super` which sets `is_wildcard=true`. Benign — resumed runs get the new wild-super behavior.

### Files touched
3 GDScript files + docs: `scripts/Tile.gd` (mark_super wildness + wedge rendering helper), `scripts/Board.gd` (super-spawn site cleanup + spawn-cascade defer-gravity), `scripts/BoardMatcher.gd` (pivot-based line scanner), `CLAUDE.md` (Non-Obvious Mechanics blurbs: Super candies are wild, Spawn-cascade chain, updated Wildcard candies pivot-scan note), `FUTURE_IDEAS.md` (wild-supercandies entry removed — shipped), `RunData.gd` (VERSION 0.66 → 0.67).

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

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

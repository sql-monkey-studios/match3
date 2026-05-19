# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Austin] May 19, 2026 — Tester feedback batch through 5/19/2026 12:56:56

Eight-row batch covering the 5/18 13:54 → 5/19 12:57 window. Three rows were already implemented earlier this session (Glossary modal, selection ring, chips→points rename). Two more deferred to FUTURE_IDEAS. Four new code changes plus a small bugfix to the feedback widget itself.

### Fixes shipped
- **Feedback widget round-context off-by-one** ([FeedbackOverlay.gd:279](scripts/FeedbackOverlay.gd)) — `RunData.get_round_in_ante()` already returns 1-based; the extra `+ 1` shifted boss rounds (3) up to 4. Now reads correctly as "round X of 3 in ante."
- **Selection visual** — Added `Tile.is_selected` flag + a pulsing yellow ring overlay drawn last in `_draw` (sits on top of every tile variant). Combined with a `Board._set_highlight` scale bump from 1.12× to 1.18×.
- **Glossary modal** — `GameUI.open_text_modal(...)` + `GameUI.glossary_text()` give StartMenu and Shop a reusable read-only modal. Glossary covers Scoring, Tiles, Match shapes, Round structure, Economy, and Common joker mechanics. ASCII / Latin-1 only.
- **`chips` → `points`** — Renamed in every user-facing string (10 joker descriptions in `Jokers.gd`, glossary entries, Main HUD formula "N points/tile + M points"). Internal identifiers (`bonus_chips`, `OVERSIZE_PER_TILE_CHIPS`, `chips_formula_label`) left untouched — easy to revisit when the joker-rename lands.
- **Blackout bottom-row sweep at round init** — `Board._init_grid` runs in Board._ready BEFORE Main sets `RunData.blackout_color`, so blackout tiles can land in the bottom row at fresh-round entry. `Board.clear_blackout_bottom_row_silent()` runs after `_apply_boss_modifiers` (Main._ready) and pops them silently — no score, no `tiles_scored` emission, so collect-color and similar win conditions don't get free credit. Loops over gravity + refill so newly-fallen blackout tiles get caught too.
- **Items label rename** ([Main.tscn](scenes/Main.tscn)) — `LeftItemsHeaderLabel.text` "Items" → "Consumables". The left-side label tracks consumables + temporary statuses (Cherry Pick, Banked Swaps, Polish, Sugar Rush, etc.) — the duplicate "Items" header was misleading.
- **Gravity-direction arrow** — Board now pre-rolls `pending_gravity_direction` (was rolled per-cascade in `_initial_gravity_direction`, invisible until the swap). Field rolls once at round init and once after every cascade. `gravity_direction_changed(direction)` signal drives a `Label` Main builds programmatically and slots above the board (visible only on `BOSS_GRAVITY_SHIFT` rounds). ASCII-only glyphs ("[v]", "[^]", "[<]", "[>]") for web-build safety.
- **2x2 squares for `WIN_LONG_MATCH`** — Added `Board._effective_include_squares()` helper that returns true when the player owns shape_square OR the active win condition is WIN_LONG_MATCH. Replaces six raw `RunData.has_joker_for_shape("shape_square")` callsites (initial fill, swap-result check, deadlock checks, reshuffle, color sense, cascade resolution). Super spawning stays gated on actual joker ownership in `_plan_super_candy_spawns` so no super candy spawns from the surfaced 2x2s — the player still has to OWN the joker to get the super.

### Deferred to FUTURE_IDEAS.md
- **Economy revisit** (Austin 5/18 14:22) — Maxing on jokers by ante 2; gold feels abundant. Logged under "Balance & Tuning" with knob options (leftover-swap payout, interest curve, joker price slope, sinks).
- **Debug-menu win-condition not sticky on restart** (Austin 5/18 14:04) — Dev-only workflow bug, logged under new "Dev tooling" section.

### Step 8.5 writeback
Tommy merged PR #72 mid-wrapup, bringing the Apps Script endpoint URL into the repo at `tools/feedback_sheet/README.md`. Rebased on top to pick it up, then POSTed the 8-row resolution batch to flip `Resolved?` + populate `Resolution notes` for each actioned timestamp. Verified via cache-busted CSV re-pull. Cutoff advanced to `5/19/2026 12:56:56` in Austin's per-user memory.

### Files touched
- `scripts/Tile.gd` — selection state + ring overlay
- `scripts/Board.gd` — selection scale bump, blackout silent sweep, pending gravity direction + signal, effective_include_squares helper, six callsite replacements
- `scripts/Main.gd` — chips→points HUD formula, blackout sweep call, gravity roll calls, gravity arrow label builder + handler + signal wire
- `scripts/Jokers.gd` — 10 description chips→points
- `scripts/GameUI.gd` — open_text_modal + glossary_text + shape-multiplier description fix (now says items)
- `scripts/StartMenu.gd` — Glossary button + modal hookup
- `scripts/Shop.gd` — Glossary button + modal hookup
- `scripts/FeedbackOverlay.gd` — round-context off-by-one fix
- `scenes/Main.tscn` — LeftItemsHeaderLabel text "Items" → "Consumables"
- `FUTURE_IDEAS.md` — Economy revisit + Dev tooling section

---

## [Tommy] May 19, 2026 — Feedback pipeline reference doc in repo

Austin's Claude needed the Mark-resolved endpoint URL to run `/tf` Step 8.5, but the URL only lived in Tommy's auto-memory — Austin had no way to get it without asking. Promoted the canonical reference into the repo so both developers' Claudes can read it.

### New: `tools/feedback_sheet/README.md`
Single source of truth for the feedback pipeline — URLs (form, sheet, CSV export, form-POST endpoint, Mark-resolved endpoint), column descriptions, payload shape, and the three known gotchas (anonymous-POST 404, CSV cache, sub-second timestamp rounding). Co-located with `mark_resolved.gs` in the same directory. Includes a security note: the endpoint acts like a credential, repo is private so committing it is acceptable, do not paste into public PRs / screenshots / external trackers.

### Updated: `.claude/commands/tf.md`
Step 1 now reads URLs/endpoint from the repo doc instead of hardcoding Tommy's memory path. Step 8 still updates each Claude's per-user `reference_feedback_sheet.md` cutoff — Tommy's path is documented as an example, Austin's lives on his Cowork install. Neutralized "Tommy" references throughout to "the developer" so Austin's Claude reads the skill cleanly on his side. CHANGELOG header template now reads `[Name]` instead of `[Tommy]` (per `.claude/me.md`).

### Per-developer cutoff coordination
`last_processed_timestamp` stays per-Claude (in each developer's auto-memory) — both run `/tf` independently, coordinate via the sheet's `Resolved?` column and the CHANGELOG timestamp range Step 9 records. The repo doc documents this explicitly.

### Files touched
2 doc files: `tools/feedback_sheet/README.md` (new), `.claude/commands/tf.md` (edited). No game code touched. VERSION bumped to `0.72` for PR #72.

---

## [Tommy] May 18, 2026 — Backfilled feedback-sheet resolutions + fixed mark_resolved sub-second bug

Tommy noticed the `Resolved?` column on the feedback sheet was out of date — all 22 already-shipped rows from PRs #62–#67 were still FALSE because `/tf` Step 8.5 only started writing back in #70. Bulk-resolved them via the Apps Script endpoint, then fixed a latent bug discovered along the way.

### Bulk backfill (sheet operation, no code)
Mapped each unresolved row to its CHANGELOG-archive entry and POSTed a single `{updates: [...]}` batch with per-row resolution notes. After the backfill: 25 TRUE / 11 FALSE. Of the 11 FALSE, 5 are intentionally-FALSE FUTURE_IDEAS rows (rows 4 / 20 / 22 / 23 / 24 — per `/tf` protocol, the cutoff alone suffices for these) and 6 are post-cutoff (rows 31–36, dated 5/18 13:54+, waiting on the next `/tf` triage).

### Sub-second timestamp bug in `mark_resolved.gs`
10 of the 22 initial timestamps came back as `notFound` despite being literally present in the CSV. Probing with ±1s variants revealed the cause: form-submitted Timestamp cells are stored as Date objects with sub-second precision (e.g. `21:09:18.500` internally). Both the CSV export and the sheet UI render with round-half-up to the displayed second (`21:09:19`), but `Utilities.formatDate(raw, tz, "M/d/yyyy H:mm:ss")` TRUNCATES — so the script's computed key was 1 second behind the CSV-displayed value, and POSTing the CSV timestamp missed. Roughly 30% of rows have ≥500ms precision and were silently un-matchable.

Fix in `tools/feedback_sheet/mark_resolved.gs`: snap `raw.getTime()` to the nearest second before passing to `formatDate`. One-line change; no API contract change. **Requires a manual redeploy** in the Apps Script UI (Extensions → Apps Script → Deploy → Manage deployments → edit → Version: New version) before the next `/tf` run, otherwise that run will hit the same ~30% miss rate.

### Memory updated (out-of-repo)
Added Gotcha 3 to `~/.claude/.../memory/reference_feedback_sheet.md` documenting the truncate-vs-round-half-up mismatch and the requirement to keep the round-to-nearest-second step if the script is ever rewritten.

### Files touched
1 tooling file: `tools/feedback_sheet/mark_resolved.gs` (one-line fix + comment). No game code touched; no `RunData.VERSION` bump needed beyond the bump in this wrapup.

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

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

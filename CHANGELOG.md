# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Tommy] May 21, 2026 — Off-form playtest fixes: jelly damage on consumables, hint BBCode rendering

Off-form feedback from a friend who got to round 19: "the jelly rounds may need to be updated to remove jelly stacks on blocks that had their row cleared by the candy explosion" and "the hint on some levels looks to be showing some coding attributes." Two real bugs, both reproducible by reading the code. Two more reports (Row Clearer "sometimes doesn't trigger" + vertical-match super behavior) couldn't be diagnosed without joker context / a save — punted to the form going forward.

### Fixes shipped
- **Consumable cascades now damage jelly** ([Board.gd](scripts/Board.gd)) — Cherry Pick, Super Cherry Pick, Chromatic Bomb, Detonator, and Sugar Crusher all call `_pop_matches(...)` directly and skip the main cascade resolver, so they were destroying jelly tiles without peeling their layer. Added a `_damage_jelly_for_consumable(cells)` helper next to `_damage_jelly_at` (emits `jelly_layer_destroyed` + refreshes the overlay), and routed all five consumable destroy sites through it right after their `_pop_matches` call. The main `_resolve_cascade` path was already correct (line 2058) — only consumables were leaking.
- **Inventory hint tooltip BBCode** ([Main.gd:1049](scripts/Main.gd), [Shop.gd:367](scripts/Shop.gd)) — the shape-multiplier row was building `"[hint=%s]%s[/hint]" % ["\n".join(hint_parts), line_body]`. When `hint_parts` had 2+ entries (player owns Sweet Glaze AND a shape boost for the same color), the literal newline inside the `[hint=...]` attribute broke BBCode parsing and the raw `[hint=...]...[/hint]` markup rendered as visible text. Swapped the join separator to `" · "` (middle-dot, Latin-1 supplement — web-safe).

### Punted (need form data)
- **Row Clearer "once in a while doesn't trigger"** — traced the activation path top-to-bottom; supers in `matches` reliably hit `_activate_super_candy` → `_collect_row_destroys` → `extra_destroys` → `pop_cells`. No code-level bug found. Possible interaction with Sniper / Echo / Joker Polish / Mult Lock or a specific boss but can't reproduce without the joker loadout. Asking testers to use the form so the Context payload pins it down.
- **Vertical-match super "row rarely explodes"** — same investigation. Vertical 4-matches create shape_4 supers carrying whatever shape_4 jokers the player owns; if they only owned Row Clearer the super clears a row even when made via vertical match. Plausibly a perception issue rather than a code bug, but unconfirmed.

### Files touched
- `scripts/Board.gd` — `_damage_jelly_for_consumable` helper + 5 consumable destroy sites
- `scripts/Main.gd` — `[hint=...]` attribute separator (newline → ` · `)
- `scripts/Shop.gd` — same hint fix for the Shop inventory label
- `scripts/RunData.gd` — VERSION bump

---

## [Tommy] May 20, 2026 — Jory playtest fixes: win screen, reroll scaling, defuse-zone widening

Jory beat the game (first non-creator victory) over Slack on 5/19 — 21 jokers, reroll-cap snowball, basically auto-winning by ante 3. His feedback surfaced a missing win screen, a broken meta (reroll-cap voucher trivialized late-game shops), and a stuck-bomb problem at early-ante Minefield. Implemented the four high-priority items from the chat summary.

### Fixes shipped
- **Ante-8 win screen** ([Main.gd:622](scripts/Main.gd)) — root cause was the "Keep Going" button positioned at x=316..516 inside a 400-wide overlay, extending ~116 px past the panel's right edge. Jory clicked the still-centered "End Run" button and was dumped to the main menu without ever seeing the prompt. Fix widens the overlay to 640×360 only when entering the ante-8 win state, recenters it on the viewport, bumps the title to 28 pt gold, restyles primary_button as the muted "End Run" CTA on the left, and rebuilds `_keep_going_button` as a 220×56 green "Continue (Endless)" on the right. Title now reads `*** YOU BEAT THE GAME! ***` with a quick stat line (jokers owned, gold).
- **Reroll cost scales with ante** ([RunData.gd:effective_reroll_cost](scripts/RunData.gd)) — added `REROLL_BASE_PER_ANTE = 2`. Base now scales as `5 + (ante - 1) × 2`: ante 1 = 5g · ante 4 = 11g · ante 8 = 19g · endless ante 12 = 27g. Stable Rerolls still drops the per-reroll escalation but the per-ante base bump applies regardless, so the "1000+ gold, reroll at flat 5g forever" exploit no longer works. Updated voucher copy to "Shop rerolls no longer escalate within a visit. Every reroll costs the current ante's base amount."
- **Minefield defuse zone widens at early antes** ([Board.minefield_defuse_top_row](scripts/Board.gd), [BombDefuseZone.gd](scripts/BombDefuseZone.gd)) — bombs were getting stuck 1–2 rows above the bottom on ante 1–2 when the player had no jokers/consumables. Defuse zone now scales: antes 1–2 = bottom 3 rows (y=5,6,7), antes 3–5 = bottom 2 rows (y=6,7), antes 6+ = bottom 1 row (y=7, original behavior). `_check_bomb_defuses()` scans the full zone, and the matchless swap-into-zone commit at [Board.gd:514](scripts/Board.gd) reads the same helper so the player can push a bomb into anywhere in the zone (not just literal row 7).
- **Blackout clearance zone follows the same pattern** ([Board.blackout_defuse_top_row](scripts/Board.gd)) — antes 1–4 = bottom 2 rows, antes 5+ = bottom 1 row. `_pop_blackout_bottom_row` scans the multi-row zone; the round-init silent sweep loops it the same way. Wider blackout zone means up to 2 blackout tiles can pop per cascade at low antes — same per-tile score, just a faster flush.
- **BombDefuseZone overlay tracks both bosses** ([BombDefuseZone.gd](scripts/BombDefuseZone.gd)) — the green pulsing strip now resizes to match whichever zone is active. Reads `Board.minefield_defuse_top_row()` or `Board.blackout_defuse_top_row()` based on `current_boss_id`. Strip height scales with row count; pulsing border + downward arrows stay at the top edge of the zone.

### FUTURE_IDEAS additions ([FUTURE_IDEAS.md](FUTURE_IDEAS.md))
Five ideas from the Slack convo logged for later:
- **Adjacent-bomb auto-detonate** (Boss Round Ideas) — 3+ connected bombs detonate together as a Minefield variant. Companion to the defuse-zone widening; Jory's suggestion.
- **In-game stats overlay** (UI polish) — per-joker contribution, per-wave scoring breakdown, per-color tile counts. Jory: "not enough games do this."
- **Challenge / progression modes** (Systems to Build Later) — Balatro-style unlockable variants (jokerless run, no-consumables, unlock-jokers-as-you-play). Gated on real save persistence — itch.io is unreliable.
- **Mobile layout pass** (Systems to Build Later) — second `Main` layout for portrait / tall-landscape, deferred until a proper App Store / Play Store launch.
- **Freemium gate** (new "Distribution & Monetization" top-level section) — first 3 antes free / $5 unlock, the Pokermancer model Jory paid for the night before. Decision deferred — also captures Tommy's "free on itch, monetize a follow-up" alternative.

### Files touched
- `scripts/Main.gd` — widen overlay + restyle buttons on ante-8 win
- `scripts/RunData.gd` — `REROLL_BASE_PER_ANTE` constant + scaled base in `effective_reroll_cost`, VERSION bump
- `scripts/Vouchers.gd` — Stable Rerolls copy refresh
- `scripts/Board.gd` — `minefield_defuse_top_row()` + `blackout_defuse_top_row()` helpers, `_check_bomb_defuses` and `_pop_blackout_bottom_row` switched to range scans, matchless-commit path widened to read the helper
- `scripts/BombDefuseZone.gd` — per-boss helper lookup, dynamic strip height
- `FUTURE_IDEAS.md` — 5 new entries from Jory feedback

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

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

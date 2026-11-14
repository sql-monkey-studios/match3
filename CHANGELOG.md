# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Austin] Nov 13, 2026 - Idle valid-move hint replaces Color Sense (#92)

After 10 seconds of no input on a settled board (not mid-cascade, no consumable armed), the best available swap (largest resulting match) is highlighted with the existing pulsing overlay. Any click or key press, or a successful swap, clears it and restarts the timer. On by default; a checkbox on the Start Menu turns it off and is saved in `user://settings.cfg` (new `Settings.gd`), not in the run save. The Color Sense consumable is removed from the shop and the Main HUD. Old saves that still own one load fine: it is dropped and refunded 15g each. Tests: best-swap selection, grid left untouched, old-save migration, settings persistence (129 checks).

### Files touched
`scripts/Board.gd`, `scripts/BoardMatcher.gd`, `scripts/ColorSenseOverlay.gd`, `scripts/Settings.gd` (new), `scripts/Items.gd`, `scripts/Main.gd`, `scenes/Main.tscn`, `scripts/RunData.gd` (migration, VERSION 0.96), `scripts/StartMenu.gd`, `tests/suite.gd`, `CLAUDE.md`, `README.md`
## [Austin] Nov 13, 2026 — Bug batch from the game review (#79)

Fixes: null `_joker_hud` guard in `Main._process` during the Blackout init await; Quit/Debug-menu ignored while the board is busy (no half-cascade saves); shop's first roll saved (no free reroll by quit+Continue); Board round-scoped state (Buffer, Connoisseur, Spreading Cotton Candy, Wildcard charges) and Main's gold-drain and bomb counters now saved and restored (old saves still load); Stonks value resets when the last copy is sold; Interest Spike honours the Raised Interest Cap via `RunData.effective_interest_cap()`; Tight Deadline boss forces Score; Swap Anywhere is only consumed on a successful swap.

### Files touched
`scripts/Board.gd`, `scripts/Main.gd`, `scripts/Shop.gd`, `scripts/RunData.gd` (VERSION 0.87)
## [Austin] Nov 13, 2026 - Reflect-driven save + save_version (#88)

`RunData.save_game` / `load_game` no longer hand-list ~70 keys: they loop over `SAVED_FIELDS` using `get()`/`set()`, with `SAVE_KEY_OVERRIDES` (`_shop_state` -> `shop_state`), `SAVE_DEFAULTS` and `SAVE_MIN_VALUES` for the special cases. Saves now carry `save_version` (1; missing = 0) and `_migrate_save(data)` upgrades old dicts (v0 -> v1: `free_swap` -> `reckless`). Old saves written by the previous code load unchanged (verified by writing one with the old code and loading it with the new). Unknown extra keys are ignored. Behaviour change: `load_game` now rolls a boss/voucher only when the key is absent from the save (pre-vouchers / pre-boss-preview saves), not when it is present but empty. To persist a new RunData field, add it to `SAVED_FIELDS`.

### Files touched
`scripts/RunData.gd` (VERSION 0.94), `tests/suite.gd` (migration + unknown-key tests, 140 checks), `docs/agents/testing.md`
## [Austin] Nov 13, 2026 - Repeat-pick penalty shown on round cards (#91)

RoundIntro cards now show the repeat-pick difficulty factor (e.g. "x1.5 (picked twice)") with a tooltip explaining each pick grows the target 50%. Hidden when the factor is 1 (first pick, or Steady Hand). New `RunData.repeat_pick_factor(type)` is now used by `compute_target_for`, so display and math cannot drift; targets unchanged. Added tests.

### Files touched
`scripts/RoundIntro.gd`, `scripts/RunData.gd` (VERSION 0.95), `tests/suite.gd`

---

## [Austin] Nov 13, 2026 — Headless test harness + CI step (#78)

First automated tests for match3. `godot --headless --path . -s tests/run.gd` runs 122 checks: BoardMatcher (runs, L/T, wildcard pivot, blackout), BoardScorer formula, a RunData save/load round-trip over every field (a deliberately unsaved field fails it), and catalog invariants. `tests/run.gd` is a thin loader for `tests/suite.gd` because autoloads do not compile in a single `-s` file. CI runs it after the boot check and greps for script errors, since Godot exits 0 even when scripts fail to load.

### Files touched
`tests/run.gd`, `tests/suite.gd`, `.github/workflows/ci.yml`, `docs/agents/testing.md`, `scripts/RunData.gd` (VERSION 0.85)
## [Austin] Nov 13, 2026 — Honest descriptions (#80)

Text-only: descriptions now match the code for Streak (cap is 2x ante), Score Mirror (x1.25 on the wave base), Freeze Frame (rest of the cascade), Color Convert (pick TO colour, click a tile), Magpie (all on-board tiles of the super's colour), Color Hoarder (5th match included), Multi-Debuff (8 swaps), Layered Jelly (2 layers, 3 from ante 2), Gold Drain (50g round cap), Combo Seed / Multiplier Surge (need Cascade Bonus). CLAUDE.md: alt pool is 10 types; itch deploy is disabled (#81). Cash Cascade does not depend on Cascade Bonus, so it got no note.

### Files touched
`scripts/Jokers.gd`, `scripts/Items.gd`, `scripts/Bosses.gd`, `CLAUDE.md`, `scripts/RunData.gd` (VERSION 0.86)

---

## [Austin] Nov 13, 2026 — Hive setup: pickfight's agent workflow ported to match3

Replaced the old ad-hoc setup with pickfight's "hive" (Discord deliberately deferred). No gameplay code changed.

### Added
- **Atlas scaffolding** — `.atlas/manifest.json`, `docs/agents/{issue-tracker,triage-labels,planning,testing,tooling,domain}.md`, `docs/atlas-operators-guide.md`, Atlas workflow section in `CLAUDE.md`. The Atlas and mattpocock-skills plugins are already installed on this machine.
- **Team docs** — `docs/agents/team-memory.md` (the hive), `collaboration.md` (ownership, Touches, self-merge rules), `autotriage.md` (AT mode, triagemaster tkneeland, reviewer gate, succession; 2 accounts).
- **`tools/agents/`** — account-agnostic scripts ported from pickfight: triage watcher, auto-merge, `pf-ship.sh`, private ntfy channel (`pf-msg.sh`), usage beacon, succession, triagemaster self-check, dupe check, Windows supervisors. Local state in `~/.claude/m3/<handle>/` so it never mixes with pickfight's.
- **`.claude/settings.json`** — SessionStart hook (`pf-hive-join.sh`) and status line.
- **`.github/workflows/ci.yml`** — import + boot check on every PR (the check merges wait for).
- GitHub labels: `needs-triage`, `ready-for-agent`, `ready-for-human`, `needs-info`, `p1/p2/p3`, `conflict-risk`, `review-passed`, `review-blocked`, `atlas:*`.

### Not done yet
Private ntfy channel topic (run `pf-msg.sh init`, share with Tommy out of band), Discord bridge, GitHub branch protection requiring `ci` + `review-passed`.

### Files touched
`CLAUDE.md`, `.gitignore`, `.gitattributes`, `.claude/settings.json`, `.atlas/`, `docs/`, `tools/agents/`, `.github/workflows/ci.yml`, `scripts/RunData.gd` (VERSION 0.77)

---

## [Tommy] May 21, 2026 — Tester feedback batch through 5/21/2026 9:12:03

Single-row batch — Jory's "Game is frozen with only 1 super candy on the screen" report from his ante-19 endless run (50 jokers, exploiting the pre-fix capped-reroll snowball). Code-read suggests the cascade resolver's `defer_gravity_for_spawn` path can chain many iterations with super-wild + chain destroyers, and a defer on the LAST iteration leaves the grid sparse — `_resolve_deadlock → _seed_guaranteed_match` then crashes on `grid[0][0].set_type()`. Defensive fix on three layers; no normal-play behavior change.

### Fixes shipped
- **Cascade resolver iteration cap** ([Board.gd](scripts/Board.gd)) — `MAX_CASCADE_ITERATIONS = 200` (Board const). `_resolve_cascade`'s `while true:` loop counts iterations; if exceeded, `push_error` + `break`. Normal play tops out around the board size (64); 200 leaves headroom for the legit super-spawn chains Jory's loadout produces.
- **Final-settle pass on cascade exit** ([Board.gd](scripts/Board.gd)) — `last_iter_deferred` is tracked alongside the existing `defer_gravity_for_spawn` branch. If the loop exits with the flag set (or via the iteration cap), one final `_apply_gravity` + blackout-sweep + bomb-defuse + `_refill` block runs before `_resolve_deadlock`. Guarantees the grid is always fully populated at cascade end.
- **`_seed_guaranteed_match` null-cell defense** ([Board.gd:_ensure_tile_at](scripts/Board.gd)) — the four seed-position writes now go through a helper that spawns a fresh tile in place if the slot is null. Defense in depth — the final-settle pass should prevent ever getting here, but a future code path that bypasses it won't crash.

### Out of scope (flagged separately)
Jory's underlying balance issue — 50 jokers via capped-reroll exploit at ante 19 endless — was already addressed by the reroll ante-scaling fix on May 20 ([RunData.effective_reroll_cost](scripts/RunData.gd)). Future runs can't snowball this hard. This PR only handles the freeze symptom.

### Files touched
- `scripts/Board.gd` — `MAX_CASCADE_ITERATIONS` const, iteration counter + cap in `_resolve_cascade`, `last_iter_deferred` tracking, final-settle pass, `_ensure_tile_at` helper, `_seed_guaranteed_match` routed through it
- `CLAUDE.md` — Non-Obvious Mechanics entry on cascade resolver safety
- `scripts/RunData.gd` — VERSION bump (in /wrapup)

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


_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

# Match3 Changelog — Archive

Older session entries trimmed from CHANGELOG.md to keep token usage lean. Most recent ~5 sessions live in CHANGELOG.md; everything before lives here.

---

## [Tommy] Nov 29, 2026 — highlight the only available match (#147)

When exactly one swap on the board makes a match, it is highlighted immediately through the existing ColorSenseOverlay, with no 10s idle wait. New `BoardMatcher.find_only_swap` returns that swap, or `{}` for zero or 2+ swaps. Board recomputes once per settled board. It follows the same Settings idle-hint toggle, survives clicks and keys, and clears when the board changes.

---

## [Claude] Nov 29, 2026 — Settings page (#159)
- New Settings screen (StartMenu "Settings" button) with the idle-hint toggle and a Back button; the toggle persists via `Settings`.

---

## [Claude] Nov 29, 2026 — Clear hint highlight on board disable (#230)

`Board.disable()` now calls `_clear_idle_hint()`, so an idle/single-match highlight no longer lingers after the round ends. Added a regression test and wired the previously uncalled `_test_idle_hint` into `Suite.run()` (it already used the temp Settings path and still passes).

### Files touched
`scripts/Board.gd`, `tests/suite.gd`, `changelog.d/2026-11-29-hint-clear-on-disable.md` (new)

---

## [Tommy] Nov 29, 2026 — hide the dotted underline on item text (#166)

Items text (Main ItemsLabel, LeftItemsLabel, Shop ItemsLabel) no longer shows Godot's dotted `[hint=]` underline that looked like spellcheck marks. Uses the built-in `RichTextLabel.hint_underlined = false`, so hover descriptions work exactly as before.

---

## [Claude] Nov 29, 2026 — Drag-to-swap input mode (#160)
- New "Drag to swap" toggle on the Settings screen (off by default, click→click unchanged): hold a candy, drag to an adjacent cell (highlighted in cyan) and release to swap. Armed consumables still resolve on click in either mode.

---

## [Austin] Nov 25, 2026 — CLAUDE.md: the triagemaster role moves between accounts

CLAUDE.md named `tkneeland` as the fixed triagemaster and the only merger of `conflict-risk` PRs. Under the hive app the role passes by weekly usage (hive.md rule 7, succession) and by dev-channel failover (rule 21). The Collaboration and Merging sections now say that, and point to `tools/agents/hive.sh status` for the current holder. Docs only.

---

## [Austin] Nov 25, 2026 — match3 roadmap (docs/roadmap.md and milestone epics)

match3 had no roadmap the hive hub could draw: no `epic` label and no milestones. `docs/roadmap.md` now orders the work in seven milestones, each an `epic` issue with its tickets as sub-issues and `Depends on:` lines between them: playtest and stabilize (#205), economy (#206), build identity waves 1-3 (#207-#209), presentation and accessibility (#210) and the release decision (#211), plus an unscheduled idea pool (#212). Every open ticket now sits under one of them, and the eight build-identity epics carry the `epic` label. New ticket #204 restores tester feedback. Targets assume about one hive day a week on match3, since it is third in the studio's project order. Docs only.

---

## [Austin] Nov 25, 2026 — tommykneeland joins match3's hive

Tommy's personal account `tommykneeland` was in the studio roster (the hive hub) but had no account file in match3, so match3's hive never listed it or passed it the triagemaster role. `tools/agents/accounts/tommykneeland.conf` copies the derelict settings (dev, auto-file off, 30% weekly kept back, 90% 5-hour stop) with `SUCCESSION_RANK=3`, and both existing accounts now watch it as a peer. Config only.

---

## [Austin] Nov 25, 2026 — Grill log for the hive (docs/grill-decisions.md)

match3 had no grill log, so the decisions from its grilling sessions lived only in issue bodies and session transcripts. `docs/grill-decisions.md` now holds rounds 1 to 4: the Nov 13 game-review grill, the Nov 14 plan approvals for #82 and #83, the Nov 18 build-identity grill and its chain-lightning follow-up (Q1 to Q43, each linked to its issue). `hive.conf` sets `GRILL_DOC` to it, so every session reads it before grilling and appends new rounds. The open questions from those grills are on the decisions issue #190 for the hive hub's Decisions panel. Docs only.

---

## [Austin] 2026-11-18 — Build-identity brainstorm; FUTURE_IDEAS.md retired into issues

A grilling session on build identity: 30 of the 52 jokers are "when a super activates, do X", so builds lacked other axes. Eight epics came out of it, each with its pieces linked as sub-issues, all `needs-triage`: Seeds #110, Stone #115, Glass #121, Jelly build #126, Board geography #129, Color builds #134, Neighbour jokers #138, Chain lightning #184. Shared rules: builds emerge from the shop with no shop bias; producers are jokers and boosters are items; special tiles are round-scoped; scaling jokers grow permanently; the only off-build penalty lives on color payoff jokers. Shiny and economy ideas went to #84.

`FUTURE_IDEAS.md` is gone, following pickfight's model where every idea is an issue. Its 32 live entries are issues #142–#173, carrying their design notes. The 9 scrapped ideas are closed `wontfix` issues #174–#182 titled "Scrapped idea: ...". The Color Sense rework entry was dropped because #92 shipped it, and the win-condition design notes were dropped because CLAUDE.md's #89 table supersedes them. CLAUDE.md, team-memory (new "Ideas are issues" rule), collaboration, testing, `/wrapup` Step 3, `/ship`, `/tf`, the README and code comments now point at issues. `hive.conf` `DUPE_PATHS` no longer lists the file, and `tools/game/pf-conflict-resolve.sh` no longer auto-resolves its conflicts (both ported after #191 moved the hive onto the claude-hive template).

Files: `FUTURE_IDEAS.md` (deleted), `CLAUDE.md`, `README.md`, `docs/agents/{team-memory,collaboration,testing}.md`, `.claude/commands/{wrapup,ship,tf}.md`, `hive.conf`, `tools/game/pf-conflict-resolve.sh`, `tools/feedback_sheet/README.md`, `scripts/{Items,StartMenu,Vouchers}.gd` (comments only).

---

## [Austin] Nov 16, 2026 — Remove idle hint toggle from the main menu

The idle hint CheckButton no longer appears on the StartMenu; it did not belong there. The hint itself still works and `Settings.idle_hint_enabled()` still defaults to ON, so for now players cannot turn it off. A Settings page to hold it is pinned in `FUTURE_IDEAS.md` (Systems to Build Later).

### Files touched
`scripts/StartMenu.gd`, `FUTURE_IDEAS.md`, `changelog.d/2026-11-16-remove-idle-hint-toggle.md` (new)

---

## [Austin] Nov 16, 2026 — Pause the Google Sheet feedback pipeline

Feedback is moving to Discord (pickfight-style), so the sheet pipeline is switched off. `FeedbackOverlay.FEEDBACK_ENABLED = false` hides the in-game Feedback button and stops the Google Form POST; the autoload stays registered, so setting the flag back to `true` restores everything. `/tf`, `tools/feedback_sheet/README.md`, `team-memory.md` and `autotriage.md` now say the pipeline is paused. Nothing is deleted, and old sheet rows are untouched.

### Files touched
`scripts/FeedbackOverlay.gd`, `.claude/commands/tf.md`, `tools/feedback_sheet/README.md`, `docs/agents/team-memory.md`, `docs/agents/autotriage.md`, `changelog.d/2026-11-16-pause-feedback.md` (new)

---

## [Austin] Nov 16, 2026 — Fix itch.io deploy slug (#81)

The itch.io deploy failed with Butler `invalid target (bad user)` because the itch account was renamed: `tkneeland.itch.io/match3` now redirects to `pookman4.itch.io/match3`. The Butler target in `deploy-web.yml` is now `pookman4/match3:web`. The workflow stays disabled until it is re-enabled and re-run once; if that run fails on auth, `BUTLER_API_KEY` needs regenerating (Tommy).

### Files touched
`.github/workflows/deploy-web.yml`, `CLAUDE.md`, `changelog.d/2026-11-16-itch-slug.md` (new)

---

## [Austin] Nov 15, 2026 — Playtest checklist for the Nov 13/14 merges

Added `docs/playtest-2026-11-14.md`: an ordered manual checklist for everything merged in #85 to #105 (Gravity Flip on the bosses, saves and old saves, round flow screens, Wax/Apprentice/Polish, balance feel, idle hint, boss preview + Crystal Ball, removed items, every consumable button, feedback-form stats). The automated checks cover logic only; none of that code had been played.

### Files touched
`docs/playtest-2026-11-14.md` (new)

---

## [Austin] Nov 14, 2026 — One win-condition table + win_state (#89)

Refactor, no gameplay change. Every win condition used to need edits in ~6 places (RunData fields, `start_new_run`, `apply_win_condition`, save/load, `Main._on_score_changed`, HUD/RoundIntro/result text). Now `RunData.WIN_CONDITIONS` holds the target formula, mode, HUD/card/result/debug text and alt-pool gating per condition, and per-round progress lives in one `RunData.win_state` dictionary behind `win_target` / `win_progress` / `add_win_progress` / `raise_win_progress` / `win_met`. Adding a condition is one table entry plus a HUD label node and a Board hook (steps in CLAUDE.md). Save format bumped to v2: `_migrate_save` folds the old per-condition fields into `win_state`, so old saves still load. `win_condition_picks` and `repeat_pick_factor` are unchanged.

Behaviour proof: targets (every condition, antes 1/2/4/8/9, rounds 1-3, picks 0-2, Modest Goals, Steady Hand), HUD label text, and win flags were captured from the old code by driving the real Main scene, hard-coded into `tests/suite.gd` (`_test_win_table`), and the same driver run on the new code produced byte-identical output. Boss-round pool now reuses `eligible_alt_pool` (same gates, same order).

### Files touched
`scripts/RunData.gd`, `scripts/Main.gd`, `scripts/Board.gd`, `scripts/RoundIntro.gd`, `scripts/FeedbackOverlay.gd`, `tests/suite.gd`, `CLAUDE.md`

---

## [Austin] Nov 14, 2026 — Always-on round stats for alt-target calibration (#99)

Every round now records gameplay stats regardless of the active win condition, in a new saved `RunData.round_stats` (`{"cur": {...}, "hist": [last 24 rounds]}`): follow-on cascades, long matches (>= 4 tiles), supers activated, biggest pop, tiles and waves per colour, jelly/cotton cleared, best wave, best cascade total, swaps, plus round/ante/win type/won on close. Observation only: win_state, targets and win-condition behaviour are untouched. The FeedbackOverlay Context gets a `Round stats:` line (last 3 rounds) and a `This round:` line; `RunData.round_stats_summary()` builds it. Missing key loads as `{}`, no save version bump.

### Files touched
`scripts/RunData.gd`, `scripts/Board.gd`, `scripts/Main.gd`, `scripts/FeedbackOverlay.gd`, `tests/suite.gd`, `CLAUDE.md`

---

## [Austin] Nov 14, 2026 — Content fixes: cut 5 consumables, Mult Lock floor, Wax/Apprentice, Polish (#82)

Four commits on one branch.

**A. Removals.** Bomb Diffuser, Antidote, Blackout Buster, Jelly Solvent and Cotton Spinner are gone (catalog, Board functions and signals, Main buttons and Main.tscn nodes). Save format bumped to v3: `_migrate_save` refunds any of them in an old save at their old shop price (30/35/30/50/22g). Lucky Spawn stays in the voucher catalog (old saves, Board checks) but `Vouchers.NOT_OFFERED` keeps it out of the shop pool; an unpurchased Lucky Spawn offer in an old save is re-rolled. Layered Jelly boss is about a third harder without Jelly Solvent (not compensated).

**B. Mult Lock.** The joker now locks `BoardScorer.mult_lock_value` (at least x1.5, +0.25 per cascade depth, never below the live multiplier) instead of possibly locking x1.0, and the lock is a floor: later waves score at `max(lock, live)`, so deeper cascades with Cascade Bonus can still beat it.

**C. Wax / Apprentice.** Streak, Grizzled, Risk Taker and Dual Match moved into the per-wave dispatch so Joker Wax and Apprentice really replay them (Risk Taker a Wax of one copy reads x2.0; Grizzled compounds below its x2 cap). Color Hoarder no longer double-counts when another joker is replayed (tracking runs once per group), Connoisseur now works with no on-match joker owned, and Apprentice only spends its use on the first match where an on-match joker really fires. Side effect: consumable and blackout mini-waves no longer get the Risk Taker multiplier.

**D. Joker Polish.** Polish now does something real for the footprint jokers: Row/Column Clearer clear the adjacent line, Full Cross adds the adjacent row and column, Area Bomb adds its 4 outer arm cells, Demolisher grows to a 37-cell 7x7-minus-corners blast, Color Sweep sweeps 7x7, Color Bomb also takes one random other color, Void removes 2 colors, Gravity Flip carries to the next swap, Buffer gets a second use (and a second owned Buffer copy now works). Freeze Frame is excluded. New `scripts/EffectShapes.gd` (pure geometry), `Jokers.POLISH_TEXT` shown in the Polished hint and the picker tooltip. Void ties between equally rare colors are now broken by color index.

### Files touched
`scripts/Items.gd`, `scripts/Board.gd`, `scripts/Main.gd`, `scenes/Main.tscn`, `scripts/RunData.gd`, `scripts/Vouchers.gd`, `tests/suite.gd`, `scripts/BoardScorer.gd`, `scripts/Jokers.gd`, `scripts/JokerPicker.gd`, `scripts/EffectShapes.gd` (new), `CLAUDE.md`, `README.md`

---

## [Austin] Nov 14, 2026 — Stop CHANGELOG/VERSION conflicts (#97)

Every open PR conflicted on the top of `CHANGELOG.md` and the `RunData.VERSION` line each time another PR merged. Now: PRs add a fragment file under `changelog.d/` instead of editing the changelog (`tools/agents/pf-changelog-fold.sh` folds them in a separate small PR), and `pf-ship.sh` stamps `VERSION` as `0.<PR number>` at ship time via `pf-bump-version.sh`. `/wrapup` and CLAUDE.md updated. Also: the private ntfy channel between Austin's and Tommy's agents is created on Austin's machine (topic shared out of band).

### Files touched
`changelog.d/` (new), `tools/agents/pf-changelog-fold.sh`, `tools/agents/pf-bump-version.sh`, `tools/agents/pf-ship.sh`, `tools/agents/README.md`, `.claude/commands/wrapup.md`, `CLAUDE.md`

---

## [Austin] Nov 14, 2026 — Free boss preview + Crystal Ball reroll (#93)

Every player now sees the ante's boss for free: a "Boss this ante: <name> - <rule>" banner in every Shop before the boss round (hidden in the post-boss shop), and the existing RoundIntro boss line. Name and rule text come from the Bosses catalog.

Crystal Ball voucher is replaced: it used to also reveal the NEXT ante's boss (`next_ante_boss_id`, shown with a crystal-ball line on RoundIntro). That info-only effect is removed (the field is gone; old saves carrying it load fine, the key is ignored). It now lets you reroll the ante boss once per run via a "Reroll boss" button in the Shop (only while the voucher is owned, the reroll is unused, and the ante's boss round has not started). The new boss is always different, from the same pool `_roll_boss()` uses (endless-only bosses excluded through ante 8). Only `ante_boss_id` changes; forced-Score (Blackout / Multi-Debuff / Tight Deadline), Minefield target, Jelly layers, Drought threshold and Gravity Shift are all derived from it at boss-round start. New saved flag `RunData.boss_rerolled_this_run` (default false, cleared in `start_new_run`, no save version bump), so Restart Round and Continue cannot grant a second reroll.

### Files touched
`scripts/RunData.gd`, `scripts/Shop.gd`, `scripts/RoundIntro.gd`, `scripts/Vouchers.gd`, `tests/suite.gd`, `CLAUDE.md`

---

## [Austin] Nov 14, 2026 — Refactor: consumable handlers extracted from Board.gd (#90)

Pure move, no behaviour change. The click-armed consumable handlers (Cherry Pick, Super Cherry Pick, Barrel Roll, Chromatic Bomb, Re-shuffle, Detonator, Color Convert, Sugar Crusher, Wildcard Candy, Swap Anywhere) now live in `scripts/BoardConsumables.gd` (a `RefCounted` owned by Board as `Board._consumables`, holding a `board` reference). Board keeps thin delegating stubs under the original names (`use_*`, `arm_*`, `_handle_*_click`), so `Main.gd`, signal connections and the armed-click dispatch in `_unhandled_input` are untouched. Signals, `serialize`/`deserialize`, and all shared state (`grid`, `busy`, `score`, `_armed_consumable`, `_wildcard_charges_remaining`, cascade/pop/gravity helpers) stay on Board. Board.gd 3279 -> 2777 lines.

Proof: a seeded headless driver exercising every moved consumable (grid, score, gold, swaps, inventory, win/jelly state and signal order fingerprinted) produced byte-identical output before and after. The handler-coverage test now also scans `BoardConsumables.gd`.

---

## [Austin] Nov 14, 2026 — Balance pass: joker multipliers, redundancy fixes (#83)

Five commits on one branch (alt win-condition target table is out of scope, stats-first in #99).

**Rounding + Cascade Boost.** Modest Goals and the repeat-pick factor use `roundi` instead of truncation (picks 0 still floors, so Rainbow ante 2 stays 4). Cascade Boost is now a flat +0.5x on every cascade wave (depth >= 1), additive with Cascade Bonus and usable without it (`RunData.cascade_flat_bonus`, replaces `effective_cascade_bonus_stacks`). Combo Seed / Multiplier Surge text now says "Cascade Bonus or Cascade Boost".

**Flat chips to multipliers.** Score Nuke (+1.0), Dual Match (+1.5, keeps the +1 swap), Lone Wolf (once per wave, 0.5 - 0.1 per other joker) and Color Hoarder (+0.35 per group) feed one additive `wave.mult_bonus` bucket capped at +3.0 (`BoardScorer.JOKER_MULT_BONUS_CAP`, `lone_wolf_bonus`). Early-game nerf to Dual Match / Score Nuke is intended.

**Match Mulligan merged into Sticky Candy.** Item, button and `mulligan_armed` removed. Save format is v4: old `match_mulligan` consumables become `sticky_candy`, an armed Mulligan arms Sticky Candy.

**Buffer.** Requires Reckless: the first matchless swap per round (per copy) is committed for 0 swaps instead of reverting.

**Gravity Flip.** Rotates gravity one step after every wave of the cascade (down, right, up, left). Consumable cascades and Gravity Wedge do not spin.

### Files touched
`scripts/Board.gd`, `scripts/BoardScorer.gd`, `scripts/RunData.gd`, `scripts/Items.gd`, `scripts/Jokers.gd`, `scripts/Vouchers.gd`, `scripts/Main.gd`, `scenes/Main.tscn`, `tests/suite.gd`, `CLAUDE.md`, `README.md`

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

## [Austin] May 15, 2026 — Balance plans reconciled (doc-only)

Doc-only session reconciling `BALANCE_PASS_AUSTIN.md` and `BALANCE_PROPOSAL_TOMMY.md` (PRs #52 and #53) into two parallel implementation plans so Tommy and I can work without stepping on each other.

- Added `BALANCE_PLAN_TOMMY.md` — code fixes (F-001 through F-008) and balance bugs (B1–B12), plus 5 structural reworks: Free Lookahead → POLISH_EXCLUDED, Compound Sweetness wave-index cap, Patience is Key idle-super income, Transmute +1 swap on activation, Sugar Rush 1.5× → 1.4×. Lands first.
- Added `BALANCE_PLAN_AUSTIN.md` — pure cost tuning (jokers, items, vouchers), boss formula scaling (Tight Deadline, Minefield initial bombs, Drought threshold per-ante), win-condition target adjustments (Rainbow `4 + 0.5/ante`, Cascade Score 50% of Score target). Lands second after rebase.
- Resolved ~30 contradictions between the two source docs. Decisions captured in `BALANCE_PLAN_AUSTIN.md` "Decided forks" table: M1 (starting moves) stays at 20, no cap on cascade mult, Mult Lock $135, Free Lookahead $135 + POLISH_EXCLUDED, Greed Token $15 cost / keep −2 swaps, First Strike formula rework not cost bump, Patience is Key mechanical rework not pure nerf, Rainbow base 4 not 2. Smaller contradictions defaulted to Tommy's recommendation where the reasoning was deeper.
- No code changes.

---

## [Austin] May 15, 2026 — Balance pass proposal (doc-only)

Doc-only session preparing for an upcoming balance pass. Tommy will write his own in parallel; we'll compare and merge tomorrow.

- Added `BALANCE_PASS_AUSTIN.md` — opinionated proposed changes to every item, joker, consumable, voucher, boss, and win condition.
- **Pass 1** (price/value table): macro changes — STARTING_MOVES 20→16, cascade-mult cap, endless ramp 1.75×→1.6×, negative chance 8%→12%. Per-entry dollar/value tweaks.
- **Pass 2** (deep dive): code-level traces with EV math. Documented 12 bugs and code-level oddities — polished Magpie quadruples, polished Sniper no-ops, Grizzled cap leaks past pow(), First Strike stacks multiplicatively per copy, Score Mirror compounds across activations, Trickle counter resets per round (description implies rolling), Quick Hands consumed by Sticky/Mulligan free swaps, Connoisseur per-copy stacking exceeds documented cap, Lone Wolf at full loadout = 0 baseline, Big Pop credits cascade-of-consumable but not initial blast.
- Five named exploit chains worked out with full math: "Stash + Polish + Lock" (cascade mult ceiling), "Free Lookahead Wormhole" (infinite swaps), "Greed Spiral" (runaway gold), "First Strike Nuke" (one-wave wins), "Reckless Long-Distance Fishing" (matchless economy).
- Complete tunable-constants reference table — every numerical knob with file:line and proposed-change tags.
- Merged via PR [#53](https://github.com/tkneeland/match3/pull/53). No code changes.

---

## [Tommy] May 14, 2026 — Pre-EA balance proposal + code review

Docs-only session. No code changes. Kicked off the pre-Early-Access balance/health pass — Austin did his own parallel pass in `BALANCE_PASS_AUSTIN.md` ([#53](https://github.com/tkneeland/match3/pull/53), no code review file). Two deep Opus background agents on branch `feature/balance-pass-tommy`:

### `BALANCE_PROPOSAL_TOMMY.md` (1057 lines)
Verdict for every joker / item / voucher / boss / win condition (~140+ catalog entries), plus economy and scoring-formula recommendations. Top-level themes:
- The score formula has 7 multiplicative stages (`shape_mult × sweet_spot × first_strike × spice_up × sugar_rush × cascade_mult × score_mirror`) that combine to 50–200× the base chip total in a single dream wave at ante 5+. Proposed three small structural nerfs that flatten the peak without killing any single identity: (1) cap `compound_sweetness_wave_index` at 5, (2) drop First Strike from 2× to 1.75×, (3) move Sweet Spot into the same additive bucket as Shape Boost.
- Rare-tier jokers are mispriced. Free Lookahead at $115 is the strongest joker in the game; Mult Lock / Patience is Key / Apprentice should each drop ~$20.
- Boss fairness varies a lot at ante 1–2; Tight Deadline, Minefield, and Drought need ante-scaled buffs/nerfs.
- Joker slot count, voucher cadence, starting gold, interest cap, reroll cost — all evaluated; some keep-as-is, some tweaks proposed.

### `CODE_REVIEW_TOMMY.md` (318 lines)
Severity-ranked findings with `file:line` references. Real bugs in shipped content surfaced:
- **High:** `BoardScorer.cascade_multiplier` early-returns at `stacks == 0` — Compound Sweetness silently does nothing unless the player also owns a Cascade Bonus stack or Cascade Boost voucher.
- **High:** `echo_used`, `first_strike_used`, `apprentice_used`, `max_cascade_depth_this_round` are reset only in `start_new_run`, never at fresh round entry in `Main._ready` — so Echo / First Strike / Apprentice are effectively once-per-run, and Cash Cascade pays based on the run's all-time deepest cascade.
- **High:** Apprentice fires `joker_slots[0]`, but `_sort_joker_slots` puts passive jokers first — owning any passive (Reckless, Buffer, Shiny, Patience, Last Stand, Diagonal Hop, Long Reach, Connoisseur) silently no-ops Apprentice and still burns the round-use flag.
- **High:** `BombDefuseZone._ready` calls `set_process(false)` because Board's `_ready` runs before `Main._ready` sets `RunData.current_boss_id` — defuse-zone strip never renders on a fresh Minefield boss-round entry.
- **High:** Polished Magpie pays 4× instead of 2× (`count_joker_copies` inside the polish double-loop). Separately, RoundIntro's Branching Path pool is missing `WIN_CASCADE_SCORE` entirely and skips the ante-4 gate for `WIN_WAVE_SCORE`.

Overall codebase health verdict: **EA-ready with caveats** — none of the findings are crashes or save corruption; they're all "silent wrong number" or "feature does less than it claims." The painful CLAUDE.md invariants (Reckless `move_refunded` ordering, Sticky Candy ordering, Free Lookahead two-flag, current_boss_id split, current_round_chosen_type decoupling, wildcard run-color resolution, Drought wave persistence) were all verified upheld.

### Process notes
- Two agents launched in parallel as background Opus runs with 4-hour cron backups. The cron backups didn't end up needed but the safety net was right — the first deep balance pass died mid-write at the token quota limit; the file landed on disk before the death and was complete on inspection. Code review agent died with zero output and was re-run after the quota window reset.
- Merged via PR [#52](https://github.com/tkneeland/match3/pull/52). No `/simplify` run (no code).

---

## [Tommy] May 14, 2026 — Web deploy pipeline actually works

PR #45 set up the GitHub Actions → itch.io deploy but it had never run green. Four follow-up PRs to get it working end-to-end:

- **#47** — removed `curl` from the workflow (not in the `barichello/godot-ci` container); replaced with `wget`.
- **#48** — re-added the export-templates install step, downloading into `/github/home/.local/share/godot/export_templates/4.6.2.stable/`. The barichello image bundles templates under `/root`, but GitHub Actions runs the container with `HOME=/github/home`, so Godot couldn't find them.
- **#49** — pointed the Butler download at `broth.itch.zone` instead of the old `broth.itch.ovh` (DNS no longer resolves).
- **#50** — replaced the `<<<` here-string passing the commit SHA to Butler with `--userversion "$SHA"`. The container shell is POSIX `sh`, not bash.
- **One-time manual step on itch.io** — Butler's first push created a new `web` channel; on the itch.io project's Uploads page I had to mark the new file as the "play in browser" one. Subsequent pushes overwrite the same file slot, no further intervention needed.

---

## [Tommy] May 14, 2026 — Hide Quit button on web

Tiny polish pass on the start menu for the browser build.

- `scripts/StartMenu.gd` — wrapped the Quit button (and its leading `HSeparator`) in `if not OS.has_feature("web")`. On web the player closes the tab; `get_tree().quit()` is a no-op in browsers anyway.
- The in-game `Save & Quit to Menu` and shop `Quit to Menu` buttons are unchanged — they return to the start menu, which is still useful on web.

---

## [Tommy] May 14, 2026 — Web export + candy icon refactor

Got the game running in browsers as a step toward public playtest on itch.io. CI/CD auto-deploys every push to main.

### Web export
- Added single-threaded Web export preset in `export_presets.cfg` (outputs to `build/web/`). Single-threaded chosen over threaded for broader hosting/device compatibility — perf cost is negligible for a match3.
- Installed Godot 4.6.2 web export templates locally.
- GitHub Actions workflow at `.github/workflows/deploy-web.yml` runs on push to main, exports headless via `barichello/godot-ci:4.6.2`, pushes to itch.io via Butler. Requires `BUTLER_API_KEY` repo secret.
- Added `/build/` to `.gitignore`.

### Candy icon refactor
- First web-build test showed candy shape glyphs (●■▲◆✚⬢) rendering as tofu boxes — Godot's bundled web font doesn't include Unicode geometric shapes (U+25A0–U+25FF).
- Replaced Unicode symbols with SVG image files at `assets/icons/candies/` (circle, square, triangle, diamond, cross, hexagon).
- New helpers in `GameUI.gd`: `shape_icon_path(tile_type)`, `shape_icon_bbcode(tile_type, size)`, `shape_name(tile_type)`.
- Updated 7 call sites across Shop.gd, Main.gd, RoundIntro.gd, GameUI.gd. RichTextLabel sites use `[img=N]` BBCode; the one plain Label (round-result overlay) uses `shape_name` for plain text.
- Foundation for replacing all art with image assets later.

### Lessons learned
- A win-condition bug appeared mid-test where alt picks always defaulted to Score; resolved after rebuild — most likely a browser cache issue.
- Unicode glyphs that work on native (macOS supplies system font fallbacks) silently fail on web. Use images for anything non-ASCII that needs visual identity.

---

## [Austin] May 14, 2026 — FUTURE_IDEAS brainstorm

Documentation-only session. Pulled Tommy's two May 14 packs (items + win conditions), then added four ideas to `FUTURE_IDEAS.md`.

- **Pre-loaded Super** (item idea, Power-ups section) — Permanent item that places a specific super candy on the board at the start of each round. One item variant per match type (4-in-a-row, 5-in-a-row, T-shape, 2×2 square); multiple copies place multiple starting supers. Synergies: Patience is Key, Mult Lock, Echo, Sniper.
- **Candy Crush joker** (legendary, ~$200, Jokers section) — Swapping any candy adjacent to a super activates it; costs 1 swap, NOT treated as matchless (no Reckless penalty, no Buffer trigger). Adjacent tile returns to its cell. Implementation hook at the TOP of `_try_swap`'s matchless branch. Dream combo: Sniper chain.
- **Design Philosophy section** — Two notes: (1) Jokers = gameplay-changing / rule-bending (limited slots, build-defining), items = incremental upgrades (stackable stat boosts). (2) Consider reducing base swap count and letting Loose Pockets serve as the swap-budget tool — creates meaningful shop decisions between scoring jokers and survival.
- **Drag-to-Swap input mode** (Systems section) — Settings toggle: hold-drag-release swap as alternative to click→click. Overlay highlights candidate target cell while dragging. Consumable armed-click flows (`_armed_consumable != ""`) are exempt from drag mode.

---

## [Tommy] May 14, 2026 — Items pack: 19 items

Shipped Tommy's items content pack on `feature/items-pack-tommy`. All 19 items from the May 14 brainstorm implemented across Items.gd, RunData.gd, BoardScorer.gd, Board.gd, Main.gd, Main.tscn, and a new ColorSenseOverlay.gd.

### Score / multiplier items (4)
- **Sugar Rush** (consumable, $22) — Grants 3 charges on purchase. Each charge gives +50% score on the next successful swap, auto-consuming one charge per match. Charges persist across rounds.
- **First Strike** (permanent, uncommon, $55) — First match of every round scores 2×. Round-scoped `RunData.first_strike_used` flag prevents double-fire; cleared at fresh round start.
- **Sweet Spot** (permanent, uncommon, $70) — Tiles in the inner 4×4 of the board (cols/rows 2–5) get +25% per copy, applied per-tile in `_score_wave`. New `BoardScorer.sweet_spot_mult(cell)` static helper. Works in all scoring paths (cascade, Cherry Pick, Detonator, etc.).
- **Compound Sweetness** (permanent, uncommon, $80) — Each successive wave within the same swap cascade gets +5% × copies per wave index. Added as 3rd param to `BoardScorer.cascade_multiplier(depth, lock, wave_index=0)` — backward-compatible default keeps all existing callers untouched.

### Board manipulation (4 consumables)
- **Sticky Candy** (consumable, $22) — Next swap has no match requirement. Fires FIRST in the matchless branch (before Match Mulligan, before Reckless) to properly short-circuit. `RunData.sticky_candy_armed` flag.
- **Swap Anywhere** (consumable, $45) — Two-click flow: click any cell, then any other non-adjacent cell to swap them. Resulting swap must produce a match (standard rules apply). Armed-click state in Board.
- **Sugar Crusher** (consumable, $28) — Destroy a full row or column. Player picks via row/col picker; scores all destroyed non-bomb non-CC tiles without activating supers. Uses two-array iteration pattern to avoid mutation-during-traversal.
- **Cotton Spinner** (consumable, $22) — Spawns 3 cotton candies at random non-bomb, non-CC, non-wildcard cells. Bumps cotton-candy win target when `WIN_COTTON_CANDY` is active.

### Economy item (1 permanent)
- **Cash Cascade** (permanent, uncommon, $75) — End-of-round +1g per cascade depth ≥ 2 reached during the round, scaled by `gold_gain_multiplier()`. Tracked by `RunData.max_cascade_depth_this_round` (updated in `_resolve_cascade` after each `cascade_depth += 1`). Paid out in `Main._end_round(true)`.

### Joker meta (2)
- **Joker Wax** (consumable, $25) — Arms a specific on_match joker (selected via inline picker) to fire twice on the next match only. Uses `RunData.wax_joker_id` flag + `_dispatch_joker_wax_effects()` helper. Joker Polish picker only shows polishable jokers, so Joker Wax uses a custom `_show_joker_wax_picker()` that pre-filters to on_match jokers.
- **Apprentice** (permanent, rare, $130) — Once per round, the leftmost joker's on_match effect fires twice on the first match. Round-scoped `RunData.apprentice_used` flag.

### Info / visibility (1 consumable)
- **Color Sense** (consumable, $15) — Highlights every available match on the board. New `ColorSenseOverlay.gd` (child Node2D of Board, same pattern as BombDefuseZone) with pulsing yellow fill+border. Highlight cleared on the next successful swap.

### Risk / cursed permanents (2)
- **Spice Up** (permanent, uncommon, $40) — +25% flat score multiplier per copy, −1 max swap per round. `RunData.spice_up_mult()` applied in `_score_wave`. Swap penalty baked into `get_starting_moves()`.
- **Greed Token** (permanent, $0 buy-in) — +25% gold from all gold-paying sources, −2 max swaps per round per copy. `RunData.gold_gain_multiplier()` applied at all 6 gold-award sites in Board.gd. Swap penalty baked into `get_starting_moves()`.

### Boss-specific counters (3 consumables)
- **Antidote** (consumable, $35) — Destroys all cotton candy on the board. Does NOT count toward cotton-candy win goal. Cascades after clearing.
- **Blackout Buster** (consumable, $30) — Converts every blackout-color tile to a random non-blackout color, then runs a cascade.
- **Gravity Wedge** (consumable, $25) — Next cascade resolves with gravity direction flipped. One-shot counter to Gravity Shift boss. `RunData.gravity_wedge_armed` checked at start of `_resolve_cascade`; clears after the first cascade.

### Win-condition assists (2)
- **Jelly Solvent** (consumable, $30) — Removes 1 jelly layer from every jellied cell. Massive value vs. Layered Jelly boss (3 layers per cell).
- **Echo** (permanent, rare, $140) — First super-candy activation each round triggers twice. Round-scoped `RunData.echo_used` flag. Joker Polish on a super-creating joker + Echo = 4 dispatches total (Polish doubles inside `_activate_super_candy`; Echo doubles on the outside).

### Architecture
- **`RunData` state vars** (8 new): `sugar_rush_charges`, `first_strike_used`, `echo_used`, `apprentice_used`, `wax_joker_id`, `gravity_wedge_armed`, `sticky_candy_armed`, `max_cascade_depth_this_round`. All wired into `start_new_run()`, `save_game()`, and `load_game()`.
- **`RunData.gold_gain_multiplier()`** — new helper; returns `pow(1.25, copies)`. Applied at all 6 gold-award sites: gold_vein, gold_cube, interest_spike, magpie, jackpot, penny.
- **`RunData.spice_up_mult()`** — returns `1 + 0.25 × copies`. Applied as a flat multiplier in `_score_wave`.
- **`BoardScorer.sweet_spot_mult(cell)`** — new static. Returns `1 + 0.25 × copies` when cell is in the inner 4×4; `1.0` otherwise.
- **`BoardScorer.cascade_multiplier` signature** extended with optional `compound_sweetness_wave_index: int = 0`. Default keeps all existing callers untouched.
- **`RunData.get_starting_moves()`** now subtracts `count_permanent("spice_up") + count_permanent("greed_token") * 2` from the base.
- **`ColorSenseOverlay.gd`** — new file, same Node2D + `_draw()` + `queue_redraw()` pattern as BombDefuseZone. `highlighted_cells: Dictionary` set by Board; pulsing yellow fill + border per cell.
- **Board signals** (11 new): `sugar_rush_used`, `sticky_candy_used`, `swap_anywhere_used`, `sugar_crusher_used`, `joker_wax_used`, `color_sense_used`, `antidote_used`, `blackout_buster_used`, `gravity_wedge_used`, `jelly_solvent_used`, `cotton_spinner_used`.
- **Main.tscn** — 11 new Button nodes added to `UI/ConsumableButtons` VBoxContainer.

### Synergies / interactions
- **Compound Sweetness + Cascade Bonus + Cascade Boost voucher + Mult Lock** — All 4 cascade amplifiers stack. Flag for balance tuning at high investment.
- **Echo + Joker Polish on a super-creating joker** — 4 dispatches total. Polish doubles inside `_activate_super_candy`; Echo doubles on the outside. Intentional but watch for scoring spikes.
- **Echo + Sniper** — First super fires twice AND chains to a nearby super. Biggest power-spike combo in the pack; leave for balance tuning.
- **Apprentice + Joker Polish on the leftmost joker** — Double-fire on a doubled joker on the first match. Both round-scoped so bounded; acceptable.
- **Spice Up + Greed Token together** — Score boost + gold boost at the cost of 3 swaps/round. Intentional tension; each copy tightens the swap budget.
- **Cash Cascade + Cascade Bonus** — Double-dip on cascade builds (score AND gold). Intentional engine-building synergy.
- **Greed Token + Easy Money** — Easy Money gives +1g per dispatch; Greed Token multiplies ALL gold sources. Combined payout at 1 copy each: `(1+1) × 1.25 = 2.5g` per gold-paying joker trigger.
- **Sugar Rush + Mult Lock** — Sugar Rush's +50% applies in `_score_wave` before the cascade multiplier; Mult Lock freezes the wave multiplier. Combined burst on the setup wave.
- **Sticky Candy + free positioning** — Bypasses all matchless logic (Reckless, Match Mulligan, Buffer). Fires first in the matchless branch.
- **Cotton Spinner + Cotton Candy win condition** — Spawning 3 CC tiles bumps the `WIN_COTTON_CANDY` target. Risky if board is flooded; cheap CC credit if starved.

---

## [Tommy] May 14, 2026 — Win conditions pack: 6 new alts

### Conditions shipped
- **Cascade Chain** — triggers on cascade follow-on waves (`cascade_depth > 0`). Base 10, +3/ante. Consumable cascades count. Texture conflict with Drought boss (allowed, not excluded).
- **Super Activation** — single chokepoint in `_activate_super_candy`. Base 4, +1/ante. Joker Polish on a super-creating joker doubles the rate. Universally compatible.
- **Long Match** — counts match groups with ≥4 cells per wave. Square 2×2 counts (size 4). Base 4, +1/ante. Blackout makes the blackout-color hard but doesn't block.
- **Rainbow** — tracks `rainbow_color_counts[0..5]` per wave. Win requires all 6 candy types ≥ K (K = base 3, +1/ante). **Hard-excluded from roll_alt_offer and boss-round pool when BOSS_BLACKOUT or BOSS_MULTI_DEBUFF active.** 6-color BBCode tally widget in HUD.
- **Wave Score** — best single-wave `_score_wave` result this round. Target = ANTE_BASE_TARGETS × 0.25 (no round-in-ante multiplier). Texture conflict with Drought boss (allowed). Perfect synergy with Mult Lock + Cascade Bonus.
- **Big Pop** — max `pop_cells.size()` across all `_resolve_cascade` waves this round. Base 10, +2/ante. Counts score_cells + void_destroys. Cherry Pick / Barrel Roll / consumable-only paths NOT counted (they have their own `_refill` paths). Synergizes with Demolisher, Color Bomb, Void super.

### Architecture / implementation
- All 6 conditions follow the standard plumbing: `WIN_*` constant + `compute_target_for` case + `apply_win_condition` reset + `roll_alt_offer` pool entry + `advance_round` picks tracking + `save_game/load_game` persist/backfill.
- `roll_alt_offer` expanded from 3 to 9 alts. Pool now large enough that `ante_alt_offers_used` prevents repeats within a 2-round ante without exhausting the pool.
- Branching Path voucher Branching Path pool also updated to 9-alt pool with same Blackout exclusion.
- Boss-round random roll pool expanded to all 10 types (9 alts + Score), minus Rainbow on Blackout/Multi-Debuff.
- `is_rainbow_complete()` helper in RunData — checks all 6 color entries ≥ target.
- `bump_cascade_events / bump_supers_activated / bump_long_matches / bump_rainbow_color / update_best_wave_score / update_best_pop_size` — 6 new RunData helpers called directly from Board.
- Win detection for all 6 new conditions hooked into `Main._on_score_changed` (fires after every wave) — no new signals needed.
- 6 new RichTextLabel HUD nodes added to Main.tscn (same position as other alt progress labels — mutually exclusive show/hide).

### Design calls documented
- A 5-in-a-row that creates a super counts BOTH as a Long Match (size 5 ≥ 4) AND a Super Activation when activated — different conditions, both fire independently.
- Cotton Spinner spawns cotton candy tiles (no pop); Antidote clears CC tiles via direct pop, NOT `_pop_matches`; neither affects Big Pop counts.
- Cherry Pick / Barrel Roll / Chromatic Bomb do NOT count for Big Pop or Long Match (consumable cascades, not match groups). They DO count for Cascade Chain (each calls `_resolve_cascade` which can generate cascade events).

### Synergies noted
- Cascade Chain: Cascade Bonus, Cascade Boost, Mult Lock, Connoisseur, Reckless, Free Lookahead.
- Super Activation: every super-creating joker, Sniper, Magpie, Free Lookahead, Joker Polish.
- Long Match: shape multiplier jokers, Long Reach, Diagonal Hop, Patience is Key, Stonks.
- Rainbow: Connoisseur (perfect — unique colors feed cascade mult AND count here), Color Convert. Anti-synergy: Color Hoarder, Color Bomb, Chromatic Bomb.
- Wave Score: Mult Lock, Cascade Bonus, Cascade Boost, Joker Polish on multiplier joker.
- Big Pop: Demolisher, Color Bomb, Area Bomb, Full Cross, Void, Sniper, Magpie.

---

## [Austin] May 14, 2026 — Content pack: 8 vouchers + 6 items + 6 jokers (+ post-wrapup polish)

> **Post-wrapup fixes included in the same PR:** Match Mulligan behavior changed from Reckless-counter to commit-at-no-cost; Color Convert redesigned to tile-click targeting; ShapeColorPicker updated to render real Tile vector shapes instead of unicode symbols; `Board._input` changed to `_unhandled_input` so modal overlays correctly block board clicks.

Shipped Austin's half of the IMPLEMENTATION_PLAN.md pack on `feature/content-pack-austin`. 4 items + 4 vouchers deferred to follow-up because of UI surface (Card4 scene work, RoundIntro reroll button, Tile.frozen_remaining + gravity skip, spawn-queue preview overlay). The deferred features stay in `FUTURE_IDEAS.md` with notes on what's blocking them.

### The 8 vouchers
- **Crystal Ball** ($150) — Pre-rolls a `next_ante_boss_id` alongside `ante_boss_id`. RoundIntro's boss preview appends a 🔮 line for the next ante. Refactored `_roll_boss()` into a `_pick_boss_for_ante(ante)` helper so both rolls share the endless-only gate.
- **Bargain Hunter** ($175) — 25% off all item/joker offers (vouchers excluded). New `_apply_bargain_hunter_discount()` helper called from both `Shop._roll_offers` (fresh rolls) and `Shop._offer_from_id` (save restore). Stacks multiplicatively with Shape Library; Negative modifier still applies on top.
- **Compound Interest** ($150) — Filled the pre-staged `effective_interest_divisor()` helper to return 40 vs vanilla 50. Wired into `Main._end_round` interest calc AND the `interest_spike` super effect (same formula by spec — Tommy's existing code hardcoded `/50`, fixed here too).
- **Endowment** ($200) — `Main._ready` fresh-round-entry branch grants 20g when voucher owned.
- **Free Reroll** ($75) — Filled the pre-staged `effective_reroll_cost()` Free Reroll branch: returns 0 when `reroll_count == 0` and voucher owned. Stacks cleanly with Tommy's Stable Rerolls + Half-Price Rerolls per the locked design ordering.
- **Quick Hands** ($125) — New round-scoped `RunData.quick_hands_available` flag; armed in `Main._ready` at fresh round start when voucher owned. `_on_move_made` consumes the flag in lieu of decrementing `moves_remaining`. Edge case: stacks with Banked Swap to grant a net +1 move (banked refunds the cost, QH skips its own decrement) — player-favoring, not a softlock.
- **Saving Grace** ($200) — Silent one-shot auto-restore at the top of `Main._end_round(false)`. New `RunData.saving_grace_used` flag (run-scoped, reset on `start_new_run`). When the player would lose, voucher owned + flag unused: grant +3 swaps, mark used, return without setting `round_over`. Saves mid-round so the restoration persists across quit/resume.
- **Skip Token** ($150) — New `SkipTokenButton` in Main UI (visible only on non-boss rounds with voucher owned + counter < 1). Per the locked design: auto-clears at exactly the target score with 0 leftover-swap-gold (sets `moves_remaining = 0` then nudges `board.score` up to `target_score` before calling `_end_round(true)`). New `RunData.skip_tokens_used_this_ante` counter resets on ante crossover in `advance_round`.

### The 6 items (4 consumables + 2 permanents)
- **Loose Pockets** (permanent, $80) — One-line change in `RunData.get_starting_moves()` adding `count_permanent("loose_pockets")` to the base.
- **Easy Money** (permanent, $55) — +1 gold per gold-paying joker trigger (Penny, Gold Vein, Jackpot, Gold Cube, Interest Spike). 5 dispatch-site edits in `Board.gd`.
- **Match Mulligan** (consumable, $25) — New `RunData.mulligan_armed` flag. Button consumes inventory + sets flag. In `Board._try_swap`'s matchless branch (BEFORE the Reckless check), an armed MM commits the swap at 0 cost regardless of Reckless ownership — the swap stays in place, no decrement, banked swap preserved. Useful for board positioning even on a non-Reckless build.
- **Mystery Box** (consumable, $50) — Rolls a random uncommon item (95%) or rare (5%) from `Items.catalog()`. Filters out shape multipliers, spawn tilts, and Mystery Box itself.
- **Detonator** (consumable, $55) — Cherry Pick clone with "+" shape blast (center + 4 cardinals). Bombs and cotton candy in the + skip silently (consumable stays armed). Supers pop and let the cascade chain re-activate them via existing `wave.extra_destroys` logic.
- **Color Convert** (consumable, $25) — Player picks a destination color via `ShapeColorPicker`, then clicks the exact tile to convert. `board.arm_color_convert(to_color)` stores the target and sets `_armed_consumable = "color_convert"`; `_handle_color_convert_click(cell)` consumes the item, calls `Tile.set_type()`, and runs `_resolve_cascade()`. Skips bombs/supers/cotton candy/wildcards and same-color tiles (no-op click).

### The 6 jokers
- **Risk Taker** (on_match, uncommon, $110) — `_score_wave` multiplies `base_total` by `1.0 + 0.5 × copies` while effective moves ≤ 3 (subtracts 1 during `_swap_in_progress`, matching Last Stand's parity check).
- **Color Hoarder** (on_match, common, $35) — Tracks per-color match count in new Board-scoped `_color_match_count` dict. Once a color hits 5+ matches, every additional match of that color adds +20 base chips per copy.
- **Sniper** (shape_4, common, $60) — On super activation, finds the nearest other on-board super via new `_find_nearest_other_super()` helper and adds it to `wave.extra_destroys`. The existing cascade chain logic at the call site activates it if unactivated, or just pops it otherwise.
- **Magpie** (shape_4, uncommon, $75) — +2 gold per on-board tile matching the super's color × copies (Discount Jackpot). Easy Money adds +1 per copy on top.
- **Buffer** (passive, rare, $130) — New Board-scoped `_buffer_used_this_round` flag (auto-resets on Board reload). Same Reckless-branch hook as Match Mulligan: if flag unused, override Reckless commit and revert. MM takes priority so the player burns the consumable first.
- **Connoisseur** (passive, uncommon, $90) — Tracks distinct colors matched per round in `_connoisseur_colors_seen`. `_score_wave` adds `min(0.3, unique × 0.05) × copies` to the cascade multiplier (per-copy cap at +0.30×, stacks across copies). Respects Mult Lock the same way Last Stand does.

### Architecture
- **`RunData` state vars** (4 new, all save/load wired): `quick_hands_available` (round-scoped, set at round start), `saving_grace_used` (run-scoped, one-shot), `skip_tokens_used_this_ante` (ante-scoped, reset on ante crossover), `mulligan_armed` (round-scoped, cleared at fresh round entry). Plus `next_ante_boss_id` (Crystal Ball pre-roll).
- **`_pick_boss_for_ante(target_ante)` helper** in RunData extracts the endless-only gating logic from the old monolithic `_roll_boss()`. Both Crystal Ball's pre-roll and the standard roll go through it.
- **Match Mulligan fires BEFORE the Reckless check** — it commits the swap at 0 net cost (move_refunded +1 then move_made −1) regardless of whether the player owns Reckless. Resolution order on a Reckless matchless: MM (0-cost commit, consumes item) → Buffer (revert, flag consumed) → Reckless (2-swap commit).

---

## [Tommy] May 14, 2026 — Voucher pack (12 of 13 implemented)

Shipped the bulk of Tommy's voucher pack from yesterday's parallel implementation plan. 12 of 13 vouchers on `feature/voucher-pack-tommy`; Skip Insurance cut from the PR (needs a survivable-loss path that doesn't exist yet — will revisit once Austin's Saving Grace lands).

### The vouchers (12)
- **Stable Rerolls** ($150) — Reroll cost stops escalating; stays at base 5g per reroll for the run.
- **Rare Magnet** ($175) — Doubles the shop weight of rare jokers/items before each roll.
- **Negative Mirror** ($125) — Doubles `NEGATIVE_OFFER_CHANCE` (8% → 16%).
- **Generous Pension** ($150) — End-of-round leftover swaps pay 12g each (vs vanilla 10g).
- **Pawn Shop** ($150) — Sell refunds 75% of cost instead of 50%, **including negative jokers** (1.5× catalog cost instead of 1× catalog vanilla).
- **Branching Path** ($125) — RoundIntro shows 3 cards instead of 2. Draws 2 distinct alts from the full pool every round (ignores `ante_alt_offers_used` history so Round 2 always shows 2 different types).
- **Steady Hand** ($175) — `effective_picks = 0` in `compute_target_for`; difficulty no longer scales with repeated picks.
- **Modest Goals** ($200) — Final win-condition target multiplied by 0.9 after all other scaling.
- **Cascade Boost** ($150) — Implicit +1 Cascade Bonus stack via `effective_cascade_bonus_stacks()`.
- **Shape Library** ($125) — Halves cost of `shape_multiplier` and `spawn_tilt` items at roll time.
- **Lucky Spawn** ($100) — OR'd into the shiny spawn check so tiles can spawn shiny without Shiny Candy ownership (no double-roll if you own both).
- **Ante Stipend** ($125) — Grants one random common item at the start of each new ante.

### Architecture
- All 12 catalog entries appended to `Vouchers.catalog()`. Constants were pre-staged on `main` yesterday.
- 5 of the 7 pre-staged `effective_*` helpers in `RunData` filled in: `effective_leftover_swap_gold`, `effective_sell_refund_pct`, `effective_negative_chance`, `effective_cascade_bonus_stacks`, `effective_reroll_cost` (Tommy half — Free Reroll stub remains for Austin).
- `Shop._roll_offers` mutates duplicate pool entries (Rare Magnet weight, Shape Library cost). `_combined_pool()` already deep-duplicates so the catalog stays clean.
- `RunData.get_joker_sell_price` rewritten — reads catalog `cost` directly, computes `cost × NEGATIVE_COST_MULT (if negative) × effective_sell_refund_pct()`. Pawn Shop now boosts negatives too (matches literal "75% on all jokers" spec).
- `RoundIntro.gd` extended to support 3-card layout: duplicates the AltCard Panel at runtime, repositions cards at 90/490/890 px. Branching Path draws fresh from full pool each round (doesn't read/write `ante_alt_offers_used`).

### Skip Insurance cut
Spec was "refund 50% of last shop's spend on round loss." But losing a round in this game ends the run via `delete_save()` — there's no continue path for the refund to land at the next shop. All Skip Insurance infrastructure was removed from this PR. The voucher idea remains in `FUTURE_IDEAS.md` flagged for revival once a survivable-loss path exists (e.g. Saving Grace).

---

## [Tommy] May 13, 2026 — Voucher brainstorm + parallel implementation plan

Captured 13 new voucher ideas (added to `FUTURE_IDEAS.md` after deduping against Austin's 10), wrote a parallel implementation plan for both devs to use Sonnet agents in parallel tomorrow, and staged scaffolding to minimize merge conflicts.

### Added to FUTURE_IDEAS
- **Vouchers (13):** Stable Rerolls, Rare Magnet, Negative Mirror, Generous Pension, Pawn Shop, Branching Path, Steady Hand, Modest Goals, Cascade Boost, Shape Library, Lucky Spawn, Ante Stipend, Skip Insurance.
- **Design notes** block at the top of the Vouchers section: reroll stacking warning, per-ante roster sizing, "don't duplicate joker effects," discount compounding.

### Catalog stats now in README
- New "Content at a glance" block in `README.md` between `<!-- CONTENT-STATS:START -->` / `<!-- CONTENT-STATS:END -->` markers — auto-refreshed by `/wrapup`. Fixed a stale "9 bosses" reference. (Also caught a count error from earlier in the session: 46 jokers, not 47; rarity split 9/21/16, not 23/14/10.)

### Tomorrow's implementation plan
- Created `IMPLEMENTATION_PLAN.md` at repo root — coordination doc for Tommy + Austin to implement the full voucher/item/joker pack in parallel via Sonnet agents. Includes file ownership matrix, per-feature implementation notes, code anchor file:line citations, agent prompts, locked design decisions (Saving Grace = silent restore, Skip Token = instant-win at target, Super Catalyst CUT, reroll vouchers stack with 0g floor).

### Pre-staged scaffolding for tomorrow
- `scripts/Vouchers.gd`: added 23 new voucher ID constants (Tommy's 13 + Austin's 10) so helpers can reference them. Catalog dict entries still belong to the implementation PRs.
- `scripts/RunData.gd`: added 7 voucher-effect helpers (`effective_leftover_swap_gold`, `effective_interest_divisor`, `effective_sell_refund_pct`, `effective_shop_offer_count`, `effective_negative_chance`, `effective_cascade_bonus_stacks`, `effective_reroll_cost`) with vanilla defaults and TODO markers per dev. The reroll-cost helper is the only shared-write zone — Tommy fills Stable Rerolls, Austin fills Free Reroll, both apply in documented order.

### Wrapup process updates
- `.claude/commands/wrapup.md`: added Step 5b to refresh the CONTENT-STATS block in README on every wrapup. Verified the count commands against current source.
- `CLAUDE.md`: added one-line pointer to the CONTENT-STATS block in the Session Protocol section.

---

## [Austin] May 13, 2026 — FUTURE_IDEAS brainstorm: 10 vouchers, 9 items, 6 jokers

Logged a batch of design ideas into `FUTURE_IDEAS.md`. No code changes. The voucher pool got the deepest expansion since `Vouchers.gd` currently only has 3 entries — the thinnest catalog in the game. Pushed direct to main (doc-only, branch protection overridden for this commit).

### Added to FUTURE_IDEAS
- **Vouchers (10):** Crystal Ball, Foresight Permit, Bargain Hunter, Compound Interest, Endowment, Wider Selection, Free Reroll, Quick Hands, Saving Grace, Skip Token.
- **Items (9):** Foresight, Tile Freeze, Match Mulligan, Detonator, Mystery Box, Color Convert, Loose Pockets, Easy Money, Super Catalyst.
- **Jokers (6):** Risk Taker, Color Hoarder, Sniper, Magpie, Buffer, Connoisseur.

Each entry has a one-paragraph spec including approximate cost, category/rarity (for jokers and items), and noted synergies with existing systems (Last Stand, Patience is Key, Half-Price Rerolls, Raised Interest Cap, Drought boss, etc.). Ready to pick from when either of us wants a small implementation task.

---

## [Tommy] May 13, 2026 — Wildcard Candy item + dynamic consumable-button stack

Added the first item from the FUTURE_IDEAS "Power-ups / Match-Spawned Items" section: a rare $42 consumable that lets the player arm a 3-tile placement, converting normal candies into wildcards that count as any color in match detection. Persist until matched. This is the first time a tile flag has needed to mutate the matcher itself (vs. cotton candy / bomb / blackout which just block matching). Also refactored the left-column consumable-button stack into a `VBoxContainer` so visible buttons auto-stack from the top instead of leaving gaps where unowned items would sit.

### The item
- **Wildcard Candy** — Rare consumable, $42. Click the button → cursor goes into a 3-charge "place a wildcard" mode → click 3 normal candies. They become rainbow wildcards. Wildcards count as any color in match detection, persist until matched, fall with gravity normally. Cannot be placed on bombs, super candies, cotton candy, or existing wildcards. The item is consumed on the FIRST placement (matches Chromatic Bomb's "you committed" pattern) — pressing the button again before any placement disarms with a full refund; after the first placement, no cancel.

### Architecture
- `Tile.is_wildcard` flag + `set_wildcard()` setter + `_draw_wildcard()` (rotating rainbow wedges inside a pulsing halo, dark hex outline). Draws at top of `_draw` (above the super glow + shape passes) and short-circuits the normal candy shape — wildcards never show a single underlying color.
- `BoardMatcher` rewritten for wildcards: a new `_scan_line_runs(grid, horizontal)` is the single source of truth for run detection, used by both `find_all_matches` (via `_collect_line_matches`) and `classify_match_shapes`. Tracks `run_color` separately from `run_start` — a wildcard extends a run without anchoring its color, the first non-wildcard sets it, a different non-wildcard breaks it. Pure-wildcard runs DON'T match (need an anchor color to score as). Square 2×2 matches use a new `_resolve_square_color()` helper with the same anchor-required rule. `_is_matchable()` short-circuits to `true` for wildcards (bypassing the blackout-color check, since their underlying `type` is meaningless). Has-valid-move + swap simulator use a new `WILD_COLOR = -2` sentinel + `_run_along()` helper that treats wildcards as "matches any."
- **Non-backtracking.** A wildcard glued to a failed run (e.g. `R W B B B` — the W joins the failed RW run) stays with it; it doesn't re-attach to the BBB. Players place wildcards manually for $30, so the optimal alignment is expected.
- `BoardScorer.shape_multiplier` accepts a `tile_type < 0` for "no resolved color" (neutral 1.0× + Sweet Glaze, no shape boost). `Board._scoring_color_for(cell, tile, cell_colors)` does the wildcard-aware lookup. `_score_wave` now takes an optional `cell_colors: Dictionary` arg mapping `Vector2i -> resolved_color`. The cascade resolver builds this from the `groups` array before scoring + emitting `tiles_scored`.
- `Board._wildcard_charges_remaining` + `arm_wildcard_candy()` + `_handle_wildcard_candy_click()` flow. Two new signals (`wildcard_candy_used`, `wildcard_candy_placement`) — the second fires per click so the HUD can update the countdown.
- `Main.gd`: button now lives inside `$UI/ConsumableButtons` (the new VBoxContainer). Custom refresh shows "Place N candies" countdown while armed instead of the generic "Armed!" text. Left items label shows `Wildcard Candy ×N` in pink-magenta.
- Serialize/deserialize: new `wc` cell key persists the wildcard flag across mid-round saves.

### Consumable-button layout refactor
All 9 left-column consumable buttons (ScoreBurst, FreeLookahead, CherryPick, SuperCherryPick, BarrelRoll, ChromaticBomb, BombDiffuser, Reshuffle, WildcardCandy) moved into a new `ConsumableButtons` `VBoxContainer` at (24, 404)–(304, 800) with 4px separation and `custom_minimum_size.y = 40` on each button. Hidden buttons no longer reserve their slot, so a player who only owns Wildcard Candy sees one button right at the top of the column instead of an isolated button at the bottom. `Main.gd` @onready paths updated to `$UI/ConsumableButtons/...`.

### Synergies / interactions
- **Wildcard + Blackout boss** — Wildcards bypass blackout's `_is_matchable` filter entirely, so they can be used to match the blacked-out color through. Feature, not bug: you bought the counter.
- **Wildcard + Layered Jelly / Cotton Candy spread / Bomb spawning** — Wildcards are skipped by the boss's "pick a tile to convert" passes (bombs, CC spread); they CAN be cleared by adjacent matches (cotton candy adjacency, jelly damage) since those are position-based.
- **Wildcard + super candy anchor** — If a wildcard happens to land on a super-candy anchor cell, it's promoted in-place: `set_wildcard(false)` + `set_type(group.type)` before `mark_super()`. Otherwise the wildcard's draw priority would mask the super's color.
- **Wildcard + Chromatic Bomb** — Chromatic Bomb explicitly skips wildcards (color-agnostic tiles can't be the target of a single-color obliteration).
- **Wildcard + Re-shuffle** — Already skipped (same exclusion list as super / bomb / cotton candy).
- **Wildcard + Cherry Pick / Super Cherry Pick** — Allowed. The wildcard scores neutrally (1.0× shape mult, no color-collection credit) since it never joined a match.
- **Wildcard + Drought boss** — Each scored wildcard counts toward `_wave_cleared` normally. Refills never spawn wildcards (they only come from this item).

---

## [Tommy] May 13, 2026 — Two new bosses: Layered Jelly, Drought

Added two new boss modifiers (now 9 bosses, 7 base + 2 endless-only). Also pruned `FUTURE_IDEAS.md` of ideas already covered by existing systems (standard match powerups → super candy jokers; per-color base values → shape multipliers; coin-embedded tiles → Shiny Candy; per-match gravity → Gravity Shift boss).

### The bosses
- **Layered Jelly** — Forces the Jelly win condition with 3 layers per cell instead of 1. Cell count scales with ante (`5 + (ante - 1)` cells) so total layers = cells × 3. Player must steer matches to the same cells repeatedly — harder than normal jelly via concentration, not raw layer count.
- **Drought** *(BOSS_WAVE)* — New tiles stop falling. Every 6 tiles cleared earns a refill; threshold bumps by 2 per refill. The bank is cumulative across cascades AND swaps (chip away match-by-match), so per the playtest feedback you don't need to land a single monster cascade — just keep clearing tiles and refills arrive as the bank crosses each threshold. Threshold + bank persist across mid-round saves; both reset on Board reload (per-round). A single huge swap CAN still chain multiple refills back-to-back if the bank crosses multiple thresholds.

### Architecture
- `Bosses.BOSS_JELLY` / `Bosses.BOSS_WAVE` constants + catalog entries. Both eligible from ante 1.
- `RunData.JELLY_LAYERS_BOSS = 3` — read by `Board.spawn_jelly_tiles()` which now derives cell count from `jelly_target / layers_per_cell` when the boss is active. `Main._apply_boss_modifiers` forces `WIN_JELLY` + ante-scaled target via `apply_win_condition` then overrides `jelly_target = cells * 3`.
- `Board._wave_threshold` (round-scoped, persisted in `serialize`/`deserialize` so mid-round saves preserve the ramp) + `_wave_cleared_this_cascade` (per-cascade transient, reset at top of every `_resolve_cascade`).
- `_resolve_cascade()` got two surgical changes: (1) the in-cascade `_refill()` call is gated on `not wave_boss_active`, and (2) when the loop's match-search comes back empty, if the wave threshold has been met, a refill fires, the threshold bumps, and the loop continues so refilled tiles can cascade. The wave refill direction matches the cascade's current `gravity_direction` so Gravity Flip super stays consistent.
- New Board signal `wave_state_changed(cleared, threshold, refilled_this_cascade)`. Emitted only at end-of-cascade when wave boss is active.
- New `WaveProgressLabel` UI node + `Main._refresh_wave_label()` for a persistent "🌊 Wave X / N" indicator. Hint label flashes when a refill lands.
- Jelly visuals reworked for boss readability: `JellyLayer` now draws three distinct color tiers (light cyan → medium blue → deep saturated blue) at z=-1 (below tiles, so candies stay visible), and a new sibling `JellyBadgeLayer` draws a numeric layer-count pill at z=+2 (above tiles, so opaque candies like the square shape don't obstruct the number). Single-layer cells get no badge — normal jelly rounds keep their existing clean look. Three call sites that mutate `jelly_grid` route through `Board._refresh_jelly_overlay()` so both layers stay in sync.
- DebugMenu picks up both new bosses automatically (it iterates `Bosses.catalog()`).

### Synergies / interactions
- **Drought + Cherry Pick / Barrel Roll / Chromatic Bomb** — consumable cascades route through their own `_refill` outside `_resolve_cascade`, so consumables still refill the cells they emptied (only the player's match cascades are suppressed). Acceptable: consumables cost gold to buy, so they aren't a free bypass.
- **Drought + Gravity Flip super** — wave refill uses the cascade's current gravity direction, so a Gravity Flip-armed swap that earns a refill spawns tiles from the correct side.
- **Drought + Last Stand / Reckless / Free Lookahead** — all unchanged. Drought only touches refill timing, not swap/score mechanics.
- **Layered Jelly + Cherry Pick** — clearing one tile on a 3-layer cell still only peels 1 layer (per-match-clear, not per-tile). Same as normal jelly.
- **Layered Jelly + Color Bomb / Demolisher / large-radius super effects** — these clear many tiles in one wave, peeling many layers fast. Counts each cleared cell-with-jelly as one layer (existing `_damage_jelly_at` behavior).

---

## [Tommy] May 6, 2026 — Three new bosses: Spreading CC, Gravity Shift, Multi-Debuff

Added three new boss modifiers, doubling the boss pool from 4 to 7. Multi-Debuff is gated to endless mode (post-ante-8) since it stacks three penalties simultaneously.

### The bosses
- **Spreading Cotton Candy** — Forces the Cotton Candy win condition. Every 3 match groups (counted across cascades and consumable activations), one random non-CC tile converts to cotton candy AND `cotton_candy_target` ticks up by 1. Per the user's spec, the win bar grows in lockstep with the spread so the player can never just outrun it.
- **Gravity Shift** — Initial cascade gravity alternates between "down" and "right" each successful matched swap. Initial parity is randomized per round so the first swap's direction is unpredictable. Reuses the existing 2-direction `_apply_gravity` (already used by Gravity Flip joker), no new gravity engine needed.
- **Multi-Debuff** *(endless only)* — Stacks Tight Deadline (12 swaps) + Blackout (one color unmatchable) + Gold Drain (5g/swap). Filtered out of `RunData._roll_boss()` for any ante ≤ 8 via a new `Bosses.ENDLESS_ONLY` array + `is_endless_only(id)` static helper.

### Architecture notes
- Three new `Bosses.BOSS_*` constants and catalog entries. `is_endless_only(id)` static helper. `RunData._roll_boss` filters endless-only bosses out for the base 8 antes.
- New Board signal `cotton_candy_target_changed` so Spreading CC's target bumps trigger an immediate label refresh in Main without polling.
- Two new round-scoped Board vars: `_spread_cc_match_count` and `_gravity_shift_swap_index`. Both reset on Board scene reload (per-round) — not persisted across mid-round saves (acceptable: at most one wave's worth of progress lost on resume).
- `_initial_gravity_direction()` helper centralizes the boss-aware gravity start. Existing `wave.gravity_flipped` (from Gravity Flip joker) still applies on top — when the boss already set "right", the joker's flip becomes a no-op (acceptable interaction).
- Boss banner blackout-color note is now driven by `RunData.blackout_color >= 0` instead of `current_boss_id == BOSS_BLACKOUT`, so Multi-Debuff also displays the locked color.
- DebugMenu picks up the new bosses automatically (it iterates `Bosses.catalog()`).

### Synergies / interactions
- Cherry Pick can still adjacency-clear cotton candy during Spreading CC, giving the player a counterplay tool against the spread.
- Gravity Flip joker becomes a partial no-op during the boss's "right" phase — wasted activation but no break.
- Multi-Debuff in endless mode stacks intentionally with whatever items/jokers the player has accumulated. It's meant to be brutal.

---

## [Austin] May 6, 2026 — Player-chosen win conditions + start-of-ante boss reveal

Replaced the random per-round win-condition roll with a two-card RoundIntro screen between Shop and Main. Boss rounds remain random and untouched. The boss for an ante is now rolled at the **start** of the ante so RoundIntro can preview it (full modifier description, not just the name).

### How it plays
- **Card 1: Score** (always present). **Card 2: random alt** from `{collect_color, cotton_candy, jelly}`. The alt offered cannot repeat within the same ante — round 2's alt rolls from whatever round 1 didn't offer.
- **Difficulty curve**: each pick of a condition raises ITS target the next time it appears via `1 + 0.5 × picks` multiplier (Balatro 1×/1.5×/2× cadence). Picks accumulate run-long. Score's multiplier stacks on top of the existing ante curve.
- **collect_color** color is rolled randomly when chosen (player doesn't pick the color).
- **First round of a new run** skips RoundIntro and defaults to Score.

### Architecture
- New `scripts/RoundIntro.gd` + `scenes/RoundIntro.tscn`. Shop's "Next Round" routes through RoundIntro for non-boss rounds; boss rounds go straight to Main.
- New `RunData` fields: `win_condition_picks` (Dictionary), `pending_win_condition` (+color), `ante_alt_offers_used` (per-ante non-repeat tracker), `current_round_chosen_type` (drives the pick-bump in `advance_round`), `ante_boss_id`.
- New `RunData.compute_target_for(type)` and `apply_win_condition(type, color)`. `apply_win_condition` is idempotent — pick-bump is decoupled and runs once per round transition in `advance_round` (only when `current_round_chosen_type` is set), so Restart Round / mid-round saves can't double-bump difficulty.
- `_roll_boss()` now writes to `ante_boss_id`. `current_boss_id` (the active boss for in-round mechanics: Gold Drain swap, bomb timer, BombDefuseZone, Blackout color) is set only on boss-round entry by Main copying `ante_boss_id`. Cleared on non-boss rounds. Without this split, all boss mechanics would fire on the ante's normal rounds.

### Bugs caught and fixed during testing
- Boss modifier applying to every round (root: shared `current_boss_id`).
- BossPreview banner appearing in Shop and over the play board → removed entirely (per Austin: less is more).
- Win-condition state (e.g. cotton_candy 8/8) carrying into the next round and granting an instant win on the first move of the boss round.
- Score target inflating every Restart Round / DebugMenu close because `apply_win_condition` was bumping picks on every fresh-entry call.
- RoundIntro boss banner showing a scrollbar — widened to full width, set `fit_content = true`.

### Save migration
Old saves backfill `win_condition_picks` to all-zero, `ante_alt_offers_used` to `[]`, `pending_win_condition` to `""`, and roll `ante_boss_id` if missing.

### Cleanup pass (post-implementation)
Three-agent simplify review caught a few wins: deleted the now-stale `roll_win_condition()` (its inline targets diverged from `compute_target_for` — boss-round path now uses `apply_win_condition` with a random type for unified scaling), deleted one-line wrapper `get_target_score()`, simplified `apply_win_condition` defaults, collapsed near-duplicate handlers in RoundIntro into `_commit_choice` + `_apply_picks_hint`, collapsed redundant branching in `DebugMenu._on_force_win_condition`. Net `−73 lines` from the cleanup commit.

### DebugMenu
- Force Win Condition now sets `pending_win_condition` (consumed by Main on Restart Round) and treats the choice as a real player pick for bump tracking.
- New "Reset Pick Counts" button.

PR pending.

---

## [Tommy] May 6, 2026 — Joker Polish + copy-aware effect dispatch

Added a consumable that doubles one owned joker for the round, plus the underlying refactor that makes every joker effect copy-aware (most jokers previously hardcoded "presence == 1 copy" and ignored stacking entirely). Polish is the first item that exercises the >1-copies path, but the helper is general — future work like "duplicate a random joker" or copy-stacking shop offers can lean on it.

### Joker Polish item
- **60g, uncommon consumable.** Press the in-game button, modal lists every owned non-excluded joker. Click one → polished for the rest of the round. Round-scoped: cleared at fresh round start by Main, cleared if the polished joker is sold mid-round.
- **Excluded:** Stonks, Mult Lock, Reckless, Diagonal Hop, Long Reach, Shiny Candy. Reasons: binary-unlock passives (no doubling math), or awkward semantics (Stonks sell-value carry-over, Shiny spawn rate touches too many sites for v1).
- **Save/load:** `polished_joker_id` persisted on mid-round saves so a quit during a polished round resumes cleanly.

### `RunData.count_joker_copies(joker_id)` helper
Returns slot count + 1 if it's the polished joker. Single source of truth for "how many copies do I own" — replaces ad-hoc `owned.has(...)` checks that implicitly assumed 1 copy. Going forward: any new joker / item that wants to count copies should call this helper, not iterate `joker_slots` itself.

### Board.gd dispatch sites threaded
The whole point of Polish is that every effect doubles cleanly. The helper got threaded through ~14 sites:

- **Super-effect dispatch** (`_activate_super_candy`): one extra `_dispatch_super_effect` call when the polished id matches the effect id. Covers all 28 super-effect jokers in one line. Idempotent set/dict branches (Row Clearer, Area Bomb, etc.) are naturally safe.
- **Free Lookahead bank rate** (`_activate_super_candy`): `+= 2 * copies` instead of `+= 2`.
- **Streak per-swap** (`_try_swap`): `STREAK_PER_SWAP * copies`, capped by `STREAK_MAX`.
- **Per-group on-match** (`_apply_on_match_per_group`): Penny, Oversize, Lucky Refund, High Roller, Magnet (loop), Trickle (counter increment), Lone Wolf, Portfolio.
- **Per-wave on-match** (`_apply_on_match_per_wave`): Grizzled now compounds via `pow(factor, copies)`.
- **Dual Match** (`_apply_on_match`): bonus chips + refund moves × copies.
- **Score-wave passive multipliers** (`_score_wave`): Patience is Key, Last Stand.

### JokerPicker modal
Built programmatically (mirrors `ShapeColorPicker`). Lists owned non-excluded jokers in slot order, click-outside cancels without consuming the item. Empty list → hint label tells the player.

### Synergies worth knowing
- Score Nuke + Polish = +400 base chips on one super activation. Single largest single-wave swing in the game.
- Free Lookahead + Polish = +4 banked swaps per super candy instead of +2.
- Last Stand + Polish at 0 swaps = +1.0× cascade mult instead of +0.5×.
- Grizzled + Polish at round 9 ≈ ×1.96 cascade mult instead of ×1.4 (compound via `pow`, capped per-copy).
- Sell the polished joker mid-round → polish auto-clears (no ghost effect on a no-longer-owned joker).

PR — opening alongside this changelog entry.

---

## [Tommy] May 6, 2026 — 4 new items (10 catalog entries)

Three new consumables and a 6-color stacking permanent — dispatched in parallel by sonnet design agents that produced specs + draft code, then integrated together with a final synergy sweep.

### What landed
- **Chromatic Bomb** (60g rare consumable): pick a color via overlay, every non-special tile of that color clears and scores as one wave. Routes through `_score_wave` so cascade mults, shape mults, Shiny Candy, and collect-color win progress all fire. Excludes bombs and cotton candy from the sweep so the item can't be used as a backdoor defuse.
- **Bomb Diffuser** (18g uncommon consumable): instantly defuses the bomb with the lowest fuse. Routes through the existing `bomb_defused` signal so `WIN_DEFUSE_BOMBS` counts the defuse and Main's auto-respawn fires. Refunds gracefully if no bombs are on the board.
- **Re-shuffle** (40g uncommon consumable): randomizes every non-special tile's color. Retries up to 20 times to land on a no-immediate-match distribution; falls back to the deadlock resolver if it can't. Preserves bombs / super candies / cotton candy / jelly. Treats blackout color as forbidden everywhere.
- **Spawn Tilt × 6** (Circle / Square / Triangle / Diamond / Cross / Hexagon Tilt — 25g common, mirrors shape-multiplier pattern): each copy adds +5% spawn weight to that color, stacks unlimited. New `Board._weighted_random_type()` helper used by initial fill and refill; no-op fast path when zero copies owned.

### Shared color picker
New `ShapeColorPicker` (RefCounted) builds a modal color-picker overlay programmatically. Used by Chromatic Bomb on use. Renamed from the obvious `ColorPicker` because Godot has a built-in `ColorPicker` Control class that GDScript resolves first.

### Synergies worth knowing
- Chromatic Bomb on Blackout boss: clears the blacked-out color (intentional counter).
- Re-shuffle + Free Lookahead: banked swaps survive the reshuffle (Free Lookahead state isn't tied to tile types).
- Spawn Tilt + collect-color win condition: tilt toward the rolled color and you snowball it.
- Spawn Tilt + Sweet Glaze / shape boost: each multiplies the value of the more-common color.
- Bomb Diffuser outside Minefield: dead weight, by design.

PR [#33](https://github.com/tkneeland/match3/pull/33). +475 / −7 lines across 8 files.

---

## [Tommy] May 6, 2026 — Vouchers cost gold + refresh per ante (Balatro-style)

Vouchers were free post-boss freebies — felt rewarding for the wrong reasons. Now they cost real gold, force a real "voucher OR strong joker" decision, and stay visible in every shop with the offer rolled once per ante.

### Pricing
- **Extra Joker Slot** — 175g (above the priciest joker; permanent slot is the strongest run-long effect)
- **Raised Interest Cap** — 150g (compounds, pays itself back)
- **Half-Price Rerolls** — 125g (situational)

At ~30-50g/round earned, the cheapest voucher is 3-4 rounds of pure saving; the top one is 4-6. Real sacrifice territory — Balatro-style.

### Per-ante refresh
- New `RunData.ante_voucher_id`. Rolled in `start_new_run()` for ante 1; rolled in `advance_round()` whenever round-in-ante wraps to 1 (i.e., player just beat a boss).
- Same voucher visible across all 3 shops in an ante. Skip it round 1, it's still there round 2 + round 3. Beat the boss, fresh roll for the next ante.
- Persisted in save with a backfill: old saves missing `ante_voucher_id` get one rolled at load time, so existing runs aren't penalized.

### Shop UI
- Voucher card always shown (not boss-only). Renamed `_apply_boss_layout` → `_apply_voucher_layout`, always applied.
- Cost label shows `Xg`, buy button disables when broke. Charges gold via `spend_gold()` with refund-on-failure (mirrors item buy).
- Empty-state distinguishes "this ante's voucher already taken — wait for next ante." vs. "All vouchers purchased."
- Dropped the now-unused `voucher_offer_id` param from `RunData.set_shop_state` — voucher lives in RunData itself.
- Subtitle no longer mentions "choose a voucher" (since they're not free anymore).

PR [#31](https://github.com/tkneeland/match3/pull/31). +75 / −38 lines.

---

## [Tommy] May 6, 2026 — RunData.moves_remaining + string discriminator constants

Two cleanup wins from the original review bundled into one PR.

### moves_remaining moved to RunData
- The `Main.moves_remaining` setter that mirrored to `RunData.current_moves_remaining` (added in the May 6 jokers PR) was the kind of code smell CLAUDE.md flags — Main owned the canonical state but Board needed it for Last Stand scoring, so we kept a mirror. Now `RunData.moves_remaining` is the single source of truth. Main reads/writes `RunData.moves_remaining` directly. `current_moves_remaining` is gone.
- Save/load unchanged — `moves_remaining` still lives in `round_state` (Main's `_save_mid_round` writes it; `_ready` restores it). RunData itself doesn't persist it across runs (per-round value).

### String discriminator constants
Three categories of stringly-typed discriminators became named constants. Typos now fail at parse time, and Find Usages on the constant tells you every consumer.

- **Win conditions** (`RunData.WIN_*`): `"score"`, `"collect_color"`, `"cotton_candy"`, `"jelly"`, `"defuse_bombs"`. Hit Main, Board, RunData, DebugMenu.
- **Boss IDs** (`Bosses.BOSS_*`): `"gold_drain"`, `"tight_deadline"`, `"blackout"`, `"bomb_tiles"`. Hit Main, BombDefuseZone, Bosses catalog.
- **Voucher IDs** (`Vouchers.VOUCHER_*`): `"extra_joker_slot"`, `"half_price_rerolls"`, `"raised_interest_cap"`. Hit Main, Shop, RunData, Vouchers catalog.

Catalogs themselves use the constants for `id` and `effect` fields, so adding a new boss/voucher means adding one constant and using it everywhere — no more remembering exactly which spelling was used in which spot.

### Skipped
Joker categories (`"on_match"`, `"shape_4"`, etc.) were also flagged but they're more pervasive and tangled with display/dispatch logic. Deferred to a future PR.

### Numbers
`+27` lines net (mostly the constant definitions themselves), zero behavior change.

---

## [Tommy] May 6, 2026 — JokerHud extraction (Tier C refactor)

The biggest leftover from the four-agent code review: ~250 lines of joker slot HUD + tooltip + sell logic existed in near-verbatim copies between Main and Shop. They were already drifting (Shop's tooltip never got the live Patience-is-Key / Last-Stand math that Main had) and adding any feature meant editing two places.

### What landed
- New `scripts/JokerHud.gd` (extends `RefCounted`). Each scene constructs one in `_ready` and passes it the slot row container, tooltip panel, and labels.
- `JokerHud` owns: slot rendering (read-through to `RunData.joker_slots`), hover tracking with the sticky-bridge zone, tooltip show/hide/positioning, and the Sell button click → `RunData.sell_joker_at` + caller callback.

### Per-scene differences live as constructor params
- **Layout:** `LAYOUT_GRID` (Main wraps every `JOKER_SLOT_LIMIT` columns) vs `LAYOUT_ROW_CENTERED` (Shop centers a single row).
- **Tooltip preference:** `PREFER_ABOVE` (Main) vs `PREFER_BELOW` (Shop). Both flip if the preferred side would clip the viewport.
- **Description suffix provider:** an optional `Callable(jid, joker)` returning extra description text. Main supplies the live Patience/Last-Stand math; Shop leaves it unset.
- **Sold callback:** an optional `Callable(refund, joker)` fired after a sale. Main updates the round's hint + gold labels; Shop refreshes the whole shop (so freed slots re-enable joker buy buttons).

### Round-over guard
Main toggles `_joker_hud.set_enabled(not round_over)` from `_process`. When disabled, `update_tooltip()` no-ops and the tooltip auto-hides.

### Numbers
- `Main.gd`: −219 lines
- `Shop.gd`: −197 lines
- New `JokerHud.gd`: +315 lines
- Net: −101 lines, but the bigger win is single source of truth — adding a future joker with live tooltip math is now one edit, not two.

---

## [Tommy] May 6, 2026 — Shared UI helpers + Sweet Glaze shop bug fix

Extracted small Main↔Shop UI duplicates into `GameUI` and `Jokers` static helpers. Net −52 lines, plus one visible-bug fix.

### Bug fixed
- **Shop's items label was wrong for any Sweet Glaze owner.** Main folds Sweet Glaze's +0.05× per copy into every shape multiplier line and shows all 6 candy types when owned; Shop just rendered "Sweet Glaze" as a flat text line and never folded the +0.05× anywhere. After unifying both label-builders through `GameUI.format_shape_multiplier_lines(counts, font_size)`, Shop now matches Main — same fold-in, same all-6-types display.

### Helpers extracted
- `GameUI.format_shape_multiplier_lines(counts, font_size)` — sorted-descending shape-multiplier BBCode lines with Sweet Glaze fold-in.
- `GameUI.apply_rarity_border(panel, rarity, border_width=2)` — duplicates the panel's stylebox and stamps a rarity-colored border. Falls back to a freshly-built StyleBoxFlat if the inherited stylebox isn't one (Main previously silently no-oped in that case; now it draws correctly).
- `GameUI.paint_negative_border(panel)` — magenta override for negative-modifier jokers; replaces byte-identical helpers in Main and Shop.
- `GameUI.rarity_hex(rarity)` — hex form of `rarity_color()` for inline BBCode; replaces `Shop._rarity_hex`.
- `GameUI.NEGATIVE_HEX` — single source for `#c87df0`, was hardcoded in 3 places.
- `Jokers.slot_tint(category)` — pastel tint per joker category; replaces byte-identical `_joker_slot_tint` in Main and Shop.

### Visual consistency tweak
- Shop's joker SLOTS (the small 60px panels in the HUD strip) used to get a 3px rarity border because Shop reused `_apply_card_border` for both shop cards AND slots. They now use the default 2px slot border, matching Main. Shop CARDS still use 3px (passed explicitly).

### Notes
- `format_shape_multiplier_lines` benefits doubly from PR #27's catalog memoization: it iterates `counts.keys()` calling `Items.by_id`, which is now O(1).

---

## [Tommy] May 6, 2026 — Catalog memoization (Tier B perf)

Static catalogs (`Items.gd`, `Jokers.gd`, `Bosses.gd`, `Vouchers.gd`) used to rebuild their full dict array every `catalog()` / `by_id()` call. `BoardScorer.shape_multiplier()` hit `Items.shape_multiplier_id_for_type()` once per scored tile per cascade wave — and Joker dispatch hit `Jokers.by_id()` repeatedly per match group per wave. So a deep cascade with a few jokers triggered hundreds of catalog rebuilds.

### Changes
- Added `static var _cached_catalog` + `static var _cached_by_id` to all four catalog scripts. Lazy-initialized on first call. Subsequent calls return the cached array / dict by reference. `by_id()` is now an O(1) hashmap lookup.
- Documented the contract: **catalog returns are SHARED REFERENCES — DO NOT MUTATE**. Callers that need to mutate (sort, append, set fields) must call `.duplicate(true)` themselves.
- Fixed the three pre-existing mutators that would have corrupted the cache:
  - `Shop._combined_pool()` was `pool = Items.catalog()` then `pool.append(...)` — appended to cache. Now builds a fresh array of dict duplicates.
  - `Shop._offer_from_id()` returned cached dict directly; downstream `_apply_negative_modifier()` mutates it. Now returns `.duplicate(true)`.
  - `DebugMenu` sort sites `var x = Items.catalog(); x.sort_custom(...)` — sort was in-place on cache. Now `.duplicate()` first.
- Catalog-build code moved into private `_build_catalog()` helpers so `catalog()` itself stays small and obvious.

### Why this matters
Hot-path savings scale with cascade depth × joker count. On a deep cascade with 5 jokers and 4 waves, this avoids ~100 full-array rebuilds per swap. Behavior is unchanged — catalogs are immutable static data.

---

## [Tommy] May 6, 2026 — Critical bug fixes from full-game review

Ran a four-agent code review (reuse / quality / efficiency / architecture) over the entire game and shipped Tier-A fixes. All four are real gameplay bugs the agents caught.

### Bugs fixed
- **Fresh-entry save now happens AFTER side-effects** (`Main.gd:_ready`). The previous order — `save_game()` → spawn bombs / apply banked swaps / spawn cotton candy / spawn jelly — meant a quit-before-first-move reload would re-run every spawn from scratch. Banked swaps doubled, bombs respawned in fresh positions, jelly/cotton-candy layout re-rolled. Now the fresh-entry path applies all side-effects, then snapshots the round via `_save_mid_round()`. Quit-reload sees a populated `round_state` and goes through the mid-round branch.
- **Bomb-bottom-defuse matchless commit honors banked swap + resets streak** (`Board.gd:_try_swap`). The path that lets you push a bomb to the bottom row matchlessly was emitting `move_made` raw — ignoring an armed banked swap and not breaking the streak. Now: streak resets (consistent with Reckless and revert paths) and a banked swap, if armed, absorbs the cost (`move_refunded(+1)` BEFORE `move_made`, per the CLAUDE.md ordering rule).
- **Last Stand off-by-one mid-cascade** (`Board.gd:_score_wave`). `RunData.current_moves_remaining` isn't decremented until after `move_made`, so during the cascade triggered by a swap, Last Stand was reading the pre-swap count and over-paying by one tier. Added `_swap_in_progress` flag set around `_resolve_cascade()` in the success branch; Last Stand subtracts 1 when set. Consumable cascades (Cherry Pick / Barrel Roll) leave the flag false, so they read `current_moves_remaining` as-is — they don't consume a swap.
- **DebugMenu clear handlers no longer leak `bonus_joker_slots`** (`DebugMenu.gd`, `RunData.gd`). "Clear All Jokers" wasn't decrementing for negative jokers, and "Clear All Vouchers" was zeroing `bonus_joker_slots` outright — silently stripping a negative joker of its slot. Added `RunData.recompute_bonus_joker_slots()` which derives the count from `purchased_vouchers` and `joker_modifiers`. Both clear handlers now call it.

### Deferred
The review surfaced larger refactor opportunities (~250 lines of joker-HUD/tooltip duplication between Main and Shop; catalog-rebuild memoization for `Items.catalog()` / `Jokers.catalog()`; stringly-typed discriminators across categories/win-conditions/boss IDs; `Tile._process` per-frame `queue_redraw`). Tracked as Tier B/C — separate branches when we get to them.

---

## [Tommy] May 6, 2026 — Four new jokers + Negative modifier system

Filled out the joker catalog with three quick wins from the FUTURE_IDEAS backlog plus two brand-new movement jokers, and shipped the Negative-modifier system Balatro-style.

### New jokers
- **Last Stand** (passive, uncommon, 110g) — adds +0.10× to the cascade multiplier per swap remaining below 5 (max +0.50× at 0). Reads `RunData.current_moves_remaining`; respects Mult Lock freeze.
- **Dual Match** (on_match, rare, 120g) — when a single swap directly creates 2+ separate match groups (cascade_depth==0), grants +250 base chips and refunds 1 swap.
- **Diagonal Hop** (passive, rare, 140g) — unlocks 1-step diagonal swaps. Matchless diagonals revert as normal unless Reckless is owned.
- **Long Reach** (passive, rare, 140g) — unlocks 2-step straight-line swaps (horizontal or vertical). Synergizes with Diagonal Hop: owning both also unlocks 2-step diagonal swaps. Reckless still works the same way.

### Negative joker modifier
- 8% offer-time roll on any joker in the shop; 2× cost (and 2× sell price). Magenta NEGATIVE badge on shop card + ★-prefix and magenta border in slot HUD.
- **Pattern (matches Balatro):** purchasing bumps `RunData.bonus_joker_slots += 1`, so the slot count check passes naturally and the slot row grows. Selling decrements (clamped at 0). All the existing slot-limit math just works — no special-case branches needed once the slot-grant pattern was right.
- Persisted: `joker_modifiers` dict in main save, `offer_modifiers` array in shop_state so a saved/reloaded shop preserves which cards rolled negative.

### UI polish
- Joker slot `NameLabel` font now dynamically picks 10/9/8pt based on longest single word in the joker name, so "Barnstormer" no longer bleeds into the rarity border. Helper lives in `Jokers.slot_font_size_for(name)`; both Main and Shop slot renderers call it.

### Workflow
- Added Step 5 "Check for synergies (mandatory)" to `.claude/commands/new-feature.md` and a one-liner to CLAUDE.md. Going forward Claude scans the catalog for plausible interactions before reporting a new joker/item done. Triggered by Tommy noticing the Diagonal Hop / Long Reach combo himself instead of Claude proposing it.

### Technical
- `RunData.current_moves_remaining` mirrors `Main.moves_remaining` via a property setter so Board can read it during scoring.
- `Board._is_legal_swap_distance(delta)` centralizes swap legality; replaces the inline adjacency check.

---

## [Austin] May 5, 2026 — Minefield boss

New `bomb_tiles` boss ("Minefield") added as a fourth boss type.

### Mechanic
- Bombs spawn in the top 4 rows with a 10-move countdown timer; 3 bombs at round start, 2 more every 4 swaps
- Bombs fall with gravity and are fully swappable — player can actively push them toward the bottom row
- Getting a bomb to the bottom row defuses it (win condition); timer hitting 0 detonates — destroys a 3×3 area with no score awarded and costs 3 swaps
- If the field ever empties of bombs between spawns, a new one drops immediately
- Win condition: **Defuse Bombs** — boss-only, never rolls in normal rounds; target scales with ante (3 + 2×(ante-1))

### Technical
- `BombDefuseZone.gd` — new Node2D child of Board; draws a pulsing green strip + downward arrows on the bottom row during Minefield rounds
- Bomb tiles render with a countdown number; urgency pulse kicks in at timer ≤ 2
- Direct swap to bottom row defuses without needing a match (uses one swap)
- Full `serialize`/`deserialize` support — timer and position survive debug menu round-trips and save/load
- DebugMenu "Defuse Bombs" force win condition button for testing
- Fixed: defused tile gap now correctly triggers a gravity pass before refill (same fix as blackout)

---

## [Tommy] May 1, 2026 — /wrapup slash command

New `/wrapup` slash command added to `.claude/commands/wrapup.md` — available to both of us automatically (no setup needed after pulling).

Run `/wrapup` at the end of any session to:
- Check for uncommitted changes and clean up merged branches (local + remote)
- Verify CHANGELOG.md has a session entry, archive old entries if the file gets too long
- Cross-reference FUTURE_IDEAS.md against the codebase to find implemented ideas to remove
- Spot-check CLAUDE.md for stale architecture notes
- Output a clean summary report

---

## [Tommy + Austin] April 30, 2026 — Ante system merge, blackout fix, joker slot crash fix

### Merged
- **PR #19** — Full ante system (Stream A + B): bosses, vouchers, HUD ante display, blackout mechanic, win screen, endless mode
- **PR #20** — Blackout boss: immediate bottom-row scoring. `_pop_blackout_bottom_row` now loops with gravity until the bottom row is fully clear before refill, so chains of settling blackout tiles score right away instead of waiting for the next cascade
- **PR #21** (Austin) — Fixed hard crash and missing UI for 6th+ joker slots unlocked via `extra_joker_slot` voucher. Both `Main.gd` and `Shop.gd` now dynamically create missing slots via `_ensure_joker_slot()`; game screen wraps extras to a second row, shop keeps a single centered row

### Ideas added
- **Negative Jokers** added to `FUTURE_IDEAS.md` — rare shop modifier that lets a joker skip the slot limit at increased cost (Balatro-inspired)

---

## [Tommy] April 30, 2026 — Ante system data layer (Stream A)

Laid the data foundation for the full Balatro-style ante system. Austin's Stream B (boss effects + HUD) hooks directly into these contracts.

### Architecture
- `RunData`: `current_boss_id`, `purchased_vouchers`, `bonus_joker_slots`; computed helpers `get_ante()`, `get_round_in_ante()`, `is_boss_round()`
- `advance_round()` now calls `_roll_boss()` whenever the next round is a boss round (round 3 of each ante); clears `current_boss_id` otherwise
- Score targets replaced with ante-based brackets (`ANTE_BASE_TARGETS`): round 1 ×0.8, round 2 ×1.0, boss round ×1.25; endless scaling via ×1.75/ante beyond ante 8
- Obstacle counts now scale with ante: color tiles +3/ante, cotton candy +1/ante, jelly +2/ante
- Win-at-ante-8 hook: `is_boss_round()` on round 24 will trigger — Main needs to check this (Austin's work)

### New Files
- `scripts/Bosses.gd`: static catalog — `gold_drain`, `tight_deadline`, `blackout`
- `scripts/Vouchers.gd`: static catalog — `extra_joker_slot`, `half_price_rerolls`, `raised_interest_cap`; `available()` helper filters already-purchased

### Shop changes
- Post-boss shop shows a `VoucherCard` (added to `Shop.tscn`) and repositions the 3 item cards to a 4-column layout
- Voucher is free, 1 per boss win, non-repeating across the run
- Reroll cost respects `half_price_rerolls` voucher
- Subtitle now shows "Ante X · Round Y/3"
- Joker slots header reflects `bonus_joker_slots` (extra_joker_slot voucher)

### Main
- Interest cap raised to 100g when `raised_interest_cap` voucher is active

---

## [Tommy] April 30, 2026 — Jelly win condition

New fourth win condition. Score N tiles that sit on jelly-covered cells to clear the jelly and win the round.

### Gameplay
- Jelly is a positional ground layer (`jelly_grid: Array` parallel to `grid`) — survives gravity/refill, not tied to tile identity
- 12 cells receive jelly at round start (`BASE_JELLY_COUNT`); each cell starts with 1 layer (`JELLY_LAYERS_DEFAULT`)
- A jelly layer is removed when a tile **on that cell** is scored in a match (vs. cotton candy which requires adjacency)
- Multi-layer support built in: deeper layers render darker in the overlay
- Win condition rolled as 25% each: score / collect_color / cotton_candy / jelly

### Technical
- `RunData`: `jelly_target`, `jelly_destroyed`, constants; 4-way `roll_win_condition()`; save/load
- `Board`: `jelly_grid` initialized in `_init_grid()`; `signal jelly_layer_destroyed`; `spawn_jelly_tiles()`; `_damage_jelly_at()` called after `_pop_matches` each wave
- `JellyLayer.gd`: new Node2D script added as a child of Board in `_ready()`, draws translucent blue rects over jelly cells via `_draw()`
- `Main.gd`: `_on_jelly_layer_destroyed()` handler; `_refresh_jelly_label()`; result overlay text branches; `spawn_jelly_tiles()` on fresh round
- `Main.tscn`: `JellyProgressLabel` RichTextLabel node (clone of cotton candy label)
- `Board.serialize/deserialize`: `jelly_grid` flattened to 1D int array and restored on load
- `DebugMenu`: "Force Win Condition" section with buttons for all 4 types

### Bug fix
- Progress label overlap: `_refresh_color_progress_label`, `_refresh_cotton_candy_label`, and `_refresh_jelly_label` each called `score_label.show()` unconditionally when their type wasn't active, causing the score label to bleed through on top of the progress label. Now each only shows `score_label` when `win_condition_type == "score"`.

---

## [Tommy] April 30, 2026 — Cotton candy win condition + animations

New third win condition type alongside Score and Collect Color. Destroy N cotton candy obstacle tiles to win the round.

### Gameplay
- Cotton candy tiles spawn randomly (8 per round, tunable) at round start; visually distinct soft pink with pulsing halo + rotating swirl animation
- Cannot be swapped by the player; clicking them as source or destination silently rejects the move
- Destroyed via adjacency: any cotton candy tile neighboring a cleared match cell is destroyed and refilled normally
- Adjacency destruction applies across all cascade waves, deduped per wave
- HUD shows "Candy X / Y" progress label (replaces score label in this mode)
- Win/lose overlays updated with candy progress text

### Technical
- `BoardMatcher._is_matchable()` helper — cotton candy tiles treated as obstacles, never appear in match groups, break adjacency runs
- `Board.spawn_cotton_candy_tiles()` public method — called at fresh round start (not on deserialized mid-round saves)
- `Board._destroy_adjacent_cotton_candy()` — N/S/E/W neighbor detection, pops destroyed tiles with animation, emits `cotton_candy_destroyed` signal
- `RunData.cotton_candy_target` and `cotton_candy_destroyed` state vars; both serialized/deserialized for save/continue
- `Tile._draw_cotton_candy()` animated: pulsing outer halo (2 Hz) + rotating swirl (1 rev per ~5s) for visibility

### Playtest Results
All 11 items verified: spawn count, swap rejection, match detection, adjacency destruction across cascades, win/lose triggers, HUD label, save/continue, animations all work as designed.

---

## [Austin] April 22, 2026 — New jokers: Stonks + Patience is Key

### Stonks (common, 30g, on_match)
Investment joker — starts with 0g sell value and gains +1g per match group, carrying over between rounds. Sell button shows the live accumulated value.

### Patience is Key (rare, 130g, passive)
Each unactivated super candy on the board adds +0.25× to the cascade multiplier when scoring. Rewards building up super candies before triggering them. Hovering the joker mid-round shows the live count and current bonus (e.g. "3 super candies → +0.75×"). In the shop, the static description is shown.

### Technical
- `RunData.get_joker_sell_price()` added for dynamic sell prices; used by `sell_joker_at()`, Main.gd, and Shop.gd.
- `Board.count_super_candies()` public helper scans the grid for idle super tiles.
- `Board.PATIENCE_MULT_PER_SUPER = 0.25` const; bonus applied in `_score_wave()` on top of the cascade multiplier.

---

## [Austin] April 22, 2026 — Debug menu

A full debug menu accessible from the Start Menu, Shop, and mid-game (beneath "Save & Quit to Menu"). Controlled by `RunData.DEBUG_MENU_ENABLED: bool` — set to `false` to hide all entry points for release builds.

### Features
- **Gold editor** — SpinBox to set gold to any value; applied immediately on Set or on any navigation action.
- **Round selector** — SpinBox to set round number; from mid-game, Set Round instantly restarts the round. From Start Menu/Shop, applied on Start Game/Go to Shop.
- **Joker picker** — full alphabetical list of all jokers with Add buttons (disabled when owned or slots full) and a Clear All button. Slot count shown in header.
- **Item picker** — full alphabetical list of all items with stackable Add buttons. Permanent and consumable items show a live `×N` count; instant items (Extra Turns, Banked Swap) fire immediately as normal.
- **Go to Shop** — jumps straight to the shop with current debug settings applied.
- **Restart Round / Start Game** — applies all spinbox values and starts a fresh round.
- **Close** — returns to whichever scene opened the menu (Main restores the live board state).

### Technical
- `scenes/DebugMenu.tscn` + `scripts/DebugMenu.gd` — UI built entirely in code. `static var caller` tracks the entry point ("main", "shop", "start_menu").
- `RunData.set_saved_round_state()` added so Main can snapshot the live board before navigating to the debug menu and restore it on Close.
- `RunData.DEBUG_MENU_ENABLED` const gates all button visibility across all three scenes.

---

## [Tommy] April 24, 2026 — Simplify Pass 2: Board.gd decomposition

Board.gd was a 1841-line god object. Pass 2 extracted two focused modules and tightened consumable state.

### New files
- **BoardMatcher.gd** (338 lines) — all match detection as pure static functions. `find_all_matches`, `classify_match_shapes`, `has_valid_move`, `shape_to_joker_category`. `include_squares` is now an explicit param (no internal RunData access). SHAPE_* constants live here.
- **BoardScorer.gd** (38 lines) — `shape_multiplier`, `cascade_multiplier`, `BASE_SCORE_PER_TILE`. Pure formulas; RunData is read but never written.

### Board.gd changes
- Removed all match detection (−253 lines): `_find_all_matches`, `_classify_match_shapes`, `_dsu_*`, helpers, `_has_valid_move`, `_swap_creates_match`, `_type_in_match`, `_type_in_square`. All callers updated to `BoardMatcher.*`.
- Removed `_shape_multiplier` and `_cascade_multiplier` — replaced with `BoardScorer.*` calls. `BASE_SCORE_PER_TILE` moved to BoardScorer; Main.gd updated.
- Consolidated 3 parallel armed-consumable bools (`_cherry_pick_armed`, `_super_cherry_pick_armed`, `_barrel_roll_armed`) into one `_armed_consumable: String`. Shared `_arm_consumable(kind)` helper eliminates the three duplicate arm methods. Public API (`is_cherry_pick_armed` etc.) unchanged.
- Net: Board.gd 1841 → 1442 lines (−399).

### Skipped
- JokerHooks.gd extraction: the on-match dispatch already centralizes 9 joker IDs in 2 helpers; extracting to a static module would force `board._trickle_counter` and `board._apply_magnet()` back-references — worse coupling, not better.

---

## [Austin] April 22, 2026 — Stonks joker

- Added **Stonks** (common, 30g, on_match): an investment joker with 0g starting sell value that gains +1g sell value after every match group. Sell value carries over between rounds and is shown live on the sell button tooltip.
- `RunData.get_joker_sell_price()` added as a dynamic sell price helper — returns `stonks_value` for Stonks, static catalog value for all other jokers. Used by `sell_joker_at()`, Main.gd, and Shop.gd sell buttons.
- `stonks_value` persisted in save/load, reset on new run.

---

## [Tommy] April 20, 2026 — Cherry Pick + Super Cherry Pick shop items

- Added **Cherry Pick** (uncommon, 13g, consumable): arm it, then click any non-super candy to destroy and score it instantly at no swap cost. Stackable; each purchase adds one charge.
- Added **Super Cherry Pick** (rare, 38g, consumable): same as Cherry Pick but also works on super candies — clicking one triggers its full activation (effects, chains, scoring).

---

## [Austin] April 20, 2026 — Alternate win condition: collect X tiles of random color

### New feature: collect_color win condition
Each round now randomly (50/50) rolls one of two win conditions:
- **Score** — reach the target score as before
- **Collect Color** — collect 18 tiles of a randomly chosen candy color

When collect_color is active, the score label is replaced by a colored symbol + progress counter (e.g. `● 0 / 18`) in the same font/position. The target is flat 18 tiles for all rounds for now — scaling to be tuned in a future session.

### Technical changes
- **RunData.gd** — `win_condition_type`, `win_condition_color`, `win_condition_color_target`, `win_condition_color_progress` fields; `roll_win_condition()` called at fresh round start; full save/load persistence
- **Board.gd** — new `tiles_scored(type_counts)` signal emitted each cascade wave with a per-type tile count
- **Main.gd** — `_on_tiles_scored()` handler tracks color progress and sets `pending_win`; `_refresh_color_progress_label()` swaps the score label for the color progress label in collect_color rounds; result overlay text is condition-appropriate
- **Main.tscn** — `ColorProgressLabel` RichTextLabel added at the same position as ScoreLabel

### Git workflow fix
Discovered that Claude was creating git worktrees for each session, which breaks GitHub Desktop and causes branch conflicts. Documented the fix in memory: Claude should only work in the branch already checked out at session start, never create new worktrees.

---

## [Austin] April 20, 2026 — Claude Code project config + tooling setup

### No game code changed this session — infrastructure only.

### Claude Code optimizations added
Three new files committed to `.claude/`:
- **`.claude/settings.json`** — permissions allowlist for common read/git/PowerShell ops. Reduces "allow this?" prompts during normal dev work.
- **`.claude/rules/gdscript.md`** — lazy-loads into context automatically when Claude touches any `.gd` file. Contains the core architecture rules (RunData as source of truth, signal ordering, scoring formula, Godot 4 patterns) so they don't need to live in the main context files.
- **`.claude/commands/new-feature.md`** — `/new-feature` slash command. Use it when adding a joker, shop item, or mechanic — it walks through spec → approve → implement → verify with the correct file targets already baked in.

### Godot MCP attempted, not viable on business account
Tried to hook Claude up to Godot directly via `@coding-solo/godot-mcp` (would have let Claude launch the game, read logs, inspect scenes). Company policy on the Jahnel Claude account blocks custom MCPs. Workaround: paste Godot's Output panel logs into the chat for troubleshooting. MCP setup was fully reverted — no leftover config.

### GitHub CLI installed
`gh` CLI installed via winget and authenticated (`agage-JG`). Future PRs can be created directly from Claude Code sessions without needing GitHub Desktop or the browser.

---

## [Tommy] April 20, 2026 (pre-push cleanup) — debug print → push_error, README overhaul

### Board.gd — debug print replaced with push_error
- The Phase 2/3 stub fallback `print("[Board] super effect not yet implemented")` replaced with `push_error(...)`. All 34 joker effects are now wired so this branch should never fire in normal play; if it does (e.g. a future catalog typo), it surfaces as a visible editor error rather than silent console noise.

### README.md — full rewrite
- Replaced stale "early prototype" placeholder with a proper project README.
- Added: how to run the game, a plain-English explanation of the core loop, the shop, jokers, match shapes, and beginner tips.
- Added: full project file structure with one-line descriptions of every scene, script, and markdown file.
- Added: explanation of the Claude context file system (CLAUDE_tommy.md, CLAUDE_austin.md, archive files, CHANGELOG.md) so any visitor to the repo understands the collaboration setup.

---

## [Tommy] April 17, 2026

### Core match-3 prototype built
- Full 8×8 grid with 6 tile types, click-to-swap, match detection (3, 4, 5+ runs), gravity, refill, and cascade scoring

### Round structure added
- Target score (500) and moves counter (20) — win by hitting the score, lose by running out of moves
- Board locks on round end, result overlay shows win/lose message, Play Again button restarts

### Gold payout added
- Earn 10 gold per leftover move on a win — shown in result overlay and tracked in HUD
- No gold on a loss

### Colorblind-friendly tile shapes
- Replaced flat ColorRects with custom-drawn shapes: circle, square, triangle, diamond, cross, hexagon
- Each type has a distinct shape AND color (blue, orange, magenta, cyan, yellow, light grey)

### Landscape layout (1280×800)
- Viewport expanded to 1280×800 with stretch scaling enabled
- Board centered, left panel for score/moves, right panel for gold — room for future HUD elements on both sides

### Game design brainstorm documented
- Full ideas doc added to CLAUDE_tommy.md: currency system, match-shape powerups, shop items, level goals, scoring, boss levels, visuals, audio

---

## [Tommy] April 18, 2026 — Polish, balance, and QoL pass

### Balance changes
- Extra Turns price: 40g → 70g (above the 50g value of 5 leftover moves — makes it a real decision)
- Cascade Bonus price: 30g → 50g
- Cascade multiplier formula: +0.5×/stack/depth → +0.25×/stack/depth (smoother scaling)
- Shape boost multiplier: +1× per copy → +0.25× per copy (same curve)
- Starting moves: 30 → 20 (minimum score with all moves = 600, above the 500 target)

### Shape icons everywhere
- Tiles are now drawn shapes (circle, square, triangle, diamond, cross, hexagon) with colorblind-friendly palette — replaced flat ColorRects
- In-game HUD items panel: shape boosts now display as large colored unicode icons (●◆▲ etc.) with multiplier, instead of text names
- Shop cards: shape boost cards show a large colored icon as the card name; descriptions reference the icon inline
- All icons use BBCode in RichTextLabel nodes — easy to swap for real art later via [img] tags

### Bug fixes / QoL
- Win popup now waits for all cascade animations to fully resolve before appearing
- Deadlock detection added: after every cascade, checks if any valid swap exists; if not, auto-shuffles tile types and flashes "No moves — board shuffled!" in the hint bar
- Item descriptions updated to reflect correct multiplier values (+0.25× not +1×)
- Viewport: 1280×800 landscape with stretch scaling — game scales with window size

### Shared changelog system added
- `CHANGELOG.md` created for cross-collaborator session summaries
- Both CLAUDE_tommy.md and CLAUDE_austin.md updated with session protocol to read and write the changelog each session

---

## [Tommy] April 17, 2026 (later) — Shop system built

### RunData singleton
- New `scripts/RunData.gd` autoloaded as `RunData` — holds gold, round number, owned items, consumables, pending bonus moves across scene changes
- Target score scales +200 per round (round 1 = 500, round 2 = 700, ...); starting moves stays at 20 unless Extra Turns buys +5 for the next round

### Shop scene
- New `scenes/Shop.tscn` + `scripts/Shop.gd` — 3 random items from the Items catalog, 5-gold reroll, "Start Round N+1" button
- Visited between rounds; "Enter Shop" button on the win overlay navigates there
- Loss now offers "Start New Run" which wipes RunData and reloads Main

### Item catalog
- New `scripts/Items.gd` — static catalog of every shop item. Four launch effects live:
  - **Extra Turns** (40g, instant): +5 starting moves for the next round
  - **Cascade Bonus** (30g, permanent, stacks): cascades in one turn scale score (depth 1 = 1×, 2 = 1.5×, 3 = 2×, ... per stack)
  - **Score Burst** (15g, consumable): in-round button adds +100 score
  - **Shape Boost ×6** (25g each, permanent, stacks): +1× per copy when matching that tile type

### Board scoring hooks
- `Board._resolve_cascade()` now tracks 0-based cascade depth and runs every match wave through shape + cascade multipliers from RunData
- Added `Board.add_score(amount)` public method so Score Burst can add score without faking a match

### Main HUD updated
- New `RoundLabel` (left), `ItemsLabel` (right, lists owned permanents), `ScoreBurstButton` (right, only visible when owned + round live)
- Gold now lives in RunData, not a local var

### Files touched
- Added: `scripts/RunData.gd`, `scripts/Items.gd`, `scripts/Shop.gd`, `scenes/Shop.tscn`
- Modified: `scripts/Main.gd`, `scripts/Board.gd`, `scenes/Main.tscn`, `project.godot` (autoload registration)

---

## [Tommy] April 18, 2026 (later) — Joker system Phase 1 (architecture only)

Claude (Opus 4.7) built the joker system foundation. **Phase 1 is code-complete but unplaytested — effects are deliberately stubbed.** Phases 2 and 3 (wiring the 34 effects) are blocked on Tommy's playtest approval so we don't build on a shaky architecture.

### What's in
- **`scripts/Jokers.gd`** — static catalog of all 34 jokers from the spec. Fields: id, name, description, cost, sell_price (50% floored), category, effect, weight (inversely proportional to cost), is_joker flag. Categories: on_match (7), shape_4 (6), shape_intersection (7), shape_5 (7), shape_square (6), passive (2).
- **Match-shape detection** — `Board._classify_match_shapes()` uses union-find over horizontal/vertical runs to classify each match component as 3-only / 4 / 5+ / Intersection (T/L/+) / Square (2×2). 2×2 squares are *invisible* to the match system unless a Square joker is owned (per spec).
- **Super candy system** — a tile marked with `is_super=true` survives the match it was spawned from and sits on the board with a pulsing gold ring (Tile.gd `_draw_super_glow()`). Any 3+ match that includes it *activates* it on the next cascade pass. Activation is stubbed — prints to console.
- **Joker slots in RunData** — 5 slots, `add_joker`/`remove_joker_at`/`sell_joker_at` (refund=50% floor), `has_joker_for_shape`/`get_jokers_for_shape`/`get_jokers_for_category` hooks for Board.
- **Shop integration** — Jokers and Items share one weighted random pool (weight = 1000/cost). Shop cards badge "Joker — 4-in-a-row" etc. Buy disables to "Slots full" when jokers available but slots full. Items also got `weight` field for unified weighting.
- **HUD joker slots (right panel)** — 5 mini cards, tinted by category. Hover → floating tooltip with name/category/description + Sell button. Mid-round selling allowed per spec. Sticky-hover rule prevents flicker between slot and tooltip.
- **Super candy tooltip** — floating Panel (mouse_filter=IGNORE) appears next to the hovered super candy, lists all joker effects attached, clamps to viewport, flips left if it would clip right.

### What's out (deliberately)
- Joker **effects** are not wired. Activating a super candy prints `[super candy] activating shape=X effects=[...]` and that's it. No score/gold/move changes from joker effects.
- Free Swap / Shiny Candy — catalog entries only.

### Why stop here
Phase 1 is about making sure the architecture feels right (shop balance, HUD ergonomics, super candy visibility + hover UX, spawn/activate flow). Rewiring these layers once 34 effects depend on them would be painful. Playtest checklist is at the bottom of CLAUDE_tommy.md.

### Files touched
- Added: `scripts/Jokers.gd`
- Modified: `scripts/Items.gd`, `scripts/RunData.gd`, `scripts/Tile.gd`, `scripts/Board.gd`, `scripts/Shop.gd`, `scenes/Main.tscn`, `scripts/Main.gd`

---

## [Tommy] April 18, 2026 (even later) — Phase 1 playtest fixes

Three small UX fixes from Tommy's first playtest.

- **Shop excludes owned jokers.** `Shop._combined_pool()` now skips any joker id already sitting in a slot — no more offers you can't use.
- **Joker tooltip is sticky across the gap.** Moving the mouse from the slot up to the tooltip used to hide it mid-traversal (because of an 8px dead zone between slot and tooltip). Added a bridge rect covering the gap on the shared horizontal strip, plus 6px forgiveness padding, so the sell path is seamless.
- **Tooltips scale to their text.** Both joker and super candy tooltips now resize to fit content instead of using fixed scene dimensions. Long stacked descriptions (multiple effects on one super candy) render fully — no scrollbar.

Files touched: `scripts/Shop.gd`, `scripts/Main.gd`.

---

## [Tommy] April 18, 2026 (end of day) — Joker system Phase 2 (19 effects wired)

Claude (Opus 4.7) wired 19 of the remaining 32 joker effects across three categories. Phase 2 is code-complete and ready for playtest; Phase 3 (Intersection + 5-in-a-row + Free Swap + Shiny Candy) is still blocked.

### Scoring pipeline refactored
Each cascade iteration now builds a `wave` context dict that carries `bonus_chips`, `extra_destroys` (scored pops), `void_destroys` (unscored pops), `moves_refunded`, `virtual_depth`, and `skip_gravity` between the dispatcher layer and scoring/popping. `_resolve_cascade()`, `_score_wave()`, `_activate_super_candy()`, `_dispatch_super_effect()`, and `_dispatch_on_match_effects()` all share this context. Freeze Frame and Combo Seed carry forward across waves within one cascade via locals on `_resolve_cascade`.

### New Board signal: `move_refunded(count)`
Main listens and bumps `moves_remaining`. Fires before `move_made`, so refunds offset the current swap's move cost naturally.

### Cross-cascade Board state
- `_streak_bonus` (+2 per successful swap, cap 10, reset on failed swap)
- `_trickle_counter` (rolls over every 10 match groups → +1 move)

### Effects wired (tuning constants all at top of Board.gd)
- **On-every-match (per match group):** Penny (+1g), Oversize (+15 chips / tile beyond 3), Lucky Refund (10%), High Roller (20%), Streak (+2/swap cap +10), Magnet (recolor 1 tile → most common), Trickle (+1 move / 10 groups).
- **4-in-a-row supers:** Row Clearer, Column Clearer, Scatter (3 random, scored), Score Spike (+75 chips), Move Refund (+1), Gold Vein (+50g).
- **Square supers:** Gold Cube (round×10g), Interest Spike (double-dips), Score Mirror (×1.25 snapshot), Combo Seed (+3 virtual depth, persists), Freeze Frame (pause gravity+refill for rest of cascade), Void (remove least-common color, NOT scored).

### Phase 3 stubs
Unimplemented effect ids print `[Board] super effect 'X' not yet implemented` and no-op. Phase 3 covers Intersection (7), 5-in-a-row (7), Free Swap, Shiny Candy.

### Files touched
- Modified: `scripts/Board.gd` (pipeline refactor + 19 effect handlers, ~300 new lines), `scripts/Main.gd` (`_on_move_refunded` handler + signal connection)
- No scene changes

### Playtest checklist
Full per-effect test steps in CLAUDE_tommy.md — covers each joker individually plus stacking combos and edge cases (refund at 0 moves, Score Mirror near target score, Freeze Frame mid-cascade, Void on a single-color board).

---

## [Tommy] April 19, 2026 — Joker system Phase 3 (all 34 jokers wired) + starting-board fix

Claude (Opus 4.7) wired the final 14 super effects + both passive jokers, plus a small bug fix Tommy flagged from his Phase 2 playtest.

### Bug fix — Square joker starting board
`Board._random_type_avoid_match()` now also avoids 2×2 same-color clusters when a Square joker is owned. Previously the starting board could contain a pre-existing 2×2 square (a valid match once the joker is equipped), giving the player a free match on turn 1.

### Intersection super effects (7)
Transmute (recolor all tiles of one color → another), Area Bomb (3×3 destroy), Gravity Flip (gravity → right for the rest of the cascade), Color Sweep (5×5 same-color destroy), Gilded (+25% current gold as chips), Free Lookahead (the swap AFTER activation is refunded — activating swap pays normally; implemented via a two-flag promotion, `_free_move_armed_this_swap` → `_free_move_armed`), Multiplier Surge (+1 virtual depth, persists across cascade).

### 5-in-a-row super effects (7)
Move Surge (+3 moves), Jackpot (+gold = on-board tiles matching super's color), Full Cross (row AND column clear), Score Nuke (+200 chips), Demolisher (5×5 destroy), Color Bomb (destroy all of super's color on the board), Multiplier Lock (freeze cascade mult at snapshot value for the rest of the round).

### Passive jokers (2)
**Shiny Candy** — `Tile.is_shiny` + small gold sparkle overlay + 12% spawn chance on init/refill when joker owned; +5g per scored shiny tile (covers matches AND extra_destroys, excludes void_destroys). **Free Swap** — HUD button on the right panel; arming commits the next matchless swap instead of reverting, at a cost of 2 moves (via `move_refunded.emit(-1)` alongside the normal `move_made.emit()`). Arm flag persists across successful swaps; consumed only on matchless commit.

### Architecture additions
- New Board cross-round state: `_round_mult_lock`, `_free_move_armed` + `_free_move_armed_this_swap` (two-flag promotion), `_free_swap_armed`.
- New cascade-scoped state: `mult_surge_bonus`, `gravity_direction`.
- New `wave` dict keys: `mult_surge_added`, `gravity_flipped`, `transmutes[]`.
- Gravity + refill take a `direction: String` param — supports "down" (default) and "right" for Gravity Flip.
- `_cascade_multiplier()` returns `_round_mult_lock` if set, overriding the dynamic formula for the rest of the round.
- `move_refunded` signal now carries negative counts (used by Free Swap for extra-cost). `Main._on_move_refunded` branches on sign.
- `Main._process` polls `RunData.gold` each frame to refresh the HUD (cheaper than a `gold_changed` signal through RunData given how many effects touch gold).

### Files touched
- Modified: `scripts/Board.gd` (P3 constants, state, 14 super effect cases, 6 helpers, directional gravity/refill, mult lock override, shiny gold, starting-board fix), `scripts/Tile.gd` (shiny state + sparkle drawing), `scripts/Main.gd` (Free Swap button wiring, negative-refund hint, gold poll), `scenes/Main.tscn` (FreeSwapButton)
- No new files

### Playtest checklist
27-step checklist in CLAUDE_tommy.md — one test per new effect + passives, plus stacking combos (Mult Lock + Mult Surge + Combo Seed, Area Bomb + Shiny, Free Lookahead + Free Swap) and edge cases (single-color transmute, Free Swap armed at round end, Shiny Candy sold mid-round).

---

## [Tommy] April 19, 2026 (later) — Shop-side joker HUD

Tommy asked for the joker slot HUD to be visible on the Shop screen so jokers can be sold / inspected without going back into a round (matches Balatro's always-visible joker row).

- `scenes/Shop.tscn`: added `JokersHeader` + `JokerSlots` (5 slots, same 60×110 size as Main.tscn) centered at y=128–266, and `JokerTooltip` (hidden, positioned dynamically). Shifted Card1/2/3 from y=180–620 → y=280–720. Shifted RerollButton, NextRoundButton, StatusLabel down by 36px.
- `scripts/Shop.gd`: added `_joker_tooltip_index`, `@onready` refs for the new nodes, a `_process()` loop for hover detection, and near-verbatim copies of Main.gd's joker HUD functions (`_refresh_joker_slots`, `_joker_slot_tint`, `_update_joker_tooltip`, `_mouse_in_joker_sticky_zone`, `_show_joker_tooltip`, `_resize_joker_tooltip`, `_position_joker_tooltip`, `_hide_joker_tooltip`, `_on_joker_sell_pressed`). Tooltip positioning flipped to prefer BELOW the slot (since slots are near the top) with above as fallback. Dropped the redundant inline "Jokers (N/5): name, name, ..." line from `_refresh_items_label()` since the HUD replaces it. `_on_joker_sell_pressed` calls `_refresh_all()` so buy buttons re-enable when a joker is sold (freeing a slot).

---

## [Tommy] April 20, 2026 — HUD restructure, rarity system, Sweet Glaze, shop persistence, Free Lookahead banking, new-game confirmation

### HUD restructure (right panel)
- Renamed "Items" right-panel header to "Match Stats"
- Added `ChipsFormulaLabel` (sage green, left-aligned) showing live formula: `10 chips/tile + N chips` (Streak + Lone Wolf bonuses)
- Moved Score Burst display + button to the **left panel** under a new "Items" header (`LeftItemsHeaderLabel` + `LeftItemsLabel`)
- Removed `StreakLabel` from right panel (streak bonus now reflected in formula label)
- Added `FreeLookaheadButton` to left panel for manually spending banked swaps

### Rarity system — jokers and items
- **Jokers.gd fully rewritten:** decoupled rarity from activation type. Each joker has an explicit `rarity` field (common / uncommon / rare) with weighted shop odds (common=100, uncommon=30, rare=10). Previously weight derived from cost.
- **Items.gd updated:** all purchasable items now have a `rarity` field and weight derived from it (same weight constants as jokers).
- Rarity assignments: Score Burst/shape multipliers → common; Extra Turns/Cascade Bonus/Sweet Glaze → uncommon.

### Rarity color outlines everywhere
- Shop cards: `StyleBoxFlat` border applied per card based on rarity (silver=common, blue=uncommon, gold=rare). Joker type label simplified to `"Joker — X"` (no rarity prefix — shown separately).
- Rarity name shown as small colored BBCode text below item/joker name on each shop card.
- Joker slots in Shop and in-game HUD: same rarity-colored `StyleBoxFlat` border applied when slot is filled.

### Sweet Glaze item (new)
- Adds +0.05× to the shape multiplier for ALL 6 candy types simultaneously. Effect stored as `"global_boost"` in RunData permanent items; `Board._shape_multiplier()` adds `float(global_count) * 0.05`. Cost: 32g (uncommon). When owned, `_refresh_items_label()` in Main shows all 6 shape types with their boosted values (no new display row needed).

### Shop state persistence
- `RunData` now stores `_shop_state` dict (offer IDs + reroll count). Saved to `save_data.json` alongside all other run state.
- `Shop._ready()` restores previous offers and reroll cost from `RunData.get_shop_state()` instead of rolling fresh if a saved state exists.
- Shop auto-saves state on every reroll and purchase.

### Free Lookahead — manual banking + broader counting
- All super candy activations (not just Free Lookahead candy itself) now count toward the bank when the joker is owned. Moved counting from `_dispatch_super_effect()` to `_activate_super_candy()`.
- Bank displayed in left HUD under Items as "Banked Swaps: N".
- Player manually spends banked swaps via the `FreeLookaheadButton` ("Use Banked Swap (N)" / "Swap Armed!") instead of auto-consuming. `Board.arm_free_swap()` decrements bank and sets `_free_swap_queued`.

### New game confirmation dialog
- If save exists at round ≥ 2, pressing "New Game" in the Start Menu shows a `ConfirmationDialog`: "You have a run in progress at Round N. Starting a new game will overwrite your save. Are you sure?" with "Yes, Start Over" / "No, Go Back" buttons.

### Files touched
- Modified: `scripts/Jokers.gd`, `scripts/Items.gd`, `scripts/RunData.gd`, `scripts/Board.gd`, `scripts/Main.gd`, `scripts/Shop.gd`, `scripts/StartMenu.gd`, `scenes/Main.tscn`

---

## [Tommy] April 20, 2026 (even later) — Reckless rename, banked swap fix, "Swaps" terminology, save migration

### Reckless joker (formerly "Free Swap")
- Joker renamed from "Free Swap" → **"Reckless"** (id: `"reckless"`). Old name implied free swaps; new name reflects the risk of committing a matchless swap.
- Description updated: "Matchless swaps succeed without reverting instead of being cancelled, but cost 1 extra swap (2 total). A banked swap absorbs the full cost."
- `RunData.load_game()` now migrates old saves: any `"free_swap"` in joker_slots is replaced with `"reckless"` on load. Tommy's existing save is automatically upgraded.

### Banked swap + Reckless interaction fix
- Bug: when a banked swap was armed and the player committed a Reckless matchless swap, the banked swap wasn't used and the player was still charged 2 swaps.
- Fix: `Board._try_swap()` matchless branch now checks `_free_swap_queued` first. If armed, emits `move_refunded(+1)` BEFORE `move_made` (so moves_remaining never briefly dips incorrectly), net cost = 0. If not armed, falls through to the standard 2-swap cost.

### "Swaps" terminology
- All user-facing "Moves" / "moves" display text updated to "Swaps" / "swaps": HUD counter, round-end win/loss messages, hint bar ("+N swap(s) added", "Reckless — N extra swap(s) spent"), shuffle notice, MovesLabel default text in Main.tscn.
- "Move Refund" joker → **"Swap Refund"**; "Move Surge" joker → **"Swap Surge"** (ids unchanged; no migration needed).

### CLAUDE_tommy.md restructure
- Old file was 35,789 tokens (too large to read in one shot). Restructured into a lean ~3,000-token working reference. Full session logs remain in CHANGELOG.md.

### Files touched
- Modified: `scripts/Board.gd`, `scripts/RunData.gd`, `scripts/Main.gd`, `scripts/Jokers.gd`, `scenes/Main.tscn`, `CLAUDE_tommy.md`

---

## [Tommy] April 20, 2026 (later) — Banked Swap shop item + Free Lookahead buff

### Banked Swap — new shop item
- Common, 16g, "instant" category. Grants 1 banked swap immediately, added to the player's bank at the start of the next round.
- Repeats in the shop pool: because item slots are never filtered by ownership (only jokers are), the player can buy as many as they want across rerolls and visits.
- Shop items label shows "Banked Swaps (pending): N" when any have been purchased but not yet applied.
- `RunData.pending_banked_swaps` mirrors `pending_bonus_moves`; `Board.add_banked_swaps(n)` is the public deposit method; both consumed at round start in `Main._ready()`.

### Free Lookahead buff
- Each super candy activation now banks **2** swaps instead of 1 (changed `_free_move_armed_this_swap += 1` → `+= 2` in `_activate_super_candy()`).

### Banked swap HUD/button no longer gated on joker ownership
- `_refresh_left_items_label()` and `_refresh_free_lookahead_button()` no longer check `_player_has_joker_id("free_lookahead")` — the "Use Banked Swap" button and left-panel count appear for any player who has banked swaps, regardless of how they got them.

### Sold joker eligibility confirmed
- Already correct: `_combined_pool()` excludes jokers currently in `RunData.joker_slots`. Selling removes the id from that array, so a sold joker is immediately eligible to reappear in the shop pool.

### Files touched
- Modified: `scripts/Items.gd`, `scripts/RunData.gd`, `scripts/Board.gd`, `scripts/Main.gd`, `scripts/Shop.gd`

---

## [Tommy] April 23, 2026 — Token optimization + new jokers/items session

### Token optimization pass
- Trimmed `CLAUDE_tommy.md` from 181 → 125 lines (~30% smaller). Joker catalog (34 entries), Future Plans, and Architectural Notes for Austin moved to `CLAUDE_tommy_archive.md`. Completed save-migration note removed from mechanics reference.
- Created persistent memory system: `user_tommy.md` (Tommy's profile) and `feedback_model_selection.md` (proactive model suggestions). MEMORY.md index initialized.
- Model switched to Sonnet 4.6 for implementation work (was Haiku).

### Stale branch cleanup
- Deleted local branches: `feature/git-workflow-standards`, `feature/pop-candy-item`
- Deleted remote branches: `claude/alt-win-conditions`, `claude/upbeat-heisenberg-c167e1`, `feature/git-workflow-standards`, `feature/more-jokers`

### New jokers — PR #10
- **Portfolio** (on_match, rare, 90g): every match earns base chips = 1/10th of the total sell value of other owned jokers.
- **Grizzled** (on_match, rare, 120g): xMult — multiplies cascade multiplier by (1.0 + √round/8), rounded to nearest 0.1, capped at ×2.0.
- **Piñata** (shape_5, rare, 130g): super candy activation gives 1 random common item. Banked Swap variant activates immediately via `Board.add_banked_swaps(1)`.
- **Barnstormer** (shape_intersection, rare, 120g): super candy activation adds 1 Barrel Roll to inventory.

### New item — PR #10
- **Barrel Roll** (consumable, uncommon, 40g): arm it, click any candy — rotates a 3×3 grid centered on that candy 90° clockwise. Costs no swaps. Shows in HUD items list and has its own button.

### Debug menu tooltips — PR #11
- Hovering over a joker or item name in the debug menu now shows its description as a Godot built-in tooltip. `mouse_filter = MOUSE_FILTER_PASS` set on name labels to enable hover events.

### Files touched
- Modified: `scripts/Board.gd`, `scripts/Jokers.gd`, `scripts/Items.gd`, `scripts/Main.gd`, `scripts/DebugMenu.gd`, `scenes/Main.tscn`, `CLAUDE_tommy.md`, `CLAUDE_tommy_archive.md`

### Barrel Roll animation — PR #12
Barrel Roll now animates tiles along circular arcs (90° CW rotation) matching the existing fall animation timing (`FALL_TIME`). Uses `tween_method` + `_barrel_roll_arc()` helper. Arc math: in Godot's Y-down space, 90° CW = +PI/2 radians; tile at offset (dx,dy) rotates to (-dy,dx). Center tile (r < 1px) snaps to destination. After animation completes, standard gravity + refill + cascade resolve fires.

### Debug menu tooltips (custom floating panel) — PR #13 + fix PR #14
- Replaced Godot's built-in `tooltip_text` (unreliable inside nested ScrollContainers) with a custom floating `PanelContainer` driven by `mouse_entered` / `mouse_exited` signals on each name label.
- Labels set `MOUSE_FILTER_STOP` to capture hover events inside the scroll area.
- Initial fix (PR #13) used `Panel` with `custom_minimum_size = Vector2(280, 0)` — rendered at near-zero width (1 char/line) because `Panel` is not a layout container and ignores `custom_minimum_size` when anchored to a plain `Control`.
- Final fix (PR #14): switched to `PanelContainer`, which respects `custom_minimum_size` as a layout container. Tooltip now renders at correct width with proper word-wrap.

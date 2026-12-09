# Plan: #185 Charged candies and random-walk chain lightning (core mechanic)

Status: **ACCEPTED 2026-12-09** (hive pass, tommykneeland; cap decided by the owner on #190; D1-D4 recommended options taken) (Atlas `/atlas-plan`, 2026-12-09). Red-team: round 1 REVISE (unprovable A4/A6 checks; trigger-set reading), revised; round 2 REVISE (A9 had only self-report evidence; A6 regression guard could not fail; walk-blocking and cap-extension readings not flagged), revised again below. Per `/atlas-plan` the two-cycle limit is reached: **a person must accept this revision (or ask for a third review) before `/atlas-implement`.**
Contract: GitHub issue #185 (Decided section + owner decision of 2026-12-09: cap = 24 lightning pops per swap). Parent epic #184. This plan does not restate or amend the contract; it says how to build it.
Base: `main` @ `0347c1e`. Branch: `feat/issue-185-charged-chain-lightning`.

## 1. Intent

Add the **charged** candy flag and the **chain lightning** it fires, as a self-contained Board mechanic that the later pieces plug into:
#186 (charging joker: refills spawn charged), #187 (+chain length), #188 (+forks), #189 (+charge rate), #262 (Lightning upgrade: a matched candy fires a bolt).
Nothing in the shop produces charged candies until #186, so this ticket is exercised through scenarios, unit tests and a scenario playtest.

## 2. Answers this plan proposes for the ticket's open questions

These are the tuning/design questions the ticket leaves open. The plan picks the option that fits the Decided rules and the code; **approving this plan approves these answers**. Any one can be overridden at plan review without changing the rest of the structure.

| # | Open question | Proposed answer | Why |
|---|---|---|---|
| Q1 | Base chain length / fork count | 3 hops, 1 bolt (the ticket's starting points), as `Lightning.BASE_CHAIN_LENGTH` / `BASE_FORKS` behind `Lightning.chain_length()` / `fork_count()` | #187/#188 only change those two functions |
| Q2 | Safety cap | **24 lightning pops per swap** (decided). Counted per `_resolve_cascade` call: one per player swap, one per consumable use. Bolts past the cap stop; queued charged candies do not fire. `MAX_CASCADE_ITERATIONS` unchanged | Decided by owner 2026-12-09 |
| Q3 | Can a bolt pop a super or a wildcard? | **No.** Supers and wildcards are blocked cells, like stone/glass/bombs/cotton candy | "Bolts target plain candies only". Letting bolts activate supers would let one bolt set off a 37-cell Demolisher and bypass the 24 cap. A charged super/wildcard popped by a match still fires (it pops) |
| Q4 | Which wave do bolt pops land in? | **The same wave as the trigger**, via `wave.extra_destroys` (the Blast #260 path). No new wave, no extra cascade depth | Fits `_resolve_cascade` with no new loop; scores with the trigger wave's multipliers; counts for Big Pop / Collect Color / Rainbow exactly like matched tiles (Q42) |
| Q5 | Visuals | A `LightningOverlay` child of Board draws each bolt as a jagged line growing hop by hop (about 0.25 s at 1x animation speed), then fades; the pop animation runs after it. Charged candies show a small flickering zig-zag spark in the top-left corner (shiny's sparkle is top-right). Drawn with lines, no glyphs (web-safe) | Ticket: "a bolt line drawn hop by hop" |
| Q6 | Mid-round save/load | Board `serialize` writes `"ch": true` per charged cell; `deserialize` restores it; missing key = not charged, so old saves load unchanged and no `SAVE_VERSION` bump | Same as `is_shiny` (`"sh"`) |


### Design calls that need an explicit owner answer at plan review

These are not open questions in the ticket; they are readings of a Decided item, so they are listed separately and must be confirmed (or changed) by a person, not approved by default.

- **D1 Which pops count as a trigger.** Decided: "a charged candy that pops, from a match, a blast or another bolt, fires its bolts."
  - **Recommended (a):** a charged candy fires when it pops in a `_resolve_cascade` wave: matched, in `extra_destroys` (Blast upgrade, super effects, bolts) or in `void_destroys`. Pops outside the cascade resolver do **not** fire: the direct pops of consumables (Cherry Pick, Super Cherry Pick, Chromatic Bomb, Detonator, Sugar Crusher), Minefield bomb detonation (which scores nothing today), the Blackout bottom-row sweep and cotton-candy adjacency clears. Precedent: Big Pop excludes consumable blasts (B10). The follow-on cascade of a consumable runs through `_resolve_cascade`, so charged candies matched there do fire. Cheapest and keeps every lightning pop inside the one cap counter.
  - (b) Also fire on the Detonator / Sugar Crusher / Chromatic Bomb direct pops and on bomb detonation ("a blast" read broadly). Needs a lightning hook in each `BoardConsumables` destroy site and in bomb detonation, each with its own scoring path; adds about 5 call sites and scenarios.
  - Cells kept as super-spawn anchors do not pop and so do not fire either way; a charged anchor keeps its charge when it becomes a super (like shiny) and fires when that super later pops. Intended.
- **D2 Bolt pops and special tiles next to them.** Decided: bolts "don't affect layers (jelly, seeds)" and skip cotton candy as targets.
  - **Recommended:** lightning-only cells are left out of `_damage_jelly_at` (Decided) **and** out of `_destroy_adjacent_cotton_candy` (a reading: a bolt never clears cotton candy, even by adjacency). They still count for Drought's `_wave_cleared` (they are scored tiles).
  - Alternative: bolt pops clear adjacent cotton candy like any other pop.
- **D3 What blocks a bolt's walk.** Decided: "each hop steps to a random adjacent cell it hasn't hit yet".
  - **Recommended:** a bolt may not step onto a cell that is already popping this wave (matched, blasted, super-cleared) or that any bolt already hit this wave. Those cells are popping anyway, so stepping on them would spend the 24 budget on nothing. Effect: bolts start next to their own match and are boxed in a little more often.
  - Alternative: only the bolt's own previous hits block it; it may pass over already-popping cells without popping or spending budget (a pass-through hop still counts toward chain length).
- **D4 The cap outside player swaps.** The owner decided "24 candies per swap".
  - **Recommended:** the counter resets at the top of every `_resolve_cascade` call, which is once per player swap and once per consumable use, so a consumable's follow-on cascade gets its own 24.
  - Alternative: consumable cascades share the cap of the last swap, or get none.

## 3. Rules as implemented (the algorithm)

- Directions: the 8 neighbours (`Lightning.DIRS8`).
- A cell is a **bolt target** when it holds a tile that is not a super, wildcard, bomb or cotton candy, and is not already in this wave's pop set, not a super-spawn cell, and not already hit by lightning this wave. (Blackout-color candies are plain candies and are valid targets; future stone/glass/seeds extend this one predicate, `Board._is_bolt_target`.)
- Resolution (`Lightning.resolve`), FIFO over a queue of origins:
  - each origin fires `fork_count()` bolts; a bolt starts at the origin and makes up to `chain_length()` hops; each hop picks uniformly at random (`randi()`) among the valid target neighbours of its current cell, pops it and moves there; no valid neighbour = the bolt ends early ("boxed in");
  - a hit cell whose tile is charged is appended to the queue (recursion only through charged candies);
  - every hit decrements the per-swap budget (starts at 24); at 0 everything stops.
- Output: the hit cells (added to `wave.extra_destroys` and `wave.lightning_cells`) and one path per bolt (`[origin, hop1, hop2, ...]`) for the overlay.
- Origin entry point is generic (`Board._fire_lightning(origins, wave, blocked)`), so #262 can fire a bolt from a non-charged matched candy without new plumbing.

## 4. Affected areas

| File | Change | Shared-file note |
|---|---|---|
| `scripts/Lightning.gd` (new) | `class_name Lightning extends RefCounted`: constants (`BASE_CHAIN_LENGTH = 3`, `BASE_FORKS = 1`, `POPS_PER_SWAP_CAP = 24`, `DIRS8`), `chain_length()`, `fork_count()`, pure `resolve(origins, is_target: Callable, is_charged: Callable, chain_len, forks, budget) -> {"hits": Array, "paths": Array}` | new |
| `scripts/LightningOverlay.gd` (new) | `extends Node2D`, `play(paths, cell_to_pos: Callable, duration: float)` awaitable; draws + fades bolt polylines. Board passes `_anim(BOLT_TIME)` (`BOLT_TIME = 0.25`), so `RunData.animation_speed_multiplier` scales it (scenario suite runs at 0.01x) | new |
| `scripts/Tile.gd` | `is_charged`, `set_charged(on)`, `_draw_charged_spark()` drawn **after** the bomb/cotton/super/wildcard/plain branch chain (before the selection ring), so charged supers and wildcards show the spark too; one `_refresh_process()` helper replaces the repeated `set_process(...)` expressions (includes `is_charged`; this also fixes `set_shiny`, `clear_super`, `set_cotton_candy`, which today omit some flags: a small behaviour fix beyond the ticket, to be listed in the PR); `set_bomb(true)` / `set_cotton_candy(true)` clear the charge; `mark_super` keeps it | not hot |
| `scripts/Board.gd` | (a) `_lightning_budget` var, reset to `Lightning.POPS_PER_SWAP_CAP` at the top of `_resolve_cascade`; (b) small testable helpers: `_is_bolt_target(cell, blocked)`, `_lightning_origins(matches, wave, spawn_plan) -> Array` (charged tiles in matches ∪ extra_destroys ∪ void_destroys, minus spawn cells), `_fire_lightning(origins, wave, blocked) -> Array` (paths; adds hits to `wave.extra_destroys` and `wave.lightning_cells`, decrements the budget, `stat_add("lightning", n)`), `_layer_cells(pop_cells, wave) -> Array` (pop set minus `wave.lightning_cells`); (c) hook in `_resolve_cascade` right after `_plan_spark_wildcards` (after the super chain loop, transmutes and spawn planning, before `score_cells` is built), so the unchanged score/pop code picks bolt cells up from `extra_destroys`; (d) overlay `play` awaited just before `_pop_matches` (skipped when not in tree or no paths); (e) `_damage_jelly_at` and `_destroy_adjacent_cotton_candy` get `_layer_cells(pop_cells, wave)`; (f) `serialize`/`deserialize` `"ch"`; (g) overlay child created in `_ready` next to ColorSenseOverlay. New helper functions count as additive edits | **hot**: additive edits only, no moves/reformatting; post `Touching scripts/Board.gd: ...` on #185 |
| `scripts/RunData.gd` | append `"lightning": 0, "lightning_credited": 0, "lightning_wave_pop": 0` to `stats_new()` (missing keys tolerated, no save bump). `lightning` = bolt hits (`_fire_lightning`); `lightning_credited` = bolt cells counted into the wave's `_type_counts` (the `tiles_scored` emit that feeds Collect Color and Rainbow), bumped in that loop; `lightning_wave_pop` = `stat_max` of `pop_cells.size()` on waves that have lightning cells, next to the Big Pop bump. They are also calibration data for #186-#189 tuning | **hot**: one-line append |
| `scripts/Scenarios.gd` | new optional scenario key `charged: [Vector2i]` → `"ch": true` in `board_data`; 3 scenarios (section 6); doc comment for the key | append only |
| `tools/scenario_suite.gd` | `_changed_cells` also compares the `ch` flag | small addition |
| `tests/suite.gd` | `_test_lightning()` + call in the runner list | append only |
| `CLAUDE.md` | one Non-Obvious Mechanics entry "Chain lightning (#185)" (hook site, trigger set, cap, exclusions, extension points for #186-#189/#262) | via `/wrapup` |
| `changelog.d/<YYYY-MM-DD>-chain-lightning.md` | fragment, dated on the day it is written | new |

**Out of scope:** the charging joker (#186), the three booster items (#187-#189), the Lightning upgrade (#262), any shop/catalog/joker/item entry, DebugMenu changes, stone/glass/seeds (not in the code yet), balance tuning (playtest #205), `CONTEXT.md`.

## 5. Ordered steps

1. `Lightning.gd` + its unit tests (pure, no scene) — red/green first.
2. `Tile.gd` flag, spark drawing, `_refresh_process()`; serialize/deserialize `"ch"` in Board + round-trip unit test.
3. Board hook: budget reset, `_is_bolt_target`, `_fire_lightning`, wave integration, layer/cotton exclusion, stat. Unit tests on a `Board.new()` grid (no tree, overlay skipped).
4. `LightningOverlay.gd` + wiring in `_ready` and before `_pop_matches`.
5. `Scenarios.gd` `charged` key + 3 scenarios; run the full scenario suite.
6. Boot check, full tests, full scenarios, windowed scenario playtest with screenshots; `/wrapup` (CLAUDE.md entry, changelog fragment); PR.

Dependencies: none open. #186-#189 and #262 depend on this ticket, not the reverse.

## 6. Acceptance coverage and verification map

Run surface: local Godot 4.6.2 headless + GitHub Actions CI; manual windowed playtest. A fresh worktree needs `godot --headless --path . --import` once before any check (class_name globals), else the boot check prints parse errors.

| AC (ticket Decided item / DoD) | Check | Command / action | Expected | Earliest checkpoint | Evidence invalidated by |
|---|---|---|---|---|---|
| A1 Charged flag with a visible spark; matches normally | unit: `set_charged` sets flag, a charged candy still matches (`BoardMatcher.find_all_matches` on a grid with a charged run); visual: screenshot after the swap settles on `lightning_cap`, whose board also holds a charged super `"*"` at (0,0) (bolts skip it, so it survives) among about 35 remaining charged candies | `godot --headless --path . -s tests/run.gd`; `godot --path . -- --playtest scenario=lightning_cap autoplay=1 shot=test-results/185/lightning_cap_after.png` | tests pass; PNG shows the spark top-left on charged plain candies and on the charged super | step 2 / step 6 | edits to Tile._draw, BoardMatcher |
| A2 A charged candy that pops from a match, a blast or another bolt fires fork-count bolts (trigger set per D1) | unit: `Lightning.resolve` fires `forks` bolts per origin; unit on `_lightning_origins`: returns charged cells from matches, from `extra_destroys` (a blast) and from `void_destroys`, and not a charged spawn-anchor cell or an uncharged cell; scenario `lightning_basic` | tests; `godot --headless --path . -s tools/scenario_runner.gd -- --scenario=lightning_basic` | PASS; `lightning` stat 3 | step 3 / step 5 | edits to the hook placement or trigger set |
| A3 Random walk: 8 directions, no revisits, ends at chain length or when boxed in | unit: seeded walks stay 8-adjacent, no duplicate cell, length ≤ 3, boxed-in origin (all neighbours blocked) yields 0 hits, a corridor yields exactly its length | tests | all `_check`s pass | step 1 | edits to Lightning.gd |
| A4 Candy only: skip stone/glass/bombs/cotton candy (and supers, wildcards per Q3); no effect on jelly/seeds (and cotton adjacency per D2) | unit: `_is_bolt_target` false for null, bomb, cotton candy, super, wildcard, popping cell, spawn cell; true for plain and Blackout-color candy. Unit on `_layer_cells`: returns the pop set minus `wave.lightning_cells`; then `_damage_jelly_at(_layer_cells(...))` on a `Board.new()` jelly grid leaves jelly under a lightning-only cell unchanged and peels it under a matched cell; `_destroy_adjacent_cotton_candy` is not awaited in unit tests, so the D2 check is the `_layer_cells` output plus code review of the call site | tests | pass | step 3 | edits to predicate / layer calls |
| A5 Recursion only through charged candies | unit: hitting a charged cell enqueues it, hitting a plain one does not; scenario `lightning_chain` | tests; `--scenario=lightning_chain` | `lightning` ≥ 4 | step 1 / step 5 | Lightning.gd |
| A6 Win credit: score + Big Pop + Collect Color + Rainbow | (1) Unit: `_fire_lightning` puts every hit into `wave.extra_destroys`; `_score_wave([bolt cells], wave)` on a `Board.new()` grid returns 10 per plain cell (scores like a matched tile), with RunData scoring state saved, cleared and restored as `_test_upgrades` does. (2) Scenario `lightning_basic` measures the real wave: `lightning_credited_min 3` (all 3 bolt cells reached `tiles_scored`, i.e. Collect Color and Rainbow) and `lightning_wave_pop_min 6` (the wave that fired lightning popped 3 matched + 3 bolt cells, i.e. Big Pop). If the hook lands after `score_cells` is built, or bolt cells leave the pop set, these stats fall and the scenario fails | `--scenario=lightning_basic` | PASS | step 3 / step 5 | edits to score/pop set construction, the swap or the board |
| A7 Cap 24 per swap (owner decision) | unit: `resolve` with budget 24 on an all-charged 8x8 stops at exactly 24 hits; scenario `lightning_cap` (whole board charged) | `--scenario=lightning_cap` | `lightning` min 24, max 24 (across all waves of the swap) | step 1 / step 5 | budget reset site |
| A8 Mid-round save/load of the charged flag | unit: `serialize` writes `ch` only for charged tiles; `deserialize` restores it; a grid without `ch` loads uncharged; existing `_test_save_roundtrip` still passes | tests | pass | step 2 | serialize/deserialize edits |
| A9 Bolt line drawn hop by hop | **required video** (motion is material, testing.md): Godot Movie Maker, `godot --path . --write-movie test-results/185/lightning_chain.avi --fixed-fps 30 -- --playtest scenario=lightning_chain autoplay=1 shot=test-results/185/lightning_chain_end.png` (quits after the shot). If the AVI is over about 5 MB, write a PNG sequence instead (`--write-movie test-results/185/bolt/frame.png`) and commit only the frames that show the bolt growing (at least 3, one per hop). Committed under `test-results/185/`, linked from the PR | windowed run | frames show each bolt line growing one hop at a time from its charged candy, then fading, before the candies pop | step 6 | overlay edits, BOLT_TIME |
| DoD boot | boot check | `godot --headless --path . --quit 2>&1 \| grep -E "SCRIPT ERROR\|Failed to load script"` | prints nothing | each step | any .gd edit |
| DoD tests | full suite | `godot --headless --path . -s tests/run.gd` | `N passed, 0 failed` (baseline 630), exit 0, no SCRIPT ERROR | each step | any edit |
| DoD scenarios | full suite | `godot --headless --path . -s tools/scenario_runner.gd -- --all` | `14 passed, 0 failed, 14 total` (baseline 11 + 3) | step 5 | any Board/Scenarios edit |
| DoD playtest | manual: `godot --path . -- --playtest scenario=lightning_cap save=1`, play the round on (leftover charged candies keep firing), quit mid-round, relaunch and Continue. **`save=1` overwrites the real saved run on that machine**; back up `user://` saves first | described in PR (supporting evidence only; A8's PASS comes from the unit round-trip): bolts visible, cap holds, no freeze, sparks still on the same candies after Continue | step 6 | gameplay edits |
| DoD CI | `.github/workflows/ci.yml` | automatic | green | PR | any push |
| DoD docs | `/wrapup` | CLAUDE.md entry + changelog fragment; synergy note in PR body (Shiny pays on bolt-hit shiny tiles, Sweet Spot applies, Drought counts bolt pops, Blackout-color tiles can be bolted, Minefield bombs/cotton candy/jelly untouched, Polish/Mirror/Relay n/a: not a joker) | step 6 | — |

Scenarios (all on the existing row-4 swap `[(5,4),(5,5)]`, `plain_match_board`, no jokers):
- `lightning_basic`: `charged: [(4,4)]`. Expect `lightning_min 3, lightning_max 3, lightning_credited_min 3, lightning_wave_pop_min 6`.
- `lightning_chain`: `charged: [(4,4),(3,3),(4,3),(5,3),(3,5),(4,5),(5,4)]` (the `(5,4)` tile moves to `(5,5)` with the swap, so every valid neighbour of `(4,4)` is charged and the first hop must recurse). Expect `lightning_min 4, lightning_max 24`.
- `lightning_cap`: every cell charged, plus a `"*"` super at (0,0) (charged; no jokers, so it carries no effects and is not part of any match on the base pattern). Expect `lightning_min 24, lightning_max 24`.

The runner seeds RNG, so results are deterministic; if a seeded walk ends boxed-in earlier than expected, adjust the board, not the expectation.

Fixtures: none external. Scenario boards and `Board.new()` grids are built in code and freed in the test (follow `_test_upgrades`' cleanup pattern). Screenshots go to `test-results/185/` and are committed.

Human-gated: none required for merge beyond normal review. Optional: the owner plays `lightning_cap` and judges the bolt visual and the 24 cap feel (tuning goes to #205).

## 7. Candidate evidence (gathered while planning)

| Check | Command | Result | Environment | Invalidated by |
|---|---|---|---|---|
| import | `godot --headless --path . --import` | exit 0 (required: before it, the boot check printed `Identifier "Vouchers" not declared` etc.) | macOS, Godot 4.6.2, worktree @ 0347c1e | — (one-time per worktree) |
| boot check baseline | boot grep | 0 matching lines | same | any .gd edit |
| tests baseline | `tests/run.gd` | `630 passed, 0 failed` | same | any edit |
| scenarios baseline | `scenario_runner.gd -- --all` | `11 passed, 0 failed, 11 total` | same | any Board/Scenarios edit |

## 8. Repository considerations (planning.md)

- RunData stays the source of truth for cross-round state; the charged flag and the per-swap budget are round-/swap-scoped Board state (Board reloads per round), the charge rides in the Board save dict like shiny.
- No catalog entries: no joker/item/boss/voucher added, so the static-catalog and synergy-check gates apply only as the PR synergy note above.
- Scoring/cascade rules read: bolt pops join `extra_destroys` before `score_cells`, so the Scoring Formula is unchanged; cascade resolver safety untouched (no new loop in `_resolve_cascade`; `Lightning.resolve` is bounded by the budget).
- Web safety: no new user-facing text; the spark and bolts are drawn with lines.
- Tile.gd: `_process` (Tile.gd ~L158) has its own flag list gating `queue_redraw()`; it must use the same `_wants_process()` check as `_refresh_process()`, or the spark will not flicker.
- Unit tests that build `Board.new()` must set `_lightning_budget` explicitly and save/restore `RunData.round_stats`, `first_strike_used`, `sugar_rush_charges`, jokers, upgrades and gold (pattern: `_test_upgrades`).
- PR synergy note must call out, as deliberate: bolts can pop and score Blackout-color candies (which matches can't; Blackout forces a Score round), and the Tile `_refresh_process()` fix.
- Conflict risk (`conflict-risk` label): Board.gd/RunData.gd are hot; edits are additive. No open PRs at planning time.
- Red-team: required (the ticket touches the mid-round save).

# Plan: #131 Row and column jokers

Status: **APPROVED by Austin, 2026-12-09, with changes** (Atlas `/atlas-plan`). The "Approved decisions" block below overrides any line of this plan that disagrees with it (Q1 payout, Q3 gravity, D4, A2, A6, the out-of-scope line, the Gravity synergy note). Red-team: skipped (no saves or persistence change, no networking, logins, secrets or hive automation).

## Approved decisions (Austin, 2026-12-09) - these override the rest of the plan

- **Ground Floor payout lowered: +15 base points** per matched candy on the bottom line, per copy (not +25). `GROUND_FLOOR_POINTS = 15`. A bottom 3-run = +45, a run ending on the bottom line = +15.
- **Q2 fixed lines: yes.** Fixed and printed on the card; no new saved data.
- **Q3 reversed: the lines FOLLOW GRAVITY.** "Bottom" is the edge candies fall toward in the wave being scored: down -> row 7, up -> row 0, left -> column 0, right -> column 7. **Plumb Line rotates with it:** a 3+ run *along the fall direction* through the board's middle, i.e. a vertical run in column 3 or 4 when gravity is up/down, a horizontal run in row 3 or 4 when gravity is left/right.
  - Direction source: the gravity the cascade is using for that wave (`_resolve_cascade`'s current direction, which already folds in Gravity Shift's pending roll, Gravity Wedge and the per-wave Gravity Flip spin). Pass it into the helpers: `EffectShapes.is_bottom_line(cell, direction)` and `EffectShapes.is_lane_run(cells, direction)` (or the equivalent names in section 3), with `"down"` the default so non-gravity callers and tests read as before.
  - Consumable cascades use their cascade's direction; a consumable's own first wave uses the board's current/pending direction.
  - **A6 becomes:** headless tests cover all four directions for both helpers (bottom 3-run on row 7 / row 0 / column 0 / column 7; lane runs vertical for up/down and horizontal for left/right), and a Board unit check that the same group pays or not depending on the wave's direction.
  - **Overlay (D3):** `LineMarkOverlay` redraws on `gravity_direction_changed` and marks the bottom line and the two middle lanes for the pending direction.
  - Synergy note: under Gravity Flip the bottom moves every wave, so Ground Floor pays on whichever edge the wave falls toward. Intended.
- **D3 marking: yes.** Faint tint + thin outline under the candies, as in D3.
- **D1, D2, D4 otherwise as written:** Plumb Line refunds on the swap's own wave only (depth 0); only match-group cells count; Plumb Line uncommon 65g; Ground Floor common 40g.

Contract: GitHub issue #131 (Decided: jokers keyed to specific lines, the bottom row, a marked column, or the top or bottom half, no penalty; hive-decision comment recommends a fixed line for the whole run; triage comment of 2026-12-09: points or other payoff, no shared wave mult until the #190 cap question is answered). Parent epic #129. This plan does not restate or amend the contract; it says how to build it.
Sibling: #130 (Edge Case, Corner Pocket), planned in `docs/plans/130-edge-corner-jokers.md` on `feat/issue-130-edge-corner-jokers`. This plan reuses its conventions (geometry in `EffectShapes`, a pure points helper in `BoardScorer`, on-match branches, `_on_match_would_fire` cases, round-stats keys, one scenario per joker) and answers the Gravity Shift "bottom" question #130 handed over.
Base: `main` @ `a7f3e4a`. Branch: `feat/issue-131-row-column-jokers`.
Sequencing: conflict-risk. Code starts only after #127 and #130 merge (both edit `Board.gd`, `Jokers.gd`, `RunData.gd`); rebase on `origin/main` before step 1.

## 1. Intent

Add two **on_match** jokers keyed to fixed lines on the board, the second piece of the geography epic (#129): one for the bottom row, one for a marked column. Pure upside, no penalty for matches elsewhere. The lines are drawn faintly on the board while you own the joker, so you can see where to aim.

## 2. Answers this plan proposes for the ticket's open questions

| # | Open question | Proposed answer | Why |
|---|---|---|---|
| Q1 | Which lines, how many jokers | **Two.** **Ground Floor** (id `ground_floor`, common, 40g): every matched candy in the bottom row adds **+25 base points**, per copy. **Plumb Line** (id `plumb_line`, uncommon, 65g): when **your swap's own match** (cascade depth 0) has a **vertical run of 3+ in one of the two middle columns** (x = 3 or 4), **restores 1 swap**, once per wave, per copy. The top/bottom half is left out | Points and a swap refund, like #130, and neither uses the shared wave-mult bucket. A half is 32 cells, so about half of all matches would qualify: points or refunds there are either dull or too strong. Its natural payoff is a wave mult, which waits on #190; a half joker can be filed then |
| Q2 | A fixed line, or one rolled per round | **Fixed, printed on the card**: the bottom row and the two middle columns, the same every round and every run | Matches the hive-decision recommendation (a line you can plan around), needs no per-copy saved state, and leaves per-copy rolled state to #135 (printed colors), which has to design it anyway. Alternative: roll a column when the joker is bought and keep it for the run. That needs a new saved field per copy (save change, red-team required), and is better done after #135 |
| Q3 | Gravity Shift | **The lines stay put on screen.** "Bottom row" always means row 7, whatever the gravity (Gravity Shift, Gravity Wedge, Gravity Flip) | Same rule as #130's edge ring. A bottom that follows gravity would move every swap under Gravity Shift and every wave under Gravity Flip, so it could not be marked or planned around. Under Gravity Shift "up", refills enter from the bottom row, which gives Ground Floor more cascade matches; that is a fair boss-round quirk |

Numbers, for scale: a 3-match lying along the bottom row = +75 base points (the same as Score Spike per super); a vertical match ending in the bottom row = +25. A random match puts about 0.27 candies in the bottom row (26 tiles over 96 line positions), so Ground Floor without aiming is about +7 per match (Edge Case is about +12) and much more when aimed; bottom-row matches also drop every column above them, so they set up cascades. A vertical run in a middle column is 12 of 96 line positions (12.5%), so Plumb Line without aiming sits between Corner Pocket (8%) and Lucky Refund (10% per group, cascades included), and with aiming it is a skill payoff.

### Design calls (need Austin's yes)

- **D1 Plumb Line only on the swap's own wave (depth 0).** Recommended, as Corner Pocket D1 and Dual Match. Cascade runs in the middle columns do not refund, so cascades cannot farm swaps. A consumable's follow-on cascade starts at depth 0 and can refund (same as Dual Match and Corner Pocket).
- **D2 What counts.** Recommended, as #130 D2: the cells of each match group (`group.cells`, wildcards and supers in the group included). Super-effect, Blast and lightning destroys (`extra_destroys`), the Blackout bottom-row auto-pop and Minefield defuses do not count. For Plumb Line, "a vertical run" means 3 or more cells of one group in the same middle column, so the vertical arm of an L or T counts; a horizontal run crossing the column or a 2x2 square does not.
- **D3 Marking the lines.** Recommended: a faint tint and thin outline on the bottom row while Ground Floor is active, and on the two middle columns while Plumb Line is active (a Mirror copy counts), drawn under the candies by a new `LineMarkOverlay` child of Board. The ticket's Decided section says "a marked column", and the mark tells the player where the line is. It reads only `RunData.has_active_joker`, so it needs no saved state. Alternative: no marking (as #130), and the card text alone names the line.
- **D4 Starting numbers.** Ground Floor +25 per candy, common, 40g; Plumb Line +1 swap, uncommon, 65g. Tunable in play.
- **Duplicates.** The shop never offers an owned joker (`Shop._combined_pool`), so extra copies come only from Mirror (#140) and Joker Polish. Both jokers read `RunData.count_joker_copies`, so those copies stack. Neither goes in `POLISH_EXCLUDED` (quantitative and bounded, like Oversize and Dual Match).

## 3. Rules as implemented

- `EffectShapes.is_bottom_row(c)`: `c.y == HEIGHT - 1` (8 cells). `EffectShapes.CENTER_LANE` = `[WIDTH / 2 - 1, WIDTH / 2]` (columns 3 and 4). `EffectShapes.has_vertical_run_in(cells: Array, cols: Array, min_len: int = 3) -> bool`: true when some column in `cols` holds at least `min_len` of `cells`. (Match-group cells in one column are contiguous, so a count is enough.) Placed next to #130's `is_edge_cell` / `is_corner_cell`.
- `BoardScorer.GROUND_FLOOR_POINTS = 25`; `BoardScorer.floor_points(cells: Array, copies: int) -> int`: `GROUND_FLOOR_POINTS * copies * (number of cells in the bottom row)`.
- Ground Floor, in `Board._apply_on_match_per_group` (per group, replay-safe): `pts = BoardScorer.floor_points(group.cells, RunData.count_joker_copies("ground_floor"))`; if `pts > 0`: `wave.bonus_chips += pts`, `RunData.stat_add("floor_points", pts)`. Bonus chips sit inside `wave_base`, so every later multiplier applies.
- Plumb Line, in `Board._apply_on_match_per_wave` (once per wave, replay-safe): if `int(wave.cascade_depth) == 0` and `_groups_have_lane_run(groups)`: `n = PLUMB_LINE_REFUND (1) * RunData.count_joker_copies("plumb_line")`; `wave.moves_refunded += n`; `RunData.stat_add("lane_refunds", n)`.
- `Board._on_match_would_fire`: `"ground_floor"` is true when any group has a bottom-row cell; `"plumb_line"` is true when depth is 0 and `_groups_have_lane_run(groups)`. (So Apprentice does not burn its use on a no-op, and Relay does not fire its right neighbour when nothing happened.)
- `LineMarkOverlay` (new `scripts/LineMarkOverlay.gd`, `extends Node2D`, `class_name LineMarkOverlay`): added in `Board._ready` next to `BombDefuseZone`, `z_index = -1` (under the candies, like `SeedUnderLayer`). Each `_process` it reads `RunData.has_active_joker("ground_floor")` / `("plumb_line")` and redraws only when either changes (a joker can be sold mid-round). `_draw` fills each active line with a low-alpha tint and a 2 px outline, cell size `Board.TILE_SIZE` (72). During Minefield and Blackout the `BombDefuseZone` strip (z 1) draws over the bottom-row mark; that is fine.

## 4. Affected areas

| File | Change | Shared-file note |
|---|---|---|
| `scripts/EffectShapes.gd` | `is_bottom_row`, `CENTER_LANE`, `has_vertical_run_in` (pure) | not hot; next to #130's helpers |
| `scripts/BoardScorer.gd` | `GROUND_FLOOR_POINTS = 25`, `floor_points(cells, copies)` | not hot |
| `scripts/Jokers.gd` | append two `_make(...)` entries after #130's two. Descriptions ASCII only, naming the line ("the bottom row", "the two middle columns") | **hot**: append only |
| `scripts/Board.gd` | `PLUMB_LINE_REFUND = 1` const; one branch each in `_apply_on_match_per_group` / `_apply_on_match_per_wave`; two `match` cases in `_on_match_would_fire`; helper `_groups_have_lane_run(groups)` (and `_groups_touch_bottom(groups)` for the would-fire case); `LineMarkOverlay` child in `_ready` | **hot**: additive only; post `Touching scripts/Board.gd: two on-match branches + would-fire cases + overlay child` on #131 |
| `scripts/LineMarkOverlay.gd` | new overlay (D3) | new |
| `scripts/RunData.gd` | append `"floor_points": 0, "lane_refunds": 0` to `stats_new()` (missing keys tolerated: no save bump, no `SAVED_FIELDS` change) | **hot**: one-line append |
| `scripts/Scenarios.gd` | two scenarios (section 6) | append only |
| `tests/suite.gd` | `_test_row_column_jokers()` + call in the runner list | append only |
| `docs/grill-decisions.md` | the approved Q1-Q3 / D1-D4 answers, one short dated block | append only |
| `CLAUDE.md` | one Non-Obvious Mechanics entry "Row and column jokers (#131)": fixed lines, Gravity Shift rule, hook sites, depth-0 rule, overlay, stats | via `/wrapup` |
| `README.md` | CONTENT-STATS joker count | via `/wrapup` |
| `changelog.d/<date>-row-column-jokers.md` | fragment | new |
| `test-results/131/` | playtest screenshots | new |

**Out of scope:** a top/bottom-half joker (waits on the #190 wave-mult question), a rolled or per-copy column (Q2 alternative, after #135), hot cells (#132), Cartographer (#133), any wave-mult payoff, a tile-spawn line joker, DebugMenu, balance tuning beyond the numbers above, changes to #130's jokers or overlay for the edge ring.

## 5. Ordered steps

1. After #127 and #130 merge: `git fetch`, rebase `feat/issue-131-row-column-jokers` on `origin/main`. Post the `Touching` comment on #131.
2. Red: unit tests for `is_bottom_row`, `CENTER_LANE`, `has_vertical_run_in`, `floor_points`; then the geometry and scorer code (green).
3. Red: Board unit tests (section 7, A2 to A5) on a `Board.new()` grid; then the catalog entries, the two dispatch branches, the `_on_match_would_fire` cases, the stats keys (green).
4. `LineMarkOverlay` and its Board wiring (D3).
5. Scenarios `ground_floor_row` and `plumb_line_swap`; run them, then the full suite.
6. Boot check, full headless tests, full scenarios; windowed playtest from each scenario with `autoplay=1 shot=test-results/131/<name>.png`, then a free-play round (section 8).
7. Synergy check written up for the PR body (section 10). Append the approved answers to `docs/grill-decisions.md`. `/wrapup` (CLAUDE.md, README stats, changelog fragment). PR `feat/issue-131-row-column-jokers` -> `main`; version stamped after the PR exists.

## 6. Scenarios (fixtures)

Boards are overrides on the base pattern `(x + 2y) % 6`; the runner checks there is no match before the swap. The cells below were checked by hand against that pattern; the implementer may adjust them if the runner rejects them, keeping the intent.

- `ground_floor_row`: jokers `["ground_floor"]`. Cells `(2,7)=1`, `(3,7)=1`, `(4,6)=1` (`(5,7)` is already 1); swap `[(4,6),(4,7)]` makes a 4-run on the bottom row (x = 2..5). Expect `floor_points_min: 100` (cascades may add more, so no max).
- `plumb_line_swap`: jokers `["plumb_line"]`. Cells `(3,2)=0`, `(3,3)=0`, `(2,4)=0`; swap `[(2,4),(3,4)]` makes a vertical 3-run in column 3. Expect `lane_refunds_min: 1`, `lane_refunds_max: 1` (one copy, depth 0 only: a cascade run in a middle column must not add a second).

## 7. Acceptance criteria and verification map

Run surface: **local only** (Godot headless and windowed, plus GitHub Actions CI on the PR). No deployed target.

| # | Criterion | Check (surface, command or action) | Expected | Evidence | Earliest checkpoint | Invalidated by |
|---|---|---|---|---|---|---|
| A1 | Both jokers are in the catalog as `on_match`, with ASCII/Latin-1 text, and roll in the shop | headless-tests: `_test_catalogs` (existing invariants) + new checks `Jokers.by_id(id).category == "on_match"` and every char of name/description `<= 0xFF` | pass | test output in PR | step 3 | catalog edits |
| A2 | Ground Floor adds +25 per matched bottom-row candy, per copy; nothing for matches off the bottom row | headless-tests: `floor_points` cases (bottom 3-run = 75, vertical run ending on row 7 = 25, row-6 run = 0, copies 2 doubles); Board: `_apply_on_match_per_group({"ground_floor": true}, group, wave)` raises `wave.bonus_chips` by 75 for a bottom-row group and 0 for a row-6 group. Scenario `ground_floor_row` | pass; scenario `floor_points >= 100` | test + scenario output | step 3 / 5 | Board on-match changes, scorer constants |
| A3 | Plumb Line refunds 1 swap per copy when the swap's own match has a vertical 3+ run in column 3 or 4, once per wave; never on a cascade wave, a horizontal run crossing the lane, a 2x2 square, or a vertical run in another column | Board unit: `_apply_on_match_per_wave({"plumb_line": true}, groups, wave)` with depth 0 + vertical run in col 4 -> `moves_refunded == 1`; depth 1 -> 0; horizontal run over x 2..4 -> 0; vertical run in col 2 -> 0; two qualifying groups in one wave -> still 1. Scenario `plumb_line_swap` | pass; scenario refunds exactly 1 | test + scenario output | step 3 / 5 | dispatch changes |
| A4 | Apprentice and Relay only replay these jokers when they would do something | Board unit: `_on_match_would_fire("ground_floor", ...)` true for a bottom-row group, false otherwise; `"plumb_line"` true at depth 0 with a lane run, false at depth 1 or without one | pass | test output | step 3 | `_on_match_would_fire` edits |
| A5 | A Mirror (or a second copy, or Polish) doubles both payoffs | Board unit with `RunData.joker_slots = ["mirror", "ground_floor"]`: bottom 3-run -> +150; `["mirror", "plumb_line"]`: lane run at depth 0 -> 2 refunds. Restore slots after | pass | test output | step 3 | `active_jokers` / `count_joker_copies` changes |
| A6 | The lines stay fixed under Gravity Shift | headless-tests: the helpers take no direction argument; Board unit: with `pending_gravity_direction = "up"` the Ground Floor and Plumb Line results for the A2/A3 groups are unchanged | pass | test output | step 3 | any gravity-aware change to the helpers |
| A7 | The owned line is marked on the board, and the mark goes away when the joker is gone | playtest screenshots (section 8): bottom row tinted with Ground Floor, columns 3-4 tinted with Plumb Line, both readable under the candies; no tint in a run with neither | as described | `test-results/131/*.png` committed + PR text | step 6 | overlay or Board child-order edits |
| A8 | Stats keys present; saves unaffected | headless-tests: save round-trip test passes unchanged (`round_stats` already saved); `stats_new()` has both keys | pass, no `SAVE_VERSION` bump | test output | step 3 | RunData field edits |
| A9 | No regressions | boot-check (must print nothing), headless-tests, scenarios `--all`, CI green | all pass | CI run on the PR | step 6 | any later commit |
| A10 | Feels right in play | playtest (section 8) | as described | screenshots in `test-results/131/` + PR text | step 6 | gameplay or text edits |
| DoD | Synergy check in the PR body; `/wrapup` run; `Touching` comment posted; grill log and changelog fragment added | PR review | present | PR | step 7 | |

Commands (from `docs/agents/testing.md`):
- Boot: `godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Failed to load script"` (no output)
- Tests: `godot --headless --path . -s tests/run.gd` (0 failed, no `SCRIPT ERROR`)
- Scenarios: `godot --headless --path . -s tools/scenario_runner.gd -- --scenarios=ground_floor_row,plumb_line_swap`, then `-- --all`

No real external dependencies. Fixtures are the two scenarios; nothing to clean up (playtests run with saving off). No candidate evidence was gathered during planning (no code exists yet).

## 8. Playtest (manual, agent-run, described in the PR)

1. `godot --path . -- --playtest scenario=ground_floor_row autoplay=1 shot=test-results/131/ground_floor_row.png` and the same for `plumb_line_swap`: the score jumps by the floor points; the swap counter does not drop on the lane swap; the marks are visible in both shots (A7).
2. `godot --path . -- --playtest jokers=ground_floor,plumb_line gold=200`: play a full round aiming at the bottom row and the middle columns; confirm the tooltips read correctly in the joker HUD, the swap count stays put on lane swaps, and the marks stay on screen. Forcing a Gravity Shift boss round is not worth it; Q3 is covered by the A6 unit test. Then `scene=shop shot=test-results/131/shop.png` to check both cards' descriptions fit.
3. No human-gated criterion: no secrets, accounts or external services.

## 9. Red-team policy

`docs/agents/planning.md`: required on epics and on tickets touching player saves or persistence, networking, logins, tokens or secrets, or hive automation. With the recommended answers this ticket adds two keys to `stats_new()` only (the saved `round_stats` dict already tolerates missing keys; no `SAVED_FIELDS`, `SAVE_VERSION` or Board serialize change), and the overlay reads ownership live. Review is skipped. If Q2 goes to the rolled-column alternative (a new saved field), red-team is required before implementation.

## 10. Synergy check (to verify and put in the PR body)

- **Edge Case / Corner Pocket (#130):** the bottom row is part of the edge ring, so a bottom-row match gets Edge Case's +10 (corner +30) and Ground Floor's +25; the two bottom corners can trigger Corner Pocket. Deliberate stacking for an edge build.
- **Cartographer (#133):** bottom-row matches are edge matches, so they also grow it.
- **Sweet Spot** (inner 4x4 x1.25 per tile): the middle columns run through it, so lane matches in rows 2-5 get both. The bottom row is outside it, a build tension.
- **Diagonal Hop / Long Reach / Reckless:** more ways to line up a bottom-row or lane match. A Reckless matchless swap makes no group, so neither joker fires.
- **Gravity Shift / Gravity Wedge / Gravity Flip:** the lines are fixed (Q3). Upward or sideways gravity changes where refills enter, which can make cascade matches on the bottom row more or less likely (Ground Floor only; Plumb Line is depth 0).
- **Mirror, Joker Polish, second copy:** double both (A5). **Relay:** works either side via `_on_match_would_fire` (A4). **Apprentice / Joker Wax:** replay through the per-wave / per-group helpers.
- **Multipliers** (Risk Taker, cascade mult, Mult Lock floor, Sugar Rush, joker mult bucket): apply on top of Ground Floor's base points. **Dual Match / Corner Pocket:** all refund at depth 0 and stack.
- **Bosses:** Blackout (the blackout color can't match, and its bottom-row auto-pop is not a match, so no Ground Floor credit), Minefield (bombs and stones are not in match groups; the defuse strip draws over the mark), Drought (no refills mid-cascade, so fewer cascade bottom-row matches), Gold Drain (a refunded swap still paid its drain), Layered Jelly (no interaction).
- **Tiles:** stones never match; a seed sits under a candy, so the candy above still counts; Spark's kept wildcard cell is in the group, so it counts.

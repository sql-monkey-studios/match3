# Plan: #130 Edge and corner jokers

Status: **APPROVED by Austin, 2026-12-09** (Atlas `/atlas-plan`). Q1-Q3 and D1-D3 accepted as recommended. Red-team: skipped (no saves/persistence change, no networking, logins, secrets or hive automation; see section 9).
Contract: GitHub issue #130 (Decided section, triage comment of 2026-12-09: points or other payoff, no shared wave mult until the #190 cap question is answered). Parent epic #129. This plan does not restate or amend the contract; it says how to build it.
Base: `main` @ `a7f3e4a` (stone #116 and Gardener #113 merged). Branch: `feat/issue-130-edge-corner-jokers`.
Sequencing: conflict-risk. Code starts only after #127 (in flight, tommykneeland) merges; rebase on `origin/main` before step 1.

## 1. Intent

Add two **on_match** jokers keyed to where a match lands on the board's outer ring, the first pieces of the geography epic (#129). Pure upside, no penalty for matches elsewhere. Also add the shared edge/corner geometry that Cartographer (#133) will reuse, so "edge" and "corner" mean the same thing in every geography joker.

## 2. Answers this plan proposes for the ticket's open questions

Austin approved these answers on 2026-12-09.

| # | Open question | Proposed answer | Why |
|---|---|---|---|
| Q1 | How many jokers | **Two** (the recommendation in the hive-decision comment on #130) | Each reads in one line and neither changes the board, so they are safe to test first |
| Q2 | Which payoffs | **Edge Case** (id `edge_case`, common, 40g): every matched candy on the outer ring adds **+10 base points**; a corner candy adds **+30** instead. Per copy. **Corner Pocket** (id `corner_pocket`, uncommon, 65g): when **your swap's own match** (cascade depth 0) includes a corner candy, **restores 1 swap**, once per wave, per copy | Points per tile in the zone (epic menu, like Sweet Spot) and a swap refund. Neither uses the shared wave-mult bucket, so both are clear of the #190 cap question. Tile spawns (seeds, stones exist since #113/#116) are left for a later joker |
| Q3 | Gravity Shift | **No effect on the zone.** Both jokers use the fixed outer ring (x or y = 0 or 7) and the four corners; Gravity Shift, Gravity Wedge and Gravity Flip only change which edge refills enter from. "The bottom" is #131's question (row/column jokers) | The four edges are symmetric, so no direction is privileged |

Numbers, for scale: one 3-match lying along an edge = +30 base points; one that ends in a corner = +50 (30 + 10 + 10); one perpendicular to an edge = +10. Oversize gives +15 per tile past 3; Score Spike +75 per super. About 8% of random 3-matches touch a corner (8 of 96 line positions), so Corner Pocket without aiming is near Lucky Refund (10%), and with aiming it is a skill payoff.

### Design calls (accepted by Austin, 2026-12-09)

- **D1 Corner Pocket only on the swap's own wave (depth 0).** Recommended: depth 0 only, like Dual Match. Cascade matches into a corner (frequent at the top corners, where refills land) do not refund. Keeps it a payoff for aiming and stops cascades from farming swaps. Alternative: every wave, once per wave.
- **D2 What counts as "matched".** Recommended: the cells of each match group (`group.cells`, wildcards and supers in the group included). Cells destroyed by super effects, Blast or lightning (`extra_destroys`) do not count; this is an on_match joker. Alternative: every scored cell in the wave.
- **Duplicates.** The shop never offers an owned joker (`Shop._combined_pool`), so extra copies come only from Mirror (#140) and Joker Polish. Both jokers read `RunData.count_joker_copies`, so those copies stack as described.
- **D3 Consumable cascades.** The follow-on cascade of a consumable runs through `_resolve_cascade`, so its first wave is depth 0 and Corner Pocket can refund there (same as Dual Match). Recommended: leave it.

## 3. Rules as implemented

- `EffectShapes.is_edge_cell(c)`: `c.x == 0 or c.x == WIDTH - 1 or c.y == 0 or c.y == HEIGHT - 1` (28 cells). `EffectShapes.is_corner_cell(c)`: both x and y at an extreme (4 cells). A corner is also an edge cell.
- `BoardScorer.edge_points(cells: Array, copies: int) -> int`: sum over cells of `CORNER_POINTS` (30) for corners, `EDGE_POINTS` (10) for other edge cells, 0 otherwise; times `copies`.
- Edge Case, in `Board._apply_on_match_per_group` (per group, replay-safe): `pts = BoardScorer.edge_points(group.cells, RunData.count_joker_copies("edge_case"))`; if `pts > 0`: `wave.bonus_chips += pts`, `RunData.stat_add("edge_points", pts)`. Bonus chips sit inside `wave_base`, so every later multiplier applies.
- Corner Pocket, in `Board._apply_on_match_per_wave` (once per wave, replay-safe): if `int(wave.cascade_depth) == 0` and any group has a corner cell (`_groups_touch_corner(groups)`): `n = CORNER_POCKET_REFUND (1) * RunData.count_joker_copies("corner_pocket")`; `wave.moves_refunded += n`; `RunData.stat_add("corner_refunds", n)`.
- `Board._on_match_would_fire`: `"edge_case"` is true when any group has an edge cell; `"corner_pocket"` is true when depth is 0 and any group has a corner cell. (Without these, Apprentice would burn its use on a no-op and Relay would fire its right neighbour when nothing happened.)
- Copies: both go through `count_joker_copies`, so a second copy, a Mirror on their left, or Joker Polish doubles them. Neither is added to `POLISH_EXCLUDED` (quantitative and bounded per wave, like Dual Match, which already allows net-positive swaps).

## 4. Affected areas

| File | Change | Shared-file note |
|---|---|---|
| `scripts/EffectShapes.gd` | `is_edge_cell`, `is_corner_cell` (pure) | not hot; #133 reuses |
| `scripts/BoardScorer.gd` | `EDGE_POINTS = 10`, `CORNER_POINTS = 30`, `edge_points(cells, copies)` | not hot |
| `scripts/Jokers.gd` | append two `_make(...)` entries in the on-match section's tail (after the content-pack block, before Mirror is fine, or at the end of the list). Descriptions ASCII only | **hot**: append only |
| `scripts/Board.gd` | `CORNER_POCKET_REFUND = 1` const; one branch each in `_apply_on_match_per_group` / `_apply_on_match_per_wave`; two `match` cases in `_on_match_would_fire`; small helpers `_groups_touch_edge(groups)` / `_groups_touch_corner(groups)` | **hot**: additive only; post `Touching scripts/Board.gd: two on-match branches + would-fire cases` on #130 |
| `scripts/RunData.gd` | append `"edge_points": 0, "corner_refunds": 0` to `stats_new()` (missing keys tolerated: no save bump, no `SAVED_FIELDS` change) | **hot**: one-line append |
| `scripts/Scenarios.gd` | two scenarios (section 6) | append only |
| `tests/suite.gd` | `_test_edge_corner_jokers()` + call in the runner list | append only |
| `CLAUDE.md` | one Non-Obvious Mechanics entry "Edge and corner jokers (#130)": geometry helpers, hook sites, depth-0 rule, stats, reuse note for #133 | via `/wrapup` |
| `README.md` | CONTENT-STATS joker count | via `/wrapup` |
| `changelog.d/<date>-edge-corner-jokers.md` | fragment | new |
| `test-results/130/` | playtest screenshots | new |

**Out of scope:** row/column jokers (#131), hot cells (#132), Cartographer (#133), any wave-mult payoff (parked on #190), a tile-spawn geography joker, an edge/corner board overlay, DebugMenu, balance tuning beyond the numbers above.

## 5. Ordered steps

1. After #127 merges: `git fetch`, branch from `origin/main`. Post the `Touching` comment on #130.
2. Red: unit tests for `is_edge_cell` / `is_corner_cell` / `edge_points`; then the geometry and scorer code (green).
3. Red: Board unit tests (section 7, A2 to A5) on a `Board.new()` grid; then the catalog entries, the two dispatch branches, `_on_match_would_fire` cases, stats keys (green).
4. Scenarios `edge_case_row` and `corner_pocket_swap`; run them, then the full suite.
5. Boot check, full headless tests, full scenarios; windowed playtest from each scenario with `autoplay=1 shot=test-results/130/<name>.png`, then a free-play round (section 8).
6. Synergy check written up for the PR body (section 10). `/wrapup` (CLAUDE.md, README stats, changelog fragment). PR `feat/issue-130-edge-corner-jokers` -> `main`; version stamped after the PR exists.

## 6. Scenarios (fixtures)

Boards are overrides on the base pattern `(x + 2y) % 6`; the runner checks there is no match before the swap. Exact cells may be adjusted by the implementer if the runner rejects them, keeping the intent.

- `edge_case_row`: jokers `["edge_case"]`. A 3-match on the top row away from the corners: `(3,0)=c`, `(4,0)=c`, bring `c` into `(5,0)` from `(5,1)`; swap `[(5,0),(5,1)]`. Expect `edge_points_min: 30`.
- `corner_pocket_swap`: jokers `["corner_pocket"]`. A 3-match ending in the top-left corner: `(0,0)=c`, `(1,0)=c`, bring `c` into `(2,0)` from `(2,1)`; swap `[(2,0),(2,1)]`. Expect `corner_refunds_min: 1`, `corner_refunds_max: 1` (one copy, depth 0 only: a cascade into a corner must not add a second).

## 7. Acceptance criteria and verification map

| # | Criterion | Check (surface, command or action) | Expected | Evidence | Earliest checkpoint | Invalidated by |
|---|---|---|---|---|---|---|
| A1 | Both jokers are in the catalog as `on_match`, with ASCII/Latin-1 text, and roll in the shop | headless-tests: `_test_catalogs` (existing invariants) + new checks `Jokers.by_id(id).category == "on_match"` and every char of name/description `<= 0xFF` | pass | test output in PR | step 3 | catalog edits |
| A2 | Edge Case adds +10 per matched edge candy, +30 per corner, per copy; nothing for interior matches | headless-tests: `edge_points` cases (top-row 3-run = 30, corner run = 50, interior = 0, copies 2 doubles); Board: `_apply_on_match_per_group({"edge_case": true}, group, wave)` raises `wave.bonus_chips` by 30 for a top-row group and 0 for a row-4 group. Scenario `edge_case_row` | pass; scenario `edge_points >= 30` | test + scenario output | step 3 / 4 | Board on-match changes, scorer constants |
| A3 | Corner Pocket refunds 1 swap per copy when the swap's own match includes a corner, once per wave; never on a cascade wave or a non-corner match | Board unit: `_apply_on_match_per_wave({"corner_pocket": true}, groups, wave)` with depth 0 + corner group -> `moves_refunded == 1`; depth 1 -> 0; depth 0 + non-corner -> 0; two corner groups in one wave -> still 1. Scenario `corner_pocket_swap` | pass; scenario refunds exactly 1 | test + scenario output | step 3 / 4 | dispatch changes |
| A4 | Apprentice and Relay only replay these jokers when they would do something | Board unit: `_on_match_would_fire("edge_case", ...)` true for an edge group, false for interior; `"corner_pocket"` true at depth 0 with a corner, false at depth 1 or without a corner | pass | test output | step 3 | `_on_match_would_fire` edits |
| A5 | A Mirror (or a second copy, or Polish) doubles both payoffs | Board unit with `RunData.joker_slots = ["mirror", "edge_case"]`: top-row group -> +60; `["mirror", "corner_pocket"]`: corner at depth 0 -> 2 refunds. Restore slots after | pass | test output | step 3 | `active_jokers` / `count_joker_copies` changes |
| A6 | Stats keys present; saves unaffected | headless-tests: save round-trip test passes unchanged (`round_stats` already saved); `stats_new()` has both keys | pass, no `SAVE_VERSION` bump | test output | step 3 | RunData field edits |
| A7 | No regressions | boot-check (must print nothing), headless-tests, scenarios `--all`, CI green | all pass | CI run on the PR | step 5 | any later commit |
| A8 | Feels right in play | playtest (section 8) | as described | screenshots in `test-results/130/` + PR text | step 5 | gameplay or text edits |
| DoD | Synergy check in the PR body; `/wrapup` run; `Touching` comment posted; changelog fragment | PR review | present | PR | step 6 | |

Commands (from `docs/agents/testing.md`):
- Boot: `godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Failed to load script"` (no output)
- Tests: `godot --headless --path . -s tests/run.gd` (0 failed, no `SCRIPT ERROR`)
- Scenarios: `godot --headless --path . -s tools/scenario_runner.gd -- --scenarios=edge_case_row,corner_pocket_swap`, then `-- --all`

No real external dependencies. Fixtures are the two scenarios; nothing to clean up (playtests run with saving off).

## 8. Playtest (manual, agent-run, described in the PR)

1. `godot --path . -- --playtest scenario=edge_case_row autoplay=1 shot=test-results/130/edge_case_row.png` and the same for `corner_pocket_swap`: the score jumps by the edge points; the swap counter does not drop on the corner swap.
2. `godot --path . -- --playtest jokers=edge_case,corner_pocket gold=200`: play a full round aiming at edges and corners; confirm the tooltips read correctly in the joker HUD and the swap count stays put on corner swaps. Then `scene=shop` with `shot=test-results/130/shop.png` to check both cards' descriptions fit.
3. No human-gated criterion: no secrets, accounts or external services.

## 9. Red-team policy

`docs/agents/planning.md`: required on epics and on tickets touching player saves or persistence, networking, logins, tokens or secrets, or hive automation. This ticket adds two keys to `stats_new()` only (the saved `round_stats` dict already tolerates missing keys; no `SAVED_FIELDS`, `SAVE_VERSION` or Board serialize change), so review is skipped. The owner can ask for one.

## 10. Synergy check (to verify and put in the PR body)

- **Sweet Spot** (inner 4x4 x1.25 per tile): disjoint zone, a deliberate build tension.
- **Diagonal Hop / Long Reach / Reckless:** more ways to land a match on the edge or a corner. Works.
- **Gravity Shift / Gravity Wedge / Gravity Flip:** the zone is fixed; refills from a side make cascade edge matches on that side more likely (Edge Case only; Corner Pocket is depth 0).
- **Mirror, Joker Polish, second copy:** double both (A5). **Relay:** works either side via `_on_match_would_fire` (A4). **Apprentice / Joker Wax:** replay through the per-wave / per-group helpers.
- **Multipliers** (Risk Taker, cascade mult, Mult Lock floor, Sugar Rush, joker mult bucket): apply on top of Edge Case's base points. **Dual Match:** both refund at depth 0; stacks (+1 each).
- **Bosses:** Blackout (blackout color on the bottom rows cannot match, fewer bottom-edge matches), Minefield (bombs and stones are not in match groups, so never counted), Drought and Gold Drain (no interaction; a refunded swap still paid its drain).
- **Cartographer (#133):** will reuse `EffectShapes.is_edge_cell` / `is_corner_cell`.

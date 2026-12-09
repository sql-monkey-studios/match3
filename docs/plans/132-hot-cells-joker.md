# Plan: #132 Hot cells joker

Status: **DRAFT, awaiting Austin's approval** (Atlas `/atlas-plan`, 2026-12-09). Red-team: required (adds a key to the mid-round save, `Board.serialize`); first pass REVISE, findings folded in (section 9).
Contract: GitHub issue #132 (Decided: marked cells set at round start, they stay put for the round and glow; matching through one fires the payoff. Hive-decision comment recommends 2 cells. Triage comment of 2026-12-09: points or other payoff, no shared wave mult until the #190 cap question is answered). Parent epic #129. This plan does not restate or amend the contract.
Siblings: #130 (`docs/plans/130-edge-corner-jokers.md`) and #131 (`docs/plans/131-row-column-jokers.md`). Reuses their conventions: a pure points helper in `BoardScorer`, an on-match branch, an `_on_match_would_fire` case, a round-stats key, one scenario per joker, a marking overlay under the candies (#131 D3).
Base: `main` @ `1b1fe6e`. Branch: `feat/issue-132-hot-cells`.
Sequencing: conflict-risk. Code starts after #127, #130 and #131 merge (all edit `Board.gd`, `Jokers.gd`, `RunData.gd`); rebase on `origin/main` before step 1.

## 1. Intent

Add one **on_match** joker, **Hot Cells**: at round start two random cells are marked and glow for the whole round; every matched candy sitting on a hot cell pays bonus base points. Pure upside. It gives the player a fixed target to plan swaps around each round.

## 2. Proposed answers and design calls (need Austin's yes)

| # | Question | Proposed answer | Why |
|---|---|---|---|
| Q1 | How many cells | **2** (hive-decision recommendation) | Easy to track on a busy board; can go up later |
| Q2 | Payoff | **+75 base points per matched candy on a hot cell, per copy**, on every wave (cascades included) | Points per tile, the epic's first payoff option, clear of #190. +75 equals Score Spike per super. 2 cells are rarer than #131's 8-cell bottom line (+15), so the per-cell value is higher: unaimed, about 9% of 3-matches touch a hot cell (about +7 per match, close to Ground Floor); aimed, +75 to +150 |
| Q3 | Overlay | **New `HotCellOverlay`** (Board child, `z_index = -1`, under the candies), a slow orange-red pulse fill + 2 px border on each hot cell, drawn only while `RunData.has_active_joker("hot_cells")` | Follows the ColorSenseOverlay draw pattern the ticket names, but a separate node and a different colour and layer, so it can't be confused with the yellow idle hint (z 3). Separate from #131's `LineMarkOverlay` because that one redraws on gravity changes and these pulse every frame |

Design calls:
- **D1 Name / id / price:** "Hot Cells", id `hot_cells`, common, 40g (same tier as Edge Case and Ground Floor, the other points jokers). Card: "Two cells glow each round. Each candy you match on a glowing cell gives +75 base points."
- **D2 What counts:** match-group cells only (`group.cells`, wildcards and supers in the group included), as #130 D2 / #131 D2 (Austin: only matched candies count). Super-effect, Blast and lightning destroys do not count. A candy that sits in two groups in one wave (a line and a 2x2, possible with `shape_square` or a Long Match round) pays once: the payoff counts hot cells in the union of the wave's group cells.
- **D3 Copies:** a second copy, a Mirror or Joker Polish doubles the points (via `count_joker_copies`); the number of hot cells stays 2. Alternative: each copy adds a cell (harder to read; needs the overlay to know copies). Not in `POLISH_EXCLUDED`.
- **D4 Placement:** any two distinct cells, uniform random, edges and corners included. Two hot cells in one line can both be hit by one match (+150); that is a fair jackpot. Alternative: forbid the two cells sharing a row or column within 2.
- **D5 Always rolled:** Board rolls the two cells every round whether or not the joker is owned (cheap, no ownership timing issues); ownership only gates the overlay and the payoff. Selling the joker mid-round hides the glow at once.

## 3. Rules as implemented

- `Board.HOT_CELL_COUNT = 2`; `var hot_cells: Array = []` (Vector2i), round-scoped (Board reloads each round). `_roll_hot_cells()` called in `Board._ready` right after `_init_grid()`: picks `HOT_CELL_COUNT` distinct in-bounds cells with `randi_range`.
- `BoardScorer.HOT_CELL_POINTS = 75`; `BoardScorer.hot_points(cells: Array, hot: Array, copies: int) -> int` = `HOT_CELL_POINTS * copies * (cells that are in hot)`.
- Payoff in `Board._apply_on_match_per_wave` (once per wave, replay-safe): `cells` = union of every group's `cells` (deduped, D2); `pts = BoardScorer.hot_points(cells, hot_cells, RunData.count_joker_copies("hot_cells"))`; if `pts > 0`: `wave.bonus_chips += pts`, `RunData.stat_add("hot_points", pts)`. A Wax / Apprentice / Relay replay adds the same `pts` once more. Bonus chips sit inside `wave_base`, so every later multiplier applies.
- `_on_match_would_fire("hot_cells")`: true when any group cell is hot (so Apprentice and Relay don't fire on a no-op).
- Mid-round save: `serialize()` adds `"hot": [[x, y], ...]`. `deserialize()` reads it when present. A real Continue goes through `JSON.stringify` / parse, so numbers come back as floats: accept any 2-element array of numbers, coerce with `int()` (as the seed loader does), then keep in-bounds, distinct entries, truncated to `HOT_CELL_COUNT`. If fewer than `HOT_CELL_COUNT` survive (old save without the key, or a malformed one), `deserialize` calls `_roll_hot_cells()` itself, so the fallback does not depend on `_ready` having run. No `SAVE_VERSION` bump, no `RunData` field.
- `HotCellOverlay` (new `scripts/HotCellOverlay.gd`, `extends Node2D`, `class_name HotCellOverlay`, `TILE_SIZE = 72`, holds a `board` reference like `SeedLayer`): added in `Board._ready` after the seed layer, `z_index = -1`. `_process`: if `RunData.has_active_joker("hot_cells")` and `hot_cells` not empty, `queue_redraw()`; when ownership flips off, one last redraw clears it. `_draw`: per hot cell an orange-red fill (low alpha, pulsing) and a 2 px border inset 2 px. Under Minefield/Blackout the `BombDefuseZone` strip (z 1) may cover a bottom-row hot cell; acceptable.

## 4. Affected areas

| File | Change | Shared-file note |
|---|---|---|
| `scripts/BoardScorer.gd` | `HOT_CELL_POINTS`, `hot_points()` | not hot |
| `scripts/Jokers.gd` | append one `_make(...)` after #131's entries; ASCII text | **hot**: append only |
| `scripts/Board.gd` | `HOT_CELL_COUNT`, `hot_cells`, `_roll_hot_cells()`, overlay child in `_ready`, one per-wave branch, one would-fire case, `"hot"` in `serialize` / `deserialize` | **hot**: additive; post `Touching scripts/Board.gd (hot cells roll, on-match branch, would-fire case, serialize key, overlay child), scripts/RunData.gd (stats key), scripts/Scenarios.gd (one scenario)` on #132 |
| `scripts/HotCellOverlay.gd` | new overlay | new |
| `scripts/RunData.gd` | append `"hot_points": 0` to `stats_new()` (missing keys tolerated) | **hot**: one-line append |
| `scripts/Scenarios.gd` | one scenario (section 6) | append only |
| `tests/suite.gd` | `_test_hot_cells()` + runner call | append only |
| `docs/grill-decisions.md` | approved Q1-Q3 / D1-D5, one dated block | append only |
| `CLAUDE.md`, `README.md`, `changelog.d/` | Non-Obvious Mechanics entry "Hot Cells (#132)", joker count, fragment | via `/wrapup` |
| `test-results/132/` | playtest screenshots | new |

**Out of scope:** any wave-mult or swap-refund payoff, hot cells that move, a hot-cells count that grows with copies (D3 alternative), Cartographer (#133), DebugMenu, balance tuning beyond these numbers.

## 5. Ordered steps

1. After #131 merges: `git fetch`, rebase on `origin/main`; post the `Touching` comment.
2. Red then green: `hot_points` unit tests; `BoardScorer` code.
3. Red then green: Board unit tests (A2-A6) on `Board.new()`; then `hot_cells` + roll, catalog entry, per-wave branch, would-fire case, stats key, serialize/deserialize key.
4. `HotCellOverlay` + Board wiring.
5. Scenario `hot_cells_match`; run it, then the full suite.
6. Boot check, headless tests, scenarios `--all`; windowed playtest (section 8).
7. Synergy check in the PR body (section 10); append the approved answers to `docs/grill-decisions.md`; `/wrapup`; PR `feat/issue-132-hot-cells` -> `main`; version stamped after the PR exists.

## 6. Scenario (fixture)

- `hot_cells_match`: jokers `["hot_cells"]`, `board_state: {"hot": [[4, 0], [6, 6]]}`. The #130 top-row swap: `(3,0)=c`, `(4,0)=c`, bring `c` into `(5,0)` from `(5,1)`; swap `[(5,0),(5,1)]`. Expect `hot_points_min: 75`. The implementer may move cells if the runner rejects the board, keeping one hot cell inside the swap's match.

## 7. Acceptance criteria and verification map

Run surface: local only (Godot headless and windowed) plus GitHub Actions CI on the PR. No deployed target, no external dependencies, nothing to clean up (playtests run with saving off). No candidate evidence was gathered during planning (no code yet).

| # | Criterion | Check | Expected | Evidence | Earliest | Invalidated by |
|---|---|---|---|---|---|---|
| A1 | Hot Cells is in the catalog as `on_match`, Latin-1 text, rolls in the shop | headless-tests: existing catalog invariants + `Jokers.by_id("hot_cells").category == "on_match"` and every char `<= 0xFF` | pass | test output | step 3 | catalog edits |
| A2 | Each round has exactly 2 distinct in-bounds hot cells | Board unit: after `_roll_hot_cells()` (looped 50x) size 2, distinct, in bounds | pass | test output | step 3 | roll edits |
| A3 | +75 per matched hot candy per copy, 0 otherwise; a candy in two groups pays once | `hot_points` cases (one hot = 75, both = 150, none = 0, copies 2 doubles); Board, with `RunData.joker_slots = ["hot_cells"]` (restored after): `_apply_on_match_per_wave({"hot_cells": true}, groups, wave)` raises `bonus_chips` by 75 for a group through a hot cell, 0 for one that misses, and 75 (not 150) when a line group and a 2x2 group share the hot cell. Scenario `hot_cells_match` | pass; `hot_points >= 75` | test + scenario output | step 3 / 5 | Board on-match edits, constants |
| A4 | Apprentice / Relay replay only when it would pay; one replay pays exactly once more | `_on_match_would_fire("hot_cells", ...)` true with a hot cell in a group, false without; `_dispatch_on_match_effects_for_joker("hot_cells", groups, wave)` after the normal dispatch adds exactly +75 more for one hot candy | pass | test output | step 3 | would-fire edits |
| A5 | Mirror / second copy / Polish doubles the points, not the cell count | Board unit with `joker_slots = ["mirror", "hot_cells"]`: one hot candy -> +150; `hot_cells.size()` still 2. Restore slots after | pass | test output | step 3 | `count_joker_copies` changes |
| A6 | Hot cells survive a mid-round save and load, including the JSON trip; old or bad saves fall back to a fresh roll | Board unit: `serialize()` has `"hot"`; `b2.deserialize(JSON.parse_string(JSON.stringify(b.serialize())))` restores the same cells (float path); a dict without `"hot"`, with out-of-bounds, duplicate, non-array or too few entries gives a valid 2-cell set (on `Board.new()`, so the fallback roll must come from `deserialize`); 3 valid entries truncate to 2; existing RunData save round-trip test unchanged | pass, no `SAVE_VERSION` bump | test output | step 3 | serialize/deserialize edits |
| A7 | Hot cells glow while owned, stay put all round, and read differently from the idle hint | playtest screenshots (section 8): two orange cells before and after several swaps, same positions; no glow in a run without the joker | as described | `test-results/132/*.png` + PR text | step 6 | overlay or child-order edits |
| A8 | No regressions | boot check (prints nothing), headless tests, scenarios `--all`, CI green | all pass | CI run on the PR | step 6 | any later commit |
| DoD | Synergy check in PR body; `/wrapup`; `Touching` comment; grill log + changelog fragment | PR review | present | PR | step 7 | |

Commands (`docs/agents/testing.md`): boot `godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Failed to load script"` (no output); tests `godot --headless --path . -s tests/run.gd`; scenarios `godot --headless --path . -s tools/scenario_runner.gd -- --scenarios=hot_cells_match`, then `-- --all`.

## 8. Playtest (agent-run, described in the PR)

1. `godot --path . -- --playtest scenario=hot_cells_match autoplay=1 shot=test-results/132/hot_cells_match.png`: the score jumps by at least 75; the other hot cell still glows.
2. `godot --path . -- --playtest jokers=hot_cells gold=200`: play a round aiming at the hot cells; screenshot early and late in the round (`test-results/132/round_start.png`, `round_late.png`) to show they stay put and are readable under candies, and that the idle hint (wait 10 s) looks different. Then `scene=shop shot=test-results/132/shop.png` for the card text.
3. No human-gated criterion.

## 9. Red-team

Required by `docs/agents/planning.md` (touches player saves: a new key in the mid-round `round_state` written by `Board.serialize`).

Pass 1 (fresh `atlas-red-team-reviewer`, 2026-12-09): **REVISE**. Folded in: B1 JSON float coercion and a JSON round-trip in A6; W1 fallback roll inside `deserialize`; W2 payoff moved to the per-wave helper on the deduped union of group cells; W3 slots set in A3 and a replay check in A4; M1 truncate to 2; M3 `Touching` lists all shared files. M2 (sibling plans not on `main` yet) is covered by the step 1 rebase. Verified by the reviewer: load ordering (`Board._ready` roll, then `Main.gd:252` deserialize), scenario `board_state` reaches `deserialize`, RNG draws do not shift other scenarios, replay paths, overlay layering. A second pass can confirm before `/atlas-implement` if the owner wants one.

## 10. Synergy check (to verify and put in the PR body)

- **Shape Square / Long Match rounds:** a candy in a line and a 2x2 at once pays once (D2).
- **Edge Case / Corner Pocket (#130), Ground Floor / Plumb Line (#131):** a hot cell on the edge ring or the bottom line pays both; deliberate stacking for a geography build. **Cartographer (#133):** an edge match through a hot cell also grows it.
- **Sweet Spot:** a hot cell in the inner 4x4 gets both.
- **Diagonal Hop / Long Reach / Reckless:** more ways to reach a hot cell. A Reckless matchless swap makes no group, so nothing pays.
- **Gravity Shift / Wedge / Flip:** hot cells are fixed board cells; gravity only changes what lands on them.
- **Mirror, Polish, second copy:** double the points (A5). **Relay / Apprentice / Joker Wax:** replay via the per-wave helper and `_on_match_would_fire`.
- **Multipliers** (Risk Taker, cascade mult, Mult Lock, Sugar Rush, joker mult bucket): apply on top of the base points.
- **Bosses:** Blackout (blackout-colour candies on a hot cell can't match there), Minefield (bombs and stones are not in groups; the defuse strip may cover a bottom-row hot cell), Drought (fewer refills, fewer cascade hits), Layered Jelly / Gold Drain (no interaction).
- **Tiles:** a stone on a hot cell blocks it until broken; a seed sits under a candy, so the candy above counts; Spark's kept wildcard is in the group, so it counts.

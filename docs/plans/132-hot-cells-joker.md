# Plan: #132 Hot cells joker

Status: **APPROVED by Austin, 2026-12-09, with changes.** The "Approved decisions" block below overrides any line of this plan that disagrees with it. Red-team: done (fresh review, no blocking findings).

## Approved decisions (Austin, 2026-12-09) - override the rest of the plan

- **Q-A: start with a batch.** Each round starts with K hot cells (base 2) placed at fresh round start (not on a mid-round reload, which restores the saved cells), then K more every N swaps (base 3).
- **Q-B: Quicker leaves the shop row at its floor.** Once the interval is already 1 swap, Quicker is no longer offered (no dead buys). Same gating function as the joker check.
- **Q-C: fill to the cap.** At 3 of 4 with a spawn of 2, add 1; the rest are skipped.
- **Q-D: replays pay.** Joker Wax, Apprentice and Relay replays pay again on a hot cell in the same wave; the cell is used up at the end of the wave.
- **Joker-gated upgrades, three of them** (Austin: "you get the hot cell joker, then you start getting upgrades to increase payout, amount of cells, and how often they come around"). All three are offered in the Upgrades row only while Hot Cells is owned:
  - **Hotter:** +1 hot cell per spawn per copy (cap = 2 x cells per spawn, so +2 cap per copy).
  - **Quicker:** spawn interval -1 per copy, floor 1 swap (then no longer offered).
  - **Searing (new):** +25 hot-cell payout per copy (base +75; the joker-copy doubling applies on top: `(75 + 25 x searing) x copies`). Add `UPGRADE_SEARING`, its catalog entry (`KIND_STAT`, or reuse an existing kind if one fits; add a kind constant if needed), its status line ("Owned: n · +X per hot candy (next: +Y)") and a test + scenario expectation.
- Names (Hotter, Quicker, Searing) are placeholders Austin can rename at review.
- The general pattern (upgrades unlocked by owning a joker) is filed for a grill session separately; this ticket only builds it for Hot Cells.

Contract: GitHub issue #132, parent epic #129. **Contract change:** the ticket's "Decided" line (cells set at round start, stay put all round) is replaced by Austin's TM design of 2026-12-09 (section 2). The ticket text itself is not edited by this plan; the implementer posts the new design as a `[SCOPE CHANGE]` comment on #132 at step 1 and logs it in `docs/grill-decisions.md`.
Siblings: #130 (`docs/plans/130-edge-corner-jokers.md`) and #131 (`docs/plans/131-row-column-jokers.md`). Reuses their conventions: a pure points helper in `BoardScorer`, an on-match branch, an `_on_match_would_fire` case, round-stats keys, scenarios per joker, a marking overlay under the candies (#131 D3). Reuses the #259 upgrade conventions (`Upgrades.gd` catalog, `RunData.upgrade_count`, Spark's every-Nth interval helper).
Base: `main` @ `1b1fe6e`. Branch: `feat/issue-132-hot-cells`.
Sequencing: conflict-risk. Code starts after #127, #130 and #131 merge (all edit `Board.gd`, `Jokers.gd`, `RunData.gd`; all still open on 2026-12-09); rebase on `origin/main` before step 1.

## 1. Intent

Add one **on_match** joker, **Hot Cells**, plus two shop upgrades that feed it. While the joker is owned, every few swaps a couple of random cells start to glow. Glowing cells pile up to a cap; matching a candy on one pays bonus base points and uses that glow up. The player keeps a small, changing set of targets to aim swaps at, and can buy Hotter / Quicker in the Upgrades row to grow the engine.

## 2. Design (Austin, TM, 2026-12-09) and planner calls

Decided by Austin:
- **Joker:** "Hot Cells", id `hot_cells`, common, 40g, `on_match`.
- **Spawning:** every **N** committed swaps (base N = 3), **K** new hot cells spawn on random non-hot cells (base K = 2). They pile up. Cap = **2K** hot cells on the board at once (base 4); spawns past the cap are skipped.
- **Payoff:** +75 base points per matched candy on a hot cell; cascades count; only matched candies (group cells); a candy in two groups pays once. A hot cell is **consumed** (removed) when a match pays out on it.
- **Copies:** a second copy, Mirror or Joker Polish doubles the points (via `count_joker_copies`), nothing else (not K, not N, not the cap). Not in `POLISH_EXCLUDED`.
- **Upgrades (Upgrades row, stackable, price formula unchanged):** **Hotter** = +1 hot cell per spawn per copy (cap rises by 2 per copy); **Quicker** = spawn interval -1 per copy, minimum 1 swap.
- **Upgrade gating (TM design call, recorded here and in `docs/grill-decisions.md`):** Hotter and Quicker are only offered in the shop's Upgrades row while Hot Cells is owned (otherwise dead buys). If the joker is sold, owned upgrades stay but do nothing.
- **Swap counting:** count committed swaps, the same moves Main decrements (every `Board.move_made`). Matchless 0-cost commits (Sticky Candy, Buffer, banked Free Lookahead, a bomb pushed into the defuse zone) count. Reverted swaps and bomb-detonation swap losses do not (no `move_made`).
- **Save:** hot cells and the swap counter are saved mid-round and cleared at fresh round start.
- **Overlay:** orange-red pulse under the candies, as in the first draft.

Planner calls (follow from the above; Austin can overrule):
- **P1 Partial spawn at the cap:** a spawn adds `min(K, cap - current)` cells, so a board at 3 of 4 gains 1; at the cap it gains 0. "Spawns past the cap are skipped" read per cell.
- **P2 No initial batch:** the first spawn happens on the Nth swap (swap 3 at base), so swaps 1-2 of a round have no hot cells. See open question Q-A.
- **P3 Ticking only while active:** the swap counter advances and cells spawn only while `RunData.has_active_joker("hot_cells")`. Without the joker nothing spawns, so selling it mid-round freezes the set: the glow hides at once, nothing pays and nothing new spawns. A Mirror copying Hot Cells makes it active (but it needs the real joker as its neighbour anyway).
- **P4 Quicker maxed is a dead buy too:** once the interval is already 1 (2 Quicker copies), Quicker is no longer offered, by the same rule as the TM gating. Hotter never maxes. See open question Q-B.
- **P5 Consumption is deferred to the end of the wave's joker dispatch**, so Joker Wax / Apprentice / Relay replays of Hot Cells in the same wave pay again on the same cells (replay-safe, like every other per-wave joker). The cells are then removed once.
- **P6 Spawn cells:** uniform over every in-bounds cell that is not already hot (edges, corners, stones, jelly, bombs included). A hot cell under a stone pays only once the stone is gone and a candy is matched there.
- **P7 Inventory hint:** the owned-upgrade line for Hotter / Quicker adds "needs the Hot Cells joker" to its hover hint while the joker is not owned, so the "do nothing" state is visible.

Card texts (ASCII / Latin-1 only):
- Joker: "Every 3 swaps, 2 cells start to glow (up to 4 at once). Each candy you match on a glowing cell gives +75 base points and uses up the glow." In Main the live suffix (`_joker_desc_suffix`) adds "Now: every N swaps, K cells, up to M. Glowing: H." so owned upgrades show.
- Hotter: "Hot Cells: each spawn lights 1 more cell, and 2 more can glow at once." Status: owned 0 "Owned: 0 · next: 3 per spawn, up to 6"; owned n "Owned: 1 · 3 per spawn, up to 6 (next: 4, up to 8)".
- Quicker: "Hot Cells: cells start to glow 1 swap sooner (at most every swap)." Status: owned 0 "Owned: 0 · next: every 2 swaps"; owned 1 "Owned: 1 · every 2 swaps (next: every swap)"; owned 2+ (floor, inventory only) "Owned: 2 · every swap (max)".

### Open questions for Austin (need a yes or a pick before `/atlas-implement`)

| # | Question | Options | Recommendation |
|---|---|---|---|
| Q-A | Initial batch at round start (P2)? | (a) none: first spawn on swap N (literal reading); (b) K cells at round start, then every N swaps | **(a)** as written; (b) is a one-line change in Main's fresh-round branch if the first swaps feel empty in playtest |
| Q-B | Hide Quicker once the interval is 1 (P4)? | (a) hide it (no dead buys, same reasoning as the TM gating); (b) keep offering it like Spark, which stays offered at its floor of 4 | **(a)**; it differs from the Spark precedent, so it needs an explicit yes |
| Q-C | Partial spawn at the cap (P1)? | (a) fill up to the cap (3 of 4 gains 1); (b) skip the whole spawn unless all K fit | **(a)** |
| Q-D | Replays pay again on the same cell (P5)? | (a) Wax / Apprentice / Relay replays in the same wave pay again before the cell is consumed (matches every other on-match joker); (b) the first payout consumes, replays pay 0 | **(a)** |

## 3. Rules as implemented

- **Numbers (`scripts/Upgrades.gd`, next to `spark_interval`):** `UPGRADE_HOTTER = "hotter"`, `UPGRADE_QUICKER = "quicker"`, `KIND_HOT_CELLS = "hot_cells"` (status line by id), `HOT_BASE_INTERVAL = 3`, `HOT_MIN_INTERVAL = 1`, `HOT_BASE_PER_SPAWN = 2`. Pure statics: `hot_interval(quicker) = maxi(HOT_MIN_INTERVAL, HOT_BASE_INTERVAL - quicker)`, `hot_per_spawn(hotter) = HOT_BASE_PER_SPAWN + hotter`, `hot_cap(hotter) = 2 * hot_per_spawn(hotter)`, `hot_spawn_room(current, hotter) = clampi(hot_cap(hotter) - current, 0, hot_per_spawn(hotter))`. Negative copies clamp to 0.
- **Catalog:** two entries appended to `Upgrades._build_catalog()` with `"requires_joker": "hot_cells"`. New `Upgrades.offerable(id) -> bool`: false when `requires_joker` is set and `RunData.joker_slots` does not hold it (ownership code reads `joker_slots`, per CLAUDE.md); false for Quicker when `hot_interval(upgrade_count(quicker)) <= HOT_MIN_INTERVAL` (P4); true otherwise. `roll_row(n)` draws only from offerable ids (still "all of them while there are at most n"). `status_line` gets a `KIND_HOT_CELLS` branch with the texts above. `owned_lines` appends the P7 note.
- **Shop row gating (`scripts/Shop.gd`):** the filter is a pure static `Upgrades.shown_ids(ids: Array) -> Array` (keeps order, drops ids that are not `offerable`), so it is unit-tested; Shop's `_shown_upgrade_ids()` returns `Upgrades.shown_ids(current_upgrade_ids)`; `_refresh_upgrade_row` and `_on_upgrade_buy_pressed` both index into it (never into `current_upgrade_ids` directly), so a joker sold during the visit hides Hotter / Quicker at the next `_refresh_all` (`_on_joker_sold` already calls it), a saved row that holds them is filtered on load, and a click can never buy a hidden upgrade. The row is not refilled after a hide (it rerolls as usual). Buying Hot Cells mid-visit does not add them until the next reroll or visit. `current_upgrade_ids` and the saved shop state stay unfiltered.
- **Board state (`scripts/Board.gd`, round-scoped, Board reloads every round so a fresh round starts empty with counter 0):** `var hot_cells: Array = []` (Vector2i), `var _hot_swap_count: int = 0`.
- **Spawning:** `Board.on_swap_committed()`, called by `Main._on_move_made` after the swap is subtracted and the Minefield block, before the `pending_win` / end-of-round / `_save_mid_round` branch (so the save holds the new cells). If `not RunData.has_active_joker("hot_cells")`: return (P3). Else `_hot_swap_count += 1`; when `_hot_swap_count >= Upgrades.hot_interval(quicker)`: `_hot_swap_count = 0`, then `_spawn_hot_cells(Upgrades.hot_spawn_room(hot_cells.size(), hotter))`: pick `mini(n, 64 - hot_cells.size())` distinct random cells not in `hot_cells` (P6; the clamp matters only if Hotter ever pushes the cap past the board size), append, `RunData.stat_add("hot_spawned", n)`. Main's handler returns early when `round_over`, so nothing ticks after the round ends.
- **Payoff, `Board._apply_on_match_per_wave` (once per wave, replay-safe):** `cells` = union of every group's `cells` (deduped); `hits` = those in `hot_cells`; `pts = BoardScorer.hot_points(hits.size(), RunData.count_joker_copies("hot_cells"))` = `HOT_CELL_POINTS (75) * copies * hits`; if `pts > 0`: `wave.bonus_chips += pts`, `RunData.stat_add("hot_points", pts)`, and each hit goes into `wave["hot_hits"]` (Dictionary used as a set). Bonus chips sit inside `wave_base`, so later multipliers apply. A Wax / Apprentice / Relay replay finds the same cells still hot and pays the same `pts` once more (P5).
- **Consumption:** `_consume_hot_cells(wave)` in `_resolve_cascade` right after `_dispatch_relays(groups, wave)` (the last place an on-match replay can run in the wave): erase every cell in `wave.get("hot_hits", {})` from `hot_cells`, `RunData.stat_add("hot_consumed", n)`. The next wave of the cascade sees the shorter list, so a cascade landing on a different hot cell still pays, and the same cell never pays twice.
- **`_on_match_would_fire("hot_cells")`:** true when any group cell is in `hot_cells`.
- **Mid-round save:** `serialize()` adds `"hot": [[x, y], ...]` and `"hot_swaps": _hot_swap_count`. `deserialize()`: a missing or non-array `"hot"` gives `[]`; each entry is kept only if it is a 2-element array of numbers, coerced with `int()` (JSON brings numbers back as floats; keep the pass-1 B1 fix), in bounds and not a duplicate; the list is truncated to `Upgrades.hot_cap(upgrade_count(hotter))`. `"hot_swaps"` -> `maxi(0, int(...))`, default 0 (a value at or above the interval spawns on the next committed swap). No fallback roll any more (an empty set is a normal state now), no `SAVE_VERSION` bump, no new `RunData` field. The Debug-menu round snapshot (`Main.gd` ~620) uses the same `serialize()`.
- **Overlay:** `HotCellOverlay` (new `scripts/HotCellOverlay.gd`, `extends Node2D`, `class_name HotCellOverlay`, `TILE_SIZE = 72`, holds a `board` reference like `SeedLayer`), added in `Board._ready` after the seed layer, `z_index = -1`. `_process`: while `RunData.has_active_joker("hot_cells")` and `hot_cells` is non-empty, `queue_redraw()` every frame; one last redraw when either turns false so it clears. `_draw`: per hot cell a low-alpha pulsing orange-red fill and a 2 px border inset 2 px. Distinct from the yellow idle hint (`ColorSenseOverlay`, z 3). The `BombDefuseZone` strip (z 1) may cover a bottom-row hot cell under Minefield / Blackout; acceptable.
- **Round stats:** `stats_new()` gains `"hot_points": 0`, `"hot_spawned": 0`, `"hot_consumed": 0` (missing keys tolerated, no save bump).

## 4. Affected areas (Touches)

| File | Change | Shared-file note |
|---|---|---|
| `scripts/BoardScorer.gd` | `HOT_CELL_POINTS`, `hot_points(hits, copies)` | not hot |
| `scripts/Jokers.gd` | append one `_make(...)` after #131's entries | **hot**: append only |
| `scripts/Upgrades.gd` | two constants + catalog entries, `KIND_HOT_CELLS`, hot-cell number helpers, `offerable()`, `shown_ids()`, `roll_row` filter, status line, owned-line note | shared with any open upgrade work: additive |
| `scripts/Shop.gd` | `_shown_upgrade_ids()`; `_refresh_upgrade_row` and `_on_upgrade_buy_pressed` index through it | upgrade-row functions only |
| `scripts/Board.gd` | `hot_cells`, `_hot_swap_count`, `on_swap_committed()`, `_spawn_hot_cells()`, per-wave branch, `_consume_hot_cells()` call after `_dispatch_relays`, would-fire case, overlay child, two keys in `serialize` / `deserialize` | **hot**: additive |
| `scripts/Main.gd` | one `board.on_swap_committed()` line in `_on_move_made`; a `hot_cells` case in `_joker_desc_suffix` | small, additive |
| `scripts/HotCellOverlay.gd` | new overlay | new |
| `scripts/RunData.gd` | three keys in `stats_new()` | **hot**: one-line append |
| `scripts/Scenarios.gd` | three scenarios (section 6) | append only |
| `tests/suite.gd` | `_test_hot_cells()`, `_test_hot_upgrades()` + runner calls; the row-size check at ~1680 compares against the offerable count | append + one-line edit |
| `docs/grill-decisions.md` | the 2026-12-09 design + P1-P7, one dated block | append only |
| `CLAUDE.md`, `README.md`, `changelog.d/` | Non-Obvious Mechanics entry "Hot Cells (#132)" (spawn hook, deferred consumption, upgrade gating), Shop upgrades list, joker + upgrade counts, fragment | via `/wrapup` |
| `test-results/132/` | playtest screenshots | new |

`Touching` comment for #132 at step 1: `Touching scripts/Board.gd (hot cells state, spawn hook, on-match branch, consume call, would-fire case, serialize keys, overlay child), scripts/Main.gd (_on_move_made hook, desc suffix), scripts/Upgrades.gd (Hotter, Quicker, offerable / shown_ids gating), scripts/Shop.gd (upgrade row gating), scripts/BoardScorer.gd (hot_points), scripts/RunData.gd (stats keys), scripts/Jokers.gd (append), scripts/HotCellOverlay.gd (new), scripts/Scenarios.gd (three scenarios), tests/suite.gd (two test functions, row-size check), docs/grill-decisions.md (append)`.

**Out of scope:** any wave-mult or swap-refund payoff; hot cells that move; copies changing K, N or the cap; spawn animation; refilling the shop row after a hide; DebugMenu buttons; Cartographer (#133); balance tuning beyond these numbers.

## 5. Ordered steps

1. After #127, #130, #131 merge: `git fetch`, rebase on `origin/main`; post the `Touching` comment and the `[SCOPE CHANGE]` comment (section 2 design) on #132.
2. Red then green: `Upgrades` number helpers, `offerable`, `roll_row` filter, status lines (unit tests first); then `BoardScorer.hot_points`.
3. Red then green: Board unit tests (A3-A8) on `Board.new()`; then catalog entry, state, `on_swap_committed` / spawn, per-wave branch, consume call, would-fire case, stats keys, serialize / deserialize keys.
4. Main hook + suffix; Shop `_shown_upgrade_ids`.
5. `HotCellOverlay` + Board wiring.
6. Scenarios `hot_cells_pile_up`, `hot_cells_upgrades` and `hot_cells_matchless`; run them, then the full suite.
7. Boot check, headless tests, scenarios `--all`; windowed playtest (section 8).
8. Synergy check in the PR body (section 10); append the design to `docs/grill-decisions.md`; `/wrapup`; PR `feat/issue-132-hot-cells` -> `main`; version stamped after the PR exists.

## 6. Scenarios (fixtures)

The match scenarios use a top-row swap (the same one #130's plan uses, defined here so it does not depend on #130 landing): `cells` overrides `(3,0)=c`, `(4,0)=c`, `(5,1)=c` for one candy colour `c` that differs from the base pattern at `(5,0)`; swap `[(5,0),(5,1)]` makes `(3,0)-(5,0)`. The scenario swap goes through `Board._try_swap` in the real Main scene, so `move_made` reaches `Main._on_move_made` and the spawn hook. Hot cells and the counter come in through `board_state` (merged into `Board.deserialize`). The implementer may move cells if the seeded cascade lands on one, keeping the counts below.

- **`hot_cells_pile_up`** (payoff, consumption, pile-up, cap): jokers `["hot_cells"]`, `board_state: {"hot": [[4, 0], [0, 7], [7, 7], [0, 4]], "hot_swaps": 2}` (4 = base cap; only `(4,0)` is in the match). The match pays on `(4,0)` and consumes it (3 left); the swap is the 3rd, so a spawn fires with room for 1 of 2. Expect `hot_points_min: 75`, `hot_points_max: 75`, `hot_consumed_min: 1`, `hot_consumed_max: 1`, `hot_spawned_min: 1`, `hot_spawned_max: 1`.
- **`hot_cells_upgrades`** (Hotter + Quicker): jokers `["hot_cells"]`, `upgrades: {hotter: 1, quicker: 2}` (K = 3, cap 6, interval 1), `board_state: {"hot": [], "hot_swaps": 0}`. One swap spawns 3 at once. Expect `hot_spawned_min: 3`, `hot_spawned_max: 3`, `hot_points_max: 0`.
- **`hot_cells_matchless`** (a matchless commit counts as a swap): jokers `["hot_cells", "reckless"]`, `board_state: {"hot": [], "hot_swaps": 2}`, a swap of two base-pattern cells that makes no match (Reckless commits it, `move_made` fires once). Expect `swaps_min: 1`, `hot_spawned_min: 2`, `hot_spawned_max: 2`, `hot_points_max: 0`.

## 7. Acceptance criteria and verification map

Run surface: local only (Godot headless and windowed) plus GitHub Actions CI on the PR. No deployed target, no external dependencies, nothing to clean up (playtests and scenarios run with saving off). No candidate evidence was gathered during planning (no code yet).

| # | Criterion | Check | Expected | Evidence | Earliest | Invalidated by |
|---|---|---|---|---|---|---|
| A1 | Hot Cells is in the catalog as `on_match`, common, 40g, Latin-1 text; Hotter and Quicker are in `Upgrades.catalog()` with Latin-1 text | headless-tests: existing catalog invariants + `Jokers.by_id("hot_cells")` fields; both upgrade ids present; every char `<= 0xFF` in names, descriptions, status lines | pass | test output | step 2/3 | catalog edits |
| A2 | Upgrade numbers: interval `3,2,1,1` for Quicker `0..3`; per spawn `2,3,4` and cap `4,6,8` for Hotter `0..2`; `hot_spawn_room` gives `min(K, cap - current)` floored at 0 (e.g. (3,0)->1, (4,0)->0, (0,1)->3); price is `Upgrades.cost` unchanged | unit tests on the statics | pass | test output | step 2 | `Upgrades` edits |
| A3 | Gating: with `joker_slots` lacking `hot_cells`, `offerable` is false for both and 100 `roll_row()` calls never return them; with it, both can appear; Quicker at 2 copies is not offerable (P4); `Upgrades.shown_ids(["blast", "hotter", "quicker"])` returns all three with the joker, `["blast"]` after it is removed from `joker_slots` (a sale, or a saved row reloaded without it), order kept; owned upgrades survive a sale (`upgrade_count` unchanged); status lines match section 2 for owned 0 / 1 / floor. Restore `joker_slots` / `upgrade_counts` after | unit tests on `Upgrades`; Shop wiring (both `_refresh_upgrade_row` and `_on_upgrade_buy_pressed` index through `_shown_upgrade_ids()`) by code review + the `scene=shop` screenshots (section 8) | pass; `shop_no_joker.png` shows Blast / Spark / Lightning only | test output + `test-results/132/shop_*.png` | step 2 / 7 | gating or Shop row edits |
| A4 | Spawning: with the joker owned, `on_swap_committed()` x N spawns K distinct non-hot in-bounds cells on the Nth call only; repeated ticks pile up to the cap and never past it (loop 30 ticks, size `<= cap` always, distinct, in bounds); without the joker no tick advances the counter or spawns; Quicker 2 spawns every call; Hotter 1 spawns 3 with cap 6 | Board unit on `Board.new()` with `RunData.joker_slots` / `upgrade_counts` set and restored | pass | test output | step 3 | spawn edits |
| A5 | Payoff: +75 per matched hot candy per copy, 0 for a miss; a candy in two groups (line + 2x2 through the same hot cell) pays once; paid cells are removed after the wave's dispatch, unpaid hot cells stay; cascades count (a later wave pays on a different hot cell); only matched candies count (a hot cell that is only in `wave.extra_destroys`, as from Blast / Lightning, pays 0 and stays hot) | `hot_points` cases; Board: `_apply_on_match_per_wave({"hot_cells": true}, groups, wave)` raises `bonus_chips` by 75 / 0 / 75 (shared cell), `wave.hot_hits` holds the cell; then `_consume_hot_cells(wave)` removes exactly those; then a second wave dict whose group covers another hot cell pays 75 more (per-wave, consume, per-wave); a wave whose `extra_destroys` holds a hot cell but no group does pays 0 and the cell stays. Scenario `hot_cells_pile_up` | pass; scenario expects met | test + scenario output | step 3 / 6 | Board on-match / consume edits, constants |
| A6 | Replays: Apprentice / Relay fire only when a group cell is hot; a replay in the same wave (before consumption) pays exactly once more | `_on_match_would_fire("hot_cells", ...)` true/false cases; `_dispatch_on_match_effects_for_joker("hot_cells", groups, wave)` after the normal call adds exactly +75 more for one hot candy, and `_consume_hot_cells` still removes the cell once | pass | test output | step 3 | would-fire / consume order edits |
| A7 | Copies: `joker_slots = ["mirror", "hot_cells"]` -> one hot candy pays +150; K, interval and cap unchanged (spawn count still 2) | Board unit, slots restored after | pass | test output | step 3 | `count_joker_copies` changes |
| A8 | Save: hot cells and the counter survive a mid-round save and load including the JSON trip; bad data is cleaned; fresh rounds start empty | Board unit on `Board.new()` with the existing grid fixture (`b.grid = _grid([])` plus a zero-filled 8x8 `jelly_grid`, as in suite.gd ~2340, since `_ready` does not run): `serialize()` has `"hot"` and `"hot_swaps"`; `b2.deserialize(JSON.parse_string(JSON.stringify(b.serialize())))` restores the same cells (float path) and counter; missing keys -> `[]` and 0; out-of-bounds, duplicate, wrong-shape and non-array entries dropped; more than the cap truncated to the cap; negative `hot_swaps` -> 0; `Board.new()` starts with `[]` and 0; existing RunData save round-trip test unchanged | pass, no `SAVE_VERSION` bump | test output | step 3 | serialize / deserialize edits |
| A9 | Committed swaps count, matchless commits included; reverts do not | Main wiring is a single call in `_on_move_made` (every committed path in `_try_swap` emits `move_made` once; reverts, stone swaps and bomb detonations emit none, confirmed by red-team pass 2); scenario `hot_cells_pile_up` proves the hook runs on a real match swap and runs after consumption; scenario `hot_cells_matchless` proves a Reckless matchless commit counts | both scenarios pass | scenario output | step 6 | `_on_move_made` or `_try_swap` edits |
| A10 | Upgrades work in play | scenario `hot_cells_upgrades` | 3 spawned on one swap | scenario output | step 6 | upgrade helper or hook edits |
| A11 | Glow reads clearly: cells appear every N swaps, pile up, vanish when matched, and differ from the idle hint; no glow without the joker | `pile_up.png` (agent, automated); interactive round play and the shop sell check (section 8 steps 2-3, manual) | as described | `test-results/132/*.png` + PR text | step 7 | overlay or child-order edits |
| A12 | No regressions | boot check (prints nothing), headless tests, scenarios `--all`, CI green | all pass | CI run on the PR | step 7 | any later commit |
| DoD | Synergy check in PR body; `/wrapup`; `Touching` + `[SCOPE CHANGE]` comments; grill log + changelog fragment | PR review | present | PR | step 8 | |

Commands (`docs/agents/testing.md`): boot `godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Failed to load script"` (no output); tests `godot --headless --path . -s tests/run.gd`; scenarios `godot --headless --path . -s tools/scenario_runner.gd -- --scenarios=hot_cells_pile_up,hot_cells_upgrades,hot_cells_matchless`, then `-- --all`.

## 8. Playtest (agent-run, described in the PR)

Automated (agent, windowed, `shot=` screenshots then quits):
1. `godot --path . -- --playtest scenario=hot_cells_pile_up autoplay=1 shot=test-results/132/pile_up.png`: score jumps by at least 75, `(4,0)` stops glowing, 4 cells glow after the swap.
2. `godot --path . -- --playtest scene=shop shot=test-results/132/shop_no_joker.png`: the row shows Blast / Spark / Lightning, no Hotter / Quicker.

Manual (interactive play; the agent or Austin plays and the PR describes what was seen, per testing.md "playtest: manual"):
3. `godot --path . -- --playtest jokers=hot_cells,reckless items=sticky_candy gold=200`: play a full round; screenshots after swaps 3, 6 and late (`test-results/132/round_*.png`) showing the pile-up and cap; use Sticky Candy and note it advances the spawn count; wait 10 s for the idle hint and compare. Then `upgrades=hotter,quicker,quicker` for one more round (spawn every swap, 3 at a time, up to 6).
4. `godot --path . -- --playtest scene=shop jokers=hot_cells gold=500`: reroll until Hotter or Quicker shows (`shop_with_joker.png`), buy one and check the right upgrade's count rose, then sell the joker and check they leave the row.

No criterion needs Austin specifically; the manual steps can be done by the implementing agent driving the windowed game.

## 9. Red-team

Required by `docs/agents/planning.md` (touches player saves: new keys in the mid-round `round_state` written by `Board.serialize`).

Pass 1 (fresh `atlas-red-team-reviewer`, first draft, 2026-12-09): **REVISE**. Still in force: B1 JSON float coercion with `int()` and a JSON round-trip in the save test (A8); W2 payoff in the per-wave helper on the deduped union of group cells (A5); W3 joker slots set (and restored) in the Board tests, plus a replay check (A6); M1 truncation, now to the Hotter-aware cap; M3 `Touching` lists every shared file (now including `Upgrades.gd`, `Shop.gd`, `Main.gd`). Superseded by the new design: W1 (fallback roll inside `deserialize`), since an empty hot set is now a valid state and nothing is rolled at round start. M2 (sibling plans not on `main`) is covered by the step 1 rebase.

Pass 2 (fresh `atlas-red-team-reviewer`, this revision, 2026-12-09): **PASS**, no blocking findings. Confirmed against the code: every committed path in `_try_swap` (bomb into zone, Sticky, Reckless banked or not, normal match, Swap Anywhere) emits `move_made` once and reverts / stone swaps / detonations emit none, so the `_on_move_made` hook counts what Main decrements and lands before `_save_mid_round`; consumption after `_dispatch_relays` is after every replay (Wax, Apprentice, Relay); `RunData.load_game` restores `upgrade_counts` before `Board.deserialize`, so the cap truncation is correct; round-start and Restart Round write an empty set; scenario `board_state` reaches `deserialize` and both original scenarios have deterministic counts; Shop indexing stays in step if both refresh and buy go through the filter; existing row-size and save-sweep tests still pass. Folded in: W1 open questions Q-A..Q-D added to section 2; W2 filter moved into the pure `Upgrades.shown_ids` with unit tests (A3), new scenario `hot_cells_matchless` (A9), interactive playtest steps marked manual; M1 `Touching` lists every file; M2 grid fixture named in A8; M3 cascade and extra-destroy checks added to A5; M4 owned-0 and floor status texts; M5 free-cell clamp in the spawn; M6 swap cells defined inline (and after the step 1 rebase, re-check that no new on-match replay lands after `_dispatch_relays`); M7 this record.

## 10. Synergy check (to verify and put in the PR body)

- **Upgrades row:** Hotter and Quicker only roll while Hot Cells is owned, so the row draws 3 of 5 instead of 3 of 3; Blast, Spark and Lightning show up less often for Hot Cells owners. Upgrades are not jokers: Mirror, Polish and Relay never touch K, N or the cap. Selling Hot Cells leaves them owned and inert (hover note).
- **Blast / Lightning:** their extra destroys are not group cells, so they neither pay nor consume a hot cell; a blast over a hot cell leaves it glowing. **Spark:** the kept wildcard cell is in the group, so it pays and the glow is used up (the wildcard stays). A super spawn anchor is a group cell too: it pays and is consumed.
- **Shape Square / Long Match rounds:** a candy in a line and a 2x2 at once pays once.
- **Edge Case / Corner Pocket (#130), Ground Floor / Plumb Line (#131):** a hot cell on the edge ring or the bottom line pays both. **Cartographer (#133):** an edge match through a hot cell also grows it.
- **Sweet Spot:** a hot cell in the inner 4x4 gets both.
- **Sticky Candy, Buffer, Free Lookahead, Quick Hands, Reckless:** every committed swap advances the spawn count, refunded or not; a matchless commit makes no group, so it never pays. Free swaps therefore speed spawning without costing swaps. **Loose Pockets / extra swaps:** more swaps, more spawns.
- **Diagonal Hop / Long Reach / Swap Anywhere:** more ways to reach a hot cell (Swap Anywhere is a consumable swap; it counts only if it emits `move_made`, verify).
- **Gravity Shift / Wedge / Flip:** hot cells are fixed board cells; gravity only changes what lands on them. Cascades can pay several hot cells in one swap.
- **Mirror, Polish, second copy:** double the points only (A7). **Relay / Apprentice / Joker Wax:** replay before consumption, pay once more (A6).
- **Multipliers** (Risk Taker, cascade mult, Mult Lock, Sugar Rush, joker mult bucket): apply on top of the base points.
- **Bosses:** Blackout (blackout-colour candies on a hot cell can't match there), Minefield (bombs and stones are not in groups; a bomb pushed into the zone is a committed swap and counts; the defuse strip may cover a bottom-row hot cell), Drought (fewer refills, fewer cascade hits), Tight Deadline / Multi-Debuff (fewer swaps, fewer spawns), Layered Jelly / Gold Drain (no interaction).
- **Tiles:** a stone on a hot cell blocks it until broken; a seed sits under a candy, so the candy above counts.

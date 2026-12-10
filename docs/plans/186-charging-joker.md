# Plan: #186 Charging joker

Status: **APPROVED** (Austin's grill, 2026-12-10, on #184/#186; TM calls marked below). Red-team: not required (no save-format change: `Tile.is_charged` is already saved as `"ch"`; the new `board_state` test hook is read, never written).
Contract: issue #186 "Decided (Austin, 2026-12-10)". Base: `main` @ `3108553`. Branch: `feat/issue-186-charging-joker`.

## Rules
- Joker `charger` (placeholder name "Charger"; Austin can rename at review), **passive, uncommon, 65g**. Description (ASCII): "Each new candy that falls onto the board has an 8% chance to be charged. A charged candy fires chain lightning when it pops."
- In `Board._refill`, after the tile's type is set and before Shiny / Gardener rolls: if `randf() < charger_chance` then `tile.set_charged(true)` and `RunData.stat_add("charged_spawned", 1)`.
- `charger_chance` = `Lightning.charge_chance(copies)` = `1 - pow(1 - CHARGE_CHANCE_PER_COPY, copies)` with `CHARGE_CHANCE_PER_COPY = 0.08` and `copies = RunData.count_joker_copies("charger")` (each copy its own 8% roll; Mirror, Polish and a second copy stack). 0 copies -> 0.0. The signature takes a second argument `rate_bonus: float = 0.0` (added to the per-roll result, clamped to 1.0) so #189 can add +3 points per upgrade copy without changing callers.
- **TM call:** every `_refill` counts (cascade waves, consumable refills, deadlock reshuffle refills) because they are all "refilled candies". The initial board fill does not (round-start charging is #189's).
- **TM call:** blackout bottom row and Drought need nothing special: charging does not change type, and Drought already suppresses refills.
- Test hook: `Board.charger_chance_override: float = -1.0`; when >= 0 it replaces the computed chance. Read from `board_state` key `charger_chance` in `deserialize` (like `farmer_chance`), never saved.
- Not in `POLISH_EXCLUDED`. Relay: passive, so inert (existing rule).

## Files
`scripts/Lightning.gd` (const + `charge_chance`), `scripts/Board.gd` (refill hook, override var, deserialize read), `scripts/Jokers.gd` (append, passive section), `scripts/RunData.gd` (`"charged_spawned": 0` in `stats_new`), `scripts/Scenarios.gd` (one scenario), `tests/suite.gd` (`_test_charger`). Docs via `/wrapup`.

## Acceptance criteria
| # | Criterion | Check |
|---|---|---|
| A1 | `charger` is in the catalog (passive, uncommon, 65, ASCII text) | headless test |
| A2 | `charge_chance(0) == 0`, `(1) == 0.08`, `(2) == 1 - 0.92^2`, rate_bonus adds, clamps at 1 | headless test |
| A3 | Refills charge candies at the chance; with the override 1.0 every refilled candy is charged and `charged_spawned` counts them; with 0 copies none are | Board unit test calling `_refill` on a board with empty cells |
| A4 | A Mirror next to Charger counts as a second copy | headless test via `count_joker_copies` + `charge_chance` |
| A5 | In play, refilled charged candies show the spark and fire bolts when matched | scenario `charger_refill` (override 1.0; expect `charged_spawned_min` >= 3 and, on a follow-up cascade, `lightning_min` if reliable) + windowed shot |
| A6 | No regressions | boot check, `tests/run.gd` 0 failed, `scenario_runner -- --all` all pass |

## Synergies
Lightning upgrade (#262) and the coming #187/#188 boosters (longer, forked bolts); Gardener and Shiny Candy roll on the same refills (independent); bolts score, count for Big Pop / Collect Color / Rainbow; 24-pop cap per swap applies; Gravity Shift / Flip refill from other edges, still refills.

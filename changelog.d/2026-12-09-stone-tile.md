## [Tommy's agent] Dec 9, 2026 — Stone tile: a falling block that cracks in stages (#116)

A stone is a solid block that takes up a cell. It falls with gravity like any candy, and Gravity Flip, Gravity Shift and Freeze Frame move and freeze it exactly as they do candy (owner decision on #116: it is an ordinary grid tile, so no special case). It can't be swapped (click, drag and Swap Anywhere all refuse it) and can't be matched: a wildcard never makes it matchable, and the idle hint, `has_valid_move` and the deadlock check all treat it as a blocker. Chain lightning, Void, Color Bomb, Transmute, Magnet, Reshuffle, Cherry Pick, Detonator, Wildcard Candy and Color Convert skip it too.

Hits: a stone has 1 to 3 hit points. Each wave that clears a candy on an orthogonally adjacent cell takes one hit off it (one per stone per wave, however many neighbours clear). A blast that covers the stone's cell (a super's row, column or area clear, a bomb detonation) is one hit too, not a pop, and the stone is never scored. Consumables that clear cells hit adjacent stones once per use. At 0 hit points the stone shrinks away (`Board.stone_broken` fires). The look shows the stage: each hit darkens it and adds a crack line, and pips along the bottom count the hits left.

Soft-lock safety: the shuffle skips stones, the forced-match seed now scans for a 4-cell window with no stone, cotton candy or bomb, and if stones leave no such window anywhere the stones crumble into plain candies so the player always has a move.

Barrel Roll refuses a roll that would push a stone off the board edge, Scatter never picks a stone, and a seed-hatch blast is one hit on a stone.

Decisions made here: stones are saved with the mid-round save (`sn` hit points left, `sm` starting hit points per cell, old saves load clean). Nothing spawns stones in play yet (producer jokers and bosses are separate tickets in epic #115); `Board.spawn_stone(cell, hp)` is the hook, and three scenarios (`stone_cracks_and_falls`, `stone_breaks`, `stone_ignores_far_match`) plus a `stones` / `expect_stones` / `expect_stone_count` scenario vocabulary exercise it.

### Files touched
`scripts/Tile.gd`, `scripts/Board.gd`, `scripts/BoardMatcher.gd`, `scripts/BoardConsumables.gd`, `CLAUDE.md`, `scripts/Scenarios.gd`, `tools/scenario_suite.gd`, `tests/suite.gd`

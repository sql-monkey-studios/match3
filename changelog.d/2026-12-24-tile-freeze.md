## [Claude Hive: tommykneeland] Dec 24, 2026 — Tile Freeze: hold a candy in place for three swaps (#156)

- New consumable **Tile Freeze** (uncommon, 30 gold): arm it, then click a candy. It stays in its cell for your next 3 swaps: it can't be swapped (click, drag, Swap Anywhere, Spark Touch), doesn't fall in any gravity direction, and Barrel Roll and shuffles leave it alone. Other candies fall past it. It still matches and can be popped, which ends the freeze. An ice pane shows the swaps left.
- Any candy can be frozen (super, wildcard, glass, shiny, charged). A stone, cotton candy, bomb, Blackout candy or already frozen candy ignores the click, and the item stays armed. A candy that becomes a stone, bomb or cotton candy loses the freeze.
- A swap an item refunds still counts toward the 3; a reverted swap and an item use don't. The freeze is saved mid-round (`"fz"` per cell; no `SAVE_VERSION` bump). If freezing takes away the last move, the board shuffles; if no shuffle or seed can fix a board, every freeze thaws.
- A second press now puts an armed Barrel Roll away, unspent: frozen candies can leave it nowhere to go.
- Gravity is now one rule for all four directions (`Board._apply_gravity` over `_gravity_lines`).
- Tests: `_test_tile_freeze`, the `tile_freeze` check in `tools/scenario_suite.gd`, scenario `tile_freeze_falls_around` (scenario keys `frozen`, `expect_frozen`). Screenshot: `test-results/156/`.

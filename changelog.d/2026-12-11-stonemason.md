## [Tommy] 2026-12-11 — Stonemason joker: refilled candies may arrive as stones (#117)

- New joker **Stonemason** (passive, uncommon, 60g; name, chance and cap are placeholders to tune after playtest): each candy that falls onto the board after a match has a 10% chance per copy to arrive as a stone, while fewer than 4 stones are on the board. One joker, random toughness weighted to weak stones (owner decision on #117): 60% take 1 hit, 30% take 2, 10% take 3.
- A stone skips the candy-only refill rolls (Shiny, Charger, Gardener). Round stat `stones_spawned`.
- `RunData.stonemason_chance(copies)` / `stonemason_hp(roll)` with the `@balance` knobs `STONEMASON_*`; `Board._stonemason_roll` runs in `_refill`. Test hooks `board_state` `stone_chance` and `stone_hp`. Scenario `stonemason_refill`; unit tests in `_test_stonemason`.

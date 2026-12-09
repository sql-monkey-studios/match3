## [Austin] 2026-12-09 — Jelly Farmer joker (#127, #128)

- **Jelly Farmer** (uncommon, 65g): each match group has a 25% chance to lay 1 jelly layer under every cell of the match (max 3 per cell, laid after that wave's own peel, so a layer never peels in the wave that laid it). Each extra copy rolls again. Every jelly layer a wave peels pays +25 base points (copies scale it). #128 (the peel payoff) is folded into this ticket.
- Layers the Jelly boss put down are tracked per cell (`Board.jelly_boss_grid`, saved as the optional `jelly_boss` array, no save version bump), sit at the bottom of a cell's stack so they peel last, pay +10 (`RunData.JELLY_FARMER_BOSS_PAY`) and draw with a purple-shifted tint.
- Laid jelly only adds progress toward the Jelly target; it never raises the target. The joker still lays on the Jelly boss round (Austin accepted that makes the boss easier).
- Tests: `_test_jelly_farmer` (878 passing). Scenario `jelly_farmer_peel` (21/21 passing). Plan: `docs/plans/127-jelly-farmer.md`.

## [Austin] 2026-12-13 — Blast fires far less often on cascades (#314)

- The Blast upgrade keeps its full chance (20% with one copy, +10% per extra, cap 90%) for the match the player's swap makes, but every later cascade wave rolls only a quarter of it (`Upgrades.BLAST_CASCADE_FACTOR`, 5% with one copy). Chain lightning that pops cells and sets off further waves feeds the same lower roll, which stops a lightning build from chaining blasts. Lightning's own chance is unchanged.
- The Blast description in the shop says cascades roll a quarter as often. The `upgrade_chance` test hook still forces one flat chance for every wave.
- New `Upgrades.blast_cascade_chance()` and four checks in the upgrades test.

## [Tommy's agent] Dec 9, 2026 — Seed layer: cells that hatch after nearby matches (#111)

A seed is a cell layer like jelly: it stays locked in its cell, candies fall through and sit on top, and it can't be swapped or matched. Each wave that clears the candy on the seed's cell or on an orthogonally adjacent cell waters it once (one per wave, not per tile; swaps and cascades alike; bolt-only cells don't count, like jelly). Consumable pops water it once per use. Seeds are never destroyed by blasts. Timers: common 6, uncommon 10, rare 15. The reward is rolled at hatch from the rarity's pool: common = gold or a 3x3 explosion; uncommon = a consumable, a super candy or a 5x5 explosion; rare = a super candy, a rare item or a joker. A joker hatch with every joker slot full pays the joker's shop price in gold instead (owner decision on #111). A hatched super promotes a random plain candy to a super carrying an owned shape joker's effects, or to a plain wildcard when there is none.

Decisions made here: a hatch explosion clears candies but does not score and does not count for Big Pop or Collect Color. Seeds are saved with the mid-round save (`seeds` key, old saves load clean). `RunData.SEEDS_PER_ROUND` is 0, so no seeds spawn in play yet: where seeds come from (ante gate, win condition, shop) is still open. A seed on a jelly cell works: the two layers are independent.

### Files touched
`scripts/SeedData.gd` (new), `scripts/SeedLayer.gd` (new), `scripts/Board.gd`, `scripts/RunData.gd`, `scripts/Main.gd`, `tests/suite.gd`

---

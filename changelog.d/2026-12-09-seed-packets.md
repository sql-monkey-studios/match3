## [Tommy] Dec 9, 2026 — Seed Packet consumables (#112)

Three single-use, click-armed consumables: Seed Packet (common), (uncommon) and (rare). Press the packet in the HUD, then click a board cell: it plants a seed of that rarity there (via `Board.place_seed`, #111). Only a cell with no seed and no jelly takes one; any other click is ignored, so the packet stays armed and unspent. The packet shows its rarity, not what the seed will hatch. Shop prices: 12 / 30 / 65 gold; shop frequency follows the item rarity (common 100, uncommon 30, rare 10).

Decisions made here: planting is a plain placement, so it costs no swap and triggers no cascade. A seed hatch from the uncommon pool can itself pay out a Seed Packet (it draws any consumable). No gameplay scenario: scenarios drive one swap, and these are armed clicks, so coverage is in `tests/suite.gd` (`_test_seed_packets`).

### Files touched
`scripts/Items.gd`, `scripts/BoardConsumables.gd`, `scripts/Board.gd`, `scripts/Main.gd`, `scenes/Main.tscn`, `tests/suite.gd`, `README.md`, `CLAUDE.md`

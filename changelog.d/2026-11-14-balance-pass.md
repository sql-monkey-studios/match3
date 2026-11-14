## [Austin] Nov 14, 2026 — Balance pass: joker multipliers, redundancy fixes (#83)

Five commits on one branch (alt win-condition target table is out of scope, stats-first in #99).

**Rounding + Cascade Boost.** Modest Goals and the repeat-pick factor use `roundi` instead of truncation (picks 0 still floors, so Rainbow ante 2 stays 4). Cascade Boost is now a flat +0.5x on every cascade wave (depth >= 1), additive with Cascade Bonus and usable without it (`RunData.cascade_flat_bonus`, replaces `effective_cascade_bonus_stacks`). Combo Seed / Multiplier Surge text now says "Cascade Bonus or Cascade Boost".

**Flat chips to multipliers.** Score Nuke (+1.0), Dual Match (+1.5, keeps the +1 swap), Lone Wolf (once per wave, 0.5 - 0.1 per other joker) and Color Hoarder (+0.35 per group) feed one additive `wave.mult_bonus` bucket capped at +3.0 (`BoardScorer.JOKER_MULT_BONUS_CAP`, `lone_wolf_bonus`). Early-game nerf to Dual Match / Score Nuke is intended.

**Match Mulligan merged into Sticky Candy.** Item, button and `mulligan_armed` removed. Save format is v4: old `match_mulligan` consumables become `sticky_candy`, an armed Mulligan arms Sticky Candy.

**Buffer.** Requires Reckless: the first matchless swap per round (per copy) is committed for 0 swaps instead of reverting.

**Gravity Flip.** Rotates gravity one step after every wave of the cascade (down, right, up, left). Consumable cascades and Gravity Wedge do not spin.

### Files touched
`scripts/Board.gd`, `scripts/BoardScorer.gd`, `scripts/RunData.gd`, `scripts/Items.gd`, `scripts/Jokers.gd`, `scripts/Vouchers.gd`, `scripts/Main.gd`, `scenes/Main.tscn`, `tests/suite.gd`, `CLAUDE.md`, `README.md`

---

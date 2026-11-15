## [Austin] Nov 14, 2026 — Free boss preview + Crystal Ball reroll (#93)

Every player now sees the ante's boss for free: a "Boss this ante: <name> - <rule>" banner in every Shop before the boss round (hidden in the post-boss shop), and the existing RoundIntro boss line. Name and rule text come from the Bosses catalog.

Crystal Ball voucher is replaced: it used to also reveal the NEXT ante's boss (`next_ante_boss_id`, shown with a crystal-ball line on RoundIntro). That info-only effect is removed (the field is gone; old saves carrying it load fine, the key is ignored). It now lets you reroll the ante boss once per run via a "Reroll boss" button in the Shop (only while the voucher is owned, the reroll is unused, and the ante's boss round has not started). The new boss is always different, from the same pool `_roll_boss()` uses (endless-only bosses excluded through ante 8). Only `ante_boss_id` changes; forced-Score (Blackout / Multi-Debuff / Tight Deadline), Minefield target, Jelly layers, Drought threshold and Gravity Shift are all derived from it at boss-round start. New saved flag `RunData.boss_rerolled_this_run` (default false, cleared in `start_new_run`, no save version bump), so Restart Round and Continue cannot grant a second reroll.

### Files touched
`scripts/RunData.gd`, `scripts/Shop.gd`, `scripts/RoundIntro.gd`, `scripts/Vouchers.gd`, `tests/suite.gd`, `CLAUDE.md`

---

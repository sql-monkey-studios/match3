## [Austin] Nov 14, 2026 — Content fixes: cut 5 consumables, Mult Lock floor, Wax/Apprentice, Polish (#82)

Four commits on one branch.

**A. Removals.** Bomb Diffuser, Antidote, Blackout Buster, Jelly Solvent and Cotton Spinner are gone (catalog, Board functions and signals, Main buttons and Main.tscn nodes). Save format bumped to v3: `_migrate_save` refunds any of them in an old save at their old shop price (30/35/30/50/22g). Lucky Spawn stays in the voucher catalog (old saves, Board checks) but `Vouchers.NOT_OFFERED` keeps it out of the shop pool; an unpurchased Lucky Spawn offer in an old save is re-rolled. Layered Jelly boss is about a third harder without Jelly Solvent (not compensated).

**B. Mult Lock.** The joker now locks `BoardScorer.mult_lock_value` (at least x1.5, +0.25 per cascade depth, never below the live multiplier) instead of possibly locking x1.0, and the lock is a floor: later waves score at `max(lock, live)`, so deeper cascades with Cascade Bonus can still beat it.

**C. Wax / Apprentice.** Streak, Grizzled, Risk Taker and Dual Match moved into the per-wave dispatch so Joker Wax and Apprentice really replay them (Risk Taker a Wax of one copy reads x2.0; Grizzled compounds below its x2 cap). Color Hoarder no longer double-counts when another joker is replayed (tracking runs once per group), Connoisseur now works with no on-match joker owned, and Apprentice only spends its use on the first match where an on-match joker really fires. Side effect: consumable and blackout mini-waves no longer get the Risk Taker multiplier.

**D. Joker Polish.** Polish now does something real for the footprint jokers: Row/Column Clearer clear the adjacent line, Full Cross adds the adjacent row and column, Area Bomb adds its 4 outer arm cells, Demolisher grows to a 37-cell 7x7-minus-corners blast, Color Sweep sweeps 7x7, Color Bomb also takes one random other color, Void removes 2 colors, Gravity Flip carries to the next swap, Buffer gets a second use (and a second owned Buffer copy now works). Freeze Frame is excluded. New `scripts/EffectShapes.gd` (pure geometry), `Jokers.POLISH_TEXT` shown in the Polished hint and the picker tooltip. Void ties between equally rare colors are now broken by color index.

### Files touched
`scripts/Items.gd`, `scripts/Board.gd`, `scripts/Main.gd`, `scenes/Main.tscn`, `scripts/RunData.gd`, `scripts/Vouchers.gd`, `tests/suite.gd`, `scripts/BoardScorer.gd`, `scripts/Jokers.gd`, `scripts/JokerPicker.gd`, `scripts/EffectShapes.gd` (new), `CLAUDE.md`, `README.md`

---

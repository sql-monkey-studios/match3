## [Tommy] 2026-12-11 — Orchard Keeper joker: gold for every seed hatched (#114)

- New joker **Orchard Keeper** (passive, uncommon, 70g): every seed that hatches while you own it adds 1 to a run-long count (saved). Each round win pays 3 gold per hatched seed, times the copies you own, then Greed Token applies. The round summary shows "+N gold (Orchard Keeper, M hatched)". No cap (owner decision on #114; the wider gold economy is #190).
- `RunData.orchard_hatches` (counted in `Board._water_seeds`, reset in `start_new_run`) and `RunData.orchard_keeper_pay(hatched, copies)`; `ORCHARD_KEEPER_GOLD_PER_HATCH` is the `@balance` knob.
- No scenario: seed hatch gold is random and the scenario runner cannot check a run-long counter, so the counter and pay are covered in `tests/suite.gd` (`_test_orchard_keeper`).

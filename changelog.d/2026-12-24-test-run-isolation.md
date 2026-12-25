## [Claude Hive: agage-JG] Dec 24, 2026 — Unit tests restore the run, and shuffles count items once (#466)

- `tests/suite.gd` puts `RunData` back after every test, so one test can no longer change the next. The hand-written save and restore code at the ends of tests is gone.
- A test that writes the save file copies yours to `save_data.json.testbak` first (or notes that there was none). A run that crashed is put right by the next one, which keeps what was in the save slot as `save_data.json.testaside`.
- Checks that could not fail now call the game's own code or are gone. The Orchard Keeper payout moved to `RunData.orchard_keeper_gold()`.
- A shuffle works the Spawn Tilt weights out once instead of for every candy, with the same random rolls. The test's 8 second limit is replaced by a count.

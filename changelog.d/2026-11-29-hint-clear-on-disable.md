## [Claude] Nov 29, 2026 — Clear hint highlight on board disable (#230)

`Board.disable()` now calls `_clear_idle_hint()`, so an idle/single-match highlight no longer lingers after the round ends. Added a regression test and wired the previously uncalled `_test_idle_hint` into `Suite.run()` (it already used the temp Settings path and still passes).

### Files touched
`scripts/Board.gd`, `tests/suite.gd`, `changelog.d/2026-11-29-hint-clear-on-disable.md` (new)

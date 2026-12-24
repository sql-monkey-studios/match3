## [Austin] Dec 24, 2026 — Arming another item keeps your Wildcard placements (#459)

- Fixed: pressing another item between two Wildcard Candy placements lost the ones left, though the candy was already paid for. They now come back by themselves once the other item is used or put away, and the Wildcard button ("Place 2 candies") goes back to them at any time.
- Fixed: a candy picked for Swap Anywhere stayed enlarged when another item was pressed or the round ended. Re-shuffle and Chromatic Bomb also let go of a picked candy now.
- Every item is put away through one helper, `Board._disarm()`.
- Tests: `_test_arm_another_item`, and `busy_presses` in the scenario runner presses the real buttons.

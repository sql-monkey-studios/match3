## [Austin] Dec 24, 2026 — Presses during falling candies are safe (#415)

- Fixed: Sticky Candy and Gravity Wedge could be pressed while candies were still moving, which saved a half-finished board. They now wait until the board is still.
- Fixed: Score Burst still works mid-swap, but its save now waits for the next one instead of storing a half-finished board.
- Fixed: a swap that was still playing when the round ended opened the board again behind the result. The board now stays closed.
- The menu buttons ("Save & Quit to Menu", "Debug Menu") still work on the result screen.
- Test: `busy_presses` in the scenario runner.

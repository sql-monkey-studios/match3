## [Tommy] Dec 24, 2026 — Rainbow challenge shows which colors are left (#395)

- The Rainbow challenge row no longer shows one total such as "7 / 30". It names the per-color target once ("Silver 4 each:") and shows a candy icon and count for each color still short; finished colors drop off, and it says when all 6 are done.
- Fixed: when a boss round asks for all six colors, the goal row printed "[nobr]" tags around each color. It now shows only the icons and counts.
- Tests: `_test_challenges`; `challenge_row` in `tools/scenario_suite.gd` (the row stays on one line for every tier).

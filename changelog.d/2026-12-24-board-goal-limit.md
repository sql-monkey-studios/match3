## [Austin] Dec 24, 2026 — Cotton candy and jelly goals have a hard limit (#419)

- Cotton candy goals stop at 32 and jelly goals at 40 squares, so a board always has a swap left and a goal that can be finished. Only deep endless runs are affected (jelly from ante 16, cotton candy from ante 26).
- The case in the ticket, picking the same challenge again and again, was already gone: #342 removed the repeat-pick rise.
- Tests: `_test_challenge_targets` (300 rounds of targets, 100 boards at ante 100).

## [Austin] Dec 22, 2026 — Test runners fail on script errors (#384)

- The scenario runner reported "29 passed, 0 failed" while the game's scripts did not load. Now a script error during a check fails that check and names the file and line, and the run exits 1.
- The unit tests fail on any script error too, and a scenario that hangs stops the run after 2 minutes.

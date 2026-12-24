## [Austin] Dec 24, 2026 — Minefield blasts no longer leave a finished match (#408)

- Fixed: after a Minefield bomb exploded, the falling candies could land as three in a row that just sat there, and the next swap was accepted even if it made no match. The game now recolors a candy in such a match once all blasts are over. Blasts still score nothing.
- Super candies, wildcards, bombs, stones, glass, charged candies and seeds are kept.
- Tests: `_test_blast_no_ready_match`, scenario `minefield_blast_no_ready_match`; the scenario runner now fails any scenario that settles with a finished match on the board.

## [Austin] Dec 24, 2026 — A defused bomb leaves a clean board (#458, #454)

- Fixed: in Minefield, pushing a bomb into the defuse zone without a match could leave three in a row sitting on the board, and the next swap anywhere then counted as a match. It could also leave no valid move. The board is now cleaned up the way it is after a bomb blast.
- New check `defuse_settles`: 111 such defuses on a real Minefield round. Before the fix, 19 left a finished match and 54 left no valid move; now none do.
- Fixed: two new bombs could land on the last possible move and leave you stuck. The board is now shuffled, as for any other board without a move. New check `bomb_spawn_moves`: 12 of 80 spawns on a one-move board got stuck before, none do now.

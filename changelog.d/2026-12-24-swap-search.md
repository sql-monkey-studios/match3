## [Austin] Dec 24, 2026 — The no-moves check sees every move, and hints are faster (#461)

- The check that shuffles a stuck board missed some real moves: swapping a bomb or a Blackout candy out of the way, and some moves next to a wildcard. It no longer shuffles a board that still has one of those moves.
- The hints see the same moves, so the "only move left" highlight no longer shows up when there is another one.
- Looking for a hint takes about 9 ms instead of 64 ms on this PC, and a click on an unchanged board no longer starts a new search.

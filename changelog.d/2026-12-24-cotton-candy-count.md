## [Austin] Dec 24, 2026 — Every cotton candy that leaves the board counts (#456)

- Cherry Pick, Barrel Roll pushing one off the edge and a seed explosion now count the cotton candy they remove toward the goal. Before, it was lost, which could make the Spreading Cotton Candy boss unwinnable.
- Counting is in one place, `Board._credit_cotton`. Check: `cotton_routes` in `tools/scenario_suite.gd`.
- The Spreading Cotton Candy boss no longer adds a candy (and raises the goal) after a seed explosion has taken the last one.

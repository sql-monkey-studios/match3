## [Claude Hive: tkneeland] Dec 21, 2026 — Glassblower joker: refilled candies may arrive wrapped in glass (#123)

- New joker **Glassblower** (passive, uncommon, 65g; the name is a placeholder): each candy that falls onto the board after a match has about a 1 in 12 chance per copy to arrive wrapped in glass (owner decision on #123). Glass scores x2 and shatters when it pops.
- Round stat `glass_spawned`. `RunData.glassblower_chance(copies)` with the `@balance` knob `GLASSBLOWER_CHANCE_PER_COPY`; `Board._glassblower_roll` runs in `_refill`. Test hook `board_state` `glass_chance`. Scenario `glassblower_refill`; unit tests in `_test_glassblower`.

## [Austin] 2026-12-09 — Row and column jokers (#131)

- **Ground Floor** (common, 40g): each matched candy on the bottom line adds +15 base points, per copy.
- **Plumb Line** (uncommon, 65g): when your swap's own match has a run of 3+ along the fall direction through the middle of the board, restores 1 swap, once per swap, per copy.
- **The lines follow gravity.** The bottom line is the edge candies fall toward in the wave being scored (row 7, row 0, column 0 or column 7); Plumb Line's lane is columns 3-4 when gravity is up or down and rows 3-4 when it is sideways. The owned lines get a faint tint on the board (`LineMarkOverlay`), which redraws when Gravity Shift rolls a new direction.
- The Board stamps each wave with its `gravity_direction` so the on-match helpers read the right one; helpers default to `"down"`.
- No top/bottom-half joker (it would want a wave-mult payoff, parked on #190).
- Tests: `_test_row_column_jokers` (917 passing). Scenarios `ground_floor_row`, `plumb_line_swap` (23/23 passing). Plan: `docs/plans/131-row-column-jokers.md`.

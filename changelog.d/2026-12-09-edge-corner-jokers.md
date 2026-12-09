## [Austin] 2026-12-09 — Edge Case and Corner Pocket jokers (#130)

- Two geography jokers, the first of the #129 epic. **Edge Case** (common, 40g): each matched candy on the outer edge adds +10 base points, a corner candy +30. **Corner Pocket** (uncommon, 65g): when your swap's own match reaches a corner, you get the swap back (once per swap, cascades don't count).
- Shared geometry `EffectShapes.is_edge_cell` / `is_corner_cell`, scorer helper `BoardScorer.edge_points`, round stats `edge_points` / `corner_refunds`.
- Mirror, Joker Polish and a second copy double both. Apprentice and Relay only replay them when they would pay.
- Tests: `_test_edge_corner_jokers` (852 passing). Scenarios `edge_case_row`, `corner_pocket_swap` (20/20 passing).

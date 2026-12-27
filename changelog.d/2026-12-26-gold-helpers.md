## [Austin] Dec 26, 2026 — Board code: gold, interest and swap-count helpers (#472, part 2)

A refactor with no change in play.

- Gold: the six super and on-match payouts go through `RunData.add_trigger_gold`; round-end interest and Interest Spike share `RunData.interest_for`.
- Portfolio's sell total is `RunData.portfolio_sell_total`.
- Risk Taker and Last Stand read swaps left after this swap from `Board._swaps_left_after_swap`.

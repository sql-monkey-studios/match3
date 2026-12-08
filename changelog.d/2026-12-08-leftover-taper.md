## [Austin] Dec 8, 2026 — Leftover-swap pay tapers (#258)

From the economy grill (round 6): unused swaps at round end now pay 10g each for the first 5 and 1g for each one after (was a flat 10g, so a clean round could pay 100g+ and joker slots filled by ante 2). Generous Pension still adds +2 per swap (12g, then 3g); Greed Token still multiplies the total. A clean round with 10 swaps left pays 55g instead of 100g. `RunData.leftover_swap_gold(swaps)` replaces `effective_leftover_swap_gold`, and the dead `Main.GOLD_PER_LEFTOVER_MOVE` is gone.

Self-playtest tooling (Austin: "aren't you able to test it yourself?"): a scenario can set a round `target` so it plays to round end, and `expect` can check `gold_gain`; the new `leftover_taper` scenario checks the 64g payout headless. `--playtest scenario=<name> autoplay=1 shot=<png>` makes the swap itself, screenshots the result and quits, so changes can be checked by eye without a human playtest.

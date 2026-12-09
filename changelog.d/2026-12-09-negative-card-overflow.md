## [Austin] 2026-12-09 — Negative joker shop cards fit again (#288)

- A Negative joker's shop card (for example Stonks) overflowed: a scrollbar sat over the price and the last line was cut off. The Negative line is now "Negative: uses no joker slot." on one line after the description, and `Shop._fit_desc` gained two smaller font steps (11, 10) for the longest texts.
- The NEGATIVE tag and the rarity now share one line ("NEGATIVE · Common"), so the card title no longer clips the rarity behind a scrollbar.
- Before/after screenshots in `test-results/288/`.

## [Austin] Dec 24, 2026 — Magnet fires once per swap (#451)

- Magnet now turns one candy into the board's most common color when your swap makes a match, once per copy. It no longer fires on cascades or once for every match group, which let its own recolors keep a chain going. Decided on the site.
- Its text says so: "When your swap makes a match, one candy of another color turns into the board's most common color. Each copy does this; cascades do not set it off."
- Measured with the #407 player on the same 90 boards (score against no joker): one Magnet goes from +53% to +16% early in a run and from +108% to +32% later with two Cascade Bonus; two copies from about 5 times to 1.4 times, and from 13 times to 1.6 times. Tables in `test-results/451/`.
- Price, rarity and saves are unchanged. New scenario `magnet_once_per_swap`.
- Synergies checked: Mirror and Joker Polish add one recolor per swap each; Joker Wax, Apprentice and Relay repeat it on the swap's own match only; Paint's follow-up cascade does not set it off.

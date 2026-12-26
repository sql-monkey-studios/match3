## [Sam] Dec 23, 2026 — A coin icon for gold amounts (#392)

- Gold amounts and prices now show as a number with a small gold coin ("+45" and a coin, not "+45 gold" or "45g"): the gold counters, shop prices, sell and reroll buttons, round results, challenge rewards, seed rewards and the joker, item, voucher and boss descriptions. Names keep the word ("Gold challenge", "Gold Drain").
- For developers: write amounts with `CoinGlyph.amount(n)`. The coin is a one-glyph colour font that the theme fonts fall back to (`tools/gen_coin_font.gd` draws it).

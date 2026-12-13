## [Austin] 2026-12-13 — Longer matches proc Blast and Lightning more often (#325)

- The Blast and Lightning upgrades roll a better chance on a longer match: a match of 4 rolls at least 50%, a match of 5 or more always fires. A 3-match keeps the normal chance, and owned copies still lift every size (the better of the two applies).
- Blast's cascade-wave damper (a quarter of the chance, #314) still applies on top, so a 5-match on a cascade wave blasts 25% of the time.
- New `Upgrades.chance_for_match(copies, size)`; the shop text for both upgrades mentions the new floors. The base 3-match chance is unchanged (lowering it is a separate balance call).

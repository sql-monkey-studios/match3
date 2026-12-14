## [Sam's agent] 2026-12-14 — Shop Items list: owned upgrades no longer show a hover tooltip (#344)

- The shop's Items list still shows owned upgrade lines ("Blast ×2") but without the `[hint=]` hover, since the upgrade cards already print the description and status. The in-round Items list in Main keeps the hover. `Upgrades.owned_lines(with_hint)`; test lines added in the upgrades block of `tests/suite.gd`.

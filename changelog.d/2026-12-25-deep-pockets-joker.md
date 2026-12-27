## [Claude Hive: sam-mule-schantz] Dec 25, 2026 — Deep Pockets joker: base points that scale with your gold (#148)

- New rare on-match joker, **Deep Pockets** (100 gold): every match group earns base points equal to 1.5x the square root of your current gold, rounded down, per copy (100 gold: +15, 225 gold: +22, 400 gold: +30). The square root keeps a hoard useful without letting it snowball. It adds no gold itself, so it cannot fund itself; with Penny, Penny pays first and the gold it just earned already counts. Mirror and Joker Polish double it like other per-copy jokers.
- New round stat `pocket_points`, a unit test block (`_test_deep_pockets`) and a scenario (`deep_pockets_match`).

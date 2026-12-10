## [Austin] 2026-12-10 — Charger joker: refills arrive charged (#186)

- New joker **Charger** (passive, uncommon, 65g; placeholder name): every candy that falls in on a refill has an 8% chance per copy to be charged, so it fires chain lightning when it pops. Mirror, Joker Polish and a second copy each add their own 8% roll.
- `Lightning.charge_chance(copies, rate_bonus)` holds the formula; `rate_bonus` is the hook for the #189 charge-rate upgrade. Round stat `charged_spawned`.
- First piece of the lightning build after the 2026-12-10 grill (#184): the chain, fork and charge-rate boosters (#187-#189) are joker-gated upgrades that come next.
- README content stats recounted (they had drifted: 61 jokers).
- Tests 997 passing; scenarios 27/27 (new `charger_refill`); screenshot `test-results/186/charger_refill.png`.

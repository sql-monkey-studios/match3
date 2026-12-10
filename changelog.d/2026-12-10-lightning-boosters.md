## [Austin] 2026-12-10 — Forked Bolt and Overcharge lightning upgrades (#188, #189)

- **Forked Bolt** (shop upgrade, placeholder name): every charged pop fires 1 more bolt per copy (1 to start, up to 5 at 4 copies). Offered while you own Charger or the Lightning upgrade; leaves the row at the limit. Also boosts the Lightning upgrade's bolts.
- **Overcharge** (shop upgrade, placeholder name, Charger only): +3% charge chance per copy on refills, and each copy charges 1 random candy when a round starts (up to 10 copies). Does nothing while you have no Charger.
- Owned-but-gated upgrades now name the right joker in their "needs ..." note (it always said Hot Cells).
- Scenario harness: new `round_start: true` key re-runs round-start effects after the scenario board is laid out.
- Tests 1043 passing; scenarios 30/30 (new `lightning_fork`, `charge_rate_start`); screenshots in `test-results/188/` and `test-results/189/`.

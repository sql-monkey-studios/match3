## [Austin] 2026-12-11 — Chance upgrades fire 20% + 10% per copy (#302)

- Blast and Lightning (the chance upgrades) now fire **20% of the time at one copy, +10% per extra copy, capped at 90%** (8 copies). Was 5% per copy (1 - 0.95^copies), which could go a whole early ante without firing. Austin's call on #302; grill Q59 is annotated.
- `Upgrades.CHANCE_BASE / CHANCE_PER_EXTRA_COPY / CHANCE_CAP`. The shop status line shows whole percents and says "(max)" at the cap.
- New Board test hook `upgrade_chance_override` (board_state `upgrade_chance`, never saved): the `blast_upgrade` / `lightning_upgrade` scenarios and the Lightning unit test force 100% instead of relying on 90 copies.
- Tests 1046 passing; scenarios 30/30.

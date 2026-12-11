## [Austin] 2026-12-11 — Chance upgrade polish and test hook (#302)

- The shop status line shows whole percents ("30%" not "30.0%") and says "(max)" once a chance upgrade reaches its 90% cap.
- New Board test hook `upgrade_chance_override` (board_state `upgrade_chance`, never saved): the `blast_upgrade` / `lightning_upgrade` scenarios and the Lightning unit test force 100% instead of relying on 90 copies or retry loops.

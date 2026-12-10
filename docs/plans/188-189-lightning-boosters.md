# Plan: #188 Fork and #189 Charge Rate upgrades

Status: **APPROVED** (Austin's lightning grill, 2026-12-10, on #184 / #188 / #189; TM calls marked). Red-team: not required (no save-format change: `upgrade_counts` and `is_charged` are already saved).
Contract: issues #188 and #189, "Decided (Austin, 2026-12-10)". Base: #300's branch `feat/issue-187-lightning-chain-length-upgrade` @ `b7f0675` (Long Bolt, #187), merged with `main` once #300 lands. Branch: `feat/issue-188-189-lightning-boosters`. One PR closes both.

Follows #187's pattern exactly: `KIND_LIGHTNING_BOOST`, `requires_any_joker` / `requires_any_upgrade` / `max_copies`, `gate_met` / `at_max` / `offerable`, `_lightning_status`. Price: the standard `Upgrades.cost(owned)`.

## #188 Fork (placeholder name "Forked Bolt")
- `UPGRADE_FORK` catalog entry: kind `KIND_LIGHTNING_BOOST`, `requires_any_joker: [CHARGER_JOKER]`, `requires_any_upgrade: [UPGRADE_LIGHTNING]`, `max_copies: FORK_MAX_COPIES (4)`. Description: "Chain lightning: every charged pop fires 1 more bolt per copy (1 bolt to start, up to 5)."
- `Upgrades.fork_bolts(copies)` = `Lightning.BASE_FORKS + clampi(copies, 0, FORK_MAX_COPIES)`; `Lightning.fork_count()` returns `Upgrades.fork_bolts(RunData.upgrade_count(UPGRADE_FORK))`. It applies to every bolt origin, Lightning-upgrade origins included (same as Long Bolt). The 24-pop cap still bounds a swap.
- `_lightning_status` gets a line for it in the Long Bolt style ("Owned: n · N bolts per pop (next: M)" or "at max").

## #189 Charge Rate (placeholder name "Overcharge")
- `UPGRADE_CHARGE_RATE` catalog entry: kind `KIND_LIGHTNING_BOOST`, **`requires_joker: CHARGER_JOKER`** (Charger only), `max_copies: CHARGE_RATE_MAX_COPIES (10)`. Description: "Charger: refills are 3% more likely per copy to arrive charged, and each copy charges 1 random candy when a round starts."
- `Upgrades.charge_rate_bonus(copies)` = `CHARGE_RATE_PER_COPY (0.03) * clampi(copies, 0, CHARGE_RATE_MAX_COPIES)`.
- `Board._roll_charge`: when Charger copies > 0, chance = `Lightning.charge_chance(copies, Upgrades.charge_rate_bonus(n))`. **TM call:** with no Charger owned the bonus does nothing (it "needs the charging joker"), so a sold Charger leaves the upgrade idle, like Hot Cells' upgrades.
- **Round start:** `Board.charge_round_start()`; Main calls it on the fresh-round path next to `board.start_hot_cells()` (never on a mid-round reload, since `is_charged` is already saved). If Charger is owned, it charges `min(copies, CHARGE_RATE_MAX_COPIES)` distinct random plain candies: not super, wildcard, bomb, cotton candy, stone, or already charged. Pure helper `_round_start_charge_cells(n) -> Array` picks the cells, so it can be unit-tested. Round stat `charged_start`.
- `_lightning_status` line: "Owned: n · +X% charge chance, n charged at start (next: ...)".
- **Fix in passing:** `Upgrades._needs_note` hard-codes "needs the Hot Cells joker" for any `requires_joker`. Make it name the actual joker (`Jokers.by_id(req).name`), so Charge Rate reads "needs the Charger joker".

## Files
`scripts/Upgrades.gd`, `scripts/Lightning.gd`, `scripts/Board.gd`, `scripts/Main.gd` (one call), `scripts/RunData.gd` (`charged_start` stat key), `scripts/Scenarios.gd`, `tests/suite.gd`. Docs via `/wrapup`.

## Acceptance criteria
| # | Criterion | Check |
|---|---|---|
| A1 | Both upgrades are in the catalog with the gates and limits above; ASCII text | headless test |
| A2 | `fork_bolts(0..4,5)` = 1..5, 5; `fork_count()` follows `upgrade_count` | headless test |
| A3 | Fork is offerable with Charger or the Lightning upgrade, not without either, and not at 4 copies | headless test (`offerable`) |
| A4 | Charge Rate is offerable only with Charger, not at 10; `charge_rate_bonus` math; `_roll_charge` adds the bonus only when Charger is owned | headless test |
| A5 | Round start charges n distinct plain candies (n = copies, capped at 10), skips specials, does nothing without Charger | Board unit test on `_round_start_charge_cells` / `charge_round_start` |
| A6 | `_needs_note` names the right joker | headless test |
| A7 | In play: a charged candy with Fork copies fires several bolts; a round with Charge Rate starts with charged candies | scenarios `lightning_fork` (`upgrades` + `charged` cells, expect `lightning_min` above the base-fork result) and `charge_rate_start` (expect `charged_start_min`), plus windowed shots |
| A8 | No regressions | boot check, `tests/run.gd` 0 failed, `scenario_runner -- --all` all pass |

## Synergies
Long Bolt (#187): forks times hops, still under the 24-pop cap. Lightning upgrade (#262): forks apply to its origins too. Charger (#186): Charge Rate stacks on its per-copy chance. Mirror / Polish: double Charger's copies, not the upgrades (upgrades are not jokers).

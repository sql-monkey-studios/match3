# Plan: #127 Jelly Farmer (lays jelly under matches, pays for every layer peeled)

Status: **DRAFT 2026-12-09** (agage-JG hive pass). The Decided rules are Austin's `[GRILL]` comment of 2026-12-09 on #127; this plan restates none of them as open and only settles the four items that comment left "to settle in the plan" (section 2).
Contract: issue #127 plus the `[GRILL]` comment. #128 (the peel payoff) is merged into this ticket and is closed by the PR.
Base: `main` @ `7ae9f8e`. Branch: `feat/issue-127-jelly-farmer`. **Code waits until #130 (PR #290) merges**: both edit `scripts/Board.gd`, `scripts/Jokers.gd` and `scripts/RunData.gd`; rebase on main after it lands.

## 1. Intent

One joker, **Jelly Farmer** (`jelly_farmer`, uncommon, 65g, category `on_match`):

- **Lay:** per match group, a 25% roll lays 1 jelly layer under every cell of that group. Each extra copy adds one more roll per group. Laying happens after that wave's own peel. A cell holds at most 3 layers; a roll on a full cell does nothing.
- **Pay:** every layer peeled by a wave pays +25 base points in that wave (`wave.bonus_chips`). Copies scale it (x copies, like Oversize).
- **Boss layers pay less:** layers put down by the Jelly boss (`spawn_jelly_tiles` while `current_boss_id == BOSS_JELLY`) pay +10 each. Everything else (laid layers, the normal Jelly win condition's starting jelly) pays +25. The +10 is the grill's "proposed number"; it lives in one constant (`RunData.JELLY_FARMER_BOSS_PAY`).
- **Order:** laid layers sit on top, so they peel first; boss layers are the bottom of a cell's stack.
- **Boss round:** the joker still lays; peeling laid layers counts toward the boss target (accepted by Austin).
- **Win condition:** every peeled layer, laid or not, already emits `jelly_layer_destroyed` and counts toward progress. No change.

## 2. Answers this plan proposes for the items the grill left open

| # | Question | Proposed answer | Why |
|---|---|---|---|
| Q1 | Does a laid layer raise the Jelly target? | **No: it only adds progress.** `win_target(WIN_JELLY)` is unchanged | Matches Austin's "accepted that this makes the boss easier"; keeps the HUD target stable; a raising target would punish owning the joker |
| Q2 | Mid-round save of per-cell boss layers | `serialize` writes a second flat array `"jelly_boss"` (same column-major order as `"jelly"`); `deserialize` restores it; **missing key = all zeros**, clamped to `0..jelly` per cell. **No `SAVE_VERSION` bump.** Old saves load with no boss tinting and full pay, which is only a harmless over-pay for one reloaded round | Same pattern as `"jelly"` / shiny `"sh"`. Clamping guards a hand-edited or corrupt save |
| Q3 | Overlay | `JellyLayer` tints a cell by its **boss layers** with a purple-shifted tier colour when the bottom layer is boss-laid; the number badge still shows the total. Overlay is refreshed through the existing `_refresh_jelly_overlay()` after every lay, peel and deserialize | Austin: "slightly different tint" |
| Q4 | When are payoff layers counted, given scoring runs before the peel? | `_score_wave` receives the wave's score cells before `_damage_jelly_at` runs, so a pure helper `_peel_preview(cells) -> {"normal": n, "boss": b}` reads `jelly_grid` / `jelly_boss_grid` for the **layer cells** (`_layer_cells(score_cells, wave)`, which already excludes lightning-only cells) and the payoff is added to `wave.bonus_chips` before scoring. `_damage_jelly_at` then peels exactly those layers, so the paid layers and the peeled layers cannot diverge | One source of truth for which layers peel |

Design calls worth a glance (all in scope, decided here):

- **Void destroys** (`wave.void_destroys`) peel jelly but are not in `score_cells`; they peel without paying. Consumable direct pops (`_damage_jelly_for_consumable`) have no wave, so they peel without paying. Both are consistent with "scored with that wave".
- **Peel is per cell per wave** (existing rule): one layer per cell per wave, so the pay is +25 x (cells peeled), not per match.
- **Laying skips**: stone cells, and cells whose layer count is already 3. Laying under a seed cell is allowed (seeds and jelly are separate layers; the Seed Packet's "no jelly" click rule is unchanged).
- **Lay target cells** are the group's cells (the match), laid after the wave's peel so a freshly laid layer is never peeled by the same wave that laid it.
- **Rolls use `randf()`**, one per copy per group, in `_apply_on_match_per_group` order. Replay by Wax / Apprentice rolls again (it re-runs the group effect) which is the established behaviour; `_on_match_would_fire("jelly_farmer")` returns true when any group cell is below 3 layers.

## 3. Affected areas

| File | Change | Shared-file note |
|---|---|---|
| `scripts/Jokers.gd` | **Append** the `jelly_farmer` entry | hot file, append |
| `scripts/RunData.gd` | **Append** consts `JELLY_FARMER_LAY_CHANCE = 0.25`, `JELLY_FARMER_PEEL_PAY = 25`, `JELLY_FARMER_BOSS_PAY = 10`, `JELLY_MAX_LAYERS = 3`; `stats_new` key `"jelly_farmer_laid"` if the round-stats table needs one | hot file, append |
| `scripts/Board.gd` | `jelly_boss_grid` (parallel int grid, init next to `jelly_grid`); `spawn_jelly_tiles` records boss layers; `_damage_jelly_at` peels non-boss layers first and decrements `jelly_boss_grid` only when no regular layer is left; `_peel_preview`; payoff in `_apply_on_match_per_wave` / the pre-score step; lay step after the wave peel (`_farmer_lay`); `_on_match_would_fire` case; `serialize` / `deserialize` for `"jelly_boss"` | hot file, **edit** (this is why the ticket is conflict-risk) |
| `scripts/JellyLayer.gd` | boss-tint tier colours | not hot |
| `scripts/BoardScorer.gd` | pure payoff helper `jelly_farmer_pay(normal, boss, copies) -> int` so it is unit-testable | not hot |
| `docs/FEATURES.md` / `CHANGELOG` fragment in `changelog.d/` | joker entry | |
| `docs/grill-decisions.md` | append the settled answers above as Q64 | append |
| `tests/suite.gd`, `scripts/Scenarios.gd` | see section 5 | |

## 4. Build order (one Sonnet worker, Atlas implement)

1. RunData consts and Jokers entry. Joker count assertions in tests move by one.
2. `jelly_boss_grid` plumbing + serialize/deserialize + overlay (no joker yet) with tests.
3. `_damage_jelly_at` layer order and `_peel_preview`.
4. Payoff, lay step, `_on_match_would_fire`.
5. Scenario + playtest screenshots; boot check in a fresh clone; `bash tools/game/pf-bump-version.sh <PR>`.

## 5. Verification

Unit (`tests/suite.gd`, all must be able to fail):
- `jelly_farmer_pay`: 3 normal + 2 boss layers, 1 copy = 3x25 + 2x10 = 95; 2 copies = 190; zero layers = 0.
- `_damage_jelly_at` order: a cell with 3 layers of which 1 is boss: three peels pay normal, normal, then boss (boss layer last). A cell with 3 boss layers peels all as boss.
- Lay cap: a 3-layer cell stays at 3 after a forced-success roll; a 2-layer cell goes to 3.
- Save round trip: serialize then deserialize preserves `jelly_boss_grid`; a save without `"jelly_boss"` loads as zeros; a `"jelly_boss"` value larger than the cell's layers is clamped.
- Peel timing: a layer laid in wave N is not peeled by wave N (seed `randf` via a forced-roll hook or `lay_chance = 1.0` override).
- Win-condition: peeling a laid layer on a Jelly round raises `jelly_destroyed` by one and does **not** change `win_target`.
- Boss target stability: `Bosses.BOSS_JELLY` round with the joker; target unchanged after lays.
- Without the joker: scores and jelly peel counts are identical to main (regression guard; compare against a pinned value).

Scenario: a scripted jelly round where a forced-lay match lays jelly, a later match peels it, and the score gains exactly the expected +25; a Jelly-boss scenario with mixed layers pays +10 on the boss layer.
Playtest: screenshots of laid jelly, boss-tinted jelly, and the payoff score under `test-results/127/`.

## 6. Self red-team (touches saves/persistence)

`/atlas-plan` and `/atlas-red-team` are not callable from this headless pass, so this is a manual pass; the implementation PR is also reviewed by the TM.
- **Save compatibility:** the only new persisted field is optional and defaulted; old saves load; a newer save loaded by an older build ignores the unknown key. No migration, no version bump. Risk: low.
- **Desync of `jelly_boss_grid` from `jelly_grid`:** every writer of `jelly_grid` must keep `boss <= jelly`. Writers today: `spawn_jelly_tiles`, `_damage_jelly_at`, `deserialize`, tests. A single helper `_jelly_set(x, y, layers)` clamps the boss count; the new lay path uses it. Test: fuzz 200 random lay/peel steps and assert `boss <= jelly` and `jelly <= 3` always.
- **Double pay:** pay is computed from the preview and the peel happens once per wave; the consumable path never pays. Test above covers it.
- **Replay (Wax / Apprentice) over-pay:** payoff lives in the per-wave step, not the per-group step, so a replayed group does not re-pay peeled layers; only the lay roll repeats. Stated here so the implementer does not move it.
- **Cap blow-through:** lay respects `JELLY_MAX_LAYERS`; asserted by the fuzz test.
- **Stonks / sell-value style persistence:** none touched.

## 7. Not in scope

A second jelly joker, other bosses, jelly colours per joker, balance tuning of the 25% / +25 / +10 numbers (tuned after a playtest with round stats).

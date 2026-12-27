# Plan: #483 Seed build

Status: **APPROVED by Austin, 2026-12-26.**

Contract: GitHub issue #483, from grill round 7 (Q92 to Q95, Q102). Two answers from Austin on 2026-12-26 change it, and are written into the ticket:

- **A1 Two more boosters.** Keeping unhatched seeds for the next round, and starting a round with seeds, are each an upgrade of their own. That makes six boosters instead of four.
- **A2 Rich Soil** is 20% uncommon and 5% rare per copy, up from the ticket's 10% and 2%.

Red-team, 2026-12-26: one blocking finding (Skip Token mid-swap, step 3) and four smaller ones, all worked in below. The blocking one was confirmed in the code.

Base: `main` @ `74ac2a1`. Branch `feat/issue-483-seed-build`, worktree `.claude/worktrees/483/match3`. Anchors below are function names, not line numbers.
Sequencing: conflict-risk. #457, #459 and #470 are in flight on `Board.gd`, `Main.gd`, `RunData.gd`, `Upgrades.gd` and `Shop.gd`. Do not start step 1 until they have merged or been released; then merge `origin/main` and check the anchors again.

## 1. Intent

Stones are a burst: dig, drop, slam. Seeds should be the slow build: a garden tended over the whole run, where each hatch is worth more than the last. Sow or the Gardener joker opens it, six boosters grow it.

## 2. What the code and a simulation say

- Seeds live on the Board, which reloads every round, so every unhatched seed is lost.
- Throwaway simulation (8x8, 6 colors, 16 swaps, 120 rounds a row, no other jokers). "Aiming" takes the match that waters the most seeds; "random" ignores them. Expect some noise.

| Owned | Hatches a round, aiming | Rounds with none | Hatches a round, random |
|---|---|---|---|
| Sow | 1.1 | 31% | 0.4 |
| Sow + Rainfall | 1.2 | 31% | 0.5 |
| Sow + Bigger Garden | 1.3 | 26% | 0.4 |
| Sow + Rich Soil | 1.2 | 28% | 0.2 |
| Sow + Seedbed | 1.9 | 3% | 0.5 |
| Sow + Perennials | 2.1 | 10% | 1.5 |
| Sow + Perennials + Rich Soil | 2.4 | 7% | 1.3 |
| Sow + one of each | 3.1 | 3% | 2.0 |
| Sow x2, Rainfall x3, two of the rest | 4.8 | 0% | 3.0 |
| the same + Gardener | 6.2 | 0% | 3.6 |

- Perennials is the one that carries the build. Without it Rich Soil mostly slows hatching, because rarer seeds need 10 and 15 waterings: two copies and no Perennials drop from 1.1 to 0.8 hatches a round.

## 3. The upgrades

Names are placeholders. Gate for all six: `requires_any_upgrade: ["sow"]`, `requires_any_joker: ["gardener"]`. Numbers not in the ticket or in A1 / A2 are `@balance` starting values.

| Name, id | Effect | Price | Limit |
|---|---|---|---|
| Harvest, `harvest` | every hatch scores 50 points, +10 for each earlier hatch this run, times the copies | 45 | none |
| Rich Soil, `rich_soil` | a planted seed is uncommon 20% and rare 5% of the time, per copy | 45 | 4 |
| Rainfall, `rainfall` | seeds need 1 less watering per copy, never fewer than 2 | 45 | 4 |
| Bigger Garden, `bigger_garden` | 1 more seed fits on the board per copy, on top of 3 | 45 | 5 |
| Seedbed, `seedbed` | each round starts with 1 planted seed per copy | 45 | 4 |
| Perennials, `perennials` | seeds that have not hatched stay in their cells, with their growth, for the next round | 90 | 1 |

Rare seeds: `SeedData.POOLS[RARE]` becomes super 48, item 47, joker 5.

## 4. Planner calls (Austin can overrule)

- **P1 Harvest counts every hatch of the run**, also those before Harvest was bought. The first hatch of a run pays 50 per copy, the second 60. A new counter does this; `orchard_hatches` keeps counting only while Orchard Keeper is owned.
- **P2 Harvest points** go through the multipliers of the wave that hatched the seed, like Dense Ore: they count for Wave Score and Cascade Score, show in the Last wave view, and never use up First Strike. A hatch from an item scores with the multipliers that item has. The order inside a wave: hatches count one after the other, in the order `SeedData.water` returns them.
- **P3 Perennials** keeps every seed on the board, whatever its source, and costs 90 because it doubles the build (Q102). One copy does it all, so there is no second. The garden is remembered at every round win and planted if Perennials is owned when the next round starts, so buying it in the shop saves the seeds of the round just played.
- **P4 Growth is kept as waterings received**, not waterings left, so buying Rainfall also helps a kept seed. A kept seed always needs at least 1 more.
- **P5 Seedbed** plants in random cells without a seed, up to the limit, after the kept seeds are back. A full garden gets nothing extra.
- **P6 Rich Soil** rolls once per seed from Sow, Gardener, Geode and Seedbed. Seed Packets name their rarity and never roll. At 4 copies no planted seed is common.
- **P7 Bigger Garden and Geode.** The ticket says Geode reads the shared limit. It does not: Q86 gives a Geode drop no limit of its own, and its seeds only use up room for the others. This stays.
- **P8 Rainfall** applies to every seed, packets included.
- **P9 Limits** stop where another copy does little: Rainfall at 4 puts a common seed at 2 waterings, Bigger Garden at 5 is 8 seeds.

## 5. Steps

Each step ends green (boot, unit, scenarios) and is its own commit.

### Step 1: gate, limit, timers, rarity

- `scripts/Upgrades.gd`: six ids, `KIND_SEED`, `SEED_GATE_JOKERS`, `SEED_GATE_UPGRADES`, entries, and pure helpers `seed_cap(copies)`, `seed_timer(base, copies)`, `rich_odds(copies) -> [uncommon, rare]`, `harvest_points(copies, earlier)`, `_seed_status`.
- `scripts/SeedData.gd`: rare pool 48 / 47 / 5. `timer_for(rarity)` returns `Upgrades.seed_timer(TIMERS[rarity], RunData.upgrade_count("rainfall"))`; `growth_stage` reads it already, and copies only change in the shop, so the icon stays right during a round.
- `scripts/Board.gd`: `_seed_room() -> bool` replaces the two `GARDENER_SEED_CAP` checks (`_gardener_roll`, `_apply_growth_upgrades`). `_planted_rarity() -> String` replaces `SeedData.COMMON` in those two and in `_geode_drop`; it draws one random number, and none without a Rich Soil. In `_gardener_roll` and Sow the rarity rolls only after the plant roll has hit.
- Texts: Sow and Gardener say the limit of 3 can be raised by Bigger Garden and that seeds are common "unless Rich Soil makes them rarer".

### Step 2: Harvest

- `scripts/RunData.gd`: `var seed_hatches: int = 0`, in `SAVED_FIELDS`, reset in `start_new_run`. A save without it loads 0, so no `SAVE_VERSION` bump.
- `scripts/Board.gd`: `_water_seeds` works out each hatch's points from the count so far, then adds 1 to `RunData.seed_hatches` (always, once per hatch).
- `_ore_pending` becomes `_late_points: Dictionary` (upgrade id -> {cell: base points}), and `_score_ore` becomes `_score_late(wave)`, which runs today's body once per id in it (Dense Ore, Harvest) and returns the sum. Its two callers and the reset in the bomb blast follow. Each id keeps its own popup and its own Last wave line. `_water_seeds` runs before `_score_late` in both callers, so a hatch scores in its own wave.
- Two popups can now meet on a hatched seed: the reward text and the score. Check it on a screenshot and move the score if they overlap.

### Step 3: Perennials and Seedbed

- `scripts/RunData.gd`: `var garden: Array = []` (`[x, y, rarity, waterings received]`), in `SAVED_FIELDS`, reset in `start_new_run`. Missing in old saves, so empty.
- `scripts/Main.gd` `_end_round(won)`: `RunData.garden = board.garden_snapshot()` before `save_game("shop")`, always, owned or not (P3).
- `Board._water_seeds` returns `[]` while `closed`. Skip Token can end the round while a swap is still playing out, and the cascade runs on behind the result screen: without this, a seed could pay its reward and also be planted again next round. Skip Token itself gets no `busy` check; `busy_presses` pins that it works mid-swap.
- `Board.spawn_seed_tiles()`, today a hook that plants nothing (`SEEDS_PER_ROUND` is 0), becomes the round-start planting: put `RunData.garden` back if Perennials is owned, then Seedbed. `SEEDS_PER_ROUND`, `seed_count_for_round` and `seed_rarity_roll` go away. Its call in `Main._ready` is already on the fresh-round path, before the first `_save_mid_round()`.
- `RunData.garden` is not cleared when it is planted: a quit before that first save replays the same start, and a later mid-round load reads the seeds from the board data. The next win overwrites it.
- Reading `garden` back skips anything out of bounds, of unknown rarity or on a cell already taken, and any row that is not an Array of 4; numbers arrive from JSON as floats.
- `Scenarios.apply_round_start` calls `spawn_seed_tiles()` too, and a scenario key `garden` fills `RunData.garden`.

### Step 4: numbers, close out

- Round stats `seeds_hatched`, `harvest_points`, `garden_kept` (seeds put back at round start), `seedbed_seeds`, `rich_seeds`, `seeds_left` (on the board at round end, set in `_end_round` before `stat_finish_round`). The Feedback report adds `seed<hatched>/<left>` next to the slam note; during a round the second number is the seeds on the board now.
- Two texts left over from #482's review: Bedrock's card ("2 hits", 3 with Dense Ore) and the Q96 note in `docs/grill-decisions.md` (the crush and the any-fall rule).
- `docs/grill-decisions.md` records A1 and A2. Synergy pass (section 7), CLAUDE.md, changelog fragment, `/wrapup`, PR. If #529 (glossary) has landed, add this build's words there.

## 6. Scope

In: `scripts/Upgrades.gd`, `Board.gd`, `RunData.gd`, `SeedData.gd`, `Main.gd` (one line), `Scenarios.gd`, `FeedbackOverlay.gd` (one line), `Jokers.gd` (Gardener's text), `tests/suite.gd`, `tools/scenario_suite.gd`, `changelog.d/`, `CLAUDE.md`, `docs/grill-decisions.md`, `test-results/483/`, this plan.
Out: glass (#484), starters (#485), new jokers, Sow's odds and price, Seed Packet prices, seed art, `.tscn` files, `SAVE_VERSION`.

## 7. Verification map

Commands: **boot** `godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Failed to load script"` (prints nothing); **unit** `godot --headless --path . -s tests/run.gd`; **scen** `godot --headless --path . -s tools/scenario_runner.gd -- --all`. Run them side by side. A later edit to `Board.gd`, `RunData.gd`, `SeedData.gd` or `Upgrades.gd` invalidates unit and scen evidence.

| Contract item | Check | Step |
|---|---|---|
| The boosters show with Sow or Gardener, never otherwise | unit: `offerable` for all six ids with nothing, Sow, Gardener; the first-shop row still draws from six ids | 1 |
| A joker from 5% of rare seeds, weights add up | unit: the rare pool sums to 100 with joker 5; a seeded 10,000 rolls land between 4% and 6% | 1 |
| Rainfall | unit: timers at 0 to 5 copies for each rarity, never under 2; the icon stage at both ends; scen `seed_rainfall` | 1 |
| Bigger Garden | unit: Sow and Gardener stop at 3 + copies, a Geode still drops at the limit; scen `seed_bigger_garden` | 1 |
| Rich Soil | unit: odds at 0, 1, 2, 4 copies, no random number without a copy, a packet keeps its rarity; scen `seed_rich_soil` | 1 |
| The second hatch scores more than the first; the count survives save and load | unit: two hatches pay 50 then 60, two copies double both, two hatches in one wave count one after the other; `seed_hatches` in a save round trip, 0 in an old save, 0 after `start_new_run`; scen `seed_harvest` (`harvest_points` min and max) | 2 |
| Harvest scoring | unit: First Strike unused, Cascade Score and Wave Score include it, the wave's lines add up; in Dense Ore's tests only the function name changes, every expected value stays; an item hatch scores; a bomb blast pays nothing | 2 |
| Perennials | unit: snapshot and replant keep cell, rarity and growth; not owned plants nothing; Rainfall bought in between; bad rows skipped; not cleared by planting. Inside `_test_save_roundtrip`, where the real save is backed up: a garden goes through the save file and comes back with the same cells, rarities and timers. scen `seed_perennials` (keys `garden`, `round_start`, `expect_seeds`). Runner check `seed_garden`: win a round with 2 seeds, buy Perennials in the shop, start the next round, find both; continue mid-round through the `_round_state()` JSON pattern (saving is off in the runner, so never through `load_game`); a lost run and a new run start empty | 3 |
| No seed pays twice | runner check `seed_garden`: a seed 1 watering from hatching, make the swap that waters it, press Skip Token before it pops, wait for the cascade to end: no reward, `seed_hatches` unchanged, the seed once in the garden | 3 |
| Seedbed | unit: 1 per copy, stops at the limit, after kept seeds; scen `seed_seedbed` (`round_start`, checks the `seedbed_seeds` stat, since the cells are random) | 3 |
| Card texts fit | `text_fit` walks every upgrade | 4 |
| Looks right | screenshots in `test-results/483/`: the seed cards, a hatch with Harvest, a round start with kept seeds | 4 |

Synergies to check: Orchard Keeper (counts and pays as before, next to Harvest), Gardener with Sow (one shared limit), Geode, Seed Packets, Gold Drain and Greed Token (a hatch's gold is unchanged), Glass shards and lightning (water a seed as today), a falling stone's crush and slam (their waves water seeds, so a hatch there scores), Drought, Minefield, Blackout, Layered Jelly (kept seeds under jelly keep growing), Cotton Candy, Paint, Skip Token (the garden is kept), endless rounds.

Human check, after CI is green: Austin plays two or three rounds with `godot --path . -- --playtest scene=main upgrades=sow,sow,perennials,harvest gold=500`. Look for: do seeds hatch often enough; does the garden feel worth tending; is Rich Soil worth buying before Perennials.

## 8. Risks

- **Rich Soil alone is weak** (section 2). If the playtest agrees, the fix is a shorter timer for the seeds it makes, not higher odds.
- **Save data:** two new saved fields. Both are optional and read defensively; no migration.
- **RNG order:** a run without the new upgrades must draw no new random numbers, or seeded scenarios shift.
- **Balance:** Harvest grows without a limit. Sow, Perennials and Rich Soil give about 2.4 hatches a round, 57 over 24 rounds, so a late hatch pays about 600 before multipliers, against a goal of 16,000 in ante 8.

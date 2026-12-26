# Plan: #482 Stone build

Status: **APPROVED by Austin, 2026-12-24**, with three answers that changed it:

- **A1 Falls add up.** A stone's falls are added up over one swap, and it slams once for the total when the board has settled. (The draft slammed after each wave.)
- **A2 Digging always drops it.** A match that makes a stone fall 2+ cells does not crack it.
- **A3** A slam with no match counts as a cascade step (P3).
- **A4 Crush (2026-12-26, after the first playtest: long falls were too hard).** A stone that starts to fall crushes up to 2 candies under it, +1 per Heavy Stones, and falls on before it slams. Crushed candies score, and the crush is its own cascade step. With it, any fall spares a stone from cracking, not only a fall of 2+ (replaces the 2+ in A2 and P5b). Austin picked this from four options, simulated with Boulder only and a player who aims (60 rounds each): before 0.95 slams a round and 9% of falls 4+ cells; crush 2, 3.27 slams and 24%; crush 1, 3.70 and 25%; crush to the floor, 2.28 and 100%; falls adding up over the round, 1.08 and 17%.

Red-team: PASS on the draft, 2026-12-24, no blocking findings, its eight smaller findings worked in. A1 and A2 came after that review; a second focused review of steps 1.1 to 1.6 on 2026-12-24 also passed, and its five findings are worked in (P3, P6, steps 1.3 and 1.5).

Contract: GitHub issue #482 (approved by Austin 2026-12-24; answers Q89-Q103 in PR 487). A1 and A2 are written into the ticket. Related: #115, #116, #117, #430.
Base: planned on `main` @ `b8afce3`; the branch has since moved up to `e984607`. Branch: `feat/issue-482-stone-build`, worktree `.claude/worktrees/482/match3`.
Sequencing: conflict-risk. PRs 480 and 481 have merged. Before step 1, check that no other conflict-risk work is in flight and merge `origin/main`. Line-level anchors below are function names, not line numbers.

## 1. Intent

Stones stop being passive blocks that only get chipped. A stone that drops 2+ cells slams down and breaks pieces around it, so the player digs under stones on purpose. One default upgrade opens the build and five boosters grow it, the shape Lightning already has.

## 2. What the code and a simulation say

- A stone falls as many cells as are cleared below it in its line in one wave. A horizontal match under it gives 1 (no slam); a vertical 3-match gives 3.
- `_hit_stones` runs before gravity, so today a 1-hit stone directly on top of a vertical match breaks instead of falling. A2 changes that.
- Throwaway simulation (8x8, 6 colors, 15 swaps a round, cap 4, 150 rounds per row, seed 482). It includes A2 and the pieces a slam breaks, and no other jokers or upgrades. "Aiming" takes a swap that drops a stone 2+ whenever there is one. Expect a few points of noise.

| Stones from | Player | Slams per round | Rounds with none | Slams from 4+ cells: each wave | Slams from 4+ cells: added up (A1) |
|---|---|---|---|---|---|
| Boulder | random swaps | 0.40 | 65% | 4% | 18% |
| Boulder | aiming | 1.04 | 35% | 3% | 12% |
| Boulder + 2 Bedrock | random swaps | 1.24 | 29% | 4% | 12% |
| Boulder + 2 Bedrock | aiming | 2.02 | 13% | 5% | 15% |
| Stonemason | random swaps | 1.96 | 19% | 9% | 15% |
| Stonemason | aiming | 3.80 | 5% | 8% | 14% |
| Stonemason + Boulder | aiming | 4.14 | 3% | 7% | 12% |

The average fall stays about 3 cells, falls of 6+ are at most 2%, and no swap reached the limit of 6. Long falls are the thing to watch in the playtest.

## 3. Planner calls (Austin can overrule)

- **P1 Where stones appear:** the starter and Bedrock turn a random plain candy in the half of the board farthest from the floor into a stone (any plain candy if that half has none). "Floor" follows `pending_gravity_direction` for Bedrock and the wave's direction for the starter. Plain = not super, wildcard, bomb, cotton candy, stone, glass, charged, shiny or Blackout candy.
- **P2 Toughness:** starter and Bedrock stones arrive with 2 hits. Stonemason's 60/30/10 roll (#117) is unchanged.
- **P3 Slam waves (A3):** slams happen when no match is left, as their own wave with no match groups. On-match jokers (Jelly Farmer's pay included), Wax, Apprentice, Blast, Spark and First Strike neither fire nor are spent, as in a Spark Touch wave. It is a follow-on wave: it raises cascade depth and counts for Cascade Chain and Cash Cascade. At most 6 per swap.
- **P4 When it slams (from A1):** after the last match of the chain has fallen and refilled, so it breaks new candies too. The pieces it breaks can start new matches, and stones that fall 2+ from those can slam again, within the limit of 6. A stone that breaks before the board settles never slams.
- **P5 "The landing stone takes no damage"** means: no hit from cells its own impact broke. A normal match, blast or another stone's slam beside it still hits it.
- **P5b Digging (A2):** only a hit from a cleared neighbour is skipped, and only when the stone is about to fall, so a cell below it, in its line, is empty in that wave (A4; first built as 2+ cells). A stone that breaks in the same step counts as empty for the stones behind it, unless its Geode leaves a glass candy there. Blasts, shards and other slams still crack it. A consumable that clears the cells works the same way.
- **P6 More than 6 pending:** longest falls go first. An impact with nothing breakable around it costs no budget.
- **P7 Dense Ore points** go through the wave's multipliers, and count for Wave Score and Cascade Score. Bomb blasts never score, so they pay none; neither does the no-moves crumble.
- **P8 Copy limits** (the ticket sets none): Boulder and Heavy Stones stop where another copy does nothing. Bedrock stops at the base limit of 4 stones. Rockslide stops at 4 copies because 12 stones, which can't be swapped or matched, already block a fifth of the board.
- **P9 Exceptions to "every stone slams":** a stone that drops because a Minefield bomb exploded, or because a bomb was swapped into the defuse zone without a match, does not slam. Those drops never score or start a cascade today.

| Upgrade (placeholder name), id | Gate | Effect | Price | Limit |
|---|---|---|---|---|
| Boulder, `stone_starter` | none | every 8th match, -1 per extra copy, min 3 | 30 | 6 |
| Heavy Stones, `heavy_stones` | build open | +1 piece per impact and +1 candy crushed per copy (A4) | 90 | 6 |
| Dense Ore, `dense_ore` | build open | broken stone pays 20 / 60 / 150 base points for a 1 / 2 / 3-hit stone, x copies; stones arrive with +1 hit per copy (max 3) | 45 | none |
| Rockslide, `rockslide` | build open | per copy: starter interval -1 (min 3), Stonemason +5% per refill, stone limit +2 | 45 | 4 |
| Bedrock, `bedrock` | build open | 1 stone per copy at round start | 45 | 4 |
| Pickaxe, `pickaxe` | build open | unchanged | 30 | none |

Build open = `requires_any_joker: ["stonemason"]`, `requires_any_upgrade: ["stone_starter"]`. All numbers not in the ticket are `@balance` starting values.

## 4. Steps

Each step ends green (boot, tests, scenarios) and is its own commit.

### Step 1: the impact

`scripts/Board.gd`
1. State, never saved, empty / full between moves: `_stone_falls` (tile instance id -> cells fallen this move), `_impact_budget` = `IMPACTS_PER_MOVE` (6).
2. `_apply_gravity(direction, slam := true)`: record stone cells before the move loop; after it and before the first await, `_note_stone_falls(before)` adds each stone's distance to its total. `_refill` is untouched, so a new stone's drop onto the board never counts.
3. Pass `slam = false` from the three callers that never reach a cascade: the matchless bomb-defuse commit in `_try_swap`, `_detonate_bomb_at`, `clear_blackout_bottom_row_silent`. PR 489 adds `await _settle_unscored()` after the refill in the matchless defuse: keep its order (defuse, gravity with `false`, refill, `_settle_unscored()`, `_commit_move()`) and do not route it through `_resolve_cascade`. Consumables keep the default: their stones slam in the `_resolve_cascade` that follows.
4. `_impact_sources() -> Array` (pure): stones with a total fall of 2+ and at least one `_slam_targets(cell, {})`, longest first, cut to the budget; each `{cell, count}` with `count = Upgrades.impact_pieces(fall, heavy)`. `_slam_targets` = the 8 neighbours that pass the existing `_is_shard_target` (so no bombs, cotton candy or shielded Blackout candy).
5. `_resolve_cascade`:
   - When `matches` is empty and `gravity_frozen` is false, read `impacts = _impact_sources()` first. If there are any, run this pass as a slam wave. At the start of a slam wave, before the "cascades" stat, set `cascade_depth = maxi(cascade_depth, 1)`, so a consumable's slam is a cascade step too (A3). Otherwise the existing branch runs unchanged (Drought refill, Freeze Frame thaw, break). A thaw loops back, so its falls slam after it.
   - A local `matchless_wave = touch_wave or matches.is_empty()` replaces `touch_wave` in two places: `wave.touch` (read by First Strike in `_score_wave`) and the gate on `_apply_jelly_farmer_pay`.
   - Between `_apply_blast_upgrade` and the super-chain loop: `_resolve_impacts(impacts, wave)` picks `count` random distinct targets per stone, never a cell already popping, adds them to `wave.extra_destroys`, records `wave.impact_owner[cell] = stone cell` and `wave.impact_paths`, spends 1 budget per impact that hit, and sets a stone's total back to 0 only when its impact hit something. From there the existing code does the rest: supers activate, glass shatters, charged candies fire, stones take a direct hit, jelly, seeds, cotton candy, Collect Color, Big Pop and Drought's bank.
   - `_hit_stones` / `_hit_stone_cells` take an optional `owner` dictionary: a cleared cell does not hit the stone that owns it (P5). They also take the fall direction for P5b; `""` (the default) turns that rule off. The cascade always passes the local `gravity_direction`, also while `skip_gravity` is set (the holes last until the thaw), and not `_wave_direction(wave)`, which is stale in the wave a Gravity Flip fires. `_damage_jelly_for_consumable` gains `direction := "down"`; `BoardConsumables._execute_super_candy_cherry_pick` works out its `gdir` before that call and passes it.
   - Clear `_stone_falls` and refill `_impact_budget` exactly where `_glass_budget` resets (after the final settle when no Paint is pending, and in `_paint_after_swap`), so Paint's follow-up shares the totals and the 6. Also clear `_stone_falls` in `deserialize`.
6. Round stats in `RunData.stats_new()`: `impacts`, `impact_pops` (stones hit included), `impact_best` (most pieces from one impact), `stone_fall_max`. When a round has any, `round_stats_summary` and FeedbackOverlay's "This round" line add `slam<impacts>/<best>/<longest fall>`, so a playtester can read them in the Feedback screen.

`scripts/SlamOverlay.gd` (new, modelled on `GlassOverlay`): a dust ring growing from the stone plus jagged ground cracks to each broken cell, brown and grey, `SLAM_TIME` 0.3 through `_anim`; the stone lifts a few pixels, drops and squashes for the same time. The lift matters since A1: the stone is already at rest when it slams, so the hit needs its own wind-up. Shards are pale flying triangles, so the two read differently. Shapes only, no glyphs.

### Step 2: starter, gate, Pickaxe

- `scripts/Upgrades.gd`: ids, `KIND_STONE`, entries, `stone_interval(copies, rockslide)`, `impact_pieces(fall, heavy)`, `arrival_hits(base, dense)`, `ore_points(max_hits, copies)`, `stone_cap(rockslide)`, `_stone_status`. Swap Pickaxe's `requires_joker` for the shared gate and drop "Stonemason:" from its text. `_needs_note` builds its any-of text from the catalog names; the lightning text stays word for word (a test pins it).
- `scripts/Items.gd`, `scripts/Jokers.gd`: Geode, Gold Seam and Quarry say stones come from Stonemason; reword to "Stones come from Stonemason or the Boulder upgrade". Stonemason's "up to 4 stones on the board" becomes "up to 4 stones on the board (Rockslide raises this)".
- `scripts/Board.gd`: `_apply_growth_upgrades` also counts groups in `_stone_match_count`; at the interval it calls `_place_upgrade_stone(direction, base_hits)` (pass the local `gravity_direction`) and subtracts the interval. At the stone limit, or with no plain candy, the count is held at the interval, so exactly one stone is owed. The function gains the wave's gravity direction as an argument (default "down").
- Save: `serialize` writes `"stone_count"`, `deserialize` reads it with default 0 and clamps to >= 0. Optional key like `spark_count`; no `SAVE_VERSION` bump. Owned copies already save through `upgrade_counts`.

### Step 3: boosters

- Rockslide and Dense Ore in `_stonemason_roll`: chance bonus only while a Stonemason copy is active, limit from `Upgrades.stone_cap`, hits from `arrival_hits`. The `stone_hp` test hook stays the final value.
- Bedrock: `Board.bedrock_round_start()`, called in `Main._ready` right after `charge_round_start()` (fresh rounds only) and from `Scenarios.apply_round_start`; then `_resolve_deadlock()` in case the stones took the last move. Stat `bedrock_stones`.
- Dense Ore: `_break_stones` adds each real break's points to `_ore_pending`. The cascade, after `_hit_stones`, and `_damage_jelly_for_consumable`, after its un-awaited `_hit_stones` (breaks land before the first await), call `_score_ore(wave)`: it runs `_score_wave([], ...)` with the points as `bonus_chips` and `touch = true`, adds to `score`, shows the popup, and in the cascade also adds to `cascade_score_total` and re-reports best wave as `gained + ore`. `_detonate_bomb_at` zeroes `_ore_pending`. Stat `ore_points`.
- Stat `upgrade_stones` for starter stones.

### Step 4: close out

Synergy pass (section 6), CLAUDE.md (Stones and Shop upgrades notes), changelog fragment, `/wrapup`, PR.

## 5. Scope

In: `scripts/Board.gd`, `scripts/BoardConsumables.gd` (one direction argument), `Upgrades.gd`, `RunData.gd` (stats, and the Stonemason limit now read through `Upgrades.stone_cap`), `Main.gd` (one call), `FeedbackOverlay.gd` (one line), `Items.gd` and `Jokers.gd` (texts only), `Scenarios.gd`, `tests/suite.gd`, `tools/scenario_suite.gd`, `changelog.d/`, `CLAUDE.md`, `test-results/482/`, this plan. New: `scripts/SlamOverlay.gd`. The overlays, `Items.gd`, `Jokers.gd`, the runner, CLAUDE.md and `test-results/` are not in the ticket's Touches list; add them there when claiming.
Out: seeds (#483), glass (#484), other starters (#485), new jokers, row size or odds, prices of existing upgrades, `.tscn` files, `SAVE_VERSION`.

## 6. Verification map

Commands: **boot** `godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Failed to load script"` (prints nothing); **unit** `godot --headless --path . -s tests/run.gd`; **scen** `godot --headless --path . -s tools/scenario_runner.gd -- --all`. Any later edit to `Board.gd` or `Upgrades.gd` invalidates unit and scen evidence. No fixtures outside the repo.

| Contract item | Check | From step |
|---|---|---|
| Fall 3 breaks exactly 3, or 4 with Heavy Stones; fall 1 breaks none | unit: move a stone on a full `_stone_board`, run `_note_stone_falls`, `_impact_sources`, `_resolve_impacts`, count hits for falls 1, 2, 3, 4 and Heavy 0, 1; two falls of 1 in one move count as 2, and the total is gone on the next move. scen `stone_slam` (3-hit stone over a vertical match): `impact_best` min and max 3; `stone_slam_heavy`: 4; `stone_slam_adds_up` (falls in two waves): one impact for the total; existing `stone_cracks_and_falls` became `stone_cracks` and `stone_crush` (A4) | 1, 3 |
| Digging drops the stone (A2) | unit on `_hit_stone_cells`: a 1-hit stone that falls is not cracked (A4), a direct hit always cracks it, direction `""` keeps today's behaviour; scen `stone_dig_no_crack` | 1 |
| Landing stone unhurt, others hit once, glass shatters, supers activate | unit on `_hit_stone_cells` with an owner map; scen `stone_slam_neighbours` | 1 |
| 7th impact does nothing | unit: 8 fallen stones give 6 sources, longest first; after resolving, a new fall gives none | 1 |
| A board full of stones settles | runner check `stone_storm`: 40 stones and maxed boosters, 20 real swaps; no empty cell, at most 6 impacts per swap, board not busy, no iteration-cap error | 1, 3 |
| Refilled stones do not slam; consumable use has the same limit | scen `stonemason_refill` gains `impacts_max: 0`; scen or runner check with a Detonator that clears 2+ cells under a 3-hit stone: `impacts_min: 1` (Cherry Pick clears one cell, so it can't slam); unit: a consumable's cascade starts with the full 6 and stops there | 1 |
| Starter shows with no jokers; boosters only with starter or Stonemason | unit: `offerable` for all six ids in the three ownership states; the first-shop row draws from six ids (`_test_growth_upgrades` says five today) | 2 |
| Unit test and scenario per upgrade | unit `_test_stone_build` (intervals, prices, limits, status lines, no copies = no effect and no random draw); scen `stone_starter`, `stone_slam_heavy`, `dense_ore`, `rockslide`, `bedrock_start`, existing `pickaxe_upgrade` also with the starter instead of Stonemason | 2, 3 |
| Mid-round save keeps the starter count | unit: serialize / deserialize round trip, a save without the key, a negative value | 2 |
| Card text fits | `_run_text_fit` already walks every upgrade | 3 |
| Animation differs from shards | `godot --path . -- --playtest scenario=stone_slam autoplay=1 shot=...` plus a frame caught mid-slam next to one from a glass scenario, saved in `test-results/482/` | 1 |
| Synergies | below, result in the PR body | 3 |

Synergy checks: Quarry, Geode, Gold Seam (a stone broken by a slam pays each once); Glassblower (counts shells a slam breaks); Gravity Flip, Shift and Wedge (scen `stone_slam_sideways`, `wedge_armed`); Freeze Frame (no slam while frozen, slams after the thaw); Drought (pops bank, no refill); Minefield (bombs never picked, blasts cause no slam); no-moves crumble (no slam, no ore); Paint (shares the 6); Spark Touch, First Strike and Wax (not spent by a slam wave); Jelly Farmer (no pay in a slam wave without a match, checked in unit).

Human check, after CI is green: Austin plays two rounds with `godot --path . -- --playtest scene=main upgrades=stone_starter,bedrock,bedrock`. Look for, first of all, **how easy it is to get a stone to fall a long way** (Austin's note). Open Feedback and read the `slam` numbers: slams, best slam, longest fall. The simulation says about 1 slam a round ignoring stones and 2 aiming for them, averaging 3 cells, with about 1 in 7 from 4+. Then: whether the slam is easy to see, and whether stones feel different from seeds. If slams are too rare, tune the interval, hits or start stones first.

Candidate evidence: on `b8afce3` with Godot 4.6.2 (Windows), boot clean, unit `2249 passed, 0 failed`, scenarios `100 passed, 0 failed, 100 total`. Invalid once main moves.

## 7. Risks

- **Loop safety:** the 6-impact budget bounds extra waves; `MAX_CASCADE_ITERATIONS` and the final settle stay as the backstop.
- **Delay:** with A1 the hit comes after the chain ends, so the player may not link it to their match. The wind-up in `SlamOverlay` is there for that; check it in the playtest.
- **RNG order:** boards without stones must draw no new random numbers, or seeded scenarios shift. Every new roll sits behind an ownership or fall check.
- **Balance:** a dug-under stone also makes the next wave score at a higher depth (P3). Watch Cascade Chain and Cash Cascade.

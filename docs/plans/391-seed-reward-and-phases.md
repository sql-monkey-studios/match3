# Seeds: reward popup, seeds over candies, growth-phase icons (issue #391)

Status: draft, not approved by a person. Planned at `fecffff` on `feat/issue-391-seed-reward-and-phases`.
Red-team: not required (`docs/agents/planning.md`: not an epic; no saves, networking, logins or hive automation).

Contract: issue #391 (approved 2026-12-23) and the call notes it links to (private; 13:39-15:20). Parent epic: #110.
The issue body holds only links, so the acceptance criteria in section 5 are derived from the call.

## 1. What was asked, and what the code does now

| Asked in the call | Now |
|---|---|
| Show what a finished seed gave | `Board.seed_hatched(cell, result)` is emitted but nothing connects to it, so every reward is silent |
| Draw the seed on top of the candy | `SeedLayer` draws soil and sprout at `z_index` -1, under the candies; only the number badge is on top (`test-results/391/before.png`) |
| Icons of the seed growing instead of the number | `SeedLayer` overlay draws `timer` as a number, top-left |
| "Look into what it gave me" (the seed at 13:50) | Answer below |

**The 13:50 seed most likely gave 5 gold.** The run's only seed source was Gardener, which plants common seeds. A common
seed gives 5 gold (60%) or a 3x3 explosion (40%). The call's game log has gold at 10 at round start and 15 at 14:00, and
none of the owned jokers (Gilded, Scatter, Gardener) pays gold mid-round. Put this in the PR.

**Related gap, in scope:** a consumable, item or joker hatched mid-round is added to `RunData`, but the HUD does not show
it. `Main._refresh_ui` runs only at round load, so a hatched joker's slot stays empty on screen and a hatched
consumable's button does not appear until something else refreshes it. That is also "not showing what I'm getting".

## 2. Design (planner calls; Austin can change any at review)

- **D1 Phases.** Four icons on the board, then the bloom: 0 seed on a soil mound, 1 shoot, 2 sprout with two leaves,
  3 plant with a closed bud. Stage 4, the open flower, appears only in the reward popup.
  `SeedData.growth_stage(rarity, timer) = clampi(4 * (total - timer) / total, 0, 3)` (integer division, `total = timer_for(rarity)`).

  | Rarity (total) | Stage 0 | 1 | 2 | 3 |
  |---|---|---|---|---|
  | common (6) | 6, 5 | 4 | 3, 2 | 1 |
  | uncommon (10) | 10-8 | 7, 6 | 5-3 | 2, 1 |
  | rare (15) | 15-12 | 11-8 | 7-4 | 3-1 |

- **D2 The number goes away**, as asked. The exact count is no longer visible; stage 3 means nearly ready.
- **D3 Placement.** Icon over the candy in the cell's bottom-left, about 34-40 px of the 72 px cell, so the candy's color
  and shape stay readable. The other corners are taken: charged spark top-left, jelly count and shiny sparkle top-right.
- **D4 Rarity** stays readable at every stage: seed / bud / flower in `SeedLayer.RARITY_COLORS`, and the rarity-colored
  cell frame moves to the over layer. A dark outline behind the icon keeps green leaves visible on the green candy.
- **D5 Reward popup** over the seed's cell: bloom icon plus text, about 1.8 s (a score popup lasts 0.95 s, too short to
  read a name). With Reduce motion it stands still but still shows. Several hatches in one wave each get a popup.
- **D6 Hint line.** Main also writes `Seed hatched: <text>` to `HintLabel`, which stays after the popup fades. The latest
  hatch wins, and later notices (Gold Drain, refunds) may replace it.
- **D7 Texts** (`SeedData.hatch_text(result)`, nothing above U+00FF):

  | Result | Text |
  |---|---|
  | gold | `+5 gold` |
  | gold with `from_joker` | `+80 gold instead of a joker` |
  | consumable / item / joker | `+1 <name>` / `New item: <name>` / `New joker: <name>` |
  | explosion small / big | `Explosion!` / `Big explosion!` |
  | super / wildcard | `Super candy!` / `Wildcard candy!`, with sparkles on the promoted candy (`result.cell`) |
  | super with no `cell` (no plain candy left) | `No candy to upgrade` |

## 3. Scope

| File | Change |
|---|---|
| `scripts/SeedData.gd` | `growth_stage()`, `hatch_text()`; pure |
| `scripts/SeedLayer.gd` | under layer: soil only; over layer: frame + icon; `static draw_plant(ci, at, size, stage, color)`; number removed |
| `scripts/AeroFx.gd` | `reward_popup(at, text, color)` with its own capped list, `sparkle(at)` split out of `pop()`, one shared placement helper |
| `scripts/Board.gd` (**hot**) | `_show_hatch(cell, res)` called in `_water_seeds` beside the emit; test hook `seed_hatch_override`; layer comment |
| `scripts/Main.gd` (**hot, not in the issue's Touches**) | connect `seed_hatched`; `_on_seed_hatched` |
| `scripts/Scenarios.gd`, `tools/scenario_suite.gd`, `tests/suite.gd` | scenarios and tests; `geode_seed_drop`'s "timer 6" wording |
| `CLAUDE.md`, `changelog.d/`, `test-results/391/` | via `/wrapup`; evidence |

**Out of scope:** seed timers, pools, odds and rewards; the save format; the gold coin icon (#392); new sounds; growth
animation between stages; a reward line in the round-result box; `scenes/Main.tscn`.

## 4. Steps

1. Post `Touching scripts/Board.gd (_water_seeds, test hook), scripts/Main.gd (seed_hatched handler), scripts/AeroFx.gd (reward popup)` on #391.
2. Test first: `growth_stage` against the whole D1 table, plus clamping (timer above total, unknown rarity), and
   `hatch_text` for every D7 row. Then implement both.
3. `SeedLayer`: draw with polygons, circles and lines only (web-safe). Keep the `SeedLayer` (z -1) and `SeedBadgeLayer`
   (z 2) nodes, so `_refresh_seed_overlay` is unchanged. No `_process`: redraw only when seeds change.
4. `AeroFx`:
   - Rewards get their own list (`MAX_REWARDS` 6). In `_popups`, a long cascade's scores would evict them.
   - The placement helper checks scores and rewards together and uses each popup's half width. Score popups keep a half
     width of 55, so today's 110 px rule and its test hold. Clamp x so the full text stays on the board.
   - `sparkle(at)` must not touch `pops`, which counts popped candies. `count()` includes rewards.
   - Use only `_rng`, never `randi()`; never await it.
5. `Board`: `_show_hatch` returns early when `_fx == null` (unit tests build `Board.new()` without it). It runs for matches
   and consumables, since both go through `_water_seeds`. `seed_hatch_override` is read from `board_state["seed_hatch"]`,
   replaces the rolled kind, and is never saved (same pattern as `geode_kind_override`). It is needed because
   `roll_hatch` randomizes its own generator, so a scenario seed cannot fix the result.
6. `Main._on_seed_hatched(cell, res)`: return if `round_over`; set the hint; for consumable, item and joker call
   `_refresh_ui(board.score)`.
7. Scenarios:
   - `seed_hatch_gold`: common seed at timer 1 beside the match, `seed_hatch: "gold"`; expect `gold_gain` exactly 5 and `expect_seeds: []`.
   - `seed_growth_stages`: seeds at all four stages in all three rarities, away from the swap, covering all six candy colors.
   - `seed_hatch_joker`: rare seed at timer 1, `seed_hatch: "joker"`, for the screenshot and playtest.
   - A check in `scenario_suite.gd` (registered like `_run_juice`): after a joker hatch and a consumable hatch in the real
     Main scene, the joker slot and the consumable show in the HUD, and the hint names the reward.
8. Run section 5, then the synergy check, `/wrapup` and the PR.

Order: 2 before 3-6; 3 before 4 (the popup uses `draw_plant`); 5 before 6 and 7.

## 5. Acceptance and verification

Run surface: local only, plus CI on the PR. No external services or fixtures to clean up; playtests run with saving off.
`G` = `~/Applications/Godot.app/Contents/MacOS/Godot`. Evidence goes in `test-results/391/` and the PR body.

| # | Criterion | Check | Expected | Earliest |
|---|---|---|---|---|
| A1 | Every reward kind shows its text at the seed | unit: `hatch_text` rows; Board with an `AeroFx` gets one reward popup per hatch, right text | pass | step 5 |
| A2 | The reward can be read | screenshot of `seed_hatch_joker` mid-popup; unit: 10 score popups do not evict a reward, a long name stays in 0..576, no overlap | name legible | step 7 |
| A3 | HUD shows a hatched joker / consumable at once; hint names it | new scenario-suite check; it must fail without the `Main` handler | pass | step 7 |
| A4 | Seed drawn above the candy, candy still identifiable | screenshot of `seed_growth_stages` vs `before.png`; unit: `SeedBadgeLayer.z_index` > 0 | icon visible on all six colors | step 7 |
| A5 | Four growth icons, no number | unit: D1 table; same screenshot | stages distinguishable, no digits | steps 2, 7 |
| A6 | Rarity readable at each stage | same screenshot | three rarities distinguishable | step 7 |
| A7 | Reduce motion: reward shows, does not move, no sparkles | unit, next to `_test_aero_fx` | pass | step 4 |
| A8 | Gameplay unchanged: effects use no game randomness, hook not saved, old saves load | extend `_test_aero_fx` and the seed save test; `juice` check | pass | step 7 |
| A9 | No conflict with other cell marks | screenshots: seed with stone, bomb, jelly count, charged and shiny candy | all marks readable | step 7 |
| D1 | Boot check | `$G --headless --path . --quit 2>&1 \| grep -E "SCRIPT ERROR\|Failed to load script"` | prints nothing | step 8 |
| D2 | Headless tests | `$G --headless --path . -s tests/run.gd` | 0 failed | step 8 |
| D3 | Scenarios | `$G --headless --path . -s tools/scenario_runner.gd -- --all` | 0 failed | step 8 |
| D4 | Manual playtest | `$G --path . -- --playtest scenario=seed_hatch_joker`, then a full round with `jokers=gardener` | described in the PR | step 8 |
| D5 | CI green | PR checks | green | PR |

Screenshots: add `autoplay=1 shot=<png>` to the playtest command (needs a windowed run). `shot=` waits for the board to
settle, so confirm the popup is still up; if it is not, capture it from a throwaway script rather than lengthening the popup.

Any change to `SeedLayer`, `SeedData`, `AeroFx`, `_water_seeds` or the `Main` handler invalidates the matching rows; a merge
of `origin/main` invalidates D1-D3.

**Candidate evidence from planning** (`fecffff`, macOS, Godot 4.6.2, no code changes): boot check printed nothing; headless
tests 1938 passed, 0 failed; scenarios 69 passed, 0 failed; `before.png` shows the hidden sprout and the number. This is
the baseline only: every code edit in this plan invalidates it for D1-D3. `before.png` stays valid as the "before" picture.

**Human gates:** none before the PR. Austin's visual review happens on the PR: icon look, placement (D3) and losing the
exact count (D2). The conflict-risk label means `review-passed` must come from an account other than the author.

## 6. Risks to put in the PR

- The exact swap count until a hatch is no longer shown (D2).
- If a hatch happens on the swap that ends the round, the result screen can cover the popup and the hint.
- Synergies to confirm: Orchard Keeper still counts once per hatch; Gardener and Geode seeds use the same icons; Gilded
  reads the new gold as before.

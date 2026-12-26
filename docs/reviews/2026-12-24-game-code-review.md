# Game-wide code review, 2026-12-24 (#453)

What was looked for: duplicated, redundant and unoptimized code. Bugs found on the way are listed too.
Six read-only reviews covered all the code at commit `d985ce5`; line numbers are for that commit. No game code was changed.

**How sure each finding is**
- **Checked**: confirmed a second time, by reading the code again or measuring again after the review.
- **Ran**: the reviewer reproduced or measured it in a script.
- **Read**: found by reading and searching only.

**About the times:** script time on one Windows PC, headless debug build, often with other jobs running. The web build was not measured. Treat them as proportions.

## Findings, by how much the fix is worth

### High

| Finding | Kind | Proof | Ticket |
|---|---|---|---|
| Cherry Pick, Barrel Roll and seed blasts remove cotton candy without counting it, so the Spreading Cotton Candy boss round can become unwinnable. `BoardConsumables.gd` 67-81, 251-254; `Board.gd` 1916-1919, 3514-3520 | bug | Checked (Cherry Pick, Barrel Roll), Ran (seed blast in a cascade), Read (seed blast after an item) | #456 |
| After a round ends the board still takes swaps behind the result panel. They cost nothing and can pay gold. `Board.gd` 909 undoes `disable()` | bug | Ran | #415 |
| Switching day and night restyles every control 229 times: 142 to 199 ms, under 2 ms as one batch. `AeroTheme.gd` 54-59 | unoptimized | Checked | #463 |

### Medium

| Finding | Kind | Proof | Ticket |
|---|---|---|---|
| Using one Sugar Rush deletes the others you own; its counter stays at x3 because `sugar_rush_used` is never emitted. `Board.gd` 875-882, 76 | bug, redundant | Checked | #457 |
| Pushing a bomb into the defuse zone can leave a finished match. `Board.gd` 804-817 | bug | Checked (no check in the code), Ran (88 of 369 tries) | #458 |
| Arming another item loses the remaining Wildcard Candy placements and leaves Swap Anywhere's first candy selected. `Board.gd` 1200-1207 | bug | Checked (placements), Ran (selection) | #459 |
| The "no moves left" check misses some wildcard, bomb and Blackout swaps, so a playable board can be shuffled. `BoardMatcher.gd` 485-512 | bug | Checked (wildcards), Ran | #461 |
| The hint search runs again on every click and key press, about 8 ms. The 10-second hint takes 54 to 88 ms. `Board.gd` 1444-1447 | unoptimized | Checked (the reset), Ran (times) | #461 |
| The Shop lists 3 of the 20 consumables; the owned-items list exists in four places, two of them unused. `Shop.gd` 528-604, `Main.gd` 866-932 | bug, duplicated, redundant | Checked (the Shop's list), Read | #470 |
| About twenty near-identical item button functions and three lists of them that don't match, so displays go stale. `Main.gd` 573-586, 780-794, 1421-1432 | duplicated, bug | Ran (the stale displays), Read | #462 |
| Board code written several times: destroy and settle (5), wave dictionary (4), plain candy test (about 11), settle (2), gold payout (6), interest (2), gravity loop (4), color count (4) | duplicated | Checked (settle), Read | #472 |
| Scoring and the color roll look up values again for every candy that cannot change within a wave or refill. `Board.gd` 3645-3655, 491-510 | unoptimized | Ran (0.13 to 0.34 ms for 12 candies) | #472, #466 |
| Special candies repaint fully every frame, a plain candy is seven polygons, and the night sky costs eight times the day sky. `Tile.gd`, `CandyArt.gd` 125-159, `AeroBackdrop.gd` 229-270 | unoptimized | Ran; the gain on web is unknown | #471 |
| Scenario runner: waits give up without failing, a misspelt `_max` stat always passes, and about 20 s of waiting is avoidable. `scenario_suite.gd` 2044-2049, 146-154, 2185, 1704-1718, 1043 | bug, unoptimized | Checked (misspelt stats), Ran (times) | #465 |
| Unit tests: state leaks between tests, some checks cannot fail, one test can lose a developer's save, and one time limit fails on a busy PC. `suite.gd` | bug, duplicated | Checked (the save; the time limit failed here twice), Read | #466 |

### Low

| Finding | Kind | Proof | Ticket |
|---|---|---|---|
| A wildcard placed on a Blackout candy is swept away. `Board.gd` 4249-4252 | bug | Checked | #460 |
| Test and tool scripts are not excluded from the published builds. `export_presets.cfg` | redundant | Checked (the filters); size in the build not measured | #464 |
| Unused code, hidden nodes, false comments (list below) | redundant | Read | #467 |
| Nine small bugs, listed in the ticket | bug | Ran or Read | #468 |
| CI hides the runners' exit codes and repeats steps; docs-only pushes rebuild everything | duplicated | Checked (exit codes), Read | #469 |
| Copied pickers, shop discounts, goal labels, effect overlays, panel styles, call retry rules | duplicated | Read | #473 |

**Smaller duplicates to take along when the file is open** (no ticket of their own):
- `RunData.gd`: `remove_joker_at` and `sell_joker_at` (1967, 2002); `apply_win_condition` and `apply_challenge` (992, 1241); the per-copy chance formula (125, 140, `Lightning.gd` 36); reading the save file (2101, 2401).
- Random item and joker picks with five different filters: `Items.gd` 474, `SeedData.gd` 186 and 202, `Main.gd` 1304, `RunData.gd` 1301.
- `RunData.save_game` copies every field and indents the text on each swap (1.6 ms; most of the file is round statistics).
- `Settings.gd`: four setters with the same body. `SeedData.explosion_cells` repeats `EffectShapes.area`.
- `AeroFx.score_popup` and `reward_popup`. The cell size 72 and inset 0.42 in seven overlays.
- `CallLink.next_batch` and `last_batch`. `PlaytestBoot` and `Scenarios` each give out jokers and items.
- `StartMenu.gd` 80-155 (seven buttons), `DebugMenu.gd` 492 and 525, `Main.gd` 1752 and 1784 (Tight Deadline swaps).
- `scenario_suite.gd` and `suite.gd`: repeated setup blocks (settings files, empty grids, mouse events, wave dictionaries).

## Unused code to remove (#467)

Search for each name again before deleting it.

- **`Board.gd`:** `is_sticky_candy_armed`, `is_gravity_wedge_armed`, `_handle_joker_wax_click` and its `"joker_wax"` case, `GRIZZLED_MULT_CAP` (`BoardScorer` has the live one), `wave["relays_fired"]`, `_is_stone_slot` (use `_stone_at`), `_connoisseur_colors_seen` (the keys of `_color_match_count`), the extra jelly grid build at 4165-4170. `count_glass` is used only by tests.
- **`BoardMatcher.gd`:** `_cells_agree`. `find_potential_swap_match_cells` and `_collect_swap_matches` have no caller either, but `CLAUDE.md` says to keep the first.
- **Catalogs:** `Jokers.all_in_category`, `Jokers.is_shape_category`, `Items.random_selection`, `VOUCHER_SKIP_INSURANCE`. `VOUCHER_FORESIGHT_PERMIT` belongs to #142, so leave it. No game code reads joker `sell_price`, boss `modifier_type` or voucher `is_voucher`. `Upgrades.cost` is used only by tests.
- **Screens:** `TileFreezeButton` and `ForesightButton` in `Main.tscn`; Slot2 to Slot5 in `Main.tscn` and `Shop.tscn` (`JokerHud._ensure_slot` rebuilds them, about 260 lines); RoundIntro's hidden alternative `ChooseButton` and the goal line at `RoundIntro.gd` 149; `GameUI.shape_symbol` (tests only); three handlers in `Main.gd` 1443-1452 that only call `_on_consumable_used`.
- **Font sizes that do nothing:** 16 `theme_override_font_sizes/font_size` lines on RichTextLabels in `Main.tscn` and `Shop.tscn`. Delete them, don't rename them: the layout is tuned around the size in use.
- **Drawing:** the `"negative"` color token, the `GlassPanel` variation, `GlassOverlay.is_playing`. `Tile.clear_super` is used only by a test.
- **Call and feedback code:** `FeedbackOverlay.REC_IND_GAP`, the repeated `HIVE_HUB_URL`, the `PlaytestBoot.shop_ready` wrapper.
- **Comments that are no longer true:** `Board.gd` 266-268, 280-281, 2065-2071, 1279, 3393; `BoardConsumables.gd` 293-294; the bomb block in `Tile.gd`; `BombDefuseZone.gd` 9-13; `suite.gd` 1959, 3586, 3594, 4601-4602; `scenario_suite.gd` 1128-1129, 1456-1460; `tools/game/pf-bump-version.sh` line 3.

## Questions for the devs

These change how the game plays or drop a tool, so nothing is filed until a dev answers.

1. **Multiplier Lock** switches off Last Stand and Connoisseur (`Board.gd` 3688-3708), left from when the lock froze the multiplier. Since #82 it is a floor. In a test the same wave scored 576 without the lock and 480 with it. Should both count again?
2. **Super Cherry Pick** ignores Combo Seed, Multiplier Surge and Freeze Frame on the candy you pick (`BoardConsumables.gd` 104-197). Should they work?
3. **Greed Token** says "Gold from all sources", but shiny candy, seed hatches and Endowment pay without it. Change the payouts or the text?
4. **Score Burst** that reaches the goal does not end the round, unlike every other item (`Main.gd` 536-553). Should it?
5. **Cotton candy caught in a blast** scores, and its hidden color counts toward color goals. Bombs look the same from reading. Should they?
6. **Sweet Spot** applies to Super Cherry Pick, Chromatic Bomb and Sugar Crusher, but not to Cherry Pick and Detonator. Should it?
7. **Items under Gravity Shift** always drop candies down. Is that wanted?
8. **The old Google Form route** in `FeedbackOverlay.gd` can never run since reports go to the hive hub. Its comment says it goes together with `/tf`. Remove both, with `tools/feedback_sheet/`?

## Looked at and left alone

So the next review does not raise them again.

- **`active_jokers`, `count_joker_copies`, `has_active_joker`:** about 1 us with 5 jokers, up to 5 us with 50. A cache could go out of date for no visible gain.
- **`find_all_matches` followed by `classify_match_shapes`:** 0.5 to 0.75 ms each per wave, against half a second of animation. Merging them could change the order of random rolls.
- **`Board._process`, `Main._process`, `FeedbackOverlay._process`:** 2 to 83 us a frame, and labels are written only when they change.
- **Overlays that keep processing with nothing to show:** about 10 us a frame together.
- **Every shop click redraws the shop:** 6 to 18 ms, once per click. Measure on web before changing it.
- **The joker row's mouse check:** 45 us a frame. Small and constant.
- **Textures made in script** (`AeroBackdrop`, `AeroFx`): once, 15 ms in all.
- **`Board` stubs that forward to `BoardConsumables`:** the documented design (#90).
- **Round statistics kept next to goal progress:** deliberate (#99).
- **Old-save code** (`_migrate_save`, `legacy` maps, removed-item refunds): still needed.
- **`SEEDS_PER_ROUND = 0` and `spawn_seed_tiles`:** wait for an open decision (#111).
- **Lucky Spawn and Steady Hand in the catalog:** needed by old saves; Steady Hand is #343.
- **`joker_modifiers` keyed by joker id:** harmless while no second copy is sold. It must change before #285.
- **`start_board` opens 40 rounds and `juice` waits for real animations:** fewer or shorter runs would weaken the checks.
- **No import cache in CI:** a first import took 6 s, so there is little to gain.
- **Assets:** every file is used.

## Files reviewed

Every file below was read in full by at least one reviewer.

- **Board:** `Board.gd` (in two halves), `BoardConsumables.gd`, `BoardMatcher.gd`, `Board.tscn`
- **Run state and catalogs:** `RunData.gd`, `Items.gd`, `Jokers.gd`, `Vouchers.gd`, `Bosses.gd`, `Upgrades.gd`, `SeedData.gd`, `BoardScorer.gd`, `EffectShapes.gd`, `Lightning.gd`, `Glass.gd`, `Settings.gd`
- **Screens:** `Main.gd`, `Shop.gd`, `JokerHud.gd`, `GameUI.gd`, `RoundIntro.gd`, `StartMenu.gd`, `SettingsScreen.gd`, `JokerPicker.gd`, `ShapeColorPicker.gd`, `DebugMenu.gd`, `CoinGlyph.gd`, and `Main.tscn`, `Shop.tscn`, `RoundIntro.tscn`, `StartMenu.tscn`, `SettingsScreen.tscn`, `DebugMenu.tscn`, `Tile.tscn`
- **Drawing, effects, music:** `Tile.gd`, `CandyArt.gd`, `AeroStyle.gd`, `AeroTheme.gd`, `AeroBackdrop.gd`, `AeroDolphins.gd`, `AeroFx.gd`, `AeroMotion.gd`, `ColorSenseOverlay.gd`, `LightningOverlay.gd`, `BlastOverlay.gd`, `GlassOverlay.gd`, `HotCellOverlay.gd`, `LineMarkOverlay.gd`, `JellyLayer.gd`, `JellyBadgeLayer.gd`, `SeedLayer.gd`, `BombDefuseZone.gd`, `Music.gd`, `MusicIntensity.gd`, `project.godot`, `export_presets.cfg`, `aero_theme.tres`
- **Tests, tools, call code:** everything in `tests/` and `tools/`, `Scenarios.gd`, `PlaytestBoot.gd`, `FeedbackOverlay.gd`, `CallLink.gd`, `CallScreen.gd`, `DesktopCallScreen.gd`, `ci.yml`, `deploy-web.yml`

Not reviewed: `addons/`, generated files and saved results, as the ticket says.

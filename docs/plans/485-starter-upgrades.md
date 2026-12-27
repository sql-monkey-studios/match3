# Plan: #485 Jelly, color and super starters

Status: **Ready to build; red-team review passed on 2026-12-27 (section 9).** Not approved by a person: written in an unattended hive session.

Contract: GitHub issue #485, from grill round 7 (Q90 to Q92, Q99 to Q103). Its "Hive's choice" list counts as part of the contract.
Base: `main` @ `bb3a69b`. Branch `feat/issue-485-starter-upgrades`. Anchors are function names, not line numbers.
Sequencing: conflict-risk, the only one in flight. #484 and #467 have merged; #153 waits for this one.
Red-team: required, the ticket adds saved data (section 4).

## 1. Intent

Three more upgrades that are always on offer, so a run can lean toward jelly, one color or super candies from the first shop. No gates and no boosters.

## 2. The upgrades

All 30 gold, the default `BASE_COST`, so no `base_cost` entry. Names are the ticket's placeholders. All numbers are `@balance`.

| Name, id | Effect | Limit |
|---|---|---|
| Jelly Starter, `jelly_starter` | each match group has a 10% chance (+5% per extra copy) to lay 1 jelly layer under its cells; a peeled layer scores 10 points | none |
| Color Starter, `color_starter` | for each color owned, each match group has a 20% chance (+10% per extra copy of that color, at most 90%) to repaint one neighbouring candy to that color | none |
| Super Starter, `super_starter` | each round starts with 1 super candy per copy, or a wildcard while no super joker is owned | 4 |

## 3. Planner calls (Austin can overrule)

- **P1 Jelly pay does not grow with copies.** Extra copies raise the chance only. Farmer copies scale both, and this is the weaker one.
- **P2 (departs from the ticket, Austin to confirm) The Jelly boss's own layers pay 4, not 10.** The ticket names one number, 10. Farmer pays 10 instead of 25 for them, because the boss hands them out. Same ratio.
- **P3 Any layer pays,** whoever laid it, as with Farmer. Layers do not remember their source.
- **P4 The color starter rolls on every wave,** cascades included, like Crystallize. Step 5 measures it, because Magnet ran away that way (#451).
- **P5 "Neighbouring"** means up, down, left or right of a cell of the match, and still on the board after the pop.
- **P6 The printed color stays after a purchase** until the row is rerolled, so the player can buy several copies of it in one visit.
- **P7 The other 40%** is shared evenly by the colors not owned. With several colors owned, the 60% is split by copies: 3 red and 1 blue print red three times as often as blue. With all six owned, an owned color always prints.
- **P8 (departs from the ticket, Austin to confirm) Super Starter stops at 4 copies,** and its card then leaves the row, like Bedrock, Seedbed and Glassworks. The ticket sets no limit. Wild candies too close together leave no quiet place for the next one.
- **P9 A color past 90% (8 copies) can still be bought** and says "(max)", like Blast today.

## 4. Saved data

Two new values. No `SAVE_VERSION` bump: a save without them loads as "none owned" and "no color printed yet".

**Copies per color: `RunData.color_starter_copies`,** an Array of 6 whole numbers, indexed by candy color.

- It is the **only** record of owned Color Starters. `upgrade_counts` never holds a `color_starter` key, so the two cannot disagree. `upgrade_count("color_starter")` returns the sum, which keeps price, status and row code unchanged.
- `add_upgrade(id, color = -1)` and `buy_upgrade(id, color = -1)`: for `color_starter` they add 1 to that color; an invalid color is rolled. Other ids ignore the argument.
- Saved through `SAVED_FIELDS` and loaded through `SAVE_SPECIAL_LOAD`. `_load_color_copies(raw)` always returns 6 ints: a non-array gives zeros, extra entries are dropped, missing ones are 0, a non-number is 0, and each is clamped to 0..16 (JSON numbers are floats). The clamp keeps the price a valid number: at 100 copies in total `cost_of` overflows and the price turns negative, and 6 x 16 is 96. Copies past 8 of one color change nothing, so a real player loses nothing.
- The `upgrade_counts` loader skips a `color_starter` key, so a hand-edited save cannot create a second record.
- `start_new_run()` sets six zeros.

**The printed color: key `upgrade_color` in `_shop_state`,** an int, -1 when no Color Starter is in the row.

- `Shop.current_upgrade_color` holds it. `set_shop_state` gets a last argument `upgrade_color: int = -1`.
- One new function, `Shop._roll_upgrade_row()`, sets the ids and the color together. It replaces the three `Upgrades.roll_row()` calls in `Shop.gd`: fresh shop, old save without a row, reroll.
- Restore: when the saved ids contain `color_starter`, take the saved color if it is a valid candy color. Otherwise roll one and save it at once (the `padded` path that joker colors use), so a second reload cannot reroll it. Set the color in the same block as the ids, before any `_save_shop_state()` in `_ready` can write -1 over it.
- `advance_round()` and `start_new_run()` already clear `_shop_state`.
- `Upgrades.roll_color(copies, rng = null)` draws from its own generator, like `RunData.roll_printed_color`.

A mid-round save needs nothing new: jelly, colors, supers and wildcards on the board are saved already, and round-start effects run on a fresh round only, before `_save_mid_round()`.

## 5. Steps

Each step ends green (boot, unit, scenarios) and is its own commit. Every step adds its new stats to `RunData.stats_new()`, or the scenario runner rejects the `expect` keys, and raises the starter count that `_test_growth_upgrades` pins at 6 (to 7, 8, then 9).

### Step 1: Jelly Starter

- `scripts/Upgrades.gd`: the id, a catalog entry (`KIND_FLAT_CHANCE`, `"per": "match"`), `FLAT_CHANCES` `[0.10, 0.05]`, constants `JELLY_STARTER_PAY` 10 and `JELLY_STARTER_BOSS_PAY` 4.
- `Board._apply_growth_upgrades`: per group, `_flat_upgrade_hits(UPGRADE_JELLY_STARTER)` adds a layer under every cell of the group through `_jelly_set`, up to `RunData.JELLY_MAX_LAYERS`, keeping the boss count. It runs after the wave's peel, so no wave peels its own layer. Refresh the overlay once. Stat `starter_jelly`.
- `Board._apply_jelly_starter_pay(layer_cells, wave)`, called right after `_apply_jelly_farmer_pay` under the same `not matchless_wave` check: counts with `_peel_preview`, pays with `_add_chips(wave, pay, "jelly_starter")`. Stat `starter_jelly_pay`. Farmer's function stays as it is, so with both owned a layer pays both.

### Step 2: Super Starter

- `Upgrades.gd`: the id, `KIND_STARTER`, `max_copies` 4, a status line through `_build_status`.
- `Board._place_starting_super` splits: `_quiet_candy_cell()` finds the cell, and the callers mark it. The Early jokers must draw the same random numbers as today.
- `Board.super_starter_round_start()`: per copy, list the shapes in `STARTING_SUPERS` that have an owned joker (`RunData.get_jokers_for_shape`, so a Mirror's copy counts). With one or more, place a super of a random one through the shared code, carrying those jokers. With none, `set_wildcard(true)` on the quiet cell, then `_break_ready_matches()`. Stats `starter_supers`, `starter_wildcards`.
- `Main._ready` and `Scenarios.apply_round_start`: call it after `place_starting_supers` and before `glassworks_round_start`.

### Step 3: Color Starter, data and shop

- `RunData.gd`: section 4.
- `Upgrades.gd`: the id, catalog entry, `color_chance(copies)`, `roll_color(copies, rng)`, `OWNED_COLOR_SHARE` 0.60. `status_line(id, owned, color = -1)`: in the shop "Owned: 3 (1 of this color) · 20% per match (next: 30%)"; without a color, each owned color with its chance.
- `Shop.gd`: section 4, the color icon next to the card's name (`GameUI.shape_icon_bbcode`), the color's name in the tooltip and the "Purchased" line, and the color passed to `buy_upgrade`.
- `Upgrades.owned_lines`: one icon and count per owned color. The hover text is plain text (`[hint]` takes no icons), names colors with `GameUI.shape_name`, and says when a color does nothing this round because of Blackout.
- `PlaytestBoot.gd`: `upgrades=color_starter:5` sets the color, like `jokers=paint:5`, and the printed summary lists the copies. `Scenarios.gd`: key `color_copies` `{color: copies}`.

### Step 4: Color Starter, effect

- `Board._apply_growth_upgrades`, last per group: for each color with copies, skip it when it is the Blackout color, then roll `color_chance` (`upgrade_chance_override` forces it). On a hit take a random cell from `_paint_eligible_cells(color)` that is next to the group and not repainted this wave, `set_type`, `play_convert`. Stat `color_repaints`. No random number is drawn without a copy.
- `_paint_eligible_cells` is Paint's own rule, which is what the ticket asks for: no super, wildcard, bomb, cotton candy, stone, glass or Blackout candy.
- It runs before gravity and inside the cascade loop, so a match it completes is popped by the next pass and the deadlock check at the end covers it. Nothing new is needed for either.

### Step 5: numbers, texts, close out

- Measure with copies of both `test-results/407/magnet_sim.gd` and `magnet_sim_body.gd` in `test-results/485/`. The body knows jokers and items only, so its loadouts must also pass `upgrades` and `color_copies` to `Scenarios.apply_setup`. Loadouts: no upgrade; Color Starter with 1 and 3 copies of one color, and 3 colors with 1 each; 1 copy next to a Magnet; Jelly Starter 1 and 3; Super Starter 1. **Rule:** if 1 copy of a color raises the score by more than 25% early, or 3 copies of one color by more than 60% late, cascade waves roll at `BLAST_CASCADE_FACTOR` (a quarter), as Blast does. That changes the ticket's odds, so the same commit updates the card text, the tests and `docs/grill-decisions.md`, reruns unit and scen, and the PR says so. Put the numbers in the PR either way.
- Glossary: "Printed color" also covers the Color Starter card. `docs/grill-decisions.md` records P1 to P9 as hive choices.
- Synergy pass (section 7), CLAUDE.md, changelog fragment, `/wrapup`, PR.

## 6. Scope

In: `scripts/Upgrades.gd`, `Board.gd`, `RunData.gd`, `Shop.gd`, `Main.gd` (one line), `Scenarios.gd`, `PlaytestBoot.gd`, `GameUI.gd` (glossary), `tests/suite.gd`, `tools/scenario_suite.gd`, `changelog.d/`, `CLAUDE.md`, `README.md` if `/wrapup` changes it, `docs/grill-decisions.md`, `test-results/485/`, this plan. `PlaytestBoot.gd`, `GameUI.gd` and the docs are not in the ticket's Touches list; note that in the claim or PR.
Out: boosters for these three (#486), Jelly Farmer, Paint and Magnet changes, new art, `.tscn` files, `RunData.has_super_source` (a starting super does not open the Super Activation challenge, as with the Early jokers).

## 7. Verification map

Run surface: local only, plus CI. Commands: **boot** `godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Failed to load script"` (prints nothing); **unit** `godot --headless --path . -s tests/run.gd`; **scen** `godot --headless --path . -s tools/scenario_runner.gd -- --all`. This worktree has no `.godot` folder yet, so run `godot --headless --path . --import` first. A later edit to `Board.gd`, `Upgrades.gd`, `RunData.gd` or `Shop.gd` invalidates unit and scen evidence. Nothing was run while planning, so there is no candidate evidence. Save output and screenshots in `test-results/485/`; there are no external fixtures.

| Acceptance criterion | Check | Step |
|---|---|---|
| All three show with no jokers owned | unit: with nothing owned the offerable ids are exactly the nine starters, each new one costs 30; runner check `starter_shop`: each card shows and can be bought in the real Shop | 1 to 3 |
| Super starter: wildcard without a super joker, working super with one | unit: 1 to 4 copies with no joker, one shape joker, two shapes, and a Mirror copying one; never on a super, stone, bomb, glass, cotton candy or Blackout candy; no finished match, also next to five Early supers; same Early joker placement for a fixed seed. Scen `super_starter_wildcard`, `super_starter_super` (`round_start`): the swap uses the placed candy, and the super counts in `supers` | 2 |
| Owning red prints red more often; blue still shows and can be bought | unit: `roll_color` with a seeded generator, 6,000 draws: about 1 in 6 each with none owned; 60% red and 8% each other with red owned; 45% / 15% with 3 red and 1 blue; all six owned. Unit: buying blue after red gives [red 1, blue 1] and the third copy's price | 3 |
| Copies survive save and load; a reload keeps the printed color | unit: the save round-trip sentinel for `color_starter_copies`; the bad-data table of section 4, with a row of all maximum values whose price must be positive; a save without the key; a `color_starter` key in `upgrade_counts` is ignored; a new run clears it. Runner check `starter_shop`, through JSON: reopen three times and keep the color; a missing or invalid color is rolled once and then stays; buy, reopen, and both copies and color are kept; a reroll can change the color; a shop without the card saves -1 | 3 |
| Each color rolls its own chance (Hive's choice) | unit, seeded and without the chance override: 1 red and 7 blue over many groups hit about 20% and 80%, so using the total for both fails | 4 |
| Each upgrade has a unit test and a scenario | unit `_test_jelly_starter`, `_test_color_starter`, `_test_super_starter`; scen `jelly_starter_lay`, `jelly_starter_peel`, `color_starter_repaint`, and the two super scenarios | 1 to 4 |
| Synergies | the table below | 1 to 4 |

Also: `text_fit` and `_run_round_look` in `tools/scenario_suite.gd` write `upgrade_counts[u.id]` for every upgrade, which does nothing for `color_starter`. Set `color_starter_copies` there (and a printed color in `text_fit`), and give the fullest bag of the Items-list check a Color Starter in several colors, the widest line. Screenshots: the three cards by day and night, a round start with a super and with a wildcard, a repaint.

| Synergy | Expected, and how it is checked |
|---|---|
| Jelly Farmer | unit: a layer pays 25 per Farmer copy plus 10; both can lay under one match, never above 3 layers |
| Joker Wax, Apprentice, Relay | they replay jokers only; unit: a Wax replay neither lays nor pays twice for the starter |
| Jelly boss | unit: boss layers pay 4 and peel last; laid layers add progress and never raise the target |
| Paint | the same skip rule from the same function; Paint's follow-up cascade rolls the starter like any wave; scen with both |
| Devotion | a repainted candy scores as its new color in the next match; no code |
| Magnet | independent; the simulation includes Magnet with 1 copy of a color |
| Blackout | unit: a copy in the Blackout color draws no random number and paints nothing; Blackout candy is never repainted or made super |
| Super jokers, Echo | the first starter super uses Echo when it has effects; a wildcard is no super and never does; unit |
| Joker Polish | upgrades are not jokers; a Polish used after round start places no extra super |
| Freeze Frame, Drought, Tile Freeze | runner check `starter_cascades`: all three upgrades with chances forced, ten swaps each: no holes beyond Drought's own, no finished match, a valid move |

Human check, after CI is green: Austin plays two rounds with `godot --path . -- --playtest scene=main upgrades=jelly_starter,color_starter:0,color_starter:0,super_starter gold=500`, then opens a shop. Look for: can you see which candy was repainted; is the card's color clear; does Jelly Starter feel worth 30.

## 8. Risks

- **Repaints feed cascades** (P4). Step 5 measures it and names the fallback.
- **Jelly Starter may be too weak.** One copy adds about 3 points a match before a peel is certain. The pay is one constant.
- **Nine starters share three cards,** so each one shows less often. That is Q91, decided.
- **Random number order:** without the new upgrades no new number may be drawn, or seeded scenarios shift.

## 9. Red-team review

One independent review on 2026-12-27, from the ticket, this plan and the code: **PASS**, no blocking finding. Its seven smaller findings are all in the plan above: the price overflow behind the load clamp, a test for each color's own odds, a second direct write to `upgrade_counts`, the simulation's body file, what the fallback must update, P2 and P8 marked as departures, and the stats and starter count each step must update. These edits were not reviewed again.

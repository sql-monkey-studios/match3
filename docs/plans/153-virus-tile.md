# Plan: #153 Virus tile

Status: **Ready to build.** Hive-written in an unattended session, not approved by a person. Independent red-team review: PASS (section 9).

Contract: GitHub issue #153 with its two site answers. 2026-12-23: recolor only, one fixed color per Virus. 2026-12-26: every match has a small chance to turn a random candy into a Virus, with no shop item or joker. The triage note leaves the chance and the recolor timing to this plan.
Base: `main` @ `e0e07f8`. Branch `feat/issue-153-virus-tile`. Anchors are function names, not line numbers.
Sequencing: conflict-risk, the only such ticket open. PR #541 is an older, conflicting version of the glass build, which reached `main` through PR #544; it should not merge. Merge `origin/main` again before opening the PR.
Red-team: required, the ticket adds saved board data (section 4).

## 1. Intent

Now and then a match leaves a Virus on the board: a candy with a spiky rim, in its own color. When it pops, the candies next to it take that color. The player can see it and choose when to set it off.

## 2. The rules

| Rule | Value |
|---|---|
| Chance | 5% per match group, cascade waves included (`Board.VIRUS_CHANCE`, `@balance`) |
| Which candy | a random plain candy anywhere on the board |
| Color | the color of the candy it was; it never changes while it is a Virus |
| When it spreads | the moment it pops, whatever pops it |
| What it recolors | the candies directly up, down, left and right of it (up to 4) |

## 3. Hive's choices (Austin can overrule)

- **V1 Chance 5%.** The #485 simulation measured about 30 match groups in a 16-swap round, so this is about 1.5 Viruses a round. Step 4 measures the real effect.
- **V2 It spreads when it pops, not when it appears.** Spreading at once would put five candies of one color in a plus shape, which is a finished match almost every time: a random free clear the player never decided on.
- **V3 Four neighbours, not eight.** With eight, even an ordinary line of three with a Virus in the middle leaves three candies of its color above and three below, both finished matches. With four, an ordinary match usually leaves only a good start for the next one.
- **V3a A Virus that pops alone does set off a match.** Its left, right and upper neighbours take the color, and the upper one falls between the other two: three in a row, for every interior cell the reviewer tried. That happens with a Cherry Pick, a bolt or a glass shard. Kept on purpose: aiming an item at a Virus is a choice, and it costs the item.
- **V4 What it skips** is what Paint skips: supers, wildcards, bombs, cotton candy, stones, glass and Blackout candy. It also skips other Viruses.
- **V5 "Fixed color" means recoloring ends it.** Paint, Color Starter and other Viruses skip a Virus. Anything else that gives it another color (Magnet, Transmute, Color Convert, a shuffle) turns it back into an ordinary candy. A shuffle that happens to roll the same color, or that skips it because it is frozen, leaves it a Virus. A Magnet or a Transmute in the wave that matches a Virus can recolor it before it pops, and then it spreads nothing.
- **V6 A Virus used up by making a super candy still spreads.** It was matched, so the player expects it.
- **V7 No limit on how many are on the board.** Candies pop far faster than Viruses appear.
- **V8 The name "Virus" and the look are placeholders.**

## 4. Saved data

One optional key per board cell: `"vi": true`, written by `Board.serialize` only for a Virus and read by `Board.deserialize`. The color is the cell's `"t"`, already saved. No `SAVE_VERSION` bump: an old save has no key and loads without Viruses. An older build ignores the key.

`deserialize` calls `set_virus(true)` last, next to `set_glass`, so bad data (a Virus on a stone, bomb, cotton candy, super, wildcard or glass candy) is refused and the tile loads as what it is. A Virus never outlives its round, because the board reloads each round.

## 5. Steps

Each step ends green (boot, unit, scenarios) and is its own commit.

### Step 1: the tile

- `scripts/Tile.gd`: `is_virus` and `set_virus(on)`. It refuses to turn on for a super, wildcard, stone, bomb, cotton candy or glass candy. `mark_super`, `set_wildcard(true)`, `set_stone(true)`, `set_bomb(true)` and `set_cotton_candy(true)` clear it. `set_glass(true)` refuses a Virus.
- `set_type(t)`: when `t` differs from `type`, clear `is_virus` (V5). One place covers every recolor and shuffle, present and future.
- Art in `_draw`, in the plain-candy branch: eight short spikes with round tips behind the candy, and two dark dots on it. The candy's shape and color stay readable. Lines and circles only, no glyphs. It does not move, so `_wants_process` and `_animate` stay as they are. Keep clear of the corner marks: shiny and jelly top-right, charged top-left, seed bottom-left, freeze bottom-right.
- `Board._is_bare_candy`: also false for a Virus. That makes Paint, Color Starter, new glass, Refraction, hatched and starting supers and Super Converter pass over it, with no further edits.
- `Board.serialize` / `deserialize`: section 4.

### Step 2: appearing

- `Board.gd`: `const VIRUS_CHANCE = 0.05`, `static var viruses_on := true`, `var virus_chance_override := -1.0` (board_state key `virus_chance`, read in `deserialize`, never saved), and `_virus_rng`, a `RandomNumberGenerator` of its own, randomized in `_ready`.
- **Never call the global `randf()` or `randi()` or `shuffle()` for this.** The Virus is in every game, so a global draw would shift every seeded scenario and simulation.
- `_roll_viruses(groups)`, called in `_resolve_cascade` right after `_apply_growth_upgrades`, not inside it. Per group: one roll; on a hit, a random cell from `_free_candy_cells()`; nothing when there is none. A stone slam or Spark Touch wave has no groups and rolls nothing. Stat `viruses`.
- Signal `virus_appeared`, emitted once per wave. `Main._on_virus_appeared` sets the hint: "A Virus! When it pops, the candies next to it take its color." It does nothing when `round_over`.
- `viruses_on = false` is set once at the start of `tests/suite.gd` `run()` and `tools/scenario_suite.gd` `run()`, so no old check meets a stray Virus. An override of 0 or more wins over it. `tests/suite.gd` `run()` first keeps the value it found, so a test can check what ships.
- The scenario runner sets `board._virus_rng.seed = SEED` wherever it seeds the swap, and the new runner checks do the same, so a failure can be replayed.

### Step 3: spreading

- `Board._pop_matches` is the one place every pop goes through: matches, blasts, bolts, Void, items, hatch explosions and bomb blasts. Collect the Viruses among `cells` in its loop, **before** the `keep_plan` skip (V6), and clear the flag as each is collected, so a hatch explosion later in the same wave cannot spread the same one twice.
- After the loop has emptied the grid cells and before the first `await`, call `_spread_viruses(found, keep_plan)`. `found` is `[cell, color]` pairs in the order of `cells`. For each: the four neighbours that are in `_paint_eligible_cells(color)`, not in `keep_plan` and not yet recolored by this call get `set_type(color)` and `play_convert`. Stat `virus_recolors`.
- It must run before the `await`: `_damage_jelly_for_consumable` calls `_pop_matches` without waiting.
- Finished matches need nothing new. In a cascade the loop looks again. Items always cascade afterwards. Bomb blasts end in `_break_blast_matches`; add Viruses to its `special` list, so it re-rolls plain candies before it ends a Virus.
- The Blackout sweep pops only Blackout-colored candy, which is never a Virus, so no spread is expected there.
- Barrel Roll pushing a Virus off the board is not a pop, so it does not spread.

### Step 4: numbers, texts, close out

- `RunData.stats_new()`: `viruses`, `virus_recolors` (added with steps 2 and 3, or the runner rejects the `expect` keys).
- Glossary entry "Virus" under Tiles, with the term added to `_test_glossary`: "A candy with spikes that a match sometimes leaves on the board. When it pops, the plain candies directly next to it take its color. Giving it another color turns it back into a normal candy."
- Measure with copies of `test-results/485/magnet_sim.gd` and `magnet_sim_body.gd` in `test-results/153/`. Loadouts, set through `Board.viruses_on`: off, on; Magnet off, on; Color Starter x1 off, on. 600 seeds each, both configs. Seed `_virus_rng` from the round's seed, and change the report to compare each "on" with its own "off" (today it compares every row with the first). **Rule:** with nothing owned, on against off may raise the mean score by at most 10% in config A and 15% in config B. Over that, set the chance to 3%, measure again and update V1, the tests and the PR text. If 3% is still over, take the highest whole percent that passes. The numbers go in the PR either way. Score targets do not change.
- `docs/grill-decisions.md` records V1 to V8, V3a included. CLAUDE.md note, changelog fragment, `/wrapup`, PR with the synergy table.

## 6. Scope

In: `scripts/Tile.gd`, `Board.gd`, `RunData.gd` (two stats), `Main.gd` (hint), `Scenarios.gd`, `GameUI.gd` (glossary), `tests/suite.gd`, `tools/scenario_suite.gd`, `docs/grill-decisions.md`, `CLAUDE.md`, `changelog.d/`, `test-results/153/`, this plan. `CandyArt.gd` only if the spikes need a shared shape. `RunData.gd`, `Main.gd` and `GameUI.gd` are not in the ticket's Touches list: post that on the issue before editing.
Out: any shop item, joker or upgrade for Viruses; copying a candy's kind or power; score, gold or win-condition credit for a recolor; a new sound; `.tscn` files; changes to Paint, Magnet or Color Starter.

## 7. Verification map

Run surface: local only, plus CI. Commands: **boot** `godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Failed to load script"` (prints nothing); **unit** `godot --headless --path . -s tests/run.gd`; **scen** `godot --headless --path . -s tools/scenario_runner.gd -- --all`. This worktree has no `.godot` folder yet: run `godot --headless --path . --import` first. All use the real game code; there are no external fixtures. A later edit to `Board.gd`, `Tile.gd` or `BoardConsumables.gd` invalidates unit and scen evidence, and an edit to the chance or the spread invalidates the simulation. Nothing was run while planning, so there is no candidate evidence. Save output and screenshots in `test-results/153/`.

New scenario keys: `viruses` (cells that hold a Virus) and `expect_viruses_min` (at least this many on the settled board).

| Criterion | Check | Step |
|---|---|---|
| Every match can leave a Virus, with nothing owned | unit: the value of `viruses_on` kept before `run()` turned it off is true; with it on, no override and a seeded `_virus_rng`, 4,000 groups hit about 5%; chance 1 with 3 groups makes 3; chance 0 makes none. Scen `virus_appears` (chance 1): `viruses_min` 1. Runner check `virus_live`: `viruses_on` true, no override, seeded, swaps in the real Main scene until `viruses` is at least 1, at most 100 match groups; then it turns `viruses_on` off again | 2 |
| It lands on a random plain candy | unit: a board with one plain candy and one of each other kind always picks the plain one; a board with none gives no error and no Virus | 2 |
| Recolor only, in its one color | unit: the four neighbours take the color and keep shiny, charged, frozen, jelly and seed; the diagonals do not change; each kind in V4 is untouched; at a corner; two Viruses sharing a neighbour recolor it once. Scen `virus_spread`: match row 7, columns 2 to 4, Virus at (4,7); `expect_cells` shows its color at (4,7) and (5,7), `virus_recolors_min` 2 | 3 |
| Its color is fixed | unit: `set_type` to another color ends it, to the same color does not; Paint and Color Starter never pick it; after a shuffle every Virus left still has its first color | 1 |
| Every pop spreads it, once | unit: `_pop_matches` with the Virus in `keep_plan` (V6), then popped again: one spread. Runner check `virus_routes`: match, Blast, Cherry Pick, Detonator, hatch explosion and bomb blast each raise `virus_recolors` (the stat, since a follow-up match may pop the candies); a Cherry Pick on an interior Virus sets off a match (V3a); Barrel Roll off the board does not spread | 3 |
| It survives save and load | unit, through JSON: a Virus round-trips with its color; a cell without the key has none; `"vi"` on each refused kind loads that kind and no Virus | 1 |
| It can be seen | `candy_redraw` steps "a virus" and "cured", no moving parts. Screenshots by day and night: all six colors, and with shiny, charged, frozen and jelly | 1 |
| Boards stay sound | runner check `virus_boards`: chance 1, ten swaps each on a plain board, with Freeze Frame, and under Drought, Blackout, Minefield and Gravity Shift: no hole beyond Drought's own, no finished match, a valid move, no Blackout-colored recolor | 3 |
| Old seeded results do not move | unit: `_roll_viruses` and `_spread_viruses` leave the next global `randi()` unchanged. All old scenarios pass with no expected value edited | 2, 3 |
| Not a power spike | the simulation and rule in step 4 | 4 |
| The player is told what it is | `_test_glossary`; runner check in `virus_boards`: the hint shows when a Virus appears | 2, 4 |

| Synergy | Expected, and how it is checked |
|---|---|
| Magnet, Transmute | can recolor a Virus, which ends it; unit through `set_type`; Magnet is in the simulation |
| Color Hoarder, Connoisseur, shape boosts, Devotion | see the new colors in later matches; no code |
| Super jokers | V6; the new super is not a Virus; unit |
| Echo, Mirror, Polish, Relay, Wax, Apprentice | replay jokers only, so they never roll or spread; no code |
| Reckless, Free Lookahead, Mult Lock, Stonks | no direct link: a matchless swap has no group and rolls nothing; unit for no groups |
| Collect Color, Rainbow | a recolor gives no credit; the candy counts in its new color when it pops; unit |
| Tile Freeze | a frozen candy can be recolored and a Virus can be frozen; unit |

Human check, after CI is green: Austin plays two rounds. `virus_spread` opens with `godot --path . -- --playtest scenario=virus_spread`. Look for: do you notice the Virus; is its color clear; is it fun to line up; does it appear too often; does a Cherry Pick on one feel too strong.

## 8. Risks

- **It is in every game,** so a mistake reaches everyone. `viruses_on` is also the off switch.
- **Recolors feed cascades,** as Magnet's did (#451). Step 4 measures it.
- **The simulated player does not aim for Viruses** and has no items, bolts or glass, so it never shows the free match of V3a. A planning player gains more than it shows. Count V3a in the human check.
- **`set_type` ends a Virus:** code that sets a type for a moment and puts it back would lose it. Today only `_clears_as_wild` does that, at round start, when there are none.

## 9. Review record

Red-team: two passes by a fresh-context reviewer. The first blocked (shipped default untested; wrong reason for V3); both fixed. The second passed with these build notes, which the implementation follows:

- **W4** The rate check rolls in small batches and clears the Viruses between them, then adds up the total (one board holds at most 64).
- **W5** `virus_live` and `virus_boards` seed `_virus_rng` once before their loop, never per swap. `virus_live` raises `moves_remaining` and the target score, or plays several rounds, so it can reach 100 match groups.
- **M5** `virus_appears` uses `expect_viruses_min`.
- **M6** The lone-pop match is asserted through the `big_pop` stat (at least 3), not `cascades`.
- **M7** A bolt or glass shard popping a Virus is accepted as luck (V3a covers aimed items by cost; these have none).
- **M8** A blast-match case holding a Virus and plain candies expects the Virus to survive.

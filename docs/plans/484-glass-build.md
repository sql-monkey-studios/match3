# Plan: #484 Glass build

Status: **WAITING for Austin's approval.** Nothing is built.

Contract: GitHub issue #484, from grill round 7 (Q92, Q93, Q98, Q102). Four answers from Austin on 2026-12-26 change it. They go into the ticket when this plan is approved:

- **A1 The chain booster also scores.** Every shell that shatters scores 20 points per copy, next to the 2 extra shatters per move. As written, the card did nothing for most builds (section 2).
- **A2 Fine Crystal** is +1x per copy, up from +0.5x: glass scores 3x with one copy, 4x with two.
- **A3 Refraction** is 20%, +10% per extra copy, at most 4 copies (50%). The ticket had 15%, +5%.
- **A4 A fourth booster** starts each round with 3 glass candies per copy, for 45.

Base: `main` @ `5f0686d`. Branch `feat/issue-484-glass-build`, worktree `.claude/worktrees/484/match3`. Anchors below are function names, not line numbers.
Sequencing: conflict-risk, and the only one in flight. #485 waits for it. #536 changes the Geode card in `Items.gd`; this plan leaves that card alone.
Red-team: not required (no saved fields, see section 6), and not done.

## 1. Intent

Stones are a burst and seeds are a slow garden. Glass is the chain: one swap breaks a shell, its shards break the next, and what the shards do not break they turn into more glass. Crystallize or the Glassblower joker opens it, four boosters grow it.

## 2. What the simulation says

Throwaway simulation (8x8, 6 colors, 16 swaps, 100 to 150 rounds a row). The player takes the match with the most glass in it. Points are before cascade and joker multipliers; a round without any upgrade scores 834. Expect a few percent of noise.

| Owned | Shatters a round | Most in one move | Points | One of each, ticket's numbers | One of each, this plan |
|---|---|---|---|---|---|
| Crystallize | 1.9 | 3 | 918 | +2% | +31% |
| Glassblower | 6.5 | 7 | 1061 | +8% | +57% |
| Crystallize x3, Glassblower, Shard Seeker | 13.4 | 10 | 1473 | +14% | +101% |

What one copy of each adds, for the three builds above:

| Booster | Crystallize | Glassblower | Bigger build |
|---|---|---|---|
| Fine Crystal, +1x | +2% | +6% | +9% |
| 2 more shatters only (the ticket) | 0% | 0% | 0% |
| the same with 20 points a shatter | +4% | +12% | +13% |
| 3 glass at round start | +11% | +10% | +9% |

- Without Refraction, the limit of 10 shatters is reached in about 1% of rounds. That is why A1 gives the card a second effect.
- Refraction was simulated alone at 15% (0%, +4%, +13%) and 30% (+1%, +8%, +39%); A3 lies between. It needs glass around it, so it is a late buy.
- Paying more for each shatter in a row was tried and dropped: a deep build went from 5,900 to 82,000 points.

## 3. The upgrades

Names are placeholders. Gate for all four: `requires_any_upgrade: ["crystallize"]`, `requires_any_joker: ["glassblower"]`. All numbers are `@balance`.

| Name, id | Effect | Price | Limit |
|---|---|---|---|
| Fine Crystal, `fine_crystal` | glass scores 1x more per copy, on top of 2x | 45 | none |
| Refraction, `refraction` | a shard has a 20% chance (+10% per extra copy) to turn the candy it hits into glass instead of popping it | 90 | 4 |
| Shatterstorm, `shatterstorm` (the ticket's Chain Limit) | every shatter scores 20 points per copy; 2 more shatters allowed per move per copy, on top of 10 | 90 | 5 |
| Glassworks, `glassworks` | each round starts with 3 glass candies per copy | 45 | 4 |

## 4. Planner calls (Austin can overrule)

- **P1 The name Shatterstorm.** "Chain Limit" reads like a restriction, and the game's texts already use "chain reaction" for cascades.
- **P2 A refracted candy is not cleared.** It scores nothing, counts for no goal, and does not water a seed, peel jelly or hit a stone. It becomes glass after the wave's pops, so it can only shatter in a later wave. If something else in the same wave clears it (a blast, a bolt), it pops as the plain candy it was.
- **P3 What can be refracted:** a plain candy, shiny and charged ones included. Glass, stones, supers and wildcards are hit as today, and so is a candy on a seed, because the shard should water the seed. Blackout candy takes no shell, so a shard that may hit it pops it as today.
- **P4 Shatterstorm's points** go through the multipliers of the wave the shell broke in, like Dense Ore and Harvest: they count for Wave Score and Cascade Score, show in the Last wave view, and never use up First Strike. Shells past the limit score nothing extra.
- **P5 Glassworks** puts its glass on random plain candies as the last step of the round start, after the starting supers, so nothing replaces it.
- **P6 Limits:** Shatterstorm stops at 5 copies (20 shatters a move), Glassworks at 4 (12 glass, a fifth of the board).
- **P7 The Glassblower's mult** counts every shatter, so this build fills it faster. Its shared limit of +3.0 stays, which keeps that safe.
- **P8 The Geode does not open the build.** The ticket names Crystallize and Glassblower only.

## 5. Steps

Each step ends green (boot, unit, scenarios) and is its own commit.

### Step 1: gate, Fine Crystal, Glassworks

- `scripts/Upgrades.gd`: four ids, `KIND_GLASS`, `GLASS_GATE_JOKERS`, `GLASS_GATE_UPGRADES`, catalog entries, prices, limits. Status lines go through `_build_status` with a `GLASS_STATUS` table and `_glass_value`, like the seed build. Refraction is a `KIND_FLAT_CHANCE` with an entry in `FLAT_CHANCES` (`[0.20, 0.10]`) and `"per": "shard"`; that status line must also say "(max)" at a copy limit, which it does not today.
- `scripts/Glass.gd`: pure helpers `score_mult(copies)` and `shatter_limit(copies)`. `SCORE_MULT` (2) and `SHATTERS_PER_MOVE` (10) stay as the base values.
- `scripts/BoardScorer.gd`: `glass_mult(tile)` returns `Glass.score_mult(...)` for glass. Both places that score a candy (`Board._score_wave`, `BoardConsumables._tally`) read it already.
- `scripts/Board.gd`: `glassworks_round_start()`. The "random plain candy becomes glass" loop in `_apply_growth_upgrades` becomes a helper that both use. The helper must draw the same random numbers as today, or seeded Crystallize scenarios shift.
- `scripts/Main.gd`: one line, right after `place_starting_supers` on the fresh-round path and before `_save_mid_round()`, so a reload does not add more.
- `scripts/Scenarios.gd`: `apply_round_start` calls it too, last.

### Step 2: Shatterstorm

- Every place that fills `_glass_budget` with `Glass.SHATTERS_PER_MOVE` reads the limit with the owned copies instead: the field's initial value, `_reset_move_limits`, `_shatter_for_consumable`, and the super branch of Super Cherry Pick in `BoardConsumables.gd`. The initial value matters: it is what a round's first swap uses.
- `_shatter_glass` calls `_add_late(UPGRADE_SHATTERSTORM, cell, points)` for each cell in `res.shattered`. `LATE_STATS` gets the stat `shatter_points`. Both callers of `_score_late` run after the shatters, so the points land in the same wave or item use.

### Step 3: Refraction

- `Glass.resolve` gets one more optional argument, `refracts: Callable(Vector2i) -> bool`, asked only when a shard has picked a cell that is not glass. On true the cell goes into a new `refracted` list instead of `hits`. It keeps its flight path, and no other shard may pick it. Without the argument nothing changes, random numbers included.
- `Board._shatter_glass` passes it only while Refraction is owned: the cell is refractable (P3) and `_flat_upgrade_hits(UPGRADE_REFRACTION)` hits.
- Refracted cells wait in `Board._refracted` and are added to `blocked`, because `_shatter_glass` can run several times in one wave. `_place_refracted()` then puts the shells on the candies still there (`spawn_glass`, a sparkle, stat `refracted`) and empties the list. It is called right after the main `_pop_matches` in `_resolve_cascade`, and first thing in `_damage_jelly_for_consumable`, which every item that breaks glass already calls after its pop.

### Step 4: texts, numbers, close out

- Texts: Crystallize and Glassblower say glass scores double "(more with Fine Crystal)"; the glossary's glass entry names the base numbers and that upgrades raise them. Shard Seeker's card says glass comes from Glassblower and Geode; add Crystallize.
- Round stats `refracted`, `shatter_points`, `glassworks_glass`, `shatter_best` (most in one move). The Feedback report adds ` glass<shatters>/<refracted>/<most in a move>`, next to the slam and seed notes.
- `docs/grill-decisions.md` records A1 to A4. Synergy pass (section 7), CLAUDE.md (also its stale line that seeds are only saved mid-round, from the review of #534), changelog fragment, `/wrapup`, PR.

## 6. Scope

In: `scripts/Upgrades.gd`, `Glass.gd`, `Board.gd`, `BoardConsumables.gd` (one line), `BoardScorer.gd`, `RunData.gd` (round stats, the report note), `Main.gd` (one line), `FeedbackOverlay.gd` (one line), `Scenarios.gd`, `GameUI.gd`, `Jokers.gd` and `Items.gd` (texts), `tests/suite.gd`, `tools/scenario_suite.gd`, `changelog.d/`, `CLAUDE.md`, `docs/grill-decisions.md`, `test-results/484/`, this plan.
Out: starters (#485), new jokers, Crystallize's odds, the Shard Seeker's effect, the Geode card (#536), glass art, `.tscn` files.
**No saved fields:** owned upgrades and glass on the board are saved already. `_glass_budget`, `_late_points` and `_refracted` only live while a move plays, and a round is never saved then.

## 7. Verification map

Commands: **boot** `godot --headless --path . --quit 2>&1 | grep -E "SCRIPT ERROR|Failed to load script"` (prints nothing); **unit** `godot --headless --path . -s tests/run.gd`; **scen** `godot --headless --path . -s tools/scenario_runner.gd -- --all`. Run them side by side. A later edit to `Board.gd`, `Glass.gd`, `BoardScorer.gd` or `Upgrades.gd` invalidates unit and scen evidence.

| Contract item | Check | Step |
|---|---|---|
| The boosters show with Crystallize or Glassblower, never otherwise | unit: `offerable` for all four ids with nothing, Crystallize, Glassblower, and only a Geode or a Shard Seeker | 1 |
| Glass scores 3x with one Fine Crystal, 4x with two | unit: `glass_mult` at 0, 1, 2 copies, a plain candy stays 1x; the same through a wave and through Cherry Pick; scen `glass_fine_crystal` | 1 |
| Glassworks | unit: 3 per copy, never on a super, stone, bomb, wildcard or Blackout candy, stops when no plain candy is left; scen `glass_glassworks` (`round_start`); runner check `glass_build`: a round saved and loaded again has the same glass, not more | 1 |
| At most 12 shatters a move with one Shatterstorm, and 10 without | unit: `shatter_limit` at 0 to 6 copies; scen `glass_shatterstorm` on a board full of glass, on the round's first swap (`shatters` 12 exactly); `glass_chain_cap` stays at 10 | 2 |
| A board full of glass still settles | runner check `glass_build`: every cell glass, all four boosters at their limit, Shard Seeker x2, ten swaps: each settles, no empty cell, no finished match left, at most 20 shatters a move; its time is printed | 3 |
| Every shatter scores 20 per copy | unit: two shells give 40, two copies 80; First Strike unused; the wave's lines add up; Dense Ore and Harvest tests keep every expected value; an item's shatter scores too; shells past the limit give nothing | 2 |
| A refracted candy stays as glass, does not score, and can shatter in a later wave | unit: with the chance forced it is not in the hits, the score, the color count or the pops, and has a shell afterwards; not picked again when `_shatter_glass` runs a second time in the wave; popped when a blast covers it in the same wave; a later match shatters it; scen `glass_refraction` (`expect_glass`) | 3 |
| Refraction leaves special candies as today | unit: glass, stone, super, wildcard, bomb, cotton candy, Blackout candy and a candy on a seed, each as the only target | 3 |
| Items | unit or scen: Cherry Pick, Detonator, Chromatic Bomb, Sugar Crusher and Super Cherry Pick on glass with the chance forced; `_refracted` is empty after each | 3 |
| No new random numbers without the upgrades | unit: the same seed gives the same `Glass.resolve` result with and without the new argument at chance 0; every existing seeded scenario passes unchanged | 1, 3 |
| Card texts fit | `text_fit` walks every upgrade | 4 |
| Looks right | screenshots in `test-results/484/`: the four cards, a shard turning a candy into glass, a round start with Glassworks | 4 |

Synergies to check: Glassblower (mult growth), Shard Seeker (prefers the new glass), Geode, Stonemason and falling stones (a shard hits a stone as today; a slam that breaks glass scores), Quarry, seeds and Harvest, Jelly Farmer and Layered Jelly, Charger and Lightning (bolts skip glass; a bolt may still pop a candy about to be refracted), Blast, Paint (never repaints glass), Sweet Spot and Devotion, Mult Lock, Collect Color, Rainbow and Big Pop (a refracted candy counts for none), Blackout, Drought, Minefield, Tile Freeze, endless rounds.

Human check, after CI is green: Austin plays two or three rounds with `godot --path . -- --playtest scene=main upgrades=crystallize,crystallize,glassworks,refraction,shatterstorm gold=500`. Look for: does one swap set off a chain you can follow; is a candy that turns to glass clearly different from one that pops; is Fine Crystal worth its price next to the others.

## 8. Risks

- **Deep builds are strong.** Crystallize x3, Glassblower x2, Shard Seeker x2 and three of each booster make about 22,000 points a round in the simulation, before multipliers, against a goal of 16,000 in ante 8. Three of each booster alone cost about 1,280 coins. Shatterstorm's 20 points are nearly half of that and are the first number to lower.
- **Refraction feeds itself.** At 50% a shatter makes about one new glass candy, and more with a Shard Seeker. The limit per move ends every chain, and the copy limit keeps the odds at 50%.
- **RNG order:** a run without the new upgrades must draw no new random numbers, or seeded scenarios shift.
- **Speed on the web build:** up to 20 shatters a move instead of 10. The shards are drawn in one node, so the cost should be small; the `glass_build` check prints its time.

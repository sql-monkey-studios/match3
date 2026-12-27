# Grill decisions

The hive's grill log. Every settled answer from a grilling session goes here, in order, one line per question, keeping the owner's wording where it was recorded. Read it, and the issues it links, before asking a grill question, so nothing is asked twice (`docs/agents/hive.md`, "Grill results go to the repo at once"). The triagemaster turns newly settled decisions into tickets on its next triage pass.

New rounds go at the bottom with the next round number. Questions are numbered across the whole log (Q1, Q2, ...).

Rounds 1 to 4 were written into this log on 2026-11-25, after the fact. They come from the decision sections of the issues each session filed and from the sessions' own summaries. Quoted text is Austin's recorded wording; the rest is the decision as the issue records it.

Open questions that need a human are listed on the decisions issue #190, which the hive hub's Decisions panel reads. Per-piece tuning numbers live in each issue's "Open questions" section.

## Grill round 1: 2026-11-13, game review (Austin)

Source: a full game review, then a grilling session. Tickets #82 to #93 (all shipped) and #84 (still open).

- **Q1 Failed round:** keep permadeath, no change. (#83)
- **Q2 Economy and catch-up income:** deferred to its own design discussion and ticket set. Austin: "economy needs its own separate set of fixes." (#84)
- **Q3 Work order:** refactors first, one conflict-risk change in flight at a time: save system (#88), then the win-condition table (#89), then the consumables extraction (#90), then content fixes (#82), then balance (#83), then the phase 5 features (#91 to #93).
- **Q4 Lucky Spawn voucher:** drop it from the offer pool for now and keep the id. Old saves that own it must still load. (#82)
- **Q5 Mult Lock:** lock to `max(current, ~1.5 + depth × 0.25)` so it can never lower the multiplier. (#82)
- **Q6 Situational items:** remove all of Antidote, Cotton Spinner, Bomb Diffuser, Blackout Buster and Jelly Solvent; removed ids in old saves migrate cleanly (refund or drop). (#82, Austin's decision comment)
- **Q7 Joker Wax and Apprentice:** rework Streak, Grizzled, Risk Taker and Dual Match so they work with Wax and Apprentice; stop Color Hoarder double-counting on a re-run; Apprentice must not burn its use on a no-op. (#82)
- **Q8 Joker Polish:** give real doubled effects to the jokers where a second dispatch does nothing (row and column clearers, Area Bomb, Color Sweep, Demolisher, Color Bomb, Full Cross, Void, Freeze Frame, Gravity Flip, Buffer). (#82)
- **Q9 Alt win-condition targets:** scale each alt target by ante with a lower exponent than Score, so the alt pick stays a real choice at every ante. (#83)
- **Q10 Flat-chip jokers:** convert some of them to multipliers; which ones and the numbers to be settled in the plan. (#83)
- **Q11 Redundant content:** merge Match Mulligan into Sticky Candy; make Gravity Flip clearly different from Gravity Wedge; make the Cascade Boost voucher stack differently from the Cascade Bonus item; fix the Reckless and Buffer anti-synergy. (#83)
- **Q12 Repeat-pick penalty:** show the `1 + 0.5 × picks` factor on the RoundIntro card with a tooltip, ASCII or Latin-1 text only. (#91)
  - *Amended by #342: there is no repeat-pick penalty any more, so nothing to show.*
- **Q13 Color Sense:** replace the consumable with a passive hint that highlights the best swap after about 10 seconds idle, on by default with a setting to turn it off. (#92)
- **Q14 Boss preview and Crystal Ball:** show the ante's boss for free at the start of each ante; Crystal Ball becomes a boss reroll. (#93; shipped as once per run in #105)

## Grill round 2: 2026-11-14, plan approvals for #82 and #83 (Austin)

Source: Austin's answers to the open questions in the agent-drafted plans, recorded as "[APPROVED PLAN 2026-11-14, Austin]" comments on #82 and #83.

- **Q15 Mult Lock floor:** floor at lock time and let the live multiplier exceed the lock later (`max(lock, live)`). (#82)
- **Q16 Freeze Frame and Polish:** stays in `POLISH_EXCLUDED`; playtest it first, and file a separate bug if it leaves empty cells after a cascade. (#82)
- **Q17 Polish footprints:** accepted as drafted (Demolisher 37 cells, Full Cross 28, Color Bomb adds a second colour); tune after playtest. (#82)
- **Q18 Apprentice:** fires on "first match where an on-match joker really fires". (#82)
- **Q19 Alt target table:** "STATS FIRST". Ship always-on round stats (#99) and calibrate the alt-target table from real play; the current linear ramps stay until then. (#83)
- **Q20 Flat-chip conversions:** Score Nuke, Dual Match, Lone Wolf and Color Hoarder move into the capped additive multiplier bucket (raise Dual Match to 2.0 later if it feels weak). (#83)
- **Q21 Buffer and Cascade Boost:** Buffer makes the first matchless Reckless swap per round cost 0; Cascade Boost gives a flat +0.5x per cascade wave without needing Cascade Bonus. (#83)
- **Q22 Gravity Flip:** rotates gravity 90 degrees after every wave. (#83)
- **Q23 Rounding:** Modest Goals and the repeat-pick factor switch from `int()` to `roundi`. (#83)
  - *Amended by #342: the repeat-pick factor is gone; Modest Goals still uses `roundi`.*

## Grill round 3: 2026-11-18, build identity (Austin)

Source: the brainstorming grill. 30 of the 52 jokers are "when a super activates, do X", so builds had few other axes. Epics #110, #115, #121, #126, #129, #134 and #138, each with its pieces as sub-issues.

- **Q24 What the brainstorm solves:** build identity: new axes a build can be about (tiles, geography, color, slot order).
- **Q25 Shop:** builds emerge from the shop, with no shop bias toward tags you already own.
- **Q26 Jokers vs items:** producers are jokers, boosters are items. Anything that puts tiles on the board or scales permanently is a joker; flat boosters are permanent items.
- **Q27 Special tiles:** round-scoped; the board resets every round and nothing carries over.
- **Q28 Scaling jokers:** grow permanently for the run, with no reset on failure.
- **Q29 Downsides:** the only off-build penalty is a score penalty, and it lives only on color payoff jokers.
- **Q30 Seeds:** a cell layer like jelly, locked in its cell while candies fall through. The timer drops by 1 for each wave that clears the seed's cell or an adjacent cell (swaps and cascades alike); a blast counts as one watering. Rarer seeds have longer timers (starting point 6, 10, 15) and a hatch result rolled at hatch time from that rarity's pool; rare seeds can hatch a joker. Pieces: Seed Packets, Gardener, Orchard Keeper. (#110 to #114)
- **Q31 Stone:** a solid block that falls with gravity but can't be swapped or matched; it breaks after 1 to 3 adjacent matches, and a blast or glass shard counts as one hit. Pieces: a stone-producing joker, Quarry, a gold-drop item, a stone that drops a special candy. (#115 to #120)
- **Q32 Glass:** a shell on a normal candy. Matching it scores that tile x2 and shatters the shell; shards pop random adjacent cells, crack stone, water seeds and peel jelly, and a shard that hits glass shatters it too, so chains are possible. Pieces: a glass-producing joker, Glassblower, a "shards seek glass" upgrade. (#121 to #125)
- **Q33 Shiny:** parked for the economy discussion, since shinies are mostly a gold source. (#84)
- **Q34 Jelly build:** one joker lays jelly under matches and another pays for every layer peeled, outside the Jelly boss. (#126 to #128)
- **Q35 Geography:** edge and corner jokers, row and column jokers, and hot cells that stay put for the whole round. No penalty on any of them; each picks one payoff (points per tile, wave mult, swap refunds or tile spawns). Includes Cartographer. (#129 to #133)
- **Q36 Color:** the color is printed on the joker card, rolled when it shows up in the shop. Paint only repaints candies to its color, with no payoff of its own; separate color payoff jokers carry the off-color penalty. (#134 to #137)
- **Q37 Neighbour jokers:** drop the auto-sort so players can reorder joker slots. Mirror copies the joker to its right (never one in `POLISH_EXCLUDED`); Relay fires its right neighbour whenever its left neighbour fires, once per wave. (#138 to #141)
- **Q38 Where ideas live:** retire `FUTURE_IDEAS.md`. Live ideas become `needs-triage` issues (#142 to #173); scrapped ideas become closed `wontfix` issues (#174 to #182). (PR #183)

## Grill round 4: 2026-11-18, chain lightning (Austin)

Source: a follow-up in the same session. Epic #184 with sub-issues #185 to #189.

- **Q39 Chain lightning build:** its own epic. A charging joker makes some refilled candies spawn charged, with a visible spark. (#184, #186)
- **Q40 Bolts:** a charged candy that pops (from a match, a blast or another bolt) fires bolts. Each bolt random-walks to adjacent cells it hasn't hit, diagonals included, popping the candy there, and stops after its chain length or when boxed in. (#185)
- **Q41 What bolts hit:** plain candies only; they skip stone, glass, bombs and cotton candy and leave jelly and seeds alone. Only charged candies chain; plain candies never fire. (#185)
- **Q42 Win credit:** lightning pops score and count toward Big Pop, Collect Color and Rainbow like matched tiles. (#185)
- **Q43 Boosters:** items for +1 chain length per copy, +1 bolt per pop per copy, and a higher charge rate per copy; the charge-rate item only shows up when you own the charging joker. (#187 to #189)

## Grill round 5: 2026-12-08, tester feedback into the hive (Austin)

Source: Austin asked for tester feedback to link back into the hive ("whether that be through the discord server or whatever is easiest"). Ticket #204.

- **Q44 Where feedback lands:** a match3 feedback channel in the existing studio Discord, the pickfight pattern, not a revived Google Sheet or direct GitHub issues.
- **Q45 Path from the game:** the in-game Feedback button posts to a hive-hub endpoint, which posts to the Discord channel with the game context. Nothing secret ships in the itch build, and the hub rate-limits.
- **Q46 What the hive does with a report:** the triagemaster files every report as a `needs-triage` issue linking the Discord message; a dev's check-mark approves it.
- **Q47 Testers for now:** friends playing the itch build; light moderation.
- **Q48 Report contents:** the tester picks Bug / Idea / Balance (maps to the issue label) and writes text, plus the existing FeedbackOverlay Context block (version, ante/round, jokers, items, boss, win condition, round stats). No screenshot yet.
- **Q49 Replies to testers:** none; reports are filed quietly (overrides the "reply with the issue number" part of Q46).
- **Q50 Build split:** post the plan to the triagemaster first, then a claude-hive PR (hub endpoint, Discord post, rate limit) and a match3 PR (Feedback button back on, pointed at the hub). Tommy sets up the Discord channel and bot.
- **Q51 Old pipeline:** the Google Sheet POST and `/tf` stay paused until the Discord path is live, then are retired; old rows stay as history.

## Grill round 6: 2026-12-08, economy and infinite upgrades (Austin)

Source: the economy grill for #84. Today's numbers: start 0g, every unused swap pays 10g (20 swaps a round), interest 10g per 50g held (cap 50), jokers 20-140g.

- **Q52 First lever:** cut leftover-swap pay; it is the biggest gold source.
- **Q53 Leftover pay:** taper: the first 5 unused swaps pay 10g each, every further one pays 1g.
- **Q54 Joker slots:** keep 5; fix gold first and revisit slots after a playtest with round stats.
- **Q55 Catch-up income:** none.
- **Q56 Endless and replayability:** add a shop category of non-joker upgrades that stack without limit, each copy raising the chance (or frequency) of an effect on matches. Austin: "we need to add more to the shop to buy instead of jokers ... upgrades ... that scale infinitely depending how much you buy."
- **Q57 Where upgrades live:** their own "Upgrades" row in the shop, beside jokers and items.
- **Q58 Scaling:** most are a chance per match with a soft cap; some trigger every Nth match instead, depending on the effect.
- **Q59 Chance curve and price:** ~~each copy is its own 5% roll~~ superseded by Q72 (#302). Price starts around 30g and rises 50% per copy owned.
- **Q60 Row size:** 3 upgrades per visit, rerolled with the rest of the shop (while fewer than 3 exist, the row shows them all).
- **Q61 First set:** Blast (chance a match also explodes a 3x3 around one of its tiles) and Spark (every Nth match leaves a wildcard: N = 12 at one copy, minus 1 per extra copy, minimum 4). Blast's extra pops score and count toward win conditions like matched tiles (as Q42).
- **Q62 Lightning upgrade:** waits for the chain-lightning epic (#184); added after it lands.

## 2026-12-09, Buffer rework (Austin, via the site)

- **Q63 Buffer (#248):** Buffer stops being a Reckless-only joker and becomes a stackable permanent item: each copy raises the chance that a swap costs nothing. Percentages are tuned later (starting point: 10% per copy, capped at 75%, in `RunData`). Old saves convert each Buffer joker into one Buffer item.

## 2026-12-09, Jelly Farmer joker (Austin, #127 / #128)

- **Q64 Jelly Farmer (#127, #128 folded in):** one uncommon joker, 65g. Each match group has a 25% chance to lay 1 jelly layer under every cell of that match; each extra copy adds a roll; laying happens after that match's own peel; a cell holds at most 3 layers. Every jelly layer a match peels pays +25 base points, scored with that wave; copies scale it. Layers the Jelly boss put down tint differently, peel last and pay +10 (proposed number, one constant). The joker still lays on the Jelly boss round and its laid layers count toward the boss target (Austin accepted the easier boss). Laid jelly only adds progress, it never raises the Jelly target. Boss layers are saved per cell as an optional `jelly_boss` array (missing = zeros, no save version bump).

## 2026-12-09, Row and column jokers (Austin, #131)

- **Q65 Fixed or rolled line:** fixed, printed on the card, no new saved data.
- **Q66 Gravity:** the lines follow gravity. "Bottom" is the edge candies fall toward in the wave being scored (down row 7, up row 0, left column 0, right column 7); Plumb Line's lane rotates with it (columns 3-4 for up/down, rows 3-4 for left/right).
- **Q67 Jokers:** Ground Floor (common, 40g, +15 base points per matched bottom-line candy, per copy) and Plumb Line (uncommon, 65g, restores 1 swap when the swap's own match has a 3+ run in the middle lane, once per wave). Only match-group cells count. No top/bottom-half joker until the #190 wave-mult cap is settled.
- **Q68 Marking:** the owned lines get a faint tint and outline under the candies, redrawn when gravity changes.

## 2026-12-09, Hot Cells joker (Austin, #132)

- **Q69 Design change:** cells are no longer fixed for the round. Each round starts with 2 hot cells; every 3 swaps 2 more appear; they pile up to a cap of 2x the batch size (4 at base). A spawn that would pass the cap adds only up to it. Spawning ticks only while Hot Cells is owned; swaps counted are committed swaps (`move_made`), matchless Reckless commits included.
- **Q70 Payoff:** +75 base points per matched candy on a hot cell, cascades included; the cell is used up at the end of the wave, so Joker Wax, Apprentice and Relay replays pay again in the same wave. Copies (Mirror, Polish, a second copy) double the points only.
- **Q71 Upgrades unlocked by a joker:** Hotter (+1 cell per spawn), Quicker (spawns 1 swap sooner, min every swap, hidden from the row at the floor) and Searing (+25 per hot candy) are offered in the Upgrades row only while Hot Cells is owned. Owned copies stay if the joker is sold and do nothing. Names are placeholders. The general "joker-gated upgrades" pattern goes to a separate grill session.
- **Saves:** hot cells and the swap counter are saved mid-round (`hot`, `hot_swaps`), no save version bump.

## 2026-12-11, Chance upgrade curve (Austin, #302)

- **Q72 Chance curve (replaces Q59's 5% per copy):** chance upgrades (Blast, Lightning) fire at 20% with one copy, +10% per extra copy, capped at 90% (reached at 8 copies; never 100%). A tester found one 5% copy could go a whole ante without firing. Price curve is unchanged. Constants in `Upgrades.gd`.

## 2026-12-13, Score first, optional challenges (Austin, #316 / #317)

Source: Austin in #dev-voice (call notes: sql-monkey-studios/sqlmonkey-hive#3).

- **Q73 Score stays primary (#316):** every non-boss round is a Score round. Rainbow-style goals (the alt win conditions) stop being the round goal; they become optional challenges that pay gold.
- **Q74 Tiers (#317):** the round intro offers one challenge (two with Branching Path) at three tiers: Bronze, Silver, Gold. Target = the condition's usual target x 0.5 / 0.75 / 1.0 (the full target is the top tier). Placeholders to tune from round stats (#99): the multipliers and the gold.
  - *Amended 2026-12-23 by #389 (approved by agage-JG via the hive hub: raise challenge targets and scale them with the round's score target):* the full (Gold) target is no longer the condition's usual target. The exact numbers are the hive's choice: an ante 1 target per condition (`CHALLENGE_BASE_TARGETS`) times (this round's Score target / ante 1 round 1's) ^ 0.25, capped where a count would stop being reachable, and never below the condition's usual target. Wave and Cascade Score ask 1.2x their usual target times the round ramp. Boss objectives are unchanged. Repeat picks and Modest Goals still apply. Tight Deadline is a boss with a Score goal, not a challenge, so this does not change it (#388 measured it; it is left to its own ticket). Bot figures for the challenges: `test-results/389/sim/results.txt` (no evidence for Super Activation: no simulated build could make supers).
  - *Amended by #342: the round intro, and so the challenge, appears in round 2 of each ante only.*
- **Q75 Rewards:** Bronze 15g, Silver 30g, Gold 45g plus a free Joker (one the player does not own, rarity-weighted like the shop). Gold grows 25% per ante past the first and goes through Greed Token. A full Joker bar, or no Joker left, pays 40g instead. Paid at round end after interest, so reward gold never earns interest.
- **Q76 Optional means free to fail:** the challenge must be done before the round ends (the Score win ends it). A missed challenge costs nothing. Boss rounds have no challenge; their forced objectives are unchanged.
  - *Amended 2026-12-23 by #387 (approved by agage-JG via the hive hub):* "the Score win ends it" no longer holds. The round continues after the Score goal while an accepted challenge is unfinished. The End round button and play-until-swaps-run-out are the hive's implementation choices.
- **Q77 Repeat factor:** picking a challenge type still raises its later targets by 50% per pick (Steady Hand cancels it); Score is never "picked", so its target no longer climbs with repeats.
  - *Amended by #342: targets no longer rise with repeat picks, and Steady Hand is no longer offered.*
- **Saves:** `challenge_type`, `challenge_tier` and the `pending_challenge_*` hand-off are saved fields; progress lives in `win_state`, so no save version bump.

## 2026-12-21, Glass candy (#122)

Owner answer (decision on the ticket, via the site):

- **Q78 Chain cap:** at most 10 glass shatters per move (one swap or one consumable use, cascades included).

Choices made in the build plan for the ticket's other open questions (not owner-answered; change them on review):

- **Q79 Shards:** 1 to 3 per shatter, rolled evenly, at distinct cells among the 8 neighbours.
- **Q80 Credit:** shard pops score and count for Big Pop, Collect Color and Rainbow; supers they pop activate. Shards from a consumable that cannot set supers off (Cherry Pick, Detonator, Chromatic Bomb, Sugar Crusher) skip supers.
- **Q81 Cascades:** shards resolve inside the wave that broke the glass, adding no depth and no loop iterations.
- **Q82 x2:** per tile in the wave base, like Sweet Spot.

## 2026-12-21, Stone candy drop (#120)

Owner answer (decision on the ticket, via the site):

- **Q83 Joker or item:** a permanent item, not a joker, even though it puts tiles on the board.

Choices made by the hive for the ticket's other open questions (not owner-answered; change them on review). The item is called Geode, a placeholder name.

- **Q84 Drop chance:** 30% per broken stone per copy.
- **Q85 Which candy:** 50/50 glass candy or common seed. A cell that already holds a seed gets glass. A shiny candy as a third drop waits on the shiny decision (Q33). Under the Drought boss a glass drop still adds the candy, though refills are suppressed.
- **Q86 Stacking:** copies add up, capped at 90%. No separate limit on how many glass candies or seeds it leaves on the board; the 10 shatters per move (Q78) still applies.
- **Q87 Cost:** 45g, uncommon.
- **Q88 Which breaks count:** every break from hits (adjacent matches, blasts, shards, hatch explosions, consumables, bomb blasts). The deadlock crumble is not a break.

## 2026-12-23, Fewer swaps and a steeper score curve (#388)

Source: Austin in #dev-voice (call notes: sql-monkey-studios/sqlmonkey-hive#6); ticket #388, approved by agage-JG via the hive hub. This **supersedes "keep 20 swaps"**: the M1 row of `BALANCE_PLAN_AUSTIN.md`, `BALANCE_PROPOSAL_TOMMY.md` and the #164 answer of 2026-12-21.

The approval covers the direction: fewer base swaps and a steeper score curve. The triage comment on the ticket adds that the curve is checked against a lightning build as well as a plain one (#318's score half).

The exact numbers are the hive's choice (not owner-answered; change them on review):

- **Base swaps:** 16 (was 20), the number first proposed in `BALANCE_PASS_AUSTIN.md` M1.
- **Ante base targets:** 400, 900, 1600, 2700, 4300, 6500, 10000, 16000 (was 334, 600, 1100, 1900, 3300, 5700, 9700, 16000).
- **Unchanged:** the 0.9 / 1.0 / 1.1 round ramp, the x1.75 endless growth, prices and jokers.

Evidence and risks: `docs/plans/388-rebalance-rounds.md`; bot simulation in `test-results/388/balance-sim/`.

## 2026-12-23, Ante rounds: challenge in round 2 only (#342)

Source: decision D67 on #342 (agage-JG). It replaces the ticket body where they differ.

- **D67 Tiers in round 2 only:** keep the optional tiers but offer them only in round 2 of an ante, and make the same target and Steady Hand changes. Round 1 is a Score round with no round intro, round 3 is the boss.
- **Targets:** no condition's target rises with repeat picks.
- **Steady Hand:** no longer offered. Retiring it and refunding saves that own it is #343.
- **Unchanged (#317, #387, #389):** tiers, rewards and targets stay; a missed challenge costs nothing, and the round plays on past the Score goal while a challenge is open.

Plan and risks: `docs/plans/342-ante-rounds.md`.

## Grill round 7: 2026-12-24, upgrade builds (Austin)

Source: grill session with Austin, after #430 added Crystallize, Sow and Pickaxe. Tickets, in build order: #482 stones, #483 seeds, #484 glass, #485 starters, #486 later boosters.

- **Q89 Goal:** the Upgrades row should give runs something to build toward. Austin: "we need to get identities in the game so that there is something to build towards. Lightning I think is pretty fleshed out. I wish we could get more things similar to that."
- **Q90 Defaults:** 8 was the target; the four starters picked in Q92 make it 9 (Blast, Spark, Lightning, Crystallize, Sow, stones, jelly, color, super).
- **Q91 Row:** stays at 3 cards and fully random (keeps Q60). No reserved card for starters or boosters.
- **Q92 Build shape:** each build has a default starter upgrade that opens its boosters. New starters: stones, jelly, color, super candies. Boosters first for stones, seeds and glass.
- **Q93 Unlock rule:** the starter or a joker that makes that tile opens the boosters. Pickaxe follows this too, so it no longer needs Stonemason specifically.
- **Q94 Seed boosters:** Harvest (hatches score, growing over the run), Rich Soil (chance of rarer seeds), Rainfall (1 less watering), Bigger Garden (1 more seed on the board).
  - *Amended 2026-12-26 when Austin approved the #483 plan:* two more boosters, Seedbed (each round starts with a planted seed per copy) and Perennials (unhatched seeds stay for the next round). Rich Soil is 20% uncommon and 5% rare per copy.
- **Q95 Jokers from seeds:** "should be extremely rare": 5% of rare seeds, down from 30%, Seed Packets included.
- **Q96 Stone impact:** every stone that falls 2 or more cells slams down and breaks random pieces around it, 1 per cell fallen. At most 6 impacts per swap. Austin's idea, instead of shrapnel, which was too close to glass.
  - *Amended 2026-12-24 when Austin approved the #482 plan:* a stone's falls add up over one swap and it slams once for the total when the board settles; a match that drops a stone 2 or more cells does not crack it; a slam with no match counts as a cascade step.
  - *Amended 2026-12-26 after Austin's playtest ("too hard"):* a stone that falls at all first crushes the next 2 candies in its way, 1 more per Heavy Stones, and then slams for the whole fall. One match under a stone is enough.
- **Q97 Stone starter and boosters:** the starter turns a candy into a stone every 8th match. Boosters: Heavy Stones (1 more break per impact), Dense Ore (broken stones score, tougher ones more), Rockslide (more stones), Bedrock (start each round with stones).
- **Q98 Glass boosters:** Fine Crystal (+0.5x glass score), Refraction (a shard can turn a candy into glass), Chain Limit (2 more shatters per move per copy, on top of Q78's 10). Shard Seeker stays an item.
  - *Amended 2026-12-27 when Austin approved the #484 plan:* Fine Crystal is +1x per copy. Refraction is 20%, +10% per extra copy, at most 4 copies. Chain Limit became Shatterstorm: every shatter also scores 20 points per copy, because the raised limit alone did nothing for most builds. A fourth booster, Glassworks, starts each round with 3 glass candies per copy.
- **Q99 Jelly starter:** a weaker Jelly Farmer: 10% chance per match to lay jelly, +5% per copy.
- **Q100 Color starter:** the color is printed on the card. Once a copy is owned that color shows up more often, "but other colors can still show up to lean into multiple candies if wanted."
- **Q101 Super starter:** start each round with a super on the board, or a wildcard while no super joker is owned.
- **Q102 Prices:** starters 30g, boosters 45g, build multipliers (Heavy Stones, Refraction, Chain Limit) 90g; still +50% per copy owned.
- **Q103 Order:** stones, seeds, glass, then the jelly, color and super starters, one ticket and PR each, so each can be played before the next. Boosters for jelly, color and super get their own grill after that.

Names are placeholders. Every number not listed here is the hive's starting value, marked as such on its ticket.

## 2026-12-27, Jelly, color and super starters (#485)

Source: the plan `docs/plans/485-starter-upgrades.md`, written and built in an unattended hive session. The ticket is grill round 7 (Q99 to Q103) plus its own "Hive's choice" list.

The hive's choice (not owner-answered; change them on review). P2 and P8 depart from the ticket and wait for Austin to confirm:

- **P1 Jelly pay:** extra Jelly Starter copies raise the chance to lay only, never the 10 points a layer pays.
- **P2 Boss jelly:** the Jelly boss's own layers pay 4, not the ticket's one number of 10.
- **P3 Any layer pays,** whoever laid it, as with Jelly Farmer.
- **P4 Color Starter rolls on every wave,** cascades included. Measured over 600 seeds (`test-results/485/`): 1 copy adds 4% in round 1 and 3 copies of one color 14% at ante 3, under the plan's 25% and 60% limits, so cascade waves keep the full chance.
- **P5 "Neighbouring":** up, down, left or right of a cell of the match, and still on the board after the pop.
- **P6 Printed color:** it stays after a purchase until the row is rerolled, so one visit can buy several copies of it.
- **P7 Color odds:** the 40% that is not an owned color is shared evenly by the colors not owned; the 60% is split by copies; with all six owned an owned color always prints.
- **P8 Super Starter stops at 4 copies,** and its card then leaves the row. The ticket sets no limit.
- **P9 A color past 90%** (8 copies) can still be bought and says "(max)", like Blast.

## 2026-12-27, Virus tile (#153)

Source: the plan `docs/plans/153-virus-tile.md`, written and built in an unattended hive session. The owner's two site answers are settled: recolor only, one fixed color per Virus (2026-12-23), and every match has a small chance to turn a random candy into a Virus, with no shop item or joker (2026-12-26).

The hive's choice (not owner-answered; change them on review):

- **V1 Chance 5%** per match group, about 1.5 Viruses a round. Measured over 600 seeds (`test-results/153/`): with nothing owned it adds 0.3% to the mean score in round 1 and 1.3% at ante 3, under the plan's 10% and 15% limits.
- **V2 It spreads when it pops,** not when it appears.
- **V3 Four neighbours, not eight.**
- **V3a A Virus that pops alone usually sets off a match** (Cherry Pick, a bolt, a glass shard; not from a side column or the top row, except by luck of the refill). Kept on purpose: aiming an item at a Virus costs the item.
- **V4 It skips what Paint skips** (supers, wildcards, bombs, cotton candy, stones, glass and Blackout candy), and other Viruses.
- **V5 "Fixed color" means recoloring ends it.** Paint, Color Starter and other Viruses skip a Virus; anything else that gives it another color turns it back into an ordinary candy. A bomb spawn, a Cotton Candy spread or a Wildcard Candy on it also ends it, with no spread. A Magnet or a Transmute in the wave that matches a Virus can recolor it before it pops, and then it spreads nothing.
- **V6 A Virus used up by making a super candy still spreads.**
- **V7 No limit on how many are on the board.**
- **V8 The name "Virus" and the look are placeholders.**

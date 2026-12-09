# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Austin] Dec 9, 2026 — Upgrades row cleanup (#272)

Review notes left on the Upgrades row (#265). Fixes: the shop `shot=` screenshot only fires for a playtest that opened the shop (`scene=shop`); a hand-edited save with a malformed `upgrade_ids` now re-rolls the row instead of erroring in `Shop._ready`. Tidying: scenarios add upgrades through `RunData.add_upgrade` (unknown ids warn) and use the `UPGRADE_*` constants; upgrade kinds are `Upgrades.KIND_CHANCE` / `KIND_EVERY_NTH`; the shop header derives "50% more" from `Upgrades.COST_GROWTH`; the joker tooltip draws over the upgrade panels; the boss banner ends 4px above the item cards; long upgrade descriptions (Blast, Lightning) shrink to fit instead of running into the "Owned" line.

---

## [Tommy's agent] Dec 9, 2026 — Stone tile: a falling block that cracks in stages (#116)

A stone is a solid block that takes up a cell. It falls with gravity like any candy, and Gravity Flip, Gravity Shift and Freeze Frame move and freeze it exactly as they do candy (owner decision on #116: it is an ordinary grid tile, so no special case). It can't be swapped (click, drag and Swap Anywhere all refuse it) and can't be matched: a wildcard never makes it matchable, and the idle hint, `has_valid_move` and the deadlock check all treat it as a blocker. Chain lightning, Void, Color Bomb, Transmute, Magnet, Reshuffle, Cherry Pick, Detonator, Wildcard Candy and Color Convert skip it too.

Hits: a stone has 1 to 3 hit points. Each wave that clears a candy on an orthogonally adjacent cell takes one hit off it (one per stone per wave, however many neighbours clear). A blast that covers the stone's cell (a super's row, column or area clear, a bomb detonation) is one hit too, not a pop, and the stone is never scored. Consumables that clear cells hit adjacent stones once per use. At 0 hit points the stone shrinks away (`Board.stone_broken` fires). The look shows the stage: each hit darkens it and adds a crack line, and pips along the bottom count the hits left.

Soft-lock safety: the shuffle skips stones, the forced-match seed now scans for a 4-cell window with no stone, cotton candy or bomb, and if stones leave no such window anywhere the stones crumble into plain candies so the player always has a move.

Barrel Roll refuses a roll that would push a stone off the board edge, Scatter never picks a stone, and a seed-hatch blast is one hit on a stone.

Decisions made here: stones are saved with the mid-round save (`sn` hit points left, `sm` starting hit points per cell, old saves load clean). Nothing spawns stones in play yet (producer jokers and bosses are separate tickets in epic #115); `Board.spawn_stone(cell, hp)` is the hook, and three scenarios (`stone_cracks_and_falls`, `stone_breaks`, `stone_ignores_far_match`) plus a `stones` / `expect_stones` / `expect_stone_count` scenario vocabulary exercise it.

### Files touched
`scripts/Tile.gd`, `scripts/Board.gd`, `scripts/BoardMatcher.gd`, `scripts/BoardConsumables.gd`, `CLAUDE.md`, `scripts/Scenarios.gd`, `tools/scenario_suite.gd`, `tests/suite.gd`

---

## [Tommy] Dec 9, 2026 — Seed Packet consumables (#112)

Three single-use, click-armed consumables: Seed Packet (common), (uncommon) and (rare). Press the packet in the HUD, then click a board cell: it plants a seed of that rarity there (via `Board.place_seed`, #111). Only a cell with no seed and no jelly takes one; any other click is ignored, so the packet stays armed and unspent. The packet shows its rarity, not what the seed will hatch. Shop prices: 12 / 30 / 65 gold; shop frequency follows the item rarity (common 100, uncommon 30, rare 10).

Decisions made here: planting is a plain placement, so it costs no swap and triggers no cascade. A seed hatch from the uncommon pool can itself pay out a Seed Packet (it draws any consumable). No gameplay scenario: scenarios drive one swap, and these are armed clicks, so coverage is in `tests/suite.gd` (`_test_seed_packets`).

### Files touched
`scripts/Items.gd`, `scripts/BoardConsumables.gd`, `scripts/Board.gd`, `scripts/Main.gd`, `scenes/Main.tscn`, `tests/suite.gd`, `README.md`, `CLAUDE.md`

---

## [Tommy's agent] Dec 9, 2026 — Seed layer: cells that hatch after nearby matches (#111)

A seed is a cell layer like jelly: it stays locked in its cell, candies fall through and sit on top, and it can't be swapped or matched. Each wave that clears the candy on the seed's cell or on an orthogonally adjacent cell waters it once (one per wave, not per tile; swaps and cascades alike; bolt-only cells don't count, like jelly). Consumable pops water it once per use. Seeds are never destroyed by blasts. Timers: common 6, uncommon 10, rare 15. The reward is rolled at hatch from the rarity's pool: common = gold or a 3x3 explosion; uncommon = a consumable, a super candy or a 5x5 explosion; rare = a super candy, a rare item or a joker. A joker hatch with every joker slot full pays the joker's shop price in gold instead (owner decision on #111). A hatched super promotes a random plain candy to a super carrying an owned shape joker's effects, or to a plain wildcard when there is none.

Decisions made here: a hatch explosion clears candies but does not score and does not count for Big Pop or Collect Color. Seeds are saved with the mid-round save (`seeds` key, old saves load clean). `RunData.SEEDS_PER_ROUND` is 0, so no seeds spawn in play yet: where seeds come from (ante gate, win condition, shop) is still open. A seed on a jelly cell works: the two layers are independent.

### Files touched
`scripts/SeedData.gd` (new), `scripts/SeedLayer.gd` (new), `scripts/Board.gd`, `scripts/RunData.gd`, `scripts/Main.gd`, `tests/suite.gd`

---

## [Tommy] Dec 9, 2026 — Lightning upgrade (#262)

Third shop upgrade: Lightning. Each match has a chance (5% per copy, compounding, never 100%) to fire a chain-lightning bolt from one of its candies, using the same random-walk rules, scoring and per-swap cap as a charged candy (#185). The bolt never starts from a cell kept for a new super. The shop card shows the chance now and with the next copy. Scenario `lightning_upgrade`.

---

## [agage-JG] Dec 9, 2026 — Gardener joker

- New passive joker **Gardener** (uncommon, $90): about 1 in 10 newly refilled candies plants a common seed in its cell, with at most 3 seeds on the board at once (#113).

---

## [Austin] Dec 9, 2026 — Feedback reports to the hive, game side (#204)

The feedback overlay now points at the hub's in-game report route (`https://hive-hub.fly.dev/feedback/match3`, claude-hive #442), which posts to #match3-bugs and files a needs-triage issue. Hardening from the #256 review: a 15 s request timeout; only a 2xx counts as sent; network, TLS and timeout failures read the request result; a 429 gets its own "too many reports" message; text over 1000 characters is refused before sending and context is capped at 700 (the hub's limits). Tests pin the payload keys, the types list, the `0.<n>` version format and the result messages. The Feedback button stays off (`FEEDBACK_ENABLED = false`) until the hub route is deployed and the channel exists.

---

## [Austin] Dec 9, 2026 — Feedback button back on (#204)

The in-game Feedback button is on again. Reports go to the hive hub (`POST /feedback/match3`, claude-hive #442, live), which posts them to #match3-bugs and files a needs-triage issue. The name field is capped at the hub's 40 characters. The button moves per scene: in the round it sits above Save & Quit (bottom-right is the Debug Menu button there), and elsewhere it stays bottom-right, 4px narrower so it clears the shop's Start Round button. The toast follows the button. team-memory.md now says feedback goes through the hive.

---

## [Tommy] Dec 9, 2026 — Charged candies and chain lightning (#185)

New Board mechanic for the lightning build (epic #184). A candy can be **charged** (small flickering spark in its top-left corner); it matches and scores normally. When a charged candy pops in a cascade wave (matched, blasted or hit by another bolt) it fires bolts: each bolt random-walks up to 3 hops through the 8 neighbours, popping the plain candy on each cell it reaches (base 1 bolt per charged candy). A bolt that hits another charged candy makes that candy fire too. A bolt line is drawn hop by hop (`LightningOverlay`) before the pop.

- Bolts pop plain candies only: supers, wildcards, bombs and cotton candy are skipped and never cleared. Bolt pops don't peel jelly or clear adjacent cotton candy (they still score, and count for Big Pop / Collect Color / Rainbow like matched tiles).
- Safety cap (owner decision): at most 24 lightning pops per swap (per `_resolve_cascade` call).
- Charge is saved with the board (`"ch"`); old saves load uncharged, no save bump.
- Nothing in the shop produces charged candies yet: #186 (charging joker), #187-#189 (boosters) and #262 (Lightning upgrade) plug into `Lightning.chain_length()` / `fork_count()` / `Board._fire_lightning`.
- Side fix: `Tile._refresh_process()` replaces the copied `set_process(...)` flag lists, so `set_shiny`, `clear_super` and `set_cotton_candy` no longer forget some flags.

Scenarios `lightning_basic`, `lightning_chain`, `lightning_cap`; 45 new unit checks (675 total).

### Files touched
`scripts/Lightning.gd` (new), `scripts/LightningOverlay.gd` (new), `scripts/Tile.gd`, `scripts/Board.gd`, `scripts/RunData.gd`, `scripts/Scenarios.gd`, `tools/scenario_suite.gd`, `tests/suite.gd`, `docs/plans/185-chain-lightning.md`, `CLAUDE.md`

---

## [Tommy] Dec 9, 2026 — Buffer is now a stackable item (#248)

Buffer no longer needs Reckless. It left the joker pool and is now a rare permanent item in the shop (70g, buy as many as you like): each copy gives every swap a 10% chance to cost nothing (capped at 75%). The percentages are `RunData.BUFFER_CHANCE_PER_COPY` and `BUFFER_CHANCE_CAP`, so they are easy to tune. The roll happens once per swap that would cost a move (a normal swap, or a Reckless matchless swap, which then costs 1 instead of 2), and the refund is emitted before `move_made` so the swap counter never dips.

Saves: save version 5. Each Buffer joker in an old save becomes one Buffer item (the old per-round `buffer_used` charge is dropped), so nobody loses what they bought. Joker Polish no longer lists Buffer. Jokers: 52.

---

## [Austin] Dec 8, 2026 — Shop Upgrades row and Blast (#259, #260)

The shop has a new Upgrades row under the cards: non-joker upgrades that stack without limit (economy grill round 6). Up to 3 show per visit, rerolled with the shop. Each costs 30g, then 50% more per copy you own, and buying one keeps it in the row so you can buy another. The first upgrade is Blast: each match (cascades included) has a 1 - 0.95^copies chance to also explode a 3x3 around one of its tiles, which scores and counts for win conditions like matched tiles. Owned upgrades show in the Items list in the round and the shop, with the current chance on hover. To make room, the shop cards are shorter and long descriptions shrink to fit. New `scripts/Upgrades.gd`, `RunData.upgrade_counts` (saved), the `blast_upgrade` scenario, and `upgrades=` / shop `shot=` options for the playtest boot. Spark (#261) is next.

---

## [Tommy] Dec 8, 2026 — Spark upgrade (#261)

Second shop upgrade: Spark. Every Nth match this round leaves a wildcard candy in one of its cells, where N is 12 with one copy, 1 less per extra copy, and never below 4. Every match group counts, cascades included; the counter resets each round and survives a mid-round save. The wildcard never replaces a cell kept for a new super. The shop card shows how often it fires now and with the next copy. New round stat `sparks`, scenarios `spark_upgrade` and `spark_upgrade_not_yet`, and a `board_state` scenario key for preset Board counters.

---

## [Austin] Dec 8, 2026 — Reorderable joker slots (#139)

Joker slots no longer auto-sort by category. New jokers go to the end of the row, and you can drag a joker onto another slot to move it there, in the round HUD and in the shop; the others shift to make room, and dropping on an empty slot moves it to the end. The order is saved. In a round you can't reorder while a swap or cascade is resolving. This is the first piece of the neighbour-jokers epic (#138): Mirror and Relay will read their neighbours. It also means Apprentice now replays the leftmost on-match joker that would fire. `RunData.move_joker` is new and `_sort_joker_slots` is gone; tests cover the order rules.

---

## [Austin] Dec 8, 2026 — Relay joker (#141)

New rare passive joker, Relay (110g): once per wave, when the joker on its left fires, the joker on its right fires too. A super joker can set off an on-match joker or the other way round; for example Row Clearer -> Relay -> Area Bomb adds a 3x3 blast to every Row Clearer super, and Penny -> Relay -> Area Bomb blasts every match. You wire it by dragging slots (#139); a Mirror neighbour counts as what it copies. It does nothing next to a passive joker or another Relay (so Relays can't loop), and it won't fire the jokers Joker Polish can't double; its tooltip says what it is relaying or why it's idle. Three new scenarios cover it, and the runner catches a disabled Relay. Jokers: 54 (passive 10, rare 19). This finishes the neighbour-jokers epic (#138).

Playtest follow-ups (Austin): joker and super-candy tooltips now have a solid background (the default panel was see-through, so text over the board and the joker row was hard to read), and the playtest note moved off the game's "Click a tile..." hint to the empty band under the joker row, below the UI layer so tooltips cover it. The scenario runner now waits for the board to be idle before laying its board, checks the layout is still in place and that the swap committed, re-seeds the RNG at the swap so scores are repeatable, and prints each scenario's score.

---

## [Austin] Dec 8, 2026 — Playtest boot (dev tool)

`godot --path . -- --playtest scene=shop jokers=mirror,lone_wolf items=joker_polish gold=500` now skips the main menu and opens straight into a fresh run with those jokers (in that slot order), items and gold, in the round or the shop. Saving is off unless you add `save=1`, so a playtest never overwrites your real run. Unknown ids are skipped with a warning. Austin asked for it so every hands-on check starts at the thing being tested instead of the main menu.

Then, at Austin's request, scenarios like pickfight's: `scripts/Scenarios.gd` holds named test situations (a run setup, an exact board, the swap to make and the expected result). `--playtest scenario=mirror_row_clearer` opens that board with the swap highlighted and a "Try:" note under it, and `godot --headless --path . -s tools/scenario_runner.gd -- --all` plays every scenario in the real game and checks the round stats, locally and in CI. First four: Row Clearer alone, Mirror copying Row Clearer, Polish on Row Clearer, and Mirror next to an incompatible joker. A deliberate rollback of the Mirror area-joker fix makes the Mirror scenario fail (8 tiles cleared instead of 16), so it catches that regression.

---

## [Austin] Dec 8, 2026 — Mirror joker (#140)

New rare passive joker, Mirror (120g): it counts as one more copy of the joker in the slot to its right, so you aim it by dragging your jokers (#139). Two Mirrors in a row both copy the same joker. It can't copy the jokers Joker Polish can't double (Stonks, Mult Lock, Reckless, Magpie, Sniper and the rest), and its tooltip says what it is copying, or "Incompatible" when it can't. Under the hood, `RunData.active_jokers()` is the live joker list with each Mirror swapped for its copy; effect checks read it, while shop offers, sell prices and slot limits still read the real slots. Jokers: 53 (passive 9, rare 18).

Playtest follow-up: Mirror and Joker Polish now list exactly which jokers they can't copy (in the joker tooltip, the shop card and the inventory hint), and every one of those jokers says "Joker Polish can't double this joker, and Mirror can't copy it." The list comes from `RunData.POLISH_EXCLUDED`, so it can't drift. (The shop already holds Buffer back until you own Reckless; see #248.)

---

## [Tommy] Dec 8, 2026 — The hive's merger merges PRs (docs)

`CLAUDE.md`, `docs/agents/collaboration.md`, `/ship`, `/wrapup` and the Atlas operators' guide no longer tell anyone to merge their own PR by hand. The hive's merger merges a PR once it passes review and every check; a session never runs `gh pr merge`. The old text led to #245 being merged while it was `review-blocked` (#251).

---

## [Austin] Dec 8, 2026 — Leftover-swap pay tapers (#258)

From the economy grill (round 6): unused swaps at round end now pay 10g each for the first 5 and 1g for each one after (was a flat 10g, so a clean round could pay 100g+ and joker slots filled by ante 2). Generous Pension still adds +2 per swap (12g, then 3g); Greed Token still multiplies the total. A clean round with 10 swaps left pays 55g instead of 100g. `RunData.leftover_swap_gold(swaps)` replaces `effective_leftover_swap_gold`, and the dead `Main.GOLD_PER_LEFTOVER_MOVE` is gone.

Self-playtest tooling (Austin: "aren't you able to test it yourself?"): a scenario can set a round `target` so it plays to round end, and `expect` can check `gold_gain`; the new `leftover_taper` scenario checks the 64g payout headless. `--playtest scenario=<name> autoplay=1 shot=<png>` makes the swap itself, screenshots the result and quits, so changes can be checked by eye without a human playtest.

---

## [Austin] Dec 8, 2026 — Feedback overlay can send reports to the hive (#204, game side)

Groundwork for grill round 5: the in-game Feedback overlay can now post a JSON report (game, type, text, name, version and the run-context block) to a hive-hub endpoint (`FeedbackOverlay.HIVE_FEEDBACK_URL`) instead of the Google Form. The URL is empty and the Feedback button stays off until the hub endpoint exists in claude-hive, so players see no change yet. Then the URL gets set, the button turned on, and the Sheet route and `/tf` retired.

---

_Older entries archived in [CHANGELOG_ARCHIVE.md](CHANGELOG_ARCHIVE.md)._

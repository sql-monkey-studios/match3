# Future Ideas & Backlog

Brainstormed features, mechanics, and design ideas. Not prioritized — just a place to capture everything so it isn't lost.

---

## Vouchers

The voucher pool is intentionally thin right now (3 in `Vouchers.gd`). These would expand the run-long meta choices.

### Design notes (read before implementing more)

- **Reroll-related vouchers stack into "free rerolls" territory fast.** Half-Price Rerolls + Free Reroll + Stable Rerolls in one run makes the shop trivial. Decide whether overlapping vouchers stack freely or whether some pairs should be mutually exclusive in a run.
- **Per-ante voucher rolls mean rarer is fine.** Only one voucher is offered per ante (max ~8 per run). A roster of 15–20 means players see different ones each run — don't worry about variety being "wasted."
- **Don't duplicate joker effects.** Vouchers should hit *meta* levers (economy, shop, slots, pacing). Anything that changes tile-swap rules or per-match scoring is the jokers' job.
- **Watch for cost compounding.** "% off everything" vouchers stack multiplicatively with sell-value vouchers (you buy at a discount, sell at a premium). Tune percentages knowing the worst case.

### Foresight Permit (~$100) — deferred from May 14 PR
During RoundIntro, lets the player reroll the alt-condition card once per round. Counters bad-luck draws on the random alt offer. Deferred because Tommy's Branching Path (3-card layout) complicates the integration — per-card reroll? Top-level reroll? Constant `VOUCHER_FORESIGHT_PERMIT` is already declared in `Vouchers.gd`.

### Wider Selection (~$150) — deferred from May 14 PR
Shop offers 4 items instead of 3. `Shop.gd` already calls `RunData.effective_shop_offer_count()` which returns 3 with a TODO marker. Needs a runtime Card4 duplicate in `Shop.gd` + layout pass; `Shop.tscn` only has 3 `$Card1..$Card3` panels. Constant `VOUCHER_WIDER_SELECTION` is already declared.

### Skip Insurance (~$175) — needs survivable-loss path
If you fail a round once per run, refund 50% of gold spent in the prior shop visit. Implementation needs per-shop spend tracking. **Cut from Tommy's May 14 voucher pack PR** because losing a round currently calls `delete_save()` and ends the run — there's no continue path for the refund to land at the next shop. Revisit once Austin's Saving Grace (or another continue-from-loss mechanic) lands.

---

## Boss Round Ideas (Balatro Boss Blind Inspired)

### Smaller / Alternate-Shaped Board
Board shrinks (e.g., 6×6) or changes shape (circular grid, triangle, etc.) to reduce room for maneuver.

---

## Power-ups / Match-Spawned Items

### Supercandy Converter (Unnamed Rare Item)
A one-time-use rare item. When armed, the next candy the player clicks converts into a supercandy that inherits the ability of the player's rightmost supercandy-creating joker. Cannot be purchased or armed if the player owns no supercandy-creating jokers. High purchase cost. Needs shop gate logic to enforce the joker ownership requirement.

### Virus Tile
Turns all tiles adjacent to it into copies of a specified color (or directly clones a nearby tile's type/powerup).

### Grid Expansion
Voluntarily expand the board from 8×8 to 9×9 at the cost of starting turns. Could extend to 10×10 at even greater turn penalty. High risk, high reward.

### Foresight (Consumable, ~$20) — deferred from May 14 PR
Reveal the next 5 tiles queued to spawn from each column. Info-only, no swap cost. Combos with cascade planning and Drought boss management. Needs spawn-queue pre-roll + peek overlay UI — Board's `_refill` rolls tiles just-in-time today, so a preview path doesn't exist yet.

### Tile Freeze (Consumable, ~$30) — deferred from May 14 PR
Click a tile to lock it in place for the next 3 swaps. Gravity flows around it. Strong with Patience is Key / Mult Lock for keeping a super on the board longer. Needs a new `Tile.frozen_remaining` field + gravity-skip logic in `_apply_gravity`.

### Super Catalyst (Permanent, ~$90, design needs care)
Super-candy thresholds drop by 1 (4-in-a-row super becomes 3-in-a-row, 5-in-a-row becomes 4-in-a-row, intersection becomes one shorter, square stays). Likely too strong as written — may need to gate to a single shape category at a time. **Cut from May 14 content pack** per the locked design decision in `IMPLEMENTATION_PLAN.md`; revisit once playtesting establishes how strong existing shape multipliers feel at higher stacks.

---

## Item Brainstorm — 2026-05-14

Batch generated to fill gaps in the current catalog: no defense/save items, no risk-reward downsides, no win-condition-specific assists, no boss-specific counters besides Bomb Diffuser, no temporary-buff items besides Joker Polish. Surviving items below; the scrapped-from-this-batch list at the bottom records what was rejected and why so neither dev re-proposes them.

### Design notes (read before implementing any of these)

- **Don't duplicate native systems.** Leftover-swap gold already pays 10g/swap natively (`RunData.effective_leftover_swap_gold`), and Generous Pension voucher bumps it to 12 — any "unused swaps → gold" item is dead on arrival. Check `RunData` helpers before adding economy items.
- **Don't duplicate Banked Swap.** Any "free swap" or "+N swaps" consumable that's strictly stronger than Banked Swap ($16, +1 swap) is just power creep at a different price.
- **Don't duplicate stacking permanents.** Cascade Bonus and Sweet Glaze already scale linearly with copies. "Booster" items that multiply their per-copy value are redundant — players just buy more copies.
- **Permanent items with marginal effects fail.** Anything worth a permanent slot needs a clear identity. "+1 swap once per round" doesn't clear that bar.
- **Cursed/downside items need real costs.** A −1 swap penalty is too cheap; first draft of Greed Token (+50% gold, −1 swap) was net positive on most builds.

### Score / multiplier

**Sugar Rush** (consumable, ~$22) — Next 3 swaps score +50%. Burst window. Pairs with Mult Lock setup.

**First Strike** (permanent, ~$55) — First match of every round scores 2×. Front-loads the opener.

**Sweet Spot** (permanent, ~$70) — Tiles scored from the inner 4×4 of the board get +25%. Spatial bonus, weird and flavorful.

**Compound Sweetness** (permanent, ~$80) — Within a single cascade, each successive wave gets +5% global multiplier (independent of Cascade Bonus). Resets per swap. Distinct from Cascade Bonus because it scales with cascade *length within a swap*, not depth-stacks-across-the-run.

### Board manipulation (consumables)

**Sticky Candy** (~$22) — Click two adjacent tiles and swap them without requiring a match. Free repositioning.

**Swap Anywhere** (~$45) — Pick any two tiles on the board (not necessarily adjacent) and swap them. Resulting swap still has to produce a match. Big setup tool.

**Sugar Crusher** (~$28) — Destroy a full row or column. Scores destroyed tiles, does not activate supers.

### Economy

**Cash Cascade** (permanent, ~$75) — End-of-round +1 gold per cascade depth ≥ 2 reached during the round. Pays for cascade-heavy play independent of leftover-swap gold.

### Joker meta

**Joker Wax** (consumable, ~$25) — Like Joker Polish but only doubles the chosen joker's effect for the NEXT match, not the whole round. Cheap, surgical version.

**Apprentice** (permanent, ~$130, rare) — Once per round, your leftmost joker's on_match effect fires twice on the first match of the round. Encourages slot-ordering decisions.

### Info / visibility

**Color Sense** (consumable, ~$15) — *Revised from $20 + 3-second timer.* Highlights every available match on the current board. Highlight persists until the player makes any match, then clears. Cheap utility pick for new players or stuck boards.

### Risk / cursed (downside items)

**Spice Up** (permanent, ~$40) — All matches score +25%, but −1 max swap per round.

**Greed Token** (permanent, ~$0 or paid as a cursed/free slot) — *Needs rebalance — original draft (+50% gold, −1 swap) was too cheap.* Tommy's note: lessen the gold and/or take more swaps. Starting point for tuning: +25% gold from all sources, −2 swaps per round. Could also try +50% gold, −3 swaps. Treat the exact numbers as TBD; the design call is "real downside that bites on tight boss rounds."

### Boss-specific counters

**Antidote** (consumable, ~$35) — Clears all cotton candy on the board. Does NOT count toward Cotton Candy win goal. Bandage for Spreading Cotton Candy boss when the board gets out of control.

**Blackout Buster** (consumable, ~$30) — Converts every blackout-color tile on the board to a random non-blackout color. Doesn't change the blackout color itself; new spawns still come in blackout.

**Gravity Wedge** (consumable, ~$25) — Next cascade resolves with gravity flipped. One-shot counter to Gravity Shift boss / super-setup tool elsewhere.

### Win-condition assists

**Jelly Solvent** (consumable, ~$30) — Removes 1 jelly layer from every jellied cell. Big with Layered Jelly boss (which uses 3 layers per cell).

**Cotton Spinner** (consumable, ~$22) — Spawns 3 cotton candies in random spots on the board. Design question: does this help or hurt? Helps if the player needs more targets to destroy and the board is starved; hurts if they're already drowning. Could be situationally great or trap-card-bad — revisit during balance.

### Rare / dramatic

**Echo** (permanent, ~$140, rare) — The first super candy activation each round triggers twice in a row. Massive with any super-creating joker.

### Synergy & balance flags (worth modeling before any of these ship)

- **Compound Sweetness + Cascade Bonus + Cascade Boost voucher + Mult Lock joker** stacks 4 different cascade-amplifiers. Math could explode.
- **Spice Up / Greed Token + Loose Pockets (backlog)** = explicit "undo the curse" loop. Could be intentional design.
- **Apprentice + Joker Polish on the leftmost joker** = double-fire on a doubled joker on the first match. Both are round-scoped so it's bounded, but model it.
- **Echo + Sniper (Austin's backlog joker)** = first super fires twice AND chains to a nearby super. Likely the biggest power-spike combo in this batch.
- **Cash Cascade + Cascade Bonus** double-dips on cascading play (score AND gold). Probably fine — that's just engine-building working.

### Scrapped from this batch (do not re-propose)

- **Final Blow** — original idea: last swap of round scores 3×. Tommy: flavor doesn't make sense, doesn't pull its weight.
- **Tile Sculptor** — original idea: click 4 adjacent tiles, paint them to a chosen color, instant match. Strictly worse than Wildcard Candy.
- **Stockpile** — original idea: unused swaps → +2g each. Game already pays 10g/leftover-swap natively (`RunData.effective_leftover_swap_gold`), and Generous Pension voucher already exists to boost the payout. Fully redundant.
- **Lucky Streak** — original idea: every 3rd successful matching swap banks a free swap. Tommy: way too OP.
- **Pep Talk** — original idea: consumable +3 swaps mid-round. Strictly stronger Banked Swap at a similar price — just power creep.
- **Lucky Charm** — original idea: once per round, refund the final swap that would leave you at 0 unmet. Essentially "+1 swap once per round," overlaps with Saving Grace voucher (backlog) which fills the "save me" niche better; Tommy also dislikes it as a permanent.
- **Coin Magnet** — original idea: +1 gold per 4+ match group. Too weak to be worth a permanent slot.
- **Cascade Engineer** — original idea: Cascade Bonus stacks worth +0.30× each instead of +0.25×. Cascade Bonus already stacks linearly per copy — players just buy more copies. Redundant.
- **Sugar Refinery** — original idea: Sweet Glaze copies worth +0.10× each instead of +0.05×. Same problem as Cascade Engineer.

---

## Win Conditions

Current pool: Score (always offered) + 3 alts (Collect Color, Cotton Candy, Jelly) + 1 boss-locked (Defuse Bombs). With Branching Path drawing 2 alts per round out of a 3-card pool, players see the entire alt pool every non-boss round — adding 4–6 more alts is the highest-leverage variety gap in the game right now.

### Design notes (read before implementing more)

- **Pool size matters more than per-condition novelty.** The bug isn't that existing alts are boring; it's that there are only 3. Adding more alts of similar shape (collect-something tally) is fine. Each new alt should add a new RoundIntro pool entry and respect `ante_alt_offers_used` so we don't repeat within an ante.
- **Targets all flow through `RunData.compute_target_for`.** The pattern is `base + (ante - 1) × per_ante_growth`, multiplied by `1 + 0.5 × picks` (Steady Hand zeros picks; Modest Goals applies a final 0.9×). New conditions slot in as new `match` cases plus a constant pair (`BASE_X / X_PER_ANTE`).
- **Per-round progress lives in RunData fields and `current_round_progress` dict.** Don't put round-scoped counters in Board — Board reloads each round and RunData is the single source of truth.
- **Each new alt needs a `WIN_*` constant in RunData** and an entry in `roll_alt_offer()`'s pool. Also add the constant to the CLAUDE.md cheat-sheet so neither dev fat-fingers it.
- **Boss compatibility.** Most alts are universally compatible; Rainbow conflicts with Blackout boss (one color unmatchable). When adding an alt, explicitly think about every boss in `Bosses.gd` and exclude incompatible pairs from `roll_alt_offer()` when the relevant boss is active.
- **UI: progress display.** RoundIntro/HUD currently shows a single "X / Y" target line per condition. Counter-style alts (Cascade Chain, Super Activation, Long Match, Big Pop) fit that mold. Rainbow needs a 5-color tally widget — biggest UI lift in this pack.

### Cascade Chain
**Mechanic.** Each time a match resolves and triggers further matches, that's +1 cascade event. Tally across all swaps in the round (NOT per-swap — it accumulates). A swap that produces a 3-deep cascade contributes 2 events (depth 1→2, 2→3). Consumable-driven cascades (Cherry Pick / Barrel Roll / Chromatic Bomb) DO count.

**Target scaling.** Base ~10 at ante 1, +3 per ante. `BASE_CASCADE_EVENTS = 10`, `CASCADE_EVENTS_PER_ANTE = 3`.

**Synergies.**
- Cascade Bonus (item), Cascade Boost (voucher) — bigger cascades trivially clear this.
- Mult Lock (joker) — chase a chain to lock high multiplier; condition aligns with the playstyle.
- Connoisseur (after Austin's pack) — also rewards cascade depth indirectly.
- Reckless, Free Lookahead, Patience is Key — extra swaps to set up cascade-prone boards.
- Wave Score alt (below) — same playstyle, two different success criteria.

**Implementation.**
- Add `RunData.cascade_events_this_round: int`, reset in `apply_win_condition(WIN_CASCADE_CHAIN)` and at round start.
- Hook: in `Board._resolve_cascade`, where `virtual_depth` increments, emit `cascade_event` signal (or call `RunData.bump_cascade_events()` directly).
- Add `WIN_CASCADE_CHAIN: String = "cascade_chain"` constant, case in `compute_target_for`, entry in `roll_alt_offer` pool, branch in `apply_win_condition` to reset `cascade_events_this_round` and set `cascade_events_target`.
- Update `current_round_progress` dict and serialize/deserialize.
- HUD: progress line "Cascades: X / Y".

**Conflicts.**
- **Drought boss (BOSS_WAVE)** — suppresses in-cascade refills, which throttles cascade depth. Texture conflict, not hard incompatible. Recommend: allow but flag as a hard round; if playtests show it's brutal, exclude.

### Super Activation
**Mechanic.** Count every super-candy activation this round (shape_4, shape_5, intersection, square — all four types). Each pop = +1.

**Target scaling.** Base 4 at ante 1, +1 per ante. `BASE_SUPER_ACTIVATIONS = 4`, `SUPER_ACTIVATIONS_PER_ANTE = 1`.

**Synergies.**
- Every super-creating joker — 28 of 52 jokers (post-Austin) explicitly create or modify supers. This condition makes the entire super-build archetype legible.
- Sniper (Austin's joker) — chains supers, every chain = +1 activation toward this target.
- Magpie, Super Catalyst (future), Reckless, Free Lookahead — all enable more super setups.
- Joker Polish on a super-creating joker — doubles the rate.

**Implementation.**
- Add `RunData.supers_activated_this_round: int`.
- Hook: `Board._activate_super_candy` is the single chokepoint — increment there.
- Add `WIN_SUPER_ACTIVATION: String = "super_activation"` constant + standard plumbing (compute_target_for case, roll_alt_offer pool, apply_win_condition reset, current_round_progress, serialize).
- HUD: "Supers: X / Y".

**Conflicts.** None hard. Blackout makes one color slightly harder to build shapes in but doesn't block the strategy. Universally shippable.

### Long Match
**Mechanic.** Count match groups of size 4+ this round. A standard 3-in-a-row does NOT count. A 4-in-a-row, T/L/+, 5-in-a-row, intersection, or 2×2 square (which is 4 tiles) all count.

**Target scaling.** Base 4 at ante 1, +1 per ante. `BASE_LONG_MATCHES = 4`, `LONG_MATCHES_PER_ANTE = 1`.

**Synergies.**
- Every shape-multiplier joker — bigger matches = more score, this condition piggybacks.
- Long Reach, Diagonal Hop, Free Lookahead — swap-bank effects make setup easier.
- Stonks — bigger matches feed the chip-stacking joker.
- Patience is Key — extra-swap setups are now justified by an explicit reward.

**Implementation.**
- Add `RunData.long_matches_this_round: int`.
- Hook: `Board._resolve_cascade` where match groups are processed (before `_pop_matches` consumes them). For each match group in `matches`, if `group.cells.size() >= 4`, increment. Same for square matches and super activations (if you want supers to count separately; recommend NOT counting them since Super Activation owns that axis).
- Add `WIN_LONG_MATCH: String = "long_match"` constant + standard plumbing.
- Design call: does a 5-in-a-row that produces a 5-tile super count as ONE long-match-of-5, or one long-match-of-5 PLUS one super activation (under the other condition)? Recommend: yes to both — different conditions, both fire independently.
- HUD: "Long matches: X / Y".

**Conflicts.** None hard. Blackout makes long matches in the blackout color impossible but four other colors still work.

### Rainbow
**Mechanic.** Match every color at least K times this round. Tracked per-color; win requires every color's count ≥ K.

**Target scaling.** K scales with ante. `BASE_RAINBOW_PER_COLOR = 3`, `RAINBOW_PER_COLOR_PER_ANTE = 1`. Total tiles required is K × 5 colors (so ante 1 = 15 matches spread across colors).

**Synergies.**
- Connoisseur (Austin) — unique colors matched feed cascade mult; condition aligns perfectly.
- Color Convert consumable — buy your way to the last needed color.
- Generalist builds, color-spread playstyle.

**Anti-synergies.**
- Color Hoarder (Austin's joker) — tunneling one color is now wrong play.
- Color Bomb joker, Chromatic Bomb consumable — wipe one color, useless here unless used for the LAST needed color.

**Implementation.**
- Add `RunData.rainbow_color_counts: Dictionary` (int color → int count) and `RunData.rainbow_color_target: int` (the K value).
- Hook: same match-resolution site as collect_color — for each color matched, increment the dict entry.
- Add `WIN_RAINBOW: String = "rainbow"` constant + standard plumbing.
- Win check is non-trivial (not a single counter ≥ target): all 5 entries in dict ≥ K. Add a `is_rainbow_complete()` helper.
- HUD: 5-color tally widget (5 small progress chips, one per color). New UI piece — biggest implementation cost in this pack.
- `roll_alt_offer()` must exclude `WIN_RAINBOW` when `current_boss_id == BOSS_BLACKOUT` (the blackout color can't be matched, condition is impossible).
- `apply_win_condition` resets the dict and sets target.

**Conflicts.**
- **Blackout boss** — HARD incompatible. Exclude from pool when active.
- Cotton Candy boss-round (forces WIN_COTTON_CANDY) — irrelevant, boss rounds skip RoundIntro entirely.

### Wave Score
**Mechanic.** Score N in a single wave (one swap's full cascade chain). Total round score doesn't matter — only the max-wave value this round counts. Win when `best_wave_score >= target`.

**Target scaling.** Base ~800 at ante 1, scales like Score but at ~25% of the round Score target. Could reuse `ANTE_BASE_TARGETS` × 0.25 with no round-in-ante multiplier.

**Synergies.**
- Mult Lock — perfect. Lock a high mult during build-up, fire one massive wave.
- Cascade Bonus, Cascade Boost — bigger cascade multipliers = bigger waves.
- Joker Polish on a multiplier joker — doubles the rate.
- Setup tools: Tile Freeze, Wildcard Candy, Cherry Pick — build the perfect detonation.
- Stonks — chip-banking pays off in one wave.

**Implementation.**
- Add `RunData.best_wave_score_this_round: int`, reset on round start and in `apply_win_condition`.
- Hook: end of `Board._resolve_cascade` — compute the wave_total (Board already calculates this for the score-changed signal). `if wave_total > RunData.best_wave_score_this_round: RunData.best_wave_score_this_round = wave_total`.
- Add `WIN_WAVE_SCORE: String = "wave_score"` constant + standard plumbing.
- HUD: "Best wave: X / Y" with the "X" updating only when surpassed (not after every swap that produces a wave). Visually distinct from "Score" total to avoid confusion.

**Conflicts.**
- **Drought boss** — suppresses in-cascade refills, throttling max wave size. Texture conflict. Recommend allow but expect playtests to flag it as hard.
- Universally compatible otherwise.

### Big Pop
**Mechanic.** Single match resolution that destroys N+ tiles, counting super-adjacency destroys (Color Bomb wiping all reds, Demolisher 3×3, etc.). Track the max-pop-count this round.

**Target scaling.** Base 10 at ante 1, +2 per ante. `BASE_BIG_POP = 10`, `BIG_POP_PER_ANTE = 2`.

**Synergies.**
- Every super-creating joker.
- Cherry Pick, Demolisher, Color Bomb, Area Bomb, Void — explicit big-pop tools.
- Magpie (Austin) — gold per destroyed tile in a super activation; condition shares the playstyle.
- Sniper — chain detonations stack destroyed-tile counts.

**Implementation.**
- Add `RunData.best_pop_size_this_round: int`.
- Hook: `Board._resolve_cascade` — after `_pop_matches` computes `pop_cells.size()`, compare against `best_pop_size_this_round`. Same site that emits `cotton_candy_destroyed` already counts pop_cells, so this is a one-line add.
- Add `WIN_BIG_POP: String = "big_pop"` constant + standard plumbing.
- HUD: "Best pop: X / Y".

**Conflicts.**
- **Note overlap with Wave Score.** Both reward one-big-swap play. The difference: Big Pop counts tiles destroyed (additive), Wave Score counts score (multiplicative — cascade multiplier amplifies). They reward similar strategies but the math is different (Wave Score loves multipliers, Big Pop loves adjacency-clears). Could ship both, or pick one — leaning toward Big Pop being the more accessible of the two.
- Otherwise universally compatible.

---

## Systems to Build Later

### More Match Shapes
Current: 3-in-a-row, 4-in-a-row (T/+), 5-in-a-row, intersection (5-point), 2×2 square.
Explore: L-shapes, zigzags, or other formations.

---

## Balance & Tuning

### Playtest Round
Full playtest pass of all 46 jokers + 18 items. Barrel Roll feel/price tuning.

---

## Visuals / Accessibility

### Colorblind Accessibility
Candies should have clearly distinct colors AND distinct shapes so color alone isn't required to play.

### Theme / Aesthetic
Current tiles are colored cubes — placeholder only. Explore whether the theme should stay candy-based or diverge from Candy Crush aesthetics entirely.

---

## Audio

### Dynamic Music
Music intensity scales up with performance: higher score, better cascades, or streak → music builds up.

### Jazz / Original Soundtrack
Tommy can compose tracks. Low priority — treat as a final polish step after core gameplay is complete.

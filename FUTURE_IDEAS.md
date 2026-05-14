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

## Win Conditions — SHIPPED 2026-05-14

Pool as of May 14 2026: Score + 9 alts (Collect Color, Cotton Candy, Jelly, Cascade Chain, Super Activation, Long Match, Rainbow, Wave Score, Big Pop) + 1 boss-locked (Defuse Bombs).

### Design notes (read before adding more)

- **Pool size matters more than per-condition novelty.** The bug isn't that existing alts are boring; it's that there are only 3. Adding more alts of similar shape (collect-something tally) is fine. Each new alt should add a new RoundIntro pool entry and respect `ante_alt_offers_used` so we don't repeat within an ante.
- **Targets all flow through `RunData.compute_target_for`.** The pattern is `base + (ante - 1) × per_ante_growth`, multiplied by `1 + 0.5 × picks` (Steady Hand zeros picks; Modest Goals applies a final 0.9×). New conditions slot in as new `match` cases plus a constant pair (`BASE_X / X_PER_ANTE`).
- **Per-round progress lives in RunData fields.** Don't put round-scoped counters in Board — Board reloads each round and RunData is the single source of truth.
- **Each new alt needs a `WIN_*` constant in RunData** and an entry in `roll_alt_offer()`'s pool. Also add the constant to the CLAUDE.md cheat-sheet so neither dev fat-fingers it.
- **Boss compatibility.** Most alts are universally compatible; Rainbow conflicts with Blackout and Multi-Debuff bosses (one color unmatchable). When adding an alt, explicitly think about every boss and exclude incompatible pairs from `roll_alt_offer()` when the relevant boss is active.
- **UI: progress display.** RoundIntro/HUD shows a single "X / Y" target line per condition. Rainbow uses a 6-color tally widget (one chip per candy type) implemented as a single `RichTextLabel` with BBCode color segments.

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

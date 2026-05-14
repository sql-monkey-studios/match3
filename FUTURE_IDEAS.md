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

### Crystal Ball (~$150)
At ante start, reveal the NEXT ante's boss too (alongside the current ante's). Information voucher — rewards planning shop builds against future bosses.

### Foresight Permit (~$100)
During RoundIntro, lets the player reroll the alt-condition card once per round. Counters bad-luck draws on the random alt offer.

### Bargain Hunter (~$175)
All shop items 25% off (rounded down). Universal discount, distinct from Half-Price Rerolls (different scope).

### Compound Interest (~$150)
Interest pays at 1g per 4g instead of 1g per 5g. Stacks cleanly with Raised Interest Cap.

### Endowment (~$200)
+20 gold at the start of every round.

### Wider Selection (~$150)
Shop offers 4 items instead of 3.

### Free Reroll (~$75)
One free reroll per shop visit. Stacks with Half-Price Rerolls — free first reroll, then half-priced rerolls.

### Quick Hands (~$125)
First swap of every round is free (doesn't consume a swap).

### Saving Grace (~$200)
Once per run, the first round you would lose instead grants +3 swaps and continues. Big-feel one-shot.

### Skip Token (~$150)
Each ante, you may skip ONE non-boss round (auto-clears at minimum score, no shop reward). Triage tool for bad win-condition rolls.

### Stable Rerolls (~$150)
Reroll cost stops escalating — stays at base 5g per reroll for the run. Stacks (potentially over-strongly) with Half-Price Rerolls.

### Rare Magnet (~$175)
Doubles the shop weight of rare jokers and items (10 → 20). Doesn't guarantee rares, just biases the rolls.

### Negative Mirror (~$125)
Doubles `NEGATIVE_OFFER_CHANCE` (8% → 16%). For builds fishing for negative jokers.

### Generous Pension (~$150)
End-of-round leftover swaps pay +12g each instead of +10g (`GOLD_PER_LEFTOVER_MOVE`). Rewards efficient play.

### Pawn Shop (~$150)
Selling jokers and items refunds 75% instead of 50%. Enables aggressive mid-run swapping.

### Branching Path (~$125)
RoundIntro offers 3 win-condition cards instead of 2. Useful when one condition counters your build.

### Steady Hand (~$175)
Win-condition picks no longer increase difficulty — disables the `1 + 0.5 × picks` bump in `RunData.compute_target_for`. Big reward for variety runs.

### Modest Goals (~$200)
Score targets reduced by 10% for the rest of the run. Powerful and clean — probably the most expensive voucher.

### Cascade Boost (~$150)
Grants an implicit +1 Cascade Bonus stack (without occupying an item slot). Hooks the existing scoring formula directly.

### Shape Library (~$125)
Shape Boost and Spawn Tilt items cost 50% less. Encourages shape-focused builds; targets the 12 shape-keyed permanents.

### Lucky Spawn (~$100)
Small chance (~5%) of spawning a shiny tile, even without owning the Shiny Candy joker. Doubles up on shinies if you do own it.

### Ante Stipend (~$125)
Receive 1 free random common item at the start of each ante. Slight power creep — tune rarity if too strong.

### Skip Insurance (~$175)
If you fail a round once per run, refund 50% of gold spent in the prior shop visit. Different mechanic from Saving Grace (gold refund vs swap grant) — could coexist or be merged. Implementation needs per-shop spend tracking.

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

### Foresight (Consumable, ~$20)
Reveal the next 5 tiles queued to spawn from each column. Info-only, no swap cost. Combos with cascade planning and Drought boss management.

### Tile Freeze (Consumable, ~$30)
Click a tile to lock it in place for the next 3 swaps. Gravity flows around it. Strong with Patience is Key / Mult Lock for keeping a super on the board longer.

### Match Mulligan (Consumable, ~$25)
Your next failed swap doesn't cost a swap. Soft Reckless — buys a single forgiveness.

### Detonator (Consumable, ~$55)
Click any tile; destroys the 5-tile "+" shape centered on it. Tiles score normally. No swap cost.

### Mystery Box (Consumable, ~$50)
Opens to reveal a random uncommon item, with a small chance (~5%) of a random rare. Lottery feel.

### Color Convert (Consumable, ~$25)
Pick color X and color Y; one random tile of X becomes Y. Cheap board nudge.

### Loose Pockets (Permanent, ~$80)
+1 starting swap every round, permanently.

### Easy Money (Permanent, ~$55)
All gold-paying joker triggers pay +1 extra (Penny, Gold Vein, Jackpot, Gold Cube, Interest Spike).

### Super Catalyst (Permanent, ~$90, design needs care)
Super-candy thresholds drop by 1 (4-in-a-row super becomes 3-in-a-row, 5-in-a-row becomes 4-in-a-row, intersection becomes one shorter, square stays). Likely too strong as written — may need to gate to a single shape category at a time.

---

## Jokers

### Risk Taker (on_match, uncommon, ~$110)
Matches earn +50% base chips while you have ≤3 swaps remaining. Combos with Last Stand (which also keys off low swap count).

### Color Hoarder (on_match, common, ~$35)
Matching a color you've already matched 5+ times this round adds +20 base chips per match. Rewards single-color focus — opposite of Connoisseur below.

### Sniper (shape_4, common, ~$60)
When the super candy activates, also destroys the nearest unactivated super on the board (chain detonation). Cascade enabler.

### Magpie (shape_4, uncommon, ~$75)
When the super candy activates, +2 gold per same-colored tile destroyed in the activation. Smaller-scale Jackpot.

### Buffer (passive, rare, ~$130)
The first failed swap each round doesn't cost a swap. Persistent round-scoped softener.

### Connoisseur (passive, uncommon, ~$90)
Each unique candy color you've matched this round adds +0.05× to score multiplier (caps at +0.30× with all 6 colors). Rewards spreading matches around — opposite of Color Hoarder.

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

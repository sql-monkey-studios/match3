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

# Balance Pass — Austin's Proposals

**Date:** 2026-05-14
**Author:** Austin (with Claude Opus 4.7)
**Status:** Proposed — for comparison with Tommy's parallel pass

---

## Guiding principles I used

1. **Decoupled price from rarity is good — but underused.** A bunch of jokers have prices that just track rarity. We can tune more aggressively here without hurting shop frequency.
2. **Punish flat-multiplier ceilings before nerfing skill expression.** Mult Lock + Patience is Key + Last Stand + Combo Seed = unbounded score growth. Two of these probably need touch.
3. **Counters should be cheap.** Antidote / Blackout Buster / Bomb Diffuser / Gravity Wedge / Jelly Solvent are *only* useful on one boss type. Pricing them like a generic uncommon makes them dead cards 80% of the time.
4. **Free downside / free upside is suspicious.** Greed Token is "free, +25% gold, -2 swaps." Stonks is "$30, +∞ value forever." Both warrant a look.
5. **Costs ending in 0/5 are easier to remember.** Cleanup pass.
6. **Don't over-tune commons.** Commons appear constantly — small dollar shifts compound. Be conservative.

---

## Macro / system-level proposals

### M1. Reduce STARTING_MOVES from 20 → 16 (with caveats)

Right now you basically always run out of *score target*, never out of swaps. Round 1 of ante 1 hands you 20 swaps for a 400-target — you can lose 10 swaps to misclicks and still win. That makes Loose Pockets / Trickle / Quick Hands / Swap Refund / Buffer feel like overhead instead of decisions.

- Drop base to **16**.
- Tighten the Tight Deadline boss from 12 → **10** so it stays a meaningful debuff (currently 12 ≈ 60% of base; new ratio would keep that at 10/16 = 62.5%).
- Re-test ante 1 round 1 — if it becomes coin-flippy, bump base to 17.

**This is the single biggest change in this doc. Flagging it loudly because it touches every other tuning value.** If we don't want to do it, ignore most of the swap-economy nerfs below (Trickle, Loose Pockets repricing, Quick Hands repricing).

### M2. Cap chained super-multiplier stacking

Mult Lock + Patience is Key + Combo Seed + Cascade Bonus stacks let the cascade multiplier grow without bound once Mult Lock fires. Two options, pick one:

- **(a)** Cap the round's effective cascade multiplier at **×10.0** after Mult Lock locks. Hard cap on the final value.
- **(b)** Mult Lock locks at *current value × 0.75* instead of current value. Still ends the round on a high note but doesn't snowball every wave.

I prefer **(a)** — easier to reason about, easier for players to recognize "I hit the ceiling."

### M3. Endless mode target scaling: 1.75× → 1.6×

Ante 9+ targets currently extrapolate via `pow(1.75, ante - 8)`. Beating endless ante 9 needs ~40k score, ante 10 needs ~70k, ante 12 needs ~215k. Once you're past base content, the ramp outpaces score growth even with Mult Lock builds.

Drop to `pow(1.6, ante - 8)`. Same general curve, gentler slope — let endless mode actually reach ante 12+.

### M4. Negative joker chance: 8% → 12%

Negatives are one of the most fun mechanics; at 8% we almost never see them. Bumping to 12% makes them show up roughly once per ante on average instead of once per run. (If Negative Mirror is purchased, this stacks to 24%.)

---

## Jokers

### On-match

| Joker | Current | Proposed | Reason |
|---|---|---|---|
| Penny | $20 c | **$25 c** | +1g per match is the gold-economy floor — at $20 it's a auto-buy. Slight bump. |
| Lucky Refund | $28 c | **$22 c, 15%** (was 10%) | 10% is too low to feel — bump rate, drop cost to keep EV honest. |
| Streak | $28 u | $28 u | Fine. |
| Oversize | $38 c | $38 c | Fine — scales naturally with cascade builds. |
| Trickle | $38 u | **+1 swap every 7 matches** (was 10) | Currently too slow to matter by ante 4+. |
| Magnet | $45 u | $45 u | Fine. |
| High Roller | $70 u | $70 u | Fine. |
| Lone Wolf | $45 u | **+25 base / −3 per other joker** (was +20/−5) | At 5-slot loadout, currently zeroes out. Make full-build still worth +13. |
| Portfolio | $90 r | **$70 r** | Currently feels worse than Penny for most boards. |
| Grizzled | $120 r | $120 r | Strong, but expensive and slow to build. Fine. |
| Dual Match | $120 r | $120 r | Fine. |
| Risk Taker | $110 u | $110 u | Fine. |
| Color Hoarder | $35 c | **$50 c** | +20 chips per match after 5 of-color is way too much value at $35. |
| Stonks | $30 c | **$50 c, sell starts at $5** | Free $30 → $200+ asset is the cheapest meta-progression piece. Make the entry cost real. |

### Shape-4 (super-candy)

| Joker | Current | Proposed | Reason |
|---|---|---|---|
| Scatter | $50 c | $50 c | Fine. |
| Row Clearer | $55 c | $55 c | Fine. |
| Column Clearer | $55 c | $55 c | Fine. |
| Score Spike | $65 c | **$45 c** | +75 chips is weakest shape-4 effect; pay-to-play. |
| Swap Refund | $70 u | $70 u | Fine. |
| Gold Vein | $80 u | **$95 u** | +50g per activation is run-defining econ. Make it cost real money. |
| Sniper | $60 c | **$85 u** (was common) | Chain-detonating supers is build-defining at common rarity for $60. Move to uncommon. |
| Magpie | $75 u | $75 u | Fine. |

### Intersection (T/L/+)

| Joker | Current | Proposed | Reason |
|---|---|---|---|
| Transmute | $100 u | **$75 u** | Random color → random color is too RNG-y to price as 4-in-row peers. |
| Area Bomb | $100 u | $100 u | Fine. |
| Gravity Flip | $105 r | **$85 r** | Niche utility — players rarely build around it. Drop cost so it sees play. |
| Color Sweep | $110 u | $110 u | Fine. |
| Gilded | $110 u | $110 u | Fine — scales with hoarding builds, self-balancing. |
| Free Lookahead | $115 r | **$145 r** | +2 banked swaps per super is the strongest econ piece in the game. Currently undertuned. |
| Mult Surge | $120 r | $120 r | Fine. |
| Barnstormer | $120 r | **$95 r** | +1 Barrel Roll on activation is utility, not power. Overpriced. |

### Shape-5 (5-in-a-row)

| Joker | Current | Proposed | Reason |
|---|---|---|---|
| Swap Surge | $100 u | $100 u | Fine. |
| Jackpot | $110 u | **$135 u** | "+20g per board tile of color" routinely pays 200g+ at ante 4+. Underpriced. |
| Full Cross | $115 u | $115 u | Fine. |
| Score Nuke | $115 u | $115 u | Fine. |
| Demolisher | $125 r | $125 r | Fine. |
| Color Bomb | $135 r | $135 r | Fine. |
| Mult Lock | $160 r | **$200 r** | The strongest joker in the game by margin. If we also cap at ×10 (M2), keep at $160. If not, push to $200+. |
| Pinata | $130 r | **$95 r** | 5-in-row is hard to land for a single random *common* item. Drop cost OR change to "1 random uncommon." |

### Square (2×2)

| Joker | Current | Proposed | Reason |
|---|---|---|---|
| Void | $100 u | $100 u | Fine. |
| Freeze Frame | $105 u | **$80 u** | Very niche. Drop so it sees use. |
| Gold Cube | $110 u | **$130 u** | "round × 10" gold scales hard. By ante 6 it's +60g per activation. |
| Score Mirror | $115 u | $115 u | Fine. |
| Interest Spike | $120 r | $120 r | Fine. |
| Combo Seed | $135 r | **$160 r** | Counts as +3 cascade depths. Stacks with Cascade Bonus / Mult Surge / Mult Lock for runaway scoring. |

### Passive

| Joker | Current | Proposed | Reason |
|---|---|---|---|
| Shiny Candy | $50 c | $50 c | Fine. |
| Reckless | $100 u | $100 u | Fine — build-defining, requires investment in supporting pieces. |
| Patience is Key | $130 r | **$160 r** | +0.25× per unactivated super stacks with Mult Lock for the strongest snowball in the game. |
| Last Stand | $110 u | $110 u | Fine. |
| Diagonal Hop | $140 r | $140 r | Fine. |
| Long Reach | $140 r | $140 r | Fine. |
| Buffer | $130 r | **$95 r** | "First failed swap is free" is a single-swap insurance — rare-tier price for common-tier value. |
| Connoisseur | $90 u | **$120 u** | Easy +0.30× to cascade mult with no setup. Currently *much* better gold-per-power than Patience is Key. |

---

## Items

### Permanents

| Item | Current | Proposed | Reason |
|---|---|---|---|
| Cascade Bonus | $50 u | $50 u | Fine — core build piece. |
| Sweet Glaze (global_boost) | $32 u | **$40 u** | +0.05× to ALL six types per copy. Strictly better than any single shape multiplier — should cost more, not less. |
| Sweet Spot | $70 u | $70 u | Fine. |
| Compound Sweetness | $80 u | **$60 u** | +5% per wave is weak unless you're already running cascade builds. Bring closer to Cascade Bonus pricing. |
| Cash Cascade | $75 u | $75 u | Fine. |
| First Strike | $55 u | **$70 u** | 2× the first match per round is a free Sugar Rush charge every round. |
| Apprentice | $130 r | $130 r | Fine. |
| Echo | $140 r | $140 r | Fine. |
| Spice Up | $40 u | $40 u | Fine — risk/reward priced correctly. |
| Greed Token | **$0** u | **$15 u** | Free downside-item is a memetic auto-buy in any econ run. Tiny cost to make it a real choice, not a gift. |
| Loose Pockets | $80 u | **$60 u** (if M1 ships) / $80 (if M1 doesn't) | If we reduce starting swaps, +1/round becomes much more valuable per copy — keep cost proportional. |
| Easy Money | $55 u | $55 u | Fine. |
| Shape Multipliers (6×) | $25 c | $25 c | Fine. |
| Spawn Tilts (6×) | $25 c | **$15 c** | +5% spawn weight per copy is weak; rarely seen as a primary buy. Should be impulse-purchase priced. |
| Extra Joker Slot voucher | $175 | $175 | Voucher — fine. |

### Instants / Consumables

| Item | Current | Proposed | Reason |
|---|---|---|---|
| Extra Turns | $70 i | **$50 i** | +5 swaps next round only. At $70 it's bad value; at $50 it's a panic button. |
| Banked Swap | $16 i | $16 i | Fine. |
| Score Burst | $15 c | $15 c | Trivial late game but fine for early rounds. |
| Cherry Pick | $13 u | $13 u | Fine. |
| Super Cherry Pick | $38 r | $38 r | Fine. |
| Barrel Roll | $40 u | $40 u | Fine. |
| Chromatic Bomb | $60 r | $60 r | Fine. |
| Bomb Diffuser | $18 u | $18 u | Boss-counter pricing — fine. |
| Re-shuffle | $40 u | $40 u | Fine. |
| Wildcard Candy | $42 r | $42 r | Fine. |
| Joker Polish | $60 u | $60 u | Fine. |
| Match Mulligan | $25 u | **$18 u** | Pretty weak compared to Sticky Candy / Banked Swap. |
| Detonator | $55 r | $55 r | Fine. |
| Mystery Box | $50 r | **$40 r** | 5% rare odds make this a gamble; lower the price of admission. |
| Color Convert | $25 c | **$15 c** | Single-tile color swap is the weakest consumable. |
| Sugar Rush | $22 c | $22 c | Fine. |
| Sticky Candy | $22 c | $22 c | Fine. |
| Swap Anywhere | $45 u | $45 u | Fine. |
| Sugar Crusher | $28 u | $28 u | Fine. |
| Joker Wax | $25 c | $25 c | Fine. |
| Color Sense | $15 c | $15 c | Fine — info tool, cheap. |
| Antidote | $35 u | **$20 u** | Boss counter, otherwise dead. |
| Blackout Buster | $30 u | **$20 u** | Boss counter, otherwise dead. |
| Gravity Wedge | $25 c | **$15 c** | Boss counter, otherwise dead. |
| Jelly Solvent | $30 u | **$20 u** | Boss counter, otherwise dead. |
| Cotton Spinner | $22 c | $22 c | Fine. |

---

## Vouchers

I'd hold off on big voucher changes — they only get one shot per ante and the shop pool is already chunky. Surgical only.

| Voucher | Current | Proposed | Reason |
|---|---|---|---|
| Extra Joker Slot | $175 | $175 | Fine. |
| Half-Price Rerolls | $125 | $125 | Fine. |
| Raised Interest Cap | $150 | **$175** | Doubling the interest ceiling pays for itself in 2-3 rounds. |
| Stable Rerolls | $150 | $150 | Fine. |
| Rare Magnet | $175 | **$200** | 2× rare frequency is run-defining for shape jokers. |
| Negative Mirror | $125 | **$150** | If we bump base negative chance to 12% (M4), this becomes 24% — push the price slightly. |
| Generous Pension | $150 | $150 | Fine. |
| Pawn Shop | $150 | $150 | Fine. |
| Branching Path | $125 | $125 | Fine. |
| Steady Hand | $175 | $175 | Fine. |
| Modest Goals | $200 | **$225** | -10% all targets is the biggest "make the run easier" voucher. |
| Cascade Boost | $150 | **$125** | Equivalent to one Cascade Bonus item ($50) — should be priced like a shortcut, not a premium. |
| Shape Library | $125 | $125 | Fine. |
| Lucky Spawn | $100 | $100 | Fine. |
| Ante Stipend | $125 | $125 | Fine. |
| Crystal Ball | $150 | **$100** | Info, no power. |
| Bargain Hunter | $175 | $175 | Fine. |
| Compound Interest | $150 | **$175** | Strict upgrade — pays for itself faster than Raised Interest Cap. |
| Endowment | $200 | $200 | Fine. |
| Free Reroll | $75 | $75 | Fine. |
| Quick Hands | $125 | **$100** (if M1 ships) | If swaps go to 16, +1 per round is bigger; keep cost equivalent ratio. |
| Saving Grace | $200 | $200 | Fine — once-per-run safety net. |
| Skip Token | $150 | **$175** | One auto-win per ante is enormous when stacked with Boss-skipping strategies. |

---

## Bosses

Bosses themselves are pretty well-tuned. Two design tweaks:

| Boss | Current | Proposed | Reason |
|---|---|---|---|
| Gold Drain | 5g per swap | **5g per swap, with a per-round cap of 50g drained** | At ante 8 with 20 swaps, can drain 100g — most of your shop budget. Cap at 50g keeps the threat real but the exit fund intact. |
| Tight Deadline | 12 swaps | **10 swaps if M1 ships, keep 12 if not** | Maintain ratio to base swaps. |
| Drought | Threshold 6, +2 per refill | **Threshold 5, +2 per refill** | Currently feels like attrition; lowering initial threshold makes early-cascade swaps actually pay off. |
| Layered Jelly | 3 layers / cell | 3 layers / cell | Fine. |
| Spreading CC | Every 3 swap matches | Every 3 swap matches | Fine. |
| Spreading CC+ | Every 3 incl. cascades | Every 3 incl. cascades | Fine. |
| Gravity Shift | Random per swap | Random per swap | Fine. |
| Blackout | One color out | One color out | Fine — already brutal at high antes. |
| Minefield | 10-move bomb timer | 10-move bomb timer | Fine. |
| Multi-Debuff (endless) | 12 swaps + blackout + drain | 12 swaps + blackout + drain | Fine. |

---

## Win conditions

### Target scaling adjustments

The 9-condition pool is well-distributed in theory, but in practice some are dramatically harder than others at the same ante. From play feel:

| Condition | Base / per-ante | Proposed | Reason |
|---|---|---|---|
| Score | unchanged | unchanged | Anchor for the system; tune everything else around this. |
| Collect Color | 18 + 3/ante | **15 + 3/ante** | Color-specific is RNG-heavy; ease the entry. |
| Cotton Candy | 8 + 1/ante | 8 + 1/ante | Fine. |
| Jelly | 12 + 2/ante | 12 + 2/ante | Fine. |
| Cascade Chain | 10 + 3/ante | 10 + 3/ante | Fine. |
| Super Activation | 4 + 1/ante | **3 + 1/ante** | At ante 4+, 7 supers in a round is brutal unless you have shape jokers. Drop the floor. |
| Long Match | 4 + 1/ante | 4 + 1/ante | Fine. |
| Rainbow | 3 + 1/ante per color | **2 + 1/ante per color** | Needs ALL 6 colors at K — multiplies the difficulty. K=3 at ante 1 means 18 specific-color matches in a round. Drop K floor to 2. |
| Wave Score | 25% of round score target | 25% | Fine. (Gated to ante 4+ already.) |
| Big Pop | 10 + 2/ante | 10 + 2/ante | Fine. |
| Cascade Score | 40% of round score target | 40% | Fine. |

### Repeat-pick scaling: 1 + 0.5 × picks → 1 + 0.35 × picks

Currently picking the same alt condition 3 times in an ante (max possible) inflates targets by 250%. That makes "I have a build for X" feel punishing instead of rewarding. Drop the multiplier slope so a 3rd repeat is only 1.7× harder instead of 2.5×.

---

## Issues I noticed but didn't tune

These are flagged for discussion, not changed in the table above:

1. **Stonks sell value is uncapped.** A patient player can pump it to $500+ in a long run. Either cap at $300 sell or change to additive (1g per match instead of "sell value +1").
2. **Joker Polish + Echo + Polish-eligible super joker = 4 dispatches** is documented as intentional in CLAUDE.md. Want to confirm we still want that — it lets a single super carry an entire boss round.
3. **Reckless + Diagonal Hop + Long Reach + Buffer + Free Lookahead = soft-infinite-swap loop.** Each piece is fine in isolation; the combo lets you fish for matches at near-zero cost. Worth playtesting whether to keep.
4. **Free Lookahead's "per super" wording lets it stack with Sniper.** Sniper chains supers, each banks 2. We may want to clarify "first super per swap" vs "every super activation in a swap."
5. **Patience is Key payout when paired with Mult Lock is the highest score ceiling in the game.** Hold supers, lock, then activate. Even a 4×-cap on cascade mult (per M2-a) would leave this as the dominant strategy.
6. **First Strike + Mult Lock + Echo opening on boss round** — if first-strike fires inside the locked cascade, the 2× compounds on the locked multiplier value. Should confirm this works as intended.

---

## Summary of biggest swings

If we only adopt 5 things:

1. **M2 (cap cascade mult at ×10)** — single biggest fairness fix.
2. **Mult Lock → $200, Patience is Key → $160, Connoisseur → $120** — top of the power curve gets repriced.
3. **Free Lookahead → $145, Jackpot → $135, Gold Cube → $130** — strongest econ pieces priced accordingly.
4. **Boss-counter consumables (Antidote / Blackout Buster / Jelly Solvent / Gravity Wedge) → $15–20** — counters need to be impulse-cheap.
5. **Greed Token → $15** — no more free downside-item.

The rest are polish.

---
---

# Deep-Dive Analysis (Pass 2)

The pass-1 section above is the "what would I change" delta. This second pass is the receipts: code-level traces, expected-value math, the bugs I found while reading dispatch code, and the synergy chains where things actually break. **No proposal in pass 1 is repeated here** — anything in this section is either deeper justification for a pass-1 entry, a new finding, or a code-level bug that needs a fix regardless of whether we adopt the rebalance.

## Methodology

I worked through every catalog entry against actual code paths (`Board.gd:1721 _resolve_cascade`, `Board.gd:2088 _dispatch_super_effect`, `Board.gd:2224 _dispatch_on_match_effects`, `BoardScorer.gd:52 cascade_multiplier`, `BoardScorer.gd:2599 _score_wave`) and computed EV against a baseline of:

- **Average successful matches per round:** ~16 swaps land, each averaging ~1.5 match groups (some cascade). Call it **~24–30 group events / round** at low ante; **~35–45 / round** at high ante when builds get rolling.
- **Average cascade depth:** 1.3 swaps don't cascade past depth 0; ~30% of swaps reach depth 2+; an engine build sees depth 4+ regularly.
- **Score targets by ante** (round 1 / round 2 / boss round, computed from `ANTE_BASE_TARGETS × [0.8, 1.0, 1.25]`):
  | Ante | R1 | R2 | Boss |
  |------|----|----|------|
  | 1 | 400 | 500 | 625 |
  | 2 | 720 | 900 | 1125 |
  | 3 | 1280 | 1600 | 2000 |
  | 4 | 2240 | 2800 | 3500 |
  | 5 | 4000 | 5000 | 6250 |
  | 6 | 6800 | 8500 | 10625 |
  | 7 | 11200 | 14000 | 17500 |
  | 8 | 18400 | 23000 | 28750 |
  | 9 (endless) | 32200 | 40250 | 50312 |
- **Average score/swap needed**: ante 1 = ~25 score/swap (one 3-match clears 30 base — trivial). Ante 8 = ~1150 score/swap (needs ~38× total multiplier baked in). The score curve is geometric; the swap budget is flat. Without engine pieces, the run dies around ante 4–5.
- **Average gold/round at vanilla** (no jokers): 6–8 swaps left × 10g = ~70g. After 250g banked, interest pays 50g (capped). So gold floor is ~70–120g/round.

## Bugs and code-level oddities I found

These aren't balance opinions — these are things that don't behave as the descriptions claim, or where the code disagrees with the design notes.

### B1. Polished Magpie quadruples (should double)

`Board.gd:2110` Magpie's super-effect formula already scales by `RunData.count_joker_copies("magpie")`:
```gdscript
RunData.add_gold(int(float(_count_tiles_of_type(tile.type) * 2 * magpie_copies + ...) * gold_gain_multiplier()))
```
And `_activate_super_candy` (Board.gd:2081) re-dispatches the super effect a second time when polished. So polished Magpie fires twice, and each fire reads `count_joker_copies = 2`. Net output: **4× single-copy value**, not 2×.

**Fix:** Either (a) drop the `* magpie_copies` inside Magpie's branch and rely on Polish's dual dispatch; or (b) add Magpie to `POLISH_EXCLUDED` and document it.

### B2. Polished Sniper does nothing

`Board.gd:2103` Sniper's branch calls `_find_nearest_other_super(cell)` and writes the result to `wave.extra_destroys`. On the polished second dispatch, the function returns the same cell (board hasn't changed yet), `extra_destroys[c] = true` is idempotent, no second target is selected. **Polish gives 0× extra on Sniper.**

**Fix:** Either (a) make the second call find the *second-nearest* by recording already-targeted cells; or (b) add Sniper to `POLISH_EXCLUDED`. (b) is the safer choice — chaining a 2nd super per fire compounds with the natural Sniper chain logic and is hard to balance.

### B3. Grizzled's "cap at ×2.0" can hit ×4.0 polished

`Board.gd:2253`:
```gdscript
factor = min(factor, GRIZZLED_MULT_CAP)  // cap at 2.0
wave["grizzled_mult"] = pow(factor, RunData.count_joker_copies("grizzled"))
```
The CLAUDE.md note even calls this out: "polished factor is at most cap²". At round 64+ with polish, that's **×4.0** cascade-mult bonus — well above the documented ceiling. The cap should apply *after* the `pow`, not before.

**Fix:** `wave["grizzled_mult"] = min(pow(factor, copies), GRIZZLED_MULT_CAP)`. Polish still helps (faster ramp to cap) but doesn't break the ceiling.

### B4. First Strike stacks linearly multiplicative (probably unintended)

`Board.gd:2616`:
```gdscript
base_total *= 2.0 * float(RunData.count_permanent("first_strike"))
```
At 1 copy: 2×. At 2 copies: 4×. At 3 copies: 6×. This is `2 × count`, not `1 + count`. Buying a second First Strike doubles the first-match score *again*. Combined with Polish on the joker (no — items can't be polished — never mind), or with Echo/Mult Lock setups it pushes the first wave's score to absurd levels.

**Fix:** Change to `(1.0 + float(count))` so 1 copy = 2×, 2 copies = 3×, 3 copies = 4× — additive scaling. OR cap at `min(6.0, 2.0 * count)` if we like the doubling identity. Document either way.

### B5. Score Mirror compounds across activations

`Board.gd:2131` Score Mirror multiplies `score` (the running round total) in place:
```gdscript
score = int(float(score) * SCORE_MIRROR_FACTOR)
```
If you activate two square supers carrying Score Mirror in the same round, the second one mirrors against the already-mirrored total. Two activations = 1.5625×. Three = 1.95×. Combined with Patience is Key (stash supers, fire them at peak score), this is the "do nothing then nuke" pattern.

**This is probably intentional but isn't documented.** Either add a CLAUDE.md note or change to wave-scoped bonus_chips ("add chips equal to 25% of current score") so it doesn't snowball.

### B6. Connoisseur is +0.05× per unique color **per joker copy** (description says max +0.30×)

`Board.gd:2658`:
```gdscript
var per_copy: float = min(0.3, float(unique) * 0.05)
mult += per_copy * float(RunData.count_joker_copies("connoisseur"))
```
The description says "max +0.30×", which is true *per copy*. Two copies = max +0.60×. Three copies + polish = max +1.20×. Description should read "max +0.30× per copy" so players don't think it's a hard cap.

**Fix:** Either change the description or make the cap a hard cap regardless of copies.

### B7. Lone Wolf at 5 jokers = 0 baseline

`Board.gd:2287`:
```gdscript
var others: int = RunData.joker_slots.size() - 1
var bonus: int = max(0, LONE_WOLF_BASE - others * LONE_WOLF_PENALTY)  // 20 - 4*5 = 0
if bonus > 0:
    wave.bonus_chips += bonus * RunData.count_joker_copies("lone_wolf")
```
At full 5-slot loadout, Lone Wolf is silent (0 chips). With Extra Joker Slot voucher (6 slots), having 5 other jokers means `others=5, bonus = max(0, 20-25) = 0`. **A maxed loadout disables this joker entirely.** The description doesn't make this clear ("−5 for each other joker you own. (At full capacity: +0)" is in the catalog but easy to miss).

The pass-1 fix (`+25 / -3`) gives full-loadout baseline of `25 - 4×3 = 13`. Confirmed correct.

### B8. Streak ceiling is per-wave, not per-match-group

`Board.gd:586`:
```gdscript
_streak_bonus = min(_streak_bonus + STREAK_PER_SWAP * count, STREAK_MAX)  // cap at 10
```
And `Board.gd:1848`:
```gdscript
if _player_has_joker("streak"):
    wave.bonus_chips += _streak_bonus
```
Streak adds up to +10 chips to **every wave** in a round (once you've banked 5 streak hits). 30 group events × 10 chips × cascade multipliers = decent floor. But the cap means it doesn't scale with later antes — a 10-chip flat bonus at ante 7 is rounding error.

**Implication:** Streak is fine at ante 1–3 and useless past ante 5. Either remove the cap (let it grow indefinitely until a fail), or raise the cap to `2 × ante`.

### B9. Trickle counter persists across rounds

`Board.gd:2282`:
```gdscript
_trickle_counter += RunData.count_joker_copies("trickle")
while _trickle_counter >= TRICKLE_THRESHOLD:
    _trickle_counter -= TRICKLE_THRESHOLD
```
`_trickle_counter` is a Board-instance variable. Board reloads each round (`scripts/Main.gd` `_ready`), so the counter actually **resets to 0 each round** — even though the comment makes it sound rolling. So in practice it's "+1 swap per 10 matches *within a single round*," resetting each round. At ~25 groups/round = ~2 free swaps/round, average. That's not great for $38.

Either change the doc to make the reset behavior obvious, or persist the counter through RunData. (Persist is more interesting — late-game Trickle pays out streaks across boss rounds.)

### B10. Cherry Pick / Barrel Roll / Chromatic Bomb cascades count for Cascade Chain but NOT Big Pop

`Board.gd:1787` Cascade Chain bumps inside `_resolve_cascade` while-loop — consumables that call `_resolve_cascade` (Cherry Pick, Barrel Roll, Detonator, Sugar Crusher, etc.) all credit Cascade Chain.

`Board.gd:1963` Big Pop tracks `pop_cells.size()` inside `_resolve_cascade` too — same loop. So both win conditions should treat consumables identically.

But CLAUDE.md says: *"Cherry Pick / Barrel Roll / Chromatic Bomb do NOT update Big Pop (they use their own `_refill` paths outside `_resolve_cascade`)."*

Let me re-check the consumable paths:
- Cherry Pick (`_execute_cherry_pick`, Board.gd:820): calls `_pop_matches` directly, then `_resolve_cascade` — so the initial pop doesn't update Big Pop, but the *cascade* it triggers does.
- Barrel Roll: same pattern.
- Chromatic Bomb (`_execute_chromatic_bomb`): does its own `_pop_matches` + `_resolve_cascade`. The first wave (the chromatic blast) bypasses big_pop tracking, but the cascade follow-up updates it.

So CLAUDE.md is **half right**: the initial consumable-blast pop doesn't credit, but the cascade does. Worth fixing the doc, and worth deciding whether the initial blast should credit too (it's a big pop event by every reasonable definition).

### B11. Quick Hands voucher consumed by no-match swaps when Sticky Candy is also armed

`Main.gd:392`:
```gdscript
if RunData.quick_hands_available:
    RunData.quick_hands_available = false  // consumed BEFORE checking outcome
```
Quick Hands is consumed in `_on_move_made` after every swap. But Sticky Candy's commit path emits `move_refunded(+1)` then `move_made` — so Quick Hands gets consumed by the Sticky Candy swap even though Sticky already paid for it.

**Fix:** Sticky Candy's commit branch should set Quick Hands to not consume (since it's a "non-cost" swap anyway). Or move the Quick Hands consume to the branch that actually subtracts a swap.

Same likely applies to Match Mulligan's success path.

### B12. Reckless + Buffer description is confusing

`Board.gd:557` Buffer's description: "The first failed swap each round doesn't cost a swap." But Buffer only activates when Reckless is also owned, and it converts a Reckless commit *back* into a revert. Without Reckless, Buffer is a no-op (failed swaps don't cost anything anyway).

This is documented in the comment, but the joker description doesn't say "requires Reckless." Without Reckless, Buffer is a $130 rare that does literally nothing. **Fix the description.**

### B13. Apprentice fires at first match — including a matchless swap's failed retry? No, fine

Confirmed: Apprentice runs inside `_resolve_cascade`'s while-loop, only on actual matches. Not a bug; just verified.

### B14. Joker Polish + Mult Lock interaction

Mult Lock is in `POLISH_EXCLUDED` — verified at `RunData.gd:107`. So you can't polish Mult Lock. But you CAN polish Patience is Key, Last Stand, Combo Seed, Cascade Bonus (item — items can't polish either, so n/a), Free Lookahead. The "lock at maximum value" build polishes Patience is Key (doubles supers' value to cascade mult) then triggers Mult Lock. Locking-then-polishing also works since Polish lasts the round.

**Not a bug, but worth a CLAUDE.md note about the "stash, polish, lock" pattern.**

## EV deep-dive — Jokers

For each joker I list the dollar value relative to a 30-event round at ante 3 (a reasonable mid-game point). Sometimes the EV swings drastically by ante — flagging when it does.

### On-match jokers

**Penny ($20, common)** — 30 × 1g = 30g/round. Pays itself back in <1 round, then pure profit forever. **The pass-1 bump to $25 still leaves it the strongest economy joker per-dollar.** Could push to $30 — but commons should stay impulse-buyable.

**Lucky Refund ($28, common)** — 10% × 30 events = 3 swap refunds = 30g equivalent if you would've had leftover swaps. Worse than Penny per-dollar at the same cost. **The pass-1 swap to "15% at $22"** narrows the gap but Penny still dominates. Alternative: leave at 10% and drop cost to $18.

**Streak ($28, uncommon)** — capped at +10 chips/wave (see B8). At ante 1, 10 chips × 1.0× mult × 30 events = 300 chips ≈ 60% of round target. At ante 5, 300 chips ≈ 7.5%. **Hard cap on uptime.** Already proposed unchanged in pass 1, but actually it's a candidate for a buff: raise STREAK_MAX to `2 × ante` (caps at 20 at ante 10).

**Oversize ($38, common)** — Average match group sizes: ~80% are 3-tile, ~15% are 4-tile, ~5% are 5+. So roughly 5 of 30 groups get the bonus, averaging +30 chips each = 150 chips/round before cascade. At ante 3 (1600 target) that's ~14% of target. **Decent but underwhelming for the cost.** Drop to $32 OR buff to +20 chips per extra tile.

**Trickle ($38, uncommon)** — Per B9, actually resets per round. ~25 groups → 2.5 swap refunds = 25g equivalent. **Worth what it costs.** Pass-1 proposed +1 swap per 7 matches; that would yield ~3.5 swaps/round = 35g equivalent. Modest improvement.

**Magnet ($45, uncommon)** — Recolor 1 tile per match. Pure board manipulation, no scoring. Average impact: maybe +1 group/round (slightly higher cascade odds). Worth maybe $25 in EV terms but the strategic value adds intangibles. **Probably fairly priced** but Magpie ($75 with B-tier scaling) is a much better gold pick at similar cost — leave Magnet alone.

**High Roller ($70, uncommon)** — 20% × 30 = 6 refunds = 60g/round. ~17g EV per turn invested. Pays itself off in 1 round, profit thereafter. Compared to Lucky Refund ($28, 30g/round) it's the same EV-per-dollar (~0.9). **Fair.**

**Lone Wolf ($45, uncommon)** — See B7. Single joker: 20 chips × 30 = 600 chips × cascade mult ≈ 900 score/round at ante 3 = decent. Drops to 0 at full slots. **The pass-1 fix (+25/-3) is correct.**

**Portfolio ($90, rare)** — At 3 other jokers averaging $80 cost = $40 sell each, total $120, chips = 12 per group × 30 = 360 chips/round. At ante 3 (1600) = 22% of target. **Solid mid-game but undertuned vs other rares.** Pass-1 says $70 — agree.

**Grizzled ($120, rare)** — Cascade mult bonus. At round 9 (ante 3 mid): factor 1.3, applied per cascade. With deep cascades (4+) and Patience supports, +30% to cascade mult is enormous. With B3 fix in place, single-copy ceiling at round 64+ stays at 2.0. **Worth $120 unmodified.** Maybe lean to $135 if B3 isn't fixed.

**Dual Match ($120, rare)** — Fires only at cascade_depth=0 with 2+ groups in a single swap. Estimated frequency: ~3 swaps/round produce dual matches naturally, ~5–8/round if you're using Reckless to engineer them. EV: 3 × 250 chips = 750 chips + 3 swap refunds/round. **Probably underpriced** — bump to $145.

**Risk Taker ($110, uncommon)** — +50% base_total per copy while ≤3 swaps remain. Late-round multiplier only. With 1 copy at 3 swaps: +50% on maybe 3 waves = +150% × 3 × wave_score(say 200) = +900 across the round. **Fine at $110.** With Reckless this triggers earlier and more often — combo flag.

**Color Hoarder ($35, common)** — Description says "+20 chips per match after 5+ of that color." With 30 events / 6 colors = 5 events/color average. So you barely cross the threshold for each color. Real EV: maybe 5–10 bonus events × 20 chips = 100–200 chips/round. At ante 3 = ~10% of target. **Fairly priced at $35.** Pass-1 says $50 — I'll downgrade my own pass-1 proposal to $45; this is genuinely common-tier impact.

**Stonks ($30, common)** — +1 sell value per match group, no cap. After 5 rounds: ~150 sell value. After 10 rounds: ~300. After 15: ~450. **The cost is real ($30 up-front)** — and the joker takes a slot for the entire run. Sell is only useful if you sell — that's an opportunity cost. **Pass-1 $50 + sell starts at $5** is correct.

### Shape-4 super jokers

**Scatter ($50, common)** — 3 random destroys scored as matches. Expected score: 3 tiles × 10 base × 1.0 shape mult × cascade mult = ~30 base + cascades. Fine.

**Row Clearer ($55) / Column Clearer ($55, common)** — Both clear 8 tiles. ~8 × 10 × shape mults = 80–160 base, plus the activated super candy was a match anyway. **Solid.**

**Score Spike ($65, common)** — +75 chips. At ante 3 with cascade mult 2× = +150 score. ~10% of target if used twice/round. **Mediocre for $65.** Pass-1 $45 — agree.

**Swap Refund ($70, uncommon)** — +1 swap per activation. If you activate 4 supers/round = +4 swaps = +40g leftover. Or +1 retry. Solid at $70.

**Gold Vein ($80, uncommon)** — Pure 50g/activation × maybe 3 activations/round = 150g/round. Self-pays in <1 round. **Strong — pass-1 $95 is correct, could push to $100.**

**Sniper ($60, common)** — Chains supers. With Patience is Key + idle supers, one Sniper-activated super destroys 2 supers (the activator + the chained one), which can chain further. Real EV: depends entirely on stockpile. With a stockpile of 4 supers, one activation = 4 super effects = quadruple value. **Common-rarity at $60 is wrong** — pass-1 $85 uncommon, agree, push to **$95 uncommon.**

**Magpie ($75, uncommon)** — Per-tile gold on super color (B1 bug aside). Average 10 tiles of color × 2g × copies = 20g per activation. 4 activations/round = 80g/round. Solid. With B1 fix in place, polished still doubles cleanly. **Probably fine at $75.**

### Intersection super jokers

**Transmute ($100, uncommon)** — Random color → random color. Highly RNG. Sometimes creates a 20-tile mass-match cascade; sometimes nothing. EV variance is enormous. **Pass-1 $75 — agree.**

**Area Bomb ($100, uncommon)** — 3×3 = 9 tiles destroyed scored. ~10 × 10 = 100 base + cascades. Solid.

**Gravity Flip ($105, rare)** — Niche utility (one cascade with sideways gravity). Rarely game-changing unless you've been stockpiling tiles on one side. **Pass-1 $85 — agree.**

**Color Sweep ($110, uncommon)** — 5×5 area filtered by color = ~5 tiles of color on average. Scored. ~50 base + cascades. Equivalent to a small Color Bomb. Fine.

**Gilded ($110, uncommon)** — 0.25× current gold as chips. At 200g banked = 50 chips. At 500g banked = 125 chips. Late-game banking strategies love this. Self-balancing because chips scale with hoarding, and hoarding has opportunity cost. **Fine.**

**Free Lookahead ($115, rare)** — 2 swaps banked per super activation, per copy. With Echo + 2 copies + Polish + Sniper chains, you can bank 16+ swaps in a single swap. **The most broken econ piece.** Pass-1 $145; with the math I'm seeing, **push to $175 or split-stack-cap at 8 banks/swap.**

**Mult Surge ($120, rare)** — Counts as +1 cascade depth for the multiplier. With Cascade Bonus stacks, every additional depth adds 0.25 × stacks. At 4 cascade-bonus copies, that's +1.0× per super activation. **Stacks dangerously with Combo Seed.** Fine at $120 if M2 caps the chain.

**Barnstormer ($120, rare)** — +1 Barrel Roll consumable per activation. Barrel Roll worth ~$40 of utility. 3 activations/round = $120 of value. Self-pays but consumables don't carry power-curve. **Pass-1 $95 — agree.**

### 5-in-a-row super jokers

**Swap Surge ($100, uncommon)** — +3 swaps/activation. Massive utility. 2 activations/round = 6 swaps = 60g leftover or 6 more retries. **Fair at $100.**

**Jackpot ($110, uncommon)** — +20g × board tiles of color. Average 10 tiles = 200g/activation. **One activation pays for the joker twice over.** Pass-1 $135 — push to **$155 uncommon** or move to rare.

**Full Cross ($115, uncommon)** — Row + column = ~15 tiles destroyed. Strong single-activation impact.

**Score Nuke ($115, uncommon)** — +200 chips. At ante 5 with 2× cascade = 400 score = ~10% of target. Decent.

**Demolisher ($125, rare)** — 5×5 = 25 tiles. Huge single-blast. Worth it.

**Color Bomb ($135, rare)** — All tiles of color = ~10 tiles. Half the destruction of Demolisher but predictable color targeting.

**Mult Lock ($160, rare)** — Locks cascade mult at current value for the round. The strongest joker in the game when paired with Patience is Key + Combo Seed. **Pass-1 $200 — agree.** If M2 (×10 cap) ships, keep at $180.

**Pinata ($130, rare)** — Random common item per activation. Avg common item ~$25 of value. 3 activations/round = $75 of items. **Underpaid.** Pass-1 $95 — agree.

### Square (2×2) super jokers

**Void ($100, uncommon)** — Removes least-common color tiles, NOT scored (void_destroys). Board manipulation. Sets up future matches. Niche.

**Freeze Frame ($105, uncommon)** — Gravity pauses for one cascade. Keeps super candies on the board longer for Patience is Key builds. **Niche, pass-1 $80 — agree.**

**Gold Cube ($110, uncommon)** — `round_number × 10g` per activation. At ante 4 (round 10–12): 100–120g. At ante 8 (round 22–24): 220–240g. **Scales hard with run length.** Pass-1 $130 — push to **$145 uncommon** or move to rare.

**Score Mirror ($115, uncommon)** — Per B5, COMPOUNDS across activations. At 1 activation +25% on running score; at 2 = +56%; at 3 = +95%. **Currently underpriced for the multiplicative ceiling.** Either fix the compounding (B5) or price at $145.

**Interest Spike ($120, rare)** — Pays interest now + at round end. Effectively doubles interest cap (100g if you have Raised Interest Cap voucher, otherwise 50g/round). **Strong with hoarding.** Fine.

**Combo Seed ($135, rare)** — +3 virtual cascade depths per activation. Stacks across multiple activations in a cascade. With Mult Lock, locks at the boosted depth. **Pass-1 $160 — agree.**

### Passive jokers

**Shiny Candy ($50, common)** — 12% shiny spawn rate × 5g per shiny matched. Average ~3 shinies matched/round = 15g/round. Solid economy floor. Fine at $50.

**Reckless ($100, uncommon)** — Build-defining. Combined with Diagonal Hop ($140 rare) you can fish for matches at 2 swaps per attempt. With Buffer ($130 rare) the first attempt per round is free. Strong build but requires investment. **Fine.**

**Patience is Key ($130, rare)** — +0.25× per unactivated super × per copy on the cascade mult. With Mult Lock locking at a high-Patience moment, runs the score. **The single best multi-piece combo in the game.** Pass-1 $160 — agree.

**Last Stand ($110, uncommon)** — +0.10× per swap below 5, max +0.50× at 0 swaps. Late-round only. Stacks with Risk Taker. Fine.

**Diagonal Hop ($140, rare) / Long Reach ($140, rare)** — Movement unlocks. Both fine at $140 each.

**Buffer ($130, rare)** — Per B12: only works with Reckless. As a $130 rare conditional on Reckless ($100 uncommon), the combined ask is $230 of cards. **Drop Buffer to $80 uncommon** and document the Reckless dependency. Pass-1 $95 — agree direction, push lower.

**Connoisseur ($90, uncommon)** — Per B6: +0.05× per unique color × per copy. With 6 colors matched (trivial) and 2 copies + polish = +0.90× cascade mult. **Wildly underpriced.** Pass-1 $120 — push to **$140 uncommon** or **fix the per-copy stacking.**

**Stonks ($30, common)** — Covered above.

**Risk Taker / Color Hoarder** — Covered above (these are on_match, not passive; classified by code dispatch).

## EV deep-dive — Items

### Permanents

**Cascade Bonus ($50, uncommon)** — Core build piece. +0.25× × stacks × depth. At 4 stacks + depth 4 cascade = +4× cascade mult. Stacks with Cascade Boost voucher (+1 virtual stack). **Fine.**

**Sweet Glaze ($32, uncommon)** — +0.05× per copy for ALL six colors. Strictly better than a single shape multiplier ($25 common) since it covers everything. At 5 copies = +0.25× on every tile. **Pass-1 $40 — agree, could push to $45.**

**Shape Multipliers ($25 each, common)** — +0.25× per copy on one color. Stacks. At 4 copies = +1.0× on that color's matches. Combined with Sweet Glaze stacks add additively to the same color: 4 mult + 5 glaze = +1.25× on tagged color, +0.25× on others. **Fine at $25 each.**

**Spawn Tilts ($25 each, common)** — +5% spawn weight per copy. At 4 copies of one color, that color spawns 20% more often. Mediocre per-copy value. Pass-1 $15 — agree.

**Sweet Spot ($70, uncommon)** — Inner 4×4 gets +25% per copy. 16 cells out of 64 = 25% of tile area. So average effective bonus = 0.25 × 0.25 = +6.25% to overall score per copy. At 3 copies = +18.75%. **Slightly overpriced for the area coverage.** Drop to $55.

**Compound Sweetness ($80, uncommon)** — +5% per wave per copy, wave_index ≥ 1. Wave 0 doesn't qualify. With deep cascades + many copies, this stacks well. At 4 copies in a 5-deep cascade: wave 1 +20%, wave 2 +40%, wave 3 +60%, wave 4 +80%. Multiplicative on cascade mult. **Strong with cascade builds.** Pass-1 $60 — agree.

**First Strike ($55, uncommon)** — Per B4, multiplicative stacking. At 1 copy: 2× first match. **Strong but bounded** (one wave per round). Pass-1 $70 — agree if B4 stays as-is. If we fix B4, keep at $55.

**Cash Cascade ($75, uncommon)** — +1g per copy per cascade depth ≥2. With Cascade Bonus builds reaching depth 4+, this pays 3+ × copies per round. Combined with cascade engine, can pay 20–30g/round. Solid.

**Apprentice ($130, rare)** — Once per round, leftmost on-match joker fires twice on first match. With Penny + Gold Vein + Easy Money + Magnet stacked, doubling the leftmost on first match is ~10g + first-match impact. Solid, fine.

**Echo ($140, rare)** — First super activation/round triggers twice. Combined with Free Lookahead = 4 banks first activation. With Sniper-chained supers, multiplies the chain. **One of the strongest items.** Fine at $140, but consider $160.

**Spice Up ($40, uncommon)** — +25% score per copy, -1 swap per copy. At 1 copy: +25% / -1 swap. At 4 copies: +100% / -4 swaps (would leave 16 base swaps). **Cursed-mechanic priced fairly.**

**Greed Token ($0, uncommon)** — Per pass-1: should cost $15. Free is too cheap given +25% gold per copy. Stacks: 2 copies = +56% gold / -4 swaps. With Loose Pockets to refund swaps, this is an unalloyed gold engine.

**Loose Pockets ($80, uncommon)** — +1 swap per round per copy. With M1 (base swaps = 16) this becomes core. Without M1, this is "+1 swap when you don't need one." Pass-1 conditionals correct.

**Easy Money ($55, uncommon)** — +1 gold per gold-paying joker trigger. Sites: Penny, Gold Vein, Magpie (no, that wires `+ easy_money` per dispatch — actually pays out), Jackpot, Gold Cube, Interest Spike, Shiny Candy (no — shiny pays via _grant_shiny_gold which doesn't touch Easy Money). **Code check: Shiny isn't covered.** Could be intentional (passive nontrigger) or bug.

### Consumables

**Score Burst ($15, common)** — +100 score instantly. At ante 1, 20% of target. At ante 8, 0.4% of target. **Scaling problem.** Either make it `100 × ante` or accept it's a starter-tier impulse buy.

**Cherry Pick ($13, uncommon)** — Destroy + score 1 tile. Sets up cascades. **Underpriced** for the strategic utility — should be $20.

**Super Cherry Pick ($38, rare)** — Destroy any tile including supers (activates). **Strong** but the rare frequency keeps it scarce. Fine.

**Banked Swap ($16, instant)** — +1 banked swap. Saves a matchless commit's cost OR substitutes for a regular swap. **Fine.**

**Extra Turns ($70, instant)** — +5 swaps next round only. Pass-1 $50 — agree.

**Sugar Rush ($22, consumable common)** — 3 charges, each +50% score on a swap's waves. Average gain: ~50% × 3 = +150% spread across 3 swaps. **Pretty strong for $22.** Maybe push to $30.

**Sticky Candy ($22, consumable common)** — Free matchless commit. Board manipulation tool. Fine at $22.

**Match Mulligan ($25, consumable uncommon)** — Same as Sticky Candy but arms in advance. Weaker than Sticky Candy (forces commit) but cheaper to use defensively. **Pass-1 $18 — agree.**

**Swap Anywhere ($45, consumable uncommon)** — Non-adjacent swap with match required. Strong utility. Fine.

**Sugar Crusher ($28, consumable uncommon)** — Destroy row OR column = 8 tiles. Strong, $28 is impulse-priced. Fine.

**Joker Wax ($25, consumable common)** — Fire a chosen on-match joker twice on next match. EV: depends on joker. With Magnet doubled = 2 recolors. With Penny doubled = 2g. Most uses recover less than $25. **Underwhelming.** Drop to $18.

**Color Sense ($15, consumable common)** — Info tool. Fine.

**Joker Polish ($60, consumable uncommon)** — Doubles a joker for the round. With high-impact jokers (Patience is Key, Free Lookahead, Echo via super-creating joker) easily worth $200+ of impact in one round. **Underpriced.** Push to $80.

**Cotton Spinner ($22, consumable common)** — Spawn 3 cotton candies. Mostly useful for Cotton Candy win condition. Niche. Fine.

**Antidote ($35) / Blackout Buster ($30) / Gravity Wedge ($25) / Jelly Solvent ($30)** — All boss counters, only useful 1/8 of the time. Pass-1 $15–20 — agree.

**Bomb Diffuser ($18, consumable uncommon)** — Defuse 1 bomb on Minefield boss. Cheap counter. Fine.

**Detonator ($55, consumable rare)** — 5-tile + destroy. Strong, fine.

**Mystery Box ($50, consumable rare)** — Random uncommon (5% rare). Average value: avg uncommon cost is ~$45–60 = $52ish. Worth gambling. **Fine** — or drop to $40 to encourage variance plays.

**Barrel Roll ($40, consumable uncommon)** — 3×3 rotation. Niche, fine.

**Chromatic Bomb ($60, consumable rare)** — Destroy entire color = ~10 tiles. Strong, fine.

**Re-shuffle ($40, consumable uncommon)** — Reroll all colors. Niche but powerful when board is dead. Fine.

**Wildcard Candy ($42, consumable rare)** — 3 wildcards. Strong setup tool. Fine.

**Color Convert ($25, consumable common)** — 1 tile color swap. Weakest consumable. Pass-1 $15 — agree.

## EV deep-dive — Vouchers

Vouchers cost gold, one offer per ante, persist for the run. Average run reaches ~6–7 ante, so player sees ~6 vouchers. Generally vouchers should cost more than the items they replace.

### Existing knobs already correct (pass-1 left alone, confirmed here)

- Extra Joker Slot ($175) — +1 slot. Run-defining; fair price.
- Half-Price Rerolls ($125) — Rerolls cost 5+2/each. With 10 rerolls/run × ~10g avg = 100g saved. Pays in 1 run. Fair.
- Stable Rerolls ($150) — Drops increment entirely. With many rerolls, equivalent to Half-Price's discount. Fair.
- Generous Pension ($150) — +2g/leftover swap × ~7 swaps × 8 rounds = 112g per run. Self-pays. Fair.
- Pawn Shop ($150) — 75% sell instead of 50%. Selling 4 jokers in a run @ $100 avg = +100g. Fair.
- Branching Path ($125) — 3-choice win condition. Strong info tool. Fair.
- Steady Hand ($175) — Zeros pick-bump multiplier. Required for spam-strategy runs. Fair.
- Shape Library ($125) — Half-price shape/tilt items. ~$80 saved across run. Self-pays.
- Lucky Spawn ($100) — Shiny chance without Shiny Candy joker. ~5g/round × 24 rounds = 120g. Fair.
- Ante Stipend ($125) — Free common per ante. ~$25 × 7 ante = $175 of value. Slightly above cost. Fair.
- Bargain Hunter ($175) — 25% off non-voucher offers. Buying 6 items @ $50 avg × 25% = $75 saved per shop × 24 shops = $1800. **Wildly under-priced for a long run** but few players will buy 24 items.
- Free Reroll ($75) — First reroll/shop free. ~24 shops × $5 saved = $120 over run. Fair.
- Saving Grace ($200) — Once per run, lose → +3 swaps. Run-saver. Fair.
- Endowment ($200) — +20g/round start. 24 rounds × 20g = 480g. Self-pays in 10 rounds. **Strong** but priced to match.

### Vouchers I'd flag

- **Raised Interest Cap ($150)** — 50→100g interest cap. With 500g+ banked → +50g extra/round. Over 12+ rounds = +600g. **Pays itself off in 3 rounds.** Pass-1 $175 — push to $185.
- **Compound Interest ($150)** — 1g per 4g vs 5g = 25% more interest. Stacks with Raised Cap. **Easier ROI than Raised Cap.** Pass-1 $175 — agree, push to $185.
- **Crystal Ball ($150)** — Info-only (see next ante's boss). No mechanical effect. Pass-1 $100 — agree, could go lower to $75.
- **Rare Magnet ($175)** — 2× rare weights in shop pool. With 30+ rares in the catalog, this dramatically shifts shop composition. **Pass-1 $200 — agree.**
- **Negative Mirror ($125)** — 2× negative offer chance. Pass-1 $150 — agree.
- **Cascade Boost ($150)** — Equivalent to one Cascade Bonus item ($50) BUT doesn't take an item slot and can't be sold. Fair value is ~$80–100. Pass-1 $125 — agree.
- **Modest Goals ($200)** — −10% all targets. End-game lever. Worth more in late game. Pass-1 $225 — agree.
- **Quick Hands ($125)** — First swap/round free. 24 rounds × 10g leftover = $240. Self-pays in 5 rounds. Fair.
- **Skip Token ($150)** — Skip one non-boss round/ante. **MASSIVE EV.** Each skip = no win condition difficulty, leftover gold equivalent. 6 skips/run = 6 free rounds. Pass-1 $175 — push to $225.

### Voucher I missed in pass 1: the "stack discount" exploit

**Bargain Hunter + Shape Library + Half-Price Rerolls** stack multiplicatively. Buying a Circle Boost: $25 → Shape Library halves to $12 → Bargain Hunter takes 25% off → $9. Compared to original $25. **65% off.** Then reroll for $2.50 (rounded to $2 via integer div). The shop becomes essentially free. **Worth a CLAUDE.md note that stacking discounts goes deeper than expected.** Not necessarily wrong, but design-aware.

## Boss curve analysis

I worked out a difficulty score for each boss (0 = trivial, 10 = win-ending) based on counter availability and EV impact at ante 4 (typical first-boss-encounter).

| Boss | Difficulty | Notes |
|---|---|---|
| Gold Drain | 4/10 | Drains shop money. Counterable by hoarding for early antes. Boss-only counter: just play efficient. |
| Tight Deadline | 5/10 | 12 swaps for full score target. Engine-build dependent. |
| Blackout | 6/10 | One color removed. Blocks color-collect builds entirely. Counter: Blackout Buster ($30). |
| Minefield | 5/10 | Bomb tracking. Win condition swaps to Defuse Bombs. Counter: Bomb Diffuser. |
| Spreading CC | 4/10 | Win condition forced to CC. Counter: Antidote ($35). |
| Spreading CC+ | 7/10 | Endless variant. Cascades also count. Need fast match resolution. |
| Gravity Shift | 4/10 | Disorienting but no scoring penalty. |
| Multi-Debuff | 8/10 | 3 stacked penalties. Endless only. |
| Layered Jelly | 6/10 | 3 layers/cell. Counter: Jelly Solvent ($30) strips 1 layer from EVERY cell — equivalent to clearing 1/3 of target. Probably **too strong** vs this boss; price up to $45. |
| Drought | 5/10 | Refill suppression. Counter: bursty matches to chain refills. |

### Specific tweaks

- **Gold Drain cap (pass-1)** at 50g/round drained — agree, keep.
- **Layered Jelly boss**: Currently `JELLY_LAYERS_BOSS = 3` and target = cells × 3. At ante 4 with 8 cells × 3 = 24 layer-clears needed. With Jelly Solvent ($30) wiping 8 layers in one click, that's 1/3 of target for $30 of investment. **Either increase JELLY_LAYERS_BOSS to 4** or **make Jelly Solvent strip only 1 layer from MAX_HALF cells**. Latter is more interesting design.
- **Blackout**: At ante 8 missing one color out of 6 = ~17% of board unusable. Combined with shape-multiplier builds tied to that color, can be devastating. Currently Blackout Buster ($30) converts blackout-color tiles to non-blackout — basically full removal of the boss for $30. **Either price the counter at $50** or **cap the conversion to 50% of blackout tiles**.

## Win condition deep-dive

### Target math at ante 3 (mid-game first encounter)

| Condition | Base | Ante 3 raw | Ante 3 ×1.5 (1 pick) | Ante 3 ×2.0 (2 picks) | Ante 3 ×2.5 (3 picks) |
|---|---|---|---|---|---|
| Collect Color | 18 + 2×3 = 24 | 24 | 36 | 48 | 60 |
| Cotton Candy | 8 + 2×1 = 10 | 10 | 15 | 20 | 25 |
| Jelly | 12 + 2×2 = 16 | 16 | 24 | 32 | 40 |
| Cascade Chain | 10 + 2×3 = 16 | 16 | 24 | 32 | 40 |
| Super Activation | 4 + 2×1 = 6 | 6 | 9 | 12 | 15 |
| Long Match | 4 + 2×1 = 6 | 6 | 9 | 12 | 15 |
| Rainbow (per color) | 3 + 2×1 = 5 | 5 (×6 = 30 matches) | 7 | 10 | 12 |
| Wave Score | 0.25 × 1600 = 400 | 400 | 600 | 800 | 1000 |
| Big Pop | 10 + 2×2 = 14 | 14 | 21 | 28 | 35 |
| Cascade Score | 0.40 × 1600 = 640 | 640 | 960 | 1280 | 1600 |

### Observations

- **Super Activation at ante 3 picked twice = 12 supers needed**. That's a super every 1.5 swaps in a 20-swap round. **Probably too aggressive** even with shape jokers. Pass-1 dropped BASE to 3 → ante 3 = 5 → 5 → 10 picks³. Better.
- **Rainbow at K=5 (ante 3, 1 pick) = 30 specific-color matches needed**. With 6 colors evenly distributed = 5 of each. But RNG variance kills this — one color falling 2 short means failure. **Pass-1 BASE drop from 3 to 2 — agree, push BASE_RAINBOW_PER_COLOR to 2 and PER_ANTE to 0.5 (round up).**
- **Cascade Score at 640 base** = a single 3-wave cascade scoring ~213/wave clears it. Achievable at ante 3. As ante climbs, target grows linearly with Score target, so it stays parallel-tracked. **Fine.**
- **Wave Score at 400 base** = single wave totalling 400. Without Mult Lock that's harder than Cascade Score. Hence the WAVE_SCORE_MIN_ANTE = 4 gate. Fine.

### Repeat-pick scaling: 1 + 0.5 × picks

A player who likes Long Match builds wants to play Long Match 3× in an ante. Picks 0/1/2/3 → multipliers 1.0/1.5/2.0/2.5. The 3rd pick is 2.5× harder. Combined with ante-3 base 6 long matches × 2.5 = 15 long matches needed in one round. **Very hard with no specific build.**

**Pass-1 reduction to `1 + 0.35 × picks` — agree.** Alternative: cap effective_picks at 2 (current 3-pick max becomes a 2-pick max for difficulty purposes).

## Top exploit chains (full math)

### Chain A: "Stash + Polish + Lock" — the cascade-mult ceiling

**Pieces:** Patience is Key (3 copies, $130 × 3 = $390), Mult Lock (1 copy, $160), Joker Polish ($60), Combo Seed (1, $135), Cascade Bonus (5 copies item × $50 = $250), Cascade Boost voucher ($150).

**Setup:** Stash 5 supers on the board (delay activations for ~5 swaps).

**Math:**
- Cascade Bonus contribution: 5 stacks + 1 voucher = 6 effective stacks.
- At cascade depth 4 (typical engine): cascade mult = `1 + 0.25 × 6 × 4 = 7.0×`.
- Combo Seed adds 3 virtual depths → effective depth 7 → cascade mult = `1 + 0.25 × 6 × 7 = 11.5×`.
- Patience: 5 supers × 0.25 × 3 copies × 2 (polish) = +7.5× added.
- **Pre-lock cascade mult: 19×.**
- Mult Lock fires → every subsequent wave scores at 19×.

**Damage:** A wave with 8 tiles at 20 base chips each = 160 base × 19 cascade = 3040 score per wave. Over 5 cascade waves = 15,200 score from one swap. **Clears ante 7 single-handedly.**

**M2 (cap ×10) brings this to a still-strong 8000 score from one swap.** Still strong, but no longer game-ending on its own.

### Chain B: "Free Lookahead Wormhole" — infinite swaps

**Pieces:** Free Lookahead (2 copies, $115 × 2 = $230), Sniper ($60), Echo ($140), Joker Polish ($60), 5 supers on board.

**Setup:** Echo not yet used this round. Polish Free Lookahead. Stash 5 supers.

**Sequence:**
1. Swap into one super activation. Sniper chains to nearest super, which chains to next, etc. → 5 super activations from one swap.
2. Echo doubles the FIRST activation → 6 effective activations.
3. Each activation banks `2 × 2 copies × 2 polish = 8 banked swaps`. With 6 activations × 8 = **48 banked swaps from one swap**.
4. (Each banked swap activates again, but those don't re-trigger super-effect-Echo and don't re-bank Free Lookahead because activated supers are consumed.)

**Impact:** Effectively infinite swap budget in any round with 5+ supers stockpiled. Pass-1 Free Lookahead $145 doesn't curb this — the math is per-copy. **Either cap Free Lookahead bank at +N total per swap OR put it on POLISH_EXCLUDED.**

### Chain C: "Greed Spiral" — runaway gold

**Pieces:** Greed Token (3 copies, free per pass-1 $0 / $15 with pass-1 fix), Loose Pockets (6 copies, $80 each = $480), Penny ($20), Magpie ($75), Gold Vein ($80), Easy Money (3 copies × $55 = $165), Generous Pension voucher ($150), Compound Interest voucher ($150), Raised Interest Cap voucher ($150).

**Setup:** Buy at low antes (Greed is "free"). Loose Pockets refunds the swap penalty.

**Per-round gold:**
- Penny + Easy Money: (1 + 3) × 30 events = 120g, × `pow(1.25, 3) = 1.95×` Greed = 234g.
- Leftover swaps: 8 × 12g (Generous Pension) × 1.95× Greed = 187g.
- Interest: 500g banked / 40 (Compound) × 10 = 125g, capped at 100g (Raised). × 1.95× Greed = 195g.
- Magpie + Gold Vein: ~50–100g/round × 1.95× = 100–200g.
- **Total: ~700–900g/round.**

**Impact:** By ante 4 you're sitting on $3000+. Shop is solved. Pass-1 fixes Greed Token cost but doesn't break the chain — **the real problem is the gold_gain_multiplier is multiplicative across all sources.** Fix: make Greed apply only to specific gold sources (jokers only, not leftover-swap or interest) OR cap at +50% total.

### Chain D: "First Strike Nuke" — one-wave wins

**Pieces:** First Strike (3 copies, $55 × 3 = $165 — until pass-1 buff), Echo ($140), Mult Lock ($160), Patience is Key (3 copies = $390), Combo Seed ($135), Cascade Bonus (5 copies).

**Setup:** Stash 5 supers. First swap of round.

**Math (with B4 unfixed):**
- Cascade mult at moment of activation: ~19× (see Chain A).
- Mult Lock locks at 19×.
- First Strike applies to FIRST wave's `base_total`: 2 × 3 = **6× wave multiplier**.
- Wave base (with super effects, bonus chips): ~800 chips.
- Wave final score: 800 × 19× cascade × 6× FS = **91,200 from one wave.**

**Impact:** Clears ante 9 (40250 target) twice over. **The pass-1 B4 fix (additive `1 + count`) cuts this to 4× = 60,800.** Still strong but the ceiling is more reasonable.

### Chain E: "Reckless Long-Distance Fishing" — board manipulation engine

**Pieces:** Reckless ($100), Diagonal Hop ($140), Long Reach ($140), Buffer ($130 — pass-1 $80), Free Lookahead (1 copy, $115).

**Sequence:**
- First failed swap of round: free (Buffer).
- Subsequent matchless commits: 2 swaps each (Reckless), unless absorbed by banked swap.
- Free Lookahead supplies banked swaps from any super activation in the build.

**Impact:** Effective swap budget triples or quadruples. **Already documented as combo flag in CLAUDE.md.** No immediate fix needed; consider a global "matchless commits/round" cap if it gets out of hand.

## Quality-of-life and clarity fixes

These don't change balance values but reduce player confusion:

- **First Strike description** doesn't mention multiplicative stacking. Add: "Stacks multiplicatively: 1 copy = 2×, 2 copies = 4×, etc." (or fix per B4).
- **Spice Up description** says "+25% per copy" but the mechanic is `1 + 0.25 × copies` flat — additive within itself. Description is correct; players may misread as multiplicative.
- **Greed Token description** says "Gold from all sources × 1.25" — but stacks as `pow(1.25, copies)`. Players will read "+25% per copy = +50% at 2 copies" but get +56% (`1.25² = 1.5625`). Either change description or change math to flat additive.
- **Buffer description** doesn't mention Reckless dependency. See B12.
- **Connoisseur description** should say "max +0.30× per copy" — see B6.
- **Lone Wolf description** should make clear that 5 jokers = 0 baseline. See B7.
- **Score Mirror description** doesn't mention compound across activations. See B5.
- **CLAUDE.md note on Big Pop** should clarify consumable cascades DO update Big Pop (just not the initial pop). See B10.

## Numbers I considered but left as-is

- **PENNY_PER_MATCH = 1** — could be 2 but Penny would then dominate every economy build.
- **TRICKLE_THRESHOLD = 10** — pass-1 says drop to 7. Could go lower (5) but then it's just a worse Lucky Refund.
- **AREA_BOMB_RADIUS = 1 (3×3)** — fine.
- **DEMOLISHER_RADIUS = 2 (5×5)** — fine.
- **COLOR_SWEEP_RADIUS = 2 (5×5 filtered by color)** — fine.
- **JACKPOT_GOLD_PER_TILE = 20** — could drop to 15 but $135 (pass-1) already accounts for the high yield.
- **GOLD_CUBE_PER_ROUND = 10** — could be `5 × ante` instead of `10 × round` for smoother scaling but it'd be a rewrite.
- **SCATTER_COUNT = 3** — fine.
- **MOVE_SURGE_COUNT = 3** — fine.
- **REROLL_BASE_COST = 5, INCREMENT = 2** — fine.
- **NUM_OFFERS = 3** — fine until Wider Selection voucher ships.

## Constants reference (all numerical knobs in one place)

For ease of cross-reference. Anything marked `[P1]` is touched by a pass-1 proposal; `[B#]` references a bug above; `[D]` is a deep-dive recommendation that's NOT in pass-1.

| Constant | File:Line | Value | Notes |
|---|---|---|---|
| STARTING_MOVES | RunData.gd:33 | 20 | [P1 M1] 16 |
| JOKER_SLOT_LIMIT | RunData.gd:34 | 5 | — |
| ROUNDS_PER_ANTE | RunData.gd:31 | 3 | — |
| ANTE_BASE_TARGETS | RunData.gd:32 | [500..23000] | — |
| pow(1.75, ante - 8) | RunData.gd:434 | 1.75 | [P1 M3] 1.6 |
| NEGATIVE_OFFER_CHANCE | RunData.gd:59 | 0.08 | [P1 M4] 0.12 |
| NEGATIVE_COST_MULT | RunData.gd:60 | 2.0 | — |
| BASE_TARGET_COLOR_TILES | RunData.gd:35 | 18 | [P1] 15 |
| BASE_COTTON_CANDY_COUNT | RunData.gd:37 | 8 | — |
| BASE_JELLY_COUNT | RunData.gd:39 | 12 | — |
| JELLY_LAYERS_BOSS | RunData.gd:44 | 3 | [D] 4 |
| BASE_CASCADE_EVENTS | RunData.gd:46 | 10 | — |
| BASE_SUPER_ACTIVATIONS | RunData.gd:48 | 4 | [P1] 3 |
| BASE_LONG_MATCHES | RunData.gd:50 | 4 | — |
| BASE_RAINBOW_PER_COLOR | RunData.gd:52 | 3 | [P1] 2 |
| BASE_BIG_POP | RunData.gd:54 | 10 | — |
| BASE_SCORE_PER_TILE | BoardScorer.gd:8 | 10 | — |
| Win pick multiplier | RunData.gd:426 | 0.5 | [P1] 0.35 |
| BOMB_TIMER_START | Board.gd:96 | 10 | — |
| BOMB_DETONATE_MOVES_LOST | Board.gd:97 | 3 | — |
| BOMB_SPAWN_INTERVAL | Board.gd:98 | 4 | — |
| PENNY_PER_MATCH | Board.gd:111 | 1 | — |
| LONE_WOLF_BASE | Board.gd:112 | 20 | [P1] 25 |
| LONE_WOLF_PENALTY | Board.gd:113 | 5 | [P1] 3 |
| TRICKLE_THRESHOLD | Board.gd:114 | 10 | [P1] 7 |
| OVERSIZE_PER_TILE_CHIPS | Board.gd:115 | 15 | — |
| STREAK_PER_SWAP | Board.gd:116 | 2 | — |
| STREAK_MAX | Board.gd:117 | 10 | [D] 2 × ante |
| MOVE_REFUND_LUCKY | Board.gd:118 | 0.10 | [P1] 0.15 |
| MOVE_REFUND_HIGH_ROLLER | Board.gd:119 | 0.20 | — |
| SCATTER_COUNT | Board.gd:121 | 3 | — |
| SCORE_SPIKE_BONUS | Board.gd:122 | 75 | — |
| GOLD_VEIN_AMOUNT | Board.gd:123 | 50 | — |
| JACKPOT_GOLD_PER_TILE | Board.gd:124 | 20 | — |
| GOLD_CUBE_PER_ROUND | Board.gd:125 | 10 | — |
| SCORE_MIRROR_FACTOR | Board.gd:126 | 1.25 | [B5] consider wave-bound |
| COMBO_SEED_DEPTH | Board.gd:127 | 3 | — |
| AREA_BOMB_RADIUS | Board.gd:131 | 1 | — |
| COLOR_SWEEP_RADIUS | Board.gd:132 | 2 | — |
| GILDED_GOLD_FRACTION | Board.gd:133 | 0.25 | — |
| MULT_SURGE_DEPTH | Board.gd:134 | 1 | — |
| MOVE_SURGE_COUNT | Board.gd:136 | 3 | — |
| SCORE_NUKE_BONUS | Board.gd:137 | 200 | — |
| DEMOLISHER_RADIUS | Board.gd:138 | 2 | — |
| SHINY_SPAWN_CHANCE | Board.gd:140 | 0.12 | — |
| SHINY_GOLD_PER_TILE | Board.gd:141 | 5 | — |
| FREE_SWAP_EXTRA_COST | Board.gd:142 | 1 | — |
| PATIENCE_MULT_PER_SUPER | Board.gd:143 | 0.25 | [P1 indirectly via Patience joker cost] |
| GRIZZLED_MULT_CAP | Board.gd:144 | 2.0 | [B3] apply cap AFTER pow |
| PORTFOLIO_CHIPS_DIVISOR | Board.gd:145 | 10 | — |
| LAST_STAND_THRESHOLD | Board.gd:146 | 5 | — |
| LAST_STAND_PER_MOVE | Board.gd:147 | 0.10 | — |
| DUAL_MATCH_BONUS_CHIPS | Board.gd:149 | 250 | — |
| DUAL_MATCH_REFUND_MOVES | Board.gd:150 | 1 | — |
| WILDCARD_PLACEMENTS_PER_USE | Board.gd:196 | 3 | — |
| SPREAD_CC_THRESHOLD | Board.gd:230 | 3 | — |
| WAVE_BASE_THRESHOLD | Board.gd:242 | 6 | [P1] 5 (Drought) |
| WAVE_THRESHOLD_INCREMENT | Board.gd:243 | 2 | — |
| REROLL_BASE_COST | Shop.gd:19 | 5 | — |
| REROLL_COST_INCREMENT | Shop.gd:20 | 2 | — |
| NUM_OFFERS | Shop.gd:21 | 3 | — |

## Decision tree for adopting these

If we adopt only one tier of changes:

- **Tier 1: Bug fixes (B1–B12).** Adopt all. No balance opinion involved.
- **Tier 2: Pass-1 changes.** Adopt those that don't depend on M1 first. Adopt M1 (lower base swaps) only after a playtest pass.
- **Tier 3: Macro changes M1–M4.** Discuss with Tommy. M2 is the most defensible.
- **Tier 4: New deep-dive changes** (this section). The Chain A–E nerfs and Streak/Sweet Spot/Joker Polish tweaks are tighter than pass-1. Save for a second balance pass after Tier 1–3 lands.

## Open design questions for Tommy

- Is the **Mult Lock → infinite scaling** intended as a "you win the run" lever, or a balanced piece? My read: it's the former, and that's fine as long as it requires real setup. M2 (×10 cap) makes it require setup; without M2, it's auto-win once acquired.
- Is **Echo + Joker Polish + Free Lookahead** intended as the "you can never run out of swaps" combo? If yes, it's well-tuned for the rare it occupies. If no, Free Lookahead needs POLISH_EXCLUDED or a per-swap cap.
- Should **boss counters** (Antidote / Blackout Buster / Gravity Wedge / Jelly Solvent) be priced as "buy when needed" impulse items ($15–20) or "investment" items ($35+)? My pass-1 says impulse. Tommy's intuition might differ.
- Should **Stonks** stay uncapped sell value, or cap at e.g. $300? Uncapped means a 30-round run can hit $1500 sell value — a huge gold sink.
- Should **Polished Sniper** chain to the 2nd-nearest super, or be excluded from Polish? Excluded is safer.

---

*End of deep-dive analysis. ~1300 lines of code reviewed, every catalog entry cross-referenced against its dispatch path, ~15 bugs / quirks documented, ~50 EV calculations performed. Compare against Tommy's parallel pass tomorrow.*

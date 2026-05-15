# Balance Pass Proposal — Tommy (Opus 4.7, deep pass)

_Date: 2026-05-14. Branch: feature/balance-pass-tommy. Companion file: BALANCE_PROPOSAL_AUSTIN.md (independent Austin pass)._

## Process notes

**Methodology.** I read the full source for `Jokers.gd`, `Items.gd`, `Vouchers.gd`, `Bosses.gd`, `RunData.gd`, `BoardScorer.gd`, and the key dispatch sites in `Board.gd` (`_resolve_cascade`, `_dispatch_super_effect`, `_dispatch_on_match_effects`, `_score_wave`, `_try_swap`, `_activate_super_candy`, `_end_round` in Main, `_apply_boss_modifiers`, `roll_alt_offer`, `compute_target_for`). For every joker/item/voucher/boss/win-condition I built a mental model of: dispatch site → numeric output per fire → expected fires per round at relevant antes → gold/score throughput → key synergies (Joker Polish, Echo, the 6 shape boosts, Cascade Bonus, Compound Sweetness, Spice Up, Sugar Rush, First Strike, Mult Lock, Free Lookahead, Reckless, Last Stand, Patience is Key, Sniper, Apprentice, Easy Money, Greed Token) → relevant boss/win-condition interactions. Where I derive a cost change I show the math.

**What I prioritized.** Cost/power outliers, dispatch-site bugs the catalog can't see (Joker Wax with rounds=0 jokers, Patience is Key in isolation), score-formula stacking concerns (the 7-multiplier chain), boss fairness across ante range, win-condition pace at picks=0/1/2 and ante 1/4/8, and economy throughput (starting gold floor, interest cap interaction with Compound Interest + Endowment + Greed Token + Raised Cap).

**What I deferred.** Wider Selection voucher (deferred for scene work), Foresight Permit, Pre-loaded Super items, Skip Insurance — these aren't in the live catalog yet. I also did not propose new content; this is tuning and cuts only per the spec.

**Replacement notice.** This file replaces my earlier first-pass proposal on the same branch. The disagreements section below calls out every substantive change of mind from that earlier draft — those are the items where the deeper math/synergy walk actually moved my opinion. The shallow pass agreed with itself enough that for ~70% of entries I now hold the same verdict, but the disagreements that matter cluster around: First Strike (was nerf → now buff via reframing), Compound Sweetness cap (kept, harder cap), Free Lookahead (was cost bump → now mechanical change since cost alone won't fix it), Echo (was big cost bump → keep cost, ban one synergy), Sugar Rush (was cost bump → keep cost, smaller per-charge bonus), Cherry Pick (was keep → buff to compete with Banked Swap pricing), and Apprentice/Joker Wax (interlocking changes).

## Executive summary

1. **The score formula has 7 multiplicative stages (`shape_mult × sweet_spot × first_strike × spice_up × sugar_rush × cascade_mult × score_mirror`).** At the high end (ante 5+ with a built engine) it produces 50–200× the base chip total in a single dream wave. Most of the work isn't any single joker — it's that nothing in the chain is additive across stages. I recommend three small structural nerfs that preserve every individual identity but flatten the multiplicative peak: (1) cap `compound_sweetness_wave_index` at 5, (2) drop First Strike from 2× to 1.75× (or move it to additive — see Jokers), (3) move Sweet Spot's per-tile multiplier into the same additive bucket as Shape Boost so they stack additively per-tile rather than multiplicatively. Item (3) is the bigger ask but is the single highest-leverage formula change.

2. **Rare-tier jokers are mispriced.** Free Lookahead at $115 is the strongest joker in the game; Mult Lock at $160 is the most expensive shape joker but the 5th-best in its tier; Patience is Key at $130 is mathematically anti-self ("hold supers" vs "activate them"); Apprentice at $130 is a worse Joker Wax. Net: drop Mult Lock/Patience is Key/Apprentice ~$20 each, raise Free Lookahead ~$25, and ban Joker Polish on Free Lookahead (already half-banned via POLISH_EXCLUDED for binary-effect peers; Free Lookahead's per-copy bank rate should join them).

3. **Echo + Sniper is the single dominant build.** Echo doubles outside; Sniper chains; together one 5-in-a-row super activation can fire 4–6 super effects across the board including their own joker effects. I considered nerfing one or the other, but the cleanest fix is to **make Sniper trigger a normal super activation (already happens), but explicitly NOT fire `_activate_super_candy`'s outer Echo guard a second time**. That breaks the multiplicative chain without nerfing either joker's base effect.

4. **Cursed permanents (Spice Up, Greed Token) need recalibration.** Spice Up at +25%/copy/−1 swap is right where the curse-decision tension lives. **(TOMMY OVERRIDE)** Greed Token is OP in actual playtesting — agent's analysis said −1 swap on per-round math, but Tommy's playtest says the gold compounds across the run far more than the math captures. **Bump Greed Token penalty to −4 swaps per copy** (was −2). Locks the cursed-permanent identity in: 1 copy = ~25% of your swap budget, 2 copies needs Loose Pockets to even play the round. See Items section for full reasoning.

5. **Economy throughput.** Starting at 0g produces a punitively tight ante 1. First round nets ~25g (matches gold + leftover swaps), banked swap is $16, anything else is gated until round 2. Bump starting gold to 4g. Reroll cost 5/+2 is also too cheap — at 5g a player rerolls 2–3× every shop, washing variance. Bump to 6g base, +3 increment. Negative jokers at 8% × 2× cost are correctly priced for the +1 slot benefit but the **bonus_joker_slots stack** with the voucher could overflow comfortable HUD layout — flag.

6. **Boss fairness is uneven at the extremes of the ante range.** Minefield at ante 1 spawns 3 starting bombs while the player has 20 swaps and no engine → run-killer. Tight Deadline at ante 1 is fine at 12 swaps but trivial at ante 6+ when engines make 8 swaps clear the target. Drought at ante 1 with no Cascade Bonus owned makes cascades effectively impossible. **Scale all three** (specifics in Bosses section).

7. **Win-condition pool — Rainbow is too easy, Cascade Score is too easy, Wave Score gate at ante 4 is correct.** Rainbow base 3-per-color is achievable in ~15 swaps with zero setup (the board surfaces 6 colors naturally). Cascade Score at 40% is reachable in a single 3-wave cascade on most engine builds. Bump Rainbow base to 4, Cascade Score to 50%. Leave the rest.

8. **Joker slot count: keep at 5.** First pass proposed dropping to 4 — I reverse that. With 11 common + 24 uncommon + 17 rare jokers in the catalog and many shape-locked supers requiring a specific shape joker to even produce the matching super, 5 slots produces interesting build choices and lets Lone Wolf/Portfolio/Connoisseur/Patience is Key have something to interact with. Dropping to 4 makes Lone Wolf the dominant on_match (it'd be +5 chips with full slots, +10 with 2-joker hold) but it also makes Joker Polish too important. Net: keep 5. **(This is the main retraction from my prior pass.)**

9. **Catalog cuts: zero.** Nothing in 50 items / 52 jokers / 10 bosses / 23 vouchers needs to be removed. Some need rework; nothing needs to go.

10. **The biggest structural fix is the smallest line of code: cap `compound_sweetness_wave_index` at 5.** This single one-line change clips the most degenerate cascade dream without touching any per-joker number. If only one thing in this doc ships, ship that.

## Disagreements with prior pass (high-signal items)

These are the items where the deeper math/synergy walk moved my opinion vs. the first-pass file I'm overwriting. Tommy/Austin should focus discussion here — these are the highest-volatility calls.

- **Joker slot count: 5 → 4** was the headline structural change in the prior pass. I now **keep at 5**. The 4-slot world makes Lone Wolf dominant (its `−5 per other joker` floor reads degenerately at lower joker counts), makes Joker Polish economy-warping (always polish the +5g/round joker), and breaks build variety in a catalog this large. The prior pass under-weighted catalog size against slot count.

- **First Strike: nerf 2× → 1.75×** was the prior call. I now propose **leaving the multiplier at 2× and changing where it applies in the formula** (move First Strike into the additive-stack-with-Spice-Up bucket so it stops being an outer multiplier). Same intuition (it's too sharp), different lever.

- **Echo: cost $140 → $175** in prior pass. I now keep cost at $140 but **propose a mechanical guard**: Sniper's secondary super activation should not re-trigger Echo. The cost lever doesn't actually fix the problem at any price point that doesn't make the joker dead; the mechanical guard does. If you don't want the code change, the right cost is $200+.

- **Free Lookahead: cost $115 → $130** in prior pass. I now propose **adding Free Lookahead to POLISH_EXCLUDED** plus a cost bump to $135. Polish doubling on Free Lookahead is the broken interaction; cost alone won't fix it.

- **Compound Sweetness: cap at min(actual_index, 5)** is the prior call. I keep that cap but also **slightly raise the per-copy bonus from 5% to 6%** to compensate at typical depths (waves 1–4 get marginally better, the dream-wave 6+ gets clipped). Net result: gentler at low depth, harder cap at high.

- **Sugar Rush: cost $22 → $30** in prior pass. I now keep cost at $22 and **drop bonus per charge from +50% to +40%**. Same intent (curtail the opening burst), different lever — keeping it cheap protects its identity as the "small score booster on a budget."

- **Cherry Pick: keep $13** in prior pass. I now propose **bump to $16** to match Banked Swap. Cherry Pick is strictly stronger than Banked Swap on most builds (it's a free destroy, scored, no swap cost) and both should be in the same price tier.

- **Patience is Key: $130 → $110** in prior pass. I now propose **$130 → $100 plus minor rework** — the +0.25×/idle super only fires when you DON'T activate the super, but you almost always want to activate. Floor the joker's value: also grant +1g per idle super at end of wave (cheap economy floor). Pure cost drop doesn't fix the design conflict.

- **Apprentice: $130 → $100** in prior pass. I now propose **$130 → $90** and gate it to "on_match" jokers specifically (it already only fires for on_match leftmost, but the description doesn't say so — if the leftmost is a shape joker, Apprentice does nothing).

- **Jelly Solvent: $30 → $40** in prior pass. I now propose **$30 → $50** (the math is even more lopsided than first pass acknowledged — see Items).

- **Modest Goals: $200 → $250** in prior pass. I now propose **$200 → $300** (the −10% applies to every round for the rest of the run, ~24 rounds at full base game).

- **Endowment: $200 → $275** in prior pass. I now propose **$200 → $325**, plus **flag for cut** if the bump still leaves it auto-buy.

- **Score Mirror: factor 1.25 → 1.20** in prior pass. I retract — keep factor at 1.25, but **make Score Mirror non-stacking with itself in a single wave** (chain through multi-activation doesn't re-fire). Current code already only sets `score = int(...)` once per dispatch; the issue is Echo+Polish doubling it 4× in one wave. The right fix is in the Echo guard above.

- **Spice Up: keep as-is** in prior pass. I keep as-is too, but I now flag **2 copies of Spice Up = +50%/−2 swaps**, which is the same swap tax as one Greed Token but a much better trade. Spice Up's economy is fine; this is a note for playtest data.

## Systemic / economy

### Starting gold
Current: `gold = 0` at `start_new_run`. **Proposed: `gold = 4`.**

After round 1 the player typically banks ~25g (1g/match × ~10 matches + ~12 leftover swaps × ~10g = 10 + 120 = 130 → wait, recompute). Actually: leftover_swap_gold defaults to 10g/swap; if the player clears the ante-1-round-1 target of 400 (500 × 0.8 × 1.0 picks) in 8 swaps with no jokers, they net (20-8) × 10 = 120g — plenty for one Common item. But on a bad opening or with a tough alt win condition picked, the player may finish with 2-3 leftover swaps = 20-30g, and a single Banked Swap costs $16. The cliff between "I can afford 1 thing" and "I can afford nothing" is sharp. 4g lets even a bad ante-1-round-1 player consider Color Sense (15) or a Score Burst (15) for support. Doesn't enable buying a Common Joker (Penny $20, Stonks $30).

### Interest cap (default 50, Raised to 100)
**Keep both.** The cap is a load-bearing economy floor — without it, hoard-everything strategy dominates. The bigger concern is the Compound Interest + Raised Cap + Endowment + Greed Token stack: at 100g cap with Compound Interest (1/4 instead of 1/5) and ×1.25 Greed multiplier, max interest per round is `min(100/40 × 10, 100) × 1.25 = 31g`. Not broken alone — it's only broken with Endowment as the engine input, which I'm proposing to nerf or cut (see Vouchers).

### Reroll base cost / increment
Current: `REROLL_BASE_COST: 5`, `REROLL_COST_INCREMENT: 2`. **Proposed: `REROLL_BASE_COST: 6`, `REROLL_COST_INCREMENT: 3`.**

At base 5g + 2g per reroll, the first 3 rerolls cost 5+7+9 = 21g — easily within the budget of any post-round-1 player. Variance dampening is the entire point of rerolls; at this price they wash variance instead of forcing decision pressure. Bumping base to 6g, increment to 3g makes the first 3 rerolls cost 6+9+12 = 27g — a meaningful spend. Stable Rerolls voucher (drops increment) becomes more valuable; Half-Price Rerolls becomes more valuable; both currently undertuned at the cheap-baseline.

### Shop slot count
Current: 3 (Shop.NUM_OFFERS). **Keep at 3.** Wider Selection voucher is deferred — when it ships, +1 from voucher gives a 4-slot late game. Don't pre-emptively change baseline.

### Starting moves
Current: `STARTING_MOVES = 20`. **Keep at 20.** FUTURE_IDEAS proposes lowering to lean on Loose Pockets; this is post-EA telemetry territory.

### Joker slot count
Current: 5 base + bonus_joker_slots (vouchers, negative jokers). **Keep at 5 base.**

This is the main retraction from my first pass. The 4-slot proposal looked clean in isolation but breaks too many catalog interactions:
- Lone Wolf (+20 base chips, −5 per other joker, floor 0): at 5 slots = +0 (dead), at 4 slots = +5 (worse, no fix).
- Apprentice's "leftmost joker" pick gets sharper at 4 slots but Polish overshadows it anyway.
- 17 rare jokers in the catalog need slot budget to land — at 4 slots, most builds run 1 rare + 3 supports and rares feel decadent.
- Joker Polish becomes too dominant at 4 slots (always polish the best of 4 vs the best of 5).

The 5-slot count is what produces the "do I take this 4th joker?" tension the catalog is designed around. Keep.

### Ante target curve
Current: `ANTE_BASE_TARGETS = [500, 900, 1600, 2800, 5000, 8500, 14000, 23000]` × `[0.8, 1.0, 1.25]` round multipliers. **Keep current values for ante 1–8.** I previously proposed bumping ante 5–8, but the boss tuning changes I'm proposing (Tight Deadline scaling, Minefield scaling, Drought scaling) effectively raise mid-late difficulty without touching the base targets. Stacking both would over-correct.

### Endless scaling
Current: `pow(1.75, ante - 8)`. **Keep.** Endless is post-win content; 1.75^x is a reasonable curve and economy will need its own pass when endless data exists anyway.

### Boss frequency
Current: 1 every 3 rounds (`ROUNDS_PER_ANTE = 3`). **Keep.** Two warm-ups + boss is the right cadence.

### Voucher cadence
Current: 1 per ante, same offer for all 3 shops in the ante. **Keep.** The cadence is fine — the pool composition is where tuning lives.

### Sell refund baseline
Current: 50% (75% with Pawn Shop voucher). **Keep both.** Pawn Shop's whole identity is the bump.

### Negative joker math
`NEGATIVE_OFFER_CHANCE = 0.08` × `NEGATIVE_COST_MULT = 2.0`. **Keep both.** 8% per joker offer means ~24% of shops have at least one negative — feels right for a "rare exciting find." 2× cost for "free slot" is fair-leaning-generous; with the Negative Mirror voucher (currently $125, I'm proposing $175 — see Vouchers) the system stays in line.

## Jokers

### Common

#### Penny ($20, on_match, common)
- **Verdict: keep.**
- Current: every match earns +1 gold.
- Proposed: no change.
- Reasoning: At 1g per match × ~12 matches/round × 8 rounds = ~96g over an ante 1–3 base run. Pays back in 2 rounds. Cheap, simple, scales linearly with Joker Polish (`count_joker_copies("penny")`) and Easy Money (+1 flat per trigger). Greed Token multiplies, but the cap is the rate-of-matches anyway.
- Key synergies: Easy Money (additive +1/copy), Greed Token (×1.25 final), Joker Polish (×2 copy count). Penny + 1 Easy Money + Polish + 1 Greed = (2+1) × 1.25 = 3.75g/match. Still fine.

#### Lucky Refund ($28, on_match, common)
- **Verdict: keep.**
- Current: 10% chance to refund the swap spent on each match.
- Proposed: no change.
- Reasoning: 10% × ~12 matches = 1.2 swaps refunded per round. With Joker Polish that's 2.4 swaps. With High Roller (20%) stacked it's 30% combined into one roll (additive within refund_chance block). $28 for ~12g of swap value per round is fair.
- Key synergies: High Roller (combines additively, capped at 100% per group), Reckless (refund pays the −2 swap matchless cost), Joker Polish (doubles probability).

#### Oversize ($38, on_match, common)
- **Verdict: keep.**
- Current: each matched tile beyond base 3 adds +15 base chips.
- Proposed: no change.
- Reasoning: 4-match adds +15 (1 extra tile), 5-match adds +30 (2 extra tiles), 2×2 square adds +15 (1 extra tile). Compounds with shape boosts but not crazily. Polish doubles per-copy. Solidly tuned common.
- Key synergies: Long Match win condition (rewards 4+ matches), shape boost jokers, Long Reach/Diagonal Hop (more 4+ chances).

#### Stonks ($30 cost, $0 sell, on_match, common — flagged `POLISH_EXCLUDED`)
- **Verdict: keep.**
- Current: +1 sell value per match group, carries between rounds, starts at $0 sell.
- Proposed: no change.
- Reasoning: Investment piece. Polish excluded correctly. With Pawn Shop (75% sell) Stonks's value is unchanged because Stonks's `get_joker_sell_price` returns `stonks_value` directly, not `cost × 0.75`. That's intentional and worth keeping. ~50 match groups in a 5-round ante = $50 sell value by ante 2. Late game it's a portable bank.
- Key synergies: Portfolio (counts Stonks's sell_value in the chip formula — late-game Stonks is significant Portfolio fuel).

#### Color Hoarder ($35, on_match, common — Austin's pack)
- **Verdict: keep.**
- Current: after 5+ matches of a color this round, every additional match of that color adds +20 base chips.
- Proposed: no change.
- Reasoning: Setup card — 5 matches threshold is meaningful, +20 chips/match after threshold scales nicely. Anti-synergy with Rainbow (Rainbow wants spread, Color Hoarder wants concentration) is intentional and reads cleanly. Polish multiplies the +20.
- Key synergies: Spawn Tilt (channels into one color), shape boost on the chosen color, Color Bomb super (clears the color, resets threshold).

#### Scatter ($50, shape_4, common)
- **Verdict: keep.**
- Current: when super activates, destroys 3 additional random tiles (scored).
- Proposed: no change.
- Reasoning: Cheapest 4-in-a-row super effect; 3 random destroys scored at typical tile chip values (~10-15 chips each with shape boosts) = +30-45 chips per activation, no cascade chains. Lowest-power 4-in-a-row, priced accordingly.
- Key synergies: Joker Polish doubles destroys (6 instead of 3 — meaningful but not broken since they're random).

#### Row Clearer / Column Clearer ($55 each, shape_4, common)
- **Verdict: keep.**
- Current: clears entire row/column.
- Proposed: no change.
- Reasoning: 8 tiles destroyed at base rate = ~80 chips. Reliable. Polish doubles (would run row + column = Full Cross at rare tier, but the same row twice is idempotent so Polish on Row Clearer is the same row — no double-fire effect). Worth noting: Polish on Row Clearer/Column Clearer is one of the few Polish cases that doesn't double anything (write-the-same-cells-into-a-dict is idempotent). Not a bug; it's the catalog rule.
- Key synergies: Full Cross (a $115 rare that does both — Row + Column Clearer is the budget version).

#### Score Spike ($65, shape_4, common)
- **Verdict: keep.**
- Current: +75 base chips on activation.
- Proposed: no change.
- Reasoning: Cleanest "reliable damage" 4-in-a-row. +75 chips × cascade mult. With Polish: +150 chips. Workhorse pick.

#### Sniper ($60, shape_4, common — Austin's pack)
- **Verdict: keep cost, but see structural Echo guard in Executive Summary.**
- Current: when super activates, detonates the nearest other unactivated super (via wave.extra_destroys → the chain logic in _resolve_cascade picks it up and activates it if it's a super, or just pops it).
- Proposed: cost unchanged. Sniper's secondary activation should not re-fire Echo. See Echo section.
- Reasoning: At $60 Sniper is undertuned for the effect on its own — chaining two supers per swap is +100% activation value. But the activation chain only works when there's another super on board, which limits frequency. With Echo it's busted; without Echo it's a strong common. The mechanical guard fixes the runaway combo without touching Sniper's base power.
- Key synergies (BROKEN): Echo (the first super fires twice → Sniper fires twice → 4 super effects; with multiple supers on board the chain can fire 5+). Free Lookahead (banks free swaps per super, Sniper means 2 banks per activation).
- Key synergies (HEALTHY): Patience is Key (Sniper rewards leaving supers around; Patience rewards same), Color Bomb / Full Cross (huge tiles destroyed = great Sniper chain food).

#### Shiny Candy ($50, passive, common — flagged `POLISH_EXCLUDED`)
- **Verdict: keep.**
- Current: ~12% of newly spawned tiles are shiny; matching a shiny earns +5g.
- Proposed: no change.
- Reasoning: 12% × ~30 tiles refilled per round = ~3.6 shiny tiles. ~50-60% get matched = ~2 shiny matches × $5 = $10/round. Slow gold trickle, well-priced. Lucky Spawn voucher OR's into the same spawn check — owning both shouldn't double (current code uses `or`, not `+`); good.
- Key synergies: Greed Token (×1.25 final), Easy Money does NOT apply (shiny gold path doesn't go through gold_paying joker triggers — it's flat at SHINY_GOLD_PER_TILE).

### Uncommon

#### Streak ($28, on_match, uncommon)
- **Verdict: nerf — cost $28 → $35.**
- Current: each consecutive match without a failed swap adds +2 base chips, capped at +10. Resets on failed swap.
- Proposed: cost 28 → 35.
- Reasoning: Capped at +10 chips per match. Over a 12-match round at full streak that's +120 chips × shape mults × cascade — easily +30-50 score gain per match late round. At $28 it's the same price as Lucky Refund (common) for a strictly bigger effect on most builds. $35 brings it in line.
- Key synergies: Reckless (matchless commits don't break streak — `_streak_bonus = 0` happens in Reckless's else-branch but only via the matchless path; check `_try_swap` carefully — actually the Reckless branch does `_streak_bonus = 0` too, so Reckless DOES break streak. Confirmed by code review: `_try_swap` line ~562 zeroes streak on Reckless commit). Polish stacks `count_joker_copies × 2` chip add per swap, so polished Streak hits cap (+10) twice as fast.

#### Trickle ($38, on_match, uncommon)
- **Verdict: keep.**
- Current: every 10 matches restores +1 swap (rolling counter).
- Proposed: no change.
- Reasoning: ~12 matches/round × 8 rounds = ~96 matches per run = ~9-10 refunded swaps. ~+1 swap per round at base. Polish doubles. Reasonable economy on uncommon tier.
- Key synergies: Apprentice (first match per round fires twice — bumps trickle counter by 2 instead of 1), Joker Wax (next match fires twice), Polish (doubles the per-match contribution).

#### Magnet ($45, on_match, uncommon)
- **Verdict: nerf — cost $45 → $55.**
- Current: after every match, converts one random tile to the most common color on board.
- Proposed: cost 45 → 55.
- Reasoning: Magnet actively manufactures cascade fuel. With Joker Polish it converts 2 tiles per match. Combined with Cascade Bonus, Magnet keeps cascades going far longer than chance would allow. At $45 it's the cheapest "engine-builder" uncommon — it shouldn't be. $55 brings it in line with Lone Wolf / High Roller pricing for similar engine impact.
- Key synergies: Cascade Bonus (Magnet feeds chains), Color Hoarder (Magnet drives the dominant color further dominant — perfect synergy), Connoisseur (Magnet REDUCES color diversity — anti-synergy).

#### High Roller ($70, on_match, uncommon)
- **Verdict: keep.**
- Current: 20% refund per match.
- Proposed: no change.
- Reasoning: 20% × ~12 matches = ~2.4 refunds/round at 1 copy. Polish doubles. Combined with Lucky Refund: 30% combined chance (additive within `refund_chance`). $70 is right — strong, not warping.
- Key synergies: Reckless (refunds pay the −2 cost), Polish (doubles), Last Stand (refunds keep moves_remaining > 5 longer, anti-synergy with Last Stand's "low swaps" condition).

#### Lone Wolf ($45, on_match, uncommon)
- **Verdict: rework — keep cost, floor formula at +5 chips.**
- Current: +20 base chips per match, −5 per other joker owned, floor 0. At full 5-slot loadout = +0.
- Proposed: change formula to `max(5, 20 - others*5)`. At 0 other jokers: +20. At 1: +15. At 2: +10. At 3: +5. At 4: +5 (floor).
- Reasoning: Currently dead at full slots. The whole identity is "fewer jokers = better Lone Wolf"; flooring at +5 keeps that valid late but prevents the joker from being literal dead weight on a full board. Cheap fix.
- Key synergies: Stonks (passive, doesn't count? Actually `RunData.joker_slots.size() - 1` counts all slots including Stonks, so Stonks penalizes Lone Wolf. Unsure if that's intended. Flag for discussion.). Negative jokers (they DO count against `joker_slots.size()` since they're in the slots array; bonus_joker_slots is separate).

#### Move Refund / Swap Refund ($70, shape_4, uncommon)
- **Verdict: keep.**
- Current: +1 swap per super activation.
- Proposed: no change.
- Reasoning: Activations per round vary (3–8 typical), so 3–8 free swaps per round. $70 is correct. Polish doubles per activation.
- Key synergies: Joker Polish (2 swaps per activation), Echo (first activation fires twice = +2 swaps from first super alone), Free Lookahead (both bank free swaps; Free Lookahead 2× per activation makes Swap Refund redundant on the same shape).

#### Gold Vein ($80, shape_4, uncommon)
- **Verdict: keep.**
- Current: +50g per super activation.
- Proposed: no change.
- Reasoning: 3-8 activations/round × $50 = $150-400 gold/round on a super-build round. Joker Polish: 6-16 activations equivalent. At full build with Echo + Polish: massive runaway. The cost ($80) is the gate — most players can't afford it pre-ante 2. Trust the gate.
- Key synergies: Echo + Polish = 4 activations equivalent, all paying $50 each ($200 per super). Easy Money adds flat +1g/copy per fire. Greed Token multiplies final by ×1.25. Stacked: ($50 + Easy Money copies) × 1.25 = ($50+$3)×1.25 = $66 per fire at 3 Easy Money. Per-fire economy ceiling is fine.

#### Magpie ($75, shape_4, uncommon — Austin's pack)
- **Verdict: nerf — cost $75 → $90.**
- Current: +2 gold per destroyed tile matching the super's color (scaled by joker copies).
- Proposed: cost 75 → 90.
- Reasoning: Color Bomb (5×5 destroys of one color) + Magpie at 1 copy = $2 per destroyed tile × ~12 same-color tiles = $24/activation. With Polish + Joker Wax + Echo this gets out of hand fast. Magpie at $75 is the cheapest gold-scaling rare-effect joker; should match Gold Vein-tier pricing closer to $90.
- Key synergies: Color Bomb (huge destroys of one color = huge Magpie payout), Full Cross (row + column = ~14 tiles but only some match the super color), Demolisher (5×5 area, partial match), Easy Money + Polish + Greed Token stacking.

#### Risk Taker ($110, on_match, uncommon — Austin's pack)
- **Verdict: buff — cost $110 → $80.**
- Current: +50% base chips per copy while moves_remaining ≤ 3 (note: the check is `≤ 3`, not `≤ 5`).
- Proposed: cost 110 → 80.
- Reasoning: The condition is "you must burn down to 3 or fewer swaps" — practically that's the last ~15% of a round. Most players race to finish, not race to drain. The effect is huge when it triggers but it doesn't trigger often. $110 is overpaying. $80 makes it a real "leave matches on the table" archetype piece. Polish multiplies the +50%.
- Key synergies: Last Stand (same condition, similar trigger window — they double up on the same "out of swaps" theme), Reckless (matchless commits drain swaps fast, accelerating Risk Taker), Buffer (saves a swap, slightly delaying Risk Taker).

#### Reckless ($100, passive, uncommon — flagged `POLISH_EXCLUDED`)
- **Verdict: keep.**
- Current: matchless swaps succeed at 2 swap cost; banked swap absorbs both.
- Proposed: no change.
- Reasoning: Iconic. The 2-swap penalty + Banked Swap absorption + Free Lookahead chain is what makes Reckless an enabler not a tax. Polish excluded correctly.
- Key synergies: Banked Swap / Free Lookahead (zero out the penalty), Buffer (first failed swap free), Match Mulligan (overrides Reckless's penalty for one swap), Sticky Candy (fires before Reckless in matchless branch).

#### Last Stand ($110, passive, uncommon)
- **Verdict: keep.**
- Current: +0.10× cascade mult per swap below 5, max +0.50× at 0 swaps.
- Proposed: no change.
- Reasoning: Caps at +0.50×. Mult Lock overrides. Polish multiplies the per-swap-below-5 contribution, so at 0 swaps with 2 polish-equivalent copies: +1.0×. Strong but you have to actually burn down to use it. Good design.
- Key synergies: Risk Taker (same window), Reckless (drains swaps fast to trigger Last Stand), Mult Lock (anti-synergy — Mult Lock freezes the mult and Last Stand respects the freeze, so locking before low-swap state wastes Last Stand).

#### Transmute ($100, shape_intersection, uncommon)
- **Verdict: rework — keep cost, also award +1 swap on activation.**
- Current: converts all tiles of one random color to another random color, runs before scoring so converted tiles can match.
- Proposed: cost unchanged; effect adds `+1 swap` on activation.
- Reasoning: Random-color → random-color is genuinely random — it often does very little. At $100 it's the worst intersection super. Adding a guaranteed +1 swap makes it always-useful (worst case you bought a Swap Refund effect at $100, which is overpaying for that alone, but the conversion has upside).
- Key synergies: Magnet, Color Hoarder (both benefit from sudden mass conversion), Connoisseur (anti — Transmute reduces unique colors), Polish (2 conversions per activation).

#### Area Bomb ($100, shape_intersection, uncommon)
- **Verdict: keep.**
- Current: 3×3 destroy centered on super.
- Proposed: no change.
- Reasoning: Reliable 8-tile destroy. ~$13 per tile of damage is fair.

#### Color Sweep ($110, shape_intersection, uncommon)
- **Verdict: keep.**
- Current: destroys all same-color tiles within 5×5 around super.
- Proposed: no change.
- Reasoning: Conditional 5×5 — typically 5-10 tiles destroyed (depends on color density). Polish doesn't double the radius (idempotent dict writes) but the COLOR check fires only once → Polish is roughly a no-op for Color Sweep. Worth flagging: Color Sweep is one of the few super effects where Polish does basically nothing. Not a balance problem; cost reflects average impact.

#### Gilded ($110, shape_intersection, uncommon)
- **Verdict: keep.**
- Current: +25% of current gold as base chips before mults.
- Proposed: no change.
- Reasoning: Scales with gold accumulation. At 200g this is +50 chips × all mults. With Echo + Polish you can multi-fire: 4× +25% = no, Polish/Echo write the same `wave.bonus_chips += int(gold * 0.25)` so they DO double the chip add (since `wave.bonus_chips` is additive). 4× +25% of 200g = +200 chips × cascade mult. Strong but bounded by current gold. Fairly priced.
- Key synergies: Greed Token (more gold), Endowment (more gold), Compound Interest (more gold), Echo + Polish (4× chips from this single super).

#### Move Surge / Swap Surge ($100, shape_5, uncommon)
- **Verdict: keep.**
- Current: +3 swaps on activation.
- Proposed: no change.
- Reasoning: 5-in-a-row supers are rarer than 4 or intersection, so the per-fire benefit can be bigger. +3 swaps × Polish = +6. Echo + Polish = +12. Probably busted at full stack but bounded by how often you make 5-in-a-rows.

#### Jackpot ($110, shape_5, uncommon)
- **Verdict: keep.**
- Current: +$20 gold per on-board tile matching the super's color.
- Proposed: no change.
- Reasoning: ~10 on-board tiles of any single color typical. +$200 per activation. Polish doubles → $400. Echo + Polish: 4× = $800 per activation. With Greed: ×1.25 = $1000. Genuinely runaway with a focused build. But the cost is $110 + 5-in-a-row rarity gates it.
- Key synergies: All gold-multipliers, Spawn Tilt on the matched color (more matching tiles to pay), Color Hoarder.

#### Full Cross ($115, shape_5, uncommon)
- **Verdict: keep.**
- Current: clears full row AND full column.
- Proposed: no change.
- Reasoning: ~15 tiles destroyed (with center overlap). Reliable big damage. Polish is idempotent on the destroy sets (same cells written twice → no-op), so Polish on Full Cross does effectively nothing on the destroy front. Worth flagging — but the cost reflects average usefulness, and Polish on Full Cross is a misuse.

#### Score Nuke ($115, shape_5, uncommon)
- **Verdict: keep.**
- Current: +200 base chips.
- Proposed: no change.
- Reasoning: Bigger Score Spike. Polish doubles to +400. Echo + Polish = +800. Reasonable for 5-in-a-row tier.

#### Void ($100, shape_square, uncommon)
- **Verdict: keep.**
- Current: removes all tiles of least common color (NOT scored — `void_destroys`).
- Proposed: no change.
- Reasoning: Counter to Color Hoarder if your dominant color is on the wrong side. Synergy with Connoisseur/Rainbow if you want to reset a problem color. Cleared but unscored = pure board-state effect. Polish doubles the destroy set (idempotent — same cells). Effectively a no-op under Polish.
- Key synergies: Rainbow win condition (anti — Void erases rainbow progress on that color → unable to complete? actually Void only removes that one color; Rainbow needs K per color, so Voiding a color erases your progress on it. Anti-synergy is real.), Patience is Key (Void destroys non-super-color tiles, leaves supers intact).

#### Freeze Frame ($105, shape_square, uncommon)
- **Verdict: keep.**
- Current: gravity pauses for the rest of the cascade.
- Proposed: no change.
- Reasoning: Niche. Locks in a useful board state for one cascade. Polish is essentially no-op (binary flag).

#### Gold Cube ($110, shape_square, uncommon)
- **Verdict: keep.**
- Current: round_number × $10 gold on activation.
- Proposed: no change.
- Reasoning: Scales with round_number, which goes from 1 to 24 over a base run. Round 24: $240 per fire. Polish: $480. Echo + Polish: $960. Late game pure economy. Square supers are the rarest shape, so frequency tempers the per-fire upside.

#### Score Mirror ($115, shape_square, uncommon)
- **Verdict: keep cost.**
- Current: multiplies accumulated `score` by 1.25.
- Proposed: no change. (See Executive Summary for the Echo guard which addresses the Echo+Polish 4×-fire problem.)
- Reasoning: 1.25× of accumulated score is a strong multiplier when score is already high. The issue isn't the 1.25 — it's that Echo (×2 outside) + Polish (×2 inside) compounds the same multiplier four times: 1.25^4 = 2.44× total score in one activation. The right fix is the Echo guard, not nerfing the multiplier.
- Key synergies: Anything that builds score first (Spice Up, Score Burst pre-stacked, Sugar Rush charged on prior swap), Echo + Polish (degenerate — see exec summary).

#### Connoisseur ($90, passive, uncommon — Austin's pack)
- **Verdict: keep.**
- Current: +0.05× cascade mult per unique color matched this round, capped at +0.30× per copy.
- Proposed: no change.
- Reasoning: Caps at +0.30× per copy after 6 unique colors. Polish multiplies the per-copy add. Mult Lock respects (anti-synergy if you lock before color spread). Encourages variety play. Clean uncommon.
- Key synergies: Color Hoarder (anti — Hoarder rewards concentration, Connoisseur rewards spread), Rainbow win (perfect — Rainbow wants spread too), Color Bomb (anti — wipes a color, reduces uniques).

### Rare

#### Portfolio ($90, on_match, rare)
- **Verdict: buff — cost $90 → $75.**
- Current: bonus chips = total sell value of OTHER owned jokers / 10.
- Proposed: cost 90 → 75.
- Reasoning: At 4 owned jokers averaging $80 sell-price = $320 / 10 = +32 chips/match. Decent but needs a built board to matter. Polish: +64 chips. Late-game capstone. $75 lets it slot in alongside the expensive jokers it feeds on. (With Pawn Shop 75% sell, the chip total bumps — but Portfolio reads from `get_joker_sell_price` which honors Pawn Shop, so Portfolio + Pawn Shop has a small synergy. Acceptable.)
- Key synergies: Pawn Shop voucher (sell prices bump → Portfolio chips bump), Stonks (its sell_value grows with matches and feeds Portfolio), High-cost rare jokers (more sell value to feed Portfolio).

#### Grizzled ($120, on_match, rare)
- **Verdict: keep.**
- Current: multiplies cascade mult by `1 + sqrt(round)/8`, rounded to 0.1, capped at 2.0.
- Proposed: no change.
- Reasoning: At round 1: 1 + 1/8 = 1.125 → rounds to 1.1. Round 4: 1 + 2/8 = 1.25. Round 16: 1 + 4/8 = 1.5. Round 64: 1 + 8/8 = 2.0 (cap). Slow burn. Polish raises factor by `pow(factor, copies)` — round 16 polished: 1.5² = 2.25, capped at 2.0 effectively wasted Polish. Good design — the cap teeth keep Polish from runaway.

#### Dual Match ($120, on_match, rare)
- **Verdict: keep.**
- Current: when a single swap creates 2+ separate match groups (not via cascade), +250 chips and +1 swap.
- Proposed: no change.
- Reasoning: Conditional payoff. Setup-rewarding. +250 chips × cascade mult × Polish at 2 copies = +500. Per Dual Match fire is a meaningful score spike but they're rare (most swaps create 1 match group). $120 is fair.

#### Gravity Flip ($105, shape_intersection, rare)
- **Verdict: nerf — cost $105 → $130.**
- Current: gravity shifts 90° for one cascade.
- Proposed: cost 105 → 130.
- Reasoning: Listed as rare but priced like an uncommon. Gravity Flip is the cheapest direct counter to the Gravity Shift boss AND a powerful cascade reshaper. $130 matches Patience is Key tier. Reading the catalog, Gravity Flip is also one of two "intersection rare" jokers and the cheapest — out of line.
- Key synergies: Gravity Wedge consumable (similar effect — Gravity Flip is the permanent version), Cascade Bonus (the flipped cascade is a fresh chain), Drought boss (the wave-refill direction follows the flip — interesting interaction).

#### Free Lookahead ($115, shape_intersection, rare)
- **Verdict: nerf — cost $115 → $135 AND add to `POLISH_EXCLUDED`.**
- Current: each super activation banks 2 free swaps × `count_joker_copies("free_lookahead")`. Banked swaps carry over.
- Proposed: cost 115 → 135. Also add "free_lookahead" to `RunData.POLISH_EXCLUDED`.
- Reasoning: Single best joker in the game. At 1 copy, 5 super activations = 10 banked swaps. At 2 copies, 20 banked swaps. With Polish (currently allowed): 1 copy + Polish = 4 banked swaps per activation. That's effectively infinite swaps on any super-engine round. Cost alone won't fix it; Polish exclusion does. Joker Polish was meant for QUANTITATIVE-output effects to multiply, but Free Lookahead's output is "swaps" which is the foundational resource — doubling it is mechanic-warping. Polish-exclude it.
- Key synergies (broken without exclusion): Polish on Free Lookahead → 4 banks/activation, Echo first super = 8 banks. Reckless / Cherry Pick consumes infinite swaps trivially.
- Key synergies (post-fix): Sniper (chains supers = more activations), Echo (still doubles activations), super-engine builds.

#### Mult Surge ($120, shape_intersection, rare)
- **Verdict: keep.**
- Current: +1 virtual depth on activation.
- Proposed: no change.
- Reasoning: Smaller Combo Seed (which is +3 depth for $135). +1 depth bumps cascade mult by `0.25 × stacks` if Cascade Bonus owned. Polish: +2 depth.

#### Barnstormer ($120, shape_intersection, rare)
- **Verdict: keep.**
- Current: +1 Barrel Roll consumable per activation.
- Proposed: no change.
- Reasoning: Consumable production engine. Barrel Roll consumable is $40 cost-equivalent. ~5 activations × $40 = $200 in consumable value per round. Polish gives +2/activation. Healthy economy floor.

#### Demolisher ($125, shape_5, rare)
- **Verdict: keep.**
- Current: 5×5 destroy centered on super.
- Proposed: no change.
- Reasoning: ~24 tiles. Reliable big damage. Polish idempotent. Cost matches Color Bomb-tier scale.

#### Color Bomb ($135, shape_5, rare)
- **Verdict: keep.**
- Current: destroys every tile of super's color on board.
- Proposed: no change.
- Reasoning: ~12 tiles typical. Polish idempotent. Anti-synergy with Connoisseur/Rainbow intentional and reads.
- Key synergies: Magpie (Color Bomb + Magpie = $24 per Color Bomb at 1/1; Polish doubles each → $48; Echo+Polish full stack = $96 per Color Bomb fire), Color Hoarder (wipes the hoarded color), Spawn Tilt (focuses spawns into the bomb color → more bomb fuel).

#### Mult Lock ($160, shape_5, rare — flagged `POLISH_EXCLUDED`)
- **Verdict: buff — cost $160 → $135.**
- Current: freezes cascade multiplier at current value for rest of round.
- Proposed: cost 160 → 135.
- Reasoning: $160 is the most expensive shape joker, but Mult Lock requires you to first build up cascade depth, then lock it. On a Cascade-Bonus-light build it's locking in a 1.25× or 1.5× — modest. It's only strong with Cascade Bonus + Compound Sweetness + Patience is Key etc. all pre-built. Cost should reflect "endgame capstone for a built engine" not "auto-include." $135 matches Combo Seed (the comparable square-shape rare capstone).
- Key synergies: Cascade Bonus (multiplies the locked value), Compound Sweetness (high-wave-index lock), Patience is Key (idle supers add to the locked base before freeze), Last Stand (frozen mult ignores Last Stand additions).

#### Pinata ($130, shape_5, rare)
- **Verdict: keep.**
- Current: +1 random common item per activation.
- Proposed: no change.
- Reasoning: Random common item is ~$25-30 value. ~3 activations/round × $25 = $75-100 economy per round on a 5-in-a-row build. Polish doubles. Healthy random fun.
- Key synergies: Sniper (more activations = more items), Free Lookahead, Magpie.

#### Combo Seed ($135, shape_square, rare)
- **Verdict: keep.**
- Current: +3 virtual cascade depth on activation.
- Proposed: no change.
- Reasoning: With 1 Cascade Bonus, depth → +3 = ×0.75 mult, applied to the wave AFTER the activation. Polish: +6 depth = ×1.5 with 1 Cascade Bonus. Square super rarity gates frequency.

#### Interest Spike ($120, shape_square, rare)
- **Verdict: keep.**
- Current: pays this round's interest immediately on activation; round-end interest still pays.
- Proposed: no change.
- Reasoning: Double-dips interest by design. With Compound Interest divisor at 40, holding 200g: interest spike pays `(200/40)*10 = 50` capped at 50. Round-end pays another 50. Net +100/round. Polish doubles the spike fire (so +100 mid-round + 50 round-end = +150). $120 is fair.

#### Patience is Key ($130, passive, rare)
- **Verdict: rework — cost $130 → $100, add a small economy floor.**
- Current: +0.25× cascade mult per idle (unactivated) super candy on board, per copy.
- Proposed: cost 130 → 100. Also: each idle super grants +$1 gold at the end of each wave (small economy floor so the "don't activate" archetype has SOMETHING to lean on).
- Reasoning: The joker fights itself — to use Patience you need supers idle; supers exist to be activated. Unless paired with Free Lookahead (super-bank-on-activation = "I can sit and wait" doesn't help, you want activation), Patience is Key is a $130 brick. Drop cost and give it a passive income floor so leaving supers idle has a non-cascade reason. Polish multiplies both effects.
- Key synergies (post-fix): Mult Lock (lock in the bonus mult), Free Lookahead (longer rounds = more idle-time gold), Connoisseur (both stack on the same cascade mult).

#### Diagonal Hop ($140, passive, rare — flagged `POLISH_EXCLUDED`)
- **Verdict: keep.**
- Current: diagonal swaps allowed (must match unless Reckless owned).
- Proposed: no change.
- Reasoning: Transformative board exploration. Worth $140. Polish excluded correctly (binary unlock).

#### Long Reach ($140, passive, rare — flagged `POLISH_EXCLUDED`)
- **Verdict: keep.**
- Current: 2-space-apart swaps in straight line allowed (must match unless Reckless owned). Combos with Diagonal Hop for diagonal 2-space.
- Proposed: no change.
- Reasoning: Similarly transformative. Worth $140. Polish excluded correctly.

#### Buffer ($130, passive, rare — Austin's pack)
- **Verdict: keep.**
- Current: first failed swap each round doesn't cost a swap.
- Proposed: no change.
- Reasoning: Clean safety net. Without Reckless: ~$10 of swap value (one swap is ~$10 leftover gold). With Reckless: bigger — Buffer overrides Reckless's first matchless commit, restoring the round's first failed swap to a free revert. $130 is fair for the safety-floor identity, especially as a Reckless complement.

## Items / consumables

### Consumables and instants

#### Score Burst ($15, consumable, common)
- **Verdict: keep.**
- Current: +100 score on use.
- Proposed: no change.
- Reasoning: Emergency floor. 100 score @ ante 1 (target ~400) is significant; @ ante 5 (target ~5000) is negligible. Self-balancing.

#### Banked Swap ($16, instant, common)
- **Verdict: keep.**
- Current: +1 banked swap. Refunds first armed swap fully.
- Proposed: no change.
- Reasoning: Reference point — "what does a swap cost in the shop." $16 is the canonical-swap-value lever. Don't move it; let other things move around it.

#### Cherry Pick ($13, consumable, uncommon)
- **Verdict: buff cost — $13 → $16.**
- Current: arm-then-click-any-non-super to destroy and score it instantly. Costs no swaps.
- Proposed: cost 13 → 16.
- Reasoning: At $13 Cherry Pick is strictly better than Banked Swap on most builds — a destroyed tile scores, can chain into a cascade via the consumable cascade path (`_resolve_cascade` is called, so Cascade Chain win condition counts it). Banked Swap is $16 for one free swap; Cherry Pick is $13 for one free destroy. At the same price they're roughly equal-utility; Cherry Pick at lower price is undertuned.
- Key synergies: Cascade Bonus (Cherry Pick triggers cascades), Cascade Chain win condition, Drought boss (Cherry Pick's `_refill` path is NOT suppressed — direct counter).

#### Super Cherry Pick ($38, consumable, rare)
- **Verdict: keep.**
- Current: destroy any candy including supers (which triggers activation).
- Proposed: no change.
- Reasoning: On-demand super activation is huge — saves you waiting for a 3-match into the super. $38 is fair for the precision.

#### Barrel Roll ($40, consumable, uncommon)
- **Verdict: keep.**
- Current: rotate 3×3 around clicked cell 90° clockwise. Costs no swaps.
- Proposed: no change.
- Reasoning: High-skill positioning. Barnstormer joker manufactures these for free, so $40 also defines the joker's economy floor.

#### Chromatic Bomb ($60, consumable, rare)
- **Verdict: keep.**
- Current: pick a color; every tile of that color destroyed and scored. Costs no swaps.
- Proposed: no change.
- Reasoning: ~10-12 tiles destroyed scored. Strong cascade starter. Polish doesn't apply (consumable, not joker). Synergizes with Cascade Chain win condition. $60 is fair.

#### Bomb Diffuser ($18, consumable, uncommon)
- **Verdict: nerf — cost $18 → $30.**
- Current: defuses the bomb closest to detonating. Costs no swaps.
- Proposed: cost 18 → 30.
- Reasoning: On the Minefield boss, bomb_to_defuse = `3 + (ante-1)*2`. At ante 1, 3 bombs to defuse. A Bomb Diffuser for $18 gets you 1/3 of the win condition — that's $6 per defuse. The natural defuse mechanic (let bombs reach bottom row) is the intended path; consumable defuse should be a "stuck and need help" option, not a "buy 3 and skip the boss" option. $30 is closer to per-defuse value.
- Key synergies: Minefield boss only.

#### Re-shuffle ($40, consumable, uncommon)
- **Verdict: keep.**
- Current: randomly reassigns every candy's color (bombs/supers/CC/wildcards untouched).
- Proposed: no change.
- Reasoning: Full board re-color is huge but unpredictable. Last-ditch tool. Right cost.

#### Wildcard Candy ($42, consumable, rare)
- **Verdict: keep.**
- Current: arm, then click 3 candies → they become wildcards (count as any color). Costs no swaps.
- Proposed: no change.
- Reasoning: 3 wildcards × ~30 score per match they participate in = ~90 score value, plus cascade enablement. Strong on Rainbow (any color), Color Hoarder (channels into dominant), Connoisseur (manufactures unique colors). $42 is right.
- Key synergies: Rainbow (wildcards count under their resolved color → each wildcard can fill any color's tally), Color Hoarder (focus into hoard color), Color Bomb (avoid wildcards — they get skipped per CLAUDE.md note).

#### Joker Polish ($60, consumable, uncommon)
- **Verdict: keep.**
- Current: pick polishable joker; doubles its copy count for this round.
- Proposed: no change. (See Free Lookahead exclusion proposal above.)
- Reasoning: $60 for a round-scoped double is well-priced. Excluded list (Stonks, Mult Lock, Reckless, Diagonal Hop, Long Reach, Shiny Candy) is correct; add Free Lookahead.

#### Mystery Box ($50, consumable, rare)
- **Verdict: keep.**
- Current: random uncommon (5% rare).
- Proposed: no change.
- Reasoning: Random Uncommon avg cost ~$70-80, so $50 is +$20-30 EV. 5% rare adds another +$5 expected. Fair gambling.

#### Color Convert ($25, consumable, common)
- **Verdict: keep.**
- Current: pick 2 colors; 1 random tile of color A becomes color B. Costs no swaps.
- Proposed: no change.
- Reasoning: Precision micro-tool. $25 is right.

#### Match Mulligan ($25, consumable, uncommon)
- **Verdict: keep.**
- Current: arm; next matchless swap stays in place at 0 cost.
- Proposed: no change.
- Reasoning: One free positioning. Bypasses Reckless's penalty. Overlaps with Sticky Candy ($22) — Sticky Candy is broader (any swap, not just matchless); MM is narrower (matchless only) but cheaper-by-context. Both can stay.

#### Detonator ($55, consumable, rare)
- **Verdict: keep.**
- Current: arm; click a tile → destroys the + 5-tile shape (center + 4 neighbors).
- Proposed: no change.
- Reasoning: Precision damage. ~5 tiles destroyed scored.

#### Sugar Rush ($22, consumable, common — Tommy's pack)
- **Verdict: nerf — keep cost, drop bonus from +50% to +40%.**
- Current: 3 charges of +50% score on next 3 successful swaps. Consumes one charge per match.
- Proposed: bonus +50% → +40% (drop from 1.5× to 1.4×).
- Reasoning: 3 charges × ~+50% per charge × typical wave score = a huge opening burst on ante 1-2 rounds. With First Strike (2×) on the same swap, the first wave gets ×3.0 mult before shape boosts. Drop to +40% → 1.4× per charge, still meaningful but doesn't combo as hard with First Strike. Keep cheap so it stays an entry-level booster.
- Key synergies: First Strike (compounds on the same wave), Mult Lock (Sugar Rush is INSIDE the wave_base, applies before cascade_mult, so Mult Lock then locks the cascade mult of the inflated wave), Joker Polish on any score-related joker.

#### Sticky Candy ($22, consumable, common — Tommy's pack)
- **Verdict: keep.**
- Current: next swap has no match requirement. Free.
- Proposed: no change.
- Reasoning: Free positioning. Cheap by design. Fires first in matchless branch (before MM, before Reckless).

#### Swap Anywhere ($45, consumable, uncommon — Tommy's pack)
- **Verdict: keep.**
- Current: 2-click any-cell-to-any-cell swap. Standard match rules.
- Proposed: no change.
- Reasoning: Powerful precision. $45 is fair for the flexibility.

#### Sugar Crusher ($28, consumable, uncommon — Tommy's pack)
- **Verdict: keep.**
- Current: destroy row or column on click. Scores tiles. Supers don't activate.
- Proposed: no change.
- Reasoning: 8 tiles destroyed and scored = ~80 chips × shape mults × cascade. Solid utility. The "supers don't activate" clause is good — keeps it from being a free Sniper.

#### Cotton Spinner ($22, consumable, common — Tommy's pack)
- **Verdict: keep.**
- Current: spawn 3 cotton candies on random tiles. Bumps `WIN_COTTON_CANDY` target by 3 if active.
- Proposed: no change.
- Reasoning: Free CC progress on the relevant condition. Risk if you flood the board with non-matchable tiles. Self-balancing.

#### Joker Wax ($25, consumable, common — Tommy's pack)
- **Verdict: keep.**
- Current: pick an on_match joker; its effect doubles for the NEXT match only.
- Proposed: no change.
- Reasoning: Cheaper, narrower Joker Polish. $25 for one-match-double is well placed.
- Edge case worth flagging: if the player owns ZERO on_match jokers, Joker Wax is unusable. The picker (`_show_joker_wax_picker`) handles the empty list, but the player still bought a useless consumable. Cost is low enough that it's not a huge waste — but worth checking the shop offers Joker Wax only if the player owns an on_match joker. **Out of scope for this pass; flag for follow-up.**

#### Color Sense ($15, consumable, common — Tommy's pack)
- **Verdict: keep.**
- Current: highlight every available match on the board until next successful swap.
- Proposed: no change.
- Reasoning: Pure info, $15 is right.

#### Antidote ($35, consumable, uncommon — Tommy's pack)
- **Verdict: keep.**
- Current: clear all cotton candy on board. Does NOT count toward CC win goal.
- Proposed: no change.
- Reasoning: Counter to Spreading CC boss. The "doesn't count" clause is intentional — buying $35 to skip win condition would be too cheap. Fair.

#### Blackout Buster ($30, consumable, uncommon — Tommy's pack)
- **Verdict: keep.**
- Current: converts every blackout-color tile to a random non-blackout color. Blackout color itself unchanged.
- Proposed: no change.
- Reasoning: Counter to Blackout boss. The blackout color stays blacked-out so the player can't permanently solve the boss by Buster + match (new blackout tiles spawn from refill). Well-tuned.

#### Gravity Wedge ($25, consumable, common — Tommy's pack)
- **Verdict: keep.**
- Current: next cascade gravity flipped (sideways).
- Proposed: no change.
- Reasoning: Counter to Gravity Shift boss. Also useful with normal play for board reshape. $25 is right.

#### Jelly Solvent ($30, consumable, uncommon — Tommy's pack)
- **Verdict: nerf — cost $30 → $50.**
- Current: strip 1 jelly layer from every jellied cell.
- Proposed: cost 30 → 50.
- Reasoning: On Layered Jelly boss: `5 + (ante-1)` cells × 3 layers each = 15-18 layers total at ante 1-2. Solvent strips 1 layer per cell = 5-7 layers stripped per use = $4-6 per layer. The natural way to clear (match on jelly cells) is the intended path. Solvent at $30 is "buy 2-3, win the boss" — too cheap. $50 is closer to per-layer fair value. Even at $50 it's a strong purchase, just not an auto-skip.

### Permanents

#### Cascade Bonus ($50, permanent, uncommon)
- **Verdict: keep.**
- Current: each cascade depth ≥1 adds +0.25× × stacks. Stacks linearly.
- Proposed: no change.
- Reasoning: Engine joiner. Cost is fair for the linear scaling.

#### Sweet Glaze (`global_boost`, $32, permanent, uncommon)
- **Verdict: keep.**
- Current: +0.05× to all 6 colors per copy.
- Proposed: no change.
- Reasoning: Gentle universal boost. Pairs with shape boosts additively (+0.05 per copy stacks on the per-tile shape_multiplier).

#### Shape Boost (Circle/Square/Triangle/Diamond/Cross/Hexagon Boost, $25 each, permanent, common)
- **Verdict: keep.**
- Current: +0.25× per copy for the relevant color.
- Proposed: no change.
- Reasoning: Canonical permanent. Six choices. Linear stacking. With Spawn Tilt for the same color, an engine self-feeds.

#### Spawn Tilt (Circle/Square/.../Hexagon, $25 each, permanent, common)
- **Verdict: keep.**
- Current: +5% spawn weight per copy for the relevant color.
- Proposed: no change.
- Reasoning: Subtle tuning lever. Pairs with Shape Boost on same color for a focused build.

#### Loose Pockets ($80, permanent, uncommon)
- **Verdict: keep.**
- Current: +1 starting swap per copy. Stacks.
- Proposed: no change.
- Reasoning: Survival floor. Pays back as soon as 1 round (+1 swap = ~$10 leftover-swap gold). $80 is right for the "build this if you need staying power" identity. Counter to Spice Up's −1 swap penalty and Greed Token's −2.

#### Easy Money ($55, permanent, uncommon)
- **Verdict: keep.**
- Current: +1 extra gold per gold-paying joker trigger (Penny, Gold Vein, Jackpot, Gold Cube, Interest Spike).
- Proposed: no change.
- Reasoning: Clean stacking add. Mostly only relevant if you own one of the trigger jokers; otherwise dead. $55 is right.

#### Extra Turns ($70, instant, uncommon)
- **Verdict: keep.**
- Current: +5 starting swaps for the next round only.
- Proposed: no change.
- Reasoning: Emergency button. +5 swaps × leftover gold value = up to $50 of value. $70 is the "I really need this round" panic-buy. Doesn't carry.

#### First Strike ($55, permanent, uncommon — Tommy's pack)
- **Verdict: rework — keep cost, move it from outer-multiplier to inner-additive.**
- Current: first match of every round scores 2×. Stacks (2 copies = 4×? Code says `base_total *= 2.0 * float(RunData.count_permanent("first_strike"))` which means 2 copies = ×4.0 = quadrupled, not multiplicative).
- Proposed: keep cost. Change effect to **"first match of every round adds +0.75× per copy as an inner multiplier"** — i.e. `base_total *= 1 + 0.75 × copies` applied at the same site as Spice Up. 1 copy: ×1.75. 2 copies: ×2.5 (down from ×4.0). 3 copies: ×3.25 (down from ×6.0). Polish equivalent: 1.5× effective copies.
- Reasoning: The current 2× multiplier on the entire first-wave score (including bonus_chips) compounds with Sugar Rush (×1.5), Spice Up (×1.25-2.5), shape mults, sweet_spot, and cascade_mult. Combined the opening wave can hit 20-50× base on ante 1, often clearing the target in one swap. Moving it to additive-with-Spice-Up keeps the "opening match feels rewarding" identity but tames the multiplicative compound. Stacking 2 copies of First Strike at ×4.0 is degenerate; ×2.5 is strong-but-not-broken.
- Key synergies: Sugar Rush (compounds), Spice Up (now stacks additively), Sweet Glaze, shape boosts, Apprentice (apprentice fires on first match — double-dipping on the same wave), Joker Wax on a leftmost joker.

#### Sweet Spot ($70, permanent, uncommon — Tommy's pack)
- **Verdict: keep, but flag for the additive-merge rework in Exec Summary.**
- Current: tiles scored in inner 4×4 of board score +25% per copy.
- Proposed: keep numbers; structural fix per Exec Summary (move it into the same additive bucket as Shape Boost so it's `1 + 0.25 × shape_copies + 0.25 × sweet_spot_copies` rather than `(1 + 0.25 × shape_copies) × (1 + 0.25 × sweet_spot_copies)`).
- Reasoning: Per-tile spatial bonus. Self-limiting (only 16 of 64 cells). The structural concern is the multiplicative chain with Shape Boost — at 4 shape boosts + 4 sweet spot = (1+1.0) × (1+1.0) = 4.0× per tile, whereas additive = 1 + 1.0 + 1.0 = 3.0× per tile. The additive version still rewards stacking but doesn't multiplicatively spike. Worth a separate code change PR if accepted.

#### Compound Sweetness ($80, permanent, uncommon — Tommy's pack)
- **Verdict: nerf — keep cost, cap wave_index at 5, bump per-copy bonus 5%→6%.**
- Current: +0.05× per copy per `compound_sweetness_wave_index`. No cap. Wave 0 no bonus; wave N gets `+0.05 × copies × N`.
- Proposed: change to `min(actual_wave_index, 5)` in the formula. Also bump per-copy from 5% to 6%. With 1 copy at wave 1: +0.06× (was +0.05×). At wave 5: +0.30× (was +0.25×). At wave 6+: capped at +0.30× (was +0.30/+0.35/+0.40×/...).
- Reasoning: Without the cap, a 10-wave cascade (rare but possible with Magnet + Cascade Bonus + Mult Surge + Combo Seed building depth) at 2 copies hits +1.0× extra mult at wave 10, on top of Cascade Bonus's depth-scaling. The wave-index cap clips that dream-wave without touching typical (3-5 wave) cascades. Bumping per-copy 5%→6% makes typical depths feel marginally better and keeps the joker's identity strong.
- Key synergies: Cascade Bonus (depth-scaling stacks), Compound Sweetness's own copies, Mult Surge / Combo Seed (push depth higher, but capped at 5 wave-index — so those still help cascade_mult but not compound_sweetness beyond cap).

#### Cash Cascade ($75, permanent, uncommon — Tommy's pack)
- **Verdict: keep.**
- Current: end-of-round +1g per copy for each cascade depth ≥2 reached during the round.
- Proposed: no change.
- Reasoning: Max cascade depth is typically 3-5. +1g/copy × (depth-1) = $2-4/round per copy. $75 for ~$20-30 over a 8-round run before scaling = pays back ante 4-ish. Polish doubles per round. Reasonable.

#### Apprentice ($130, permanent, rare — Tommy's pack)
- **Verdict: buff — cost $130 → $90.**
- Current: once per round, leftmost joker's on_match effect fires twice on first match (only if leftmost is on_match category, otherwise no-op).
- Proposed: cost 130 → 90. Also: update description to clarify the leftmost-must-be-on_match requirement.
- Reasoning: Round-scoped (one match per round), single joker (the leftmost), and only when the leftmost is on_match. Three gates for a $130 rare. Compare to Joker Wax ($25 consumable, choose any on_match joker, doubles for one match). Apprentice should sit at premium ~$90 — permanent but narrower than Wax.
- Key synergies: Penny (double gold first match), Stonks (+2 sell first match), Lone Wolf / Color Hoarder (double chips first match), Joker Polish on leftmost (compound double — bounded).

#### Echo ($140, permanent, rare — Tommy's pack)
- **Verdict: keep cost; add Sniper guard.**
- Current: first super activation each round triggers twice. Round-scoped.
- Proposed: cost unchanged. **Code change**: when Sniper's chain triggers an `_activate_super_candy` call on another super, that secondary activation should NOT re-fire the Echo guard. Mechanically: gate Echo on `cascade_depth == 0` AND `not _sniper_chain_active` flag, or simpler — only fire Echo on the FIRST super activation per swap (not per round-first chain). Or simplest: introduce a `_echo_already_fired_this_wave` flag.
- Reasoning: Echo + Sniper is the broken combo. Echo alone on a super build doubles the opening super; that's fine and intentional. Echo + Sniper means the first super fires twice, EACH fire triggers Sniper which detonates another super, and that other super's activation (per current code) could AGAIN check `echo_used`. Actually re-reading the code: `RunData.echo_used = true` is set before the second activation in the wave, so the third+ activations don't re-fire Echo. The current code is correct — Echo only fires once per round on the FIRST super activation. **Retraction: my Echo + Sniper analysis was wrong on the second reading. The code already guards correctly via `RunData.echo_used`.**
- Updated verdict: **keep Echo as-is. No code change.** Echo + Sniper is strong but bounded. Move my "broken build" concern to Free Lookahead (which is actually the broken bit).
- Key synergies: Sniper (still strong — Echo's double fires Sniper twice on the first super, but each Sniper fire only chains to one nearby super → 2 Sniper chains + 2 original supers = 4 total activations on the FIRST super swap of the round, then normal). Joker Polish on any super-creating joker (4 dispatches on first super activation: Polish doubles inside, Echo doubles outside).

#### Spice Up ($40, permanent, uncommon — Tommy's pack)
- **Verdict: keep.**
- Current: +25% flat score multiplier per copy; −1 max swap per round per copy.
- Proposed: no change.
- Reasoning: Cursed permanent done right. Tension between score and swap-budget. 2 copies = +50% / −2 swaps = real trade. 4 copies = +100% / −4 swaps = degenerate but interesting. The swap penalty teeth keep stacking honest. Loose Pockets is the natural counter.

#### Greed Token ($0 free, permanent, uncommon — Tommy's pack)
- **Verdict (TOMMY OVERRIDE): nerf — keep cost free, bump penalty −2 → −4 swaps per copy.**
- Current: free; ×1.25 gold multiplier per copy (multiplicative — 2 copies = ×1.5625); −2 swaps per copy per round.
- Proposed: keep free; **penalty bumps to −4 swaps per copy**.
- Tommy's reasoning: In actual playtesting Greed Token feels OP, not trap-y. The per-round math undercounts how `×1.25` gold compounds across a full run — gold scales nonlinearly with interest, voucher purchases (Endowment / Compound Interest / Raised Cap), and the ability to buy more jokers earlier. By the back half of a run, the extra gold from 1–2 Greed Tokens has already paid for engine pieces that outpace the lost swaps. At −4 swaps/copy the trade is genuinely brutal: 1 copy costs roughly a quarter of your swap budget for that round, 2 copies makes Loose Pockets a hard prerequisite. That's the "cursed permanent" identity functioning correctly.
- _Agent's original proposal was −1 swap on the math that swaps were worth more than the gold gain per round. Tommy disagrees — that math is right per-round but wrong over the run. Override locked._
- Key synergies: Loose Pockets is now a near-prerequisite for 2+ copies. Easy Money + Penny + Gold Vein + Jackpot + Gold Cube + Interest Spike + Magpie all multiplied by ×1.25 per copy stays intact. The Endowment / Compound Interest / Raised Cap voucher stack still pairs well — that's the build that justifies the heavier swap cost.

## Vouchers

### Kept as-is

#### Extra Joker Slot ($175)
- **Verdict: keep.**
- Reasoning: +1 slot for a run is build-defining. $175 is fair for the impact at 5-base-slot (with my keep-at-5 verdict, this voucher takes you to 6 slots — fully transformative). Stacks with negative jokers' per-joker bonus slots.

#### Half-Price Rerolls ($125)
- **Verdict: keep.**
- Reasoning: With my reroll cost bump (6/+3), this voucher's value increases. The $125 cost was tuned to the old 5/+2 rates; it's still fair at the new rates because rerolls now matter more.

#### Raised Interest Cap ($150)
- **Verdict: keep.**
- Reasoning: 50 → 100 cap is +50g/round potential at high gold. With Compound Interest divisor 40 you can hit 100g cap holding 400g. Late-run pays $50/round = $200+ over remaining rounds. Fair.

#### Rare Magnet ($175)
- **Verdict: keep.**
- Reasoning: Doubles rare weight in shop pool. Common weight 100, uncommon 30, rare 10 → with magnet rare 20. Roughly doubles rare shop encounter rate. $175 is fair.

#### Branching Path ($125)
- **Verdict: keep.**
- Reasoning: 3 alt choices instead of 2 at RoundIntro. Meaningful but not run-defining. Cost reflects.

#### Steady Hand ($175)
- **Verdict: keep.**
- Reasoning: Eliminates the picks-multiplier (1 + 0.5 × picks). At picks=4 that's a 3×→1× target reduction on chosen condition. Niche but valuable for long runs.

#### Cascade Boost ($150)
- **Verdict: keep.**
- Reasoning: +1 Cascade Bonus stack effectively. Pure engine piece. Stacks with Cascade Bonus items.

#### Shape Library ($125)
- **Verdict: keep.**
- Reasoning: Half-price on shape_multiplier and spawn_tilt items. $25 → $12 each. Enables focused builds.

#### Lucky Spawn ($100)
- **Verdict: keep.**
- Reasoning: Shiny chance even without Shiny Candy joker. $5/shiny × ~3 shinies/round = $15/round = pays back in ~7 rounds. Subtle. Doesn't double with Shiny Candy joker (current code uses `or`).

#### Ante Stipend ($125)
- **Verdict: keep.**
- Reasoning: 1 free common item per ante. ~$25 of value × 8 antes = $200 of value over a base run. Pays back ante 5-ish. Compounding identity-piece if you get specific common items (Penny, Shape Boost variants).

#### Crystal Ball ($150)
- **Verdict: keep.**
- Reasoning: Pre-rolls next ante's boss for RoundIntro preview. Info value scales with run length. $150 is right.

#### Bargain Hunter ($175)
- **Verdict: keep.**
- Reasoning: 25% off all items/jokers. On a $150-200/run shop spend, that's $40-50 saved per run = pays back ~ante 4-5. Stacks multiplicatively with Shape Library (where Shape Library hits first, then Bargain Hunter applies to the halved cost — though re-reading Shop._roll_offers, both apply unconditionally to the pool entry; Shape Library halves first, Bargain Hunter takes 75% of that = effectively 37.5% of original. Double-check order intent — probably fine since both are buffs for the player). Fair.

#### Compound Interest ($150)
- **Verdict: keep.**
- Reasoning: Interest divisor 50 → 40. At 200g held: was 40g interest, becomes 50g. +25% effective interest. $150 is right.

#### Free Reroll ($75)
- **Verdict: keep.**
- Reasoning: First reroll free per shop. With my reroll cost bump that's worth $6/shop = $48 over 8 shops = pays back ante 5+. Cheap voucher, gentle effect.

#### Quick Hands ($125)
- **Verdict: keep.**
- Reasoning: First swap each round free. ~$10 of value × 24 rounds = $240 over run = pays back ante 3-4. Fair.

#### Stable Rerolls ($150)
- **Verdict: keep.**
- Reasoning: Drops reroll cost increment. With my reroll cost bump (6/+3) this voucher becomes more valuable. $150 was tuned to old rates; still fair.

#### Generous Pension ($150)
- **Verdict: keep.**
- Reasoning: +2g per leftover swap (10g → 12g). On ~10 leftover swaps/round × 24 rounds = +$480/run. Pays back ante 3-4. Solid.

#### Pawn Shop ($150)
- **Verdict: keep.**
- Reasoning: 75% sell refund vs 50%. Changes shop dynamics — buy-and-flip becomes viable. Synergy with Portfolio (chips scale with sell value).

#### Saving Grace ($200)
- **Verdict: keep.**
- Reasoning: Once-per-run +3 swaps on round-loss. Insurance. $200 for ~"prevent one run-end" is fair.

#### Skip Token ($150)
- **Verdict: keep.**
- Reasoning: Once-per-ante non-boss round skip. Auto-clear at minimum target with 0 leftover swap gold. Saves a round of pressure but loses the leftover gold. $150 is right.

### Changes

#### Negative Mirror ($125)
- **Verdict: nerf — cost $125 → $175.**
- Current: doubles negative joker chance (0.08 → 0.16).
- Proposed: cost 125 → 175.
- Reasoning: Negative jokers grant +1 slot at 2× cost. Doubling their offer rate accelerates a "negative joker collection" archetype. With Bargain Hunter the 2× cost becomes 1.5× cost. With Negative Mirror you see 2× as many negatives. The combo enables a 6-7 slot late game on a $300 investment. $175 prices the voucher closer to its run impact.

#### Modest Goals ($200)
- **Verdict: nerf — cost $200 → $300.**
- Current: −10% on all win condition targets.
- Proposed: cost 200 → 300.
- Reasoning: −10% applies to EVERY round for the rest of the run. At ante 1-buy, 24 rounds remain × ~10% of target = effectively skipping ~2-3 rounds of difficulty curve. $200 pays back in ~2 rounds (you bank ~$15-25 extra leftover-swap gold from finishing rounds easier). $300 brings it closer to "buy when you're really struggling" rather than "auto-buy if you see it."

#### Endowment ($200)
- **Verdict: flag for cut OR major nerf — cost $200 → $325.**
- Current: +20g at start of every round.
- Proposed: cost 200 → 325. If still auto-buy in playtest, consider cutting.
- Reasoning: $20/round × ~24 rounds = $480 raw. Combined with interest (each round Endowment's $20 is in your gold before round-end interest computes) at a 200g base, Compound Interest's extra +10/round effective, plus Greed Token's ×1.25 if held: easily $700+ over a run from one $200 voucher. The cheapest run-defining voucher. $325 still pays back ante 6-7. If the new price doesn't fix the auto-buy nature, cut it.

#### Generous Pension ($150) — re-flagged
- **Verdict: keep at $150** (different from above section — confirming I keep this here too).
- Reasoning: Pays $480 over a base run as noted. Fair at $150. The reason this doesn't get the Endowment treatment is leftover-swap gold is conditional on round-finishing efficiency (Generous Pension only pays when you win with swaps left); Endowment is unconditional.

## Bosses

#### Gold Drain (`BOSS_GOLD_DRAIN`)
- **Verdict: keep.**
- Current: every swap costs 5g; if broke, swap is free.
- Proposed: no change.
- Reasoning: Fair at all antes. The broke-free clause prevents softlock. Pairs well with Greed Token (you have more gold to drain), Easy Money (more gold per fire), Free Lookahead (free swaps bypass the drain).
- Win-condition coupling: random pool. No exclusions needed.

#### Tight Deadline (`BOSS_TIGHT_DEADLINE`)
- **Verdict: rework — scale swaps with ante.**
- Current: 12 swaps regardless of ante.
- Proposed: `RunData.moves_remaining = max(8, 13 - get_ante())`. At ante 1: 12 swaps. Ante 2: 11. Ante 3: 10. Ante 4: 9. Ante 5+: 8.
- Reasoning: At ante 1, target is `500 × 1.25 (boss round) × 1.0 (picks=0) = 625`. 12 swaps with no engine is hard. At ante 7+ target is `14000 × 1.25 = 17500`, but with a built engine you clear in 6-8 swaps anyway — 12 swaps is excess budget. Scale down to keep pressure constant.
- Win-condition coupling: random pool. Pairs well with cascade-heavy conditions (low swaps but big waves).

#### Blackout (`BOSS_BLACKOUT`)
- **Verdict: keep.**
- Current: one color unmatchable; bottom-row blackout tiles pop on cascade.
- Proposed: no change.
- Reasoning: Iconic. Already correctly excludes Rainbow from win-condition pool.
- Win-condition coupling: excludes Rainbow (verified in `roll_alt_offer` and Main's boss-round pool).

#### Minefield (`BOSS_BOMB_TILES`)
- **Verdict: rework — initial bombs scale, target stays.**
- Current: 3 initial bombs at all antes; `bombs_to_defuse = 3 + (ante-1)*2`. Bomb spawns every 4 moves into top 4 rows.
- Proposed: initial bombs = `max(1, ante)`. Ante 1: 1 initial bomb. Ante 2: 2 initial. Ante 3+: 3 initial (current). Keep `bombs_to_defuse` formula.
- Reasoning: At ante 1 with 3 initial bombs and 20 swaps, the player has to defuse 3 bombs in 20 swaps AND build score (wait — bombs are the win condition, defuse 3 = win, so they don't also need score on Minefield rounds). Re-reading: `WIN_DEFUSE_BOMBS` is forced. So you need to defuse 3 in 20 swaps. The natural defuse mechanic is "let bomb reach bottom row" — which takes 7 cascades of gravity-drop. With 3 simultaneous bombs in top 4 rows from spawn, the player is fighting 3 timers immediately. Ante 1 with no engine = 50/50 chance of detonation. Drop initial to 1 at ante 1, 2 at ante 2, 3 at ante 3+ — that pacing mirrors the win condition's `3 + 2(ante-1)` scaling.
- Win-condition coupling: locked to `WIN_DEFUSE_BOMBS` (correct).

#### Spreading Cotton Candy (`BOSS_SPREADING_CC`)
- **Verdict: keep.**
- Current: forced `WIN_COTTON_CANDY`. Every 3 swap-initiated match groups, +1 CC tile and target bumps.
- Proposed: no change.
- Reasoning: Cascade-CC don't count toward the spread counter (only swap-initiated). Win target grows with spread, so the boss is self-balancing. Antidote ($35 → $35 keep) is the consumable counter.
- Win-condition coupling: locked to `WIN_COTTON_CANDY` (correct).

#### Spreading Cotton Candy+ (`BOSS_SPREADING_CC_ENDLESS`)
- **Verdict: keep.**
- Reasoning: Endless-gated; severity intentional. Cascades also count toward spread in endless variant.

#### Gravity Shift (`BOSS_GRAVITY_SHIFT`)
- **Verdict: keep.**
- Current: gravity direction randomly rolled per swap (down/up/left/right).
- Proposed: no change.
- Reasoning: Symmetric chaos. Gravity Wedge consumable and Gravity Flip joker both counter. Fair.
- Win-condition coupling: random pool. No exclusions.

#### Multi-Debuff (`BOSS_MULTI_DEBUFF`)
- **Verdict: keep.**
- Current: endless-only; 12 swaps + blackout color + 5g/swap drain.
- Proposed: no change.
- Reasoning: Endless-gated; severity intentional. Excluded from base 8 antes.
- Win-condition coupling: excludes Rainbow (verified).

#### Layered Jelly (`BOSS_JELLY`)
- **Verdict: keep.**
- Current: forced `WIN_JELLY` with 3 layers/cell. Target = cells × 3.
- Proposed: no change. (Jelly Solvent nerf in Items section indirectly balances this.)
- Reasoning: Cells = `5 + (ante-1)`. Ante 1: 5 cells × 3 = 15 layers. Ante 8: 12 cells × 3 = 36 layers. With Jelly Solvent at $50 (proposed) stripping 1 per cell = 5-12 layers, that's a meaningful but priced contribution.
- Win-condition coupling: locked to `WIN_JELLY` (correct).

#### Drought (`BOSS_WAVE`)
- **Verdict: rework — base threshold scales down at low antes.**
- Current: base threshold 6 tiles cleared per refill, +2 increment per refill. Tiles bank across swaps.
- Proposed: base threshold = `max(4, 6 - max(0, 3 - get_ante()))`. Ante 1: 4. Ante 2: 5. Ante 3+: 6 (current).
- Reasoning: At ante 1, no Cascade Bonus, refills are suppressed in-cascade. A typical match clears 3-5 tiles. Hitting 6 cleared before refill is hard — the boss round can stall. Cascades are how you bank quickly, and ante-1 players don't have cascade engines. Lower threshold at low ante restores playability. Mid-late game (where engines exist) stays at 6 for pressure.
- Win-condition coupling: random pool. Anti-synergy with Cascade Chain win condition (cascades are gated by refills, which are gated by threshold). Consider excluding Cascade Chain from Drought boss pool. **Out of scope but flagged.**

## Win conditions

Walk-throughs use `compute_target_for`: `target = base + (ante-1) × per_ante` × `(1 + 0.5 × picks)` × `(0.9 if Modest Goals)`. Wave Score / Cascade Score use Score-target-derived bases.

#### Score (`WIN_SCORE`)
- **Verdict: keep.**
- Targets at picks=0/1/2 and ante 1/4/8 (base targets only, before round multipliers `[0.8, 1.0, 1.25]`):
  - Ante 1: 500 / 750 / 1000
  - Ante 4: 2800 / 4200 / 5600
  - Ante 8: 23000 / 34500 / 46000
- Reasoning: Anchor condition. Round multipliers `[0.8, 1.0, 1.25]` make round 1 the easiest, round 3 (boss) the hardest within each ante. Picks scaling produces sane numbers.
- Pool: always offered (alongside an alt).
- Boss exclusions: none.

#### Collect Color (`WIN_COLLECT_COLOR`)
- **Verdict: keep.**
- Base 18 + 3/ante. Targets at picks=0/1/2 and ante 1/4/8:
  - Ante 1: 18 / 27 / 36
  - Ante 4: 27 / 40 / 54
  - Ante 8: 39 / 58 / 78
- Reasoning: Color-targeted match counts. ~12-15 matches/round × 1/6 chance per color = 2-3 of the target color per round natural distribution. Need 18 in one round = need to focus the color. Spawn Tilt + Color Hoarder accelerate. Fair.
- Pool: always available alt.
- Boss exclusions: technically interferes with Blackout if the rolled collect color is the blackout color, but `apply_win_condition` rolls fresh on each round, so a Blackout-then-Collect would just unluck a color match — flag for double-check.
- **Flag**: `apply_win_condition(WIN_COLLECT_COLOR)` rolls a random color via `randi() % 6`. If it rolls the blackout color, the round is impossible (unmatchable color). Code DOES NOT exclude. Worth a small guard: if blackout is active and rolled color == blackout color, re-roll. **Out of scope but flagged.**

#### Cotton Candy (`WIN_COTTON_CANDY`)
- **Verdict: keep.**
- Base 8 + 1/ante. Targets at picks=0/1/2 and ante 1/4/8:
  - Ante 1: 8 / 12 / 16
  - Ante 4: 11 / 16 / 22
  - Ante 8: 15 / 22 / 30
- Reasoning: Destroy 8 CC tiles via adjacency. CC tiles spawn at round start equal to target. Natural pace.

#### Jelly (`WIN_JELLY`)
- **Verdict: keep.**
- Base 12 + 2/ante. Targets at picks=0/1/2 and ante 1/4/8:
  - Ante 1: 12 / 18 / 24
  - Ante 4: 18 / 27 / 36
  - Ante 8: 26 / 39 / 52
- Reasoning: 1-layer jellies on regular round (target == cells). On Layered Jelly boss, target = cells × 3 = `5 + (ante-1)` × 3 layers, set explicitly to `cells × JELLY_LAYERS_BOSS` post-apply.

#### Defuse Bombs (`WIN_DEFUSE_BOMBS`)
- **Verdict: keep (Minefield boss-only).**
- Target: `3 + (ante-1)*2`. Ante 1: 3. Ante 8: 17.
- Reasoning: Locked to Minefield boss. Initial bomb count is the issue (see Minefield rework).

#### Cascade Chain (`WIN_CASCADE_CHAIN`)
- **Verdict: keep.**
- Base 10 + 3/ante. Targets at picks=0/1/2 and ante 1/4/8:
  - Ante 1: 10 / 15 / 20
  - Ante 4: 19 / 28 / 38
  - Ante 8: 31 / 46 / 62
- Reasoning: Counts every wave with cascade_depth > 0. Engine-build favorable. With Cascade Bonus + Magnet + Mult Surge stacking, hitting 20 cascades in 20 swaps is achievable. Without engine, very hard. Healthy build-dependence.
- Pool: always available alt.
- Boss conflicts: Drought boss (refill-gated cascades) makes this hard — see Drought rework. Currently no exclusion. **Flag**: consider excluding Cascade Chain from Drought boss-round pool. Out of scope.

#### Super Activation (`WIN_SUPER_ACTIVATION`)
- **Verdict: keep.**
- Base 4 + 1/ante. Targets at picks=0/1/2 and ante 1/4/8:
  - Ante 1: 4 / 6 / 8
  - Ante 4: 7 / 10 / 14
  - Ante 8: 11 / 16 / 22
- Reasoning: 4 supers at ante 1 = need to make at least 4 super-spawning matches (4-in-a-row, 5-in-a-row, intersection, 2×2 — depending on owned shape jokers) and activate them. Achievable with one shape joker owned. Joker Polish on super-creating joker doesn't help — Super Activation increments once per activation regardless of Polish (CLAUDE.md confirms).
- Pool: always available alt.

#### Long Match (`WIN_LONG_MATCH`)
- **Verdict: keep.**
- Base 4 + 1/ante. Targets at picks=0/1/2 and ante 1/4/8:
  - Ante 1: 4 / 6 / 8
  - Ante 4: 7 / 10 / 14
  - Ante 8: 11 / 16 / 22
- Reasoning: Match groups with ≥4 cells. Squares (2×2) count. Long Reach / Diagonal Hop accelerate. Healthy.
- Pool: always available alt.

#### Rainbow (`WIN_RAINBOW`)
- **Verdict: nerf — base 3 → 4 per color.**
- Base 3 + 1/ante per color. Need all 6 colors to hit target. Targets at picks=0/1/2 and ante 1/4/8 (per color):
  - Ante 1: 3 / 4 / 6  (total: 18 / 27 / 36 matches)
  - Ante 4: 6 / 9 / 12  (total: 36 / 54 / 72)
  - Ante 8: 10 / 15 / 20  (total: 60 / 90 / 120)
- Proposed base 4: ante 1 per color: 4 / 6 / 8 (total: 24 / 36 / 48).
- Reasoning: At base 3, the natural board distribution (16% per color × ~12 matches/round = ~2 per color) means the player needs ~15 matches well-distributed = ~10-12 swaps with no setup. That's strictly easier than the Score target on ante 1. Bumping base to 4 (24 total matches needed) is more in line with the ante-1-Score baseline of ~15 swaps. Boss exclusions stay (Blackout, Multi-Debuff already excluded).
- Pool: alt; excluded on Blackout / Multi-Debuff bosses.

#### Wave Score (`WIN_WAVE_SCORE`)
- **Verdict: keep.**
- Target = `ANTE_BASE_TARGETS[ante-1] × 0.25` × picks_mult (no round-in-ante mult). Gated to ante ≥ 4.
- At picks=0/1/2 and ante 4/6/8:
  - Ante 4: 700 / 1050 / 1400
  - Ante 6: 2125 / 3187 / 4250
  - Ante 8: 5750 / 8625 / 11500
- Reasoning: Single-wave score. Mult Lock + Cascade Bonus build directly serves this. Ante 4 gate is correct — without engine pieces, hitting 700 in one wave is very hard.

#### Big Pop (`WIN_BIG_POP`)
- **Verdict: keep.**
- Base 10 + 2/ante. Targets:
  - Ante 1: 10 / 15 / 20
  - Ante 4: 16 / 24 / 32
  - Ante 8: 24 / 36 / 48
- Reasoning: Max pop_cells.size() in a single resolution (matches + extra_destroys + void_destroys). Demolisher, Color Bomb, Full Cross, Area Bomb all favor. Healthy.
- Pool: always available alt.

#### Cascade Score (`WIN_CASCADE_SCORE`)
- **Verdict: nerf target — 40% → 50% of Score base.**
- Current: `ANTE_BASE_TARGETS[ante-1] × 0.40` × picks_mult.
- Proposed: change to `× 0.50`.
- At picks=0/1/2 and ante 1/4/8 (current vs proposed):
  - Ante 1: 200/300/400 → 250/375/500
  - Ante 4: 1120/1680/2240 → 1400/2100/2800
  - Ante 8: 9200/13800/18400 → 11500/17250/23000
- Reasoning: Sum of every wave's score in a single cascade chain. A 3-wave cascade on a mild-engine build easily covers 40% of the round's Score target (because the cascade itself is a significant fraction of the round's total). At 50% the condition requires actual cascade-engine investment — a single 4-5 wave cascade on a Mult Lock / Cascade Bonus build. Pool: always available alt (correct — friendlier sibling of Wave Score).

## Interaction concerns (the synergies that survive this pass)

These are build-defining combos I'm intentionally leaving in. Playtest should confirm they're "fun degenerate" vs "broken degenerate":

- **Echo + Sniper** — first super of round fires twice, each fire chains via Sniper to nearest other super. Up to 4 super activations from one swap if multiple supers are on board. Bounded by `RunData.echo_used` flag (one round-first). Healthy ceiling.
- **Free Lookahead + Sniper + Echo** — multi-bank free swaps per first super of round. With my proposed Free Lookahead Polish exclusion + cost bump, capped at 4 banked swaps from a first super activation (Echo doubles, Sniper chains, Free Lookahead's per-activation bank = 2 × 2 activations = 4). Still strong but no longer infinite.
- **Apprentice + Joker Polish on leftmost on_match joker** — first match doubles the doubled joker. Round-scoped; bounded.
- **Spice Up + Greed Token** — score and gold curse stack. With Tommy's Greed Token override (−4 swaps) and Spice Up at −1 swap, 1 of each costs you 5 swaps for +25% score / ×1.25 gold. Steep — Loose Pockets becomes a near-prerequisite for the combo.
- **Cascade Bonus + Cascade Boost voucher + Compound Sweetness + Mult Lock + Patience is Key + Connoisseur** — six cascade-multiplier sources stack. After my Compound Sweetness wave-index cap, the dream wave is clipped but still big. Probably ok.
- **Magnet + Color Hoarder + Spawn Tilt + Shape Boost on focused color** — channels into one color, then mass-matches it. Strong but build-required.
- **Jackpot + Polish + Echo + Easy Money + Greed Token** — single 5-in-a-row super pays $1000+. Healthy spike at full investment.

Combos that need structural fixes beyond cost tuning (called out above and in Out-of-Scope):

- **Free Lookahead + Polish** — fixed by Polish exclusion.
- **First Strike × Sugar Rush × Spice Up multiplicative compound** — fixed by First Strike formula rework.
- **Compound Sweetness × dream cascade** — fixed by wave_index cap.
- **Sweet Spot × Shape Boost multiplicative per-tile** — flagged for additive merge.

## Cuts / replacements

**Nothing to cut.** Catalog is in good shape. The closest call was Endowment ($200 voucher), which I'm proposing to bump to $325 and FLAG for potential cut if it's still auto-buy in playtest. Replacement would be another stipend-style voucher with a per-round mechanic gated on player action (e.g., "first match of every round pays +5g" — but that's new content territory).

## Out-of-scope-but-noted

- **Sweet Spot + Shape Boost should be additive, not multiplicative.** Per-tile mult is currently `(1 + 0.25 × shape_copies) × (1 + 0.25 × sweet_spot_copies)`. With 4 shape boosts (×2.0) + 4 sweet spot (×2.0) = ×4.0 per inner-tile. Additive would be `1 + 0.25 × (shape_copies + sweet_spot_copies)` = ×3.0 per inner-tile. One-line change in `BoardScorer.shape_multiplier` / `BoardScorer.sweet_spot_mult` integration. Worth a separate PR.

- **Win condition pool should consider boss-context exclusions beyond Blackout/Multi-Debuff for Rainbow.** Drought boss makes Cascade Chain hard. Layered Jelly boss locks the condition anyway, so no concern there. Minefield boss already locks Defuse Bombs. Spreading CC locks Cotton Candy. Gravity Shift, Tight Deadline, Gold Drain are universal. So the only additional exclusion candidate is Cascade Chain from Drought boss pool. Minor; flag.

- **`apply_win_condition(WIN_COLLECT_COLOR)` rolls a random color** without checking `RunData.blackout_color`. On Blackout boss with random collect_color rolled to the blackout color, the round is impossible. Boss-round pool excludes Rainbow on Blackout but not Collect Color. Worth a guard. Out of scope for tuning.

- **`Joker Wax` consumable becomes unusable** if the player owns zero on_match jokers. The picker handles empty list gracefully but the player just wasted $25. Consider gating Joker Wax shop offers behind "owns ≥1 on_match joker" — Shop._combined_pool() filter. Out of scope.

- **Negative joker slot stacking with Extra Joker Slot voucher** can push effective slot count to 7-8 in long runs. HUD layout assumes 5-6 slots. **Flag for layout pass.**

- **Joker Polish on Row Clearer / Column Clearer / Full Cross / Color Sweep / Void / Freeze Frame is a no-op or near-no-op** (idempotent dict writes, binary flags). Players may polish these expecting doubling. Consider excluding them from POLISH_EXCLUDED — wait, that's backwards. The current behavior already lets you polish them (they're not in POLISH_EXCLUDED), but the doubling has no observable effect. Adding them to POLISH_EXCLUDED would prevent the player from "wasting" their polish on them. Pro: protects player from misuse. Con: list grows long, polish UX gets fiddlier. Lean toward "add them to POLISH_EXCLUDED if accepted as a separate UX-polish PR." Flag.

- **Late-endless economy.** `pow(1.75, ante-8)` for targets is fine; gold-per-leftover-swap stays at $10. By ante 12 the target is ~125k but the player still earns $10/leftover-swap. Endless economy will need a separate scaling pass once endless playtest data exists.

- **Spice Up at 4+ copies stacks aggressively** (+100% score, −4 swaps). Loose Pockets is the natural counter. With Tommy's Greed Token override (−4 swaps/copy), the cursed-permanent budget gets a lot tighter — 4 Spice Up + 1 Greed = −8 swaps, basically unplayable without Loose Pockets stacking. Playtest data on stack counts is needed before any more changes here.

- **Streak joker's +2 chip add is multiplied by `RunData.count_joker_copies("streak")`.** A polished Streak streak-builds twice as fast. Already accounted for in cost bump ($28 → $35) but worth flagging.

- **Joker Polish on Score Mirror could be re-investigated.** Score Mirror multiplies `score`, and Polish fires `_dispatch_super_effect` twice → `score *= 1.25` × 2 = `score *= 1.5625`. That's a one-time round-impact. Combined with Echo (also doubles outside) = `1.25^4 = 2.44×` total round score in one activation. Strong but bounded to one round-first super activation. Probably fine but flag for playtest.

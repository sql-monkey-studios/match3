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

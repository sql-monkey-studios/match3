# Future Ideas & Backlog

Brainstormed features, mechanics, and design ideas. Not prioritized — just a place to capture everything so it isn't lost.

---

## 🚧 In Progress

### Player-chosen win conditions — `feature/win-conditions` (Austin, started 2026-05-06)
Replacing the random per-round win-condition roll with a player choice between rounds. Picking a condition scales THAT condition's difficulty up the next time it's picked; the others stay put. Boss rounds remain random and force their fixed condition. Boss modifier for the ante is revealed at the **start of the ante** (currently rolled at the boss-round entry) so the player can plan shop purchases and condition picks around it.

**Files expected to change:**
- `scripts/RunData.gd` — add `win_condition_picks` dict, `pending_win_condition[_color]`, refactor target derivation into `compute_target_for(type)` / `apply_win_condition(type)`, move `_roll_boss()` to start-of-ante (in `start_new_run()` and the ante-crossing branch of `advance_round()`), save/load + backfill.
- `scripts/Main.gd` — replace `roll_win_condition()` with consumption of `pending_win_condition`; show "Upcoming Boss" banner during normal rounds of the ante.
- `scripts/Shop.gd` — route "Next Round" through new RoundIntro scene for non-boss rounds; boss rounds skip it. Add upcoming-boss preview panel.
- `scenes/RoundIntro.tscn` + `scripts/RoundIntro.gd` — **NEW** choice screen. Four cards (Score / Collect Color / Cotton Candy / Jelly), each showing computed target, pick-count badge, and "next time +X% harder" hint. Upcoming-boss reminder banner.
- `scripts/DebugMenu.gd` — sync force-win-condition path with new `apply_win_condition`; add "Reset pick counts" button.
- `scenes/Main.tscn` / `scenes/Shop.tscn` — minor UI surface for the upcoming-boss banner.

**Save migration:** existing saves backfill `win_condition_picks` to all-zero, default `pending_win_condition` to `WIN_SCORE` for any save loaded into RoundIntro, and roll `current_boss_id` if mid-ante saves don't have one yet.

**Open design questions** (not blocking — defaults assumed):
- Difficulty scaling curve per pick — flat `+25%` vs. quadratic vs. per-condition tuned? (Score already scales exponentially by ante; stacking another exponential could spike fast.)
- Cap repeats per ante? 2 normal rounds means a player could pick the same condition twice — allow it or force variety?
- Reset picks per ante or accumulate run-long? Run-long is more Balatro-feel; ante-reset is gentler.
- Show only boss name in the upcoming-banner, or full modifier description? Description aids planning, name preserves tension.
- For `collect_color`, re-roll the color when chosen vs. let player pick the color? Random keeps variety.

Tommy — feel free to keep working on anything that doesn't touch the files above. If you do need to edit one, ping Austin and we'll rebase.

---

## Win Conditions

### Neutral / Wildcard Candies
Candies that count as any color. Should not spawn naturally — only introduced via a high-cost item or powerup. Very expensive to purchase.

---

## Boss Round Ideas (Balatro Boss Blind Inspired)

### Smaller / Alternate-Shaped Board
Board shrinks (e.g., 6×6) or changes shape (circular grid, triangle, etc.) to reduce room for maneuver.

### Gravity Shift
Gravity direction changes every turn — tiles fall from a different direction each turn. Disrupts planning significantly, works as a gimmick round.

### Wave Mechanic
Tiles do not naturally fall to repopulate after matches. Player must clear enough tiles in a single cascade to trigger a fresh wave. Wave threshold increases each wave.

### Gravity-After-Every-Match
After each non-cascade match, gravity shifts to a random direction. Any player ability that controls gravity takes priority over this effect.

### Spreading Cotton Candy
Every N matches (tunable, ~3), one random non-cotton-candy tile converts into a new cotton candy tile. The board slowly fills with obstacles the longer the player takes. Creates a race-against-the-spread dynamic. Can be a standalone boss round or layered as a modifier on top of a normal cotton candy win condition.

### Multi-Debuff Compound
Multiple modifiers active simultaneously — individually manageable, brutal when compounded.

### Boss Jelly (Multi-Hit Destruction)
Jelly cells require multiple matches **within the same cell** before clearing (e.g., 3 layers). Each time a tile is matched on that cell, one layer is removed. Requires strategic targeting via cascades or repeated swaps.
- Visual layer count indicator (numeric badge or color gradient)
- Potential combo bonus for hitting the same cell consecutively

---

## Power-ups / Match-Spawned Items

### Standard Match Powerups (Candy Crush style, bought in shop, slot-based)
Powerups tied to specific match shapes — must be purchased and slotted. Stronger matches can only equip stronger powerups:
- **4-in-a-row:** Stripe that destroys an entire row
- **5-in-a-row:** Object that removes all tiles of a specific color
- **T-shape:** Bomb that destroys a 3×3 grid area
- Player starts with none; can swap them out in shop for a price

### Supercandy Converter (Unnamed Rare Item)
A one-time-use rare item. When armed, the next candy the player clicks converts into a supercandy that inherits the ability of the player's rightmost supercandy-creating joker. Cannot be purchased or armed if the player owns no supercandy-creating jokers. High purchase cost. Needs shop gate logic to enforce the joker ownership requirement.

### Virus Tile
Turns all tiles adjacent to it into copies of a specified color (or directly clones a nearby tile's type/powerup).

### Grid Expansion
Voluntarily expand the board from 8×8 to 9×9 at the cost of starting turns. Could extend to 10×10 at even greater turn penalty. High risk, high reward.

### Spawn Rate Adjustment
Item or upgrade that increases or decreases the probability of specific candy types spawning on the board.

---

## Scoring System Ideas

### Per-Color Base Values
Each candy color has a base chip/score value. Players can purchase upgrades to increase the base value of specific colors.

---

## Currency Ideas

### Coin-Embedded Tiles (Possible Powerup)
Tiles have a chance to spawn with a coin inside. Collecting that tile gathers the coin. This could be a natural mechanic or locked behind a purchasable powerup. Related powerup ideas:
- Duplicate a tile's coin to adjacent tiles
- Throw coins into random tiles around the grid

---

## Systems to Build Later

### More Match Shapes
Current: 3-in-a-row, 4-in-a-row (T/+), 5-in-a-row, intersection (5-point), 2×2 square.
Explore: L-shapes, zigzags, or other formations.

---

## Balance & Tuning

### Playtest Round
Full playtest pass of all 46 jokers + all items. Barrel Roll feel/price tuning.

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

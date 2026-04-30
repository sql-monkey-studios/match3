# Future Ideas & Backlog

Brainstormed features, mechanics, and design ideas. Not prioritized — just a place to capture everything so it isn't lost.

## Win Conditions

### Neutral / Wildcard Candies
Candies that count as any color. Should not spawn naturally — only introduced via a high-cost item or powerup. Very expensive to purchase.

### Multi-Goal Choice
Player gets 2–3 choices of which goal to pursue each round. As rounds progress, choices decrease. Boss blinds always give exactly 1 option (no choice).

### Obstacles
Tile-blocking pieces on the board (general category, details TBD).

---

## Joker Ideas

### Dual-Match Joker
When the player's single move directly causes two separate matches simultaneously (not via cascade — must be a direct result of the initial swap), trigger something powerful. The natural rarity of this event (two disconnected matches from one swap) justifies a strong reward.

---

## Vouchers (Unlock After Boss Rounds — New Item Appears in Shop Each Time)

### Extra Joker Slot
Adds one additional joker slot to the player's inventory.

### Half-Price Rerolls
All shop re-rolls cost half (round up). Stacks additively with other reroll-cost modifiers if any exist.

### Raised Interest Cap
Increases the interest gold cap from 50g to 100g per round.

---

## Boss Round Ideas (Balatro Boss Blind Inspired)

### Candy Type Blackout
One or more candy types will not spawn during the round, limiting color availability and disrupting builds.

### Smaller / Alternate-Shaped Board
Board shrinks (e.g., 6×6) or changes shape (circular grid, triangle, etc.) to reduce room for maneuver.

### Bomb Tiles
Bomb-colored tiles that behave like normal candies (fall with gravity, colored randomly). Two possible variants:
- Standard: matching adjacent to a bomb OR matching a bomb subtracts score or costs turns (or both)
- Alternate: matching WITH a bomb without moving it gives a bonus instead
Could be two separate bomb types.

### Gravity Shift
Gravity direction changes every turn — tiles fall from a different direction each turn. Disrupts planning significantly, works as a gimmick round.

### Wave Mechanic
Tiles do not naturally fall to repopulate after matches. Player must clear enough tiles in a single cascade to trigger a fresh wave. Wave threshold increases each wave.

### Gold-Per-Move Cost
Every swap costs the player 5 gold in addition to a turn (amount scales with game progression). If the player runs out of gold, they lose the round immediately. Forces resource management under pressure.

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

### Low-Turn Multiplier
A powerup/joker that increases score multiplier (or per-candy score) based on how few turns remain. Encourages efficiency.

### Cascade Multiplier
If the player triggers a large cascade, a small multiplier kicks in mid-cascade. Rewards chaining.

---

## Currency Ideas

### Coin-Embedded Tiles (Possible Powerup)
Tiles have a chance to spawn with a coin inside. Collecting that tile gathers the coin. This could be a natural mechanic or locked behind a purchasable powerup. Related powerup ideas:
- Duplicate a tile's coin to adjacent tiles
- Throw coins into random tiles around the grid

---

## Systems to Build Later

### Ante System + Vouchers
Difficulty/risk modifier system (deferred until joker system is stable).

### Boss Rounds / Special Blind Modifiers
Rounds with custom rules, modifiers, or escalating difficulty (see Boss Round Ideas above).

### More Match Shapes
Current: 3-in-a-row, 4-in-a-row (T/+), 5-in-a-row, intersection (5-point), 2×2 square.
Explore: L-shapes, zigzags, or other formations.

---

## Balance & Tuning

### Playtest Round
Full playtest pass of all 35 jokers + all items. Barrel Roll feel/price tuning.

### Per-Round Scaling
Currently jelly_target and cotton_candy_target are fixed. Could scale by round_number like collect_color does.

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

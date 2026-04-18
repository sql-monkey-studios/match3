# Claude Context — Tommy
**Last updated:** April 18, 2026 (joker system designed, interest added, bug fixes)

This file is for Claude to read at the start of any session to get up to speed on Tommy's context, decisions made, and current project state.

---

## Session Protocol
- At the start of every session: read `CLAUDE_tommy.md`, `CLAUDE_austin.md`, and `CHANGELOG.md`. Summarize for Tommy anything Austin has done since Tommy's last session.
- At the end of every session: append a new `[Tommy] Date` entry to `CHANGELOG.md` summarizing what was done — brief, human-readable, written so Austin can catch up at a glance.

## Who I Am
- Tommy Kneeland (tkneeland@jahnelgroup.com)
- Background: ~2 years in BI reporting (JasperSoft Studio, SQL, SSMS, RBI procedures)
- First game project — no prior game dev or frontend experience
- Using Claude via Cowork (desktop app), Godot 4, VS Code

## Collaborator
- **Austin** — also a Jahnel Group employee with his own Claude Cowork instance
- His context file will be `CLAUDE_austin.md` in this same folder
- We are collaborating via GitHub: https://github.com/tkneeland/match3

---

## The Game: Match3 Roguelike

A match-3 puzzle game with roguelike meta-progression, inspired by:
- **Balatro** — run structure, shop between rounds
- **Candy Crush** — core match-3 gameplay loop

### Core Loop (planned)
1. Play a match-3 round with a goal (score X points, clear Y tiles)
2. Complete round → earn gold
3. Visit shop → buy items that modify gameplay
4. Repeat with increasing difficulty

---

## Tech Stack
- **Engine:** Godot 4.6.2 (auto-updates to latest stable)
- **Viewport:** 1280×800 landscape — board (576×576) centered at (352, 112), left/right panels (~352px each) reserved for HUD growth. Chosen for desktop feel and sideways-mobile compatibility.
- **Language:** GDScript
- **Editor:** VS Code (with godot-tools extension) for scripts; Godot editor for scenes
- **Source Control:** GitHub — https://github.com/tkneeland/match3
- **Git GUI:** GitHub Desktop
- **OS:** macOS (on a Jahnel Group work laptop — DisplayLink used for external monitors, causes issues with Godot project creation dialog; workaround is to create projects on built-in display)

---

## Project Structure
```
match3/
├── scenes/           # .tscn scene files
├── scripts/          # .gd GDScript files
├── project.godot     # Godot project config
├── .gitignore        # Godot-specific ignores
├── README.md         # Project overview
├── CLAUDE_tommy.md   # This file
└── CLAUDE_austin.md  # Austin's context (once added)
```

---

## Setup Completed
- [x] Godot 4 installed and tutorial ("Your First 2D Game") completed
- [x] `match3` Godot project created
- [x] GitHub repo initialized and pushed: https://github.com/tkneeland/match3
- [x] GitHub Desktop installed and repo connected
- [x] VS Code installed with godot-tools extension
- [x] VS Code set as external editor in Godot Editor Settings
- [x] `.gitignore` created (Godot-specific)
- [x] `README.md` created

## In Progress
- [ ] Joker system — full design spec complete, ready for Opus implementation (3-phase prompt written)

## Completed
- [x] Round structure — target score (500), moves counter (20), win/lose state, board lock
- [x] Gold payout — 10 gold per leftover move on a win
- [x] Interest system — +10g per 50g banked before payout, capped at 50g, shown in win popup
- [x] RunData singleton — persistent gold, items, round number, target score
- [x] Shop scene — 3 random items, 5g reroll, start-next-round button
- [x] Item pool (launch set) — Extra Turns, Cascade Bonus, Score Burst, 6 Shape Multipliers
- [x] Round progression — target +200 each round, starting moves fixed at 20
- [x] Permanent modifiers applied in Board during scoring (cascade + shape multipliers)
- [x] Consumable Score Burst button wired into HUD
- [x] Colorblind-friendly tile shapes — circle, square, triangle, diamond, cross, hexagon with distinct colors
- [x] Deadlock detection — auto-shuffles board if no valid moves exist, flashes hint
- [x] Landscape layout — 1280×800 viewport, board centered, left/right HUD panels
- [x] Win popup timing fix — waits for full cascade resolution before showing overlay
- [x] Shape icons in HUD and shop via BBCode unicode symbols
- [x] Shop crash bug fixed (RichTextLabel type mismatch)

## Planned (not started)
- [ ] Joker system implementation (Opus, 3-phase — spec complete in this file)
- [ ] Ante system + vouchers (do not build until joker system is stable)
- [ ] Boss rounds / special blind modifiers
- [ ] Goal variety (currently only "reach target score")
- [ ] UI polish (card hover, sold-out visual state, shop backgrounds)
- [ ] Coin tiles + in-round currency spawning
- [ ] Art overhaul (swap _draw() shapes for Sprite2D textures)
- [ ] Sound

---

## Game Design Ideas (brainstorm — April 17, 2026)

*Full details sourced from joint Tommy + Austin brain dump.*

### Currency / Economy
- Coins have a chance to spawn inside blocks; matching those blocks collects the coins
- Bonus gold awarded at end of each level based on unused moves remaining
- Upgrades can increase coin spawn probability
- Powerup (buyable from shop): throw coins into random blocks on the grid
- Powerup (buyable): duplicate adjacent blocks or scatter coins into them

### Match-Type Powerups (earned by making specific match shapes)
- Player starts with no slots; buys powerup slots from the shop
- Each powerup is tied to a specific match shape — can't put a 5-in-a-row powerup on a 4-in-a-row slot
- Match shapes and suggested power tier:
  - **4-in-a-row** — moderate power (stripe that clears a whole row, à la Candy Crush)
  - **5-in-a-row** — strongest (removes all tiles of a given color on the board)
  - **T-shape** — bomb that destroys a 3×3 area
  - **Square (2×2)** — TBD / open design space
- Can swap powerups out at the shop for a price

### Shop / One-Time-Use Items
- Consumable items purchased between rounds (single-use)
- Permanent modifier items that persist through the run and can stack (inspired by Balatro jokers) — e.g., multipliers for specific colors or match types
- Boss levels introduce debuffs that counter specific builds (e.g., disable a color, disable first powerup match)

### Other Powerup Ideas
- **Virus tile** — converts adjacent tiles to a chosen color; bonus behavior if it touches another powerup tile
- **Grid expansion** — expand from 8×8 → 9×9 (or 10×10), but lose starting moves as a trade-off. Risk vs. reward.
- **Spawn rate tuning** — increase or decrease probability of specific candy types appearing

### Level Completion Criteria (can stack multiple per level)
- **Cotton candy blocks** — impassable obstacles; must match adjacent to them to destroy
- **Jelly tiles** — passable/transparent; must make a match *inside* one to clear it
- **Match X of a given color** — potentially unforgiving; could be softened with neutral "wildcard" tiles (rare, expensive powerup, don't spawn naturally)
- **Reach a target score** — needs a scoring system first (see below)
- **Player gets 2–3 goal options per level** — fewer choices as difficulty increases; boss levels are always forced to 1 specific goal

### Scoring System
- Each candy color has a base point value; upgrades can increase individual color values
- Multiplier idea: higher mult with fewer moves remaining (rewards efficiency)
- Cascade multiplier: consecutive cascades in one turn escalate your multiplier (each cascade depth adds to mult, resets on next swap)
- Full Balatro-style mult may not be needed if the objective isn't always score-based

### Joker System (to be built with Opus — Tommy proceeding without Austin, Austin will review and suggest additions after)


The joker system is the centerpiece of the roguelike meta layer. It maps directly to Balatro:

| Balatro | This game |
|---|---|
| Jokers (limited slots, diverse effects) | Jokers (limited slots, diverse effects) |
| Consumable cards | Score Burst + future one-use items |
| Hand upgrades (upgrading poker hand scores) | Shape Boosts + Cascade Bonus |

**Joker slots**
- Player has **5 joker slots** total
- Any joker can fill any slot — slots are not typed or restricted
- Selling a joker frees up its slot

**What jokers can do**
Jokers are NOT limited to powerup effects. They can do anything. Some examples:
- Trigger a special effect when a specific match shape is made (the powerup category)
- Passive economy effects — e.g. "a % of newly spawned tiles are Shiny; matching a Shiny tile earns a small amount of gold"
- Passive score effects — e.g. multipliers, score on specific conditions
- Board manipulation effects
- The diversity of joker effects is what makes slot decisions interesting and runs feel different

This variety is intentional — if every joker is just a shape trigger, the meta gets solved quickly. Non-powerup jokers keep the slot economy meaningful.

**Joker ideas (non-powerup)**
- **Free Swap** — allows swaps that don't create a match (normally reverted). The player "arms" the free swap via a dedicated HUD button before making their move; the button is only visible when the joker is owned. Armed matchless swaps cost 2 moves instead of 1. Expensive joker — rewards careful board reading and setup play.
- **Shiny Candy** — a proportion of newly spawned tiles appear as "shiny" variants. Suggested spawn rate: **~10–15%** (tune after playtesting — too low and they feel invisible, too high and they feel normal rather than lucky). Matching a shiny tile earns **+5 gold**. Shiny tiles look identical to their type but have a visual sparkle/glint indicator. Gold value and spawn rate are both good tuning knobs.

**"On every match" joker effects (locked in)**

These trigger on every successful match. Effects are intentionally small — value comes from compounding over a full round, not from any single activation.

- **Penny** — every match earns +1 gold. Reliable passive income; ~20g+ per round minimum.
- **Lucky Refund** — each match has a **10% chance** to refund the move it cost. Common, cheaper joker.
- **High Roller** — each match has a **20% chance** to refund the move it cost. Rare, significantly more expensive than Lucky Refund. Same mechanic, higher upside — a meaningful upgrade path for move-economy builds.
- **Oversize** — every tile matched beyond the base 3 adds +15 base chips. A 4-match gives +15, a 5-match gives +30, etc. Rewards seeking longer matches; does nothing on plain 3s.
- **Streak** — each consecutive match without a failed swap adds +2 base chips, stacking up to +10 max. Resets if a swap doesn't produce a match. Small reward for clean, efficient play.
- **Magnet** — after every match, one random tile on the board converts to the most common color currently present. Nudges the board toward your dominant color; synergizes with shape boost builds.
- **Trickle** — every 10 matches restores +1 move. Quiet background bonus (~+2 moves per standard round).

**Joker shop behavior**
- Jokers are purchased from the shop like other items
- Jokers can be sold back for **50% of purchase price, rounded down** (e.g. a 25g joker sells for 12g)
- Selling is a meaningful sacrifice, not a free swap
- Shop uses a **weight system** for random selection — cheaper/weaker jokers appear more frequently, expensive/powerful ones are rarer. Weight should be inversely proportional to cost.

**Joker prices (all prices include a sell value of 50% rounded down)**

*On every match (most common):*
- Penny — 20g
- Lucky Refund (10%) — 28g
- Streak — 28g
- Oversize — 38g
- Trickle — 38g
- Magnet — 45g
- High Roller (20%) — 70g (rare)

*4-in-a-row:*
- Scatter — 50g
- Row Clearer — 55g
- Column Clearer — 55g
- Score Spike — 65g
- Move Refund — 70g
- Gold Vein (+50g) — 80g

*Intersection (T/L/cross) — minimum 100g:*
- Transmute — 100g
- Area Bomb — 100g
- Gravity Flip — 105g
- Color Sweep — 110g
- Gilded (0.25 × gold → base chips) — 110g
- Free Lookahead — 115g
- Multiplier Surge — 120g

*5-in-a-row — minimum 100g:*
- Move Surge — 100g
- Jackpot — 110g
- Full Cross — 115g
- Score Nuke — 115g
- Demolisher — 125g
- Color Bomb — 135g
- Multiplier Lock — 160g (rare)

*Square — minimum 100g:*
- Void — 100g
- Freeze Frame — 105g
- Gold Cube — 110g
- Score Mirror — 115g
- Interest Spike — 120g
- Combo Seed — 135g

*Non-powerup:*
- Shiny Candy — 50g
- Free Swap — 100g

---

### Match-Shape Powerup Effects (one category of joker)

When the player owns a joker that assigns an effect to a match shape, making that shape on the board **spawns a special powerup tile** instead of the matched tiles just disappearing. That tile:
- Inherits the **tile type (color + shape)** of the tiles that formed the match
- Sits on the board like a normal tile and is subject to gravity/refill
- **Activates** when the player includes it in any 3+ match
- On activation: triggers its assigned effect, then clears normally

**Match shapes and effect tiers**
Harder shapes have more powerful (and more expensive) effect options available:
- **4-in-a-row** — moderate effects (locked in, see below)
- **Intersection (T/L/cross)** — strong effects (locked in, see below). Any horizontal and vertical match that share at least one tile counts — L-shapes, T-shapes, and full + crosses all fall under this category. No distinction between them in detection or naming; the joker category is just called "Intersection."
- **5-in-a-row** — strongest effects (locked in, see below)
- **Square (2×2)** — TBD. Special rule: a 2×2 cluster of same-colored tiles does NOT register as a match at all unless the player owns at least one Square joker. Without a square joker those tiles are invisible to the match system entirely — they don't score, don't spawn a super candy, nothing. Owning a square joker is what makes the pattern exist in the game for that player. This is intentional: it creates a powerful motivation to buy square jokers and rewards players who invest in them by unlocking a whole new way to read the board.

Note: there is no "3-in-a-row" shape tier. Jokers that fire on every match are simply labeled "on every match" — cleaner and more honest to the player, since a 4-in-a-row also contains a 3-in-a-row and the naming would get confusing. "On every match" jokers are their own category with modest, always-on effects.

---

**4-in-a-row joker effects (locked in)**

Making a 4-in-a-row spawns a super candy tile on the board. When the player matches the super candy in any 3+ match, it activates. If the player owns multiple 4-in-a-row jokers, the super candy triggers all of their effects simultaneously.

- **Row Clearer** — on activation, destroys every tile in the same row as the super candy. If the player also owns Column Clearer, the super candy does both at once (full cross clear).
- **Column Clearer** — on activation, destroys every tile in the same column as the super candy. Stacks with Row Clearer as above.
- **Scatter** — on activation, destroys 3 additional random tiles on the board simultaneously with the match. Each destroyed tile awards points as if it were matched normally (recycle the existing match-scoring code). Start at 3 tiles — a stronger scatter joker can be added later at a higher tier.
- **Gold Vein** — on activation, grants +50 gold immediately. A supercharged version of the Shiny Candy passive — big, reliable econ injection.
- **Score Spike** — on activation, adds **+75 base chips** before multipliers are applied (like Balatro's chips-before-mult). This means Score Spike scales with cascade and shape boost builds — a Score Spike during a 2× cascade effectively becomes +150. Deceptively strong in stacked runs; price accordingly.
- **Move Refund** — on activation, restores 1 move. Subtle but extremely valuable late in a tight round.

Multiple jokers can be assigned to the same shape — the spawned tile triggers all of them on activation.

---

**Square (2×2) joker effects (locked in)**

Remember: square matches don't exist at all without at least one Square joker owned. Effects are intentionally meta/run-warping rather than board-clearing, since other tiers own that space.

- **Gold Cube** — grants gold equal to current round number × 10. Worth little early, significant late run.
- **Interest Spike** — immediately pays out this round's interest mid-round, then pays it again normally at round end. Double-dips your bank.
- **Score Mirror** — multiplies current accumulated score by ×1.25 at moment of activation.
- **Combo Seed** — activation counts as 3 cascade depths instantly, spiking your cascade multiplier before the rest of the chain resolves.
- **Freeze Frame** — pauses gravity for one full turn after activation; tiles don't fall after the next swap, letting you plan a match on a static board.
- **Void** — removes all tiles of the least common color currently on the board, cleaning up clutter and increasing density of remaining colors.

---

**Intersection (T/L/cross) joker effects (locked in)**

- **Area Bomb** — destroys all tiles in a 3×3 area centered on the super candy
- **Color Sweep** — destroys all tiles matching the super candy's color within a 5×5 area (not whole board — that's Color Bomb, reserved for 5-in-a-row)
- **Gravity Flip** — after activation, gravity shifts 90° for one full cascade; tiles fall sideways, opening up matches that didn't exist before
- **Transmute** — converts all tiles of one randomly chosen color into another random color before the cascade resolves; high variance, can be amazing or merely good
- **Free Lookahead** — your next swap after activation costs 0 moves
- **Multiplier Surge** — the cascade that includes activation is treated as one depth deeper than it actually is (e.g. depth-1 scores as depth-2); rewards players who set up chains intentionally
- **Gilded** — on activation, adds (0.25 × current gold) to base chips before multipliers apply. Bridges economy builds and score builds — weak early, strong late when gold is banked up.

---

**5-in-a-row joker effects (locked in)**

- **Color Bomb** — destroys every tile on the board matching the super candy's color (whole board, vs Color Sweep's 5×5 area)
- **Full Cross** — clears the entire row AND entire column simultaneously; a guaranteed + wipe across the whole board
- **Demolisher** — destroys all tiles within a 5×5 area centered on the super candy
- **Jackpot** — grants gold equal to the number of tiles on the board currently matching the super candy's color; high variance, rewards color-stacking builds
- **Move Surge** — restores 3 moves on activation
- **Score Nuke** — adds **+200 base chips** before multipliers apply (the 5-in-a-row version of Score Spike, scaled up significantly)
- **Multiplier Lock** — freezes your current cascade multiplier at its present value for the rest of the round; build-defining if you've stacked cascade bonuses first

**Visual distinction (placeholder → final)**
- For the prototype: draw a glowing ring/border on top of the tile's shape to indicate it's a powerup tile
- Multiple jokers on the same shape type is a known hard visual design problem — defer to the art overhaul pass
- The art overhaul will solve this properly; don't over-engineer the placeholder

**Joker UI implementation spec**

*In-game HUD (right panel):*
- Display 5 joker slots as small cards in the right panel, below gold and existing items
- Empty slots show as greyed-out placeholders so the player always knows how many slots remain
- Hovering a filled joker slot shows the floating tooltip (effect description + sell price)
- A sell button appears on hover beneath the tooltip — clicking it sells the joker for 50% rounded down and frees the slot
- Joker slots are distinct from the existing permanent items display (shape boosts, cascade bonus) — those stay as-is in their own section

*Shop:*
- Jokers appear in the same 3-card random pool as regular items (no separate section)
- Shop card badge reads "Joker" instead of "Permanent" / "Consumable" / "One-time"
- Same buy button behavior as regular items
- Shop uses a weight system for random selection — weight is inversely proportional to cost so cheaper jokers appear more often

*Selling:*
- Selling happens from the in-game HUD on hover, NOT from the shop (mirrors Balatro)
- Sell price = 50% of purchase price, rounded down
- Selling mid-round is allowed — effect stops immediately

**Super candy tooltip**
- When the mouse hovers over a super candy tile, show a floating tooltip describing what it does (e.g. "Area Bomb — destroys all tiles in a 3×3 area")
- Use a **floating tooltip** (Panel + Label anchored near the tile), NOT a side HUD label — keeps the player's eyes on the board where their attention already is
- Position the tooltip adjacent to the hovered tile; clamp to screen bounds so it never clips off-edge
- Implement this when building the super candy / joker system — Opus should include it as part of that work, not as an afterthought
- If multiple jokers are stacked on the same shape, list all effects in the tooltip (one line each)

---

### Shop Item Ideas
- **Cascade Bonus** — each consecutive cascade in a single turn increases your score multiplier (e.g., cascade 1 = 1×, cascade 2 = 1.5×, cascade 3 = 2×, etc.). Resets on your next swap. Makes setting up chain reactions feel extremely rewarding and gives players something to plan around.
- **Extra Turns** — buy +5 moves for the next round only (does not carry forward). Costs 65g — intentionally priced above the value of 5 leftover moves (50g) so it's never a no-brainer.
- More shop items TBD as systems are built out

### Ante System & Vouchers (future — do not implement until ante system exists)

Balatro has a voucher system: one powerful permanent upgrade available per ante (not per round). This game will eventually mirror that structure.

**Planned mapping:**
- **Cascade Bonus** will become a voucher-style item — available once per ante, not a repeatable shop buy. Currently it lives in the regular shop item pool as a stopgap; when the ante system is built, pull it out of Items.catalog() and give it its own voucher slot.
- The **ante system** will bundle multiple rounds together under a single ante (like Balatro's Small/Big/Boss blind structure). Beating all rounds in an ante → voucher offer → next ante.
- **Boss rounds** belong to this system — each ante ends with a boss blind that applies a debuff modifier (see Boss Levels below).
- Shape Boosts and other permanent modifiers stay as regular shop items. Cascade Bonus is the one that clearly fits the "one big upgrade per ante" feel.
- A second voucher idea: **raise the interest cap**. Currently interest is capped at 50g/round. A voucher could raise that cap (e.g. to 100g or remove it entirely), rewarding players who hoard gold. Fits the voucher tier well since it's a build-defining economy decision.

**What to do when building the ante system:**
1. Move Cascade Bonus out of `Items.catalog()` into a separate voucher catalog.
2. Add ante tracking to RunData (ante number, rounds-within-ante counter).
3. Boss round triggers at the end of each ante.
4. Voucher offer screen shown after the boss round is cleared.

---

### Boss Levels (inspired by Balatro boss blinds)
- **Color blackout** — one or more candy colors don't spawn this round
- **Smaller or oddly-shaped board** — circular, triangular, or just reduced grid size
- **Compounded criteria** — multiple win conditions stacked to be mutually demanding
- **Bomb tiles** — colored like normal candies, subject to gravity; matching adjacent to or with a bomb subtracts from your score (or costs extra moves, or both). Possible alternate mode: if you *match the bomb itself without moving it*, it gives bonus points instead.
- **Gravity shift** — gravity direction rotates every turn (tiles fall left, right, up, down unpredictably)
- **Wave-spawn** — tiles don't fall naturally; you must clear a threshold of tiles in one turn to trigger a new "wave" of tiles. Threshold increases each wave.

### Visual / Art Direction
- Make tiles colorblind-friendly: distinct colors *and* distinct shapes (not just color alone)
- Consider moving away from candy aesthetics entirely to differentiate from Candy Crush — current colored cubes are placeholder; theme TBD
- **Art overhaul is a planned later step** — get the game fully functional first. When the time comes, swap `Tile.gd`'s `_draw()` for `Sprite2D` textures, and replace unicode symbols in HUD/shop with `[img]` BBCode tags. The type integer system (0–5) means nothing else needs to change.

### Audio
- Tommy composes music (jazz style discussed as one option)
- Adaptive music that builds/escalates during cascades or high-scoring streaks
- **Cascade sound escalation** — each cascade depth level adds an audio layer or raises pitch on SFX, making big chains feel rewarding before full music tracks are written. Cheap to implement, high perceived polish.
- Audio is lower priority — plan to tackle it near the end of development

---

## Shop Architecture (decided April 17, 2026 — implement with Opus)

### Run State Singleton
- A GDScript autoload called `RunData.gd` will hold all persistent run state: gold, owned items, current round number, target score for next round
- Every scene reads from and writes to it; it persists until the run ends or the player restarts
- This is the foundation everything else plugs into — get it right before building the shop scene

### Shop Flow
- Separate scene (not an overlay) — visited between rounds after the gold payout
- Flow: play round → win → gold payout → "Enter Shop" button → Shop scene → "Start Next Round" → back to game, harder
- Shop presents 3 randomly selected items from the item pool each visit
- Reroll option available for 5 gold (rerolls all 3 items)

### Round Progression
- Target score increases by +200 each round (round 1 = 500, round 2 = 700, round 3 = 900, etc.)
- Starting moves stays fixed at 20
- Round number tracked in RunData singleton

### Launch Item Pool (start small, expand later)
- **Extra Turns** — buy +5 moves for the next round only (does not carry forward). 65g. Instant effect.
- **Cascade Bonus** — each consecutive cascade in a turn multiplies score (1×, 1.5×, 2×...). Permanent modifier.
- **Shape multipliers** — e.g. "Circle tiles worth 2×", "Triangle tiles worth 2×" etc. — named by shape, one per tile type. Permanent modifiers.
- **Score Burst** — consumable used during a round that instantly adds +100 to your score. Simple to implement, no match system interaction needed. Good representative consumable to have in the pool from day one.
- More items added as systems mature

### Item Structure
- Two categories: **consumables** (one-time use during a round) and **permanent modifiers** (persist whole run, stack)
- Items should be defined as GDScript resources or objects so new ones can be added without touching core logic
- Permanent modifiers need to be checked/applied in Board.gd during scoring — design with that hook in mind

---

### Additional Ideas (Claude suggestions — April 17, 2026)
- **Stacking powerup interactions** — joker-style items that cross-reference the match-shape powerup system (e.g., "your 4-in-a-row powerup also applies a color multiplier"). This is the core of Balatro-style build diversity and should be accounted for early in how powerup/item data structures are architected, even if implementation comes later.
- **Timer boss variant** — moves tick down passively (like a timer expressed as moves lost per second), making gravity-shift and other chaotic boss modifiers even more punishing. Could be a late-game boss blind modifier.

---

## Decisions & Notes
- Chose **GitHub** for source control (free private repos, good tooling, two-person workflow)
- Branching strategy: each person works on their own branch, merges to `main` via pull requests — no direct pushes to `main`
- **Model guidance:** Sonnet 4.6 is fine for most tasks (coding, file work, Q&A). Reach for Opus when deep multi-file reasoning or complex architecture design is needed. Haiku for quick/simple tasks.
- **Model warnings:** Claude should proactively flag if the current model seems mismatched for the task — e.g., warn Tommy to switch to Opus for large architectural work if on Sonnet, or suggest Sonnet is sufficient if on Opus for a simple edit.
- GitHub PAT auth is set up via macOS Keychain (osxkeychain credential helper)
- DisplayLink external monitors cause a blank project creation dialog in Godot — create projects on built-in display, then drag editor to external monitor

---

## Session Log — April 17, 2026 — Core Match-3 Prototype Built

Claude (Opus 4.7 in Cowork) built the match-3 core from scratch in this session. The game is playable end-to-end: click tiles to swap, matches score and cascade, gravity and refill work. No round structure or shop yet — just the core grid loop as planned.

### Files Created

**`project.godot`**
- Viewport 720×800, GL Compatibility renderer (works on older GPUs)
- Default clear color `Color(0.12, 0.13, 0.18, 1)` — the dark navy background
- Main scene set to `res://scenes/Main.tscn`
- Note: Godot auto-bumped `config/features` from 4.2 → 4.6 on first open, and auto-added an `[animation]` section with `compatibility/default_parent_skeleton_in_mesh_instance_3d=true` — harmless, 3D-only, left alone

**`icon.svg`**
- Custom 3×3 colored-tile grid as the project icon (on-theme for match-3)

**`scenes/Tile.tscn`**
- Root: `Node2D` with `Tile.gd` attached
- Child: `ColorRect` offset (-32,-32) to (32,32) — a 64×64 rect centered on the node's origin
- Centered pivot so scale highlights look clean

**`scenes/Board.tscn`**
- Minimal: `Node2D` with `Board.gd` attached, no children (tiles are instantiated at runtime)

**`scenes/Main.tscn`**
- Root: `Node2D` with `Main.gd` attached
- `Board` instance at position `(72, 132)` — centers the 576×576 grid horizontally with margin above for the score UI
- `UI` (`CanvasLayer`) containing:
  - `ScoreLabel` top-left, font size 40, `mouse_filter = 2` (IGNORE) so it can't swallow clicks
  - `HintLabel` bottom, explains the click-to-swap rule, also `mouse_filter = 2`

**`scripts/Tile.gd`** (`class_name Tile`)
- 6 hardcoded colors in a `COLORS` array (red, blue, green, yellow, purple, orange)
- `type: int` identifies which color this tile is
- `set_type(t)` sets type and applies color to `$ColorRect`; safe to call before or after `_ready` via `is_node_ready()` guard

**`scripts/Board.gd`** (`class_name Board`)
- Constants: `GRID_WIDTH=8`, `GRID_HEIGHT=8`, `TILE_SIZE=72`, `NUM_TYPES=6`
- `grid: Array` — 2D nested array; `grid[x][y]` is a Tile node or `null`
- `_init_grid()` fills the grid with random tiles, using `_random_type_avoid_match()` to prevent any starting 3-in-a-row
- `_input()` handles mouse clicks globally, uses `get_local_mouse_position()` for reliable coordinate conversion (see "Debugging Notes" below)
- `_handle_click()` manages the selected/second-click state machine, validates adjacency (Manhattan distance = 1), rejects non-adjacent second clicks by re-selecting instead
- `_try_swap()` swaps tiles, checks for matches, reverts if none, or runs the cascade if there are
- `_find_all_matches()` scans rows and columns for runs of 3+ same-type tiles, returns deduplicated `Vector2i` cells
- `_resolve_cascade()` loops: match → pop → gravity → refill → repeat until stable; awards 10 points per matched tile each pass
- `_apply_gravity()` uses a two-pointer pack-from-bottom approach per column
- `_refill()` spawns new tiles at `y = -1` (above the board) and tweens them down to their target cells
- All animations use `Tween` with `await tween.finished`; empty tweens are `.kill()`'d to avoid awaiting nothing
- `busy: bool` flag blocks input during animations and cascade resolution
- Emits `score_changed(new_score: int)` after each match resolution

**`scripts/Main.gd`**
- Connects `Board.score_changed` to update the `ScoreLabel` text

### Design Decisions

- **Flat ColorRects instead of sprites** — zero art dependencies, fast to iterate. Easy to swap in real sprites later.
- **Input handled at Board level, not per-tile** — avoids per-tile `Area2D` + collision shape, simpler to reason about.
- **Cells indexed `grid[x][y]` with centered-pivot tiles** — cleaner scale animations and clearer click math.
- **`class_name` on Tile and Board** — registers them globally so Main.gd can use typed `Board` references.
- **No matches at startup** — `_random_type_avoid_match()` checks the two cells left and two above when placing each tile. Prevents "free" initial points and guarantees the starting board needs a real swap to score.
- **Cascade system is just a while-loop over match-resolve** — simple and correct. Scores 10 × matched-tile-count per cascade pass.
- **Invalid swaps auto-revert** — if the swap didn't produce a match, the tiles swap back. No wasted move.

### What's Working
- Grid generation with no initial matches
- Click-to-swap with adjacency validation
- Horizontal and vertical match detection (3, 4, 5+ runs all handled)
- Match pop animation (scale-to-zero + free)
- Gravity (tiles pack to the bottom of their column)
- Refill (new tiles drop from above)
- Cascade / chain scoring
- Score UI updating via signal

### Incomplete / Rough / Not Started
- **No round structure** — game runs indefinitely, no goals, no round end
- **No currency or economy** — score is the only counter
- **No shop, no items, no modifiers** — the whole Balatro-style meta-layer is still planned
- **No game-over or win state**
- **No shuffle-on-no-possible-moves detection** — theoretically the board could deadlock (rare in practice with 6 colors)
- **No visual polish** — no rounded corners, borders, particle effects, or match-flash animations
- **No sound**

### Claude / Cowork Notes
- **Claude cannot run git commands** — Claude's sandbox doesn't have permissions to write to `.git/` in the mounted workspace folder. Failed git attempts leave behind lock files (`index.lock`, `HEAD.lock`, `objects/maintenance.lock`) that block GitHub Desktop and terminal. Always handle commits and pushes yourself via GitHub Desktop or terminal. If lock files appear, find and remove them with: `find /Users/tkneeland/desktop/godotprojects/match3/.git -name "*.lock"` then `rm` each one.

### Known Issues / Debugging Notes
- **Mouse click bug (fixed this session):** Initial implementation used `_unhandled_input` + `to_local(event.global_position)`. Clicks did not register — likely because the debug window was rendered much larger than the 720×800 viewport (possibly Retina/DPI scaling making canvas transforms non-identity). **Fix:** switched to `_input` and `get_local_mouse_position()`, which handles the full canvas transform chain correctly.
- **Debug print still in `Board.gd`:** `_input()` still contains `print("[Board] click local=...")`. Harmless, but clutters the Output panel. Should be removed — Tommy can ask Claude to strip it, or just delete the one line manually.
- **Labels set to `mouse_filter = 2` (IGNORE)** so they can never swallow mouse events, even if resized/repositioned to overlap the board.

### Immediate Next Candidates (in suggested order)
1. **Round structure** — add a "target score" and a "moves remaining" counter. When moves hit 0, show round result (win/lose) and either advance or end the run.
2. **Gold currency** — earn gold per round based on leftover moves or excess score.
3. **Shop scene** — between rounds, present 3 items to buy with gold. Start with simple modifiers (e.g., "matches of 4+ score double", "red tiles are worth 2×").
4. **Item inventory** — a way to store and apply purchased modifiers during match-3 play.

Once round structure is in, the game starts to feel like a roguelike and content design becomes the main work.

---

## Session Log — April 17, 2026 (later) — Shop System + Run Progression

Claude (Opus 4.7 in Cowork) built the full shop system foundation in this session — the most architecturally significant chunk yet. The game now has a proper roguelike meta-loop: play a round → earn gold → shop → play a harder round. All four launch items are wired and actually change gameplay.

### Files Created

**`scripts/RunData.gd`** — autoload singleton
- Registered in `project.godot` under `[autoload]` as `RunData="*res://scripts/RunData.gd"`.
- Holds: `gold`, `round_number` (1-based), `permanent_items: Array`, `consumables: Array`, `pending_bonus_moves`.
- Methods: `start_new_run()`, `advance_round()`, `get_target_score()` (= 500 + (round-1)×200), `get_starting_moves()` (= 20 + pending), `consume_pending_bonus_moves()`, `add_gold()`, `spend_gold()`, `count_permanent()`, `count_consumable()`, `consume()`, `apply_purchase(item)`, `owned_permanents_summary()`.
- `apply_purchase` dispatches on the item's `category` — `"instant"` fires effect immediately (Extra Turns), `"consumable"` appends to consumables, `"permanent"` appends to permanent_items (stacks).

**`scripts/Items.gd`** — static item catalog (RefCounted, `class_name Items`)
- Pure data; all items defined as Dictionaries in `Items.catalog()`.
- Launch items:
  - `extra_turns` (40g, instant) — +5 starting moves next round
  - `cascade_bonus` (30g, permanent, stacks) — cascade depth multiplier
  - `score_burst` (15g, consumable) — +100 score in-round
  - `mult_circle`, `mult_square`, `mult_triangle`, `mult_diamond`, `mult_cross`, `mult_hexagon` (25g each, permanent, stacks) — +1× per copy for matches of that shape
- Helpers: `by_id(id)`, `random_selection(n)` (shuffles + picks unique), `shape_multiplier_id_for_type(tile_type)`.
- Add new items by appending to the `catalog()` list — no other code needs to change unless the effect is new.

**`scenes/Shop.tscn`** + **`scripts/Shop.gd`**
- Root: `Control` full-rect, dark-navy `Background` ColorRect.
- Header: `Title`, `Subtitle` ("Round N complete. Prepare for Round N+1."), `GoldLabel` top-right, `ItemsLabel` top-left (shows owned permanents + consumable counts).
- Three identical `Card1/2/3` Panels (280×420), each with NameLabel / TypeLabel / DescLabel / CostLabel / BuyButton.
- Footer: `RerollButton` (5g, all 3 slots replaced), `StatusLabel` (transient feedback like "Purchased: X" or "Not enough gold"), `NextRoundButton` ("Start Round N+1").
- `current_offers: Array` of item dicts — sold slots are set to `{}` so indices stay stable. Buy button disables when gold < cost or slot is sold.
- Buy callbacks use `.bind(i)` rather than lambdas to dodge GDScript 4 loop-capture gotchas.
- On "Start Next Round" → `RunData.advance_round()` → `change_scene_to_file("res://scenes/Main.tscn")`.

### Files Modified

**`scripts/Board.gd`**
- Added `BASE_SCORE_PER_TILE = 10` constant.
- Added `add_score(amount)` public method for Score Burst (emits `score_changed`).
- Rewrote `_resolve_cascade()` to track 0-based `cascade_depth` per swap.
- New `_score_matches(matches, cascade_depth)` applies shape multipliers per-tile and the cascade multiplier per-wave.
- New `_shape_multiplier(tile_type)` reads `RunData.count_permanent()` on the matching shape-boost id; returns `1 + count` (0 copies = 1×, 1 copy = 2×, etc.).
- New `_cascade_multiplier(cascade_depth)` → `1 + 0.5 × stacks × depth` for depth ≥ 1 (depth 0 never bonused — non-chaining swaps aren't penalized).

**`scripts/Main.gd`** — rewritten
- Pulls `target_score` and `starting_moves` from `RunData` at `_ready()`, then calls `RunData.consume_pending_bonus_moves()` so Extra Turns only applies once.
- Gold on win → `RunData.add_gold(leftover × 10)` instead of a local `gold` var.
- On round end the single `PrimaryButton` in the overlay switches text: **win → "Enter Shop"** (loads `Shop.tscn`), **loss → "Start New Run"** (resets RunData, reloads Main).
- `_refresh_items_label()` shows owned permanent items via `RunData.owned_permanents_summary()`.
- `ScoreBurstButton` visible only when player owns ≥1 Score Burst and the round is live.

**`scenes/Main.tscn`**
- Added `RoundLabel` (left panel top), `ItemsLabel` (right panel, auto-wrap), `ScoreBurstButton` (right panel bottom, hidden by default).
- Renamed `RestartButton` → `PrimaryButton` (repurposable text).
- Layout adjusted: Round (y=24), Score (y=68), Moves (y=116) on left; Gold (y=24), Items (y=72-520), Score Burst (y=620-680) on right.

**`project.godot`**
- Added `[autoload]` section with `RunData="*res://scripts/RunData.gd"`.

### How the Pieces Fit

```
App launch → Main.tscn (round 1, RunData defaults)
    ↓ player plays
    ↓ Board emits score_changed during cascades
    ↓ Main detects score >= target → _end_round(true)
    ↓ RunData.add_gold(leftover×10)
    ↓ "Enter Shop" pressed → change_scene_to_file(Shop.tscn)
Shop.tscn (3 random items from Items.catalog())
    ↓ Buy → RunData.apply_purchase(item) + RunData.spend_gold(cost)
    ↓ Reroll (5g) → Items.random_selection(3)
    ↓ "Start Round N+1" → RunData.advance_round() → Main.tscn
Main.tscn (round N+1, target = 500+200×(N), starting_moves = 20 + pending)
```

RunData persists across scene changes because it's an autoload (a Node attached to the scene tree root). On loss, `start_new_run()` wipes everything and reloads Main.

### Design Decisions

- **RunData as the single source of truth.** Main never holds local gold, items, or round state — always reads/writes RunData. This keeps the shop ↔ game transitions trivial.
- **Items as static data, not Resources.** Dictionaries in `Items.catalog()` are fast to add/edit. If/when we need per-item scene/icon files, migrating to `.tres` Resources is straightforward.
- **Instant category for Extra Turns.** Rather than storing Extra Turns as a consumable that auto-applies, the purchase directly bumps `RunData.pending_bonus_moves += 5`. No button, no state to track, applies exactly once.
- **Cascade bonus never scales the first match.** Depth 0 → 1× always. Players aren't punished for a single non-chaining swap; they're rewarded for setting up chains.
- **Shape multipliers stack additively (+1× per copy), not multiplicatively.** 3 copies of "Circle Boost" = 4×, not 8×. Keeps scaling sane; we can revisit if we want more explosive builds.
- **Shop offers 3 unique items, reroll replaces all 3.** Mirrors Balatro. Sold slots stay visible but show "Sold".
- **Cards hard-coded in Shop.tscn instead of instantiated from a subscene.** Simpler for Tommy to tweak layout in the Godot editor. The card-refs dictionary in `Shop.gd` makes the 3 cards iterable without code duplication.

### Tuning Knobs (Where to Change What)

| What | Where |
|---|---|
| Base target score + per-round bump | `RunData.BASE_TARGET_SCORE`, `TARGET_SCORE_PER_ROUND` |
| Starting moves | `RunData.STARTING_MOVES` |
| Gold per leftover move | `Main.GOLD_PER_LEFTOVER_MOVE` |
| Reroll cost | `Shop.REROLL_COST` |
| Items offered per shop visit | `Shop.NUM_OFFERS` |
| Item costs / descriptions / add new items | `Items.catalog()` |
| Cascade bonus formula | `Board._cascade_multiplier()` |
| Shape multiplier formula | `Board._shape_multiplier()` |
| Score Burst amount | hard-coded `100` in `Main._on_score_burst_pressed()` |

### Known Issues / Future Cleanup

- `.uid` files for `RunData.gd`, `Items.gd`, `Shop.gd`, and `Shop.tscn` don't exist yet — Godot will generate them automatically on next project open. No action needed, just expect a one-time dirty state in git.
- If a player wins on their very last move, leftover moves is counted as 1 (pre-decrement) when gold is awarded, because `move_made` fires *after* the cascade that ended the round. Minor — preserves existing behavior from before this session. Flag if we want to "fix" it later; arguably fine as-is.
- Shop has no keyboard navigation, no animations, no card hover feedback. Functional, not polished.
- Game Over (loss) immediately offers a new run. No high-score tracking, no "you reached round N" fanfare.
- The "Out of moves" loss case will never trigger mid-cascade — only after the final swap's cascade fully resolves. That's correct, just worth noting for future feature work.

### Testing Notes for Tommy

- Open the project in Godot, let it re-import (it'll generate .uid files). Then F5 to run.
- Quick sanity tests:
  1. Round 1 should show "Round 1", "Score: 0 / 500", "Moves: 20".
  2. Win → overlay shows "Round 1 cleared!" and "Enter Shop" button.
  3. Shop shows 3 different items, buy any affordable one, watch gold decrement and item appear in Items list.
  4. Reroll (needs 5g) → all 3 cards change.
  5. Start Round 2 → target should read "Score: 0 / 700", moves = 20 (or 25 if you bought Extra Turns).
  6. Buy `cascade_bonus`, create a chain → confirm second+ cascades score more than the first (compare vs. a non-chain match).
  7. Buy a shape multiplier (e.g. `mult_circle`) → match blue circles → score should be ~2× normal.
  8. Buy Score Burst → button appears on right panel → click → +100 score.
  9. Lose a round → overlay offers "Start New Run" → gold and items reset.

# Claude Context — Tommy
**Last updated:** April 19, 2026 (Phase 3 — all 34 jokers wired: Phase 2 + Intersection + 5-in-a-row + Shiny Candy + Free Swap. Starting-board square-avoidance bug fixed. Free Lookahead semantics corrected: refund now fires on the swap AFTER activation, via two-flag promotion `_free_move_armed_this_swap` → `_free_move_armed`.)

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
- [ ] Playtest + balance pass on the full joker system (all 34 jokers wired and shop updated)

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

## Completed (continued)
- [x] Joker system — all 34 jokers wired across 3 phases, shop updated to display jokers, HUD joker slots with sell mechanic, super candy system, floating tooltips

## Planned (not started)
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

---

## Session Log — April 18, 2026 — Joker System Phase 1 (architecture only)

Claude (Opus 4.7 in Cowork) built the architectural foundation of the joker system this session. **Phase 1 is code-complete but unplaytested.** Individual joker *effects* are deliberately stubbed — buying a joker and matching its shape spawns a super candy that activates on any subsequent 3+ match, but activation currently just prints to the console. This is intentional: the plan is to verify the architecture feels right before wiring 34 effects.

### Phase split (for context)
- **Phase 1 (this session):** data structures, match-shape detection, super candy spawn + hover tooltip, joker catalog, shop integration, HUD slots with tooltip + mid-round sell. **No effect logic.**
- **Phase 2 (pending playtest approval):** on-every-match effects, 4-in-a-row effects, Square effects
- **Phase 3 (pending Phase 2 approval):** Intersection, 5-in-a-row, non-powerup effects (Free Swap, Shiny Candy)

### Files Created

**`scripts/Jokers.gd`** — static catalog (RefCounted, `class_name Jokers`)
- All 34 jokers from the spec, grouped by category: 7 on_match, 6 shape_4, 7 shape_intersection, 7 shape_5, 6 shape_square, 2 passive (Free Swap, Shiny Candy).
- Each entry: `id`, `name`, `description`, `cost`, `sell_price` (= floor(cost/2)), `category`, `effect` (= id), `weight` (= max(1, 1000/cost)), `is_joker: true`.
- `WEIGHT_BASE=1000` shared with `Items.gd` so shop rolls from a unified pool. Range: a 20g Penny weighs 50, a 160g Multiplier Lock weighs 6 — cheap jokers ~8× more likely.
- Helpers: `by_id()`, `all_in_category()`, `is_shape_category()`, `category_tag()` (maps e.g. `"shape_4"` → `"4-in-a-row"` for UI).

### Files Modified

**`scripts/Items.gd`**
- Added `weight` field to every item via `_weight(cost)` helper using the same `WEIGHT_BASE=1000` as Jokers. Cheap items (20g) roll ~8× more often than expensive ones; unified pool weighting.

**`scripts/RunData.gd`**
- `JOKER_SLOT_LIMIT = 5` constant, `joker_slots: Array` (persists across scenes via autoload).
- `start_new_run()` clears joker_slots.
- `apply_purchase()` now dispatches jokers vs items: `if item.get("is_joker", false): add_joker(item.id); return`.
- New methods:
  - `has_joker_slot_available()` — checks size < limit
  - `add_joker(joker_id)` / `remove_joker_at(i)` / `sell_joker_at(i)` — the sell refunds gold and returns the refund amount
  - `has_joker_for_shape(shape_category)` / `get_jokers_for_shape()` / `get_jokers_for_category()` — hooks Board uses at spawn/activation time

**`scripts/Tile.gd`** — rewritten
- New state: `is_super: bool`, `shape_type: String` (`"4"`, `"5+"`, `"intersection"`, `"square"`), `effects: Array[String]` (joker ids attached to this candy).
- `mark_super(shape, effect_ids)` / `clear_super()` convert between states.
- `_draw_super_glow()` uses `Time.get_ticks_msec() / 1000.0` for a 2Hz sine pulse — outer soft halo + sharp inner ring. Only super candies call `set_process(true)` so non-super tiles are free.
- This is the placeholder visual; the art overhaul will replace it with themed sprites.

**`scripts/Board.gd`** — largest change (≈300 new lines)
- New signals: `super_candy_hovered(tile, tile_global_position)`, `super_candy_unhovered`. Main listens and positions a floating tooltip.
- Shape constants: `SHAPE_3`, `SHAPE_4`, `SHAPE_5`, `SHAPE_INTERSECTION`, `SHAPE_SQUARE`.
- `_find_all_matches()` gates 2×2 square detection on `RunData.has_joker_for_shape("shape_square")` — without a Square joker owned, 2×2 clusters are invisible to the match system entirely (per spec).
- `_classify_match_shapes()` uses **union-find (DSU)** over horizontal and vertical runs:
  - Collects runs as lists of cells; DSU merges runs that share any cell.
  - Per component: has_h AND has_v → `SHAPE_INTERSECTION` (anchor = junction cell); single line, n≥5 → `SHAPE_5`; n=4 → `SHAPE_4`; n=3 → `SHAPE_3`.
  - Square joker owned: scans 2×2 clusters of same-type tiles, uses a `claimed` dict to skip overlapping squares.
- `_plan_super_candy_spawns(groups)` → `{anchor_cell: {shape, effect_ids}}` — only for shapes the player owns jokers for.
- `_pop_matches(matches, keep_plan)` — cells in `keep_plan` survive popping so the anchor tile can be transformed in place into a super candy. Shape matches still score normally (the other tiles pop).
- `_activate_super_candy(tile, cell)` — **Phase 1 STUB**. Prints `[super candy] activating shape=X effects=[...]`. Phase 2/3 will dispatch to RunData / Board hooks.
- `_resolve_cascade()` reordered: detect → classify → activate existing supers (if matched) → plan spawns → score → pop (excluding anchors) → `mark_super` on survivors → gravity → refill. Loop until stable.
- `_type_in_square()` added so `_swap_creates_match()` deadlock detection accounts for Square joker ownership.
- `_update_super_candy_hover()` called every frame: hit-tests mouse position against each super tile's cell, tracks `_hovered_super_cell: Vector2i`, emits signals on enter/exit.

**`scripts/Shop.gd`** — rewritten to handle jokers
- `_combined_pool()` merges `Items.catalog()` + `Jokers.catalog()`.
- `_roll_offers(n)` — **weighted random without replacement**. Cumulative-weight walk per draw; removes picked entry from a local pool so same joker can't appear twice in one shop.
- `_refresh_card()` treats `is_joker` offers: if jokers available but `RunData.joker_slots` full, disables buy with "Slots full" label.
- `_category_label()` returns `"Joker — 4-in-a-row"` etc. for jokers; regular items show the usual "Permanent modifier" / "Consumable" / "One-time effect".
- `_refresh_items_label()` adds a magenta "Jokers (N/5): name1, name2..." line below existing owned permanents.

**`scenes/Main.tscn`** — added joker HUD + tooltip panels
- Right-panel layout shrunk: ItemsLabel now y=72–390 (was y=72–520) to make room.
- New `JokersHeader` label (y=398–422) and `JokerSlots` Control (y=426–542).
- 5 `Panel` slot children (`Slot1` … `Slot5`), each 60×110 with 4px gaps, horizontally laid out. Each slot has `NameLabel` + `CategoryLabel`. Empty slots tint greyed-out; filled slots tint by category.
- New `JokerTooltip` Panel (320×160, hidden by default, full-canvas position): `TooltipName`, `TooltipCategory`, `TooltipDesc`, `SellButton`.
- New `SuperCandyTooltip` Panel (280×120, hidden, `mouse_filter=2` IGNORE so it never blocks clicks): `TooltipName`, `TooltipDesc`.

**`scripts/Main.gd`** — rewritten (≈100 new lines)
- `@onready` refs for jokers_header, joker_slots_root, joker_tooltip subtree, sc_tooltip subtree.
- Connects `board.super_candy_hovered` / `super_candy_unhovered` signals.
- `_process()` polls `_update_joker_tooltip()` — sticky rule: tooltip stays visible while mouse is over the slot rect OR the tooltip rect. Avoids flicker when moving between slot and tooltip (which a naive mouse_entered/exited chain would cause).
- `_refresh_joker_slots()` loops through 5 slots, updates name/category/tint from `RunData.joker_slots[i]`.
- `_joker_slot_tint(category)` returns a per-category `Color` modulate so the HUD reads quickly.
- `_show_joker_tooltip(i)` / `_position_joker_tooltip(i)` with viewport clamping / `_hide_joker_tooltip()`.
- `_on_joker_sell_pressed()` calls `RunData.sell_joker_at(_joker_tooltip_index)` — mid-round sell is allowed per spec; gold refund is 50% floored.
- `_on_super_candy_hovered(tile, pos)` composes tooltip text from `tile.effects[]` (iterates ids, looks up names/descriptions in `Jokers`, one line per effect for stacked jokers), calls `_position_super_candy_tooltip()`: default anchor to the right of the tile, flip left if it would clip, clamp to viewport.
- `_super_candy_shape_tag()` maps `"4"`/`"5+"`/`"intersection"`/`"square"` → human-readable display strings.

### How the pieces fit

```
Shop.tscn (weighted pool of items + jokers)
    ↓ buy joker → RunData.add_joker(id) + spend_gold
Main.tscn (HUD shows joker in slot N, tinted by category)
    ↓ hover slot → floating tooltip w/ sell button
    ↓ during play, player matches 4-in-a-row / 5+ / intersection / square
Board._classify_match_shapes() → per-shape anchor cells
    ↓ _plan_super_candy_spawns() — only for shapes joker is owned for
    ↓ _pop_matches(matches, keep_plan) — scores match, preserves anchor
    ↓ Tile.mark_super(shape, effect_ids) — glowing ring visual
    ↓ hover super candy → floating tooltip lists all effects
    ↓ player matches super candy in any 3+ match
Board._activate_super_candy() — STUB: prints to console (Phase 2/3 will dispatch)
```

### Why Phase 1 stops here

The point of Phase 1 is to make sure the **architecture feels right** before we spend effort wiring 34 effects. Specifically Tommy should playtest and verify:
- Shop pool feels balanced (cheap jokers common, expensive rare)
- Joker HUD slots read clearly at a glance during a live round
- Tooltip behavior (sticky hover, sell button) is ergonomic
- Super candy glow is distinct enough from normal tiles
- Super candy tooltip appears in the right spot and doesn't clip
- Matching a 4/5/intersection/square with the appropriate joker correctly spawns a super candy at the right cell
- Matching a super candy doesn't break the cascade loop (activation logs to console, cascade continues normally)

Anything surprising or annoying about the above should be fixed before Phase 2 — once effects are wired, refactoring the spawn/activate/HUD layer gets much riskier.

### What's explicitly NOT working (by design)

- **Joker effects are stubbed.** Activating a super candy logs to console; no score, no gold, no board changes from the joker itself. The match the super candy is part of *does* score normally — just no bonus effect.
- **Free Swap / Shiny Candy** — catalog entries exist, no behavior yet.
- **Stacking multiple jokers on one shape** — data-side works (effects list), but since effects are stubs you can't see this fire yet.

### Testing checklist for Tommy

1. Run a fresh run, enter shop. You should see mixed items + jokers, each card labeled with its category ("Joker — On every match" etc.).
2. Reroll the shop a few times — jokers should appear with roughly the expected frequency (Pennies often, Multiplier Locks rare).
3. Buy a 4-in-a-row joker (e.g. Row Clearer, 55g). HUD right panel should show it in Slot 1 with a tint matching its category.
4. Hover Slot 1 — tooltip should appear with name, category, description, and a "Sell for Ng" button. Moving mouse between slot and tooltip should not flicker. Click sell → gold refunds, slot empties.
5. Start a round. Make a 4-in-a-row match. A super candy should spawn at one of the matched cells with a pulsing gold ring.
6. Hover the super candy — floating tooltip near the tile lists the joker effect. Move it near the board edge to verify it clamps.
7. Match the super candy in any 3+ match. Console should print `[super candy] activating shape=4 effects=[row_clearer]`. Cascade should continue normally, normal scoring applies.
8. Repeat 3–7 for a 5-in-a-row joker and an Intersection joker.
9. Square test: without a Square joker, make a 2×2 cluster — nothing should happen. Buy a Square joker, make another 2×2 — super candy spawns (tiles shared with a 3-in-a-row still match normally; we skip overlap).
10. Deadlock safety: if you own a Square joker, the "no moves" shuffle detection includes 2×2 squares (it shouldn't falsely shuffle when a square is available).

### Where to tune
| What | Where |
|---|---|
| Joker prices / descriptions | `Jokers.catalog()` |
| Joker slot count | `RunData.JOKER_SLOT_LIMIT` |
| Weight distribution | `WEIGHT_BASE` in Items.gd / Jokers.gd |
| Super candy glow color / pulse rate | `Tile._draw_super_glow()` |
| Tooltip dimensions / offsets | Main.tscn (`JokerTooltip`, `SuperCandyTooltip`) and `Main._position_*` methods |
| Shape classification rules | `Board._classify_match_shapes()` |

### Files touched
- Added: `scripts/Jokers.gd`
- Modified: `scripts/Items.gd`, `scripts/RunData.gd`, `scripts/Tile.gd`, `scripts/Board.gd`, `scripts/Shop.gd`, `scenes/Main.tscn`, `scripts/Main.gd`

### Known caveats
- `.uid` files for Jokers.gd don't exist yet — Godot will generate on next open.
- Union-find in `_classify_match_shapes()` is correct but not the cheapest possible. Match sets are small (dozens of cells at most), so this is fine; don't optimize until a profiler complains.
- Super candy hover is per-frame polling, not event-driven. Cheap for an 8×8 board; revisit if the grid grows.
- Sell button on tooltip uses a single persistent button re-targeted at `_joker_tooltip_index` — works because only one tooltip is visible at a time.

### Next steps (blocked on playtest approval)
- Phase 2: wire on-every-match effects (Penny, Lucky Refund, Streak, Oversize, Trickle, Magnet, High Roller), 4-in-a-row effects (Row/Column Clearer, Scatter, Gold Vein, Score Spike, Move Refund), Square effects (6 effects).
- Phase 3: Intersection, 5-in-a-row, Free Swap, Shiny Candy.

---

## Session Log — April 18, 2026 (later) — Phase 1 playtest fixes

Tommy ran the Phase 1 playtest; architecture looks mostly good. Three UX issues surfaced, all fixed in this mini-session.

### Fix 1 — Shop excludes owned jokers
`Shop._combined_pool()` now filters out jokers whose id already appears in `RunData.joker_slots`. Before: shop could roll a joker you already own even though no-stacking is the design intent. After: shop rolls from items + unowned jokers only. Regular items (Shape Boosts etc.) still stack freely — only jokers are filtered.

### Fix 2 — Joker tooltip no longer flickers off when moving mouse toward it
The tooltip renders above the slot with an 8px gap, and the old sticky rule checked only `slot_rect` and `tooltip_rect` — so the gap between them was a dead zone that hid the tooltip mid-traversal. Fix adds a **bridge zone**: the vertical gap between the two rects on their overlapping horizontal extent is treated as part of the sticky area. Also added a 6px forgiveness pad around both rects. Extracted the logic into `_mouse_in_joker_sticky_zone(mouse_pos)` so it's easier to tweak.

### Fix 3 — Tooltips scale to fit text
Both `JokerTooltip` and `SuperCandyTooltip` now re-layout their children and resize the panel after text is set, instead of relying on the fixed scene dimensions. New helpers:
- `_resize_joker_tooltip()` — measures desc RTL content height at a fixed 300px width, stacks Name / Category / Desc / Sell button with consistent padding, sets panel height to fit.
- `_resize_super_candy_tooltip()` — same idea for the hover tooltip. Stacked effects (multiple jokers on one shape) now render fully instead of hitting a scrollbar.

Both use `RichTextLabel.get_content_height()` after explicitly setting `size.x` — this is synchronous in Godot 4.6 as long as threaded processing isn't enabled on the RTL (it isn't).

Super candy tooltip effect lines now separated by `\n\n` (blank line between effects) for readability when multiple are stacked.

### Files touched
- Modified: `scripts/Shop.gd` (filter), `scripts/Main.gd` (sticky + resize)
- No scene changes — all layout is now code-driven for the tooltips.

### Still pending
Playtest approval for the remaining Phase 1 items (shop balance feel, super candy glow visibility, spawn position correctness across all 4 shapes, activation console log), then move to Phase 2.

---

## Session Log — April 18, 2026 (even later) — Joker System Phase 2 (19 effects wired)

Claude (Opus 4.7 in Cowork) wired the first 19 joker effects across 3 categories. Phase 2 is complete and ready for playtest. Phase 3 (Intersection + 5-in-a-row + non-powerup) is still blocked until Tommy validates Phase 2 scoring feel.

### What got wired

**On-every-match (7 effects, `scripts/Board.gd::_dispatch_on_match_effects()`)**
Fires once per **match group** (shape component), not per tile, before super candy activations. Multiple groups in one wave means multiple triggers per swap.

| Joker | Behavior | Tuning constant |
|---|---|---|
| Penny | +1 gold per group | `PENNY_PER_MATCH=1` |
| Oversize | +15 base chips × (tiles − 3) | `OVERSIZE_PER_TILE_CHIPS=15` |
| Lucky Refund | 10% chance per group → +1 move | `MOVE_REFUND_LUCKY=0.10` |
| High Roller | 20% chance per group → +1 move | `MOVE_REFUND_HIGH_ROLLER=0.20` |
| Streak | +2 base chips per consecutive successful swap, cap +10, resets on failed swap | `STREAK_PER_SWAP=2`, `STREAK_MAX=10` |
| Magnet | Recolors one random non-matching-color tile to the board's most common color, per group | — |
| Trickle | Rolling counter: every 10 groups → +1 move | `TRICKLE_THRESHOLD=10` |

Streak is **per successful swap**, not per match. Entering a cascade with 3 prior clean swaps and Streak equipped means every wave in that cascade gets +6 base chips (capped at +10 = swap 5).

**4-in-a-row super candy (6 effects, `scripts/Board.gd::_dispatch_super_effect()`)**
| Joker | Behavior | Tuning |
|---|---|---|
| Row Clearer | Adds the activation row to `wave.extra_destroys` (scored) | — |
| Column Clearer | Adds the activation column to `wave.extra_destroys` (scored) | — |
| Scatter | Adds 3 random non-match, non-already-destroyed tiles (scored) | `SCATTER_COUNT=3` |
| Score Spike | +75 base chips (flat, folded into `wave.bonus_chips`) | `SCORE_SPIKE_BONUS=75` |
| Move Refund | +1 move refund (forwarded via `move_refunded` signal) | — |
| Gold Vein | +50 gold immediately | `GOLD_VEIN_AMOUNT=50` |

Stacking Row + Column on one 4-in-a-row joker slot gives a natural full-cross effect. Activations share the same `wave` context, so all chips/destroys from multiple jokers pile into one scoring pass.

**Square super candy (6 effects, same dispatcher)**
| Joker | Behavior | Tuning |
|---|---|---|
| Gold Cube | +gold = `round_number × 10` | `GOLD_CUBE_PER_ROUND=10` |
| Interest Spike | +gold = min(floor(current/50) × 10, 50) — double-dips with round-end interest | — |
| Score Mirror | `score = int(score × 1.25)` using the pre-wave snapshot | `SCORE_MIRROR_FACTOR=1.25` |
| Combo Seed | Bumps `wave.virtual_depth += 3` and carries the bonus forward for the rest of this cascade | `COMBO_SEED_DEPTH=3` |
| Freeze Frame | Skips gravity/refill for the remainder of this cascade (effectively terminates the chain after the current wave pops) | — |
| Void | Adds all tiles of the board's least common color to `wave.void_destroys` (popped, NOT scored) | — |

### New architecture pieces

**`wave: Dictionary` context** — built fresh each cascade iteration in `_resolve_cascade()`. Dispatchers write to it; scoring + popping consume it. Keys:
- `cascade_depth` (actual) / `virtual_depth` (after Combo Seed)
- `bonus_chips` — flat chips added to wave base before cascade mult
- `extra_destroys` — Vector2i → true, merged into scoring + pop sets
- `void_destroys` — Vector2i → true, merged into pop set only (no scoring)
- `moves_refunded` — forwarded to `move_refunded` signal
- `combo_seed_added` / `freeze_frame_armed` — activation carry-forwards
- `skip_gravity` — cached flag for the current wave

**Cascade-scoped state in `_resolve_cascade()` locals:**
- `combo_seed_bonus` persists for the rest of this cascade
- `gravity_frozen` latches once any freeze_frame fires

**Cross-cascade state on Board** (survives multiple swaps):
- `_streak_bonus` — +2 per successful swap, capped at +10, reset on failed swap
- `_trickle_counter` — rolls over every `TRICKLE_THRESHOLD`

**New signal**: `move_refunded(count: int)` — Board emits when any effect refunds moves; `Main._on_move_refunded` adds them to `moves_remaining` before the next `move_made` decrement.

**New `_try_swap()` flow**:
- Failed swap → `_streak_bonus = 0`
- Successful swap → `_streak_bonus = min(_streak_bonus + 2, 10)` if Streak owned, then cascade

### Scoring pipeline (updated)

```
wave_base = Σ (BASE_SCORE_PER_TILE × shape_multiplier(tile.type)) over score_cells
            where score_cells = matches ∪ extra_destroys
wave_base += wave.bonus_chips
            (on-match: Penny (0, gold not chips), Oversize, Streak
             super: Score Spike)
wave_total = int(wave_base × cascade_multiplier(wave.virtual_depth))
score += wave_total
score_changed.emit(score)
```

Score Mirror fires **during** activation, so it modifies `score` (pre-wave snapshot) before `wave_total` is computed. Equivalent to granting +25% of pre-wave score as a flat bonus.

### Design decisions

- **Per-group granularity for on-match effects.** Every group (shape component) fires its own dispatch — Magnet converts once per group, Penny awards once per group, etc. A single swap that cascades into 5 groups fires each effect 5 times. This is spec-compliant and makes multi-group swaps feel rewarding without compounding scoring too aggressively (each group is small).
- **Lucky Refund / High Roller uncapped.** Each group rolls independently. A 3-group cascade with both jokers + Trickle could theoretically refund 3+ moves — unlikely in practice, but flag this if playtest feels broken. Cap at 1/cascade is a one-line change if needed.
- **Streak per-swap (not per-group or per-wave).** Simpler to reason about: every clean swap is +2, failed swap nukes the buff. Carries across the entire cascade that follows.
- **Void skips scoring per spec.** Split into `extra_destroys` (scored) vs `void_destroys` (popped only). Otherwise Void would be a trivially-good scoring effect rather than a clutter-cleanup one.
- **Freeze Frame skips gravity + refill, not just gravity.** Without new tiles refilling, the cascade will end on the next match check — which matches the spec intent of "pause the board for one turn". If we want just gravity-no-refill to create a more deliberate hover state, revisit in Phase 3 when we build Gravity Flip.
- **Combo Seed carries forward.** Once it fires, every remaining wave in the cascade sees the +3 virtual depth. This makes it strongest when activated **early** in a long chain; a Combo Seed on the last wave is a dud. Feels right for a 135g rare.
- **Interest Spike double-dips intentionally.** Spec says so. Round-end interest still pays regardless. Makes it a strong econ synergy with gold hoarders — on a 500g bank you'd earn 100g from Interest Spike (50g cap) + 50g round-end = 100g total, vs 50g without. Not 2× payout.
- **Score Mirror multiplies the pre-wave snapshot.** Firing during `_activate_super_candy()`, before `_score_wave()` runs, so the wave's own score doesn't get mirrored. Prevents infinite-scaling if Score Mirror could multiply the score it just boosted.

### Files touched

- Modified: `scripts/Board.gd` (+300 lines of dispatchers, helpers, pipeline refactor), `scripts/Main.gd` (move refund handler + signal connection)
- No scene changes, no new files

### Testing checklist for Tommy

Set `RunData.gold = 1000` in Main.gd (already there) for fast shop access. Consider temporarily raising `JOKER_SLOT_LIMIT` if you want to mass-test stacking.

**On-match jokers (buy individually, play a round each):**
1. **Penny.** Every match (3s included) should print +1g visibly in the HUD. A 20-match round = ~20g extra.
2. **Oversize.** 3-matches score normally. A 4-match should score +15 chips above the shape-multiplier baseline. A 5-match +30. An intersection of 5 cells +30.
3. **Lucky Refund** (10%). Play ~30 matches, expect roughly 3 refunds. Moves counter should flicker up transiently. Hint bar should say "+1 move refunded" briefly.
4. **High Roller** (20%). Same test, ~6 refunds in 30 matches.
5. **Streak.** First swap gets +2, second +4, ..., 5th swap onward +10. A failed swap (invalid) should reset. Verify the bonus applies to every wave during a cascade (check cascade depth 2+ still sees the bonus).
6. **Magnet.** Watch the board as you play — one random tile should recolor per match group. In big cascades multiple conversions happen. Verify it never converts to the already-most-common color (no-op in that case).
7. **Trickle.** Expect +1 move roughly every ~3 rounds of normal play (assuming ~30 groups per round). Counter persists across cascades but resets on round end only implicitly (via Main reload).

**4-in-a-row super effects (buy joker, make a 4-in-a-row, match the resulting super candy):**
8. **Row Clearer.** Super candy activates → entire row pops and scores. Watch score jump by a whole row's worth.
9. **Column Clearer.** Same for column.
10. **Scatter.** 3 random tiles elsewhere on the board should shrink and pop, and their tile types should contribute to the wave score (so a Yellow-boosted Scatter on a yellow tile hits harder).
11. **Score Spike.** Wave score should jump by +75 × cascade mult × shape mult bias. Cheap to test isolated — compare vs. a matched super candy with no jokers assigned to the shape (hmm, that's impossible since effects come from joker ownership; just compare vs. gold_vein which is same activation pattern but no chips).
12. **Move Refund.** +1 move visible in HUD the instant the super candy activates.
13. **Gold Vein.** +50g visible in the gold label the instant the super candy activates.

**Square super effects (buy square joker + Square Boost or similar setup, make a 2×2, match the super candy):**
14. **Gold Cube.** On round 3, +30g. On round 10, +100g.
15. **Interest Spike.** On 500g bank, +50g (capped). Verify round-end interest still fires normally — total mid-round + end should reflect double-dip.
16. **Score Mirror.** Activate at 300 score → instantly jumps to 375. The wave then scores on top.
17. **Combo Seed.** Activate on the first wave of a cascade → cascade multiplier spikes as if depth=3 immediately. Later waves in the same cascade keep the +3. Works best with Cascade Bonus items stacked.
18. **Freeze Frame.** Activate → the cascade terminates with no gravity/refill. The board is left with holes where the matches popped. Next swap starts fresh (gravity resumes for next turn).
19. **Void.** Activate → every tile of the least-common color on the board vanishes. Score stays flat (no scoring). Rare colors get cleared.

**Stacking:**
20. Two on-match jokers stacked (e.g. Penny + Streak): both fire every group/swap. No interaction bugs.
21. Two 4-in-a-row jokers on the same super candy (e.g. Row Clearer + Gold Vein): both effects fire when super activates. `effects` array holds both ids.
22. Square + 4-in-a-row in the same wave: both super candies spawn, both activate normally if matched later.

**Edge cases:**
23. Refund a move while already at `moves_remaining == 0` — shouldn't happen (round already ended), but verify `_on_move_refunded` no-ops after round end.
24. Score Mirror on score ≥ target score — should still trigger `pending_win`, which defers to `_on_move_made`. Round ends after cascade fully resolves.
25. Freeze Frame on a cascade with other supers queued later — those supers still activate this wave but gravity is paused, so the next wave is usually empty (match check finds nothing after holes) and the cascade ends.

### Tuning knobs (Phase 2)

All effect magnitudes live as module-level `const`s at the top of `scripts/Board.gd`:
```
PENNY_PER_MATCH, TRICKLE_THRESHOLD, OVERSIZE_PER_TILE_CHIPS, STREAK_PER_SWAP, STREAK_MAX,
MOVE_REFUND_LUCKY, MOVE_REFUND_HIGH_ROLLER, SCATTER_COUNT, SCORE_SPIKE_BONUS,
GOLD_VEIN_AMOUNT, GOLD_CUBE_PER_ROUND, SCORE_MIRROR_FACTOR, COMBO_SEED_DEPTH
```
Prices still in `scripts/Jokers.gd::catalog()`.

### Known gaps (for Phase 3)

- Intersection (7 effects) and 5-in-a-row (7 effects) super candy activations print `[Board] super effect 'X' not yet implemented` and no-op.
- Free Swap and Shiny Candy (passive) — catalog-only, no behavior.
- No visual feedback beyond hint_label strip for move refunds / gold grants. Phase 3 or polish pass can add floating +1 / +50g popups at the activation cell.
- Magnet has no conversion animation (just `set_type()` snaps). Low priority; polish pass.

### What to check before green-lighting Phase 3

1. On-match scoring feels coherent (Streak bonus is noticeable, Oversize rewards 4+ intentionally, Penny adds up)
2. 4-in-a-row supers feel impactful (Row/Column Clearer jumps, Score Spike scales well with cascade builds)
3. Square supers are build-defining (Combo Seed + Cascade Bonus feels insane in a good way, Freeze Frame is useful not annoying, Void doesn't feel underwhelming at 100g)
4. Move refund cadence isn't runaway broken (Lucky + High Roller + Trickle stacked should feel generous but not infinite)
5. Interest Spike double-dip isn't overly dominant in the econ loop

---

## Session Log — April 19, 2026 — Phase 3 (all 34 jokers wired) + starting-board fix

Tommy confirmed Phase 2 felt good after partial playtest. This session closed out the joker system: the remaining 14 super effects (Intersection + 5-in-a-row), both passive jokers (Shiny Candy + Free Swap), and a small bug fix for the starting-board generator.

### Bug fix — starting board avoids 2×2 squares when Square joker owned

`Board._random_type_avoid_match()` previously forbade types that would close a horizontal or vertical 3-in-a-row at the current cell, but didn't check for 2×2 squares. That meant entering a round with a Square joker in hand could drop you on a pre-existing square — violating the "no free matches on the first frame" convention. Added a Square-specific check that fires only when `RunData.has_joker_for_shape("shape_square")`: if the three already-placed cells forming a 2×2 with `(x, y)` all share a type, that type is forbidden. Three forbiddens max out of six colors, so the while loop always terminates.

### Intersection super candy (7 effects)

Dispatched in `Board._dispatch_super_effect()`, same `wave` context as Phase 2.

| Joker | Behavior | Tuning |
|---|---|---|
| Transmute | Rolls a `{from, to}` pair of distinct present colors; recolors every `from`-type tile to `to` just before scoring so converted tiles score under their new color | — |
| Area Bomb | 3×3 (chebyshev radius 1) around the activation cell added to `wave.extra_destroys` | `AREA_BOMB_RADIUS=1` |
| Gravity Flip | Sets `cascade-scoped gravity_direction = "right"`; tiles now slide to the right edge and refill from the left, for the remainder of the cascade. Resets at cascade end | — |
| Color Sweep | 5×5 around activation, filtered to tiles matching the super candy's color; added to `extra_destroys` | `COLOR_SWEEP_RADIUS=2` |
| Gilded | `wave.bonus_chips += int(0.25 × RunData.gold)` | `GILDED_GOLD_FRACTION=0.25` |
| Free Lookahead | Arms `_free_move_armed_this_swap` → promoted to `_free_move_armed` at end of activating swap → next successful swap emits `move_refunded(+1)` (so the swap AFTER activation is the free one, not the activating swap) | — |
| Multiplier Surge | `wave.mult_surge_added += 1` — persists for the rest of the cascade (same pattern as Combo Seed but smaller) | `MULT_SURGE_DEPTH=1` |

### 5-in-a-row super candy (7 effects)

Same dispatcher.

| Joker | Behavior | Tuning |
|---|---|---|
| Move Surge | `wave.moves_refunded += 3` | `MOVE_SURGE_COUNT=3` |
| Jackpot | Counts on-board tiles of the super candy's color; `RunData.add_gold(count)` | — |
| Full Cross | Row destroys + column destroys unioned into `extra_destroys` (effectively Row+Column Clearer stacked in one effect) | — |
| Score Nuke | `wave.bonus_chips += 200` | `SCORE_NUKE_BONUS=200` |
| Demolisher | 5×5 area destruction (chebyshev radius 2) | `DEMOLISHER_RADIUS=2` |
| Color Bomb | Every tile on the board matching super candy's color → `extra_destroys` | — |
| Multiplier Lock | Snapshots `_cascade_multiplier(virtual_depth)` into `_round_mult_lock`; every scoring call this round bypasses the dynamic formula and returns the locked value | — |

### Passive jokers (2)

**Shiny Candy** — `Tile.is_shiny: bool` with small gold starburst sparkle drawn in the top-right on tiles that rolled it. When the joker is owned, both `_init_grid` (via `_spawn_tile_at`) and `_refill` roll `SHINY_SPAWN_CHANCE (12%)` per new tile. Scoring a shiny (matched OR caught in an `extra_destroys` set) pays `SHINY_GOLD_PER_TILE (5g)` via `_grant_shiny_gold()` during `_score_wave()`. Void destroys are excluded (unscored pops don't count). Processing is toggled on when either `is_super` or `is_shiny` is true so the sparkle animates without burning CPU on cold tiles.

**Free Swap** — HUD button on the right panel (`FreeSwapButton` in `Main.tscn`), visible only when the joker is owned. Clicking the button sets `Board._free_swap_armed = true` and shows a hint. If the next swap is matchless, the swap is **committed instead of reverted** and emits `move_refunded.emit(-FREE_SWAP_EXTRA_COST)`. Combined with the normal `move_made.emit()`, the armed matchless swap costs 2 moves total. If the next swap produces a match, the arm flag stays up — a successful swap doesn't burn the arming. Streak still resets on the matchless commit (it's still a non-match at heart).

### Architecture additions

- **New cascade-scoped state** in `_resolve_cascade()` locals: `mult_surge_bonus`, `gravity_direction`. Added to the `wave` dict: `mult_surge_added`, `gravity_flipped`, `transmutes[]`.
- **New Board cross-round state**: `_round_mult_lock: float` (for Mult Lock), `_free_move_armed: bool` + `_free_move_armed_this_swap: bool` (Free Lookahead, two-flag promotion so the refund fires on the swap AFTER activation), `_free_swap_armed: bool` (Free Swap, consumed only on matchless commit).
- **`move_refunded` signal semantic change**: now accepts negative counts for the Free Swap extra-cost case. `Main._on_move_refunded` branches on sign and updates hint_label accordingly.
- **Gravity + refill directional**: both take a `direction: String = "down"` parameter and support both "down" (classic) and "right" (Gravity Flip). Refill spawns tiles offscreen on the entry edge opposite the gravity direction.
- **Cascade multiplier override**: `_cascade_multiplier()` returns `_round_mult_lock` if it's nonzero, otherwise the standard `1 + 0.25 × stacks × depth` formula. Board is re-instantiated per round so the lock naturally resets at round boundaries.
- **Gold polling in Main**: Main._process now polls `RunData.gold` each frame and updates the gold label if it changed. Cheaper than plumbing a `gold_changed` signal through RunData given how many effects touch gold in-round (Penny, Gold Vein, Gold Cube, Interest Spike, Jackpot, Shiny Candy).

### Design decisions

- **Transmute applies before scoring.** If a transmute converts tiles of the match's color, the wave can score that converted color under a different shape-multiplier. Playtest this — if it feels exploit-y (always transmute into your boosted color), dial it down by restricting to non-matching colors.
- **Gravity Flip lasts one cascade, not one turn.** Per the spec ("for one full cascade"). Once the cascade ends, gravity resets to "down" because `gravity_direction` is local. Combined with Freeze Frame (cascade-long gravity pause) the two are mutually exclusive in effect — Freeze Frame wins if both fire since gravity is skipped entirely.
- **Color Sweep filters by super candy color, not a random color.** Fits the "blast your own color" spec intent.
- **Gilded reads gold at activation time.** Gold earned by effects that fire earlier in the same wave (e.g. Penny, Gold Cube on a stacked intersection) is included. This is a modest synergy, not a huge one.
- **Mult Lock snapshots pre-wave.** `_cascade_multiplier(virtual_depth)` is called with the current wave's virtual depth when the super activates, BEFORE this wave is scored. So Mult Lock on a depth-5 wave with Combo Seed + 2 cascade stacks locks at `1 + 0.25 × 2 × 5 = 3.5×`. The current wave's score then uses that locked value, and every future wave does too — even depth 0 waves in later swaps. This is the intended Balatro-style "freeze the good time".
- **Mult Surge is additive, not multiplicative.** Separate `mult_surge_bonus` accumulator that adds directly to virtual_depth alongside Combo Seed. Stacking Mult Surge with Combo Seed on the same wave sums both bumps.
- **Jackpot counts tiles BEFORE any destructions this wave.** The super candy's color may itself be the color you just matched, so a big 5-in-a-row activation reads the board state "as of activation" (pre-pop). The count includes the super candy itself if it still has its original color.
- **Free Lookahead fires on the swap AFTER the activating one.** Spec says "your NEXT swap costs 0 moves" — the swap that activated the super pays full cost, the one after is free. Implementation: dispatch sets `_free_move_armed_this_swap`; at end of `_try_swap` (after the consume check for any existing `_free_move_armed`), the "this swap" flag is promoted to the real arm flag. So a fresh arm never self-consumes. Also: **consumes on first SUCCESS, not first arm.** Failed/reverted swaps don't burn the charge. If you swap three times and only the third matches, the refund hits the third.
- **Free Swap arming persists across rounds** (implicitly; Board resets on scene reload). The HUD shows "ARMED" so the state is legible. If you end the round with it armed, it's lost.
- **Shiny counts for scored pops including extra_destroys.** Area Bomb catching a shiny pays gold; Void destroying a shiny does NOT (void is explicitly unscored). This keeps Void pure-economy-cleanup and rewards Area Bomb / Demolisher / Color Bomb synergies with Shiny Candy.
- **Shiny visual is tiny and corner-placed** so it doesn't interfere with match identification. If playtest finds shinies hard to spot, the sparkle can be beefed up (larger, more saturated, or add an outer glow).

### Files touched

- Modified: `scripts/Board.gd` (P3 constants + 4 new cross-round/cascade vars + 14 super effect cases + 6 new helpers + directional gravity/refill + cascade mult override + shiny gold pipeline + starting-board bug fix), `scripts/Tile.gd` (shiny state + sparkle drawing), `scripts/Main.gd` (Free Swap button wiring, negative-refund hint, gold poll), `scenes/Main.tscn` (FreeSwapButton)
- No new files

### Testing checklist for Tommy — Phase 3

**IMPORTANT:** Boards are re-generated per round, and joker ownership persists, so you can set up one round per test by buying the joker in shop, then entering the round and making the target shape. DEBUG line in `Main.gd` sets `RunData.gold = 1000` — should be enough for most testing without grinding.

Bug fix verification:
1. **Starting board, no square with Square joker.** Buy any `shape_square` joker. Enter the round. Scan the initial board — no 2×2 clusters of the same color. Try reloading the round a few times.

Intersection super effects (buy `shape_intersection` joker, make a T/L/+ shape, match the resulting super candy):
2. **Transmute.** Activate → all tiles of one color change to another color. Verify the converted tiles score under the new color in the same wave (if they form a new match).
3. **Area Bomb.** 3×3 grid around activation pops and scores. Tiles in the corners of the 3×3 should also disappear.
4. **Gravity Flip.** Activate → tiles slide to the RIGHT edge instead of down for the rest of the cascade. Refill comes in from the left. After cascade ends, gravity goes back to normal (next turn).
5. **Color Sweep.** 5×5 around activation: every tile matching super candy's own color pops. Non-matching colors stay put.
6. **Gilded.** Activate at 500g → +125 base chips this wave before multipliers. At 100g → +25 chips.
7. **Free Lookahead.** Activate → the **swap AFTER** activation refunds 1 move (the activating swap pays normally). Moves counter should flash up by 1 on that next swap. Hint says "+1 move refunded".
8. **Multiplier Surge.** Activate during a cascade → virtual depth bumps by +1. Combined with Cascade Bonus, a depth-1 activation now scores as depth 2. Stacks with Combo Seed if both fire.

5-in-a-row super effects (buy `shape_5` joker, make a 5-or-more in one line, match the resulting super candy):
9. **Move Surge.** +3 moves visible immediately in the HUD.
10. **Jackpot.** On activation, count tiles of super's color on the board. If there are 11 yellow tiles and super candy is yellow, +11 gold.
11. **Full Cross.** Activate → entire row AND column pop. Score jumps by 15 tiles (row 8 + column 8 − overlap 1).
12. **Score Nuke.** Wave score jumps by +200 × cascade mult × shape mult. Compare vs. a matched super with no joker effects.
13. **Demolisher.** 5×5 around activation pops (25 tiles if centered away from edges).
14. **Color Bomb.** Every tile on the board of super's color pops and scores. Huge score swing.
15. **Multiplier Lock.** Activate mid-cascade at high depth (e.g. Cascade Bonus stacked, depth 3+). Cascade multiplier freezes at that value. Make another swap next turn — the depth-0 wave still scores at the locked mult instead of 1×.

Passive jokers:
16. **Shiny Candy.** Buy it. Start the round. Check the board — ~7–8 tiles (of 64) should have the gold sparkle in the top-right. Match a shiny tile → +5 gold per shiny in the match. Refills should also produce new shinies at ~12%.
17. **Free Swap.** Buy it. Start a round. "Arm Free Swap" button appears in the right panel. Click it → button says "Free Swap: ARMED" and is disabled. Make a swap that WOULD produce a match → the swap happens normally, flag stays armed. Click to re-arm isn't needed — it's still armed. Now make a matchless swap → swap commits instead of reverting, moves drop by 2 (not 1), hint says "Free Swap — 1 extra move spent", button returns to "Arm Free Swap".

Stacking / interactions:
18. **Mult Lock + Mult Surge + Combo Seed.** Activate all three in one cascade. Multiplier should snapshot at the spiked virtual depth and stay locked after.
19. **Area Bomb + Shiny Candy.** Area Bomb that catches a shiny tile in its 3×3 should grant +5g per shiny caught.
20. **Free Lookahead + Free Swap.** Arm Free Swap, make a matchless swap (commits, costs 2 moves). Then activate Free Lookahead via an intersection super on the next successful swap. The subsequent swap refunds 1 — so that swap is net-zero moves.
21. **Gravity Flip + Freeze Frame in same cascade.** Gravity Flip fires wave 1, Freeze Frame fires wave 2. Wave 2 onward: gravity is skipped entirely (freeze wins). No tiles slide.
22. **Transmute + Color Bomb + Jackpot.** Transmute converts a bunch of tiles to one color; Color Bomb on that color wipes the board; Jackpot counts survivors. Order matters — each effect dispatches against the board state at the moment of dispatch.

Edge cases:
23. **Mult Lock resets each round.** Lock at round 2 → play round 3 → cascade mult is back to dynamic formula. Board instance is new per round so `_round_mult_lock = 0.0` is the default.
24. **Transmute on a 1-color board.** `_roll_transmute_pair()` returns {} if fewer than 2 colors present. Effect no-ops.
25. **Free Swap armed at round end.** Round ends (win or loss) with arm flag still up → button disappears with round_over → no effect carries into shop (`Board` destroyed on scene change).
26. **Gravity Flip on a cascade with no refill pending.** Cascade ends naturally, gravity_direction resets. Next turn is normal.
27. **Shiny Candy sold mid-round.** Existing shinies on the board still keep their sparkle and still pay gold on match (since they already have `is_shiny=true`), but new refills stop generating shinies — the joker check is at refill time.

### Tuning knobs (Phase 3)

All at top of `Board.gd`:
```
AREA_BOMB_RADIUS, COLOR_SWEEP_RADIUS, GILDED_GOLD_FRACTION, MULT_SURGE_DEPTH,
MOVE_SURGE_COUNT, SCORE_NUKE_BONUS, DEMOLISHER_RADIUS,
SHINY_SPAWN_CHANCE, SHINY_GOLD_PER_TILE, FREE_SWAP_EXTRA_COST
```
Joker prices still in `Jokers.gd::catalog()`.

### Known gaps / polish opportunities

- Gravity Flip has no visual "flip" indicator — tiles just start sliding sideways. Consider a one-shot animation or a board border tint while active.
- Transmute has no color-swap animation (tiles snap to the new color). Fine for now; polish pass can tween color.
- Free Swap has no pre-swap confirmation — if you arm + swap in the wrong spot you waste 2 moves. Playtest; may want an armed-state tooltip showing "next matchless swap commits".
- Mult Lock doesn't show anywhere in the HUD once locked. Cheap polish: add a small "MULT LOCKED: 3.5×" banner to the left panel while `_round_mult_lock > 0`.
- Shiny tile recognition might be subtle on the smaller shapes (circle, hexagon). If playtest flags it, beef up the sparkle size or add a faint outer ring.
- The `_free_move_armed` / `_free_swap_armed` state leaks from Board to Main (Main reads them directly). Acceptable for a prototype but a signal-based API would be cleaner in a polish pass.

---

## Session Log — April 19, 2026 (continued) — Shop-side joker HUD

Tommy asked for the joker slot HUD to also appear on the Shop screen (above the cards for sale) so the player can sell jokers / view their details without going back into a round. This matches Balatro's behavior — in Balatro the joker row is always visible, including in the shop.

### What changed

**`scenes/Shop.tscn`:**
- New `JokersHeader` Label centered at y=128–152 above the offer cards.
- New `JokerSlots` Control at x=482–798, y=156–266 (centered horizontally), containing 5 `Slot1..Slot5` Panels with the exact same internal layout as `Main.tscn` (NameLabel 56×64 at top, CategoryLabel 56×34 below). Kept identical so the `_refresh_joker_slots()` code is a near-verbatim copy and visuals stay consistent between Main and Shop.
- New `JokerTooltip` Panel (hidden by default) with TooltipName / TooltipCategory / TooltipDesc / SellButton — mirrors the Main-scene tooltip.
- Shifted Card1/Card2/Card3 from y=180–620 to **y=280–720** (same 440px height, internal child offsets unchanged since they're relative to the card Panel).
- Shifted RerollButton, NextRoundButton, and StatusLabel down by 36px (RerollButton and NextRoundButton now y=736–796; StatusLabel y=744–788).

**`scripts/Shop.gd`:**
- New state: `_joker_tooltip_index: int = -1` (same pattern as Main).
- New `@onready` references: `jokers_header`, `joker_slots_root`, `joker_tooltip`, `joker_tooltip_name`, `joker_tooltip_category`, `joker_tooltip_desc`, `joker_sell_button`.
- `_ready()`: connects `joker_sell_button.pressed` to `_on_joker_sell_pressed`, hides the tooltip.
- New `_process(delta)`: calls `_update_joker_tooltip()` every frame so hover + sticky-zone logic stays responsive.
- `_refresh_all()`: now also calls `_refresh_joker_slots()`.
- `_refresh_items_label()`: dropped the old inline `Jokers (N/5): name, name, ...` line — the new HUD replaces it and keeping both is redundant.
- New functions, near-verbatim copies of Main.gd's:
  - `_refresh_joker_slots()` — fills the 5 slot panels, dims empty ones, tints filled ones by category.
  - `_joker_slot_tint(category)` — same color palette as Main (on_match→green, shape_4→blue, shape_5→purple, shape_intersection→yellow, shape_square→pink, passive→cyan).
  - `_update_joker_tooltip()` — hover detection + sticky-zone logic.
  - `_mouse_in_joker_sticky_zone(pos)` — slot + tooltip + bridge rect test with 6px forgiveness pad.
  - `_show_joker_tooltip(i)`, `_resize_joker_tooltip()`, `_hide_joker_tooltip()` — same as Main.
  - `_position_joker_tooltip(i)` — **flipped from Main**: prefers BELOW the slot (since slots are near the top of the shop), falls back to ABOVE if clipping the viewport bottom.
  - `_on_joker_sell_pressed()` — calls `RunData.sell_joker_at(index)`, posts a "Sold X — +Ng" message to `status_label`, then `_refresh_all()` (gold label + joker slots + buy buttons, in case selling a joker frees a slot that re-enables a joker offer card).

### Design decisions

- **Reuse Main's slot sizing and tint palette** so the player sees the same HUD in both screens. Lower cognitive load.
- **Tooltip defaults to BELOW the slot in Shop.** In Main the slots are near the bottom so ABOVE is natural; in Shop the slots are near the top so BELOW is natural. Either way it falls back to the other side if it would clip off-screen.
- **Sold-joker feedback routes to StatusLabel**, not a separate hint label. Status already carries shop action messages ("Purchased: X", "Rerolled.") so reusing it keeps the UI consistent.
- **Dropped the inline jokers line in ItemsLabel** — the HUD shows the same info with more detail and hover-inspect + sell. Keeping both would clutter the left panel.
- **No visual ordering change on sell.** When joker slot 2 is sold, slot 3 shifts left to become slot 2 (because `RunData.joker_slots` is a dense array). Tooltip hide fires on sell, so the stale `_joker_tooltip_index` doesn't reference the wrong slot.
- **Full refresh on sell.** A sold joker returns to the pool (handled by `_combined_pool()` filtering owned jokers), so future rerolls may re-offer it. Current-offers stay fixed, as always — a sell doesn't re-roll the 3 cards.

### Files touched

- Modified: `scenes/Shop.tscn` (+joker slots HUD nodes, card positions shifted down), `scripts/Shop.gd` (+joker slot HUD logic + tooltip + sell handler).
- No new files.

### Testing checklist for Tommy — Shop joker HUD

1. **Slots render.** Enter shop with ≥1 joker owned. The 5 slot panels show at the top-center above the offer cards. Filled slots show the joker name; empty slots show "—". Tint color matches Main's palette.
2. **Header shows count.** "Jokers (2/5)" etc. matches the actual count.
3. **Hover shows tooltip.** Mouse over a filled slot → tooltip appears below the slot with name, category tag, description, and "Sell (Ng)" button.
4. **Tooltip sticky-path.** Move the mouse from a slot down to the tooltip → it stays up. Move off either → it hides. Move into the bridge gap between them → still up.
5. **Sell button works.** Click Sell → joker removed, gold increases by sell_price, status_label shows "Sold X — +Ng.", joker slots refresh, tooltip hides. Following slots shift left to fill the gap.
6. **Sell re-enables joker buying.** Buy a joker → all 5 slots full → existing offer cards for other jokers show "Slots full" disabled. Sell the just-bought joker → those cards re-enable (if you have enough gold).
7. **Tooltip flips to above if clipping.** Hover the last slot (rightmost). If the description is long, the tooltip should flip above the slot if below would clip the viewport bottom.
8. **Tooltip doesn't leak into round.** After selling, enter the next round. Tooltip state is fresh (no stale `_joker_tooltip_index`), and the Main-scene joker HUD reflects the current (post-sell) joker list.
9. **No joker owned.** Enter shop with 0 jokers. Header reads "Jokers (0/5)", all 5 slots show "—" dimmed, no tooltips fire on hover (slots aren't in the iterable range).
10. **Redundant jokers line gone from ItemsLabel.** Left-panel Items summary no longer has the "Jokers (N/5): name, name, ..." line.

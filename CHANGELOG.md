# Match3 Changelog

A running log of changes by session. Claude updates this at the end of every session on behalf of whoever was working. Read this after a pull to catch up on what your collaborator has been up to.

---

## [Tommy] April 17, 2026

### Core match-3 prototype built
- Full 8×8 grid with 6 tile types, click-to-swap, match detection (3, 4, 5+ runs), gravity, refill, and cascade scoring

### Round structure added
- Target score (500) and moves counter (20) — win by hitting the score, lose by running out of moves
- Board locks on round end, result overlay shows win/lose message, Play Again button restarts

### Gold payout added
- Earn 10 gold per leftover move on a win — shown in result overlay and tracked in HUD
- No gold on a loss

### Colorblind-friendly tile shapes
- Replaced flat ColorRects with custom-drawn shapes: circle, square, triangle, diamond, cross, hexagon
- Each type has a distinct shape AND color (blue, orange, magenta, cyan, yellow, light grey)

### Landscape layout (1280×800)
- Viewport expanded to 1280×800 with stretch scaling enabled
- Board centered, left panel for score/moves, right panel for gold — room for future HUD elements on both sides

### Game design brainstorm documented
- Full ideas doc added to CLAUDE_tommy.md: currency system, match-shape powerups, shop items, level goals, scoring, boss levels, visuals, audio

---

## [Tommy] April 18, 2026 — Polish, balance, and QoL pass

### Balance changes
- Extra Turns price: 40g → 70g (above the 50g value of 5 leftover moves — makes it a real decision)
- Cascade Bonus price: 30g → 50g
- Cascade multiplier formula: +0.5×/stack/depth → +0.25×/stack/depth (smoother scaling)
- Shape boost multiplier: +1× per copy → +0.25× per copy (same curve)
- Starting moves: 30 → 20 (minimum score with all moves = 600, above the 500 target)

### Shape icons everywhere
- Tiles are now drawn shapes (circle, square, triangle, diamond, cross, hexagon) with colorblind-friendly palette — replaced flat ColorRects
- In-game HUD items panel: shape boosts now display as large colored unicode icons (●◆▲ etc.) with multiplier, instead of text names
- Shop cards: shape boost cards show a large colored icon as the card name; descriptions reference the icon inline
- All icons use BBCode in RichTextLabel nodes — easy to swap for real art later via [img] tags

### Bug fixes / QoL
- Win popup now waits for all cascade animations to fully resolve before appearing
- Deadlock detection added: after every cascade, checks if any valid swap exists; if not, auto-shuffles tile types and flashes "No moves — board shuffled!" in the hint bar
- Item descriptions updated to reflect correct multiplier values (+0.25× not +1×)
- Viewport: 1280×800 landscape with stretch scaling — game scales with window size

### Shared changelog system added
- `CHANGELOG.md` created for cross-collaborator session summaries
- Both CLAUDE_tommy.md and CLAUDE_austin.md updated with session protocol to read and write the changelog each session

---

## [Tommy] April 17, 2026 (later) — Shop system built

### RunData singleton
- New `scripts/RunData.gd` autoloaded as `RunData` — holds gold, round number, owned items, consumables, pending bonus moves across scene changes
- Target score scales +200 per round (round 1 = 500, round 2 = 700, ...); starting moves stays at 20 unless Extra Turns buys +5 for the next round

### Shop scene
- New `scenes/Shop.tscn` + `scripts/Shop.gd` — 3 random items from the Items catalog, 5-gold reroll, "Start Round N+1" button
- Visited between rounds; "Enter Shop" button on the win overlay navigates there
- Loss now offers "Start New Run" which wipes RunData and reloads Main

### Item catalog
- New `scripts/Items.gd` — static catalog of every shop item. Four launch effects live:
  - **Extra Turns** (40g, instant): +5 starting moves for the next round
  - **Cascade Bonus** (30g, permanent, stacks): cascades in one turn scale score (depth 1 = 1×, 2 = 1.5×, 3 = 2×, ... per stack)
  - **Score Burst** (15g, consumable): in-round button adds +100 score
  - **Shape Boost ×6** (25g each, permanent, stacks): +1× per copy when matching that tile type

### Board scoring hooks
- `Board._resolve_cascade()` now tracks 0-based cascade depth and runs every match wave through shape + cascade multipliers from RunData
- Added `Board.add_score(amount)` public method so Score Burst can add score without faking a match

### Main HUD updated
- New `RoundLabel` (left), `ItemsLabel` (right, lists owned permanents), `ScoreBurstButton` (right, only visible when owned + round live)
- Gold now lives in RunData, not a local var

### Files touched
- Added: `scripts/RunData.gd`, `scripts/Items.gd`, `scripts/Shop.gd`, `scenes/Shop.tscn`
- Modified: `scripts/Main.gd`, `scripts/Board.gd`, `scenes/Main.tscn`, `project.godot` (autoload registration)

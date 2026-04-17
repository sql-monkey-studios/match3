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

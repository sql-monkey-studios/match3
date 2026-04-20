# Match3 Roguelike

A match-3 puzzle game with roguelike meta-progression, built in Godot 4. Inspired by Balatro's run structure and Candy Crush's core loop — swap candies to make matches, earn gold, build a run through the shop between rounds.

## Collaborators

- Tommy ([@tkneeland](https://github.com/tkneeland))
- Austin ([@agage](https://github.com/agage))

---

## How to Play

### Setup
1. Download [Godot 4](https://godotengine.org/download) (standard, not .NET)
2. Clone this repo
3. Open Godot → Import → select `project.godot`
4. Hit Play (F5)

### The basics
- **Click two adjacent candies to swap them.** If the swap creates a match of 3 or more same-type candies in a row or column, those candies clear and score points. If it doesn't, the swap reverts (no cost).
- **Each round gives you 20 swaps.** Hit the target score before you run out to win the round.
- **Cascades are your friend.** When candies clear, new ones fall in from above — if they create new matches, the chain continues and each depth adds a score multiplier.
- **Earn gold** based on how many swaps you have left at the end of a winning round.

### The shop
Between rounds, you visit a shop with 3 random items for sale. There are two kinds of things to buy:

**Items** are modifiers — shape multipliers (e.g. "Circle matches score ×1.25"), cascade bonuses, consumable score bursts, and others. Most stack if you buy duplicates.

**Jokers** are the heart of the roguelike layer. Each joker fills one of your 5 slots and does something unique — earning gold on every match, triggering powerful effects when you make specific match shapes (4-in-a-row, 5-in-a-row, T/L/+ intersections, 2×2 squares), or passive board effects. Building a synergistic set of jokers is how runs become interesting. Jokers can be sold back for half price.

### Match shapes
Making certain match shapes spawns a **super candy** on the board — a glowing tile that sits in place until you match it in any 3+ group. When it activates, it triggers the effect of whichever joker you own for that shape. Shapes:
- **4-in-a-row** — moderate effects (row/column clears, score spikes, gold)
- **Intersection (T/L/+)** — strong effects (area bombs, gravity flip, free swaps)
- **5-in-a-row** — powerful effects (color bombs, score nukes, multiplier locks)
- **2×2 square** — meta effects (score mirror, combo seed, interest spike). Note: square matches don't exist at all unless you own a square joker.

### Tips
- The reroll cost goes up each time (5g, 7g, 9g...) — spend early if you see something good.
- Banked swaps (earned from the Free Lookahead joker or bought in the shop) let you make a swap for free — arm one via the HUD button before your swap.
- The **Reckless** joker lets you commit swaps that don't produce a match, at a cost of 2 swaps instead of 1. Useful for board positioning.
- Gold earns interest at the end of each round (+10g per 50g banked, capped at 50g) — hoarding pays off.

---

## Project Structure

```
match3/
├── scenes/              # Godot scene files (.tscn)
│   ├── Main.tscn        # Gameplay scene (board + HUD)
│   ├── Shop.tscn        # Between-round shop
│   ├── StartMenu.tscn   # Title screen / continue / new game
│   ├── Board.tscn       # Match-3 board node
│   └── Tile.tscn        # Individual candy tile node
├── scripts/             # GDScript files (.gd)
│   ├── Main.gd          # Gameplay scene controller (HUD, round state, signals)
│   ├── Board.gd         # All match logic (swap, detect, cascade, scoring, joker effects)
│   ├── Tile.gd          # Tile appearance, super candy glow, shiny sparkle
│   ├── Shop.gd          # Shop scene controller (offers, rerolls, purchases)
│   ├── StartMenu.gd     # Start menu controller
│   ├── RunData.gd       # Autoload singleton — all persistent run state (gold, items, jokers, round number)
│   ├── Items.gd         # Static catalog of every purchasable item
│   └── Jokers.gd        # Static catalog of every joker
├── project.godot        # Godot project config (autoloads, viewport, main scene)
├── CHANGELOG.md         # Running session log — read this to catch up on recent work
├── CLAUDE_tommy.md      # Tommy's Claude context file (see below)
├── CLAUDE_tommy_archive.md  # Tommy's archived session notes
├── CLAUDE_austin.md     # Austin's Claude context file (see below)
├── CLAUDE_austin_archive.md # Austin's archived session notes
└── README.md            # This file
```

## Claude context files

This project uses [Claude Cowork](https://anthropic.com) as a coding assistant. Each collaborator has a context file that Claude reads at the start of every session to get up to speed — think of them as a persistent memory for the AI.

**`CLAUDE_tommy.md` / `CLAUDE_austin.md`** — the active working files. Each contains: who the person is, what's currently built, what's in progress, non-obvious mechanics and architecture notes, and future plans. These are kept lean (under ~5,000 tokens) so they don't waste context budget. Claude only ever edits the file belonging to whoever it's currently working with.

**`CLAUDE_tommy_archive.md` / `CLAUDE_austin_archive.md`** — overflow storage. When the active context files get too large, stale notes (old session logs, completed checklists, superseded brainstorms) are moved here. Rarely read — only when something specific from the past needs to be recovered.

**`CHANGELOG.md`** — a running log of every session, written by Claude at the end of each work session. Human-readable, written so either collaborator can scan it to catch up on what the other person has been working on. This is also rarely loaded into Claude's full context — only the recent tail is read to check for updates.

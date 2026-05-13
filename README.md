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
│   ├── RoundIntro.tscn  # Win-condition choice screen between Shop and Main (non-boss rounds)
│   ├── StartMenu.tscn   # Title screen / continue / new game
│   ├── Board.tscn       # Match-3 board node
│   ├── Tile.tscn        # Individual candy tile node
│   └── DebugMenu.tscn   # Debug menu UI (gated by DEBUG_MENU_ENABLED)
├── scripts/             # GDScript files (.gd)
│   ├── Main.gd          # Gameplay scene controller (HUD, round state, signals)
│   ├── Board.gd         # Swap logic, cascade pipeline, joker effect dispatch
│   ├── BoardMatcher.gd  # Pure static match detection (find_all_matches, classify shapes)
│   ├── BoardScorer.gd   # Pure scoring formulas (shape_multiplier, cascade_multiplier)
│   ├── JellyLayer.gd    # Draws colored jelly tint under board cells (z=-1)
│   ├── JellyBadgeLayer.gd# Draws numeric layer-count badge on top of cells (z=+2, Layered Jelly boss)
│   ├── BombDefuseZone.gd# Pulsing strip + arrows on the bottom row during Minefield boss
│   ├── JokerHud.gd      # Shared joker slot HUD + tooltip + sell flow (Main and Shop)
│   ├── ShapeColorPicker.gd # Modal color-picker overlay (Chromatic Bomb on use)
│   ├── JokerPicker.gd   # Modal joker-picker overlay (Joker Polish on use)
│   ├── GameUI.gd        # Shared static UI helpers (rarity colors/borders, shape symbols, items label)
│   ├── Tile.gd          # Tile appearance, super candy glow, shiny sparkle
│   ├── Shop.gd          # Shop scene controller (offers, rerolls, purchases)
│   ├── RoundIntro.gd    # Two-card win-condition choice screen controller
│   ├── StartMenu.gd     # Start menu controller
│   ├── DebugMenu.gd     # Debug menu controller (gold/round/joker/item overrides)
│   ├── RunData.gd       # Autoload singleton — all persistent run state (gold, items, jokers, round, ante)
│   ├── Items.gd         # Static catalog of every purchasable item
│   ├── Jokers.gd        # Static catalog of every joker
│   ├── Bosses.gd        # Static catalog of boss modifiers (9 total — see Bosses.gd; includes 2 endless-only)
│   └── Vouchers.gd      # Static catalog of vouchers (extra_joker_slot, half_price_rerolls, raised_interest_cap)
├── project.godot        # Godot project config (autoloads, viewport, main scene)
├── CHANGELOG.md         # Running session log — read this to catch up on recent work
├── CHANGELOG_ARCHIVE.md # Older session entries (load on demand)
├── CLAUDE.md            # Shared Claude context file for both collaborators
├── FUTURE_IDEAS.md      # Brainstorm backlog (boss ideas, new mechanics, etc.)
└── README.md            # This file
```

## Claude context files

This project uses [Claude Cowork](https://anthropic.com) as a coding assistant. Context is stored in a small set of files Claude reads at session start.

**`CLAUDE.md`** — shared context file for both collaborators. Contains stack/team info, session protocol, git workflow, architecture rules, scoring formula, and non-obvious mechanics. Kept lean to minimize token usage. Per-developer identity lives in a gitignored `.claude/me.md` on each machine.

**`CHANGELOG.md`** — a running log of recent sessions, written by Claude at the end of each work session. Human-readable, written so either collaborator can scan it to catch up on what the other person has been working on. Only the most recent few entries are kept here; older entries are archived to `CHANGELOG_ARCHIVE.md` and loaded only on demand.

**`FUTURE_IDEAS.md`** — brainstorm backlog. New ideas, boss concepts, and roadmap items live here so they don't bloat CLAUDE.md.

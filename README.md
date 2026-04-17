# Match3 Roguelike

A match-3 puzzle game with roguelike meta-progression, built in Godot 4.

Inspired by Balatro's run structure and shop system — play match-3 rounds, earn currency, visit the shop between rounds to build your run.

## Built With

- [Godot 4](https://godotengine.org/) — game engine
- GDScript — scripting language

## Collaborators

- Tommy ([@tkneeland](https://github.com/tkneeland))
- Austin

## Project Structure

```
match3/
├── scenes/       # .tscn scene files (Board, Tile, GameManager, UI, etc.)
├── scripts/      # .gd GDScript files
├── assets/       # sprites, audio, fonts (to be added)
└── project.godot # Godot project config
```

## Getting Started

1. Download [Godot 4](https://godotengine.org/download) (standard, not .NET)
2. Clone this repo
3. Open Godot → Import → select the `project.godot` file
4. Hit Play

## Game Design

### Core Loop
1. Play a match-3 round with a goal (score X points, clear Y tiles)
2. Complete the round → earn gold
3. Visit the shop → buy items that modify how the match-3 plays
4. Repeat with increasing difficulty

### Planned Items / Modifiers
- (TBD as we build)

## Status

🚧 Early prototype — core match-3 grid in progress.

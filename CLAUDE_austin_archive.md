# Claude Context — Austin — Archive

Detailed session logs and notes that have been moved out of `CLAUDE_austin.md` to keep it lean. This file is rarely needed — check `CHANGELOG.md` first for a readable summary of any session.

---

## Session Log — April 17, 2026 — Core Match-3 Prototype Built

*(Austin wasn't working during this session — Tommy built the prototype. This log was carried over from the initial context file.)*

Claude (Opus 4.7 in Cowork) built the match-3 core from scratch. The game is playable end-to-end: click tiles to swap, matches score and cascade, gravity and refill work. No round structure or shop yet.

### Files created
- `project.godot` — 720×800 viewport, GL Compatibility renderer, dark navy background
- `icon.svg` — 3×3 colored-tile grid project icon
- `scenes/Tile.tscn` + `scripts/Tile.gd` — tile node with 6 hardcoded colors, `set_type()`, `class_name Tile`
- `scenes/Board.tscn` + `scripts/Board.gd` — 8×8 grid, click-to-swap, match detection, cascade loop, gravity, refill, `score_changed` signal
- `scenes/Main.tscn` + `scripts/Main.gd` — connects `score_changed` to `ScoreLabel`

### Key design decisions
- Input handled at Board level (not per-tile) — avoids per-tile Area2D/collision shapes
- `grid[x][y]` indexed with centered-pivot tiles — cleaner animations and click math
- No initial matches — `_random_type_avoid_match()` checks left×2 and up×2 neighbors on spawn
- Cascade = simple while-loop over match-resolve, 10 points per matched tile per pass
- Invalid swaps auto-revert (no move consumed)

### Claude/Cowork note
Claude cannot run git commands — lock files can appear in `.git/`. Remove with `find ... -name "*.lock" | xargs rm`.

### Mouse click bug (fixed)
`_unhandled_input` + `to_local(event.global_position)` didn't register clicks (Retina/DPI scaling). Fixed by switching to `_input` + `get_local_mouse_position()`.

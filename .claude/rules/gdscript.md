---
paths: ["scripts/*.gd"]
---

# GDScript Rules — Match3

## Architecture
- **RunData is the single source of truth.** Never hold gold/items/jokers/round state in Main, Shop, or Board — always read/write RunData.
- **Board resets each round** (scene reload). All cross-round state lives in RunData only.
- **Items and Jokers use static catalog pattern.** New item = append to `Items.catalog()` + handler in `RunData.apply_purchase()`. New joker = append to `Jokers.catalog()` + case in `Board._dispatch_super_effect()` or `Board._dispatch_on_match_effects()`.

## Signal Ordering
- `move_refunded` must emit BEFORE `move_made` when refunding in the same swap. Critical for correct `moves_remaining` value — especially in Reckless + banked swap case.

## Scoring Formula
```
wave_base = Σ (BASE_SCORE_PER_TILE × shape_multiplier(tile.type)) over scored tiles
wave_base += bonus_chips
wave_total = int(wave_base × cascade_multiplier(virtual_depth))
```
- `BASE_SCORE_PER_TILE = 10` — const in Board.gd
- `shape_multiplier` = 1 + 0.25×(shape boost copies) + 0.05×(Sweet Glaze copies)
- `cascade_multiplier` = 1 + 0.25×(Cascade Bonus stacks)×depth

## Godot 4 Patterns
- Use `@onready` for node refs, not `get_node()` in `_ready()`
- BBCode in RichTextLabel for icons — easy to swap for `[img]` later
- Square matches only exist when a `shape_square` joker is owned — 2×2 clusters are invisible otherwise
- Model guidance: Sonnet 4.6 for most tasks; reach for Opus for large multi-file architecture

extends Node2D
class_name JellyLayer

# Draws a translucent color tint on every cell that currently has ≥1 jelly
# layer. Deeper layers render with a stronger color so the player can tell
# tiers apart at a glance during Layered Jelly boss rounds. The numeric badge
# is drawn by a sibling JellyBadgeLayer at a higher z_index so it stays
# readable on top of any candy. Board adds both as children in _ready() and
# calls Board._refresh_jelly_overlay() whenever jelly_grid changes.

var board: Board

# Distinct color + alpha per layer count. Index = layers - 1. Anything beyond
# the array length falls back to the last entry (deepest tier).
const LAYER_TIERS: Array[Color] = [
	Color(0.45, 0.85, 1.0, 0.30),   # 1 layer  — light cyan, subtle
	Color(0.25, 0.55, 1.0, 0.55),   # 2 layers — medium blue
	Color(0.10, 0.20, 0.90, 0.75),  # 3 layers — deep saturated blue
]
# Jelly Farmer (#127): a cell whose bottom layer was put down by the Jelly boss
# shifts toward purple, so the player can tell it pays less. The tier alpha still
# reads the total layer count.
const BOSS_TINT: Color = Color(0.70, 0.25, 0.85)
const BOSS_TINT_MIX: float = 0.55
const BORDER_BRIGHTEN: float = 0.20


func _draw() -> void:
	if board == null or board.jelly_grid.is_empty():
		return
	for x in range(board.GRID_WIDTH):
		for y in range(board.GRID_HEIGHT):
			var layers: int = board.jelly_grid[x][y]
			if layers <= 0:
				continue
			var pos: Vector2 = board._grid_to_pos(x, y)
			var half: float = board.TILE_SIZE * 0.42
			var idx: int = mini(layers - 1, LAYER_TIERS.size() - 1)
			var color: Color = LAYER_TIERS[idx]
			if board._boss_layers_at(Vector2i(x, y)) > 0:
				color = color.lerp(Color(BOSS_TINT.r, BOSS_TINT.g, BOSS_TINT.b, color.a), BOSS_TINT_MIX)
			var rect: Rect2 = Rect2(pos.x - half, pos.y - half, half * 2.0, half * 2.0)
			draw_rect(rect, color, true)
			# Brighter border at higher tiers for extra readability.
			var border: Color = Color(
				minf(color.r + BORDER_BRIGHTEN, 1.0),
				minf(color.g + BORDER_BRIGHTEN, 1.0),
				minf(color.b + BORDER_BRIGHTEN, 1.0),
				minf(color.a + 0.20, 1.0),
			)
			draw_rect(rect, border, false, 2.0)

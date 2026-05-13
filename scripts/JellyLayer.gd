extends Node2D
class_name JellyLayer

# Draws a translucent overlay on every cell that currently has ≥1 jelly layer.
# Deeper layers render with stronger color + a numeric badge so the player can
# immediately tell a 3-layer cell from a 1-layer one during Layered Jelly boss
# rounds. Board adds this as a child in _ready() and calls queue_redraw()
# whenever jelly_grid changes.

var board: Board

# Distinct color + alpha per layer count. Index = layers - 1. Anything beyond
# the array length falls back to the last entry (deepest tier).
const LAYER_TIERS: Array[Color] = [
	Color(0.45, 0.85, 1.0, 0.30),   # 1 layer  — light cyan, subtle
	Color(0.25, 0.55, 1.0, 0.55),   # 2 layers — medium blue
	Color(0.10, 0.20, 0.90, 0.75),  # 3 layers — deep saturated blue
]
const BORDER_BRIGHTEN: float = 0.20


func _draw() -> void:
	if board == null or board.jelly_grid.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	var font_size: int = 16
	for x in range(board.GRID_WIDTH):
		for y in range(board.GRID_HEIGHT):
			var layers: int = board.jelly_grid[x][y]
			if layers <= 0:
				continue
			var pos: Vector2 = board._grid_to_pos(x, y)
			var half: float = board.TILE_SIZE * 0.42
			var idx: int = mini(layers - 1, LAYER_TIERS.size() - 1)
			var color: Color = LAYER_TIERS[idx]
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
			# Numeric badge for layers > 1 — small bold number in the top-right
			# corner of the cell. Layer 1 stays un-numbered so normal jelly
			# rounds (single-layer cells) keep their existing clean look.
			if layers > 1:
				var badge_pos: Vector2 = Vector2(pos.x + half - 14.0, pos.y - half + 18.0)
				var badge_bg_radius: float = 9.0
				draw_circle(Vector2(badge_pos.x + 4.0, badge_pos.y - 5.0), badge_bg_radius, Color(0.05, 0.10, 0.20, 0.85))
				draw_string(font, badge_pos, str(layers),
						HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size,
						Color(1.0, 1.0, 1.0, 0.95))

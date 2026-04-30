extends Node2D
class_name JellyLayer

# Draws a translucent overlay on every cell that currently has ≥1 jelly layer.
# Deeper layers render slightly darker. Board adds this as a child in _ready()
# and calls queue_redraw() whenever jelly_grid changes.

var board: Board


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
			var alpha: float = minf(0.22 + float(layers - 1) * 0.12, 0.55)
			var color: Color = Color(0.35, 0.75, 1.0, alpha)
			var rect: Rect2 = Rect2(pos.x - half, pos.y - half, half * 2.0, half * 2.0)
			draw_rect(rect, color, true)
			# Thin border to distinguish from normal tiles
			draw_rect(rect, Color(0.55, 0.88, 1.0, alpha + 0.15), false, 2.0)

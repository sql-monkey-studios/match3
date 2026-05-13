extends Node2D
class_name JellyBadgeLayer

# Draws the numeric layer-count badge on top of jelly cells that have more
# than 1 layer remaining. Sibling to JellyLayer (which draws the colored
# tint below tiles); this node sits ABOVE the tiles so the badge stays
# readable even when an opaque candy occupies the cell.

var board: Board


func _draw() -> void:
	if board == null or board.jelly_grid.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	var font_size: int = 16
	for x in range(board.GRID_WIDTH):
		for y in range(board.GRID_HEIGHT):
			var layers: int = board.jelly_grid[x][y]
			if layers <= 1:
				continue  # 1-layer cells get no badge (normal jelly rounds)
			var pos: Vector2 = board._grid_to_pos(x, y)
			var half: float = board.TILE_SIZE * 0.42
			var badge_center: Vector2 = Vector2(pos.x + half - 10.0, pos.y - half + 12.0)
			# Dark pill behind the number so it contrasts against any candy.
			draw_circle(badge_center, 10.0, Color(0.05, 0.10, 0.20, 0.92))
			draw_arc(badge_center, 10.0, 0.0, TAU, 32, Color(0.55, 0.85, 1.0, 0.95), 1.5, true)
			# Number itself — drawn slightly offset so it visually centers
			# inside the badge circle.
			var label_pos: Vector2 = Vector2(badge_center.x - 4.5, badge_center.y + 5.5)
			draw_string(font, label_pos, str(layers),
					HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size,
					Color(1.0, 1.0, 1.0, 1.0))

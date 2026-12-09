extends Node2D
class_name SeedLayer

# Draws seeds (#111). Two instances sit under / over the tiles, like the jelly
# pair: the under layer (overlay = false) draws the soil patch and sprout below
# the candies, the over layer (overlay = true) draws the timer badge on top so
# the count stays readable on any candy.

var board: Board
var overlay: bool = false

const RARITY_COLORS: Dictionary = {
	"common": Color(0.45, 0.80, 0.35),
	"uncommon": Color(0.95, 0.80, 0.30),
	"rare": Color(0.75, 0.45, 1.0),
}


func _draw() -> void:
	if board == null or board.seeds.is_empty():
		return
	var font: Font = ThemeDB.fallback_font
	for cell in board.seeds.keys():
		var s: Dictionary = board.seeds[cell]
		var pos: Vector2 = board._grid_to_pos(cell.x, cell.y)
		var half: float = board.TILE_SIZE * 0.42
		var col: Color = RARITY_COLORS.get(str(s.rarity), RARITY_COLORS["common"])
		if not overlay:
			var rect := Rect2(pos.x - half, pos.y - half, half * 2.0, half * 2.0)
			draw_rect(rect, Color(0.32, 0.20, 0.10, 0.55), true)
			draw_rect(rect, col, false, 2.0)
			# Little sprout.
			draw_line(pos + Vector2(0, half * 0.5), pos + Vector2(0, -half * 0.1), col, 3.0)
			draw_circle(pos + Vector2(-6, -half * 0.15), 5.0, col)
			draw_circle(pos + Vector2(6, -half * 0.25), 5.0, col)
		else:
			var badge: Vector2 = Vector2(pos.x - half + 10.0, pos.y - half + 12.0)
			draw_circle(badge, 10.0, Color(0.10, 0.07, 0.03, 0.92))
			draw_arc(badge, 10.0, 0.0, TAU, 32, col, 1.5, true)
			var txt: String = str(int(s.timer))
			draw_string(font, Vector2(badge.x - 4.5 * txt.length(), badge.y + 5.5), txt,
					HORIZONTAL_ALIGNMENT_LEFT, -1.0, 16, Color.WHITE)

extends Node2D
class_name LineMarkOverlay

# Drawn as a child of Board, under the candies (#131). While Ground Floor is
# owned it tints the bottom line (the edge candies fall toward); while Plumb
# Line is owned it tints the two middle lanes. Both follow the board's pending
# gravity direction, so the marks redraw when Gravity Shift rolls a new one.
# Reads ownership live, so it needs no saved state.

const TILE_SIZE: int = 72

var board = null

var _last_key: String = ""


func _key() -> String:
	var dir: String = "down" if board == null else String(board.pending_gravity_direction)
	return "%s|%s|%s" % [RunData.has_active_joker("ground_floor"), RunData.has_active_joker("plumb_line"), dir]


func _process(_delta: float) -> void:
	var k: String = _key()
	if k != _last_key:
		_last_key = k
		queue_redraw()


func _draw() -> void:
	var dir: String = "down" if board == null else String(board.pending_gravity_direction)
	if RunData.has_active_joker("plumb_line"):
		_mark(EffectShapes.lane_cells(dir), Color(0.4, 0.8, 1.0, 0.10), Color(0.4, 0.8, 1.0, 0.45))
	if RunData.has_active_joker("ground_floor"):
		_mark(EffectShapes.bottom_line_cells(dir), Color(1.0, 0.8, 0.3, 0.14), Color(1.0, 0.8, 0.3, 0.55))


func _mark(cells: Array, fill: Color, border: Color) -> void:
	var set: Dictionary = {}
	for c in cells:
		set[c] = true
	for c in cells:
		var rect: Rect2 = Rect2(c.x * TILE_SIZE, c.y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
		draw_rect(rect, fill)
		# Thin outline on the sides that face outside the marked set only.
		if not set.has(Vector2i(c.x, c.y - 1)):
			draw_line(rect.position, rect.position + Vector2(TILE_SIZE, 0), border, 2.0)
		if not set.has(Vector2i(c.x, c.y + 1)):
			draw_line(rect.position + Vector2(0, TILE_SIZE), rect.position + Vector2(TILE_SIZE, TILE_SIZE), border, 2.0)
		if not set.has(Vector2i(c.x - 1, c.y)):
			draw_line(rect.position, rect.position + Vector2(0, TILE_SIZE), border, 2.0)
		if not set.has(Vector2i(c.x + 1, c.y)):
			draw_line(rect.position + Vector2(TILE_SIZE, 0), rect.position + Vector2(TILE_SIZE, TILE_SIZE), border, 2.0)

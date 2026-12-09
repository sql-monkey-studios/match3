extends Node2D
class_name HotCellOverlay

# Drawn as a child of Board, under the candies (#132). While Hot Cells is owned
# it tints every hot cell with a pulsing orange-red fill and a border. Reads
# Board.hot_cells live, so it needs no saved state. Distinct from the yellow
# idle hint (ColorSenseOverlay, above the candies).

const TILE_SIZE: int = 72

var board = null

var _was_drawing: bool = false


func _process(_delta: float) -> void:
	var active: bool = board != null and RunData.has_active_joker("hot_cells") and not board.hot_cells.is_empty()
	if active:
		queue_redraw()
	elif _was_drawing:
		queue_redraw()   # one last redraw so the glow clears
	_was_drawing = active


func _draw() -> void:
	if board == null or not RunData.has_active_joker("hot_cells"):
		return
	var pulse: float = 0.5 + 0.5 * sin(Time.get_ticks_msec() / 1000.0 * 4.0)
	var fill := Color(1.0, 0.35, 0.1, 0.22 + 0.18 * pulse)
	var border := Color(1.0, 0.45, 0.15, 0.6 + 0.3 * pulse)
	for c in board.hot_cells:
		var rect := Rect2(c.x * TILE_SIZE, c.y * TILE_SIZE, TILE_SIZE, TILE_SIZE)
		draw_rect(rect, fill)
		draw_rect(rect.grow(-2.0), border, false, 2.0)

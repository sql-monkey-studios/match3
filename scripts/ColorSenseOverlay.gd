extends Node2D
class_name ColorSenseOverlay

# Drawn as a child of Board. Highlights cells for a suggested swap.
# Renders the passive idle hint (best available swap) from Board; the Color Sense item it was built for is gone (#92).
# `highlighted_cells` is a Dictionary of Vector2i -> true, set by Board.

const TILE_SIZE: int = 72

var highlighted_cells: Dictionary = {}
# Drag-to-swap (#160): the candidate target cell under the cursor, (-1, -1) = none.
var drag_target: Vector2i = Vector2i(-1, -1)


func _process(_delta: float) -> void:
	if not highlighted_cells.is_empty():
		queue_redraw()


func _draw() -> void:
	if drag_target != Vector2i(-1, -1):
		var d: Rect2 = Rect2(drag_target.x * TILE_SIZE + 2.0, drag_target.y * TILE_SIZE + 2.0, TILE_SIZE - 4.0, TILE_SIZE - 4.0)
		draw_rect(d, Color(0.4, 0.9, 1.0, 0.25))
		draw_rect(d, Color(0.4, 0.9, 1.0, 0.9), false, 3.0)
	if highlighted_cells.is_empty():
		return
	var t: float = Time.get_ticks_msec() / 1000.0
	var pulse: float = 0.55 + 0.45 * sin(t * 3.5)
	var fill: Color = Color(1.0, 0.95, 0.3, 0.18 * pulse)
	var border: Color = Color(1.0, 0.9, 0.1, 0.65 * pulse)
	for cell in highlighted_cells.keys():
		var c: Vector2i = cell as Vector2i
		var rect: Rect2 = Rect2(
			c.x * TILE_SIZE + 2.0,
			c.y * TILE_SIZE + 2.0,
			TILE_SIZE - 4.0,
			TILE_SIZE - 4.0,
		)
		draw_rect(rect, fill)
		draw_rect(rect, border, false, 2.5)

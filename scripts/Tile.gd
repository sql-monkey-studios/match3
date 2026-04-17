extends Node2D
class_name Tile

# Each type has a distinct color AND shape for colorblind accessibility.
# Palette chosen to be distinguishable under deuteranopia/protanopia.
const COLORS: Array[Color] = [
	Color(0.20, 0.53, 0.90), # blue     — type 0: circle
	Color(0.95, 0.60, 0.10), # orange   — type 1: square
	Color(0.88, 0.20, 0.60), # magenta  — type 2: triangle
	Color(0.20, 0.88, 0.88), # cyan     — type 3: diamond
	Color(0.95, 0.90, 0.20), # yellow   — type 4: cross
	Color(0.88, 0.88, 0.88), # light grey — type 5: hexagon
]

const HALF: float = 28.0   # half-size of the drawable area (fits in 64px cell with padding)

var type: int = 0

func set_type(t: int) -> void:
	type = t
	queue_redraw()

func _draw() -> void:
	var c: Color = COLORS[type]
	match type:
		0: _draw_circle_shape(c)
		1: _draw_square(c)
		2: _draw_triangle(c)
		3: _draw_diamond(c)
		4: _draw_cross(c)
		5: _draw_hexagon(c)


# --- Shape drawing helpers --------------------------------------------------

func _draw_circle_shape(c: Color) -> void:
	draw_circle(Vector2.ZERO, HALF, c)

func _draw_square(c: Color) -> void:
	draw_rect(Rect2(-HALF, -HALF, HALF * 2.0, HALF * 2.0), c)

func _draw_triangle(c: Color) -> void:
	# Equilateral-ish triangle pointing up.
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, -HALF),
		Vector2(HALF, HALF),
		Vector2(-HALF, HALF),
	])
	draw_colored_polygon(pts, c)

func _draw_diamond(c: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array([
		Vector2(0.0, -HALF),
		Vector2(HALF, 0.0),
		Vector2(0.0, HALF),
		Vector2(-HALF, 0.0),
	])
	draw_colored_polygon(pts, c)

func _draw_cross(c: Color) -> void:
	# Plus/cross made of two overlapping rects.
	var arm: float = HALF * 0.38   # half-width of each arm
	draw_rect(Rect2(-arm, -HALF, arm * 2.0, HALF * 2.0), c)
	draw_rect(Rect2(-HALF, -arm, HALF * 2.0, arm * 2.0), c)

func _draw_hexagon(c: Color) -> void:
	var pts: PackedVector2Array = PackedVector2Array()
	for i in range(6):
		var angle: float = deg_to_rad(60.0 * i - 30.0)
		pts.append(Vector2(cos(angle), sin(angle)) * HALF)
	draw_colored_polygon(pts, c)

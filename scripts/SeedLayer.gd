extends Node2D
class_name SeedLayer

# Draws seeds (#111). Two instances sit under / over the tiles, like the jelly
# pair: the under layer (overlay = false) draws the soil patch below the candies,
# the over layer (overlay = true) draws the rarity frame, filled as far as the seed
# has grown, and the growth icon on top, so a seed shows on any candy (#391).

var board: Board
var overlay: bool = false

const RARITY_COLORS: Dictionary = {
	"common": Color(0.45, 0.80, 0.35),
	"uncommon": Color(0.95, 0.80, 0.30),
	"rare": Color(0.75, 0.45, 1.0),
}

# The icon sits in the cell's bottom-left, clear of the marks in the other corners.
const ICON_SIZE: float = 36.0
const OUTLINE := Color(0.06, 0.05, 0.02, 0.95)
const SOIL := Color(0.45, 0.28, 0.13)
const LEAF := Color(0.36, 0.72, 0.24)
const POLLEN := Color(1.0, 0.9, 0.3)


func _draw() -> void:
	if board == null or board.seeds.is_empty():
		return
	for cell in board.seeds.keys():
		var s: Dictionary = board.seeds[cell]
		var pos: Vector2 = board._grid_to_pos(cell.x, cell.y)
		var half: float = board.TILE_SIZE * 0.42
		var col: Color = RARITY_COLORS.get(str(s.rarity), RARITY_COLORS["common"])
		var rect := Rect2(pos.x - half, pos.y - half, half * 2.0, half * 2.0)
		if not overlay:
			draw_rect(rect, Color(0.32, 0.20, 0.10, 0.55), true)
		else:
			draw_rect(rect, OUTLINE, false, 6.0)
			draw_rect(rect, col.darkened(0.6), false, 3.0)
			var grown: PackedVector2Array = frame_line(rect, SeedData.growth_share(str(s.rarity), int(s.timer)))
			if grown.size() > 1:
				draw_polyline(grown, col.lightened(0.15), 4.0)
			var corner: float = board.TILE_SIZE * 0.5 - 1.0
			var at: Vector2 = pos + Vector2(-corner + ICON_SIZE * 0.5, corner - ICON_SIZE * 0.5)
			draw_plant(self, at, ICON_SIZE, SeedData.growth_stage(str(s.rarity), int(s.timer)), col)


# The first `share` (0 to 1) of the frame, clockwise from the top left corner: it fills up
# as the seed grows, a step for every watering.
static func frame_line(rect: Rect2, share: float) -> PackedVector2Array:
	var line := PackedVector2Array()
	var left: float = clampf(share, 0.0, 1.0) * 4.0   # in sides
	if left <= 0.0:
		return line
	var corners: Array[Vector2] = [rect.position, Vector2(rect.end.x, rect.position.y), rect.end, Vector2(rect.position.x, rect.end.y), rect.position]
	line.append(corners[0])
	for i in range(4):
		line.append(corners[i].lerp(corners[i + 1], minf(left, 1.0)))
		left -= 1.0
		if left <= 0.0:
			break
	return line


# A growth icon in a `size` square centred on `at`: 0 seed, 1 shoot, 2 sprout,
# 3 bud, 4 open flower. Seed, bud and petals take the rarity `color`. Polygons and
# lines only (web safe).
static func draw_plant(ci: CanvasItem, at: Vector2, size: float, stage: int, color: Color) -> void:
	var p := func(x: float, y: float) -> Vector2: return at + Vector2(x, y) * size
	match stage:
		0:
			_blob(ci, p.call(0.0, 0.12), size * 0.17, size * 0.24, 0.5, color)
			_blob(ci, p.call(-0.05, 0.04), size * 0.04, size * 0.07, 0.5, color.lightened(0.6), false)
		1:
			_stem(ci, [p.call(0.02, 0.38), p.call(-0.03, 0.18), p.call(0.0, -0.02), p.call(0.08, -0.1)], size)
			_blob(ci, p.call(0.15, -0.12), size * 0.13, size * 0.08, -0.4, LEAF)
		2:
			_stem(ci, [p.call(0.0, 0.38), p.call(0.0, -0.1)], size)
			_blob(ci, p.call(-0.2, -0.18), size * 0.22, size * 0.12, 0.5, LEAF)
			_blob(ci, p.call(0.2, -0.18), size * 0.22, size * 0.12, -0.5, LEAF)
		3:
			_stem(ci, [p.call(0.0, 0.38), p.call(0.0, -0.1)], size)
			_blob(ci, p.call(-0.17, 0.23), size * 0.17, size * 0.09, 0.4, LEAF)
			_blob(ci, p.call(0.17, 0.23), size * 0.17, size * 0.09, -0.4, LEAF)
			var bud := PackedVector2Array([p.call(0.0, -0.48), p.call(0.12, -0.34), p.call(0.19, -0.18),
					p.call(0.11, -0.03), p.call(-0.11, -0.03), p.call(-0.19, -0.18), p.call(-0.12, -0.34)])
			_shape(ci, bud, color)
			_blob(ci, p.call(-0.1, -0.05), size * 0.11, size * 0.06, 0.8, LEAF)
			_blob(ci, p.call(0.1, -0.05), size * 0.11, size * 0.06, -0.8, LEAF)
		_:
			_stem(ci, [p.call(0.0, 0.42), p.call(0.0, -0.08)], size)
			_blob(ci, p.call(-0.19, 0.24), size * 0.18, size * 0.09, 0.4, LEAF)
			_blob(ci, p.call(0.19, 0.24), size * 0.18, size * 0.09, -0.4, LEAF)
			var heart: Vector2 = p.call(0.0, -0.12)
			for i in range(6):
				var a: float = TAU * i / 6.0 - PI * 0.5
				_blob(ci, heart + Vector2.from_angle(a) * size * 0.21, size * 0.17, size * 0.13, a, color)
			_blob(ci, heart, size * 0.13, size * 0.13, 0.0, POLLEN)
	# The soil mound, over the foot of the stem.
	var mound := PackedVector2Array()
	for i in range(9):
		var a: float = PI + PI * i / 8.0
		mound.append(at + Vector2(cos(a) * 0.34, 0.48 + sin(a) * 0.17) * size)
	_shape(ci, mound, SOIL)


static func _shape(ci: CanvasItem, pts: PackedVector2Array, color: Color, edged: bool = true) -> void:
	ci.draw_colored_polygon(pts, color)
	if edged:
		var ring: PackedVector2Array = pts.duplicate()
		ring.append(pts[0])
		ci.draw_polyline(ring, OUTLINE, 1.6, true)


# A filled, outlined ellipse with half-axes `rx`, `ry`, turned by `angle`.
static func _blob(ci: CanvasItem, at: Vector2, rx: float, ry: float, angle: float, color: Color, edged: bool = true) -> void:
	var pts := PackedVector2Array()
	for i in range(14):
		var a: float = TAU * i / 14.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry).rotated(angle))
	_shape(ci, pts, color, edged)


static func _stem(ci: CanvasItem, pts: Array, size: float) -> void:
	var line := PackedVector2Array(pts)
	var w: float = size * 0.09
	ci.draw_polyline(line, OUTLINE, w + 3.0, true)
	ci.draw_polyline(line, LEAF, w, true)

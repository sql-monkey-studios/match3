extends RefCounted
class_name EffectShapes

# Pure footprint geometry for super-candy effects (and their Joker Polish
# upgrades, #82). Everything returns cells clipped to the grid; nothing here
# touches the Board, so it is unit-testable headless.

const WIDTH: int = 8
const HEIGHT: int = 8


static func _in_grid(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < WIDTH and c.y >= 0 and c.y < HEIGHT


# Every cell of row `y`.
# Outer ring of the board (28 cells); corners are edge cells too (#130).
static func is_edge_cell(c: Vector2i) -> bool:
	return c.x == 0 or c.x == WIDTH - 1 or c.y == 0 or c.y == HEIGHT - 1


# The four corner cells (#130).
static func is_corner_cell(c: Vector2i) -> bool:
	return (c.x == 0 or c.x == WIDTH - 1) and (c.y == 0 or c.y == HEIGHT - 1)


# Row and column jokers (#131). "Bottom" is the edge candies fall toward under the
# wave's gravity direction ("down" row 7, "up" row 0, "left" column 0, "right"
# column 7); the two middle lanes run along the fall direction (columns 3 and 4
# for up/down, rows 3 and 4 for left/right).
const CENTER_LANE: Array = [3, 4]


static func is_bottom_line(c: Vector2i, direction: String = "down") -> bool:
	match direction:
		"up":
			return c.y == 0
		"left":
			return c.x == 0
		"right":
			return c.x == WIDTH - 1
	return c.y == HEIGHT - 1


# The cells of the bottom line for a gravity direction.
static func bottom_line_cells(direction: String = "down") -> Array[Vector2i]:
	match direction:
		"up":
			return row(0)
		"left":
			return column(0)
		"right":
			return column(WIDTH - 1)
	return row(HEIGHT - 1)


# True when 3+ of `cells` sit in one middle lane that runs along the fall direction.
static func is_lane_run(cells: Array, direction: String = "down", min_len: int = 3) -> bool:
	var counts: Dictionary = {}
	var vertical: bool = direction != "left" and direction != "right"
	for c in cells:
		var lane: int = c.x if vertical else c.y
		if CENTER_LANE.has(lane):
			counts[lane] = int(counts.get(lane, 0)) + 1
			if int(counts[lane]) >= min_len:
				return true
	return false


# The two middle lanes as cells, for the overlay.
static func lane_cells(direction: String = "down") -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var vertical: bool = direction != "left" and direction != "right"
	for l in CENTER_LANE:
		out.append_array(column(l) if vertical else row(l))
	return out


static func row(y: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if y < 0 or y >= HEIGHT:
		return out
	for x in range(WIDTH):
		out.append(Vector2i(x, y))
	return out


# Every cell of column `x`.
static func column(x: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	if x < 0 or x >= WIDTH:
		return out
	for y in range(HEIGHT):
		out.append(Vector2i(x, y))
	return out


# The neighbouring row/column index: i + 1, or i - 1 at the far edge.
static func adjacent_index(i: int, size: int) -> int:
	return i + 1 if i + 1 < size else i - 1


# Chebyshev box: radius 1 = 3x3, radius 2 = 5x5.
static func area(center: Vector2i, radius: int) -> Array[Vector2i]:
	return clipped_manhattan(center, radius, radius * 2)


# The four cells exactly `distance` away along each axis (plus-shape arms).
static func diamond_arms(center: Vector2i, distance: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for d in [Vector2i(distance, 0), Vector2i(-distance, 0), Vector2i(0, distance), Vector2i(0, -distance)]:
		var c: Vector2i = center + d
		if _in_grid(c):
			out.append(c)
	return out


# Chebyshev box of `radius` with the corners trimmed to Manhattan distance
# <= max_sum. radius 3 / max_sum 4 = 7x7 minus its 12 corner cells (37 cells).
static func clipped_manhattan(center: Vector2i, radius: int, max_sum: int) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			if absi(dx) + absi(dy) > max_sum:
				continue
			var c := Vector2i(center.x + dx, center.y + dy)
			if _in_grid(c):
				out.append(c)
	return out

class_name CandyArt
extends RefCounted

# Shapes and shading for the glossy candies (#365). Tile._draw paints with these
# and tools/gen_candy_icons.gd writes the HUD icons from the same outlines, so
# board and HUD always match. Everything is polygons and lines: no shader, no
# texture, web safe. Outlines are cached; callers must not change them.

const HALF: float = 28.0
const CORNER: float = 4.0        # corner rounding of the straight-edged shapes
const RIM: float = 2.0
const SHADOW := Color(0.0, 0.05, 0.12, 0.13)   # one of SHADOW_LAYERS stacked layers
const SHADOW_LAYERS: int = 3

static var _outlines: Dictionary = {}   # type -> PackedVector2Array
static var _parts: Dictionary = {}      # type -> {"upper", "lower", "gloss", "shadow"}
static var _cloud: PackedVector2Array
static var _candies: Dictionary = {}    # type and colour -> Shape


# --- Stored shapes (#471) ---------------------------------------------------

# Many pieces kept as one triangle list: one draw call, and nothing to work out
# again. The antialiased lines and circles copy the engine's own geometry
# (Godot 4.6 renderer_canvas_cull.cpp), so it looks like the draw_* calls it
# stands for. Pieces are painted in the order they are added. Cached shapes are
# shared: add nothing to one after it is built.
class Shape:
	extends RefCounted

	const FEATHER: float = 1.25   # the engine's antialiasing border
	const RING: int = 64          # the engine's segments for a circle

	var points := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()

	func draw(item: RID, alpha: float = 1.0) -> void:
		var cols: PackedColorArray = colors
		if alpha < 1.0:
			cols = colors.duplicate()
			for i in range(cols.size()):
				cols[i].a *= alpha
		RenderingServer.canvas_item_add_triangle_array(item, indices, points, cols)

	func add(pts: PackedVector2Array, cols: PackedColorArray, idx: PackedInt32Array) -> void:
		var base: int = points.size()
		points.append_array(pts)
		colors.append_array(cols)
		for i in idx:
			indices.append(base + i)

	func polygon(pts: PackedVector2Array, cols: PackedColorArray, offset: Vector2 = Vector2.ZERO) -> void:
		var idx: PackedInt32Array = Geometry2D.triangulate_polygon(pts)
		var moved := PackedVector2Array()
		for p in pts:
			moved.append(p + offset)
		add(moved, cols, idx)

	func solid(pts: PackedVector2Array, c: Color, offset: Vector2 = Vector2.ZERO) -> void:
		var cols := PackedColorArray()
		cols.resize(pts.size())
		cols.fill(c)
		polygon(pts, cols, offset)

	# A vertical gradient. The colour is linear in y, so the triangles between
	# the corners come out right for any shape.
	func fade(pts: PackedVector2Array, from: Color, to: Color, y0: float, y1: float) -> void:
		var cols := PackedColorArray()
		for p in pts:
			cols.append(from.lerp(to, clampf((p.y - y0) / (y1 - y0), 0.0, 1.0)))
		polygon(pts, cols)

	func strip(pts: PackedVector2Array, cols: PackedColorArray) -> void:
		var idx := PackedInt32Array()
		for i in range(pts.size() - 2):
			idx.append_array([i, i + 1, i + 2])
		add(pts, cols, idx)

	# draw_circle: filled, with or without antialiasing.
	func circle(center: Vector2, r: float, c: Color, antialiased: bool = false) -> void:
		var pts := PackedVector2Array()
		var cols := PackedColorArray()
		var idx := PackedInt32Array()
		var feather := PackedVector2Array()
		var feather_cols := PackedColorArray()
		for i in range(RING + 1):
			var dir := Vector2.from_angle(i * TAU / RING)
			pts.append(center + dir * r)
			cols.append(c)
			feather.append_array([center + dir * r, center + dir * (r + FEATHER)])
			feather_cols.append_array([c, Color(c, 0.0)])
			if i < RING:
				idx.append_array([RING + 1, i, i + 1])
		pts.append(center)
		cols.append(c)
		add(pts, cols, idx)
		if antialiased:
			strip(feather, feather_cols)

	# draw_arc with antialiasing.
	func arc(center: Vector2, r: float, a0: float, a1: float, count: int, c: Color, width: float) -> void:
		var pts := PackedVector2Array()
		var delta: float = clampf(a1 - a0, -TAU, TAU)
		for i in range(count):
			var theta: float = (i / (count - 1.0)) * delta + a0
			pts.append(center + Vector2(r * cos(theta), r * sin(theta)))
		line(pts, c, width)

	# draw_polyline with antialiasing (and a width of 1 or more).
	func line(path: PackedVector2Array, c: Color, width: float) -> void:
		var count: int = path.size()
		var loop: bool = path[0].is_equal_approx(path[count - 1])
		var first := Vector2.ZERO
		for i in range(1, count):
			first = (path[i] - path[i - 1]).normalized()
			if not first.is_zero_approx():
				break
		var last := Vector2.ZERO
		for i in range(count - 1, 0, -1):
			last = (path[i] - path[i - 1]).normalized()
			if not last.is_zero_approx():
				break
		var clear := Color(c, 0.0)
		var core := PackedVector2Array()
		var core_cols := PackedColorArray()
		var left := PackedVector2Array()
		var left_cols := PackedColorArray()
		var right := PackedVector2Array()
		var right_cols := PackedColorArray()
		var prev := Vector2.ZERO
		for i in range(count):
			var dir: Vector2 = prev
			if i < count - 1:
				var next: Vector2 = (path[i + 1] - path[i]).normalized()
				if not next.is_zero_approx():
					dir = next
			if i == 0 and loop:
				prev = last
			elif i == count - 1 and loop:
				prev = first
			var side: Vector2
			if i == 0 and not loop:
				side = first.orthogonal()
			elif i == count - 1 and not loop:
				side = last.orthogonal()
			else:
				side = _miter(dir, prev)
			var edge: Vector2 = side * (width * 0.5)
			var border: Vector2 = side * FEATHER
			var pos: Vector2 = path[i]
			if i == 0 and not loop:
				var back: Vector2 = -dir * FEATHER
				core.append_array([pos + edge + back, pos - edge + back])
				core_cols.append_array([clear, clear])
				left.append_array([pos + edge + back, pos + edge + back + border])
				left_cols.append_array([clear, clear])
				right.append_array([pos - edge + back, pos - edge + back - border])
				right_cols.append_array([clear, clear])
			core.append_array([pos + edge, pos - edge])
			core_cols.append_array([c, c])
			left.append_array([pos + edge, pos + edge + border])
			left_cols.append_array([c, clear])
			right.append_array([pos - edge, pos - edge - border])
			right_cols.append_array([c, clear])
			if i == count - 1 and not loop:
				var on: Vector2 = prev * FEATHER
				core.append_array([pos + edge + on, pos - edge + on])
				core_cols.append_array([clear, clear])
				left.append_array([pos + edge, pos + edge + on + border, pos + edge + on])
				left_cols.append_array([c, clear, clear])
				right.append_array([pos - edge, pos - edge + on - border, pos - edge + on])
				right_cols.append_array([c, clear, clear])
			prev = dir
		# The engine paints the two borders first, then the middle strip.
		strip(core, core_cols)
		strip(left, left_cols)
		strip(right, right_cols)

	static func _miter(dir: Vector2, prev: Vector2) -> Vector2:
		var bisector: Vector2 = (prev * dir.length() - dir * prev.length()).normalized()
		var length: float = 1.0
		var sin_angle: float = sin(atan2(bisector.cross(prev), bisector.dot(prev)))
		if not is_zero_approx(sin_angle) and not dir.is_equal_approx(prev):
			length = clampf(1.0 / sin_angle, -3.0, 3.0)
		else:
			bisector = dir.orthogonal()
		if bisector.is_zero_approx():
			bisector = dir.orthogonal()
		return bisector * length

	# A shaded ball: colour runs from `core` at the light spot to `outer` at the edge.
	func ball(r: float, core: Color, outer: Color) -> void:
		const STEPS: int = 36
		var pts := PackedVector2Array([Vector2(-r * 0.25, -r * 0.35)])
		var cols := PackedColorArray([core])
		pts.append_array(CandyArt.circle_points(Vector2.ZERO, r, STEPS))
		var idx := PackedInt32Array()
		for i in range(STEPS):
			cols.append(outer)
			idx.append_array([0, 1 + i, 1 + (i + 1) % STEPS])
		add(pts, cols, idx)

	# Curved highlight across the top of a ball of radius r.
	func ball_gloss(r: float, shine: float) -> void:
		var pts := PackedVector2Array()
		for p in CandyArt.circle_points(Vector2.ZERO, 1.0, 28):
			pts.append(Vector2(p.x * r * 0.68, p.y * r * 0.40 - r * 0.46))
		fade(pts, Color(1, 1, 1, shine), Color(1, 1, 1, 0.04), -r * 0.86, -r * 0.06)


# --- Colours: one base colour in, the gel shades out ------------------------

static func top_color(c: Color) -> Color:
	return c.lightened(0.34)

static func mid_color(c: Color) -> Color:
	return c

static func low_color(c: Color) -> Color:
	return c.darkened(0.16)

static func rim_color(c: Color) -> Color:
	return c.darkened(0.48)


# --- Outlines ---------------------------------------------------------------

static func outline(type: int) -> PackedVector2Array:
	if not _outlines.has(type):
		_outlines[type] = _build_outline(type)
	return _outlines[type]


static func _build_outline(type: int) -> PackedVector2Array:
	var h: float = HALF
	match type:
		0: return circle_points(Vector2.ZERO, h, 40)
		1: return rounded(PackedVector2Array([Vector2(-h, -h), Vector2(h, -h), Vector2(h, h), Vector2(-h, h)]), CORNER * 1.5)
		2: return rounded(PackedVector2Array([Vector2(0, -h - 2.0), Vector2(h + 1.0, h), Vector2(-h - 1.0, h)]), CORNER)
		3: return rounded(PackedVector2Array([Vector2(0, -h - 1.0), Vector2(h + 1.0, 0), Vector2(0, h + 1.0), Vector2(-h - 1.0, 0)]), CORNER)
		4:
			var a: float = h * 0.40
			return rounded(PackedVector2Array([
				Vector2(-a, -h), Vector2(a, -h), Vector2(a, -a), Vector2(h, -a), Vector2(h, a), Vector2(a, a),
				Vector2(a, h), Vector2(-a, h), Vector2(-a, a), Vector2(-h, a), Vector2(-h, -a), Vector2(-a, -a)]), CORNER)
	var hex := PackedVector2Array()
	for i in range(6):
		hex.append(Vector2.from_angle(deg_to_rad(60.0 * i - 30.0)) * (h + 0.5))
	return rounded(hex, CORNER)


static func circle_points(center: Vector2, r: float, steps: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in range(steps):
		pts.append(center + Vector2.from_angle(TAU * float(i) / float(steps)) * r)
	return pts


# Round the outer corners: shrink by r, then grow back with round joins.
static func rounded(pts: PackedVector2Array, r: float) -> PackedVector2Array:
	var inner: Array = Geometry2D.offset_polygon(pts, -r, Geometry2D.JOIN_MITER)
	if inner.is_empty():
		return pts
	var grown: Array = Geometry2D.offset_polygon(inner[0], r, Geometry2D.JOIN_ROUND)
	return pts if grown.is_empty() else grown[0]


static func rounded_box(r: float, corner: float) -> PackedVector2Array:
	return rounded(PackedVector2Array([Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r)]), corner)


# Three puffs on a flat-ish base: the cotton candy cloud.
static func cloud() -> PackedVector2Array:
	if _cloud.is_empty():
		var h: float = HALF
		var shape: PackedVector2Array = rounded(PackedVector2Array([
			Vector2(-h * 0.86, 0), Vector2(h * 0.86, 0), Vector2(h * 0.86, h * 0.80), Vector2(-h * 0.86, h * 0.80)]), h * 0.36)
		for puff in [[-0.46, 0.02, 0.44], [0.46, 0.04, 0.42], [0.0, -0.30, 0.56]]:
			shape = Geometry2D.merge_polygons(shape, circle_points(Vector2(puff[0], puff[1]) * h, puff[2] * h, 28))[0]
		_cloud = shape
	return _cloud


# --- Shading pieces ---------------------------------------------------------

# The part of `pts` between two heights. Several pieces for a concave shape.
static func band(pts: PackedVector2Array, y0: float, y1: float) -> Array:
	var w: float = HALF * 3.0
	return Geometry2D.intersect_polygons(pts, PackedVector2Array([
		Vector2(-w, y0), Vector2(w, y0), Vector2(w, y1), Vector2(-w, y1)]))


# The highlight: an inset copy of the shape, cut off just above the middle.
static func gloss(pts: PackedVector2Array) -> Array:
	var pieces: Array = []
	for inset in Geometry2D.offset_polygon(pts, -4.0, Geometry2D.JOIN_ROUND):
		pieces.append_array(band(inset, -HALF * 1.2, -HALF * 0.10))
	return pieces


static func parts_of(pts: PackedVector2Array) -> Dictionary:
	var shadow: Array = []
	for i in range(SHADOW_LAYERS):
		shadow.append_array(Geometry2D.offset_polygon(pts, 0.6 + 1.3 * i, Geometry2D.JOIN_ROUND))
	return {
		"upper": band(pts, -HALF * 1.4, 0.0),
		"lower": band(pts, 0.0, HALF * 1.4),
		"gloss": gloss(pts),
		"shadow": shadow,
	}


# --- Painting ---------------------------------------------------------------

# One glossy candy of `type`. `alpha` fades the whole candy (Magnet's recolor).
static func draw_candy(ci: CanvasItem, type: int, c: Color, alpha: float = 1.0) -> void:
	var key: Array = [type, c]
	if not _candies.has(key):
		if not _parts.has(type):
			_parts[type] = parts_of(outline(type))
		_candies[key] = gel_shape(outline(type), _parts[type], top_color(c), mid_color(c), low_color(c), rim_color(c))
	_candies[key].draw(ci.get_canvas_item(), alpha)


static func gel_shape(pts: PackedVector2Array, parts: Dictionary, top: Color, mid: Color, low: Color, rim: Color, shine: float = 0.72) -> Shape:
	var shape := Shape.new()
	for p in parts["shadow"]:
		shape.solid(p, SHADOW, Vector2(1.0, 2.5))
	for p in parts["upper"]:
		shape.fade(p, top, mid, -HALF, 0.0)
	for p in parts["lower"]:
		shape.fade(p, low, mid.lerp(top, 0.45), 0.0, HALF)
	for p in parts["gloss"]:
		shape.fade(p, Color(1, 1, 1, shine), Color(1, 1, 1, 0.10), -HALF, -HALF * 0.10)
	var closed: PackedVector2Array = pts.duplicate()
	closed.append(pts[0])
	closed.append(pts[1])
	shape.line(closed, rim, RIM)
	return shape


# Fill a polygon with a vertical gradient. The colour is linear in y, so the
# triangles between the corners come out right for any shape.
static func fade(ci: CanvasItem, pts: PackedVector2Array, from: Color, to: Color, y0: float, y1: float) -> void:
	var cols := PackedColorArray()
	for p in pts:
		cols.append(from.lerp(to, clampf((p.y - y0) / (y1 - y0), 0.0, 1.0)))
	ci.draw_polygon(pts, cols)


# Closed smooth outline. It also hides the polygon's jagged edge.
static func edge(ci: CanvasItem, pts: PackedVector2Array, c: Color, width: float) -> void:
	var line: PackedVector2Array = pts.duplicate()
	line.append(pts[0])
	line.append(pts[1])
	ci.draw_polyline(line, c, width, true)


# --- HUD icon ---------------------------------------------------------------

# The same candy as an SVG, for tools/gen_candy_icons.gd.
static func icon_svg(type: int, c: Color) -> String:
	var pts: PackedVector2Array = outline(type)
	var shine: String = ""
	for p in gloss(pts):
		shine += "  <path d=\"%s\" fill=\"url(#s)\"/>\n" % _svg_path(p)
	var svg: String = """<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 64 64" width="64" height="64">
  <defs>
    <linearGradient id="b" gradientUnits="userSpaceOnUse" x1="0" y1="4" x2="0" y2="60">
      <stop offset="0" stop-color="#%s"/>
      <stop offset="0.5" stop-color="#%s"/>
      <stop offset="0.5" stop-color="#%s"/>
      <stop offset="1" stop-color="#%s"/>
    </linearGradient>
    <linearGradient id="s" gradientUnits="userSpaceOnUse" x1="0" y1="4" x2="0" y2="29.2">
      <stop offset="0" stop-color="#ffffff" stop-opacity="0.72"/>
      <stop offset="1" stop-color="#ffffff" stop-opacity="0.1"/>
    </linearGradient>
  </defs>
  <path d="%s" fill="url(#b)" stroke="#%s" stroke-width="2.5" stroke-linejoin="round"/>
%s</svg>
""" % [top_color(c).to_html(false), mid_color(c).to_html(false), low_color(c).to_html(false),
		mid_color(c).lerp(top_color(c), 0.45).to_html(false), _svg_path(pts), rim_color(c).to_html(false), shine]
	return svg.replace("\r", "")   # a Windows checkout of this file adds them


static func _svg_path(pts: PackedVector2Array) -> String:
	var bits := PackedStringArray()
	for p in pts:
		bits.append("%.2f,%.2f" % [p.x + 32.0, p.y + 32.0])
	return "M" + " L".join(bits) + " Z"

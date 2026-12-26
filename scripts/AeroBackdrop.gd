class_name AeroBackdrop
extends CanvasLayer

# The animated sky behind a converted screen (#366): hills and rising bubbles by
# day; stars, aurora and fireflies by night. Rays, lens flare and bokeh surround
# the sun or moon glow (#424). Add one as a child of the screen and
# drop the flat background. It follows AeroTheme's mood by itself.
# A bay lies between the two hills, where a dolphin leaps now and then (#425,
# AeroDolphins).
#
# Cheap on purpose (web build): the sky, hills and stars are drawn once per mood;
# only the few moving things redraw each frame. No shader, no screen reads.

const SIZE := Vector2(1280, 800)
const LAYER: int = -10
const SKY_STOPS: Array = [[0.0, "sky_top"], [0.45, "sky_mid"], [0.74, "sky_low"], [1.0, "sky_horizon"]]
const BUBBLES: int = 14
const FIREFLIES: int = 16
const STARS: int = 110
const TWINKLERS: int = 12
const STAR_FREE := Rect2(370, 60, 540, 480)   # titles and panels sit here: a star reads as a dot in the text
const SUN := Vector2(1090, 110)   # the sun by day, the moon's glow by night
const WATER_TOP: float = 668.0   # the bay's far edge; the near hill covers its foot
const GLINTS: int = 26
const RAYS: int = 11
const BOKEH: int = 16
const BOKEH_FREE := Rect2(260, 40, 760, 620)   # wider than STAR_FREE: also the title's candies and the board
# Lens flare: discs in a line that drops from the sun, down the right edge so it misses the middle.
const FLARE_AXIS := Vector2(-0.12, 0.9928)
const GHOSTS: Array = [
	{"along": 100.0, "r": 13.0, "token": "sparkle", "a": 0.55},
	{"along": 172.0, "r": 36.0, "token": "aurora_blue", "a": 0.17},
	{"along": 226.0, "r": 8.0, "token": "sun", "a": 0.70},
	{"along": 318.0, "r": 54.0, "token": "aurora_green", "a": 0.13},
	{"along": 392.0, "r": 21.0, "token": "sparkle", "a": 0.26},
]

static var _glow: ImageTexture
static var _bubble: ImageTexture
static var _bubble_img: Image
static var _bead_img: Image
static var _bokeh_tex: ImageTexture
static var _ring: ImageTexture
static var _aurora_triangles := PackedInt32Array()

var dolphins: AeroDolphins
var _still: Node2D
var _moving: Node2D
var _time: float = 0.0
var _bubbles: Array = []      # [{x, y, r, speed, sway, phase}]
var _fireflies: Array = []    # [{home, reach, phase, rate}]
var _stars: Array = []        # [{pos, r, a}]
var _rays: Array = []         # [{angle, length, width, a}]
var _bokeh: Array = []        # [{pos, r, a}]
var _star_shape: CandyArt.Shape   # every star as one triangle list, built once (#471)


func _init() -> void:
	layer = LAYER
	_scatter()
	_scatter_flare()
	_still = Node2D.new()
	_still.draw.connect(_draw_still)
	add_child(_still)
	dolphins = AeroDolphins.new()   # out in the bay: bubbles and fireflies pass in front
	add_child(dolphins)
	_moving = Node2D.new()
	_moving.draw.connect(_draw_moving)
	add_child(_moving)


func _ready() -> void:
	AeroTheme.mood_changed.connect(_on_mood_changed)


func _process(delta: float) -> void:
	if Settings.reduce_motion():
		return   # the sky stands still
	_time += delta
	_moving.queue_redraw()


func _on_mood_changed(_mood: String) -> void:
	_still.queue_redraw()
	_moving.queue_redraw()


# Same scene every time: its own generator, so gameplay's random numbers are
# never touched.
func _scatter() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 298
	for i in range(BUBBLES):
		_bubbles.append({
			"x": SIZE.x * (i + rng.randf()) / BUBBLES, "y": rng.randf(),
			"r": lerpf(8.0, 44.0, pow(rng.randf(), 1.6)), "speed": rng.randf_range(14.0, 34.0),
			"sway": rng.randf_range(6.0, 22.0), "phase": rng.randf() * TAU})
	for i in range(FIREFLIES):
		_fireflies.append({
			"home": Vector2(SIZE.x * (i + rng.randf()) / FIREFLIES, rng.randf_range(560.0, 760.0)),
			"reach": Vector2(rng.randf_range(20.0, 60.0), rng.randf_range(12.0, 36.0)),
			"phase": rng.randf() * TAU, "rate": rng.randf_range(0.25, 0.6)})
	for i in range(STARS):
		var star: Dictionary = {
			"pos": Vector2(rng.randf() * SIZE.x, pow(rng.randf(), 1.4) * 520.0),
			"r": rng.randf_range(0.7, 1.9), "a": rng.randf_range(0.35, 0.95)}
		if not STAR_FREE.has_point(star.pos):
			_stars.append(star)


# Rays and bokeh round the sun, from a second generator so that nothing placed
# above moves. Both keep out of the middle.
func _scatter_flare() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 424
	for i in range(RAYS):
		var angle: float = TAU * (i + rng.randf_range(-0.3, 0.3)) / RAYS
		var length: float = rng.randf_range(230.0, 420.0)
		while STAR_FREE.has_point(SUN + Vector2.from_angle(angle) * length):
			length -= 10.0
		_rays.append({"angle": angle, "length": length, "width": rng.randf_range(0.045, 0.11), "a": rng.randf_range(0.55, 1.0)})
	for attempt in range(600):
		if _bokeh.size() == BOKEH:
			break
		var c: Dictionary = {
			"pos": Vector2(rng.randf_range(880.0, 1275.0), rng.randf_range(8.0, 450.0)),
			"r": lerpf(9.0, 44.0, pow(rng.randf(), 1.5)), "a": rng.randf_range(0.5, 1.0)}
		# Not in the middle, not over the sun itself, and not heaped on each other.
		if BOKEH_FREE.grow(c.r).has_point(c.pos) or c.pos.distance_to(SUN) < c.r + 40.0:
			continue
		if _bokeh.all(func(o: Dictionary) -> bool: return o.pos.distance_to(c.pos) > (o.r + c.r) * 0.75):
			_bokeh.append(c)


static func ghost_position(ghost: Dictionary) -> Vector2:
	return SUN + FLARE_AXIS * float(ghost.along)


# --- Still layer ------------------------------------------------------------

func _draw_still() -> void:
	for i in range(SKY_STOPS.size() - 1):
		var y0: float = SKY_STOPS[i][0] * SIZE.y
		var y1: float = SKY_STOPS[i + 1][0] * SIZE.y
		var a: Color = AeroTheme.color(SKY_STOPS[i][1])
		var b: Color = AeroTheme.color(SKY_STOPS[i + 1][1])
		_still.draw_polygon(PackedVector2Array([Vector2(0, y0), Vector2(SIZE.x, y0), Vector2(SIZE.x, y1), Vector2(0, y1)]),
				PackedColorArray([a, a, b, b]))
	# Sun or moon glow, top right.
	_blob(_still, SUN, 420.0, Color(AeroTheme.color("sun"), 0.38))
	_blob(_still, SUN, 130.0, Color(AeroTheme.color("sun"), 0.75))
	_draw_flare()
	if AeroTheme.mood == AeroStyle.NIGHT:
		if _star_shape == null:
			_star_shape = CandyArt.Shape.new()
			for s in _stars:
				_star_shape.circle(s.pos, s.r, Color(AeroTheme.color("star"), s.a), true)
		_star_shape.draw(_still.get_canvas_item())
	_draw_hill("hill_far", 650.0, 34.0, 0.0052, 0.6)
	_draw_water()
	_draw_hill("hill_near", 718.0, 26.0, 0.0043, 2.7)


# Light rays, a halo and a streak through the sun, bokeh, and the lens's ghosts.
# All still, so drawn with the sky. Fainter at night, where light on dark shows more.
func _draw_flare() -> void:
	var dim: float = 0.6 if AeroTheme.mood == AeroStyle.NIGHT else 1.0
	var sun: Color = AeroTheme.color("sun")
	_draw_rays(Color(sun, 0.34 * dim))
	_draw_disc(ring_texture(), SUN, 150.0, Color(sun, 0.20 * dim))
	_still.draw_texture_rect(_glow, Rect2(SUN - Vector2(175.0, 6.0), Vector2(350.0, 12.0)), false, Color(sun, 0.70 * dim))
	for c in _bokeh:
		_draw_disc(bokeh_texture(), c.pos, c.r, Color(sun, 0.26 * c.a * dim))
	for g in GHOSTS:
		_draw_disc(bokeh_texture(), ghost_position(g), g.r, Color(AeroTheme.color(g.token), g.a * dim))


# Soft wedges: brightest along the middle of each, gone at its sides and tip.
func _draw_rays(c: Color) -> void:
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for ray in _rays:
		var along: Vector2 = Vector2.from_angle(ray.angle) * ray.length
		var side: Vector2 = along.orthogonal() * ray.width
		var k: int = pts.size()
		# sun, one side, middle, other side, tip
		pts.append_array([SUN, SUN + along * 0.6 + side, SUN + along * 0.5, SUN + along * 0.6 - side, SUN + along])
		var lit: float = c.a * ray.a
		cols.append_array([Color(c, lit), Color(c, 0.0), Color(c, lit * 0.6), Color(c, 0.0), Color(c, 0.0)])
		for n in [0, 1, 2, 0, 2, 3, 1, 4, 2, 2, 4, 3]:
			idx.append(k + n)
	RenderingServer.canvas_item_add_triangle_array(_still.get_canvas_item(), idx, pts, cols)


func _draw_disc(tex: Texture2D, at: Vector2, r: float, c: Color) -> void:
	_still.draw_texture_rect(tex, Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, c)


# A strip of clear water: paler far off, deeper near, with soft glints of light on it.
func _draw_water() -> void:
	var far: Color = AeroTheme.color("water_top")
	var deep: Color = AeroTheme.color("water_low")
	var glint: Color = AeroTheme.color("water_glint")
	var mid: float = WATER_TOP + 32.0
	_still.draw_polygon(PackedVector2Array([Vector2(0, WATER_TOP), Vector2(SIZE.x, WATER_TOP), Vector2(SIZE.x, mid), Vector2(0, mid)]),
			PackedColorArray([far, far, deep, deep]))
	_still.draw_rect(Rect2(0, mid, SIZE.x, SIZE.y - mid), deep)
	_still.draw_line(Vector2(0, WATER_TOP), Vector2(SIZE.x, WATER_TOP), Color(glint, glint.a * 0.6), 1.5, true)
	for i in range(GLINTS):   # a fixed scatter: no random numbers
		var at := Vector2(fposmod(i * 791.0, SIZE.x), WATER_TOP + 5.0 + fposmod(i * 11.0, 34.0))
		_still.draw_texture_rect(glow_texture(), Rect2(at, Vector2(34.0 + fposmod(i * 29.0, 50.0), 5.0)), false, glint)


func _draw_hill(token: String, base: float, height: float, freq: float, phase: float) -> void:
	var ridge := PackedVector2Array()
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	for i in range(41):
		var x: float = SIZE.x * i / 40.0
		ridge.append(Vector2(x, base - height * sin(x * freq + phase)))
		pts.append_array([ridge[i], Vector2(x, SIZE.y)])
		cols.append_array([AeroTheme.color(token + "_top"), AeroTheme.color(token + "_low")])
		if i > 0:
			var k: int = i * 2
			idx.append_array([k - 2, k - 1, k, k, k - 1, k + 1])
	RenderingServer.canvas_item_add_triangle_array(_still.get_canvas_item(), idx, pts, cols)
	_still.draw_polyline(ridge, AeroTheme.color("hill_rim"), 2.0, true)


# --- Moving layer -----------------------------------------------------------

func _draw_moving() -> void:
	if AeroTheme.mood == AeroStyle.NIGHT:
		_draw_aurora(170.0, 80.0, Color(AeroTheme.color("aurora_green"), 0.36), 0.0)
		_draw_aurora(235.0, 60.0, Color(AeroTheme.color("aurora_blue"), 0.30), 2.1)
		for i in range(TWINKLERS):
			var s: Dictionary = _stars[i]
			_blob(_moving, s.pos, 9.0, Color(1, 1, 1, 0.45 + 0.45 * sin(_time * 1.7 + i * 2.3)))
		for f in _fireflies:
			var at: Vector2 = f.home + Vector2(sin(_time * f.rate + f.phase), cos(_time * f.rate * 1.3 + f.phase)) * f.reach
			var lit: float = clampf(0.5 + 0.6 * sin(_time * 1.4 + f.phase * 3.0), 0.0, 1.0)
			_blob(_moving, at, 15.0, Color(AeroTheme.color("firefly"), 0.55 * lit))
			_blob(_moving, at, 5.0, Color(AeroTheme.color("firefly_core"), 0.95 * lit))
		return
	for b in _bubbles:
		var at: Vector2 = bubble_position(b, _time)
		_moving.draw_texture_rect(bubble_texture(), Rect2(at - Vector2.ONE * b.r, Vector2.ONE * b.r * 2.0), false)


# Bubbles rise, sway, and come back in at the bottom.
static func bubble_position(b: Dictionary, time: float) -> Vector2:
	var span: float = SIZE.y + b.r * 2.0
	var y: float = SIZE.y + b.r - fposmod(b.y * span + time * b.speed, span)
	return Vector2(b.x + sin(time * 0.6 + b.phase) * b.sway, y)


func _draw_aurora(y: float, height: float, c: Color, phase: float) -> void:
	const STEPS: int = 32
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	for i in range(STEPS + 1):
		var u: float = float(i) / STEPS
		var mid: float = y + 46.0 * sin(u * 5.0 + _time * 0.22 + phase) + 16.0 * sin(u * 13.0 - _time * 0.35)
		var strength: float = sin(u * PI) * (0.65 + 0.35 * sin(u * 9.0 + _time * 0.5 + phase))
		for part in [[-height, 0.0], [0.0, 1.0], [height * 0.35, 0.0]]:
			pts.append(Vector2(u * SIZE.x, mid + part[0]))
			cols.append(Color(c, c.a * strength * part[1]))
	if _aurora_triangles.is_empty():   # the same every frame: only the points move
		for i in range(STEPS):
			var k: int = i * 3
			for row in [k, k + 1]:
				_aurora_triangles.append_array([row, row + 1, row + 3, row + 1, row + 4, row + 3])
	RenderingServer.canvas_item_add_triangle_array(_moving.get_canvas_item(), _aurora_triangles, pts, cols)


# --- Textures, made once ----------------------------------------------------

func _blob(on: Node2D, at: Vector2, r: float, c: Color) -> void:
	on.draw_texture_rect(glow_texture(), Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, c)


static func glow_texture() -> ImageTexture:
	if _glow == null:
		_glow = ImageTexture.create_from_image(_disc(48, func(p: Vector2) -> Color:
			return Color(1, 1, 1, pow(maxf(0.0, 1.0 - p.length()), 2.0))))
	return _glow


# An out-of-focus light: a flat pale disc, a little brighter towards its soft edge.
static func bokeh_texture() -> ImageTexture:
	if _bokeh_tex == null:
		_bokeh_tex = ImageTexture.create_from_image(_disc(64, func(p: Vector2) -> Color:
			var d: float = p.length()
			return Color(1, 1, 1, (0.6 + 0.4 * pow(d, 4.0)) * clampf((1.0 - d) * 7.0, 0.0, 1.0))))
	return _bokeh_tex


static func ring_texture() -> ImageTexture:
	if _ring == null:
		_ring = ImageTexture.create_from_image(_disc(128, func(p: Vector2) -> Color:
			return Color(1, 1, 1, pow(maxf(0.0, 1.0 - absf(p.length() - 0.86) / 0.13), 2.0))))
	return _ring


static func bubble_texture() -> ImageTexture:
	if _bubble == null:
		_bubble = ImageTexture.create_from_image(bubble_image())
	return _bubble


static func bubble_image() -> Image:
	if _bubble_img == null:
		_bubble_img = _disc(88, func(p: Vector2) -> Color:
			var d: float = p.length()
			var a: float = 0.06 + 0.55 * pow(d, 7.0)
			a += 0.75 * pow(maxf(0.0, 1.0 - (p - Vector2(-0.36, -0.42)).length() / 0.30), 1.5)
			a += 0.25 * pow(maxf(0.0, 1.0 - (p - Vector2(0.38, 0.46)).length() / 0.26), 1.5)
			return Color(1, 1, 1, clampf(a, 0.0, 1.0) * clampf((1.0 - d) * 20.0, 0.0, 1.0)))
	return _bubble_img


# A small solid droplet with a highlight (AeroFx).
static func bead_image() -> Image:
	if _bead_img == null:
		_bead_img = _disc(24, func(p: Vector2) -> Color:
			var lit: float = 0.72 + 0.28 * maxf(0.0, 1.0 - (p - Vector2(-0.3, -0.35)).length() / 0.5)
			return Color(lit, lit, lit, clampf((1.0 - p.length()) * 6.0, 0.0, 1.0)))
	return _bead_img


# A size x size image; `shade` gets each pixel's place in the unit disc.
static func _disc(size: int, shade: Callable) -> Image:
	var img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	for y in range(size):
		for x in range(size):
			img.set_pixel(x, y, shade.call((Vector2(x, y) + Vector2(0.5, 0.5)) / (size * 0.5) - Vector2.ONE))
	return img

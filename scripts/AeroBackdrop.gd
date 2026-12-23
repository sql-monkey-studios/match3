class_name AeroBackdrop
extends CanvasLayer

# The animated sky behind a converted screen (#366): hills and rising bubbles by
# day; stars, aurora and fireflies by night. Add one as a child of the screen and
# drop the flat background. It follows AeroTheme's mood by itself.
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

static var _glow: ImageTexture
static var _bubble: ImageTexture
static var _bubble_img: Image
static var _bead_img: Image

var _still: Node2D
var _moving: Node2D
var _time: float = 0.0
var _bubbles: Array = []      # [{x, y, r, speed, sway, phase}]
var _fireflies: Array = []    # [{home, reach, phase, rate}]
var _stars: Array = []        # [{pos, r, a}]


func _init() -> void:
	layer = LAYER
	_scatter()
	_still = Node2D.new()
	_still.draw.connect(_draw_still)
	add_child(_still)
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
	_blob(_still, Vector2(1090, 110), 420.0, Color(AeroTheme.color("sun"), 0.38))
	_blob(_still, Vector2(1090, 110), 130.0, Color(AeroTheme.color("sun"), 0.75))
	if AeroTheme.mood == AeroStyle.NIGHT:
		for s in _stars:
			_still.draw_circle(s.pos, s.r, Color(AeroTheme.color("star"), s.a), true, -1.0, true)
	_draw_hill("hill_far", 650.0, 34.0, 0.0052, 0.6)
	_draw_hill("hill_near", 718.0, 26.0, 0.0043, 2.7)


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
	var idx := PackedInt32Array()
	for i in range(STEPS + 1):
		var u: float = float(i) / STEPS
		var mid: float = y + 46.0 * sin(u * 5.0 + _time * 0.22 + phase) + 16.0 * sin(u * 13.0 - _time * 0.35)
		var strength: float = sin(u * PI) * (0.65 + 0.35 * sin(u * 9.0 + _time * 0.5 + phase))
		for part in [[-height, 0.0], [0.0, 1.0], [height * 0.35, 0.0]]:
			pts.append(Vector2(u * SIZE.x, mid + part[0]))
			cols.append(Color(c, c.a * strength * part[1]))
		if i < STEPS:
			var k: int = i * 3
			for row in [k, k + 1]:
				idx.append_array([row, row + 1, row + 3, row + 1, row + 4, row + 3])
	RenderingServer.canvas_item_add_triangle_array(_moving.get_canvas_item(), idx, pts, cols)


# --- Textures, made once ----------------------------------------------------

func _blob(on: Node2D, at: Vector2, r: float, c: Color) -> void:
	if _glow == null:
		_glow = ImageTexture.create_from_image(_disc(48, func(p: Vector2) -> Color:
			return Color(1, 1, 1, pow(maxf(0.0, 1.0 - p.length()), 2.0))))
	on.draw_texture_rect(_glow, Rect2(at - Vector2.ONE * r, Vector2.ONE * r * 2.0), false, c)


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

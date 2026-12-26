class_name AeroDolphins
extends Node2D

# A dolphin in the bay (#425): now and then one leaps out of the water beside the
# board, with a splash going out and coming back. By day blue-grey with a pale
# belly; at night a glowing shape. AeroBackdrop owns one.
#
# Cheap on purpose (web build): the dolphin and the two splashes are only moved
# while they show, never redrawn each frame (Godot draws them again when they
# reappear or the mood changes), and between leaps the node is hidden. Decoration
# only: nothing waits on it, it has its own random numbers, and Reduce motion stops
# the leaps.

const LINE: float = 686.0   # where it leaves the water and comes back: above the near hill
const LEAD: float = 0.16    # how much of the leap's curve carries on under water at each end
# Open water either side of the board: a leap starts and ends inside one of these.
const LANES: Array = [Vector2(40.0, 268.0), Vector2(1012.0, 1240.0)]
const SPAN := Vector2(130.0, 170.0)
const HEIGHT := Vector2(80.0, 115.0)
const LEAP_TIME: float = 1.4      # seconds from u 0 to u 1
const SPLASH_OUT: float = -0.09   # u at which the beak breaks the water
const SPLASH_IN: float = 0.91     # and goes back in
const SPLASH_TIME: float = 0.6
const END: float = 2.1            # seconds: the leap and its second splash are over
const FIRST_WAIT: float = 2.5
const WAIT := Vector2(6.0, 14.0)  # seconds from one leap to the next

# The dolphin, facing right, about 95 px long, the middle of its body at (0, 0):
# one outline from the beak over the back fin, round the flukes and the flipper.
const SHAPE: Array = [
	Vector2(45, 2), Vector2(33, -1), Vector2(29, -5), Vector2(22, -10), Vector2(12, -13), Vector2(6, -13.5),
	Vector2(0, -20), Vector2(-8, -26), Vector2(-14, -27), Vector2(-9, -21), Vector2(-8, -12),
	Vector2(-18, -8), Vector2(-28, -2), Vector2(-36, 4),
	Vector2(-42, 0), Vector2(-50, -3), Vector2(-47, 4), Vector2(-43, 8), Vector2(-47, 13), Vector2(-50, 20), Vector2(-42, 17), Vector2(-35, 10),
	Vector2(-24, 8), Vector2(-10, 9), Vector2(0, 9.5),
	Vector2(-4, 17), Vector2(-9, 23), Vector2(-2, 21), Vector2(8, 15), Vector2(13, 8.5),
	Vector2(24, 6.5), Vector2(32, 4), Vector2(44, 3.5),
]
const BELLY: Array = [
	Vector2(44, 3.2), Vector2(32, 3.8), Vector2(24, 6.3), Vector2(13, 8.3), Vector2(0, 9.2), Vector2(-10, 8.7),
	Vector2(-24, 7.6), Vector2(-10, 4), Vector2(6, 3), Vector2(20, 2), Vector2(33, 1.6),
]
const EYE := Vector2(25.0, -3.5)
# Where a splash throws its drops, from the point on the water.
const SPRAY: Array = [Vector2(-25, -11), Vector2(-16, -24), Vector2(-5, -31), Vector2(6, -27), Vector2(17, -20), Vector2(27, -9)]

var body: Node2D
var _splashes: Array = []      # [going out, coming back]
var _rng := RandomNumberGenerator.new()
var _leap: Dictionary = {}
var _clock: float = -FIRST_WAIT   # seconds into the leap; negative while waiting for it


func _init() -> void:
	_rng.randomize()   # each screen builds its own backdrop: not the same leaps each time
	_leap = make_leap(_rng)
	visible = false
	var air := Control.new()   # cuts the dolphin off at the water line
	air.clip_contents = true
	air.size = Vector2(AeroBackdrop.SIZE.x, LINE)
	air.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(air)
	body = Node2D.new()
	body.draw.connect(_draw_dolphin)
	air.add_child(body)
	for i in range(2):
		var splash := Node2D.new()
		splash.draw.connect(_draw_splash.bind(splash))
		add_child(splash)
		_splashes.append(splash)


func _ready() -> void:
	AeroTheme.mood_changed.connect(_on_mood_changed)


func _process(delta: float) -> void:
	advance(delta)


# Moves the clock on and puts the dolphin and its splashes where they belong.
# Hidden while there is no leap.
func advance(delta: float) -> void:
	if Settings.reduce_motion():
		if _clock >= 0.0:
			_rest()   # switched on mid-leap: that leap is gone, not paused
		visible = false
		return
	_clock += delta
	if _clock >= END:
		_rest()
	visible = _clock >= 0.0
	if not visible:
		return
	var u: float = _clock / LEAP_TIME - LEAD
	body.visible = u <= 1.0 + LEAD
	var heading := Vector2(_leap.to - _leap.from, -float(_leap.height) * 4.0 * (1.0 - 2.0 * u)).normalized()
	# Nose along the curve, belly down whichever way it leaps.
	body.transform = Transform2D(heading, heading.rotated(PI * 0.5) * signf(heading.x), leap_position(_leap, u))
	_pose_splash(_splashes[0], _leap.from, (u - SPLASH_OUT) * LEAP_TIME)
	_pose_splash(_splashes[1], _leap.to, (u - SPLASH_IN) * LEAP_TIME)


func _rest() -> void:
	_clock = END - _rng.randf_range(WAIT.x, WAIT.y)
	_leap = make_leap(_rng)


# A splash spreads, rises and falls back as it fades: only its transform moves.
func _pose_splash(splash: Node2D, x: float, since: float) -> void:
	var s: float = since / SPLASH_TIME
	splash.visible = s >= 0.0 and s < 1.0
	if splash.visible:
		splash.position = Vector2(x, LINE)
		splash.scale = Vector2(0.5 + 0.75 * s, 0.35 + 0.65 * sin(PI * s))
		splash.modulate.a = 1.0 - s * s


func _on_mood_changed(_mood: String) -> void:
	body.queue_redraw()
	for splash in _splashes:
		splash.queue_redraw()


func _draw_dolphin() -> void:
	if AeroTheme.mood == AeroStyle.NIGHT:
		body.draw_texture_rect(AeroBackdrop.glow_texture(), Rect2(-88.0, -52.0, 176.0, 104.0), false, AeroTheme.color("dolphin_glow"))
	var outline := PackedVector2Array(SHAPE)
	body.draw_colored_polygon(outline, AeroTheme.color("dolphin"))
	var belly := PackedVector2Array(BELLY)
	body.draw_colored_polygon(belly, AeroTheme.color("dolphin_belly"))
	belly.append(belly[0])
	body.draw_polyline(belly, AeroTheme.color("dolphin_belly"), 1.0, true)   # smooths the fill's edge
	outline.append(outline[0])
	body.draw_polyline(outline, AeroTheme.color("dolphin_edge"), 1.5, true)
	body.draw_circle(EYE, 1.8, AeroTheme.color("dolphin_eye"), true, -1.0, true)


# A flat ring on the water and a fan of drops with their trails.
func _draw_splash(on: Node2D) -> void:
	var c: Color = AeroTheme.color("splash")
	var ring := PackedVector2Array()
	for i in range(25):
		ring.append(Vector2(cos(TAU * i / 24.0) * 30.0, sin(TAU * i / 24.0) * 5.0))
	on.draw_polyline(ring, c, 1.5, true)
	for tip in SPRAY:
		on.draw_line(tip * 0.3, tip * 0.8, Color(c, c.a * 0.6), 2.0, true)
		on.draw_circle(tip, 2.2, c, true, -1.0, true)


# One leap: where it leaves the water, where it comes back, and how high it goes.
static func make_leap(rng: RandomNumberGenerator) -> Dictionary:
	var lane: Vector2 = LANES[rng.randi() % LANES.size()]
	var span: float = rng.randf_range(SPAN.x, SPAN.y)
	var left: float = rng.randf_range(lane.x, lane.y - span)
	var back: bool = rng.randf() < 0.5
	return {"from": left + span if back else left, "to": left if back else left + span,
			"height": rng.randf_range(HEIGHT.x, HEIGHT.y)}


# A parabola: u 0 leaves the water line, 1 comes back to it; outside that it is under water.
static func leap_position(leap: Dictionary, u: float) -> Vector2:
	return Vector2(lerpf(leap.from, leap.to, u), LINE - float(leap.height) * 4.0 * u * (1.0 - u))

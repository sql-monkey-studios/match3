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

# --- Super candy state ------------------------------------------------------
# A super candy is a powerup tile spawned when the player makes a match of a
# shape they own a joker for (4-in-a-row, 5-in-a-row, intersection, square).
# Visually: the normal shape is drawn on top of a glowing pulsing ring. When
# the super candy is itself matched (in any 3+ match), its effects list is
# dispatched by Board. The art overhaul will replace the ring with themed
# art — for now the ring is the sole visual distinction.
var is_super: bool = false
var shape_type: String = ""     # "4", "5+", "intersection", "square"
var effects: Array = []         # joker ids attached to this super candy

# --- Shiny candy state ------------------------------------------------------
# Spawned by the Shiny Candy passive joker (~12% chance per newly spawned tile).
# Visual: a small gold sparkle in the corner + faint warm tint on the shape.
# When the tile is scored in a match wave, Board._grant_shiny_gold awards +5g
# per shiny cell. Shiny is purely cosmetic/economic — it doesn't affect
# match detection or shape classification.
var is_shiny: bool = false

# --- Charged state ----------------------------------------------------------
# A charged candy fires chain lightning when it pops (#185, see Lightning.gd and
# Board._lightning_origins). It matches and scores like any candy. Visual: a
# small flickering zig-zag spark in the top-left corner (shiny's sparkle is
# top-right). Kept by mark_super, cleared by set_bomb(true) / set_cotton_candy(true).
var is_charged: bool = false


func set_charged(on: bool) -> void:
	if is_charged == on:
		return
	is_charged = on
	_refresh_process()
	queue_redraw()


# --- Glass state -------------------------------------------------------------
# A glass shell on a plain candy (#122): it swaps, matches and falls like the
# candy, scores x2 and shatters into shards when popped (Glass.gd, Board). Visual:
# a clear pane with two glints over the shape. Never on a super, wildcard, stone,
# bomb or cotton candy: becoming any of those drops the shell.
var is_glass: bool = false


func set_glass(on: bool) -> void:
	if on and (is_super or is_wildcard or is_stone or is_bomb or is_cotton_candy):
		return
	if is_glass == on:
		return
	is_glass = on
	queue_redraw()


# True when some state needs _process to keep redrawing (pulses, sparkles).
func _wants_process() -> bool:
	return is_super or is_shiny or is_cotton_candy or is_bomb or is_wildcard or is_selected or is_charged


func _refresh_process() -> void:
	set_process(_wants_process())


# --- Cotton candy state -----------------------------------------------------
# Cotton candy tiles are obstacles that cannot be matched directly. They are
# destroyed when an adjacent match clears a neighboring cell. Used by the
# "cotton_candy" win condition — destroy a target count per round.
# When true, normal shape rendering is suppressed and swaps involving this
# tile are rejected by Board.
var is_cotton_candy: bool = false


func set_cotton_candy(on: bool) -> void:
	if is_cotton_candy == on:
		return
	is_cotton_candy = on
	if on:
		is_charged = false   # a tile that becomes an obstacle drops its charge
		is_glass = false
	_refresh_process()
	queue_redraw()


# --- Bomb state -------------------------------------------------------------
# Bomb tiles fall with gravity but cannot be matched or swapped. Each player
# swap decrements bomb_timer; at 0 the bomb detonates. Reaching the bottom row
# defuses the bomb. Normal shape rendering is suppressed when is_bomb is true.
var is_bomb: bool = false
var bomb_timer: int = 0


func set_bomb(on: bool, timer: int = 5) -> void:
	is_bomb = on
	bomb_timer = timer
	if on:
		is_charged = false   # a tile that becomes an obstacle drops its charge
		is_glass = false
	_refresh_process()
	queue_redraw()


# --- Stone state ------------------------------------------------------------
# A stone is a solid block (#116). It falls and freezes with gravity like any
# candy, but it can't be swapped or matched (BoardMatcher._is_matchable) and
# nothing can recolor it. It cracks once per match wave that clears a candy next
# to it (or blasts it directly) and breaks when its hit points run out; Board
# owns that rule (Board._hit_stones). stone_max is the tile's starting toughness
# (1 to 3), so the look can show how many hits it has taken.
const STONE_MAX_HP: int = 3
var is_stone: bool = false
var stone_hp: int = 0
var stone_max: int = 0


func set_stone(on: bool, hp: int = 1) -> void:
	is_stone = on
	if on:
		stone_max = clampi(hp, 1, STONE_MAX_HP)
		stone_hp = stone_max
		# A tile that becomes an obstacle drops every candy-only state.
		is_charged = false
		is_glass = false
		is_shiny = false
		is_super = false
		is_wildcard = false
		is_cotton_candy = false
		is_bomb = false
		shape_type = ""
		effects.clear()
	else:
		stone_hp = 0
		stone_max = 0
	_refresh_process()
	queue_redraw()


# Restore a stone at a given damage state (save/load). hp is clamped to 1..max.
func set_stone_state(hp: int, max_hp: int) -> void:
	set_stone(true, max_hp)
	stone_hp = clampi(hp, 1, stone_max)
	queue_redraw()


# Take one hit. Returns true when the stone is spent (hp reached 0).
func hit_stone() -> bool:
	stone_hp = maxi(0, stone_hp - 1)
	queue_redraw()
	return stone_hp <= 0


# --- Wildcard state ---------------------------------------------------------
# Wildcards count as any color in match detection — see BoardMatcher's run
# scanner, which lets wildcards extend a run without setting its color.
# Placed only via the "Wildcard Candy" shop consumable; never spawns naturally.
# Falls with gravity normally, persists until matched. Underlying `type` is
# left set to whatever it was when converted (unused for matching, but kept so
# serialize/deserialize survives a round-trip without special-casing).
var is_wildcard: bool = false


func set_wildcard(on: bool) -> void:
	if is_wildcard == on:
		return
	is_wildcard = on
	if on:
		is_glass = false
	_refresh_process()
	queue_redraw()


# --- Selection state --------------------------------------------------------
# Set by Board._set_highlight when this tile is the player's first-clicked
# (armed) swap source. Visual is a bright pulsing yellow box drawn last in
# _draw so it sits on top of every tile variant. Combined with a scale bump
# on the parent transform (see Board._set_highlight) to make selection
# unmistakable. Cleared on a successful or canceled swap.
var is_selected: bool = false


func set_selected(on: bool) -> void:
	if is_selected == on:
		return
	is_selected = on
	_refresh_process()
	queue_redraw()


func tick_bomb() -> void:
	bomb_timer -= 1
	queue_redraw()


func set_type(t: int) -> void:
	type = t
	queue_redraw()


# Convert this tile into a super candy. Called by Board right after a
# shape match is detected (one of the matched tiles survives as the
# super candy; the others are destroyed normally).
#
# Super candies are also wildcards in match detection (`is_wildcard = true`)
# so they can extend any adjacent color's line — see _draw for the visual
# precedence note. The underlying `type` field stays meaningful for rendering
# (color + shape inside the glow ring) but is ignored by BoardMatcher.
func mark_super(shape: String, effect_ids: Array) -> void:
	is_super = true
	is_wildcard = true
	is_glass = false
	shape_type = shape
	effects = effect_ids.duplicate()
	set_process(true)              # wake pulse animation
	queue_redraw()


# Clear super candy state. Provided for symmetry; Board currently destroys
# super candies on activation rather than demoting them.
func clear_super() -> void:
	is_super = false
	is_wildcard = false
	shape_type = ""
	effects.clear()
	_refresh_process()
	queue_redraw()


# Shiny on/off. Processing is enabled when either is_super OR is_shiny is true
# so the gold sparkle animates.
func set_shiny(s: bool) -> void:
	if is_shiny == s:
		return
	is_shiny = s
	_refresh_process()
	queue_redraw()


func _ready() -> void:
	_refresh_process()


func _process(_delta: float) -> void:
	if _wants_process():
		queue_redraw()


func _draw() -> void:
	if is_stone:
		_draw_stone()
	elif is_bomb:
		_draw_bomb()
	elif is_cotton_candy:
		_draw_cotton_candy()
	# Super candies are also wildcards in match detection (see mark_super) and
	# render as such: the rainbow wedges replace the colored shape glyph, with
	# the super glow ring drawn AROUND them so the tile still reads as "super."
	# Plain wildcards (player-placed via Wildcard Candy) render as wedges +
	# their own white halo. Super hover tooltip remains driven by is_super (see
	# Board._update_super_candy_hover) — visual change doesn't affect it.
	elif is_super:
		_draw_super_glow()
		_draw_wildcard_wedges()
	elif is_wildcard:
		_draw_wildcard()
	else:
		_draw_shape_of_type(type, COLORS[type])
		if _convert_t < 1.0:
			_draw_convert_effect()
		if is_glass:
			_draw_glass_shell()
		if is_shiny:
			_draw_shiny_sparkle()
		if RunData.blackout_color >= 0 and type == RunData.blackout_color:
			_draw_blackout_overlay()
	if is_charged:
		_draw_charged_spark()
	if is_selected:
		_draw_selection_ring()


# --- Super candy visual -----------------------------------------------------

func _draw_super_glow() -> void:
	# Gentle pulse — 2 Hz sine on ring alpha + radius.
	var t: float = Time.get_ticks_msec() / 1000.0
	var pulse: float = 0.5 + 0.5 * sin(t * 4.0)
	var alpha: float = 0.55 + 0.35 * pulse
	var radius: float = HALF * (1.18 + 0.04 * pulse)
	# Outer soft halo.
	draw_arc(Vector2.ZERO, radius * 1.12, 0.0, TAU, 32,
			Color(1.0, 0.92, 0.45, alpha * 0.35), 4.0, true)
	# Sharp inner ring.
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 32,
			Color(1.0, 0.88, 0.25, alpha), 3.0, true)


# Glass shell (#122): a clear, slightly oversized pane with a bright rim and two
# diagonal glints. The candy shape stays readable underneath. Lines and rects
# only (no glyphs), so it renders on web.
func _draw_glass_shell() -> void:
	var r: float = HALF * 1.07
	var pane := Rect2(-r, -r, r * 2.0, r * 2.0)
	draw_rect(pane, Color(0.80, 0.94, 1.0, 0.26))
	draw_rect(pane, Color(0.10, 0.20, 0.35, 0.75), false, 4.0)
	draw_rect(pane, Color(0.92, 0.98, 1.0, 0.95), false, 2.0)
	var glint := Color(1.0, 1.0, 1.0, 0.85)
	draw_line(Vector2(-r * 0.78, -r * 0.18), Vector2(-r * 0.18, -r * 0.78), glint, 3.5, true)
	draw_line(Vector2(-r * 0.74, r * 0.12), Vector2(r * 0.12, -r * 0.74), glint, 1.5, true)
	draw_line(Vector2(r * 0.36, r * 0.76), Vector2(r * 0.76, r * 0.36), glint, 2.0, true)


# Small gold sparkle in the top-right of the tile — clear enough to signal
# "shiny" at a glance, subtle enough not to hide the shape color. Gently
# pulses in opacity so it reads as special without distracting.
func _draw_shiny_sparkle() -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	var pulse: float = 0.5 + 0.5 * sin(t * 5.0)
	var alpha: float = 0.6 + 0.4 * pulse
	var center: Vector2 = Vector2(HALF * 0.62, -HALF * 0.62)
	# Four-point starburst: two crossed lines + a small dot in the middle.
	var arm: float = HALF * 0.26
	var col: Color = Color(1.0, 0.92, 0.35, alpha)
	draw_line(center + Vector2(-arm, 0), center + Vector2(arm, 0), col, 1.8, true)
	draw_line(center + Vector2(0, -arm), center + Vector2(0, arm), col, 1.8, true)
	draw_circle(center, 2.0, col)


# Small flickering zig-zag in the top-left corner: a dark outline under a bright
# electric-blue bolt, jumping between two shapes about 10 times a second. Lines
# only (no glyphs), so it renders on web.
func _draw_charged_spark() -> void:
	var step: int = int(Time.get_ticks_msec() / 90.0) % 2
	var alpha: float = 0.75 + 0.25 * float(step)
	var o: Vector2 = Vector2(-HALF * 0.86, -HALF * 0.86)
	var pts: PackedVector2Array
	if step == 0:
		pts = PackedVector2Array([Vector2(0.30, 0.0), Vector2(0.05, 0.50), Vector2(0.32, 0.46), Vector2(0.08, 1.0)])
	else:
		pts = PackedVector2Array([Vector2(0.34, 0.0), Vector2(0.10, 0.44), Vector2(0.28, 0.54), Vector2(0.04, 1.0)])
	for i in range(pts.size()):
		pts[i] = o + pts[i] * HALF * 0.78
	draw_polyline(pts, Color(0.05, 0.08, 0.25, 0.85), 4.5, true)
	draw_polyline(pts, Color(0.55, 0.95, 1.0, alpha), 2.2, true)


# --- Recolor animation (#320) -----------------------------------------------
# play_convert() is called when a joker recolors this tile (Magnet). The tile
# already holds its new type; for `duration` seconds the old shape fades out on
# top of it while a ring in the new color expands and fades, so the change reads
# as a conversion instead of a silent swap. Purely visual: no game state.
var _convert_t: float = 1.0           # 0..1 progress; 1.0 means not animating
var _convert_from: int = 0
var _convert_tween: Tween = null


func play_convert(from_type: int, duration: float) -> void:
	if from_type == type or not is_inside_tree() or duration <= 0.0:
		return
	if _convert_tween != null and _convert_tween.is_valid():
		_convert_tween.kill()
	_convert_from = from_type
	_set_convert_t(0.0)
	_convert_tween = create_tween()
	_convert_tween.tween_method(_set_convert_t, 0.0, 1.0, duration)


func is_converting() -> bool:
	return _convert_t < 1.0


func _set_convert_t(t: float) -> void:
	_convert_t = t
	queue_redraw()


func _draw_convert_effect() -> void:
	var t: float = _convert_t
	# Old shape fading out over the new one.
	_draw_shape_of_type(_convert_from, Color(COLORS[_convert_from], 1.0 - t))
	# Expanding ring in the new color, plus a white inner pulse.
	var nc: Color = COLORS[type]
	draw_arc(Vector2.ZERO, HALF * (1.0 + 0.7 * t), 0.0, TAU, 32,
			Color(nc, 0.9 * (1.0 - t)), 3.0, true)
	draw_arc(Vector2.ZERO, HALF * (0.6 + 0.5 * t), 0.0, TAU, 32,
			Color(1.0, 1.0, 1.0, 0.7 * (1.0 - t)), 2.0, true)


func _draw_shape_of_type(t: int, c: Color) -> void:
	match t:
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


# --- Selection ring ---------------------------------------------------------
# Bright pulsing yellow box drawn around the tile when armed as a swap source.
# Sits on top of every tile variant (drawn last in _draw). Combined with a
# scale bump on the parent Node2D (see Board._set_highlight), gives the
# selected tile an unmistakable focus state — players reported the prior
# 1.12× scale alone was too subtle.
func _draw_selection_ring() -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	var pulse: float = 0.5 + 0.5 * sin(t * 5.0)
	var r: float = HALF * 1.06
	var thick: float = 4.0
	# Outer soft glow.
	draw_rect(Rect2(-r - 2.0, -r - 2.0, (r + 2.0) * 2.0, (r + 2.0) * 2.0),
			Color(1.0, 0.95, 0.35, 0.28 + 0.18 * pulse), false, thick + 3.0)
	# Sharp inner ring.
	draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0),
			Color(1.0, 0.92, 0.20, 0.85 + 0.15 * pulse), false, thick)


# --- Blackout overlay -------------------------------------------------------
# Dark semi-transparent fill + X marks this color as unmatchable this round.
func _draw_blackout_overlay() -> void:
	draw_rect(Rect2(-HALF, -HALF, HALF * 2.0, HALF * 2.0), Color(0.0, 0.0, 0.0, 0.42))
	var col := Color(0.12, 0.12, 0.18, 0.88)
	var arm := HALF * 0.72
	draw_line(Vector2(-arm, -arm), Vector2(arm, arm), col, 3.5, true)
	draw_line(Vector2(arm, -arm), Vector2(-arm, arm), col, 3.5, true)


# --- Cotton candy visual ----------------------------------------------------
# Animated obstacle tile. Pulsing pink halo ring makes it read as "special"
# at a glance; the slowly rotating swirl gives the spun-sugar identity.
func _draw_cotton_candy() -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	var pulse: float = 0.5 + 0.5 * sin(t * 2.0)

	# Pulsing halo — two concentric arcs so it has soft depth.
	var halo_r: float = HALF * (1.06 + 0.04 * pulse)
	draw_arc(Vector2.ZERO, halo_r * 1.12, 0.0, TAU, 32,
			Color(1.0, 0.70, 0.88, 0.18 + 0.12 * pulse), 6.0, true)
	draw_arc(Vector2.ZERO, halo_r, 0.0, TAU, 32,
			Color(1.0, 0.80, 0.92, 0.55 + 0.25 * pulse), 2.5, true)

	# Rounded rect body.
	var pink: Color = Color(1.0, 0.62, 0.78)
	var r: float = HALF * 0.82
	var cr: float = HALF * 0.25
	draw_rect(Rect2(-(r - cr), -r, (r - cr) * 2.0, r * 2.0), pink)
	draw_rect(Rect2(-r, -(r - cr), r * 2.0, (r - cr) * 2.0), pink)
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			draw_circle(Vector2(sx * (r - cr), sy * (r - cr)), cr, pink)

	# Rotating swirl — one full revolution every ~5 s, 200° arc so it reads
	# as a sweep rather than a full ring, distinguishing it from the halo.
	var a0: float = fmod(t * 1.25, TAU)
	draw_arc(Vector2.ZERO, HALF * 0.32, a0, a0 + deg_to_rad(200), 14,
			Color(1.0, 0.92, 0.97, 0.75), 3.0, true)


# --- Bomb visual ------------------------------------------------------------
# Dark circular body with a countdown number. Pulses red when timer <= 2 to
# signal urgency. A short fuse line sticks up from the top.
func _draw_bomb() -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	var urgent: bool = bomb_timer <= 2
	var pulse: float = 0.5 + 0.5 * sin(t * (6.0 if urgent else 2.0))

	# Urgency halo — only when about to explode.
	if urgent:
		draw_circle(Vector2.ZERO, HALF * (1.15 + 0.06 * pulse), Color(1.0, 0.2, 0.1, 0.25 + 0.2 * pulse))

	# Bomb body — dark charcoal circle.
	draw_circle(Vector2.ZERO, HALF * 0.88, Color(0.18, 0.18, 0.22))
	# Rim highlight.
	draw_arc(Vector2.ZERO, HALF * 0.88, deg_to_rad(200), deg_to_rad(340), 16,
			Color(0.45, 0.45, 0.55, 0.6), 2.0, true)

	# Fuse — short line from the top of the body.
	var fuse_base: Vector2 = Vector2(HALF * 0.25, -HALF * 0.82)
	var fuse_tip: Vector2 = fuse_base + Vector2(HALF * 0.18, -HALF * 0.38)
	draw_line(fuse_base, fuse_tip, Color(0.85, 0.65, 0.25), 2.5, true)
	# Spark at tip — flickers when urgent.
	var spark_alpha: float = (0.7 + 0.3 * pulse) if urgent else 0.6
	draw_circle(fuse_tip, 3.5, Color(1.0, 0.85, 0.2, spark_alpha))

	# Countdown number centered on the body.
	var timer_str: String = str(bomb_timer)
	var num_color: Color = Color(1.0, 0.25, 0.1) if urgent else Color(1.0, 0.92, 0.92)
	draw_string(ThemeDB.fallback_font, Vector2(-8.0 if bomb_timer >= 10 else -5.0, 9.0),
			timer_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, num_color)


# --- Stone visual -----------------------------------------------------------
# Grey rounded block with a light top-left bevel. Each hit taken adds a crack
# line and darkens the face, so the stage reads at a glance: intact, cracked,
# badly cracked. Small pips along the bottom show hits left. Lines and rects
# only (no glyphs), so it renders on web.
func _draw_stone() -> void:
	var taken: int = clampi(stone_max - stone_hp, 0, STONE_MAX_HP - 1)
	var shade: float = 0.62 - 0.07 * float(taken)
	var body: Color = Color(shade, shade, shade + 0.04)
	var r: float = HALF * 0.9
	var cr: float = HALF * 0.22
	draw_rect(Rect2(-(r - cr), -r, (r - cr) * 2.0, r * 2.0), body)
	draw_rect(Rect2(-r, -(r - cr), r * 2.0, (r - cr) * 2.0), body)
	for sx: int in [-1, 1]:
		for sy: int in [-1, 1]:
			draw_circle(Vector2(sx * (r - cr), sy * (r - cr)), cr, body)
	# Bevel highlight on the top-left edges, shadow on the bottom-right.
	draw_line(Vector2(-r + cr, -r + 1.5), Vector2(r - cr, -r + 1.5), Color(1, 1, 1, 0.35), 3.0, true)
	draw_line(Vector2(-r + 1.5, -r + cr), Vector2(-r + 1.5, r - cr), Color(1, 1, 1, 0.25), 3.0, true)
	draw_line(Vector2(-r + cr, r - 1.5), Vector2(r - cr, r - 1.5), Color(0, 0, 0, 0.35), 3.0, true)
	draw_line(Vector2(r - 1.5, -r + cr), Vector2(r - 1.5, r - cr), Color(0, 0, 0, 0.30), 3.0, true)
	var crack: Color = Color(0.12, 0.12, 0.15, 0.95)
	if taken >= 1:
		draw_polyline(PackedVector2Array([
			Vector2(-HALF * 0.1, -HALF * 0.8), Vector2(HALF * 0.1, -HALF * 0.3),
			Vector2(-HALF * 0.15, HALF * 0.05), Vector2(HALF * 0.05, HALF * 0.45)]), crack, 2.5, true)
	if taken >= 2:
		draw_polyline(PackedVector2Array([
			Vector2(-HALF * 0.75, HALF * 0.2), Vector2(-HALF * 0.3, HALF * 0.1),
			Vector2(HALF * 0.1, HALF * 0.35), Vector2(HALF * 0.7, HALF * 0.15)]), crack, 2.5, true)
		draw_polyline(PackedVector2Array([
			Vector2(HALF * 0.1, -HALF * 0.3), Vector2(HALF * 0.55, -HALF * 0.55)]), crack, 2.0, true)
	for i in range(stone_hp):
		var px: float = (float(i) - float(stone_hp - 1) * 0.5) * HALF * 0.3
		draw_circle(Vector2(px, HALF * 0.68), 2.4, Color(0.95, 0.95, 0.95, 0.85))


# --- Wildcard visual --------------------------------------------------------
# Six rainbow wedges (one per candy color) rotated slowly inside a pulsing
# white halo. The hexagon outline echoes the standard hex tile so wildcards
# read as "candy-shaped" rather than "alien object." Distinct at a glance from
# super candy (yellow ring + rainbow wedges via _draw_wildcard_wedges) and
# shiny (gold sparkle corner).
func _draw_wildcard() -> void:
	var t: float = Time.get_ticks_msec() / 1000.0
	var pulse: float = 0.5 + 0.5 * sin(t * 3.0)
	# Outer halo — pulsing white glow. Supers skip this halo (the yellow super
	# glow already provides the outer ring) and reuse _draw_wildcard_wedges
	# directly for the interior.
	draw_arc(Vector2.ZERO, HALF * (1.18 + 0.05 * pulse), 0.0, TAU, 32,
			Color(1.0, 1.0, 1.0, 0.30 + 0.20 * pulse), 4.0, true)
	_draw_wildcard_wedges()


# Interior rainbow wedges + center dot + hex outline, no outer halo. Shared by
# the plain wildcard tile and the super-candy tile (which adds the yellow super
# glow on top instead of the white wildcard halo).
func _draw_wildcard_wedges() -> void:
	var t: float = Time.get_ticks_msec() / 1000.0

	# Rainbow wedges — six pie slices, each colored with one candy color,
	# rotating at ~12°/s so the whole tile reads as "all colors at once."
	var spin: float = t * deg_to_rad(12.0)
	var slice: float = TAU / 6.0
	for i in range(6):
		var a0: float = spin + i * slice
		var a1: float = a0 + slice + 0.005
		var pts: PackedVector2Array = PackedVector2Array()
		pts.append(Vector2.ZERO)
		var steps: int = 6
		for s in range(steps + 1):
			var a: float = a0 + (a1 - a0) * float(s) / float(steps)
			pts.append(Vector2(cos(a), sin(a)) * HALF)
		draw_colored_polygon(pts, COLORS[i])

	# White center dot — keeps the tile readable when the wedges blur together.
	draw_circle(Vector2.ZERO, HALF * 0.22, Color(1.0, 1.0, 1.0, 0.92))

	# Crisp dark hexagonal outline to define the tile boundary.
	var outline: PackedVector2Array = PackedVector2Array()
	for i in range(6):
		var angle: float = deg_to_rad(60.0 * i - 30.0)
		outline.append(Vector2(cos(angle), sin(angle)) * HALF)
	outline.append(outline[0])
	draw_polyline(outline, Color(0.10, 0.10, 0.14, 0.65), 2.0, true)

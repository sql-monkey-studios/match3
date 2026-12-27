extends Node2D
class_name Tile

# Each type has a distinct color AND shape for colorblind accessibility.
# Chosen with a colourblind simulation (#365): under protanopia, deuteranopia and
# tritanopia every pair stays apart (_test_candy_palette). A brighter lime turns
# into the orange under deuteranopia, so check there before changing one.
# After a change, regenerate the HUD icons: tools/gen_candy_icons.gd.
const COLORS: Array[Color] = [
	Color("3387e6"), # blue    — type 0: circle
	Color("ee7410"), # orange  — type 1: square
	Color("e13399"), # magenta — type 2: triangle
	Color("33e0e0"), # cyan    — type 3: diamond
	Color("f2e633"), # yellow  — type 4: cross
	Color("56b52a"), # lime    — type 5: hexagon
]

const HALF: float = CandyArt.HALF   # half-size of the drawable area (fits in 64px cell with padding)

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
	if on and (is_super or is_wildcard or is_stone or is_bomb or is_cotton_candy or is_virus):
		return
	if is_glass == on:
		return
	is_glass = on
	queue_redraw()


# --- Virus state -------------------------------------------------------------
# A Virus (#153) is a plain candy with spikes: it swaps, matches and falls like
# the candy, and when it pops Board gives its color to the candies next to it.
# The color is fixed: set_type to another one ends it. Never on a super, wildcard,
# stone, bomb, cotton candy or glass candy. Becoming a super, wildcard, stone, bomb
# or cotton candy ends it; a Virus takes no glass shell.
# Visual: spikes behind the candy and two dots on it. It stays still.
var is_virus: bool = false


func set_virus(on: bool) -> void:
	if on and (is_super or is_wildcard or is_stone or is_bomb or is_cotton_candy or is_glass):
		return
	if is_virus == on:
		return
	is_virus = on
	queue_redraw()


# --- Freeze state -----------------------------------------------------------
# Tile Freeze (#156) holds a candy's POSITION for FREEZE_SWAPS spent swaps: it
# can't be swapped, moved or shuffled, but still matches, scores and pops. Board
# owns those rules and counts the swaps down (Board._commit_move). Never on a
# stone, bomb or cotton candy: becoming any of those drops it. Visual: a clear
# ice pane with the swaps left. It stays still, so no per-frame work.
const FREEZE_SWAPS: int = 3
var freeze_left: int = 0


func is_frozen() -> bool:
	return freeze_left > 0


func set_freeze(swaps: int) -> void:
	var n: int = clampi(swaps, 0, FREEZE_SWAPS)
	if n > 0 and (is_stone or is_bomb or is_cotton_candy):
		return
	if freeze_left == n:
		return
	freeze_left = n
	queue_redraw()


# True when some part of the tile moves (pulses, sparkles, spins). Mirrors the
# precedence in _draw. A bomb is still until its timer is 2 or lower (#471).
func _wants_process() -> bool:
	if is_selected or is_charged:
		return true
	if is_stone:
		return false
	if is_bomb:
		return bomb_timer <= 2
	return is_cotton_candy or is_super or is_wildcard or is_shiny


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
		is_virus = false
		freeze_left = 0
	_refresh_process()
	queue_redraw()


# --- Bomb state -------------------------------------------------------------
# Bomb tiles fall with gravity and can be swapped, but never match. Each player
# swap decrements bomb_timer; at 0 the bomb detonates. Reaching the defuse zone
# (Board.minefield_defuse_top_row) defuses it. Normal shape rendering is
# suppressed when is_bomb is true.
var is_bomb: bool = false
var bomb_timer: int = 0


func set_bomb(on: bool, timer: int = 5) -> void:
	is_bomb = on
	bomb_timer = timer
	if on:
		is_charged = false   # a tile that becomes an obstacle drops its charge
		is_glass = false
		is_virus = false
		freeze_left = 0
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
		is_virus = false
		freeze_left = 0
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
		is_virus = false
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
	_refresh_process()
	queue_redraw()


func set_type(t: int) -> void:
	if t != type:
		is_virus = false   # a Virus has one color: any recolor ends it (#153)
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
	is_virus = false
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


# Moving parts only move: nothing is redrawn unless something they were drawn
# from has changed.
func _process(_delta: float) -> void:
	if not _wants_process():
		return
	if _drawn_from != _surroundings():
		queue_redraw()
	else:
		_animate()


func _draw() -> void:
	_clear_parts()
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
		if is_virus:
			_draw_virus_spikes()
		CandyArt.draw_candy(self, type, COLORS[type])
		if _convert_t < 1.0:
			_draw_convert_effect()
		if is_glass:
			_draw_glass_shell()
		var blackout: bool = RunData.blackout_color >= 0 and type == RunData.blackout_color
		if is_shiny:
			_draw_shiny_sparkle()
			if blackout:   # over the sparkle's gold
				_draw_blackout_overlay(_part("blackout", 13))
		elif blackout:
			_draw_blackout_overlay(get_canvas_item())
	if is_frozen():
		_draw_ice()
	if is_virus:
		_draw_virus_dots()   # over the ice, or a frozen Virus is hard to tell
	if is_charged:
		_draw_charged_spark()
	if is_selected:
		_draw_selection_ring()
	_drawn_from = _surroundings()
	_animate()


# --- Parts (#471) -----------------------------------------------------------
# The still part of a tile is drawn into the tile itself, once. Each moving part
# is a child canvas item, also drawn once, that _animate only turns, scales,
# fades or hides. _draw clears every part and fills the ones the state needs, so
# a part never outlives its state.
const _BEHIND: int = 10   # parts below this index are painted under the tile

var _rids: Dictionary = {}    # name -> RID, kept for reuse
var _live: Dictionary = {}    # name -> {"transform", "alpha", "visible"} of the parts in use
var _drawn_from: int = 0
static var _shapes: Dictionary = {}   # key -> CandyArt.Shape, shared by all tiles


# The moving parts in use now, by name, each with its "transform", "alpha" and
# "visible". For tests: callers must not change it.
func moving_parts() -> Dictionary:
	return _live


# What the drawing reads that is not the tile's own state.
func _surroundings() -> int:
	return (1 if AeroTheme.mood == AeroStyle.NIGHT else 0) + (2 if type == RunData.blackout_color else 0)


func _part(part_name: String, order: int) -> RID:
	var item: RID = _rids.get(part_name, RID())
	if not item.is_valid():
		item = RenderingServer.canvas_item_create()
		RenderingServer.canvas_item_set_parent(item, get_canvas_item())
		_rids[part_name] = item
	# Every time: states share names ("halo") but not places.
	RenderingServer.canvas_item_set_draw_index(item, order)
	RenderingServer.canvas_item_set_draw_behind_parent(item, order < _BEHIND)
	_live[part_name] = {"transform": Transform2D.IDENTITY, "alpha": 1.0, "visible": true}
	_apply_part(part_name)
	return item


func _clear_parts() -> void:
	for part_name in _live:
		RenderingServer.canvas_item_clear(_rids[part_name])
		RenderingServer.canvas_item_set_visible(_rids[part_name], false)
	_live.clear()


func _apply_part(part_name: String) -> void:
	var state: Dictionary = _live[part_name]
	var item: RID = _rids[part_name]
	RenderingServer.canvas_item_set_transform(item, state["transform"])
	RenderingServer.canvas_item_set_modulate(item, Color(1, 1, 1, state["alpha"]))
	RenderingServer.canvas_item_set_visible(item, state["visible"])


func _move(part_name: String, at: Transform2D, alpha: float = 1.0, shown: bool = true) -> void:
	if not _live.has(part_name):
		return
	var state: Dictionary = _live[part_name]
	state["transform"] = at
	state["alpha"] = alpha
	state["visible"] = shown
	_apply_part(part_name)


static func _grown(by: float) -> Transform2D:
	return Transform2D(0.0, Vector2(by, by), 0.0, Vector2.ZERO)


func _animate() -> void:
	if _live.is_empty():
		return
	var ms: int = Time.get_ticks_msec()
	var t: float = ms / 1000.0
	if is_stone:
		pass
	elif is_bomb:
		var urgent_pulse: float = 0.5 + 0.5 * sin(t * 6.0)
		_move("urgency", _grown((1.15 + 0.06 * urgent_pulse) / 1.15), (0.25 + 0.2 * urgent_pulse) / 0.45)
		_move("fuse_spark", Transform2D.IDENTITY, 0.7 + 0.3 * urgent_pulse)
	elif is_cotton_candy:
		var soft: float = 0.5 + 0.5 * sin(t * 2.0)
		var grown: Transform2D = _grown((1.06 + 0.04 * soft) / 1.06)
		_move("halo_outer", grown, (0.18 + 0.12 * soft) / 0.30)
		_move("halo", grown, (0.55 + 0.25 * soft) / 0.80)
		_move("swirl", Transform2D(fmod(t * 1.25, TAU), Vector2(0, HALF * 0.14)))
	elif is_super:
		var pulse: float = 0.5 + 0.5 * sin(t * 4.0)
		var radius: float = HALF * (1.18 + 0.04 * pulse)
		_move("halo", _grown(radius / (HALF * 1.18)), (0.55 + 0.35 * pulse) / 0.9)
		var still: bool = Settings.reduce_motion()
		# Sparkles that come and go around the ring (#369).
		for i in range(3):
			var at: Vector2 = Vector2.from_angle(0.7 + i * 2.2 + floorf(t * 0.8 + i * 0.33) * 1.3) * radius
			var size: float = 9.0 * sin(PI * fposmod(t * 0.8 + i * 0.33, 1.0))
			_move("sparkle%d" % i, Transform2D(0.0, Vector2.ONE * (size / 9.0), 0.0, at), 1.0, not still and size >= 0.5)
	elif is_wildcard:
		var glow: float = 0.5 + 0.5 * sin(t * 3.0)
		_move("halo", _grown((1.18 + 0.05 * glow) / 1.18), (0.30 + 0.20 * glow) / 0.5)
	elif is_shiny:
		_move("gold", Transform2D.IDENTITY, 0.6 + 0.4 * (0.5 + 0.5 * sin(t * 5.0)))
	# Rainbow wedges turn at ~12 degrees a second.
	_move("wedges", Transform2D(fmod(t * deg_to_rad(12.0), TAU), Vector2.ZERO))
	if is_charged:
		var step: int = int(ms / 90.0) % 2
		_move("charge0", Transform2D.IDENTITY, 1.0, step == 0)
		_move("charge1", Transform2D.IDENTITY, 1.0, step == 1)
	if is_selected:
		var beat: float = 0.5 + 0.5 * sin(t * 5.0)
		_move("select_glow", Transform2D.IDENTITY, 0.28 + 0.18 * beat)
		_move("select_ring", Transform2D.IDENTITY, 0.85 + 0.15 * beat)


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for item in _rids.values():
			RenderingServer.free_rid(item)


# --- Super candy visual -----------------------------------------------------

func _draw_super_glow() -> void:
	# Gentle pulse — 2 Hz sine on ring alpha + radius (_animate).
	if not _shapes.has("super_halo"):
		var halo := CandyArt.Shape.new()
		var radius: float = HALF * 1.18
		# Outer soft halo.
		halo.arc(Vector2.ZERO, radius * 1.12, 0.0, TAU, 32, Color(1.0, 0.92, 0.45, 0.9 * 0.35), 4.0)
		# Sharp inner ring.
		halo.arc(Vector2.ZERO, radius, 0.0, TAU, 32, Color(1.0, 0.88, 0.25, 0.9), 3.0)
		_shapes["super_halo"] = halo
	_shapes["super_halo"].draw(_part("halo", 0))
	var key: String = "sparkle_" + AeroTheme.mood
	if not _shapes.has(key):
		var sparkle: Color = AeroTheme.color("sparkle")
		var w: float = 9.0 * 0.22
		var star := CandyArt.Shape.new()
		star.solid(PackedVector2Array([Vector2(0, -9), Vector2(w, 0), Vector2(0, 9), Vector2(-w, 0)]), sparkle)
		star.solid(PackedVector2Array([Vector2(-9, 0), Vector2(0, -w), Vector2(9, 0), Vector2(0, w)]), sparkle)
		_shapes[key] = star
	for i in range(3):
		_shapes[key].draw(_part("sparkle%d" % i, 1 + i))


# Virus (#153): eight spikes with round tips, drawn before the candy so only their
# ends show around it. They sit between the diagonals, clear of the corner marks.
# A dark edge under a light core reads by day and by night. Lines and circles only.
func _draw_virus_spikes() -> void:
	var edge: Color = CandyArt.rim_color(COLORS[type])
	var core: Color = CandyArt.top_color(COLORS[type])
	for i in range(8):
		var way: Vector2 = Vector2.from_angle(TAU * (i + 0.5) / 8.0)
		var tip: Vector2 = way * HALF * 1.24
		draw_line(way * HALF * 0.5, tip, edge, 7.0, true)
		draw_circle(tip, 5.0, edge, true, -1.0, true)
		draw_line(way * HALF * 0.5, tip, core, 3.0, true)
		draw_circle(tip, 3.0, core, true, -1.0, true)


func _draw_virus_dots() -> void:
	for x in [-7.0, 7.0]:
		draw_circle(Vector2(x, 2.0), 4.0, Color(0.04, 0.02, 0.10, 0.9), true, -1.0, true)


# Glass shell (#122): a clear, slightly oversized pane with a bright rim and two
# diagonal glints. The candy shape stays readable underneath. Lines and rects
# only (no glyphs), so it renders on web.
func _draw_glass_shell() -> void:
	var r: float = HALF * 1.07
	var pane: PackedVector2Array = CandyArt.rounded_box(r, 6.0)
	CandyArt.fade(self, pane, Color(0.86, 0.96, 1.0, 0.32), Color(0.62, 0.86, 1.0, 0.14), -r, r)
	CandyArt.edge(self, pane, Color(0.06, 0.16, 0.30, 0.75), 4.0)
	CandyArt.edge(self, pane, Color(0.92, 0.98, 1.0, 0.95), 2.0)
	var glint := Color(1.0, 1.0, 1.0, 0.85)
	draw_line(Vector2(-r * 0.78, -r * 0.18), Vector2(-r * 0.18, -r * 0.78), glint, 3.5, true)
	draw_line(Vector2(-r * 0.74, r * 0.12), Vector2(r * 0.12, -r * 0.74), glint, 1.5, true)
	draw_line(Vector2(r * 0.36, r * 0.76), Vector2(r * 0.76, r * 0.36), glint, 2.0, true)


# Tile Freeze (#156): a frosted pane with icy corners and, bottom-right, the swaps
# left (the jelly badge is top-right, the seed icon bottom-left). Drawn into the
# tile itself, so it lies over a super's turning wedges too.
func _draw_ice() -> void:
	var r: float = HALF * 1.07
	var pane: PackedVector2Array = CandyArt.rounded_box(r, 6.0)
	CandyArt.fade(self, pane, Color(0.80, 0.95, 1.0, 0.45), Color(0.45, 0.78, 1.0, 0.28), -r, r)
	CandyArt.edge(self, pane, Color(0.05, 0.22, 0.42, 0.85), 5.0)
	CandyArt.edge(self, pane, Color(0.72, 0.93, 1.0, 1.0), 2.5)
	var frost := Color(1.0, 1.0, 1.0, 0.92)
	for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
		var at: Vector2 = corner * r * 0.92
		draw_line(at, at - Vector2(corner.x, 0.0) * r * 0.55, frost, 2.0, true)
		draw_line(at, at - Vector2(0.0, corner.y) * r * 0.55, frost, 2.0, true)
		draw_line(at, at - corner * r * 0.34, frost, 2.0, true)
	var badge := Vector2(HALF * 0.62, HALF * 0.62)
	draw_circle(badge, 11.0, Color(0.03, 0.14, 0.30, 0.96))
	draw_arc(badge, 11.0, 0.0, TAU, 32, Color(0.72, 0.93, 1.0, 1.0), 1.5, true)
	draw_string(ThemeDB.fallback_font, badge + Vector2(-11.0, 6.0), str(freeze_left), HORIZONTAL_ALIGNMENT_CENTER, 22.0, 17, Color.WHITE)


# Small gold sparkle in the top-right of the tile — clear enough to signal
# "shiny" at a glance, subtle enough not to hide the shape color. Gently
# pulses in opacity so it reads as special without distracting.
func _draw_shiny_sparkle() -> void:
	# Dark backing so the gold also shows on the yellow and orange candies.
	_draw_starburst(get_canvas_item(), Color(0.30, 0.16, 0.0, 0.75), 1.4)
	_draw_starburst(_part("gold", 12), Color(1.0, 0.92, 0.35, 1.0), 0.0)


# Four-point starburst: two crossed lines + a small dot in the middle.
func _draw_starburst(item: RID, c: Color, grow: float) -> void:
	var center: Vector2 = Vector2(HALF * 0.62, -HALF * 0.62)
	var arm: float = HALF * 0.26
	RenderingServer.canvas_item_add_line(item, center + Vector2(-arm - grow, 0), center + Vector2(arm + grow, 0), c, 1.8 + grow * 2.0, true)
	RenderingServer.canvas_item_add_line(item, center + Vector2(0, -arm - grow), center + Vector2(0, arm + grow), c, 1.8 + grow * 2.0, true)
	RenderingServer.canvas_item_add_circle(item, center, 2.0 + grow, c)


# Small flickering zig-zag in the top-left corner: a dark outline under a bright
# electric-blue bolt, jumping between two shapes about 10 times a second. Lines
# only (no glyphs), so it renders on web.
func _draw_charged_spark() -> void:
	for step in range(2):
		var key: String = "charge%d" % step
		if not _shapes.has(key):
			var pts: PackedVector2Array
			if step == 0:
				pts = PackedVector2Array([Vector2(0.30, 0.0), Vector2(0.05, 0.50), Vector2(0.32, 0.46), Vector2(0.08, 1.0)])
			else:
				pts = PackedVector2Array([Vector2(0.34, 0.0), Vector2(0.10, 0.44), Vector2(0.28, 0.54), Vector2(0.04, 1.0)])
			var o: Vector2 = Vector2(-HALF * 0.86, -HALF * 0.86)
			for i in range(pts.size()):
				pts[i] = o + pts[i] * HALF * 0.78
			var bolt := CandyArt.Shape.new()
			bolt.line(pts, Color(0.05, 0.08, 0.25, 0.85), 4.5)
			bolt.line(pts, Color(0.55, 0.95, 1.0, 0.75 + 0.25 * float(step)), 2.2)
			_shapes[key] = bolt
		_shapes[key].draw(_part(key, 14 + step))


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
	CandyArt.draw_candy(self, _convert_from, COLORS[_convert_from], 1.0 - t)
	# Expanding ring in the new color, plus a white inner pulse.
	var nc: Color = COLORS[type]
	draw_arc(Vector2.ZERO, HALF * (1.0 + 0.7 * t), 0.0, TAU, 32,
			Color(nc, 0.9 * (1.0 - t)), 3.0, true)
	draw_arc(Vector2.ZERO, HALF * (0.6 + 0.5 * t), 0.0, TAU, 32,
			Color(1.0, 1.0, 1.0, 0.7 * (1.0 - t)), 2.0, true)


# --- Selection ring ---------------------------------------------------------
# Bright pulsing yellow box drawn around the tile when armed as a swap source.
# Sits on top of every tile variant (the highest parts). Combined with a
# scale bump on the parent Node2D (see Board._set_highlight), gives the
# selected tile an unmistakable focus state — players reported the prior
# 1.12× scale alone was too subtle.
func _draw_selection_ring() -> void:
	var r: float = HALF * 1.06
	var thick: float = 4.0
	# Outer soft glow.
	_draw_box(_part("select_glow", 16), r + 2.0, Color(1.0, 0.95, 0.35), thick + 3.0)
	_draw_box(_part("select_back", 17), r, Color(0.05, 0.12, 0.25, 0.7), thick + 3.0)
	# Sharp inner ring.
	_draw_box(_part("select_ring", 18), r, Color(1.0, 0.92, 0.20), thick)


# An unfilled square, as draw_rect paints one.
static func _draw_box(item: RID, r: float, c: Color, width: float) -> void:
	RenderingServer.canvas_item_add_polyline(item, PackedVector2Array([
		Vector2(-r, -r), Vector2(r, -r), Vector2(r, r), Vector2(-r, r), Vector2(-r, -r)]), PackedColorArray([c]), width)


# --- Blackout overlay -------------------------------------------------------
# Darkened candy + a light X with a dark edge marks this color as unmatchable this round.
func _draw_blackout_overlay(item: RID) -> void:
	RenderingServer.canvas_item_add_polygon(item, CandyArt.outline(type), PackedColorArray([Color(0.02, 0.03, 0.08, 0.62)]))
	var arm := HALF * 0.72
	for pass_i in range(2):
		var col: Color = Color(0.02, 0.03, 0.08, 0.95) if pass_i == 0 else Color(0.86, 0.90, 0.96, 0.92)
		var w: float = 7.0 if pass_i == 0 else 3.0
		RenderingServer.canvas_item_add_line(item, Vector2(-arm, -arm), Vector2(arm, arm), col, w, true)
		RenderingServer.canvas_item_add_line(item, Vector2(arm, -arm), Vector2(-arm, arm), col, w, true)


# --- Cotton candy visual ----------------------------------------------------
# Animated obstacle tile. Pulsing pink halo ring makes it read as "special"
# at a glance; the slowly rotating swirl gives the spun-sugar identity.
func _draw_cotton_candy() -> void:
	if not _shapes.has("cloud"):
		# Pulsing halo — two concentric arcs so it has soft depth.
		var halo_r: float = HALF * 1.06
		var outer := CandyArt.Shape.new()
		outer.arc(Vector2.ZERO, halo_r * 1.12, 0.0, TAU, 32, Color(1.0, 0.70, 0.88, 0.30), 6.0)
		_shapes["cotton_outer"] = outer
		var inner := CandyArt.Shape.new()
		inner.arc(Vector2.ZERO, halo_r, 0.0, TAU, 32, Color(1.0, 0.80, 0.92, 0.80), 2.5)
		_shapes["cotton_inner"] = inner
		# Rotating swirl — one full revolution every ~5 s, 200° arc so it reads
		# as a sweep rather than a full ring, distinguishing it from the halo.
		var swirl := CandyArt.Shape.new()
		swirl.arc(Vector2.ZERO, HALF * 0.32, 0.0, deg_to_rad(200), 14, Color(1.0, 0.92, 0.97, 0.75), 3.0)
		_shapes["swirl"] = swirl
		# Frosted cloud body.
		_shapes["cloud"] = CandyArt.gel_shape(CandyArt.cloud(), CandyArt.parts_of(CandyArt.cloud()), Color(1.0, 0.86, 0.94),
				Color(1.0, 0.66, 0.82), Color(0.98, 0.58, 0.77), Color(0.72, 0.28, 0.50), 0.55)
	_shapes["cotton_outer"].draw(_part("halo_outer", 0))
	_shapes["cotton_inner"].draw(_part("halo", 1))
	_shapes["cloud"].draw(get_canvas_item())
	_shapes["swirl"].draw(_part("swirl", 10))


# --- Bomb visual ------------------------------------------------------------
# Dark circular body with a countdown number. Pulses red when timer <= 2 to
# signal urgency. A short fuse line sticks up from the top.
func _draw_bomb() -> void:
	var urgent: bool = bomb_timer <= 2

	# Urgency halo — only when about to explode.
	if urgent:
		RenderingServer.canvas_item_add_circle(_part("urgency", 0), Vector2.ZERO, HALF * 1.15, Color(1.0, 0.2, 0.1, 0.45))

	# Bomb body — glossy black orb with a cool light along the bottom edge.
	if not _shapes.has("bomb"):
		var body := CandyArt.Shape.new()
		body.circle(Vector2(1.0, 2.5), HALF * 0.92, Color(CandyArt.SHADOW, 0.3))
		body.ball(HALF * 0.88, Color(0.34, 0.36, 0.44), Color(0.05, 0.05, 0.08))
		body.ball_gloss(HALF * 0.88, 0.55)
		body.arc(Vector2.ZERO, HALF * 0.76, deg_to_rad(35), deg_to_rad(145), 16, Color(0.55, 0.75, 0.95, 0.45), 2.0)
		body.arc(Vector2.ZERO, HALF * 0.88, 0.0, TAU, 40, Color(0.42, 0.45, 0.55, 0.95), 1.5)
		_shapes["bomb"] = body
	_shapes["bomb"].draw(get_canvas_item())

	# Fuse — short line from the top of the body.
	var fuse_base: Vector2 = Vector2(HALF * 0.25, -HALF * 0.82)
	var fuse_tip: Vector2 = fuse_base + Vector2(HALF * 0.18, -HALF * 0.38)
	draw_line(fuse_base, fuse_tip, Color(0.85, 0.65, 0.25), 2.5, true)
	# Chrome cap where the fuse goes in.
	var along: Vector2 = (fuse_tip - fuse_base).normalized()
	draw_line(fuse_base - along * 3.0, fuse_base + along * 3.0, Color(0.35, 0.39, 0.46), 10.0, true)
	draw_line(fuse_base - along * 2.0, fuse_base + along * 2.0, Color(0.86, 0.90, 0.95), 6.0, true)
	# Spark at tip — flickers when urgent.
	if urgent:
		RenderingServer.canvas_item_add_circle(_part("fuse_spark", 11), fuse_tip, 3.5, Color(1.0, 0.85, 0.2))
	else:
		draw_circle(fuse_tip, 3.5, Color(1.0, 0.85, 0.2, 0.6))

	# Countdown number centered on the body.
	var timer_str: String = str(bomb_timer)
	var num_color: Color = Color(1.0, 0.25, 0.1) if urgent else Color(1.0, 0.92, 0.92)
	var num_pos := Vector2(-HALF, 9.0)
	draw_string_outline(ThemeDB.fallback_font, num_pos, timer_str, HORIZONTAL_ALIGNMENT_CENTER, HALF * 2.0, 22, 5, Color(0.03, 0.03, 0.06))
	draw_string(ThemeDB.fallback_font, num_pos, timer_str, HORIZONTAL_ALIGNMENT_CENTER, HALF * 2.0, 22, num_color)


# --- Stone visual -----------------------------------------------------------
# Polished grey block. Each hit taken adds a crack
# line and darkens the face, so the stage reads at a glance: intact, cracked,
# badly cracked. Small pips along the bottom show hits left. Lines and rects
# only (no glyphs), so it renders on web.
func _draw_stone() -> void:
	var taken: int = clampi(stone_max - stone_hp, 0, STONE_MAX_HP - 1)
	var key: String = "stone%d" % taken
	if not _shapes.has(key):
		var shade: float = 0.62 - 0.07 * float(taken)
		var body: Color = Color(shade, shade, shade + 0.04)
		# Polished marble: a glossy block with two pale veins.
		var pts: PackedVector2Array = CandyArt.rounded_box(HALF * 0.9, HALF * 0.24)
		_shapes[key] = CandyArt.gel_shape(pts, CandyArt.parts_of(pts), body.lightened(0.35), body, body.darkened(0.14), body.darkened(0.6), 0.42)
	_shapes[key].draw(get_canvas_item())
	var vein := Color(1.0, 1.0, 1.0, 0.28)
	draw_polyline(PackedVector2Array([Vector2(-HALF * 0.8, -HALF * 0.35), Vector2(-HALF * 0.3, -HALF * 0.15),
		Vector2(0.0, HALF * 0.25), Vector2(HALF * 0.45, HALF * 0.4)]), vein, 1.5, true)
	draw_polyline(PackedVector2Array([Vector2(HALF * 0.25, -HALF * 0.8), Vector2(HALF * 0.4, -HALF * 0.35),
		Vector2(HALF * 0.8, -HALF * 0.1)]), vein, 1.5, true)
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
# white halo, under a soap-bubble shell. Distinct at a glance from
# super candy (yellow ring + rainbow wedges via _draw_wildcard_wedges) and
# shiny (gold sparkle corner).
func _draw_wildcard() -> void:
	# Outer halo — pulsing white glow. Supers skip this halo (the yellow super
	# glow already provides the outer ring) and reuse _draw_wildcard_wedges
	# directly for the interior.
	if not _shapes.has("wild_halo"):
		var halo := CandyArt.Shape.new()
		halo.arc(Vector2.ZERO, HALF * 1.18, 0.0, TAU, 32, Color(1.0, 1.0, 1.0, 0.5), 4.0)
		_shapes["wild_halo"] = halo
	_shapes["wild_halo"].draw(_part("halo", 0))
	_draw_wildcard_wedges()


# Interior rainbow wedges + bubble shell, no outer halo. Shared by
# the plain wildcard tile and the super-candy tile (which adds the yellow super
# glow on top instead of the white wildcard halo).
func _draw_wildcard_wedges() -> void:
	if not _shapes.has("wedges"):
		# Rainbow wedges — six pie slices, each colored with one candy color,
		# turned by _animate so the whole tile reads as "all colors at once."
		var wedges := CandyArt.Shape.new()
		var slice: float = TAU / 6.0
		for i in range(6):
			var a0: float = i * slice
			var a1: float = a0 + slice + 0.005
			var pts: PackedVector2Array = PackedVector2Array()
			pts.append(Vector2.ZERO)
			var steps: int = 6
			for s in range(steps + 1):
				var a: float = a0 + (a1 - a0) * float(s) / float(steps)
				pts.append(Vector2(cos(a), sin(a)) * HALF)
			wedges.solid(pts, COLORS[i])
		_shapes["wedges"] = wedges

		# Soap bubble: a clear shell over the colours, darker at the edge, with a bright
		# spot in the middle that keeps the tile readable while the wedges turn.
		var bubble := CandyArt.Shape.new()
		bubble.ball(HALF, Color(1.0, 1.0, 1.0, 0.40), Color(0.05, 0.10, 0.30, 0.12))
		bubble.circle(Vector2.ZERO, HALF * 0.20, Color(1.0, 1.0, 1.0, 0.92))
		bubble.ball_gloss(HALF, 0.75)
		bubble.arc(Vector2.ZERO, HALF, 0.0, TAU, 40, Color(0.08, 0.12, 0.30, 0.85), 2.0)
		_shapes["bubble"] = bubble
	_shapes["wedges"].draw(_part("wedges", 4))
	_shapes["bubble"].draw(get_canvas_item())

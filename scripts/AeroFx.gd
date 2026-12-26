class_name AeroFx
extends Node2D

# Board effects (#369): a bubble and droplets where a candy pops, sparkles where a
# super pops, "+120" where a wave scored, and what a hatched seed gave (#391). A child
# of Board, above the tiles.
#
# Decoration only. Nothing waits for it, it reads no game state, and it has its own
# random numbers, so a cascade plays out the same with or without it. Settings
# "Reduce motion" leaves only the score and the seed reward, which then stand still.
#
# Built for the web export: no per-frame script. Each effect is one node, drawn once
# (a pop is a sprite of a picture baked at start) and moved by a tween, with a cap on
# each kind. Drawing every droplet from script took a full-board pop to 35 fps.

const MAX_POPS: int = 96
const MAX_SPARKLES: int = 6
const MAX_POPUPS: int = 6
const POP_LIFE: float = 0.42
const SPARKLE_LIFE: float = 0.6
const POPUP_LIFE: float = 0.95
const POPUP_RISE: float = 34.0
const POPUP_GAP: float = 40.0
const SCORE_HALF: float = 55.0    # half the width a score popup keeps clear
# Seed rewards (#391): their own list, so a long cascade's scores can't evict them.
const MAX_REWARDS: int = 6
const REWARD_LIFE: float = 1.8
const REWARD_RISE: float = 18.0
const REWARD_ICON: float = 44.0
const REWARD_SIZE: int = 26
const AREA: float = 576.0
const LOOKS: int = 4              # different droplet patterns
const DROPS: int = 7
const LOOK_SIZE: int = 128

static var _looks: Array = []     # [ImageTexture]

var pops: int = 0                 # candies popped so far, for checks
var _rng := RandomNumberGenerator.new()
var _pops: Array = []             # live nodes of each kind
var _sparkles: Array = []
var _popups: Array = []
var _rewards: Array = []


func _ready() -> void:
	pop_textures()   # bake now, not during the first pop


func pop(at: Vector2, color: Color, is_super: bool = false) -> void:
	if Settings.reduce_motion():
		return
	pops += 1
	if _pops.size() < MAX_POPS:
		var s := Sprite2D.new()
		s.texture = pop_textures()[_rng.randi() % LOOKS]
		s.position = at
		s.rotation = _rng.randf_range(-0.6, 0.6)
		s.scale = Vector2.ONE * 0.45
		s.modulate = color.lerp(Color.WHITE, 0.3)
		var tween: Tween = _start(s, _pops)
		if tween != null:
			tween.tween_property(s, "scale", Vector2.ONE, _time(POP_LIFE)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
			tween.tween_property(s, "modulate:a", 0.0, _time(POP_LIFE)).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
			_end(tween, s, _pops)
	if is_super:
		sparkle(at)


# The ring of stars of a popped super, also on a candy a seed promoted (#391).
func sparkle(at: Vector2) -> void:
	if Settings.reduce_motion() or _sparkles.size() >= MAX_SPARKLES:
		return
	var stars := Node2D.new()
	stars.position = at
	stars.scale = Vector2.ONE * 0.3
	stars.draw.connect(func():
		for i in range(8):
			draw_star(stars, Vector2.from_angle(TAU * i / 8.0) * (58.0 if i % 2 == 0 else 40.0), 11.0 if i % 2 == 0 else 7.0, AeroTheme.color("sparkle")))
	var tween: Tween = _start(stars, _sparkles)
	if tween != null:
		tween.tween_property(stars, "scale", Vector2.ONE, _time(SPARKLE_LIFE)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		tween.tween_property(stars, "rotation", 0.5, _time(SPARKLE_LIFE))
		tween.tween_property(stars, "modulate:a", 0.0, _time(SPARKLE_LIFE)).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		_end(tween, stars, _sparkles)


# `hot`: a follow-up wave of a cascade, shown in gold.
func score_popup(at: Vector2, amount: int, hot: bool = false) -> void:
	if amount <= 0:
		return
	if _popups.size() >= MAX_POPUPS:
		_popups.pop_front().queue_free()
	at = _place(at, SCORE_HALF, 70.0)
	var text: String = "+%d" % amount
	var size: int = popup_size(amount)
	var p := Node2D.new()
	p.position = at
	p.z_index = 1
	p.set_meta("at", at)
	p.set_meta("half", SCORE_HALF)
	p.set_meta("text", text)
	p.draw.connect(func():
		var font: Font = _popup_font()
		var half: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size) * 0.5
		var from := Vector2(-half.x, half.y * 0.5)
		p.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 10, AeroTheme.color("popup_edge"))
		p.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, AeroTheme.color("popup_hot" if hot else "popup")))
	var tween: Tween = _start(p, _popups)
	if tween == null:
		return
	if not Settings.reduce_motion():
		p.scale = Vector2.ONE * 0.3
		tween.tween_property(p, "scale", Vector2.ONE, _time(0.2)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(p, "position:y", at.y - POPUP_RISE, _time(POPUP_LIFE))
	tween.tween_property(p, "modulate:a", 0.0, _time(POPUP_LIFE * 0.35)).set_delay(_time(POPUP_LIFE * 0.65))
	_end(tween, p, _popups)


# What a hatched seed gave (#391): the open flower in the rarity's colour, then the
# text, over the seed's cell and long enough to read.
func reward_popup(at: Vector2, text: String, color: Color) -> void:
	if _rewards.size() >= MAX_REWARDS:
		_rewards.pop_front().queue_free()
	var font: Font = _popup_font()
	var size: int = REWARD_SIZE
	var box: Vector2 = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	while size > 12 and REWARD_ICON + box.x > AREA - 16.0:
		size -= 2
		box = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	var half: float = (REWARD_ICON + box.x) * 0.5
	at = _place(at, half, half + 6.0)
	var p := Node2D.new()
	p.position = at
	p.z_index = 2   # over the scores
	p.set_meta("at", at)
	p.set_meta("half", half)
	p.set_meta("text", text)
	p.draw.connect(func():
		SeedLayer.draw_plant(p, Vector2(REWARD_ICON * 0.5 - half, 0.0), REWARD_ICON, SeedData.BLOOM_STAGE, color)
		var from := Vector2(REWARD_ICON - half, box.y * 0.25)
		p.draw_string_outline(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 10, AeroTheme.color("popup_edge"))
		p.draw_string(font, from, text, HORIZONTAL_ALIGNMENT_LEFT, -1, size, AeroTheme.color("popup")))
	var tween: Tween = _start(p, _rewards)
	if tween == null:
		return
	if not Settings.reduce_motion():
		p.scale = Vector2.ONE * 0.3
		tween.tween_property(p, "scale", Vector2.ONE, _time(0.25)).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(p, "position:y", at.y - REWARD_RISE, _time(REWARD_LIFE))
	tween.tween_property(p, "modulate:a", 0.0, _time(REWARD_LIFE * 0.25)).set_delay(_time(REWARD_LIFE * 0.75))
	_end(tween, p, _rewards)


# Keeps a popup on the board and off the other popups, scores and rewards alike:
# waves often land in the same place, so they stack instead of overprinting.
# `half` is half its width, `edge` the closest its centre comes to a side.
func _place(at: Vector2, half: float, edge: float) -> Vector2:
	edge = minf(edge, AREA * 0.5)
	at = Vector2(clampf(at.x, edge, AREA - edge), clampf(at.y, 60.0, AREA - 20.0))
	var others: Array = _popups + _rewards
	for i in range(MAX_POPUPS + MAX_REWARDS):
		if others.any(func(p): return absf(p.get_meta("at").x - at.x) < half + float(p.get_meta("half")) and absf(p.get_meta("at").y - at.y) < POPUP_GAP):
			at.y = at.y + POPUP_GAP if at.y + POPUP_GAP < AREA - 20.0 else 60.0 + i
	return at


static func _popup_font() -> Font:
	return ThemeDB.get_project_theme().get_font("bold_font", "RichTextLabel")


static func popup_size(amount: int) -> int:
	return 26 if amount < 100 else (32 if amount < 500 else 40)


func count() -> int:
	return _pops.size() + _sparkles.size() + _popups.size() + _rewards.size()


# The DebugMenu's slow motion slows these too.
func _time(seconds: float) -> float:
	return seconds * RunData.animation_speed_multiplier


# Null outside the tree (tests), where a tween can't run.
func _start(node: Node2D, list: Array) -> Tween:
	list.append(node)
	add_child(node)
	return node.create_tween().set_parallel(true) if is_inside_tree() else null


func _end(tween: Tween, node: Node2D, list: Array) -> void:
	tween.chain().tween_callback(func():
		list.erase(node)
		node.queue_free())


# A burst bubble with droplets around it, in white: the sprite tints it. Pasted
# together from two small pictures, so baking takes no time.
static func pop_textures() -> Array:
	if not _looks.is_empty():
		return _looks
	var rng := RandomNumberGenerator.new()
	rng.seed = 369
	var bubble: Image = AeroBackdrop.bubble_image().duplicate()
	bubble.resize(84, 84, Image.INTERPOLATE_LANCZOS)
	for look in range(LOOKS):
		var img := Image.create_empty(LOOK_SIZE, LOOK_SIZE, false, Image.FORMAT_RGBA8)
		img.blend_rect(bubble, Rect2i(0, 0, 84, 84), Vector2i(22, 22))
		for i in range(DROPS):
			var bead: Image = AeroBackdrop.bead_image().duplicate()
			var d: int = rng.randi_range(8, 17)
			bead.resize(d, d, Image.INTERPOLATE_LANCZOS)
			var at := Vector2.from_angle(TAU * (i + rng.randf() * 0.7) / DROPS) * rng.randf_range(30.0, 54.0)
			img.blend_rect(bead, Rect2i(0, 0, d, d), Vector2i(at + Vector2.ONE * (LOOK_SIZE - d) * 0.5))
		_looks.append(ImageTexture.create_from_image(img))
	return _looks


# A four-pointed sparkle. Two thin diamonds, so it is always a valid polygon.
static func draw_star(ci: CanvasItem, at: Vector2, r: float, c: Color) -> void:
	if r < 0.5:
		return
	var w: float = r * 0.22
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(0, -r), at + Vector2(w, 0), at + Vector2(0, r), at + Vector2(-w, 0)]), c)
	ci.draw_colored_polygon(PackedVector2Array([at + Vector2(-r, 0), at + Vector2(0, -w), at + Vector2(r, 0), at + Vector2(0, w)]), c)

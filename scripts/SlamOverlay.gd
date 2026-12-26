extends Node2D
class_name SlamOverlay

# Stone slam visual (#482). A child of Board, drawn above the tiles. For the first HIT_AT
# of the play the stone hops up and comes down (Board moves the tile itself), so nothing
# shows here yet. Then dirt bursts out along the ground in a ring and jagged cracks run
# from the stone to each piece it breaks. Earth brown and grey, heavy lines: glass shards
# are pale flying triangles. Shapes only, no glyphs (web safe).

const HIT_AT: float = 0.45       # when the stone lands, as a fraction of the play
const LIFT: float = 16.0         # how high the stone hops first, in pixels
const RING_START: float = 0.45   # dust ring radius as the stone lands, in cells
const RING_END: float = 1.5      # and at the end
const PUFFS: int = 14            # dust puffs along the ring
const CRACK_STEPS: int = 5       # segments per crack

const DUST := Color(0.60, 0.50, 0.38)
const DIRT := Color(0.36, 0.27, 0.19)
const CRACK := Color(0.13, 0.10, 0.08)

var _slams: Array = []    # [{"at": Vector2, "cracks": [PackedVector2Array, ...]}, ...]
var _cell: float = 72.0
var _t: float = 1.0       # 0..1 over the play; 1 = idle
var _tween: Tween = null


# slams: [{"cell": Vector2i, "hits": [Vector2i, ...]}, ...]. cell_to_pos: Callable(Vector2i)
# -> Vector2 in this node's space. cell: pixel stride between cells. Returns at once; a
# second play restarts with the new slams.
func play(slams: Array, cell_to_pos: Callable, cell: float, duration: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	_slams.clear()
	_cell = cell
	for s in slams:
		var at: Vector2 = cell_to_pos.call(s.cell)
		var cracks: Array = []
		for h in s.hits:
			cracks.append(_crack(at, cell_to_pos.call(h), cracks.size()))
		_slams.append({"at": at, "cracks": cracks})
	_t = 0.0
	if _slams.is_empty() or duration <= 0.0 or not is_inside_tree():
		_clear()
		return
	queue_redraw()
	_tween = create_tween()
	_tween.tween_method(_set_t, 0.0, 1.0, duration)
	_tween.tween_callback(_clear)


func is_playing() -> bool:
	return not _slams.is_empty()


func _set_t(v: float) -> void:
	_t = v
	queue_redraw()


func _clear() -> void:
	_slams.clear()
	_t = 1.0
	queue_redraw()


# A zigzag from the stone's rim to just past the middle of the broken cell. No random
# numbers: a draw from the shared generator would change what the game rolls next.
func _crack(from: Vector2, to: Vector2, index: int) -> PackedVector2Array:
	var dir: Vector2 = (to - from).normalized()
	var side: Vector2 = dir.orthogonal() * (1.0 if index % 2 == 0 else -1.0)
	var a: Vector2 = from + dir * _cell * 0.4
	var b: Vector2 = to + dir * _cell * 0.25
	var pts := PackedVector2Array([a])
	for i in range(1, CRACK_STEPS):
		var swing: float = _cell * (0.13 if i % 2 == 1 else -0.10)
		pts.append(a.lerp(b, float(i) / float(CRACK_STEPS)) + side * swing)
	pts.append(b)
	return pts


func _draw() -> void:
	if _t < HIT_AT:
		return
	var k: float = clampf((_t - HIT_AT) / (1.0 - HIT_AT), 0.0, 1.0)
	var fade: float = 1.0 - k * k
	var out: float = 1.0 - (1.0 - k) * (1.0 - k)   # fast at first, like thrown dirt
	var radius: float = lerpf(RING_START, RING_END, out) * _cell
	for s in _slams:
		var at: Vector2 = s.at
		draw_arc(at, radius, 0.0, TAU, 48, Color(DIRT, 0.55 * fade), _cell * 0.16 * fade + 2.0, true)
		for i in range(PUFFS):
			var ang: float = TAU * float(i) / float(PUFFS) + 0.4 * sin(float(i) * 2.3)
			var reach: float = radius * (0.92 + 0.16 * sin(float(i) * 1.7))
			draw_circle(at + Vector2.from_angle(ang) * reach, _cell * (0.10 + 0.05 * float(i % 3)) * (0.6 + 0.6 * out),
					Color(DUST, 0.75 * fade))
		var steps: int = clampi(2 + int(k * 3.0 * float(CRACK_STEPS)), 2, CRACK_STEPS + 1)
		for crack in s.cracks:
			var shown: PackedVector2Array = (crack as PackedVector2Array).slice(0, steps)
			draw_polyline(shown, Color(DUST, 0.8 * fade), _cell * 0.13)
			draw_polyline(shown, Color(CRACK, fade), _cell * 0.07)

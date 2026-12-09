extends Node2D
class_name LightningOverlay

# Chain lightning visual (#185). A child of Board, drawn above the tiles. play()
# animates each bolt as a jagged line growing hop by hop (a bolt fired from a
# candy another bolt hit starts when that hop lands), then fades the lines out.
# Board awaits it just before the pop animation and passes _anim(BOLT_TIME), so
# the animation-speed setting scales it. Lines only, no glyphs (web safe).

const GROW_FRACTION: float = 0.7    # share of the duration spent growing; the rest fades
const JAG_PIECES: int = 4           # line pieces per hop
const JAG_AMPLITUDE: float = 7.0    # sideways wobble per jag point, in pixels

# One entry per bolt: {"start": first hop slot, "hops": [PackedVector2Array, ...]}
var _bolts: Array = []
var _total_hops: int = 0
var _t: float = 0.0   # 0..1 over the whole play


# paths: [[cell, cell, ...], ...] (origin first, then each hop), as returned by
# Board._fire_lightning. cell_to_pos: Callable(Vector2i) -> Vector2 in this
# node's space. Returns when the bolts have grown and faded.
func play(paths: Array, cell_to_pos: Callable, duration: float) -> void:
	_build(paths, cell_to_pos)
	_t = 0.0
	if _bolts.is_empty() or duration <= 0.0 or not is_inside_tree():
		_clear()
		return
	queue_redraw()
	var tw: Tween = create_tween()
	tw.tween_method(_set_t, 0.0, 1.0, duration)
	await tw.finished
	_clear()


func _set_t(v: float) -> void:
	_t = v
	queue_redraw()


func _clear() -> void:
	_bolts.clear()
	_total_hops = 0
	_t = 0.0
	queue_redraw()


func _build(paths: Array, cell_to_pos: Callable) -> void:
	_bolts.clear()
	_total_hops = 0
	# Local generator with a fixed seed: the jag shape never touches the game's RNG.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 185
	for i in range(paths.size()):
		var path: Array = paths[i]
		if path.size() < 2:
			continue
		# A bolt whose origin was hit by an earlier bolt starts when that hop lands.
		var start: int = 0
		for j in range(_bolts.size()):
			var earlier: Array = paths[j]
			var k: int = earlier.find(path[0])
			if k > 0:
				start = int(_bolts[j].start) + k
				break
		var hops: Array = []
		for h in range(1, path.size()):
			hops.append(_jagged(cell_to_pos.call(path[h - 1]), cell_to_pos.call(path[h]), rng))
		_bolts.append({"start": start, "hops": hops})
		_total_hops = maxi(_total_hops, start + hops.size())


func _jagged(a: Vector2, b: Vector2, rng: RandomNumberGenerator) -> PackedVector2Array:
	var pts: PackedVector2Array = PackedVector2Array([a])
	var side: Vector2 = (b - a).normalized().orthogonal()
	for p in range(1, JAG_PIECES):
		var base: Vector2 = a.lerp(b, float(p) / float(JAG_PIECES))
		pts.append(base + side * rng.randf_range(-JAG_AMPLITUDE, JAG_AMPLITUDE))
	pts.append(b)
	return pts


func _draw() -> void:
	if _bolts.is_empty() or _total_hops <= 0:
		return
	var grow: float = clampf(_t / GROW_FRACTION, 0.0, 1.0) * float(_total_hops)
	var alpha: float = 1.0
	if _t > GROW_FRACTION:
		alpha = 1.0 - (_t - GROW_FRACTION) / (1.0 - GROW_FRACTION)
	var glow: Color = Color(0.35, 0.75, 1.0, 0.35 * alpha)
	var core: Color = Color(0.92, 0.98, 1.0, alpha)
	for bolt in _bolts:
		var hops: Array = bolt.hops
		for h in range(hops.size()):
			var frac: float = clampf(grow - float(int(bolt.start) + h), 0.0, 1.0)
			if frac <= 0.0:
				break
			var pts: PackedVector2Array = hops[h]
			var limit: float = frac * float(pts.size() - 1)
			for s in range(pts.size() - 1):
				var seg: float = clampf(limit - float(s), 0.0, 1.0)
				if seg <= 0.0:
					break
				var from: Vector2 = pts[s]
				var to: Vector2 = from.lerp(pts[s + 1], seg)
				draw_line(from, to, glow, 8.0, true)
				draw_line(from, to, core, 3.0, true)

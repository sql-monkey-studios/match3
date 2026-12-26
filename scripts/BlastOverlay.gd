extends BurstOverlay
class_name BlastOverlay

# Blast explosion visual (#313). A child of Board, drawn above the tiles. play()
# starts a short burst on each Blast-upgrade centre: a flash filling the 3x3 that
# the blast pops, a shock ring that grows past it, and a few sparks flying out,
# all fading together. It does not block: Board calls it right where the blast's
# cells go into the pop and the burst plays over the pop animation. Shapes only,
# no glyphs (web safe).

const RING_START: float = 0.5       # shock ring radius at t=0, in cells
const RING_END: float = 2.0         # and at t=1
const SPARK_COUNT: int = 8
const SPARK_REACH: float = 1.9      # how far a spark flies, in cells
const SPARK_SIZE: float = 5.0       # spark radius in pixels

# _shapes: the burst centres.
var _cell: float = 72.0


# Fade factor for the burst at time t (0..1): 1 at the start, 0 at the end.
static func fade(t: float) -> float:
	return 1.0 - clampf(t, 0.0, 1.0)


# Shock-ring radius in pixels at time t (0..1) for a cell stride of `cell` pixels.
static func ring_radius(t: float, cell: float) -> float:
	return lerpf(RING_START, RING_END, clampf(t, 0.0, 1.0)) * cell


# centers: [Vector2i, ...] blast centre cells. cell_to_pos: Callable(Vector2i) ->
# Vector2 in this node's space. cell: pixel stride between cells. Returns at once;
# a second play while one runs restarts the burst with the new centres.
func play(centers: Array, cell_to_pos: Callable, cell: float, duration: float) -> void:
	_shapes.clear()
	for c in centers:
		_shapes.append(cell_to_pos.call(c))
	_cell = cell
	_start(duration)


func _draw() -> void:
	if _shapes.is_empty():
		return
	var a: float = fade(_t)
	var flash: Color = Color(1.0, 0.85, 0.35, 0.55 * a)
	var ring: Color = Color(1.0, 0.55, 0.15, a)
	var spark: Color = Color(1.0, 0.95, 0.7, a)
	var half: float = _cell * 1.5   # the blast pops a 3x3: half-width of 1.5 cells
	for p in _shapes:
		draw_rect(Rect2(p - Vector2(half, half), Vector2(half, half) * 2.0), flash)
		draw_arc(p, ring_radius(_t, _cell), 0.0, TAU, 40, ring, 4.0, true)
		var reach: float = SPARK_REACH * _cell * clampf(_t * 1.4, 0.0, 1.0)
		for i in range(SPARK_COUNT):
			var ang: float = TAU * float(i) / float(SPARK_COUNT)
			draw_circle(p + Vector2.from_angle(ang) * reach, SPARK_SIZE * a, spark)

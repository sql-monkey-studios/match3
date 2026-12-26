extends BurstOverlay
class_name GlassOverlay

# Glass shard visual (#122). A child of Board, drawn above the tiles. play()
# flies one small shard along each path from the shattered candy to the cell it
# hits. It does not block: Board calls it right before the pop and the shards
# play over it. Shapes only, no glyphs (web safe).

const SHARD_SIZE: float = 11.0   # shard length from centre to tip, in pixels
const TRAIL: float = 0.35        # trail length as a fraction of the flight

# _shapes: [[from, to], ...]


# paths: [[Vector2i, Vector2i], ...]. cell_to_pos: Callable(Vector2i) -> Vector2
# in this node's space. Returns at once; a second play restarts with the new paths.
func play(paths: Array, cell_to_pos: Callable, duration: float) -> void:
	_shapes.clear()
	for p in paths:
		_shapes.append([cell_to_pos.call(p[0]), cell_to_pos.call(p[1])])
	_start(duration)


func _draw() -> void:
	var fade: float = 1.0 - clampf(_t, 0.0, 1.0) * 0.5
	var body: Color = Color(0.82, 0.95, 1.0, 0.95 * fade)
	var edge: Color = Color(0.20, 0.35, 0.55, 0.9 * fade)
	var trail: Color = Color(0.85, 0.95, 1.0, 0.55 * fade)
	for p in _shapes:
		var from: Vector2 = p[0]
		var to: Vector2 = p[1]
		var at: Vector2 = from.lerp(to, _t)
		var dir: Vector2 = (to - from).normalized()
		var side: Vector2 = dir.orthogonal()
		draw_line(from.lerp(to, maxf(0.0, _t - TRAIL)), at, trail, 2.5, true)
		var pts := PackedVector2Array([at + dir * SHARD_SIZE,
				at - dir * SHARD_SIZE * 0.6 + side * SHARD_SIZE * 0.5,
				at - dir * SHARD_SIZE * 0.6 - side * SHARD_SIZE * 0.5])
		draw_colored_polygon(pts, body)
		pts.append(pts[0])
		draw_polyline(pts, edge, 1.5, true)

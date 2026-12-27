extends Node2D
class_name BurstOverlay

# Shared play and clear code of the short effects drawn over the board: BlastOverlay,
# GlassOverlay, LightningOverlay and SlamOverlay (#473). An effect fills `_shapes` (pixels in this
# node's space), calls `_start(duration)` and draws `_shapes` at `_t` in its own `_draw`.

var _shapes: Array = []
var _t: float = 1.0   # 0..1 over the play
var _tween: Tween = null


# Runs `_t` from 0 to 1, then clears. A play that is still running is cut short.
# Nothing to show, no time or no tree: clears at once.
func _start(duration: float) -> void:
	if _tween != null and _tween.is_valid():
		_tween.kill()
	if _shapes.is_empty() or duration <= 0.0 or not is_inside_tree():
		_clear()
		return
	_set_t(0.0)
	_tween = create_tween()
	_tween.tween_method(_set_t, 0.0, 1.0, duration)
	_tween.tween_callback(_clear)


func is_playing() -> bool:
	return not _shapes.is_empty()


func _set_t(v: float) -> void:
	_t = v
	queue_redraw()


func _clear() -> void:
	_shapes.clear()
	_set_t(1.0)

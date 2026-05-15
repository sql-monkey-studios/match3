extends Node2D
class_name BombDefuseZone

# Drawn as a child of Board. Shows a pulsing green strip overlaid on the
# bottom row to communicate "stuff that reaches here gets cleared".
# Active during Minefield (bombs defuse here) and Blackout (blackout-color
# tiles auto-pop here via Board._pop_blackout_bottom_row).

const TILE_SIZE: int = 72
const GRID_WIDTH: int = 8

func _ready() -> void:
	# F-004: don't snapshot the boss id here — Board._ready runs before Main._ready
	# sets current_boss_id, so a fresh round-entry would see "" and we'd disable
	# the overlay for the whole Minefield round. Instead, gate inside _process
	# so the overlay activates the moment Main flips current_boss_id.
	position = Vector2(0.0, 7 * TILE_SIZE)


func _is_active() -> bool:
	var bid: String = RunData.current_boss_id
	return bid == Bosses.BOSS_BOMB_TILES or bid == Bosses.BOSS_BLACKOUT


func _process(_delta: float) -> void:
	if _is_active():
		queue_redraw()


func _draw() -> void:
	if not _is_active():
		return
	var t: float = Time.get_ticks_msec() / 1000.0
	var pulse: float = 0.5 + 0.5 * sin(t * 2.5)
	var strip_w: float = GRID_WIDTH * TILE_SIZE
	var strip_h: float = TILE_SIZE

	# Subtle green fill over the bottom row.
	draw_rect(Rect2(0.0, 0.0, strip_w, strip_h),
			Color(0.1, 0.9, 0.3, 0.06 + 0.05 * pulse))

	# Glowing top border — the "floor" bombs fall into.
	draw_line(Vector2(0.0, 0.0), Vector2(strip_w, 0.0),
			Color(0.2, 1.0, 0.4, 0.55 + 0.3 * pulse), 3.0, true)

	# Small downward arrows spaced across the strip to signal direction.
	var arrow_color: Color = Color(0.3, 1.0, 0.5, 0.5 + 0.3 * pulse)
	var arrow_y: float = strip_h * 0.38
	var arrow_h: float = strip_h * 0.28
	var arrow_hw: float = 7.0
	for i in range(GRID_WIDTH):
		var cx: float = i * TILE_SIZE + TILE_SIZE * 0.5
		# Stem.
		draw_line(Vector2(cx, arrow_y), Vector2(cx, arrow_y + arrow_h * 0.55),
				arrow_color, 2.0, true)
		# Arrowhead.
		draw_line(Vector2(cx - arrow_hw, arrow_y + arrow_h * 0.45),
				Vector2(cx, arrow_y + arrow_h), arrow_color, 2.0, true)
		draw_line(Vector2(cx + arrow_hw, arrow_y + arrow_h * 0.45),
				Vector2(cx, arrow_y + arrow_h), arrow_color, 2.0, true)

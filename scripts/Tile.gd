extends Node2D
class_name Tile

# Colors correspond to type indexes 0..5.
const COLORS: Array[Color] = [
	Color(0.90, 0.30, 0.30), # red
	Color(0.30, 0.65, 0.90), # blue
	Color(0.35, 0.80, 0.45), # green
	Color(0.95, 0.85, 0.30), # yellow
	Color(0.70, 0.40, 0.90), # purple
	Color(0.95, 0.60, 0.30), # orange
]

var type: int = 0

@onready var rect: ColorRect = $ColorRect

func _ready() -> void:
	_apply_color()

func set_type(t: int) -> void:
	type = t
	if is_node_ready():
		_apply_color()

func _apply_color() -> void:
	rect.color = COLORS[type]

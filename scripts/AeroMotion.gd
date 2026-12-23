class_name AeroMotion
extends Node

# Hover motion for gel buttons and cards, and the shine on the gold
# counter (#369). AeroTheme owns the one instance. It looks at what the mouse is
# over instead of connecting to each control: nothing to wire up per screen, and a
# duplicated button can't keep a connection to the original.

const LIFT_GROUP: String = "aero_lift"   # panels that grow a little under the mouse
# Kept while the button is held: shrinking it would pull its edge out from under the
# pointer, and Godot drops a click that is released outside the button.
const HOVER: float = 1.04
const LIFT: float = 1.015
const TIME: float = 0.12
const SHINE_TIME: float = 0.7

var _sizes: Dictionary = {}   # control -> the scale it has or is moving to, while not 1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func _process(_delta: float) -> void:
	update(get_viewport().gui_get_hovered_control())


# Scale what is under the mouse, and put back what no longer is.
func update(hovered: Control) -> void:
	var want: Dictionary = {}
	if not Settings.reduce_motion():
		var node: Node = hovered
		while node is Control:
			if node is BaseButton and is_gel(node) and not node.disabled:
				want[node] = HOVER
			elif node.is_in_group(LIFT_GROUP):
				want[node] = LIFT
			node = node.get_parent()
	for c in _sizes.keys():
		if not is_instance_valid(c):
			_sizes.erase(c)
		elif not want.has(c):
			_scale_to(c, 1.0)
			_sizes.erase(c)
	for c in want:
		if _sizes.get(c, 1.0) != want[c]:
			_scale_to(c, want[c])
			_sizes[c] = want[c]


static func is_gel(button: BaseButton) -> bool:
	return AeroStyle.GEL.has(str(button.theme_type_variation)) or button.theme_type_variation in [&"BuyButton", &"HudButton", &"SmallButton"]


static func _scale_to(c: Control, size: float) -> void:
	c.pivot_offset = c.size * 0.5
	if Settings.reduce_motion():
		c.scale = Vector2.ONE * size
		return
	c.create_tween().tween_property(c, "scale", Vector2.ONE * size, TIME).set_trans(Tween.TRANS_BACK if size > 1.0 else Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


# Sparkles run across a label, for gold coming in. One run at a time.
static func shine(label: Control) -> void:
	if Settings.reduce_motion() or not label.is_inside_tree() or label.has_node("Shine"):
		return
	var fx := Control.new()
	fx.name = "Shine"
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.size = label.size
	fx.draw.connect(func():
		var t: float = fx.get_meta("t", 0.0)
		for i in range(5):
			var life: float = clampf(t * 2.0 - i * 0.2, 0.0, 1.0)
			AeroFx.draw_star(fx, Vector2(fx.size.x * (0.44 + 0.13 * i), fx.size.y * (0.25 if i % 2 == 0 else 0.7)), 11.0 * sin(PI * life), AeroTheme.color("gold_shine")))
	label.add_child(fx)
	var tween: Tween = fx.create_tween()
	tween.tween_method(func(t: float):
		fx.set_meta("t", t)
		fx.queue_redraw(), 0.0, 1.0, SHINE_TIME)
	tween.tween_callback(fx.queue_free)

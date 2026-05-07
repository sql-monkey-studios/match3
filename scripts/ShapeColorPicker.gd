extends RefCounted
class_name ShapeColorPicker

# Modal color-picker overlay built programmatically so callers don't need a
# scene file. Used for Chromatic Bomb (player picks which color to obliterate).
# Spawns a CanvasLayer Panel with one button per tile color; clicking a button
# fires the on_pick callback with the type int (0..5), then the overlay frees
# itself. Clicking outside the panel cancels (no callback fires).

const PANEL_W: float = 360.0
const PANEL_H: float = 96.0
const BUTTON_W: float = 48.0
const BUTTON_H: float = 48.0


# Build and show the picker. Parent should be a Node in the active scene tree
# (typically the UI CanvasLayer of Main). on_pick takes one int argument.
# on_cancel is optional and takes no args.
static func show_modal(parent: Node, on_pick: Callable, on_cancel: Callable = Callable()) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100  # above everything
	parent.add_child(layer)

	# Full-screen click catcher dismisses the picker.
	var catcher := Control.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(catcher)

	var panel := Panel.new()
	panel.size = Vector2(PANEL_W, PANEL_H)
	# Center on the 1280×800 viewport.
	panel.position = Vector2((1280 - PANEL_W) * 0.5, (800 - PANEL_H) * 0.5)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP  # block click-through to catcher
	layer.add_child(panel)

	var title := Label.new()
	title.text = "Pick a color"
	title.add_theme_font_size_override("font_size", 16)
	title.position = Vector2(12, 8)
	panel.add_child(title)

	var pad: float = 12.0
	var spacing: float = (PANEL_W - pad * 2 - BUTTON_W * 6) / 5.0
	for i in range(6):
		var btn := Button.new()
		btn.size = Vector2(BUTTON_W, BUTTON_H)
		btn.position = Vector2(pad + i * (BUTTON_W + spacing), 36)
		btn.text = GameUI.shape_symbol(i)
		btn.add_theme_font_size_override("font_size", 22)
		var color: Color = Tile.COLORS[i]
		var sb := StyleBoxFlat.new()
		sb.bg_color = color
		sb.corner_radius_top_left = 4
		sb.corner_radius_top_right = 4
		sb.corner_radius_bottom_left = 4
		sb.corner_radius_bottom_right = 4
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_color_override("font_color", Color(0.08, 0.08, 0.10))
		var picked_type: int = i
		btn.pressed.connect(func() -> void:
			layer.queue_free()
			on_pick.call(picked_type))
		panel.add_child(btn)

	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			layer.queue_free()
			if on_cancel.is_valid():
				on_cancel.call())

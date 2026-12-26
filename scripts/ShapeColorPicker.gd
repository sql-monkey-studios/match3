extends RefCounted
class_name ShapeColorPicker

# Modal color-picker overlay built programmatically so callers don't need a
# scene file. Used for Chromatic Bomb (player picks which color to obliterate)
# and Color Convert. Spawns a CanvasLayer Panel with one candy-icon card per
# tile color; clicking a card fires the on_pick callback with the type int
# (0..5), then the overlay frees itself. Clicking outside cancels.

const PANEL_W: float = 380.0
const PANEL_H: float = 108.0
const CARD_W: float = 52.0
const CARD_H: float = 52.0
const _TILE_SCENE = preload("res://scenes/Tile.tscn")


# Build and show the picker. Parent should be a Node in the active scene tree
# (typically the UI CanvasLayer of Main). on_pick takes one int argument.
# on_cancel is optional and takes no args. title overrides the header text.
static func show_modal(parent: Node, on_pick: Callable, on_cancel: Callable = Callable(), title: String = "Pick a color") -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100  # above everything
	parent.add_child(layer)

	# Full-screen click catcher dismisses the picker.
	var catcher := Control.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(catcher)

	var panel := Panel.new()
	panel.theme_type_variation = "SheetPanel"
	panel.size = Vector2(PANEL_W, PANEL_H)
	# Center on the 1280×800 viewport.
	panel.position = Vector2((1280 - PANEL_W) * 0.5, (800 - PANEL_H) * 0.5)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP  # block click-through to catcher
	layer.add_child(panel)

	var header := Label.new()
	header.theme_type_variation = "HudValue"
	header.text = title
	header.add_theme_font_size_override("font_size", 16)
	header.position = Vector2(12, 8)
	panel.add_child(header)

	var pad: float = 14.0
	var spacing: float = (PANEL_W - pad * 2 - CARD_W * 6) / 5.0
	for i in range(6):
		# Rounded panel card — dark background with colored border.
		var card := Panel.new()
		card.size = Vector2(CARD_W, CARD_H)
		card.position = Vector2(pad + i * (CARD_W + spacing), 40)
		card.mouse_filter = Control.MOUSE_FILTER_STOP
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(AeroTheme.color("well_bottom"), 1.0)
		sb.border_width_left = 2
		sb.border_width_right = 2
		sb.border_width_top = 2
		sb.border_width_bottom = 2
		sb.border_color = Tile.COLORS[i]
		sb.corner_radius_top_left = 6
		sb.corner_radius_top_right = 6
		sb.corner_radius_bottom_left = 6
		sb.corner_radius_bottom_right = 6
		card.add_theme_stylebox_override("panel", sb)

		# Tile rendered at board scale, centered in the card.
		var tile: Tile = _TILE_SCENE.instantiate()
		tile.type = i
		tile.position = Vector2(CARD_W * 0.5, CARD_H * 0.5)
		tile.scale = Vector2(0.82, 0.82)
		card.add_child(tile)

		# Hover: brighten border.
		card.mouse_entered.connect(func() -> void:
			sb.border_color = AeroTheme.color("well_hover")
			sb.border_width_left = 3
			sb.border_width_right = 3
			sb.border_width_top = 3
			sb.border_width_bottom = 3)
		card.mouse_exited.connect(func() -> void:
			sb.border_color = Tile.COLORS[i]
			sb.border_width_left = 2
			sb.border_width_right = 2
			sb.border_width_top = 2
			sb.border_width_bottom = 2)

		var picked_type: int = i
		card.gui_input.connect(func(event: InputEvent) -> void:
			if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				layer.queue_free()
				on_pick.call(picked_type))
		panel.add_child(card)

	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			layer.queue_free()
			if on_cancel.is_valid():
				on_cancel.call())

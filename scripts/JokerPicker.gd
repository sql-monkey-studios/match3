extends RefCounted
class_name JokerPicker

# Modal joker-picker overlay built programmatically. Used by Joker Polish:
# the player presses the Polish button, this opens with one button per
# polishable owned joker (excludes the entries listed in RunData.POLISH_EXCLUDED).
# Click a joker → on_pick fires with that joker id. Click outside → cancel.

const PANEL_W: float = 520.0
const ROW_H: float = 48.0
const ROW_PAD: float = 6.0
const HEADER_H: float = 36.0
const FOOTER_H: float = 12.0


# Build and show the picker. Parent should be a Node in the active scene tree.
# on_pick takes one String argument (joker id). on_cancel is optional.
# If no jokers are polishable, on_cancel fires immediately and nothing is shown.
static func show_modal(parent: Node, on_pick: Callable, on_cancel: Callable = Callable()) -> void:
	var polishable: Array = []
	# Preserve slot order so the list reads the same way as the HUD.
	for jid in RunData.joker_slots:
		if RunData.can_polish(jid) and not polishable.has(jid):
			polishable.append(jid)
	if polishable.is_empty():
		if on_cancel.is_valid():
			on_cancel.call()
		return

	var layer := CanvasLayer.new()
	layer.layer = 100
	parent.add_child(layer)

	var catcher := Control.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(catcher)

	var panel_h: float = HEADER_H + FOOTER_H + (ROW_H + ROW_PAD) * polishable.size()
	var panel := Panel.new()
	panel.theme_type_variation = "SheetPanel"
	panel.size = Vector2(PANEL_W, panel_h)
	panel.position = Vector2((1280 - PANEL_W) * 0.5, (800 - panel_h) * 0.5)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(panel)

	var title := Label.new()
	title.theme_type_variation = "HudValue"
	title.text = "Polish a joker"
	title.add_theme_font_size_override("font_size", 16)
	title.position = Vector2(12, 8)
	panel.add_child(title)

	for i in range(polishable.size()):
		var jid: String = polishable[i]
		var jdata: Dictionary = Jokers.by_id(jid)
		var btn := Button.new()
		btn.theme_type_variation = "HudButton"
		btn.size = Vector2(PANEL_W - 24, ROW_H)
		btn.position = Vector2(12, HEADER_H + i * (ROW_H + ROW_PAD))
		var label: String = jdata.get("name", jid)
		var copies: int = RunData.joker_slots.count(jid)
		if copies > 1:
			label = "%s ×%d" % [label, copies]
		btn.text = label
		btn.tooltip_text = str(jdata.get("polish_text", jdata.get("description", "")))
		btn.add_theme_font_size_override("font_size", 15)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var picked_id: String = jid
		btn.pressed.connect(func() -> void:
			layer.queue_free()
			on_pick.call(picked_id))
		panel.add_child(btn)

	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			layer.queue_free()
			if on_cancel.is_valid():
				on_cancel.call())

extends RefCounted
class_name JokerPicker

# Modal joker-picker overlay built programmatically: one button per joker.
# show_modal is Joker Polish (the owned jokers it can polish, not those in
# RunData.POLISH_EXCLUDED); show_list takes any list, as Joker Wax does.
# Click a joker → on_pick fires with that joker id. Click outside → cancel.

const PANEL_W: float = 520.0
const ROW_H: float = 48.0
const ROW_PAD: float = 6.0
const HEADER_H: float = 36.0
const FOOTER_H: float = 12.0
const SIDE_PAD: int = 12
const TOP_PAD: int = 2
const BAR_GAP: int = 2   # keeps the scroll bar off the panel's rim
const MAX_ROWS: int = 12   # a longer list scrolls, so the panel stays on screen (#468)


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

	show_list(parent, "Polish a joker", polishable, on_pick, on_cancel,
		func(jid: String) -> String:
			var jdata: Dictionary = Jokers.by_id(jid)
			return str(jdata.get("polish_text", jdata.get("description", ""))))


# The list itself, one button per joker id; Joker Wax shows its own jokers in it.
# Hovering a row shows the joker's description, or what `tip_of` returns for its id.
static func show_list(parent: Node, heading: String, jokers: Array, on_pick: Callable,
		on_cancel: Callable = Callable(), tip_of: Callable = Callable()) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	parent.add_child(layer)

	var catcher := Control.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(catcher)

	var list_h: float = (ROW_H + ROW_PAD) * mini(jokers.size(), MAX_ROWS)
	var panel_h: float = HEADER_H + FOOTER_H + list_h
	var panel := Panel.new()
	panel.theme_type_variation = "SheetPanel"
	panel.size = Vector2(PANEL_W, panel_h)
	panel.position = Vector2((1280 - PANEL_W) * 0.5, (800 - panel_h) * 0.5)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(panel)

	var title := Label.new()
	title.theme_type_variation = "HudValue"
	title.text = heading
	title.add_theme_font_size_override("font_size", 16)
	title.position = Vector2(12, 8)
	panel.add_child(title)

	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	scroll.get_v_scroll_bar().theme_type_variation = "AeroScroll"
	# The scroll area cuts off what leaves it, and a row grows under the mouse
	# (AeroMotion.HOVER): the padding is inside it, so the grown row fits.
	scroll.position = Vector2(0, HEADER_H - TOP_PAD)
	scroll.size = Vector2(PANEL_W - BAR_GAP, list_h + TOP_PAD)
	var pad := MarginContainer.new()
	pad.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pad.add_theme_constant_override("margin_left", SIDE_PAD)
	pad.add_theme_constant_override("margin_right", SIDE_PAD - BAR_GAP)
	pad.add_theme_constant_override("margin_top", TOP_PAD)
	scroll.add_child(pad)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", int(ROW_PAD))
	pad.add_child(rows)

	for jid: String in jokers:
		var btn := Button.new()
		btn.theme_type_variation = "HudButton"
		btn.custom_minimum_size = Vector2(0, ROW_H)
		var label: String = Jokers.by_id(jid).get("name", jid)
		var copies: int = RunData.joker_slots.count(jid)
		if copies > 1:
			label = "%s ×%d" % [label, copies]
		btn.text = label
		btn.tooltip_text = tip_of.call(jid) if tip_of.is_valid() else str(Jokers.by_id(jid).get("description", ""))
		btn.add_theme_font_size_override("font_size", 15)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var picked_id: String = jid
		btn.pressed.connect(func() -> void:
			layer.queue_free()
			on_pick.call(picked_id))
		rows.add_child(btn)

	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			layer.queue_free()
			if on_cancel.is_valid():
				on_cancel.call())

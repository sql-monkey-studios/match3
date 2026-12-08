extends RefCounted
class_name JokerHud

# Shared joker slot HUD + tooltip + sell flow used by both Main and Shop.
#
# Each scene owns ONE JokerHud instance, constructed in `_ready` with its own
# slot row container, tooltip panel, and labels. The HUD handles:
#   - Slot rendering (read-through to RunData.joker_slots)
#   - Hover tracking with a "sticky bridge" so the path slot → tooltip → sell
#     button doesn't hide the tooltip when the mouse briefly leaves both rects
#   - Tooltip show/hide/positioning (above or below the slot, viewport-clamped)
#   - The Sell button click → RunData.sell_joker_at + caller callback
#
# Differences between scenes are passed as constructor params:
#   layout         — LAYOUT_GRID (Main: wraps every JOKER_SLOT_LIMIT cols)
#                    LAYOUT_ROW_CENTERED (Shop: single row centered)
#   tooltip_prefer — PREFER_ABOVE (Main) or PREFER_BELOW (Shop). Always flips
#                    if it would clip the viewport.
#   description_suffix_provider — Optional Callable(jid, joker) returning a
#                    String of extra description text. Main uses this for live
#                    Patience-is-Key and Last-Stand math; Shop leaves it unset.
#   on_sold        — Optional Callable(refund_int, joker_dict) called after a
#                    successful sale. JokerHud has already refreshed slots and
#                    hidden the tooltip by the time this fires.
#
# `set_enabled(false)` hides the tooltip and makes update_tooltip() a no-op
# until re-enabled. Main uses this when round_over flips true.

const LAYOUT_GRID:         String = "grid"
const LAYOUT_ROW_CENTERED: String = "row_centered"
const PREFER_ABOVE:        String = "above"
const PREFER_BELOW:        String = "below"

# Width of the shop's joker container, used to center the row.
const SHOP_CONTAINER_WIDTH: float = 316.0

var _slots_root: Control
var _header: Label
var _tooltip: Panel
var _tip_name: Label
var _tip_category: Label
var _tip_desc: RichTextLabel
var _sell_button: Button
var _viewport: Viewport
var _layout: String
var _tooltip_prefer: String

var _desc_suffix_provider: Callable = Callable()
var _on_sold: Callable = Callable()

var _enabled: bool = true
var _tooltip_index: int = -1

# Drag-to-reorder (#139): press on a filled slot, release over another slot.
var _drag_from: int = -1
var _reorder_allowed: Callable = Callable()   # optional () -> bool; Main blocks it mid-cascade
var _on_reordered: Callable = Callable()      # optional () -> void; owners save here


func _init(
		slots_root: Control,
		header: Label,
		tooltip: Panel,
		tip_name: Label,
		tip_category: Label,
		tip_desc: RichTextLabel,
		sell_button: Button,
		viewport: Viewport,
		layout: String = LAYOUT_GRID,
		tooltip_prefer: String = PREFER_ABOVE,
) -> void:
	_slots_root = slots_root
	_header = header
	_tooltip = tooltip
	_tip_name = tip_name
	_tip_category = tip_category
	_tip_desc = tip_desc
	_sell_button = sell_button
	_viewport = viewport
	_layout = layout
	_tooltip_prefer = tooltip_prefer
	_sell_button.pressed.connect(_on_sell_pressed)
	_tooltip.hide()


func set_description_suffix_provider(c: Callable) -> void:
	_desc_suffix_provider = c


func set_on_sold(c: Callable) -> void:
	_on_sold = c


# Optional gate for drag-to-reorder: a Callable returning false blocks it
# (Main passes "board not busy", so the slot order never changes mid-cascade).
func set_reorder_allowed_provider(c: Callable) -> void:
	_reorder_allowed = c


# Optional Callable() run after a successful reorder, e.g. to save.
func set_on_reordered(c: Callable) -> void:
	_on_reordered = c


# Disable to make update_tooltip() a no-op and force-hide if currently shown.
# Used by Main when round_over flips true.
func set_enabled(value: bool) -> void:
	if _enabled == value:
		return
	_enabled = value
	if not value:
		hide_tooltip()


# Render every slot panel from RunData. Call after any change to joker_slots.
func refresh_slots() -> void:
	var effective_limit: int = RunData.JOKER_SLOT_LIMIT + RunData.bonus_joker_slots
	_header.text = "Jokers (%d/%d)" % [RunData.joker_slots.size(), effective_limit]
	var start_x: float = 0.0
	if _layout == LAYOUT_ROW_CENTERED:
		var total_w: float = effective_limit * 60.0 + (effective_limit - 1) * 4.0
		start_x = (SHOP_CONTAINER_WIDTH - total_w) / 2.0
	for i in range(effective_limit):
		var slot: Panel = _ensure_slot(i, start_x)
		var name_label: Label = slot.get_node("NameLabel") as Label
		var cat_label: Label = slot.get_node("CategoryLabel") as Label
		if i < RunData.joker_slots.size():
			var jid: String = RunData.joker_slots[i]
			var joker: Dictionary = Jokers.by_id(jid)
			var negative: bool = RunData.is_joker_negative(jid)
			var raw_name: String = str(joker.get("name", "?"))
			name_label.text = raw_name
			name_label.add_theme_font_size_override("font_size", Jokers.slot_font_size_for(raw_name))
			cat_label.text = Jokers.category_tag(joker.get("category", ""))
			slot.modulate = Jokers.slot_tint(joker.get("category", ""))
			GameUI.apply_rarity_border(slot, joker.get("rarity", "common"))
			if negative:
				GameUI.paint_negative_border(slot)
		else:
			name_label.text = "—"
			cat_label.text = ""
			slot.modulate = Color(0.55, 0.58, 0.68, 1)
			GameUI.apply_rarity_border(slot, "sold")


# Returns slot panel at index, creating it from the "Slot1" template if missing.
# Layout positioning differs by mode: grid wraps to a second row at
# JOKER_SLOT_LIMIT, row_centered uses caller-provided start_x for centering.
func _ensure_slot(index: int, start_x: float) -> Panel:
	var slot_name: String = "Slot%d" % (index + 1)
	var slot: Panel = _slots_root.get_node_or_null(slot_name) as Panel
	if slot == null:
		var template: Panel = _slots_root.get_node("Slot1") as Panel
		# No DUPLICATE_SIGNALS: the template's gui_input connection is bound to
		# the template itself, so each copy wires its own below.
		slot = template.duplicate(Node.DUPLICATE_GROUPS | Node.DUPLICATE_SCRIPTS | Node.DUPLICATE_USE_INSTANTIATION) as Panel
		slot.name = slot_name
		_slots_root.add_child(slot)
	slot.set_meta("slot_index", index)
	if not slot.has_meta("reorder_wired"):
		slot.set_meta("reorder_wired", true)
		slot.gui_input.connect(_on_slot_gui_input.bind(slot))
	if _layout == LAYOUT_GRID:
		var col: int = index % RunData.JOKER_SLOT_LIMIT
		var row: int = index / RunData.JOKER_SLOT_LIMIT
		var x: float = col * 64.0
		var y: float = row * 114.0
		slot.offset_left = x
		slot.offset_right = x + 60.0
		slot.offset_top = y
		slot.offset_bottom = y + 110.0
	else:
		var x: float = start_x + index * 64.0
		slot.offset_left = x
		slot.offset_right = x + 60.0
		slot.offset_top = 0.0
		slot.offset_bottom = 110.0
	(slot.get_node("NameLabel") as Label).offset_right = 58.0
	(slot.get_node("CategoryLabel") as Label).offset_right = 58.0
	return slot


func _can_reorder() -> bool:
	if not _enabled:
		return false
	return not _reorder_allowed.is_valid() or bool(_reorder_allowed.call())


# Press on a filled slot starts a drag; the release (Godot delivers it to the
# pressed control) drops the joker on whichever slot is under the mouse.
func _on_slot_gui_input(event: InputEvent, slot: Panel) -> void:
	var mb := event as InputEventMouseButton
	if mb == null or mb.button_index != MOUSE_BUTTON_LEFT:
		return
	var index: int = int(slot.get_meta("slot_index", -1))
	if mb.pressed:
		if index >= 0 and index < RunData.joker_slots.size() and _can_reorder():
			_drag_from = index
			slot.modulate = slot.modulate.darkened(0.35)
		return
	if _drag_from < 0:
		return
	var from: int = _drag_from
	_drag_from = -1
	var to: int = slot_index_at(_viewport.get_mouse_position())
	if to >= RunData.joker_slots.size():
		to = RunData.joker_slots.size() - 1   # dropped on an empty slot: move to the end
	if to >= 0 and to != from and _can_reorder() and RunData.move_joker(from, to):
		hide_tooltip()
		refresh_slots()
		if _on_reordered.is_valid():
			_on_reordered.call()
	else:
		refresh_slots()   # restore the dimmed source slot


# The slot index whose panel contains `pos` (viewport coordinates), or -1.
func slot_index_at(pos: Vector2) -> int:
	for child in _slots_root.get_children():
		var p := child as Panel
		if p != null and p.has_meta("slot_index") and p.visible and p.get_global_rect().has_point(pos):
			return int(p.get_meta("slot_index"))
	return -1


# Drive tooltip hover/sticky state. Call every frame from owner's _process.
func update_tooltip() -> void:
	if not _enabled:
		return
	var mouse_pos: Vector2 = _viewport.get_mouse_position()
	var hovered_slot: int = -1
	for i in range(RunData.joker_slots.size()):
		var slot: Control = _slots_root.get_node_or_null("Slot%d" % (i + 1)) as Control
		if slot == null:
			continue
		if slot.get_global_rect().has_point(mouse_pos):
			hovered_slot = i
			break
	var sticky: bool = _mouse_in_sticky_zone(mouse_pos)
	if hovered_slot != -1:
		if hovered_slot != _tooltip_index:
			_tooltip_index = hovered_slot
			show_for_slot(hovered_slot)
	elif sticky:
		# Mouse is over the tooltip or in the bridge — keep it up so the sell
		# button stays reachable on the slot → tooltip path.
		pass
	else:
		if _tooltip_index != -1:
			hide_tooltip()


# True if the mouse is inside the slot rect, the tooltip rect, or the
# vertical-gap bridge between them on their shared horizontal extent. Each
# rect is grown slightly for forgiveness on imperfect mouse paths.
func _mouse_in_sticky_zone(mouse_pos: Vector2) -> bool:
	if not _tooltip.visible:
		return false
	if _tooltip_index < 0 or _tooltip_index >= RunData.joker_slots.size():
		return false
	var slot: Control = _slots_root.get_node_or_null("Slot%d" % (_tooltip_index + 1)) as Control
	if slot == null:
		return false
	var slot_rect: Rect2 = slot.get_global_rect()
	var tooltip_rect: Rect2 = _tooltip.get_global_rect()
	var pad: float = 6.0
	if slot_rect.grow(pad).has_point(mouse_pos):
		return true
	if tooltip_rect.grow(pad).has_point(mouse_pos):
		return true
	var bridge_left: float = max(slot_rect.position.x, tooltip_rect.position.x) - pad
	var bridge_right: float = min(slot_rect.end.x, tooltip_rect.end.x) + pad
	var bridge_top: float = min(slot_rect.end.y, tooltip_rect.end.y) - pad
	var bridge_bottom: float = max(slot_rect.position.y, tooltip_rect.position.y) + pad
	if bridge_right > bridge_left and bridge_bottom > bridge_top:
		var bridge: Rect2 = Rect2(
			bridge_left, bridge_top,
			bridge_right - bridge_left, bridge_bottom - bridge_top,
		)
		if bridge.has_point(mouse_pos):
			return true
	return false


func show_for_slot(slot_index: int) -> void:
	if slot_index < 0 or slot_index >= RunData.joker_slots.size():
		return
	var jid: String = RunData.joker_slots[slot_index]
	var joker: Dictionary = Jokers.by_id(jid)
	var negative: bool = RunData.is_joker_negative(jid)
	_tip_name.text = str(joker.get("name", "?"))
	_tip_category.text = ("Negative · " + Jokers.category_tag(joker.get("category", ""))) if negative \
			else Jokers.category_tag(joker.get("category", ""))
	var desc: String = str(joker.get("description", ""))
	if _desc_suffix_provider.is_valid():
		desc += str(_desc_suffix_provider.call(jid, joker))
	if negative:
		desc += "\n\nNegative — does not count against your joker slot limit."
	_tip_desc.text = desc
	_sell_button.text = "Sell (%dg)" % RunData.get_joker_sell_price(jid)
	_tooltip_index = slot_index
	_resize_tooltip()
	_position_tooltip(slot_index)
	_tooltip.show()


# Re-layout so the panel fits the current description text. Children are
# stacked top → bottom with consistent padding; description gets the height
# it needs at a fixed width, sell button + panel follow.
func _resize_tooltip() -> void:
	const PAD: float = 10.0
	const GAP: float = 4.0
	const DESC_WIDTH: float = 300.0
	const NAME_H: float = 26.0
	const CAT_H: float = 20.0
	const DESC_MIN_H: float = 30.0
	const BTN_W: float = 140.0
	const BTN_H: float = 32.0
	const BTN_GAP: float = 10.0
	var panel_w: float = DESC_WIDTH + PAD * 2.0
	_tip_desc.size.x = DESC_WIDTH
	var desc_h: float = max(_tip_desc.get_content_height(), DESC_MIN_H)
	var name_y: float = PAD
	var cat_y: float = name_y + NAME_H + GAP
	var desc_y: float = cat_y + CAT_H + GAP
	var btn_y: float = desc_y + desc_h + BTN_GAP
	var panel_h: float = btn_y + BTN_H + PAD
	_tooltip.size = Vector2(panel_w, panel_h)
	_tip_name.position = Vector2(PAD, name_y)
	_tip_name.size = Vector2(DESC_WIDTH, NAME_H)
	_tip_category.position = Vector2(PAD, cat_y)
	_tip_category.size = Vector2(DESC_WIDTH, CAT_H)
	_tip_desc.position = Vector2(PAD, desc_y)
	_tip_desc.size = Vector2(DESC_WIDTH, desc_h)
	_sell_button.size = Vector2(BTN_W, BTN_H)
	_sell_button.position = Vector2((panel_w - BTN_W) * 0.5, btn_y)


func _position_tooltip(slot_index: int) -> void:
	var slot: Control = _slots_root.get_node_or_null("Slot%d" % (slot_index + 1)) as Control
	if slot == null:
		return
	var slot_rect: Rect2 = slot.get_global_rect()
	var viewport_size: Vector2 = _viewport.get_visible_rect().size
	var tooltip_size: Vector2 = _tooltip.size
	var pos: Vector2
	if _tooltip_prefer == PREFER_BELOW:
		pos = Vector2(
			slot_rect.position.x + slot_rect.size.x * 0.5 - tooltip_size.x * 0.5,
			slot_rect.position.y + slot_rect.size.y + 8.0,
		)
		if pos.y + tooltip_size.y > viewport_size.y - 8.0:
			pos.y = slot_rect.position.y - tooltip_size.y - 8.0
	else:
		pos = Vector2(
			slot_rect.position.x + slot_rect.size.x * 0.5 - tooltip_size.x * 0.5,
			slot_rect.position.y - tooltip_size.y - 8.0,
		)
		if pos.y < 8.0:
			pos.y = slot_rect.position.y + slot_rect.size.y + 8.0
	pos.x = clamp(pos.x, 8.0, viewport_size.x - tooltip_size.x - 8.0)
	pos.y = clamp(pos.y, 8.0, viewport_size.y - tooltip_size.y - 8.0)
	_tooltip.position = pos


func hide_tooltip() -> void:
	_tooltip.hide()
	_tooltip_index = -1


func _on_sell_pressed() -> void:
	if _tooltip_index < 0 or _tooltip_index >= RunData.joker_slots.size():
		return
	var jid: String = RunData.joker_slots[_tooltip_index]
	var joker: Dictionary = Jokers.by_id(jid)
	var refund: int = RunData.sell_joker_at(_tooltip_index)
	hide_tooltip()
	refresh_slots()
	if _on_sold.is_valid():
		_on_sold.call(refund, joker)

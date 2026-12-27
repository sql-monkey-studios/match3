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
#   description_suffix_provider — Optional Callable(jid, joker, slot_index)
#                    returning a String of extra description text. Main uses this
#                    for live Patience-is-Key and Last-Stand math and the
#                    Blackout note on Paint; Shop leaves it unset.
#   on_sold        — Optional Callable(refund_int, joker_dict) called after a
#                    successful sale. JokerHud has already refreshed slots and
#                    hidden the tooltip by the time this fires.
#
# `set_enabled(false)` hides the tooltip and makes update_tooltip() a no-op
# until re-enabled. Main uses this when round_over flips true.

const EMPTY_SLOT_FONT_SIZE: int = 11   # the dash in a slot without a joker
const LAYOUT_GRID:         String = "grid"
const LAYOUT_ROW_CENTERED: String = "row_centered"
const PREFER_ABOVE:        String = "above"
const PREFER_BELOW:        String = "below"

# Width of the shop's joker container, used to center the row.
const SHOP_CONTAINER_WIDTH: float = 316.0

# Width of a single row of `slot_count` joker slots (60px each, 4px apart).
static func row_width(slot_count: int) -> float:
	return slot_count * 60.0 + (slot_count - 1) * 4.0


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
# Tooltip text widths, narrowest first (see show_for_slot).
const TOOLTIP_DESC_WIDTHS: Array[float] = [300.0, 420.0, 540.0]

# Drag-to-reorder (#139): press on a filled slot, a ghost copy follows the
# mouse, release over another slot to drop it there.
var _drag_from: int = -1
var _ghost: Panel = null              # the picked-up copy that follows the mouse
var _grab_offset: Vector2 = Vector2.ZERO
# Instance ids of slots whose gui_input is wired. Kept here, not in node
# metadata, because duplicate() copies metadata onto the bonus-slot copies.
var _wired_slots: Dictionary = {}

# Outlines while dragging: "you can grab this" and "it lands here".
const HOVER_TOKEN: String = "ink"
const TARGET_TOKEN: String = "accent_orange"
const ROW_STEP: float = 114.0   # from one row of slots to the next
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
	_tooltip.theme_type_variation = "SheetPanel"   # solid: it sits on other text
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
		if _drag_from >= 0:
			_end_drag()
			refresh_slots()


# Render every slot panel from RunData. Call after any change to joker_slots.
func refresh_slots() -> void:
	var effective_limit: int = RunData.JOKER_SLOT_LIMIT + RunData.bonus_joker_slots
	_header.text = "Jokers (%d/%d)" % [RunData.joker_slots.size(), effective_limit]
	var start_x: float = 0.0
	if _layout == LAYOUT_ROW_CENTERED:
		start_x = (SHOP_CONTAINER_WIDTH - row_width(effective_limit)) / 2.0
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
			slot.add_theme_stylebox_override("panel", AeroStyle.slot_box(str(joker.get("rarity", "common")), negative, AeroTheme.mood))
			slot.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
			_show_color_icon(slot, RunData.effective_color_at(i), Jokers.slot_tint(joker.get("category", "")))
			if i == _drag_from:
				slot.modulate = slot.modulate.darkened(0.45)
		else:
			name_label.text = "—"
			name_label.add_theme_font_size_override("font_size", EMPTY_SLOT_FONT_SIZE)
			cat_label.text = ""
			slot.modulate = Color.WHITE
			slot.add_theme_stylebox_override("panel", AeroStyle.slot_box("", false, AeroTheme.mood))
			slot.mouse_default_cursor_shape = Control.CURSOR_ARROW
			_show_color_icon(slot, -1, Color.WHITE)
	# Panels past the limit (it dropped: a Negative joker was sold or removed)
	# are hidden and lose their index, so they neither show the joker they last
	# rendered nor take a hover or a drop (#249). _ensure_slot shows them again
	# when the limit grows.
	var extra_n: int = effective_limit + 1
	var extra: Panel = _slots_root.get_node_or_null("Slot%d" % extra_n) as Panel
	while extra != null:
		extra.hide()
		if extra.has_meta("slot_index"):
			extra.remove_meta("slot_index")
		extra_n += 1
		extra = _slots_root.get_node_or_null("Slot%d" % extra_n) as Panel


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
	slot.show()   # may have been hidden while the limit was lower (#249)
	if not _wired_slots.has(slot.get_instance_id()):
		_wired_slots[slot.get_instance_id()] = true
		slot.gui_input.connect(_on_slot_gui_input.bind(slot))
	if slot.get_node_or_null("HoverFrame") == null:
		slot.add_child(_make_frame())
	if slot.get_node_or_null("ColorIcon") == null:   # by name: slots are copies of Slot1
		slot.add_child(_make_color_icon())
	if _layout == LAYOUT_GRID:
		var col: int = index % RunData.JOKER_SLOT_LIMIT
		var row: int = index / RunData.JOKER_SLOT_LIMIT
		var x: float = col * 64.0
		var y: float = row * ROW_STEP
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
		# A release can be lost (e.g. alt-tab mid-press); never let a stale
		# drag carry over into this press.
		if _drag_from >= 0:
			_end_drag()
			refresh_slots()
		if index >= 0 and index < RunData.joker_slots.size() and _can_reorder():
			_begin_drag(index, slot)
		return
	if _drag_from < 0:
		return
	var from: int = _drag_from
	var to: int = _drop_index_at(_viewport.get_mouse_position())
	_end_drag()
	if to >= 0 and to != from and _can_reorder() and RunData.move_joker(from, to):
		refresh_slots()
		if _on_reordered.is_valid():
			_on_reordered.call()
	else:
		refresh_slots()   # restore the dimmed source slot


# Pick the joker up: dim its slot and float a copy of it under the mouse.
func _begin_drag(index: int, slot: Panel) -> void:
	_drag_from = index
	hide_tooltip()
	_grab_offset = _viewport.get_mouse_position() - slot.global_position
	_ghost = slot.duplicate(0) as Panel   # children copied; no signals, groups or scripts
	_ghost.name = "DragGhost"
	# The copy carries the slot's metadata; drop it so slot_index_at and the
	# frame pass never mistake the ghost (always under the mouse) for a slot.
	_ghost.remove_meta("slot_index")
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.top_level = true               # positioned in viewport space, drawn over the row
	_ghost.z_index = 100
	_ghost.size = slot.size
	_ghost.pivot_offset = slot.size / 2.0
	_ghost.scale = Vector2(1.08, 1.08)
	_ghost.modulate = Color(slot.modulate, 0.92)
	var frame := _ghost.get_node_or_null("HoverFrame") as Panel
	if frame != null:
		frame.hide()
	_slots_root.add_child(_ghost)
	_ghost.global_position = _viewport.get_mouse_position() - _grab_offset
	slot.modulate = slot.modulate.darkened(0.45)
	slot.mouse_default_cursor_shape = Control.CURSOR_MOVE


func _end_drag() -> void:
	_drag_from = -1
	if _ghost != null and is_instance_valid(_ghost):
		_ghost.queue_free()
	_ghost = null
	_show_frames(-1, AeroTheme.color(HOVER_TOKEN))


# Where a drop at `pos` would land: the slot under it, the end of the row for
# an empty slot, or -1 when it isn't over the row at all.
func _drop_index_at(pos: Vector2) -> int:
	var to: int = slot_index_at(pos)
	if to >= RunData.joker_slots.size():
		to = RunData.joker_slots.size() - 1
	return to


# The printed color (#135) between a slot's name and category, hidden until set.
func _make_color_icon() -> TextureRect:
	var icon := TextureRect.new()
	icon.name = "ColorIcon"
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.position = Vector2(21.0, 53.0)
	icon.size = Vector2(18.0, 18.0)
	icon.hide()
	return icon


# `tint` is the slot's modulate; the icon undoes it, or a candy color would shift.
func _show_color_icon(slot: Panel, color: int, tint: Color) -> void:
	var icon := slot.get_node("ColorIcon") as TextureRect
	var path: String = GameUI.shape_icon_path(color)
	icon.visible = path != ""
	icon.texture = load(path) if path != "" else null
	icon.self_modulate = Color(1.0 / tint.r, 1.0 / tint.g, 1.0 / tint.b)
	# The name makes room for the icon under it.
	var name_label := slot.get_node("NameLabel") as Label
	name_label.offset_top = 3.0 if icon.visible else 4.0
	name_label.offset_bottom = 53.0 if icon.visible else 68.0


# A rounded outline drawn just outside the slot, hidden until hover or drag.
func _make_frame() -> Panel:
	var frame := Panel.new()
	frame.name = "HoverFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = -3.0
	frame.offset_top = -3.0
	frame.offset_right = 3.0
	frame.offset_bottom = 3.0
	var style: StyleBoxFlat = AeroStyle.hover_box(AeroTheme.mood)   # "you can grab this"
	style.set_corner_radius_all(11)
	frame.add_theme_stylebox_override("panel", style)
	frame.hide()
	return frame


# Show the outline on slot `index` only (-1 hides them all), in `color`.
func _show_frames(index: int, color: Color) -> void:
	for child in _slots_root.get_children():
		var p := child as Panel
		if p == null or not p.has_meta("slot_index"):
			continue
		var frame := p.get_node_or_null("HoverFrame") as Panel
		if frame == null:
			continue
		var on: bool = int(p.get_meta("slot_index")) == index
		frame.visible = on
		if on:
			var style := frame.get_theme_stylebox("panel") as StyleBoxFlat
			if style != null:
				style.border_color = color


# Per frame: move the ghost and mark the drop slot while dragging; otherwise
# outline the hovered joker so it reads as grabbable. Returns true while a
# drag is in progress (the tooltip stays hidden then).
func _update_drag_and_hover(mouse_pos: Vector2) -> bool:
	if _drag_from >= 0:
		if not _can_reorder():   # round ended or a cascade started mid-drag
			_end_drag()
			refresh_slots()
			return false
		if _ghost != null and is_instance_valid(_ghost):
			_ghost.global_position = mouse_pos - _grab_offset
		var target: int = _drop_index_at(mouse_pos)
		_show_frames(target if target != _drag_from else -1, AeroTheme.color(TARGET_TOKEN))
		return true
	var hovered: int = slot_index_at(mouse_pos)
	if hovered >= RunData.joker_slots.size() or not _can_reorder():
		hovered = -1
	_show_frames(hovered, AeroTheme.color(HOVER_TOKEN))
	return false


# The slot index whose panel contains `pos` (viewport coordinates), or -1.
func slot_index_at(pos: Vector2) -> int:
	for child in _slots_root.get_children():
		var p := child as Panel
		if p != null and p.has_meta("slot_index") and p.visible and p.get_global_rect().has_point(pos):
			return int(p.get_meta("slot_index"))
	return -1


# Drive tooltip hover/sticky state. Call every frame from owner's _process.
func update_tooltip() -> void:
	update_hover(_viewport.get_mouse_position())


func update_hover(mouse_pos: Vector2) -> void:
	if _drag_from < 0 and GameUI.is_covered(_slots_root):   # a pop-up is open over the row (#431)
		_show_frames(-1, AeroTheme.color(HOVER_TOKEN))
		if _tooltip_index != -1:
			hide_tooltip()
		return
	if _update_drag_and_hover(mouse_pos):
		return
	if not _enabled:
		return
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
	var desc: String = Jokers.with_copy_note(jid, str(joker.get("description", "")))
	var color: int = RunData.effective_color_at(slot_index)
	if color >= 0:
		desc += "\nPrinted color: " + GameUI.shape_icon_bbcode(color, 18)
	if _desc_suffix_provider.is_valid():
		desc += str(_desc_suffix_provider.call(jid, joker, slot_index))
	if jid == "mirror":
		desc += _mirror_status(slot_index)
	elif jid == "relay":
		desc += _relay_status(slot_index)
	if negative:
		desc += "\n\nNegative — does not count against your joker slot limit."
	_tip_desc.text = AeroTheme.tint(desc)
	_sell_button.text = "Sell (%s)" % CoinGlyph.amount(RunData.get_joker_sell_price(jid))
	_tooltip_index = slot_index
	# A long text (a Negative joker with all its lines) can be too tall to fit
	# above or below the slot: widen the panel rather than cover the slot.
	var slot: Control = _slots_root.get_node_or_null("Slot%d" % (slot_index + 1)) as Control
	for width in TOOLTIP_DESC_WIDTHS:
		_resize_tooltip(width)
		_position_tooltip(slot_index)
		if slot == null or not _tooltip.get_global_rect().intersects(slot.get_global_rect()):
			break
	_tooltip.show()


func _status_color(kind: String) -> String:
	return {"good": "accent_green", "idle": "accent_orange", "bad": "accent_red"}[kind]


# Tooltip line for a Mirror (#140): what it copies right now, or why not.
func _mirror_status(slot_index: int) -> String:
	var target: String = RunData.mirror_target(slot_index)
	if target != "":
		var color: int = RunData.effective_color_at(slot_index)
		var swatch: String = " " + GameUI.shape_icon_bbcode(color, 18) if color >= 0 else ""
		return "\n[color=%s]Copying: %s%s[/color]" % [_status_color("good"), str(Jokers.by_id(target).get("name", target)), swatch]
	var i: int = slot_index + 1
	while i < RunData.joker_slots.size() and RunData.joker_slots[i] == "mirror":
		i += 1
	if i >= RunData.joker_slots.size():
		return "\n[color=%s]Copying nothing: no joker to its right.[/color]" % _status_color("idle")
	var name: String = str(Jokers.by_id(RunData.joker_slots[i]).get("name", "?"))
	return "\n[color=%s]Incompatible: %s can't be copied.[/color]" % [_status_color("bad"), name]


# Tooltip line for a Relay (#141): what it wires together, or why it's idle.
func _relay_status(slot_index: int) -> String:
	var pair: Array = RunData.relay_pair(slot_index)
	if not pair.is_empty():
		return "\n[color=%s]Relaying: %s -> %s[/color]" % [_status_color("good"),
			str(Jokers.by_id(pair[0]).get("name", pair[0])), str(Jokers.by_id(pair[1]).get("name", pair[1]))]
	var left: String = RunData.effective_joker_at(slot_index - 1)
	var right: String = RunData.effective_joker_at(slot_index + 1)
	var why: String
	if left == "" or right == "":
		why = "needs a joker on both sides"
	elif not RunData._relayable(left):
		why = "%s on its left can't be relayed" % str(Jokers.by_id(left).get("name", left))
	elif not RunData._relayable(right):
		why = "%s on its right can't be relayed" % str(Jokers.by_id(right).get("name", right))
	else:
		why = "%s on its right can't be fired an extra time" % str(Jokers.by_id(right).get("name", right))
	return "\n[color=%s]Inactive: %s.[/color]" % [_status_color("bad"), why]


# Re-layout so the panel fits the current description text. Children are
# stacked top → bottom with consistent padding; description gets the height
# it needs at a fixed width, sell button + panel follow.
func _resize_tooltip(desc_width: float) -> void:
	const PAD: float = 10.0
	const GAP: float = 4.0
	const NAME_H: float = 26.0
	const CAT_H: float = 20.0
	const DESC_MIN_H: float = 30.0
	const BTN_W: float = 140.0
	# The gel pill needs 40 px for its round ends; it takes them from the gaps, so
	# the tooltip is no taller and still fits above the slots.
	const BTN_H: float = 40.0
	const BTN_GAP: float = 6.0
	var panel_w: float = desc_width + PAD * 2.0
	_tip_desc.size.x = desc_width
	var desc_h: float = max(_tip_desc.get_content_height(), DESC_MIN_H)
	var name_y: float = PAD
	var cat_y: float = name_y + NAME_H + GAP
	var desc_y: float = cat_y + CAT_H + GAP
	var btn_y: float = desc_y + desc_h + BTN_GAP
	var panel_h: float = btn_y + BTN_H + BTN_GAP
	_tooltip.size = Vector2(panel_w, panel_h)
	_tip_name.position = Vector2(PAD, name_y)
	_tip_name.size = Vector2(desc_width, NAME_H)
	_tip_category.position = Vector2(PAD, cat_y)
	_tip_category.size = Vector2(desc_width, CAT_H)
	_tip_desc.position = Vector2(PAD, desc_y)
	_tip_desc.size = Vector2(desc_width, desc_h)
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

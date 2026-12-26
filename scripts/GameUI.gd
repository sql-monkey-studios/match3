extends RefCounted
class_name GameUI

# Shared display helpers used by both Main and Shop.
# All functions are static so callers need no instance.

# Magenta border / accent for negative-modifier jokers (matches Balatro). Used
# on shop card borders, slot HUD borders, and the NEGATIVE badge text.
const NEGATIVE_HEX: String = "#c87df0"


static func shape_symbol(tile_type: int) -> String:
	match tile_type:
		0: return "●"
		1: return "■"
		2: return "▲"
		3: return "◆"
		4: return "✚"
		5: return "⬢"
	return "?"


# Plain-text shape name (singular). Used by Label widgets that don't support
# BBCode [img] tags — e.g. the round-result overlay.
static func shape_name(tile_type: int) -> String:
	match tile_type:
		0: return "circle"
		1: return "square"
		2: return "triangle"
		3: return "diamond"
		4: return "cross"
		5: return "hexagon"
	return "candy"


# Path to the candy icon SVG for the given tile_type. Used by HUD/Shop labels
# instead of Unicode shape glyphs — web fonts don't reliably include the
# geometric shapes block (U+25A0-U+25FF), so images give us consistent
# cross-platform rendering and an easy hook to swap in real art later.
static func shape_icon_path(tile_type: int) -> String:
	match tile_type:
		0: return "res://assets/icons/candies/circle.svg"
		1: return "res://assets/icons/candies/square.svg"
		2: return "res://assets/icons/candies/triangle.svg"
		3: return "res://assets/icons/candies/diamond.svg"
		4: return "res://assets/icons/candies/cross.svg"
		5: return "res://assets/icons/candies/hexagon.svg"
	return ""


# BBCode snippet for embedding a candy icon inline in a RichTextLabel.
# Color is baked into the SVG so no surrounding [color] tag is needed.
static func shape_icon_bbcode(tile_type: int, size: int = 24) -> String:
	var path: String = shape_icon_path(tile_type)
	if path == "":
		return "?"
	return "[img=%d]%s[/img]" % [size, path]


static func shape_color_hex(tile_type: int) -> String:
	if tile_type < 0 or tile_type >= Tile.COLORS.size():
		return "#ffffff"
	return "#" + Tile.COLORS[tile_type].to_html(false)


# The permanent items you own as BBCode lines with hover texts, for the Items
# lists of Main and the Shop (#470). `icon_size`: the candy icon and multiplier
# text of a shape row.
static func owned_item_lines(icon_size: int) -> Array:
	var counts: Dictionary = {}
	for id in RunData.permanent_items:
		counts[id] = counts.get(id, 0) + 1

	# Build shape-multiplier rows with hints. Each row covers one tile_type and
	# folds contributions from that color's Boost item + Sweet Glaze.
	var lines: Array = []
	var global_count: int = counts.get("global_boost", 0)
	var shown_types: Dictionary = {}
	var shape_entries: Array = []
	for id in counts.keys():
		var item: Dictionary = Items.by_id(id)
		if item.get("effect", "") != "shape_multiplier":
			continue
		var tile_type: int = item.get("tile_type", -1)
		shown_types[tile_type] = true
		var mult: float = 1.0 + float(counts[id]) * 0.25 + float(global_count) * 0.05
		shape_entries.append({"mult": mult, "tile_type": tile_type, "boost_id": id, "boost_n": counts[id]})
	if global_count > 0:
		for tile_type in range(6):
			if shown_types.has(tile_type):
				continue
			shape_entries.append({"mult": 1.0 + float(global_count) * 0.05, "tile_type": tile_type, "boost_id": "", "boost_n": 0})
	shape_entries.sort_custom(func(a, b): return a.mult > b.mult)
	for e in shape_entries:
		var line_body: String = "%s [font_size=%d]×%.2f[/font_size]" % [
			shape_icon_bbcode(e.tile_type, icon_size), icon_size, e.mult,
		]
		var hint_parts: Array = []
		if e.boost_id != "":
			var bd: Dictionary = Items.by_id(e.boost_id)
			hint_parts.append("%s ×%d: %s" % [bd.get("name", e.boost_id), e.boost_n, bd.get("description", "")])
		if global_count > 0:
			var gd: Dictionary = Items.by_id("global_boost")
			hint_parts.append("Sweet Glaze ×%d: %s" % [global_count, gd.get("description", "")])
		# Godot's [hint=...] attribute is single-line — joining hint_parts with
		# a literal "\n" breaks BBCode parsing on the Sweet-Glaze + shape-boost
		# combo and the raw [hint=...]...[/hint] markup renders as visible text.
		lines.append(hint(" · ".join(hint_parts), line_body))

	for id in counts.keys():
		var item: Dictionary = Items.by_id(id)
		var line: String = ""
		match item.get("effect", ""):
			"shape_multiplier", "global_shape_multiplier":
				continue  # already rendered in the shape rows above
			"cascade_multiplier":
				line = "[color=accent_blue]Cascade[/color] +%.2f×/chain" % (float(counts[id]) * 0.25)
			"spawn_tilt":
				var tilt_icon: String = shape_icon_bbcode(int(item.get("tile_type", -1)), 22)
				line = "%s Tilt +%d%% spawn" % [tilt_icon, int(counts[id]) * 5]
			_:
				var nm: String = item.get("name", id)
				if int(counts[id]) > 1:
					line = "%s ×%d" % [nm, int(counts[id])]
				else:
					line = nm
		var desc: String = String(item.get("description", ""))
		var note: String = Jokers.copy_note(id)
		if note != "":
			desc += " · " + note   # [hint=] must stay single-line
		if desc != "":
			lines.append(hint(desc, line))
		else:
			lines.append(line)
	return lines


# `body` with a hover text, as BBCode. The quotes matter: without them one
# apostrophe in the text ("candy's") makes Godot print the tag instead.
static func hint(text: String, body: String) -> String:
	return "[hint=\"%s\"]%s[/hint]" % [text.replace("\"", "'"), body]


# --- Text modal -------------------------------------------------------------
# Builds a centered scrollable text panel on its own CanvasLayer, dim-to-close
# background, "Got it" button at the bottom. Used by the Glossary buttons on
# StartMenu and Shop (and any future read-only popup of this shape).
#
# Returns the CanvasLayer so the caller can guard against double-open by
# nulling its own tracker on close — pass a Callable via `on_closed` to be
# notified. ASCII / Latin-1 only in the body to dodge the itch.io web build's
# tofu-on-U+00FF+ font issue. `aero`: the new look, for hosts already converted.
# "Got it" holds the keyboard while the window is open (Escape presses it), and
# closing gives the focus back to where it was (#375). A mouse player, whose focus
# is hidden, gets no focus ring from this.
static func open_text_modal(host: Node, title_text: String, body_bbcode: String,
		on_closed: Callable = Callable()) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 10
	host.add_child(layer)
	var had: Control = host.get_viewport().gui_get_focus_owner() if host.is_inside_tree() else null
	var ring: bool = had == null or had.has_focus(true)   # false: the mouse put it there
	var opener: WeakRef = weakref(had)

	var close_fn := func():
		if is_instance_valid(layer):
			layer.queue_free()
		if on_closed.is_valid():
			on_closed.call()
		var back: Control = opener.get_ref() if opener != null else null
		if back != null and back.is_visible_in_tree():
			back.grab_focus(not ring)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.06, 0.10, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			close_fn.call()
	)
	layer.add_child(dim)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.theme_type_variation = "SheetPanelContainer"
	panel.custom_minimum_size = Vector2(760, 620)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.offset_left   = -380.0
	panel.offset_top    = -310.0
	panel.offset_right  =  380.0
	panel.offset_bottom =  310.0
	layer.add_child(panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left",   28)
	margin.add_theme_constant_override("margin_right",  28)
	margin.add_theme_constant_override("margin_top",    24)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = title_text
	title.theme_type_variation = "ScreenTitle"
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var body := RichTextLabel.new()
	body.theme_type_variation = "GlassText"
	body.bbcode_enabled = true
	body.fit_content = false
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.scroll_active = true
	body.add_theme_font_size_override("normal_font_size", 16)
	body.add_theme_font_size_override("bold_font_size",   16)
	body.text = body_bbcode
	vbox.add_child(body)

	var close_btn := Button.new()
	close_btn.theme_type_variation = "PrimaryButton"
	close_btn.text = "Got it"
	close_btn.custom_minimum_size = Vector2(0, 48)
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.shortcut = Shortcut.new()
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	close_btn.shortcut.events = [escape]
	close_btn.shortcut_in_tooltip = false
	close_btn.pressed.connect(close_fn)
	vbox.add_child(close_btn)
	if close_btn.is_inside_tree():
		close_btn.grab_focus(not ring)
		_hold_focus(host, layer, close_btn)

	return layer


# The screen under a text window never gets the keyboard back while the window is
# up, also not after a window on top of it (Feedback) closed and left nothing
# focused (#375).
static func _hold_focus(host: Node, layer: CanvasLayer, button: Button) -> void:
	var viewport := host.get_viewport()
	var pull := func(node: Control):
		if layer.is_queued_for_deletion() or not host.is_ancestor_of(node):
			return
		var top: Node = node
		while top.get_parent() != host:
			top = top.get_parent()
		if top is CanvasLayer and top.layer >= layer.layer:
			return   # this window, or another one on top of it
		button.grab_focus()
	viewport.gui_focus_changed.connect(pull)
	layer.tree_exiting.connect(func(): viewport.gui_focus_changed.disconnect(pull))


# A yes / no question in the new look (#366). "No" has the focus, so Enter never
# does the thing being asked about; Escape also means no. Frees itself.
static func open_confirm(host: Node, title_text: String, body_text: String,
		yes_text: String, no_text: String, on_yes: Callable) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.name = "ConfirmModal"
	layer.layer = 10
	host.add_child(layer)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = AeroTheme.color("modal_dim")
	layer.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(center)
	var panel := PanelContainer.new()
	panel.theme_type_variation = "SheetPanelContainer"
	center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 20)
	margin.add_child(vbox)

	var title := Label.new()
	title.text = title_text
	title.theme_type_variation = "ScreenTitle"
	title.add_theme_font_size_override("font_size", 30)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)
	var body := Label.new()
	body.text = body_text
	body.theme_type_variation = "GlassLabel"
	body.add_theme_font_size_override("font_size", 18)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(body)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 16)
	vbox.add_child(row)
	var no := Button.new()
	no.name = "No"
	no.text = no_text
	no.theme_type_variation = "PrimaryButton"
	no.shortcut = Shortcut.new()
	var escape := InputEventAction.new()
	escape.action = "ui_cancel"
	no.shortcut.events = [escape]
	no.shortcut_in_tooltip = false
	no.pressed.connect(layer.queue_free)
	var yes := Button.new()
	yes.name = "Yes"
	yes.text = yes_text
	yes.theme_type_variation = "QuietButton"
	yes.pressed.connect(func():
		layer.queue_free()
		on_yes.call())
	for b in [yes, no]:
		b.custom_minimum_size = Vector2(210, 50)
		b.add_theme_font_size_override("font_size", 18)
		row.add_child(b)
	if no.is_inside_tree():
		no.grab_focus()
	return layer


# Glossary of scoring + mechanics terms used in joker / item / voucher
# descriptions. Triggered by Glossary buttons on StartMenu and Shop. Content
# is ASCII / Latin-1 only (no Unicode shapes — they tofu in the web build).
static func glossary_text() -> String:
	return (
		"Terms that show up in joker and item descriptions. If a card's wording is unclear, the answer is probably here.\n\n"
		+ "[b]== Scoring ==[/b]\n"
		+ "[b]Base points[/b] — Raw score before multipliers. Each matched tile contributes 10 base points, scaled by its shape multiplier and any Sweet Spot bonus.\n"
		+ "[b]Multiplier (mult)[/b] — A number multiplied onto base points to get the wave's score. Cascade depth is the main source.\n"
		+ "[b]Wave[/b] — One pass of matches that all resolve at once. After a wave, tiles fall and may trigger another wave (a cascade).\n"
		+ "[b]Cascade[/b] — A chain of waves caused by one swap. Each step deeper into the cascade raises the cascade multiplier.\n"
		+ "[b]Cascade depth[/b] — How many waves into the chain you are. The first wave is depth 0; the first follow-on wave is depth 1.\n"
		+ "[b]Shape multiplier[/b] — Each color (circle, square, etc.) has its own match multiplier. Raised mainly by shop items (Circle Boost, Square Boost, etc.) and Sweet Glaze (global +0.05 per copy across all colors).\n"
		+ "[b]Sweet Spot[/b] — The inner 4x4 of the board. The Sweet Spot joker boosts tiles matched there.\n\n"
		+ "[b]== Tiles ==[/b]\n"
		+ "[b]Super candy[/b] — A glowing tile spawned by matching a 4-in-a-row, 5+, intersection, or 2x2 square — but only if you own the matching shape joker. Including it in any 3+ match triggers the attached joker's super effect.\n"
		+ "[b]Wildcard[/b] — A rainbow tile that counts as any color in matches. Super candies are also wildcards.\n"
		+ "[b]Cotton candy[/b] — Pink obstacle. Can't be matched directly, but adjacent matches destroy it.\n"
		+ "[b]Jelly[/b] — A darker overlay on a cell. Matches peel one layer at a time; some win conditions or bosses require clearing all jelly.\n"
		+ "[b]Shiny[/b] — A small gold sparkle on a tile. Scoring the tile pays bonus gold.\n"
		+ "[b]Bomb[/b] — Counts down each swap. Reach the bottom row to defuse; hitting 0 detonates.\n\n"
		+ "[b]== Match shapes ==[/b]\n"
		+ "[b]3-in-a-row[/b] — Standard match. Scores normally; no super.\n"
		+ "[b]4-in-a-row, 5+, Intersection (T/L/+), Square (2x2)[/b] — Special shapes; each spawns a super candy if you own the corresponding joker. A 2x2 square is a match with or without one.\n"
		+ "[b]Long match[/b] — A match of 4 or more tiles. Some win conditions and jokers count these.\n\n"
		+ "[b]== Round structure ==[/b]\n"
		+ "[b]Ante[/b] — A group of 3 rounds (2 normal + 1 boss). 8 antes to win.\n"
		+ "[b]Boss round[/b] — Last round of an ante. Has a special modifier (Gold Drain, Blackout, Minefield, etc.).\n"
		+ "[b]Swap[/b] — Trading two adjacent tiles. Costs 1 swap unless the result is matchless (revert, free) or a joker refunds it.\n"
		+ "[b]Banked swap[/b] — A stored swap from effects like Reckless or Free Lookahead. Spent automatically to absorb a matchless swap.\n\n"
		+ "[b]== Economy ==[/b]\n"
		+ "[b]Gold[/b] — Currency. Earn from leftover swaps at round end plus interest.\n"
		+ "[b]Interest[/b] — End-of-round bonus: +1" + CoinGlyph.CHAR + " per 5" + CoinGlyph.CHAR + " held, capped (raisable by vouchers).\n"
		+ "[b]Reroll[/b] — Refresh the shop's offers for a cost. The cost climbs with each reroll in the same shop visit.\n"
		+ "[b]Voucher[/b] — One offered per ante. If bought, the effect persists for the rest of the run.\n\n"
		+ "[b]== Common joker mechanics ==[/b]\n"
		+ "[b]Joker Polish[/b] — A round-scoped buff that doubles a chosen joker's effect for that round.\n"
		+ "[b]Mult Lock[/b] — Locks the cascade multiplier at its current value for the rest of the cascade.\n"
		+ "[b]Score Mirror[/b] — Super effect; multiplies the current wave's score by x1.25 per activation.\n"
		+ "[b]Echo[/b] — Doubles the first super activation each round.\n"
		+ "[b]First Strike[/b] — Boosts the first scored wave of the round, once per round.\n"
		+ "[b]Compound Sweetness[/b] — Adds a small bonus per cascade wave index, up to wave 5.\n"
	)


# True while the mouse is on a control of a canvas layer above `c`'s, such as a pop-up
# over it. Every pop-up has its own layer. Hover code that compares rectangles instead
# of using mouse signals must ask this first (#431).
static func is_covered(c: Control) -> bool:
	return c.is_inside_tree() and is_layer_covered(c.get_viewport(), _layer_of(c))


# The same for something that is no Control, such as the board: is the mouse on a control
# of a canvas layer above `layer`?
static func is_layer_covered(viewport: Viewport, layer: int) -> bool:
	var hovered: Control = viewport.gui_get_hovered_control()
	return hovered != null and _layer_of(hovered) > layer


static func _layer_of(c: Control) -> int:
	var layer: CanvasLayer = c.get_canvas_layer_node()
	return layer.layer if layer != null else 0

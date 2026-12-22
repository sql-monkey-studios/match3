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


static func rarity_color(rarity: String) -> Color:
	match rarity:
		"uncommon": return Color(0.26, 0.60, 0.90, 1)
		"rare":     return Color(0.87, 0.70, 0.15, 1)
		"sold":     return Color(0.25, 0.27, 0.33, 1)
	return Color(0.55, 0.57, 0.65, 1)


# Hex form of rarity_color() — used inline in BBCode strings (shop card name
# label) where Color() can't go directly. Keep in sync with rarity_color().
static func rarity_hex(rarity: String) -> String:
	match rarity:
		"uncommon": return "#429ae0"
		"rare":     return "#deb020"
	return "#8a8fa0"


# Stamp a rarity-colored border onto a panel by duplicating its current
# stylebox (so neighboring panels keep the theme's default look). If the
# inherited stylebox isn't a StyleBoxFlat, fall back to a freshly-built one
# matching the shop card defaults — prevents silent no-ops if a future scene
# tweak ships a different base stylebox.
# Give a panel (tooltips, the round-result overlay) a solid background. The
# default theme's panel is semi-transparent, so text over the board or the
# joker row was hard to read (Austin's playtests, 2026-12-08).
const TOOLTIP_BG: Color = Color(0.11, 0.12, 0.16, 1.0)
const TOOLTIP_BORDER: Color = Color(0.36, 0.39, 0.5, 1.0)

static func make_panel_opaque(panel: Panel) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = TOOLTIP_BG
	style.border_color = TOOLTIP_BORDER
	style.set_border_width_all(2)
	style.set_corner_radius_all(6)
	style.shadow_color = Color(0, 0, 0, 0.45)
	style.shadow_size = 6
	panel.add_theme_stylebox_override("panel", style)


static func apply_rarity_border(panel: Panel, rarity: String, border_width: int = 2) -> void:
	var base = panel.get_theme_stylebox("panel")
	var style: StyleBoxFlat
	if base is StyleBoxFlat:
		style = (base as StyleBoxFlat).duplicate() as StyleBoxFlat
	else:
		style = StyleBoxFlat.new()
		style.bg_color = Color(0.17, 0.19, 0.25, 1)
		style.corner_radius_top_left     = 4
		style.corner_radius_top_right    = 4
		style.corner_radius_bottom_left  = 4
		style.corner_radius_bottom_right = 4
	style.border_width_left   = border_width
	style.border_width_right  = border_width
	style.border_width_top    = border_width
	style.border_width_bottom = border_width
	style.border_color = rarity_color(rarity)
	panel.add_theme_stylebox_override("panel", style)


# Override an existing rarity border with the negative-magenta hue. Run AFTER
# apply_rarity_border so it wins. No-ops if the panel doesn't already have a
# StyleBoxFlat — caller should always set the rarity border first.
static func paint_negative_border(panel: Panel) -> void:
	var base = panel.get_theme_stylebox("panel")
	if not (base is StyleBoxFlat):
		return
	var style: StyleBoxFlat = (base as StyleBoxFlat).duplicate() as StyleBoxFlat
	style.border_color = Color(NEGATIVE_HEX)
	panel.add_theme_stylebox_override("panel", style)


# Builds sorted-descending shape-multiplier display lines for the given
# permanent_items count map. Each entry's effective multiplier folds in
# Sweet Glaze (`global_boost`): +0.05× per copy, applied to every type.
# If Sweet Glaze is owned, the 6 candy types not covered by a specific
# `mult_*` boost are also rendered so the player sees the global bonus
# applied universally.
#
# Returns BBCode-formatted strings ready to drop into a label.
static func format_shape_multiplier_lines(counts: Dictionary, font_size: int) -> Array:
	var global_count: int = counts.get("global_boost", 0)
	var entries: Array = []
	var shown_types: Dictionary = {}
	for id in counts.keys():
		var item: Dictionary = Items.by_id(id)
		if item.get("effect", "") != "shape_multiplier":
			continue
		var tile_type: int = item.get("tile_type", -1)
		shown_types[tile_type] = true
		var mult: float = 1.0 + float(counts[id]) * 0.25 + float(global_count) * 0.05
		entries.append({"mult": mult, "tile_type": tile_type})
	if global_count > 0:
		for tile_type in range(6):
			if shown_types.has(tile_type):
				continue
			entries.append({"mult": 1.0 + float(global_count) * 0.05, "tile_type": tile_type})
	entries.sort_custom(func(a, b): return a.mult > b.mult)
	var lines: Array = []
	for e in entries:
		lines.append("%s [font_size=%d]×%.2f[/font_size]" % [
			shape_icon_bbcode(e.tile_type, font_size), font_size, e.mult,
		])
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
static func open_text_modal(host: Node, title_text: String, body_bbcode: String,
		on_closed: Callable = Callable(), aero: bool = false) -> CanvasLayer:
	var layer := CanvasLayer.new()
	layer.layer = 10
	host.add_child(layer)

	var close_fn := func():
		if is_instance_valid(layer):
			layer.queue_free()
		if on_closed.is_valid():
			on_closed.call()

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
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55, 1))
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = false
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.scroll_active = true
	body.add_theme_font_size_override("normal_font_size", 16)
	body.add_theme_font_size_override("bold_font_size",   16)
	body.text = body_bbcode
	vbox.add_child(body)

	var close_btn := Button.new()
	close_btn.text = "Got it"
	close_btn.custom_minimum_size = Vector2(0, 48)
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.pressed.connect(close_fn)
	vbox.add_child(close_btn)

	if aero:
		panel.theme_type_variation = "SheetPanelContainer"
		title.theme_type_variation = "ScreenTitle"
		title.remove_theme_color_override("font_color")
		body.theme_type_variation = "GlassText"
		close_btn.theme_type_variation = "PrimaryButton"

	return layer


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
	dim.color = Color(0.05, 0.06, 0.10, 0.78)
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
		+ "[b]4-in-a-row, 5+, Intersection (T/L/+), Square (2x2)[/b] — Special shapes; each spawns a super candy if you own the corresponding joker.\n"
		+ "[b]Long match[/b] — A match of 4 or more tiles. Some win conditions and jokers count these.\n\n"
		+ "[b]== Round structure ==[/b]\n"
		+ "[b]Ante[/b] — A group of 3 rounds (2 normal + 1 boss). 8 antes to win.\n"
		+ "[b]Boss round[/b] — Last round of an ante. Has a special modifier (Gold Drain, Blackout, Minefield, etc.).\n"
		+ "[b]Swap[/b] — Trading two adjacent tiles. Costs 1 swap unless the result is matchless (revert, free) or a joker refunds it.\n"
		+ "[b]Banked swap[/b] — A stored swap from effects like Reckless or Free Lookahead. Spent automatically to absorb a matchless swap.\n\n"
		+ "[b]== Economy ==[/b]\n"
		+ "[b]Gold[/b] — Currency. Earn from leftover swaps at round end plus interest.\n"
		+ "[b]Interest[/b] — End-of-round bonus: +1 per 5 gold held, capped (raisable by vouchers).\n"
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

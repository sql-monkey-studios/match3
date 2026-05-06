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


static func shape_color_hex(tile_type: int) -> String:
	match tile_type:
		0: return "#3387e6"  # blue   — circle
		1: return "#f2991a"  # orange — square
		2: return "#e13399"  # magenta — triangle
		3: return "#33e0e0"  # cyan   — diamond
		4: return "#f2e633"  # yellow — cross
		5: return "#e0e0e0"  # grey   — hexagon
	return "#ffffff"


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
		lines.append("[font_size=%d][color=%s]%s[/color][/font_size] ×%.2f" % [
			font_size, shape_color_hex(e.tile_type), shape_symbol(e.tile_type), e.mult,
		])
	return lines

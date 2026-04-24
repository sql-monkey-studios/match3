extends RefCounted
class_name GameUI

# Shared display helpers used by both Main and Shop.
# All functions are static so callers need no instance.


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

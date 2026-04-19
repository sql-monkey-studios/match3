extends RefCounted
class_name Items

# Static catalog of every shop item. Items are plain Dictionaries so new
# ones can be added here without touching the shop, board, or run state
# code. Each dictionary has:
#
#   id          — unique string key, also used in RunData arrays.
#   name        — short display name for shop cards / HUD.
#   description — one-liner shown on shop cards.
#   cost        — gold price.
#   category    — "instant" | "consumable" | "permanent" (see RunData).
#   effect      — string dispatch key for logic (RunData.apply_purchase,
#                 Board cascade/shape hooks).
#   weight      — relative frequency in shop rolls (inversely proportional
#                 to cost; cheaper items appear more often). Shared scale
#                 with Jokers.gd so the two pools can be rolled together.
#   tile_type   — (shape multipliers only) int matching Tile.type / Tile.COLORS.
#
# Everything in scripts/Items.gd is pure data and stateless. If you need
# to add an item, add an entry to _build_catalog and (if the effect is
# new) implement the hook in RunData.apply_purchase or Board scoring.

const WEIGHT_BASE: int = 1000


static func catalog() -> Array:
	# Rebuilt on each call so callers can safely mutate the returned array
	# (e.g. shuffle for the shop). Cheap at current size.
	var list: Array = []
	list.append({
		"id": "extra_turns",
		"name": "Extra Turns",
		"description": "+5 starting moves for the next round only. Does not carry forward.",
		"cost": 70,
		"category": "instant",
		"effect": "extra_turns",
		"weight": _weight(70),
	})
	list.append({
		"id": "cascade_bonus",
		"name": "Cascade Bonus",
		"description": "Each cascade chain adds +0.25× score multiplier per stack (depth 1 = ×1.25, depth 2 = ×1.50, ...). Stacks.",
		"cost": 50,
		"category": "permanent",
		"effect": "cascade_multiplier",
		"weight": _weight(50),
	})
	list.append({
		"id": "score_burst",
		"name": "Score Burst",
		"description": "Use during a round to gain +100 score instantly.",
		"cost": 15,
		"category": "consumable",
		"effect": "score_burst",
		"weight": _weight(15),
	})
	# Shape multipliers — one per tile type. Stacks additively (+0.25× per copy).
	list.append(_shape_mult("mult_circle",   "Circle Boost",   "Circle matches score ×1.25 per copy (stacks: ×1.25, ×1.50, ×1.75, ...).",   0))
	list.append(_shape_mult("mult_square",   "Square Boost",   "Square matches score ×1.25 per copy (stacks: ×1.25, ×1.50, ×1.75, ...).", 1))
	list.append(_shape_mult("mult_triangle", "Triangle Boost", "Triangle matches score ×1.25 per copy (stacks: ×1.25, ×1.50, ×1.75, ...).", 2))
	list.append(_shape_mult("mult_diamond",  "Diamond Boost",  "Diamond matches score ×1.25 per copy (stacks: ×1.25, ×1.50, ×1.75, ...).", 3))
	list.append(_shape_mult("mult_cross",    "Cross Boost",    "Cross matches score ×1.25 per copy (stacks: ×1.25, ×1.50, ×1.75, ...).", 4))
	list.append(_shape_mult("mult_hexagon",  "Hexagon Boost",  "Hexagon matches score ×1.25 per copy (stacks: ×1.25, ×1.50, ×1.75, ...).", 5))
	return list


static func _weight(cost: int) -> int:
	return max(1, WEIGHT_BASE / cost)


static func _shape_mult(id: String, name: String, description: String, tile_type: int) -> Dictionary:
	return {
		"id": id,
		"name": name,
		"description": description,
		"cost": 25,
		"category": "permanent",
		"effect": "shape_multiplier",
		"tile_type": tile_type,
		"weight": _weight(25),
	}


static func by_id(id: String) -> Dictionary:
	for item in catalog():
		if item.id == id:
			return item
	return {}


# Returns n unique items (as full dictionaries) from the catalog, shuffled.
# Retained for callers that want plain item-only rolls (Shop now uses a
# combined pool with Jokers — see Shop.gd).
static func random_selection(n: int) -> Array:
	var all: Array = catalog()
	all.shuffle()
	var out: Array = []
	for i in range(min(n, all.size())):
		out.append(all[i])
	return out


# Shape-multiplier lookup for Board scoring. Given a tile type (int),
# returns the item id that multiplies matches of that type, or "" if none.
static func shape_multiplier_id_for_type(tile_type: int) -> String:
	for item in catalog():
		if item.get("effect", "") == "shape_multiplier" and item.get("tile_type", -1) == tile_type:
			return item.id
	return ""

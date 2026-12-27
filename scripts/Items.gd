extends RefCounted
class_name Items

# Static catalog of every shop item. Items are plain Dictionaries so new
# ones can be added here without touching the shop, board, or run state
# code. Each dictionary has:
#
#   id          — unique string key, also used in RunData arrays.
#   name        — short display name for shop cards / HUD.
#   description — one-liner shown on shop cards.
#   cost        — gold price (independent of rarity).
#   category    — "instant" | "consumable" | "permanent" (see RunData).
#   effect      — string dispatch key for logic (RunData.apply_purchase,
#                 Board cascade/shape hooks).
#   rarity      — "common" | "uncommon" | "rare". Determines shop frequency;
#                 intentionally decoupled from cost.
#   weight      — shop roll frequency derived from rarity. Shared scale with
#                 Jokers.gd: common=100, uncommon=30, rare=10.
#   tile_type   — (shape multipliers only) int matching Tile.type / Tile.COLORS.

const WEIGHT_COMMON:   int = 100
const WEIGHT_UNCOMMON: int = 30
const WEIGHT_RARE:     int = 10

# Memoization. The catalog is immutable static data, so we build it once and
# hand out the SAME array (and dicts) on every call. Hot-path scoring used to
# rebuild this array every call to shape_multiplier_id_for_type — once per
# scored tile per cascade wave.
#
# CONTRACT: callers MUST NOT mutate the returned array or its dicts. If you
# need to mutate (sort, append, set fields), call `.duplicate(true)` first.
static var _cached_catalog: Array = []
static var _cached_by_id: Dictionary = {}


static func catalog() -> Array:
	if _cached_catalog.is_empty():
		_cached_catalog = _build_catalog()
		for item in _cached_catalog:
			_cached_by_id[item.id] = item
	return _cached_catalog


static func _build_catalog() -> Array:
	var list: Array = []
	list.append({
		"id": "extra_turns",
		"name": "Extra Turns",
		"description": "+5 starting swaps for the next round only. Does not carry forward.",
		"cost": 50,
		"category": "instant",
		"effect": "extra_turns",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "cascade_bonus",
		"name": "Cascade Bonus",
		"description": "Each cascade chain adds +0.25× score multiplier per stack (depth 1 = ×1.25, depth 2 = ×1.50, ...). Stacks.",
		"cost": 50,
		"category": "permanent",
		"effect": "cascade_multiplier",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "score_burst",
		"name": "Score Burst",
		"description": "Use during a round to gain +100 score instantly.",
		"cost": 15,
		"category": "consumable",
		"effect": "score_burst",
		"rarity": "common",
		"weight": WEIGHT_COMMON,
	})
	list.append({
		"id": "banked_swap",
		"name": "Banked Swap",
		"description": "Grants 1 banked swap. Spend it during a round to make your next swap cost 0 swaps. Can be purchased multiple times.",
		"cost": 16,
		"category": "instant",
		"effect": "banked_swap",
		"rarity": "common",
		"weight": WEIGHT_COMMON,
	})
	list.append({
		"id": "cherry_pick",
		"name": "Cherry Pick",
		"description": "Arm it, then click any non-super candy to destroy and score it instantly. Costs no swaps. Can be purchased multiple times.",
		"cost": 16,
		"category": "consumable",
		"effect": "cherry_pick",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "super_cherry_pick",
		"name": "Super Cherry Pick",
		"description": "Arm it, then click any candy — including super candies — to destroy it instantly. Clicking a super candy triggers its activation. Costs no swaps.",
		"cost": 38,
		"category": "consumable",
		"effect": "super_cherry_pick",
		"rarity": "rare",
		"weight": WEIGHT_RARE,
	})
	# Global multiplier — boosts all candy types equally (+0.05× per copy).
	list.append({
		"id": "global_boost",
		"name": "Sweet Glaze",
		"description": "All six candy types get +0.05× multiplier per copy. Stacks with type-specific boosts.",
		"cost": 40,
		"category": "permanent",
		"effect": "global_shape_multiplier",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	# Shape multipliers — one per tile type. Stacks additively (+0.25× per copy).
	list.append({
		"id": "barrel_roll",
		"name": "Barrel Roll",
		"description": "Arm it, then click any candy to rotate a 3×3 grid centered on it 90° clockwise. Costs no swaps.",
		"cost": 40,
		"category": "consumable",
		"effect": "barrel_roll",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "tile_freeze",
		"name": "Tile Freeze",
		"description": "Arm it, then click a candy to hold it in place for your next 3 swaps. It still matches. Costs no swaps.",
		"cost": 30,
		"category": "consumable",
		"effect": "tile_freeze",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "chromatic_bomb",
		"name": "Chromatic Bomb",
		"description": "Pick a color. Every tile of that color is destroyed and scored. Costs no swaps.",
		"cost": 60,
		"category": "consumable",
		"effect": "chromatic_bomb",
		"rarity": "rare",
		"weight": WEIGHT_RARE,
	})
	list.append({
		"id": "reshuffle",
		"name": "Re-shuffle",
		"description": "Randomly reassign every candy's color. Bombs, super candies, and cotton candy are untouched. Costs no swaps.",
		"cost": 40,
		"category": "consumable",
		"effect": "reshuffle",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "wildcard_candy",
		"name": "Wildcard Candy",
		"description": "Arm it, then click 3 candies to convert them into wildcards. Wildcards count as any color in matches. Persist until matched. Costs no swaps.",
		"cost": 42,
		"category": "consumable",
		"effect": "wildcard_candy",
		"rarity": "rare",
		"weight": WEIGHT_RARE,
	})
	list.append({
		"id": "joker_polish",
		"name": "Joker Polish",
		"description": "Pick a joker. This round it counts as two copies: double effect, or a bigger area or extra target for area jokers.",
		"cost": 60,
		"category": "consumable",
		"effect": "joker_polish",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append(_shape_mult("mult_circle",   "Circle Boost",   "Circle matches score ×1.25 per copy (stacks: ×1.25, ×1.50, ×1.75, ...).",   0))
	list.append(_shape_mult("mult_square",   "Square Boost",   "Square matches score ×1.25 per copy (stacks: ×1.25, ×1.50, ×1.75, ...).",   1))
	list.append(_shape_mult("mult_triangle", "Triangle Boost", "Triangle matches score ×1.25 per copy (stacks: ×1.25, ×1.50, ×1.75, ...).", 2))
	list.append(_shape_mult("mult_diamond",  "Diamond Boost",  "Diamond matches score ×1.25 per copy (stacks: ×1.25, ×1.50, ×1.75, ...).",  3))
	list.append(_shape_mult("mult_cross",    "Cross Boost",    "Cross matches score ×1.25 per copy (stacks: ×1.25, ×1.50, ×1.75, ...).",    4))
	list.append(_shape_mult("mult_hexagon",  "Hexagon Boost",  "Hexagon matches score ×1.25 per copy (stacks: ×1.25, ×1.50, ×1.75, ...).",  5))
	# Spawn Tilt — biases tile spawn weight toward one color (+5% per copy, stacks).
	list.append(_spawn_tilt("tilt_circle",   "Circle Tilt",   "Circles spawn slightly more often (+5% spawn weight per copy). Stacks.",   0))
	list.append(_spawn_tilt("tilt_square",   "Square Tilt",   "Squares spawn slightly more often (+5% spawn weight per copy). Stacks.",   1))
	list.append(_spawn_tilt("tilt_triangle", "Triangle Tilt", "Triangles spawn slightly more often (+5% spawn weight per copy). Stacks.", 2))
	list.append(_spawn_tilt("tilt_diamond",  "Diamond Tilt",  "Diamonds spawn slightly more often (+5% spawn weight per copy). Stacks.",  3))
	list.append(_spawn_tilt("tilt_cross",    "Cross Tilt",    "Crosses spawn slightly more often (+5% spawn weight per copy). Stacks.",   4))
	list.append(_spawn_tilt("tilt_hexagon",  "Hexagon Tilt",  "Hexagons spawn slightly more often (+5% spawn weight per copy). Stacks.", 5))
	# --- Austin's content pack: items ---
	# Foresight deferred — needs spawn-queue pre-roll + peek overlay UI (#155).
	list.append({
		"id": "detonator",
		"name": "Detonator",
		"description": "Arm it, then click any tile to destroy the 5-tile + shape centered on it. Costs no swaps.",
		"cost": 55,
		"category": "consumable",
		"effect": "detonator",
		"rarity": "rare",
		"weight": WEIGHT_RARE,
	})
	list.append({
		"id": "mystery_box",
		"name": "Mystery Box",
		"description": "Use to receive a random uncommon item — 5% chance for a rare instead.",
		"cost": 40,
		"category": "consumable",
		"effect": "mystery_box",
		"rarity": "rare",
		"weight": WEIGHT_RARE,
	})
	list.append({
		"id": "color_convert",
		"name": "Color Convert",
		"description": "Pick the color to convert TO, then click a tile to convert it. Costs no swaps.",
		"cost": 15,
		"category": "consumable",
		"effect": "color_convert",
		"rarity": "common",
		"weight": WEIGHT_COMMON,
	})
	list.append({
		"id": "loose_pockets",
		"name": "Loose Pockets",
		"description": "+1 starting swap every round. Stacks.",
		"cost": 80,
		"category": "permanent",
		"effect": "loose_pockets",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "easy_money",
		"name": "Easy Money",
		"description": "Each gold-paying joker trigger (Penny, Gold Vein, Jackpot, Gold Cube, Interest Spike) pays +1" + CoinGlyph.CHAR + " extra. Stacks.",
		"cost": 55,
		"category": "permanent",
		"effect": "easy_money",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "buffer",
		"name": "Buffer",
		"description": "Each swap has a 10% chance to cost nothing. Stacks (max 75%).",
		"cost": 70,
		"category": "permanent",
		"effect": "buffer",
		"rarity": "rare",
		"weight": WEIGHT_RARE,
	})
	# --- Tommy's items pack — May 14 2026 ---
	# Score / multiplier
	list.append({
		"id": "sugar_rush",
		"name": "Sugar Rush",
		"description": "Next 3 swaps score ×1.4. Each successful swap consumes one charge.",
		"cost": 22,
		"category": "consumable",
		"effect": "sugar_rush",
		"rarity": "common",
		"weight": WEIGHT_COMMON,
	})
	list.append({
		"id": "first_strike",
		"name": "First Strike",
		"description": "The first match of every round scores ×(1 + 0.75 per copy). 1 copy: ×1.75, 2 copies: ×2.50.",
		"cost": 55,
		"category": "permanent",
		"effect": "first_strike",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "sweet_spot",
		"name": "Sweet Spot",
		"description": "Tiles scored in the inner 4×4 of the board score +25% per copy. Spatial bonus.",
		"cost": 70,
		"category": "permanent",
		"effect": "sweet_spot",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "compound_sweetness",
		"name": "Compound Sweetness",
		"description": "Each successive wave in one cascade gets +5% score multiplier per copy (max +25% per copy at wave 5+). Resets per swap.",
		"cost": 80,
		"category": "permanent",
		"effect": "compound_sweetness",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	# Board manipulation
	list.append({
		"id": "sticky_candy",
		"name": "Sticky Candy",
		"description": "Arm it, then swap two adjacent tiles without needing a match. Costs no swap.",
		"cost": 22,
		"category": "consumable",
		"effect": "sticky_candy",
		"rarity": "common",
		"weight": WEIGHT_COMMON,
	})
	list.append({
		"id": "swap_anywhere",
		"name": "Swap Anywhere",
		"description": "Arm it, pick any two tiles on the board and swap them. The swap still needs a match to count.",
		"cost": 45,
		"category": "consumable",
		"effect": "swap_anywhere",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "sugar_crusher",
		"name": "Sugar Crusher",
		"description": "Arm it, click any tile: destroy the entire row (left half) or column (right half). Tiles score normally; supers don't activate.",
		"cost": 28,
		"category": "consumable",
		"effect": "sugar_crusher",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	# Super Converter (#152). Name and price are placeholders. needs_super_joker: only on
	# offer, and only usable, with a joker that makes super candies (RunData.can_use_item).
	list.append({
		"id": "super_converter",
		"name": "Super Converter",
		"description": "Arm it, then click a plain candy: it becomes a super candy with the power of your rightmost joker that makes super candies. Costs no swap.",
		"cost": 75,
		"category": "consumable",
		"effect": "super_converter",
		"rarity": "rare",
		"weight": WEIGHT_RARE,
		"needs_super_joker": true,
	})
	# Seed Packets (#112): click-armed, plant a seed of the packet's rarity.
	for sp in [["common", 12, WEIGHT_COMMON], ["uncommon", 30, WEIGHT_UNCOMMON], ["rare", 65, WEIGHT_RARE]]:
		list.append({
			"id": "seed_packet_" + sp[0],
			"name": "Seed Packet (%s)" % sp[0],
			"description": "Arm it, then click an empty cell (no seed, no jelly) to plant a %s seed there. It hatches after enough nearby matches." % sp[0],
			"cost": sp[1],
			"category": "consumable",
			"effect": "seed_packet",
			"rarity": sp[0],
			"weight": sp[2],
		})
	# Economy
	list.append({
		"id": "cash_cascade",
		"name": "Cash Cascade",
		"description": "End of round: +1" + CoinGlyph.CHAR + " per copy for each cascade depth ≥2 reached during the round.",
		"cost": 75,
		"category": "permanent",
		"effect": "cash_cascade",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	# Joker meta
	list.append({
		"id": "joker_wax",
		"name": "Joker Wax",
		"description": "Pick a joker. Its on-match effect doubles for the NEXT match only, then clears.",
		"cost": 25,
		"category": "consumable",
		"effect": "joker_wax",
		"rarity": "common",
		"weight": WEIGHT_COMMON,
	})
	list.append({
		"id": "apprentice",
		"name": "Apprentice",
		"description": "Once per round, your first on-match joker fires an extra time on the first match (per copy).",
		"cost": 90,
		"category": "permanent",
		"effect": "apprentice",
		"rarity": "rare",
		"weight": WEIGHT_RARE,
	})
	# Risk / cursed (downside items)
	list.append({
		"id": "spice_up",
		"name": "Spice Up",
		"description": "All matches score +25%, but −1 max swap per round. Stacks.",
		"cost": 40,
		"category": "permanent",
		"effect": "spice_up",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "greed_token",
		"name": "Greed Token",
		"description": "Gold from all sources ×1.25, but −2 starting swaps per round. Cursed.",  # @balance: $15, +25% gold, −2 swaps
		"cost": 15,
		"category": "permanent",
		"effect": "greed_token",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	list.append({
		"id": "gravity_wedge",
		"name": "Gravity Wedge",
		"description": "The next cascade resolves with gravity flipped (tiles fall sideways). One-shot.",
		"cost": 25,
		"category": "consumable",
		"effect": "gravity_wedge",
		"rarity": "common",
		"weight": WEIGHT_COMMON,
	})
	# Rare / dramatic
	list.append({
		"id": "echo",
		"name": "Echo",
		"description": "The first super candy activation each round triggers twice in a row. Rare and powerful.",
		"cost": 140,
		"category": "permanent",
		"effect": "echo",
		"rarity": "rare",
		"weight": WEIGHT_RARE,
	})
	# Geode (#120): a broken stone may leave a glass candy or a seed, common unless
	# Rich Soil makes it rarer (Board._geode_drop). Name, cost and odds are
	# placeholders; the odds live in RunData.GEODE_*.
	list.append({
		"id": "geode",
		"name": "Geode",
		"description": "A broken stone may leave a glass candy or a common seed (rarer with Rich Soil) in its cell: 30% per copy, up to 90%. Stones come from Stonemason or the Boulder upgrade.",
		"cost": 45,
		"category": "permanent",
		"effect": "geode",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	# Shard Seeker (#125): glass shards prefer neighbouring glass, and each copy adds
	# one shard to every shatter (Glass.resolve extra_shards / prefer_glass, fed from
	# Board._shatter_glass). Name, cost and rarity are placeholders.
	list.append({
		"id": "shard_seeker",
		"name": "Shard Seeker",
		"description": "Glass shards prefer neighbouring glass, so chains grow. Each copy adds one more shard to every shatter. Glass comes from Crystallize, Glassblower and Geode.",
		"cost": 45,
		"category": "permanent",
		"effect": "shard_seeker",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	# Gold Seam (#119): each broken stone pays 2 gold with a 1 in 4 chance, once per
	# copy (Board._stone_gold). Name, cost and odds are placeholders; the numbers live
	# in RunData.GOLD_SEAM_*.
	list.append({
		"id": "gold_seam",
		"name": "Gold Seam",
		"description": "Each broken stone has a 1 in 4 chance to pay 2" + CoinGlyph.CHAR + ", rolled once per copy. Stones come from Stonemason or the Boulder upgrade.",
		"cost": 45,
		"category": "permanent",
		"effect": "gold_seam",
		"rarity": "uncommon",
		"weight": WEIGHT_UNCOMMON,
	})
	return list


static func _shape_mult(id: String, name: String, description: String, tile_type: int) -> Dictionary:
	return {
		"id": id,
		"name": name,
		"description": description,
		"cost": 25,
		"category": "permanent",
		"effect": "shape_multiplier",
		"tile_type": tile_type,
		"rarity": "common",
		"weight": WEIGHT_COMMON,
	}


static func _spawn_tilt(id: String, name: String, description: String, tile_type: int) -> Dictionary:
	return {
		"id": id,
		"name": name,
		"description": description,
		"cost": 15,
		"category": "permanent",
		"effect": "spawn_tilt",
		"tile_type": tile_type,
		"rarity": "common",
		"weight": WEIGHT_COMMON,
	}


static func get_random_common() -> Dictionary:
	var commons: Array = []
	for item in catalog():
		if item.get("rarity", "") == "common":
			commons.append(item)
	if commons.is_empty():
		return {}
	commons.shuffle()
	return commons[0]


static func by_id(id: String) -> Dictionary:
	# Ensures cache is built; the assignment below reads from _cached_by_id.
	catalog()
	return _cached_by_id.get(id, {})


# Fresh array (so shuffling won't reorder the cached catalog) but the dicts
# inside are shared cache references — read-only.
static func random_selection(n: int) -> Array:
	var all: Array = catalog().duplicate()
	all.shuffle()
	var out: Array = []
	for i in range(min(n, all.size())):
		out.append(all[i])
	return out


# Shape-multiplier lookup for Board scoring. Given a tile type (int),
# returns the item id that multiplies matches of that type, or "" if none.
# Hot path — called once per scored tile per cascade wave.
static func shape_multiplier_id_for_type(tile_type: int) -> String:
	for item in catalog():
		if item.get("effect", "") == "shape_multiplier" and item.get("tile_type", -1) == tile_type:
			return item.id
	return ""

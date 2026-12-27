extends RefCounted
class_name Jokers

# Static catalog of every joker in the game. Jokers are purchased from the
# shop (mixed in with regular items) and occupy slots in RunData.joker_slots.
#
# Each joker dict has:
#   id          — unique string key (also used as the effect dispatch key).
#   name        — display name.
#   description — one-liner for tooltips / shop cards.
#   cost        — gold price (independent of rarity).
#   sell_price  — gold refunded when sold (50% rounded down).
#   category    — "on_match" | "shape_4" | "shape_5" | "shape_intersection"
#                 | "shape_square" | "passive"
#   effect      — string dispatch key for Board/RunData hooks. Matches id.
#   rarity      — "common" | "uncommon" | "rare" | "legendary"
#   weight      — shop roll frequency, derived from rarity (NOT cost).
#                 common=100, uncommon=30, rare=10, legendary=3.
#   is_joker    — always true; lets Shop/UI code distinguish jokers from items.
#
# Rarity and cost are intentionally decoupled: a cheap joker can be rare, an
# expensive joker can be common. Rarity = how often it appears; cost = price.

const WEIGHT_COMMON:   int = 100
const WEIGHT_UNCOMMON: int = 30
const WEIGHT_RARE:     int = 10
const WEIGHT_LEGENDARY: int = 3   # placeholder (#149)

# Memoization. The catalog is immutable static data; we build it once and
# return the same array (and dicts) on every call. Hot-path joker dispatch
# (Board cascade scoring, get_jokers_for_category)
# used to rebuild this 30-dict array on every by_id() call.
#
# CONTRACT: callers MUST NOT mutate the returned array or its dicts. If you
# need to mutate (sort, append, set fields), call `.duplicate(true)` first.
# What Joker Polish does for jokers whose effect is a footprint or a counter (#82).
# Shown in the Polished hint and the Polish picker; optional catalog key "polish_text".
const POLISH_TEXT: Dictionary = {
	"row_clearer": "Polished: also clears the adjacent row.",
	"column_clearer": "Polished: also clears the adjacent column.",
	"full_cross": "Polished: also clears the adjacent row and column.",
	"area_bomb": "Polished: the blast also reaches the 4 cells two steps away.",
	"demolisher": "Polished: blast radius grows to 7x7 with the corners trimmed (37 cells).",
	"color_sweep": "Polished: sweeps a 7x7 area instead of 5x5.",
	"color_bomb": "Polished: also destroys every tile of one random other color.",
	"void": "Polished: removes the 2 least common colors.",
	"gravity_flip": "Polished: the spin also starts on your next swap.",
	"early_four": "Polished: puts one more on the board right away.",
	"early_square": "Polished: puts one more on the board right away.",
	"early_cross": "Polished: puts one more on the board right away.",
	"early_five": "Polished: puts one more on the board right away.",
}
static var _cached_catalog: Array = []


# Names of the jokers Joker Polish can't double and Mirror can't copy, from
# RunData.POLISH_EXCLUDED (Mirror itself left out), in catalog order.
# skip_passives: for Relay, whose note already rules every passive out.
static func uncopyable_names(skip_passives: bool = false) -> String:
	var names: Array = []
	for j in catalog():
		if j.id != "mirror" and RunData.POLISH_EXCLUDED.has(j.id) and not (skip_passives and j.category == "passive"):
			names.append(str(j.name))
	return ", ".join(names)


# Plain one-line note for a joker or item id, or "" if none applies. No
# newlines or BBCode, so it is safe inside a [hint=] attribute too; callers
# add their own separator. Mirror and Joker Polish list what they can't copy;
# each excluded joker says it can't be polished or mirrored.
static func copy_note(id: String) -> String:
	match id:
		"mirror":
			return "Can't copy: %s." % uncopyable_names()
		"joker_polish":
			return "Can't polish: %s, Mirror." % uncopyable_names()
		"relay":
			return "Can't fire passive jokers or: %s. Joker Polish and Mirror don't work on Relay." % uncopyable_names(true)
	if RunData.POLISH_EXCLUDED.has(id):
		return "Joker Polish can't double this joker, and Mirror can't copy it."
	return ""


# A description with its copy note appended on a new paragraph (for tooltips
# and shop cards that allow newlines).
static func with_copy_note(id: String, description: String) -> String:
	var note: String = copy_note(id)
	return description if note.is_empty() else "%s\n\n%s" % [description, note]
static var _cached_by_id: Dictionary = {}


static func catalog() -> Array:
	if _cached_catalog.is_empty():
		_cached_catalog = _build_catalog()
		for j in _cached_catalog:
			if POLISH_TEXT.has(j.id):
				j["polish_text"] = POLISH_TEXT[j.id]
		for j in _cached_catalog:
			_cached_by_id[j.id] = j
	return _cached_catalog


static func _build_catalog() -> Array:
	var list: Array = []

	# --- On every match -----------------------------------------------------
	list.append(_make("penny",          "Penny",            "Every match earns +1" + CoinGlyph.CHAR + ".",
			20,  "on_match", "common"))
	list.append(_make("lucky_refund",   "Lucky Refund",     "10% chance to refund the swap spent on each match.",
			28,  "on_match", "common"))
	list.append(_make("streak",         "Streak",           "Each consecutive match without a failed swap adds +2 base points per copy, capped at 2x the current ante (+2 at ante 1, +4 at ante 2, ...). Resets on a failed swap.",
			28,  "on_match", "uncommon"))
	list.append(_make("oversize",       "Oversize",         "Each matched tile beyond the base 3 adds +15 base points.",
			38,  "on_match", "common"))
	list.append(_make("trickle",        "Trickle",          "Every 10 matches restores +1 swap.",
			38,  "on_match", "uncommon"))
	list.append(_make("magnet",         "Magnet",           "When your swap makes a match, one candy of another color turns into the board's most common color. Each copy does this; cascades do not set it off.",
			55,  "on_match", "uncommon"))
	list.append(_make("high_roller",    "High Roller",      "20% chance to refund the swap spent on each match.",
			70,  "on_match", "uncommon"))
	list.append(_make("lone_wolf",      "Lone Wolf",        "Once per wave, adds +0.5x to the wave multiplier, minus 0.1x for each other joker you own (min 0). Solo: +0.5x. At full 5-joker capacity: +0.1x. Shares one capped bonus pool with Dual Match, Score Nuke, Color Hoarder and Glassblower (max +3.0x total).",
			45,  "on_match", "uncommon"))

	list.append(_make("portfolio",      "Portfolio",        "Every match earns base points equal to 1/10th of the total sell value of your other owned jokers.",
			75,  "on_match", "rare"))
	list.append(_make("grizzled",       "Grizzled",         "After every match, multiplies the cascade multiplier by (1.0 + sqrt(round) / 8), rounded to the nearest 0.1. Capped at x2.0.",
			120, "on_match", "rare"))
	list.append(_make("dual_match",     "Dual Match",       "When a single swap creates 2 or more separate match groups simultaneously (not via cascade), adds +1.5x to the wave multiplier and refunds 1 swap. Shares one capped bonus pool with Lone Wolf, Score Nuke, Color Hoarder and Glassblower (max +3.0x total).",
			120, "on_match", "rare"))

	# --- 4-in-a-row (super candy effects) ----------------------------------
	list.append(_make("scatter",        "Scatter",          "When the super candy activates, destroys 3 additional random tiles (scored like matches).",
			50,  "shape_4", "common"))
	list.append(_make("row_clearer",    "Row Clearer",      "When the super candy activates, destroys every tile in its row.",
			55,  "shape_4", "common"))
	list.append(_make("column_clearer", "Column Clearer",   "When the super candy activates, destroys every tile in its column.",
			55,  "shape_4", "common"))
	list.append(_make("score_spike",    "Score Spike",      "When the super candy activates, adds +75 base points before multipliers.",
			45,  "shape_4", "common"))
	list.append(_make("move_refund_j",  "Swap Refund",      "When the super candy activates, restores 1 swap.",
			70,  "shape_4", "uncommon"))
	list.append(_make("gold_vein",      "Gold Vein",        "When the super candy activates, grants +50" + CoinGlyph.CHAR + ".",
			95,  "shape_4", "uncommon"))

	# --- Intersection (T/L/+) super candy effects --------------------------
	list.append(_make("transmute",      "Transmute",        "When the super candy activates, converts all tiles of one random color into another, AND refunds 1 swap.",
			100, "shape_intersection", "uncommon"))
	list.append(_make("area_bomb",      "Area Bomb",        "When the super candy activates, destroys all tiles in a 3×3 area centered on it.",
			100, "shape_intersection", "uncommon"))
	list.append(_make("gravity_flip",   "Gravity Flip",     "When the super candy activates, gravity rotates 90° after every wave for the rest of the cascade (down, right, up, left, ...).",
			130, "shape_intersection", "rare"))
	list.append(_make("color_sweep",    "Color Sweep",      "When the super candy activates, destroys all same-color tiles within a 5×5 area.",
			110, "shape_intersection", "uncommon"))
	list.append(_make("gilded",         "Gilded",           "When the super candy activates, adds 0.25× current gold as base points before multipliers.",
			110, "shape_intersection", "uncommon"))
	list.append(_make("free_lookahead", "Free Lookahead",   "Each super candy activated in a single swap (including chains) banks 2 free swaps. Banked swaps carry over and are spent one at a time via the HUD button.",
			135, "shape_intersection", "rare"))
	list.append(_make("mult_surge",     "Multiplier Surge", "The cascade containing the activation is scored as one depth deeper than it actually is. Needs Cascade Bonus or Cascade Boost to do anything.",
			120, "shape_intersection", "rare"))

	list.append(_make("barnstormer",    "Barnstormer",      "When the super candy activates, adds 1 Barrel Roll to your inventory.",
			120, "shape_intersection", "rare"))

	# --- 5-in-a-row super candy effects ------------------------------------
	list.append(_make("move_surge",     "Swap Surge",       "When the super candy activates, restores 3 swaps.",
			100, "shape_5", "uncommon"))
	list.append(_make("jackpot",        "Jackpot",          "When the super candy activates, grants +20" + CoinGlyph.CHAR + " per on-board tile matching the super candy's color.",
			110, "shape_5", "uncommon"))
	list.append(_make("full_cross",     "Full Cross",       "When the super candy activates, clears the entire row AND column of the super candy.",
			115, "shape_5", "uncommon"))
	list.append(_make("score_nuke",     "Score Nuke",       "When the super candy activates, adds +1.0x to the wave multiplier (the wave scores double). Shares one capped bonus pool with Dual Match, Lone Wolf, Color Hoarder and Glassblower (max +3.0x total).",
			115, "shape_5", "uncommon"))
	list.append(_make("demolisher",     "Demolisher",       "When the super candy activates, destroys all tiles in a 5×5 area centered on it.",
			125, "shape_5", "rare"))
	list.append(_make("color_bomb",     "Color Bomb",       "When the super candy activates, destroys every tile on the board matching its color.",
			135, "shape_5", "rare"))
	list.append(_make("mult_lock",      "Multiplier Lock",  "When the super candy activates, locks a cascade multiplier floor for the rest of the round: at least x1.5 (+0.25 per cascade depth). Deeper cascades can still score higher.",
			135, "shape_5", "rare"))

	list.append(_make("pinata",         "Pinata",           "When the super candy activates, adds 1 random common item to your inventory.",
			130, "shape_5", "rare"))

	# --- Square (2×2) super candy effects ----------------------------------
	list.append(_make("void",           "Void",             "When the super candy activates, removes all tiles of the least common color currently on the board.",
			100, "shape_square", "uncommon"))
	list.append(_make("freeze_frame",   "Freeze Frame",     "After the super candy activates, gravity pauses for the rest of the current cascade (tiles stop falling and refilling until it ends, then everything falls and refills).",
			80, "shape_square", "uncommon"))
	list.append(_make("gold_cube",      "Gold Cube",        "When the super candy activates, grants gold equal to round number × 10.",
			110, "shape_square", "uncommon"))
	list.append(_make("score_mirror",   "Score Mirror",     "When the super candy activates, multiplies the base points of the current wave by ×1.25 (stacks within a wave, resets each wave).",
			115, "shape_square", "uncommon"))
	list.append(_make("interest_spike", "Interest Spike",   "When the super candy activates, pays this round's interest immediately. Interest also pays normally at round end.",
			120, "shape_square", "rare"))
	list.append(_make("combo_seed",     "Combo Seed",       "When the super candy activates, counts as 3 cascade depths, spiking the cascade multiplier before the rest of the chain resolves. Needs Cascade Bonus or Cascade Boost to do anything.",
			135, "shape_square", "rare"))

	# --- Passive (non-powerup) ---------------------------------------------
	list.append(_make("shiny_candy",    "Shiny Candy",      "~12% of newly spawned tiles are shiny. Matching a shiny tile earns +5" + CoinGlyph.CHAR + ".",
			50,  "passive", "common"))
	list.append(_make("gardener",       "Gardener",
			"About 1 in 10 newly refilled candies plants a common seed in its cell (rarer with Rich Soil). At most 3 seeds on the board at once (more with Bigger Garden).",
			90,  "passive", "uncommon"))
	list.append(_make("reckless",       "Reckless",         "Matchless swaps succeed without reverting instead of being cancelled, but cost 1 extra swap (2 total). A banked swap absorbs the full cost.",
			100, "passive", "uncommon"))

	list.append(_make("patience_is_key", "Patience is Key",
			"Each unactivated super candy on the board adds +0.25× to the cascade multiplier AND pays +1" + CoinGlyph.CHAR + " per scored wave (per copy).",
			100, "passive", "rare"))

	list.append(_make("last_stand",      "Last Stand",
			"While 5 or fewer swaps remain, the cascade multiplier gains +0.10× for each swap below 5 (max +0.50× at 0 swaps).",
			110, "passive", "uncommon"))

	list.append(_make("diagonal_hop",    "Diagonal Hop",
			"You may swap diagonally adjacent tiles. The diagonal swap must result in a match, unless you own Reckless, or Spark Touch and swap a super.",
			140, "passive", "rare"))
	list.append(_make("long_reach",      "Long Reach",
			"You may swap two tiles that are exactly 2 spaces apart in a straight line (horizontal or vertical). Must result in a match, unless you also own Reckless. Combos with Diagonal Hop to also unlock 2-space diagonal swaps.",
			140, "passive", "rare"))

	# --- Investment ---------------------------------------------------------
	# Sell price is the live `stonks_value` floored at `RunData.STONKS_SELL_FLOOR`
	# (= 5). The catalog `sell_price` field below is informational only — the
	# real sell math lives in `RunData.get_joker_sell_price`.
	var stonks: Dictionary = _make("stonks", "Stonks",
			"Gains +1" + CoinGlyph.CHAR + " sell value after every match group. Carries over between rounds. Starts at 5" + CoinGlyph.CHAR + " sell value.",
			50, "on_match", "common")
	stonks.sell_price = 5
	list.append(stonks)

	# --- Austin's content pack: jokers ---
	list.append(_make("risk_taker",     "Risk Taker",
			"While you have 3 or fewer swaps remaining, every match earns +50% base points.",
			80, "on_match", "uncommon"))
	list.append(_make("color_hoarder",  "Color Hoarder",
			"After you've matched a color 5+ times this round, every match of that color from the 5th on (the 5th included) adds +0.35x to that wave multiplier (shared capped pool with Glassblower and the other mult jokers, max +3.0x total).",
			35,  "on_match", "common"))
	list.append(_make("sniper",         "Sniper",
			"When the super candy activates, also detonates the nearest unactivated super candy on the board.",
			60,  "shape_4", "common"))
	list.append(_make("magpie",         "Magpie",
			"When the super candy activates, +2" + CoinGlyph.CHAR + " for every tile on the board that matches the super's color.",
			90,  "shape_4", "uncommon"))
	list.append(_make("connoisseur",     "Connoisseur",
			"Each unique candy color matched this round adds +0.05× to the cascade multiplier, max +0.30× per copy.",
			90,  "passive", "uncommon"))
	# Geography (#130): where on the board a match lands.
	list.append(_make("edge_case",       "Edge Case",        "Each matched candy on the outer edge of the board adds +10 base points, and each corner candy +30 instead.",
			40,  "on_match", "common"))
	list.append(_make("corner_pocket",   "Corner Pocket",    "When your swap's own match includes a corner candy, restores 1 swap. Once per swap; cascades into a corner do not count.",
			65,  "on_match", "uncommon"))
	# Row and column jokers (#131). The lines follow gravity (the edge candies fall toward).
	list.append(_make("ground_floor",    "Ground Floor",     "Each matched candy on the bottom line adds +15 base points. The bottom is the edge candies fall toward.",
			40,  "on_match", "common"))
	list.append(_make("plumb_line",      "Plumb Line",       "Match 3+ candies up and down in one of the highlighted middle columns with your swap: get the swap back.",
			65,  "on_match", "uncommon"))
	# Hot Cells (#132): cells that glow for a while; matching on one pays.
	list.append(_make("hot_cells",       "Hot Cells",        "Every 3 swaps, 2 cells start to glow (up to 4 at once). Each candy you match on a glowing cell gives +75 base points and uses up the glow. Hot Cells upgrades appear in the shop while you own it.",
			40,  "on_match", "common"))
	# Neighbour jokers (#138). Mirror counts as one more copy of the joker in the
	# slot to its right (RunData.active_jokers); drag slots to aim it (#139).
	list.append(_make("mirror",          "Mirror",
			"Counts as one more copy of the joker to its right, color too. Drag your jokers to aim it.",
			120, "passive", "rare"))
	# Relay fires its right neighbour once per wave when its left neighbour
	# fires (Board._dispatch_relays, RunData.relay_pair).
	list.append(_make("relay",           "Relay",
			"Once per wave, when the joker to its left fires, the one to its right fires too, even between super and on-match jokers. Drag your jokers to wire it up.",
			110, "passive", "rare"))

	# Jelly Farmer (#127): lays jelly under matches, pays for every layer peeled.
	list.append(_make("jelly_farmer",    "Jelly Farmer",
			"Each match has a 25% chance to lay 1 jelly layer under every candy in it (max 3 per cell), after that match peels. Every jelly layer a match peels adds +25 base points; layers the Jelly boss put down add +10. Each extra copy rolls again and pays more.",
			65,  "on_match", "uncommon"))

	# Charger (#186): refilled candies may arrive charged (Board._roll_charge).
	list.append(_make("charger",         "Charger",
			"Each new candy that falls onto the board has an 8% chance to be charged. A charged candy fires chain lightning when it pops.",
			65,  "passive", "uncommon"))

	# Orchard Keeper (#114): remembers every seed hatched; pays gold at round win.
	list.append(_make("orchard_keeper",  "Orchard Keeper",
			"Every seed that hatches while you own it is remembered for the rest of the run. At the end of each round you earn 3" + CoinGlyph.CHAR + " for every seed hatched, times the copies you own.",
			70,  "passive", "uncommon"))

	# Stonemason (#117): refilled candies may arrive as stones (Board._stonemason_roll).
	list.append(_make("stonemason",      "Stonemason",
			"Each new candy that falls onto the board has a 10% chance per copy to arrive as a stone, up to 4 stones on the board (Rockslide raises this). Most stones take 1 hit to break, some take 2 or 3.",
			60,  "passive", "uncommon"))

	# Glassblower (#123): refilled candies may arrive wrapped in glass (Board._glassblower_roll).
	list.append(_make("glassblower",     "Glassblower",
			"Each new candy that falls onto the board has about a 1 in 12 chance per copy to arrive wrapped in glass. Glass scores double (more with Fine Crystal) and shatters when it pops. Every glass shell that shatters while you own it adds +0.05 mult for the rest of the run, per copy, up to the shared joker mult cap.",
			65,  "passive", "uncommon"))

	# Paint (#136): repaints candies to its printed color (#135) after each match swap (Board._paint_repaint).
	list.append(_make("paint",           "Paint",
			"After every swap that makes a match, each copy repaints 2 random plain candies to its printed color. A repaint can complete a match, and it scores like any other. Never touches super, wild, bomb, cotton candy, stone or glass candies; a copy printed in the Blackout color does nothing.",
			65,  "passive", "uncommon"))

	# Quarry (#118): every stone broken adds to every scored tile for the rest of the run
	# (Board._quarry_count, BoardScorer.tile_base_points). Name, cost and rarity are placeholders.
	list.append(_make("quarry",          "Quarry",
			"Each stone that breaks while you own this adds +1 point to the base value of every candy you score, per copy, with no cap. The bonus applies only while you own it; the count is kept for the run. Stones come from Stonemason or the Boulder upgrade.",
			65,  "passive", "uncommon"))

	# Spark Touch (#149): a matchless swap with a super fires it (Board._spark_touch_cells).
	# Cost and rarity are placeholders.
	list.append(_make("spark_touch",     "Spark Touch",
			"Swap a super candy with a neighbour, no match needed, and it fires from where it sat. Costs 1 swap; two supers both fire. Reckless and on-match jokers sit out the activation. Works with Echo and Sniper; Diagonal Hop adds diagonals.",
			200, "passive", "legendary"))

	# Devotion (#137): a color payoff for its printed color (BoardScorer.devotion_mult).
	# Name, cost and rarity are placeholders; the numbers are the site decision.
	list.append(_make("devotion",        "Devotion",
			"Matched candies of its printed color score x1.25, matched candies of every other color x0.9. Each copy applies separately. Pairs with a Paint of the same color.",
			65,  "passive", "uncommon"))

	# Worn Path (#355): cells gain points as candies score on them, for the round
	# (Board._score_worn_cell). Name, cost and rarity are placeholders.
	list.append(_make("worn_path",       "Worn Path",
			"Every candy you score makes its cell worth +1 point more for the rest of the round, up to +5 per cell. Each copy adds the cell's bonus again. The number on a cell is its bonus now.",
			60,  "passive", "uncommon"))

	# Early jokers (#157): a super candy on the board at round start, one joker per
	# match shape (Board.STARTING_SUPERS). Names, costs and rarities are placeholders.
	list.append(_make("early_four", "Early Four",
			"Puts a 4-in-a-row super candy on the board at the start of each round, one per copy. It fires your 4-in-a-row jokers; without any, it just matches any color.",
			60, "passive", "uncommon"))
	list.append(_make("early_square", "Early Square",
			"Puts a 2x2 square super candy on the board at the start of each round, one per copy. It fires your 2x2 square jokers; without any, it just matches any color.",
			70, "passive", "uncommon"))
	list.append(_make("early_cross", "Early Cross",
			"Puts an intersection super candy on the board at the start of each round, one per copy. It fires your intersection jokers; without any, it just matches any color.",
			80, "passive", "uncommon"))
	list.append(_make("early_five", "Early Five",
			"Puts a 5-in-a-row super candy on the board at the start of each round, one per copy. It fires your 5-in-a-row jokers; without any, it just matches any color.",
			90, "passive", "rare"))

	# Deep Pockets (#148): base points that scale with current gold (BoardScorer.deep_pockets_chips).
	list.append(_make("deep_pockets",   "Deep Pockets",     "Every match earns base points equal to 1.5× the square root of your current gold (rounded down). 100" + CoinGlyph.CHAR + ": +15, 400" + CoinGlyph.CHAR + ": +30. Penny pays first, so its coin already counts.",
			100, "on_match", "rare"))

	return list


static func _make(id: String, name: String, description: String, cost: int, category: String, rarity: String) -> Dictionary:
	return {
		"id": id,
		"name": name,
		"description": description,
		"cost": cost,
		"sell_price": cost / 2,
		"category": category,
		"effect": id,
		"rarity": rarity,
		"weight": _rarity_weight(rarity),
		"is_joker": true,
	}


static func _rarity_weight(rarity: String) -> int:
	match rarity:
		"uncommon": return WEIGHT_UNCOMMON
		"rare":     return WEIGHT_RARE
		"legendary": return WEIGHT_LEGENDARY
	return WEIGHT_COMMON


static func by_id(id: String) -> Dictionary:
	# Ensures cache is built; the lookup below reads from _cached_by_id.
	catalog()
	return _cached_by_id.get(id, {})


# Returns all jokers in a given category. The returned Array is fresh, but
# the dicts inside are shared cache references — read-only.
static func all_in_category(category: String) -> Array:
	var out: Array = []
	for j in catalog():
		if j.get("category", "") == category:
			out.append(j)
	return out


# Categories that represent match-shape powerups (spawn super candies).
static func is_shape_category(category: String) -> bool:
	return category == "shape_4" \
			or category == "shape_5" \
			or category == "shape_intersection" \
			or category == "shape_square"


# Short display tag for shop/HUD badge.
static func category_tag(category: String) -> String:
	match category:
		"on_match":           return "On every match"
		"shape_4":            return "4-in-a-row"
		"shape_5":            return "5-in-a-row"
		"shape_intersection": return "Intersection"
		"shape_square":       return "Square (2×2)"
		"passive":            return "Passive"
	return category


# Pick a font size for the joker slot NameLabel that lets the longest single
# word in the name fit on one line at the slot's ~56px label width. Multi-word
# names already wrap cleanly via autowrap WORD; the only thing that overflows
# is a single long word like "Barnstormer".
static func slot_font_size_for(name: String) -> int:
	var longest: int = 0
	for word in name.split(" ", false):
		longest = max(longest, word.length())
	if longest <= 9:
		return 10
	if longest <= 11:
		return 9
	return 8


# Display label for rarity tier.
static func rarity_label(rarity: String) -> String:
	match rarity:
		"uncommon": return "Uncommon"
		"rare":     return "Rare"
		"legendary": return "Legendary"
	return "Common"


# Background tint for a joker's slot HUD panel — pastel-coded by category so
# the player can scan their loadout at a glance.
static func slot_tint(category: String) -> Color:
	match category:
		"on_match":           return Color(0.85, 0.95, 0.75, 1)
		"shape_4":            return Color(0.80, 0.90, 1.00, 1)
		"shape_5":            return Color(0.95, 0.80, 1.00, 1)
		"shape_intersection": return Color(0.95, 0.90, 0.70, 1)
		"shape_square":       return Color(0.95, 0.75, 0.75, 1)
		"passive":            return Color(0.80, 0.95, 0.95, 1)
	return Color(1, 1, 1, 1)

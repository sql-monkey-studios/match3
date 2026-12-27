extends RefCounted
class_name SeedData

# Seed tiles (#111): a cell layer like jelly. A seed stays in its cell (candies
# fall through and sit on top of it); each wave that clears the candy on the
# seed's cell or on an orthogonal neighbour waters it once. When the timer runs
# out it hatches a reward rolled from its rarity's pool. Round-scoped.
#
# Pure data + rules here; Board owns the grid, the explosion and the super.
# A seed is a Dictionary {"rarity": String, "timer": int}; Board keeps them in
# `seeds: Dictionary` keyed by Vector2i cell.

const COMMON: String = "common"
const UNCOMMON: String = "uncommon"
const RARE: String = "rare"

# Waterings to hatch, before Rainfall (timer_for). Starting tuning (ticket #111): rarer seeds take longer.
const TIMERS: Dictionary = {COMMON: 6, UNCOMMON: 10, RARE: 15}

# Hatch pools: [kind, weight]. Kinds: gold, explosion_small, explosion_big,
# consumable, super, item, joker.
const POOLS: Dictionary = {
	COMMON: [["gold", 60], ["explosion_small", 40]],
	UNCOMMON: [["consumable", 40], ["super", 30], ["explosion_big", 30]],
	RARE: [["super", 48], ["item", 47], ["joker", 5]],   # @balance: jokers stay a rare find (#483)
}

const GOLD_BY_RARITY: Dictionary = {COMMON: 5, UNCOMMON: 10, RARE: 20}
# Explosion half-extent: small clears a 3x3, big a 5x5 around the seed.
const EXPLOSION_RADIUS_SMALL: int = 1
const EXPLOSION_RADIUS_BIG: int = 2

# Growth icons (#391): stages 0..3 show on the board, the bloom in the reward popup.
const BLOOM_STAGE: int = 4

const ORTHO: Array[Vector2i] = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]


static func make_seed(rarity: String) -> Dictionary:
	return {"rarity": rarity, "timer": timer_for(rarity)}


static func timer_for(rarity: String) -> int:
	return Upgrades.seed_timer(int(TIMERS.get(rarity, TIMERS[COMMON])), RunData.upgrade_count(Upgrades.UPGRADE_RAINFALL))


# Which growth icon a seed shows (#391): 0 seed, 1 shoot, 2 sprout, 3 bud.
static func growth_stage(rarity: String, timer: int) -> int:
	var total: int = timer_for(rarity)
	return clampi(BLOOM_STAGE * (total - timer) / total, 0, BLOOM_STAGE - 1)


# How much of its waterings a seed has had, 0 to 1. The frame shows it (#483): with only
# four icons, many waterings changed nothing on screen and looked as if they did not count.
static func growth_share(rarity: String, timer: int) -> float:
	var total: int = timer_for(rarity)
	return clampf(float(total - timer) / total, 0.0, 1.0)


# What a finished hatch gave, for the player (#391). ASCII, the coin and catalog names only.
static func hatch_text(result: Dictionary) -> String:
	var id: String = str(result.get("id", ""))
	match str(result.get("kind", "")):
		"gold":
			var paid: String = "+" + CoinGlyph.amount(int(result.get("gold", 0)))
			return paid + " instead of a joker" if result.get("from_joker", false) else paid
		"consumable":
			return "+1 %s" % Items.by_id(id).get("name", "consumable")
		"item":
			return "New item: %s" % Items.by_id(id).get("name", "?")
		"joker":
			return "New joker: %s" % Jokers.by_id(id).get("name", "?")
		"explosion_small":
			return "Explosion!"
		"explosion_big":
			return "Big explosion!"
		"super":
			if not result.has("cell"):
				return "No candy to upgrade"
			return "Wildcard candy!" if result.get("wildcard", false) else "Super candy!"
	return ""


# True when `cell` or one of its 4 neighbours is in the cleared set.
static func is_watered_by(cell: Vector2i, cleared: Dictionary) -> bool:
	for d in ORTHO:
		if cleared.has(cell + d):
			return true
	return false


# One wave of watering: every seed touched by `cleared_cells` loses exactly 1
# timer, no matter how many of its cells cleared. Seeds that reach 0 hatch:
# they are removed from `seeds` and returned as {"cell", "rarity"} (sorted by
# cell, so a seeded RNG replays the same hatch order).
static func water(seeds: Dictionary, cleared_cells: Array) -> Array:
	if seeds.is_empty() or cleared_cells.is_empty():
		return []
	var cleared: Dictionary = {}
	for c in cleared_cells:
		cleared[c] = true
	var hatched: Array = []
	var cells: Array = []
	for cell in seeds.keys():
		if not is_watered_by(cell, cleared):
			continue
		var s: Dictionary = seeds[cell]
		s["timer"] = maxi(0, int(s["timer"]) - 1)
		if int(s["timer"]) == 0:
			cells.append(cell)
	cells.sort_custom(func(a: Vector2i, b: Vector2i) -> bool: return a.x < b.x or (a.x == b.x and a.y < b.y))
	for cell in cells:
		hatched.append({"cell": cell, "rarity": str(seeds[cell]["rarity"])})
		seeds.erase(cell)
	return hatched


# Roll a hatch from the rarity's pool. Returns {"kind": String, ...}. The result
# is rolled now, never shown in advance.
static func roll_hatch(rarity: String, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var pool: Array = POOLS.get(rarity, POOLS[COMMON])
	var total: int = 0
	for e in pool:
		total += int(e[1])
	var roll: int = rng.randi_range(1, total)
	var kind: String = str(pool[0][0])
	for e in pool:
		roll -= int(e[1])
		if roll <= 0:
			kind = str(e[0])
			break
	return {"kind": kind, "rarity": rarity}


# Apply the run-side part of a hatch (gold, consumable, item, joker) to RunData
# and return the final result. A joker with every slot full pays its shop price
# in gold instead (owner decision on #111). Explosions and supers need the
# board: they come back untouched for Board to apply.
static func grant(result: Dictionary, rng: RandomNumberGenerator = null) -> Dictionary:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var rarity: String = str(result.get("rarity", COMMON))
	var out: Dictionary = result.duplicate()
	match str(result.kind):
		"gold":
			out["gold"] = int(GOLD_BY_RARITY.get(rarity, 5))
			RunData.add_gold(out.gold)
		"consumable":
			var pick: Dictionary = _pick_item(rng, "consumable", UNCOMMON)
			if pick.is_empty():
				out = {"kind": "gold", "rarity": rarity, "gold": int(GOLD_BY_RARITY.get(rarity, 5))}
				RunData.add_gold(out.gold)
			else:
				RunData.apply_purchase(pick)
				out["id"] = str(pick.id)
		"item":
			var pick: Dictionary = _pick_item(rng, "", RARE)
			if pick.is_empty():
				out = {"kind": "gold", "rarity": rarity, "gold": int(GOLD_BY_RARITY.get(rarity, 5))}
				RunData.add_gold(out.gold)
			else:
				RunData.apply_purchase(pick)
				out["id"] = str(pick.id)
		"joker":
			var jk: Dictionary = _pick_joker(rng, RARE)
			if jk.is_empty() or not RunData.has_joker_slot_available():
				# Full joker row (or nothing left to give): pay gold instead.
				var cost: int = int(jk.get("cost", GOLD_BY_RARITY[RARE]))
				out = {"kind": "gold", "rarity": rarity, "gold": cost, "from_joker": true}
				RunData.add_gold(cost)
			else:
				RunData.add_joker(str(jk.id))
				out["id"] = str(jk.id)
	return out


# Cells a hatch explosion clears: a square around the seed, in bounds.
static func explosion_cells(cell: Vector2i, big: bool, width: int, height: int) -> Array:
	var r: int = EXPLOSION_RADIUS_BIG if big else EXPLOSION_RADIUS_SMALL
	var out: Array = []
	for dx in range(-r, r + 1):
		for dy in range(-r, r + 1):
			var c := Vector2i(cell.x + dx, cell.y + dy)
			if c.x >= 0 and c.y >= 0 and c.x < width and c.y < height:
				out.append(c)
	return out


static func _pick_item(rng: RandomNumberGenerator, category: String, rarity: String) -> Dictionary:
	var pool: Array = []
	for item in Items.catalog():
		if item.get("rarity", "") != rarity:
			continue
		if category != "" and item.get("category", "") != category:
			continue
		# Instant items are a shop purchase for the next round; skip them.
		if item.get("category", "") == "instant" or not RunData.can_use_item(item):
			continue
		pool.append(item)
	if pool.is_empty():
		return {}
	return pool[rng.randi_range(0, pool.size() - 1)]


static func _pick_joker(rng: RandomNumberGenerator, rarity: String) -> Dictionary:
	var pool: Array = []
	for j in Jokers.catalog():
		if j.get("rarity", "") == rarity and not RunData.joker_slots.has(j.get("id", "")):
			pool.append(j)
	if pool.is_empty():
		return {}
	return pool[rng.randi_range(0, pool.size() - 1)]

extends RefCounted
class_name Upgrades

# Shop upgrades (#259): non-joker buys in their own "Upgrades" shop row that
# stack without limit (grill round 6, Q56-Q61). Each copy is its own 5% roll
# for chance upgrades (chance = 1 - 0.95^copies, never 100%); some trigger
# every Nth match instead. Price starts at 30g and rises 50% per copy owned.
# Owned counts live in RunData.upgrade_counts (saved). Upgrades are not
# jokers: Joker Polish, Mirror and Relay never touch them.
#
# To add an upgrade: an UPGRADE_* constant, one catalog entry, and its hook
# (Board reads RunData.upgrade_count(id)). The shop row picks it up.

const UPGRADE_BLAST: String = "blast"
const UPGRADE_SPARK: String = "spark"

# Catalog `kind` values.
const KIND_CHANCE: String = "chance"        # each copy is a 5% roll, see chance()
const KIND_EVERY_NTH: String = "every_nth"  # fires every interval(id, copies) matches

const BASE_COST: int = 30
const COST_GROWTH: float = 1.5      # ×1.5 per copy already owned
const CHANCE_PER_COPY: float = 0.05
const ROW_SIZE: int = 3             # upgrades offered per shop visit
# Spark (#261): every Nth match, N = 12 at one copy, minus 1 per extra copy.
const SPARK_BASE_INTERVAL: int = 12
const SPARK_MIN_INTERVAL: int = 4

# Built once; the returned array and dicts are shared references. DO NOT mutate.
static var _cached_catalog: Array = []
static var _cached_by_id: Dictionary = {}


static func catalog() -> Array:
	if _cached_catalog.is_empty():
		_cached_catalog = _build_catalog()
		for u in _cached_catalog:
			_cached_by_id[u.id] = u
	return _cached_catalog


# kind: KIND_CHANCE or KIND_EVERY_NTH.
static func _build_catalog() -> Array:
	return [
		{
			"id": UPGRADE_BLAST,
			"name": "Blast",
			"kind": KIND_CHANCE,
			"description": "Each match has a chance to also explode a 3x3 around one of its tiles. The blast scores like matched tiles.",
		},
		{
			"id": UPGRADE_SPARK,
			"name": "Spark",
			"kind": KIND_EVERY_NTH,
			"description": "Every Nth match leaves a wildcard candy in one of its cells. N is 12, minus 1 per extra copy (min 4).",
		},
	]


static func by_id(id: String) -> Dictionary:
	catalog()
	return _cached_by_id.get(id, {})


# Price of the next copy when `owned` copies are already owned.
static func cost(owned: int) -> int:
	return roundi(BASE_COST * pow(COST_GROWTH, maxi(owned, 0)))


# Chance (0..1) that a chance upgrade fires, with `copies` owned.
static func chance(copies: int) -> float:
	if copies <= 0:
		return 0.0
	return 1.0 - pow(1.0 - CHANCE_PER_COPY, copies)


# Matches between triggers for an every-Nth upgrade with `copies` owned (0 when
# none are owned). Spark: 12 at one copy, minus 1 per extra copy, minimum 4.
static func interval(id: String, copies: int) -> int:
	if copies <= 0:
		return 0
	match id:
		UPGRADE_SPARK:
			return maxi(SPARK_MIN_INTERVAL, SPARK_BASE_INTERVAL - (copies - 1))
	return 0


# Ids for one shop visit's Upgrades row: all of them while there are at most
# `n`, otherwise `n` distinct ids at random.
static func roll_row(n: int = ROW_SIZE) -> Array:
	var ids: Array = []
	for u in catalog():
		ids.append(u.id)
	ids.shuffle()
	return ids.slice(0, mini(n, ids.size()))


# One line on what the owned copies do now and what the next copy brings,
# e.g. "Owned: 2 · 9.8% per match (next: 14.3%)" or
# "Owned: 1 · every 12 matches (next: 11)".
static func status_line(id: String, owned: int) -> String:
	var u: Dictionary = by_id(id)
	match u.get("kind", ""):
		KIND_CHANCE:
			return "Owned: %d · %s per match (next: %s)" % [owned, _pct(chance(owned)), _pct(chance(owned + 1))]
		KIND_EVERY_NTH:
			var nxt: int = interval(id, owned + 1)
			if owned <= 0:
				return "Owned: 0 · next: every %d matches" % nxt
			return "Owned: %d · every %d matches (next: %d)" % [owned, interval(id, owned), nxt]
	return "Owned: %d" % owned


# "50%" from COST_GROWTH, for the shop header.
static func growth_pct_text() -> String:
	return "%d%%" % roundi((COST_GROWTH - 1.0) * 100.0)


# Inventory lines for the owned upgrades ("Blast ×2", hover for what it does),
# for the Items lists in Main and Shop. [hint=] must stay single-line.
static func owned_lines() -> Array:
	var lines: Array = []
	for u in catalog():
		var n: int = RunData.upgrade_count(u.id)
		if n > 0:
			lines.append("[hint=%s · %s][color=#3cc8b4]%s[/color] ×%d[/hint]" % [
				u.description, status_line(u.id, n), u.name, n])
	return lines


static func _pct(p: float) -> String:
	return "%.1f%%" % (p * 100.0)

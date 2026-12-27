extends RefCounted
class_name Upgrades

# Shop upgrades (#259): non-joker buys in their own "Upgrades" shop row that
# stack without limit (grill round 6, Q56-Q61). Chance upgrades fire at 20%
# for the first copy, +10% per extra copy, capped at 90% (#302, never 100%); some trigger
# every Nth match instead. Price starts at 30g (catalog base_cost overrides, #323) and rises 50% per copy owned.
# Owned counts live in RunData.upgrade_counts (saved), the Color Starter's per
# color in RunData.color_starter_copies (#485). Upgrades are not
# jokers: Joker Polish, Mirror and Relay never touch them.
#
# To add an upgrade: an UPGRADE_* constant, one catalog entry, and its hook
# (Board reads RunData.upgrade_count(id)). The shop row picks it up.

const UPGRADE_BLAST: String = "blast"
const UPGRADE_SPARK: String = "spark"
const UPGRADE_LIGHTNING: String = "lightning"
# Hot Cells upgrades (#132): only offered while the Hot Cells joker is owned.
const UPGRADE_HOTTER: String = "hotter"
const UPGRADE_QUICKER: String = "quicker"
const UPGRADE_SEARING: String = "searing"
# Chain lightning boosters (#187): joker-gated, with a copy limit.
const UPGRADE_CHAIN_LENGTH: String = "chain_length"
# Fork (#188) and Charge Rate (#189).
const UPGRADE_FORK: String = "fork"
const UPGRADE_CHARGE_RATE: String = "charge_rate"
# Glass, seeds and stones (#430). Names are placeholders.
const UPGRADE_CRYSTALLIZE: String = "crystallize"
const UPGRADE_SOW: String = "sow"
const UPGRADE_PICKAXE: String = "pickaxe"
# Stone build (#482): the starter and its boosters (Pickaxe is one too). Names are placeholders.
const UPGRADE_STONE_STARTER: String = "stone_starter"
const UPGRADE_HEAVY_STONES: String = "heavy_stones"
const UPGRADE_DENSE_ORE: String = "dense_ore"
const UPGRADE_ROCKSLIDE: String = "rockslide"
const UPGRADE_BEDROCK: String = "bedrock"
# Seed build (#483): boosters for Sow and the Gardener. Names are placeholders.
const UPGRADE_HARVEST: String = "harvest"
const UPGRADE_RICH_SOIL: String = "rich_soil"
const UPGRADE_RAINFALL: String = "rainfall"
const UPGRADE_BIGGER_GARDEN: String = "bigger_garden"
const UPGRADE_SEEDBED: String = "seedbed"
const UPGRADE_PERENNIALS: String = "perennials"
# Glass build (#484): boosters for Crystallize and the Glassblower. Names are placeholders.
const UPGRADE_FINE_CRYSTAL: String = "fine_crystal"
const UPGRADE_REFRACTION: String = "refraction"
const UPGRADE_SHATTERSTORM: String = "shatterstorm"
const UPGRADE_GLASSWORKS: String = "glassworks"
# Starters for jelly, color and super candies (#485), always on offer. Names are placeholders.
const UPGRADE_JELLY_STARTER: String = "jelly_starter"
const UPGRADE_COLOR_STARTER: String = "color_starter"
const UPGRADE_SUPER_STARTER: String = "super_starter"

# Catalog "kind" values.
const KIND_CHANCE: String = "chance"        # 20% first copy, +10% each extra, see chance()
const KIND_EVERY_NTH: String = "every_nth"  # fires every Nth match, see spark_interval()
const KIND_HOT_CELLS: String = "hot_cells"  # Hot Cells upgrades, status line by id (#132)
const KIND_LIGHTNING_BOOST: String = "lightning_boost"  # chain lightning boosters (#187)
const KIND_FLAT_CHANCE: String = "flat_chance"  # own odds, match length ignored, see flat_chance() (#430)
const KIND_STONE: String = "stone"          # stone build, status line by id (#482)
const KIND_SEED: String = "seed"            # seed build, status line by id (#483)
const KIND_GLASS: String = "glass"          # glass build, status line by id (#484)
const KIND_STARTER: String = "starter"      # Super Starter, status line by id (#485)
const KIND_COLOR_STARTER: String = "color_starter"  # per color, see color_chance() (#485)

const BASE_COST: int = 30
# #323: the Lightning build is the strongest, so its upgrades start dearer than BASE_COST.
# A catalog entry's optional "base_cost" overrides BASE_COST; growth per copy is unchanged.
const LIGHTNING_COST: int = 45        # @balance
const CHAIN_LENGTH_COST: int = 45     # @balance
const FORK_COST: int = 90             # @balance: doubles chain-lightning output, so double price
const CHARGE_RATE_COST: int = 45      # @balance
const STONE_BOOST_COST: int = 45      # @balance
const HEAVY_STONES_COST: int = 90     # @balance: a build multiplier, like Forked Bolt
const SEED_BOOST_COST: int = 45       # @balance
const PERENNIALS_COST: int = 90       # @balance: doubles the build with one copy
const GLASS_BOOST_COST: int = 45      # @balance
const GLASS_CHAIN_COST: int = 90      # @balance: Refraction and Shatterstorm
const COST_GROWTH: float = 1.5      # ×1.5 per copy already owned
const CHANCE_FIRST_COPY: float = 0.20   # #302: first copy of a chance upgrade
const CHANCE_PER_EXTRA_COPY: float = 0.10
const CHANCE_CAP: float = 0.90          # never 100% (reached at 8 copies)
# #325: a longer match rolls a better chance. The floor is a floor: owned copies still
# lift a 3-match, and the better of the two applies (a 4-match never rolls below 50%).
const CHANCE_FLOOR_4: float = 0.50      # @balance: match of 4 candies
const CHANCE_FLOOR_5: float = 1.00      # @balance: match of 5+ candies, guaranteed
# #314: Blast rolls only this fraction of its chance on cascade waves (anything after the
# swap's own match, including waves that chain lightning sets off); the swap's match keeps the full chance.
const BLAST_CASCADE_FACTOR: float = 0.25   # @balance: 20% -> 5% with one copy, tune after playtest
const ROW_SIZE: int = 3             # upgrades offered per shop visit
# Stone slams (#482): cells a stone must fall in one move to slam, and the cells around it.
const IMPACT_MIN_FALL: int = 2
const IMPACT_MAX_PIECES: int = 8
const CRUSH_CELLS: int = 2   # @balance: candies a falling stone smashes through, +1 per Heavy Stones
# Stone build (#482). Boulder: a stone every Nth match, N = 8 at one copy, -1 per extra copy
# and per Rockslide, min 3. Its stones and Bedrock's arrive with STONE_ARRIVAL_HITS.
const STONE_BASE_INTERVAL: int = 8       # @balance
const STONE_MIN_INTERVAL: int = 3        # @balance
const STONE_ARRIVAL_HITS: int = 2        # @balance
const STONE_STARTER_MAX_COPIES: int = 6
const HEAVY_STONES_MAX_COPIES: int = 6
const ORE_POINTS: Array = [20, 60, 150]  # @balance: base points for a 1, 2 and 3-hit stone
const ROCKSLIDE_MAX_COPIES: int = 4      # 12 stones block a fifth of the board
const ROCKSLIDE_CHANCE: float = 0.05     # @balance: added to the Stonemason's chance per refill
const ROCKSLIDE_STONES: int = 2          # @balance: added to the stone limit
const BEDROCK_MAX_COPIES: int = 4
# Seed build (#483).
const HARVEST_POINTS: int = 50            # @balance: base points of the run's first hatch
const HARVEST_PER_HATCH: int = 10         # @balance: more for each earlier hatch of the run
const RICH_SOIL_UNCOMMON: float = 0.20   # @balance: per copy, for every seed that is not from a packet
const RICH_SOIL_RARE: float = 0.05       # @balance
const RICH_SOIL_MAX_COPIES: int = 4      # no planted seed is common any more
const SEED_MIN_TIMER: int = 2            # waterings a new seed always needs
const RAINFALL_MAX_COPIES: int = 4       # a common seed is at SEED_MIN_TIMER
const BIGGER_GARDEN_MAX_COPIES: int = 5  # 8 seeds
const SEEDBED_MAX_COPIES: int = 4
# Glass build (#484).
const FINE_CRYSTAL_MULT: float = 1.0     # @balance: added to a glass candy's x2, per copy
const REFRACTION_MAX_COPIES: int = 4     # 50%: half the shards that hit a plain candy leave glass
const SHATTERSTORM_POINTS: int = 20      # @balance: base points per shatter, per copy
const SHATTERSTORM_LIMIT: int = 2        # @balance: more shatters per move, per copy
const SHATTERSTORM_MAX_COPIES: int = 5   # 20 shatters a move
const GLASSWORKS_GLASS: int = 3          # @balance: glass at round start, per copy
const GLASSWORKS_MAX_COPIES: int = 4     # 12 glass, a fifth of the board
# Jelly Starter (#485): base points per peeled layer, whatever the copies.
const JELLY_STARTER_PAY: int = 10        # @balance
const JELLY_STARTER_BOSS_PAY: int = 4    # @balance: the Jelly boss's own layers
# Color Starter (#485): the share of shop cards printed with a color you already own.
const OWNED_COLOR_SHARE: float = 0.60    # @balance
# Super Starter (#485): wild candies too close together leave no quiet place for the next one.
const SUPER_STARTER_MAX_COPIES: int = 4
# Spark (#261): every Nth match, N = 12 at one copy, -1 per extra copy, min 4.
const SPARK_BASE_INTERVAL: int = 12
const SPARK_MIN_INTERVAL: int = 4
# Hot Cells (#132): base spawn interval (swaps), cells per spawn, payout per candy.
const HOT_BASE_INTERVAL: int = 3
const HOT_MIN_INTERVAL: int = 1
const HOT_BASE_PER_SPAWN: int = 2
const HOT_BASE_POINTS: int = 75
const HOT_SEARING_POINTS: int = 25   # +25 per Searing copy
const HOT_JOKER: String = "hot_cells"
# Chain lightning boosters (#187): offered while the Charger joker (#186) or
# the Lightning upgrade (#262) is owned. Long Bolt: +1 hop per copy, max 6 copies.
const CHARGER_JOKER: String = "charger"
const CHAIN_LENGTH_MAX_COPIES: int = 6
# Fork (#188): +1 bolt per charged pop per copy, max 4 copies (5 bolts).
const FORK_MAX_COPIES: int = 4
# Charge Rate (#189): +3% charge chance per copy (Charger only) and 1 charged
# candy per copy at round start, max 10 copies.
const CHARGE_RATE_PER_COPY: float = 0.03
const CHARGE_RATE_MAX_COPIES: int = 10
# Crystallize, Sow and Pickaxe (#430), Refraction (#484), Jelly Starter and Color
# Starter (#485, per color): [first copy, each extra copy], capped at CHANCE_CAP and at the upgrade's own copy limit.
const FLAT_CHANCES: Dictionary = {   # @balance: start low, tune after playtest
	UPGRADE_CRYSTALLIZE: [0.10, 0.05],
	UPGRADE_SOW: [0.10, 0.05],
	UPGRADE_PICKAXE: [0.20, 0.10],
	UPGRADE_REFRACTION: [0.20, 0.10],
	UPGRADE_JELLY_STARTER: [0.10, 0.05],
	UPGRADE_COLOR_STARTER: [0.20, 0.10],
}
const STONEMASON_JOKER: String = "stonemason"
# The stone build (#482) opens with either one.
const STONE_GATE_JOKERS: Array = [STONEMASON_JOKER]
const STONE_GATE_UPGRADES: Array = [UPGRADE_STONE_STARTER]
# The seed build (#483) opens with either one.
const SEED_GATE_JOKERS: Array = ["gardener"]
const SEED_GATE_UPGRADES: Array = [UPGRADE_SOW]
# The glass build (#484) opens with either one.
const GLASS_GATE_JOKERS: Array = ["glassblower"]
const GLASS_GATE_UPGRADES: Array = [UPGRADE_CRYSTALLIZE]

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
			"description": "Each match has a chance to also explode a 3x3 around one of its tiles. The blast scores like matched tiles. A match of 4 rolls at least 50%, a match of 5 always fires. Cascades roll a quarter as often.",
		},
		{
			"id": UPGRADE_SPARK,
			"name": "Spark",
			"kind": KIND_EVERY_NTH,
			"description": "Every Nth match this round leaves a wildcard candy in one of its cells.",
		},
		{
			"id": UPGRADE_LIGHTNING,
			"name": "Lightning",
			"kind": KIND_CHANCE,
			"base_cost": LIGHTNING_COST,
			"description": "Each match has a chance to fire a chain-lightning bolt from one of its candies, popping the neighbours it hits. A match of 4 rolls at least 50%, a match of 5 always fires.",
		},
		{
			"id": UPGRADE_HOTTER,
			"name": "Hotter",
			"kind": KIND_HOT_CELLS,
			"requires_joker": HOT_JOKER,
			"description": "Hot Cells: each spawn lights 1 more cell, and 2 more can glow at once.",
		},
		{
			"id": UPGRADE_QUICKER,
			"name": "Quicker",
			"kind": KIND_HOT_CELLS,
			"requires_joker": HOT_JOKER,
			"description": "Hot Cells: cells start to glow 1 swap sooner (at most every swap).",
		},
		{
			"id": UPGRADE_SEARING,
			"name": "Searing",
			"kind": KIND_HOT_CELLS,
			"requires_joker": HOT_JOKER,
			"description": "Hot Cells: each candy matched on a glowing cell pays 25 more base points.",
		},
		{
			"id": UPGRADE_CHAIN_LENGTH,
			"name": "Long Bolt",
			"kind": KIND_LIGHTNING_BOOST,
			"requires_any_joker": [CHARGER_JOKER],
			"requires_any_upgrade": [UPGRADE_LIGHTNING],
			"max_copies": CHAIN_LENGTH_MAX_COPIES,
			"base_cost": CHAIN_LENGTH_COST,
			"description": "Chain lightning: every bolt hops 1 more time per copy (3 hops to start, up to 9).",
		},
		{
			"id": UPGRADE_FORK,
			"name": "Forked Bolt",
			"kind": KIND_LIGHTNING_BOOST,
			"requires_any_joker": [CHARGER_JOKER],
			"requires_any_upgrade": [UPGRADE_LIGHTNING],
			"max_copies": FORK_MAX_COPIES,
			"base_cost": FORK_COST,
			"description": "Chain lightning: every charged pop fires 1 more bolt per copy (1 bolt to start, up to 5).",
		},
		{
			"id": UPGRADE_CHARGE_RATE,
			"name": "Overcharge",
			"kind": KIND_LIGHTNING_BOOST,
			"requires_joker": CHARGER_JOKER,
			"max_copies": CHARGE_RATE_MAX_COPIES,
			"base_cost": CHARGE_RATE_COST,
			"description": "Charger: refills are 3% more likely per copy to arrive charged, and each copy charges 1 random candy when a round starts.",
		},
		{
			"id": UPGRADE_CRYSTALLIZE,
			"name": "Crystallize",
			"kind": KIND_FLAT_CHANCE,
			"per": "match",
			"description": "Each match has a chance to turn a random candy on the board into glass. Glass scores double (more with Fine Crystal) and shatters into shards that pop its neighbours.",
		},
		{
			"id": UPGRADE_SOW,
			"name": "Sow",
			"kind": KIND_FLAT_CHANCE,
			"per": "match",
			"description": "Each match has a chance to plant a common seed in one of its cells (rarer with Rich Soil). At most 3 seeds on the board (more with Bigger Garden). Matches next to a seed grow it until it hatches.",
		},
		{
			"id": UPGRADE_JELLY_STARTER,
			"name": "Jelly Starter",
			"kind": KIND_FLAT_CHANCE,
			"per": "match",
			"description": "Each match has a chance to lay jelly under its candies, up to %d layers. Peeling a layer scores %d points (%d for the Jelly boss's own), on top of Jelly Farmer." % [RunData.JELLY_MAX_LAYERS, JELLY_STARTER_PAY, JELLY_STARTER_BOSS_PAY],
		},
		{
			"id": UPGRADE_COLOR_STARTER,
			"name": "Color Starter",
			"kind": KIND_COLOR_STARTER,
			"description": "For each color you own, a match has a chance to repaint one candy next to it to that color. The card shows the color you buy.",
		},
		{
			"id": UPGRADE_SUPER_STARTER,
			"name": "Super Starter",
			"kind": KIND_STARTER,
			"max_copies": SUPER_STARTER_MAX_COPIES,
			"description": "Each round starts with 1 super candy per copy, firing your jokers for one random match shape. With no super joker it is a wildcard candy instead. Echo can double a starter super.",
		},
		{
			"id": UPGRADE_PICKAXE,
			"name": "Pickaxe",
			"kind": KIND_FLAT_CHANCE,
			"per": "hit",
			"requires_any_joker": STONE_GATE_JOKERS,
			"requires_any_upgrade": STONE_GATE_UPGRADES,
			"description": "Each hit on a stone has a chance to count twice.",
		},
		{
			"id": UPGRADE_STONE_STARTER,
			"name": "Boulder",
			"kind": KIND_STONE,
			"max_copies": STONE_STARTER_MAX_COPIES,
			"description": "Every 8th match turns a candy into a stone, up to 4 on the board. A stone that falls crushes 2 candies under it, then slams and breaks 1 piece around it per cell it fell.",
		},
		{
			"id": UPGRADE_HEAVY_STONES,
			"name": "Heavy Stones",
			"kind": KIND_STONE,
			"requires_any_joker": STONE_GATE_JOKERS,
			"requires_any_upgrade": STONE_GATE_UPGRADES,
			"max_copies": HEAVY_STONES_MAX_COPIES,
			"base_cost": HEAVY_STONES_COST,
			"description": "Per copy: a falling stone crushes 1 more candy under it, and its slam breaks 1 more piece.",
		},
		{
			"id": UPGRADE_DENSE_ORE,
			"name": "Dense Ore",
			"kind": KIND_STONE,
			"requires_any_joker": STONE_GATE_JOKERS,
			"requires_any_upgrade": STONE_GATE_UPGRADES,
			"base_cost": STONE_BOOST_COST,
			"description": "Broken stones score: 20 points for a 1-hit stone, 60 for 2 hits, 150 for 3, times your copies. New stones take 1 more hit per copy, up to 3.",
		},
		{
			"id": UPGRADE_ROCKSLIDE,
			"name": "Rockslide",
			"kind": KIND_STONE,
			"requires_any_joker": STONE_GATE_JOKERS,
			"requires_any_upgrade": STONE_GATE_UPGRADES,
			"max_copies": ROCKSLIDE_MAX_COPIES,
			"base_cost": STONE_BOOST_COST,
			"description": "Per copy: 2 more stones fit on the board, Boulder makes one 1 match sooner (at most every 3), and Stonemason's chance goes up by 5%.",
		},
		{
			"id": UPGRADE_BEDROCK,
			"name": "Bedrock",
			"kind": KIND_STONE,
			"requires_any_joker": STONE_GATE_JOKERS,
			"requires_any_upgrade": STONE_GATE_UPGRADES,
			"max_copies": BEDROCK_MAX_COPIES,
			"base_cost": STONE_BOOST_COST,
			"description": "Each round starts with 1 stone per copy, high up on the board. It takes 2 hits to break, 3 with Dense Ore.",
		},
		{
			"id": UPGRADE_HARVEST,
			"name": "Harvest",
			"kind": KIND_SEED,
			"requires_any_joker": SEED_GATE_JOKERS,
			"requires_any_upgrade": SEED_GATE_UPGRADES,
			"base_cost": SEED_BOOST_COST,
			"description": "A seed that hatches scores 50 points, plus 10 for every seed that hatched before it this run.",
		},
		{
			"id": UPGRADE_RICH_SOIL,
			"name": "Rich Soil",
			"kind": KIND_SEED,
			"requires_any_joker": SEED_GATE_JOKERS,
			"requires_any_upgrade": SEED_GATE_UPGRADES,
			"max_copies": RICH_SOIL_MAX_COPIES,
			"base_cost": SEED_BOOST_COST,
			"description": "A planted seed can be uncommon or rare: better rewards, but it takes longer to grow. Seed Packets keep their own rarity.",
		},
		{
			"id": UPGRADE_RAINFALL,
			"name": "Rainfall",
			"kind": KIND_SEED,
			"requires_any_joker": SEED_GATE_JOKERS,
			"requires_any_upgrade": SEED_GATE_UPGRADES,
			"max_copies": RAINFALL_MAX_COPIES,
			"base_cost": SEED_BOOST_COST,
			"description": "Every seed needs 1 less match next to it to hatch, but never fewer than 2.",
		},
		{
			"id": UPGRADE_BIGGER_GARDEN,
			"name": "Bigger Garden",
			"kind": KIND_SEED,
			"requires_any_joker": SEED_GATE_JOKERS,
			"requires_any_upgrade": SEED_GATE_UPGRADES,
			"max_copies": BIGGER_GARDEN_MAX_COPIES,
			"base_cost": SEED_BOOST_COST,
			"description": "1 more seed fits on the board at once.",
		},
		{
			"id": UPGRADE_SEEDBED,
			"name": "Seedbed",
			"kind": KIND_SEED,
			"requires_any_joker": SEED_GATE_JOKERS,
			"requires_any_upgrade": SEED_GATE_UPGRADES,
			"max_copies": SEEDBED_MAX_COPIES,
			"base_cost": SEED_BOOST_COST,
			"description": "Each round starts with 1 seed per copy already planted, while there is room.",
		},
		{
			"id": UPGRADE_PERENNIALS,
			"name": "Perennials",
			"kind": KIND_SEED,
			"requires_any_joker": SEED_GATE_JOKERS,
			"requires_any_upgrade": SEED_GATE_UPGRADES,
			"max_copies": 1,
			"base_cost": PERENNIALS_COST,
			"description": "Seeds that have not hatched when a round ends stay for the next one and keep their growth. Works for the round you just played too.",
		},
		{
			"id": UPGRADE_FINE_CRYSTAL,
			"name": "Fine Crystal",
			"kind": KIND_GLASS,
			"requires_any_joker": GLASS_GATE_JOKERS,
			"requires_any_upgrade": GLASS_GATE_UPGRADES,
			"base_cost": GLASS_BOOST_COST,
			"description": "Glass candies score 1x more per copy, on top of their usual double.",
		},
		{
			"id": UPGRADE_REFRACTION,
			"name": "Refraction",
			"kind": KIND_FLAT_CHANCE,
			"per": "shard",
			"requires_any_joker": GLASS_GATE_JOKERS,
			"requires_any_upgrade": GLASS_GATE_UPGRADES,
			"max_copies": REFRACTION_MAX_COPIES,
			"base_cost": GLASS_CHAIN_COST,
			"description": "A glass shard that hits a plain candy has a chance to turn it into glass instead of popping it. It can shatter in a later wave.",
		},
		{
			"id": UPGRADE_SHATTERSTORM,
			"name": "Shatterstorm",
			"kind": KIND_GLASS,
			"requires_any_joker": GLASS_GATE_JOKERS,
			"requires_any_upgrade": GLASS_GATE_UPGRADES,
			"max_copies": SHATTERSTORM_MAX_COPIES,
			"base_cost": GLASS_CHAIN_COST,
			"description": "Every glass that shatters scores 20 base points per copy, and 2 more can shatter per swap per copy (10 to start).",
		},
		{
			"id": UPGRADE_GLASSWORKS,
			"name": "Glassworks",
			"kind": KIND_GLASS,
			"requires_any_joker": GLASS_GATE_JOKERS,
			"requires_any_upgrade": GLASS_GATE_UPGRADES,
			"max_copies": GLASSWORKS_MAX_COPIES,
			"base_cost": GLASS_BOOST_COST,
			"description": "Each round starts with 3 candies per copy already turned into glass.",
		},
	]


static func by_id(id: String) -> Dictionary:
	catalog()
	return _cached_by_id.get(id, {})


# Price of the next copy of upgrade `id` (#323): its own base_cost, else BASE_COST.
static func cost_of(id: String, owned: int) -> int:
	var base: int = int(by_id(id).get("base_cost", BASE_COST))
	return roundi(base * pow(COST_GROWTH, maxi(owned, 0)))


# Chance (0..1) that a chance upgrade fires, with `copies` owned.
static func chance(copies: int) -> float:
	if copies <= 0:
		return 0.0
	return minf(CHANCE_CAP, CHANCE_FIRST_COPY + CHANCE_PER_EXTRA_COPY * float(copies - 1))


# Chance (0..1) for a match group of `size` candies (#325): chance(copies), raised to
# 50% for a 4-match and 100% for a 5+ match. No copies owned never fires.
static func chance_for_match(copies: int, size: int) -> float:
	var p: float = chance(copies)
	if copies <= 0:
		return p
	if size >= 5:
		return maxf(p, CHANCE_FLOOR_5)
	if size == 4:
		return maxf(p, CHANCE_FLOOR_4)
	return p


# Chance (0..1) of a flat-chance upgrade (#430) with `copies` owned.
static func flat_chance(id: String, copies: int) -> float:
	if copies <= 0 or not FLAT_CHANCES.has(id):
		return 0.0
	var odds: Array = FLAT_CHANCES[id]
	var limit: int = int(by_id(id).get("max_copies", copies))
	return minf(CHANCE_CAP, float(odds[0]) + float(odds[1]) * float(mini(copies, limit) - 1))


# Chance (0..1) that a match repaints a candy to a color owned `copies` times (#485).
static func color_chance(copies: int) -> float:
	return flat_chance(UPGRADE_COLOR_STARTER, copies)


# The color printed on a Color Starter card (#485), from `copies` owned per color: an owned
# one OWNED_COLOR_SHARE of the time, shared by its copies, else one not owned. Its own
# generator, like RunData.roll_printed_color, so seeded refills do not shift.
static func roll_color(copies: Array, rng: RandomNumberGenerator = null) -> int:
	if rng == null:
		rng = RandomNumberGenerator.new()
		rng.randomize()
	var total: int = 0
	var others: Array = []
	for c in range(RunData.CANDY_COLOR_COUNT):
		total += int(copies[c])
		if int(copies[c]) <= 0:
			others.append(c)
	if total > 0 and (others.is_empty() or rng.randf() < OWNED_COLOR_SHARE):
		var pick: int = rng.randi_range(1, total)
		for c in range(RunData.CANDY_COLOR_COUNT):
			pick -= int(copies[c])
			if pick <= 0:
				return c
	return others[rng.randi_range(0, others.size() - 1)]


# Blast chance (0..1) for a match group on a cascade wave (#314): a quarter of the
# match-length chance (#325).
static func blast_cascade_chance(copies: int, size: int = 3) -> float:
	return chance_for_match(copies, size) * BLAST_CASCADE_FACTOR


# Spark interval: matches per wildcard with `copies` owned (0 = never).
static func spark_interval(copies: int) -> int:
	if copies <= 0:
		return 0
	return maxi(SPARK_MIN_INTERVAL, SPARK_BASE_INTERVAL - (copies - 1))


# Pieces a stone breaks when it slams (#482): one per cell it fell this move, plus one per
# Heavy Stones copy. A total fall under 2 cells is no slam, whatever is owned.
static func impact_pieces(fall: int, heavy: int) -> int:
	if fall < IMPACT_MIN_FALL:
		return 0
	return mini(fall + maxi(heavy, 0), IMPACT_MAX_PIECES)


# Candies a stone smashes through once it starts to fall (#482).
static func crush_cells(heavy: int) -> int:
	return CRUSH_CELLS + maxi(heavy, 0)


# Boulder (#482): matches per stone (0 = never).
static func stone_interval(copies: int, rockslide: int) -> int:
	if copies <= 0:
		return 0
	return maxi(STONE_MIN_INTERVAL, STONE_BASE_INTERVAL - (copies - 1) - clampi(rockslide, 0, ROCKSLIDE_MAX_COPIES))


# Hits a new stone takes: `base`, plus one per Dense Ore copy.
static func arrival_hits(base: int, dense: int) -> int:
	return mini(base + maxi(dense, 0), Tile.STONE_MAX_HP)


# Base points Dense Ore pays for a broken stone that started with `max_hits` hits.
static func ore_points(max_hits: int, copies: int) -> int:
	return int(ORE_POINTS[clampi(max_hits, 1, ORE_POINTS.size()) - 1]) * maxi(copies, 0)


# Seeds Sow and the Gardener may bring the board to (#483). A Geode drop ignores it.
static func seed_cap(bigger: int) -> int:
	return Board.GARDENER_SEED_CAP + clampi(bigger, 0, BIGGER_GARDEN_MAX_COPIES)


# Base points Harvest pays for a hatch when `earlier` seeds hatched before it this run.
static func harvest_points(copies: int, earlier: int) -> int:
	return (HARVEST_POINTS + HARVEST_PER_HATCH * maxi(earlier, 0)) * maxi(copies, 0)


# Waterings a seed needs that would take `base` without Rainfall.
static func seed_timer(base: int, rainfall: int) -> int:
	return maxi(mini(base, SEED_MIN_TIMER), base - maxi(rainfall, 0))


# Chance that a planted seed is [uncommon, rare].
static func rich_odds(copies: int) -> Array:
	var n: int = clampi(copies, 0, RICH_SOIL_MAX_COPIES)
	return [RICH_SOIL_UNCOMMON * n, RICH_SOIL_RARE * n]


# Glass candies Glassworks puts on the board at round start (#484).
static func glassworks_glass(copies: int) -> int:
	return GLASSWORKS_GLASS * clampi(copies, 0, GLASSWORKS_MAX_COPIES)


# Stones the Stonemason, Boulder and Bedrock may bring the board to.
static func stone_cap(rockslide: int) -> int:
	return RunData.STONEMASON_STONE_CAP + ROCKSLIDE_STONES * clampi(rockslide, 0, ROCKSLIDE_MAX_COPIES)


# Hot Cells numbers (#132). Negative copy counts clamp to 0.
static func hot_interval(quicker: int) -> int:
	return maxi(HOT_MIN_INTERVAL, HOT_BASE_INTERVAL - maxi(quicker, 0))


static func hot_per_spawn(hotter: int) -> int:
	return HOT_BASE_PER_SPAWN + maxi(hotter, 0)


static func hot_cap(hotter: int) -> int:
	return 2 * hot_per_spawn(hotter)


# Cells one spawn may add when `current` are already hot: fills up to the cap.
static func hot_spawn_room(current: int, hotter: int) -> int:
	return clampi(hot_cap(hotter) - current, 0, hot_per_spawn(hotter))


# Base points per matched candy on a hot cell, per joker copy (before copies).
static func hot_payout(searing: int) -> int:
	return HOT_BASE_POINTS + HOT_SEARING_POINTS * maxi(searing, 0)


# Long Bolt (#187): hops per bolt with `copies` owned, capped at the copy limit.
static func chain_hops(copies: int) -> int:
	return Lightning.BASE_CHAIN_LENGTH + clampi(copies, 0, CHAIN_LENGTH_MAX_COPIES)


# Fork (#188): bolts per charged pop with `copies` owned, capped at the copy limit.
static func fork_bolts(copies: int) -> int:
	return Lightning.BASE_FORKS + clampi(copies, 0, FORK_MAX_COPIES)


# Charge Rate (#189): extra charge chance with `copies` owned, capped at the copy limit.
static func charge_rate_bonus(copies: int) -> float:
	return CHARGE_RATE_PER_COPY * clampi(copies, 0, CHARGE_RATE_MAX_COPIES)


# Is the upgrade's gate open? requires_joker: that joker must be owned (joker_slots).
# requires_any_joker / requires_any_upgrade: at least one of them must be owned.
static func gate_met(u: Dictionary) -> bool:
	var req: String = String(u.get("requires_joker", ""))
	if req != "" and not RunData.joker_slots.has(req):
		return false
	var any_j: Array = u.get("requires_any_joker", [])
	var any_u: Array = u.get("requires_any_upgrade", [])
	if any_j.is_empty() and any_u.is_empty():
		return true
	for j in any_j:
		if RunData.joker_slots.has(String(j)):
			return true
	for up in any_u:
		if RunData.upgrade_count(String(up)) > 0:
			return true
	return false


# True once `id` has a copy limit and that many copies are owned.
static func at_max(id: String) -> bool:
	var m: int = int(by_id(id).get("max_copies", 0))
	return m > 0 and RunData.upgrade_count(id) >= m


# Short "needs ..." text for an owned upgrade whose gate is closed ("" when open).
static func _needs_note(u: Dictionary) -> String:
	if gate_met(u):
		return ""
	var req: String = String(u.get("requires_joker", ""))
	if req != "":
		return " · needs the %s joker" % String(Jokers.by_id(req).get("name", req))
	var any: Array = u.get("requires_any_joker", []).map(func(j: String) -> String: return "the %s joker" % Jokers.by_id(j).get("name", j))
	any += u.get("requires_any_upgrade", []).map(func(up: String) -> String: return "the %s upgrade" % by_id(up).get("name", up))
	return " · needs " + " or ".join(any)


# Is this upgrade worth offering right now? False while its gate is closed
# (ownership reads joker_slots / upgrade_counts), for Quicker and Boulder once the
# interval is at its floor, and for any upgrade at its copy limit.
static func offerable(id: String) -> bool:
	var u: Dictionary = by_id(id)
	if not gate_met(u) or at_max(id):
		return false
	if id == UPGRADE_QUICKER and hot_interval(RunData.upgrade_count(UPGRADE_QUICKER)) <= HOT_MIN_INTERVAL:
		return false
	var boulders: int = RunData.upgrade_count(UPGRADE_STONE_STARTER)
	if id == UPGRADE_STONE_STARTER and boulders > 0 and stone_interval(boulders, RunData.upgrade_count(UPGRADE_ROCKSLIDE)) <= STONE_MIN_INTERVAL:
		return false
	return true


# The ids of `ids` that may show in the shop row now, order kept.
static func shown_ids(ids: Array) -> Array:
	var out: Array = []
	for id in ids:
		if offerable(String(id)):
			out.append(id)
	return out


# Ids for one shop visit's Upgrades row: all of them while there are at most
# `n`, otherwise `n` distinct ids at random. Only offerable ones are drawn.
static func roll_row(n: int = ROW_SIZE) -> Array:
	var ids: Array = []
	for u in catalog():
		if offerable(u.id):
			ids.append(u.id)
	ids.shuffle()
	return ids.slice(0, mini(n, ids.size()))


# One line on what the owned copies do now and what the next copy brings,
# e.g. "Owned: 2 · 30% per match (next: 40%)" (the 3-match chance; longer matches roll more, #325).
# `color`: the Color Starter card's color; without one each owned color is listed (#485).
static func status_line(id: String, owned: int, color: int = -1) -> String:
	var u: Dictionary = by_id(id)
	if u.get("kind", "") == KIND_CHANCE:
		if chance(owned + 1) <= chance(owned):
			return "Owned: %d · %s per match (max)" % [owned, _pct(chance(owned))]
		return "Owned: %d · %s per match (next: %s)" % [owned, _pct(chance(owned)), _pct(chance(owned + 1))]
	if u.get("kind", "") == KIND_FLAT_CHANCE:
		var now: String = "Owned: %d · %s per %s" % [owned, _pct(flat_chance(id, owned)), u.per]
		if flat_chance(id, owned + 1) <= flat_chance(id, owned):
			return now + " (max)"
		return now + " (next: %s)" % _pct(flat_chance(id, owned + 1))
	if u.get("kind", "") == KIND_EVERY_NTH:
		if owned <= 0:
			return "Owned: 0 · next: every %d matches" % spark_interval(1)
		return "Owned: %d · every %d matches (next: %d)" % [owned, spark_interval(owned), spark_interval(owned + 1)]
	if u.get("kind", "") == KIND_HOT_CELLS:
		return _hot_status(id, owned)
	if u.get("kind", "") == KIND_LIGHTNING_BOOST:
		return _lightning_status(id, owned)
	if u.get("kind", "") == KIND_STONE:
		return _build_status(id, owned, STONE_STATUS[id], _stone_value)
	if u.get("kind", "") == KIND_SEED:
		return _build_status(id, owned, SEED_STATUS[id], _seed_value)
	if u.get("kind", "") == KIND_GLASS:
		return _build_status(id, owned, GLASS_STATUS[id], _glass_value)
	if u.get("kind", "") == KIND_STARTER:
		return _build_status(id, owned, "%s at round start", _starter_value)
	if u.get("kind", "") == KIND_COLOR_STARTER:
		return _color_status(owned, color)
	return "Owned: %d" % owned


static func _color_status(owned: int, color: int) -> String:
	if not RunData.is_candy_color(color):
		if owned <= 0:
			return "Owned: 0 · next: %s per match" % _pct(color_chance(1))
		return "Owned: %d · %s" % [owned, ", ".join(_owned_colors().map(func(c: int) -> String:
			return "%s %s" % [GameUI.shape_name(c), _pct(color_chance(RunData.color_starter_copies[c]))]))]
	var copies: int = RunData.color_starter_copies[color]
	var of_color: String = " (%d of this color)" % copies if owned > 0 else ""
	var now: String = "Owned: %d%s · %s per match" % [owned, of_color, _pct(color_chance(copies))]
	if color_chance(copies + 1) <= color_chance(copies):
		return now + " (max)"
	return now + " (next: %s)" % _pct(color_chance(copies + 1))


static func _owned_colors() -> Array:
	return range(RunData.CANDY_COLOR_COUNT).filter(func(c: int) -> bool: return RunData.color_starter_copies[c] > 0)


# The Color Starter's inventory line (#485): one candy icon and count per owned color.
# [hint] takes no icons, so the hover text names the colors.
static func _color_owned_line(u: Dictionary, with_hint: bool, icon_size: int) -> String:
	var parts: Array = _owned_colors().map(func(c: int) -> String:
		return "%s\u00a0×%d" % [GameUI.shape_icon_bbcode(c, icon_size), RunData.color_starter_copies[c]])
	var line: String = "[color=accent_green]%s[/color] %s" % [u.name, " ".join(parts)]
	if not with_hint:
		return line
	var note: String = ""
	if _owned_colors().has(RunData.blackout_color):
		note = " · %s does nothing this round (Blackout)" % GameUI.shape_name(RunData.blackout_color)
	return GameUI.hint("%s · %s%s" % [u.description, status_line(u.id, RunData.upgrade_count(u.id)), note], line)


# Inventory lines for the owned upgrades ("Blast ×2", hover for what it does),
# for the Items lists in Main and Shop. [hint=] must stay single-line.
# The shop passes with_hint = false: its upgrade cards already print the
# description and status (#344).
# `icon_size`: the candy icons of the Color Starter's line.
static func owned_lines(with_hint: bool = true, icon_size: int = 22) -> Array:
	var lines: Array = []
	for u in catalog():
		var n: int = RunData.upgrade_count(u.id)
		if n > 0:
			if u.id == UPGRADE_COLOR_STARTER:
				lines.append(_color_owned_line(u, with_hint, icon_size))
				continue
			if not with_hint:
				lines.append("[color=accent_green]%s[/color] ×%d" % [u.name, n])
				continue
			var note: String = _needs_note(u)
			lines.append(GameUI.hint("%s · %s%s" % [u.description, status_line(u.id, n), note],
				"[color=accent_green]%s[/color] ×%d" % [u.name, n]))
	return lines


static func _hot_status(id: String, owned: int) -> String:
	match id:
		UPGRADE_HOTTER:
			var nxt: String = "%d per spawn, up to %d" % [hot_per_spawn(owned + 1), hot_cap(owned + 1)]
			if owned <= 0:
				return "Owned: 0 · next: " + nxt
			return "Owned: %d · %d per spawn, up to %d (next: %d, up to %d)" % [
				owned, hot_per_spawn(owned), hot_cap(owned), hot_per_spawn(owned + 1), hot_cap(owned + 1)]
		UPGRADE_QUICKER:
			if owned <= 0:
				return "Owned: 0 · next: every %s" % _every(hot_interval(1))
			if hot_interval(owned) <= HOT_MIN_INTERVAL:
				return "Owned: %d · every swap (max)" % owned
			return "Owned: %d · every %s (next: every %s)" % [owned, _every(hot_interval(owned)), _every(hot_interval(owned + 1))]
		UPGRADE_SEARING:
			if owned <= 0:
				return "Owned: 0 · next: +%d per hot candy" % hot_payout(1)
			return "Owned: %d · +%d per hot candy (next: +%d)" % [owned, hot_payout(owned), hot_payout(owned + 1)]
	return "Owned: %d" % owned


static func _lightning_status(id: String, owned: int) -> String:
	if id == UPGRADE_CHAIN_LENGTH:
		if owned <= 0:
			return "Owned: 0 · next: bolts hop %d times" % chain_hops(1)
		if owned >= CHAIN_LENGTH_MAX_COPIES:
			return "Owned: %d · bolts hop %d times (max)" % [owned, chain_hops(owned)]
		return "Owned: %d · bolts hop %d times (next: %d)" % [owned, chain_hops(owned), chain_hops(owned + 1)]
	if id == UPGRADE_FORK:
		if owned <= 0:
			return "Owned: 0 · next: %d bolts per pop" % fork_bolts(1)
		if owned >= FORK_MAX_COPIES:
			return "Owned: %d · %d bolts per pop (max)" % [owned, fork_bolts(owned)]
		return "Owned: %d · %d bolts per pop (next: %d)" % [owned, fork_bolts(owned), fork_bolts(owned + 1)]
	if id == UPGRADE_CHARGE_RATE:
		var n: int = mini(owned, CHARGE_RATE_MAX_COPIES)
		var line: String = "Owned: %d · +%d%%, %d at start" % [owned, roundi(charge_rate_bonus(n) * 100.0), n]
		if owned >= CHARGE_RATE_MAX_COPIES:
			return line + " (max)"
		return line + " (next: +%d%%, %d)" % [roundi(charge_rate_bonus(owned + 1) * 100.0), owned + 1]
	return "Owned: %d" % owned


const STONE_STATUS: Dictionary = {
	UPGRADE_STONE_STARTER: "every %s matches",
	UPGRADE_HEAVY_STONES: "+%s crush and slam",
	UPGRADE_DENSE_ORE: "%s points",
	UPGRADE_ROCKSLIDE: "up to %s stones",
	UPGRADE_BEDROCK: "%s at round start",
}


# The status line of a build's upgrade: `text` filled with what `value` gives for
# the owned copies and for one more.
static func _build_status(id: String, owned: int, text: String, value: Callable) -> String:
	var next: String = value.call(id, owned + 1)
	if owned <= 0:
		return "Owned: 0 · next: " + text % next
	var limit: int = int(by_id(id).get("max_copies", 0))
	var now: String = value.call(id, owned)
	return "Owned: %d · %s (%s)" % [owned, text % now, "max" if now == next or (limit > 0 and owned >= limit) else "next: " + next]


# The number(s) `copies` of a stone upgrade stand for, for its status line.
static func _stone_value(id: String, copies: int) -> String:
	match id:
		UPGRADE_STONE_STARTER:
			return str(stone_interval(copies, RunData.upgrade_count(UPGRADE_ROCKSLIDE)))
		UPGRADE_DENSE_ORE:
			return " / ".join([1, 2, 3].map(func(hits: int) -> String: return str(ore_points(hits, copies))))
		UPGRADE_ROCKSLIDE:
			return str(stone_cap(copies))
	return str(copies)


const SEED_STATUS: Dictionary = {
	UPGRADE_HARVEST: "%s points a hatch now",
	UPGRADE_RICH_SOIL: "%s uncommon / rare",
	UPGRADE_RAINFALL: "%s matches by rarity",
	UPGRADE_BIGGER_GARDEN: "up to %s seeds",
	UPGRADE_SEEDBED: "%s at round start",
	UPGRADE_PERENNIALS: "seeds %s",
}


# The number(s) `copies` of a seed upgrade stand for, for its status line.
static func _seed_value(id: String, copies: int) -> String:
	match id:
		UPGRADE_HARVEST:
			return str(harvest_points(copies, RunData.seed_hatches))
		UPGRADE_RICH_SOIL:
			return " / ".join(rich_odds(copies).map(_pct))
		UPGRADE_RAINFALL:
			return " / ".join(SeedData.TIMERS.values().map(func(base: int) -> String: return str(seed_timer(base, copies))))
		UPGRADE_BIGGER_GARDEN:
			return str(seed_cap(copies))
		UPGRADE_PERENNIALS:
			return "stay"
	return str(copies)


const GLASS_STATUS: Dictionary = {
	UPGRADE_FINE_CRYSTAL: "glass scores ×%s",
	UPGRADE_SHATTERSTORM: "%s a swap",
	UPGRADE_GLASSWORKS: "%s at round start",
}


# The number(s) `copies` of a glass upgrade stand for, for its status line.
static func _glass_value(id: String, copies: int) -> String:
	match id:
		UPGRADE_FINE_CRYSTAL:
			return str(Glass.score_mult(copies)).trim_suffix(".0")
		UPGRADE_SHATTERSTORM:
			return "%d points, %d" % [SHATTERSTORM_POINTS * copies, Glass.shatter_limit(copies)]
		UPGRADE_GLASSWORKS:
			return str(glassworks_glass(copies))
	return str(copies)


static func _starter_value(_id: String, copies: int) -> String:
	var n: int = mini(copies, SUPER_STARTER_MAX_COPIES)
	return "%d %s" % [n, "super" if n == 1 else "supers"]


static func _every(n: int) -> String:
	return "swap" if n <= 1 else "%d swaps" % n


static func _pct(p: float) -> String:
	var pct: float = p * 100.0
	if is_equal_approx(pct, roundf(pct)):
		return "%d%%" % roundi(pct)
	return "%.1f%%" % pct

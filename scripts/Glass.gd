extends RefCounted
class_name Glass

# Glass candy (#122): the numbers and the pure shatter / shard / chain core. Board
# decides which cells a shard may hit and which of them still have a shell; this
# class only picks.

# Cap on shatters per move: one swap, or one consumable use, cascades included
# (owner decision). Shatterstorm raises it: read shatter_limit().
const SHATTERS_PER_MOVE: int = 10
# Shards thrown by one shatter, rolled evenly.
const SHARDS_MIN: int = 1
const SHARDS_MAX: int = 3
# Score multiplier of a glass candy's own tile. Fine Crystal raises it: read score_mult().
const SCORE_MULT: float = 2.0


# What a glass candy scores with `fine` copies of Fine Crystal (#484).
static func score_mult(fine: int) -> float:
	return SCORE_MULT + Upgrades.FINE_CRYSTAL_MULT * maxi(fine, 0)


# Shatters allowed per move with `storm` copies of Shatterstorm (#484).
static func shatter_limit(storm: int) -> int:
	return SHATTERS_PER_MOVE + Upgrades.SHATTERSTORM_LIMIT * clampi(storm, 0, Upgrades.SHATTERSTORM_MAX_COPIES)


static func roll_shards() -> int:
	return randi_range(SHARDS_MIN, SHARDS_MAX)


# Shatter `origins` (glass candies already popping), FIFO. Each shatter throws
# roll() shards at distinct random cells among its 8 neighbours that `is_target`
# accepts; no cell is hit twice and origins are never hit. A shard that picks a
# cell `is_glass` accepts breaks that shell too, which joins the queue. `budget`
# is the shatters left for the move: it is taken up as soon as a shell is certain
# to break, so at 0 shards stop picking glass, and origins past the budget are
# not shattered at all.
# is_target / is_glass: Callable(Vector2i) -> bool. roll: Callable() -> int,
# clamped to SHARDS_MIN..SHARDS_MAX.
# Seekers (#125): extra_shards is added on top of the clamped roll (one per Shard
# Seeker copy, so the total may pass SHARDS_MAX); prefer_glass makes a shard pick
# among the glass cells `is_target` accepts whenever there is one, and any
# target only when there is none.
# Refraction (#484): refracts, Callable(Vector2i) -> bool, is asked once for each cell
# without a shell that a shard picked. On true the cell goes to "refracted" instead of
# "hits": the shard lands, but the candy stays for the caller to turn into glass.
# Returns {"shattered": [cell, ...], "hits": [cell, ...], "refracted": [cell, ...],
# "paths": [[from, to], ...]} with one path per hit or refracted cell.
static func resolve(origins: Array, is_target: Callable, is_glass: Callable,
		budget: int, roll: Callable = Callable(), extra_shards: int = 0,
		prefer_glass: bool = false, refracts: Callable = Callable()) -> Dictionary:
	var shattered: Array = []
	var hits: Array = []
	var refracted: Array = []
	var paths: Array = []
	var taken: Dictionary = {}   # cells no shard may pick
	var queue: Array = []
	for o in origins:
		if taken.has(o):
			continue
		taken[o] = true
		if queue.size() < budget:
			queue.append(o)
	var left: int = budget - queue.size()
	while not queue.is_empty():
		var origin: Vector2i = queue.pop_front()
		shattered.append(origin)
		var shards: int = clampi(int(roll.call()) if roll.is_valid() else roll_shards(),
				SHARDS_MIN, SHARDS_MAX) + maxi(0, extra_shards)
		for _s in range(shards):
			var options: Array = []
			for d in Lightning.DIRS8:
				var n: Vector2i = origin + d
				if not taken.has(n) and is_target.call(n) and (left > 0 or not is_glass.call(n)):
					options.append(n)
			if options.is_empty():
				break
			if prefer_glass:
				var glass_options: Array = options.filter(func(o: Vector2i) -> bool: return is_glass.call(o))
				if not glass_options.is_empty():
					options = glass_options
			var pick: Vector2i = options[randi() % options.size()]
			taken[pick] = true
			paths.append([origin, pick])
			if is_glass.call(pick):
				left -= 1
				queue.append(pick)
			elif refracts.is_valid() and refracts.call(pick):
				refracted.append(pick)
				continue
			hits.append(pick)
	return {"shattered": shattered, "hits": hits, "refracted": refracted, "paths": paths}

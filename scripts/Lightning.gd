extends RefCounted
class_name Lightning

# Chain lightning (#185): the pure random-walk core. Board decides which cells
# are valid targets and which candies are charged; this class only walks.
# #187 (+chain length) and #188 (+forks) change chain_length() / fork_count();
# #189 and #262 reuse resolve() through Board._fire_lightning.

const BASE_CHAIN_LENGTH: int = 3
const BASE_FORKS: int = 1
# Safety cap: lightning pops per swap (per _resolve_cascade call).
const POPS_PER_SWAP_CAP: int = 24
# Charger joker (#186): chance per copy that a refilled candy is charged.
const CHARGE_CHANCE_PER_COPY: float = 0.08

# A bolt may step to any of the 8 neighbours.
const DIRS8: Array[Vector2i] = [
	Vector2i(-1, -1), Vector2i(0, -1), Vector2i(1, -1),
	Vector2i(-1, 0), Vector2i(1, 0),
	Vector2i(-1, 1), Vector2i(0, 1), Vector2i(1, 1),
]


# Hops per bolt: the base 3, +1 per Long Bolt upgrade copy (#187, max 6 copies).
static func chain_length() -> int:
	return Upgrades.chain_hops(RunData.upgrade_count(Upgrades.UPGRADE_CHAIN_LENGTH))


# Bolts per charged pop: the base 1, +1 per Fork upgrade copy (#188, max 4 copies).
static func fork_count() -> int:
	return Upgrades.fork_bolts(RunData.upgrade_count(Upgrades.UPGRADE_FORK))


# Charger (#186): chance a refilled candy is charged. Each copy is its own 8%
# roll; rate_bonus (#189: +0.03 per upgrade copy) is added, clamped to 1.
static func charge_chance(copies: int, rate_bonus: float = 0.0) -> float:
	if copies <= 0 and rate_bonus <= 0.0:
		return 0.0
	var base: float = 1.0 - pow(1.0 - CHARGE_CHANCE_PER_COPY, maxi(copies, 0))
	return clampf(base + rate_bonus, 0.0, 1.0)


# Fire fork-count bolts from every origin (FIFO). Each bolt makes up to
# `chain_len` hops; each hop picks uniformly at random (randi) among the
# neighbours of its current cell that `is_target` accepts and no bolt has hit
# (or started from) yet, pops it (a hit) and moves there. No valid neighbour ends the bolt early.
# A hit cell that `is_charged` accepts joins the queue as a new origin. Every
# hit spends one unit of `budget`; at 0 everything stops.
# is_target / is_charged: Callable(Vector2i) -> bool.
# is_passable (#312, optional): cells a bolt may step through when no neighbour is
# a target: it spends the hop but pops nothing and takes no budget (a blast that
# already covers the origin's whole neighbourhood must not fizzle the bolt). A
# target is always preferred, and a bolt never revisits a cell it passed through.
# Returns {"hits": [cell, ...] in hit order, "paths": [[origin, hop1, ...], ...]}
# with one path per bolt that made at least one hop.
static func resolve(origins: Array, is_target: Callable, is_charged: Callable,
		chain_len: int, forks: int, budget: int, is_passable: Callable = Callable()) -> Dictionary:
	var hits: Array = []
	var paths: Array = []
	# Cells no bolt may step on: every hit so far plus the origins themselves
	# (they are popping already, so a walk never doubles back onto them).
	var hit_set: Dictionary = {}
	for o in origins:
		hit_set[o] = true
	var queue: Array = origins.duplicate()
	var left: int = budget
	while not queue.is_empty() and left > 0:
		var origin: Vector2i = queue.pop_front()
		for _f in range(forks):
			var path: Array = [origin]
			var cur: Vector2i = origin
			var bolt_hit: bool = false
			var passed: Dictionary = {}
			for _h in range(chain_len):
				if left <= 0:
					break
				var options: Array = []
				for d in DIRS8:
					var n: Vector2i = cur + d
					if not hit_set.has(n) and is_target.call(n):
						options.append(n)
				if options.is_empty():
					# No target: step through an already-popping cell (#312), if any.
					if is_passable.is_valid():
						for d in DIRS8:
							var pn: Vector2i = cur + d
							if pn != origin and not passed.has(pn) and not hit_set.has(pn) and is_passable.call(pn):
								options.append(pn)
					if options.is_empty():
						break
					var step: Vector2i = options[randi() % options.size()]
					passed[step] = true
					path.append(step)
					cur = step
					continue
				var pick: Vector2i = options[randi() % options.size()]
				hit_set[pick] = true
				hits.append(pick)
				path.append(pick)
				bolt_hit = true
				left -= 1
				cur = pick
				if is_charged.call(pick):
					queue.append(pick)
			if bolt_hit:
				paths.append(path)
			if left <= 0:
				break
	return {"hits": hits, "paths": paths}

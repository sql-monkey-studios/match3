extends RefCounted
class_name BoardScorer

# Pure scoring formulas. No board state is held here — callers pass in the
# inputs each call. RunData and Items are read directly as autoloads (the
# stacks they report are already global), but no writes happen from this file.

const BASE_SCORE_PER_TILE: int = 10


# Base points of one scored tile: BASE_SCORE_PER_TILE plus Quarry's run-long growth
# (#118). Every place that scores a tile reads this, so the shape, Sweet Spot and glass
# multipliers apply to the Quarry points too.
static func tile_base_points() -> int:
	return BASE_SCORE_PER_TILE + RunData.quarry_bonus(RunData.quarry_stones, RunData.count_joker_copies("quarry"))


# Shape multiplier for a given tile type:
#   1.0 + 0.25 × (count of the type-specific shape-boost item)
#       + 0.05 × (count of global_boost / Sweet Glaze items)
# Applied per-tile when scoring a wave.
# A tile_type < 0 means "no resolved color" (e.g. a wildcard scored outside any
# match group) — these tiles get a neutral 1.0× multiplier with no shape boost,
# but Sweet Glaze still applies since it boosts every tile globally.
static func shape_multiplier(tile_type: int) -> float:
	var global_count: int = RunData.count_permanent("global_boost")
	if tile_type < 0:
		return 1.0 + float(global_count) * 0.05
	var id: String = Items.shape_multiplier_id_for_type(tile_type)
	var count: int = RunData.count_permanent(id) if id != "" else 0
	return 1.0 + float(count) * 0.25 + float(global_count) * 0.05


# Sweet Spot: tiles scored in the inner 4×4 of the 8×8 board (x in [2,5],
# y in [2,5]) get +25% per copy, applied multiplicatively to the tile's base
# chip value. Returns the multiplier factor (1.0 if no copies or out of range).
# Inner 4×4 = columns 2-5, rows 2-5 (0-indexed).
static func sweet_spot_mult(cell: Vector2i, copies: int = -1) -> float:
	if copies < 0:   # not handed in by a caller that counted them once
		copies = RunData.count_permanent("sweet_spot")
	if copies == 0:
		return 1.0
	if cell.x >= 2 and cell.x <= 5 and cell.y >= 2 and cell.y <= 5:
		return 1.0 + 0.25 * float(copies)
	return 1.0


# Glass candy (#122): the shell doubles its own tile, per tile like Sweet Spot.
static func glass_mult(tile: Tile) -> float:
	if not tile.is_glass:
		return 1.0
	# Fine Crystal (#484) adds to the glass multiplier per copy.
	return Upgrades.fine_crystal_mult(RunData.upgrade_count(Upgrades.UPGRADE_FINE_CRYSTAL))


# Devotion (#137): a scored candy of a copy's printed color is worth more, any other
# color less. Each copy (`copy_colors`, RunData.joker_copy_colors) applies on its own.
# A scoring_color < 0 (a wildcard outside any group) is neutral; a copy without a color
# or printed in the active Blackout color does nothing.
const DEVOTION_ON_MULT: float = 1.25    # @balance
const DEVOTION_OFF_MULT: float = 0.9    # @balance
static func devotion_mult(scoring_color: int, copy_colors: Array, blackout_color: int) -> float:
	var mult: float = 1.0
	if scoring_color < 0:
		return mult
	for c in copy_colors:
		var color: int = int(c)
		if color < 0 or color == blackout_color:
			continue
		mult *= DEVOTION_ON_MULT if color == scoring_color else DEVOTION_OFF_MULT
	return mult


# Cascade multiplier for the given (virtual) depth:
#   depth 0           → 1.0 (first match of a swap, never bonused)
#   else              → 1 + 0.25 × cascade_bonus_stacks × depth + cascade_flat_bonus()
#                         (Cascade Boost voucher: flat +0.5, additive, no item needed)
#                         + 0.05 × compound_sweetness_copies × min(wave_idx, CAP)
#
# round_mult_lock > 0 is a FLOOR — Multiplier Lock (5+ super effect) snapshots a
# multiplier (see mult_lock_value) and every later wave this round scores at
# max(lock, live multiplier), so the lock can never drag the multiplier down.
#
# compound_sweetness_wave_index: 0-based wave index within the current swap's
# cascade. Wave 0 = no bonus; capped at COMPOUND_SWEETNESS_WAVE_CAP so an
# arbitrarily long cascade can't drive an unbounded multiplier. Cascade Bonus
# and Compound Sweetness contribute INDEPENDENTLY — either alone produces a
# bonus (no early-return when one is zero).
const COMPOUND_SWEETNESS_WAVE_CAP: int = 5
static func cascade_multiplier(cascade_depth: int, round_mult_lock: float, compound_sweetness_wave_index: int = 0) -> float:
	var live: float = _live_cascade_multiplier(cascade_depth, compound_sweetness_wave_index)
	if round_mult_lock > 0.0:
		return maxf(round_mult_lock, live)
	return live


static func _live_cascade_multiplier(cascade_depth: int, compound_sweetness_wave_index: int) -> float:
	if cascade_depth == 0:
		return 1.0
	var base: float = 1.0
	var stacks: int = RunData.count_permanent("cascade_bonus")
	if stacks > 0:
		base += 0.25 * float(stacks) * float(cascade_depth)
	base += RunData.cascade_flat_bonus()
	var cs_copies: int = RunData.count_permanent("compound_sweetness")
	if cs_copies > 0 and compound_sweetness_wave_index > 0:
		var capped_idx: int = mini(compound_sweetness_wave_index, COMPOUND_SWEETNESS_WAVE_CAP)
		base += 0.05 * float(cs_copies) * float(capped_idx)
	return base


# Multiplier Lock (#82): the value snapshotted when the joker activates. Never
# below the live multiplier, and never below a floor that grows with depth, so a
# depth-0 activation locks 1.5x instead of 1.0x.
const MULT_LOCK_FLOOR_BASE: float = 1.5
const MULT_LOCK_FLOOR_PER_DEPTH: float = 0.25
static func mult_lock_value(virtual_depth: int, compound_wave_index: int = 0) -> float:
	var live: float = cascade_multiplier(virtual_depth, 0.0, compound_wave_index)
	return maxf(live, MULT_LOCK_FLOOR_BASE + MULT_LOCK_FLOOR_PER_DEPTH * float(virtual_depth))


# Grizzled (#82): per-wave multiplier = (1 + sqrt(round)/8 floored to 0.1) ^ copies,
# compounded onto `prior` (an earlier Wax / Apprentice replay in the same wave)
# and capped at GRIZZLED_MULT_CAP on the TOTAL.
const GRIZZLED_MULT_CAP: float = 2.0
static func grizzled_factor(round_number: int, copies: int, prior: float = 1.0) -> float:
	var factor: float = 1.0 + sqrt(float(round_number)) / 8.0
	factor = floor(factor * 10.0) / 10.0
	return minf(prior * pow(factor, copies), GRIZZLED_MULT_CAP)


# Risk Taker fires at this many swaps left or fewer (caller subtracts the swap
# that is still in flight).
const RISK_TAKER_MOVES: int = 3
static func risk_taker_active(moves_left: int) -> bool:
	return moves_left <= RISK_TAKER_MOVES


# Joker multiplier bucket (#83): Score Nuke, Dual Match, Lone Wolf, Color Hoarder and
# (#124, run-long, added in Board._score_wave) Glassblower add into one per-wave additive bonus, capped here (at most x4.0 from the bucket).
const JOKER_MULT_BONUS_CAP: float = 3.0
# The wave's additive bucket plus `extra` (run-long growers such as the Glassblower),
# capped at JOKER_MULT_BONUS_CAP together.
static func joker_mult_bucket(wave_bonus: float, extra: float = 0.0) -> float:
	return minf(wave_bonus + extra, JOKER_MULT_BONUS_CAP)


const LONE_WOLF_MULT_BASE: float = 0.5
const LONE_WOLF_MULT_PENALTY: float = 0.1
static func lone_wolf_bonus(other_jokers: int) -> float:
	return maxf(0.0, LONE_WOLF_MULT_BASE - LONE_WOLF_MULT_PENALTY * float(other_jokers))


# Deep Pockets (#148): base points per match group, per copy, scaling with the
# square root of current gold so a hoard helps but never snowballs.
const DEEP_POCKETS_FACTOR: float = 1.5  # @balance
static func deep_pockets_chips(gold: int, copies: int) -> int:
	if gold <= 0 or copies <= 0:
		return 0
	return int(sqrt(float(gold)) * DEEP_POCKETS_FACTOR) * copies


# Edge Case (#130): base points per matched candy on the outer ring, per copy.
const EDGE_POINTS: int = 10
const CORNER_POINTS: int = 30
static func edge_points(cells: Array, copies: int) -> int:
	var total: int = 0
	for c in cells:
		if EffectShapes.is_corner_cell(c):
			total += CORNER_POINTS
		elif EffectShapes.is_edge_cell(c):
			total += EDGE_POINTS
	return total * copies


# Ground Floor (#131): base points per matched candy on the bottom line, per copy.
const GROUND_FLOOR_POINTS: int = 15
static func floor_points(cells: Array, copies: int, direction: String = "down") -> int:
	var n: int = 0
	for c in cells:
		if EffectShapes.is_bottom_line(c, direction):
			n += 1
	return n * GROUND_FLOOR_POINTS * copies


# Hot Cells (#132): base points for `hits` matched candies on hot cells.
# `per_hit` is Upgrades.hot_payout(searing), `copies` the joker copies owned.
static func hot_points(hits: int, copies: int, per_hit: int = Upgrades.HOT_BASE_POINTS) -> int:
	return maxi(hits, 0) * per_hit * maxi(copies, 0)


# Jelly Farmer (#127): base points a wave earns for the jelly layers it peels.
# `normal` layers pay JELLY_FARMER_PEEL_PAY, `boss` layers (put down by the Jelly
# boss) pay JELLY_FARMER_BOSS_PAY, both times the copies owned.
static func jelly_farmer_pay(normal: int, boss: int, copies: int) -> int:
	return (normal * RunData.JELLY_FARMER_PEEL_PAY + boss * RunData.JELLY_FARMER_BOSS_PAY) * copies


# Dual Match fires only on the wave a swap directly caused, with 2+ groups.
static func dual_match_active(cascade_depth: int, group_count: int) -> bool:
	return cascade_depth == 0 and group_count >= 2

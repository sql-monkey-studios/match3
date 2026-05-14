extends RefCounted
class_name BoardScorer

# Pure scoring formulas. No board state is held here — callers pass in the
# inputs each call. RunData and Items are read directly as autoloads (the
# stacks they report are already global), but no writes happen from this file.

const BASE_SCORE_PER_TILE: int = 10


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
static func sweet_spot_mult(cell: Vector2i) -> float:
	var copies: int = RunData.count_permanent("sweet_spot")
	if copies == 0:
		return 1.0
	if cell.x >= 2 and cell.x <= 5 and cell.y >= 2 and cell.y <= 5:
		return 1.0 + 0.25 * float(copies)
	return 1.0


# Cascade multiplier for the given (virtual) depth:
#   depth 0           → 1.0           (first match of a swap, never bonused)
#   no Cascade Bonus  → 1.0
#   else              → 1 + 0.25 × stacks × depth
#
# round_mult_lock > 0 overrides everything — Multiplier Lock (5+ super effect)
# snapshots a wave's multiplier and forces every subsequent wave in the round
# to use that value.
#
# compound_sweetness_wave_index: the 0-based wave index within the current swap's
# cascade. Wave 0 gets no bonus; wave n ≥ 1 gets +5% × copies × n multiplicatively.
# Passed in from Board._resolve_cascade which tracks the index per-swap.
static func cascade_multiplier(cascade_depth: int, round_mult_lock: float, compound_sweetness_wave_index: int = 0) -> float:
	if round_mult_lock > 0.0:
		return round_mult_lock
	if cascade_depth == 0:
		return 1.0
	var stacks: int = RunData.count_permanent("cascade_bonus") + RunData.effective_cascade_bonus_stacks()
	if stacks == 0:
		return 1.0
	var base: float = 1.0 + 0.25 * float(stacks) * float(cascade_depth)
	# Compound Sweetness: each successive wave in the same swap cascade gets
	# +5% per copy per wave index. Wave 0 = first wave of a cascade (no bonus).
	# Distinct from Cascade Bonus depth-scaling — both can apply simultaneously.
	var cs_copies: int = RunData.count_permanent("compound_sweetness")
	if cs_copies > 0 and compound_sweetness_wave_index > 0:
		base += 0.05 * float(cs_copies) * float(compound_sweetness_wave_index)
	return base

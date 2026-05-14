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


# Cascade multiplier for the given (virtual) depth:
#   depth 0           → 1.0           (first match of a swap, never bonused)
#   no Cascade Bonus  → 1.0
#   else              → 1 + 0.25 × stacks × depth
#
# round_mult_lock > 0 overrides everything — Multiplier Lock (5+ super effect)
# snapshots a wave's multiplier and forces every subsequent wave in the round
# to use that value.
static func cascade_multiplier(cascade_depth: int, round_mult_lock: float) -> float:
	if round_mult_lock > 0.0:
		return round_mult_lock
	if cascade_depth == 0:
		return 1.0
	var stacks: int = RunData.count_permanent("cascade_bonus") + RunData.effective_cascade_bonus_stacks()
	if stacks == 0:
		return 1.0
	return 1.0 + 0.25 * float(stacks) * float(cascade_depth)

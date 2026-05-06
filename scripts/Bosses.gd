extends RefCounted
class_name Bosses

# Static catalog of boss modifiers. Each ante's final round rolls one of these.
# Each entry:
#   id              — unique string key used in RunData.current_boss_id
#   name            — display name shown in the boss banner
#   description     — one-liner describing the penalty
#   modifier_type   — dispatch key for Main._apply_boss_modifier()

# Boss ID constants — used as discriminators in RunData.current_boss_id and
# checked across Main / BombDefuseZone / DebugMenu. Reference these instead
# of raw strings so a typo fails at parse time.
const BOSS_GOLD_DRAIN:     String = "gold_drain"
const BOSS_TIGHT_DEADLINE: String = "tight_deadline"
const BOSS_BLACKOUT:       String = "blackout"
const BOSS_BOMB_TILES:     String = "bomb_tiles"

# Memoization — see Items.gd for the full contract. Catalog is immutable;
# returned array and dicts are shared references. DO NOT mutate.
static var _cached_catalog: Array = []
static var _cached_by_id: Dictionary = {}


static func catalog() -> Array:
	if _cached_catalog.is_empty():
		_cached_catalog = _build_catalog()
		for boss in _cached_catalog:
			_cached_by_id[boss.id] = boss
	return _cached_catalog


static func _build_catalog() -> Array:
	var list: Array = []
	list.append({
		"id": BOSS_GOLD_DRAIN,
		"name": "Gold Drain",
		"description": "Every swap costs 5g. Swaps are free if you have no gold.",
		"modifier_type": BOSS_GOLD_DRAIN,
	})
	list.append({
		"id": BOSS_TIGHT_DEADLINE,
		"name": "Tight Deadline",
		"description": "You start with only 12 swaps this round.",
		"modifier_type": BOSS_TIGHT_DEADLINE,
	})
	list.append({
		"id": BOSS_BLACKOUT,
		"name": "Blackout",
		"description": "One candy color is removed from the board and cannot be matched.",
		"modifier_type": BOSS_BLACKOUT,
	})
	list.append({
		"id": BOSS_BOMB_TILES,
		"name": "Minefield",
		"description": "Bombs drop onto the board every few swaps. Let them reach the bottom to defuse them — or lose swaps when they detonate.",
		"modifier_type": BOSS_BOMB_TILES,
	})
	return list


static func by_id(id: String) -> Dictionary:
	catalog()
	return _cached_by_id.get(id, {})

extends RefCounted
class_name Bosses

# Static catalog of boss modifiers. Each ante's final round rolls one of these.
# Each entry:
#   id              — unique string key used in RunData.current_boss_id
#   name            — display name shown in the boss banner
#   description     — one-liner describing the penalty
#   modifier_type   — dispatch key for Main._apply_boss_modifier()

static func catalog() -> Array:
	var list: Array = []
	list.append({
		"id": "gold_drain",
		"name": "Gold Drain",
		"description": "Every swap costs 5g. Swaps are free if you have no gold.",
		"modifier_type": "gold_drain",
	})
	list.append({
		"id": "tight_deadline",
		"name": "Tight Deadline",
		"description": "You start with only 12 swaps this round.",
		"modifier_type": "tight_deadline",
	})
	list.append({
		"id": "blackout",
		"name": "Blackout",
		"description": "One candy color is removed from the board and cannot be matched.",
		"modifier_type": "blackout",
	})
	list.append({
		"id": "bomb_tiles",
		"name": "Minefield",
		"description": "Bombs drop onto the board every few swaps. Let them reach the bottom to defuse them — or lose swaps when they detonate.",
		"modifier_type": "bomb_tiles",
	})
	return list


static func by_id(id: String) -> Dictionary:
	for boss in catalog():
		if boss.id == id:
			return boss
	return {}

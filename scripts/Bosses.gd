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
const BOSS_SPREADING_CC:         String = "spreading_cc"
const BOSS_SPREADING_CC_ENDLESS: String = "spreading_cc_endless"
const BOSS_GRAVITY_SHIFT:        String = "gravity_shift"
const BOSS_MULTI_DEBUFF:         String = "multi_debuff"
const BOSS_JELLY:                String = "jelly_boss"
const BOSS_WAVE:                 String = "wave"

# Bosses listed here are eligible only after the base 8 antes have been beaten
# (endless mode). RunData._roll_boss filters them out for ante <= 8.
const ENDLESS_ONLY: Array = [BOSS_MULTI_DEBUFF, BOSS_SPREADING_CC_ENDLESS]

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
		"description": "Every swap costs 5" + CoinGlyph.CHAR + " (50" + CoinGlyph.CHAR + " max per round). Swaps are free if you have no gold.",
		"modifier_type": BOSS_GOLD_DRAIN,
	})
	list.append({
		"id": BOSS_TIGHT_DEADLINE,
		"name": "Tight Deadline",
		"description": "Reduced swap budget this round: max(8, 13 - ante). 12 at ante 1, dropping by 1 per ante to a floor of 8.",
		"modifier_type": BOSS_TIGHT_DEADLINE,
	})
	list.append({
		"id": BOSS_BLACKOUT,
		"name": "Blackout",
		"description": "One candy color is removed from the board and cannot be matched. Tiles of that color clear when they fall into the green zone at the bottom: 2 rows in antes 1-4, 1 row after that.",
		"modifier_type": BOSS_BLACKOUT,
	})
	list.append({
		"id": BOSS_BOMB_TILES,
		"name": "Minefield",
		"description": "Bombs drop onto the board every few swaps. Let them reach the bottom to defuse them — or lose swaps when they detonate.",
		"modifier_type": BOSS_BOMB_TILES,
	})
	list.append({
		"id": BOSS_SPREADING_CC,
		"name": "Spreading Cotton Candy",
		"description": "Win condition is forced to Cotton Candy. Every 3 swap-initiated match groups, a random tile turns into cotton candy — and your target grows with it. (Cascading follow-ups don't count.)",
		"modifier_type": BOSS_SPREADING_CC,
	})
	list.append({
		"id": BOSS_SPREADING_CC_ENDLESS,
		"name": "Spreading Cotton Candy+",
		"description": "Endless only. Win condition forced to Cotton Candy. Every 3 match groups — INCLUDING cascades — a random tile turns into cotton candy and the target grows with it.",
		"modifier_type": BOSS_SPREADING_CC_ENDLESS,
	})
	list.append({
		"id": BOSS_GRAVITY_SHIFT,
		"name": "Gravity Shift",
		"description": "Gravity randomly falls in one of four cardinal directions each swap. No two swaps are alike.",
		"modifier_type": BOSS_GRAVITY_SHIFT,
	})
	list.append({
		"id": BOSS_MULTI_DEBUFF,
		"name": "Multi-Debuff",
		"description": "Endless only. Three modifiers stacked: 8 swaps to start, one color blacked out, and 5" + CoinGlyph.CHAR + " drained per swap.",
		"modifier_type": BOSS_MULTI_DEBUFF,
	})
	list.append({
		"id": BOSS_JELLY,
		"name": "Layered Jelly",
		"description": "Win condition is forced to Jelly. Jelly cells start with 2 layers each (3 from ante 2 on) — every match on a jelly cell peels one layer.",
		"modifier_type": BOSS_JELLY,
	})
	list.append({
		"id": BOSS_WAVE,
		"name": "Drought",
		"description": "New tiles stop falling. Earn a refill every few tiles cleared — starting threshold scales with ante (4 / 5 / 6 at antes 1 / 2 / 3+), climbs by 2 per refill. Tiles bank across swaps.",
		"modifier_type": BOSS_WAVE,
	})
	return list


static func by_id(id: String) -> Dictionary:
	catalog()
	return _cached_by_id.get(id, {})


static func is_endless_only(id: String) -> bool:
	return ENDLESS_ONLY.has(id)


# Hover text for the "Ante N ..." header label in the shop and during a level
# (#326): names the ante's boss and what it does. Empty when there is no boss.
# `cleared` marks the post-boss shop, where that boss is already beaten.
static func ante_tooltip(id: String, ante: int, cleared: bool = false) -> String:
	var boss: Dictionary = by_id(id)
	if boss.is_empty():
		return ""
	var head: String = "Ante %d boss: %s" % [ante, boss.get("name", "")]
	if cleared:
		head += " (defeated)"
	return "%s
%s" % [head, boss.get("description", "")]

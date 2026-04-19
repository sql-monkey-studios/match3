extends Node

# Persistent run state — autoloaded as "RunData" in project.godot so every
# scene (Main, Shop, future Game Over screen) reads/writes the same instance.
#
# Contents:
#   gold              — currency, persists across rounds, earned in-round
#                       and at round end, spent in the shop.
#   round_number      — 1-based current round. Bumped by Shop when the
#                       player starts the next round.
#   permanent_items   — stacking modifiers (cascade_bonus, shape mults).
#                       Listed as item IDs; duplicates allowed for stacking.
#   consumables       — in-round one-shot items (e.g. score_burst). Listed
#                       as item IDs; removed on use.
#   pending_bonus_moves — granted by "Extra Turns" purchase, applied to the
#                       NEXT round's starting moves, then cleared.
#   joker_slots       — array of joker IDs in player-facing slot order.
#                       Capped at JOKER_SLOT_LIMIT. Order matters: slot 0 is
#                       the first card shown in the HUD, slot N is the last.
#
# Item catalog lives in scripts/Items.gd. Joker catalog lives in
# scripts/Jokers.gd. Only IDs are stored here.

const BASE_TARGET_SCORE: int = 500
const TARGET_SCORE_PER_ROUND: int = 200
const STARTING_MOVES: int = 20
const JOKER_SLOT_LIMIT: int = 5

var gold: int = 0
var round_number: int = 1
var permanent_items: Array = []
var consumables: Array = []
var pending_bonus_moves: int = 0
var joker_slots: Array = []


func _ready() -> void:
	randomize()


# --- Run lifecycle ----------------------------------------------------------

func start_new_run() -> void:
	gold = 0
	round_number = 1
	permanent_items.clear()
	consumables.clear()
	pending_bonus_moves = 0
	joker_slots.clear()


func advance_round() -> void:
	round_number += 1


# --- Derived values ---------------------------------------------------------

func get_target_score() -> int:
	return BASE_TARGET_SCORE + (round_number - 1) * TARGET_SCORE_PER_ROUND


func get_starting_moves() -> int:
	return STARTING_MOVES + pending_bonus_moves


# Called by Main at round start so the Extra Turns bonus only applies once.
func consume_pending_bonus_moves() -> void:
	pending_bonus_moves = 0


# --- Gold -------------------------------------------------------------------

func add_gold(amount: int) -> void:
	gold += amount


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	return true


# --- Items ------------------------------------------------------------------

func count_permanent(item_id: String) -> int:
	var n: int = 0
	for x in permanent_items:
		if x == item_id:
			n += 1
	return n


func count_consumable(item_id: String) -> int:
	var n: int = 0
	for x in consumables:
		if x == item_id:
			n += 1
	return n


# Remove one copy of a consumable by id. Returns true if one was consumed.
func consume(item_id: String) -> bool:
	var idx: int = consumables.find(item_id)
	if idx < 0:
		return false
	consumables.remove_at(idx)
	return true


# Apply a purchase: mutates the appropriate bucket based on the item's
# category field. Called by the shop after gold is successfully spent.
#
# Categories (items):
#   instant     — effect fires once right now (Extra Turns → pending moves).
#   consumable  — stored for in-round use (Score Burst).
#   permanent   — stored for Board to apply on every match (Cascade Bonus,
#                 Shape Multipliers). Stacks.
#
# Jokers (dicts with is_joker == true) are appended to joker_slots via
# add_joker(). Shop must pre-check has_joker_slot_available() before buying.
func apply_purchase(item: Dictionary) -> void:
	if item.get("is_joker", false):
		add_joker(item.id)
		return
	var category: String = item.get("category", "")
	var effect: String = item.get("effect", "")
	match category:
		"instant":
			if effect == "extra_turns":
				pending_bonus_moves += 5
		"consumable":
			consumables.append(item.id)
		"permanent":
			permanent_items.append(item.id)


# --- Jokers -----------------------------------------------------------------

# Is there room for another joker in the player's slots?
func has_joker_slot_available() -> bool:
	return joker_slots.size() < JOKER_SLOT_LIMIT


# Append a joker to the slots, then re-sort by category rarity.
# Shop is expected to check has_joker_slot_available() before calling.
func add_joker(joker_id: String) -> bool:
	if not has_joker_slot_available():
		return false
	joker_slots.append(joker_id)
	_sort_joker_slots()
	return true


# Sort joker_slots by category display order (left → right in HUD):
# passive → on_match → shape_square → shape_4 → shape_intersection → shape_5
func _sort_joker_slots() -> void:
	var order: Dictionary = {
		"passive": 0,
		"on_match": 1,
		"shape_square": 2,
		"shape_4": 3,
		"shape_intersection": 4,
		"shape_5": 5,
	}
	joker_slots.sort_custom(func(a: String, b: String) -> bool:
		var ca: int = order.get(Jokers.by_id(a).get("category", ""), 99)
		var cb: int = order.get(Jokers.by_id(b).get("category", ""), 99)
		return ca < cb
	)


# Remove the joker at the given slot index without refunding gold. Used
# for internal cleanup (e.g. if a joker is forcibly removed by some effect).
func remove_joker_at(index: int) -> bool:
	if index < 0 or index >= joker_slots.size():
		return false
	joker_slots.remove_at(index)
	return true


# Sell the joker at the given slot index. Refunds its sell_price to gold
# and clears the slot. Returns the gold refunded, or 0 on failure.
# Selling is legal mid-round — caller (Main) just needs to refresh the HUD.
func sell_joker_at(index: int) -> int:
	if index < 0 or index >= joker_slots.size():
		return 0
	var jid: String = joker_slots[index]
	var joker: Dictionary = Jokers.by_id(jid)
	var refund: int = int(joker.get("sell_price", 0))
	joker_slots.remove_at(index)
	add_gold(refund)
	return refund


# Does the player own at least one joker in the given shape category?
# Board uses this to gate super candy spawning (and the square-match
# existence rule specifically: no square joker → square matches don't exist).
func has_joker_for_shape(shape_category: String) -> bool:
	for jid in joker_slots:
		var j: Dictionary = Jokers.by_id(jid)
		if j.get("category", "") == shape_category:
			return true
	return false


# Returns all joker dicts in a given shape category, in slot order.
# Used by Board when spawning a super candy to collect the effect list.
func get_jokers_for_shape(shape_category: String) -> Array:
	return get_jokers_for_category(shape_category)


# Generic: all jokers in any category (including "on_match" / "passive").
func get_jokers_for_category(category: String) -> Array:
	var out: Array = []
	for jid in joker_slots:
		var j: Dictionary = Jokers.by_id(jid)
		if j.get("category", "") == category:
			out.append(j)
	return out


# Summary of owned permanent items for HUD display. Returns a list of
# strings showing each item's current effective multiplier, sorted by name.
#   Shape boosts:   "Circle Boost ×1.25"  (1 + count * 0.25)
#   Cascade Bonus:  "Cascade Bonus +0.25×/cascade" (per stack, per cascade depth)
func owned_permanents_summary() -> Array:
	var counts: Dictionary = {}
	for id in permanent_items:
		counts[id] = counts.get(id, 0) + 1
	var names: Array = []
	for id in counts.keys():
		var item: Dictionary = Items.by_id(id)
		var label: String = item.get("name", id)
		var c: int = counts[id]
		var effect: String = item.get("effect", "")
		if effect == "shape_multiplier":
			var mult: float = 1.0 + float(c) * 0.25
			names.append("%s ×%.2f" % [label, mult])
		elif effect == "cascade_multiplier":
			var increment: float = float(c) * 0.25
			names.append("%s +%.2f×/cascade" % [label, increment])
		else:
			if c > 1:
				names.append("%s ×%d" % [label, c])
			else:
				names.append(label)
	names.sort()
	return names

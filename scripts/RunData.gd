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
#
# Item catalog lives in scripts/Items.gd. Only IDs are stored here.

const BASE_TARGET_SCORE: int = 500
const TARGET_SCORE_PER_ROUND: int = 200
const STARTING_MOVES: int = 20

var gold: int = 0
var round_number: int = 1
var permanent_items: Array = []
var consumables: Array = []
var pending_bonus_moves: int = 0


func _ready() -> void:
	randomize()


# --- Run lifecycle ----------------------------------------------------------

func start_new_run() -> void:
	gold = 0
	round_number = 1
	permanent_items.clear()
	consumables.clear()
	pending_bonus_moves = 0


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
# Categories:
#   instant     — effect fires once right now (Extra Turns → pending moves).
#   consumable  — stored for in-round use (Score Burst).
#   permanent   — stored for Board to apply on every match (Cascade Bonus,
#                 Shape Multipliers). Stacks.
func apply_purchase(item: Dictionary) -> void:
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

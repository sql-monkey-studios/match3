extends RefCounted
class_name Vouchers

# Static catalog of vouchers. One voucher slot appears in the shop after
# beating a boss round. Vouchers are run-long permanent upgrades — they
# persist in RunData.purchased_vouchers for the entire run.
#
# Each entry:
#   id          — unique string key (also stored in purchased_vouchers)
#   name        — display name
#   description — one-liner shown on the voucher card
#   cost        — gold price
#   effect      — dispatch key used in RunData.apply_purchase() / effect sites
#   is_voucher  — always true (distinguishes from items/jokers in shop pool)

static func catalog() -> Array:
	var list: Array = []
	list.append({
		"id": "extra_joker_slot",
		"name": "Extra Joker Slot",
		"description": "Adds one additional joker slot for the rest of this run.",
		"cost": 0,
		"category": "voucher",
		"effect": "extra_joker_slot",
		"is_voucher": true,
	})
	list.append({
		"id": "half_price_rerolls",
		"name": "Half-Price Rerolls",
		"description": "Shop reroll costs are halved for the rest of this run.",
		"cost": 0,
		"category": "voucher",
		"effect": "half_price_rerolls",
		"is_voucher": true,
	})
	list.append({
		"id": "raised_interest_cap",
		"name": "Raised Interest Cap",
		"description": "Gold interest cap raised from 50g to 100g per round.",
		"cost": 0,
		"category": "voucher",
		"effect": "raised_interest_cap",
		"is_voucher": true,
	})
	return list


static func by_id(id: String) -> Dictionary:
	for v in catalog():
		if v.id == id:
			return v
	return {}


# Returns vouchers not yet purchased this run.
static func available(purchased: Array) -> Array:
	var out: Array = []
	for v in catalog():
		if not purchased.has(v.id):
			out.append(v)
	return out

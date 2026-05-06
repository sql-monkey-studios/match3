extends RefCounted
class_name Vouchers

# Static catalog of vouchers. One voucher slot appears in every shop. The
# offered voucher is rolled once per ante (stored in RunData.ante_voucher_id)
# and stays the same across all 3 shops in that ante — re-rolling happens
# when the next ante begins. Vouchers cost gold to purchase and persist in
# RunData.purchased_vouchers for the entire run.
#
# Each entry:
#   id          — unique string key (also stored in purchased_vouchers)
#   name        — display name
#   description — one-liner shown on the voucher card
#   cost        — gold price
#   effect      — dispatch key used in RunData.apply_purchase() / effect sites
#   is_voucher  — always true (distinguishes from items/jokers in shop pool)

# Voucher ID constants — used as discriminators in RunData.purchased_vouchers
# and dispatch keys in apply_purchase. Reference these instead of raw strings
# so a typo fails at parse time.
const VOUCHER_EXTRA_JOKER_SLOT:    String = "extra_joker_slot"
const VOUCHER_HALF_PRICE_REROLLS:  String = "half_price_rerolls"
const VOUCHER_RAISED_INTEREST_CAP: String = "raised_interest_cap"

# Memoization — see Items.gd for the full contract. Catalog is immutable;
# returned array and dicts are shared references. DO NOT mutate.
static var _cached_catalog: Array = []
static var _cached_by_id: Dictionary = {}


static func catalog() -> Array:
	if _cached_catalog.is_empty():
		_cached_catalog = _build_catalog()
		for v in _cached_catalog:
			_cached_by_id[v.id] = v
	return _cached_catalog


static func _build_catalog() -> Array:
	var list: Array = []
	list.append({
		"id": VOUCHER_EXTRA_JOKER_SLOT,
		"name": "Extra Joker Slot",
		"description": "Adds one additional joker slot for the rest of this run.",
		"cost": 175,
		"category": "voucher",
		"effect": VOUCHER_EXTRA_JOKER_SLOT,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_HALF_PRICE_REROLLS,
		"name": "Half-Price Rerolls",
		"description": "Shop reroll costs are halved for the rest of this run.",
		"cost": 125,
		"category": "voucher",
		"effect": VOUCHER_HALF_PRICE_REROLLS,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_RAISED_INTEREST_CAP,
		"name": "Raised Interest Cap",
		"description": "Gold interest cap raised from 50g to 100g per round.",
		"cost": 150,
		"category": "voucher",
		"effect": VOUCHER_RAISED_INTEREST_CAP,
		"is_voucher": true,
	})
	return list


static func by_id(id: String) -> Dictionary:
	catalog()
	return _cached_by_id.get(id, {})


# Returns vouchers not yet purchased this run. Fresh array, but dicts inside
# are shared cache references — read-only.
static func available(purchased: Array) -> Array:
	var out: Array = []
	for v in catalog():
		if not purchased.has(v.id):
			out.append(v)
	return out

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

# --- Voucher pack constants (scaffolded 2026-05-13, catalog entries pending) ---
# These IDs are pre-declared so RunData helpers + cross-file checks can reference
# them. Catalog entries (the actual dicts in _build_catalog) are added by the
# voucher-pack PRs — until then, by_id() returns {} for these IDs which is safe
# (purchased_vouchers.has() still works, and the offer pool can't surface them).
# See IMPLEMENTATION_PLAN.md for ownership.

# Tommy's voucher pack
const VOUCHER_STABLE_REROLLS:    String = "stable_rerolls"
const VOUCHER_RARE_MAGNET:       String = "rare_magnet"
const VOUCHER_NEGATIVE_MIRROR:   String = "negative_mirror"
const VOUCHER_GENEROUS_PENSION:  String = "generous_pension"
const VOUCHER_PAWN_SHOP:         String = "pawn_shop"
const VOUCHER_BRANCHING_PATH:    String = "branching_path"
const VOUCHER_STEADY_HAND:       String = "steady_hand"
const VOUCHER_MODEST_GOALS:      String = "modest_goals"
const VOUCHER_CASCADE_BOOST:     String = "cascade_boost"
const VOUCHER_SHAPE_LIBRARY:     String = "shape_library"
const VOUCHER_LUCKY_SPAWN:       String = "lucky_spawn"
const VOUCHER_ANTE_STIPEND:      String = "ante_stipend"
const VOUCHER_SKIP_INSURANCE:    String = "skip_insurance"

# Austin's voucher pack
const VOUCHER_CRYSTAL_BALL:      String = "crystal_ball"
const VOUCHER_FORESIGHT_PERMIT:  String = "foresight_permit"
const VOUCHER_BARGAIN_HUNTER:    String = "bargain_hunter"
const VOUCHER_COMPOUND_INTEREST: String = "compound_interest"
const VOUCHER_ENDOWMENT:         String = "endowment"
const VOUCHER_WIDER_SELECTION:   String = "wider_selection"
const VOUCHER_FREE_REROLL:       String = "free_reroll"
const VOUCHER_QUICK_HANDS:       String = "quick_hands"
const VOUCHER_SAVING_GRACE:      String = "saving_grace"
const VOUCHER_SKIP_TOKEN:        String = "skip_token"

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
		"description": "Gold interest cap raised from 50" + CoinGlyph.CHAR + " to 100" + CoinGlyph.CHAR + " per round.",
		"cost": 150,
		"category": "voucher",
		"effect": VOUCHER_RAISED_INTEREST_CAP,
		"is_voucher": true,
	})
	# --- Tommy's voucher pack ---
	list.append({
		"id": VOUCHER_STABLE_REROLLS,
		"name": "Stable Rerolls",
		"description": "Shop rerolls no longer escalate within a visit. Every reroll costs the current ante's base amount.",
		"cost": 150,
		"category": "voucher",
		"effect": VOUCHER_STABLE_REROLLS,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_RARE_MAGNET,
		"name": "Rare Magnet",
		"description": "Rare items and jokers are twice as likely to appear in the shop.",
		"cost": 175,
		"category": "voucher",
		"effect": VOUCHER_RARE_MAGNET,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_NEGATIVE_MIRROR,
		"name": "Negative Mirror",
		"description": "Negative jokers appear in the shop twice as often.",
		"cost": 175,
		"category": "voucher",
		"effect": VOUCHER_NEGATIVE_MIRROR,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_GENEROUS_PENSION,
		"name": "Generous Pension",
		"description": "Each leftover swap at round end pays +2" + CoinGlyph.CHAR + " bonus.",
		"cost": 150,
		"category": "voucher",
		"effect": VOUCHER_GENEROUS_PENSION,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_PAWN_SHOP,
		"name": "Pawn Shop",
		"description": "Selling jokers refunds 75% of cost instead of 50%.",
		"cost": 150,
		"category": "voucher",
		"effect": VOUCHER_PAWN_SHOP,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_BRANCHING_PATH,
		"name": "Branching Path",
		"description": "The goal selection screen shows 3 choices instead of 2.",
		"cost": 125,
		"category": "voucher",
		"effect": VOUCHER_BRANCHING_PATH,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_STEADY_HAND,
		"name": "Steady Hand",
		"description": "Win condition targets no longer scale up the more you pick the same type.",
		"cost": 175,
		"category": "voucher",
		"effect": VOUCHER_STEADY_HAND,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_MODEST_GOALS,
		"name": "Modest Goals",
		"description": "All win condition targets are reduced by 10%.",
		"cost": 300,
		"category": "voucher",
		"effect": VOUCHER_MODEST_GOALS,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_CASCADE_BOOST,
		"name": "Cascade Boost",
		"description": "Every cascade wave after the first scores +0.5x, even without Cascade Bonus. Stacks with it.",
		"cost": 150,
		"category": "voucher",
		"effect": VOUCHER_CASCADE_BOOST,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_SHAPE_LIBRARY,
		"name": "Shape Library",
		"description": "Shape Boost and Spawn Tilt items cost half price.",
		"cost": 125,
		"category": "voucher",
		"effect": VOUCHER_SHAPE_LIBRARY,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_LUCKY_SPAWN,
		"name": "Lucky Spawn",
		"description": "Each tile that spawns has a chance to be shiny, even without Shiny Candy.",
		"cost": 100,
		"category": "voucher",
		"effect": VOUCHER_LUCKY_SPAWN,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_ANTE_STIPEND,
		"name": "Ante Stipend",
		"description": "At the start of each new ante, receive one random common item for free.",
		"cost": 125,
		"category": "voucher",
		"effect": VOUCHER_ANTE_STIPEND,
		"is_voucher": true,
	})
	# --- Austin's voucher pack ---
	list.append({
		"id": VOUCHER_CRYSTAL_BALL,
		"name": "Crystal Ball",
		"description": "Once per run, reroll the current ante's boss from the Shop (before the boss round starts).",
		"cost": 150,
		"category": "voucher",
		"effect": VOUCHER_CRYSTAL_BALL,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_FORESIGHT_PERMIT,
		"name": "Foresight Permit",
		"description": "Once per round, swap the optional challenge you are offered for a different one.",
		"cost": 100,  # @balance
		"category": "voucher",
		"effect": VOUCHER_FORESIGHT_PERMIT,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_BARGAIN_HUNTER,
		"name": "Bargain Hunter",
		"description": "All shop items and jokers cost 25% less. Vouchers excluded.",
		"cost": 175,
		"category": "voucher",
		"effect": VOUCHER_BARGAIN_HUNTER,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_COMPOUND_INTEREST,
		"name": "Compound Interest",
		"description": "Interest pays 1" + CoinGlyph.CHAR + " per 4" + CoinGlyph.CHAR + " held instead of 1" + CoinGlyph.CHAR + " per 5" + CoinGlyph.CHAR + ".",
		"cost": 150,
		"category": "voucher",
		"effect": VOUCHER_COMPOUND_INTEREST,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_ENDOWMENT,
		"name": "Endowment",
		"description": "Gain 20" + CoinGlyph.CHAR + " at the start of every round.",
		"cost": 325,
		"category": "voucher",
		"effect": VOUCHER_ENDOWMENT,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_FREE_REROLL,
		"name": "Free Reroll",
		"description": "The first reroll in each shop visit is free.",
		"cost": 75,
		"category": "voucher",
		"effect": VOUCHER_FREE_REROLL,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_QUICK_HANDS,
		"name": "Quick Hands",
		"description": "The first swap of every round doesn't consume a swap.",
		"cost": 125,
		"category": "voucher",
		"effect": VOUCHER_QUICK_HANDS,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_SAVING_GRACE,
		"name": "Saving Grace",
		"description": "Once per run, when you would lose a round, instead gain +3 swaps and keep playing.",
		"cost": 200,
		"category": "voucher",
		"effect": VOUCHER_SAVING_GRACE,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_SKIP_TOKEN,
		"name": "Skip Token",
		"description": "Once per ante, skip a non-boss round — auto-clears at the target score with no leftover gold.",
		"cost": 150,
		"category": "voucher",
		"effect": VOUCHER_SKIP_TOKEN,
		"is_voucher": true,
	})
	list.append({
		"id": VOUCHER_WIDER_SELECTION,
		"name": "Wider Selection",
		"description": "Shops offer 4 items instead of 3.",
		"cost": 150,
		"category": "voucher",
		"effect": VOUCHER_WIDER_SELECTION,
		"is_voucher": true,
	})
	return list


static func by_id(id: String) -> Dictionary:
	catalog()
	return _cached_by_id.get(id, {})


# Vouchers kept in the catalog (old saves, Board checks) but never offered.
const NOT_OFFERED: Array = [VOUCHER_LUCKY_SPAWN, VOUCHER_STEADY_HAND]

# Returns vouchers not yet purchased this run. Fresh array, but dicts inside
# are shared cache references — read-only.
static func available(purchased: Array) -> Array:
	var out: Array = []
	for v in catalog():
		if not purchased.has(v.id) and not NOT_OFFERED.has(v.id):
			out.append(v)
	return out

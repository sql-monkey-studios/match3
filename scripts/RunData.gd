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
#   joker_colors      — the candy color printed on each joker copy (#135), one
#                       int per slot in the same order; -1 = none.
#
# Item catalog lives in scripts/Items.gd. Joker catalog lives in
# scripts/Jokers.gd. Only IDs are stored here.

# Build version, shown on the start menu and sent with feedback and call state.
# VERSION_SERIES is changed by hand for a big release. VERSION_BUILD stays "dev"
# in the repo: tools/stamp_version.sh writes the Deploy workflow's run number just
# before each export, so no PR edits it (#435).
const VERSION_SERIES: String = "0.0"
const VERSION_BUILD: String = "dev"
const VERSION: String = VERSION_SERIES + "." + VERSION_BUILD

const DEBUG_MENU_ENABLED: bool = true

# Multiplier applied to swap / pop / fall / refill tween durations. 1.0 = normal,
# 2.0 = half-speed (longer animations, easier to watch cascades for debugging),
# 0.5 = double-speed. Runtime-only (not persisted). Set via DebugMenu.
var animation_speed_multiplier: float = 1.0

const ROUNDS_PER_ANTE: int = 3
# #388: 16 base swaps (was 20) and a steeper early curve (targets were 334, 600,
# 1100, 1900, 3300, 5700, 9700, 16000)
const ANTE_BASE_TARGETS: Array = [400, 900, 1600, 2700, 4300, 6500, 10000, 16000]
const STARTING_MOVES: int = 16
# Only for continuing a round saved before #388, which did not store its goal.
const PRE_388_ANTE_BASE_TARGETS: Array = [334, 600, 1100, 1900, 3300, 5700, 9700, 16000]
const JOKER_SLOT_LIMIT: int = 5
const BASE_TARGET_COLOR_TILES: int = 18
const TARGET_COLOR_TILES_PER_ANTE: int = 3
const BASE_COTTON_CANDY_COUNT: int = 8
const COTTON_CANDY_PER_ANTE: int = 1
const BASE_JELLY_COUNT: int = 12
const JELLY_PER_ANTE: int = 2
const JELLY_LAYERS_DEFAULT: int = 1
# Layers per jelly cell during the Layered Jelly boss. Each layer requires one
# match-clear on that cell to peel. Total target = boss_jelly_cells * layers.
# Cap at ante 2+; ante 1 uses 2 layers so the boss isn't crushing before the
# player has any jokers — see jelly_boss_layers_for_ante() below.
const JELLY_LAYERS_BOSS: int = 3

static func jelly_boss_layers_for_ante(ante: int) -> int:
	return clampi(ante, 2, JELLY_LAYERS_BOSS)


# Jelly Farmer (#127): a cell holds at most JELLY_MAX_LAYERS layers; each match
# group rolls JELLY_FARMER_LAY_CHANCE per copy to lay one under its cells; every
# layer a wave peels pays JELLY_FARMER_PEEL_PAY base points per copy, or
# JELLY_FARMER_BOSS_PAY for a layer the Jelly boss put down.
const JELLY_MAX_LAYERS: int = 3
const JELLY_FARMER_LAY_CHANCE: float = 0.25
const JELLY_FARMER_PEEL_PAY: int = 25
const JELLY_FARMER_BOSS_PAY: int = 10

# Orchard Keeper (#114): every seed hatched while it is owned adds 1 to
# orchard_hatches (run-long); each round win pays gold per hatch, per copy.
const ORCHARD_KEEPER_GOLD_PER_HATCH: int = 3  # @balance: owner decision via #114 (no cap)


# Stonemason (#117): each copy rolls STONEMASON_CHANCE_PER_COPY per refilled candy to
# make it a stone, while fewer than STONEMASON_STONE_CAP stones are on the board. A new
# stone takes 1 hit (60%), 2 hits (30%) or 3 hits (10%): one joker, random toughness
# weighted to the weak ones (owner decision via #117).
const STONEMASON_CHANCE_PER_COPY: float = 0.10  # @balance: placeholder, tune after playtest
const STONEMASON_STONE_CAP: int = 4             # @balance: placeholder; read it through Upgrades.stone_cap (Rockslide)
const STONEMASON_HP_WEIGHTS: Array = [60, 30, 10]   # @balance: hits 1, 2, 3


# Glassblower (#123): each copy rolls GLASSBLOWER_CHANCE_PER_COPY per refilled candy to
# arrive wrapped in glass (about 1 in 12, owner decision via #123; the name is a placeholder).
const GLASSBLOWER_CHANCE_PER_COPY: float = 1.0 / 12.0  # @balance: owner decision via #123
# Glassblower (#124): every glass shell shattered while it is owned adds to
# glassblower_shatters (run-long, saved); each one is worth this much mult per copy.
# The sum joins the shared per-wave joker mult bucket, so BoardScorer.JOKER_MULT_BONUS_CAP
# (3.0) caps it together with the other jokers (settled: tkneeland/match3:D32).
const GLASSBLOWER_MULT_PER_SHATTER: float = 0.05  # @balance: placeholder, tune after playtest
# Quarry (#118): every stone broken while the joker is owned adds this many points to the
# base value of every scored tile for the rest of the run, per copy, with no cap
# (settled: tkneeland/match3:D50).
const QUARRY_POINTS_PER_STONE: int = 1  # @balance: owner decision on #118
# Paint (#136): after each committed swap that resolved a cascade, each copy repaints this
# many random plain candies to its printed color (#135; the name is a placeholder).
const PAINT_CANDIES_PER_SWAP_PER_COPY: int = 2  # @balance: start value, tune after playtest
# The candy colors (same as Board.NUM_TYPES; RunData never reaches into Board).
const CANDY_COLOR_COUNT: int = 6
# Color Starter (#485): the most copies of one color a save keeps. Copies past 8 change
# nothing; the clamp keeps the price of the next copy a valid number.
const COLOR_STARTER_MAX_SAVED: int = 16


# Candies Paint repaints per swap: per copy, 0 without copies.
static func paint_candy_count(copies: int) -> int:
	if copies <= 0:
		return 0
	return copies * PAINT_CANDIES_PER_SWAP_PER_COPY


# Points Quarry adds to the base value of every scored tile: `stones` broken so far, per
# copy. 0 without copies or stones. No cap.
static func quarry_bonus(stones: int, copies: int) -> int:
	if copies <= 0 or stones <= 0:
		return 0
	return stones * QUARRY_POINTS_PER_STONE * copies


# Worn Path (#355): a cell gains 1 level per candy scored on it, up to the cap, and
# each level is worth 1 point per copy on every later candy scored there. @balance
const WORN_PATH_CELL_CAP: int = 5


static func worn_path_bonus(level: int, copies: int) -> int:
	return clampi(level, 0, WORN_PATH_CELL_CAP) * maxi(copies, 0)


# Chance a refilled candy arrives as glass: each copy is its own roll. 0 without copies.
static func glassblower_chance(copies: int) -> float:
	if copies <= 0:
		return 0.0
	return 1.0 - pow(1.0 - GLASSBLOWER_CHANCE_PER_COPY, copies)


# Mult the Glassblower adds to every wave's joker mult bucket: `shatters` shells so
# far, per copy. 0 without copies. Uncapped here: _score_wave caps the whole bucket.
static func glassblower_mult_bonus(shatters: int, copies: int) -> float:
	if copies <= 0 or shatters <= 0:
		return 0.0
	return float(shatters) * GLASSBLOWER_MULT_PER_SHATTER * float(copies)


# Chance a refilled candy becomes a stone: each copy is its own roll. 0 without copies.
static func stonemason_chance(copies: int) -> float:
	if copies <= 0:
		return 0.0
	return 1.0 - pow(1.0 - STONEMASON_CHANCE_PER_COPY, copies)


# Hit points (1 to 3) of a new Stonemason stone for a uniform roll in [0, 1).
static func stonemason_hp(roll: float) -> int:
	var total: int = 0
	for w in STONEMASON_HP_WEIGHTS:
		total += int(w)
	var pick: float = roll * float(total)
	var acc: float = 0.0
	for i in range(STONEMASON_HP_WEIGHTS.size()):
		acc += float(STONEMASON_HP_WEIGHTS[i])
		if pick < acc:
			return i + 1
	return STONEMASON_HP_WEIGHTS.size()


# Base round-win gold for `hatched` seeds and `copies` Orchard Keepers, before
# the Greed Token multiplier. 0 without copies.
static func orchard_keeper_pay(hatched: int, copies: int) -> int:
	if copies <= 0 or hatched <= 0:
		return 0
	return hatched * ORCHARD_KEEPER_GOLD_PER_HATCH * copies


# What the Orchard Keeper pays at a round win: this run's hatches, the copies
# held, Greed Token on top.
func orchard_keeper_gold() -> int:
	return int(float(orchard_keeper_pay(orchard_hatches, count_joker_copies("orchard_keeper"))) * gold_gain_multiplier())


# Win conditions pack — May 14 2026
const BASE_CASCADE_EVENTS: int = 7
const CASCADE_EVENTS_PER_ANTE: int = 3
const BASE_SUPER_ACTIVATIONS: int = 3
const SUPER_ACTIVATIONS_PER_ANTE: int = 1
const BASE_LONG_MATCHES: int = 4
const LONG_MATCHES_PER_ANTE: int = 1
const BASE_RAINBOW_PER_COLOR: float = 4.0
const RAINBOW_PER_COLOR_PER_ANTE: float = 0.5
const BASE_BIG_POP: int = 6
const BIG_POP_PER_ANTE: int = 2

# Reroll cost scaling — added 2026-05-19 in response to Jory's playtest. The
# reroll-cap voucher (Stable Rerolls) made late-game rerolls effectively free
# (flat 5g with 1000+ gold/round), which collapsed the meta into "reroll
# forever until you find what you want." Base reroll cost now scales with
# ante: cost = REROLL_BASE_COST + (ante - 1) * REROLL_BASE_PER_ANTE.
# Stable Rerolls still drops the per-reroll escalation, but the per-ante
# base bump scales with it.
const REROLL_BASE_PER_ANTE: int = 2

# Negative joker modifier — rare offer-time roll on a joker in the shop.
# Negative jokers cost more, but don't count against the slot limit.
const NEGATIVE_OFFER_CHANCE: float = 0.08
const NEGATIVE_COST_MULT: float = 2.0

# Stonks sell-value floor — even at stonks_value 0, selling refunds $5 so the
# $50 entry cost isn't fully recoverable on round-1 resell.
const STONKS_SELL_FLOOR: int = 5

var gold: int = 0
var round_number: int = 1
var permanent_items: Array = []
var consumables: Array = []
var pending_bonus_moves: int = 0
var pending_banked_swaps: int = 0
var joker_slots: Array = []
# Per-joker modifier flags, keyed by joker_id. Currently only "is_negative".
# Empty by default. Pruned when a joker is sold/removed.
var joker_modifiers: Dictionary = {}
var current_boss_id: String = ""
# The boss planned for the current ante. Rolled at the start of every ante
# (start_new_run + advance_round ante crossing) so RoundIntro can preview it.
# `current_boss_id` is set only on the actual boss round (Main._ready copies
# from `ante_boss_id`) — keeps in-round modifier checks (Gold Drain swap,
# bomb timer, BombDefuseZone, Blackout color) from firing on normal rounds.
var ante_boss_id: String = ""
# Crystal Ball voucher (#93): the ante boss may be rerolled once per RUN. Set by
# reroll_ante_boss(), cleared only by start_new_run(), persisted in saves.
var boss_rerolled_this_run: bool = false
var purchased_vouchers: Array = []
# Voucher offered for the current ante. Rolled at run start and re-rolled
# whenever a new ante begins (advance_round detects round-in-ante == 1).
# Stays constant across all 3 shops within an ante so the player sees the
# same offer every shop visit until the boss is beaten. Empty if all
# vouchers have been purchased.
var ante_voucher_id: String = ""
var bonus_joker_slots: int = 0
var blackout_color: int = -1   # -1 = none; set by Main at boss round start
# Swaps left in the current round. Owned by RunData so Board can read it
# during scoring (Last Stand) and any future scene can hold a value briefly
# without Main owning the canonical state. Main mutates it on move_made /
# move_refunded / round-start. Persisted as part of round_state on save.
var moves_remaining: int = 0
# Joker Polish consumable: the joker id currently polished this round.
# Empty string = none. While set, count_joker_copies() reports +1 for that
# joker so per-copy effects double. Cleared at fresh round start by Main and
# wiped if the polished joker is sold mid-round.
var polished_joker_id: String = ""

# Jokers excluded from Polish — doubling them is broken or meaningless.
# Stonks: sell-value carry-over is awkward to mid-round scale. Mult Lock: binary
# effect. Reckless / Diagonal Hop / Long Reach: passive binary unlocks. Shiny
# Candy: spawn rate would need touching up at multiple sites. Magpie: gold
# multiplier quadruples instead of doubling (count_joker_copies inside the
# polish double-loop). Sniper: round-scoped flag already consumed in the first
# dispatch — polish second dispatch is a no-op. Free Lookahead: doubling the
# bank rate creates an infinite-swap exploit. Freeze Frame: skip_gravity plus the
# suppressed final-settle pass already look fragile (possible null cells after the
# cascade); a two-cascade freeze is unsafe until that is confirmed in-game (#82).
# Spark Touch: passive binary unlock, like Reckless (#149).
const POLISH_EXCLUDED: Array = [
	"stonks", "mult_lock", "reckless", "diagonal_hop", "long_reach", "shiny_candy",
	"magpie", "sniper", "free_lookahead", "freeze_frame",
	"spark_touch",
	"mirror",   # Mirror copies a neighbour; Polish on it is undefined, and Mirror never copies these (#140)
	"relay",    # Relay fires a neighbour; doubling or copying it is undefined, and Relay never fires these (#141)
]


# Returns true if Joker Polish is allowed to target this joker.
static func can_polish(joker_id: String) -> bool:
	return joker_id != "" and not POLISH_EXCLUDED.has(joker_id)


# --- Second copies (#285, tkneeland/match3:D65) --------------------------------
# The shop also offers jokers the player owns, for more, when another copy adds
# something. Never: everything Polish and Mirror can't double. Below: jokers that
# stop improving, and the most copies that still help. Gardener ignores copies.
# Footprint supers get their extra cells once, however many copies fire. Three
# Score Nukes fill the wave's joker bonus (BoardScorer.JOKER_MULT_BONUS_CAP).
# tests/suite.gd fires every super joker's effect and fails if this is out of date.
const MAX_USEFUL_COPIES: Dictionary = {
	"gardener": 1,
	"row_clearer": 2, "column_clearer": 2, "full_cross": 2, "area_bomb": 2,
	"demolisher": 2, "color_sweep": 2, "void": 2, "gravity_flip": 2,
	"score_nuke": 3,
}
# Each copy already owned multiplies the price by this.
const JOKER_COPY_PRICE_GROWTH: float = 1.5  # @balance


# Can more than one copy of this joker ever help?
static func can_stack(joker_id: String) -> bool:
	return can_polish(joker_id) and int(MAX_USEFUL_COPIES.get(joker_id, 2)) > 1


# Would one more copy add something to the jokers owned now? Mirrors aimed at it
# count as copies; Joker Polish does not, it ends with the round.
func copy_adds(joker_id: String) -> bool:
	if not can_stack(joker_id):
		return false
	var live: int = active_jokers().count(joker_id)
	if MAX_USEFUL_COPIES.has(joker_id) and live >= int(MAX_USEFUL_COPIES[joker_id]):
		return false
	match joker_id:
		"grizzled":   # nothing left once the copies owned reach its cap; the round to come counts
			return BoardScorer.grizzled_factor(round_number + 1, live) < BoardScorer.GRIZZLED_MULT_CAP
		"lone_wolf":   # each copy is one more "other joker" to the rest
			var now: float = live * BoardScorer.lone_wolf_bonus(joker_slots.size() - 1)
			return (live + 1) * BoardScorer.lone_wolf_bonus(joker_slots.size()) > now + 0.001
	return true


# May the shop offer this joker now? Never a second copy of a Negative one:
# joker_modifiers is keyed by id, so two copies can't differ.
func can_offer_joker(joker_id: String) -> bool:
	if not joker_slots.has(joker_id):
		return true
	return copy_adds(joker_id) and not is_joker_negative(joker_id)


# The price of a joker offer that costs `base` for a first copy. Counts the slots
# only: a Mirror's copy or a polished joker was not bought.
func joker_copy_price(joker_id: String, base: int) -> int:
	return roundi(float(base) * pow(JOKER_COPY_PRICE_GROWTH, joker_slots.count(joker_id)))


# Returns the joker's live copy count: slots holding it, plus Mirrors copying
# it (#140), plus 1 if it's the currently polished joker. Hot path — used
# wherever Board needs "how many copies do I own", so it counts in place
# instead of building active_jokers().
func count_joker_copies(joker_id: String) -> int:
	var n: int = 0
	for i in range(joker_slots.size()):
		var jid: String = joker_slots[i]
		if jid == joker_id or (jid == "mirror" and mirror_target(i) == joker_id):
			n += 1
	if polished_joker_id == joker_id:
		n += 1
	return n


# --- Mirror (#140) ------------------------------------------------------------
# A Mirror counts as one more copy of the joker in the slot to its right. A
# Mirror next to another Mirror copies whatever that one copies (the chain
# resolves rightwards). A Mirror at the right end, or next to a joker in
# POLISH_EXCLUDED, copies nothing. Mirror itself is in POLISH_EXCLUDED.

# The joker a Mirror in slot `index` copies, or "" if it copies nothing.
func mirror_target(index: int) -> String:
	var i: int = _mirror_source(index)
	return joker_slots[i] if i >= 0 else ""


# The slot a Mirror in slot `index` resolves to, or -1 if it copies nothing.
func _mirror_source(index: int) -> int:
	var i: int = index + 1
	while i < joker_slots.size():
		var jid: String = joker_slots[i]
		if jid != "mirror":
			return i if can_polish(jid) else -1
		i += 1
	return -1


# --- Printed colors (#135) ------------------------------------------------------
# Every joker copy has one of the candy colors printed on it, rolled when the shop
# offers it (or here, for a joker gained any other way). Copies keep the original's
# color (tkneeland/match3:D62).

# A new printed color. Its own generator: jokers also arrive mid-round, and a draw
# from the global one would shift seeded refills.
static func roll_printed_color() -> int:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	return rng.randi_range(0, CANDY_COLOR_COUNT - 1)


static func is_candy_color(color: int) -> bool:
	return color >= 0 and color < CANDY_COLOR_COUNT


# The color printed on the joker in slot `i`, or -1.
func joker_color_at(i: int) -> int:
	if i < 0 or i >= joker_slots.size() or i >= joker_colors.size():
		return -1
	return int(joker_colors[i])


# The color slot `i` counts as: a Mirror that copies something has the copied
# joker's color.
func effective_color_at(i: int) -> int:
	if i >= 0 and i < joker_slots.size() and joker_slots[i] == "mirror":
		var source: int = _mirror_source(i)
		if source >= 0:
			return joker_color_at(source)
	return joker_color_at(i)


# One color per live copy of `joker_id`, always count_joker_copies(joker_id) of
# them: slots and Mirrors in slot order, then Polish (the first copy's color).
func joker_copy_colors(joker_id: String) -> Array:
	var out: Array = []
	for i in range(joker_slots.size()):
		var jid: String = joker_slots[i]
		if jid == joker_id or (jid == "mirror" and mirror_target(i) == joker_id):
			out.append(effective_color_at(i))
	if polished_joker_id == joker_id:
		out.append(out[0] if not out.is_empty() else -1)
	return out


# joker_colors matches joker_slots again: tests and tools assign slots directly.
func _sync_joker_colors() -> void:
	while joker_colors.size() < joker_slots.size():
		joker_colors.append(-1)
	joker_colors.resize(joker_slots.size())


# The jokers whose effects are live, in slot order: joker_slots with each
# Mirror replaced by the joker it copies (and dropped if it copies nothing).
# Use this for effects; use joker_slots for what is physically owned (shop
# offers, sell prices, slot limits). The result is READ-ONLY: with no Mirror
# owned it is the live joker_slots array itself, so never mutate it.
# A super candy keeps the effects it spawned with, so a super spawned while a
# Mirror copied a joker keeps that copy even if the Mirror is later moved.
func active_jokers() -> Array:
	if not joker_slots.has("mirror"):
		return joker_slots
	var out: Array = []
	for i in range(joker_slots.size()):
		var jid: String = joker_slots[i]
		if jid == "mirror":
			var target: String = mirror_target(i)
			if target != "":
				out.append(target)
		else:
			out.append(jid)
	return out


# --- Relay (#141) ---------------------------------------------------------------
# Once per wave, when the joker on a Relay's left fires, the joker on its right
# fires too (Board._dispatch_relays). A Mirror neighbour counts as what it
# copies. Inert when either side is missing, passive, or another Relay (so
# Relays can't loop), or the right side is in POLISH_EXCLUDED (the jokers that
# break when fired an extra time). Relay itself is in POLISH_EXCLUDED, so
# Polish can't double it and Mirror can't copy it.

# The joker in slot `i` as far as effects go: a Mirror's copy, or the joker.
func effective_joker_at(i: int) -> String:
	if i < 0 or i >= joker_slots.size():
		return ""
	var jid: String = joker_slots[i]
	return mirror_target(i) if jid == "mirror" else jid


# [left_id, right_id] for the Relay in slot `index`, or [] when it is inert.
func relay_pair(index: int) -> Array:
	var left: String = effective_joker_at(index - 1)
	var right: String = effective_joker_at(index + 1)
	if not _relayable(left) or not _relayable(right) or POLISH_EXCLUDED.has(right):
		return []
	return [left, right]


func _relayable(jid: String) -> bool:
	return jid != "" and jid != "relay" and Jokers.by_id(jid).get("category", "passive") != "passive"


# True if the joker's effect is live, owned directly or copied by a Mirror.
func has_active_joker(joker_id: String) -> bool:
	return active_jokers().has(joker_id)

# --- Win condition choice system --------------------------------------------

# The round goal stored before a round: Score from RoundIntro, or DebugMenu's
# forced condition. Consumed (and cleared) by Main._ready() at fresh round entry.
# Empty string = not set, which Main reads as Score.
var pending_win_condition: String = ""

# Color for a stored collect_color goal. -1 = not applicable.
var pending_win_condition_color: int = -1

# Dev-only sticky override set by DebugMenu's Force Win Condition. Unlike
# pending_win_condition it is NOT consumed on round entry, so Restart Round
# keeps the picked condition (#173). Cleared on new run / round advance.
# Runtime-only (not saved); only honoured in debug builds.
var debug_win_condition: String = ""

# Returns the debug-forced win condition for this round, or "" when none/release.
func debug_win_override() -> String:
	return debug_win_condition if OS.is_debug_build() else ""

# Which alt win conditions RoundIntro has already offered during the current
# ante. Reset when crossing into a new ante.
var ante_alt_offers_used: Array = []

# The challenge cards RoundIntro shows this round, one {"type", "color"} each
# ([] = not drawn yet; color -1 unless collect_color). Saved, so quitting on the
# intro keeps them. challenge_rerolled: Foresight Permit was used this round (#142).
var challenge_offers: Array = []
var challenge_rerolled: bool = false

# --- Optional challenges (#317) ----------------------------------------------
# Score is always the round objective (#316). In the challenge round (round 2 of
# an ante, is_challenge_round(), #342) the player may also take ONE optional
# challenge: an alt condition (WIN_CONDITIONS "alt") at a tier. Finishing it
# before the round ends pays gold, and the top tier also a Joker. Failing it costs nothing. Progress lives in win_state[challenge_type]
# beside the Score objective; Board hooks go through tracks_win().
# Tier target = round(challenge_full_target(type) * mult); Gold is the full target.
const CHALLENGE_TIERS: Array = [
	{"id": 1, "name": "Bronze", "mult": 0.5,  "gold": 15, "joker": false},  # @balance
	{"id": 2, "name": "Silver", "mult": 0.75, "gold": 30, "joker": false},  # @balance
	{"id": 3, "name": "Gold",   "mult": 1.0,  "gold": 45, "joker": true},   # @balance
]
# Reward gold grows 25% per ante past the first.
const CHALLENGE_GOLD_PER_ANTE: float = 0.25  # @balance
# Paid instead of the Joker when every Joker slot is full or no Joker is left.
const CHALLENGE_JOKER_FALLBACK_GOLD: int = 40  # @balance
# Challenge targets (#389) are higher than the same condition's boss objective
# and follow the Score curve: the ante 1 Gold target below, times
# (this round's Score target / ante 1 round 1's) ^ CHALLENGE_SCORE_EXPONENT.
# Counts cannot grow as fast as scores do (the swap budget is fixed), hence the
# root. A cap keeps a count reachable (cotton candy
# and jelly are seeded on the 64 cells, one per point); a target is still never
# below the condition's own, which the cap limits only for those two (#419).
const CHALLENGE_BASE_TARGETS: Dictionary = {  # @balance
	"collect_color": 24, "cotton_candy": 12, "jelly": 18, "cascade_chain": 10,
	"super_activation": 4, "long_match": 6, "rainbow": 5, "big_pop": 9,
}
const CHALLENGE_TARGET_CAPS: Dictionary = {  # @balance
	"collect_color": 80, "cotton_candy": 32, "jelly": 40, "cascade_chain": 40, "super_activation": 12,
	"long_match": 18, "rainbow": 8, "big_pop": 24,
}
const CHALLENGE_SCORE_EXPONENT: float = 0.25  # @balance
# Wave Score and Cascade Score are already a share of the ante's Score base:
# as challenges they ask this much more, with the round's ramp.
const CHALLENGE_SCORE_FRAC_RAISE: float = 1.2  # @balance

# The challenge in play this round ("" = none) and its tier id (1..3, 0 = none).
var challenge_type: String = ""
var challenge_tier: int = 0
# Set by RoundIntro when the player accepts a challenge; consumed (and cleared)
# by Main at fresh round entry, like pending_win_condition.
var pending_challenge_type: String = ""
var pending_challenge_tier: int = 0
var pending_challenge_color: int = -1

# Win condition discriminators. Stored on `win_condition_type`; compared with
# == / match across Main / Board / DebugMenu. Use these constants instead of
# raw strings so a typo fails at parse time.
const WIN_SCORE:            String = "score"
const WIN_COLLECT_COLOR:    String = "collect_color"
const WIN_COTTON_CANDY:     String = "cotton_candy"
const WIN_JELLY:            String = "jelly"
const WIN_DEFUSE_BOMBS:     String = "defuse_bombs"
# Win conditions pack — May 14 2026
const WIN_CASCADE_CHAIN:    String = "cascade_chain"
const WIN_SUPER_ACTIVATION: String = "super_activation"
const WIN_LONG_MATCH:       String = "long_match"
const WIN_RAINBOW:          String = "rainbow"
const WIN_WAVE_SCORE:       String = "wave_score"
const WIN_BIG_POP:          String = "big_pop"
const WIN_CASCADE_SCORE:    String = "cascade_score"

# Wave Score is the late-game version of Cascade Score (single wave, harder).
# Excluded from the random alt pool until the player has had a chance to
# build engine pieces. Cascade Score (sum across a cascade chain) is the
# entry-level alternative and is always available.
const WAVE_SCORE_MIN_ANTE: int = 4

# THE win-condition table. To add a condition: add a WIN_* constant, one entry
# here (insertion order = alt-pool order, which seeds random picks), and the
# Board hook that calls add_win_progress / raise_win_progress. Nothing else needs
# touching: targets, reset, save/load, HUD text, win check, result/loss text,
# RoundIntro card text, debug line and pool gating all read this table.
#   target     {"kind":"linear","base","per_ante"} | {"kind":"score_frac","frac","round_ramp"}
#              (absent = no computed target, e.g. defuse_bombs is set by its boss)
#   mode       "sum" (progress accumulates) | "max" (best single value) | "rainbow"
#   hud_kind   "counter" (hud + "p / t [x]") | "color" (candy icon) | "rainbow"
#   hud_font_size  text size of the goal line, when not Main.GOAL_FONT_SIZE
#   on_score   true = win checked + HUD refreshed from Main._on_score_changed
#   needs_target true = a target of 0 never wins (set at apply time)
#   alt/min_ante/needs_super_source/no_boss = eligibility for the alt-offer pool
#   explain    hover text (#394): what to do and what counts, placeholders {t} and {c};
#              keep it true to the Board hook that counts it
#   *_text     placeholders {p} progress, {t} target, {c} color name, {k} color id
#   legacy     pre-win_state RunData field names, used only by _migrate_save (frozen)
const WIN_CONDITIONS: Dictionary = {
	WIN_SCORE: {
		"label": "Score", "mode": "sum",
		"explain": "Score {t} points this round. Every candy you clear adds points, including ones cleared by chain reactions (new matches made by falling candies), special effects and items. Candies a Void removes score nothing.",
		"target": {"kind": "score_frac", "frac": 1.0, "round_ramp": true},
	},
	WIN_COLLECT_COLOR: {
		"label": "Collect Color", "mode": "sum",
		"explain": "Collect {t} {c} candies this round. Every {c} candy cleared counts: in your matches, in chain reactions, or blown up by a special effect or item. Ones a Void removes do not.",
		"target": {"kind": "linear", "base": BASE_TARGET_COLOR_TILES, "per_ante": TARGET_COLOR_TILES_PER_ANTE},
		"hud_kind": "color",
		"card_name": "{icon} Collect", "card_goal": "Collect {t} {c} tiles",
		"win_text": "Collected {p} {c}s",
		"loss_text": "Out of swaps!\nCollected {p} / {t} {c}s",
		"debug_text": "   {p} / {t}  (color={k})",
		"alt": true,
		"legacy": {"progress": "win_condition_color_progress", "target": "win_condition_color_target", "color": "win_condition_color"},
	},
	WIN_COTTON_CANDY: {
		"label": "Cotton Candy", "mode": "sum",
		"explain": "Destroy {t} cotton candy. Make a match right next to one (above, below or beside it), or catch it in a blast or other special effect.",
		"target": {"kind": "linear", "base": BASE_COTTON_CANDY_COUNT, "per_ante": COTTON_CANDY_PER_ANTE},
		"hud": "[color=accent_pink]Candy[/color]",
		"card_name": "Cotton Candy", "card_goal": "Destroy {t} cotton candy",
		"win_text": "Destroyed {p} cotton candy",
		"loss_text": "Out of swaps!\nDestroyed {p} / {t} cotton candy",
		"debug_text": "   {p} / {t}",
		"alt": true,
		"legacy": {"progress": "cotton_candy_destroyed", "target": "cotton_candy_target"},
	},
	WIN_JELLY: {
		"label": "Jelly", "mode": "sum",
		"explain": "Remove {t} layers of jelly. Clearing a candy on a jelly square, by a match, blast or item, removes one layer (lightning bolts do not). Some squares may have more than one.",
		"target": {"kind": "linear", "base": BASE_JELLY_COUNT, "per_ante": JELLY_PER_ANTE},
		"hud": "[color=accent_blue]Jelly[/color]",
		"card_name": "Jelly", "card_goal": "Clear {t} jelly cells",
		"win_text": "Cleared {p} jelly cells",
		"loss_text": "Out of swaps!\nCleared {p} / {t} jelly cells",
		"debug_text": "   {p} / {t}",
		"alt": true,
		"legacy": {"progress": "jelly_destroyed", "target": "jelly_target"},
	},
	WIN_DEFUSE_BOMBS: {
		"label": "Defuse Bombs", "mode": "sum",
		"explain": "Defuse {t} bombs by getting them into the green zone at the bottom of the board. A bomb whose timer runs out explodes, costs 3 swaps and does not count.",
		"hud": "[color=accent_red][B][/color] Defused",
		"win_text": "Defused {p} bombs",
		"loss_text": "Bombs detonated!\nDefused {p} / {t} bombs",
		"debug_text": "   {p} / {t}",
		"legacy": {"progress": "bombs_defused", "target": "bombs_to_defuse"},
	},
	WIN_CASCADE_CHAIN: {
		"label": "Cascade Chain", "mode": "sum",
		"explain": "Set off {t} chain reactions this round. Each time falling candies make a new match by themselves counts 1, even if several matches land at once. The match from your own swap, or the first one after using an item, does not count.",
		"target": {"kind": "linear", "base": BASE_CASCADE_EVENTS, "per_ante": CASCADE_EVENTS_PER_ANTE},
		"hud": "[color=accent_blue]Cascades[/color]",
		"on_score": true, "needs_target": true,
		"card_name": "Cascade Chain", "card_goal": "Set off {t} chain reactions",
		"win_text": "{p} cascade events",
		"loss_text": "Out of swaps!\nCascades: {p} / {t}",
		"debug_text": "   {p} / {t}",
		"alt": true,
		"legacy": {"progress": "cascade_events_this_round", "target": "cascade_events_target"},
	},
	WIN_SUPER_ACTIVATION: {
		"label": "Super Activation", "mode": "sum",
		"explain": "Set off {t} super candies this round. A super candy is the glowing candy a special match leaves behind when you own a Joker for that shape. It counts each time one is set off, by your match or a blast. Ones removed by Sugar Crusher, Detonator or a Void are not set off.",
		"target": {"kind": "linear", "base": BASE_SUPER_ACTIVATIONS, "per_ante": SUPER_ACTIVATIONS_PER_ANTE},
		"hud": "[color=gold_text]Supers[/color]",
		"on_score": true, "needs_target": true,
		"card_name": "Super Activation", "card_goal": "Activate {t} super candies",
		"win_text": "{p} supers activated",
		"loss_text": "Out of swaps!\nSupers: {p} / {t}",
		"debug_text": "   {p} / {t}",
		"alt": true, "needs_super_source": true,
		"legacy": {"progress": "supers_activated_this_round", "target": "supers_activated_target"},
	},
	WIN_LONG_MATCH: {
		"label": "Long Match", "mode": "sum",
		"explain": "Make {t} matches of 4 or more candies this round: 4 in a row, a 2x2 square, or an L or T shape. Matches made by chain reactions count too.",
		"target": {"kind": "linear", "base": BASE_LONG_MATCHES, "per_ante": LONG_MATCHES_PER_ANTE},
		"hud": "[color=accent_green]Long Matches[/color]",
		"on_score": true, "needs_target": true,
		"card_name": "Long Match", "card_goal": "Make {t} matches of 4+ tiles",
		"win_text": "{p} long matches",
		"loss_text": "Out of swaps!\nLong matches: {p} / {t}",
		"debug_text": "   {p} / {t}",
		"alt": true,
		"legacy": {"progress": "long_matches_this_round", "target": "long_matches_target"},
	},
	WIN_RAINBOW: {
		"label": "Rainbow", "mode": "rainbow",
		"explain": "Clear each of the 6 colors {t} times this round. A color gets 1 each time any of its candies are cleared by a match or its effects, so two matches of one color at the same moment count once. Candies popped directly by an item or removed by a Void do not count.",
		"target": {"kind": "linear", "base": BASE_RAINBOW_PER_COLOR, "per_ante": RAINBOW_PER_COLOR_PER_ANTE},
		"hud_kind": "rainbow", "hud_font_size": 16,
		"on_score": true, "needs_target": true,
		"card_name": "Rainbow", "card_goal": "Clear each of 6 colors {t}+ times",
		"win_text": "All 6 colors matched!",
		"loss_text": "Out of swaps!\nNot all colors matched",
		"debug_text": "   per-color target {t}",
		"alt": true, "no_boss": [Bosses.BOSS_BLACKOUT, Bosses.BOSS_MULTI_DEBUFF],
		"legacy": {"target": "rainbow_color_target", "counts": "rainbow_color_counts"},
	},
	WIN_WAVE_SCORE: {
		"label": "Wave Score", "mode": "max",
		"explain": "Score {t} points from one clear. Only candies cleared at the same moment add up; each chain reaction after it starts again from zero, and candies popped directly by an item do not count. Your best one this round is shown.",
		"target": {"kind": "score_frac", "frac": 0.25, "round_ramp": false},
		"hud": "[color=accent_orange]Best Wave[/color]",
		"on_score": true, "needs_target": true,
		"card_name": "Wave Score", "card_goal": "Score {t} from one clear",
		"win_text": "Best wave: {p} pts",
		"loss_text": "Out of swaps!\nBest wave: {p} / {t}",
		"debug_text": "   best {p} / target {t}",
		"alt": true, "min_ante": WAVE_SCORE_MIN_ANTE,
		"legacy": {"progress": "best_wave_score_this_round", "target": "wave_score_target"},
	},
	WIN_BIG_POP: {
		"label": "Big Pop", "mode": "max",
		"explain": "Clear {t} candies at once. Everything that pops at the same moment counts, including what special effects blow up. Each chain reaction after it starts again from zero, and candies popped directly by an item do not count.",
		"target": {"kind": "linear", "base": BASE_BIG_POP, "per_ante": BIG_POP_PER_ANTE},
		"hud": "[color=accent_red]Big Pop[/color]",
		"on_score": true, "needs_target": true,
		"card_name": "Big Pop", "card_goal": "Clear {t} candies at once",
		"win_text": "Best pop: {p} tiles",
		"loss_text": "Out of swaps!\nBest pop: {p} / {t} tiles",
		"debug_text": "   best {p} / target {t}",
		"alt": true,
		"legacy": {"progress": "best_pop_size_this_round", "target": "big_pop_target"},
	},
	# Cascade Score has no loss_text: its run-ended screen has always used the
	# generic "Round N - score / target" fallback (preserved by the #89 refactor).
	WIN_CASCADE_SCORE: {
		"label": "Cascade Score", "mode": "max",
		"explain": "Score {t} points in one swap: your match plus every chain reaction it sets off, added together. It does not carry over to the next swap, and candies popped directly by an item do not count. Your best this round is shown.",
		"target": {"kind": "score_frac", "frac": 0.50, "round_ramp": false},
		"hud": "[color=accent_green]Best Cascade[/color]",
		"on_score": true, "needs_target": true,
		"card_name": "Cascade Score", "card_goal": "Score {t} in one swap",
		"win_text": "Best cascade: {p} pts",
		"debug_text": "   best {p} / target {t}",
		"alt": true,
		"legacy": {"progress": "best_cascade_score_this_round", "target": "cascade_score_target"},
	},
}

# Win condition for the current round.
var win_condition_type: String = WIN_SCORE

# Per-condition progress/targets for the current round, keyed by WIN_* type.
# Entry: {"progress": int, "target": int} plus "color" (collect_color) or
# "counts" (rainbow: tile_type -> matches). Written by apply_win_condition();
# use win_target / win_progress / set_win_target / add_win_progress /
# raise_win_progress / win_color, never index it directly. The per-condition
# spec (labels, target formula, win check, texts) is WIN_CONDITIONS.
var win_state: Dictionary = {}
# Always-on per-round stats (#99): {"cur": {...}, "hist": [...]}. Observation only.
var round_stats: Dictionary = {}
# Stonks joker — accumulated sell value, grows by 1 per match group.
var stonks_value: int = 0
# Persisted shop state: offer IDs + reroll count. Written by Shop before every
# save; cleared by advance_round() so a fresh shop is rolled each new round.
var _shop_state: Dictionary = {}
# Shop upgrades owned (#259): upgrade id (Upgrades.gd) -> copies. Run-long,
# stacks without limit. Read through upgrade_count(); never index directly.
var upgrade_counts: Dictionary = {}
# Color Starter copies (#485), indexed by candy color: the only record of them (upgrade_counts
# never holds its id). upgrade_count() gives the sum.
var color_starter_copies: Array = [0, 0, 0, 0, 0, 0]

# --- Austin voucher pack state ---
# quick_hands_available — round-scoped. Set true at round start by Main when
#                         VOUCHER_QUICK_HANDS is owned; consumed by the first
#                         swap that would cost a move (refunds the swap).
# saving_grace_used     — run-scoped. Once per run, when the player would lose
#                         a round, Saving Grace auto-restores +3 swaps and sets
#                         this to true. Reset only on start_new_run.
# skip_tokens_used_this_ante — ante-scoped counter. Reset on ante crossover.
var quick_hands_available: bool = false
var saving_grace_used: bool = false
var skip_tokens_used_this_ante: int = 0

# --- Tommy's items pack state — May 14 2026 ---
# sugar_rush_charges      — how many +50%-score swaps remain (0 = inactive).
#                           Decremented on each successful swap-initiated cascade.
# first_strike_used       — round-scoped. True once the first match of the round
#                           has fired, so the 2× bonus only applies once per round.
# echo_used               — round-scoped. True once Echo's double-activation has
#                           fired this round (first super activation only).
# apprentice_used         — round-scoped. True once the Apprentice double-fire has
#                           triggered this round (first match only).
# wax_joker_id            — the joker id armed by Joker Wax; doubles its on-match
#                           effect once on next match, then clears.
# gravity_wedge_armed     — consumable flag: next cascade gravity flipped.
# sticky_candy_armed      — consumable flag: next swap has no match requirement.
# swap_anywhere_first     — first-click cell for Swap Anywhere (Vector2i(-1,-1) = unset).
# max_cascade_depth_this_round — tracks the deepest cascade this round for Cash Cascade.
#                                Updated by Board; reset at round start (Board reload).
var sugar_rush_charges: int = 0
var first_strike_used: bool = false
var echo_used: bool = false
var apprentice_used: bool = false
var wax_joker_id: String = ""
var gravity_wedge_armed: bool = false
var sticky_candy_armed: bool = false
var max_cascade_depth_this_round: int = 0
# Trickle joker: rolling match counter (run-scoped, reset only on start_new_run
# per B9). Was previously Board-scoped which reset every round — the joker's
# description implies a rolling count that persists.
var trickle_match_counter: int = 0
# Orchard Keeper (#114): seeds hatched while the joker was owned this run.
# Run-scoped like trickle_match_counter: reset only in start_new_run, saved.
var orchard_hatches: int = 0
# Every seed that hatched this run (#483, Harvest), whatever is owned. Saved, reset in start_new_run.
var seed_hatches: int = 0
# The seeds left on the board at the last round win (#483), [x, y, rarity, waterings received]
# each. Perennials plants them again. Kept without it too, so buying it saves the round just played.
var garden: Array = []
# Glassblower (#124): glass shells shattered while the joker was owned this run.
# Run-scoped like orchard_hatches: reset only in start_new_run, saved.
var glassblower_shatters: int = 0
# Quarry (#118): stones broken while the joker was owned this run. Run-scoped like
# glassblower_shatters: reset only in start_new_run, saved.
var quarry_stones: int = 0
# Printed colors (#135): see joker_colors in the header. Read through joker_color_at().
var joker_colors: Array = []


func _ready() -> void:
	randomize()


# --- Run lifecycle ----------------------------------------------------------

func start_new_run() -> void:
	gold = 0
	round_number = 1
	permanent_items.clear()
	consumables.clear()
	pending_bonus_moves = 0
	pending_banked_swaps = 0
	joker_slots.clear()
	joker_colors.clear()
	joker_modifiers.clear()
	_shop_state = {}
	upgrade_counts = {}
	color_starter_copies = [0, 0, 0, 0, 0, 0]
	current_boss_id = ""
	ante_boss_id = ""
	boss_rerolled_this_run = false
	purchased_vouchers.clear()
	ante_voucher_id = ""
	bonus_joker_slots = 0
	blackout_color = -1
	moves_remaining = 0
	win_condition_type = WIN_SCORE
	win_state = {}
	round_stats = {}
	stonks_value = 0
	polished_joker_id = ""
	pending_win_condition = ""
	pending_win_condition_color = -1
	debug_win_condition = ""
	clear_challenge()
	challenge_offers = []
	challenge_rerolled = false
	ante_alt_offers_used = []
	quick_hands_available = false
	saving_grace_used = false
	skip_tokens_used_this_ante = 0
	# Tommy's items pack
	sugar_rush_charges = 0
	first_strike_used = false
	echo_used = false
	apprentice_used = false
	wax_joker_id = ""
	gravity_wedge_armed = false
	sticky_candy_armed = false
	max_cascade_depth_this_round = 0
	trickle_match_counter = 0
	orchard_hatches = 0
	seed_hatches = 0
	garden = []
	glassblower_shatters = 0
	quarry_stones = 0
	_roll_ante_voucher()
	_roll_boss()


func advance_round() -> void:
	round_number += 1
	_shop_state = {}
	blackout_color = -1
	pending_win_condition = ""
	pending_win_condition_color = -1
	clear_challenge()
	challenge_offers = []
	challenge_rerolled = false
	debug_win_condition = ""
	# New ante? Roll fresh voucher + new boss and reset the per-ante alt-offer
	# history. round_number == 1 is handled by start_new_run.
	if round_number > 1 and get_round_in_ante() == 1:
		_roll_ante_voucher()
		_roll_boss()
		ante_alt_offers_used = []
		skip_tokens_used_this_ante = 0
		# Ante Stipend: grant one free common item at the start of each new ante.
		if purchased_vouchers.has(Vouchers.VOUCHER_ANTE_STIPEND):
			var stipend_item: Dictionary = Items.get_random_common()
			if not stipend_item.is_empty():
				apply_purchase(stipend_item)


func _roll_boss() -> void:
	ante_boss_id = _pick_boss_for_ante(get_ante())


# Boss ids eligible for an ante. Endless-only bosses (e.g. Multi-Debuff) are
# excluded for any ante <= 8. Shared by _roll_boss and the Crystal Ball reroll.
func boss_pool_for_ante(target_ante: int) -> Array:
	var ids: Array = []
	for b in Bosses.catalog():
		var id: String = b.get("id", "")
		if target_ante <= ANTE_BASE_TARGETS.size() and Bosses.is_endless_only(id):
			continue
		ids.append(id)
	if ids.is_empty():
		for b in Bosses.catalog():
			ids.append(b.get("id", ""))
	return ids


# Picks a boss id for the given ante. Returns "" if the catalog is empty.
func _pick_boss_for_ante(target_ante: int) -> String:
	var pool: Array = boss_pool_for_ante(target_ante)
	if pool.is_empty():
		return ""
	return pool[randi() % pool.size()]


# Pure: a boss from the ante's pool that is NOT `current`. "" if there is none.
# Pass a seeded RandomNumberGenerator for determinism (tests).
func pick_different_boss(current: String, target_ante: int, rng: RandomNumberGenerator = null) -> String:
	var pool: Array = boss_pool_for_ante(target_ante).filter(func(id: String) -> bool:
		return id != current
	)
	if pool.is_empty():
		return ""
	var i: int = rng.randi() % pool.size() if rng != null else randi() % pool.size()
	return pool[i]


# Crystal Ball reroll gate: owns the voucher, reroll unused this run, the ante's
# boss round has not started (a shop after the boss round belongs to a finished
# ante), and a different boss exists.
func can_reroll_boss() -> bool:
	return purchased_vouchers.has(Vouchers.VOUCHER_CRYSTAL_BALL) \
			and not boss_rerolled_this_run \
			and not is_boss_round() \
			and ante_boss_id != "" \
			and pick_different_boss(ante_boss_id, get_ante()) != ""


# Rerolls the ante boss (Crystal Ball, once per run). Only ante_boss_id changes:
# current_boss_id is copied from it at boss-round start and every boss-keyed
# rule (forced Score, defuse target, jelly layers, wave threshold, gravity
# pre-roll) is derived then. Returns false if not allowed.
func reroll_ante_boss(rng: RandomNumberGenerator = null) -> bool:
	if not can_reroll_boss():
		return false
	ante_boss_id = pick_different_boss(ante_boss_id, get_ante(), rng)
	boss_rerolled_this_run = true
	return true


# Roll the voucher offered for the current ante. Called by start_new_run
# (ante 1) and by advance_round when crossing into a new ante. Already-
# purchased vouchers are excluded — once all are bought, ante_voucher_id
# stays empty and the shop card shows "Already taken".
func _roll_ante_voucher() -> void:
	var available: Array = Vouchers.available(purchased_vouchers)
	if available.is_empty():
		ante_voucher_id = ""
		return
	ante_voucher_id = available[randi() % available.size()].get("id", "")


# --- Win condition choice helpers -------------------------------------------

const ROUND_TARGET_RAMP: Array = [0.9, 1.0, 1.1]


# The ante's Score base, extrapolated past the end of `bases`.
func _score_base_for_ante(ante: int, bases: Array = ANTE_BASE_TARGETS) -> float:
	if ante <= bases.size():
		return float(bases[ante - 1])
	return float(bases.back()) * pow(1.75, ante - bases.size())


# Returns the computed target for a given win condition type at the current ante.
# Driven by the "target" spec in WIN_CONDITIONS; unknown / spec-less types
# (defuse_bombs) return 0.
func compute_target_for(type: String, bases: Array = ANTE_BASE_TARGETS) -> int:
	var ante: int = get_ante()
	var raw: int = 0
	var spec: Dictionary = WIN_CONDITIONS.get(type, {}).get("target", {})
	match spec.get("kind", ""):
		"linear":
			var lin: float = float(spec["base"]) + float(ante - 1) * float(spec["per_ante"])
			raw = int(lin)   # truncates (Rainbow 4.5 -> 4)
		"score_frac":
			# Fraction of the ante's Score base (extrapolated past ante 8). Score
			# adds the gentle round-in-ante ramp (+-10%); the single-wave / cascade
			# variants do not, so one big wave is reachable on any round.
			var scaled: float = _score_base_for_ante(ante, bases)
			var frac: float = float(spec["frac"])
			var base: int = int(scaled * frac) if frac != 1.0 else int(scaled)
			var round_mult: float = 1.0
			if spec.get("round_ramp", false):
				round_mult = ROUND_TARGET_RAMP[get_round_in_ante() - 1]
			raw = int(float(base) * round_mult)   # truncates, like the linear branch
	# Modest Goals: reduce final target by 10%, after all other scaling.
	if purchased_vouchers.has(Vouchers.VOUCHER_MODEST_GOALS):
		raw = roundi(float(raw) * 0.9)
	# Cotton candy and jelly put one piece per target point on the board: past these
	# caps deep endless runs would have no swap left, or more jelly than cells (#419).
	if type == WIN_COTTON_CANDY or type == WIN_JELLY:
		raw = mini(raw, int(CHALLENGE_TARGET_CAPS[type]))
	return raw


# --- win_state accessors -----------------------------------------------------

func win_target(type: String) -> int:
	return int(win_state.get(type, {}).get("target", 0))


func win_progress(type: String) -> int:
	return int(win_state.get(type, {}).get("progress", 0))


# Color rolled for the active collect_color condition; -1 when not applicable.
func win_color() -> int:
	return int(win_state.get(WIN_COLLECT_COLOR, {}).get("color", -1))


func _win_entry(type: String) -> Dictionary:
	if not win_state.has(type):
		win_state[type] = {}
	return win_state[type]


func set_win_target(type: String, value: int) -> void:
	_win_entry(type)["target"] = value


func add_win_target(type: String, delta: int) -> void:
	set_win_target(type, win_target(type) + delta)


func set_win_progress(type: String, value: int) -> void:
	_win_entry(type)["progress"] = value


func add_win_progress(type: String, amount: int = 1) -> void:
	set_win_progress(type, win_progress(type) + amount)


# "max"-mode conditions (best wave / pop / cascade): keep the highest value seen.
func raise_win_progress(type: String, value: int) -> void:
	if value > win_progress(type):
		set_win_progress(type, value)


# True when the condition's win check passes (SCORE is judged by Main against
# target_score and is not handled here).
func win_met(type: String) -> bool:
	var spec: Dictionary = WIN_CONDITIONS.get(type, {})
	if spec.get("mode", "sum") == "rainbow":
		return is_rainbow_complete()
	var target: int = win_target(type)
	if spec.get("needs_target", false) and target <= 0:
		return false
	return win_progress(type) >= target


# Apply a win condition, resetting all progress and setting the new target.
# Idempotent: applying it again only resets the progress.
# color_override: pass the rolled color for WIN_COLLECT_COLOR (-1 = roll now).
func apply_win_condition(type: String, color_override: int = -1) -> void:
	win_condition_type = type
	win_state = {}
	var spec: Dictionary = WIN_CONDITIONS.get(type, {})
	if not spec.has("target") or type == WIN_SCORE:
		return
	var entry: Dictionary = {"progress": 0, "target": 0}
	if type == WIN_COLLECT_COLOR:
		entry["color"] = color_override if color_override >= 0 else randi() % 6
	entry["target"] = compute_target_for(type)
	if spec["mode"] == "rainbow":
		entry.erase("progress")
		entry["counts"] = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	win_state[type] = entry


# Substitute the {p} {t} {c} {k} placeholders used by WIN_CONDITIONS text fields.
func _fill_win_text(text: String, type: String) -> String:
	var color: int = win_color()
	return text.replace("{p}", str(win_progress(type))) \
		.replace("{t}", str(win_target(type))) \
		.replace("{c}", GameUI.shape_name(color)) \
		.replace("{k}", str(color))


# Round-cleared middle line for the result overlay ("" = none).
func win_result_line(type: String) -> String:
	return _fill_win_text(WIN_CONDITIONS.get(type, {}).get("win_text", ""), type)


# Run-ended text up to (not including) the "Round N - Run ended." footer.
# "" = use the generic score fallback.
func loss_result_text(type: String) -> String:
	return _fill_win_text(WIN_CONDITIONS.get(type, {}).get("loss_text", ""), type)


# Feedback-overlay detail suffix, e.g. "   3 / 9".
func win_debug_text(type: String) -> String:
	return _fill_win_text(WIN_CONDITIONS.get(type, {}).get("debug_text", ""), type)


# HUD progress text (BBCode) for a counter-style condition.
func win_hud_text(type: String) -> String:
	var spec: Dictionary = WIN_CONDITIONS.get(type, {})
	var progress: int = win_progress(type)
	var target: int = win_target(type)
	var check: String = " [x]" if progress >= target else ""
	match spec.get("hud_kind", "counter"):
		"color":
			return "%s  %d / %d%s" % [GameUI.shape_icon_bbcode(win_color(), 22), progress, target, check]
		"rainbow":
			# Per-color tally. Completed colors (count >= k) drop off the list so
			# the HUD only shows what's left. A no-break space keeps each icon
			# with its count (Godot has no [nobr] tag: it printed as text).
			var parts: Array = []
			for left in _rainbow_short_colors(type):
				parts.append("%s\u00a0%d/%d" % [
					GameUI.shape_icon_bbcode(left[0], 18), left[1], target])
			if parts.is_empty():
				return AeroTheme.tint("[color=accent_green]Rainbow complete [x][/color]")
			return "  ".join(parts)
	return AeroTheme.tint("%s  %d / %d%s" % [spec.get("hud", ""), progress, target, check])


# [color, count] for every color still short of the rainbow target, in color order.
func _rainbow_short_colors(type: String) -> Array:
	var counts: Dictionary = win_state.get(type, {}).get("counts", {})
	var short: Array = []
	for c in range(6):
		var count: int = int(counts.get(c, 0))
		if count < win_target(type):
			short.append([c, count])
	return short


# RoundIntro card texts for a condition: {"name": BBCode title, "goal": line}.
func win_card_texts(type: String, color: int) -> Dictionary:
	var spec: Dictionary = WIN_CONDITIONS.get(type, {})
	var name_text: String = spec.get("card_name", "").replace("{icon}", GameUI.shape_icon_bbcode(color, 24))
	var goal: String = spec.get("card_goal", "") \
		.replace("{t}", str(compute_target_for(type))) \
		.replace("{c}", GameUI.shape_name(color))
	return {"name": "[center]%s[/center]" % name_text, "goal": goal}


# --- Objective hover texts (#394) --------------------------------------------

# The plain-English explanation of `type` for a target (a number, or a list of the
# tier numbers) and, for collect_color, a color.
func win_explanation(type: String, target: String, color: int) -> String:
	return str(WIN_CONDITIONS.get(type, {}).get("explain", "")) \
		.replace("{t}", target) \
		.replace("{c}", GameUI.shape_name(color))


# Hover text for `type` as it stands this round. Score keeps no target here, so
# its caller passes the round's. Rainbow also names the colors still short.
func win_tooltip(type: String, target: int = -1) -> String:
	if target < 0:
		target = win_target(type)
	var text: String = win_explanation(type, str(target), win_color())
	if WIN_CONDITIONS.get(type, {}).get("mode", "") == "rainbow":
		var counts: Dictionary = win_state.get(type, {}).get("counts", {})
		var short: Array = []
		for c in range(6):
			var left: int = target - int(counts.get(c, 0))
			if left > 0:
				short.append("%s (%d more)" % [GameUI.shape_name(c), left])
		text += "\n" + ("All 6 colors are done." if short.is_empty() else "Still short: %s." % ", ".join(short))
	return text


# Hover text for the challenge row ("" = no challenge).
func challenge_tooltip() -> String:
	if challenge_type == "":
		return ""
	return "Optional %s challenge: %s\nMissing it costs nothing." % [
		challenge_tier_info(challenge_tier).get("name", ""), win_tooltip(challenge_type)]


# The objective a boss forces on its round, with its target at this ante:
# {"type", "target"}, or {} when the boss forces none. Main sets the round from
# it and the boss previews explain it.
func boss_objective(boss_id: String) -> Dictionary:
	var ante: int = get_ante()
	match boss_id:
		Bosses.BOSS_BOMB_TILES:
			return {"type": WIN_DEFUSE_BOMBS, "target": 2 + (ante - 1) * 2}
		Bosses.BOSS_JELLY:
			# Cells x layers, so the win bar counts each peeled layer.
			return {"type": WIN_JELLY, "target": mini(5 + (ante - 1), int(CHALLENGE_TARGET_CAPS[WIN_JELLY])) * jelly_boss_layers_for_ante(ante)}
		Bosses.BOSS_SPREADING_CC, Bosses.BOSS_SPREADING_CC_ENDLESS:
			return {"type": WIN_COTTON_CANDY, "target": compute_target_for(WIN_COTTON_CANDY)}
	return {}


func boss_objective_tooltip(boss_id: String) -> String:
	var objective: Dictionary = boss_objective(boss_id)
	if objective.is_empty():
		return ""
	return "Boss round goal: " + win_explanation(objective["type"], str(objective["target"]), -1)


# Pool of alt win conditions valid for THIS ante's boss/ante context. Shared
# by the challenge cards (`_roll_challenge_offers`) and Main's boss rounds so
# both stay in sync — F-006 existed because RoundIntro
# inlined a near-copy of this filter and drifted (missing WIN_CASCADE_SCORE,
# no ante-4 gate for WIN_WAVE_SCORE). Single source of truth: the "alt" /
# "min_ante" / "no_boss" / "needs_super_source" fields of WIN_CONDITIONS.
# Order = table order (random picks index into it). Rainbow is excluded under
# Blackout/Multi-Debuff (one color unmatchable); Super Activation needs a
# shape-category joker (supers only spawn for shapes the player owns).
func eligible_alt_pool() -> Array:
	var pool: Array = []
	for type in WIN_CONDITIONS.keys():
		var spec: Dictionary = WIN_CONDITIONS[type]
		if not spec.get("alt", false):
			continue
		if spec.get("no_boss", []).has(ante_boss_id):
			continue
		if get_ante() < int(spec.get("min_ante", 0)):
			continue
		if spec.get("needs_super_source", false) and not has_super_source():
			continue
		pool.append(type)
	return pool


# How many challenge cards RoundIntro shows: Branching Path adds a second.
func challenge_offer_count() -> int:
	return 2 if purchased_vouchers.has(Vouchers.VOUCHER_BRANCHING_PATH) else 1


# Draws the round's challenge cards, each a different condition. Conditions in
# `avoid` come up only when nothing else is left.
func _roll_challenge_offers(avoid: Array) -> Array:
	var pool: Array = eligible_alt_pool()
	pool.shuffle()
	var fresh: Array = pool.filter(func(t: String) -> bool: return not avoid.has(t))
	var rest: Array = pool.filter(func(t: String) -> bool: return avoid.has(t))
	var out: Array = []
	for type in (fresh + rest).slice(0, challenge_offer_count()):
		out.append({"type": type, "color": randi() % 6 if type == WIN_COLLECT_COLOR else -1})
	return out


# Makes sure this round has its challenge cards. True when they were just drawn:
# the caller saves then, so leaving and continuing never draws new ones (#142).
func ensure_challenge_offers() -> bool:
	if challenge_offers.size() == challenge_offer_count():
		return false
	challenge_offers = _roll_challenge_offers(ante_alt_offers_used)
	return true


# Foresight Permit (#142): one redraw of every challenge card per round.
func can_reroll_challenge() -> bool:
	return purchased_vouchers.has(Vouchers.VOUCHER_FORESIGHT_PERMIT) \
			and is_challenge_round() and not challenge_rerolled


# Replaces the challenge cards with conditions not on show now. False (and no
# change) when the round has no reroll left.
func reroll_challenge_offers() -> bool:
	if not can_reroll_challenge():
		return false
	challenge_rerolled = true
	challenge_offers = _roll_challenge_offers(challenge_offers.map(func(o: Dictionary) -> String: return o["type"]))
	return true


# --- Optional challenges (#317) ----------------------------------------------

# True when `type` accrues progress this round: it is the round objective or the
# accepted challenge. Board's per-condition hooks call this, never compare
# win_condition_type directly.
func tracks_win(type: String) -> bool:
	return win_condition_type == type or (challenge_type != "" and challenge_type == type)


func challenge_tier_info(tier: int) -> Dictionary:
	for t in CHALLENGE_TIERS:
		if int(t["id"]) == tier:
			return t
	return {}


# The Gold-tier target for `type` this round (#389); 0 for a spec-less type.
func challenge_full_target(type: String) -> int:
	var condition: int = compute_target_for(type)
	if condition <= 0:
		return 0
	var ramp: float = ROUND_TARGET_RAMP[get_round_in_ante() - 1]
	if WIN_CONDITIONS[type]["target"]["kind"] == "score_frac":
		return maxi(condition, roundi(float(condition) * CHALLENGE_SCORE_FRAC_RAISE * ramp))
	var score_growth: float = _score_base_for_ante(get_ante()) * ramp \
			/ (float(ANTE_BASE_TARGETS[0]) * ROUND_TARGET_RAMP[0])
	var raw: float = float(CHALLENGE_BASE_TARGETS[type]) * pow(score_growth, CHALLENGE_SCORE_EXPONENT)
	if purchased_vouchers.has(Vouchers.VOUCHER_MODEST_GOALS):
		raw *= 0.9
	if CHALLENGE_TARGET_CAPS.has(type):
		raw = minf(raw, float(CHALLENGE_TARGET_CAPS[type]))
	return maxi(condition, roundi(raw))


# Target for `type` at `tier`; 0 for an unknown tier or a spec-less type.
func challenge_target(type: String, tier: int) -> int:
	var info: Dictionary = challenge_tier_info(tier)
	var base: int = challenge_full_target(type)
	if info.is_empty() or base <= 0:
		return 0
	return maxi(1, roundi(float(base) * float(info["mult"])))


# RoundIntro goal line for a challenge tier, e.g. "Match 9 cotton candy".
func challenge_goal_text(type: String, tier: int, color: int) -> String:
	var goal: String = str(WIN_CONDITIONS.get(type, {}).get("card_goal", ""))
	goal = goal.replace("{t}", str(challenge_target(type, tier)))
	return goal.replace("{c}", GameUI.shape_name(color))


func challenge_gold(tier: int) -> int:
	var info: Dictionary = challenge_tier_info(tier)
	if info.is_empty():
		return 0
	return roundi(float(info["gold"]) * (1.0 + CHALLENGE_GOLD_PER_ANTE * float(get_ante() - 1)))


func clear_challenge() -> void:
	if challenge_type != "":
		win_state.erase(challenge_type)
	challenge_type = ""
	challenge_tier = 0
	pending_challenge_type = ""
	pending_challenge_tier = 0
	pending_challenge_color = -1


# Start the round's challenge. Call after apply_win_condition (which wipes
# win_state). Refused (and cleared) on a boss round, for an unknown tier, for a
# type that is not an alt condition, or when it is already the objective.
func apply_challenge(type: String, tier: int, color: int = -1) -> bool:
	clear_challenge()
	if type == "" or is_boss_round() or type == win_condition_type:
		return false
	if not WIN_CONDITIONS.get(type, {}).get("alt", false) or challenge_tier_info(tier).is_empty():
		return false
	var entry: Dictionary = {"progress": 0, "target": challenge_target(type, tier)}
	if type == WIN_COLLECT_COLOR:
		entry["color"] = color if color >= 0 else randi() % 6
	if WIN_CONDITIONS[type]["mode"] == "rainbow":
		entry.erase("progress")
		entry["counts"] = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	win_state[type] = entry
	challenge_type = type
	challenge_tier = tier
	return true


# Consume what RoundIntro stored. Returns true when a challenge started.
func consume_pending_challenge() -> bool:
	var type: String = pending_challenge_type
	var tier: int = pending_challenge_tier
	var color: int = pending_challenge_color
	pending_challenge_type = ""
	pending_challenge_tier = 0
	pending_challenge_color = -1
	return apply_challenge(type, tier, color)


func challenge_met() -> bool:
	return challenge_type != "" and win_target(challenge_type) > 0 and win_met(challenge_type)


# An accepted challenge that is not done yet: the Score goal does not end the
# round while one is open and swaps remain (#387).
func challenge_open() -> bool:
	return challenge_type != "" and not challenge_met()


# Compact HUD line for the challenge ("" = none). One short line: the left
# column has room for a single row under the swaps counter.
func challenge_hud_text() -> String:
	if challenge_type == "":
		return ""
	var spec: Dictionary = WIN_CONDITIONS.get(challenge_type, {})
	var progress: int = win_progress(challenge_type)
	var target: int = win_target(challenge_type)
	var what: String = str(spec.get("hud", ""))
	var tier_name: String = str(challenge_tier_info(challenge_tier).get("name", ""))
	match spec.get("hud_kind", "counter"):
		"color":
			what = "Collect %s" % GameUI.shape_name(win_color())
		"rainbow":
			# An icon and count per color still short (#395). The target is stated
			# once: "n/t" on all six does not fit the row, nor do icons over 15.
			var chips: Array = []
			for left in _rainbow_short_colors(challenge_type):
				chips.append("%s%d" % [GameUI.shape_icon_bbcode(left[0], 15), left[1]])
			var rest: String = "Rainbow  all 6 colors done [x]" if chips.is_empty() else "%s %s" % ["%d each:" % target if target < 10 else "x%d" % target, " ".join(chips)]
			return AeroTheme.tint("[color=gold_text]%s[/color] %s" % [tier_name, rest])
	var check: String = " [x]" if progress >= target else ""
	return AeroTheme.tint("[color=gold_text]%s[/color] %s  %d / %d%s" % [tier_name, what, progress, target, check])


# Pick a Joker for the top-tier reward: one the player does not own, weighted by
# rarity like the shop. "" when none is left.
func pick_reward_joker() -> String:
	var pool: Array = []
	var total: int = 0
	for j in Jokers.catalog():
		if joker_slots.has(j["id"]):
			continue
		pool.append(j)
		total += int(j.get("weight", 1))
	if pool.is_empty() or total <= 0:
		return ""
	var roll: int = randi() % total
	for j in pool:
		roll -= int(j.get("weight", 1))
		if roll < 0:
			return str(j["id"])
	return str(pool[0]["id"])


# Pay out the round's challenge (call once, when the round is won). Returns
# {"met": bool, "tier": name, "gold": int, "joker": id, "joker_name": str}; gold
# is already added (Greed Token applies). Clears the challenge. A missed or
# absent challenge returns {"met": false} and pays nothing.
func settle_challenge() -> Dictionary:
	if not challenge_met():
		clear_challenge()
		return {"met": false}
	var info: Dictionary = challenge_tier_info(challenge_tier)
	var gold_base: int = challenge_gold(challenge_tier)
	var out: Dictionary = {"met": true, "tier": str(info["name"]), "joker": "", "joker_name": ""}
	if info.get("joker", false):
		var jid: String = pick_reward_joker() if has_joker_slot_available() else ""
		if jid != "" and add_joker(jid):
			out["joker"] = jid
			out["joker_name"] = str(Jokers.by_id(jid).get("name", jid))
		else:
			gold_base += CHALLENGE_JOKER_FALLBACK_GOLD
	var gold_paid: int = int(float(gold_base) * gold_gain_multiplier())
	add_gold(gold_paid)
	out["gold"] = gold_paid
	clear_challenge()
	return out


# --- Win progress helpers (called by Board) ---------------------------------

# True when every color's match count meets the rainbow target.
func is_rainbow_complete() -> bool:
	var k: int = win_target(WIN_RAINBOW)
	if k <= 0:
		return false
	var counts: Dictionary = win_state.get(WIN_RAINBOW, {}).get("counts", {})
	for c in range(6):
		if int(counts.get(c, 0)) < k:
			return false
	return true


# --- Round stats (#99) ------------------------------------------------------
# Recorded EVERY round regardless of win condition so alt targets can be
# calibrated from real play. Never feeds back into gameplay. To add a stat:
# add it to stats_new() (int, or Array of 6 ints for per-colour), then call
# stat_add / stat_max / stat_color from the Board/Main hook (unguarded).
const STATS_HISTORY_MAX: int = 24
const STAT_COLORS: int = 6


func stats_new() -> Dictionary:
	return {
		"cascades": 0, "long": 0, "supers": 0, "big_pop": 0,
		"colors": [0, 0, 0, 0, 0, 0], "color_waves": [0, 0, 0, 0, 0, 0],
		"jelly": 0, "cotton": 0, "best_wave": 0, "best_cascade": 0,
		"swaps": 0, "sparks": 0, "edge_points": 0, "corner_refunds": 0, "pocket_points": 0,
		"floor_points": 0, "lane_refunds": 0, "magnet_recolors": 0,
		"hot_points": 0, "hot_spawned": 0, "hot_consumed": 0,
		"jelly_farmer_laid": 0, "jelly_farmer_pay": 0,
		"lightning": 0, "lightning_credited": 0, "lightning_wave_pop": 0,
		"charged_spawned": 0, "charged_start": 0, "starting_supers": 0, "stones_spawned": 0, "quarry_stones": 0, "glass_spawned": 0,
		"worn_growth": 0, "worn_points": 0,   # Worn Path (#355): levels gained, points added before multipliers
		"upgrade_glass": 0, "upgrade_seeds": 0, "stone_double_hits": 0,
		"paint_repainted": 0, "paint_cascades": 0,   # Paint (#136)
		"shatters": 0, "shard_pops": 0,   # glass candy (#122)
		# Glass build (#484): candies turned into glass, Shatterstorm before multipliers, most shatters in
		# one move, and glass from Glassworks
		"refracted": 0, "shatter_points": 0, "shatter_best": 0, "glassworks_glass": 0,
		"geode_glass": 0, "geode_seeds": 0,   # Geode drops (#120)
		# Seed build (#483): seeds hatched, Harvest before multipliers, planted seeds Rich Soil made uncommon
		# or rare, kept by Perennials, planted by Seedbed, and on the board now (or at the round's end)
		"seeds_hatched": 0, "harvest_points": 0, "rich_seeds": 0, "garden_kept": 0, "seedbed_seeds": 0, "seeds_left": 0,
		"stone_gold": 0,   # gold paid by Gold Seam (#119), after the gold multiplier
		"impacts": 0, "impact_pops": 0, "impact_best": 0, "stone_fall_max": 0, "crushed": 0,   # stone slams (#482)
		"upgrade_stones": 0, "bedrock_stones": 0, "ore_points": 0,   # Boulder, Bedrock, Dense Ore before multipliers (#482)
		"starter_jelly": 0, "starter_jelly_pay": 0,   # Jelly Starter (#485): layers laid, pay before multipliers
		"starter_supers": 0, "starter_wildcards": 0,   # Super Starter (#485), at round start
		"color_repaints": 0,   # Color Starter (#485): candies repainted
		"viruses": 0, "virus_recolors": 0,   # Virus (#153): how many appeared, candies they recolored
	}


func _stats_cur() -> Dictionary:
	if not round_stats.get("cur") is Dictionary or round_stats["cur"].is_empty():
		round_stats["cur"] = stats_new()
	return round_stats["cur"]


# Pure helpers: operate on the given stats dict, tolerate missing keys.
func stats_add(st: Dictionary, key: String, n: int = 1) -> void:
	st[key] = int(st.get(key, 0)) + n


func stats_max(st: Dictionary, key: String, v: int) -> void:
	st[key] = maxi(int(st.get(key, 0)), v)


func stats_color(st: Dictionary, key: String, color: int, n: int = 1) -> void:
	if color < 0 or color >= STAT_COLORS:
		return
	var arr: Array = Array(st[key]) if st.get(key) is Array else []
	while arr.size() < STAT_COLORS:
		arr.append(0)
	arr[color] = int(arr[color]) + n
	st[key] = arr


# Close a stats record into history and keep only the last `cap`.
func stats_roll(rs: Dictionary, rec: Dictionary, cap: int = STATS_HISTORY_MAX) -> void:
	var hist: Array = Array(rs["hist"]) if rs.get("hist") is Array else []
	hist.append(rec)
	while hist.size() > cap:
		hist.pop_front()
	rs["hist"] = hist
	rs["cur"] = {}


func stat_add(key: String, n: int = 1) -> void:
	stats_add(_stats_cur(), key, n)


func stat_max(key: String, v: int) -> void:
	stats_max(_stats_cur(), key, v)


func stat_color(key: String, color: int, n: int = 1) -> void:
	stats_color(_stats_cur(), key, color, n)


# Fresh round entry (Main._ready, not on a mid-round reload).
func stat_begin_round() -> void:
	round_stats["cur"] = stats_new()


# Round ended (Main._end_round, once). Stamps round/ante/win/won and rolls.
func stat_finish_round(won: bool) -> void:
	var rec: Dictionary = _stats_cur().duplicate(true)
	rec["round"] = round_number
	rec["ante"] = get_ante()
	rec["win"] = win_condition_type
	rec["won"] = won
	stats_roll(round_stats, rec)


# One-line digest of the last `n` finished rounds, ASCII only.
func round_stats_summary(n: int = 3) -> String:
	var hist: Array = Array(round_stats["hist"]) if round_stats.get("hist") is Array else []
	if hist.is_empty():
		return "(none)"
	var parts: PackedStringArray = PackedStringArray()
	for rec in hist.slice(maxi(0, hist.size() - n)):
		if not rec is Dictionary:
			continue
		parts.append("R%d %s %s cas%d lm%d sup%d pop%d bw%d bc%d sw%d j%d cc%d" % [
			int(rec.get("round", 0)), str(rec.get("win", "?")),
			"W" if bool(rec.get("won", false)) else "L",
			int(rec.get("cascades", 0)), int(rec.get("long", 0)),
			int(rec.get("supers", 0)), int(rec.get("big_pop", 0)),
			int(rec.get("best_wave", 0)), int(rec.get("best_cascade", 0)),
			int(rec.get("swaps", 0)), int(rec.get("jelly", 0)), int(rec.get("cotton", 0)),
		] + slam_note(rec) + seed_note(rec) + glass_note(rec))
	return " | ".join(parts)


# " seed<hatched>/<still on the board>" (#483), or "" for a round without seeds.
func seed_note(rec: Dictionary) -> String:
	var hatched: int = int(rec.get("seeds_hatched", 0))
	var left: int = int(rec.get("seeds_left", 0))
	return " seed%d/%d" % [hatched, left] if hatched + left > 0 else ""


# " glass<shatters>/<refracted>/<most shatters in a move>" (#484), or "" for a round without a shatter.
func glass_note(rec: Dictionary) -> String:
	if int(rec.get("shatters", 0)) <= 0:
		return ""
	return " glass%d/%d/%d" % [int(rec.shatters), int(rec.get("refracted", 0)), int(rec.get("shatter_best", 0))]


# " slam<slams>/<most pieces from one>/<longest fall>" for the Feedback screen (#482), or
# "" for a round without a slam.
func slam_note(rec: Dictionary) -> String:
	if int(rec.get("impacts", 0)) <= 0:
		return ""
	return " slam%d/%d/%d" % [int(rec.impacts), int(rec.get("impact_best", 0)), int(rec.get("stone_fall_max", 0))]


# Called by Board to increment cascade event count (for WIN_CASCADE_CHAIN).
func bump_cascade_events() -> void:
	add_win_progress(WIN_CASCADE_CHAIN)


# Called by Board per super activation (for WIN_SUPER_ACTIVATION).
func bump_supers_activated() -> void:
	add_win_progress(WIN_SUPER_ACTIVATION)


# Called by Board per long match group (size >= 4) (for WIN_LONG_MATCH).
func bump_long_matches() -> void:
	add_win_progress(WIN_LONG_MATCH)


# Called by Board for each color matched in a wave (for WIN_RAINBOW).
# color_type: int 0..5.
func bump_rainbow_color(color_type: int) -> void:
	var entry: Dictionary = _win_entry(WIN_RAINBOW)
	if not entry.has("counts"):
		entry["counts"] = {}
	entry["counts"][color_type] = int(entry["counts"].get(color_type, 0)) + 1


# Called by Board at end of each wave (for WIN_WAVE_SCORE).
func update_best_wave_score(wave_total: int) -> void:
	raise_win_progress(WIN_WAVE_SCORE, wave_total)


# Called by Board after popping a match resolution (for WIN_BIG_POP).
func update_best_pop_size(pop_count: int) -> void:
	raise_win_progress(WIN_BIG_POP, pop_count)


# Called by Board at the end of each cascade (for WIN_CASCADE_SCORE). Pass the
# summed wave_total across every wave in the cascade; we track the best across
# the round.
func update_best_cascade_score(cascade_total: int) -> void:
	raise_win_progress(WIN_CASCADE_SCORE, cascade_total)


# Trickle joker: bump the rolling match counter and return how many threshold
# rollovers occurred (= swaps to refund). Counter is run-scoped (B9) so it
# persists across rounds; Board owns the threshold constant.
func bump_trickle(amount: int, threshold: int) -> int:
	trickle_match_counter += amount
	var rollovers: int = 0
	while trickle_match_counter >= threshold:
		trickle_match_counter -= threshold
		rollovers += 1
	return rollovers


# --- Derived values ---------------------------------------------------------

func get_ante() -> int:
	return (round_number - 1) / ROUNDS_PER_ANTE + 1


func get_round_in_ante() -> int:
	return (round_number - 1) % ROUNDS_PER_ANTE + 1


func is_boss_round() -> bool:
	return get_round_in_ante() == ROUNDS_PER_ANTE


# True for the one round of an ante that offers an optional challenge (#342): the
# Shop opens RoundIntro before it. The only place that knows which round that is.
func is_challenge_round() -> bool:
	return get_round_in_ante() == 2


# The scene that opens the current round, and the save's scene hint for it.
func next_scene_hint() -> String:
	return "round_intro" if is_challenge_round() else "main"


# Set when load_game rolled a voucher the save does not hold yet: the Shop saves
# it, so quit + Continue cannot reroll it for free.
var voucher_rolled_on_load: bool = false


func get_starting_moves() -> int:
	# Spice Up: −1 swap per copy.  Greed Token: −2 swaps per copy.  @balance
	var penalty: int = count_permanent("spice_up") + count_permanent("greed_token") * 2  # @balance
	return STARTING_MOVES + pending_bonus_moves + count_permanent("loose_pockets") - penalty


# Called by Main at round start so the Extra Turns bonus only applies once.
func consume_pending_bonus_moves() -> void:
	pending_bonus_moves = 0


# Called by Main at round start to apply Banked Swaps purchased in the shop.
func consume_pending_banked_swaps() -> void:
	pending_banked_swaps = 0


# --- Gold -------------------------------------------------------------------


func add_gold(amount: int) -> void:
	gold += amount


# A super or on-match gold trigger: Easy Money's flat +1 per copy on `base`, then
# Greed Token. Other payouts add no Easy Money.
func add_trigger_gold(base: int) -> void:
	add_gold(int(float(base + count_permanent("easy_money")) * gold_gain_multiplier()))


func spend_gold(amount: int) -> bool:
	if gold < amount:
		return false
	gold -= amount
	return true


# --- Upgrades (#259) --------------------------------------------------------

func upgrade_count(id: String) -> int:
	if id == Upgrades.UPGRADE_COLOR_STARTER:
		return color_starter_copies.reduce(func(sum: int, n: int) -> int: return sum + n, 0)
	return int(upgrade_counts.get(id, 0))


# `color`: the candy color a Color Starter copy is for (#485); anything else is rolled.
# Other upgrades ignore it.
func add_upgrade(id: String, color: int = -1) -> void:
	if id == Upgrades.UPGRADE_COLOR_STARTER:
		var c: int = color if is_candy_color(color) else Upgrades.roll_color(color_starter_copies)
		color_starter_copies[c] += 1
		return
	upgrade_counts[id] = upgrade_count(id) + 1


# Price of the next copy of upgrade `id`.
func upgrade_cost(id: String) -> int:
	return Upgrades.cost_of(id, upgrade_count(id))


# Buy one more copy of upgrade `id`. False (and nothing spent) when the id is
# unknown, already at its copy limit, or the player can't afford it.
func buy_upgrade(id: String, color: int = -1) -> bool:
	if Upgrades.by_id(id).is_empty():
		push_error("[RunData] buy_upgrade: unknown upgrade '%s'" % id)
		return false
	if Upgrades.at_max(id):
		return false
	if not spend_gold(upgrade_cost(id)):
		return false
	add_upgrade(id, color)
	return true


# --- Items ------------------------------------------------------------------

func count_permanent(item_id: String) -> int:
	var n: int = 0
	for x in permanent_items:
		if x == item_id:
			n += 1
	return n


# Buffer (#248): each owned copy adds BUFFER_CHANCE_PER_COPY to the chance that a
# swap costs nothing, capped at BUFFER_CHANCE_CAP. Tune the percentages here.
const BUFFER_CHANCE_PER_COPY: float = 0.10
const BUFFER_CHANCE_CAP: float = 0.75

func buffer_chance() -> float:
	return minf(BUFFER_CHANCE_CAP, BUFFER_CHANCE_PER_COPY * float(count_permanent("buffer")))


# Geode (#120): each owned copy adds GEODE_CHANCE_PER_COPY to the chance that a
# broken stone leaves something in its cell, capped at GEODE_CHANCE_CAP. A drop
# is a glass candy with chance GEODE_GLASS_SHARE, otherwise a seed.
const GEODE_CHANCE_PER_COPY: float = 0.30   # @balance: placeholder, tune after playtest
const GEODE_CHANCE_CAP: float = 0.90        # @balance: placeholder
const GEODE_GLASS_SHARE: float = 0.50       # @balance: placeholder

func geode_chance() -> float:
	return minf(GEODE_CHANCE_CAP, GEODE_CHANCE_PER_COPY * float(count_permanent("geode")))


# Gold Seam (#119): every owned copy gives each broken stone its own roll, at
# GOLD_SEAM_CHANCE, to pay GOLD_SEAM_GOLD gold (before gold_gain_multiplier()).
const GOLD_SEAM_CHANCE: float = 0.25   # @balance: owner decision on #119, final numbers wait for the economy (#84)
const GOLD_SEAM_GOLD: int = 2          # @balance: same

# Gold paid for `hits` winning rolls, after the gold multiplier.
func gold_seam_pay(hits: int) -> int:
	return int(float(maxi(hits, 0) * GOLD_SEAM_GOLD) * gold_gain_multiplier())


# Cached map: tile_type (0..5) → spawn_tilt item id. Built lazily once because
# Board calls spawn_tilt_copies() on every tile refill — scanning the catalog
# each call is wasted work.
var _spawn_tilt_id_by_type: Dictionary = {}


# Sum of Spawn Tilt copies held for a given color (0..5). Hot path: called
# from Board's tile-spawn RNG.
func spawn_tilt_copies(tile_type: int) -> int:
	if _spawn_tilt_id_by_type.is_empty():
		for item in Items.catalog():
			if item.get("effect", "") == "spawn_tilt":
				_spawn_tilt_id_by_type[int(item.get("tile_type", -1))] = item.get("id", "")
	var id: String = _spawn_tilt_id_by_type.get(tile_type, "")
	if id == "":
		return 0
	return count_permanent(id)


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
# Returns true if the item was applied successfully, false if it failed (e.g.
# no joker slot available, missing id). Caller should refund gold on false.
func apply_purchase(item: Dictionary) -> bool:
	var item_id: String = item.get("id", "")
	if item.get("is_joker", false):
		if item_id.is_empty():
			push_error("[RunData] apply_purchase: joker dict missing 'id': " + str(item))
			return false
		var modifier: Dictionary = {}
		var is_negative: bool = item.get("is_negative", false)
		if is_negative:
			modifier["is_negative"] = true
			# Negative jokers grant their own slot — bumping bonus_joker_slots
			# is what makes them "free": the slot-count check below now passes,
			# and HUDs that iterate JOKER_SLOT_LIMIT + bonus_joker_slots render
			# the extra panel. Sell rolls this back in sell_joker_at().
			bonus_joker_slots += 1
		var ok: bool = add_joker(item_id, modifier, int(item.get("printed_color", -1)))
		if not ok:
			if is_negative:
				bonus_joker_slots = max(0, bonus_joker_slots - 1)
			push_error("[RunData] apply_purchase: add_joker('%s') returned false." % item_id)
		return ok
	var category: String = item.get("category", "")
	var effect: String = item.get("effect", "")
	if item_id.is_empty():
		push_error("[RunData] apply_purchase: item dict missing 'id': " + str(item))
		return false
	match category:
		"instant":
			if effect == "extra_turns":
				pending_bonus_moves += 5
			elif effect == "banked_swap":
				pending_banked_swaps += 1
		"consumable":
			consumables.append(item_id)
			# Sugar Rush previously auto-granted 3 charges on purchase, which
			# left a permanent "1x sugar_rush" badge in inventory with no way
			# to use it again once charges spent (Tommy May-17 feedback). Now
			# charges are granted in Main._on_sugar_rush_pressed when the player
			# clicks the use button — proper activation flow like other
			# consumables.
		"permanent":
			permanent_items.append(item_id)
		"voucher":
			purchased_vouchers.append(item_id)
			if item_id == Vouchers.VOUCHER_EXTRA_JOKER_SLOT:
				bonus_joker_slots += 1
	return true


# --- Voucher effect helpers -------------------------------------------------
#
# Each helper returns the *effective* value of a knob the vouchers tune,
# defaulting to vanilla behavior.
#
# Callers should prefer these helpers over inline `purchased_vouchers.has()`
# checks so all voucher logic for a given knob lives in one place.

# End-of-round gold for leftover swaps, before Greed Token (#258, grill round 6
# Q53): the first LEFTOVER_FULL_PAY_SWAPS unused swaps pay LEFTOVER_FULL_PAY
# each, every further one LEFTOVER_TAIL_PAY. Generous Pension adds +2 to every
# leftover swap (12g, then 3g). Was a flat 10g per swap, which let a strong
# round pay 100g+ and filled joker slots by ante 2.
# Used by: Main._end_round.
const LEFTOVER_FULL_PAY_SWAPS: int = 5   # @balance
const LEFTOVER_FULL_PAY: int = 10        # @balance
const LEFTOVER_TAIL_PAY: int = 1         # @balance
const GENEROUS_PENSION_BONUS: int = 2    # @balance

func leftover_swap_gold(swaps: int) -> int:
	if swaps <= 0:
		return 0
	var bonus: int = GENEROUS_PENSION_BONUS if purchased_vouchers.has(Vouchers.VOUCHER_GENEROUS_PENSION) else 0
	var full: int = mini(swaps, LEFTOVER_FULL_PAY_SWAPS)
	var tail: int = swaps - full
	return full * (LEFTOVER_FULL_PAY + bonus) + tail * (LEFTOVER_TAIL_PAY + bonus)


# Interest on `held` gold, before Greed Token: round-end interest and Interest Spike.
func interest_for(held: int) -> int:
	return mini((held / effective_interest_divisor()) * 10, effective_interest_cap())


# Divisor for the interest formula: interest = (gold / divisor) * 10.
# Vanilla: 50. Lower divisor = more generous interest.
# Used by: interest_for.
func effective_interest_divisor() -> int:
	if purchased_vouchers.has(Vouchers.VOUCHER_COMPOUND_INTEREST):
		return 40
	return 50


# Max gold paid by interest (round-end interest and Interest Spike). Vanilla 50;
# Raised Interest Cap voucher doubles it.
func effective_interest_cap() -> int:
	return 100 if purchased_vouchers.has(Vouchers.VOUCHER_RAISED_INTEREST_CAP) else 50


# Fraction of original cost refunded when selling a joker/item. Vanilla: 0.5.
# Used by: get_joker_sell_price + item-sell logic.
func effective_sell_refund_pct() -> float:
	if purchased_vouchers.has(Vouchers.VOUCHER_PAWN_SHOP):
		return 0.75
	return 0.5


# Number of item/joker offers shown in the shop. Vanilla: 3 (Shop.NUM_OFFERS).
# Used by: Shop._roll_offers, Shop._ready.
func effective_shop_offer_count() -> int:
	return 4 if purchased_vouchers.has(Vouchers.VOUCHER_WIDER_SELECTION) else 3


# Per-offer chance of a "Negative" modifier rolling. Vanilla: NEGATIVE_OFFER_CHANCE (0.08).
# Used by: Shop._roll_negative_offers (Shop.gd:240).
func effective_negative_chance() -> float:
	if purchased_vouchers.has(Vouchers.VOUCHER_NEGATIVE_MIRROR):
		return NEGATIVE_OFFER_CHANCE * 2.0
	return NEGATIVE_OFFER_CHANCE


# Flat multiplier bonus the Cascade Boost voucher adds to every cascade wave
# (depth >= 1), additive with Cascade Bonus items and usable without them.
# Vanilla: 0.0. Used by: BoardScorer._live_cascade_multiplier.
const CASCADE_BOOST_FLAT: float = 0.5
func cascade_flat_bonus() -> float:
	if purchased_vouchers.has(Vouchers.VOUCHER_CASCADE_BOOST):
		return CASCADE_BOOST_FLAT
	return 0.0


# Effective reroll cost, applying all reroll-related voucher effects in order.
# Vanilla: base + reroll_count * increment.
#
# Stacking rule (locked in 2026-05-13):
#   1) Free Reroll → first reroll of each shop visit is free (reroll_count == 0).
#   2) Stable Rerolls → drops escalation; base only, no increment.
#   3) Half-Price Rerolls → halves the result.
#   4) Floored at 0.
#
# CONCURRENT-EDIT ZONE: Tommy fills Stable Rerolls, Austin fills Free Reroll.
# Half-Price Rerolls is existing (read here, not in Shop._current_reroll_cost).
# Used by: Shop._current_reroll_cost (Shop.gd:319).
func effective_reroll_cost(reroll_count: int, base: int, increment: int) -> int:
	# Pre-EA balance (Jory 2026-05-19) — reroll-cap voucher snowball was the
	# dominant winning strategy: Stable Rerolls flattened cost at 5g and
	# 1000+ gold/round meant unlimited rerolls. Base now scales with ante so
	# late-game shops can't be brute-forced for the perfect offer.
	# ante 1: 5  ·  ante 4: 11  ·  ante 8: 19  ·  ante 12 (endless): 27
	var ante_scaled_base: int = base + (get_ante() - 1) * REROLL_BASE_PER_ANTE
	# Free Reroll: first reroll of each shop visit is free. Applied before
	# escalation and Half-Price Rerolls so the discount is unambiguous.
	if reroll_count == 0 and purchased_vouchers.has(Vouchers.VOUCHER_FREE_REROLL):
		return 0
	var effective_increment: int = increment
	if purchased_vouchers.has(Vouchers.VOUCHER_STABLE_REROLLS):
		effective_increment = 0
	var cost: int = ante_scaled_base + reroll_count * effective_increment
	if purchased_vouchers.has(Vouchers.VOUCHER_HALF_PRICE_REROLLS):
		cost = cost / 2
	return max(0, cost)


# --- Tommy's items pack helpers — May 14 2026 --------------------------------

# Greed Token: multiplicative gold-gain bonus. 1.0 = no bonus, 1.25 = +25%.
# Applied at every gold-gain site (Penny, Gold Vein, etc.) after Easy Money's
# flat additive bonus so the order is: base + easy_money flat → × greed_token.
# Stacks multiplicatively per copy — 2 copies = ×1.25² ≈ ×1.5625.  @balance
func gold_gain_multiplier() -> float:
	var copies: int = count_permanent("greed_token")
	if copies == 0:
		return 1.0
	return pow(1.25, float(copies))  # @balance


# Spice Up: flat +25% score multiplier applied to wave base, per copy.
# Additive within itself (2 copies = +50%), then combined with other multipliers.
func spice_up_mult() -> float:
	var copies: int = count_permanent("spice_up")
	if copies == 0:
		return 1.0
	return 1.0 + 0.25 * float(copies)


# --- Jokers -----------------------------------------------------------------

func is_joker_negative(joker_id: String) -> bool:
	return bool(joker_modifiers.get(joker_id, {}).get("is_negative", false))


# Reconcile bonus_joker_slots from its two authoritative sources:
# extra_joker_slot vouchers and negative-modifier jokers. Used when bulk
# clearing state (e.g. DebugMenu) where individual increment/decrement paths
# would be tedious and easy to get wrong.
func recompute_bonus_joker_slots() -> void:
	var n: int = 0
	for v in purchased_vouchers:
		if v == Vouchers.VOUCHER_EXTRA_JOKER_SLOT:
			n += 1
	for jid in joker_modifiers.keys():
		if bool(joker_modifiers[jid].get("is_negative", false)):
			n += 1
	bonus_joker_slots = n


# Is there room for another joker in the player's slots?
func has_joker_slot_available() -> bool:
	return joker_slots.size() < JOKER_SLOT_LIMIT + bonus_joker_slots


# Append a joker to the end of the slots. Slot order is the player's: it is
# never re-sorted, only changed by move_joker (drag to reorder, #139).
# Shop is expected to check has_joker_slot_available() before calling.
# `modifier` is an optional dict of per-joker flags (e.g. {"is_negative": true}).
# Negative jokers are NOT special-cased here — the caller (apply_purchase) is
# responsible for granting +1 bonus_joker_slot before calling so the slot check
# passes naturally, and for refunding the slot on sell/remove.
# `color` is the printed color (#135); anything that is not a candy color is rolled.
func add_joker(joker_id: String, modifier: Dictionary = {}, color: int = -1) -> bool:
	if joker_id.is_empty():
		push_error("[RunData] add_joker: received empty joker id — skipping.")
		return false
	if not has_joker_slot_available():
		push_error("[RunData] add_joker: no slot available for '%s' (slots: %d/%d)." % [
			joker_id, joker_slots.size(), JOKER_SLOT_LIMIT + bonus_joker_slots,
		])
		return false
	if not modifier.is_empty():
		joker_modifiers[joker_id] = modifier.duplicate()
	_sync_joker_colors()
	joker_slots.append(joker_id)
	joker_colors.append(color if is_candy_color(color) else roll_printed_color())
	return true


# Move the joker at slot `from` to slot `to`, shifting the ones between (#139).
# The player sets the order by dragging in JokerHud; there is no auto-sort, and
# joker_slots is a saved field, so the order survives save/load. Order matters
# for slot-aware jokers: Apprentice replays the first on_match joker (left to
# right) that would fire, and the neighbour jokers (#138) read their neighbours.
func move_joker(from: int, to: int) -> bool:
	if from < 0 or from >= joker_slots.size() or to < 0 or to >= joker_slots.size():
		return false
	if from == to:
		return false
	_sync_joker_colors()
	var jid: String = joker_slots[from]
	joker_slots.remove_at(from)
	joker_slots.insert(to, jid)
	var color: int = joker_colors[from]
	joker_colors.remove_at(from)
	joker_colors.insert(to, color)
	return true


# Remove the joker at the given slot index without refunding gold. Used
# for internal cleanup (e.g. if a joker is forcibly removed by some effect).
func remove_joker_at(index: int) -> bool:
	if index < 0 or index >= joker_slots.size():
		return false
	var jid: String = joker_slots[index]
	var was_negative: bool = is_joker_negative(jid)
	_sync_joker_colors()
	joker_slots.remove_at(index)
	joker_colors.remove_at(index)
	joker_modifiers.erase(jid)
	if was_negative:
		bonus_joker_slots = max(0, bonus_joker_slots - 1)
	# Selling/removing the last copy of the polished joker clears the polish.
	if polished_joker_id == jid and not joker_slots.has(jid):
		polished_joker_id = ""
	if jid == "stonks" and not joker_slots.has("stonks"):
		stonks_value = 0
	return true


# Returns the current sell price for a joker. For most jokers this is the
# static catalog value; for Stonks it's the accumulated stonks_value with a
# $5 floor so re-selling immediately after purchase isn't pure profit.
func get_joker_sell_price(joker_id: String) -> int:
	if joker_id == "stonks":
		return max(STONKS_SELL_FLOOR, stonks_value)
	var catalog_cost: int = int(Jokers.by_id(joker_id).get("cost", 0))
	var effective_cost: float = float(catalog_cost)
	if is_joker_negative(joker_id):
		effective_cost *= NEGATIVE_COST_MULT
	return int(effective_cost * effective_sell_refund_pct())


# What every owned joker but Portfolio would sell for (ownership, so joker_slots).
func portfolio_sell_total() -> int:
	var total: int = 0
	for jid in joker_slots:
		if jid != "portfolio":
			total += get_joker_sell_price(jid)
	return total


# Sell the joker at the given slot index. Refunds get_joker_sell_price to gold
# and clears the slot. Returns the gold refunded, or 0 on failure.
# Selling is legal mid-round — caller (Main) just needs to refresh the HUD.
func sell_joker_at(index: int) -> int:
	if index < 0 or index >= joker_slots.size():
		return 0
	var jid: String = joker_slots[index]
	var was_negative: bool = is_joker_negative(jid)
	var refund: int = get_joker_sell_price(jid)
	_sync_joker_colors()
	joker_slots.remove_at(index)
	joker_colors.remove_at(index)
	joker_modifiers.erase(jid)
	if was_negative:
		# Negative joker grants its own slot on purchase — selling it gives the
		# slot back. Match-paired with apply_purchase's bonus_joker_slots += 1.
		bonus_joker_slots = max(0, bonus_joker_slots - 1)
	# Selling the last copy of the polished joker clears the polish.
	if polished_joker_id == jid and not joker_slots.has(jid):
		polished_joker_id = ""
	# Selling the last Stonks resets its accumulated value so a re-buy starts fresh.
	if jid == "stonks" and not joker_slots.has("stonks"):
		stonks_value = 0
	add_gold(refund)
	return refund


# Does the player own at least one joker in the given shape category?
# Board uses this to gate super candy spawning. Matching never depends on it: a
# 2×2 square is a match for everyone (#161).
func has_joker_for_shape(shape_category: String) -> bool:
	for jid in active_jokers():
		var j: Dictionary = Jokers.by_id(jid)
		if j.get("category", "") == shape_category:
			return true
	return false


# The rightmost joker that makes super candies (a Mirror counts as what it copies), or
# "": the power the Super Converter hands out (#152).
func super_maker() -> String:
	for i in range(joker_slots.size() - 1, -1, -1):
		var jid: String = effective_joker_at(i)
		if Jokers.is_shape_category(Jokers.by_id(jid).get("category", "")):
			return jid
	return ""


# False for an item that would do nothing in this run. Whatever sells or gives random
# items asks this first.
func can_use_item(item: Dictionary) -> bool:
	return not item.get("needs_super_joker", false) or super_maker() != ""


# True if the player owns ANY shape-category joker — i.e. there's a path to
# spawning super candies this run. Used to gate WIN_SUPER_ACTIVATION offers
# (without a shape joker, _plan_super_candy_spawns produces nothing and the
# condition is unwinnable).
func has_super_source() -> bool:
	for cat in ["shape_4", "shape_5", "shape_intersection", "shape_square"]:
		if has_joker_for_shape(cat):
			return true
	return false


# Returns all joker dicts in a given shape category, in slot order.
# Used by Board when spawning a super candy to collect the effect list.
func get_jokers_for_shape(shape_category: String) -> Array:
	return get_jokers_for_category(shape_category)


# Generic: all jokers in any category (including "on_match" / "passive").
func get_jokers_for_category(category: String) -> Array:
	var out: Array = []
	for jid in active_jokers():   # a Mirror's copy counts like an owned copy (#140)
		var j: Dictionary = Jokers.by_id(jid)
		if j.get("category", "") == category:
			out.append(j)
	return out


# --- Save / Load ------------------------------------------------------------

const SAVE_PATH: String = "user://save_data.json"

# Consumable ids removed from the shop catalog, mapped to the gold refunded when
# an old save still holds one (their old shop price). color_sense became the passive
# idle hint (#92); the other five were cut in #82.
const REMOVED_CONSUMABLE_REFUNDS: Dictionary = {
	"color_sense": 15, "bomb_diffuser": 30, "antidote": 35, "blackout_buster": 30,
	"jelly_solvent": 50, "cotton_spinner": 22,
}


# Voucher ids removed from the catalog, mapped to the price paid, refunded when an old
# save still owns one. steady_hand lost its only effect in #342 and was retired in #343.
const REMOVED_VOUCHER_REFUNDS: Dictionary = {"steady_hand": 175}


# Pure: drops removed consumable ids from a saved list and totals their refund.
# Returns {"consumables": Array, "refund": int}. Does not touch RunData state.
static func strip_removed_consumables(list: Array) -> Dictionary:
	var kept: Array = []
	var refund: int = 0
	for id in list:
		if REMOVED_CONSUMABLE_REFUNDS.has(id):
			refund += int(REMOVED_CONSUMABLE_REFUNDS[id])
		else:
			kept.append(id)
	return {"consumables": kept, "refund": refund}

# Populated by load_game() and consumed once by Main._ready(). Holds the full
# board/score/move state from a mid-round quit so it can be restored on reload.
var _saved_round_state: Dictionary = {}


# Returns true if a save file exists on disk.
func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)


# Returns just the round_number from the save without fully loading it, so the
# start menu can show "Continue (Round N)". Returns -1 on any failure.
func peek_save_round() -> int:
	if not FileAccess.file_exists(SAVE_PATH):
		return -1
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return -1
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		return -1
	var data = json.get_data()
	if not data is Dictionary:
		return -1
	return int(data.get("round_number", 1))


# Serialize the current RunData state to disk.
# scene_hint  — "main" or "shop": tells the start menu which scene to load.
# round_state — optional dict from Board.serialize() + score + moves_remaining.
#               Empty dict (default) means no mid-round state (shop / round start).
func set_shop_state(offer_ids: Array, reroll_count: int, offer_modifiers: Array = [], upgrade_ids: Array = [], upgrade_color: int = -1) -> void:
	_shop_state = {
		"offer_ids": offer_ids.duplicate(),
		"offer_modifiers": offer_modifiers.duplicate(true),
		"reroll_count": reroll_count,
		"upgrade_ids": upgrade_ids.duplicate(),   # the Upgrades row (#259)
		"upgrade_color": upgrade_color,   # the Color Starter card's color, -1 without it (#485)
	}


func get_shop_state() -> Dictionary:
	return _shop_state


# Bump when the save layout changes in a way that needs _migrate_save() work.
# Saves written before this existed have no "save_version" and count as 0.
const SAVE_VERSION: int = 8

# Every RunData field persisted at the top level of the save file. The JSON key
# equals the field name unless SAVE_KEY_OVERRIDES says otherwise. To persist a
# new field: add its name here (and a SAVE_DEFAULTS entry if its missing-key
# default is not the type's zero value). tests/suite.gd reflects over every
# RunData var and fails if one is neither here nor in UNSAVED_ALLOWLIST.
const SAVED_FIELDS: Array = [
	"gold", "round_number", "permanent_items", "consumables",
	"pending_bonus_moves", "pending_banked_swaps", "joker_slots", "joker_colors", "joker_modifiers",
	"_shop_state",
	"win_condition_type", "win_state",
	"stonks_value", "polished_joker_id", "current_boss_id", "ante_boss_id",
	"boss_rerolled_this_run", "purchased_vouchers",
	"ante_voucher_id", "bonus_joker_slots", "blackout_color",
	"pending_win_condition", "pending_win_condition_color", "ante_alt_offers_used",
	"quick_hands_available", "saving_grace_used", "skip_tokens_used_this_ante",
	# Tommy's items pack
	"sugar_rush_charges", "first_strike_used", "echo_used", "apprentice_used",
	"wax_joker_id", "gravity_wedge_armed", "sticky_candy_armed",
	"max_cascade_depth_this_round", "trickle_match_counter", "orchard_hatches", "seed_hatches", "garden",
	"glassblower_shatters", "quarry_stones",
	"round_stats", "upgrade_counts", "color_starter_copies",
	"challenge_type", "challenge_tier", "pending_challenge_type", "pending_challenge_tier",
	"pending_challenge_color", "challenge_offers", "challenge_rerolled",
]

# JSON key differs from the field name (kept for compatibility with old saves).
const SAVE_KEY_OVERRIDES: Dictionary = {"_shop_state": "shop_state"}

# Value used when a key is missing from the save, where it is not the zero
# value of the field's type.
const SAVE_DEFAULTS: Dictionary = {
	"win_condition_type": WIN_SCORE,
	"pending_win_condition_color": -1,
	"pending_challenge_color": -1,
	"blackout_color": -1,
	"color_starter_copies": [0, 0, 0, 0, 0, 0],
}

# Minimum clamps applied on load.
const SAVE_MIN_VALUES: Dictionary = {
	"gold": 0, "round_number": 1, "pending_bonus_moves": 0, "pending_banked_swaps": 0,
}

# Fields filled/validated by dedicated code in load_game (not the generic path).
const SAVE_SPECIAL_LOAD: Array = [
	"joker_slots", "joker_colors", "joker_modifiers", "win_state",
	"_shop_state", "upgrade_counts", "color_starter_copies", "challenge_offers",
]


func _save_key(field: String) -> String:
	return SAVE_KEY_OVERRIDES.get(field, field)


func save_game(scene_hint: String = "main", round_state: Dictionary = {}) -> void:
	if PlaytestBoot.no_save:
		return   # a playtest boot (PlaytestBoot) never overwrites the real run
	var data: Dictionary = {
		"save_version": SAVE_VERSION,
		"scene": scene_hint,
		"round_state": round_state,
	}
	for field in SAVED_FIELDS:
		var v = get(field)
		data[_save_key(field)] = v.duplicate(true) if (v is Array or v is Dictionary) else v
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("[RunData] Could not write save file: " + SAVE_PATH)
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()


# Upgrade a parsed save dict to SAVE_VERSION. Pure: returns a new dict, never
# touches RunData. Absent keys are left absent (load_game applies defaults and
# uses absence to decide whether to backfill boss / voucher rolls).
func _migrate_save(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	var version: int = int(out.get("save_version", 0))
	if version < 1:
		# v0 -> v1: legacy joker id "free_swap" was renamed "reckless".
		var js = out.get("joker_slots", null)
		if js is Array:
			for i in range(js.size()):
				if js[i] == "free_swap":
					js[i] = "reckless"
	if version < 2 and not out.has("win_state"):
		# v1 -> v2 (#89): the per-condition RunData fields became win_state.
		out["win_state"] = _legacy_win_state(out)
	if version < 2:
		for spec in WIN_CONDITIONS.values():
			for key in spec.get("legacy", {}).values():
				out.erase(key)
	if version < 3:
		# v2 -> v3 (#82): removed consumables are refunded.
		if out.get("consumables", null) is Array:
			var stripped: Dictionary = strip_removed_consumables(out["consumables"])
			out["consumables"] = stripped["consumables"]
			if int(stripped["refund"]) > 0:
				out["gold"] = int(out.get("gold", 0)) + int(stripped["refund"])
	if version < 4:
		# v3 -> v4 (#83): Match Mulligan merged into Sticky Candy.
		var cons = out.get("consumables", null)
		if cons is Array:
			for i in range(cons.size()):
				if cons[i] == "match_mulligan":
					cons[i] = "sticky_candy"
		if bool(out.get("mulligan_armed", false)):
			out["sticky_candy_armed"] = true
		out.erase("mulligan_armed")
	if version < 5:
		# v4 -> v5 (#248): the Buffer joker became a stackable permanent item.
		# Each owned Buffer joker becomes one Buffer item (modifier entry dropped).
		var slots = out.get("joker_slots", null)
		if slots is Array:
			var n: int = 0
			var kept: Array = []
			for jid in slots:
				if jid == "buffer":
					n += 1
				else:
					kept.append(jid)
			if n > 0:
				out["joker_slots"] = kept
				var perm: Array = Array(out.get("permanent_items", []))
				for _i in range(n):
					perm.append("buffer")
				out["permanent_items"] = perm
		var bjm = out.get("joker_modifiers", null)
		if bjm is Dictionary:
			# A Negative Buffer joker came with its own slot; it leaves too (#468).
			var mod = bjm.get("buffer", null)
			if mod is Dictionary and bool(mod.get("is_negative", false)):
				out["bonus_joker_slots"] = maxi(0, int(out.get("bonus_joker_slots", 0)) - 1)
			bjm.erase("buffer")
		out.erase("buffer_used")
		if out.get("polished_joker_id", "") == "buffer":
			out["polished_joker_id"] = ""
	if version < 6:
		# v5 -> v6 (#135): each joker has a printed color. Paint keeps the run's Paint
		# color; load_game rolls the rest (this stays pure). After the Buffer step,
		# which removes slots.
		var owned = out.get("joker_slots", null)
		if owned is Array and not out.has("joker_colors"):
			var colors: Array = []
			for jid in owned:
				colors.append(out.get("paint_color", -1) if str(jid) == "paint" else -1)
			out["joker_colors"] = colors
		out.erase("paint_color")
	if version < 7:
		# v6 -> v7 (#342): an unbought offer of a voucher that is no longer offered
		# (Lucky Spawn) is dropped, so load_game rolls another.
		var purchased = out.get("purchased_vouchers", [])
		if str(out.get("ante_voucher_id", "")) in Vouchers.NOT_OFFERED and not (purchased is Array and purchased.has(out["ante_voucher_id"])):
			out.erase("ante_voucher_id")
	if version < 8:
		# v7 -> v8 (#343): removed vouchers are refunded. One that was this ante's
		# offer, bought or not, makes room for another (load_game rolls it).
		var vouchers = out.get("purchased_vouchers", null)
		if vouchers is Array:
			for id in REMOVED_VOUCHER_REFUNDS:
				if vouchers.has(id):
					vouchers.erase(id)
					out["gold"] = int(out.get("gold", 0)) + int(REMOVED_VOUCHER_REFUNDS[id])
		if REMOVED_VOUCHER_REFUNDS.has(str(out.get("ante_voucher_id", ""))):
			out.erase("ante_voucher_id")
	if version > SAVE_VERSION:
		push_warning("[RunData] Save is version %d, newer than supported %d; loading best-effort." % [version, SAVE_VERSION])
	if version < 1:
		# The renamed joker id also keys joker_modifiers.
		var jm = out.get("joker_modifiers", null)
		if jm is Dictionary and jm.has("free_swap"):
			if not jm.has("reckless"):
				jm["reckless"] = jm["free_swap"]
			jm.erase("free_swap")
	out["save_version"] = SAVE_VERSION
	return out


# Build win_state from the pre-v2 per-field keys (WIN_CONDITIONS[*].legacy).
# Entries that are all-zero and not the active condition are dropped: v1 saves
# carried a zeroed field for every condition.
func _legacy_win_state(data: Dictionary) -> Dictionary:
	var ws: Dictionary = {}
	var active: String = str(data.get("win_condition_type", WIN_SCORE))
	for type in WIN_CONDITIONS.keys():
		var legacy: Dictionary = WIN_CONDITIONS[type].get("legacy", {})
		if legacy.is_empty():
			continue
		var entry: Dictionary = {}
		var nonzero: bool = false
		for part in ["progress", "target"]:
			if legacy.has(part) and data.has(legacy[part]):
				entry[part] = int(data[legacy[part]])
				nonzero = nonzero or entry[part] != 0
		if legacy.has("color") and data.has(legacy["color"]):
			entry["color"] = int(data[legacy["color"]])
			nonzero = nonzero or entry["color"] >= 0
		if legacy.has("counts") and data.get(legacy["counts"], null) is Dictionary:
			var counts: Dictionary = {}
			for k in data[legacy["counts"]].keys():
				counts[int(k)] = int(data[legacy["counts"]][k])
				nonzero = nonzero or counts[int(k)] != 0
			entry["counts"] = counts
		if not entry.is_empty() and (nonzero or type == active):
			ws[type] = entry
	return ws


# Validate/normalize a win_state loaded from JSON: known types only, ints, and
# int keys for the rainbow counts (JSON object keys come back as strings).
func _load_win_state(raw) -> Dictionary:
	var out: Dictionary = {}
	if not raw is Dictionary:
		return out
	for type in WIN_CONDITIONS.keys():
		var e = raw.get(type, null)
		if not e is Dictionary:
			continue
		var entry: Dictionary = {}
		for part in ["progress", "target", "color"]:
			if e.has(part):
				entry[part] = int(e[part])
		if e.get("counts", null) is Dictionary:
			var counts: Dictionary = {}
			for k in e["counts"].keys():
				counts[int(k)] = int(e["counts"][k])
			entry["counts"] = counts
		out[type] = entry
	return out


# True zero value of a field's declared type (fresh container each call).
func _zero_for(field: String):
	match typeof(get(field)):
		TYPE_INT:
			return 0
		TYPE_BOOL:
			return false
		TYPE_FLOAT:
			return 0.0
		TYPE_STRING:
			return ""
		TYPE_ARRAY:
			return []
		TYPE_DICTIONARY:
			return {}
	return null


# Coerce a raw JSON value to the type of the field's current value.
func _coerce_saved(field: String, raw):
	match typeof(get(field)):
		TYPE_INT:
			return int(raw)
		TYPE_BOOL:
			return bool(raw)
		TYPE_FLOAT:
			return float(raw)
		TYPE_STRING:
			return str(raw)
		TYPE_ARRAY:
			return Array(raw) if raw is Array else []
		TYPE_DICTIONARY:
			return raw if raw is Dictionary else {}
	return raw


# A saved printed color (JSON numbers are floats); anything else is rolled anew.
func _load_printed_color(raw) -> int:
	if (raw is int or raw is float) and is_candy_color(int(raw)):
		return int(raw)
	return roll_printed_color()


# The saved Color Starter copies (#485): always six whole numbers, whatever the file holds.
func _load_color_copies(raw) -> Array:
	var out: Array = [0, 0, 0, 0, 0, 0]
	if raw is Array:
		for i in range(mini(raw.size(), CANDY_COLOR_COUNT)):
			if raw[i] is int or raw[i] is float:
				out[i] = int(clampf(raw[i], 0.0, COLOR_STARTER_MAX_SAVED))
	return out


# The saved challenge cards, with JSON's floats made whole again. Anything that
# is not a known challenge drops them all, and RoundIntro draws new ones.
func _load_challenge_offers(raw) -> Array:
	var out: Array = []
	if not raw is Array:
		return out
	for o in raw:
		if not o is Dictionary or not WIN_CONDITIONS.get(o.get("type", ""), {}).get("alt", false):
			return []
		var color = o.get("color", -1)
		var is_color: bool = (color is float or color is int) and int(color) >= 0 and int(color) < 6
		if o["type"] == WIN_COLLECT_COLOR and not is_color:
			return []
		out.append({"type": o["type"], "color": int(color) if o["type"] == WIN_COLLECT_COLOR else -1})
	return out


# Deserialize a save file into RunData. Returns the scene_hint ("main" or
# "shop") so the caller can change to the right scene, or "" on failure.
# Also populates _saved_round_state if a mid-round snapshot was present.
func load_game() -> String:
	if not FileAccess.file_exists(SAVE_PATH):
		return ""
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return ""
	var text: String = file.get_as_text()
	file.close()
	var json: JSON = JSON.new()
	if json.parse(text) != OK:
		push_error("[RunData] Failed to parse save file.")
		return ""
	var raw_data = json.get_data()
	if not raw_data is Dictionary:
		return ""
	var data: Dictionary = _migrate_save(raw_data)

	# Generic path: every SAVED_FIELD not handled specially below.
	for field in SAVED_FIELDS:
		if SAVE_SPECIAL_LOAD.has(field):
			continue
		var key: String = _save_key(field)
		var v
		if data.has(key):
			v = _coerce_saved(field, data[key])
		elif SAVE_DEFAULTS.has(field):
			v = SAVE_DEFAULTS[field]
		else:
			v = _zero_for(field)
		if SAVE_MIN_VALUES.has(field):
			v = max(SAVE_MIN_VALUES[field], v)
		set(field, v)
	# Removed consumables are refunded by _migrate_save (version < 3).

	# Slots and their printed colors in one loop, so a pruned joker takes its color along.
	# Prune any joker IDs no longer in the catalog (e.g. removed between versions).
	# Silent demotion to category "99" would otherwise mask data loss.
	var saved_slots: Array = Array(data.get("joker_slots", []))
	var saved_colors = data.get("joker_colors", [])
	if not saved_colors is Array:
		saved_colors = []
	joker_slots = []
	joker_colors = []
	var pruned: Array = []
	for i in range(saved_slots.size()):
		var jid = saved_slots[i]
		if Jokers.by_id(jid).is_empty():
			pruned.append(jid)
			continue
		joker_slots.append(jid)
		joker_colors.append(_load_printed_color(saved_colors[i] if i < saved_colors.size() else null))
	if not pruned.is_empty():
		push_warning("[RunData] Dropping unknown joker IDs from save: " + str(pruned))
	var jm = data.get("joker_modifiers", {})
	joker_modifiers = jm if jm is Dictionary else {}
	# Drop any modifier entries whose joker is no longer in joker_slots.
	for key in joker_modifiers.keys():
		if not joker_slots.has(key):
			joker_modifiers.erase(key)

	win_state = _load_win_state(data.get("win_state", null))
	challenge_offers = _load_challenge_offers(data.get("challenge_offers", null))

	var ss = data.get("shop_state", {})
	_shop_state = ss if ss is Dictionary else {}

	# JSON reads numbers back as floats; keep known ids with whole counts >= 1.
	upgrade_counts = {}
	var uc = data.get("upgrade_counts", {})
	if uc is Dictionary:
		for k in uc.keys():
			var n: int = int(uc[k])
			# The Color Starter has its own field (#485): never a second record.
			if n > 0 and str(k) != Upgrades.UPGRADE_COLOR_STARTER and not Upgrades.by_id(str(k)).is_empty():
				upgrade_counts[str(k)] = n
	color_starter_copies = _load_color_copies(data.get("color_starter_copies", null))

	# Backfills only when the key is genuinely absent (saves predating per-ante
	# vouchers / boss preview). A present-but-empty value is respected, so a
	# stale or hand-edited save never has its boss/voucher silently re-rolled.
	voucher_rolled_on_load = not data.has("ante_voucher_id") and not Vouchers.available(purchased_vouchers).is_empty()
	if voucher_rolled_on_load:
		_roll_ante_voucher()
	if not data.has("ante_boss_id") and not Bosses.catalog().is_empty():
		_roll_boss()
	var rs = data.get("round_state", {})
	_saved_round_state  = rs if rs is Dictionary else {}
	var scene_hint: String = str(data.get("scene", "main"))
	# A save can sit on the intro of a round that no longer has one (#342). Go to
	# the round itself, and drop what the old intro stored for it.
	if scene_hint == "round_intro" and not is_challenge_round():
		pending_win_condition = ""
		pending_win_condition_color = -1
		pending_challenge_type = ""
		pending_challenge_tier = 0
		pending_challenge_color = -1
		return "main"
	return scene_hint


# Called by Main._ready() after consuming the saved round state. Prevents the
# same state from being applied twice if _ready() is somehow called again.
func get_saved_round_state() -> Dictionary:
	return _saved_round_state


func set_saved_round_state(state: Dictionary) -> void:
	_saved_round_state = state


func clear_saved_round_state() -> void:
	_saved_round_state = {}


# Remove the save file. Called on run loss and on "New Game" from the start menu.
func delete_save() -> void:
	if PlaytestBoot.no_save:
		return   # a playtest never deletes the real saved run (losing a round calls this)
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var dir: DirAccess = DirAccess.open("user://")
	if dir:
		dir.remove("save_data.json")

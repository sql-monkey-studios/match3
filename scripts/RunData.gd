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

# Build version — bumped to the upcoming PR number on every wrapup so the
# start-menu badge and feedback-form Context field both name the exact build
# the player is on. Format: "0.<PR-number>". See /wrapup for the bump step.
const VERSION: String = "0.96"

const DEBUG_MENU_ENABLED: bool = true

# Multiplier applied to swap / pop / fall / refill tween durations. 1.0 = normal,
# 2.0 = half-speed (longer animations, easier to watch cascades for debugging),
# 0.5 = double-speed. Runtime-only (not persisted). Set via DebugMenu.
var animation_speed_multiplier: float = 1.0

const ROUNDS_PER_ANTE: int = 3
const ANTE_BASE_TARGETS: Array = [334, 600, 1100, 1900, 3300, 5700, 9700, 16000]
const STARTING_MOVES: int = 20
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
# Crystal Ball voucher: pre-rolls the next ante's boss alongside this one so
# RoundIntro can preview ante N+1's boss too. Empty when voucher not owned.
var next_ante_boss_id: String = ""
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
# bank rate creates an infinite-swap exploit.
const POLISH_EXCLUDED: Array = [
	"stonks", "mult_lock", "reckless", "diagonal_hop", "long_reach", "shiny_candy",
	"magpie", "sniper", "free_lookahead",
]


# Returns true if Joker Polish is allowed to target this joker.
static func can_polish(joker_id: String) -> bool:
	return joker_id != "" and not POLISH_EXCLUDED.has(joker_id)


# Returns slot count for the joker, plus 1 if it's the currently polished
# joker. Hot path — used wherever Board needs "how many copies do I own."
func count_joker_copies(joker_id: String) -> int:
	var n: int = joker_slots.count(joker_id)
	if polished_joker_id == joker_id:
		n += 1
	return n

# --- Win condition choice system --------------------------------------------

# How many times the player has chosen each win condition type (run-long).
# Drives the (1 + 0.5 * picks) difficulty multiplier applied to that
# condition's target the next time it is offered.
var win_condition_picks: Dictionary = {
	WIN_SCORE:            0,
	WIN_COLLECT_COLOR:    0,
	WIN_COTTON_CANDY:     0,
	WIN_JELLY:            0,
	WIN_CASCADE_CHAIN:    0,
	WIN_SUPER_ACTIVATION: 0,
	WIN_LONG_MATCH:       0,
	WIN_RAINBOW:          0,
	WIN_WAVE_SCORE:       0,
	WIN_BIG_POP:          0,
	WIN_CASCADE_SCORE:    0,
}

# Set by RoundIntro when the player picks a condition. Consumed (and cleared)
# by Main._ready() at fresh round entry. Empty string = not set yet.
var pending_win_condition: String = ""

# Color rolled for collect_color when the player clicks that card in RoundIntro.
# -1 = not applicable.
var pending_win_condition_color: int = -1

# The win-condition type the player actively chose for the current round.
# Set by RoundIntro on click (and DebugMenu's force-win-condition). Used by
# advance_round() to bump win_condition_picks ONCE per round transition —
# decoupling the bump from apply_win_condition() means Restart Round / mid-
# round saves don't accidentally inflate the difficulty. Empty on boss rounds
# and on the very first round of a new run (which defaults to Score without
# a real choice).
var current_round_chosen_type: String = ""

# Which alt win conditions have already been offered during the current ante
# (non-boss rounds only). Reset when crossing into a new ante.
var ante_alt_offers_used: Array = []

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

# Win condition for the current round.
#   WIN_SCORE         — reach target_score (default)
#   WIN_COLLECT_COLOR — collect win_condition_color_target tiles of win_condition_color
#   WIN_COTTON_CANDY  — destroy cotton_candy_target cotton candy tiles via adjacency
#   WIN_JELLY         — clear jelly_target jelly cells
#   WIN_DEFUSE_BOMBS  — defuse bombs_to_defuse bombs (boss-only, never rolled)
var win_condition_type: String = WIN_SCORE
var win_condition_color: int = -1            # tile type 0–5; -1 means not applicable
var win_condition_color_target: int = 0
var win_condition_color_progress: int = 0
var cotton_candy_target: int = 0
var cotton_candy_destroyed: int = 0
var jelly_target: int = 0
var jelly_destroyed: int = 0
var bombs_to_defuse: int = 0
var bombs_defused: int = 0
# Win conditions pack — May 14 2026
var cascade_events_this_round: int = 0
var cascade_events_target: int = 0
var supers_activated_this_round: int = 0
var supers_activated_target: int = 0
var long_matches_this_round: int = 0
var long_matches_target: int = 0
# rainbow_color_counts: tile_type (0..5) → match count this round
var rainbow_color_counts: Dictionary = {}
var rainbow_color_target: int = 0
var best_wave_score_this_round: int = 0
var wave_score_target: int = 0
var best_pop_size_this_round: int = 0
var big_pop_target: int = 0
# Cascade Score — sum of every wave's score within a single cascade chain.
# Updated by Board at the end of each cascade; we track the best across the round.
var best_cascade_score_this_round: int = 0
var cascade_score_target: int = 0
# Stonks joker — accumulated sell value, grows by 1 per match group.
var stonks_value: int = 0
# Persisted shop state: offer IDs + reroll count. Written by Shop before every
# save; cleared by advance_round() so a fresh shop is rolled each new round.
var _shop_state: Dictionary = {}

# --- Austin voucher pack state ---
# quick_hands_available — round-scoped. Set true at round start by Main when
#                         VOUCHER_QUICK_HANDS is owned; consumed by the first
#                         swap that would cost a move (refunds the swap).
# saving_grace_used     — run-scoped. Once per run, when the player would lose
#                         a round, Saving Grace auto-restores +3 swaps and sets
#                         this to true. Reset only on start_new_run.
# skip_tokens_used_this_ante — ante-scoped counter. Reset on ante crossover.
# mulligan_armed        — round-scoped. Set when Match Mulligan is used;
#                         consumed by the next failed swap.
var quick_hands_available: bool = false
var saving_grace_used: bool = false
var skip_tokens_used_this_ante: int = 0
var mulligan_armed: bool = false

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
	joker_modifiers.clear()
	_shop_state = {}
	current_boss_id = ""
	ante_boss_id = ""
	next_ante_boss_id = ""
	purchased_vouchers.clear()
	ante_voucher_id = ""
	bonus_joker_slots = 0
	blackout_color = -1
	moves_remaining = 0
	win_condition_type = WIN_SCORE
	win_condition_color = -1
	win_condition_color_target = 0
	win_condition_color_progress = 0
	cotton_candy_target = 0
	cotton_candy_destroyed = 0
	jelly_target = 0
	jelly_destroyed = 0
	bombs_to_defuse = 0
	bombs_defused = 0
	cascade_events_this_round = 0
	cascade_events_target = 0
	supers_activated_this_round = 0
	supers_activated_target = 0
	long_matches_this_round = 0
	long_matches_target = 0
	rainbow_color_counts = {}
	rainbow_color_target = 0
	best_wave_score_this_round = 0
	wave_score_target = 0
	best_pop_size_this_round = 0
	big_pop_target = 0
	best_cascade_score_this_round = 0
	cascade_score_target = 0
	stonks_value = 0
	polished_joker_id = ""
	win_condition_picks = {
		WIN_SCORE:            0,
		WIN_COLLECT_COLOR:    0,
		WIN_COTTON_CANDY:     0,
		WIN_JELLY:            0,
		WIN_CASCADE_CHAIN:    0,
		WIN_SUPER_ACTIVATION: 0,
		WIN_LONG_MATCH:       0,
		WIN_RAINBOW:          0,
		WIN_WAVE_SCORE:       0,
		WIN_BIG_POP:          0,
		WIN_CASCADE_SCORE:    0,
	}
	pending_win_condition = ""
	pending_win_condition_color = -1
	current_round_chosen_type = ""
	ante_alt_offers_used = []
	quick_hands_available = false
	saving_grace_used = false
	skip_tokens_used_this_ante = 0
	mulligan_armed = false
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
	_roll_ante_voucher()
	_roll_boss()


func advance_round() -> void:
	# Bump pick count for the type the player just played (only when it was a
	# real player choice — boss rounds and very-first-round defaults leave
	# current_round_chosen_type empty so they don't count).
	if current_round_chosen_type != "":
		win_condition_picks[current_round_chosen_type] = int(win_condition_picks.get(current_round_chosen_type, 0)) + 1
		current_round_chosen_type = ""
	round_number += 1
	_shop_state = {}
	blackout_color = -1
	pending_win_condition = ""
	pending_win_condition_color = -1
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
	# Crystal Ball: also pre-roll the next ante's boss for RoundIntro preview.
	if purchased_vouchers.has(Vouchers.VOUCHER_CRYSTAL_BALL):
		next_ante_boss_id = _pick_boss_for_ante(get_ante() + 1)
	else:
		next_ante_boss_id = ""


# Picks a boss id for the given ante, respecting endless-only gating.
# Endless-only bosses (e.g. Multi-Debuff) are excluded for any ante ≤ 8.
# Returns "" if the catalog is empty.
func _pick_boss_for_ante(target_ante: int) -> String:
	var catalog: Array = Bosses.catalog()
	if catalog.is_empty():
		return ""
	var pool: Array = catalog
	if target_ante <= ANTE_BASE_TARGETS.size():
		pool = catalog.filter(func(b: Dictionary) -> bool:
			return not Bosses.is_endless_only(b.get("id", ""))
		)
		if pool.is_empty():
			pool = catalog
	return pool[randi() % pool.size()].get("id", "")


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

# Repeat-pick difficulty factor (1 + 0.5 * picks). Steady Hand ignores it.
# Shared by compute_target_for and the RoundIntro cards so they cannot drift.
func repeat_pick_factor(type: String) -> float:
	if purchased_vouchers.has(Vouchers.VOUCHER_STEADY_HAND):
		return 1.0
	return 1.0 + 0.5 * float(int(win_condition_picks.get(type, 0)))


# Returns the computed target for a given win condition type, factoring in the
# current ante and how many times the player has previously chosen that type.
func compute_target_for(type: String) -> int:
	var ante: int = get_ante()
	var mult: float = repeat_pick_factor(type)
	var raw: int = 0
	match type:
		WIN_SCORE:
			var base: int
			if ante <= ANTE_BASE_TARGETS.size():
				base = ANTE_BASE_TARGETS[ante - 1]
			else:
				base = int(float(ANTE_BASE_TARGETS.back()) * pow(1.75, ante - ANTE_BASE_TARGETS.size()))
			# Gentle round-in-ante ramp + pick-bump. Previously [0.8, 1.0, 1.25]
			# made Score jump 25% round-to-round even when not picked — too steep.
			# Shrinks to ±10% so unpicked Score barely drifts within an ante.
			var round_mults: Array = [0.9, 1.0, 1.1]
			raw = int(float(base) * round_mults[get_round_in_ante() - 1] * mult)
		WIN_COLLECT_COLOR:
			raw = int(float(BASE_TARGET_COLOR_TILES + (ante - 1) * TARGET_COLOR_TILES_PER_ANTE) * mult)
		WIN_COTTON_CANDY:
			raw = int(float(BASE_COTTON_CANDY_COUNT + (ante - 1) * COTTON_CANDY_PER_ANTE) * mult)
		WIN_JELLY:
			raw = int(float(BASE_JELLY_COUNT + (ante - 1) * JELLY_PER_ANTE) * mult)
		# Win conditions pack — May 14 2026
		WIN_CASCADE_CHAIN:
			raw = int(float(BASE_CASCADE_EVENTS + (ante - 1) * CASCADE_EVENTS_PER_ANTE) * mult)
		WIN_SUPER_ACTIVATION:
			raw = int(float(BASE_SUPER_ACTIVATIONS + (ante - 1) * SUPER_ACTIVATIONS_PER_ANTE) * mult)
		WIN_LONG_MATCH:
			raw = int(float(BASE_LONG_MATCHES + (ante - 1) * LONG_MATCHES_PER_ANTE) * mult)
		WIN_RAINBOW:
			# K = required matches per color; win requires all 6 colors reach K.
			# 4 / color at ante 1, ramping +0.5 per ante (rounded to int after scaling).
			raw = int((BASE_RAINBOW_PER_COLOR + float(ante - 1) * RAINBOW_PER_COLOR_PER_ANTE) * mult)
		WIN_WAVE_SCORE:
			# Scale at ~25% of the round's Score target. No round-in-ante multiplier —
			# a single big wave should be achievable on any round of the ante.
			var base_ws: int
			if ante <= ANTE_BASE_TARGETS.size():
				base_ws = int(float(ANTE_BASE_TARGETS[ante - 1]) * 0.25)
			else:
				base_ws = int(float(ANTE_BASE_TARGETS.back()) * pow(1.75, ante - ANTE_BASE_TARGETS.size()) * 0.25)
			raw = int(float(base_ws) * mult)
		WIN_BIG_POP:
			raw = int(float(BASE_BIG_POP + (ante - 1) * BIG_POP_PER_ANTE) * mult)
		WIN_CASCADE_SCORE:
			# Sum of all waves within one cascade chain. Friendlier early-game
			# alternative to Wave Score — a 3-wave cascade contributes 3× as much
			# as a single wave would. Scale at ~50% of the round's Score target.
			var base_cs: int
			if ante <= ANTE_BASE_TARGETS.size():
				base_cs = int(float(ANTE_BASE_TARGETS[ante - 1]) * 0.50)
			else:
				base_cs = int(float(ANTE_BASE_TARGETS.back()) * pow(1.75, ante - ANTE_BASE_TARGETS.size()) * 0.50)
			raw = int(float(base_cs) * mult)
	# Modest Goals: reduce final target by 10%, after all other scaling.
	if purchased_vouchers.has(Vouchers.VOUCHER_MODEST_GOALS):
		raw = int(float(raw) * 0.9)
	return raw


# Apply a win condition, resetting progress fields and setting all relevant
# targets. Idempotent — does NOT bump win_condition_picks (that happens on
# round transition in advance_round, only when the type was player-chosen via
# RoundIntro / DebugMenu force).
# color_override: pass the rolled color for WIN_COLLECT_COLOR (-1 = roll now).
func apply_win_condition(type: String, color_override: int = -1) -> void:
	win_condition_type = type
	win_condition_color_progress = 0
	cotton_candy_destroyed = 0
	jelly_destroyed = 0
	bombs_defused = 0
	win_condition_color = -1
	win_condition_color_target = 0
	cotton_candy_target = 0
	jelly_target = 0
	# Win conditions pack — May 14 2026: reset all new progress fields on every
	# condition switch (idempotent; harmless when the type isn't one of these).
	cascade_events_this_round = 0
	cascade_events_target = 0
	supers_activated_this_round = 0
	supers_activated_target = 0
	long_matches_this_round = 0
	long_matches_target = 0
	rainbow_color_counts = {}
	rainbow_color_target = 0
	best_wave_score_this_round = 0
	wave_score_target = 0
	best_pop_size_this_round = 0
	big_pop_target = 0
	best_cascade_score_this_round = 0
	cascade_score_target = 0
	match type:
		WIN_COLLECT_COLOR:
			win_condition_color = color_override if color_override >= 0 else randi() % 6
			win_condition_color_target = compute_target_for(type)
		WIN_COTTON_CANDY:
			cotton_candy_target = compute_target_for(type)
		WIN_JELLY:
			jelly_target = compute_target_for(type)
		# Win conditions pack — May 14 2026
		WIN_CASCADE_CHAIN:
			cascade_events_target = compute_target_for(type)
		WIN_SUPER_ACTIVATION:
			supers_activated_target = compute_target_for(type)
		WIN_LONG_MATCH:
			long_matches_target = compute_target_for(type)
		WIN_RAINBOW:
			rainbow_color_target = compute_target_for(type)
			rainbow_color_counts = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
		WIN_WAVE_SCORE:
			wave_score_target = compute_target_for(type)
		WIN_BIG_POP:
			big_pop_target = compute_target_for(type)
		WIN_CASCADE_SCORE:
			cascade_score_target = compute_target_for(type)


# Pool of alt win conditions valid for THIS ante's boss/ante context. Shared
# by `roll_alt_offer` (random single-pick) and RoundIntro's Branching Path
# (random two-pick) so both stay in sync — F-006 existed because RoundIntro
# inlined a near-copy of this filter and drifted (missing WIN_CASCADE_SCORE,
# no ante-4 gate for WIN_WAVE_SCORE). Single source of truth lives here.
# Rainbow excluded under Blackout/Multi-Debuff (one color unmatchable);
# Wave Score gated to ante ≥ WAVE_SCORE_MIN_ANTE.
func eligible_alt_pool() -> Array:
	var pool: Array = [
		WIN_COLLECT_COLOR, WIN_COTTON_CANDY, WIN_JELLY,
		WIN_CASCADE_CHAIN, WIN_SUPER_ACTIVATION, WIN_LONG_MATCH,
		WIN_RAINBOW, WIN_WAVE_SCORE, WIN_BIG_POP, WIN_CASCADE_SCORE,
	]
	if ante_boss_id == Bosses.BOSS_BLACKOUT or ante_boss_id == Bosses.BOSS_MULTI_DEBUFF:
		pool.erase(WIN_RAINBOW)
	if get_ante() < WAVE_SCORE_MIN_ANTE:
		pool.erase(WIN_WAVE_SCORE)
	# Super Activation needs at least one shape-category joker to be winnable —
	# super candies only spawn for shapes the player owns a joker for.
	if not has_super_source():
		pool.erase(WIN_SUPER_ACTIVATION)
	return pool


# Returns a randomly chosen alt win condition that has NOT been offered yet
# this ante. Returns WIN_COLLECT_COLOR as a fallback if all options exhausted.
func roll_alt_offer() -> String:
	var available: Array = eligible_alt_pool().filter(func(t: String) -> bool:
		return not ante_alt_offers_used.has(t)
	)
	if available.is_empty():
		return WIN_COLLECT_COLOR  # fallback
	return available[randi() % available.size()]


# --- Win conditions pack helpers — May 14 2026 -----------------------------

# True when every color's match count meets the rainbow target.
func is_rainbow_complete() -> bool:
	if rainbow_color_target <= 0:
		return false
	for c in range(6):
		if int(rainbow_color_counts.get(c, 0)) < rainbow_color_target:
			return false
	return true


# Called by Board to increment cascade event count (for WIN_CASCADE_CHAIN).
func bump_cascade_events() -> void:
	cascade_events_this_round += 1


# Called by Board per super activation (for WIN_SUPER_ACTIVATION).
func bump_supers_activated() -> void:
	supers_activated_this_round += 1


# Called by Board per long match group (size >= 4) (for WIN_LONG_MATCH).
func bump_long_matches() -> void:
	long_matches_this_round += 1


# Called by Board for each color matched in a wave (for WIN_RAINBOW).
# color_type: int 0..5.
func bump_rainbow_color(color_type: int) -> void:
	rainbow_color_counts[color_type] = int(rainbow_color_counts.get(color_type, 0)) + 1


# Called by Board at end of each wave (for WIN_WAVE_SCORE).
func update_best_wave_score(wave_total: int) -> void:
	if wave_total > best_wave_score_this_round:
		best_wave_score_this_round = wave_total


# Called by Board after popping a match resolution (for WIN_BIG_POP).
func update_best_pop_size(pop_count: int) -> void:
	if pop_count > best_pop_size_this_round:
		best_pop_size_this_round = pop_count


# Called by Board at the end of each cascade (for WIN_CASCADE_SCORE). Pass the
# summed wave_total across every wave in the cascade; we track the best across
# the round.
func update_best_cascade_score(cascade_total: int) -> void:
	if cascade_total > best_cascade_score_this_round:
		best_cascade_score_this_round = cascade_total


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
		var ok: bool = add_joker(item_id, modifier)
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
			elif item_id == Vouchers.VOUCHER_CRYSTAL_BALL:
				# Roll the next ante's boss now so the player sees it
				# immediately in this ante's remaining shops + RoundIntros.
				if next_ante_boss_id == "":
					next_ante_boss_id = _pick_boss_for_ante(get_ante() + 1)
	return true


# --- Voucher effect helpers -------------------------------------------------
#
# Scaffolded 2026-05-13 for the voucher-pack PRs. Each helper returns the
# *effective* value of a knob the vouchers tune, defaulting to vanilla
# behavior. The voucher-pack agents fill in their branch(es) — see
# IMPLEMENTATION_PLAN.md for ownership.
#
# Callers should prefer these helpers over inline `purchased_vouchers.has()`
# checks so all voucher logic for a given knob lives in one place.

# End-of-round gold paid per leftover swap. Vanilla: 10.
# Used by: Main._end_round (Main.gd:382).
func effective_leftover_swap_gold() -> int:
	if purchased_vouchers.has(Vouchers.VOUCHER_GENEROUS_PENSION):
		return 12
	return 10


# Divisor for the interest formula: interest = (gold / divisor) * 10.
# Vanilla: 50. Lower divisor = more generous interest.
# Used by: Main._end_round (Main.gd:385).
func effective_interest_divisor() -> int:
	if purchased_vouchers.has(Vouchers.VOUCHER_COMPOUND_INTEREST):
		return 40
	return 50


# Fraction of original cost refunded when selling a joker/item. Vanilla: 0.5.
# Used by: get_joker_sell_price + item-sell logic.
func effective_sell_refund_pct() -> float:
	if purchased_vouchers.has(Vouchers.VOUCHER_PAWN_SHOP):
		return 0.75
	return 0.5


# Number of item/joker offers shown in the shop. Vanilla: 3 (Shop.NUM_OFFERS).
# Used by: Shop._roll_offers, Shop._ready.
func effective_shop_offer_count() -> int:
	# TODO Austin (Wider Selection): return 4 if VOUCHER_WIDER_SELECTION owned.
	# Deferred — Shop.tscn only has 3 Card panels. Wiring this without scene work
	# means the 4th rolled offer never renders. Implement alongside the runtime
	# Card4 duplicate / layout pass.
	return 3


# Per-offer chance of a "Negative" modifier rolling. Vanilla: NEGATIVE_OFFER_CHANCE (0.08).
# Used by: Shop._roll_negative_offers (Shop.gd:240).
func effective_negative_chance() -> float:
	if purchased_vouchers.has(Vouchers.VOUCHER_NEGATIVE_MIRROR):
		return NEGATIVE_OFFER_CHANCE * 2.0
	return NEGATIVE_OFFER_CHANCE


# Additional cascade-bonus stacks granted by vouchers, on top of the
# `cascade_bonus` items the player owns. Vanilla: 0.
# Used by: BoardScorer.cascade_multiplier (combined with permanent_items.count("cascade_bonus")).
func effective_cascade_bonus_stacks() -> int:
	if purchased_vouchers.has(Vouchers.VOUCHER_CASCADE_BOOST):
		return 1
	return 0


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


# Append a joker to the slots, then re-sort by category so the HUD reads
# consistently (passive → on_match → shape categories).
# Shop is expected to check has_joker_slot_available() before calling.
# `modifier` is an optional dict of per-joker flags (e.g. {"is_negative": true}).
# Negative jokers are NOT special-cased here — the caller (apply_purchase) is
# responsible for granting +1 bonus_joker_slot before calling so the slot check
# passes naturally, and for refunding the slot on sell/remove.
func add_joker(joker_id: String, modifier: Dictionary = {}) -> bool:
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
	var jid: String = joker_slots[index]
	var was_negative: bool = is_joker_negative(jid)
	joker_slots.remove_at(index)
	joker_modifiers.erase(jid)
	if was_negative:
		bonus_joker_slots = max(0, bonus_joker_slots - 1)
	# Selling/removing the last copy of the polished joker clears the polish.
	if polished_joker_id == jid and not joker_slots.has(jid):
		polished_joker_id = ""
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


# Sell the joker at the given slot index. Refunds its sell_price to gold
# and clears the slot. Returns the gold refunded, or 0 on failure.
# Selling is legal mid-round — caller (Main) just needs to refresh the HUD.
func sell_joker_at(index: int) -> int:
	if index < 0 or index >= joker_slots.size():
		return 0
	var jid: String = joker_slots[index]
	var was_negative: bool = is_joker_negative(jid)
	var refund: int = get_joker_sell_price(jid)
	joker_slots.remove_at(index)
	joker_modifiers.erase(jid)
	if was_negative:
		# Negative joker grants its own slot on purchase — selling it gives the
		# slot back. Match-paired with apply_purchase's bonus_joker_slots += 1.
		bonus_joker_slots = max(0, bonus_joker_slots - 1)
	# Selling the last copy of the polished joker clears the polish.
	if polished_joker_id == jid and not joker_slots.has(jid):
		polished_joker_id = ""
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
	for jid in joker_slots:
		var j: Dictionary = Jokers.by_id(jid)
		if j.get("category", "") == category:
			out.append(j)
	return out


# --- Save / Load ------------------------------------------------------------

const SAVE_PATH: String = "user://save_data.json"

# Consumable ids removed from the shop catalog, mapped to the gold refunded when
# an old save still holds one. color_sense (15g) became the passive idle hint (#92).
const REMOVED_CONSUMABLE_REFUNDS: Dictionary = {"color_sense": 15}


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
func set_shop_state(offer_ids: Array, reroll_count: int, offer_modifiers: Array = []) -> void:
	_shop_state = {
		"offer_ids": offer_ids.duplicate(),
		"offer_modifiers": offer_modifiers.duplicate(true),
		"reroll_count": reroll_count,
	}


func get_shop_state() -> Dictionary:
	return _shop_state


func save_game(scene_hint: String = "main", round_state: Dictionary = {}) -> void:
	var data: Dictionary = {
		"scene": scene_hint,
		"gold": gold,
		"round_number": round_number,
		"permanent_items": permanent_items.duplicate(),
		"consumables": consumables.duplicate(),
		"pending_bonus_moves": pending_bonus_moves,
		"pending_banked_swaps": pending_banked_swaps,
		"joker_slots": joker_slots.duplicate(),
		"joker_modifiers": joker_modifiers.duplicate(true),
		"round_state": round_state,
		"shop_state": _shop_state.duplicate(),
		"win_condition_type": win_condition_type,
		"win_condition_color": win_condition_color,
		"win_condition_color_target": win_condition_color_target,
		"win_condition_color_progress": win_condition_color_progress,
		"cotton_candy_target": cotton_candy_target,
		"cotton_candy_destroyed": cotton_candy_destroyed,
		"jelly_target": jelly_target,
		"jelly_destroyed": jelly_destroyed,
		"bombs_to_defuse": bombs_to_defuse,
		"bombs_defused": bombs_defused,
		"stonks_value": stonks_value,
		"polished_joker_id": polished_joker_id,
		"current_boss_id": current_boss_id,
		"ante_boss_id": ante_boss_id,
		"next_ante_boss_id": next_ante_boss_id,
		"current_round_chosen_type": current_round_chosen_type,
		"purchased_vouchers": purchased_vouchers.duplicate(),
		"ante_voucher_id": ante_voucher_id,
		"bonus_joker_slots": bonus_joker_slots,
		"blackout_color": blackout_color,
		"win_condition_picks": win_condition_picks.duplicate(),
		"pending_win_condition": pending_win_condition,
		"pending_win_condition_color": pending_win_condition_color,
		"ante_alt_offers_used": ante_alt_offers_used.duplicate(),
		"quick_hands_available": quick_hands_available,
		"saving_grace_used": saving_grace_used,
		"skip_tokens_used_this_ante": skip_tokens_used_this_ante,
		"mulligan_armed": mulligan_armed,
		# Tommy's items pack
		"sugar_rush_charges": sugar_rush_charges,
		"first_strike_used": first_strike_used,
		"echo_used": echo_used,
		"apprentice_used": apprentice_used,
		"wax_joker_id": wax_joker_id,
		"gravity_wedge_armed": gravity_wedge_armed,
		"sticky_candy_armed": sticky_candy_armed,
		"max_cascade_depth_this_round": max_cascade_depth_this_round,
		"trickle_match_counter": trickle_match_counter,
		# Win conditions pack — May 14 2026
		"cascade_events_this_round": cascade_events_this_round,
		"cascade_events_target": cascade_events_target,
		"supers_activated_this_round": supers_activated_this_round,
		"supers_activated_target": supers_activated_target,
		"long_matches_this_round": long_matches_this_round,
		"long_matches_target": long_matches_target,
		"rainbow_color_counts": rainbow_color_counts.duplicate(),
		"rainbow_color_target": rainbow_color_target,
		"best_wave_score_this_round": best_wave_score_this_round,
		"wave_score_target": wave_score_target,
		"best_pop_size_this_round": best_pop_size_this_round,
		"big_pop_target": big_pop_target,
		"best_cascade_score_this_round": best_cascade_score_this_round,
		"cascade_score_target": cascade_score_target,
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file == null:
		push_error("[RunData] Could not write save file: " + SAVE_PATH)
		return
	file.store_string(JSON.stringify(data, "\t"))
	file.close()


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
	var data = json.get_data()
	if not data is Dictionary:
		return ""
	gold                 = max(0, int(data.get("gold", 0)))
	round_number         = max(1, int(data.get("round_number", 1)))
	permanent_items      = Array(data.get("permanent_items", []))
	consumables          = Array(data.get("consumables", []))
	# Migration (#92): consumables removed from the catalog are refunded in gold
	# (their old shop price) instead of lingering as unusable inventory.
	var migrated: Dictionary = strip_removed_consumables(consumables)
	consumables = migrated["consumables"]
	gold += int(migrated["refund"])
	pending_bonus_moves  = max(0, int(data.get("pending_bonus_moves", 0)))
	pending_banked_swaps = max(0, int(data.get("pending_banked_swaps", 0)))
	joker_slots          = Array(data.get("joker_slots", []))
	# Migration: rename legacy joker id "free_swap" → "reckless".
	for i in range(joker_slots.size()):
		if joker_slots[i] == "free_swap":
			joker_slots[i] = "reckless"
	# Prune any joker IDs no longer in the catalog (e.g. removed between versions).
	# Silent demotion to category "99" would otherwise mask data loss.
	var pruned: Array = []
	for jid in joker_slots:
		if Jokers.by_id(jid).is_empty():
			pruned.append(jid)
	if not pruned.is_empty():
		push_warning("[RunData] Dropping unknown joker IDs from save: " + str(pruned))
		joker_slots = joker_slots.filter(func(jid: String) -> bool:
			return not Jokers.by_id(jid).is_empty())
	var jm = data.get("joker_modifiers", {})
	joker_modifiers = jm if jm is Dictionary else {}
	# Drop any modifier entries whose joker is no longer in joker_slots.
	for key in joker_modifiers.keys():
		if not joker_slots.has(key):
			joker_modifiers.erase(key)
	win_condition_type          = str(data.get("win_condition_type", WIN_SCORE))
	win_condition_color         = int(data.get("win_condition_color", -1))
	win_condition_color_target  = int(data.get("win_condition_color_target", 0))
	win_condition_color_progress = int(data.get("win_condition_color_progress", 0))
	cotton_candy_target    = int(data.get("cotton_candy_target", 0))
	cotton_candy_destroyed = int(data.get("cotton_candy_destroyed", 0))
	jelly_target    = int(data.get("jelly_target", 0))
	jelly_destroyed = int(data.get("jelly_destroyed", 0))
	bombs_to_defuse = int(data.get("bombs_to_defuse", 0))
	bombs_defused   = int(data.get("bombs_defused", 0))
	stonks_value      = int(data.get("stonks_value", 0))
	polished_joker_id = str(data.get("polished_joker_id", ""))
	current_boss_id     = str(data.get("current_boss_id", ""))
	ante_boss_id        = str(data.get("ante_boss_id", ""))
	next_ante_boss_id   = str(data.get("next_ante_boss_id", ""))
	purchased_vouchers = Array(data.get("purchased_vouchers", []))
	ante_voucher_id   = str(data.get("ante_voucher_id", ""))
	# Backfill for saves written before vouchers became per-ante: roll one
	# now so the player sees an offer this ante. Skipped if all purchased.
	if ante_voucher_id == "" and not Vouchers.available(purchased_vouchers).is_empty():
		_roll_ante_voucher()
	bonus_joker_slots = int(data.get("bonus_joker_slots", 0))
	blackout_color    = int(data.get("blackout_color", -1))
	# Backfill new win-condition-choice fields for saves written before this system.
	var wcp = data.get("win_condition_picks", null)
	if wcp is Dictionary:
		win_condition_picks = {
			WIN_SCORE:            int(wcp.get(WIN_SCORE, 0)),
			WIN_COLLECT_COLOR:    int(wcp.get(WIN_COLLECT_COLOR, 0)),
			WIN_COTTON_CANDY:     int(wcp.get(WIN_COTTON_CANDY, 0)),
			WIN_JELLY:            int(wcp.get(WIN_JELLY, 0)),
			WIN_CASCADE_CHAIN:    int(wcp.get(WIN_CASCADE_CHAIN, 0)),
			WIN_SUPER_ACTIVATION: int(wcp.get(WIN_SUPER_ACTIVATION, 0)),
			WIN_LONG_MATCH:       int(wcp.get(WIN_LONG_MATCH, 0)),
			WIN_RAINBOW:          int(wcp.get(WIN_RAINBOW, 0)),
			WIN_WAVE_SCORE:       int(wcp.get(WIN_WAVE_SCORE, 0)),
			WIN_BIG_POP:          int(wcp.get(WIN_BIG_POP, 0)),
			WIN_CASCADE_SCORE:    int(wcp.get(WIN_CASCADE_SCORE, 0)),
		}
	else:
		win_condition_picks = {
			WIN_SCORE: 0, WIN_COLLECT_COLOR: 0, WIN_COTTON_CANDY: 0, WIN_JELLY: 0,
			WIN_CASCADE_CHAIN: 0, WIN_SUPER_ACTIVATION: 0, WIN_LONG_MATCH: 0,
			WIN_RAINBOW: 0, WIN_WAVE_SCORE: 0, WIN_BIG_POP: 0, WIN_CASCADE_SCORE: 0,
		}
	pending_win_condition       = str(data.get("pending_win_condition", ""))
	pending_win_condition_color = int(data.get("pending_win_condition_color", -1))
	current_round_chosen_type   = str(data.get("current_round_chosen_type", ""))
	var aao = data.get("ante_alt_offers_used", [])
	ante_alt_offers_used = Array(aao) if aao is Array else []
	quick_hands_available      = bool(data.get("quick_hands_available", false))
	saving_grace_used          = bool(data.get("saving_grace_used", false))
	skip_tokens_used_this_ante = int(data.get("skip_tokens_used_this_ante", 0))
	mulligan_armed             = bool(data.get("mulligan_armed", false))
	# Tommy's items pack
	sugar_rush_charges        = int(data.get("sugar_rush_charges", 0))
	first_strike_used         = bool(data.get("first_strike_used", false))
	echo_used                 = bool(data.get("echo_used", false))
	apprentice_used           = bool(data.get("apprentice_used", false))
	wax_joker_id              = str(data.get("wax_joker_id", ""))
	gravity_wedge_armed       = bool(data.get("gravity_wedge_armed", false))
	sticky_candy_armed        = bool(data.get("sticky_candy_armed", false))
	max_cascade_depth_this_round = int(data.get("max_cascade_depth_this_round", 0))
	trickle_match_counter     = int(data.get("trickle_match_counter", 0))
	# Win conditions pack — May 14 2026: backfill with 0 for old saves.
	cascade_events_this_round   = int(data.get("cascade_events_this_round", 0))
	cascade_events_target       = int(data.get("cascade_events_target", 0))
	supers_activated_this_round = int(data.get("supers_activated_this_round", 0))
	supers_activated_target     = int(data.get("supers_activated_target", 0))
	long_matches_this_round     = int(data.get("long_matches_this_round", 0))
	long_matches_target         = int(data.get("long_matches_target", 0))
	var rcc = data.get("rainbow_color_counts", null)
	if rcc is Dictionary:
		rainbow_color_counts = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
		for k in rcc.keys():
			rainbow_color_counts[int(k)] = int(rcc[k])
	else:
		rainbow_color_counts = {0: 0, 1: 0, 2: 0, 3: 0, 4: 0, 5: 0}
	rainbow_color_target        = int(data.get("rainbow_color_target", 0))
	best_wave_score_this_round  = int(data.get("best_wave_score_this_round", 0))
	wave_score_target           = int(data.get("wave_score_target", 0))
	best_pop_size_this_round    = int(data.get("best_pop_size_this_round", 0))
	big_pop_target              = int(data.get("big_pop_target", 0))
	best_cascade_score_this_round = int(data.get("best_cascade_score_this_round", 0))
	cascade_score_target          = int(data.get("cascade_score_target", 0))
	# If loading and the ante's boss preview was never rolled (old save predating
	# this system), roll one now so RoundIntro has something to show.
	if ante_boss_id == "" and not Bosses.catalog().is_empty():
		_roll_boss()
	var rs = data.get("round_state", {})
	_saved_round_state  = rs if rs is Dictionary else {}
	var ss = data.get("shop_state", {})
	_shop_state         = ss if ss is Dictionary else {}
	return str(data.get("scene", "main"))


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
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var dir: DirAccess = DirAccess.open("user://")
	if dir:
		dir.remove("save_data.json")


# --- Summary display --------------------------------------------------------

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
		elif effect == "spawn_tilt":
			names.append("%s +%d%% spawn" % [label, c * 5])
		else:
			if c > 1:
				names.append("%s ×%d" % [label, c])
			else:
				names.append(label)
	names.sort()
	return names

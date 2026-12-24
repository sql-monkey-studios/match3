extends Node2D

# Main gameplay scene. Single round of match-3. Reads target score and
# starting moves from the RunData singleton so each round scales with
# run progression. At round end: win → shop, loss → reset run.
#
# HUD ownership split:
#   - Left panel:  Round / Score / Moves
#   - Right panel: Gold / Items summary / Joker slots (5) / Score Burst
#   - Bottom:      HintLabel (doubles as a transient notice strip)
#   - Overlays:    JokerTooltip (on hover), SuperCandyTooltip (on hover),
#                  ResultOverlay (win/lose at round end)


var target_score: int = 0
var starting_moves: int = 0
var round_over: bool = false
var _moves_since_bomb_spawn: int = 0
# Total gold drained by Gold Drain / Multi-Debuff this round. Capped at
# GOLD_DRAIN_ROUND_CAP so the boss can't bottom-out a player's whole bank in
# a long round. Reset at round start (Main._ready scope = per-round scene).
var _gold_drain_this_round: int = 0
const GOLD_DRAIN_ROUND_CAP: int = 50
const GOLD_DRAIN_PER_SWAP: int = 5
var won_this_round: bool = false
var pending_win: bool = false
var _is_run_win: bool = false  # true when ante 8 boss is cleared
var _keep_going_button: Button = null

# Joker slot HUD + tooltip + sell flow lives in JokerHud (constructed in _ready
# below). Suffix provider injects live Patience-is-Key / Last-Stand math into
# the tooltip; on_sold callback updates the round's hint + gold labels.
var _joker_hud: JokerHud

@onready var board: Board = $Board
@onready var round_label: Label = $UI/RoundLabel
@onready var score_label: Label = $UI/ScoreLabel
@onready var moves_label: Label = $UI/MovesLabel
@onready var gold_label: Label = $UI/GoldLabel
var _shown_gold: int = -1   # last frame's gold, to notice income (-1: none yet)
@onready var items_label: RichTextLabel = $UI/ItemsLabel
@onready var jokers_header: Label = $UI/JokersHeader
@onready var joker_slots_root: Control = $UI/JokerSlots
@onready var hint_label: Label = $UI/HintLabel
@onready var chips_formula_label: Label = $UI/ChipsFormulaLabel
# Gravity-direction arrow shown only during the gravity_shift boss round.
# Built programmatically in _ready (kept off the .tscn so it's easy to
# version-control without conflict). Driven by board.gravity_direction_changed.
var _gravity_arrow_label: Label = null
@onready var left_items_label: RichTextLabel = $UI/LeftItemsLabel
@onready var wave_progress_label: RichTextLabel = $UI/WaveProgressLabel
@onready var challenge_label: RichTextLabel = $UI/ChallengeLabel
# Win-condition HUD labels: type -> RichTextLabel, resolved lazily from
# RunData.WIN_CONDITIONS[type]["hud_node"] (see _win_label).
var _win_labels: Dictionary = {}
@onready var score_burst_button: Button = $UI/ConsumableButtons/ScoreBurstButton
@onready var free_lookahead_button: Button = $UI/ConsumableButtons/FreeLookaheadButton
@onready var cherry_pick_button: Button = $UI/ConsumableButtons/CherryPickButton
@onready var super_cherry_pick_button: Button = $UI/ConsumableButtons/SuperCherryPickButton
@onready var barrel_roll_button: Button = $UI/ConsumableButtons/BarrelRollButton
@onready var chromatic_bomb_button: Button = $UI/ConsumableButtons/ChromaticBombButton
@onready var reshuffle_button: Button = $UI/ConsumableButtons/ReshuffleButton
@onready var wildcard_candy_button: Button = $UI/ConsumableButtons/WildcardCandyButton
@onready var mystery_box_button: Button = $UI/ConsumableButtons/MysteryBoxButton
@onready var detonator_button: Button = $UI/ConsumableButtons/DetonatorButton
@onready var color_convert_button: Button = $UI/ConsumableButtons/ColorConvertButton
# Tommy's items pack consumable buttons
@onready var sugar_rush_button: Button = $UI/ConsumableButtons/SugarRushButton
@onready var sticky_candy_button: Button = $UI/ConsumableButtons/StickyCandyButton
@onready var swap_anywhere_button: Button = $UI/ConsumableButtons/SwapAnywhereButton
@onready var sugar_crusher_button: Button = $UI/ConsumableButtons/SugarCrusherButton
@onready var joker_wax_button: Button = $UI/ConsumableButtons/JokerWaxButton
@onready var gravity_wedge_button: Button = $UI/ConsumableButtons/GravityWedgeButton
@onready var seed_packet_buttons: Dictionary = {
	"common": $UI/ConsumableButtons/SeedPacketCommonButton,
	"uncommon": $UI/ConsumableButtons/SeedPacketUncommonButton,
	"rare": $UI/ConsumableButtons/SeedPacketRareButton,
}
@onready var joker_polish_button: Button = $UI/JokerPolishButton
@onready var skip_token_button: Button = $UI/SkipTokenButton
@onready var end_round_button: Button = $UI/EndRoundButton
@onready var quit_button: Button = $UI/QuitButton
@onready var debug_menu_button: Button = $UI/DebugMenuButton
@onready var result_overlay: Panel = $UI/ResultOverlay
@onready var result_label: Label = $UI/ResultOverlay/ResultLabel
@onready var primary_button: Button = $UI/ResultOverlay/PrimaryButton
@onready var boss_banner: Panel = $UI/BossBanner
@onready var boss_banner_label: RichTextLabel = $UI/BossBanner/BossBannerLabel
@onready var boss_banner_close: Button = $UI/BossBanner/CloseButton

@onready var joker_tooltip: Panel = $UI/JokerTooltip
@onready var joker_tooltip_name: Label = $UI/JokerTooltip/TooltipName
@onready var joker_tooltip_category: Label = $UI/JokerTooltip/TooltipCategory
@onready var joker_tooltip_desc: RichTextLabel = $UI/JokerTooltip/TooltipDesc
@onready var joker_sell_button: Button = $UI/JokerTooltip/SellButton

@onready var sc_tooltip: Panel = $UI/SuperCandyTooltip
@onready var sc_tooltip_name: Label = $UI/SuperCandyTooltip/TooltipName
@onready var sc_tooltip_desc: RichTextLabel = $UI/SuperCandyTooltip/TooltipDesc


func _ready() -> void:
	add_child(AeroBackdrop.new())
	# Pull round parameters from persistent run state.
	target_score   = RunData.compute_target_for(RunData.WIN_SCORE)
	starting_moves = RunData.get_starting_moves()

	# Consume any saved mid-round state BEFORE connecting signals or refreshing
	# the UI so that everything sees the restored values from the start.
	var saved_round: Dictionary = RunData.get_saved_round_state()
	RunData.clear_saved_round_state()
	# A continued round keeps the goal it was saved with, so a balance change
	# cannot take away a met goal. A save with no "target" is from before #388.
	if not saved_round.is_empty():
		target_score = int(saved_round.get("target",
			RunData.compute_target_for(RunData.WIN_SCORE, RunData.PRE_388_ANTE_BASE_TARGETS)))

	if saved_round.is_empty():
		# Fresh round entry — consume the pending win condition chosen in
		# RoundIntro (challenge round) or DebugMenu (empty means Score), or leave
		# it for _apply_boss_modifiers (boss).
		# The save_game() call is deferred until AFTER every fresh-entry
		# side-effect (boss bombs, banked swaps, cotton candy, jelly tiles)
		# has run; see the _save_mid_round() at the end of this branch.
		_consume_pending_win_condition()
		RunData.stat_begin_round()  # round stats (#99)
		RunData.moves_remaining = starting_moves
		# Joker Polish is round-scoped — clear any leftover from the previous
		# round before the player can use a freshly-purchased Polish charge.
		RunData.polished_joker_id = ""
		# Round-scoped one-shot flags. Reset here at fresh-round entry — NOT in
		# the mid-round-reload branch (the saved values represent live state).
		RunData.echo_used = false
		RunData.first_strike_used = false
		RunData.apprentice_used = false
		RunData.max_cascade_depth_this_round = 0
		if RunData.is_boss_round():
			# Activate the ante's pre-rolled boss for the duration of this round.
			# Until this point, current_boss_id stays empty so in-round boss
			# mechanics (Gold Drain swap, bomb timer, BombDefuseZone) don't fire
			# on the ante's normal rounds.
			RunData.current_boss_id = RunData.ante_boss_id
			_apply_boss_modifiers()
			FeedbackOverlay.call_event("boss")  # dev-call game state (#349)
			# Board._ready ran before this — at that point RunData.blackout_color
			# was still -1 (cleared by advance_round / start_new_run), so
			# _random_type_avoid_match couldn't forbid blackout on the bottom row.
			# Sweep them silently now that the color is known. No-op for non-
			# blackout bosses (Board.clear_blackout_bottom_row_silent early-exits).
			await board.clear_blackout_bottom_row_silent()
			# Blackout candy takes no effects (#310): drop shiny/charged from tiles of the color.
			board.strip_blackout_effects()
			# Gravity Shift boss: roll the initial pending direction now so the
			# HUD arrow has a value to display before the player's first swap.
			board.roll_pending_gravity_direction()
		else:
			RunData.current_boss_id = ""
		RunData.consume_pending_bonus_moves()
		board.add_banked_swaps(RunData.pending_banked_swaps)
		RunData.consume_pending_banked_swaps()
		# Endowment: gift 20g at the start of every round.
		if RunData.purchased_vouchers.has(Vouchers.VOUCHER_ENDOWMENT):
			RunData.add_gold(20)
		# Quick Hands: arm the first-swap-free flag at the start of every round.
		# (Reset on mid-round reload would erase a flag the player already used,
		# so only the fresh-entry branch touches it.)
		RunData.quick_hands_available = RunData.purchased_vouchers.has(Vouchers.VOUCHER_QUICK_HANDS)
		# Hot Cells (#132): the first batch of glowing cells (a no-op without the joker).
		board.start_hot_cells()
		# Charge Rate (#189): charged candies at round start (a no-op without Charger).
		board.charge_round_start()
		FeedbackOverlay.call_event("round_start")  # dev-call game state (#349)
	else:
		# Returning mid-round — pending items were already consumed last session
		# (they are 0 in the mid-round save). Board deserialization restores the
		# correct _free_move_armed from the saved round snapshot.
		RunData.moves_remaining = int(saved_round.get("moves_remaining", starting_moves))
		RunData.consume_pending_bonus_moves()
		RunData.consume_pending_banked_swaps()
		# pending_gravity_direction isn't serialized — re-roll on reload so the
		# HUD arrow has a value to display. Acceptable that the rolled direction
		# differs from whatever was queued when the player quit.
		board.roll_pending_gravity_direction()

	_build_gravity_arrow_label()
	Music.begin_round(target_score if RunData.win_condition_type == RunData.WIN_SCORE else 0)  # dynamic music (#170)
	board.score_changed.connect(_on_score_changed)
	board.move_made.connect(_on_move_made)
	board.move_refunded.connect(_on_move_refunded)
	board.board_shuffled.connect(_on_board_shuffled)
	board.super_candy_hovered.connect(_on_super_candy_hovered)
	board.super_candy_unhovered.connect(_on_super_candy_unhovered)
	board.tiles_scored.connect(_on_tiles_scored)
	board.cotton_candy_destroyed.connect(_on_cotton_candy_destroyed)
	board.cotton_candy_target_changed.connect(_refresh_win_label.bind(RunData.WIN_COTTON_CANDY))
	board.jelly_layer_destroyed.connect(_on_jelly_layer_destroyed)
	board.wave_state_changed.connect(_on_wave_state_changed)
	board.gravity_direction_changed.connect(_on_gravity_direction_changed)
	# The fresh-round-entry branch above may have already rolled the direction
	# before this signal was connected — sync the label to the current value
	# now so a gravity_shift round shows its arrow on the first frame.
	_on_gravity_direction_changed(board.pending_gravity_direction)
	board.bomb_detonated.connect(_on_bomb_detonated)
	board.bomb_defused.connect(_on_bomb_defused)
	board.cherry_pick_used.connect(_on_cherry_pick_used)
	board.super_cherry_pick_used.connect(_on_super_cherry_pick_used)
	board.barrel_roll_used.connect(_on_barrel_roll_used)
	board.chromatic_bomb_used.connect(_on_consumable_used)
	board.reshuffle_used.connect(_on_consumable_used)
	board.wildcard_candy_used.connect(_on_consumable_used)
	board.wildcard_candy_placement.connect(_on_wildcard_candy_placement)
	board.detonator_used.connect(_on_consumable_used)
	board.color_convert_used.connect(_on_consumable_used)
	# Tommy's items pack signals
	board.sugar_rush_used.connect(_on_consumable_used)
	board.sticky_candy_used.connect(_on_sticky_candy_used)
	board.swap_anywhere_used.connect(_on_consumable_used)
	board.sugar_crusher_used.connect(_on_consumable_used)
	board.joker_wax_used.connect(_on_consumable_used)
	board.gravity_wedge_used.connect(_on_consumable_used)
	board.seed_packet_used.connect(_on_consumable_used)
	board.seed_hatched.connect(_on_seed_hatched)
	primary_button.pressed.connect(_on_primary_pressed)
	score_burst_button.pressed.connect(_on_score_burst_pressed)
	free_lookahead_button.pressed.connect(_on_free_lookahead_button_pressed)
	cherry_pick_button.pressed.connect(_on_cherry_pick_button_pressed)
	super_cherry_pick_button.pressed.connect(_on_super_cherry_pick_button_pressed)
	barrel_roll_button.pressed.connect(_on_barrel_roll_button_pressed)
	chromatic_bomb_button.pressed.connect(_on_chromatic_bomb_pressed)
	reshuffle_button.pressed.connect(_on_reshuffle_pressed)
	wildcard_candy_button.pressed.connect(_on_wildcard_candy_button_pressed)
	mystery_box_button.pressed.connect(_on_mystery_box_button_pressed)
	detonator_button.pressed.connect(_on_detonator_button_pressed)
	color_convert_button.pressed.connect(_on_color_convert_button_pressed)
	# Tommy's items pack buttons
	sugar_rush_button.pressed.connect(_on_sugar_rush_pressed)
	sticky_candy_button.pressed.connect(_on_sticky_candy_pressed)
	swap_anywhere_button.pressed.connect(_on_swap_anywhere_pressed)
	sugar_crusher_button.pressed.connect(_on_sugar_crusher_pressed)
	joker_wax_button.pressed.connect(_on_joker_wax_pressed)
	gravity_wedge_button.pressed.connect(_on_gravity_wedge_pressed)
	for r in seed_packet_buttons:
		seed_packet_buttons[r].pressed.connect(_on_seed_packet_pressed.bind(r))
	joker_polish_button.pressed.connect(_on_joker_polish_pressed)
	skip_token_button.pressed.connect(_on_skip_token_pressed)
	end_round_button.pressed.connect(_on_end_round_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	debug_menu_button.pressed.connect(_on_debug_menu_pressed)
	debug_menu_button.visible = RunData.DEBUG_MENU_ENABLED
	result_overlay.hide()
	sc_tooltip.hide()
	boss_banner.hide()
	boss_banner_close.pressed.connect(boss_banner.hide)
	# The boss pop-up, tooltips and result are SheetPanels: solid, not see-through
	# (Austin, 2026-12-08 and 2026-12-13, #322). Set in the scene file.
	boss_banner.mouse_filter = Control.MOUSE_FILTER_STOP   # clicks on the card never reach the board behind it
	_joker_hud = JokerHud.new(
		joker_slots_root, jokers_header, joker_tooltip,
		joker_tooltip_name, joker_tooltip_category, joker_tooltip_desc,
		joker_sell_button, get_viewport(),
		JokerHud.LAYOUT_GRID, JokerHud.PREFER_ABOVE,
	)
	_joker_hud.set_description_suffix_provider(_joker_desc_suffix)
	_joker_hud.set_on_sold(_on_joker_sold)
	# Drag-to-reorder (#139): never while a swap or cascade is resolving, since
	# effects iterate joker_slots; save so Continue keeps the new order.
	_joker_hud.set_reorder_allowed_provider(func() -> bool: return not board.busy and not round_over)
	_joker_hud.set_on_reordered(_save_mid_round)

	if not saved_round.is_empty():
		# Restore the board grid and score; board already has a fresh grid from
		# its own _ready() — deserialize() replaces it immediately (tiles are
		# freed synchronously so there's no visual flash before the first frame).
		board.deserialize(saved_round)
		var saved_score: int = int(saved_round.get("score", 0))
		board.add_score(saved_score)
		_gold_drain_this_round = int(saved_round.get("gold_drain", 0))
		_moves_since_bomb_spawn = int(saved_round.get("bomb_spawn_ctr", 0))
		_refresh_ui(saved_score)
		# add_score above re-set pending_win: a save taken while the Score
		# goal waited on the challenge comes back still waiting (#387).
		_refresh_end_round_button()
	else:
		_refresh_ui(0)
		board.spawn_cotton_candy_tiles()
		board.spawn_jelly_tiles()
		board.spawn_seed_tiles()
		if RunData.is_boss_round():
			_show_boss_banner()
		# Snapshot the freshly-set-up round so a quit before the first swap
		# reloads into the SAME round (same bombs, banks, cotton-candy/jelly
		# layout) instead of re-running every spawn from scratch.
		_save_mid_round()
	# Playtest scenario (`-- --playtest scenario=<name>`): its exact board,
	# with the swap under test highlighted. No-op in normal play.
	PlaytestBoot.place_board(board)


func _process(_delta: float) -> void:
	if _joker_hud == null:
		return   # _ready is still awaiting the blackout sweep before building the HUD
	_joker_hud.set_enabled(not round_over)
	_joker_hud.update_tooltip()
	if _shown_gold >= 0 and RunData.gold > _shown_gold:
		AeroMotion.shine(gold_label)
	_shown_gold = RunData.gold
	# In-round gold can change via Penny, Gold Vein, Gold Cube, Interest Spike,
	# Jackpot, Gilded (reads gold for chips but doesn't change it), and Shiny
	# Candy. Rather than wire a gold_changed signal through RunData, we just
	# poll cheaply each frame and refresh the label if it moved.
	var current_gold_text: String = CoinGlyph.amount(RunData.gold)
	if gold_label.text != current_gold_text:
		gold_label.text = current_gold_text
	_refresh_free_lookahead_button()
	# Points formula: always visible. Shows base points/tile plus any flat bonuses
	# from jokers that are currently active (Streak, etc.).
	var bonus: int = 0
	if _player_has_joker_id("streak"):
		bonus += board.get_streak_bonus()
	var formula: String = "%d points/tile" % BoardScorer.tile_base_points()
	if bonus > 0:
		formula += "  +  %d points" % bonus
	if _player_has_joker_id("lone_wolf"):
		var lw: float = BoardScorer.lone_wolf_bonus(RunData.joker_slots.size() - 1) * float(RunData.count_joker_copies("lone_wolf"))
		if lw > 0.0:
			formula += "  +  %.1fx wave mult (Lone Wolf)" % lw
	if chips_formula_label.text != formula:
		chips_formula_label.text = formula


func _on_score_changed(new_score: int) -> void:
	Music.on_score(new_score, target_score if RunData.win_condition_type == RunData.WIN_SCORE else 0)
	if RunData.win_condition_type == RunData.WIN_SCORE:
		score_label.text = "Score: %d / %d" % [new_score, target_score]
		if not round_over and not pending_win and new_score >= target_score:
			pending_win = true
	else:
		score_label.text = "Score: %d" % new_score
	# score_changed fires after every wave — use it to check and refresh the
	# counter-style conditions (WIN_CONDITIONS "on_score") whose state was
	# updated by Board's bump_* helpers during the same wave.
	if round_over:
		return
	var type: String = RunData.win_condition_type
	if RunData.WIN_CONDITIONS.get(type, {}).get("on_score", false):
		_refresh_win_label(type)
		if not pending_win and RunData.win_met(type):
			pending_win = true
	# The optional challenge (#317) only tracks here; the swap and consumable
	# handlers end a round that was waiting on it (#387).
	_refresh_challenge_label()


# Event-driven conditions (collect color, cotton candy, jelly, bombs): add the
# gained progress, refresh the HUD, flag the win. Caller has already checked
# round_over and that `type` is the active condition.
func _on_win_progress(type: String, amount: int) -> void:
	RunData.add_win_progress(type, amount)
	_refresh_win_label(type)
	_refresh_challenge_label()
	# Only the round objective wins the round; a challenge (#317) can only keep
	# a Score round going until it is done (#387).
	if type == RunData.win_condition_type and not pending_win and RunData.win_met(type):
		pending_win = true


func _on_tiles_scored(type_counts: Dictionary) -> void:
	Music.on_wave()  # dynamic music (#170): one scored cascade wave
	for _c in type_counts.keys():  # round stats (#99), always on
		RunData.stat_color("colors", int(_c), int(type_counts[_c]))
		RunData.stat_color("color_waves", int(_c))
	if round_over or not RunData.tracks_win(RunData.WIN_COLLECT_COLOR):
		return
	var gained: int = type_counts.get(RunData.win_color(), 0)
	if gained <= 0:
		return
	_on_win_progress(RunData.WIN_COLLECT_COLOR, gained)


func _on_cotton_candy_destroyed(count: int) -> void:
	RunData.stat_add("cotton", count)  # round stats (#99), always on
	if round_over or not RunData.tracks_win(RunData.WIN_COTTON_CANDY):
		return
	_on_win_progress(RunData.WIN_COTTON_CANDY, count)


func _on_jelly_layer_destroyed(count: int) -> void:
	RunData.stat_add("jelly", count)  # round stats (#99), always on
	if round_over or not RunData.tracks_win(RunData.WIN_JELLY):
		return
	_on_win_progress(RunData.WIN_JELLY, count)

# Drought boss progress. Board emits at the end of every cascade with the
# bank toward the next refill, the threshold itself, and whether a refill
# fired this cascade. Refresh the persistent label; flash the hint label when
# at least one refill landed so the player gets visible feedback.
func _on_wave_state_changed(cleared: int, threshold: int, refilled_this_cascade: bool) -> void:
	if round_over:
		return
	_refresh_wave_label(cleared, threshold)
	if refilled_this_cascade:
		hint_label.text = "Wave refilled! Next threshold: %d tiles" % threshold


func _on_bomb_defused() -> void:
	if round_over or RunData.win_condition_type != RunData.WIN_DEFUSE_BOMBS:
		return
	var was_pending: bool = pending_win
	_on_win_progress(RunData.WIN_DEFUSE_BOMBS, 1)
	var newly_won: bool = pending_win and not was_pending
	if not newly_won and not board.has_active_bomb():
		_moves_since_bomb_spawn = 0
		board.spawn_bomb()


func _on_bomb_detonated(moves_lost: int) -> void:
	if round_over:
		return
	RunData.moves_remaining = max(0, RunData.moves_remaining - moves_lost)
	moves_label.text = "Swaps: %d" % RunData.moves_remaining
	hint_label.text = "Detonation! -%d swaps" % moves_lost
	# Out of swaps? _on_move_made checks once every blast is over (#390), so Saving
	# Grace never saves a half-blown board.


func _on_move_made() -> void:
	Music.on_move_made()
	if round_over:
		return
	RunData.stat_add("swaps")  # round stats (#99): swap commits, refunds not netted
	boss_banner.hide()
	# Quick Hands consume lives in Board._try_swap's success branch — it emits
	# move_refunded(+1) before this move_made fires, so net cost is 0 there too.
	RunData.moves_remaining = maxi(RunData.moves_remaining - 1, 0)   # Reckless costs 2
	moves_label.text = "Swaps: %d" % RunData.moves_remaining
	if (RunData.current_boss_id == Bosses.BOSS_GOLD_DRAIN \
			or RunData.current_boss_id == Bosses.BOSS_MULTI_DEBUFF) \
			and RunData.gold > 0 and _gold_drain_this_round < GOLD_DRAIN_ROUND_CAP:
		var remaining_cap: int = GOLD_DRAIN_ROUND_CAP - _gold_drain_this_round
		var drain: int = min(GOLD_DRAIN_PER_SWAP, min(RunData.gold, remaining_cap))
		if drain > 0:
			RunData.gold -= drain
			_gold_drain_this_round += drain
			hint_label.text = "Gold Drain — -%s" % CoinGlyph.amount(drain)
	# Not on the swap that won the round: its bombs no longer matter.
	if RunData.current_boss_id == Bosses.BOSS_BOMB_TILES and not pending_win:
		await board.tick_bomb_timers()   # blasts finish before anything spawns or saves (#390)
		_moves_since_bomb_spawn += 1
		if _moves_since_bomb_spawn >= Board.BOMB_SPAWN_INTERVAL:
			_moves_since_bomb_spawn = 0
			board.spawn_bomb()
			board.spawn_bomb()
	# Hot Cells (#132): every committed swap counts toward the next spawn.
	# Before the end-of-round branches so the mid-round save holds the new cells.
	board.on_swap_committed()
	if pending_win and (RunData.moves_remaining <= 0 or not _holding()):
		_end_round(true)
	elif RunData.moves_remaining <= 0:
		_end_round(false)
	else:
		# Round still in progress — snapshot board state so the player can quit
		# and resume exactly here.
		_refresh_end_round_button()
		_save_mid_round()


# The Score goal is met, the accepted challenge (#317) is not, and the round is
# still live: it goes on until the challenge is done, the swaps run out or the
# player presses End round (#387). Every way out is a win.
func _holding() -> bool:
	return pending_win and not round_over and RunData.challenge_open()


func _refresh_end_round_button() -> void:
	var holding: bool = _holding()
	if holding and not end_round_button.visible:
		hint_label.text = "Score goal met! Finish the challenge or End round"
	elif end_round_button.visible and not holding:
		hint_label.text = ""   # the button it names is going away
	end_round_button.visible = holding
	_refresh_skip_token_button()   # hidden while holding


func _on_end_round_pressed() -> void:
	if board.busy or not _holding():
		return
	_end_round(true)


# Serialize the current board + HUD state into a mid-round save. Called after
# every resolved swap while the round is live. Overwrites the round-start
# checkpoint so Continue always restores the most recent board.
func _save_mid_round() -> void:
	RunData.save_game("main", _round_state())


# The board and the round counters, as a mid-round save holds them.
func _round_state() -> Dictionary:
	var round_state: Dictionary = board.serialize()
	round_state["score"]           = board.score
	round_state["target"]          = target_score
	round_state["moves_remaining"] = RunData.moves_remaining
	round_state["gold_drain"]      = _gold_drain_this_round
	round_state["bomb_spawn_ctr"]  = _moves_since_bomb_spawn
	return round_state


# A seed hatched (#391): name the reward. Gold is polled every frame; a joker,
# consumable or item needs the HUD rebuilt to show.
func _on_seed_hatched(_cell: Vector2i, result: Dictionary) -> void:
	if round_over:
		return
	hint_label.text = "Seed hatched: %s" % SeedData.hatch_text(result)
	if str(result.get("kind", "")) in ["consumable", "item", "joker"]:
		_refresh_ui(board.score)


# Board emits this when a joker effect refunds moves (Move Refund super,
# Lucky Refund / High Roller / Trickle on-match jokers). Fires BEFORE
# move_made, so the swap's own move cost is still subtracted normally —
# a refund just offsets it.
func _on_move_refunded(count: int) -> void:
	if round_over or count == 0:
		return
	RunData.moves_remaining += count
	moves_label.text = "Swaps: %d" % RunData.moves_remaining
	# Small transient notice. Positive = bonus swap (jokers), negative = extra
	# cost (Reckless armed + matchless commit).
	if count > 0:
		hint_label.text = "+%d swap%s added" % [count, "s" if count > 1 else ""]
	else:
		var spent: int = -count
		hint_label.text = "Reckless — %d extra swap%s spent" % [spent, "s" if spent > 1 else ""]


func _on_score_burst_pressed() -> void:
	if round_over:
		return
	if RunData.count_consumable("score_burst") <= 0:
		return
	RunData.consume("score_burst")
	board.add_score(100, true)
	_refresh_score_burst_button()
	_refresh_left_items_label()
	# Save immediately so the consumed burst and score change survive a quit
	# even if the player doesn't make another swap before closing. Mid-swap it waits
	# for the next save, so a half-resolved board is never stored (#415).
	if not pending_win:
		if not board.busy:
			_save_mid_round()
	elif _holding():
		# Shown even mid-swap: a swap that reverts has no move_made after it.
		_refresh_end_round_button()
		if not board.busy:   # never save a half-resolved board
			_save_mid_round()


func _end_round(won: bool) -> void:
	# Saving Grace: once per run, the first round you would lose grants +3 swaps
	# and continues silently. Locked design decision (2026-05-13). Returns
	# without touching round_over so the player keeps playing the same round.
	if not won and RunData.purchased_vouchers.has(Vouchers.VOUCHER_SAVING_GRACE) \
			and not RunData.saving_grace_used:
		RunData.saving_grace_used = true
		RunData.moves_remaining = 3
		moves_label.text = "Swaps: %d" % RunData.moves_remaining
		hint_label.text = "Saving Grace — +3 swaps to keep playing!"
		_save_mid_round()
		return
	round_over = true
	won_this_round = won
	RunData.stat_finish_round(won)  # round stats (#99)
	FeedbackOverlay.call_event("round_end", {"result": "won" if won else "lost", "score": board.score})  # dev-call game state (#349)
	board.disable()
	_refresh_score_burst_button()
	_refresh_free_lookahead_button()
	_refresh_cherry_pick_button()
	_refresh_super_cherry_pick_button()
	_refresh_barrel_roll_button()
	_refresh_chromatic_bomb_button()
	_refresh_reshuffle_button()
	_refresh_wildcard_candy_button()
	_refresh_mystery_box_button()
	_refresh_detonator_button()
	_refresh_color_convert_button()
	_refresh_joker_polish_button()
	_refresh_end_round_button()
	_refresh_tommy_consumable_buttons()
	_joker_hud.hide_tooltip()
	_on_super_candy_unhovered()
	boss_banner.hide()
	for type in RunData.WIN_CONDITIONS.keys():
		if _win_label(type) != null:
			_win_label(type).hide()
	wave_progress_label.hide()
	challenge_label.hide()
	score_label.show()
	var challenge_result: Dictionary = {"met": false}
	if won:
		var gold_before: int = RunData.gold
		var earned: int = int(float(RunData.leftover_swap_gold(RunData.moves_remaining)) * RunData.gold_gain_multiplier())
		RunData.add_gold(earned)
		# Cash Cascade: +1 gold per copy for each cascade depth ≥2 reached.
		var cash_cascade_copies: int = RunData.count_permanent("cash_cascade")
		if cash_cascade_copies > 0 and RunData.max_cascade_depth_this_round >= 2:
			var cc_gold: int = int(float((RunData.max_cascade_depth_this_round - 1) * cash_cascade_copies) * RunData.gold_gain_multiplier())
			RunData.add_gold(cc_gold)
		# Orchard Keeper (#114): 3 gold per seed hatched this run, per copy.
		var orchard_copies: int = RunData.count_joker_copies("orchard_keeper")
		var orchard_gold: int = int(float(RunData.orchard_keeper_pay(RunData.orchard_hatches, orchard_copies)) * RunData.gold_gain_multiplier())
		if orchard_gold > 0:
			RunData.add_gold(orchard_gold)
		var interest_cap: int = RunData.effective_interest_cap()
		var interest_base: int = min((gold_before / RunData.effective_interest_divisor()) * 10, interest_cap)
		# Show the post-Greed-Token amount in the round summary so the displayed
		# number matches the actual gold delta.
		var interest: int = int(float(interest_base) * RunData.gold_gain_multiplier())
		RunData.add_gold(interest)
		# Optional challenge (#317): paid after interest so it never earns interest itself.
		challenge_result = RunData.settle_challenge()
		gold_label.text = CoinGlyph.amount(RunData.gold)
		# Carry unused banked swaps into the next round. The queued flag means
		# one was armed but not used — include it in the carry-over count.
		var leftover_banked: int = board.get_free_moves_armed()
		if board.is_free_swap_queued():
			leftover_banked += 1
		if leftover_banked > 0:
			RunData.pending_banked_swaps += leftover_banked
		RunData.save_game("shop")
		var result_text: String = "Round %d cleared!\n+%s (%d swaps left)" % [
			RunData.round_number, CoinGlyph.amount(earned), RunData.moves_remaining,
		]
		if orchard_gold > 0:
			result_text += "\n+%s (Orchard Keeper, %d hatched)" % [CoinGlyph.amount(orchard_gold), RunData.orchard_hatches]
		if interest > 0:
			result_text += "\n+%s (interest on %s)" % [CoinGlyph.amount(interest), CoinGlyph.amount(gold_before)]
		if challenge_result.get("met", false):
			result_text += "\n%s challenge done: +%s" % [challenge_result["tier"], CoinGlyph.amount(challenge_result["gold"])]
			if challenge_result["joker"] != "":
				result_text += "\n+ Joker: %s" % challenge_result["joker_name"]
		result_text += "\nTotal: %s" % CoinGlyph.amount(RunData.gold)
		var win_line: String = RunData.win_result_line(RunData.win_condition_type)
		if win_line != "":
			result_text = "Round %d cleared!\n%s\n" % [RunData.round_number, win_line] \
				+ result_text.substr(result_text.find("\n") + 1)
		primary_button.text = "Enter Shop"
		result_label.text = result_text
		if RunData.get_ante() == 8 and RunData.is_boss_round():
			_is_run_win = true
			_layout_win_overlay()
			result_label.text = "*** YOU BEAT THE GAME! ***\nAnte 8 cleared!\nJokers: %d   %s\n\n" % [
				RunData.joker_slots.size(), CoinGlyph.amount(RunData.gold),
			] + result_text
	else:
		RunData.delete_save()
		var loss_text: String = RunData.loss_result_text(RunData.win_condition_type)
		if loss_text != "":
			result_label.text = loss_text + "\nRound %d — Run ended." % RunData.round_number
		else:
			result_label.text = "Out of swaps!\nRound %d — %d / %d.\nRun ended." % [
				RunData.round_number, board.score, target_score,
			]
		primary_button.text = "Return to Menu"
	if not _is_run_win:
		_fit_result_overlay()
	result_overlay.show()


# Grow the result panel to hold its text, around the same centre, with the button
# under the text (#393: a challenge reward ran over the edge of the fixed box).
func _fit_result_overlay() -> void:
	const PAD: float = 28.0
	const BUTTON := Vector2(200, 52)
	var center: Vector2 = result_overlay.position + result_overlay.size / 2.0
	var text: Vector2 = result_label.get_minimum_size()
	var box := Vector2(maxf(400.0, text.x + PAD * 2.0), maxf(300.0, text.y + BUTTON.y + PAD * 3.0))
	result_overlay.size = box
	result_overlay.position = center - box / 2.0
	result_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	result_label.position = Vector2(PAD, PAD)
	result_label.size = Vector2(box.x - PAD * 2.0, box.y - BUTTON.y - PAD * 3.0)
	primary_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	primary_button.size = BUTTON
	primary_button.position = Vector2((box.x - BUTTON.x) / 2.0, box.y - BUTTON.y - PAD)


# Beating ante 8: a wider result panel with "End Run" and "Continue (Endless)"
# side by side inside it. Continue is the bright one: the first winner (Jory,
# 2026-05-19) missed it and ended the run by habit.
func _layout_win_overlay() -> void:
	const SIZE := Vector2(640, 470)
	const BUTTON := Vector2(230, 56)
	result_overlay.position = (get_viewport_rect().size - SIZE) / 2.0
	result_overlay.size = SIZE
	result_label.theme_type_variation = "HudGold"
	result_label.add_theme_font_size_override("font_size", 24)
	result_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	result_label.position = Vector2(20, 18)
	result_label.size = Vector2(SIZE.x - 40.0, SIZE.y - BUTTON.y - 60.0)
	if _keep_going_button == null:
		_keep_going_button = Button.new()
		_keep_going_button.pressed.connect(_on_keep_going_pressed)
		result_overlay.add_child(_keep_going_button)
	_keep_going_button.text = "Continue (Endless)"
	_keep_going_button.theme_type_variation = "PrimaryButton"
	_keep_going_button.add_theme_font_size_override("font_size", 20)
	primary_button.text = "End Run"
	primary_button.theme_type_variation = "QuietButton"
	var y: float = SIZE.y - BUTTON.y - 24.0
	var x: float = (SIZE.x - BUTTON.x * 2.0 - 20.0) / 2.0
	for b in [primary_button, _keep_going_button]:
		b.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		b.position = Vector2(x, y)
		b.size = BUTTON
		x += BUTTON.x + 20.0


func _on_primary_pressed() -> void:
	if _is_run_win:
		RunData.delete_save()
		RunData.start_new_run()
		get_tree().change_scene_to_file("res://scenes/StartMenu.tscn")
	elif won_this_round:
		get_tree().change_scene_to_file("res://scenes/Shop.tscn")
	else:
		RunData.start_new_run()
		get_tree().change_scene_to_file("res://scenes/StartMenu.tscn")


func _on_keep_going_pressed() -> void:
	get_tree().change_scene_to_file("res://scenes/Shop.tscn")


func _on_debug_menu_pressed() -> void:
	# Mid-swap/cascade the grid has null cells and the move isn't deducted yet;
	# serializing then would save a corrupt snapshot. Ignore the click. After the
	# round nothing is saved, and the board stays busy for good (#415).
	if board.busy and not round_over:
		return
	DebugMenu.caller = "main"
	if not round_over:
		var round_state: Dictionary = _round_state()
		RunData.set_saved_round_state(round_state)
		RunData.save_game("main", round_state)
	get_tree().change_scene_to_file("res://scenes/DebugMenu.tscn")


func _on_quit_pressed() -> void:
	# Save mid-round state (if the round is still live) then return to the
	# start menu. The start menu is a safer landing spot than quitting outright
	# since the player might want to start a new run immediately.
	if board.busy and not round_over:
		return   # don't snapshot a half-resolved board; player can click again
	if not round_over:
		_save_mid_round()
	get_tree().change_scene_to_file("res://scenes/StartMenu.tscn")


func _refresh_ui(current_score: int) -> void:
	var ante: int = RunData.get_ante()
	var round_in_ante: int = RunData.get_round_in_ante()
	if RunData.is_boss_round():
		round_label.text = "Ante %d · BOSS" % ante
	else:
		round_label.text = "Ante %d · Round %d/3" % [ante, round_in_ante]
	# Hover shows this ante's boss (#326). Labels ignore the mouse by default.
	round_label.mouse_filter = Control.MOUSE_FILTER_PASS
	round_label.tooltip_text = Bosses.ante_tooltip(RunData.ante_boss_id, ante)
	if RunData.win_condition_type == RunData.WIN_SCORE:
		score_label.text = "Score: %d / %d" % [current_score, target_score]
	else:
		score_label.text = "Score: %d" % current_score
	_set_hover(score_label, RunData.win_tooltip(RunData.WIN_SCORE, target_score)
			if RunData.win_condition_type == RunData.WIN_SCORE else "")
	moves_label.text = "Swaps: %d" % RunData.moves_remaining
	gold_label.text = CoinGlyph.amount(RunData.gold)
	_refresh_all_win_labels()
	_refresh_wave_label()
	_refresh_items_label()
	_refresh_left_items_label()
	_joker_hud.refresh_slots()
	_fit_joker_panel()
	_refresh_score_burst_button()
	_refresh_free_lookahead_button()
	_refresh_cherry_pick_button()
	_refresh_super_cherry_pick_button()
	_refresh_barrel_roll_button()
	_refresh_chromatic_bomb_button()
	_refresh_reshuffle_button()
	_refresh_wildcard_candy_button()
	_refresh_mystery_box_button()
	_refresh_detonator_button()
	_refresh_color_convert_button()
	_refresh_joker_polish_button()
	_refresh_skip_token_button()
	# Tommy's items pack
	_refresh_tommy_consumable_buttons()


func _refresh_wave_label(cleared: int = -1, threshold: int = -1) -> void:
	if RunData.current_boss_id != Bosses.BOSS_WAVE:
		wave_progress_label.hide()
		return
	# When called without explicit args (e.g. _refresh_ui after deserialize),
	# pull the live bank + threshold from Board so the label reflects whatever
	# was restored from save instead of resetting to 0.
	if threshold < 0:
		threshold = board.get_wave_threshold()
	if cleared < 0:
		cleared = board.get_wave_cleared()
	wave_progress_label.text = AeroTheme.tint("[color=accent_blue]Wave[/color]  %d / %d" % [cleared, threshold])
	wave_progress_label.show()


# --- Win-condition HUD (table-driven; see RunData.WIN_CONDITIONS) -------------

# Label node for a win condition, resolved from its "hud_node" table field.
# null for conditions without a HUD label (Score).
func _win_label(type: String) -> RichTextLabel:
	if not _win_labels.has(type):
		var node_name: String = RunData.WIN_CONDITIONS.get(type, {}).get("hud_node", "")
		_win_labels[type] = get_node_or_null("UI/" + node_name) if node_name != "" else null
	return _win_labels[type]


# Show this condition's progress label while it is the active condition, hide it
# otherwise (and bring the plain Score label back when the round is Score).
func _refresh_win_label(type: String) -> void:
	var label: RichTextLabel = _win_label(type)
	if label == null:
		return
	if RunData.win_condition_type != type:
		label.hide()
		if RunData.win_condition_type == RunData.WIN_SCORE:
			score_label.show()
		return
	label.text = RunData.win_hud_text(type)
	_set_hover(label, RunData.win_tooltip(type))
	score_label.hide()
	label.show()


func _refresh_all_win_labels() -> void:
	for type in RunData.WIN_CONDITIONS.keys():
		_refresh_win_label(type)
	_refresh_challenge_label()


# An objective's hover text (#394). The HUD labels ignore the mouse in the scene;
# PASS lets them show it without taking clicks.
func _set_hover(label: Control, text: String) -> void:
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	label.tooltip_text = text


# Optional challenge row (#317): tier + progress beside the Score line.
func _refresh_challenge_label() -> void:
	if challenge_label == null:
		return
	var text: String = RunData.challenge_hud_text()
	if text == "" or round_over:
		challenge_label.hide()
		return
	challenge_label.text = text
	_set_hover(challenge_label, RunData.challenge_tooltip())
	challenge_label.show()


func _refresh_items_label() -> void:
	var counts: Dictionary = {}
	for id in RunData.permanent_items:
		counts[id] = counts.get(id, 0) + 1

	# Build shape-multiplier rows with hints. Each row covers one tile_type and
	# folds contributions from that color's Boost item + Sweet Glaze.
	var lines: Array = []
	var global_count: int = counts.get("global_boost", 0)
	var shown_types: Dictionary = {}
	var shape_entries: Array = []
	for id in counts.keys():
		var item: Dictionary = Items.by_id(id)
		if item.get("effect", "") != "shape_multiplier":
			continue
		var tile_type: int = item.get("tile_type", -1)
		shown_types[tile_type] = true
		var mult: float = 1.0 + float(counts[id]) * 0.25 + float(global_count) * 0.05
		shape_entries.append({"mult": mult, "tile_type": tile_type, "boost_id": id, "boost_n": counts[id]})
	if global_count > 0:
		for tile_type in range(6):
			if shown_types.has(tile_type):
				continue
			shape_entries.append({"mult": 1.0 + float(global_count) * 0.05, "tile_type": tile_type, "boost_id": "", "boost_n": 0})
	shape_entries.sort_custom(func(a, b): return a.mult > b.mult)
	for e in shape_entries:
		var line_body: String = "%s [font_size=26]×%.2f[/font_size]" % [
			GameUI.shape_icon_bbcode(e.tile_type, 26), e.mult,
		]
		var hint_parts: Array = []
		if e.boost_id != "":
			var bd: Dictionary = Items.by_id(e.boost_id)
			hint_parts.append("%s ×%d: %s" % [bd.get("name", e.boost_id), e.boost_n, bd.get("description", "")])
		if global_count > 0:
			var gd: Dictionary = Items.by_id("global_boost")
			hint_parts.append("Sweet Glaze ×%d: %s" % [global_count, gd.get("description", "")])
		# Godot's [hint=...] attribute is single-line — joining hint_parts with
		# a literal "\n" breaks BBCode parsing on the Sweet-Glaze + shape-boost
		# combo and the raw [hint=...]...[/hint] markup renders as visible text.
		lines.append(GameUI.hint(" · ".join(hint_parts), line_body))

	for id in counts.keys():
		var item: Dictionary = Items.by_id(id)
		var line: String = ""
		match item.get("effect", ""):
			"shape_multiplier", "global_shape_multiplier":
				continue  # already rendered in the shape rows above
			"cascade_multiplier":
				line = "[color=accent_blue]Cascade[/color] +%.2f×/chain" % (float(counts[id]) * 0.25)
			"spawn_tilt":
				var tilt_icon: String = GameUI.shape_icon_bbcode(int(item.get("tile_type", -1)), 22)
				line = "%s Tilt +%d%% spawn" % [tilt_icon, int(counts[id]) * 5]
			_:
				var nm: String = item.get("name", id)
				if int(counts[id]) > 1:
					line = "%s ×%d" % [nm, int(counts[id])]
				else:
					line = nm
		var desc: String = String(item.get("description", ""))
		var note: String = Jokers.copy_note(id)
		if note != "":
			desc += " · " + note   # [hint=] must stay single-line
		if desc != "":
			lines.append(GameUI.hint(desc, line))
		else:
			lines.append(line)
	lines.append_array(Upgrades.owned_lines())   # shop upgrades (#259)

	if lines.is_empty():
		items_label.text = AeroTheme.tint("[color=ink_soft](none yet)[/color]")
	else:
		items_label.text = AeroTheme.tint("\n".join(lines))


func _refresh_left_items_label() -> void:
	var lines: Array = []
	# Each entry wrapped in [hint=description]…[/hint] so hovering reveals the
	# item's catalog description. Items.by_id(id).description for catalogued
	# items; inline descriptions for cross-system statuses (Polished / Banked
	# Swaps / Wax).
	var consumable_items: Array = [
		["score_burst",       "gold_text", "Score Burst"],
		["cherry_pick",       "accent_orange", "Cherry Pick"],
		["super_cherry_pick", "accent_red", "Super Cherry Pick"],
		["barrel_roll",       "accent_green", "Barrel Roll"],
		["chromatic_bomb",    "accent_pink", "Chromatic Bomb"],
		["reshuffle",         "accent_violet", "Re-shuffle"],
		["wildcard_candy",    "accent_pink", "Wildcard Candy"],
		["joker_polish",      "gold_text", "Joker Polish"],
	]
	for entry in consumable_items:
		var id: String = entry[0]
		var color: String = entry[1]
		var nm: String = entry[2]
		var count: int = RunData.count_consumable(id)
		if count <= 0:
			continue
		var body: String = "[color=%s]%s ×%d[/color]" % [color, nm, count]
		lines.append(_wrap_hint(body, Items.by_id(id).get("description", "")))
	if RunData.polished_joker_id != "":
		var jname: String = Jokers.by_id(RunData.polished_joker_id).get("name", RunData.polished_joker_id)
		var body_p: String = "[color=gold_text]Polished:[/color] %s" % jname
		var polish_hint: String = str(Jokers.by_id(RunData.polished_joker_id).get("polish_text", ""))
		if polish_hint == "":
			polish_hint = "Joker Polish is active — %s's effect fires twice this round." % jname
		lines.append(_wrap_hint(body_p, polish_hint))
	var banked: int = board.get_free_moves_armed()
	if banked > 0:
		var body_b: String = "[color=accent_blue]Banked Swaps: %d[/color]" % banked
		lines.append(_wrap_hint(body_b, "Free Lookahead bank — these swaps don't draw from your pool."))
	if RunData.sugar_rush_charges > 0:
		var body_s: String = "[color=gold_text]Sugar Rush ×%d[/color]" % RunData.sugar_rush_charges
		lines.append(_wrap_hint(body_s, Items.by_id("sugar_rush").get("description", "")))
	if RunData.sticky_candy_armed:
		var body_st: String = "[color=accent_orange]Sticky: ARMED[/color]"
		lines.append(_wrap_hint(body_st, Items.by_id("sticky_candy").get("description", "")))
	if RunData.gravity_wedge_armed:
		var body_gw: String = "[color=accent_blue]Gravity Wedge: ARMED[/color]"
		lines.append(_wrap_hint(body_gw, Items.by_id("gravity_wedge").get("description", "")))
	if RunData.wax_joker_id != "":
		var wax_name: String = Jokers.by_id(RunData.wax_joker_id).get("name", RunData.wax_joker_id)
		var body_w: String = "[color=accent_orange]Wax: %s[/color]" % wax_name
		lines.append(_wrap_hint(body_w, "Joker Wax armed — %s's on-match effect fires twice on the next match." % wax_name))
	if lines.is_empty():
		left_items_label.text = AeroTheme.tint("[color=ink_soft](none yet)[/color]")
	else:
		left_items_label.text = AeroTheme.tint("\n".join(lines))


# Wrap a rendered line in [hint=...]...[/hint] BBCode when a description is
# available; otherwise return the bare line. RichTextLabel must have
# mouse_filter=STOP for hover detection to fire (see Main.tscn).
func _wrap_hint(body: String, desc: String) -> String:
	if desc == "":
		return body
	return GameUI.hint(desc, body)


# Live tooltip suffix for jokers whose effect depends on current game state.
# Sampled when the player hovers a slot — the tooltip doesn't refresh
# continuously while shown.
func _joker_desc_suffix(jid: String, _joker: Dictionary, slot_index: int) -> String:
	# A Paint or Devotion (or a Mirror copying one) printed in the Blackout color does
	# nothing (#135, #137).
	var effective_id: String = RunData.effective_joker_at(slot_index)
	if RunData.blackout_color >= 0 and (effective_id == "paint" or effective_id == "devotion") \
			and RunData.effective_color_at(slot_index) == RunData.blackout_color:
		return "\n\n[color=accent_red]Blacked out this round: this %s does nothing.[/color]" % Jokers.by_id(effective_id).name
	if jid == "patience_is_key":
		var supers: int = board.count_super_candies()
		var bonus: float = float(supers) * Board.PATIENCE_MULT_PER_SUPER
		return "\n\nCurrent: %d super candies on board → +%.2f×" % [supers, bonus]
	if jid == "last_stand":
		var deficit: int = max(0, Board.LAST_STAND_THRESHOLD - RunData.moves_remaining)
		var bonus: float = float(deficit) * Board.LAST_STAND_PER_MOVE
		return "\n\nCurrent: %d swap%s remaining → +%.2f× cascade mult" % [
			RunData.moves_remaining, "" if RunData.moves_remaining == 1 else "s", bonus,
		]
	if jid == "hot_cells":
		var hotter: int = RunData.upgrade_count(Upgrades.UPGRADE_HOTTER)
		var every: int = Upgrades.hot_interval(RunData.upgrade_count(Upgrades.UPGRADE_QUICKER))
		return "

Now: every %s, %d cells, up to %d, +%d each. Glowing: %d." % [
			"swap" if every <= 1 else "%d swaps" % every, Upgrades.hot_per_spawn(hotter), Upgrades.hot_cap(hotter),
			Upgrades.hot_payout(RunData.upgrade_count(Upgrades.UPGRADE_SEARING)), board.hot_cells.size()]
	return ""


# The panel grows with the second row of slots (Negative jokers, extra slot).
func _fit_joker_panel() -> void:
	var slots: int = RunData.JOKER_SLOT_LIMIT + RunData.bonus_joker_slots
	($UI/JokersPanel as Panel).offset_bottom = joker_slots_root.offset_top + 124.0 + JokerHud.ROW_STEP * ((slots - 1) / RunData.JOKER_SLOT_LIMIT)


# JokerHud refreshes slots itself after a sell — Main only needs to update the
# round HUD bits that aren't owned by the HUD (hint label, gold display).
func _on_joker_sold(refund: int, _joker: Dictionary) -> void:
	hint_label.text = "Sold joker — +%s." % CoinGlyph.amount(refund)
	gold_label.text = CoinGlyph.amount(RunData.gold)
	_fit_joker_panel()   # a sold Negative joker takes its slot with it
	# The sold joker may have been the only way to move (Spark Touch, #149).
	if not round_over:
		board.recheck_deadlock()


func _on_board_shuffled() -> void:
	var notice: String = "No swaps available — board shuffled!"
	hint_label.text = notice
	await get_tree().create_timer(2.5).timeout
	if hint_label.text == notice:   # a newer message (a hatched seed, #391) stays
		hint_label.text = "Click a tile, then click an adjacent tile to swap. Match 3+ to score."


func _refresh_score_burst_button() -> void:
	var count: int = RunData.count_consumable("score_burst")
	if count > 0 and not round_over:
		score_burst_button.visible = true
		score_burst_button.disabled = false
		score_burst_button.text = "Use Score Burst (×%d)" % count
	else:
		score_burst_button.visible = false


func _refresh_free_lookahead_button() -> void:
	if round_over:
		free_lookahead_button.visible = false
		return
	var banked: int = board.get_free_moves_armed()
	var queued: bool = board.is_free_swap_queued()
	if banked <= 0 and not queued:
		free_lookahead_button.visible = false
		return
	free_lookahead_button.visible = true
	if queued:
		free_lookahead_button.text = "Swap Armed!"
		free_lookahead_button.disabled = true
	else:
		free_lookahead_button.text = "Use Banked Swap (%d)" % banked
		free_lookahead_button.disabled = false


func _on_free_lookahead_button_pressed() -> void:
	if round_over:
		return
	board.arm_free_swap()
	_refresh_left_items_label()


# Generic refresh for any "arm then click" consumable button.
# is_armed_check: a Callable returning bool (e.g. board.is_cherry_pick_armed).
func _refresh_armed_consumable_button(
	button: Button,
	item_id: String,
	display_name: String,
	is_armed_check: Callable,
) -> void:
	var count: int = RunData.count_consumable(item_id)
	if count > 0 and not round_over:
		button.visible = true
		if is_armed_check.call():
			button.text = display_name + " Armed!"
			button.disabled = true
		else:
			button.text = "%s (%d)" % [display_name, count]
			button.disabled = false
	else:
		button.visible = false


func _refresh_cherry_pick_button() -> void:
	_refresh_armed_consumable_button(
		cherry_pick_button, "cherry_pick", "Cherry Pick", board.is_cherry_pick_armed)


func _refresh_super_cherry_pick_button() -> void:
	_refresh_armed_consumable_button(
		super_cherry_pick_button, "super_cherry_pick", "Super Cherry Pick", board.is_super_cherry_pick_armed)


func _refresh_barrel_roll_button() -> void:
	_refresh_armed_consumable_button(
		barrel_roll_button, "barrel_roll", "Barrel Roll", board.is_barrel_roll_armed)


# Wildcard Candy displays a placement countdown while armed (e.g. "Place 2
# more") instead of the generic "Armed!" since the player needs to track
# how many clicks remain in the multi-placement sequence.
func _refresh_wildcard_candy_button() -> void:
	var count: int = RunData.count_consumable("wildcard_candy")
	if board.is_wildcard_candy_armed():
		wildcard_candy_button.visible = true
		var left: int = board.wildcard_charges_remaining()
		var noun: String = "candy" if left == 1 else "candies"
		wildcard_candy_button.text = "Place %d %s" % [left, noun]
		wildcard_candy_button.disabled = false
		return
	if count > 0 and not round_over:
		wildcard_candy_button.visible = true
		wildcard_candy_button.text = "Wildcard Candy (%d)" % count
		wildcard_candy_button.disabled = false
	else:
		wildcard_candy_button.visible = false


func _on_cherry_pick_button_pressed() -> void:
	if round_over:
		return
	board.arm_cherry_pick()
	_refresh_cherry_pick_button()


func _on_super_cherry_pick_button_pressed() -> void:
	if round_over:
		return
	board.arm_super_cherry_pick()
	_refresh_super_cherry_pick_button()
	_refresh_cherry_pick_button()


func _on_barrel_roll_button_pressed() -> void:
	if round_over:
		return
	board.arm_barrel_roll()
	_refresh_barrel_roll_button()


# Chromatic Bomb: opens a color-picker overlay. The board is set busy via
# board.use_chromatic_bomb() once the player picks; cancelling closes the
# picker without consuming the item.
func _on_chromatic_bomb_pressed() -> void:
	if round_over:
		return
	if RunData.count_consumable("chromatic_bomb") <= 0:
		return
	if board.busy:
		return
	ShapeColorPicker.show_modal(self,
		func(color: int) -> void:
			board.use_chromatic_bomb(color))


# Wildcard Candy: arms the next 3 board clicks to convert tiles to wildcards.
# Toggle off (refund) only while no placements have been made; once the player
# clicks the first tile, the item is consumed by Board (see Board.arm_wildcard
# _candy / _handle_wildcard_candy_click for the consume-on-first-placement
# rule). Per-placement HUD refresh comes through `wildcard_candy_placement`.
func _on_wildcard_candy_button_pressed() -> void:
	if round_over:
		return
	if board.busy:
		return
	if not board.is_wildcard_candy_armed():
		if RunData.count_consumable("wildcard_candy") <= 0:
			return
		board.arm_wildcard_candy()
	else:
		# Toggle attempt — Board honors only if no placements have been made.
		board.arm_wildcard_candy()
	_refresh_wildcard_candy_button()


# Each successful wildcard placement fires this with the charges left. The
# button label shows the countdown so the player knows how many tiles remain.
func _on_wildcard_candy_placement(_charges_left: int) -> void:
	_refresh_wildcard_candy_button()
	_save_mid_round()


# Re-shuffle: randomizes every non-special tile's color. Consumed immediately
# on press (no targeting step).
func _on_reshuffle_pressed() -> void:
	if round_over:
		return
	if RunData.count_consumable("reshuffle") <= 0:
		return
	if board.busy:
		return
	board.use_reshuffle()


# Joker Polish: opens a modal listing every owned non-excluded joker. Picking
# one sets RunData.polished_joker_id for the rest of the round. Cancelling
# (click-outside) does NOT consume the item. If no jokers are polishable
# (all excluded or none owned), shows a hint and skips.
func _on_joker_polish_pressed() -> void:
	if round_over:
		return
	if RunData.count_consumable("joker_polish") <= 0:
		return
	if board.busy:
		return
	if RunData.polished_joker_id != "":
		hint_label.text = "A joker is already polished this round"
		return
	JokerPicker.show_modal(self,
		func(joker_id: String) -> void:
			if RunData.consume("joker_polish"):
				RunData.polished_joker_id = joker_id
				var jname: String = Jokers.by_id(joker_id).get("name", joker_id)
				hint_label.text = "%s polished — effect doubled this round" % jname
				_refresh_joker_polish_button()
				_refresh_left_items_label()
				_save_mid_round(),
		func() -> void:
			hint_label.text = "No polishable jokers owned" if RunData.joker_slots.is_empty() else "")


func _refresh_chromatic_bomb_button() -> void:
	var count: int = RunData.count_consumable("chromatic_bomb")
	if count > 0 and not round_over:
		chromatic_bomb_button.visible = true
		chromatic_bomb_button.disabled = false
		chromatic_bomb_button.text = "Chromatic Bomb (%d)" % count
	else:
		chromatic_bomb_button.visible = false


func _refresh_reshuffle_button() -> void:
	var count: int = RunData.count_consumable("reshuffle")
	if count > 0 and not round_over:
		reshuffle_button.visible = true
		reshuffle_button.disabled = false
		reshuffle_button.text = "Re-shuffle (%d)" % count
	else:
		reshuffle_button.visible = false


func _refresh_joker_polish_button() -> void:
	var count: int = RunData.count_consumable("joker_polish")
	if count > 0 and not round_over:
		joker_polish_button.visible = true
		# Disable the button once a joker is polished this round, since only
		# one polish is active at a time.
		joker_polish_button.disabled = RunData.polished_joker_id != ""
		if RunData.polished_joker_id != "":
			joker_polish_button.text = "Polish: active (×%d left)" % count
		else:
			joker_polish_button.text = "Joker Polish (%d)" % count
	else:
		joker_polish_button.visible = false


# --- Austin content-pack consumable buttons -----------------------------------
# All follow the same shape: refresh tracks (count > 0 OR armed flag); handler
# consumes inventory + arms/applies effect; Board hook (where needed) revokes
# the armed state on a click or matchless-swap event.

func _refresh_mystery_box_button() -> void:
	var n: int = RunData.count_consumable("mystery_box")
	if n > 0 and not round_over:
		mystery_box_button.visible = true
		mystery_box_button.text = "Mystery Box (%d)" % n
		mystery_box_button.disabled = false
	else:
		mystery_box_button.visible = false


func _on_mystery_box_button_pressed() -> void:
	if round_over or board.busy:   # it saves: never a half-resolved board
		return
	if RunData.count_consumable("mystery_box") <= 0:
		return
	# Roll a random reward from the uncommon pool by default; 5% chance to roll
	# from the rare pool instead. Vouchers and shape-tilt items are excluded
	# (vouchers aren't items; tilt/shape multipliers feel underwhelming as a
	# surprise reward).
	var rarity: String = "rare" if randf() < 0.05 else "uncommon"
	var pool: Array = []
	for it in Items.catalog():
		if it.get("rarity", "") != rarity:
			continue
		var eff: String = it.get("effect", "")
		if eff == "spawn_tilt" or eff == "shape_multiplier":
			continue
		# Mystery Box can't yield another Mystery Box — would deadlock the joke.
		if it.get("id", "") == "mystery_box":
			continue
		pool.append(it)
	if pool.is_empty():
		hint_label.text = "Mystery Box: nothing to unwrap"
		return
	var reward: Dictionary = pool[randi() % pool.size()]
	RunData.consume("mystery_box")
	RunData.apply_purchase(reward)
	hint_label.text = "Mystery Box → %s!" % reward.get("name", "?")
	_on_consumable_used()


func _refresh_detonator_button() -> void:
	if board.is_detonator_armed():
		detonator_button.visible = true
		detonator_button.text = "Detonator: click target"
		detonator_button.disabled = false
		return
	var n: int = RunData.count_consumable("detonator")
	if n > 0 and not round_over:
		detonator_button.visible = true
		detonator_button.text = "Detonator (%d)" % n
		detonator_button.disabled = false
	else:
		detonator_button.visible = false


func _on_detonator_button_pressed() -> void:
	if round_over:
		return
	board.arm_detonator()
	_refresh_detonator_button()


func _refresh_color_convert_button() -> void:
	if board.is_color_convert_armed():
		color_convert_button.visible = true
		color_convert_button.text = "Color Convert: click a tile"
		color_convert_button.disabled = false
		return
	var n: int = RunData.count_consumable("color_convert")
	if n > 0 and not round_over:
		color_convert_button.visible = true
		color_convert_button.text = "Color Convert (%d)" % n
		color_convert_button.disabled = false
	else:
		color_convert_button.visible = false


func _on_color_convert_button_pressed() -> void:
	if round_over:
		return
	if RunData.count_consumable("color_convert") <= 0:
		return
	if board.busy:
		return
	# Pick the TO color first, then click the tile to convert.
	ShapeColorPicker.show_modal(self,
		func(to_color: int) -> void:
			board.arm_color_convert(to_color)
			_refresh_color_convert_button(),
		Callable(), "Convert TO color")


func _refresh_skip_token_button() -> void:
	if round_over or _holding() \
			or not RunData.purchased_vouchers.has(Vouchers.VOUCHER_SKIP_TOKEN) \
			or RunData.is_boss_round() \
			or RunData.skip_tokens_used_this_ante >= 1:
		skip_token_button.visible = false
		return
	skip_token_button.visible = true
	skip_token_button.text = "Skip Round (auto-clear)"


func _on_skip_token_pressed() -> void:
	if round_over or _holding():   # skipping would waste the token and the gold
		return
	if not RunData.purchased_vouchers.has(Vouchers.VOUCHER_SKIP_TOKEN):
		return
	if RunData.is_boss_round():
		return
	if RunData.skip_tokens_used_this_ante >= 1:
		return
	RunData.skip_tokens_used_this_ante += 1
	# Locked design (2026-05-13): auto-clear at minimum target with 0 leftover
	# swap gold. Zero swaps before calling _end_round(true) so
	# leftover_swap_gold pays nothing; nudge score up to the target
	# so the result label reads cleanly.
	RunData.moves_remaining = 0
	if board.score < target_score:
		board.add_score(target_score - board.score)
	_end_round(true)


# All consumable-used signals share identical post-use logic: refresh every
# consumable button, refresh the items label, then save or end the round.
func _on_consumable_used() -> void:
	_refresh_cherry_pick_button()
	_refresh_super_cherry_pick_button()
	_refresh_barrel_roll_button()
	_refresh_chromatic_bomb_button()
	_refresh_reshuffle_button()
	_refresh_wildcard_candy_button()
	_refresh_mystery_box_button()
	_refresh_detonator_button()
	_refresh_color_convert_button()
	_refresh_joker_polish_button()
	_refresh_skip_token_button()
	_refresh_tommy_consumable_buttons()
	_refresh_left_items_label()
	if round_over:
		return
	if pending_win and (RunData.moves_remaining <= 0 or not _holding()):
		_end_round(true)
	else:
		_refresh_end_round_button()
		_save_mid_round()


func _on_cherry_pick_used() -> void:
	_on_consumable_used()


func _on_super_cherry_pick_used() -> void:
	_on_consumable_used()


func _on_barrel_roll_used() -> void:
	_on_consumable_used()


# --- Tommy's items pack — May 14 2026 -----------------------------------------

# Single call refreshes all Tommy consumable buttons. Called from _refresh_ui,
# _end_round, and _on_consumable_used.
func _refresh_tommy_consumable_buttons() -> void:
	_refresh_sugar_rush_button()
	_refresh_sticky_candy_button()
	_refresh_swap_anywhere_button()
	_refresh_sugar_crusher_button()
	_refresh_joker_wax_button()
	_refresh_gravity_wedge_button()
	_refresh_seed_packet_buttons()


func _refresh_seed_packet_buttons() -> void:
	for r in seed_packet_buttons:
		_refresh_armed_consumable_button(
			seed_packet_buttons[r], "seed_packet_" + r, "Seed Packet (%s)" % r, board.is_seed_packet_armed.bind(r))


func _on_seed_packet_pressed(rarity: String) -> void:
	if round_over:
		return
	board.arm_seed_packet(rarity)
	hint_label.text = "Seed Packet armed: click an empty cell (no seed, no jelly) to plant a %s seed" % rarity
	_refresh_seed_packet_buttons()


func _refresh_sugar_rush_button() -> void:
	# Visible + enabled when there's an unused Sugar Rush in inventory and no
	# charges are currently active. Hidden when charges > 0 (LeftItemsLabel
	# already shows "Sugar Rush ×N" status) or when there's nothing to activate.
	# Pre-fix: this button was a disabled info-badge (charges count); post-#65
	# the button was hidden entirely, which removed the activation path. Now
	# it's a real USE button consistent with Cherry Pick / Barrel Roll / etc.
	var inv_count: int = RunData.count_consumable("sugar_rush")
	if inv_count > 0 and RunData.sugar_rush_charges == 0 and not round_over:
		sugar_rush_button.visible = true
		sugar_rush_button.disabled = false
		var label: String = "Use Sugar Rush"
		if inv_count > 1:
			label = "Use Sugar Rush (×%d)" % inv_count
		sugar_rush_button.text = label
	else:
		sugar_rush_button.visible = false


func _on_sugar_rush_pressed() -> void:
	if round_over or board.busy:   # it saves: never a half-resolved board
		return
	if RunData.count_consumable("sugar_rush") <= 0:
		return
	if RunData.sugar_rush_charges > 0:
		return  # already active; let the existing charges finish first
	RunData.consumables.erase("sugar_rush")
	RunData.sugar_rush_charges += 3
	_on_consumable_used()


func _refresh_sticky_candy_button() -> void:
	if RunData.sticky_candy_armed:
		sticky_candy_button.visible = true
		sticky_candy_button.text = "Sticky: ARMED"
		sticky_candy_button.disabled = true
		return
	var n: int = RunData.count_consumable("sticky_candy")
	if n > 0 and not round_over:
		sticky_candy_button.visible = true
		sticky_candy_button.text = "Sticky Candy (%d)" % n
		sticky_candy_button.disabled = false
	else:
		sticky_candy_button.visible = false


func _on_sticky_candy_pressed() -> void:
	if round_over or board.busy or RunData.sticky_candy_armed:   # it saves: never a half-resolved board
		return
	if RunData.count_consumable("sticky_candy") <= 0:
		return
	if board.arm_sticky_candy():
		hint_label.text = "Sticky Candy armed — next swap forgiven regardless of match"
		_refresh_tommy_consumable_buttons()
		_save_mid_round()


func _on_sticky_candy_used() -> void:
	_refresh_tommy_consumable_buttons()
	_refresh_left_items_label()
	if not round_over:
		_save_mid_round()


func _refresh_swap_anywhere_button() -> void:
	_refresh_armed_consumable_button(
		swap_anywhere_button, "swap_anywhere", "Swap Anywhere", board.is_swap_anywhere_armed)


func _on_swap_anywhere_pressed() -> void:
	if round_over:
		return
	board.arm_swap_anywhere()
	_refresh_swap_anywhere_button()


func _refresh_sugar_crusher_button() -> void:
	_refresh_armed_consumable_button(
		sugar_crusher_button, "sugar_crusher", "Sugar Crusher", board.is_sugar_crusher_armed)


func _on_sugar_crusher_pressed() -> void:
	if round_over:
		return
	board.arm_sugar_crusher()
	_refresh_sugar_crusher_button()


func _refresh_joker_wax_button() -> void:
	if board.is_joker_wax_armed():
		joker_wax_button.visible = true
		joker_wax_button.text = "Wax: armed"
		joker_wax_button.disabled = true
		return
	var n: int = RunData.count_consumable("joker_wax")
	if n > 0 and not round_over:
		joker_wax_button.visible = true
		joker_wax_button.text = "Joker Wax (%d)" % n
		joker_wax_button.disabled = false
	else:
		joker_wax_button.visible = false


func _on_joker_wax_pressed() -> void:
	if round_over:
		return
	if RunData.count_consumable("joker_wax") <= 0:
		return
	if board.busy:
		return
	if RunData.wax_joker_id != "":
		hint_label.text = "Joker Wax already armed for this match"
		return
	# Build a list of owned on_match jokers to pick from.
	var on_match_jokers: Array = []
	for jid in RunData.active_jokers():
		if Jokers.by_id(jid).get("category", "") == "on_match" and not on_match_jokers.has(jid):
			on_match_jokers.append(jid)
	if on_match_jokers.is_empty():
		hint_label.text = "No on-match jokers owned to wax"
		return
	# Reuse JokerPicker's show_modal flow but feed on_match jokers only.
	# JokerPicker filters by can_polish; we need a different filter, so build
	# our own inline modal using the same CanvasLayer approach.
	_show_joker_wax_picker(on_match_jokers)


func _show_joker_wax_picker(jokers: Array) -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)
	var catcher := Control.new()
	catcher.set_anchors_preset(Control.PRESET_FULL_RECT)
	catcher.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(catcher)
	var panel_w: float = 520.0
	var row_h: float = 48.0
	var header_h: float = 36.0
	var panel_h: float = header_h + 12.0 + (row_h + 6.0) * jokers.size()
	var panel := Panel.new()
	panel.theme_type_variation = "SheetPanel"
	panel.size = Vector2(panel_w, panel_h)
	panel.position = Vector2((1280 - panel_w) * 0.5, (800 - panel_h) * 0.5)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(panel)
	var title := Label.new()
	title.theme_type_variation = "HudValue"
	title.text = "Wax a joker (doubles next match)"
	title.add_theme_font_size_override("font_size", 16)
	title.position = Vector2(12, 8)
	panel.add_child(title)
	for i in range(jokers.size()):
		var jid: String = jokers[i]
		var btn := Button.new()
		btn.theme_type_variation = "HudButton"
		btn.size = Vector2(panel_w - 24, row_h)
		btn.position = Vector2(12, header_h + i * (row_h + 6.0))
		btn.text = Jokers.by_id(jid).get("name", jid)
		btn.add_theme_font_size_override("font_size", 15)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var picked_id: String = jid
		btn.pressed.connect(func() -> void:
			layer.queue_free()
			if board.arm_joker_wax(picked_id):
				var jname: String = Jokers.by_id(picked_id).get("name", picked_id)
				hint_label.text = "%s waxed — effect doubles for the next match" % jname
				_refresh_tommy_consumable_buttons()
				_refresh_left_items_label()
				_save_mid_round())
		panel.add_child(btn)
	catcher.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			layer.queue_free())


func _refresh_gravity_wedge_button() -> void:
	if RunData.gravity_wedge_armed:
		gravity_wedge_button.visible = true
		gravity_wedge_button.text = "Gravity Wedge: ARMED"
		gravity_wedge_button.disabled = true
		return
	var n: int = RunData.count_consumable("gravity_wedge")
	if n > 0 and not round_over:
		gravity_wedge_button.visible = true
		gravity_wedge_button.text = "Gravity Wedge (%d)" % n
		gravity_wedge_button.disabled = false
	else:
		gravity_wedge_button.visible = false


func _on_gravity_wedge_pressed() -> void:
	if round_over or board.busy:   # it saves: never a half-resolved board
		return
	if RunData.count_consumable("gravity_wedge") <= 0:
		return
	if board.arm_gravity_wedge():
		hint_label.text = "Gravity Wedge armed — next cascade gravity flipped"
		_on_consumable_used()


# Reckless button — visible only if the passive joker is owned and the round
func _player_has_joker_id(id: String) -> bool:
	return RunData.joker_slots.has(id)


# --- Win condition consumption ----------------------------------------------

# Called at fresh round entry. A boss round rolls its own condition here (and
# _apply_boss_modifiers() may override it). Any other round applies and clears
# RunData.pending_win_condition (RoundIntro or DebugMenu); only the challenge
# round has a RoundIntro (#342), so empty means Score.
func _consume_pending_win_condition() -> void:
	# Debug-picked condition is sticky across Restart Round (#173).
	var forced: String = RunData.debug_win_override()
	if forced != "":
		RunData.pending_win_condition = ""
		RunData.pending_win_condition_color = -1
		RunData.clear_challenge()
		RunData.apply_win_condition(forced)
		return
	if RunData.is_boss_round():
		RunData.clear_challenge()  # boss rounds have no optional challenge (#317)
		# Boss rounds skip RoundIntro — roll a random condition. _apply_boss_modifiers
		# overrides for Minefield / Jelly / Spreading CC. Without this, last round's
		# win_condition_type + progress carries into the boss round (instant win).
		# Win conditions pack — May 14 2026: include the new alts, but exclude
		# Rainbow when a Blackout-type boss is active (same rule as roll_alt_offer).
		# Post-PR: Cascade Score added as the friendlier always-available alt;
		# Wave Score gated to ante 4+ to keep boss rounds achievable early.
		# Pool = Score + the shared eligible alt pool (RunData.eligible_alt_pool
		# applies the Rainbow / Wave Score / Super Activation gates from the
		# WIN_CONDITIONS table; it reads ante_boss_id, see note below).
		var pool: Array = [RunData.WIN_SCORE] + RunData.eligible_alt_pool()
		# Read from `ante_boss_id` (set in _roll_boss at run start / ante crossing)
		# NOT `current_boss_id`. Main._ready calls _consume_pending_win_condition
		# BEFORE it copies ante_boss_id → current_boss_id, so the latter is "" here
		# on fresh round entry. Tommy May-17 feedback caught this: the older
		# Rainbow-erase guard was also reading the empty field, letting Rainbow
		# slip through on Blackout boss rounds even though we thought it was gated.
		# Blackout's match-blocking is too punishing in combination with most
		# objectives (cotton candy can't be cleared, collect-color may roll the
		# blackout color, etc.). Pre-EA: force Score on Blackout boss rounds.
		# Multi-Debuff bundles blackout-color + reduced swaps + gold drain on
		# endless antes, so the same gate applies.
		# Tight Deadline cuts the swap budget, so a non-Score objective on top
		# of it is too punishing too — force Score there as well.
		if RunData.ante_boss_id == Bosses.BOSS_BLACKOUT or RunData.ante_boss_id == Bosses.BOSS_MULTI_DEBUFF \
				or RunData.ante_boss_id == Bosses.BOSS_TIGHT_DEADLINE:
			RunData.apply_win_condition(RunData.WIN_SCORE)
			return
		RunData.apply_win_condition(pool[randi() % pool.size()])
		return
	var pending: String = RunData.pending_win_condition
	var color: int = RunData.pending_win_condition_color
	RunData.pending_win_condition = ""
	RunData.pending_win_condition_color = -1
	# Empty pending = a round without a RoundIntro, or a direct scene jump.
	RunData.apply_win_condition(pending if pending != "" else RunData.WIN_SCORE, color)
	# After apply_win_condition (it wipes win_state): start the optional challenge (#317).
	RunData.consume_pending_challenge()


# --- Boss modifiers ---------------------------------------------------------

func _apply_boss_modifiers() -> void:
	match RunData.current_boss_id:
		Bosses.BOSS_TIGHT_DEADLINE:
			# Per-ante scaling: max(8, 13 - ante). 12 at ante 1, 11 at ante 2, ...
			# floored at 8 from ante 5 onward so late-game endless stays playable.
			RunData.moves_remaining = max(8, 13 - RunData.get_ante())
		Bosses.BOSS_BLACKOUT:
			RunData.blackout_color = randi() % 6
		Bosses.BOSS_BOMB_TILES:
			var ante: int = RunData.get_ante()
			RunData.win_condition_type = RunData.WIN_DEFUSE_BOMBS
			# Pre-EA tuning (May 17 feedback): lowered base 3 → 2. Tommy ran out
			# of swaps at 1/3 on ante 1; the boss is too punishing with the per-
			# ante slope of 2 starting from 3. Now ante 1 = 2 / ante 2 = 4 / 3+ = 6.
			RunData.set_win_target(RunData.WIN_DEFUSE_BOMBS,
				RunData.boss_objective(RunData.current_boss_id)["target"])
			RunData.set_win_progress(RunData.WIN_DEFUSE_BOMBS, 0)
			# Initial bombs scale with ante: max(1, ante). 1 at ante 1, 2 at ante 2,
			# 3 at ante 3, then capped at 3 from ante 3 onward so the board doesn't
			# choke at start. Was a flat 3 — overwhelming at ante 1.
			var initial_bombs: int = clamp(ante, 1, 3)
			for _i in range(initial_bombs):
				board.spawn_bomb()
		Bosses.BOSS_SPREADING_CC, Bosses.BOSS_SPREADING_CC_ENDLESS:
			# Force the cotton candy win condition. spawn_cotton_candy_tiles()
			# runs later in _ready and reads win_condition_type, so the initial
			# board layout still gets the proper cotton-candy seeding.
			# Both base + endless variants share this setup; the difference is
			# whether cascade waves count toward spread (handled in Board).
			RunData.apply_win_condition(RunData.WIN_COTTON_CANDY)
		Bosses.BOSS_GRAVITY_SHIFT:
			# Direction is rolled fresh per cascade in Board — no setup needed.
			pass
		Bosses.BOSS_MULTI_DEBUFF:
			# Compounded modifiers: reduced swaps + blacked out color + per-swap
			# gold drain (the gold drain piece fires from _on_move_made). Endless-
			# only, so ante is always 9+ — the Tight Deadline formula floors at 8.
			RunData.moves_remaining = max(8, 13 - RunData.get_ante())
			RunData.blackout_color = randi() % 6
		Bosses.BOSS_JELLY:
			# Force the jelly win condition with multi-layer cells. spawn_jelly_tiles
			# runs later in _ready and adapts its layer count based on this boss id.
			# The target counts layers (RunData.boss_objective).
			# Layers ramp by ante (2 at ante 1, 3 at ante 2+) so the boss isn't
			# crushing in the first run.
			var ante: int = RunData.get_ante()
			RunData.apply_win_condition(RunData.WIN_JELLY)
			RunData.set_win_target(RunData.WIN_JELLY,
				RunData.boss_objective(RunData.current_boss_id)["target"])
		Bosses.BOSS_WAVE:
			# Board reads current_boss_id during cascade and suppresses in-cascade
			# refills, then refills once per cleared threshold. Set the starting
			# threshold based on ante: 4/5/6 at antes 1/2/3+ (was a flat 6).
			board.set_wave_threshold_for_ante(RunData.get_ante())


const BOSS_BANNER_SECONDS: float = 5.0
var _boss_banner_token: int = 0


func _show_boss_banner() -> void:
	var boss: Dictionary = Bosses.by_id(RunData.current_boss_id)
	if boss.is_empty():
		return
	var color_note: String = ""
	# Blackout color note shows for any boss that activates a blackout color
	# (currently Blackout itself + Multi-Debuff). Driven off blackout_color
	# rather than the boss id so future blackout-flavored bosses pick it up.
	if RunData.blackout_color >= 0:
		var icon: String = GameUI.shape_icon_bbcode(RunData.blackout_color, 18)
		color_note = "\n%s cannot be matched this round." % icon
	boss_banner_label.text = AeroTheme.tint("[center][color=accent_red][!] BOSS[/color]  [b]%s[/b]\n%s%s[/center]" % [
		boss.get("name", ""), boss.get("description", ""), color_note,
	])
	boss_banner.show()
	# As tall as its text: the longer boss descriptions used to be cut off.
	var text_h: float = maxf(boss_banner_label.get_content_height(), 60.0)
	boss_banner_label.size.y = text_h
	boss_banner.size.y = text_h + 28.0
	# Auto-dismiss (#322): besides the first swap, it now hides on a timer; it used to hang over
	# the board. The token stops an old timer hiding a newer banner.
	_boss_banner_token += 1
	var token: int = _boss_banner_token
	get_tree().create_timer(BOSS_BANNER_SECONDS).timeout.connect(func() -> void:
		if token == _boss_banner_token:
			boss_banner.hide())


# --- Super candy tooltip ----------------------------------------------------

func _on_super_candy_hovered(tile: Tile, tile_global_position: Vector2) -> void:
	if round_over:
		return
	# Compose the tooltip content from the tile's attached effects.
	var shape_tag: String = _super_candy_shape_tag(tile.shape_type)
	sc_tooltip_name.text = "Super Candy — %s" % shape_tag
	var lines: Array = []
	for id in tile.effects:
		var j: Dictionary = Jokers.by_id(id)
		var name: String = str(j.get("name", id))
		var desc: String = str(j.get("description", ""))
		lines.append(AeroTheme.tint("[color=gold_text]%s[/color] — %s" % [name, desc]))
	if lines.is_empty():
		sc_tooltip_desc.text = "[i]No effects assigned.[/i]"
	else:
		sc_tooltip_desc.text = "\n\n".join(lines)
	_resize_super_candy_tooltip()
	_position_super_candy_tooltip(tile_global_position)
	sc_tooltip.show()


# Re-layout the super candy tooltip to fit whatever effect lines it contains.
# With multiple jokers stacked on one shape, the description can be many lines
# long — scaling the panel to the content is better than a scrollbar.
func _resize_super_candy_tooltip() -> void:
	const PAD: float = 10.0
	const GAP: float = 6.0
	const DESC_WIDTH: float = 280.0
	const NAME_H: float = 22.0
	const DESC_MIN_H: float = 24.0
	var panel_w: float = DESC_WIDTH + PAD * 2.0
	sc_tooltip_desc.size.x = DESC_WIDTH
	var desc_h: float = max(sc_tooltip_desc.get_content_height(), DESC_MIN_H)
	var name_y: float = PAD
	var desc_y: float = name_y + NAME_H + GAP
	var panel_h: float = desc_y + desc_h + PAD
	sc_tooltip.size = Vector2(panel_w, panel_h)
	sc_tooltip_name.position = Vector2(PAD, name_y)
	sc_tooltip_name.size = Vector2(DESC_WIDTH, NAME_H)
	sc_tooltip_desc.position = Vector2(PAD, desc_y)
	sc_tooltip_desc.size = Vector2(DESC_WIDTH, desc_h)


func _on_super_candy_unhovered() -> void:
	sc_tooltip.hide()


func _super_candy_shape_tag(shape_type: String) -> String:
	match shape_type:
		"4":            return "4-in-a-row"
		"5+":           return "5-in-a-row"
		"intersection": return "Intersection"
		"square":       return "Square (2×2)"
	return shape_type


# Position the super candy tooltip adjacent to the hovered tile, clamped
# to the viewport so it never clips off-edge (per design spec).
func _position_super_candy_tooltip(tile_global_position: Vector2) -> void:
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var tooltip_size: Vector2 = sc_tooltip.size
	# Default: tooltip to the right of the tile.
	var pos: Vector2 = tile_global_position + Vector2(44.0, -tooltip_size.y * 0.5)
	# If that clips the right edge, flip to the left side of the tile.
	if pos.x + tooltip_size.x > viewport_size.x - 8.0:
		pos.x = tile_global_position.x - 44.0 - tooltip_size.x
	pos.x = clamp(pos.x, 8.0, viewport_size.x - tooltip_size.x - 8.0)
	pos.y = clamp(pos.y, 8.0, viewport_size.y - tooltip_size.y - 8.0)
	sc_tooltip.position = pos


# --- Gravity Shift HUD arrow -----------------------------------------------
# Built programmatically and slotted just above the board so the player can
# read which way their next swap's cascade will fall before they commit. Only
# visible during a BOSS_GRAVITY_SHIFT round; hidden on every other round
# (including the boss banner intro phase, since it's still useful there).
func _build_gravity_arrow_label() -> void:
	_gravity_arrow_label = Label.new()
	_gravity_arrow_label.name = "GravityArrowLabel"
	_gravity_arrow_label.anchor_left = 0.0
	_gravity_arrow_label.anchor_top = 0.0
	_gravity_arrow_label.anchor_right = 0.0
	_gravity_arrow_label.anchor_bottom = 0.0
	_gravity_arrow_label.offset_left = 352.0
	_gravity_arrow_label.offset_top = 70.0
	_gravity_arrow_label.offset_right = 928.0
	_gravity_arrow_label.offset_bottom = 96.0
	_gravity_arrow_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_gravity_arrow_label.theme_type_variation = "HudValue"
	_gravity_arrow_label.add_theme_font_size_override("font_size", 18)
	_gravity_arrow_label.text = ""
	_gravity_arrow_label.visible = false
	_gravity_arrow_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	$UI.add_child(_gravity_arrow_label)


func _on_gravity_direction_changed(direction: String) -> void:
	if _gravity_arrow_label == null:
		return
	if RunData.current_boss_id != Bosses.BOSS_GRAVITY_SHIFT:
		_gravity_arrow_label.visible = false
		return
	# ASCII-only glyphs so the label renders in the itch.io web build (Unicode
	# arrows tofu in the bundled font — see CLAUDE.md). Direction word leads
	# for clarity; the bracketed arrow gives a glanceable visual.
	var arrow: String = "[v]"
	match direction:
		"down":  arrow = "[v]"
		"up":    arrow = "[^]"
		"left":  arrow = "[<]"
		"right": arrow = "[>]"
	_gravity_arrow_label.text = "Next gravity: %s  %s" % [direction.to_upper(), arrow]
	_gravity_arrow_label.visible = true


func _exit_tree() -> void:
	Music.end_round()  # dynamic music (#170)

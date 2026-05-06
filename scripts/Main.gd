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

const GOLD_PER_LEFTOVER_MOVE: int = 10

var target_score: int = 0
var starting_moves: int = 0
# Setter mirrors the value to RunData so Board (and BoardScorer) can read it
# during cascade scoring — needed for Last Stand and any future move-aware joker.
var moves_remaining: int = 0:
	set(value):
		moves_remaining = value
		RunData.current_moves_remaining = value
var round_over: bool = false
var _moves_since_bomb_spawn: int = 0
var won_this_round: bool = false
var pending_win: bool = false
var _is_run_win: bool = false  # true when ante 8 boss is cleared
var _keep_going_button: Button = null

# Which joker slot's tooltip is currently showing (or -1 for none). Also
# doubles as a "hide cooldown guard" — _process keeps the tooltip up while
# the mouse is over the slot OR over the tooltip itself, and only hides when
# both rects have been vacated. See _update_joker_tooltip().
var _joker_tooltip_index: int = -1

@onready var board: Board = $Board
@onready var round_label: Label = $UI/RoundLabel
@onready var score_label: Label = $UI/ScoreLabel
@onready var moves_label: Label = $UI/MovesLabel
@onready var gold_label: Label = $UI/GoldLabel
@onready var items_label: RichTextLabel = $UI/ItemsLabel
@onready var jokers_header: Label = $UI/JokersHeader
@onready var joker_slots_root: Control = $UI/JokerSlots
@onready var hint_label: Label = $UI/HintLabel
@onready var chips_formula_label: Label = $UI/ChipsFormulaLabel
@onready var left_items_label: RichTextLabel = $UI/LeftItemsLabel
@onready var color_progress_label: RichTextLabel = $UI/ColorProgressLabel
@onready var cotton_candy_progress_label: RichTextLabel = $UI/CottonCandyProgressLabel
@onready var jelly_progress_label: RichTextLabel = $UI/JellyProgressLabel
@onready var bomb_progress_label: RichTextLabel = $UI/BombProgressLabel
@onready var score_burst_button: Button = $UI/ScoreBurstButton
@onready var free_lookahead_button: Button = $UI/FreeLookaheadButton
@onready var cherry_pick_button: Button = $UI/CherryPickButton
@onready var super_cherry_pick_button: Button = $UI/SuperCherryPickButton
@onready var barrel_roll_button: Button = $UI/BarrelRollButton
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
	# Pull round parameters from persistent run state.
	target_score   = RunData.get_target_score()
	starting_moves = RunData.get_starting_moves()

	# Consume any saved mid-round state BEFORE connecting signals or refreshing
	# the UI so that everything sees the restored values from the start.
	var saved_round: Dictionary = RunData.get_saved_round_state()
	RunData.clear_saved_round_state()

	if saved_round.is_empty():
		# Fresh round entry — roll the win condition first. The save_game()
		# call is deferred until AFTER every fresh-entry side-effect (boss
		# bombs, banked swaps, cotton candy, jelly tiles) has run; see the
		# _save_mid_round() at the end of the fresh-entry branch below.
		# Saving here would persist `pending_banked_swaps > 0` and an empty
		# round_state, so a quit-before-first-move would re-apply every
		# side-effect on reload (double bombs, double bank).
		RunData.roll_win_condition()
		moves_remaining = starting_moves
		_apply_boss_modifiers()
		RunData.consume_pending_bonus_moves()
		board.add_banked_swaps(RunData.pending_banked_swaps)
		RunData.consume_pending_banked_swaps()
	else:
		# Returning mid-round — pending items were already consumed last session
		# (they are 0 in the mid-round save). Board deserialization restores the
		# correct _free_move_armed from the saved round snapshot.
		moves_remaining = int(saved_round.get("moves_remaining", starting_moves))
		RunData.consume_pending_bonus_moves()
		RunData.consume_pending_banked_swaps()

	board.score_changed.connect(_on_score_changed)
	board.move_made.connect(_on_move_made)
	board.move_refunded.connect(_on_move_refunded)
	board.board_shuffled.connect(_on_board_shuffled)
	board.super_candy_hovered.connect(_on_super_candy_hovered)
	board.super_candy_unhovered.connect(_on_super_candy_unhovered)
	board.tiles_scored.connect(_on_tiles_scored)
	board.cotton_candy_destroyed.connect(_on_cotton_candy_destroyed)
	board.jelly_layer_destroyed.connect(_on_jelly_layer_destroyed)
	board.bomb_detonated.connect(_on_bomb_detonated)
	board.bomb_defused.connect(_on_bomb_defused)
	board.cherry_pick_used.connect(_on_cherry_pick_used)
	board.super_cherry_pick_used.connect(_on_super_cherry_pick_used)
	board.barrel_roll_used.connect(_on_barrel_roll_used)
	primary_button.pressed.connect(_on_primary_pressed)
	score_burst_button.pressed.connect(_on_score_burst_pressed)
	free_lookahead_button.pressed.connect(_on_free_lookahead_button_pressed)
	cherry_pick_button.pressed.connect(_on_cherry_pick_button_pressed)
	super_cherry_pick_button.pressed.connect(_on_super_cherry_pick_button_pressed)
	barrel_roll_button.pressed.connect(_on_barrel_roll_button_pressed)
	joker_sell_button.pressed.connect(_on_joker_sell_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	debug_menu_button.pressed.connect(_on_debug_menu_pressed)
	debug_menu_button.visible = RunData.DEBUG_MENU_ENABLED
	result_overlay.hide()
	joker_tooltip.hide()
	sc_tooltip.hide()
	boss_banner.hide()
	boss_banner_close.pressed.connect(boss_banner.hide)

	if not saved_round.is_empty():
		# Restore the board grid and score; board already has a fresh grid from
		# its own _ready() — deserialize() replaces it immediately (tiles are
		# freed synchronously so there's no visual flash before the first frame).
		board.deserialize(saved_round)
		var saved_score: int = int(saved_round.get("score", 0))
		board.add_score(saved_score)
		_refresh_ui(saved_score)
	else:
		_refresh_ui(0)
		board.spawn_cotton_candy_tiles()
		board.spawn_jelly_tiles()
		if RunData.is_boss_round():
			_show_boss_banner()
		# Snapshot the freshly-set-up round so a quit before the first swap
		# reloads into the SAME round (same bombs, banks, cotton-candy/jelly
		# layout) instead of re-running every spawn from scratch.
		_save_mid_round()


func _process(_delta: float) -> void:
	_update_joker_tooltip()
	# In-round gold can change via Penny, Gold Vein, Gold Cube, Interest Spike,
	# Jackpot, Gilded (reads gold for chips but doesn't change it), and Shiny
	# Candy. Rather than wire a gold_changed signal through RunData, we just
	# poll cheaply each frame and refresh the label if it moved.
	var current_gold_text: String = "Gold: %d" % RunData.gold
	if gold_label.text != current_gold_text:
		gold_label.text = current_gold_text
	_refresh_free_lookahead_button()
	# Chips formula: always visible. Shows base chips/tile plus any flat bonuses
	# from jokers that are currently active (Streak, Lone Wolf, etc.).
	var bonus: int = 0
	if _player_has_joker_id("streak"):
		bonus += board.get_streak_bonus()
	if _player_has_joker_id("lone_wolf"):
		var others: int = RunData.joker_slots.size() - 1
		bonus += max(0, Board.LONE_WOLF_BASE - others * Board.LONE_WOLF_PENALTY)
	var formula: String = "%d chips/tile" % BoardScorer.BASE_SCORE_PER_TILE
	if bonus > 0:
		formula += "  +  %d chips" % bonus
	if chips_formula_label.text != formula:
		chips_formula_label.text = formula


func _on_score_changed(new_score: int) -> void:
	if RunData.win_condition_type == "score":
		score_label.text = "Score: %d / %d" % [new_score, target_score]
		if not round_over and not pending_win and new_score >= target_score:
			pending_win = true
	else:
		score_label.text = "Score: %d" % new_score


func _on_tiles_scored(type_counts: Dictionary) -> void:
	if round_over or RunData.win_condition_type != "collect_color":
		return
	var color: int = RunData.win_condition_color
	var gained: int = type_counts.get(color, 0)
	if gained <= 0:
		return
	RunData.win_condition_color_progress += gained
	_refresh_color_progress_label()
	if not pending_win and RunData.win_condition_color_progress >= RunData.win_condition_color_target:
		pending_win = true


func _on_cotton_candy_destroyed(count: int) -> void:
	if round_over or RunData.win_condition_type != "cotton_candy":
		return
	RunData.cotton_candy_destroyed += count
	_refresh_cotton_candy_label()
	if not pending_win and RunData.cotton_candy_destroyed >= RunData.cotton_candy_target:
		pending_win = true


func _on_jelly_layer_destroyed(count: int) -> void:
	if round_over or RunData.win_condition_type != "jelly":
		return
	RunData.jelly_destroyed += count
	_refresh_jelly_label()
	if not pending_win and RunData.jelly_destroyed >= RunData.jelly_target:
		pending_win = true


func _on_bomb_defused() -> void:
	if round_over or RunData.win_condition_type != "defuse_bombs":
		return
	RunData.bombs_defused += 1
	_refresh_bomb_label()
	if not pending_win and RunData.bombs_defused >= RunData.bombs_to_defuse:
		pending_win = true
	elif not board.has_active_bomb():
		_moves_since_bomb_spawn = 0
		board.spawn_bomb()


func _on_bomb_detonated(moves_lost: int) -> void:
	if round_over:
		return
	moves_remaining = max(0, moves_remaining - moves_lost)
	moves_label.text = "Swaps: %d" % moves_remaining
	hint_label.text = "💥 Detonation! -%d swaps" % moves_lost
	if moves_remaining <= 0 and not pending_win:
		_end_round(false)


func _on_move_made() -> void:
	if round_over:
		return
	boss_banner.hide()
	moves_remaining -= 1
	moves_label.text = "Swaps: %d" % moves_remaining
	if RunData.current_boss_id == "gold_drain" and RunData.gold > 0:
		var drain: int = min(5, RunData.gold)
		RunData.gold -= drain
		hint_label.text = "Gold Drain — -%dg" % drain
	if RunData.current_boss_id == "bomb_tiles":
		board.tick_bomb_timers()
		_moves_since_bomb_spawn += 1
		if _moves_since_bomb_spawn >= Board.BOMB_SPAWN_INTERVAL:
			_moves_since_bomb_spawn = 0
			board.spawn_bomb()
			board.spawn_bomb()
	if pending_win:
		_end_round(true)
	elif moves_remaining <= 0:
		_end_round(false)
	else:
		# Round still in progress — snapshot board state so the player can quit
		# and resume exactly here.
		_save_mid_round()


# Serialize the current board + HUD state into a mid-round save. Called after
# every resolved swap while the round is live. Overwrites the round-start
# checkpoint so Continue always restores the most recent board.
func _save_mid_round() -> void:
	var round_state: Dictionary = board.serialize()
	round_state["score"]           = board.score
	round_state["moves_remaining"] = moves_remaining
	RunData.save_game("main", round_state)


# Board emits this when a joker effect refunds moves (Move Refund super,
# Lucky Refund / High Roller / Trickle on-match jokers). Fires BEFORE
# move_made, so the swap's own move cost is still subtracted normally —
# a refund just offsets it.
func _on_move_refunded(count: int) -> void:
	if round_over or count == 0:
		return
	moves_remaining += count
	moves_label.text = "Swaps: %d" % moves_remaining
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
	board.add_score(100)
	_refresh_score_burst_button()
	_refresh_left_items_label()
	# Save immediately so the consumed burst and score change survive a quit
	# even if the player doesn't make another swap before closing.
	if not pending_win:
		_save_mid_round()


func _end_round(won: bool) -> void:
	round_over = true
	won_this_round = won
	board.disable()
	_refresh_score_burst_button()
	_refresh_free_lookahead_button()
	_refresh_cherry_pick_button()
	_refresh_super_cherry_pick_button()
	_hide_joker_tooltip()
	_on_super_candy_unhovered()
	boss_banner.hide()
	color_progress_label.hide()
	cotton_candy_progress_label.hide()
	jelly_progress_label.hide()
	bomb_progress_label.hide()
	score_label.show()
	if won:
		var gold_before: int = RunData.gold
		var earned: int = moves_remaining * GOLD_PER_LEFTOVER_MOVE
		RunData.add_gold(earned)
		var interest_cap: int = 100 if RunData.purchased_vouchers.has("raised_interest_cap") else 50
		var interest: int = min((gold_before / 50) * 10, interest_cap)
		RunData.add_gold(interest)
		gold_label.text = "Gold: %d" % RunData.gold
		# Carry unused banked swaps into the next round. The queued flag means
		# one was armed but not used — include it in the carry-over count.
		var leftover_banked: int = board.get_free_moves_armed()
		if board.is_free_swap_queued():
			leftover_banked += 1
		if leftover_banked > 0:
			RunData.pending_banked_swaps += leftover_banked
		RunData.save_game("shop")
		var result_text: String = "Round %d cleared!\n+%d gold (%d swaps left)" % [
			RunData.round_number, earned, moves_remaining,
		]
		if interest > 0:
			result_text += "\n+%d gold (interest on %dg)" % [interest, gold_before]
		result_text += "\nTotal: %d gold" % RunData.gold
		if RunData.win_condition_type == "collect_color":
			var sym: String = GameUI.shape_symbol(RunData.win_condition_color)
			result_text = "Round %d cleared!\nCollected %d %s\n" % [
				RunData.round_number, RunData.win_condition_color_progress, sym,
			] + result_text.substr(result_text.find("\n") + 1)
		elif RunData.win_condition_type == "cotton_candy":
			result_text = "Round %d cleared!\nDestroyed %d cotton candy\n" % [
				RunData.round_number, RunData.cotton_candy_destroyed,
			] + result_text.substr(result_text.find("\n") + 1)
		elif RunData.win_condition_type == "jelly":
			result_text = "Round %d cleared!\nCleared %d jelly cells\n" % [
				RunData.round_number, RunData.jelly_destroyed,
			] + result_text.substr(result_text.find("\n") + 1)
		elif RunData.win_condition_type == "defuse_bombs":
			result_text = "Round %d cleared!\nDefused %d bombs\n" % [
				RunData.round_number, RunData.bombs_defused,
			] + result_text.substr(result_text.find("\n") + 1)
		primary_button.text = "Enter Shop"
		result_label.text = result_text
		if RunData.get_ante() == 8 and RunData.is_boss_round():
			_is_run_win = true
			primary_button.text = "End Run"
			if _keep_going_button == null:
				_keep_going_button = Button.new()
				_keep_going_button.text = "Keep Going"
				_keep_going_button.add_theme_font_size_override("font_size", 20)
				_keep_going_button.add_theme_color_override("font_color", Color(0.65, 0.95, 0.65, 1))
				_keep_going_button.pressed.connect(_on_keep_going_pressed)
				result_overlay.add_child(_keep_going_button)
				_keep_going_button.size = Vector2(200, 48)
				_keep_going_button.position = Vector2(
					primary_button.position.x + primary_button.size.x + 16,
					primary_button.position.y,
				)
			result_label.text = "★ YOU WIN! ★\nAnte 8 cleared!\n\n" + result_text
	else:
		RunData.delete_save()
		if RunData.win_condition_type == "collect_color":
			var sym: String = GameUI.shape_symbol(RunData.win_condition_color)
			result_label.text = "Out of swaps!\nCollected %d / %d %s\nRound %d — Run ended." % [
				RunData.win_condition_color_progress,
				RunData.win_condition_color_target,
				sym,
				RunData.round_number,
			]
		elif RunData.win_condition_type == "cotton_candy":
			result_label.text = "Out of swaps!\nDestroyed %d / %d cotton candy\nRound %d — Run ended." % [
				RunData.cotton_candy_destroyed,
				RunData.cotton_candy_target,
				RunData.round_number,
			]
		elif RunData.win_condition_type == "jelly":
			result_label.text = "Out of swaps!\nCleared %d / %d jelly cells\nRound %d — Run ended." % [
				RunData.jelly_destroyed,
				RunData.jelly_target,
				RunData.round_number,
			]
		elif RunData.win_condition_type == "defuse_bombs":
			result_label.text = "Bombs detonated!\nDefused %d / %d bombs\nRound %d — Run ended." % [
				RunData.bombs_defused,
				RunData.bombs_to_defuse,
				RunData.round_number,
			]
		else:
			result_label.text = "Out of swaps!\nRound %d — %d / %d.\nRun ended." % [
				RunData.round_number, board.score, target_score,
			]
		primary_button.text = "Return to Menu"
	result_overlay.show()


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
	DebugMenu.caller = "main"
	if not round_over:
		var round_state: Dictionary = board.serialize()
		round_state["score"]           = board.score
		round_state["moves_remaining"] = moves_remaining
		RunData.set_saved_round_state(round_state)
		RunData.save_game("main", round_state)
	get_tree().change_scene_to_file("res://scenes/DebugMenu.tscn")


func _on_quit_pressed() -> void:
	# Save mid-round state (if the round is still live) then return to the
	# start menu. The start menu is a safer landing spot than quitting outright
	# since the player might want to start a new run immediately.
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
	if RunData.win_condition_type == "score":
		score_label.text = "Score: %d / %d" % [current_score, target_score]
	else:
		score_label.text = "Score: %d" % current_score
	moves_label.text = "Swaps: %d" % moves_remaining
	gold_label.text = "Gold: %d" % RunData.gold
	_refresh_color_progress_label()
	_refresh_cotton_candy_label()
	_refresh_jelly_label()
	_refresh_bomb_label()
	_refresh_items_label()
	_refresh_left_items_label()
	_refresh_joker_slots()
	_refresh_score_burst_button()
	_refresh_free_lookahead_button()
	_refresh_cherry_pick_button()
	_refresh_super_cherry_pick_button()
	_refresh_barrel_roll_button()


func _refresh_cotton_candy_label() -> void:
	if RunData.win_condition_type != "cotton_candy":
		cotton_candy_progress_label.hide()
		if RunData.win_condition_type == "score":
			score_label.show()
		return
	var progress: int = RunData.cotton_candy_destroyed
	var target: int = RunData.cotton_candy_target
	var done: bool = progress >= target
	var check: String = " ✓" if done else ""
	cotton_candy_progress_label.text = "[color=#ff99cc]Candy[/color]  %d / %d%s" % [progress, target, check]
	score_label.hide()
	cotton_candy_progress_label.show()


func _refresh_jelly_label() -> void:
	if RunData.win_condition_type != "jelly":
		jelly_progress_label.hide()
		if RunData.win_condition_type == "score":
			score_label.show()
		return
	var progress: int = RunData.jelly_destroyed
	var target: int = RunData.jelly_target
	var done: bool = progress >= target
	var check: String = " ✓" if done else ""
	jelly_progress_label.text = "[color=#88ccff]Jelly[/color]  %d / %d%s" % [progress, target, check]
	score_label.hide()
	jelly_progress_label.show()


func _refresh_bomb_label() -> void:
	if RunData.win_condition_type != "defuse_bombs":
		bomb_progress_label.hide()
		if RunData.win_condition_type == "score":
			score_label.show()
		return
	var progress: int = RunData.bombs_defused
	var target: int = RunData.bombs_to_defuse
	var done: bool = progress >= target
	var check: String = " ✓" if done else ""
	bomb_progress_label.text = "[color=#ff4444]💣[/color] Defused  %d / %d%s" % [progress, target, check]
	score_label.hide()
	bomb_progress_label.show()


func _refresh_color_progress_label() -> void:
	if RunData.win_condition_type != "collect_color":
		color_progress_label.hide()
		if RunData.win_condition_type == "score":
			score_label.show()
		return
	var color: int = RunData.win_condition_color
	var progress: int = RunData.win_condition_color_progress
	var target: int = RunData.win_condition_color_target
	var symbol: String = GameUI.shape_symbol(color)
	var hex: String = GameUI.shape_color_hex(color)
	var done: bool = progress >= target
	var check: String = " ✓" if done else ""
	color_progress_label.text = "[color=%s]%s[/color]  %d / %d%s" % [hex, symbol, progress, target, check]
	score_label.hide()
	color_progress_label.show()


func _refresh_items_label() -> void:
	var counts: Dictionary = {}
	for id in RunData.permanent_items:
		counts[id] = counts.get(id, 0) + 1

	var global_count: int = counts.get("global_boost", 0)

	# Shape multiplier entries: build one entry per tile type that has any boost
	# (specific or global). Global boost (Sweet Glaze) adds +0.05× to every type
	# so if owned, all 6 types appear even without a type-specific boost.
	var shape_entries: Array = []
	var other_lines: Array = []
	var shown_types: Dictionary = {}

	for id in counts.keys():
		var item: Dictionary = Items.by_id(id)
		var effect: String = item.get("effect", "")
		var c: int = counts[id]
		if effect == "shape_multiplier":
			var tile_type: int = item.get("tile_type", -1)
			shown_types[tile_type] = true
			var symbol: String = GameUI.shape_symbol(tile_type)
			var hex: String = GameUI.shape_color_hex(tile_type)
			var mult: float = 1.0 + float(c) * 0.25 + float(global_count) * 0.05
			shape_entries.append({
				"mult": mult,
				"text": "[font_size=26][color=%s]%s[/color][/font_size] ×%.2f" % [hex, symbol, mult],
			})
		elif effect == "global_shape_multiplier":
			pass  # folded into the per-type entries below; no separate row
		elif effect == "cascade_multiplier":
			var increment: float = float(c) * 0.25
			other_lines.append("[color=#aaddff]Cascade[/color] +%.2f×/chain" % increment)
		else:
			other_lines.append(item.get("name", id))

	# If Sweet Glaze is owned, show the remaining types not covered by a specific boost.
	if global_count > 0:
		for tile_type in range(6):
			if shown_types.has(tile_type):
				continue
			var symbol: String = GameUI.shape_symbol(tile_type)
			var hex: String = GameUI.shape_color_hex(tile_type)
			var mult: float = 1.0 + float(global_count) * 0.05
			shape_entries.append({
				"mult": mult,
				"text": "[font_size=26][color=%s]%s[/color][/font_size] ×%.2f" % [hex, symbol, mult],
			})

	# Sort shape boosts: highest multiplier on top.
	shape_entries.sort_custom(func(a, b): return a.mult > b.mult)

	var lines: Array = []
	for entry in shape_entries:
		lines.append(entry.text)
	lines.append_array(other_lines)

	if lines.is_empty():
		items_label.text = "[color=#6677aa](none yet)[/color]"
	else:
		items_label.text = "\n".join(lines)


func _refresh_left_items_label() -> void:
	var lines: Array = []
	var burst_count: int = RunData.count_consumable("score_burst")
	if burst_count > 0:
		lines.append("[color=#ffdd55]Score Burst ×%d[/color]" % burst_count)
	var cherry_count: int = RunData.count_consumable("cherry_pick")
	if cherry_count > 0:
		lines.append("[color=#ff9977]Cherry Pick ×%d[/color]" % cherry_count)
	var super_cherry_count: int = RunData.count_consumable("super_cherry_pick")
	if super_cherry_count > 0:
		lines.append("[color=#ff5533]Super Cherry Pick ×%d[/color]" % super_cherry_count)
	var barrel_roll_count: int = RunData.count_consumable("barrel_roll")
	if barrel_roll_count > 0:
		lines.append("[color=#88ddbb]Barrel Roll ×%d[/color]" % barrel_roll_count)
	var banked: int = board.get_free_moves_armed()
	if banked > 0:
		lines.append("[color=#aaddff]Banked Swaps: %d[/color]" % banked)
	if lines.is_empty():
		left_items_label.text = "[color=#445566](none yet)[/color]"
	else:
		left_items_label.text = "\n".join(lines)


# Update joker slot panels to match RunData.joker_slots.
# Filled slots show the joker name + short category tag; empty slots show "—".
# Extra slots beyond JOKER_SLOT_LIMIT wrap onto a second row below.
func _refresh_joker_slots() -> void:
	var effective_limit: int = RunData.JOKER_SLOT_LIMIT + RunData.bonus_joker_slots
	jokers_header.text = "Jokers (%d/%d)" % [
		RunData.joker_slots.size(), effective_limit,
	]
	for i in range(effective_limit):
		var slot: Panel = _ensure_joker_slot(i)
		var name_label: Label = slot.get_node("NameLabel") as Label
		var cat_label: Label = slot.get_node("CategoryLabel") as Label
		if i < RunData.joker_slots.size():
			var jid: String = RunData.joker_slots[i]
			var joker: Dictionary = Jokers.by_id(jid)
			var negative: bool = RunData.is_joker_negative(jid)
			var raw_name: String = str(joker.get("name", "?"))
			name_label.text = ("★ " + raw_name) if negative else raw_name
			name_label.add_theme_font_size_override("font_size", Jokers.slot_font_size_for(raw_name))
			cat_label.text = Jokers.category_tag(joker.get("category", ""))
			slot.modulate = _joker_slot_tint(joker.get("category", ""))
			_apply_slot_border(slot, joker.get("rarity", "common"))
			if negative:
				_paint_negative_slot_border(slot)
		else:
			name_label.text = "—"
			cat_label.text = ""
			slot.modulate = Color(0.55, 0.58, 0.68, 1)
			_apply_slot_border(slot, "sold")


# Returns the slot Panel for index i, creating it if missing.
# Slots wrap into rows of JOKER_SLOT_LIMIT (5) at full 60px width.
func _ensure_joker_slot(index: int) -> Panel:
	var slot_name: String = "Slot%d" % (index + 1)
	var slot: Panel = joker_slots_root.get_node_or_null(slot_name) as Panel
	if slot == null:
		var template: Panel = joker_slots_root.get_node("Slot1") as Panel
		slot = template.duplicate() as Panel
		slot.name = slot_name
		joker_slots_root.add_child(slot)
	var col: int = index % RunData.JOKER_SLOT_LIMIT
	var row: int = index / RunData.JOKER_SLOT_LIMIT
	var x: float = col * 64.0
	var y: float = row * 114.0
	slot.offset_left = x
	slot.offset_right = x + 60.0
	slot.offset_top = y
	slot.offset_bottom = y + 110.0
	(slot.get_node("NameLabel") as Label).offset_right = 58.0
	(slot.get_node("CategoryLabel") as Label).offset_right = 58.0
	return slot


func _apply_slot_border(slot: Panel, rarity: String) -> void:
	var base = slot.get_theme_stylebox("panel")
	var style: StyleBoxFlat
	if base is StyleBoxFlat:
		style = base.duplicate() as StyleBoxFlat
	else:
		style = StyleBoxFlat.new()
		style.bg_color = Color(0.17, 0.19, 0.25, 1)
	style.border_width_left   = 2
	style.border_width_right  = 2
	style.border_width_top    = 2
	style.border_width_bottom = 2
	style.border_color = GameUI.rarity_color(rarity)
	slot.add_theme_stylebox_override("panel", style)


# Override the standard slot border with a magenta hue to mark negative jokers.
# Run AFTER _apply_slot_border so it wins.
func _paint_negative_slot_border(slot: Panel) -> void:
	var base = slot.get_theme_stylebox("panel")
	if not (base is StyleBoxFlat):
		return
	var style: StyleBoxFlat = (base as StyleBoxFlat).duplicate() as StyleBoxFlat
	style.border_color = Color("#c87df0")
	slot.add_theme_stylebox_override("panel", style)


func _joker_slot_tint(category: String) -> Color:
	match category:
		"on_match":           return Color(0.85, 0.95, 0.75, 1)
		"shape_4":            return Color(0.80, 0.90, 1.00, 1)
		"shape_5":            return Color(0.95, 0.80, 1.00, 1)
		"shape_intersection": return Color(0.95, 0.90, 0.70, 1)
		"shape_square":       return Color(0.95, 0.75, 0.75, 1)
		"passive":            return Color(0.80, 0.95, 0.95, 1)
	return Color(1, 1, 1, 1)




func _on_board_shuffled() -> void:
	hint_label.text = "No swaps available — board shuffled!"
	await get_tree().create_timer(2.5).timeout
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


# All three "armed consumable used" signals share identical post-use logic:
# refresh every armed-consumable button, refresh the items label, then
# save or end the round.
func _on_consumable_used() -> void:
	_refresh_cherry_pick_button()
	_refresh_super_cherry_pick_button()
	_refresh_barrel_roll_button()
	_refresh_left_items_label()
	if round_over:
		return
	if pending_win:
		_end_round(true)
	else:
		_save_mid_round()


func _on_cherry_pick_used() -> void:
	_on_consumable_used()


func _on_super_cherry_pick_used() -> void:
	_on_consumable_used()


func _on_barrel_roll_used() -> void:
	_on_consumable_used()


# Reckless button — visible only if the passive joker is owned and the round
func _player_has_joker_id(id: String) -> bool:
	return RunData.joker_slots.has(id)


# --- Boss modifiers ---------------------------------------------------------

func _apply_boss_modifiers() -> void:
	match RunData.current_boss_id:
		"tight_deadline":
			moves_remaining = 12
		"blackout":
			RunData.blackout_color = randi() % 6
		"bomb_tiles":
			var ante: int = RunData.get_ante()
			RunData.win_condition_type = "defuse_bombs"
			RunData.bombs_to_defuse = 3 + (ante - 1) * 2
			RunData.bombs_defused = 0
			board.spawn_bomb()
			board.spawn_bomb()
			board.spawn_bomb()


func _show_boss_banner() -> void:
	var boss: Dictionary = Bosses.by_id(RunData.current_boss_id)
	if boss.is_empty():
		return
	var color_note: String = ""
	if RunData.current_boss_id == "blackout" and RunData.blackout_color >= 0:
		var sym: String = GameUI.shape_symbol(RunData.blackout_color)
		var hex: String = GameUI.shape_color_hex(RunData.blackout_color)
		color_note = "\n[color=%s]%s[/color] cannot be matched this round." % [hex, sym]
	boss_banner_label.text = "[center][color=#ff6655]⚠ BOSS[/color]  [b]%s[/b]\n%s%s[/center]" % [
		boss.get("name", ""), boss.get("description", ""), color_note,
	]
	boss_banner.show()


# --- Joker tooltip & selling ------------------------------------------------

# Runs every frame. Decides whether the joker tooltip should be visible and
# which slot it describes. Sticky rule: tooltip stays up while the mouse is
# inside the slot, the tooltip, OR the "bridge" — the vertical gap between
# them on the horizontal strip where they overlap. Without the bridge, moving
# the mouse from slot to tooltip (the natural sell path) would briefly exit
# both rects and hide the tooltip. Also adds a small forgiveness padding so
# pixel-imperfect mouse paths don't drop it.
func _update_joker_tooltip() -> void:
	if round_over:
		_hide_joker_tooltip()
		return
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var hovered_slot: int = -1
	for i in range(RunData.joker_slots.size()):
		var slot: Control = joker_slots_root.get_node_or_null("Slot%d" % (i + 1)) as Control
		if slot == null:
			continue
		if slot.get_global_rect().has_point(mouse_pos):
			hovered_slot = i
			break

	var sticky: bool = _mouse_in_joker_sticky_zone(mouse_pos)

	if hovered_slot != -1:
		if hovered_slot != _joker_tooltip_index:
			_joker_tooltip_index = hovered_slot
			_show_joker_tooltip(hovered_slot)
	elif sticky:
		# Mouse is over the tooltip or in the bridge between slot and tooltip
		# — keep the current tooltip up so the sell button stays reachable.
		pass
	else:
		if _joker_tooltip_index != -1:
			_hide_joker_tooltip()


# Returns true if the mouse is anywhere we consider "still interacting" with
# the currently-showing joker tooltip: the slot rect, the tooltip rect, or the
# vertical gap between them on their shared horizontal extent. Each rect is
# grown slightly for forgiveness.
func _mouse_in_joker_sticky_zone(mouse_pos: Vector2) -> bool:
	if not joker_tooltip.visible:
		return false
	if _joker_tooltip_index < 0 or _joker_tooltip_index >= RunData.joker_slots.size():
		return false
	var slot: Control = joker_slots_root.get_node_or_null("Slot%d" % (_joker_tooltip_index + 1)) as Control
	if slot == null:
		return false
	var slot_rect: Rect2 = slot.get_global_rect()
	var tooltip_rect: Rect2 = joker_tooltip.get_global_rect()
	var pad: float = 6.0
	if slot_rect.grow(pad).has_point(mouse_pos):
		return true
	if tooltip_rect.grow(pad).has_point(mouse_pos):
		return true
	# Bridge: overlapping horizontal extent, vertical gap between the two.
	var bridge_left: float = max(slot_rect.position.x, tooltip_rect.position.x) - pad
	var bridge_right: float = min(slot_rect.end.x, tooltip_rect.end.x) + pad
	var bridge_top: float = min(slot_rect.end.y, tooltip_rect.end.y) - pad
	var bridge_bottom: float = max(slot_rect.position.y, tooltip_rect.position.y) + pad
	if bridge_right > bridge_left and bridge_bottom > bridge_top:
		var bridge: Rect2 = Rect2(
			bridge_left, bridge_top,
			bridge_right - bridge_left, bridge_bottom - bridge_top,
		)
		if bridge.has_point(mouse_pos):
			return true
	return false


func _show_joker_tooltip(slot_index: int) -> void:
	var jid: String = RunData.joker_slots[slot_index]
	var joker: Dictionary = Jokers.by_id(jid)
	var negative: bool = RunData.is_joker_negative(jid)
	joker_tooltip_name.text = ("★ " + str(joker.get("name", "?"))) if negative else str(joker.get("name", "?"))
	joker_tooltip_category.text = ("Negative · " + Jokers.category_tag(joker.get("category", ""))) if negative \
			else Jokers.category_tag(joker.get("category", ""))
	var desc: String = str(joker.get("description", ""))
	if jid == "patience_is_key":
		var supers: int = board.count_super_candies()
		var bonus: float = float(supers) * Board.PATIENCE_MULT_PER_SUPER
		desc += "\n\nCurrent: %d super candies on board → +%.2f×" % [supers, bonus]
	if jid == "last_stand":
		var deficit: int = max(0, Board.LAST_STAND_THRESHOLD - moves_remaining)
		var bonus: float = float(deficit) * Board.LAST_STAND_PER_MOVE
		desc += "\n\nCurrent: %d swap%s remaining → +%.2f× cascade mult" % [
			moves_remaining, "" if moves_remaining == 1 else "s", bonus,
		]
	if negative:
		desc += "\n\nNegative — does not count against your joker slot limit."
	joker_tooltip_desc.text = desc
	joker_sell_button.text = "Sell (%dg)" % RunData.get_joker_sell_price(jid)
	_joker_tooltip_index = slot_index
	_resize_joker_tooltip()
	_position_joker_tooltip(slot_index)
	joker_tooltip.show()


# Re-layout the joker tooltip so the panel fits the current description text.
# Children are repositioned from top to bottom with consistent padding; the
# description RichTextLabel gets the height it needs at a fixed width, and
# the Sell button and panel follow. Keeps the layout readable whether the
# joker has a one-liner or a long description with stacked effects.
func _resize_joker_tooltip() -> void:
	const PAD: float = 10.0
	const GAP: float = 4.0
	const DESC_WIDTH: float = 300.0
	const NAME_H: float = 26.0
	const CAT_H: float = 20.0
	const DESC_MIN_H: float = 30.0
	const BTN_W: float = 140.0
	const BTN_H: float = 32.0
	const BTN_GAP: float = 10.0
	var panel_w: float = DESC_WIDTH + PAD * 2.0
	# Force description width so content height is calculated correctly.
	joker_tooltip_desc.size.x = DESC_WIDTH
	var desc_h: float = max(joker_tooltip_desc.get_content_height(), DESC_MIN_H)
	var name_y: float = PAD
	var cat_y: float = name_y + NAME_H + GAP
	var desc_y: float = cat_y + CAT_H + GAP
	var btn_y: float = desc_y + desc_h + BTN_GAP
	var panel_h: float = btn_y + BTN_H + PAD
	joker_tooltip.size = Vector2(panel_w, panel_h)
	joker_tooltip_name.position = Vector2(PAD, name_y)
	joker_tooltip_name.size = Vector2(DESC_WIDTH, NAME_H)
	joker_tooltip_category.position = Vector2(PAD, cat_y)
	joker_tooltip_category.size = Vector2(DESC_WIDTH, CAT_H)
	joker_tooltip_desc.position = Vector2(PAD, desc_y)
	joker_tooltip_desc.size = Vector2(DESC_WIDTH, desc_h)
	joker_sell_button.size = Vector2(BTN_W, BTN_H)
	joker_sell_button.position = Vector2((panel_w - BTN_W) * 0.5, btn_y)


func _position_joker_tooltip(slot_index: int) -> void:
	# Anchor the tooltip above the slot strip by default, clamped to viewport.
	var slot: Control = joker_slots_root.get_node("Slot%d" % (slot_index + 1)) as Control
	var slot_rect: Rect2 = slot.get_global_rect()
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var tooltip_size: Vector2 = joker_tooltip.size
	# Place centered horizontally on the slot, positioned above it.
	var pos: Vector2 = Vector2(
		slot_rect.position.x + slot_rect.size.x * 0.5 - tooltip_size.x * 0.5,
		slot_rect.position.y - tooltip_size.y - 8.0,
	)
	# If above would clip off top, flip below.
	if pos.y < 8.0:
		pos.y = slot_rect.position.y + slot_rect.size.y + 8.0
	pos.x = clamp(pos.x, 8.0, viewport_size.x - tooltip_size.x - 8.0)
	pos.y = clamp(pos.y, 8.0, viewport_size.y - tooltip_size.y - 8.0)
	joker_tooltip.position = pos


func _hide_joker_tooltip() -> void:
	joker_tooltip.hide()
	_joker_tooltip_index = -1


func _on_joker_sell_pressed() -> void:
	if _joker_tooltip_index < 0 or _joker_tooltip_index >= RunData.joker_slots.size():
		return
	var refund: int = RunData.sell_joker_at(_joker_tooltip_index)
	hint_label.text = "Sold joker — +%d gold." % refund
	_hide_joker_tooltip()
	gold_label.text = "Gold: %d" % RunData.gold
	_refresh_joker_slots()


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
		lines.append("[color=#ffe499]%s[/color] — %s" % [name, desc])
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

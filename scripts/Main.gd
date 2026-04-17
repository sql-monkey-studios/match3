extends Node2D

# Main gameplay scene. Single round of match-3. Reads target score and
# starting moves from the RunData singleton so each round scales with
# run progression. At round end: win → shop, loss → reset run.

const GOLD_PER_LEFTOVER_MOVE: int = 10

var target_score: int = 0
var starting_moves: int = 0
var moves_remaining: int = 0
var round_over: bool = false
var won_this_round: bool = false

@onready var board: Board = $Board
@onready var round_label: Label = $UI/RoundLabel
@onready var score_label: Label = $UI/ScoreLabel
@onready var moves_label: Label = $UI/MovesLabel
@onready var gold_label: Label = $UI/GoldLabel
@onready var items_label: Label = $UI/ItemsLabel
@onready var score_burst_button: Button = $UI/ScoreBurstButton
@onready var result_overlay: Panel = $UI/ResultOverlay
@onready var result_label: Label = $UI/ResultOverlay/ResultLabel
@onready var primary_button: Button = $UI/ResultOverlay/PrimaryButton


func _ready() -> void:
	# Pull round parameters from persistent run state.
	target_score = RunData.get_target_score()
	starting_moves = RunData.get_starting_moves()
	moves_remaining = starting_moves
	# Extra Turns bonus only applies once — clear it now that we've read it.
	RunData.consume_pending_bonus_moves()

	board.score_changed.connect(_on_score_changed)
	board.move_made.connect(_on_move_made)
	primary_button.pressed.connect(_on_primary_pressed)
	score_burst_button.pressed.connect(_on_score_burst_pressed)
	result_overlay.hide()
	_refresh_ui(0)


func _on_score_changed(new_score: int) -> void:
	score_label.text = "Score: %d / %d" % [new_score, target_score]
	if not round_over and new_score >= target_score:
		_end_round(true)


func _on_move_made() -> void:
	if round_over:
		return
	moves_remaining -= 1
	moves_label.text = "Moves: %d" % moves_remaining
	if moves_remaining <= 0:
		# Score-check already ran on the cascade that ended the round, so
		# if we fell through to 0 without winning, the round is a loss.
		_end_round(false)


func _on_score_burst_pressed() -> void:
	if round_over:
		return
	if RunData.count_consumable("score_burst") <= 0:
		return
	RunData.consume("score_burst")
	board.add_score(100)
	_refresh_score_burst_button()


func _end_round(won: bool) -> void:
	round_over = true
	won_this_round = won
	board.disable()
	_refresh_score_burst_button()
	if won:
		var earned: int = moves_remaining * GOLD_PER_LEFTOVER_MOVE
		RunData.add_gold(earned)
		gold_label.text = "Gold: %d" % RunData.gold
		result_label.text = "Round %d cleared!\n+%d gold (%d moves left)\nTotal: %d gold" % [
			RunData.round_number, earned, moves_remaining, RunData.gold,
		]
		primary_button.text = "Enter Shop"
	else:
		result_label.text = "Out of moves!\nRound %d — %d / %d.\nRun ended." % [
			RunData.round_number, board.score, target_score,
		]
		primary_button.text = "Start New Run"
	result_overlay.show()


func _on_primary_pressed() -> void:
	if won_this_round:
		get_tree().change_scene_to_file("res://scenes/Shop.tscn")
	else:
		RunData.start_new_run()
		get_tree().reload_current_scene()


func _refresh_ui(current_score: int) -> void:
	round_label.text = "Round %d" % RunData.round_number
	score_label.text = "Score: %d / %d" % [current_score, target_score]
	moves_label.text = "Moves: %d" % moves_remaining
	gold_label.text = "Gold: %d" % RunData.gold
	_refresh_items_label()
	_refresh_score_burst_button()


func _refresh_items_label() -> void:
	var owned: Array = RunData.owned_permanents_summary()
	if owned.is_empty():
		items_label.text = "Items:\n(none yet)"
	else:
		items_label.text = "Items:\n" + "\n".join(owned)


func _refresh_score_burst_button() -> void:
	var count: int = RunData.count_consumable("score_burst")
	if count > 0 and not round_over:
		score_burst_button.visible = true
		score_burst_button.disabled = false
		score_burst_button.text = "Use Score Burst (×%d)" % count
	else:
		score_burst_button.visible = false

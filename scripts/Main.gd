extends Node2D

const TARGET_SCORE: int = 500
const STARTING_MOVES: int = 20
const GOLD_PER_LEFTOVER_MOVE: int = 10

var moves_remaining: int = STARTING_MOVES
var round_over: bool = false
var gold: int = 0

@onready var board: Board = $Board
@onready var score_label: Label = $UI/ScoreLabel
@onready var moves_label: Label = $UI/MovesLabel
@onready var gold_label: Label = $UI/GoldLabel
@onready var result_overlay: Panel = $UI/ResultOverlay
@onready var result_label: Label = $UI/ResultOverlay/ResultLabel
@onready var restart_button: Button = $UI/ResultOverlay/RestartButton

func _ready() -> void:
	board.score_changed.connect(_on_score_changed)
	board.move_made.connect(_on_move_made)
	restart_button.pressed.connect(_on_restart_pressed)
	result_overlay.hide()
	_refresh_ui(0)

func _on_score_changed(new_score: int) -> void:
	score_label.text = "Score: %d / %d" % [new_score, TARGET_SCORE]
	if not round_over and new_score >= TARGET_SCORE:
		_end_round(true)

func _on_move_made() -> void:
	if round_over:
		return
	moves_remaining -= 1
	moves_label.text = "Moves: %d" % moves_remaining
	if moves_remaining <= 0:
		_end_round(false)

func _end_round(won: bool) -> void:
	round_over = true
	board.disable()
	if won:
		var earned: int = moves_remaining * GOLD_PER_LEFTOVER_MOVE
		gold += earned
		gold_label.text = "Gold: %d" % gold
		result_label.text = "You win!\n+%d gold (%d moves left)\nTotal: %d gold" % [earned, moves_remaining, gold]
	else:
		result_label.text = "Out of moves!\nNo gold earned.\nTotal: %d gold" % gold
	result_overlay.show()

func _on_restart_pressed() -> void:
	get_tree().reload_current_scene()

func _refresh_ui(score: int) -> void:
	score_label.text = "Score: %d / %d" % [score, TARGET_SCORE]
	moves_label.text = "Moves: %d" % moves_remaining
	gold_label.text = "Gold: %d" % gold

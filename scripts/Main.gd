extends Node2D

@onready var board: Board = $Board
@onready var score_label: Label = $UI/ScoreLabel

func _ready() -> void:
	board.score_changed.connect(_on_score_changed)
	_on_score_changed(0)

func _on_score_changed(new_score: int) -> void:
	score_label.text = "Score: %d" % new_score

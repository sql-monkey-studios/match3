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
var pending_win: bool = false

@onready var board: Board = $Board
@onready var round_label: Label = $UI/RoundLabel
@onready var score_label: Label = $UI/ScoreLabel
@onready var moves_label: Label = $UI/MovesLabel
@onready var gold_label: Label = $UI/GoldLabel
@onready var items_label: RichTextLabel = $UI/ItemsLabel
@onready var hint_label: Label = $UI/HintLabel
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
	board.board_shuffled.connect(_on_board_shuffled)
	primary_button.pressed.connect(_on_primary_pressed)
	score_burst_button.pressed.connect(_on_score_burst_pressed)
	result_overlay.hide()
	_refresh_ui(0)


func _on_score_changed(new_score: int) -> void:
	score_label.text = "Score: %d / %d" % [new_score, target_score]
	# Don't end the round mid-cascade — set a flag and wait for move_made,
	# which fires only after all animations and cascades have fully resolved.
	if not round_over and not pending_win and new_score >= target_score:
		pending_win = true


func _on_move_made() -> void:
	if round_over:
		return
	moves_remaining -= 1
	moves_label.text = "Moves: %d" % moves_remaining
	if pending_win:
		_end_round(true)
	elif moves_remaining <= 0:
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
		# Snapshot gold BEFORE the move payout — interest is on what you banked
		# going into this round, not on gold you just earned.
		var gold_before: int = RunData.gold
		var earned: int = moves_remaining * GOLD_PER_LEFTOVER_MOVE
		RunData.add_gold(earned)
		# Interest: +10g per 50g held (pre-payout), capped at 50g total.
		var interest: int = min((gold_before / 50) * 10, 50)
		RunData.add_gold(interest)
		gold_label.text = "Gold: %d" % RunData.gold
		var result_text: String = "Round %d cleared!\n+%d gold (%d moves left)" % [
			RunData.round_number, earned, moves_remaining,
		]
		if interest > 0:
			result_text += "\n+%d gold (interest on %dg)" % [interest, gold_before]
		result_text += "\nTotal: %d gold" % RunData.gold
		result_label.text = result_text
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
	var counts: Dictionary = {}
	for id in RunData.permanent_items:
		counts[id] = counts.get(id, 0) + 1

	var lines: Array = []
	for id in counts.keys():
		var item: Dictionary = Items.by_id(id)
		var effect: String = item.get("effect", "")
		var c: int = counts[id]
		if effect == "shape_multiplier":
			var tile_type: int = item.get("tile_type", -1)
			var symbol: String = _shape_symbol(tile_type)
			var hex: String = _shape_color_hex(tile_type)
			var mult: float = 1.0 + float(c) * 0.25
			lines.append("[font_size=26][color=%s]%s[/color][/font_size] ×%.2f" % [hex, symbol, mult])
		elif effect == "cascade_multiplier":
			var increment: float = float(c) * 0.25
			lines.append("[color=#aaddff]Cascade[/color] +%.2f×/chain" % increment)
		else:
			lines.append(item.get("name", id))

	var consumables_count: int = RunData.count_consumable("score_burst")
	if consumables_count > 0:
		lines.append("[color=#ffdd55]Score Burst[/color] ×%d" % consumables_count)

	if lines.is_empty():
		items_label.text = "[color=#6677aa]Items:\n(none yet)[/color]"
	else:
		items_label.text = "[color=#6677aa]Items:[/color]\n" + "\n".join(lines)


# Unicode symbols matching each tile shape (types 0–5).
func _shape_symbol(tile_type: int) -> String:
	match tile_type:
		0: return "●"
		1: return "■"
		2: return "▲"
		3: return "◆"
		4: return "✚"
		5: return "⬢"
	return "?"


# Hex colors matching each tile type, for BBCode coloring of the symbols.
func _shape_color_hex(tile_type: int) -> String:
	match tile_type:
		0: return "#3387e6"  # blue   — circle
		1: return "#f2991a"  # orange — square
		2: return "#e13399"  # magenta — triangle
		3: return "#33e0e0"  # cyan   — diamond
		4: return "#f2e633"  # yellow — cross
		5: return "#e0e0e0"  # grey   — hexagon
	return "#ffffff"


func _on_board_shuffled() -> void:
	hint_label.text = "No moves available — board shuffled!"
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

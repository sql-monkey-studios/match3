extends Control

# Two-card win-condition choice screen shown between shop and Main for
# non-boss rounds. Card 1 = Score (always). Card 2 = a random alt
# (collect_color / cotton_candy / jelly) that hasn't been offered this ante.

var _alt_type: String = ""
var _alt_color: int = -1  # pre-rolled color shown on collect_color card

@onready var round_label: Label = $RoundLabel
@onready var boss_preview: RichTextLabel = $BossPreview
@onready var score_card: Panel = $ScoreCard
@onready var score_name: Label = $ScoreCard/NameLabel
@onready var score_target: Label = $ScoreCard/TargetLabel
@onready var score_picks: Label = $ScoreCard/PicksLabel
@onready var score_hint: Label = $ScoreCard/HintLabel
@onready var score_btn: Button = $ScoreCard/ChooseButton
@onready var alt_card: Panel = $AltCard
@onready var alt_name: RichTextLabel = $AltCard/NameLabel
@onready var alt_target: Label = $AltCard/TargetLabel
@onready var alt_picks: Label = $AltCard/PicksLabel
@onready var alt_hint: Label = $AltCard/HintLabel
@onready var alt_btn: Button = $AltCard/ChooseButton


func _ready() -> void:
	_alt_type = RunData.roll_alt_offer()
	if _alt_type == RunData.WIN_COLLECT_COLOR:
		_alt_color = randi() % 6
	else:
		_alt_color = -1

	var ante: int = RunData.get_ante()
	var ria: int = RunData.get_round_in_ante()
	round_label.text = "Ante %d · Round %d — Choose your goal" % [ante, ria]

	_populate_boss_preview()
	_populate_score_card()
	_populate_alt_card()

	score_btn.pressed.connect(_on_score_chosen)
	alt_btn.pressed.connect(_on_alt_chosen)


func _populate_boss_preview() -> void:
	var boss: Dictionary = Bosses.by_id(RunData.ante_boss_id)
	if boss.is_empty():
		boss_preview.hide()
		return
	boss_preview.text = "[center][color=#ff6655]⚠ Upcoming Boss: [b]%s[/b][/color]\n[color=#ddbbaa]%s[/color][/center]" % [
		boss.get("name", ""), boss.get("description", ""),
	]
	boss_preview.show()


func _populate_score_card() -> void:
	score_name.text = "Score"
	score_target.text = "Target: %d pts" % RunData.compute_target_for(RunData.WIN_SCORE)
	_apply_picks_hint(score_picks, score_hint, RunData.WIN_SCORE)


func _populate_alt_card() -> void:
	var target: int = RunData.compute_target_for(_alt_type)
	match _alt_type:
		RunData.WIN_COLLECT_COLOR:
			var sym: String = GameUI.shape_symbol(_alt_color)
			var hex: String = GameUI.shape_color_hex(_alt_color)
			alt_name.text = "[center][color=%s]%s[/color] Collect[/center]" % [hex, sym]
			alt_target.text = "Collect %d %s tiles" % [target, sym]
		RunData.WIN_COTTON_CANDY:
			alt_name.text = "[center]Cotton Candy[/center]"
			alt_target.text = "Destroy %d cotton candy" % target
		RunData.WIN_JELLY:
			alt_name.text = "[center]Jelly[/center]"
			alt_target.text = "Clear %d jelly cells" % target
	_apply_picks_hint(alt_picks, alt_hint, _alt_type)


func _apply_picks_hint(picks_label: Label, hint_label: Label, type: String) -> void:
	var picks: int = int(RunData.win_condition_picks.get(type, 0))
	picks_label.text = "First pick" if picks == 0 else "Picked ×%d" % picks
	hint_label.text = "Next time: %.1f× harder" % (1.0 + 0.5 * float(picks + 1))


func _on_score_chosen() -> void:
	_commit_choice(RunData.WIN_SCORE, -1)


func _on_alt_chosen() -> void:
	_commit_choice(_alt_type, _alt_color)


# Records the player's choice and transitions to Main. The offered alt is
# recorded regardless of which card was picked — the alt slot was "used up"
# by being offered, so round 2's alt rolls from the remaining types.
# current_round_chosen_type drives advance_round's pick-bump (decoupled from
# apply_win_condition so Restart Round / mid-round saves don't double-bump).
func _commit_choice(type: String, color: int) -> void:
	RunData.pending_win_condition = type
	RunData.pending_win_condition_color = color
	RunData.current_round_chosen_type = type
	if not RunData.ante_alt_offers_used.has(_alt_type):
		RunData.ante_alt_offers_used.append(_alt_type)
	RunData.save_game("round_intro")
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

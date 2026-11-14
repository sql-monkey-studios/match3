extends Control

# Two-card win-condition choice screen shown between shop and Main for
# non-boss rounds. Card 1 = Score (always). Card 2 = a random alt
# (collect_color / cotton_candy / jelly) that hasn't been offered this ante.
# With Branching Path voucher: three cards — Score + 2 distinct alts.

var _alt_type: String = ""
var _alt_color: int = -1  # pre-rolled color shown on collect_color card
var _alt_type2: String = ""
var _alt_color2: int = -1
var _has_branching_path: bool = false
var _alt_card2: Panel = null  # dynamically created when Branching Path is owned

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
	_has_branching_path = RunData.purchased_vouchers.has(Vouchers.VOUCHER_BRANCHING_PATH)

	if _has_branching_path:
		# Branching Path draws 2 distinct alts every round — ignores ante history
		# so the player always sees 2 different options. Pool comes from
		# RunData.eligible_alt_pool() so this stays in sync with roll_alt_offer.
		var fresh_pool: Array = RunData.eligible_alt_pool()
		fresh_pool.shuffle()
		_alt_type = fresh_pool[0]
		_alt_type2 = fresh_pool[1]
		_alt_color = randi() % 6 if _alt_type == RunData.WIN_COLLECT_COLOR else -1
		_alt_color2 = randi() % 6 if _alt_type2 == RunData.WIN_COLLECT_COLOR else -1
		_build_alt_card2()
		_apply_three_card_layout()
	else:
		_alt_type = RunData.roll_alt_offer()
		_alt_color = randi() % 6 if _alt_type == RunData.WIN_COLLECT_COLOR else -1

	var ante: int = RunData.get_ante()
	var ria: int = RunData.get_round_in_ante()
	round_label.text = "Ante %d · Round %d — Choose your goal" % [ante, ria]

	_populate_boss_preview()
	_populate_score_card()
	_populate_alt_card()
	if _has_branching_path:
		_populate_alt_card2()

	score_btn.pressed.connect(_on_score_chosen)
	alt_btn.pressed.connect(_on_alt_chosen)


# Duplicate the existing AltCard node to create a third card.
func _build_alt_card2() -> void:
	_alt_card2 = alt_card.duplicate() as Panel
	add_child(_alt_card2)
	(_alt_card2.get_node("ChooseButton") as Button).pressed.connect(_on_alt2_chosen)


# Three-card layout: Score at 90, Alt1 at 490, Alt2 at 890 (each 300px wide).
func _apply_three_card_layout() -> void:
	var card_width: float = score_card.offset_right - score_card.offset_left
	var positions: Array = [90.0, 490.0, 890.0]
	for card in [score_card, alt_card, _alt_card2]:
		var left: float = positions.pop_front()
		card.offset_left = left
		card.offset_right = left + card_width


func _populate_boss_preview() -> void:
	var boss: Dictionary = Bosses.by_id(RunData.ante_boss_id)
	if boss.is_empty():
		boss_preview.hide()
		return
	var text: String = "[center][color=#ff6655][!] Upcoming Boss: [b]%s[/b][/color]\n[color=#ddbbaa]%s[/color][/center]" % [
		boss.get("name", ""), boss.get("description", ""),
	]
	# Crystal Ball voucher: pre-roll of the next ante's boss is shown below
	# the current ante's preview. Empty string = voucher not owned.
	if RunData.next_ante_boss_id != "":
		var next_boss: Dictionary = Bosses.by_id(RunData.next_ante_boss_id)
		if not next_boss.is_empty():
			text += "\n[center][color=#88ccff]🔮 Next Ante: [b]%s[/b][/color]\n[color=#aaddee]%s[/color][/center]" % [
				next_boss.get("name", ""), next_boss.get("description", ""),
			]
	boss_preview.text = text
	boss_preview.show()


func _populate_score_card() -> void:
	score_name.text = "Score"
	score_target.text = "Target: %d pts" % RunData.compute_target_for(RunData.WIN_SCORE)
	_apply_picks_hint(score_picks, score_hint, RunData.WIN_SCORE)


func _populate_alt_card() -> void:
	_fill_alt_card_nodes(
		alt_name,
		alt_target,
		alt_picks,
		alt_hint,
		alt_btn,
		_alt_type,
		_alt_color,
	)


func _populate_alt_card2() -> void:
	_fill_alt_card_nodes(
		_alt_card2.get_node("NameLabel") as RichTextLabel,
		_alt_card2.get_node("TargetLabel") as Label,
		_alt_card2.get_node("PicksLabel") as Label,
		_alt_card2.get_node("HintLabel") as Label,
		_alt_card2.get_node("ChooseButton") as Button,
		_alt_type2,
		_alt_color2,
	)


func _fill_alt_card_nodes(
	name_lbl: RichTextLabel,
	target_lbl: Label,
	picks_lbl: Label,
	hint_lbl: Label,
	btn: Button,
	alt_type: String,
	alt_color: int,
) -> void:
	var target: int = RunData.compute_target_for(alt_type)
	match alt_type:
		RunData.WIN_COLLECT_COLOR:
			var icon: String = GameUI.shape_icon_bbcode(alt_color, 24)
			var name: String = GameUI.shape_name(alt_color)
			name_lbl.text = "[center]%s Collect[/center]" % icon
			target_lbl.text = "Collect %d %s tiles" % [target, name]
		RunData.WIN_COTTON_CANDY:
			name_lbl.text = "[center]Cotton Candy[/center]"
			target_lbl.text = "Destroy %d cotton candy" % target
		RunData.WIN_JELLY:
			name_lbl.text = "[center]Jelly[/center]"
			target_lbl.text = "Clear %d jelly cells" % target
		# Win conditions pack — May 14 2026
		RunData.WIN_CASCADE_CHAIN:
			name_lbl.text = "[center]Cascade Chain[/center]"
			target_lbl.text = "Trigger %d cascade events" % target
		RunData.WIN_SUPER_ACTIVATION:
			name_lbl.text = "[center]Super Activation[/center]"
			target_lbl.text = "Activate %d super candies" % target
		RunData.WIN_LONG_MATCH:
			name_lbl.text = "[center]Long Match[/center]"
			target_lbl.text = "Make %d matches of 4+ tiles" % target
		RunData.WIN_RAINBOW:
			name_lbl.text = "[center]Rainbow[/center]"
			target_lbl.text = "Match each of 6 colors %d+ times" % target
		RunData.WIN_WAVE_SCORE:
			name_lbl.text = "[center]Wave Score[/center]"
			target_lbl.text = "Score %d in one wave" % target
		RunData.WIN_BIG_POP:
			name_lbl.text = "[center]Big Pop[/center]"
			target_lbl.text = "Destroy %d tiles in one resolution" % target
		RunData.WIN_CASCADE_SCORE:
			name_lbl.text = "[center]Cascade Score[/center]"
			target_lbl.text = "Score %d across one cascade chain" % target
	_apply_picks_hint(picks_lbl, hint_lbl, alt_type)
	btn.text = "Choose"


func _apply_picks_hint(picks_label: Label, hint_label: Label, type: String) -> void:
	var picks: int = int(RunData.win_condition_picks.get(type, 0))
	picks_label.text = "First pick" if picks == 0 else "Picked ×%d" % picks
	# Issue #91: show the current repeat-pick penalty only when it applies.
	var factor: float = RunData.repeat_pick_factor(type)
	if factor > 1.0:
		var times: String = "once" if picks == 1 else ("twice" if picks == 2 else "%d times" % picks)
		picks_label.text = "×%.1f (picked %s)" % [factor, times]
		picks_label.mouse_filter = Control.MOUSE_FILTER_STOP
		picks_label.tooltip_text = "Each time you pick this goal its target grows 50%."
	else:
		picks_label.tooltip_text = ""
	if RunData.purchased_vouchers.has(Vouchers.VOUCHER_STEADY_HAND):
		hint_label.text = "Steady Hand: no repeat penalty"
	else:
		hint_label.text = "Next time: %.1f× harder" % (1.0 + 0.5 * float(picks + 1))


func _on_score_chosen() -> void:
	_commit_choice(RunData.WIN_SCORE, -1)


func _on_alt_chosen() -> void:
	_commit_choice(_alt_type, _alt_color)


func _on_alt2_chosen() -> void:
	_commit_choice(_alt_type2, _alt_color2)


# Records the player's choice and transitions to Main. Without Branching Path,
# the offered alt is recorded regardless of which card was picked — the alt
# slot was "used up" by being offered, so round 2's alt rolls from the
# remaining types. With Branching Path, the per-round draw is independent of
# ante history so nothing is recorded.
# current_round_chosen_type drives advance_round's pick-bump (decoupled from
# apply_win_condition so Restart Round / mid-round saves don't double-bump).
func _commit_choice(type: String, color: int) -> void:
	RunData.pending_win_condition = type
	RunData.pending_win_condition_color = color
	RunData.current_round_chosen_type = type
	if not _has_branching_path:
		if not RunData.ante_alt_offers_used.has(_alt_type):
			RunData.ante_alt_offers_used.append(_alt_type)
	RunData.save_game("round_intro")
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

extends Control

# Round intro shown between shop and Main before round 2 of an ante (#317, #342;
# RunData.is_challenge_round()). Score is
# always the round goal (card 1: just play). Card 2 = an OPTIONAL challenge: a
# random alt condition that hasn't been offered this ante, with three tiers
# (Bronze / Silver / Gold) that each pay gold, Gold also a Joker. Taking one
# never changes the Score goal. With Branching Path: two challenge cards.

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
	add_child(AeroBackdrop.new())
	_has_branching_path = RunData.purchased_vouchers.has(Vouchers.VOUCHER_BRANCHING_PATH)

	score_card.add_to_group(AeroMotion.LIFT_GROUP)
	alt_card.add_to_group(AeroMotion.LIFT_GROUP)   # before Branching Path copies it
	if _has_branching_path:
		# Branching Path draws 2 distinct alts every challenge round — ignores ante history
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
	round_label.text = "Ante %d · Round %d — Optional challenge" % [ante, ria]

	_populate_boss_preview()
	_populate_score_card()
	_populate_alt_card()
	if _has_branching_path:
		_populate_alt_card2()

	score_btn.pressed.connect(_on_score_chosen)
	_build_tier_buttons(alt_card, alt_btn, _alt_type, _alt_color)
	if _has_branching_path:
		_build_tier_buttons(_alt_card2, _alt_card2.get_node("ChooseButton") as Button, _alt_type2, _alt_color2)
	PlaytestBoot.screen_ready(self, "intro")


# Duplicate the existing AltCard node to create a third card.
func _build_alt_card2() -> void:
	_alt_card2 = alt_card.duplicate() as Panel
	add_child(_alt_card2)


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
	var text: String = "[center][color=accent_red][!] Upcoming Boss: [b]%s[/b][/color]\n%s[/center]" % [
		boss.get("name", ""), boss.get("description", ""),
	]
	boss_preview.text = AeroTheme.tint(text)
	boss_preview.mouse_filter = Control.MOUSE_FILTER_PASS
	boss_preview.tooltip_text = RunData.boss_objective_tooltip(RunData.ante_boss_id)
	boss_preview.show()


func _populate_score_card() -> void:
	score_name.text = "Score"
	score_target.text = "Target: %d pts" % RunData.compute_target_for(RunData.WIN_SCORE)
	score_picks.text = "Always the round goal"
	score_hint.text = "Or take a challenge for gold >"
	score_btn.text = "Play"
	var explain: String = RunData.win_explanation(RunData.WIN_SCORE, str(RunData.compute_target_for(RunData.WIN_SCORE)), -1)
	score_card.tooltip_text = explain
	score_btn.tooltip_text = explain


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
	# Titles and goal lines come from the RunData.WIN_CONDITIONS table.
	var card: Dictionary = RunData.win_card_texts(alt_type, alt_color)
	name_lbl.text = str(card["name"]).replace("[center]", "[center][b]").replace("[/center]", "[/b][/center]")
	target_lbl.text = card["goal"]
	picks_lbl.text = "Missing it costs nothing"
	hint_lbl.text = ""
	target_lbl.text = "Optional challenge"
	btn.visible = false  # replaced by the three tier buttons
	# Hover on the card names all three tier targets; each button names its own (#394).
	var targets: Array = []
	for tier_info in RunData.CHALLENGE_TIERS:
		targets.append(str(RunData.challenge_target(alt_type, int(tier_info["id"]))))
	(name_lbl.get_parent() as Control).tooltip_text = "%s\nOptional: the three targets are for Bronze, Silver and Gold. Missing it costs nothing." \
		% RunData.win_explanation(alt_type, "%s, %s or %s" % targets, alt_color)


func _on_score_chosen() -> void:
	_commit_choice("", 0, -1)


# One button per tier under the card, in place of the single Choose button.
func _build_tier_buttons(card: Panel, template: Button, type: String, color: int) -> void:
	var top: float = 215.0
	for tier_info in RunData.CHALLENGE_TIERS:
		var tier: int = int(tier_info["id"])
		var b: Button = Button.new()
		b.theme_type_variation = "HudButton"
		b.offset_left = 20.0
		b.offset_right = 280.0
		b.offset_top = top
		b.offset_bottom = top + 62.0
		b.add_theme_font_size_override("font_size", 14)
		var reward: String = "+" + CoinGlyph.amount(RunData.challenge_gold(tier))
		if tier_info["joker"]:
			reward += " + Joker"
		b.text = "%s  (%s)\n%s" % [tier_info["name"], reward, RunData.challenge_goal_text(type, tier, color)]
		b.tooltip_text = RunData.win_explanation(type, str(RunData.challenge_target(type, tier)), color)
		b.pressed.connect(_commit_choice.bind(type, tier, color))
		card.add_child(b)
		top += 70.0


# Records the player's choice and transitions to Main. Score is always the round
# goal; `type` is the optional challenge ("" = none) at `tier`. The offered alt
# is recorded as used whether or not it was taken, so a run saved later in the
# ante never rolls it again; with Branching Path the draw is independent of ante
# history so nothing is recorded.
func _commit_choice(type: String, tier: int, color: int) -> void:
	RunData.pending_win_condition = RunData.WIN_SCORE
	RunData.pending_win_condition_color = -1
	RunData.pending_challenge_type = type
	RunData.pending_challenge_tier = tier
	RunData.pending_challenge_color = color
	if not _has_branching_path:
		if not RunData.ante_alt_offers_used.has(_alt_type):
			RunData.ante_alt_offers_used.append(_alt_type)
	RunData.save_game("round_intro")
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

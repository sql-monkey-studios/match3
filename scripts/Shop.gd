extends Control

# Shop scene shown between rounds. Reads gold + run state from the RunData
# singleton, presents 3 random items from the Items catalog. Player can:
#   - Buy any they can afford
#   - Reroll all 3 for 5 gold
#   - Skip to the next round at any time
#
# On "Start Next Round" → RunData.advance_round() → change scene to Main.
#
# The offering is generated on _ready and held in `current_offers` so that
# buying a single item doesn't reshuffle the other two.

const REROLL_COST: int = 5
const NUM_OFFERS: int = 3

# Array of dictionaries from Items.catalog(). Empty slots (after purchase)
# are stored as {} so indices stay stable across buys.
var current_offers: Array = []

@onready var gold_label: Label = $GoldLabel
@onready var items_label: Label = $ItemsLabel
@onready var subtitle: Label = $Subtitle
@onready var status_label: Label = $StatusLabel
@onready var reroll_button: Button = $RerollButton
@onready var next_round_button: Button = $NextRoundButton

# Card nodes — cached by index for easy iteration.
@onready var cards: Array = [
	_card_refs($Card1),
	_card_refs($Card2),
	_card_refs($Card3),
]


func _ready() -> void:
	randomize()
	for i in range(cards.size()):
		# bind(i) produces a Callable that pre-supplies the index, so we don't
		# have to worry about lambda-capture semantics in a loop.
		cards[i].buy_button.pressed.connect(_on_buy_pressed.bind(i))
	reroll_button.pressed.connect(_on_reroll_pressed)
	next_round_button.pressed.connect(_on_next_round_pressed)
	current_offers = Items.random_selection(NUM_OFFERS)
	_refresh_all()


# Gathers the child nodes we care about for a single card Panel so we can
# treat all 3 cards uniformly in a loop.
func _card_refs(root: Panel) -> Dictionary:
	return {
		"root": root,
		"name_label": root.get_node("NameLabel") as Label,
		"type_label": root.get_node("TypeLabel") as Label,
		"desc_label": root.get_node("DescLabel") as Label,
		"cost_label": root.get_node("CostLabel") as Label,
		"buy_button": root.get_node("BuyButton") as Button,
	}


# --- UI refresh -------------------------------------------------------------

func _refresh_all() -> void:
	gold_label.text = "Gold: %d" % RunData.gold
	subtitle.text = "Round %d complete. Prepare for Round %d." % [
		RunData.round_number, RunData.round_number + 1,
	]
	_refresh_items_label()
	_refresh_reroll_button()
	next_round_button.text = "Start Round %d" % (RunData.round_number + 1)
	for i in range(cards.size()):
		_refresh_card(i)


func _refresh_items_label() -> void:
	var owned: Array = RunData.owned_permanents_summary()
	var consumables_count: int = RunData.count_consumable("score_burst")
	var lines: Array = []
	if owned.is_empty() and consumables_count == 0:
		lines.append("(none yet)")
	else:
		for n in owned:
			lines.append(n)
		if consumables_count > 0:
			lines.append("Score Burst ×%d" % consumables_count)
	items_label.text = "Items:\n" + "\n".join(lines)


func _refresh_reroll_button() -> void:
	reroll_button.text = "Reroll (%dg)" % REROLL_COST
	reroll_button.disabled = RunData.gold < REROLL_COST


func _refresh_card(i: int) -> void:
	var card: Dictionary = cards[i]
	var offer: Dictionary = current_offers[i]
	if offer.is_empty():
		# Sold / empty slot.
		card.name_label.text = "—"
		card.type_label.text = ""
		card.desc_label.text = "Sold out."
		card.cost_label.text = ""
		card.buy_button.text = "Sold"
		card.buy_button.disabled = true
		return
	card.name_label.text = offer.name
	card.type_label.text = _category_label(offer.category)
	card.desc_label.text = offer.description
	card.cost_label.text = "%dg" % offer.cost
	card.buy_button.text = "Buy"
	card.buy_button.disabled = RunData.gold < offer.cost


func _category_label(category: String) -> String:
	match category:
		"permanent": return "Permanent modifier"
		"consumable": return "Consumable"
		"instant": return "One-time effect"
	return category


# --- Actions ----------------------------------------------------------------

func _on_buy_pressed(i: int) -> void:
	var offer: Dictionary = current_offers[i]
	if offer.is_empty():
		return
	if not RunData.spend_gold(offer.cost):
		status_label.text = "Not enough gold."
		return
	RunData.apply_purchase(offer)
	current_offers[i] = {}  # mark slot as sold
	status_label.text = "Purchased: %s" % offer.name
	_refresh_all()


func _on_reroll_pressed() -> void:
	if not RunData.spend_gold(REROLL_COST):
		status_label.text = "Not enough gold to reroll."
		return
	current_offers = Items.random_selection(NUM_OFFERS)
	status_label.text = "Rerolled."
	_refresh_all()


func _on_next_round_pressed() -> void:
	RunData.advance_round()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

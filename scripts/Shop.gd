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
@onready var items_label: RichTextLabel = $ItemsLabel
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
		"name_label": root.get_node("NameLabel") as RichTextLabel,
		"type_label": root.get_node("TypeLabel") as Label,
		"desc_label": root.get_node("DescLabel") as RichTextLabel,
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
			lines.append("[font_size=22][color=%s]%s[/color][/font_size] ×%.2f" % [hex, symbol, mult])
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


func _refresh_reroll_button() -> void:
	reroll_button.text = "Reroll (%dg)" % REROLL_COST
	reroll_button.disabled = RunData.gold < REROLL_COST


func _refresh_card(i: int) -> void:
	var card: Dictionary = cards[i]
	var offer: Dictionary = current_offers[i]
	if offer.is_empty():
		card.name_label.text = "[center]—[/center]"
		card.type_label.text = ""
		card.desc_label.text = "[center]Sold out.[/center]"
		card.cost_label.text = ""
		card.buy_button.text = "Sold"
		card.buy_button.disabled = true
		return

	var effect: String = offer.get("effect", "")
	if effect == "shape_multiplier":
		var tile_type: int = offer.get("tile_type", -1)
		var symbol: String = _shape_symbol(tile_type)
		var hex: String = _shape_color_hex(tile_type)
		card.name_label.text = "[center][font_size=44][color=%s]%s[/color][/font_size]  [font_size=20]Boost[/font_size][/center]" % [hex, symbol]
		card.desc_label.text = "[center][font_size=22][color=%s]%s[/color][/font_size] matches score [b]+0.25×[/b] per copy.\n(Stacks: ×1.25, ×1.50, ×1.75, ...)[/center]" % [hex, symbol]
	else:
		card.name_label.text = "[center]%s[/center]" % offer.name
		card.desc_label.text = "[center]%s[/center]" % offer.description

	card.type_label.text = _category_label(offer.category)
	card.cost_label.text = "%dg" % offer.cost
	card.buy_button.text = "Buy"
	card.buy_button.disabled = RunData.gold < offer.cost


func _category_label(category: String) -> String:
	match category:
		"permanent": return "Permanent modifier"
		"consumable": return "Consumable"
		"instant": return "One-time effect"
	return category


func _shape_symbol(tile_type: int) -> String:
	match tile_type:
		0: return "●"
		1: return "■"
		2: return "▲"
		3: return "◆"
		4: return "✚"
		5: return "⬢"
	return "?"


func _shape_color_hex(tile_type: int) -> String:
	match tile_type:
		0: return "#3387e6"
		1: return "#f2991a"
		2: return "#e13399"
		3: return "#33e0e0"
		4: return "#f2e633"
		5: return "#e0e0e0"
	return "#ffffff"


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

extends Control

# Shop scene shown between rounds. Reads gold + run state from the RunData
# singleton, presents 3 randomly-selected offers from the combined Items +
# Jokers pool. Player can:
#   - Buy any they can afford (jokers require an open joker slot)
#   - Reroll all 3 for 5 gold
#   - Skip to the next round at any time
#
# On "Start Next Round" → RunData.advance_round() → change scene to Main.
#
# Selection is WEIGHTED (not uniform): each entry has a `weight` field
# inversely proportional to its cost. Cheap items/jokers appear more often,
# expensive ones are rare. Jokers and regular items share one pool.
#
# The offering is generated on _ready and held in `current_offers` so that
# buying a single item doesn't reshuffle the other two.

const REROLL_COST: int = 5
const NUM_OFFERS: int = 3

# Array of dictionaries from Items.catalog() + Jokers.catalog(). Empty slots
# (after purchase) are stored as {} so indices stay stable across buys.
var current_offers: Array = []

# Which joker slot's tooltip is currently showing (or -1). Same sticky-zone
# pattern as Main.gd: the tooltip stays up while the mouse is in the slot rect,
# the tooltip rect, or the bridge between them. See _update_joker_tooltip().
var _joker_tooltip_index: int = -1

@onready var gold_label: Label = $GoldLabel
@onready var items_label: RichTextLabel = $ItemsLabel
@onready var subtitle: Label = $Subtitle
@onready var status_label: Label = $StatusLabel
@onready var reroll_button: Button = $RerollButton
@onready var next_round_button: Button = $NextRoundButton

# Joker HUD (mirrors Main.tscn so the player can inspect / sell jokers while
# shopping — same functionality you'd expect from Balatro).
@onready var jokers_header: Label = $JokersHeader
@onready var joker_slots_root: Control = $JokerSlots
@onready var joker_tooltip: Panel = $JokerTooltip
@onready var joker_tooltip_name: Label = $JokerTooltip/TooltipName
@onready var joker_tooltip_category: Label = $JokerTooltip/TooltipCategory
@onready var joker_tooltip_desc: RichTextLabel = $JokerTooltip/TooltipDesc
@onready var joker_sell_button: Button = $JokerTooltip/SellButton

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
	joker_sell_button.pressed.connect(_on_joker_sell_pressed)
	joker_tooltip.hide()
	current_offers = _roll_offers(NUM_OFFERS)
	_refresh_all()


# Runs every frame so the joker tooltip hover + sticky logic stays responsive.
# Mirrors Main._process()'s tooltip handling.
func _process(_delta: float) -> void:
	_update_joker_tooltip()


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


# --- Pool & weighted random -------------------------------------------------

# Returns the combined item + joker pool. Jokers the player already owns are
# excluded — duplicates aren't a design goal right now, so no point offering
# something you can't stack.
func _combined_pool() -> Array:
	var pool: Array = Items.catalog()
	var owned: Dictionary = {}
	for jid in RunData.joker_slots:
		owned[jid] = true
	for j in Jokers.catalog():
		if owned.has(j.id):
			continue
		pool.append(j)
	return pool


# Weighted random sample without replacement. Each dict in `pool` must have
# a positive `weight` field. Returns up to n unique entries.
func _roll_offers(n: int) -> Array:
	var pool: Array = _combined_pool()
	var out: Array = []
	for i in range(min(n, pool.size())):
		var total_weight: int = 0
		for entry in pool:
			total_weight += int(entry.get("weight", 1))
		if total_weight <= 0:
			break
		var roll: int = randi() % total_weight
		var cumulative: int = 0
		for j in range(pool.size()):
			cumulative += int(pool[j].get("weight", 1))
			if roll < cumulative:
				out.append(pool[j])
				pool.remove_at(j)
				break
	return out


# --- UI refresh -------------------------------------------------------------

func _refresh_all() -> void:
	gold_label.text = "Gold: %d" % RunData.gold
	subtitle.text = "Round %d complete. Prepare for Round %d." % [
		RunData.round_number, RunData.round_number + 1,
	]
	_refresh_items_label()
	_refresh_joker_slots()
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

	# Jokers intentionally omitted here — the JokerSlots HUD below replaces the
	# old inline jokers line. Keeping both would be redundant.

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

	var is_joker: bool = offer.get("is_joker", false)
	var effect: String = offer.get("effect", "")
	if not is_joker and effect == "shape_multiplier":
		var tile_type: int = offer.get("tile_type", -1)
		var symbol: String = _shape_symbol(tile_type)
		var hex: String = _shape_color_hex(tile_type)
		card.name_label.text = "[center][font_size=44][color=%s]%s[/color][/font_size]  [font_size=20]Boost[/font_size][/center]" % [hex, symbol]
		card.desc_label.text = "[center][font_size=22][color=%s]%s[/color][/font_size] matches score [b]+0.25×[/b] per copy.\n(Stacks: ×1.25, ×1.50, ×1.75, ...)[/center]" % [hex, symbol]
	else:
		card.name_label.text = "[center]%s[/center]" % offer.name
		card.desc_label.text = "[center]%s[/center]" % offer.description

	card.type_label.text = _category_label(offer)
	card.cost_label.text = "%dg" % offer.cost

	# Jokers require an open slot; disable the buy button if full (and the
	# player doesn't already have this exact effect? — no, duplicates allowed
	# per Balatro-style stacking).
	var no_slot: bool = is_joker and not RunData.has_joker_slot_available()
	if no_slot:
		card.buy_button.text = "Slots full"
		card.buy_button.disabled = true
	elif RunData.gold < offer.cost:
		card.buy_button.text = "Buy"
		card.buy_button.disabled = true
	else:
		card.buy_button.text = "Buy"
		card.buy_button.disabled = false


func _category_label(offer: Dictionary) -> String:
	if offer.get("is_joker", false):
		return "Joker — %s" % Jokers.category_tag(offer.get("category", ""))
	match offer.get("category", ""):
		"permanent": return "Permanent modifier"
		"consumable": return "Consumable"
		"instant": return "One-time effect"
	return offer.get("category", "")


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
	if offer.get("is_joker", false) and not RunData.has_joker_slot_available():
		status_label.text = "Joker slots full."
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
	current_offers = _roll_offers(NUM_OFFERS)
	status_label.text = "Rerolled."
	_refresh_all()


func _on_next_round_pressed() -> void:
	RunData.advance_round()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


# --- Joker slot HUD ---------------------------------------------------------
# Mirrors Main.gd's joker HUD so the player can inspect / sell jokers in the
# shop. Functions kept near-verbatim copies of Main.gd's so behaviour (hover
# sticky zone, tooltip positioning, sell-for-gold) stays identical between
# the two scenes.

# Update each of the 5 joker slot panels to match RunData.joker_slots.
# Filled slots show the joker name + short category tag; empty slots show "—".
func _refresh_joker_slots() -> void:
	jokers_header.text = "Jokers (%d/%d)" % [
		RunData.joker_slots.size(), RunData.JOKER_SLOT_LIMIT,
	]
	for i in range(RunData.JOKER_SLOT_LIMIT):
		var slot: Panel = joker_slots_root.get_node("Slot%d" % (i + 1)) as Panel
		var name_label: Label = slot.get_node("NameLabel") as Label
		var cat_label: Label = slot.get_node("CategoryLabel") as Label
		if i < RunData.joker_slots.size():
			var joker: Dictionary = Jokers.by_id(RunData.joker_slots[i])
			name_label.text = str(joker.get("name", "?"))
			cat_label.text = Jokers.category_tag(joker.get("category", ""))
			slot.modulate = _joker_slot_tint(joker.get("category", ""))
		else:
			name_label.text = "—"
			cat_label.text = ""
			slot.modulate = Color(0.55, 0.58, 0.68, 1)


func _joker_slot_tint(category: String) -> Color:
	match category:
		"on_match":           return Color(0.85, 0.95, 0.75, 1)
		"shape_4":            return Color(0.80, 0.90, 1.00, 1)
		"shape_5":            return Color(0.95, 0.80, 1.00, 1)
		"shape_intersection": return Color(0.95, 0.90, 0.70, 1)
		"shape_square":       return Color(0.95, 0.75, 0.75, 1)
		"passive":            return Color(0.80, 0.95, 0.95, 1)
	return Color(1, 1, 1, 1)


# --- Joker tooltip & selling ------------------------------------------------

# Mirrors Main._update_joker_tooltip(). Tooltip stays up while the mouse is
# inside the slot rect, the tooltip rect, or the bridge between them, so the
# sell button remains reachable on the path from slot → tooltip.
func _update_joker_tooltip() -> void:
	var mouse_pos: Vector2 = get_viewport().get_mouse_position()
	var hovered_slot: int = -1
	for i in range(RunData.joker_slots.size()):
		var slot: Control = joker_slots_root.get_node("Slot%d" % (i + 1)) as Control
		if slot.get_global_rect().has_point(mouse_pos):
			hovered_slot = i
			break

	var sticky: bool = _mouse_in_joker_sticky_zone(mouse_pos)

	if hovered_slot != -1:
		if hovered_slot != _joker_tooltip_index:
			_joker_tooltip_index = hovered_slot
			_show_joker_tooltip(hovered_slot)
	elif sticky:
		pass  # still interacting with the current tooltip
	else:
		if _joker_tooltip_index != -1:
			_hide_joker_tooltip()


func _mouse_in_joker_sticky_zone(mouse_pos: Vector2) -> bool:
	if not joker_tooltip.visible:
		return false
	if _joker_tooltip_index < 0 or _joker_tooltip_index >= RunData.joker_slots.size():
		return false
	var slot: Control = joker_slots_root.get_node("Slot%d" % (_joker_tooltip_index + 1)) as Control
	var slot_rect: Rect2 = slot.get_global_rect()
	var tooltip_rect: Rect2 = joker_tooltip.get_global_rect()
	var pad: float = 6.0
	if slot_rect.grow(pad).has_point(mouse_pos):
		return true
	if tooltip_rect.grow(pad).has_point(mouse_pos):
		return true
	# Bridge: vertical gap between slot and tooltip on their shared horizontal
	# extent, so the mouse path between them doesn't dismiss the tooltip.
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
	joker_tooltip_name.text = str(joker.get("name", "?"))
	joker_tooltip_category.text = Jokers.category_tag(joker.get("category", ""))
	joker_tooltip_desc.text = str(joker.get("description", ""))
	joker_sell_button.text = "Sell (%dg)" % int(joker.get("sell_price", 0))
	_joker_tooltip_index = slot_index
	_resize_joker_tooltip()
	_position_joker_tooltip(slot_index)
	joker_tooltip.show()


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
	# Shop joker strip sits near the top of the screen, so prefer placing the
	# tooltip BELOW the slot. Falls back to above if it would clip the bottom.
	var slot: Control = joker_slots_root.get_node("Slot%d" % (slot_index + 1)) as Control
	var slot_rect: Rect2 = slot.get_global_rect()
	var viewport_size: Vector2 = get_viewport().get_visible_rect().size
	var tooltip_size: Vector2 = joker_tooltip.size
	var pos: Vector2 = Vector2(
		slot_rect.position.x + slot_rect.size.x * 0.5 - tooltip_size.x * 0.5,
		slot_rect.position.y + slot_rect.size.y + 8.0,
	)
	if pos.y + tooltip_size.y > viewport_size.y - 8.0:
		pos.y = slot_rect.position.y - tooltip_size.y - 8.0
	pos.x = clamp(pos.x, 8.0, viewport_size.x - tooltip_size.x - 8.0)
	pos.y = clamp(pos.y, 8.0, viewport_size.y - tooltip_size.y - 8.0)
	joker_tooltip.position = pos


func _hide_joker_tooltip() -> void:
	joker_tooltip.hide()
	_joker_tooltip_index = -1


func _on_joker_sell_pressed() -> void:
	if _joker_tooltip_index < 0 or _joker_tooltip_index >= RunData.joker_slots.size():
		return
	var joker: Dictionary = Jokers.by_id(RunData.joker_slots[_joker_tooltip_index])
	var refund: int = RunData.sell_joker_at(_joker_tooltip_index)
	status_label.text = "Sold %s — +%d gold." % [joker.get("name", "joker"), refund]
	_hide_joker_tooltip()
	# Full refresh: gold label, items summary, joker slots, and buy buttons
	# (since selling may re-enable joker purchases — slots freed, gold changed).
	_refresh_all()

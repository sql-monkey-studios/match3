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

const REROLL_BASE_COST: int = 5
const REROLL_COST_INCREMENT: int = 2
const NUM_OFFERS: int = 3

# Array of dictionaries from Items.catalog() + Jokers.catalog(). Empty slots
# (after purchase) are stored as {} so indices stay stable across buys.
var current_offers: Array = []
# Tracks how many times the player has rerolled this shop visit.
# Resets to 0 on _ready (each new shop visit). Cost = BASE + count * INCREMENT.
var _reroll_count: int = 0
# Voucher offered after a boss round win. {} if not a boss shop or already taken.
var current_voucher_offer: Dictionary = {}
# Whether this shop is a post-boss shop (drives voucher card visibility + layout).
var _is_boss_shop: bool = false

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
@onready var quit_button: Button = $QuitButton
@onready var debug_menu_button: Button = $DebugMenuButton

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
@onready var voucher_card_panel: Panel = $VoucherCard
var _voucher_card: Dictionary = {}  # populated after ready


func _ready() -> void:
	randomize()
	_voucher_card = _card_refs(voucher_card_panel)
	for i in range(cards.size()):
		# bind(i) produces a Callable that pre-supplies the index, so we don't
		# have to worry about lambda-capture semantics in a loop.
		cards[i].buy_button.pressed.connect(_on_buy_pressed.bind(i))
	_voucher_card.buy_button.pressed.connect(_on_voucher_buy_pressed)
	reroll_button.pressed.connect(_on_reroll_pressed)
	next_round_button.pressed.connect(_on_next_round_pressed)
	joker_sell_button.pressed.connect(_on_joker_sell_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	debug_menu_button.pressed.connect(_on_debug_menu_pressed)
	debug_menu_button.visible = RunData.DEBUG_MENU_ENABLED
	joker_tooltip.hide()
	_is_boss_shop = RunData.is_boss_round()
	var saved_shop: Dictionary = RunData.get_shop_state()
	if not saved_shop.is_empty():
		_reroll_count = int(saved_shop.get("reroll_count", 0))
		var offer_ids: Array = Array(saved_shop.get("offer_ids", []))
		var offer_mods: Array = Array(saved_shop.get("offer_modifiers", []))
		current_offers = []
		for i in range(offer_ids.size()):
			var offer: Dictionary = _offer_from_id(str(offer_ids[i]))
			# Re-apply persisted negative modifier so cost/sell_price/flags match
			# what the player saw before the save.
			if i < offer_mods.size() and offer_mods[i] is Dictionary \
					and bool((offer_mods[i] as Dictionary).get("is_negative", false)):
				_apply_negative_modifier(offer)
			current_offers.append(offer)
		while current_offers.size() < NUM_OFFERS:
			current_offers.append({})
		var vid: String = str(saved_shop.get("voucher_offer_id", ""))
		current_voucher_offer = _voucher_from_id(vid)
	else:
		current_offers = _roll_offers(NUM_OFFERS)
		_roll_negative_offers(current_offers)
		if _is_boss_shop:
			var available: Array = Vouchers.available(RunData.purchased_vouchers)
			if not available.is_empty():
				available.shuffle()
				current_voucher_offer = available[0]
	if _is_boss_shop:
		_apply_boss_layout()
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


# --- Save / restore ---------------------------------------------------------

# Writes current offers (as IDs) and reroll count into RunData then saves.
# Call this instead of bare RunData.save_game("shop") anywhere in Shop.
func _save_shop_state() -> void:
	var offer_ids: Array = []
	var offer_mods: Array = []
	for offer in current_offers:
		offer_ids.append(offer.get("id", ""))
		# Only persist modifier flags we care to restore (avoids leaking
		# unrelated keys into the save file).
		var mod: Dictionary = {}
		if offer.get("is_negative", false):
			mod["is_negative"] = true
		offer_mods.append(mod)
	RunData.set_shop_state(offer_ids, _reroll_count, current_voucher_offer.get("id", ""), offer_mods)
	RunData.save_game("shop")


func _voucher_from_id(id: String) -> Dictionary:
	if id == "":
		return {}
	return Vouchers.by_id(id)


# Shifts the 3 item cards left to make room for the VoucherCard on the right.
# Boss shop layout: cards at x=50, 340, 630 (280px wide) + VoucherCard at 920.
func _apply_boss_layout() -> void:
	var new_lefts: Array = [50.0, 340.0, 630.0]
	for i in range(cards.size()):
		var panel: Panel = cards[i].root
		var w: float = panel.offset_right - panel.offset_left
		panel.offset_left = new_lefts[i]
		panel.offset_right = new_lefts[i] + w
	voucher_card_panel.offset_left = 920.0
	voucher_card_panel.offset_right = 1200.0
	voucher_card_panel.show()


# Looks up a full item/joker dict by id. Returns {} for sold slots (empty id)
# or any id that no longer exists in the catalog. Always returns a fresh
# duplicate — offers may be mutated downstream (negative modifier).
func _offer_from_id(id: String) -> Dictionary:
	if id == "":
		return {}
	var item: Dictionary = Items.by_id(id)
	if not item.is_empty():
		return item.duplicate(true)
	var joker: Dictionary = Jokers.by_id(id)
	if joker.is_empty():
		return {}
	return joker.duplicate(true)


# --- Pool & weighted random -------------------------------------------------

# Returns the combined item + joker pool. Jokers the player already owns are
# excluded — duplicates aren't a design goal right now, so no point offering
# something you can't stack. Each entry is a fresh duplicate of the cached
# catalog dict so downstream offer mutation (negative modifier) doesn't
# pollute the static cache.
func _combined_pool() -> Array:
	var pool: Array = []
	for item in Items.catalog():
		pool.append(item.duplicate(true))
	var owned: Dictionary = {}
	for jid in RunData.joker_slots:
		owned[jid] = true
	for j in Jokers.catalog():
		if owned.has(j.id):
			continue
		pool.append(j.duplicate(true))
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


# --- Negative joker modifier ------------------------------------------------

# Roll the per-joker NEGATIVE chance across the given offer list. Mutates each
# offer dict in place so the rest of the shop code reads inflated cost/flags
# without further changes. Items (non-jokers) are skipped.
func _roll_negative_offers(offers: Array) -> void:
	for offer in offers:
		if offer.is_empty() or not offer.get("is_joker", false):
			continue
		if randf() < RunData.NEGATIVE_OFFER_CHANCE:
			_apply_negative_modifier(offer)


# Mutates an offer dict to apply the Negative modifier: marks the flag,
# multiplies cost (and the catalog-derived sell_price so it scales when sold).
func _apply_negative_modifier(offer: Dictionary) -> void:
	if offer.get("is_negative", false):
		return
	offer["is_negative"] = true
	var mult: float = RunData.NEGATIVE_COST_MULT
	offer["cost"] = int(round(float(offer.get("cost", 0)) * mult))
	offer["sell_price"] = int(round(float(offer.get("sell_price", 0)) * mult))


# --- UI refresh -------------------------------------------------------------

func _refresh_all() -> void:
	gold_label.text = "Gold: %d" % RunData.gold
	var ante: int = RunData.get_ante()
	var ria: int = RunData.get_round_in_ante()
	if _is_boss_shop:
		subtitle.text = "Ante %d · Round %d/%d (Boss) cleared! Choose a voucher, then prepare for the next ante." % [
			ante, ria, RunData.ROUNDS_PER_ANTE,
		]
	else:
		subtitle.text = "Ante %d · Round %d/%d complete. Prepare for Round %d." % [
			ante, ria, RunData.ROUNDS_PER_ANTE, ria + 1,
		]
	_refresh_items_label()
	_refresh_joker_slots()
	_refresh_reroll_button()
	next_round_button.text = "Start Round %d" % (RunData.round_number + 1)
	for i in range(cards.size()):
		_refresh_card(i)
	if _is_boss_shop:
		_refresh_voucher_card()


func _refresh_items_label() -> void:
	var counts: Dictionary = {}
	for id in RunData.permanent_items:
		counts[id] = counts.get(id, 0) + 1

	# Shape multiplier entries collected separately so they can be sorted
	# highest-to-lowest multiplier before display.
	var shape_entries: Array = []
	var other_lines: Array = []

	for id in counts.keys():
		var item: Dictionary = Items.by_id(id)
		var effect: String = item.get("effect", "")
		var c: int = counts[id]
		if effect == "shape_multiplier":
			var tile_type: int = item.get("tile_type", -1)
			var symbol: String = GameUI.shape_symbol(tile_type)
			var hex: String = GameUI.shape_color_hex(tile_type)
			var mult: float = 1.0 + float(c) * 0.25
			shape_entries.append({
				"mult": mult,
				"text": "[font_size=22][color=%s]%s[/color][/font_size] ×%.2f" % [hex, symbol, mult],
			})
		elif effect == "cascade_multiplier":
			var increment: float = float(c) * 0.25
			other_lines.append("[color=#aaddff]Cascade[/color] +%.2f×/chain" % increment)
		else:
			other_lines.append(item.get("name", id))

	# Sort shape boosts: highest multiplier on top.
	shape_entries.sort_custom(func(a, b): return a.mult > b.mult)

	var lines: Array = []
	for entry in shape_entries:
		lines.append(entry.text)
	lines.append_array(other_lines)

	var consumables_count: int = RunData.count_consumable("score_burst")
	if consumables_count > 0:
		lines.append("[color=#ffdd55]Score Burst[/color] ×%d" % consumables_count)
	var cherry_count: int = RunData.count_consumable("cherry_pick")
	if cherry_count > 0:
		lines.append("[color=#ff9977]Cherry Pick[/color] ×%d" % cherry_count)
	var super_cherry_count: int = RunData.count_consumable("super_cherry_pick")
	if super_cherry_count > 0:
		lines.append("[color=#ff5533]Super Cherry Pick[/color] ×%d" % super_cherry_count)
	if RunData.pending_banked_swaps > 0:
		lines.append("[color=#aaddff]Banked Swaps (pending): %d[/color]" % RunData.pending_banked_swaps)

	# Jokers intentionally omitted here — the JokerSlots HUD below replaces the
	# old inline jokers line. Keeping both would be redundant.

	if lines.is_empty():
		items_label.text = "[color=#6677aa]Items:\n(none yet)[/color]"
	else:
		items_label.text = "[color=#6677aa]Items:[/color]\n" + "\n".join(lines)


func _current_reroll_cost() -> int:
	var base: int = REROLL_BASE_COST + _reroll_count * REROLL_COST_INCREMENT
	if RunData.purchased_vouchers.has("half_price_rerolls"):
		return max(1, base / 2)
	return base


func _refresh_reroll_button() -> void:
	var cost: int = _current_reroll_cost()
	reroll_button.text = "Reroll (%dg)" % cost
	reroll_button.disabled = RunData.gold < cost


func _refresh_card(i: int) -> void:
	var card: Dictionary = cards[i]
	var offer: Dictionary = current_offers[i]
	if offer.is_empty():
		_apply_card_border(card.root, "sold")
		card.name_label.text = "[center]—[/center]"
		card.type_label.text = ""
		card.desc_label.text = "[center]Sold out.[/center]"
		card.cost_label.text = ""
		card.buy_button.text = "Sold"
		card.buy_button.disabled = true
		return

	_apply_card_border(card.root, offer.get("rarity", "common"))

	var is_joker: bool = offer.get("is_joker", false)
	var effect: String = offer.get("effect", "")
	var rarity: String = offer.get("rarity", "common")
	var rarity_hex: String = _rarity_hex(rarity)
	var rarity_name: String = Jokers.rarity_label(rarity)
	var is_negative: bool = offer.get("is_negative", false)
	var rarity_line: String = "\n[center][font_size=12][color=%s]%s[/color][/font_size][/center]" % [rarity_hex, rarity_name]
	if is_negative:
		# Negative badge above rarity. Color matches the joker slot tint used in HUD.
		rarity_line = "\n[center][font_size=12][color=#c87df0][b]NEGATIVE[/b][/color][/font_size][/center]" + rarity_line
	if not is_joker and effect == "shape_multiplier":
		var tile_type: int = offer.get("tile_type", -1)
		var symbol: String = GameUI.shape_symbol(tile_type)
		var hex: String = GameUI.shape_color_hex(tile_type)
		card.name_label.text = "[center][font_size=38][color=%s]%s[/color][/font_size]  [font_size=18]Boost[/font_size][/center]%s" % [hex, symbol, rarity_line]
		card.desc_label.text = "[center][font_size=22][color=%s]%s[/color][/font_size] matches score [b]+0.25×[/b] per copy.\n(Stacks: ×1.25, ×1.50, ×1.75, ...)[/center]" % [hex, symbol]
	else:
		card.name_label.text = "[center]%s[/center]%s" % [offer.name, rarity_line]
		var desc_text: String = offer.description
		if is_negative:
			desc_text += "\n\n[color=#c87df0][b]Negative:[/b] does not count against your joker slot limit.[/color]"
		card.desc_label.text = "[center]%s[/center]" % desc_text

	card.type_label.text = _category_label(offer)
	card.cost_label.text = "%dg" % offer.cost

	# Jokers require an open slot; disable the buy button if full. Negative
	# jokers don't take a slot, so they ignore the fullness check entirely.
	var no_slot: bool = is_joker and not is_negative and not RunData.has_joker_slot_available()
	if no_slot:
		card.buy_button.text = "Slots full"
		card.buy_button.disabled = true
	elif RunData.gold < offer.cost:
		card.buy_button.text = "Buy"
		card.buy_button.disabled = true
	else:
		card.buy_button.text = "Buy"
		card.buy_button.disabled = false




func _rarity_hex(rarity: String) -> String:
	match rarity:
		"uncommon": return "#429ae0"
		"rare":     return "#deb020"
	return "#8a8fa0"  # common


func _apply_card_border(card_root: Panel, rarity: String) -> void:
	# Duplicate the inherited stylebox so we only affect this card's instance.
	var base = card_root.get_theme_stylebox("panel")
	var style: StyleBoxFlat
	if base is StyleBoxFlat:
		style = base.duplicate() as StyleBoxFlat
	else:
		style = StyleBoxFlat.new()
		style.bg_color = Color(0.17, 0.19, 0.25, 1)
		style.corner_radius_top_left     = 4
		style.corner_radius_top_right    = 4
		style.corner_radius_bottom_left  = 4
		style.corner_radius_bottom_right = 4
	style.border_width_left   = 3
	style.border_width_right  = 3
	style.border_width_top    = 3
	style.border_width_bottom = 3
	style.border_color = GameUI.rarity_color(rarity)
	card_root.add_theme_stylebox_override("panel", style)


func _refresh_voucher_card() -> void:
	if current_voucher_offer.is_empty():
		_apply_card_border(voucher_card_panel, "sold")
		_voucher_card.name_label.text = "[center]—[/center]"
		_voucher_card.type_label.text = ""
		_voucher_card.desc_label.text = "[center]Already taken.[/center]"
		_voucher_card.cost_label.text = ""
		_voucher_card.buy_button.text = "Taken"
		_voucher_card.buy_button.disabled = true
		return
	_apply_card_border(voucher_card_panel, "rare")
	_voucher_card.name_label.text = "[center]%s[/center]\n[center][font_size=12][color=#deb020]Run-long Upgrade[/color][/font_size][/center]" % current_voucher_offer.get("name", "Voucher")
	_voucher_card.type_label.text = "Voucher"
	_voucher_card.desc_label.text = "[center]%s[/center]" % current_voucher_offer.get("description", "")
	_voucher_card.cost_label.text = "Free"
	_voucher_card.buy_button.text = "Take"
	_voucher_card.buy_button.disabled = false


func _category_label(offer: Dictionary) -> String:
	if offer.get("is_joker", false):
		return "Joker — %s" % Jokers.category_tag(offer.get("category", ""))
	match offer.get("category", ""):
		"permanent": return "Permanent modifier"
		"consumable": return "Consumable"
		"instant": return "One-time effect"
	return offer.get("category", "")




# --- Actions ----------------------------------------------------------------

func _on_buy_pressed(i: int) -> void:
	var offer: Dictionary = current_offers[i]
	if offer.is_empty():
		return
	# Negative jokers don't occupy a slot, so they're always buyable regardless
	# of slot fullness. Non-negative jokers fall back to the normal slot check.
	if offer.get("is_joker", false) and not offer.get("is_negative", false) \
			and not RunData.has_joker_slot_available():
		status_label.text = "Joker slots full."
		return
	if not RunData.spend_gold(offer.cost):
		status_label.text = "Not enough gold."
		return
	var ok: bool = RunData.apply_purchase(offer)
	if not ok:
		# Apply failed (e.g. joker slot race, missing id). Refund gold so it's
		# never silently lost. Error was already logged by apply_purchase.
		RunData.add_gold(offer.cost)
		status_label.text = "Purchase failed — gold refunded. Check Output for details."
		_refresh_all()
		return
	current_offers[i] = {}  # mark slot as sold
	status_label.text = "Purchased: %s" % offer.get("name", "item")
	_save_shop_state()
	_refresh_all()


func _on_voucher_buy_pressed() -> void:
	if current_voucher_offer.is_empty():
		return
	var ok: bool = RunData.apply_purchase(current_voucher_offer)
	if not ok:
		status_label.text = "Voucher failed — check Output."
		return
	status_label.text = "Voucher taken: %s" % current_voucher_offer.get("name", "")
	current_voucher_offer = {}
	_save_shop_state()
	_refresh_all()


func _on_reroll_pressed() -> void:
	var cost: int = _current_reroll_cost()
	if not RunData.spend_gold(cost):
		status_label.text = "Not enough gold to reroll."
		return
	_reroll_count += 1
	current_offers = _roll_offers(NUM_OFFERS)
	_roll_negative_offers(current_offers)
	status_label.text = "Rerolled."
	_save_shop_state()
	_refresh_all()


func _on_next_round_pressed() -> void:
	RunData.advance_round()
	# Save after advancing so the round counter is correct if the player quits
	# before Main._ready() fires its own save.
	RunData.save_game("main")
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _on_debug_menu_pressed() -> void:
	_save_shop_state()
	DebugMenu.caller = "shop"
	get_tree().change_scene_to_file("res://scenes/DebugMenu.tscn")


func _on_quit_pressed() -> void:
	_save_shop_state()
	get_tree().change_scene_to_file("res://scenes/StartMenu.tscn")


# --- Joker slot HUD ---------------------------------------------------------
# Mirrors Main.gd's joker HUD so the player can inspect / sell jokers in the
# shop. Functions kept near-verbatim copies of Main.gd's so behaviour (hover
# sticky zone, tooltip positioning, sell-for-gold) stays identical between
# the two scenes.

# Update joker slot panels to match RunData.joker_slots.
# Filled slots show the joker name + short category tag; empty slots show "—".
# All slots stay on one row at full 60px width, centered within the container.
func _refresh_joker_slots() -> void:
	var effective_limit: int = RunData.JOKER_SLOT_LIMIT + RunData.bonus_joker_slots
	jokers_header.text = "Jokers (%d/%d)" % [RunData.joker_slots.size(), effective_limit]
	# Center the group: container is 316px wide, slots are 60px with 4px gaps.
	var total_w: float = effective_limit * 60.0 + (effective_limit - 1) * 4.0
	var start_x: float = (316.0 - total_w) / 2.0
	for i in range(effective_limit):
		var slot: Panel = _ensure_joker_slot(i, start_x)
		var name_label: Label = slot.get_node("NameLabel") as Label
		var cat_label: Label = slot.get_node("CategoryLabel") as Label
		if i < RunData.joker_slots.size():
			var jid: String = RunData.joker_slots[i]
			var joker: Dictionary = Jokers.by_id(jid)
			var negative: bool = RunData.is_joker_negative(jid)
			var raw_name: String = str(joker.get("name", "?"))
			name_label.text = ("★ " + raw_name) if negative else raw_name
			name_label.add_theme_font_size_override("font_size", Jokers.slot_font_size_for(raw_name))
			cat_label.text = Jokers.category_tag(joker.get("category", ""))
			slot.modulate = _joker_slot_tint(joker.get("category", ""))
			_apply_card_border(slot, joker.get("rarity", "common"))
			if negative:
				_paint_negative_border(slot)
		else:
			name_label.text = "—"
			cat_label.text = ""
			slot.modulate = Color(0.55, 0.58, 0.68, 1)
			_apply_card_border(slot, "sold")


func _ensure_joker_slot(index: int, start_x: float) -> Panel:
	var slot_name: String = "Slot%d" % (index + 1)
	var slot: Panel = joker_slots_root.get_node_or_null(slot_name) as Panel
	if slot == null:
		var template: Panel = joker_slots_root.get_node("Slot1") as Panel
		slot = template.duplicate() as Panel
		slot.name = slot_name
		joker_slots_root.add_child(slot)
	var x: float = start_x + index * 64.0
	slot.offset_left = x
	slot.offset_right = x + 60.0
	slot.offset_top = 0.0
	slot.offset_bottom = 110.0
	(slot.get_node("NameLabel") as Label).offset_right = 58.0
	(slot.get_node("CategoryLabel") as Label).offset_right = 58.0
	return slot


# Override the existing border with a magenta hue to mark negative jokers in
# the slot HUD. Run AFTER _apply_card_border so it wins.
func _paint_negative_border(panel: Panel) -> void:
	var base = panel.get_theme_stylebox("panel")
	if not (base is StyleBoxFlat):
		return
	var style: StyleBoxFlat = (base as StyleBoxFlat).duplicate() as StyleBoxFlat
	style.border_color = Color("#c87df0")
	panel.add_theme_stylebox_override("panel", style)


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
		var slot: Control = joker_slots_root.get_node_or_null("Slot%d" % (i + 1)) as Control
		if slot == null:
			break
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
	var slot: Control = joker_slots_root.get_node_or_null("Slot%d" % (_joker_tooltip_index + 1)) as Control
	if slot == null:
		return false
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
	var negative: bool = RunData.is_joker_negative(jid)
	joker_tooltip_name.text = ("★ " + str(joker.get("name", "?"))) if negative else str(joker.get("name", "?"))
	joker_tooltip_category.text = ("Negative · " + Jokers.category_tag(joker.get("category", ""))) if negative \
			else Jokers.category_tag(joker.get("category", ""))
	var desc: String = str(joker.get("description", ""))
	if negative:
		desc += "\n\nNegative — does not count against your joker slot limit."
	joker_tooltip_desc.text = desc
	joker_sell_button.text = "Sell (%dg)" % RunData.get_joker_sell_price(jid)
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
	var slot: Control = joker_slots_root.get_node_or_null("Slot%d" % (slot_index + 1)) as Control
	if slot == null:
		return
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

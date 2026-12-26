extends Control

# Shop scene shown between rounds. Reads gold + run state from the RunData
# singleton, presents 3 randomly-selected offers (4 with the Wider Selection
# voucher) from the combined Items + Jokers pool. Player can:
#   - Buy any they can afford (jokers require an open joker slot)
#   - Reroll all offers for 5 gold
#   - Skip to the next round at any time
#
# On "Start Next Round" → RunData.advance_round() → change scene to Main.
#
# Selection is WEIGHTED (not uniform): each entry has a `weight` field
# inversely proportional to its cost. Cheap items/jokers appear more often,
# expensive ones are rare. Jokers and regular items share one pool.
#
# The offering is generated on _ready and held in `current_offers` so that
# buying a single item doesn't reshuffle the others.

const REROLL_BASE_COST: int = 5
const REROLL_COST_INCREMENT: int = 2
const NUM_OFFERS: int = 3   # base shop; RunData.effective_shop_offer_count() is the live count
# Card row geometry (x of the first card, gap between cards, right edge of the
# row's last card, width of a card in the 3-card shop). Wider Selection fits a
# fourth card by narrowing all of them; see card_slots().
const CARD_ROW_LEFT: float = 50.0
const CARD_ROW_RIGHT: float = 1200.0
const CARD_GAP_3: float = 10.0
const CARD_WIDTH_3: float = 280.0
const CARD_BUY_WIDTH: float = 200.0
# Narrow (4-card) layout: wider text margins and a taller description area, so the
# longest joker texts still fit; _fit_desc may also go down to NARROW_MIN_FONT.
const NARROW_DESC_MARGIN: float = 8.0
const NARROW_MIN_FONT: int = 9

# Array of dictionaries from Items.catalog() + Jokers.catalog(). Empty slots
# (after purchase) are stored as {} so indices stay stable across buys.
var current_offers: Array = []
# Tracks how many times the player has rerolled this shop visit.
# Resets to 0 on _ready (each new shop visit). Cost = BASE + count * INCREMENT.
var _reroll_count: int = 0
# Voucher offered for the current ante (read from RunData.ante_voucher_id).
# {} if the player already bought it this run, or all vouchers are purchased.
var current_voucher_offer: Dictionary = {}
# Whether this shop is a post-boss shop. Drives the subtitle wording only —
# the voucher card is now shown in every shop, not just boss shops.
var _is_boss_shop: bool = false

# Joker slot HUD + tooltip + sell flow lives in JokerHud (constructed in
# _ready). Shop has no live-math suffix; the sell callback refreshes the
# whole shop so freed-up slots re-enable joker buy buttons.
var _joker_hud: JokerHud

# Glossary modal layer — null when closed. Built programmatically; lives on
# its own CanvasLayer (see GameUI.open_text_modal).
var _glossary_layer: CanvasLayer = null

# Boss preview banner + Crystal Ball reroll button (#93). Built in code so the
# scene file stays untouched; refreshed from RunData in _refresh_boss_preview.
var _boss_banner: RichTextLabel = null
const BOSS_BANNER_FONT_SIZES: Array = [14, 13, 12, 11]
const BOSS_BANNER_LEFT: float = 24.0
const BOSS_BANNER_MAX_RIGHT: float = 470.0
const BOSS_BANNER_GAP: float = 8.0       # clear space between banner text and the joker row
const JOKER_ROW_LEFT: float = 482.0      # JokerSlots container left edge in Shop.tscn
var _boss_reroll_button: Button = null

# Upgrades row (#259): up to Upgrades.ROW_SIZE upgrade ids for this visit,
# rolled and rerolled with the offers and saved in the shop state. Upgrades
# stack, so buying one keeps its panel and raises its price. Built in code
# under the item cards (_build_upgrade_row).
var current_upgrade_ids: Array = []
var _upgrade_header: Label = null
var _upgrade_cards: Array = []   # [{root, name_label, desc_label, status_label, cost_label, buy_button}]
const UPGRADE_HEADER_TOP: float = 596.0
const UPGRADE_ROW_TOP: float = 616.0
const UPGRADE_ROW_BOTTOM: float = 732.0   # the Feedback button starts right below

@onready var gold_label: Label = $GoldLabel
var _shown_gold: int = -1   # to notice income (-1: none yet)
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
	_card_refs($Card4),
]
@onready var voucher_card_panel: Panel = $VoucherCard
var _voucher_card: Dictionary = {}  # populated after ready


func _ready() -> void:
	add_child(AeroBackdrop.new())
	randomize()
	_voucher_card = _card_refs(voucher_card_panel)
	for i in range(cards.size()):
		# bind(i) produces a Callable that pre-supplies the index, so we don't
		# have to worry about lambda-capture semantics in a loop.
		cards[i].buy_button.pressed.connect(_on_buy_pressed.bind(i))
	_voucher_card.buy_button.pressed.connect(_on_voucher_buy_pressed)
	reroll_button.pressed.connect(_on_reroll_pressed)
	next_round_button.pressed.connect(_on_next_round_pressed)
	quit_button.pressed.connect(_on_quit_pressed)
	debug_menu_button.pressed.connect(_on_debug_menu_pressed)
	debug_menu_button.visible = RunData.DEBUG_MENU_ENABLED
	_build_glossary_button()
	_build_boss_preview()
	_build_upgrade_row()
	move_child(joker_tooltip, -1)   # draw the tooltip over the upgrade panels
	_joker_hud = JokerHud.new(
		joker_slots_root, jokers_header, joker_tooltip,
		joker_tooltip_name, joker_tooltip_category, joker_tooltip_desc,
		joker_sell_button, get_viewport(),
		JokerHud.LAYOUT_ROW_CENTERED, JokerHud.PREFER_BELOW,
	)
	_joker_hud.set_on_sold(_on_joker_sold)
	_joker_hud.set_on_reordered(func() -> void:   # drag-to-reorder (#139)
		_save_shop_state()
		_refresh_all())   # a moved Mirror can change what another copy adds (#285)
	_is_boss_shop = RunData.is_boss_round()
	var saved_shop: Dictionary = RunData.get_shop_state()
	var padded: bool = false
	if not saved_shop.is_empty():
		_reroll_count = int(saved_shop.get("reroll_count", 0))
		var offer_ids: Array = Array(saved_shop.get("offer_ids", []))
		var offer_mods: Array = Array(saved_shop.get("offer_modifiers", []))
		current_offers = []
		for i in range(offer_ids.size()):
			var offer: Dictionary = _offer_from_id(str(offer_ids[i]))
			# Re-apply persisted negative modifier so cost/sell_price/flags match
			# what the player saw before the save.
			var mod: Dictionary = offer_mods[i] if i < offer_mods.size() and offer_mods[i] is Dictionary else {}
			if bool(mod.get("is_negative", false)):
				_apply_negative_modifier(offer)
			if _restore_printed_color(offer, mod.get("printed_color")):
				padded = true   # rolled now: saved below, like a padded slot
			current_offers.append(offer)
		# Saved before Wider Selection was bought: the new slot gets a fresh
		# offer (a sold-out look would be wrong); saved below so a reload
		# cannot reroll it.
		padded = _fill_offer_slots() or padded
		if saved_shop.get("upgrade_ids") is Array:
			current_upgrade_ids = []
			for uid in saved_shop.upgrade_ids:
				if not Upgrades.by_id(str(uid)).is_empty():
					current_upgrade_ids.append(str(uid))
		else:
			# A shop saved before the Upgrades row existed (or with a malformed
			# upgrade_ids): roll it once now.
			current_upgrade_ids = Upgrades.roll_row()
			_save_shop_state()
	else:
		current_offers = _roll_offers(RunData.effective_shop_offer_count())
		_roll_negative_offers(current_offers)
		_roll_printed_colors(current_offers)
		current_upgrade_ids = Upgrades.roll_row()
		# Persist the fresh roll so quit + Continue can't reroll it for free.
		_save_shop_state()
	if padded or RunData.voucher_rolled_on_load:
		RunData.voucher_rolled_on_load = false
		_save_shop_state()
	# Voucher offer is sourced from RunData (per-ante) every shop, not from
	# saved shop state. If it's already been purchased this ante, treat as empty.
	var ante_vid: String = RunData.ante_voucher_id
	if ante_vid != "" and not RunData.purchased_vouchers.has(ante_vid):
		current_voucher_offer = Vouchers.by_id(ante_vid)
	else:
		current_voucher_offer = {}
	_apply_voucher_layout()
	_refresh_all()
	PlaytestBoot.shop_ready(self)   # playtest shot=: screenshot and quit


# Runs every frame so the joker tooltip hover + sticky logic stays responsive.
func _process(_delta: float) -> void:
	_joker_hud.update_tooltip()
	_update_upgrade_hover(get_viewport().get_mouse_position())


# Gathers the child nodes we care about for a single card Panel so we can
# treat all the cards uniformly in a loop.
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
		if offer.has("printed_color"):
			mod["printed_color"] = offer["printed_color"]
		offer_mods.append(mod)
	RunData.set_shop_state(offer_ids, _reroll_count, offer_mods, current_upgrade_ids)
	RunData.save_game("shop")


# Cards shown: the 3 base cards, or one per offer up to the 4 Card panels
# (Wider Selection). A short offer list never hides a base card: it shows
# "Sold out" instead.
func _shown_card_count() -> int:
	return clampi(current_offers.size(), NUM_OFFERS, cards.size())


# Left edge and width (Vector2(x, width)) of each item card plus the voucher
# card last, for `count` item cards. 3 cards: 280 wide at 50/340/630, voucher at
# 920 (the original layout). 4 cards: all five 222 wide with a 10 px gap, so the
# row still ends at CARD_ROW_RIGHT and clears the screen edge.
static func card_slots(count: int) -> Array:
	var n: int = count + 1   # item cards + voucher card
	var w: float = CARD_WIDTH_3
	if count > NUM_OFFERS:
		w = floorf((CARD_ROW_RIGHT - CARD_ROW_LEFT - CARD_GAP_3 * (n - 1)) / n)
	var out: Array = []
	for i in range(n):
		out.append(Vector2(CARD_ROW_LEFT + i * (w + CARD_GAP_3), w))
	return out


# Shifts the item cards left to make room for the VoucherCard on the right.
# Applied to every shop (voucher card is permanent, refreshes per-ante). See
# card_slots() for the x positions; the 4th card is hidden unless it has an
# offer slot. All cards are shortened to 272..594 to make room for the Upgrades row.
func _apply_voucher_layout() -> void:
	var shown: int = _shown_card_count()
	var slots: Array = card_slots(shown)
	for i in range(cards.size()):
		var card: Dictionary = cards[i]
		(card.root as Panel).visible = i < shown
		if i < shown:
			_layout_card(card, slots[i].x, slots[i].y)
	_layout_card(_voucher_card, slots[shown].x, slots[shown].y)
	voucher_card_panel.show()
	for card in cards + [_voucher_card]:
		_compact_card(card)


# Places one card's panel at `left` with width `w` and stretches its text and
# button horizontally to match (the scene is authored for w = 280).
func _layout_card(card: Dictionary, left: float, w: float) -> void:
	var root: Panel = card.root
	root.offset_left = left
	root.offset_right = left + w
	for key in ["name_label", "type_label", "cost_label"]:
		_set_x(card[key], 12.0, w - 12.0)
	_set_x(card.desc_label, 16.0 if w >= CARD_WIDTH_3 else NARROW_DESC_MARGIN, (w - 16.0) if w >= CARD_WIDTH_3 else (w - NARROW_DESC_MARGIN))
	var margin: float = (w - CARD_BUY_WIDTH) / 2.0
	_set_x(card.buy_button, margin, w - margin)


static func _set_x(c: Control, left: float, right: float) -> void:
	c.offset_left = left
	c.offset_right = right


# Rolls offers into any slot the shop has room for and does not yet fill (the
# voucher bought in this shop, or a shop saved before it was bought). Existing
# offers, sold slots included, are left alone and not rerolled; the new offer
# never repeats one on display. True when a slot was added.
func _fill_offer_slots() -> bool:
	var added: bool = false
	while current_offers.size() < RunData.effective_shop_offer_count():
		var shown_ids: Array = []
		for o in current_offers:
			if not o.is_empty():
				shown_ids.append(o.get("id", ""))
		var extra: Array = _roll_offers(1, shown_ids)
		_roll_negative_offers(extra)
		_roll_printed_colors(extra)
		current_offers.append(extra[0] if not extra.is_empty() else {})
		added = true
	return added


# Card height 322 (was 440): the name block and type line move up a little,
# the description keeps ~6 lines, and the price and Buy button sit at the bottom.
func _compact_card(card: Dictionary) -> void:
	(card.root as Panel).offset_top = 272.0
	(card.root as Panel).offset_bottom = 594.0
	if _is_narrow(card):
		_set_rect(card.name_label, 4.0, 60.0)
		_set_rect(card.type_label, 60.0, 80.0)
		_set_rect(card.desc_label, 82.0, 240.0)
		_set_rect(card.cost_label, 240.0, 268.0)
		_set_rect(card.buy_button, 272.0, 312.0)
	else:
		_set_rect(card.name_label, 8.0, 66.0)
		_set_rect(card.type_label, 64.0, 86.0)
		_set_rect(card.desc_label, 90.0, 236.0)
		_set_rect(card.cost_label, 236.0, 266.0)
		_set_rect(card.buy_button, 270.0, 312.0)
	(card.cost_label as Label).add_theme_font_size_override("font_size", 22)


static func _is_narrow(card: Dictionary) -> bool:
	var root: Panel = card.root
	return root.offset_right - root.offset_left < CARD_WIDTH_3


# Font steps for a card description: the narrow (4-card) layout gets one more,
# smaller step.
static func _desc_sizes(card: Dictionary, sizes: Array) -> Array:
	return sizes + [NARROW_MIN_FONT] if _is_narrow(card) else sizes


# Shrink a card description's font (16, then 14, then 12 by default) until it
# fits the shorter card without a scrollbar.
static func _fit_desc(label: RichTextLabel, sizes: Array = [16, 14, 12]) -> void:
	for fs in sizes:
		label.add_theme_font_size_override("normal_font_size", fs)
		label.add_theme_font_size_override("bold_font_size", fs)
		if label.get_content_height() <= label.size.y:
			return


static func _set_rect(c: Control, top: float, bottom: float) -> void:
	c.offset_top = top
	c.offset_bottom = bottom


# Looks up a full item/joker dict by id. Returns {} for sold slots (empty id)
# or any id that no longer exists in the catalog. Always returns a fresh
# duplicate — offers may be mutated downstream (negative modifier).
func _offer_from_id(id: String) -> Dictionary:
	if id == "":
		return {}
	var item: Dictionary = Items.by_id(id)
	if not item.is_empty():
		var out: Dictionary = item.duplicate(true)
		_apply_shape_library_discount(out)
		_apply_bargain_hunter_discount(out)
		return out
	var joker: Dictionary = Jokers.by_id(id)
	if joker.is_empty():
		return {}
	var jout: Dictionary = joker.duplicate(true)
	_apply_bargain_hunter_discount(jout)
	return jout


# Shape Library: halve the cost of shape_multiplier / spawn_tilt items in-place.
func _apply_shape_library_discount(offer: Dictionary) -> void:
	if not RunData.purchased_vouchers.has(Vouchers.VOUCHER_SHAPE_LIBRARY):
		return
	var eff: String = offer.get("effect", "")
	if eff == "shape_multiplier" or eff == "spawn_tilt":
		offer["cost"] = int(offer.get("cost", 0)) / 2


# Bargain Hunter: 25% off non-voucher offers (items + jokers). Discounts
# the cost only — sell_price is computed from the catalog at sell time, so
# selling refunds the catalog price untouched by the voucher.
func _apply_bargain_hunter_discount(offer: Dictionary) -> void:
	if not RunData.purchased_vouchers.has(Vouchers.VOUCHER_BARGAIN_HUNTER):
		return
	offer["cost"] = int(float(offer.get("cost", 0)) * 0.75)


# --- Pool & weighted random -------------------------------------------------

# Returns the combined item + joker pool. A joker the player already owns stays in
# it only when another copy adds something (#285, RunData.can_offer_joker). Each
# entry is a fresh duplicate of the cached catalog dict so downstream offer
# mutation (negative modifier) doesn't pollute the static cache.
func _combined_pool() -> Array:
	var pool: Array = []
	for item in Items.catalog():
		if RunData.can_use_item(item):
			pool.append(item.duplicate(true))
	for j in Jokers.catalog():
		if RunData.can_offer_joker(j.id):
			pool.append(j.duplicate(true))
	return pool


# What an offer costs now. Another copy of an owned joker costs more (#285): read
# live, so selling the first copy with the offer on display drops the price.
static func offer_price(offer: Dictionary) -> int:
	var base: int = int(offer.get("cost", 0))
	return RunData.joker_copy_price(str(offer.get("id", "")), base) if offer.get("is_joker", false) else base


# Weighted random sample without replacement. Each dict in `pool` must have
# a positive `weight` field. Returns up to n unique entries.
func _roll_offers(n: int, exclude_ids: Array = []) -> Array:
	var pool: Array = _combined_pool()
	if not exclude_ids.is_empty():
		pool = pool.filter(func(e): return not exclude_ids.has(e.get("id", "")))
	# Shape Library: halve cost of shape_multiplier / spawn_tilt items (round down).
	# Pool entries are fresh duplicates so mutation is safe.
	if RunData.purchased_vouchers.has(Vouchers.VOUCHER_SHAPE_LIBRARY):
		for entry in pool:
			var eff: String = entry.get("effect", "")
			if eff == "shape_multiplier" or eff == "spawn_tilt":
				entry["cost"] = int(entry.get("cost", 0)) / 2
	# Rare Magnet: double the weight of rare entries before rolling.
	if RunData.purchased_vouchers.has(Vouchers.VOUCHER_RARE_MAGNET):
		for entry in pool:
			if entry.get("rarity", "") == "rare":
				entry["weight"] = int(entry.get("weight", 1)) * 2
	# Bargain Hunter: 25% off all item/joker offers (rounded down). Stacks
	# multiplicatively with Shape Library. Negative modifier applies on top
	# (in _roll_negative_offers) so the 2× negative cost is taken AFTER the
	# discount — same order as Shape Library.
	if RunData.purchased_vouchers.has(Vouchers.VOUCHER_BARGAIN_HUNTER):
		for entry in pool:
			entry["cost"] = int(float(entry.get("cost", 0)) * 0.75)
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
		if RunData.joker_slots.has(offer.get("id", "")):
			continue   # another copy is never Negative (see RunData.can_offer_joker)
		if randf() < RunData.effective_negative_chance():
			_apply_negative_modifier(offer)


# Printed colors (#135): every joker offer shows the candy color its copy will have.
func _roll_printed_colors(offers: Array) -> void:
	for offer in offers:
		if offer.get("is_joker", false):
			offer["printed_color"] = RunData.roll_printed_color()


# A restored offer gets its saved color back. True when a joker offer had none (a shop
# saved before #135) and one was rolled, so the caller saves it and a reload can't reroll.
func _restore_printed_color(offer: Dictionary, saved) -> bool:
	if not offer.get("is_joker", false):
		return false
	if (saved is int or saved is float) and RunData.is_candy_color(int(saved)):
		offer["printed_color"] = int(saved)
		return false
	_roll_printed_colors([offer])
	return true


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
	if _shown_gold >= 0 and RunData.gold > _shown_gold:
		AeroMotion.shine(gold_label)
	_shown_gold = RunData.gold
	gold_label.text = CoinGlyph.amount(RunData.gold)
	var ante: int = RunData.get_ante()
	var ria: int = RunData.get_round_in_ante()
	if _is_boss_shop:
		subtitle.text = "Ante %d · Round %d/%d (Boss) cleared! Prepare for the next ante." % [
			ante, ria, RunData.ROUNDS_PER_ANTE,
		]
	else:
		subtitle.text = "Ante %d · Round %d/%d complete. Prepare for Round %d." % [
			ante, ria, RunData.ROUNDS_PER_ANTE, ria + 1,
		]
	# Hover shows this ante's boss (#326). The scene's label ignores the mouse.
	subtitle.mouse_filter = Control.MOUSE_FILTER_PASS
	subtitle.tooltip_text = Bosses.ante_tooltip(RunData.ante_boss_id, ante, _is_boss_shop)
	_refresh_items_label()
	_joker_hud.refresh_slots()
	_refresh_reroll_button()
	_refresh_boss_preview()
	next_round_button.text = "Start Round %d" % (RunData.round_number + 1)
	for i in range(cards.size()):
		_refresh_card(i)
	_refresh_voucher_card()
	_refresh_upgrade_row()


func _refresh_items_label() -> void:
	var counts: Dictionary = {}
	for id in RunData.permanent_items:
		counts[id] = counts.get(id, 0) + 1

	# Shape multipliers (with Sweet Glaze fold-in). Build with hover hints so
	# the user can read each contributing item's description from the panel.
	var lines: Array = []
	var global_count: int = counts.get("global_boost", 0)
	var shown_types: Dictionary = {}
	var shape_entries: Array = []
	for sid in counts.keys():
		var sitem: Dictionary = Items.by_id(sid)
		if sitem.get("effect", "") != "shape_multiplier":
			continue
		var stt: int = sitem.get("tile_type", -1)
		shown_types[stt] = true
		var smult: float = 1.0 + float(counts[sid]) * 0.25 + float(global_count) * 0.05
		shape_entries.append({"mult": smult, "tile_type": stt, "boost_id": sid, "boost_n": counts[sid]})
	if global_count > 0:
		for stt in range(6):
			if shown_types.has(stt):
				continue
			shape_entries.append({"mult": 1.0 + float(global_count) * 0.05, "tile_type": stt, "boost_id": "", "boost_n": 0})
	shape_entries.sort_custom(func(a, b): return a.mult > b.mult)
	for se in shape_entries:
		var line_body: String = "%s [font_size=22]×%.2f[/font_size]" % [
			GameUI.shape_icon_bbcode(se.tile_type, 22), se.mult,
		]
		var hint_parts: Array = []
		if se.boost_id != "":
			var bd: Dictionary = Items.by_id(se.boost_id)
			hint_parts.append("%s ×%d: %s" % [bd.get("name", se.boost_id), se.boost_n, bd.get("description", "")])
		if global_count > 0:
			var gd: Dictionary = Items.by_id("global_boost")
			hint_parts.append("Sweet Glaze ×%d: %s" % [global_count, gd.get("description", "")])
		# See Main._refresh_items_label() — newline in [hint=...] attribute
		# breaks BBCode parsing.
		lines.append(GameUI.hint(" · ".join(hint_parts), line_body))

	for id in counts.keys():
		var item: Dictionary = Items.by_id(id)
		var line: String = ""
		match item.get("effect", ""):
			"shape_multiplier", "global_shape_multiplier":
				continue
			"cascade_multiplier":
				line = "[color=accent_blue]Cascade[/color] +%.2f×/chain" % (float(counts[id]) * 0.25)
			"spawn_tilt":
				var tilt_icon: String = GameUI.shape_icon_bbcode(int(item.get("tile_type", -1)), 22)
				line = "%s Tilt +%d%% spawn" % [tilt_icon, int(counts[id]) * 5]
			_:
				var nm: String = item.get("name", id)
				if int(counts[id]) > 1:
					line = "%s ×%d" % [nm, int(counts[id])]
				else:
					line = nm
		var desc: String = String(item.get("description", ""))
		var note: String = Jokers.copy_note(id)
		if note != "":
			desc += " · " + note   # [hint=] must stay single-line
		if desc != "":
			lines.append(GameUI.hint(desc, line))
		else:
			lines.append(line)

	var consumables_count: int = RunData.count_consumable("score_burst")
	if consumables_count > 0:
		lines.append("[color=gold_text]Score Burst[/color] ×%d" % consumables_count)
	var cherry_count: int = RunData.count_consumable("cherry_pick")
	if cherry_count > 0:
		lines.append("[color=accent_orange]Cherry Pick[/color] ×%d" % cherry_count)
	var super_cherry_count: int = RunData.count_consumable("super_cherry_pick")
	if super_cherry_count > 0:
		lines.append("[color=accent_red]Super Cherry Pick[/color] ×%d" % super_cherry_count)
	if RunData.pending_banked_swaps > 0:
		lines.append("[color=accent_blue]Banked Swaps (pending): %d[/color]" % RunData.pending_banked_swaps)

	lines.append_array(Upgrades.owned_lines(false))   # shop upgrades (#259); no hover, the cards say it (#344)
	# Jokers intentionally omitted here — the JokerSlots HUD below replaces the
	# old inline jokers line. Keeping both would be redundant.

	if lines.is_empty():
		items_label.text = AeroTheme.tint("[color=ink_soft]Items:\n(none yet)[/color]")
	else:
		items_label.text = AeroTheme.tint("[color=ink_soft]Items:[/color]\n" + "\n".join(lines))


func _current_reroll_cost() -> int:
	return RunData.effective_reroll_cost(_reroll_count, REROLL_BASE_COST, REROLL_COST_INCREMENT)


func _refresh_reroll_button() -> void:
	var cost: int = _current_reroll_cost()
	reroll_button.text = "Reroll (%s)" % CoinGlyph.amount(cost)
	reroll_button.disabled = RunData.gold < cost


func _refresh_card(i: int) -> void:
	var card: Dictionary = cards[i]
	if not (card.root as Panel).visible:
		return   # the 4th card without Wider Selection
	var offer: Dictionary = current_offers[i] if i < current_offers.size() else {}
	if offer.is_empty():
		_paint_card(card.root, "")
		card.name_label.text = "[center]—[/center]"
		card.type_label.text = ""
		card.desc_label.text = "[center]Sold out.[/center]"
		card.cost_label.text = ""
		card.buy_button.text = "Sold"
		card.buy_button.disabled = true
		(card.root as Panel).tooltip_text = ""
		return

	_paint_card(card.root, offer.get("rarity", "common"), offer.get("is_negative", false))

	var is_joker: bool = offer.get("is_joker", false)
	var effect: String = offer.get("effect", "")
	var rarity: String = offer.get("rarity", "common")
	var rarity_ink: String = AeroStyle.rarity_ink(rarity)
	var rarity_name: String = Jokers.rarity_label(rarity)
	var is_negative: bool = offer.get("is_negative", false)
	var rarity_line: String = "\n[center][font_size=12][color=%s]%s[/color][/font_size][/center]" % [rarity_ink, rarity_name]
	if is_negative:
		# One line, so the name label has room for the rarity (#288).
		rarity_line = "\n[center][font_size=12][color=accent_violet][b]NEGATIVE[/b][/color] · [color=%s]%s[/color][/font_size][/center]" % [rarity_ink, rarity_name]
	var owned: int = RunData.joker_slots.count(offer.get("id", "")) if is_joker else 0
	if owned > 0:
		rarity_line = rarity_line.replace("[/color]", " · Copy %d[/color]" % (owned + 1))
	if offer.has("printed_color"):   # jokers: the candy color printed on the card (#135)
		rarity_line = rarity_line.replace("[/center]", "  %s[/center]" % GameUI.shape_icon_bbcode(int(offer.printed_color), 20))
	if not is_joker and effect == "shape_multiplier":
		var tile_type: int = offer.get("tile_type", -1)
		var icon_big: String = GameUI.shape_icon_bbcode(tile_type, 32)
		var icon_small: String = GameUI.shape_icon_bbcode(tile_type, 22)
		card.name_label.text = "[center]%s  [font_size=18]Boost[/font_size][/center]%s" % [icon_big, rarity_line]
		card.desc_label.text = "[center]%s matches score [b]+0.25×[/b] per copy.\n(Stacks: ×1.25, ×1.50, ×1.75, ...)[/center]" % [icon_small]
	elif not is_joker and effect == "spawn_tilt":
		var tile_type: int = offer.get("tile_type", -1)
		var icon_big: String = GameUI.shape_icon_bbcode(tile_type, 32)
		var icon_small: String = GameUI.shape_icon_bbcode(tile_type, 22)
		card.name_label.text = "[center]%s  [font_size=18]Tilt[/font_size][/center]%s" % [icon_big, rarity_line]
		card.desc_label.text = "[center]%s tiles spawn slightly more often.\n[b]+5%%[/b] spawn weight per copy. Stacks.[/center]" % [icon_small]
	else:
		card.name_label.text = "[center]%s[/center]%s" % [offer.name, rarity_line]
		var desc_text: String = Jokers.with_copy_note(str(offer.get("id", "")), offer.description)
		if is_negative:
			desc_text += "\n[color=accent_violet][b]Negative:[/b] +1 joker slot[/color]"
		card.desc_label.text = "[center]%s[/center]" % desc_text
	card.name_label.text = AeroTheme.tint(card.name_label.text)
	card.desc_label.text = AeroTheme.tint(card.desc_label.text)
	# Jokers carry the longest text (copy note + Negative line): allow one more step.
	_fit_desc(card.desc_label, _desc_sizes(card, [16, 14, 12, 11, 10] if is_joker else [16, 14, 12]))

	card.type_label.text = _category_label(offer)
	(card.root as Panel).tooltip_text = offer_tooltip(offer)
	var price: int = offer_price(offer)
	card.cost_label.text = CoinGlyph.amount(price)

	# Jokers require an open slot; disable the buy button if full. Negative
	# jokers don't take a slot, so they ignore the fullness check entirely.
	var no_slot: bool = is_joker and not is_negative and not RunData.has_joker_slot_available()
	if no_slot:
		card.buy_button.text = "Slots full"
		card.buy_button.disabled = true
	elif RunData.gold < price:
		card.buy_button.text = "Buy"
		card.buy_button.disabled = true
	else:
		card.buy_button.text = "Buy"
		card.buy_button.disabled = false




# Hover text of a joker offer card (#407): the name and the full description (the
# card shrinks long ones), as plain text. "" for items, which clears the card's
# tooltip when an item takes a joker's place.
static func offer_tooltip(offer: Dictionary) -> String:
	if not offer.get("is_joker", false):
		return ""
	var text: String = "%s\n%s" % [offer.name, Jokers.with_copy_note(str(offer.id), offer.description)]
	if offer.get("is_negative", false):
		text += "\n\nNegative: +1 joker slot"
	var owned: int = RunData.joker_slots.count(offer.id)
	if owned > 0:
		# The row can change with the offer on display (a Mirror moved, a joker bought).
		text += "\n\nYou own %d. %s" % [owned, "Another copy works on top of it, but costs more." if RunData.copy_adds(offer.id) \
				else "With your jokers as they are now, another copy adds nothing."]
	return text


func _paint_card(panel: Panel, rarity: String, negative: bool = false) -> void:
	panel.add_theme_stylebox_override("panel", AeroStyle.card_box(rarity, negative, AeroTheme.mood))
	if rarity == "":
		panel.remove_from_group(AeroMotion.LIFT_GROUP)   # sold out: nothing to pick up
	else:
		panel.add_to_group(AeroMotion.LIFT_GROUP)


func _refresh_voucher_card() -> void:
	if current_voucher_offer.is_empty():
		_paint_card(voucher_card_panel, "")
		_voucher_card.name_label.text = "[center]—[/center]"
		_voucher_card.type_label.text = ""
		var available_left: bool = not Vouchers.available(RunData.purchased_vouchers).is_empty()
		_voucher_card.desc_label.text = "[center]%s[/center]" % (
			"Next ante." if available_left else "All vouchers purchased."
		)
		_voucher_card.cost_label.text = ""
		_voucher_card.buy_button.text = "—"
		_voucher_card.buy_button.disabled = true
		return
	_paint_card(voucher_card_panel, "rare")
	_voucher_card.name_label.text = AeroTheme.tint("[center]%s[/center]\n[center][font_size=12][color=gold_text]Run-long Upgrade[/color][/font_size][/center]" % current_voucher_offer.get("name", "Voucher"))
	_voucher_card.type_label.text = "Voucher"
	_voucher_card.desc_label.text = "[center]%s[/center]" % current_voucher_offer.get("description", "")
	_fit_desc(_voucher_card.desc_label, _desc_sizes(_voucher_card, [16, 14, 12]))
	var cost: int = int(current_voucher_offer.get("cost", 0))
	_voucher_card.cost_label.text = CoinGlyph.amount(cost)
	_voucher_card.buy_button.text = "Buy"
	_voucher_card.buy_button.disabled = RunData.gold < cost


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
	if i >= current_offers.size():
		return
	var offer: Dictionary = current_offers[i]
	if offer.is_empty():
		return
	# Negative jokers don't occupy a slot, so they're always buyable regardless
	# of slot fullness. Non-negative jokers fall back to the normal slot check.
	if offer.get("is_joker", false) and not offer.get("is_negative", false) \
			and not RunData.has_joker_slot_available():
		status_label.text = "Joker slots full."
		return
	if not RunData.can_use_item(offer):   # its joker was sold with the offer on display
		status_label.text = "%s needs a joker that makes super candies." % offer.name
		return
	var price: int = offer_price(offer)   # before the purchase, which raises it
	if not RunData.spend_gold(price):
		status_label.text = "Not enough gold."
		return
	var ok: bool = RunData.apply_purchase(offer)
	if not ok:
		# Apply failed (e.g. joker slot race, missing id). Refund gold so it's
		# never silently lost. Error was already logged by apply_purchase.
		RunData.add_gold(price)
		status_label.text = "Purchase failed — gold refunded. Check Output for details."
		_refresh_all()
		return
	current_offers[i] = {}  # mark slot as sold
	status_label.text = "Purchased: %s" % offer.get("name", "item")
	FeedbackOverlay.call_event("buy", {"item": str(offer.get("id", ""))})  # dev-call game state (#349)
	_save_shop_state()
	_refresh_all()


func _on_voucher_buy_pressed() -> void:
	if current_voucher_offer.is_empty():
		return
	var cost: int = int(current_voucher_offer.get("cost", 0))
	if not RunData.spend_gold(cost):
		status_label.text = "Not enough gold."
		return
	var ok: bool = RunData.apply_purchase(current_voucher_offer)
	if not ok:
		# Refund gold so it's never silently lost — mirrors item-buy fallback.
		RunData.add_gold(cost)
		status_label.text = "Voucher failed — gold refunded. Check Output."
		_refresh_all()
		return
	status_label.text = "Purchased voucher: %s" % current_voucher_offer.get("name", "")
	FeedbackOverlay.call_event("buy", {"item": str(current_voucher_offer.get("id", ""))})  # dev-call game state (#349), before the offer is cleared
	current_voucher_offer = {}
	# Wider Selection: the new slot opens now (one fresh offer, the rest stay).
	if _fill_offer_slots():
		_apply_voucher_layout()
	_save_shop_state()
	_refresh_all()


func _on_reroll_pressed() -> void:
	var cost: int = _current_reroll_cost()
	if not RunData.spend_gold(cost):
		status_label.text = "Not enough gold to reroll."
		return
	_reroll_count += 1
	current_offers = _roll_offers(RunData.effective_shop_offer_count())
	_roll_negative_offers(current_offers)
	_roll_printed_colors(current_offers)
	current_upgrade_ids = Upgrades.roll_row()
	_apply_voucher_layout()   # the card row always matches the offers
	status_label.text = "Rerolled."
	_save_shop_state()
	_refresh_all()


func _on_next_round_pressed() -> void:
	RunData.advance_round()
	# Only the challenge round goes through RoundIntro first (#342); Main sets
	# up every other round itself.
	var hint: String = RunData.next_scene_hint()
	RunData.save_game(hint)
	get_tree().change_scene_to_file(
			"res://scenes/RoundIntro.tscn" if hint == "round_intro" else "res://scenes/Main.tscn")


func _on_debug_menu_pressed() -> void:
	_save_shop_state()
	DebugMenu.caller = "shop"
	get_tree().change_scene_to_file("res://scenes/DebugMenu.tscn")


func _on_quit_pressed() -> void:
	_save_shop_state()
	get_tree().change_scene_to_file("res://scenes/StartMenu.tscn")


# JokerHud already refreshed slots + hid the tooltip. The shop also needs a
# full refresh because freeing a slot or gaining gold can re-enable buy
# buttons elsewhere on the screen.
func _on_joker_sold(refund: int, joker: Dictionary) -> void:
	status_label.text = "Sold %s — +%s." % [joker.get("name", "joker"), CoinGlyph.amount(refund)]
	_refresh_all()


# --- Glossary button + modal ----------------------------------------------
# Players read jargon-heavy joker / item descriptions in the shop — a one-
# click glossary here saves them from quitting back to the menu. Button is
# built programmatically and slotted into the empty top-right strip beneath
# the Debug Menu button.
func _build_glossary_button() -> void:
	var btn := Button.new()
	btn.name = "GlossaryButton"
	btn.text = "Glossary"
	btn.anchor_left = 0.0
	btn.anchor_top = 0.0
	btn.anchor_right = 0.0
	btn.anchor_bottom = 0.0
	btn.offset_left = 1100.0
	btn.offset_top = 162.0
	btn.theme_type_variation = "HudButton"
	btn.offset_right = 1256.0
	btn.offset_bottom = 202.0
	btn.add_theme_font_size_override("font_size", 14)
	btn.pressed.connect(_on_glossary_pressed)
	add_child(btn)


func _build_boss_preview() -> void:
	_boss_banner = RichTextLabel.new()
	_boss_banner.name = "BossBanner"
	_boss_banner.bbcode_enabled = true
	_boss_banner.fit_content = false
	_boss_banner.scroll_active = false
	_boss_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_boss_banner.offset_left = 24.0
	_boss_banner.offset_top = 203.0
	_boss_banner.theme_type_variation = "GlassText"
	_boss_banner.offset_right = 470.0
	_boss_banner.offset_bottom = 267.0   # the cards start at 272
	_boss_banner.add_theme_font_size_override("normal_font_size", 14)
	add_child(_boss_banner)
	_boss_reroll_button = Button.new()
	_boss_reroll_button.name = "BossRerollButton"
	_boss_reroll_button.text = "Reroll boss"
	_boss_reroll_button.offset_left = 1100.0
	_boss_reroll_button.offset_top = 206.0
	_boss_reroll_button.theme_type_variation = "HudButton"
	_boss_reroll_button.offset_right = 1256.0
	_boss_reroll_button.offset_bottom = 246.0
	_boss_reroll_button.add_theme_font_size_override("font_size", 14)
	_boss_reroll_button.pressed.connect(_on_boss_reroll_pressed)
	add_child(_boss_reroll_button)


# Right edge of the boss banner (#327): the joker row is centered and grows with
# bonus (Negative) slots, so the banner stops short of the row's left edge.
static func boss_banner_right(slot_limit: int) -> float:
	var row_left: float = JOKER_ROW_LEFT + (JokerHud.SHOP_CONTAINER_WIDTH - JokerHud.row_width(slot_limit)) / 2.0
	return clampf(row_left - BOSS_BANNER_GAP, BOSS_BANNER_LEFT + 100.0, BOSS_BANNER_MAX_RIGHT)


# Banner shows this ante's boss in every shop before the boss round (free for
# all players). Hidden in the post-boss shop: that ante's boss is already beaten.
func _refresh_boss_preview() -> void:
	var boss: Dictionary = Bosses.by_id(RunData.ante_boss_id)
	var show_banner: bool = not _is_boss_shop and not boss.is_empty()
	_boss_banner.visible = show_banner
	$BossPanel.visible = show_banner
	if show_banner:
		_boss_banner.text = AeroTheme.tint("[color=accent_red]Boss this ante: [b]%s[/b][/color] - %s" % [
			boss.get("name", ""), boss.get("description", ""),
		])
		_boss_banner.offset_right = boss_banner_right(RunData.JOKER_SLOT_LIMIT + RunData.bonus_joker_slots) - 8.0
		$BossPanel.offset_right = _boss_banner.offset_right + 12.0
		# Long boss texts (Drought) wrapped to a 4th line under the cards (#296):
		# shrink the font until the whole text fits the banner box.
		_fit_desc(_boss_banner, BOSS_BANNER_FONT_SIZES)
		# A boss that forces an objective explains it on hover (#394).
		_boss_banner.mouse_filter = Control.MOUSE_FILTER_PASS
		_boss_banner.tooltip_text = RunData.boss_objective_tooltip(RunData.ante_boss_id)
	_boss_reroll_button.visible = show_banner and RunData.can_reroll_boss()


func _on_boss_reroll_pressed() -> void:
	if RunData.reroll_ante_boss():
		_save_shop_state()
		status_label.text = "Boss rerolled."
	_refresh_all()


func _on_glossary_pressed() -> void:
	if _glossary_layer != null:
		return
	_glossary_layer = GameUI.open_text_modal(self, "Glossary", GameUI.glossary_text(),
			func(): _glossary_layer = null)


# --- Upgrades row (#259) ----------------------------------------------------

# Header plus Upgrades.ROW_SIZE panels across the width of the card row. Each
# panel: name, description and "Owned / chance" on the left, price and Buy on
# the right. Panels with no upgrade to show are hidden.
func _build_upgrade_row() -> void:
	_upgrade_header = Label.new()
	_upgrade_header.text = "Upgrades  ·  stack without limit, each copy costs %d%% more" % roundi((Upgrades.COST_GROWTH - 1.0) * 100.0)
	_upgrade_header.position = Vector2(60.0, UPGRADE_HEADER_TOP)
	_upgrade_header.size = Vector2(1150.0, 20.0)
	_upgrade_header.add_theme_font_size_override("font_size", 14)
	_upgrade_header.theme_type_variation = "HudValue"
	add_child(_upgrade_header)
	var gap: float = 14.0
	var w: float = (1150.0 - gap * (Upgrades.ROW_SIZE - 1)) / Upgrades.ROW_SIZE
	var h: float = UPGRADE_ROW_BOTTOM - UPGRADE_ROW_TOP
	for i in range(Upgrades.ROW_SIZE):
		var panel := Panel.new()
		panel.name = "UpgradeCard%d" % (i + 1)
		panel.position = Vector2(50.0 + i * (w + gap), UPGRADE_ROW_TOP)
		panel.size = Vector2(w, h)
		_paint_card(panel, "upgrade")
		add_child(panel)
		panel.add_child(_make_upgrade_hover_frame())
		var text_w: float = w - 106.0
		var name_label := _upgrade_label(panel, Vector2(14, 3), Vector2(text_w, 24), 17)
		var desc_label := _upgrade_label(panel, Vector2(14, 25), Vector2(text_w, 71), 13)
		desc_label.add_theme_constant_override("line_separation", -1)   # room for the longest one (Blast)
		var status := _upgrade_label(panel, Vector2(14, 95), Vector2(w - 28, 18), 12)
		var cost := Label.new()
		cost.position = Vector2(w - 90, 10)
		cost.size = Vector2(78, 30)
		cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cost.add_theme_font_size_override("font_size", 22)
		cost.theme_type_variation = "HudGold"
		panel.add_child(cost)
		var buy := Button.new()
		buy.position = Vector2(w - 90, 48)
		buy.size = Vector2(78, 42)
		buy.text = "Buy"
		buy.theme_type_variation = "BuyButton"
		buy.add_theme_font_size_override("font_size", 18)
		buy.pressed.connect(_on_upgrade_buy_pressed.bind(i))
		panel.add_child(buy)
		_upgrade_cards.append({
			"root": panel, "name_label": name_label, "desc_label": desc_label,
			"status_label": status, "cost_label": cost, "buy_button": buy,
		})


# The same rounded outline a joker slot gets under the mouse (JokerHud's
# HoverFrame), drawn just outside the panel and hidden until hover (#315).
func _make_upgrade_hover_frame() -> Panel:
	var frame := Panel.new()
	frame.name = "HoverFrame"
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = -3.0
	frame.offset_top = -3.0
	frame.offset_right = 3.0
	frame.offset_bottom = 3.0
	var style: StyleBoxFlat = AeroStyle.hover_box(AeroTheme.mood)
	style.set_corner_radius_all(AeroStyle.PANEL_RADIUS + 2)
	frame.add_theme_stylebox_override("panel", style)
	frame.hide()
	return frame


# Outline the upgrade panel under the mouse, like a hovered joker. Polled every
# frame (not mouse_entered/exited) so the Buy button on top never flickers it.
func _update_upgrade_hover(mouse_pos: Vector2) -> void:
	for card in _upgrade_cards:
		var root: Panel = card.root
		var frame := root.get_node_or_null("HoverFrame") as Panel
		if frame != null:
			frame.visible = root.visible and root.get_global_rect().has_point(mouse_pos) and not GameUI.is_covered(root)


func _upgrade_label(parent: Control, pos: Vector2, size: Vector2, font_size: int) -> RichTextLabel:
	var l := RichTextLabel.new()
	l.theme_type_variation = "GlassText"
	l.bbcode_enabled = true
	l.scroll_active = false
	l.position = pos
	l.size = size
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("normal_font_size", font_size)
	l.add_theme_font_size_override("bold_font_size", font_size)
	parent.add_child(l)
	return l


# The upgrade ids the row shows now: current_upgrade_ids minus any that are not
# offerable (Hot Cells upgrades without the joker, #132). Both the row and the
# buy handler index through this, so a hidden upgrade can never be bought.
# current_upgrade_ids itself (and the saved shop state) stays unfiltered.
func _shown_upgrade_ids() -> Array:
	return Upgrades.shown_ids(current_upgrade_ids)


func _refresh_upgrade_row() -> void:
	var shown: Array = _shown_upgrade_ids()
	_upgrade_header.visible = not shown.is_empty()
	for i in range(_upgrade_cards.size()):
		var card: Dictionary = _upgrade_cards[i]
		if i >= shown.size():
			card.root.hide()
			continue
		card.root.show()
		var id: String = shown[i]
		var u: Dictionary = Upgrades.by_id(id)
		var owned: int = RunData.upgrade_count(id)
		var cost: int = RunData.upgrade_cost(id)
		card.name_label.text = "[b]%s[/b]" % u.get("name", id)
		card.desc_label.text = str(u.get("description", ""))
		_fit_desc(card.desc_label, [13, 12, 11])   # 3-4 lines at 13pt overran the status line
		card.status_label.text = AeroTheme.tint("[color=accent_green]%s[/color]" % Upgrades.status_line(id, owned))
		card.cost_label.text = CoinGlyph.amount(cost)
		card.buy_button.disabled = RunData.gold < cost
		# Hover text: the full description (the card shrinks long ones) and status.
		card.root.tooltip_text = "%s
%s
%s" % [u.get("name", id), u.get("description", ""), Upgrades.status_line(id, owned)]


func _on_upgrade_buy_pressed(i: int) -> void:
	var shown: Array = _shown_upgrade_ids()
	if i >= shown.size():
		return
	var id: String = shown[i]
	if not RunData.buy_upgrade(id):
		status_label.text = "Not enough gold."
		return
	status_label.text = "Purchased: %s (%d owned)" % [Upgrades.by_id(id).get("name", id), RunData.upgrade_count(id)]
	FeedbackOverlay.call_event("buy", {"item": id})  # dev-call game state (#349)
	_save_shop_state()
	_refresh_all()

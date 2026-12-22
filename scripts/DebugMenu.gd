extends Control
class_name DebugMenu

# Debug menu — accessible from the Start Menu and from Main (mid-round).
# Lets the developer freely set gold, round number, and joker loadout.
# Changes apply immediately to RunData so they persist when returning to Main.
#
# caller — set by whatever scene opens this menu before changing scene.
#   "main"        → Close returns to Main (restoring the live board from
#                   RunData._saved_round_state). Restart Round reloads Main fresh.
#   "start_menu"  → Close returns to Start Menu. Start Game goes to Main fresh.

static var caller: String = "start_menu"

var _gold_spinbox: SpinBox
var _round_spinbox: SpinBox
var _joker_rows: Array = []   # [{id, button}]
var _item_count_labels: Dictionary = {}  # item_id -> Label
var _joker_count_label: Label
var _status_label: Label
var _tooltip_panel: PanelContainer
var _tooltip_label: Label


func _ready() -> void:
	anchor_right  = 1.0
	anchor_bottom = 1.0

	# Background
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.12, 0.13, 0.18, 1)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# Scrollable full-screen layout
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)

	var outer := VBoxContainer.new()
	outer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_theme_constant_override("separation", 0)
	scroll.add_child(outer)

	# Centered content wrapper
	var center := CenterContainer.new()
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	outer.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 0)
	center.add_child(panel)

	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	# --- Title ------------------------------------------------------------------
	var title := Label.new()
	title.text = "Debug Menu"
	title.add_theme_font_size_override("font_size", 36)
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55, 1))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var context_label := Label.new()
	context_label.text = "(opened from %s)" % ("game" if caller == "main" else "start menu")
	context_label.add_theme_font_size_override("font_size", 14)
	context_label.add_theme_color_override("font_color", Color(0.50, 0.53, 0.65, 1))
	context_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(context_label)

	vbox.add_child(_separator())

	# --- Gold -------------------------------------------------------------------
	var gold_row := HBoxContainer.new()
	gold_row.add_theme_constant_override("separation", 12)
	vbox.add_child(gold_row)

	var gold_lbl := Label.new()
	gold_lbl.text = "Gold:"
	gold_lbl.custom_minimum_size = Vector2(100, 0)
	gold_lbl.add_theme_font_size_override("font_size", 18)
	gold_row.add_child(gold_lbl)

	_gold_spinbox = SpinBox.new()
	_gold_spinbox.min_value = 0
	_gold_spinbox.max_value = 9999
	_gold_spinbox.step = 1
	_gold_spinbox.value = RunData.gold
	_gold_spinbox.custom_minimum_size = Vector2(160, 0)
	gold_row.add_child(_gold_spinbox)

	var gold_btn := Button.new()
	gold_btn.text = "Set Gold"
	gold_btn.pressed.connect(_on_set_gold)
	gold_row.add_child(gold_btn)

	# --- Round ------------------------------------------------------------------
	var round_row := HBoxContainer.new()
	round_row.add_theme_constant_override("separation", 12)
	vbox.add_child(round_row)

	var round_lbl := Label.new()
	round_lbl.text = "Round:"
	round_lbl.custom_minimum_size = Vector2(100, 0)
	round_lbl.add_theme_font_size_override("font_size", 18)
	round_row.add_child(round_lbl)

	_round_spinbox = SpinBox.new()
	_round_spinbox.min_value = 1
	_round_spinbox.max_value = 99
	_round_spinbox.step = 1
	_round_spinbox.value = RunData.round_number
	_round_spinbox.custom_minimum_size = Vector2(160, 0)
	round_row.add_child(_round_spinbox)

	var round_btn := Button.new()
	round_btn.text = "Set Round"
	round_btn.pressed.connect(_on_set_round)
	round_row.add_child(round_btn)

	# --- Animation speed --------------------------------------------------------
	# Multiplier on swap / pop / fall / refill tween durations. Higher = slower.
	# Useful for visually inspecting cascades when debugging match-detection bugs.
	var anim_row := HBoxContainer.new()
	anim_row.add_theme_constant_override("separation", 12)
	vbox.add_child(anim_row)

	var anim_lbl := Label.new()
	anim_lbl.text = "Anim ×:"
	anim_lbl.custom_minimum_size = Vector2(100, 0)
	anim_lbl.add_theme_font_size_override("font_size", 18)
	anim_row.add_child(anim_lbl)

	var anim_spinbox := SpinBox.new()
	anim_spinbox.min_value = 0.25
	anim_spinbox.max_value = 8.0
	anim_spinbox.step = 0.25
	anim_spinbox.value = RunData.animation_speed_multiplier
	anim_spinbox.custom_minimum_size = Vector2(160, 0)
	anim_spinbox.value_changed.connect(func(v: float):
		RunData.animation_speed_multiplier = v
		_set_status("Animation multiplier: ×%0.2f" % v)
	)
	anim_row.add_child(anim_spinbox)

	var anim_reset_btn := Button.new()
	anim_reset_btn.text = "Reset 1×"
	anim_reset_btn.pressed.connect(func():
		RunData.animation_speed_multiplier = 1.0
		anim_spinbox.value = 1.0
		_set_status("Animation multiplier reset to 1.0×.")
	)
	anim_row.add_child(anim_reset_btn)

	vbox.add_child(_separator())

	# --- Jokers -----------------------------------------------------------------
	var joker_header_row := HBoxContainer.new()
	vbox.add_child(joker_header_row)

	_joker_count_label = Label.new()
	_joker_count_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_joker_count_label.add_theme_font_size_override("font_size", 18)
	_joker_count_label.add_theme_color_override("font_color", Color(0.80, 0.80, 0.90, 1))
	joker_header_row.add_child(_joker_count_label)

	var clear_btn := Button.new()
	clear_btn.text = "Clear All"
	clear_btn.add_theme_color_override("font_color", Color(0.85, 0.50, 0.50, 1))
	clear_btn.pressed.connect(_on_clear_jokers)
	joker_header_row.add_child(clear_btn)

	# Joker scroll list
	var joker_scroll := ScrollContainer.new()
	joker_scroll.custom_minimum_size = Vector2(0, 300)
	joker_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(joker_scroll)

	var joker_vbox := VBoxContainer.new()
	joker_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	joker_vbox.add_theme_constant_override("separation", 5)
	joker_scroll.add_child(joker_vbox)

	var sorted_jokers: Array = Jokers.catalog().duplicate()
	sorted_jokers.sort_custom(func(a, b): return a.name < b.name)
	for joker in sorted_jokers:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		joker_vbox.add_child(row)

		var name_lbl := Label.new()
		name_lbl.text = "%s" % joker.name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
		name_lbl.mouse_entered.connect(_show_tooltip.bind(joker.description))
		name_lbl.mouse_exited.connect(_hide_tooltip)
		row.add_child(name_lbl)

		var rarity_lbl := Label.new()
		rarity_lbl.text = Jokers.rarity_label(joker.rarity)
		rarity_lbl.custom_minimum_size = Vector2(80, 0)
		rarity_lbl.add_theme_font_size_override("font_size", 13)
		rarity_lbl.add_theme_color_override("font_color", _rarity_color(joker.rarity))
		row.add_child(rarity_lbl)

		var cat_lbl := Label.new()
		cat_lbl.text = Jokers.category_tag(joker.category)
		cat_lbl.custom_minimum_size = Vector2(130, 0)
		cat_lbl.add_theme_font_size_override("font_size", 13)
		cat_lbl.add_theme_color_override("font_color", Color(0.60, 0.65, 0.75, 1))
		row.add_child(cat_lbl)

		var add_btn := Button.new()
		add_btn.custom_minimum_size = Vector2(68, 0)
		add_btn.pressed.connect(_on_add_joker.bind(joker.id))
		row.add_child(add_btn)

		_joker_rows.append({"id": joker.id, "button": add_btn})

	vbox.add_child(_separator())

	# --- Items ------------------------------------------------------------------
	var items_header := Label.new()
	items_header.text = "Items (stackable)"
	items_header.add_theme_font_size_override("font_size", 18)
	items_header.add_theme_color_override("font_color", Color(0.80, 0.80, 0.90, 1))
	vbox.add_child(items_header)

	var item_scroll := ScrollContainer.new()
	item_scroll.custom_minimum_size = Vector2(0, 220)
	item_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vbox.add_child(item_scroll)

	var item_vbox := VBoxContainer.new()
	item_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item_vbox.add_theme_constant_override("separation", 5)
	item_scroll.add_child(item_vbox)

	var sorted_items: Array = Items.catalog().duplicate()
	sorted_items.sort_custom(func(a, b): return a.name < b.name)
	for item in sorted_items:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		item_vbox.add_child(row)

		var name_lbl := Label.new()
		name_lbl.text = item.name
		name_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_lbl.add_theme_font_size_override("font_size", 15)
		name_lbl.mouse_filter = Control.MOUSE_FILTER_STOP
		name_lbl.mouse_entered.connect(_show_tooltip.bind(item.description))
		name_lbl.mouse_exited.connect(_hide_tooltip)
		row.add_child(name_lbl)

		var cat_lbl := Label.new()
		cat_lbl.text = item.category
		cat_lbl.custom_minimum_size = Vector2(100, 0)
		cat_lbl.add_theme_font_size_override("font_size", 13)
		cat_lbl.add_theme_color_override("font_color", Color(0.60, 0.65, 0.75, 1))
		row.add_child(cat_lbl)

		var count_lbl := Label.new()
		count_lbl.custom_minimum_size = Vector2(48, 0)
		count_lbl.add_theme_font_size_override("font_size", 13)
		count_lbl.add_theme_color_override("font_color", Color(0.75, 0.85, 0.70, 1))
		count_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(count_lbl)
		_item_count_labels[item.id] = count_lbl

		var add_btn := Button.new()
		add_btn.text = "Add"
		add_btn.custom_minimum_size = Vector2(68, 0)
		add_btn.pressed.connect(_on_add_item.bind(item.id))
		row.add_child(add_btn)

	vbox.add_child(_separator())

	# --- Win Condition ----------------------------------------------------------
	var wc_header_row := HBoxContainer.new()
	vbox.add_child(wc_header_row)

	var wc_header := Label.new()
	wc_header.text = "Force Win Condition (applies on next Restart Round)"
	wc_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	wc_header.add_theme_font_size_override("font_size", 18)
	wc_header.add_theme_color_override("font_color", Color(0.80, 0.80, 0.90, 1))
	wc_header_row.add_child(wc_header)

	var reset_picks_btn := Button.new()
	reset_picks_btn.text = "Reset Pick Counts"
	reset_picks_btn.add_theme_color_override("font_color", Color(0.85, 0.70, 0.50, 1))
	reset_picks_btn.pressed.connect(func():
		for key in RunData.win_condition_picks.keys():
			RunData.win_condition_picks[key] = 0
		RunData.ante_alt_offers_used = []
		_set_status("Win condition pick counts reset.")
	)
	wc_header_row.add_child(reset_picks_btn)

	# HFlowContainer (not HBox) — the alt pool grew past 5 in the May-14 win
	# conditions pack and a plain row trails off-screen. Same fix as boss /
	# voucher rows above.
	var wc_row := HFlowContainer.new()
	wc_row.add_theme_constant_override("h_separation", 12)
	wc_row.add_theme_constant_override("v_separation", 8)
	vbox.add_child(wc_row)

	for wc in [
			["Score",            RunData.WIN_SCORE],
			["Collect Color",    RunData.WIN_COLLECT_COLOR],
			["Cotton Candy",     RunData.WIN_COTTON_CANDY],
			["Jelly",            RunData.WIN_JELLY],
			["Defuse Bombs",     RunData.WIN_DEFUSE_BOMBS],
			["Cascade Chain",    RunData.WIN_CASCADE_CHAIN],
			["Super Activation", RunData.WIN_SUPER_ACTIVATION],
			["Long Match",       RunData.WIN_LONG_MATCH],
			["Rainbow",          RunData.WIN_RAINBOW],
			["Wave Score",       RunData.WIN_WAVE_SCORE],
			["Big Pop",          RunData.WIN_BIG_POP],
			["Cascade Score",    RunData.WIN_CASCADE_SCORE],
		]:
		var btn := Button.new()
		btn.text = wc[0]
		btn.custom_minimum_size = Vector2(140, 0)
		btn.pressed.connect(_on_force_win_condition.bind(wc[1]))
		wc_row.add_child(btn)

	vbox.add_child(_separator())

	# --- Boss / Ante shortcuts ---------------------------------------------------
	var boss_header := Label.new()
	boss_header.text = "Boss / Ante"
	boss_header.add_theme_font_size_override("font_size", 18)
	boss_header.add_theme_color_override("font_color", Color(0.80, 0.80, 0.90, 1))
	vbox.add_child(boss_header)

	# HFlowContainer (not HBox) so the boss button row wraps to the next line
	# once it fills the menu width. Bosses grow over time and the menu used to
	# trail off-screen with a plain HBox.
	var boss_row := HFlowContainer.new()
	boss_row.add_theme_constant_override("h_separation", 12)
	boss_row.add_theme_constant_override("v_separation", 8)
	vbox.add_child(boss_row)

	for boss in Bosses.catalog():
		var btn := Button.new()
		btn.text = "Set Boss: %s" % boss.name
		btn.custom_minimum_size = Vector2(200, 0)
		btn.add_theme_color_override("font_color", Color(0.95, 0.60, 0.60, 1))
		btn.pressed.connect(func():
			RunData.current_boss_id = boss.id
			RunData.ante_boss_id = boss.id
			_set_status("Boss set to '%s'." % boss.name)
		)
		boss_row.add_child(btn)

	var clear_boss_btn := Button.new()
	clear_boss_btn.text = "Clear Boss"
	clear_boss_btn.pressed.connect(func():
		RunData.current_boss_id = ""
		RunData.ante_boss_id = ""
		_set_status("Boss cleared.")
	)
	boss_row.add_child(clear_boss_btn)

	vbox.add_child(_separator())

	# --- Vouchers ---------------------------------------------------------------
	var voucher_header_row := HBoxContainer.new()
	vbox.add_child(voucher_header_row)

	var voucher_hdr := Label.new()
	voucher_hdr.text = "Vouchers"
	voucher_hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	voucher_hdr.add_theme_font_size_override("font_size", 18)
	voucher_hdr.add_theme_color_override("font_color", Color(0.80, 0.80, 0.90, 1))
	voucher_header_row.add_child(voucher_hdr)

	var clear_vouchers_btn := Button.new()
	clear_vouchers_btn.text = "Clear All"
	clear_vouchers_btn.add_theme_color_override("font_color", Color(0.85, 0.50, 0.50, 1))
	clear_vouchers_btn.pressed.connect(func():
		RunData.purchased_vouchers.clear()
		# Recompute instead of zeroing — a negative joker also contributes to
		# bonus_joker_slots and would be silently stripped of its slot.
		RunData.recompute_bonus_joker_slots()
		_set_status("All vouchers cleared.")
		_refresh_joker_buttons()
	)
	voucher_header_row.add_child(clear_vouchers_btn)

	# HFlowContainer (not HBox) so the voucher button row wraps to the next
	# line once it fills the menu width. The catalog grew past 10 entries
	# and a plain HBox now trails off-screen — same fix as the boss row.
	var voucher_row := HFlowContainer.new()
	voucher_row.add_theme_constant_override("h_separation", 12)
	voucher_row.add_theme_constant_override("v_separation", 8)
	vbox.add_child(voucher_row)

	for voucher in Vouchers.catalog():
		var btn := Button.new()
		btn.text = voucher.name
		btn.custom_minimum_size = Vector2(200, 0)
		btn.add_theme_color_override("font_color", Color(0.95, 0.80, 0.40, 1))
		btn.pressed.connect(func():
			RunData.apply_purchase(voucher)
			_set_status("Granted voucher: %s." % voucher.name)
			_refresh_joker_buttons()
		)
		voucher_row.add_child(btn)

	vbox.add_child(_separator())

	# --- Status feedback --------------------------------------------------------
	_status_label = Label.new()
	_status_label.add_theme_color_override("font_color", Color(0.60, 0.85, 0.60, 1))
	_status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_status_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(_status_label)

	# --- Action buttons ---------------------------------------------------------
	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 16)
	action_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(action_row)

	var action_btn := Button.new()
	action_btn.text = "Restart Round" if caller == "main" else "Start Game"
	# From the shop we still say "Start Game" — same behaviour, fresh round.
	action_btn.custom_minimum_size = Vector2(180, 46)
	action_btn.add_theme_font_size_override("font_size", 18)
	action_btn.pressed.connect(_on_action_pressed)
	action_row.add_child(action_btn)

	var shop_btn := Button.new()
	shop_btn.text = "Go to Shop"
	shop_btn.custom_minimum_size = Vector2(180, 46)
	shop_btn.add_theme_font_size_override("font_size", 18)
	shop_btn.add_theme_color_override("font_color", Color(0.65, 0.75, 0.95, 1))
	shop_btn.pressed.connect(_on_go_to_shop)
	action_row.add_child(shop_btn)

	var close_btn := Button.new()
	close_btn.text = "Close"
	close_btn.custom_minimum_size = Vector2(180, 46)
	close_btn.add_theme_font_size_override("font_size", 18)
	close_btn.add_theme_color_override("font_color", Color(0.65, 0.55, 0.55, 1))
	close_btn.pressed.connect(_on_close)
	action_row.add_child(close_btn)

	_refresh_joker_buttons()
	_refresh_item_counts()

	# Floating tooltip panel — added last so it renders on top of everything.
	_tooltip_panel = PanelContainer.new()
	_tooltip_panel.visible = false
	_tooltip_panel.custom_minimum_size = Vector2(280, 0)
	_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_tooltip_panel)

	var tip_margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		tip_margin.add_theme_constant_override("margin_" + side, 8)
	tip_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tooltip_panel.add_child(tip_margin)

	_tooltip_label = Label.new()
	_tooltip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tooltip_label.add_theme_font_size_override("font_size", 13)
	_tooltip_label.add_theme_color_override("font_color", Color(0.88, 0.88, 0.92, 1))
	_tooltip_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tip_margin.add_child(_tooltip_label)


# --- Handlers ---------------------------------------------------------------

func _on_set_gold() -> void:
	RunData.gold = int(_gold_spinbox.value)
	_set_status("Gold set to %dg." % RunData.gold)


func _on_set_round() -> void:
	RunData.gold = int(_gold_spinbox.value)
	RunData.round_number = int(_round_spinbox.value)
	RunData.clear_saved_round_state()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _on_add_joker(joker_id: String) -> void:
	if RunData.add_joker(joker_id):
		_set_status("Added %s." % Jokers.by_id(joker_id).get("name", joker_id))
		_refresh_joker_buttons()
	else:
		_set_status("Slots full — sell a joker first.")


func _on_add_item(item_id: String) -> void:
	var item: Dictionary = Items.by_id(item_id)
	RunData.apply_purchase(item)
	_set_status("Added %s." % item.get("name", item_id))
	_refresh_item_counts()


func _on_clear_jokers() -> void:
	RunData.joker_slots.clear()
	RunData.joker_modifiers.clear()
	# Negative jokers contributed to bonus_joker_slots; recompute so the slot
	# count drops back to whatever the player's vouchers grant.
	RunData.recompute_bonus_joker_slots()
	_set_status("All jokers cleared.")
	_refresh_joker_buttons()


func _on_action_pressed() -> void:
	# Apply current spinbox values so the player doesn't have to click Set first.
	RunData.gold = int(_gold_spinbox.value)
	RunData.round_number = int(_round_spinbox.value)
	# Discard any saved mid-round board so Main starts a fresh round.
	RunData.clear_saved_round_state()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _on_go_to_shop() -> void:
	RunData.gold = int(_gold_spinbox.value)
	RunData.round_number = int(_round_spinbox.value)
	get_tree().change_scene_to_file("res://scenes/Shop.tscn")


func _on_close() -> void:
	match caller:
		"main":       get_tree().change_scene_to_file("res://scenes/Main.tscn")
		"shop":       get_tree().change_scene_to_file("res://scenes/Shop.tscn")
		_:            get_tree().change_scene_to_file("res://scenes/StartMenu.tscn")


# --- Helpers ----------------------------------------------------------------

func _refresh_item_counts() -> void:
	for item_id in _item_count_labels:
		var lbl: Label = _item_count_labels[item_id]
		var item: Dictionary = Items.by_id(item_id)
		var count: int
		match item.get("category", ""):
			"permanent":  count = RunData.count_permanent(item_id)
			"consumable": count = RunData.count_consumable(item_id)
			_:            count = 0
		lbl.text = "×%d" % count if count > 0 else ""


func _refresh_joker_buttons() -> void:
	var slots_full: bool = not RunData.has_joker_slot_available()
	_joker_count_label.text = "Jokers (%d / %d)" % [
		RunData.joker_slots.size(), RunData.JOKER_SLOT_LIMIT + RunData.bonus_joker_slots,
	]
	for entry in _joker_rows:
		var btn: Button = entry.button
		var owned: bool = RunData.joker_slots.has(entry.id)
		btn.disabled = owned or slots_full
		if owned:
			btn.text = "Owned"
		elif slots_full:
			btn.text = "Full"
		else:
			btn.text = "Add"


func _show_tooltip(description: String) -> void:
	_tooltip_label.text = description
	var mouse: Vector2 = get_global_mouse_position()
	_tooltip_panel.global_position = mouse + Vector2(14, 6)
	_tooltip_panel.visible = true


func _hide_tooltip() -> void:
	_tooltip_panel.visible = false


func _set_status(msg: String) -> void:
	_status_label.text = msg


func _on_force_win_condition(wc_type: String) -> void:
	# Store as pending so Main._consume_pending_win_condition picks it up on the
	# next fresh round entry (Restart Round or Start Game from DebugMenu).
	RunData.pending_win_condition = wc_type
	RunData.pending_win_condition_color = -1
	RunData.debug_win_condition = wc_type  # sticky across Restart Round (#173)
	if wc_type == RunData.WIN_DEFUSE_BOMBS:
		# Boss-only — not tracked as a player pick. Set both boss IDs so
		# Main._ready's copy doesn't overwrite our direct write.
		RunData.current_round_chosen_type = ""
		RunData.current_boss_id = Bosses.BOSS_BOMB_TILES
		RunData.ante_boss_id = Bosses.BOSS_BOMB_TILES
	else:
		# Treat as a real player choice for pick-bump tracking.
		RunData.current_round_chosen_type = wc_type
	_set_status("Win condition set to '%s'. Use Restart Round to apply." % wc_type)


func _separator() -> HSeparator:
	return HSeparator.new()


func _rarity_color(rarity: String) -> Color:
	match rarity:
		"uncommon": return Color(0.45, 0.65, 0.95, 1)
		"rare":     return Color(0.95, 0.80, 0.30, 1)
		"legendary": return AeroStyle.color("rarity_legendary", AeroStyle.NIGHT)
	return Color(0.70, 0.72, 0.78, 1)

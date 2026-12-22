extends Control

# Start Menu — first scene on launch. Builds its own UI in code so the .tscn
# stays minimal (just the root Control with this script attached) and Godot's
# scene importer can't strip nodes it doesn't recognize.
#
# Layout:
#   Background  — full-screen ColorRect matching the game's clear color
#   CenterContainer (full-screen) → VBoxContainer:
#       TitleLabel        "Match 3"
#       SubtitleLabel     "A Roguelike Match-3 Game"
#       Spacer
#       NewGameButton     always enabled
#       ContinueButton    enabled only when a save file exists
#       HowToPlayButton   opens a modal with quick-start instructions
#       SettingsButton    opens the Settings screen
#       DebugMenuButton   gated by RunData.DEBUG_MENU_ENABLED
#       QuitButton        omitted on web (browsers ignore get_tree().quit())
#   VersionLabel    — pinned bottom-right (prototype tag)
#   BuildLabel      — pinned bottom-left ("version 0.<PR#>", from RunData.VERSION)

const SETTINGS_SCENE: String = "res://scenes/SettingsScreen.tscn"

var _new_game_button: Button
var _continue_button: Button
# When the How To Play modal is open, its top-level CanvasLayer is kept here
# so a second click on the button can't stack a second modal.
var _how_to_play_layer: CanvasLayer = null
# Same idea for the Glossary modal — owned + tracked separately so the two
# modals can't be opened on top of each other.
var _glossary_layer: CanvasLayer = null


func _ready() -> void:
	# Dev playtest boot (`-- --playtest ...`): jump straight into a test setup.
	if PlaytestBoot.try_boot(get_tree()):
		return
	anchor_right  = 1.0
	anchor_bottom = 1.0

	# --- Background -----------------------------------------------------------
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.12, 0.13, 0.18, 1)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	# --- Centered VBox --------------------------------------------------------
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	center.add_child(vbox)

	# Title
	var title := Label.new()
	title.text = "Match 3"
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55, 1))
	title.add_theme_font_size_override("font_size", 56)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size   = Vector2(420, 0)
	vbox.add_child(title)

	# Subtitle
	var subtitle := Label.new()
	subtitle.text = "A Roguelike Match-3 Game"
	subtitle.add_theme_color_override("font_color", Color(0.65, 0.70, 0.85, 1))
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(subtitle)

	# Spacer
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 28)
	vbox.add_child(spacer)

	# New Game button
	_new_game_button = Button.new()
	_new_game_button.text = "New Game"
	_new_game_button.custom_minimum_size = Vector2(420, 62)
	_new_game_button.add_theme_font_size_override("font_size", 24)
	_new_game_button.pressed.connect(_on_new_game_pressed)
	vbox.add_child(_new_game_button)

	# Continue button
	_continue_button = Button.new()
	_continue_button.custom_minimum_size = Vector2(420, 62)
	_continue_button.add_theme_font_size_override("font_size", 24)
	_continue_button.pressed.connect(_on_continue_pressed)
	vbox.add_child(_continue_button)

	# How To Play button — opens a modal with quick-start instructions.
	# Sized smaller than New Game / Continue (secondary action) but bigger
	# text than Debug Menu (it's user-facing, not dev-only).
	var htp_btn := Button.new()
	htp_btn.text = "How to Play"
	htp_btn.custom_minimum_size = Vector2(420, 46)
	htp_btn.add_theme_font_size_override("font_size", 20)
	htp_btn.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95, 1))
	htp_btn.pressed.connect(_on_how_to_play_pressed)
	vbox.add_child(htp_btn)

	# Glossary button — opens a modal explaining the terminology used in
	# joker / item / voucher descriptions (base points, cascade, super, etc.).
	# Same visual weight as How to Play.
	var glossary_btn := Button.new()
	glossary_btn.text = "Glossary"
	glossary_btn.custom_minimum_size = Vector2(420, 46)
	glossary_btn.add_theme_font_size_override("font_size", 20)
	glossary_btn.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95, 1))
	glossary_btn.pressed.connect(_on_glossary_pressed)
	vbox.add_child(glossary_btn)

	# Settings button — opens the Settings screen (home of the idle-hint toggle, #159).
	var settings_btn := Button.new()
	settings_btn.name = "SettingsButton"
	settings_btn.text = "Settings"
	settings_btn.custom_minimum_size = Vector2(420, 46)
	settings_btn.add_theme_font_size_override("font_size", 20)
	settings_btn.add_theme_color_override("font_color", Color(0.75, 0.85, 0.95, 1))
	settings_btn.pressed.connect(func(): get_tree().change_scene_to_file(SETTINGS_SCENE))
	vbox.add_child(settings_btn)

	# Debug Menu button — only visible when DEBUG_MENU_ENABLED is true.
	var debug_btn := Button.new()
	debug_btn.text = "Debug Menu"
	debug_btn.custom_minimum_size = Vector2(420, 46)
	debug_btn.add_theme_font_size_override("font_size", 18)
	debug_btn.add_theme_color_override("font_color", Color(0.55, 0.80, 0.65, 1))
	debug_btn.pressed.connect(_on_debug_menu_pressed)
	debug_btn.visible = RunData.DEBUG_MENU_ENABLED
	vbox.add_child(debug_btn)

	# Quit button — desktop only. On web the player just closes the tab, and
	# get_tree().quit() is a no-op in the browser anyway, so we omit the button
	# (and its leading separator) entirely on the web export.
	if not OS.has_feature("web"):
		var sep := HSeparator.new()
		sep.add_theme_constant_override("separation", 8)
		vbox.add_child(sep)

		var quit_btn := Button.new()
		quit_btn.text = "Quit"
		quit_btn.custom_minimum_size = Vector2(420, 46)
		quit_btn.add_theme_font_size_override("font_size", 18)
		quit_btn.add_theme_color_override("font_color", Color(0.65, 0.55, 0.55, 1))
		quit_btn.pressed.connect(func(): get_tree().quit())
		vbox.add_child(quit_btn)

	# --- Version label (bottom-right) ----------------------------------------
	var ver := Label.new()
	ver.anchor_left   = 1.0
	ver.anchor_top    = 1.0
	ver.anchor_right  = 1.0
	ver.anchor_bottom = 1.0
	ver.offset_left   = -240.0
	ver.offset_top    = -36.0
	ver.text          = "match3 prototype  •  Round 1+"
	ver.add_theme_color_override("font_color", Color(0.45, 0.48, 0.60, 1))
	ver.add_theme_font_size_override("font_size", 14)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ver.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(ver)

	# --- Build version (bottom-left) -----------------------------------------
	# Tracks RunData.VERSION which is bumped to the upcoming PR number on every
	# wrapup. Players citing a "version X" in feedback maps 1:1 to a merged PR.
	var build := Label.new()
	build.anchor_left   = 0.0
	build.anchor_top    = 1.0
	build.anchor_right  = 0.0
	build.anchor_bottom = 1.0
	build.offset_left   = 12.0
	build.offset_top    = -36.0
	build.offset_right  = 240.0
	build.text          = "version %s" % RunData.VERSION
	build.add_theme_color_override("font_color", Color(0.45, 0.48, 0.60, 1))
	build.add_theme_font_size_override("font_size", 14)
	build.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	build.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(build)

	_refresh_continue_button()
	PlaytestBoot.screen_ready(self, "menu")


func _refresh_continue_button() -> void:
	if RunData.has_save():
		var round_num: int = RunData.peek_save_round()
		_continue_button.disabled = false
		if round_num > 0:
			var ante: int = (round_num - 1) / RunData.ROUNDS_PER_ANTE + 1
			var ria: int = (round_num - 1) % RunData.ROUNDS_PER_ANTE + 1
			_continue_button.text = "Continue  (Ante %d · Round %d)" % [ante, ria]
		else:
			_continue_button.text = "Continue Run"
	else:
		_continue_button.disabled = true
		_continue_button.text = "Continue  (no save)"


func _on_debug_menu_pressed() -> void:
	DebugMenu.caller = "start_menu"
	get_tree().change_scene_to_file("res://scenes/DebugMenu.tscn")


func _on_new_game_pressed() -> void:
	var round_num: int = RunData.peek_save_round()
	if round_num >= 2:
		_show_new_game_confirm(round_num)
	else:
		_start_new_game()


func _show_new_game_confirm(round_num: int) -> void:
	var ante: int = (round_num - 1) / RunData.ROUNDS_PER_ANTE + 1
	var ria: int = (round_num - 1) % RunData.ROUNDS_PER_ANTE + 1
	var dialog := ConfirmationDialog.new()
	dialog.title = "Start New Game?"
	dialog.dialog_text = (
		"You have a run in progress at Ante %d · Round %d.\n" +
		"Starting a new game will overwrite your save.\n\n" +
		"Are you sure?"
	) % [ante, ria]
	dialog.ok_button_text = "Yes, Start Over"
	dialog.cancel_button_text = "No, Go Back"
	add_child(dialog)
	dialog.confirmed.connect(_start_new_game)
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()


func _start_new_game() -> void:
	RunData.delete_save()
	RunData.start_new_run()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")


func _on_continue_pressed() -> void:
	var scene_hint: String = RunData.load_game()
	if scene_hint == "shop":
		get_tree().change_scene_to_file("res://scenes/Shop.tscn")
	elif scene_hint == "round_intro":
		get_tree().change_scene_to_file("res://scenes/RoundIntro.tscn")
	else:
		get_tree().change_scene_to_file("res://scenes/Main.tscn")


# --- How To Play modal -----------------------------------------------------
# Lives on its own CanvasLayer so it sits above every Control on the start
# menu and dims the rest of the screen. Built in code (matching the rest of
# this scene); torn down on close so a second open is a fresh instance.

func _on_how_to_play_pressed() -> void:
	if _how_to_play_layer != null:
		return  # already open
	_how_to_play_layer = CanvasLayer.new()
	_how_to_play_layer.layer = 10
	add_child(_how_to_play_layer)

	# Dim background — click anywhere outside the panel to close.
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.05, 0.06, 0.10, 0.78)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_close_how_to_play()
	)
	_how_to_play_layer.add_child(dim)

	# Centered panel. Block clicks so background-click-to-close fires only
	# on the dim area, not on the panel itself.
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.custom_minimum_size = Vector2(760, 620)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_how_to_play_layer.add_child(panel)

	# Center the panel manually since PRESET_CENTER anchors it to 0,0 of the
	# viewport center but offsets need to account for the custom size.
	panel.offset_left   = -380.0
	panel.offset_top    = -310.0
	panel.offset_right  =  380.0
	panel.offset_bottom =  310.0

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left",   28)
	margin.add_theme_constant_override("margin_right",  28)
	margin.add_theme_constant_override("margin_top",    24)
	margin.add_theme_constant_override("margin_bottom", 24)
	panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	margin.add_child(vbox)

	# Title
	var title := Label.new()
	title.text = "How to Play"
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55, 1))
	title.add_theme_font_size_override("font_size", 34)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	# Body. fit_content stays FALSE: when true, the RichTextLabel grows to
	# match its content height and the scroll bar never appears (there's
	# nothing to scroll because the label IS the content height). With
	# fit_content=false + SIZE_EXPAND_FILL, the label takes the panel's
	# remaining vertical space and scrolls inside it.
	var body := RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = false
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.scroll_active = true
	body.add_theme_font_size_override("normal_font_size", 16)
	body.add_theme_font_size_override("bold_font_size",   16)
	body.text = _how_to_play_text()
	vbox.add_child(body)

	# Close button
	var close_btn := Button.new()
	close_btn.text = "Got it"
	close_btn.custom_minimum_size = Vector2(0, 48)
	close_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	close_btn.add_theme_font_size_override("font_size", 20)
	close_btn.pressed.connect(_close_how_to_play)
	vbox.add_child(close_btn)


func _close_how_to_play() -> void:
	if _how_to_play_layer != null:
		_how_to_play_layer.queue_free()
		_how_to_play_layer = null


# --- Glossary modal --------------------------------------------------------
# Uses GameUI.open_text_modal to render the shared glossary content. Pattern
# mirrors How to Play but doesn't duplicate the modal-building boilerplate.

func _on_glossary_pressed() -> void:
	if _glossary_layer != null:
		return
	_glossary_layer = GameUI.open_text_modal(self, "Glossary", GameUI.glossary_text(),
			func(): _glossary_layer = null)


# Content kept ASCII / Latin-1 only — emoji and Unicode geometric shapes
# tofu on the itch.io web build (CLAUDE.md "more broadly" note). Em-dash —,
# middle-dot ·, bullet •, and the U+00D7 × glyph are all confirmed-rendering.
func _how_to_play_text() -> String:
	return (
		"[b]Goal:[/b] beat all 8 antes. Each ante is 2 normal rounds plus 1 boss round.\n\n"
		+ "[b]A round[/b]\n"
		+ "• Click two adjacent candies to swap them.\n"
		+ "• Three or more matching shapes in a row or column clears them and scores.\n"
		+ "• No match? The swap reverts — no cost.\n"
		+ "• Hit the round's target before your swaps run out.\n\n"
		+ "[b]Cascades[/b]\n"
		+ "When candies clear, new ones fall in from above. Chained matches stack a score multiplier — bigger cascades = much bigger scores.\n\n"
		+ "[b]Super candies[/b]\n"
		+ "• Match 4-in-a-row, 5+, an intersection (T/L/+), or a 2×2 square to spawn a glowing super candy.\n"
		+ "• Only works if you own a joker for that shape.\n"
		+ "• Match the super in any 3+ group to trigger its joker's effect.\n\n"
		+ "[b]The shop[/b]\n"
		+ "Between rounds, spend gold (earned from leftover swaps) on:\n"
		+ "• [b]Jokers[/b] — 5 slots, change the game's rules. Build synergies across the run.\n"
		+ "• [b]Items[/b] — passive boosts that stack with copies.\n"
		+ "• [b]Consumables[/b] — one-shot tools (banked swaps, color converters, wildcards, ...).\n"
		+ "• [b]Vouchers[/b] — 1 offered per ante, persist for the whole run.\n\n"
		+ "[b]Bosses[/b]\n"
		+ "Every 3rd round is a boss with a special modifier — gravity flips, color blocking, bombs that tick down, layered jelly, and more. Read the boss banner at round start and plan around it.\n\n"
		+ "[b]Tips[/b]\n"
		+ "• Gold earns interest at end of round (+10 per 50, capped). Hoarding pays off.\n"
		+ "• Reroll the shop if you don't see anything good — but reroll cost climbs.\n"
		+ "• Watch for joker combos: pairing a shape joker with effects like Echo, Sniper, or Patience is Key creates strong builds."
	)

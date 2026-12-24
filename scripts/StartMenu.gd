extends Control

# Start Menu — first scene on launch. Builds its own UI in code so the .tscn
# stays minimal (just the root Control with this script attached) and Godot's
# scene importer can't strip nodes it doesn't recognize.
#
# Layout:
#   AeroBackdrop — animated sky (#366), day or night
#   CenterContainer (full-screen) → VBoxContainer:
#       TitleRow          "Match 3" between two trios of candies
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

	add_child(AeroBackdrop.new())

	# --- Centered VBox --------------------------------------------------------
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 14)
	center.add_child(vbox)

	# Title between two trios of candies
	var title_row := HBoxContainer.new()
	title_row.alignment = BoxContainer.ALIGNMENT_CENTER
	title_row.add_theme_constant_override("separation", 28)
	vbox.add_child(title_row)
	title_row.add_child(_candy_trio([0, 4, 2]))
	var title := Label.new()
	title.text = "Match 3"
	title.theme_type_variation = "ScreenTitle"
	title.add_theme_font_size_override("font_size", 76)
	title_row.add_child(title)
	title_row.add_child(_candy_trio([5, 1, 3]))

	# Subtitle
	var subtitle := Label.new()
	subtitle.text = "A Roguelike Match-3 Game"
	subtitle.theme_type_variation = "GlassLabel"
	subtitle.add_theme_font_size_override("font_size", 20)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(subtitle)

	# Spacer
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 10)
	vbox.add_child(spacer)

	# New Game button
	_new_game_button = Button.new()
	_new_game_button.theme_type_variation = "PrimaryButton"
	_new_game_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_new_game_button.text = "New Game"
	_new_game_button.custom_minimum_size = Vector2(420, 62)
	_new_game_button.add_theme_font_size_override("font_size", 24)
	_new_game_button.pressed.connect(_on_new_game_pressed)
	vbox.add_child(_new_game_button)

	# Continue button
	_continue_button = Button.new()
	_continue_button.theme_type_variation = "SecondaryButton"
	_continue_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_continue_button.custom_minimum_size = Vector2(420, 62)
	_continue_button.add_theme_font_size_override("font_size", 24)
	_continue_button.pressed.connect(_on_continue_pressed)
	vbox.add_child(_continue_button)

	# How To Play button — opens a modal with quick-start instructions.
	# Sized smaller than New Game / Continue (secondary action) but bigger
	# text than Debug Menu (it's user-facing, not dev-only).
	var htp_btn := Button.new()
	htp_btn.theme_type_variation = "QuietButton"
	htp_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	htp_btn.text = "How to Play"
	htp_btn.custom_minimum_size = Vector2(420, 46)
	htp_btn.add_theme_font_size_override("font_size", 20)
	htp_btn.pressed.connect(_on_how_to_play_pressed)
	vbox.add_child(htp_btn)

	# Glossary button — opens a modal explaining the terminology used in
	# joker / item / voucher descriptions (base points, cascade, super, etc.).
	# Same visual weight as How to Play.
	var glossary_btn := Button.new()
	glossary_btn.theme_type_variation = "QuietButton"
	glossary_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	glossary_btn.text = "Glossary"
	glossary_btn.custom_minimum_size = Vector2(420, 46)
	glossary_btn.add_theme_font_size_override("font_size", 20)
	glossary_btn.pressed.connect(_on_glossary_pressed)
	vbox.add_child(glossary_btn)

	# Settings button — opens the Settings screen (home of the idle-hint toggle, #159).
	var settings_btn := Button.new()
	settings_btn.theme_type_variation = "QuietButton"
	settings_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	settings_btn.name = "SettingsButton"
	settings_btn.text = "Settings"
	settings_btn.custom_minimum_size = Vector2(420, 46)
	settings_btn.add_theme_font_size_override("font_size", 20)
	settings_btn.pressed.connect(func(): get_tree().change_scene_to_file(SETTINGS_SCENE))
	vbox.add_child(settings_btn)

	# Debug Menu button — only visible when DEBUG_MENU_ENABLED is true.
	var debug_btn := Button.new()
	debug_btn.theme_type_variation = "QuietButton"
	debug_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	debug_btn.text = "Debug Menu"
	debug_btn.custom_minimum_size = Vector2(420, 46)
	debug_btn.add_theme_font_size_override("font_size", 18)
	debug_btn.pressed.connect(_on_debug_menu_pressed)
	debug_btn.visible = RunData.DEBUG_MENU_ENABLED
	vbox.add_child(debug_btn)

	# Quit button — desktop only. On web the player just closes the tab, and
	# get_tree().quit() is a no-op in the browser anyway, so we omit the button
	# entirely on the web export.
	if not OS.has_feature("web"):
		var quit_btn := Button.new()
		quit_btn.theme_type_variation = "QuietButton"
		quit_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		quit_btn.text = "Quit"
		quit_btn.custom_minimum_size = Vector2(420, 46)
		quit_btn.add_theme_font_size_override("font_size", 18)
		quit_btn.pressed.connect(func(): get_tree().quit())
		vbox.add_child(quit_btn)

	# --- Version label (bottom-right) ----------------------------------------
	var ver := Label.new()
	ver.anchor_left   = 1.0
	ver.anchor_top    = 1.0
	ver.anchor_right  = 1.0
	ver.anchor_bottom = 1.0
	ver.offset_left   = -252.0
	ver.offset_top    = -36.0
	ver.offset_right  = -12.0
	ver.text          = "match3 prototype  •  Round 1+"
	ver.theme_type_variation = "GlassLabel"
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
	build.theme_type_variation = "GlassLabel"
	build.add_theme_font_size_override("font_size", 14)
	build.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	build.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(build)

	_refresh_continue_button()
	PlaytestBoot.screen_ready(self, "menu")


# Three candies, the middle one a little higher.
func _candy_trio(types: Array) -> Control:
	var box := Control.new()
	box.custom_minimum_size = Vector2(196, 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for i in range(types.size()):
		# Drawn, not real Tiles: those also show the run's state, so leaving a
		# Blackout round crossed out one of the title's candies.
		var type: int = types[i]
		var candy := Node2D.new()
		candy.position = Vector2(30 + 68 * i, 44 if i == 1 else 62)
		candy.draw.connect(func(): CandyArt.draw_candy(candy, type, Tile.COLORS[type]))
		box.add_child(candy)
	return box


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
	GameUI.open_confirm(self, "Start New Game?",
			("You have a run in progress at Ante %d · Round %d.\n" +
			"Starting a new game will overwrite your save.") % [ante, ria],
			"Yes, Start Over", "No, Go Back", _start_new_game)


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

func _on_how_to_play_pressed() -> void:
	if _how_to_play_layer != null:
		return  # already open
	_how_to_play_layer = GameUI.open_text_modal(self, "How to Play", _how_to_play_text(),
			func(): _how_to_play_layer = null)


# --- Glossary modal --------------------------------------------------------
# The same shared modal, with the glossary the Shop also shows.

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
		+ "• So does a 2×2 square of one shape.\n"
		+ "• No match? The swap reverts — no cost.\n"
		+ "• Hit the round's target before your swaps run out.\n\n"
		+ "[b]Cascades[/b]\n"
		+ "When candies clear, new ones fall in from above. Chained matches stack a score multiplier — bigger cascades = much bigger scores.\n\n"
		+ "[b]Super candies[/b]\n"
		+ "• Match 4-in-a-row, 5+, an intersection (T/L/+), or a 2×2 square to spawn a glowing super candy.\n"
		+ "• A super candy only spawns if you own a joker for that shape.\n"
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
		+ "• Gold earns interest at end of round (+10" + CoinGlyph.CHAR + " per 50" + CoinGlyph.CHAR + ", capped). Hoarding pays off.\n"
		+ "• Reroll the shop if you don't see anything good — but reroll cost climbs.\n"
		+ "• Watch for joker combos: pairing a shape joker with effects like Echo, Sniper, or Patience is Key creates strong builds."
	)

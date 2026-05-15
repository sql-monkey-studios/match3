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
#   VersionLabel    — pinned bottom-right (prototype tag)
#   BuildLabel      — pinned bottom-left ("version 0.<PR#>", from RunData.VERSION)

var _new_game_button: Button
var _continue_button: Button


func _ready() -> void:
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

extends Control

# Settings screen, reached from the StartMenu "Settings" button. Built in code
# like StartMenu. Home for player preferences persisted by Settings.gd; the
# idle-hint toggle (#92) is the first resident.

const BACK_SCENE: String = "res://scenes/StartMenu.tscn"

var idle_hint_toggle: CheckButton
var drag_swap_toggle: CheckButton
var night_toggle: CheckButton
var motion_toggle: CheckButton
var sfx_option: OptionButton


func _ready() -> void:
	anchor_right  = 1.0
	anchor_bottom = 1.0

	add_child(AeroBackdrop.new())

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 22)
	center.add_child(vbox)

	var title := Label.new()
	title.text = "Settings"
	title.theme_type_variation = "ScreenTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size = Vector2(420, 0)
	vbox.add_child(title)

	var panel := PanelContainer.new()
	panel.theme_type_variation = "GlassPanelContainer"
	vbox.add_child(panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 6)
	panel.add_child(rows)

	idle_hint_toggle = _add_toggle(rows, "IdleHintToggle", "Idle hint (highlight a move after 10s)",
			Settings.idle_hint_enabled(), func(on: bool): Settings.set_idle_hint_enabled(on))
	drag_swap_toggle = _add_toggle(rows, "DragSwapToggle", "Drag to swap (hold and swipe)",
			Settings.drag_swap_enabled(), func(on: bool): Settings.set_drag_swap_enabled(on))
	night_toggle = _add_toggle(rows, "NightToggle", "Night look",
			AeroTheme.mood == AeroStyle.NIGHT, _on_night_toggled)
	motion_toggle = _add_toggle(rows, "MotionToggle", "Reduce motion (no pops, sparkles or drifting sky)",
			Settings.reduce_motion(), func(on: bool): Settings.set_reduce_motion(on))
	sfx_option = _add_sfx_row(rows)

	var back := Button.new()
	back.name = "BackButton"
	back.text = "Back"
	back.theme_type_variation = "SecondaryButton"
	back.custom_minimum_size = Vector2(420, 48)
	back.add_theme_font_size_override("font_size", 20)
	back.pressed.connect(func(): get_tree().change_scene_to_file(BACK_SCENE))
	vbox.add_child(back)
	PlaytestBoot.screen_ready(self, "settings")


func _add_toggle(rows: VBoxContainer, node_name: String, text: String, on: bool, changed: Callable) -> CheckButton:
	var toggle := CheckButton.new()
	toggle.name = node_name
	toggle.text = text
	toggle.theme_type_variation = "GlassToggle"
	toggle.custom_minimum_size = Vector2(540, 52)
	toggle.add_theme_font_size_override("font_size", 20)
	toggle.button_pressed = on
	toggle.toggled.connect(changed)
	rows.add_child(toggle)
	return toggle


# Sound effects (#426): On / Quiet / Off, in Settings.SFX_LEVELS order. Picking one
# applies at once, since Sfx reads the setting on every sound.
func _add_sfx_row(rows: VBoxContainer) -> OptionButton:
	var row := HBoxContainer.new()
	row.name = "SfxRow"
	row.custom_minimum_size = Vector2(540, 52)
	rows.add_child(row)
	var label := Label.new()
	label.text = "Sound effects"
	label.theme_type_variation = "GlassLabel"
	label.add_theme_font_size_override("font_size", 20)
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(label)
	var option := OptionButton.new()
	option.name = "SfxOption"
	option.theme_type_variation = "AeroOption"
	option.get_popup().theme_type_variation = "AeroMenu"
	for text in ["On", "Quiet", "Off"]:
		option.add_item(text)
	option.selected = Settings.SFX_LEVELS.find(Settings.sfx_level())
	option.item_selected.connect(func(i: int): Settings.set_sfx_level(Settings.SFX_LEVELS[i]))
	row.add_child(option)
	option.add_theme_font_size_override("font_size", 20)
	option.get_popup().add_theme_font_size_override("font_size", 20)
	option.custom_minimum_size = Vector2(150, 40)
	option.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return option


# Day / Night (#366): shows at once and is kept for the next start.
func _on_night_toggled(on: bool) -> void:
	var mood: String = AeroStyle.NIGHT if on else AeroStyle.DAY
	Settings.set_mood(mood)
	AeroTheme.set_mood(mood)

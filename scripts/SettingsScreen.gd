extends Control

# Settings screen, reached from the StartMenu "Settings" button. Built in code
# like StartMenu. Home for player preferences persisted by Settings.gd; the
# idle-hint toggle (#92) is the first resident.

const BACK_SCENE: String = "res://scenes/StartMenu.tscn"

var idle_hint_toggle: CheckButton
var drag_swap_toggle: CheckButton


func _ready() -> void:
	anchor_right  = 1.0
	anchor_bottom = 1.0

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.12, 0.13, 0.18, 1)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 18)
	center.add_child(vbox)

	var title := Label.new()
	title.text = "Settings"
	title.add_theme_color_override("font_color", Color(0.95, 0.85, 0.55, 1))
	title.add_theme_font_size_override("font_size", 48)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.custom_minimum_size = Vector2(420, 0)
	vbox.add_child(title)

	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(0, 20)
	vbox.add_child(spacer)

	idle_hint_toggle = CheckButton.new()
	idle_hint_toggle.name = "IdleHintToggle"
	idle_hint_toggle.text = "Idle hint (highlight a move after 10s)"
	idle_hint_toggle.custom_minimum_size = Vector2(420, 52)
	idle_hint_toggle.add_theme_font_size_override("font_size", 20)
	idle_hint_toggle.button_pressed = Settings.idle_hint_enabled()
	idle_hint_toggle.toggled.connect(func(on: bool): Settings.set_idle_hint_enabled(on))
	vbox.add_child(idle_hint_toggle)

	drag_swap_toggle = CheckButton.new()
	drag_swap_toggle.name = "DragSwapToggle"
	drag_swap_toggle.text = "Drag to swap (hold, drag, release)"
	drag_swap_toggle.custom_minimum_size = Vector2(420, 52)
	drag_swap_toggle.add_theme_font_size_override("font_size", 20)
	drag_swap_toggle.button_pressed = Settings.drag_swap_enabled()
	drag_swap_toggle.toggled.connect(func(on: bool): Settings.set_drag_swap_enabled(on))
	vbox.add_child(drag_swap_toggle)

	var back := Button.new()
	back.name = "BackButton"
	back.text = "Back"
	back.custom_minimum_size = Vector2(420, 46)
	back.add_theme_font_size_override("font_size", 20)
	back.pressed.connect(func(): get_tree().change_scene_to_file(BACK_SCENE))
	vbox.add_child(back)
	PlaytestBoot.screen_ready(self, "settings")

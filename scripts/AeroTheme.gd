extends Node

# Autoload "AeroTheme": keeps the project theme (gui/theme/custom,
# assets/theme/aero_theme.tres) in step with the current mood. The project theme
# is the one that reaches every control, including those under a CanvasLayer (a
# theme set on the root window does not), and editing it restyles live controls.
# Code that draws or uses BBCode reads AeroTheme.color(token) and redraws on
# mood_changed.

signal mood_changed(mood: String)

const TOOLTIP_WIDTH: float = 380.0   # Godot never wraps a tooltip by itself (#396)

var mood: String = AeroStyle.DAY


func _ready() -> void:
	_add_glyph_fallback()
	add_child(AeroMotion.new())
	set_mood(Settings.mood())
	get_tree().node_added.connect(_wrap_tooltip)


# Every hover text opens as a PopupPanel with a Label in it, sized right after it
# enters the tree: wrap the text here, for all screens at once.
func _wrap_tooltip(node: Node) -> void:
	if not (node is PopupPanel and node.theme_type_variation == &"TooltipPanel"):
		return
	for label in node.get_children():
		if label is Label:
			label.text = wrap_text(label.text, label.get_theme_font("font"), label.get_theme_font_size("font_size"), TOOLTIP_WIDTH)


# `text` with line breaks put in so no line is wider than `width`. A word that is
# wider by itself keeps its own line. Drops the \r that a line break inside a string
# literal carries on Windows (it draws as a second break).
static func wrap_text(text: String, font: Font, font_size: int, width: float) -> String:
	var out: PackedStringArray = []
	for paragraph in text.replace("\r", "").split("\n"):
		var line: String = ""
		for word in paragraph.split(" "):
			var longer: String = word if line == "" else line + " " + word
			if line != "" and font.get_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > width:
				out.append(line)
				line = word
			else:
				line = longer
		out.append(line)
	return "\n".join(out)


# Show `m` now. Does not save it: the player's choice goes through
# Settings.set_mood, and a playtest's mood= must not touch the settings file.
func set_mood(m: String) -> void:
	mood = m if AeroStyle.MOODS.has(m) else AeroStyle.DAY
	var theme: Theme = ThemeDB.get_project_theme()
	if theme != null:
		# Godot restyles every control after each change to the live theme, and
		# filling it makes hundreds: hold them back and send one (#463).
		theme.set_block_signals(true)
		AeroStyle.fill_theme(theme, mood)
		theme.set_block_signals(false)
		theme.emit_changed()
	mood_changed.emit(mood)


func color(token: String) -> Color:
	return AeroStyle.color(token, mood)


# BBCode with token names in its colour tags, e.g. "[color=accent_red]BOSS[/color]".
func tint(bbcode: String) -> String:
	return AeroStyle.tint(bbcode, mood)


# A character Nunito and the coin font (the theme's own fallback, #392) both lack
# is drawn with the engine font, as before Nunito. The web build has no system
# fonts to fall back on.
func _add_glyph_fallback() -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	if theme == null:
		return
	for item in ["normal_font", "bold_font", "italics_font", "bold_italics_font"]:
		var font: Font = theme.get_font(item, "RichTextLabel")
		if not font.fallbacks.has(ThemeDB.fallback_font):
			var chain: Array[Font] = font.fallbacks.duplicate()
			chain.append(ThemeDB.fallback_font)
			font.fallbacks = chain

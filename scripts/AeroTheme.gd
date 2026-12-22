extends Node

# Autoload "AeroTheme": keeps the project theme (gui/theme/custom,
# assets/theme/aero_theme.tres) in step with the current mood. The project theme
# is the one that reaches every control, including those under a CanvasLayer (a
# theme set on the root window does not), and editing it restyles live controls.
# Code that draws or uses BBCode reads AeroTheme.color(token) and redraws on
# mood_changed.

signal mood_changed(mood: String)

var mood: String = AeroStyle.DAY


func _ready() -> void:
	_add_glyph_fallback()
	add_child(AeroMotion.new())
	set_mood(Settings.mood())


# Show `m` now. Does not save it: the player's choice goes through
# Settings.set_mood, and a playtest's mood= must not touch the settings file.
func set_mood(m: String) -> void:
	mood = m if AeroStyle.MOODS.has(m) else AeroStyle.DAY
	var theme: Theme = ThemeDB.get_project_theme()
	if theme != null:
		AeroStyle.fill_theme(theme, mood)
	mood_changed.emit(mood)


func color(token: String) -> Color:
	return AeroStyle.color(token, mood)


# BBCode with token names in its colour tags, e.g. "[color=accent_red]BOSS[/color]".
func tint(bbcode: String) -> String:
	return AeroStyle.tint(bbcode, mood)


# A character Nunito lacks is drawn with the engine font, as before Nunito. The
# web build has no system fonts to fall back on.
func _add_glyph_fallback() -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	if theme == null:
		return
	for item in ["normal_font", "bold_font", "italics_font", "bold_italics_font"]:
		var font: Font = theme.get_font(item, "RichTextLabel")
		if font.fallbacks.is_empty():
			font.fallbacks = [ThemeDB.fallback_font]

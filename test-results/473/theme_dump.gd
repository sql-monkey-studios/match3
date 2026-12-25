extends SceneTree

# Writes down everything AeroStyle builds, in both moods: every colour, font,
# size, icon and stylebox of the filled theme, and every shop card panel. Boxes
# are listed property by property and pictures by a hash of their pixels, so two
# versions of AeroStyle give the same file only if they look the same.
#   godot --headless --path . -s test-results/473/theme_dump.gd -- --out=<file>

const KINDS: Dictionary = {
	Theme.DATA_TYPE_COLOR: "color", Theme.DATA_TYPE_CONSTANT: "constant",
	Theme.DATA_TYPE_FONT: "font", Theme.DATA_TYPE_FONT_SIZE: "font_size",
	Theme.DATA_TYPE_ICON: "icon", Theme.DATA_TYPE_STYLEBOX: "stylebox"}

var _lines: PackedStringArray = []


func _initialize() -> void:
	var style: GDScript = load("res://scripts/AeroStyle.gd")   # at run time: it needs the autoloads
	var out: String = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	for mood in style.MOODS:
		var theme: Theme = load("res://assets/theme/aero_theme.tres").duplicate()
		style.fill_theme(theme, mood)
		var types: Array = Array(theme.get_type_list())
		types.sort()
		for type in types:
			_lines.append("%s %s : %s" % [mood, type, theme.get_type_variation_base(type)])
			for data in KINDS:
				var names: Array = Array(theme.get_theme_item_list(data, type))
				names.sort()
				for item in names:
					_lines.append("%s %s %s %s = %s" % [mood, type, KINDS[data], item, _text(theme.get_theme_item(data, item, type))])
		for rarity in ["", "common", "uncommon", "rare", "legendary", "upgrade", "unknown"]:
			for negative in [false, true]:
				_lines.append("%s card %s %s = %s" % [mood, rarity, negative, _text(style.card_box(rarity, negative, mood))])
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string("\n".join(_lines) + "\n")
	file.close()
	print("%d lines written" % _lines.size())
	quit()


func _text(value: Variant) -> String:
	if value is Texture2D:
		var img: Image = value.get_image()
		return "picture %s %s" % [img.get_size(), img.get_data().hex_encode().sha256_text()]
	if value is Font:
		return "font " + value.resource_path
	if value is StyleBox:
		var parts: PackedStringArray = [value.get_class()]
		for prop in value.get_property_list():
			if prop.usage & PROPERTY_USAGE_STORAGE and not prop.name in ["script", "resource_name", "resource_path", "resource_local_to_scene", "resource_scene_unique_id"]:
				parts.append("%s=%s" % [prop.name, _text(value.get(prop.name))])
		return " ".join(parts)
	return str(value)

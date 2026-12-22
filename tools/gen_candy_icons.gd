extends SceneTree

# Writes the six HUD candy icons from CandyArt's outlines and Tile.COLORS, so the
# HUD matches the board. Run it after changing either, then commit the SVGs:
#   godot --headless --path . -s tools/gen_candy_icons.gd

func _initialize() -> void:
	var art: GDScript = load("res://scripts/CandyArt.gd")
	var colors: Array = load("res://scripts/Tile.gd").COLORS
	for t in range(6):
		var path: String = load("res://scripts/GameUI.gd").shape_icon_path(t)
		var f := FileAccess.open(path, FileAccess.WRITE)
		f.store_string(art.icon_svg(t, colors[t]))
		f.close()
		print("wrote ", path)
	quit()

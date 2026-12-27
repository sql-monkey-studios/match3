extends RefCounted

# See shots.gd.

const OUT: String = "res://test-results/485/"
const STARTERS: Array = ["jelly_starter", "color_starter", "super_starter"]

var tree: SceneTree


func run(t: SceneTree) -> void:
	tree = t
	PlaytestBoot.no_save = true
	# [file, mood, upgrades owned, color copies, the color printed on the card]
	await _shop("shop_day_none_owned", "day", {}, {}, 5)
	await _shop("shop_day", "day", {"jelly_starter": 1, "super_starter": 1}, {5: 2, 0: 1}, 5)
	await _shop("shop_night", "night", {"jelly_starter": 2, "super_starter": 2}, {5: 8, 0: 1, 1: 1, 2: 1, 3: 1, 4: 1}, 5)
	await _round("round_super", "day", ["row_clearer", "area_bomb"], {"super_starter": 1, "jelly_starter": 1}, {5: 2, 0: 1})
	await _round("round_wildcard", "day", [], {"super_starter": 1}, {})
	await _repaint()


func _shop(file: String, mood: String, upgrades: Dictionary, colors: Dictionary, color: int) -> void:
	seed(485)
	AeroTheme.set_mood(mood)
	Scenarios.apply_setup({"gold": 500, "upgrades": upgrades, "color_copies": colors})
	var shop: Node = load("res://scenes/Shop.tscn").instantiate()
	tree.root.add_child(shop)
	await tree.create_timer(0.3).timeout
	shop.current_upgrade_ids = STARTERS.duplicate()
	shop.current_upgrade_color = color
	shop._refresh_all()
	await _save(file, 1.0)
	shop.queue_free()
	await tree.process_frame


func _round(file: String, mood: String, jokers: Array, upgrades: Dictionary, colors: Dictionary) -> void:
	seed(485)
	AeroTheme.set_mood(mood)
	Scenarios.apply_setup({"jokers": jokers, "upgrades": upgrades, "color_copies": colors})
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	tree.root.add_child(main)
	await _save(file, 1.5)
	var wild: Array = []
	for x in range(8):
		for y in range(8):
			var t = main.get_node("Board").grid[x][y]
			if t.is_wildcard:
				wild.append("(%d, %d) %s" % [x, y, "super " + str(t.shape_type) if t.is_super else "wildcard"])
	print("%s: %s" % [file, wild])
	main.queue_free()
	await tree.process_frame


# The color_starter_repaint scenario: before the swap, while the candy turns, and settled.
func _repaint() -> void:
	seed(485)
	AeroTheme.set_mood("day")
	var sc: Dictionary = Scenarios.by_name("color_starter_repaint")
	Scenarios.apply_setup(sc)
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	tree.root.add_child(main)
	var board: Node = main.get_node("Board")
	await tree.create_timer(0.3).timeout
	board.deserialize(Scenarios.board_data(sc))
	await _save("repaint_before", 0.8)
	board._try_swap(sc.swap[0], sc.swap[1])
	while int(RunData.round_stats["cur"].get("color_repaints", 0)) == 0:
		await tree.process_frame
	await _save("repaint_during", 0.2)
	while board.busy:
		await tree.process_frame
	await _save("repaint_after", 0.8)
	print("repaints: %d" % RunData.round_stats["cur"].get("color_repaints", 0))
	main.queue_free()
	await tree.process_frame


func _save(file: String, wait: float) -> void:
	await tree.create_timer(wait).timeout
	tree.root.get_texture().get_image().save_png(OUT + file + ".png")
	print("saved %s.png" % file)

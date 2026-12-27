extends RefCounted

# See shots.gd.

const OUT: String = "res://test-results/153/"

var tree: SceneTree


func run(t: SceneTree) -> void:
	tree = t
	PlaytestBoot.no_save = true
	Board.viruses_on = false
	for mood in ["day", "night"]:
		await _colors(mood)
	await _appears()
	await _spread()


func _main(mood: String, sc: Dictionary) -> Node:
	seed(153)
	AeroTheme.set_mood(mood)
	Scenarios.apply_setup(sc)
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	tree.root.add_child(main)
	await tree.create_timer(0.5).timeout
	return main


# Columns 1 to 6 are the six colors. Rows from the top: plain candies, Viruses, shiny,
# charged, frozen, on jelly, glass for comparison.
func _colors(mood: String) -> void:
	var main: Node = await _main(mood, {})
	var cells: Dictionary = {}
	var viruses: Array = []
	var charged: Array = []
	var frozen: Dictionary = {}
	for i in range(6):
		for y in range(6):
			cells[Vector2i(i + 1, y)] = i
			if y > 0:
				viruses.append(Vector2i(i + 1, y))
		charged.append(Vector2i(i + 1, 3))
		frozen[Vector2i(i + 1, 4)] = 3
	var data: Dictionary = Scenarios.board_data({"cells": cells, "viruses": viruses, "charged": charged, "frozen": frozen})
	var jelly: Array = []
	for x in range(8):
		for y in range(8):
			jelly.append((1 + x % 2) if y == 5 and x >= 1 and x <= 6 else 0)
			if y == 2 and x >= 1 and x <= 6:
				data.grid[x][y]["sh"] = true
	data["jelly"] = jelly
	main.get_node("Board").deserialize(data)
	await _save("virus_colors_" + mood, 0.8)
	main.queue_free()
	await tree.process_frame


func _appears() -> void:
	var sc: Dictionary = Scenarios.by_name("virus_appears")
	var main: Node = await _main("day", sc)
	var board: Node = main.get_node("Board")
	board.deserialize(Scenarios.board_data(sc))
	board._virus_rng.seed = 153
	await board._try_swap(sc.swap[0], sc.swap[1])
	while board.busy:
		await tree.process_frame
	await _save("virus_hint", 0.8)
	main.queue_free()
	await tree.process_frame


# The virus_spread scenario: before the swap, while the neighbours turn, and settled.
func _spread() -> void:
	var sc: Dictionary = Scenarios.by_name("virus_spread")
	var main: Node = await _main("day", sc)
	var board: Node = main.get_node("Board")
	board.deserialize(Scenarios.board_data(sc))
	await _save("spread_before", 0.8)
	RunData.round_stats["cur"] = RunData.stats_new()
	board._try_swap(sc.swap[0], sc.swap[1])
	while int(RunData.round_stats["cur"].get("virus_recolors", 0)) == 0:
		await tree.process_frame
	await _save("spread_during", 0.12)
	while board.busy:
		await tree.process_frame
	await _save("spread_after", 0.8)
	print("virus recolors: %d" % RunData.round_stats["cur"].get("virus_recolors", 0))
	main.queue_free()
	await tree.process_frame


func _save(file: String, wait: float) -> void:
	await tree.create_timer(wait).timeout
	tree.root.get_texture().get_image().save_png(OUT + file + ".png")
	print("saved %s.png" % file)

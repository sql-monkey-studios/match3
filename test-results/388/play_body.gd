extends RefCounted
func run(tree: SceneTree) -> void:
	PlaytestBoot.no_save = true
	seed(388)
	Scenarios.apply_setup({"round": 1, "gold": 0, "jokers": [], "items": []})
	var main = load("res://scenes/Main.tscn").instantiate()
	tree.root.add_child(main)
	while main._joker_hud == null: await tree.process_frame
	await tree.create_timer(2.0).timeout
	var board = main.board
	print("start swaps=%d target=%d" % [RunData.moves_remaining, main.target_score])
	_shot(tree, "round_start")
	var guard: int = 0
	while RunData.moves_remaining > 0 and board.score < main.target_score and guard < 60:
		guard += 1
		while board.busy: await tree.process_frame
		var m: Dictionary = BoardMatcher.find_best_swap(board.grid, false)
		if m.is_empty():
			await tree.process_frame
			continue
		await board._try_swap(m.a, m.b)
		while board.busy: await tree.process_frame
		print("swap: score=%d swaps_left=%d" % [board.score, RunData.moves_remaining])
	await tree.create_timer(2.5).timeout
	print("end score=%d target=%d swaps_left=%d" % [board.score, main.target_score, RunData.moves_remaining])
	_shot(tree, "round_end")
func _shot(tree: SceneTree, label: String) -> void:
	tree.root.get_texture().get_image().save_png("res://test-results/388/%s.png" % label)

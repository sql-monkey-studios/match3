extends RefCounted


func _grid(moves: bool) -> Array:
	var grid: Array = []
	for x in range(8):
		var col: Array = []
		for y in range(8):
			var t: Tile = Tile.new()
			# With moves: random colors, no finished match. Without: a pattern no swap can match.
			t.type = randi() % 6 if moves else (x + y) % 2 + 3 * ((x / 2 + y / 2) % 2)
			col.append(t)
		grid.append(col)
	return grid


func _free_grid(grid: Array) -> void:
	for col in grid:
		for t in col:
			t.free()


func run() -> void:
	seed(461)
	for moves in [true, false]:
		var grids: Array = []
		while grids.size() < 20:
			var g: Array = _grid(moves)
			if BoardMatcher.find_all_matches(g).is_empty():
				grids.append(g)
			else:
				_free_grid(g)
		for search in ["has_valid_move", "find_only_swap", "find_best_swap"]:
			var worst: int = 0
			var total: int = 0
			for g in grids:
				var start: int = Time.get_ticks_usec()
				match search:
					"has_valid_move": BoardMatcher.has_valid_move(g)
					"find_only_swap": BoardMatcher.find_only_swap(g)
					"find_best_swap": BoardMatcher.find_best_swap(g)
				var took: int = Time.get_ticks_usec() - start
				total += took
				worst = maxi(worst, took)
			print("%-15s %-10s average %6.2f ms, worst %6.2f ms" % [search, "with moves" if moves else "no move", total / 20000.0, worst / 1000.0])
		for g in grids:
			_free_grid(g)

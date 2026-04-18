extends Node2D
class_name Board

# Emitted every time tiles resolve into a match and score increases.
signal score_changed(new_score: int)
# Emitted once per valid swap (after cascade fully resolves). Reverted swaps do NOT emit this.
signal move_made
# Emitted when the board is shuffled due to no valid moves existing.
signal board_shuffled

const GRID_WIDTH: int = 8
const GRID_HEIGHT: int = 8
const TILE_SIZE: int = 72          # pixel stride between cell centers
const NUM_TYPES: int = 6           # must be <= Tile.COLORS.size()

const SWAP_TIME: float = 0.15
const POP_TIME: float = 0.15
const FALL_TIME: float = 0.20
const REFILL_TIME: float = 0.25

const TileScene: PackedScene = preload("res://scenes/Tile.tscn")

const BASE_SCORE_PER_TILE: int = 10

# 2D array: grid[x][y] -> Tile or null.
var grid: Array = []
var selected: Vector2i = Vector2i(-1, -1)
var busy: bool = false
var score: int = 0


func _ready() -> void:
	randomize()
	_init_grid()


# --- Grid setup -------------------------------------------------------------

func _init_grid() -> void:
	grid.clear()
	for x in range(GRID_WIDTH):
		var col: Array = []
		for y in range(GRID_HEIGHT):
			col.append(null)
		grid.append(col)
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			_spawn_tile_at(x, y, _random_type_avoid_match(x, y))


func _random_type_avoid_match(x: int, y: int) -> int:
	# Avoid creating an initial 3-in-a-row by checking the two cells to the
	# left and the two cells above.
	var forbidden: Dictionary = {}
	if x >= 2 and grid[x - 1][y] != null and grid[x - 2][y] != null \
			and grid[x - 1][y].type == grid[x - 2][y].type:
		forbidden[grid[x - 1][y].type] = true
	if y >= 2 and grid[x][y - 1] != null and grid[x][y - 2] != null \
			and grid[x][y - 1].type == grid[x][y - 2].type:
		forbidden[grid[x][y - 1].type] = true
	var t: int = randi() % NUM_TYPES
	while forbidden.has(t):
		t = randi() % NUM_TYPES
	return t


func _spawn_tile_at(x: int, y: int, type: int) -> Node2D:
	var tile: Node2D = TileScene.instantiate()
	add_child(tile)
	tile.set_type(type)
	tile.position = _grid_to_pos(x, y)
	grid[x][y] = tile
	return tile


# --- Coordinate helpers -----------------------------------------------------

func _grid_to_pos(x: int, y: int) -> Vector2:
	# Tiles are centered inside their cell.
	return Vector2(x * TILE_SIZE + TILE_SIZE * 0.5, y * TILE_SIZE + TILE_SIZE * 0.5)


func _pos_to_grid(local_pos: Vector2) -> Vector2i:
	return Vector2i(int(floor(local_pos.x / TILE_SIZE)), int(floor(local_pos.y / TILE_SIZE)))


func _in_bounds(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < GRID_WIDTH and c.y < GRID_HEIGHT


# --- Input ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		var local: Vector2 = get_local_mouse_position()
		var cell: Vector2i = _pos_to_grid(local)
		if busy:
			return
		if not _in_bounds(cell):
			return
		_handle_click(cell)


func _handle_click(cell: Vector2i) -> void:
	if selected == Vector2i(-1, -1):
		selected = cell
		_set_highlight(selected, true)
		return
	if selected == cell:
		_set_highlight(selected, false)
		selected = Vector2i(-1, -1)
		return
	var delta: Vector2i = cell - selected
	var is_adjacent: bool = abs(delta.x) + abs(delta.y) == 1
	_set_highlight(selected, false)
	if not is_adjacent:
		# Treat the new click as a fresh selection.
		selected = cell
		_set_highlight(selected, true)
		return
	var from: Vector2i = selected
	selected = Vector2i(-1, -1)
	_try_swap(from, cell)


func _set_highlight(cell: Vector2i, on: bool) -> void:
	var tile: Node2D = grid[cell.x][cell.y]
	if tile == null:
		return
	tile.scale = Vector2(1.12, 1.12) if on else Vector2.ONE


# --- Swap & resolution ------------------------------------------------------

func _try_swap(a: Vector2i, b: Vector2i) -> void:
	busy = true
	await _swap_tiles(a, b)
	if _find_all_matches().is_empty():
		# Invalid swap — revert, no move consumed.
		await _swap_tiles(a, b)
	else:
		await _resolve_cascade()
		move_made.emit()
	busy = false


# Called by Main to freeze the board at round end.
func disable() -> void:
	busy = true


# Awards an arbitrary amount of score without triggering any match logic.
# Used by consumables like Score Burst.
func add_score(amount: int) -> void:
	score += amount
	score_changed.emit(score)


func _swap_tiles(a: Vector2i, b: Vector2i) -> void:
	var ta: Node2D = grid[a.x][a.y]
	var tb: Node2D = grid[b.x][b.y]
	grid[a.x][a.y] = tb
	grid[b.x][b.y] = ta
	var tween: Tween = create_tween().set_parallel(true)
	if ta != null:
		tween.tween_property(ta, "position", _grid_to_pos(b.x, b.y), SWAP_TIME)
	if tb != null:
		tween.tween_property(tb, "position", _grid_to_pos(a.x, a.y), SWAP_TIME)
	await tween.finished


func _find_all_matches() -> Array:
	var matched: Dictionary = {}
	# Horizontal runs.
	for y in range(GRID_HEIGHT):
		var run_start: int = 0
		for x in range(1, GRID_WIDTH + 1):
			var end_run: bool = x == GRID_WIDTH \
					or grid[x][y] == null \
					or grid[run_start][y] == null \
					or grid[x][y].type != grid[run_start][y].type
			if end_run:
				if x - run_start >= 3 and grid[run_start][y] != null:
					for k in range(run_start, x):
						matched[Vector2i(k, y)] = true
				run_start = x
	# Vertical runs.
	for x in range(GRID_WIDTH):
		var run_start: int = 0
		for y in range(1, GRID_HEIGHT + 1):
			var end_run: bool = y == GRID_HEIGHT \
					or grid[x][y] == null \
					or grid[x][run_start] == null \
					or grid[x][y].type != grid[x][run_start].type
			if end_run:
				if y - run_start >= 3 and grid[x][run_start] != null:
					for k in range(run_start, y):
						matched[Vector2i(x, k)] = true
				run_start = y
	return matched.keys()


func _resolve_cascade() -> void:
	# cascade_depth is 0-based: depth 0 is the first match resolution after
	# the player's swap, depth 1 is the first cascading follow-up, etc.
	# Cascade Bonus (if owned) scales only depth >= 1 — the initial match
	# always scores at base rate so a non-chaining swap isn't penalised.
	var cascade_depth: int = 0
	while true:
		var matches: Array = _find_all_matches()
		if matches.is_empty():
			break
		var gained: int = _score_matches(matches, cascade_depth)
		score += gained
		score_changed.emit(score)
		await _pop_matches(matches)
		await _apply_gravity()
		await _refill()
		cascade_depth += 1
	# After cascade settles, check for deadlock and shuffle if needed.
	await _resolve_deadlock()


# Compute the score for a single wave of matches, applying:
#   1. Shape multipliers (per-tile, per copy owned)
#   2. Cascade bonus (whole-wave multiplier, depth-dependent)
func _score_matches(matches: Array, cascade_depth: int) -> int:
	var base_total: float = 0.0
	for c in matches:
		var tile = grid[c.x][c.y]
		if tile == null:
			continue
		base_total += BASE_SCORE_PER_TILE * _shape_multiplier(tile.type)
	return int(base_total * _cascade_multiplier(cascade_depth))


# Shape multiplier — each copy of the matching shape-boost item adds +0.25×,
# so: 0 copies = 1×, 1 copy = 1.25×, 2 copies = 1.5×, etc.
func _shape_multiplier(tile_type: int) -> float:
	var id: String = Items.shape_multiplier_id_for_type(tile_type)
	if id == "":
		return 1.0
	var count: int = RunData.count_permanent(id)
	return 1.0 + float(count) * 0.25


# Cascade multiplier — requires at least one Cascade Bonus to do anything.
# Formula: 1 + 0.25 × stacks × cascade_depth   (cascade_depth is 0-based)
#   depth 0           → 1×              (first match, never bonused)
#   1 stack, depth 1  → 1.25×
#   1 stack, depth 2  → 1.5×
#   2 stacks, depth 1 → 1.5×
func _cascade_multiplier(cascade_depth: int) -> float:
	if cascade_depth == 0:
		return 1.0
	var stacks: int = RunData.count_permanent("cascade_bonus")
	if stacks == 0:
		return 1.0
	return 1.0 + 0.25 * float(stacks) * float(cascade_depth)


func _pop_matches(matches: Array) -> void:
	var tween: Tween = create_tween().set_parallel(true)
	var any: bool = false
	for c in matches:
		var tile: Node2D = grid[c.x][c.y]
		if tile == null:
			continue
		grid[c.x][c.y] = null
		tween.tween_property(tile, "scale", Vector2.ZERO, POP_TIME)
		tween.tween_callback(tile.queue_free).set_delay(POP_TIME)
		any = true
	if any:
		await tween.finished
	else:
		tween.kill()


func _apply_gravity() -> void:
	var tween: Tween = create_tween().set_parallel(true)
	var any: bool = false
	for x in range(GRID_WIDTH):
		var write_y: int = GRID_HEIGHT - 1
		for y in range(GRID_HEIGHT - 1, -1, -1):
			if grid[x][y] == null:
				continue
			if write_y != y:
				grid[x][write_y] = grid[x][y]
				grid[x][y] = null
				tween.tween_property(grid[x][write_y], "position", _grid_to_pos(x, write_y), FALL_TIME)
				any = true
			write_y -= 1
	if any:
		await tween.finished
	else:
		tween.kill()


func _refill() -> void:
	var tween: Tween = create_tween().set_parallel(true)
	var any: bool = false
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if grid[x][y] != null:
				continue
			var t: int = randi() % NUM_TYPES
			var tile: Node2D = TileScene.instantiate()
			add_child(tile)
			tile.set_type(t)
			# Spawn above the board and drop into position.
			tile.position = _grid_to_pos(x, -1)
			grid[x][y] = tile
			tween.tween_property(tile, "position", _grid_to_pos(x, y), REFILL_TIME)
			any = true
	if any:
		await tween.finished
	else:
		tween.kill()


# --- Deadlock detection & shuffle -------------------------------------------

# Returns true if at least one swap on the board would produce a match.
# Checks every tile against its right and bottom neighbor by simulating the
# swap in-place on the type array (no nodes moved) and testing for a run of 3.
func _has_valid_move() -> bool:
	# Build a flat type grid for cheap simulation.
	var types: Array = []
	for x in range(GRID_WIDTH):
		var col: Array = []
		for y in range(GRID_HEIGHT):
			col.append(grid[x][y].type if grid[x][y] != null else -1)
		types.append(col)

	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			# Test swap with right neighbor.
			if x + 1 < GRID_WIDTH:
				if _swap_creates_match(types, x, y, x + 1, y):
					return true
			# Test swap with bottom neighbor.
			if y + 1 < GRID_HEIGHT:
				if _swap_creates_match(types, x, y, x, y + 1):
					return true
	return false


# Simulates swapping two cells in the type grid and checks if either cell
# is part of a run of 3+ after the swap. Restores the grid before returning.
func _swap_creates_match(types: Array, ax: int, ay: int, bx: int, by: int) -> bool:
	var tmp: int = types[ax][ay]
	types[ax][ay] = types[bx][by]
	types[bx][by] = tmp
	var result: bool = _type_in_match(types, ax, ay) or _type_in_match(types, bx, by)
	# Restore.
	types[bx][by] = types[ax][ay]
	types[ax][ay] = tmp
	return result


# Returns true if the cell at (x,y) is part of a horizontal or vertical run
# of 3+ in the given type grid.
func _type_in_match(types: Array, x: int, y: int) -> bool:
	var t: int = types[x][y]
	if t < 0:
		return false
	# Horizontal run through (x, y).
	var run: int = 1
	var i: int = x - 1
	while i >= 0 and types[i][y] == t:
		run += 1
		i -= 1
	i = x + 1
	while i < GRID_WIDTH and types[i][y] == t:
		run += 1
		i += 1
	if run >= 3:
		return true
	# Vertical run through (x, y).
	run = 1
	var j: int = y - 1
	while j >= 0 and types[x][j] == t:
		run += 1
		j -= 1
	j = y + 1
	while j < GRID_HEIGHT and types[x][j] == t:
		run += 1
		j += 1
	return run >= 3


# If no valid move exists, shuffle tile types in-place until one does.
# Emits board_shuffled so Main can show a message. No score or move change.
func _resolve_deadlock() -> void:
	if _has_valid_move():
		return
	# Collect all tile nodes in a flat list, shuffle their types.
	var tiles: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if grid[x][y] != null:
				tiles.append(grid[x][y])
	# Keep shuffling until a valid move exists (guaranteed to terminate
	# quickly — with 6 colors on a 64-cell board, valid moves are common).
	var max_attempts: int = 100
	var attempt: int = 0
	while not _has_valid_move() and attempt < max_attempts:
		tiles.shuffle()
		for i in range(tiles.size()):
			tiles[i].set_type(randi() % NUM_TYPES)
		attempt += 1
	board_shuffled.emit()

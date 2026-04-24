extends Node2D
class_name Board

# Emitted every time tiles resolve into a match and score increases.
signal score_changed(new_score: int)
# Emitted once per valid swap (after cascade fully resolves). Reverted swaps do NOT emit this.
signal move_made
# Emitted when the board is shuffled due to no valid moves existing.
signal board_shuffled
# Emitted whenever a joker effect changes the player's remaining moves.
# Positive count = bonus moves refunded (Move Refund, Move Surge, Lucky Refund,
# High Roller, Trickle, Free Lookahead). Negative count = extra moves charged
# (Free Swap armed + matchless swap → charges 1 extra). Main listens and adds
# the count to moves_remaining.
signal move_refunded(count: int)
# Emitted when the mouse enters / leaves a super candy tile, for tooltip UI.
# Main listens and positions a floating tooltip near the tile, clamped to screen.
signal super_candy_hovered(tile: Tile, tile_global_position: Vector2)
signal super_candy_unhovered
# Emitted once per cascade wave with the count of scored tiles per type.
# Main uses this to track color-collection win condition progress.
signal tiles_scored(type_counts: Dictionary)
# Emitted after a Cherry Pick action fully resolves (pop + gravity + cascade).
# Main listens to save mid-round and refresh the HUD.
signal cherry_pick_used
# Same purpose as cherry_pick_used but for the Super Cherry Pick item.
signal super_cherry_pick_used
# Emitted after a Barrel Roll action fully resolves.
signal barrel_roll_used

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

# Shape categories — strings match Jokers.gd category names where applicable.
# Used in shape_groups returned by _classify_match_shapes().
const SHAPE_3: String = "3"
const SHAPE_4: String = "4"
const SHAPE_5: String = "5+"
const SHAPE_INTERSECTION: String = "intersection"
const SHAPE_SQUARE: String = "square"

# --- Phase 2 effect tuning --------------------------------------------------
# On-match joker numbers.
const PENNY_PER_MATCH: int = 1                 # penny
const LONE_WOLF_BASE: int = 20                 # lone wolf: base chips per match
const LONE_WOLF_PENALTY: int = 5               # lone wolf: chips lost per other joker owned
const TRICKLE_THRESHOLD: int = 10              # trickle: +1 move per 10 matches
const OVERSIZE_PER_TILE_CHIPS: int = 15        # oversize: +15 per tile beyond 3
const STREAK_PER_SWAP: int = 2                 # streak: +2 bonus chips per consecutive swap
const STREAK_MAX: int = 10                     # streak: cap
const MOVE_REFUND_LUCKY: float = 0.10          # lucky refund: probability per match group
const MOVE_REFUND_HIGH_ROLLER: float = 0.20    # high roller: probability per match group
# Super candy effect numbers.
const SCATTER_COUNT: int = 3                   # scatter: 3 extra random tiles destroyed
const SCORE_SPIKE_BONUS: int = 75              # score spike: +75 base chips
const GOLD_VEIN_AMOUNT: int = 50               # gold vein: +50 gold
const JACKPOT_GOLD_PER_TILE: int = 20          # jackpot: gold per matching tile on board
const GOLD_CUBE_PER_ROUND: int = 10            # gold cube: round_number × 10 gold
const SCORE_MIRROR_FACTOR: float = 1.25        # score mirror: multiply accumulated score
const COMBO_SEED_DEPTH: int = 3                # combo seed: virtual depth bonus

# --- Phase 3 effect tuning --------------------------------------------------
# Intersection super candy.
const AREA_BOMB_RADIUS: int = 1                # area bomb: 3×3 (radius 1)
const COLOR_SWEEP_RADIUS: int = 2              # color sweep: 5×5 (radius 2) filtered by color
const GILDED_GOLD_FRACTION: float = 0.25       # gilded: +25% of current gold as chips
const MULT_SURGE_DEPTH: int = 1                # mult surge: +1 virtual depth (smaller combo seed)
# 5-in-a-row super candy.
const MOVE_SURGE_COUNT: int = 3                # move surge: +3 moves
const SCORE_NUKE_BONUS: int = 200              # score nuke: +200 base chips
const DEMOLISHER_RADIUS: int = 2               # demolisher: 5×5 (radius 2)
# Passive jokers.
const SHINY_SPAWN_CHANCE: float = 0.12         # shiny candy: probability newly spawned tile is shiny
const SHINY_GOLD_PER_TILE: int = 5             # shiny candy: gold per matched shiny tile
const FREE_SWAP_EXTRA_COST: int = 1            # free swap: extra moves spent on an armed matchless swap
const PATIENCE_MULT_PER_SUPER: float = 0.25   # patience is key: multiplier bonus per idle super candy
const GRIZZLED_MULT_CAP: float = 2.0           # grizzled: max cascade mult factor (hit ~round 64)
const PORTFOLIO_CHIPS_DIVISOR: int = 10        # portfolio: chips = other joker sell total / this

# 2D array: grid[x][y] -> Tile or null.
var grid: Array = []
var selected: Vector2i = Vector2i(-1, -1)
var busy: bool = false
var score: int = 0

# --- Phase 2 cross-cascade state --------------------------------------------
# Streak bonus (Streak joker): bumped on every successful swap, reset on failed
# swap. Added to every wave's bonus_chips during that cascade.
var _streak_bonus: int = 0
# Running count of match groups for Trickle joker; increments by 1 per group,
# rolls over every TRICKLE_THRESHOLD to grant +1 move refund.
var _trickle_counter: int = 0
# Multiplier Lock (5+): once a Mult Lock super activates, the cascade multiplier
# is frozen at this value for the rest of the round (Board instance). 0.0 means
# "not locked" — cascade multiplier computes normally.
var _round_mult_lock: float = 0.0
# Free Lookahead (intersection joker): when owned, every super candy that
# activates in a move (including chains) banks one free swap regardless of
# which effects are attached to the candy. The player manually arms a swap
# via a HUD button; the next successful swap is then free.
#   _free_move_armed_this_swap — counts activations this swap; promoted into
#                                _free_move_armed at end of _try_swap so
#                                activations on the current swap don't self-consume.
#   _free_move_armed           — total banked swaps ready to use.
#   _free_swap_queued          — player has armed one; next successful swap is free.
var _free_move_armed: int = 0
var _free_move_armed_this_swap: int = 0
var _free_swap_queued: bool = false
# Cherry Pick (consumable item): true while the player has armed a cherry pick
# and is waiting to click a non-super candy. Resets on use or round reload.
var _cherry_pick_armed: bool = false
# Super Cherry Pick: same as above but also accepts super candy targets.
var _super_cherry_pick_armed: bool = false
# Barrel Roll (consumable item): true while the player has armed a barrel roll
# and is waiting to click a candy to rotate the 3×3 grid around.
var _barrel_roll_armed: bool = false

# Tracks which super candy tile the mouse is currently over, so we only emit
# hover signals on entry/exit rather than every frame.
var _hovered_super_cell: Vector2i = Vector2i(-1, -1)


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
	# When the player owns a Square joker, 2×2 clusters count as matches, so
	# the starting board must not contain any. Fill order is column-major
	# (x outer, y inner), so at (x, y) the three cells that could close a 2×2
	# with us are (x-1, y-1), (x, y-1), (x-1, y) — all already placed.
	if x >= 1 and y >= 1 \
			and RunData.has_joker_for_shape("shape_square") \
			and grid[x - 1][y - 1] != null \
			and grid[x][y - 1] != null \
			and grid[x - 1][y] != null \
			and grid[x - 1][y - 1].type == grid[x][y - 1].type \
			and grid[x - 1][y - 1].type == grid[x - 1][y].type:
		forbidden[grid[x - 1][y - 1].type] = true
	var t: int = randi() % NUM_TYPES
	# All 6 types could in theory be forbidden (3-in-a-row horiz, 3-in-a-row vert,
	# 2×2 square from 3 different constraints = up to 3 forbidden); with 6 colors
	# we always have room. The while is safe.
	while forbidden.has(t):
		t = randi() % NUM_TYPES
	return t


func _spawn_tile_at(x: int, y: int, type: int) -> Node2D:
	var tile: Node2D = TileScene.instantiate()
	add_child(tile)
	tile.set_type(type)
	# Shiny Candy (passive): the starting board also rolls shiny chance per tile
	# when the joker is owned, so entering a round with shiny_candy equipped gives
	# you some shiny tiles right away, not just after refills.
	if _player_has_joker("shiny_candy") and randf() < SHINY_SPAWN_CHANCE:
		(tile as Tile).set_shiny(true)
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
		if _cherry_pick_armed:
			if _in_bounds(cell):
				_handle_cherry_pick_click(cell)
			return
		if _super_cherry_pick_armed:
			if _in_bounds(cell):
				_handle_super_cherry_pick_click(cell)
			return
		if _barrel_roll_armed:
			if _in_bounds(cell):
				_handle_barrel_roll_click(cell)
			return
		if not _in_bounds(cell):
			return
		_handle_click(cell)


# Per-frame hover tracking for super candy tooltips. Cheap (one mouse->cell
# conversion + a grid lookup) but only useful while the round is live, so
# we stop processing when the board is disabled.
func _process(_delta: float) -> void:
	_update_super_candy_hover()


func _update_super_candy_hover() -> void:
	var local: Vector2 = get_local_mouse_position()
	var cell: Vector2i = _pos_to_grid(local)
	var tile: Node2D = null
	if _in_bounds(cell):
		tile = grid[cell.x][cell.y]
	var is_over_super: bool = tile != null and (tile as Tile).is_super
	if is_over_super:
		if _hovered_super_cell != cell:
			_hovered_super_cell = cell
			super_candy_hovered.emit(tile, tile.global_position)
	else:
		if _hovered_super_cell != Vector2i(-1, -1):
			_hovered_super_cell = Vector2i(-1, -1)
			super_candy_unhovered.emit()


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
		# Reckless (passive joker): if owned, commit the matchless swap instead
		# of reverting. Normally costs 2 total swaps (-1 extra via move_refunded
		# + -1 from move_made). If a banked swap is armed, it absorbs the entire
		# cost (0 net swaps): emit move_refunded(+1) BEFORE move_made so
		# moves_remaining never briefly dips below the true value.
		if RunData.joker_slots.has("reckless"):
			_streak_bonus = 0
			if _free_swap_queued:
				_free_swap_queued = false
				move_refunded.emit(1)   # +1 pre-cancel; net 0 after move_made
				move_made.emit()
			else:
				move_refunded.emit(-FREE_SWAP_EXTRA_COST)  # -1 extra
				move_made.emit()        # -1 base → net -2
			# No cascade to resolve, but run deadlock check in case the board is
			# now stuck. (The swap only changed positions, not types, so normally
			# this is fine — but a shuffled board adjacent to an edge case might
			# benefit.)
			await _resolve_deadlock()
		else:
			# Invalid swap — revert, no move consumed.
			await _swap_tiles(a, b)
			# Streak joker: a failed swap wipes the accumulated bonus regardless
			# of whether the joker is currently equipped (cheap to reset anyway).
			_streak_bonus = 0
	else:
		# Streak joker: consecutive successful swaps pile on +2 bonus chips each,
		# capped at STREAK_MAX. Only increments while the joker is owned; selling
		# the joker mid-run effectively pauses accumulation.
		if _player_has_joker("streak"):
			_streak_bonus = min(_streak_bonus + STREAK_PER_SWAP, STREAK_MAX)
		await _resolve_cascade()
		# Free Lookahead: if the player manually armed a free swap, refund the move.
		if _free_swap_queued:
			_free_swap_queued = false
			move_refunded.emit(1)
		# Promote: activations from this cascade bank free swaps for FUTURE swaps.
		# Done after the consume-check so fresh banks don't self-consume.
		if _free_move_armed_this_swap > 0:
			_free_move_armed += _free_move_armed_this_swap
			_free_move_armed_this_swap = 0
		move_made.emit()
	busy = false


# True if the player currently owns a joker with the given id (any slot).
func _player_has_joker(joker_id: String) -> bool:
	return RunData.joker_slots.has(joker_id)


# Current streak bonus in chips. Main polls this each frame to keep the HUD
# streak label live without wiring an extra signal through the cascade.
func get_streak_bonus() -> int:
	return _streak_bonus


# Free Lookahead helpers — polled by Main each frame to drive the HUD button.
func get_free_moves_armed() -> int:
	return _free_move_armed

func is_free_swap_queued() -> bool:
	return _free_swap_queued

# Called by Main when the player presses "Use Banked Swap". Decrements the bank
# and sets the queued flag so the next successful swap costs 0 moves.
# Returns false (and does nothing) if the bank is empty or one is already queued.
func arm_free_swap() -> bool:
	if _free_move_armed <= 0 or _free_swap_queued:
		return false
	_free_move_armed -= 1
	_free_swap_queued = true
	return true


# Deposit shop-bought banked swaps into the bank. Called by Main at round start
# when the player purchased one or more Banked Swap items in the shop.
func add_banked_swaps(n: int) -> void:
	if n <= 0:
		return
	_free_move_armed += n


# Cherry Pick helpers — polled by Main to drive the HUD button.
func is_cherry_pick_armed() -> bool:
	return _cherry_pick_armed


# Called by Main when the player presses the Cherry Pick button. Arms the next
# board click to destroy a non-super candy. Clears any pending tile selection
# so the armed click isn't accidentally treated as a swap start. Returns false
# if no charges remain or one is already armed.
func arm_cherry_pick() -> bool:
	if RunData.count_consumable("cherry_pick") <= 0 or _cherry_pick_armed:
		return false
	if selected != Vector2i(-1, -1):
		_set_highlight(selected, false)
		selected = Vector2i(-1, -1)
	_super_cherry_pick_armed = false
	_barrel_roll_armed = false
	_cherry_pick_armed = true
	return true


# Handle a click while cherry pick is armed. Ignores null cells and super
# candies (stays armed). On a valid regular candy: consumes the charge,
# scores and pops the tile, then runs the standard cascade.
func _handle_cherry_pick_click(cell: Vector2i) -> void:
	var tile = grid[cell.x][cell.y]
	if tile == null:
		return
	if (tile as Tile).is_super:
		return
	_cherry_pick_armed = false
	RunData.consume("cherry_pick")
	busy = true
	await _execute_cherry_pick(cell)
	busy = false


# Score and destroy a single tile without spending a swap, then run gravity +
# cascade so the board settles normally. Emits cherry_pick_used when done.
func _execute_cherry_pick(cell: Vector2i) -> void:
	var tile := grid[cell.x][cell.y] as Tile
	var tile_type: int = tile.type
	var gained: int = int(BASE_SCORE_PER_TILE * _shape_multiplier(tile_type))
	if _player_has_joker("shiny_candy") and tile.is_shiny:
		RunData.add_gold(SHINY_GOLD_PER_TILE)
	await _pop_matches([cell], {})
	score += gained
	score_changed.emit(score)
	tiles_scored.emit({tile_type: 1})
	await _apply_gravity("down")
	await _refill("down")
	await _resolve_cascade()
	cherry_pick_used.emit()


# Super Cherry Pick helpers.
func is_super_cherry_pick_armed() -> bool:
	return _super_cherry_pick_armed


func arm_super_cherry_pick() -> bool:
	if RunData.count_consumable("super_cherry_pick") <= 0 or _super_cherry_pick_armed:
		return false
	if selected != Vector2i(-1, -1):
		_set_highlight(selected, false)
		selected = Vector2i(-1, -1)
	_cherry_pick_armed = false
	_barrel_roll_armed = false
	_super_cherry_pick_armed = true
	return true


# Handle a click while super cherry pick is armed. Works on both regular and
# super candies. Regular candies behave identically to Cherry Pick (reuses
# _execute_cherry_pick which emits cherry_pick_used — Main's handler refreshes
# both buttons). Super candies trigger their full activation.
func _handle_super_cherry_pick_click(cell: Vector2i) -> void:
	var tile = grid[cell.x][cell.y]
	if tile == null:
		return
	_super_cherry_pick_armed = false
	RunData.consume("super_cherry_pick")
	busy = true
	if (tile as Tile).is_super:
		await _execute_super_candy_cherry_pick(cell)
	else:
		await _execute_cherry_pick(cell)
	busy = false


# Activate a super candy via targeted pick: fire its effects, score all
# affected tiles, pop them, then run gravity + cascade normally.
func _execute_super_candy_cherry_pick(cell: Vector2i) -> void:
	var tile := grid[cell.x][cell.y] as Tile
	var wave: Dictionary = {
		"cascade_depth": 0,
		"virtual_depth": 0,
		"bonus_chips": 0,
		"extra_destroys": {},
		"void_destroys": {},
		"moves_refunded": 0,
		"combo_seed_added": 0,
		"mult_surge_added": 0,
		"freeze_frame_armed": false,
		"skip_gravity": false,
		"gravity_flipped": false,
		"transmutes": [],
	}
	_activate_super_candy(tile, cell, wave)
	# Chain: extra_destroys that hit other super candies activate them too.
	var activated: Dictionary = {cell: true}
	var keep_chaining: bool = true
	while keep_chaining:
		keep_chaining = false
		for c in wave.extra_destroys.keys():
			if activated.has(c):
				continue
			var ct = grid[c.x][c.y]
			if ct != null and (ct as Tile).is_super:
				activated[c] = true
				_activate_super_candy(ct, c, wave)
				keep_chaining = true
	# Free Lookahead banks are promoted once at the end of _try_swap (see the
	# comment on _free_move_armed_this_swap), not per-wave — a mid-cascade
	# promotion would duplicate that work since nothing between waves reads
	# _free_move_armed.
	# Apply transmutes before scoring so converted tiles score under new color.
	for tm in wave.transmutes:
		_apply_transmute_now(int(tm.from_type), int(tm.to_type))
	# Build score/pop sets.
	var score_cells: Array = [cell]
	var seen: Dictionary = {cell: true}
	for e in wave.extra_destroys.keys():
		if not seen.has(e):
			seen[e] = true
			score_cells.append(e)
	var pop_cells: Array = score_cells.duplicate()
	for v in wave.void_destroys.keys():
		if not seen.has(v):
			seen[v] = true
			pop_cells.append(v)
	# Emit for color-collection win condition tracking.
	var type_counts: Dictionary = {}
	for sc in score_cells:
		var st = grid[sc.x][sc.y]
		if st != null:
			type_counts[(st as Tile).type] = type_counts.get((st as Tile).type, 0) + 1
	if not type_counts.is_empty():
		tiles_scored.emit(type_counts)
	var gained: int = _score_wave(score_cells, wave)
	score += gained
	score_changed.emit(score)
	if wave.moves_refunded > 0:
		move_refunded.emit(wave.moves_refunded)
	await _pop_matches(pop_cells, {})
	if not wave.skip_gravity:
		var gdir: String = "right" if wave.gravity_flipped else "down"
		await _apply_gravity(gdir)
		await _refill(gdir)
	await _resolve_cascade()
	super_cherry_pick_used.emit()


# Barrel Roll helpers.
func is_barrel_roll_armed() -> bool:
	return _barrel_roll_armed


func arm_barrel_roll() -> bool:
	if RunData.count_consumable("barrel_roll") <= 0 or _barrel_roll_armed:
		return false
	if selected != Vector2i(-1, -1):
		_set_highlight(selected, false)
		selected = Vector2i(-1, -1)
	_cherry_pick_armed = false
	_super_cherry_pick_armed = false
	_barrel_roll_armed = true
	return true


func _handle_barrel_roll_click(cell: Vector2i) -> void:
	var tile = grid[cell.x][cell.y]
	if tile == null:
		return
	_barrel_roll_armed = false
	RunData.consume("barrel_roll")
	busy = true
	await _execute_barrel_roll(cell)
	busy = false


# Rotate the 3×3 grid centered on `center` by 90° clockwise in-place.
# Formula: offset (dx, dy) → new offset (-dy, dx).
# Each tile sweeps along a circular arc around the center point.
# Near board edges some tiles may have no valid destination and are freed;
# gravity + refill + cascade run after to settle any resulting gaps.
func _execute_barrel_roll(center: Vector2i) -> void:
	var snapshot: Dictionary = {}
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var src := Vector2i(center.x + dx, center.y + dy)
			if _in_bounds(src):
				snapshot[Vector2i(dx, dy)] = grid[src.x][src.y]
	for offset: Vector2i in snapshot.keys():
		grid[center.x + offset.x][center.y + offset.y] = null

	var center_pos: Vector2 = _grid_to_pos(center.x, center.y)
	var tween := create_tween().set_parallel(true)
	var any_animated: bool = false

	for offset: Vector2i in snapshot.keys():
		var tile = snapshot[offset]
		var rotated := Vector2i(-offset.y, offset.x)
		var dst := Vector2i(center.x + rotated.x, center.y + rotated.y)
		if not _in_bounds(dst):
			if tile != null:
				tile.queue_free()
			continue
		grid[dst.x][dst.y] = tile
		if tile == null:
			continue
		# 90° CW in screen coords (Y-down) = +PI/2 radians.
		# Center tile (r ≈ 0) has no arc to sweep; snap it directly.
		var r: float = (tile.position - center_pos).length()
		if r < 1.0:
			tile.position = _grid_to_pos(dst.x, dst.y)
			continue
		var a0: float = atan2(tile.position.y - center_pos.y, tile.position.x - center_pos.x)
		var a1: float = a0 + PI / 2.0
		tween.tween_method(
			_barrel_roll_arc.bind(tile, center_pos, r, a0, a1),
			0.0, 1.0, FALL_TIME
		)
		any_animated = true

	if any_animated:
		await tween.finished
	else:
		tween.kill()
	await _apply_gravity("down")
	await _refill("down")
	await _resolve_cascade()
	barrel_roll_used.emit()


# Moves `tile` along a circular arc of radius `r` around `center_pos`,
# sweeping from angle `a0` to `a1` as t goes 0→1.
func _barrel_roll_arc(t: float, tile: Node2D, center_pos: Vector2, r: float, a0: float, a1: float) -> void:
	var angle: float = lerp(a0, a1, t)
	tile.position = center_pos + Vector2(cos(angle) * r, sin(angle) * r)


# Called by Main to freeze the board at round end.
func disable() -> void:
	busy = true
	set_process(false)
	if _hovered_super_cell != Vector2i(-1, -1):
		_hovered_super_cell = Vector2i(-1, -1)
		super_candy_unhovered.emit()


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


# --- Match detection --------------------------------------------------------

# Returns the deduplicated flat list of Vector2i cells currently in any match
# on the board. Used by swap validation (empty = invalid swap) and by
# _resolve_cascade as the primary "what pops this wave?" source.
#
# Includes square (2×2) matches ONLY if the player owns a Square joker —
# per the game design, squares don't exist as matches without that joker.
func _find_all_matches() -> Array:
	var matched: Dictionary = {}
	_collect_line_matches(matched)
	if RunData.has_joker_for_shape("shape_square"):
		_collect_square_matches(matched)
	return matched.keys()


# Fills the given dict with all cells that are part of a horizontal or
# vertical run of length 3+.
func _collect_line_matches(matched: Dictionary) -> void:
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


# Fills the given dict with the cells of every 2×2 same-type cluster.
# Gated by caller on Square joker ownership — this helper doesn't check.
func _collect_square_matches(matched: Dictionary) -> void:
	for x in range(GRID_WIDTH - 1):
		for y in range(GRID_HEIGHT - 1):
			var a = grid[x][y]
			if a == null:
				continue
			var b = grid[x + 1][y]
			var c = grid[x][y + 1]
			var d = grid[x + 1][y + 1]
			if b == null or c == null or d == null:
				continue
			if a.type == b.type and a.type == c.type and a.type == d.type:
				matched[Vector2i(x,     y)]     = true
				matched[Vector2i(x + 1, y)]     = true
				matched[Vector2i(x,     y + 1)] = true
				matched[Vector2i(x + 1, y + 1)] = true


# Classify the current board's matches into shape groups. Each group is a
# dict describing one "shape instance" that can spawn a super candy:
#
#   {
#     "shape":  SHAPE_3 | SHAPE_4 | SHAPE_5 | SHAPE_INTERSECTION | SHAPE_SQUARE
#     "cells":  Array of Vector2i (the tiles in this specific shape)
#     "type":   int (tile type/color of the shape)
#     "anchor": Vector2i (cell where a super candy would spawn)
#   }
#
# Line runs are grouped into intersections (via union-find) when their cells
# overlap — the spec treats any shared cell between an H run and a V run as
# an intersection match, regardless of individual run lengths.
func _classify_match_shapes() -> Array:
	# Collect raw line runs (length >= 3) with orientation tag.
	var h_runs: Array = []
	for y in range(GRID_HEIGHT):
		var run_start: int = 0
		for x in range(1, GRID_WIDTH + 1):
			var end_run: bool = x == GRID_WIDTH \
					or grid[x][y] == null \
					or grid[run_start][y] == null \
					or grid[x][y].type != grid[run_start][y].type
			if end_run:
				if x - run_start >= 3 and grid[run_start][y] != null:
					var cells: Array = []
					for k in range(run_start, x):
						cells.append(Vector2i(k, y))
					h_runs.append({"cells": cells, "type": grid[run_start][y].type, "orientation": "H"})
				run_start = x
	var v_runs: Array = []
	for x in range(GRID_WIDTH):
		var run_start: int = 0
		for y in range(1, GRID_HEIGHT + 1):
			var end_run: bool = y == GRID_HEIGHT \
					or grid[x][y] == null \
					or grid[x][run_start] == null \
					or grid[x][y].type != grid[x][run_start].type
			if end_run:
				if y - run_start >= 3 and grid[x][run_start] != null:
					var cells: Array = []
					for k in range(run_start, y):
						cells.append(Vector2i(x, k))
					v_runs.append({"cells": cells, "type": grid[x][run_start].type, "orientation": "V"})
				run_start = y

	# Union-find over all runs. Two runs belong to the same component if they
	# share a cell (only H<->V can share cells; H<->H and V<->V can't).
	var all_runs: Array = h_runs + v_runs
	var parent: Array = []
	for i in range(all_runs.size()):
		parent.append(i)
	var cell_to_run: Dictionary = {}   # Vector2i -> int (run index)
	for i in range(all_runs.size()):
		for c in all_runs[i].cells:
			if cell_to_run.has(c):
				_dsu_union(parent, cell_to_run[c], i)
			else:
				cell_to_run[c] = i

	# Group runs by root.
	var components: Dictionary = {}    # root -> {cells: Dict, type: int, has_h: bool, has_v: bool, junctions: Array}
	for i in range(all_runs.size()):
		var root: int = _dsu_find(parent, i)
		if not components.has(root):
			components[root] = {
				"cells": {}, "type": all_runs[i].type,
				"has_h": false, "has_v": false,
				"h_cells": {}, "v_cells": {},
			}
		for c in all_runs[i].cells:
			components[root].cells[c] = true
			if all_runs[i].orientation == "H":
				components[root].h_cells[c] = true
			else:
				components[root].v_cells[c] = true
		if all_runs[i].orientation == "H":
			components[root].has_h = true
		else:
			components[root].has_v = true

	# Build shape groups from components + independent square matches.
	var groups: Array = []
	for root in components.keys():
		var comp: Dictionary = components[root]
		var cells: Array = comp.cells.keys()
		var ttype: int = comp.type
		var shape: String
		var anchor: Vector2i
		if comp.has_h and comp.has_v:
			# Intersection — anchor at a junction cell (shared by both orientations).
			shape = SHAPE_INTERSECTION
			anchor = _first_shared_cell(comp.h_cells, comp.v_cells)
		else:
			var n: int = cells.size()
			if n >= 5:
				shape = SHAPE_5
			elif n == 4:
				shape = SHAPE_4
			else:
				shape = SHAPE_3
			anchor = _middle_cell(cells, comp.has_h)
		groups.append({"shape": shape, "cells": cells, "type": ttype, "anchor": anchor})

	# Square groups — only relevant if the player owns a Square joker.
	# Overlapping 2×2 clusters are collapsed: once a cell is claimed by a
	# square group, further 2×2s sharing that cell are skipped.
	if RunData.has_joker_for_shape("shape_square"):
		var claimed: Dictionary = {}
		for x in range(GRID_WIDTH - 1):
			for y in range(GRID_HEIGHT - 1):
				var a = grid[x][y]
				if a == null:
					continue
				var b = grid[x + 1][y]
				var c = grid[x][y + 1]
				var d = grid[x + 1][y + 1]
				if b == null or c == null or d == null:
					continue
				if a.type != b.type or a.type != c.type or a.type != d.type:
					continue
				var sq_cells: Array = [
					Vector2i(x, y), Vector2i(x + 1, y),
					Vector2i(x, y + 1), Vector2i(x + 1, y + 1),
				]
				var skip: bool = false
				for sc in sq_cells:
					if claimed.has(sc):
						skip = true
						break
				if skip:
					continue
				for sc in sq_cells:
					claimed[sc] = true
				groups.append({
					"shape": SHAPE_SQUARE,
					"cells": sq_cells,
					"type": a.type,
					"anchor": Vector2i(x + 1, y + 1),   # bottom-right of the cluster
				})
	return groups


func _dsu_find(parent: Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]  # path compression
		i = parent[i]
	return i


func _dsu_union(parent: Array, a: int, b: int) -> void:
	var ra: int = _dsu_find(parent, a)
	var rb: int = _dsu_find(parent, b)
	if ra != rb:
		parent[ra] = rb


func _first_shared_cell(a_cells: Dictionary, b_cells: Dictionary) -> Vector2i:
	for k in a_cells.keys():
		if b_cells.has(k):
			return k
	# Shouldn't happen when called on a confirmed intersection component.
	return Vector2i(-1, -1)


func _middle_cell(cells: Array, horizontal: bool) -> Vector2i:
	# Pick a roughly-central cell of a line run for super candy anchoring.
	var sorted: Array = cells.duplicate()
	if horizontal:
		sorted.sort_custom(func(p, q): return p.x < q.x)
	else:
		sorted.sort_custom(func(p, q): return p.y < q.y)
	return sorted[sorted.size() / 2]


# Maps shape -> joker category (the category name in Jokers.gd).
# SHAPE_3 is intentionally absent: "on_match" jokers fire every match but
# don't spawn super candies, so 3-in-a-rows never gain a candy.
func _shape_to_joker_category(shape: String) -> String:
	match shape:
		SHAPE_4:            return "shape_4"
		SHAPE_5:            return "shape_5"
		SHAPE_INTERSECTION: return "shape_intersection"
		SHAPE_SQUARE:       return "shape_square"
	return ""


# --- Cascade resolution -----------------------------------------------------

func _resolve_cascade() -> void:
	# cascade_depth is 0-based: depth 0 is the first match resolution after
	# the player's swap, depth 1 is the first cascading follow-up, etc.
	# Cascade Bonus (if owned) scales only depth >= 1 — the initial match
	# always scores at base rate so a non-chaining swap isn't penalised.
	#
	# Each wave builds a `wave` context dict that collects bonuses and
	# side-effects from on-match jokers and super candy activations. The
	# context is consumed by scoring and popping at the end of the wave.
	# Cascade-scoped state — carried across waves within one cascade:
	#   combo_seed_bonus   (+3/activation, persists) — from Combo Seed (square)
	#   mult_surge_bonus   (+1/activation, persists) — from Mult Surge (intersection)
	#   gravity_frozen     — latches once Freeze Frame (square) fires; pauses
	#                        gravity + refill for the remainder of the cascade
	#                        (the chain usually dies soon after since no new
	#                        tiles arrive to match).
	#   gravity_direction  — "down" by default; flipped to "right" when
	#                        Gravity Flip (intersection) fires; resets when
	#                        the cascade ends (local var).
	var cascade_depth: int = 0
	var combo_seed_bonus: int = 0
	var mult_surge_bonus: int = 0
	var gravity_frozen: bool = false
	var gravity_direction: String = "down"
	while true:
		var matches: Array = _find_all_matches()
		if matches.is_empty():
			break
		# Classify shapes BEFORE popping so super candy anchors can survive.
		var groups: Array = _classify_match_shapes()
		# Per-wave context. Dispatchers write bonuses/refunds/destroys here;
		# scoring + popping consume it at the end of the wave.
		var wave: Dictionary = {
			"cascade_depth": cascade_depth,
			"virtual_depth": cascade_depth + combo_seed_bonus + mult_surge_bonus,
			"bonus_chips": 0,                  # flat chips added to wave base
			"extra_destroys": {},              # Vector2i -> true (scored like matches)
			"void_destroys": {},               # Vector2i -> true (popped, NOT scored)
			"moves_refunded": 0,               # forwarded to move_refunded signal
			"combo_seed_added": 0,             # accumulates across activations
			"mult_surge_added": 0,             # accumulates across activations (P3)
			"freeze_frame_armed": false,       # true once any freeze_frame fired
			"skip_gravity": gravity_frozen,    # carries forward once armed
			"gravity_flipped": false,          # set by Gravity Flip super (P3)
			"transmutes": [],                  # queued [{from_type, to_type}] transmutations
		}
		# On-match effects first — fires per group, BEFORE super candy
		# activations so Score Mirror / Combo Seed don't clobber their flat
		# bonus additions.
		_dispatch_on_match_effects(groups, wave)
		# Streak joker: contribute flat bonus chips to this wave.
		if _player_has_joker("streak"):
			wave.bonus_chips += _streak_bonus
		# Activate every super candy currently in a match. Each activation
		# dispatches its joker-effect list into `wave`.
		var activated_cells: Dictionary = {}
		for c in matches:
			var tile = grid[c.x][c.y]
			if tile != null and tile.is_super and not activated_cells.has(c):
				activated_cells[c] = true
				_activate_super_candy(tile, c, wave)
		# Chain: effects like Row/Column Clearer can destroy other super candies
		# via extra_destroys. Keep scanning until no new super candies are found.
		# dict.keys() captures the current key set, so new destroys added during
		# _activate_super_candy are picked up on the next iteration of the while.
		var keep_chaining: bool = true
		while keep_chaining:
			keep_chaining = false
			for c in wave.extra_destroys.keys():
				if activated_cells.has(c):
					continue
				var ct = grid[c.x][c.y]
				if ct != null and (ct as Tile).is_super:
					activated_cells[c] = true
					_activate_super_candy(ct, c, wave)
					keep_chaining = true  # new destroys may have been added
		# Merge activation carry-forward state into cascade-scoped vars.
		if wave.combo_seed_added > 0:
			combo_seed_bonus += wave.combo_seed_added
		if wave.mult_surge_added > 0:
			mult_surge_bonus += wave.mult_surge_added
		if wave.combo_seed_added > 0 or wave.mult_surge_added > 0:
			wave.virtual_depth = cascade_depth + combo_seed_bonus + mult_surge_bonus
		if wave.freeze_frame_armed and not gravity_frozen:
			gravity_frozen = true
			wave.skip_gravity = true
		if wave.gravity_flipped and gravity_direction == "down":
			gravity_direction = "right"
		# Transmutes run on tile types before popping/scoring so affected tiles
		# score under their new color in this wave.
		for tm in wave.transmutes:
			_apply_transmute_now(int(tm.from_type), int(tm.to_type))
		# Plan super candy spawns — only one per group, and only for shapes
		# the player owns a joker for.
		var spawn_plan: Dictionary = _plan_super_candy_spawns(groups)
		# Build the scoring set (matches ∪ extra_destroys, deduped) and the
		# full pop set (scoring set ∪ void_destroys).
		var score_cells: Array = []
		var seen: Dictionary = {}
		for m in matches:
			if not seen.has(m):
				seen[m] = true
				score_cells.append(m)
		for e in wave.extra_destroys.keys():
			if not seen.has(e):
				seen[e] = true
				score_cells.append(e)
		var pop_cells: Array = score_cells.duplicate()
		for v in wave.void_destroys.keys():
			if not seen.has(v):
				seen[v] = true
				pop_cells.append(v)
		# Count tile types in score_cells (post-transmute) and emit for
		# color-collection win condition tracking in Main.
		var _type_counts: Dictionary = {}
		for _sc in score_cells:
			var _st = grid[_sc.x][_sc.y]
			if _st != null:
				_type_counts[(_st as Tile).type] = _type_counts.get((_st as Tile).type, 0) + 1
		if not _type_counts.is_empty():
			tiles_scored.emit(_type_counts)
		# Score the wave (shape mults × cascade mult on virtual depth).
		var gained: int = _score_wave(score_cells, wave)
		score += gained
		score_changed.emit(score)
		# Forward any refunded moves to Main so the HUD updates.
		if wave.moves_refunded > 0:
			move_refunded.emit(wave.moves_refunded)
		# Pop everything except super candy anchors (those are promoted below).
		await _pop_matches(pop_cells, spawn_plan)
		for cell in spawn_plan.keys():
			var tile = grid[cell.x][cell.y]
			if tile != null:
				var info: Dictionary = spawn_plan[cell]
				(tile as Tile).mark_super(info.shape, info.effect_ids)
		# Gravity + refill, unless Freeze Frame has paused them for the rest
		# of this cascade. Gravity direction may have been flipped by Gravity
		# Flip (intersection); resets to "down" once the cascade ends.
		if not wave.skip_gravity:
			await _apply_gravity(gravity_direction)
			await _refill(gravity_direction)
		cascade_depth += 1
	# After cascade settles, check for deadlock and shuffle if needed.
	await _resolve_deadlock()


# Returns a dict of {anchor_cell: Vector2i -> {shape: String, effect_ids: Array}}
# representing which cells in the current match wave should survive popping
# and become super candies. Only shape categories the player owns a joker
# for produce spawns; the rest of the wave pops normally.
func _plan_super_candy_spawns(groups: Array) -> Dictionary:
	var plan: Dictionary = {}
	for g in groups:
		var category: String = _shape_to_joker_category(g.shape)
		if category == "":
			continue
		if not RunData.has_joker_for_shape(category):
			continue
		var anchor: Vector2i = g.anchor
		if not _in_bounds(anchor):
			continue
		if plan.has(anchor):
			# Already claimed by an earlier group this wave — skip to avoid
			# overwriting. Edge case: two shape groups sharing an anchor.
			continue
		var jokers: Array = RunData.get_jokers_for_shape(category)
		var ids: Array = []
		for j in jokers:
			ids.append(j.id)
		plan[anchor] = {"shape": g.shape, "effect_ids": ids}
	return plan


# Dispatch every attached joker effect on a super candy being activated. The
# tile is still at grid[cell.x][cell.y] and is about to be popped as part of
# the match wave. Effects mutate `wave` (chip bonuses, extra_destroys, gold,
# move refunds) and `score`/`RunData` for effects that apply immediately.
#
# Effects not yet implemented (Phase 3 shape categories — intersection / 5+,
# plus Jackpot / Transmute / etc.) print a log and no-op.
func _activate_super_candy(tile: Tile, cell: Vector2i, wave: Dictionary) -> void:
	# Free Lookahead: bank two free swaps for EVERY super candy activation while
	# the joker is owned, regardless of what effects this candy carries.
	if _player_has_joker("free_lookahead"):
		_free_move_armed_this_swap += 2
	for eid in tile.effects:
		_dispatch_super_effect(eid, tile, cell, wave)


# Single super effect dispatch. Kept as a match block so each effect's
# contract is legible at a glance; the numeric tuning lives as module-level
# constants (SCORE_SPIKE_BONUS, GOLD_VEIN_AMOUNT, etc.).
func _dispatch_super_effect(eid: String, tile: Tile, cell: Vector2i, wave: Dictionary) -> void:
	match eid:
		# --- 4-in-a-row (Phase 2) ---
		"scatter":
			_collect_scatter_destroys(wave)
		"row_clearer":
			_collect_row_destroys(cell.y, wave)
		"column_clearer":
			_collect_column_destroys(cell.x, wave)
		"score_spike":
			wave.bonus_chips += SCORE_SPIKE_BONUS
		"move_refund_j":
			wave.moves_refunded += 1
		"gold_vein":
			RunData.add_gold(GOLD_VEIN_AMOUNT)
		# --- Square (Phase 2) ---
		"gold_cube":
			RunData.add_gold(RunData.round_number * GOLD_CUBE_PER_ROUND)
		"interest_spike":
			# Same formula Main uses at round end: +10g per 50g held, capped 50g.
			# Per design this double-dips — round-end interest still pays too.
			var gold_before: int = RunData.gold
			var interest: int = min((gold_before / 50) * 10, 50)
			if interest > 0:
				RunData.add_gold(interest)
		"score_mirror":
			# Multiplies the accumulated score snapshot — NOT this wave's match
			# score (which hasn't been added yet). Equivalent to granting a flat
			# bonus equal to 25% of current score.
			score = int(float(score) * SCORE_MIRROR_FACTOR)
			score_changed.emit(score)
		"combo_seed":
			wave.combo_seed_added += COMBO_SEED_DEPTH
		"freeze_frame":
			wave.freeze_frame_armed = true
		"void":
			_collect_void_destroys(wave)
		# --- Intersection (Phase 3) ---
		"transmute":
			# Queue a from→to recolor of every tile of a random present color.
			# Applied just before scoring so converted tiles score under their
			# new color (can become part of the match wave this turn).
			var tm: Dictionary = _roll_transmute_pair()
			if not tm.is_empty():
				wave.transmutes.append(tm)
		"area_bomb":
			_collect_area_destroys(cell, AREA_BOMB_RADIUS, wave)
		"gravity_flip":
			wave.gravity_flipped = true
		"color_sweep":
			_collect_color_sweep_destroys(cell, tile.type, COLOR_SWEEP_RADIUS, wave)
		"gilded":
			wave.bonus_chips += int(float(RunData.gold) * GILDED_GOLD_FRACTION)
		"free_lookahead":
			pass  # counting is handled in _activate_super_candy() so all candy
				  # types contribute, not just the one carrying this effect.
		"mult_surge":
			wave.mult_surge_added += MULT_SURGE_DEPTH
		"barnstormer":
			RunData.consumables.append("barrel_roll")
		# --- 5-in-a-row (Phase 3) ---
		"move_surge":
			wave.moves_refunded += MOVE_SURGE_COUNT
		"jackpot":
			RunData.add_gold(_count_tiles_of_type(tile.type) * JACKPOT_GOLD_PER_TILE)
		"full_cross":
			_collect_row_destroys(cell.y, wave)
			_collect_column_destroys(cell.x, wave)
		"score_nuke":
			wave.bonus_chips += SCORE_NUKE_BONUS
		"demolisher":
			_collect_area_destroys(cell, DEMOLISHER_RADIUS, wave)
		"color_bomb":
			_collect_color_bomb_destroys(tile.type, wave)
		"mult_lock":
			# Freeze the cascade multiplier at its CURRENT (pre-this-wave)
			# virtual-depth value for the rest of the round. The current wave
			# then scores at the locked value, and every subsequent wave /
			# cascade this round uses the same frozen mult regardless of depth.
			if _round_mult_lock <= 0.0:
				_round_mult_lock = _cascade_multiplier(int(wave.virtual_depth))
		"pinata":
			var common_item: Dictionary = Items.get_random_common()
			if not common_item.is_empty():
				if common_item.id == "banked_swap":
					add_banked_swaps(1)
				else:
					RunData.apply_purchase(common_item)
		_:
			# Reckless / Shiny Candy are passives (no super effect dispatch);
			# anything else hitting this branch is a catalog typo.
			push_error("[Board] super effect '%s' not yet implemented — check Jokers.catalog() for a typo." % eid)


# Apply every on-match joker the player owns. Per-wave effects fire once for
# the whole cascade wave; per-group effects fire once for each matched group.
# New on-match jokers belong in one of the two helpers below.
func _dispatch_on_match_effects(groups: Array, wave: Dictionary) -> void:
	if RunData.joker_slots.is_empty():
		return
	var owned: Dictionary = {}
	for j in RunData.get_jokers_for_category("on_match"):
		owned[j.id] = true
	if owned.is_empty():
		return
	_apply_on_match_per_wave(owned, wave)
	for group in groups:
		_apply_on_match_per_group(owned, group, wave)


# Effects that fire once per cascade wave regardless of group count.
func _apply_on_match_per_wave(owned: Dictionary, wave: Dictionary) -> void:
	# Grizzled — multiplies cascade mult by (1 + sqrt(round)/8), capped at ×2.
	if owned.has("grizzled"):
		var factor: float = 1.0 + sqrt(float(RunData.round_number)) / 8.0
		factor = floor(factor * 10.0) / 10.0
		factor = min(factor, GRIZZLED_MULT_CAP)
		wave["grizzled_mult"] = factor


# Effects that fire once per matched group within the wave.
func _apply_on_match_per_group(owned: Dictionary, group: Dictionary, wave: Dictionary) -> void:
	# Penny — +1 gold per match group.
	if owned.has("penny"):
		RunData.add_gold(PENNY_PER_MATCH)
	# Oversize — +15 chips per tile beyond the base 3.
	if owned.has("oversize"):
		var extra_tiles: int = max(0, int(group.cells.size()) - 3)
		if extra_tiles > 0:
			wave.bonus_chips += extra_tiles * OVERSIZE_PER_TILE_CHIPS
	# Lucky Refund (10%) + High Roller (20%) — combined into one roll so the
	# probabilities add (30% total) rather than compounding as two events.
	var refund_chance: float = 0.0
	if owned.has("lucky_refund"):
		refund_chance += MOVE_REFUND_LUCKY
	if owned.has("high_roller"):
		refund_chance += MOVE_REFUND_HIGH_ROLLER
	if refund_chance > 0.0 and randf() < refund_chance:
		wave.moves_refunded += 1
	# Magnet — converts one random tile to the board's most common color.
	if owned.has("magnet"):
		_apply_magnet()
	# Trickle — rolling counter, +1 move per TRICKLE_THRESHOLD groups.
	if owned.has("trickle"):
		_trickle_counter += 1
		while _trickle_counter >= TRICKLE_THRESHOLD:
			_trickle_counter -= TRICKLE_THRESHOLD
			wave.moves_refunded += 1
	# Lone Wolf — +20 chips per group, −5 per other joker owned.
	if owned.has("lone_wolf"):
		var others: int = RunData.joker_slots.size() - 1
		var bonus: int = max(0, LONE_WOLF_BASE - others * LONE_WOLF_PENALTY)
		if bonus > 0:
			wave.bonus_chips += bonus
	# Stonks — +1 sell value per match group (carries over between rounds).
	if owned.has("stonks"):
		RunData.stonks_value += 1
	# Portfolio — chips = 1/10th of total sell value of other jokers.
	if owned.has("portfolio"):
		var sell_total: int = 0
		for jid in RunData.joker_slots:
			if jid != "portfolio":
				sell_total += RunData.get_joker_sell_price(jid)
		wave.bonus_chips += sell_total / PORTFOLIO_CHIPS_DIVISOR


# --- Super candy helpers (effect tile selection) ---------------------------

# Scatter: pick SCATTER_COUNT random tiles not already queued for destruction
# (includes the active match cells implicitly, since we only add from cells
# not yet in wave.extra_destroys and the caller will union these with
# matches later — so we filter by extra_destroys only).
func _collect_scatter_destroys(wave: Dictionary) -> void:
	var pool: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if grid[x][y] == null:
				continue
			var c := Vector2i(x, y)
			if wave.extra_destroys.has(c):
				continue
			pool.append(c)
	pool.shuffle()
	var added: int = 0
	for c in pool:
		if added >= SCATTER_COUNT:
			break
		wave.extra_destroys[c] = true
		added += 1


# Row Clearer: mark every non-null cell in the row for destruction (scored).
func _collect_row_destroys(row: int, wave: Dictionary) -> void:
	for x in range(GRID_WIDTH):
		if grid[x][row] != null:
			wave.extra_destroys[Vector2i(x, row)] = true


# Column Clearer: mark every non-null cell in the column for destruction (scored).
func _collect_column_destroys(col: int, wave: Dictionary) -> void:
	for y in range(GRID_HEIGHT):
		if grid[col][y] != null:
			wave.extra_destroys[Vector2i(col, y)] = true


# Void: remove every tile of the least common color currently on the board.
# Per spec these are NOT scored — they go into void_destroys so the scoring
# pass skips them.
func _collect_void_destroys(wave: Dictionary) -> void:
	var counts: Dictionary = {}
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile == null:
				continue
			counts[tile.type] = counts.get(tile.type, 0) + 1
	if counts.is_empty():
		return
	var least_type: int = -1
	var least_count: int = 0x7fffffff
	for t in counts.keys():
		var c: int = counts[t]
		if c < least_count:
			least_count = c
			least_type = t
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and tile.type == least_type:
				wave.void_destroys[Vector2i(x, y)] = true


# Magnet: find the most common color on board and recolor one random tile
# (not already that color) to it. Idempotent when board is single-color.
func _apply_magnet() -> void:
	var counts: Dictionary = {}
	var all_tiles: Array = []
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile == null:
				continue
			all_tiles.append(tile)
			counts[tile.type] = counts.get(tile.type, 0) + 1
	if counts.is_empty():
		return
	var most_common: int = -1
	var best_count: int = -1
	for t in counts.keys():
		var c: int = counts[t]
		if c > best_count:
			best_count = c
			most_common = t
	var candidates: Array = []
	for t in all_tiles:
		if t.type != most_common:
			candidates.append(t)
	if candidates.is_empty():
		return
	candidates.shuffle()
	candidates[0].set_type(most_common)


# --- Phase 3 super helpers -------------------------------------------------

# Transmute: pick a random color currently on the board and convert every tile
# of that color into another random present color. Returns an empty dict if
# the board has fewer than 2 distinct colors (no-op).
func _roll_transmute_pair() -> Dictionary:
	var present: Dictionary = {}
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null:
				present[tile.type] = true
	var types: Array = present.keys()
	if types.size() < 2:
		return {}
	types.shuffle()
	return {"from_type": types[0], "to_type": types[1]}


# Commit a queued transmute immediately: retype every tile on the board that
# currently has from_type to to_type. Called right before scoring in
# _resolve_cascade so affected tiles score under their new color this wave.
func _apply_transmute_now(from_type: int, to_type: int) -> void:
	if from_type == to_type:
		return
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and tile.type == from_type:
				tile.set_type(to_type)


# Area destruction: add every non-null cell within `radius` of `center` (chebyshev
# distance, so radius=1 is a 3×3 box, radius=2 is 5×5). Scored like matches.
# Used by Area Bomb (intersection) and Demolisher (5+).
func _collect_area_destroys(center: Vector2i, radius: int, wave: Dictionary) -> void:
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var c := Vector2i(center.x + dx, center.y + dy)
			if not _in_bounds(c):
				continue
			if grid[c.x][c.y] != null:
				wave.extra_destroys[c] = true


# Color Sweep (intersection): destroy every tile of `color` within `radius` of
# `center`. Scored.
func _collect_color_sweep_destroys(center: Vector2i, color: int, radius: int, wave: Dictionary) -> void:
	for dx in range(-radius, radius + 1):
		for dy in range(-radius, radius + 1):
			var c := Vector2i(center.x + dx, center.y + dy)
			if not _in_bounds(c):
				continue
			var tile = grid[c.x][c.y]
			if tile != null and tile.type == color:
				wave.extra_destroys[c] = true


# Color Bomb (5+): destroy every tile on the board of the given color. Scored.
func _collect_color_bomb_destroys(color: int, wave: Dictionary) -> void:
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and tile.type == color:
				wave.extra_destroys[Vector2i(x, y)] = true


# Count the tiles on the board currently of the given type. Used by Jackpot.
func _count_tiles_of_type(t: int) -> int:
	var n: int = 0
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and tile.type == t:
				n += 1
	return n


# Shiny Candy (passive): for each cell about to be scored, if the tile at that
# cell is shiny, grant SHINY_GOLD_PER_TILE. Gold is added directly to RunData
# (not routed through `wave.bonus_chips` since the description says gold, not
# chips). Called by _score_wave when the joker is owned.
func _grant_shiny_gold(score_cells: Array) -> void:
	var total: int = 0
	for c in score_cells:
		var tile = grid[c.x][c.y]
		if tile != null and (tile as Tile).is_shiny:
			total += SHINY_GOLD_PER_TILE
	if total > 0:
		RunData.add_gold(total)


# Patience is Key (passive): count super candies currently sitting idle on the
# board. Called at score time — before activation — so it captures all supers
# the player has been leaving unactivated.
func count_super_candies() -> int:
	var n: int = 0
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile != null and (tile as Tile).is_super:
				n += 1
	return n


# Compute the score for a single wave:
#   base = Σ (BASE_SCORE_PER_TILE × shape_multiplier) over score_cells
#   base += wave.bonus_chips              (on-match + streak + super chip bonuses)
#   total = base × cascade_multiplier(wave.virtual_depth)
#
# score_cells = matches ∪ extra_destroys (void_destroys are excluded per spec).
func _score_wave(score_cells: Array, wave: Dictionary) -> int:
	var base_total: float = 0.0
	for c in score_cells:
		var tile = grid[c.x][c.y]
		if tile == null:
			continue
		base_total += BASE_SCORE_PER_TILE * _shape_multiplier(tile.type)
	base_total += float(wave.bonus_chips)
	# Shiny Candy (passive): grant +5 gold per scored shiny tile. Fires as part
	# of scoring so it picks up both matches AND extra_destroys (e.g. a shiny
	# tile caught in an Area Bomb pays out too).
	if _player_has_joker("shiny_candy"):
		_grant_shiny_gold(score_cells)
	var mult: float = _cascade_multiplier(int(wave.virtual_depth))
	if _player_has_joker("patience_is_key"):
		mult += float(count_super_candies()) * PATIENCE_MULT_PER_SUPER
	mult *= wave.get("grizzled_mult", 1.0)
	return int(base_total * mult)


# Shape multiplier — each specific boost adds +0.25×; each Sweet Glaze
# (global_boost) adds +0.05× to every type on top of that.
func _shape_multiplier(tile_type: int) -> float:
	var id: String = Items.shape_multiplier_id_for_type(tile_type)
	var count: int = RunData.count_permanent(id) if id != "" else 0
	var global_count: int = RunData.count_permanent("global_boost")
	return 1.0 + float(count) * 0.25 + float(global_count) * 0.05


# Cascade multiplier — requires at least one Cascade Bonus to do anything.
# Formula: 1 + 0.25 × stacks × cascade_depth   (cascade_depth is 0-based)
#   depth 0           → 1×              (first match, never bonused)
#   1 stack, depth 1  → 1.25×
#   1 stack, depth 2  → 1.5×
#   2 stacks, depth 1 → 1.5×
#
# If Multiplier Lock (5+) has fired this round, the locked value overrides the
# dynamic formula for every subsequent wave this round.
func _cascade_multiplier(cascade_depth: int) -> float:
	if _round_mult_lock > 0.0:
		return _round_mult_lock
	if cascade_depth == 0:
		return 1.0
	var stacks: int = RunData.count_permanent("cascade_bonus")
	if stacks == 0:
		return 1.0
	return 1.0 + 0.25 * float(stacks) * float(cascade_depth)


# Pop the tiles at every cell in `cells`, EXCEPT any cell in `keep_plan`
# (those survive and will be marked as super candies by the caller).
# `cells` is the full pop set — matches plus any extra_destroys/void_destroys
# queued by super candy effects.
func _pop_matches(cells: Array, keep_plan: Dictionary) -> void:
	var tween: Tween = create_tween().set_parallel(true)
	var any: bool = false
	for c in cells:
		if keep_plan.has(c):
			continue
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


# Gravity slides tiles in the given direction and returns when the tween is
# done. Direction "down" (default) is the standard match-3 behavior: tiles
# fall to the bottom row. Direction "right" is the Gravity Flip mode (tiles
# slide toward the right column). Only "down" and "right" are supported right
# now — adding more directions is a matter of mirroring the write-pointer loop.
func _apply_gravity(direction: String = "down") -> void:
	var tween: Tween = create_tween().set_parallel(true)
	var any: bool = false
	if direction == "down":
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
	else:  # "right"
		for y in range(GRID_HEIGHT):
			var write_x: int = GRID_WIDTH - 1
			for x in range(GRID_WIDTH - 1, -1, -1):
				if grid[x][y] == null:
					continue
				if write_x != x:
					grid[write_x][y] = grid[x][y]
					grid[x][y] = null
					tween.tween_property(grid[write_x][y], "position", _grid_to_pos(write_x, y), FALL_TIME)
					any = true
				write_x -= 1
	if any:
		await tween.finished
	else:
		tween.kill()


func _refill(direction: String = "down") -> void:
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
			# Shiny Candy (passive): each newly spawned tile rolls the shiny
			# chance if the joker is owned. Visual highlight is driven by
			# Tile._draw based on the flag.
			if _player_has_joker("shiny_candy") and randf() < SHINY_SPAWN_CHANCE:
				(tile as Tile).set_shiny(true)
			# Spawn offscreen on the appropriate entry edge and slide in.
			if direction == "down":
				tile.position = _grid_to_pos(x, -1)
			else:  # "right" — tiles enter from the left edge moving right
				tile.position = _grid_to_pos(-1, y)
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
# swap in-place on the type array (no nodes moved) and testing for a run of 3
# (or a 2×2 square if the player owns a Square joker).
func _has_valid_move() -> bool:
	# Build a flat type grid for cheap simulation.
	var types: Array = []
	for x in range(GRID_WIDTH):
		var col: Array = []
		for y in range(GRID_HEIGHT):
			col.append(grid[x][y].type if grid[x][y] != null else -1)
		types.append(col)
	var check_squares: bool = RunData.has_joker_for_shape("shape_square")

	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			# Test swap with right neighbor.
			if x + 1 < GRID_WIDTH:
				if _swap_creates_match(types, x, y, x + 1, y, check_squares):
					return true
			# Test swap with bottom neighbor.
			if y + 1 < GRID_HEIGHT:
				if _swap_creates_match(types, x, y, x, y + 1, check_squares):
					return true
	return false


# Simulates swapping two cells in the type grid and checks if either cell is
# part of a run of 3+ (or 2×2 square if check_squares) after the swap.
# Restores the grid before returning.
func _swap_creates_match(types: Array, ax: int, ay: int, bx: int, by: int, check_squares: bool) -> bool:
	var tmp: int = types[ax][ay]
	types[ax][ay] = types[bx][by]
	types[bx][by] = tmp
	var result: bool = _type_in_match(types, ax, ay) or _type_in_match(types, bx, by)
	if not result and check_squares:
		result = _type_in_square(types, ax, ay) or _type_in_square(types, bx, by)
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


# Returns true if (x,y) is part of any 2×2 same-type cluster.
# Only used when the player owns a Square joker — otherwise squares don't
# exist as matches per the game design.
func _type_in_square(types: Array, x: int, y: int) -> bool:
	var t: int = types[x][y]
	if t < 0:
		return false
	# Check all 4 possible 2×2 squares that could contain (x,y).
	for dx in [-1, 0]:
		for dy in [-1, 0]:
			var ax: int = x + dx
			var ay: int = y + dy
			if ax < 0 or ay < 0 or ax + 1 >= GRID_WIDTH or ay + 1 >= GRID_HEIGHT:
				continue
			if types[ax][ay]     == t \
					and types[ax + 1][ay]     == t \
					and types[ax][ay + 1]     == t \
					and types[ax + 1][ay + 1] == t:
				return true
	return false


# --- Serialization (save/load) ----------------------------------------------

# Capture the full board state into a plain dict that can be JSON-encoded.
# Main calls this after every resolved swap, bundling it into RunData.save_game().
# Keys are intentionally short to keep the save file compact.
#
#   grid[x][y] — null for empty, or { "t": type, "sh": shiny, "su": super,
#                                      "st": shape_type, "ef": effects }
#                (sh/su/st/ef omitted when false/empty to save space)
#   streak / trickle / mult_lock / free_move — board-scoped state vars
func serialize() -> Dictionary:
	var grid_data: Array = []
	for x in range(GRID_WIDTH):
		var col: Array = []
		for y in range(GRID_HEIGHT):
			var tile = grid[x][y]
			if tile == null:
				col.append(null)
			else:
				var t: Tile = tile as Tile
				var cell: Dictionary = {"t": t.type}
				if t.is_shiny:
					cell["sh"] = true
				if t.is_super:
					cell["su"] = true
					cell["st"] = t.shape_type
					cell["ef"] = t.effects.duplicate()
				col.append(cell)
		grid_data.append(col)
	return {
		"grid":      grid_data,
		"streak":    _streak_bonus,
		"trickle":   _trickle_counter,
		"mult_lock": _round_mult_lock,
		"free_move": _free_move_armed,
	}


# Rebuild the board from a previously serialized dict. All current tiles are
# freed immediately (not queue_freed) and replaced with new ones matching the
# saved layout. Called by Main._ready() when loading a mid-round save.
# Does NOT touch board.score — Main handles that separately via add_score().
func deserialize(data: Dictionary) -> void:
	# Immediately free all existing tiles so there's no overlap with the new ones.
	for x in range(GRID_WIDTH):
		for y in range(GRID_HEIGHT):
			if grid[x][y] != null:
				grid[x][y].free()
				grid[x][y] = null

	var grid_data: Array = data.get("grid", [])
	for x in range(min(grid_data.size(), GRID_WIDTH)):
		var col = grid_data[x]
		if not col is Array:
			continue
		for y in range(min(col.size(), GRID_HEIGHT)):
			var cell = col[y]
			if cell == null or not cell is Dictionary:
				continue
			var tile: Node2D = TileScene.instantiate()
			add_child(tile)
			tile.set_type(int(cell.get("t", 0)))
			if cell.get("sh", false):
				(tile as Tile).set_shiny(true)
			if cell.get("su", false):
				(tile as Tile).mark_super(
					str(cell.get("st", "")),
					Array(cell.get("ef", []))
				)
			tile.position = _grid_to_pos(x, y)
			grid[x][y] = tile

	# Restore board-scoped state vars.
	_streak_bonus    = int(data.get("streak", 0))
	_trickle_counter = int(data.get("trickle", 0))
	_round_mult_lock = float(data.get("mult_lock", 0.0))
	# free_move was a bool in older saves; int() of true/false = 1/0, so backwards-compatible.
	_free_move_armed = int(data.get("free_move", 0))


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
	# Shuffle types until a valid move exists. Normally terminates within a few
	# attempts — with 6 colors on a 64-cell board, valid swaps are common. If
	# max_attempts is exhausted (pathological RNG), fall through to a forced
	# seed: place three same-type tiles in a known row so a valid move is
	# guaranteed. Prevents a soft-lock where the player can't move.
	var max_attempts: int = 100
	var attempt: int = 0
	while not _has_valid_move() and attempt < max_attempts:
		tiles.shuffle()
		for i in range(tiles.size()):
			tiles[i].set_type(randi() % NUM_TYPES)
		attempt += 1
	if not _has_valid_move():
		push_warning("Board deadlock resolution exhausted %d shuffles; seeding a guaranteed match." % max_attempts)
		_seed_guaranteed_match()
	board_shuffled.emit()


# Forces a valid swap by placing a specific 4-tile pattern in the top-left:
# two same-type tiles at (0,0) and (1,0), and a third at (2,1). Swapping
# (2,1) with (2,0) forms a horizontal 3-match. Called only when randomized
# shuffle attempts exhaust — guaranteed to make the board solvable.
func _seed_guaranteed_match() -> void:
	var t: int = randi() % NUM_TYPES
	# Pick a different type for the adjacent cells so the seed doesn't create
	# an immediate 3-in-a-row (which would resolve before the player moves).
	var other: int = (t + 1) % NUM_TYPES
	grid[0][0].set_type(t)
	grid[1][0].set_type(t)
	grid[2][0].set_type(other)
	grid[2][1].set_type(t)

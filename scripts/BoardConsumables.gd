extends RefCounted
class_name BoardConsumables

# Consumable handlers extracted from Board.gd (issue #90) -- a PURE MOVE, no
# behaviour change. Board owns one instance (`Board._consumables`) and keeps
# thin delegating stubs under the original names, so Main.gd, scene signal
# connections and the armed-click dispatch in Board._unhandled_input are
# unchanged. All shared state (grid, busy, score, _armed_consumable, the
# cascade/pop/gravity helpers, the signals) stays on Board and is reached
# through `board`. Signals are still declared on and emitted from Board.
#
# To add a click-armed consumable: add the arm_/handle_/execute_ trio here, a
# stub per public entry point on Board, a case in Board._unhandled_input, the
# `X_used` signal on Board, and (as always) the Items.catalog() entry.

var board: Board


func _init(p_board: Board) -> void:
	board = p_board


# Handle a click while cherry pick is armed. Ignores null cells and super
# candies (stays armed). On a valid regular candy: consumes the charge,
# scores and pops the tile, then runs the standard cascade.
func _handle_cherry_pick_click(cell: Vector2i) -> void:
	var tile = board.grid[cell.x][cell.y]
	if tile == null:
		return
	if (tile as Tile).is_super or (tile as Tile).is_stone:
		return
	board._armed_consumable = ""
	RunData.consume("cherry_pick")
	board.busy = true
	await _execute_cherry_pick(cell)
	board.busy = false


# How an item that pops, moves or recolors candies ends (#468): the settle of a
# cascade wave (gravity, the Blackout sweep, Minefield defuses, refill), the cascade,
# and only then the banked swaps it earned, before its `_used` signal saves. Items
# refill under the Drought boss too. `settle` is false when
# the board must not move first.
func _settle_and_cascade(direction: String = "down", settle: bool = true) -> void:
	if settle:
		await board._settle_board(direction, false)
	await board._resolve_cascade()
	board._promote_free_moves()


# Points, shiny gold and colour tally for the cells a consumable destroys, shard
# pops included (#122: a glass candy scores x2). Wildcards score neutral and
# credit no colour. Call before the pop.
func _tally(cells: Array, sweet_spot: bool = false) -> Dictionary:
	var trace := ScoreTrace.new()   # for the Last wave view (#167)
	trace.title = "Last item"
	var gained: int = 0
	var colors: Dictionary = {}
	for c in cells:
		var t = board.grid[c.x][c.y]
		if t == null:
			continue
		var tile: Tile = t as Tile
		var scoring_color: int = -1 if tile.is_wildcard else tile.type
		gained += int(trace.candy(BoardScorer.tile_base_points(), board._score_worn_cell(c), {
			"Candy boosts": BoardScorer.shape_multiplier(scoring_color),
			"Glass": BoardScorer.glass_mult(tile),
			"Sweet Spot": BoardScorer.sweet_spot_mult(c) if sweet_spot else 1.0,
		}))
		if scoring_color >= 0:
			colors[scoring_color] = colors.get(scoring_color, 0) + 1
		if board._player_has_joker("shiny_candy") and tile.is_shiny:
			RunData.add_gold(Board.SHINY_GOLD_PER_TILE)
	trace.gained = gained
	trace.round_candies(gained)
	if trace.candies > 0:
		board.last_trace = trace
	return {"gained": gained, "colors": colors}


# Score and destroy a single tile without spending a swap, then run gravity +
# cascade so the board settles normally. Emits cherry_pick_used when done.
# Wildcard cherry-pick: scores as a neutral 1.0× (no shape multiplier, no
# color-collection credit). The wildcard never joined a match, so there's no
# "color it became" to attribute the pick to.
func _execute_cherry_pick(cell: Vector2i) -> void:
	var shards: Dictionary = board._shatter_for_consumable([cell])
	var tally: Dictionary = _tally(shards.cells)
	board._play_shards(shards.paths)
	await board._pop_matches(shards.cells, {})
	board._damage_jelly_for_consumable(shards.cells, shards.stones)
	board.score += int(tally.gained)
	board._show_score(shards.cells, int(tally.gained))
	board.score_changed.emit(board.score)
	if not tally.colors.is_empty():
		board.tiles_scored.emit(tally.colors)
	await _settle_and_cascade()
	board.cherry_pick_used.emit()


# Handle a click while super cherry pick is armed. Works on both regular and
# super candies. Regular candies behave identically to Cherry Pick (reuses
# _execute_cherry_pick which emits cherry_pick_used — Main's handler refreshes
# both buttons). Super candies trigger their full activation.
func _handle_super_cherry_pick_click(cell: Vector2i) -> void:
	var tile = board.grid[cell.x][cell.y]
	if tile == null or (tile as Tile).is_stone:
		return
	board._armed_consumable = ""
	RunData.consume("super_cherry_pick")
	board.busy = true
	if (tile as Tile).is_super:
		await _execute_super_candy_cherry_pick(cell)
	else:
		await _execute_cherry_pick(cell)
	board.busy = false


# Activate a super candy via targeted pick: fire its effects, score all
# affected tiles, pop them, then run gravity + cascade normally.
func _execute_super_candy_cherry_pick(cell: Vector2i) -> void:
	var tile := board.grid[cell.x][cell.y] as Tile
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
		"score_mirror_mult": 1.0,
	}
	board._glass_budget = Glass.SHATTERS_PER_MOVE   # a use is a move (#122)
	board._activate_super_candy(tile, cell, wave)
	# Chain: extra_destroys that hit other super candies activate them too.
	var activated: Dictionary = {cell: true}
	var keep_chaining: bool = true
	while keep_chaining:
		keep_chaining = false
		for c in wave.extra_destroys.keys():
			if activated.has(c):
				continue
			var ct = board.grid[c.x][c.y]
			if ct != null and (ct as Tile).is_super:
				activated[c] = true
				board._activate_super_candy(ct, c, wave)
				keep_chaining = true
		# Glass (#122): blasted shells shatter; shards may hit more supers.
		if not board._shatter_glass([cell], wave).is_empty():
			keep_chaining = true
	# Free Lookahead banks are promoted once, by _promote_free_moves (see the
	# comment on _free_move_armed_this_swap), not per-wave — a mid-cascade
	# promotion would duplicate that work since nothing between waves reads
	# _free_move_armed.
	# Apply transmutes before scoring so converted tiles score under new color.
	for tm in wave.transmutes:
		board._apply_transmute_now(int(tm.from_type), int(tm.to_type))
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
	# Stones (#116) are not scored or popped: a blast on one is a single hit.
	var stone_direct: Array = board._extract_stones(score_cells)
	board._extract_stones(pop_cells)
	# Emit for color-collection win condition tracking. Wildcards in
	# super-cherry-pick (or area chains kicked off by it) have no resolved
	# color — skip them rather than crediting an arbitrary type.
	var type_counts: Dictionary = {}
	for sc in score_cells:
		var st = board.grid[sc.x][sc.y]
		if st == null:
			continue
		if (st as Tile).is_wildcard:
			continue
		type_counts[(st as Tile).type] = type_counts.get((st as Tile).type, 0) + 1
	if not type_counts.is_empty():
		board.tiles_scored.emit(type_counts)
	var gained: int = board._score_wave(score_cells, wave)
	board.score += gained
	board._show_score(score_cells, gained)
	board.score_changed.emit(board.score)
	if wave.moves_refunded > 0:
		board.move_refunded.emit(wave.moves_refunded)
	board._play_shards(wave.get("shard_paths", []))
	await board._pop_matches(pop_cells, {})
	var gdir: String = "right" if wave.gravity_flipped else "down"
	board._damage_jelly_for_consumable(pop_cells, stone_direct, gdir, wave)
	await _settle_and_cascade(gdir, not wave.skip_gravity)
	board.super_cherry_pick_used.emit()


# Tile Freeze (#156): hold the clicked candy in place for Tile.FREEZE_SWAPS spent
# swaps. An obstacle, a Blackout candy or a frozen one is ignored (stays armed).
# Losing the last move shuffles at once, before the `_used` signal saves.
func _handle_tile_freeze_click(cell: Vector2i) -> void:
	var tile = board.grid[cell.x][cell.y]
	if tile == null:
		return
	var t: Tile = tile as Tile
	if t.is_stone or t.is_cotton_candy or t.is_bomb or t.is_frozen() or board._is_blackout_tile(t):
		return
	board._armed_consumable = ""
	RunData.consume("tile_freeze")
	t.set_freeze(Tile.FREEZE_SWAPS)
	board._resolve_deadlock()
	board.tile_freeze_used.emit()


func _handle_barrel_roll_click(cell: Vector2i) -> void:
	var tile = board.grid[cell.x][cell.y]
	if tile == null:
		return
	# A roll that would push a stone off the board edge (it would be freed with no hit)
	# is refused and stays armed, like any other invalid target (#116). So is one that
	# would move a frozen candy (#156).
	if _barrel_roll_loses_stone(cell) or _barrel_roll_holds_frozen(cell):
		return
	board._armed_consumable = ""
	RunData.consume("barrel_roll")
	board.busy = true
	await _execute_barrel_roll(cell)
	board.busy = false


# True when the 3x3 around `center` holds a frozen candy, which must not move (#156).
func _barrel_roll_holds_frozen(center: Vector2i) -> bool:
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var c := Vector2i(center.x + dx, center.y + dy)
			if board._in_bounds(c) and board._is_frozen_slot(board.grid[c.x][c.y]):
				return true
	return false


# True when rotating the 3x3 around `center` would drop a stone off the board.
func _barrel_roll_loses_stone(center: Vector2i) -> bool:
	for dx in range(-1, 2):
		for dy in range(-1, 2):
			var src := Vector2i(center.x + dx, center.y + dy)
			if not board._in_bounds(src) or board._stone_at(src) == null:
				continue
			var dst := Vector2i(center.x - dy, center.y + dx)
			if not board._in_bounds(dst):
				return true
	return false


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
			if board._in_bounds(src):
				snapshot[Vector2i(dx, dy)] = board.grid[src.x][src.y]
	for offset: Vector2i in snapshot.keys():
		board.grid[center.x + offset.x][center.y + offset.y] = null

	var center_pos: Vector2 = board._grid_to_pos(center.x, center.y)
	var tween := board.create_tween().set_parallel(true)
	var any_animated: bool = false

	for offset: Vector2i in snapshot.keys():
		var tile = snapshot[offset]
		var rotated := Vector2i(-offset.y, offset.x)
		var dst := Vector2i(center.x + rotated.x, center.y + rotated.y)
		if not board._in_bounds(dst):
			if tile != null:
				board._credit_cotton(tile)
				tile.queue_free()
			continue
		board.grid[dst.x][dst.y] = tile
		if tile == null:
			continue
		# 90° CW in screen coords (Y-down) = +PI/2 radians.
		# Center tile (r ≈ 0) has no arc to sweep; snap it directly.
		var r: float = (tile.position - center_pos).length()
		if r < 1.0:
			tile.position = board._grid_to_pos(dst.x, dst.y)
			continue
		var a0: float = atan2(tile.position.y - center_pos.y, tile.position.x - center_pos.x)
		var a1: float = a0 + PI / 2.0
		tween.tween_method(
			_barrel_roll_arc.bind(tile, center_pos, r, a0, a1),
			0.0, 1.0, board._anim(Board.FALL_TIME)
		)
		any_animated = true

	if any_animated:
		await tween.finished
	else:
		tween.kill()
	await _settle_and_cascade()
	board.barrel_roll_used.emit()


# Moves `tile` along a circular arc of radius `r` around `center_pos`,
# sweeping from angle `a0` to `a1` as t goes 0→1.
func _barrel_roll_arc(t: float, tile: Node2D, center_pos: Vector2, r: float, a0: float, a1: float) -> void:
	var angle: float = lerp(a0, a1, t)
	tile.position = center_pos + Vector2(cos(angle) * r, sin(angle) * r)


# --- Chromatic Bomb ---------------------------------------------------------
# Pick a color → every non-special tile of that color is destroyed and scored
# as a single wave (cascade depth 0). Bombs and cotton candy on the targeted
# color are skipped so the item can't be used as a backdoor bomb-defuse or
# cotton-candy clearer. Super candies of that color ARE included since they
# score normally and their effects can fire via the subsequent _resolve_cascade.
func use_chromatic_bomb(color: int) -> void:
	if RunData.count_consumable("chromatic_bomb") <= 0:
		return
	if board.busy:
		return
	RunData.consume("chromatic_bomb")
	board.busy = true
	await _execute_chromatic_bomb(color)
	board.busy = false
	board.chromatic_bomb_used.emit()


func _execute_chromatic_bomb(color: int) -> void:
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
		"score_mirror_mult": 1.0,
	}
	var score_cells: Array = []
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			var tile = board.grid[x][y]
			if tile == null:
				continue
			var t: Tile = tile as Tile
			if t.is_bomb or t.is_cotton_candy or t.is_stone:
				continue
			# Wildcards are color-agnostic — chromatic bomb targets one specific
			# color, so wildcards are intentionally left on the board.
			if t.is_wildcard:
				continue
			if t.type == color:
				score_cells.append(Vector2i(x, y))
	if score_cells.is_empty():
		return
	var shards: Dictionary = board._shatter_for_consumable(score_cells)
	score_cells = shards.cells
	# Tracking for collect-color win condition (shard pops of any color count).
	var type_counts: Dictionary = {}
	for c in score_cells:
		var st: Tile = board.grid[c.x][c.y] as Tile
		if not st.is_wildcard:
			type_counts[st.type] = type_counts.get(st.type, 0) + 1
	board.tiles_scored.emit(type_counts)
	var gained: int = board._score_wave(score_cells, wave)
	board.score += gained
	board._show_score(score_cells, gained)
	board.score_changed.emit(board.score)
	board._play_shards(shards.paths)
	await board._pop_matches(score_cells, {})
	board._damage_jelly_for_consumable(score_cells, shards.stones)
	await _settle_and_cascade()


# --- Re-shuffle -------------------------------------------------------------
# Randomize the type of every non-special tile on the board. Bombs, super
# candies, and cotton candy keep their state. Does not auto-cascade — the
# RNG retries up to 20 times to land on a no-immediate-match distribution,
# then falls back to the deadlock resolver to guarantee a playable board.
# Blackout color is treated as forbidden everywhere (not just the bottom row)
# so the player can't be stranded with a board of unmatchable tiles.
func use_reshuffle() -> void:
	if RunData.count_consumable("reshuffle") <= 0:
		return
	if board.busy:
		return
	RunData.consume("reshuffle")
	board.busy = true
	await _execute_reshuffle()
	board.busy = false
	board.reshuffle_used.emit()


func _execute_reshuffle() -> void:
	var eligible: Array = _reshuffle_types()
	# Brief scale pulse so the player perceives the reassignment.
	var tween1 := board.create_tween().set_parallel(true)
	for cell in eligible:
		var t = board.grid[cell.x][cell.y]
		if t != null:
			tween1.tween_property(t, "scale", Vector2(1.15, 1.15), 0.06)
	if not eligible.is_empty():
		await tween1.finished
	var tween2 := board.create_tween().set_parallel(true)
	for cell in eligible:
		var t = board.grid[cell.x][cell.y]
		if t != null:
			tween2.tween_property(t, "scale", Vector2.ONE, 0.06)
	if not eligible.is_empty():
		await tween2.finished


# New colours for every plain candy; returns the cells it recoloured.
func _reshuffle_types() -> Array:
	var eligible: Array = []
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			var tile = board.grid[x][y]
			if tile == null:
				continue
			var t: Tile = tile as Tile
			if t.is_bomb or t.is_cotton_candy or t.is_super or t.is_wildcard or t.is_stone or t.is_frozen():
				continue
			eligible.append(Vector2i(x, y))
	var weights: Array = board._spawn_weights()   # once for the whole re-shuffle (#466)
	for cell in eligible:
		(board.grid[cell.x][cell.y] as Tile).set_type(board._shuffle_type(weights))
	board._break_ready_matches([], weights)
	# Always run the deadlock resolver after: it guarantees a valid swap exists.
	board._resolve_deadlock(weights)
	return eligible


func _handle_detonator_click(cell: Vector2i) -> void:
	var tile = board.grid[cell.x][cell.y]
	if tile == null:
		return
	var t: Tile = tile as Tile
	# Don't target bombs / cotton candy directly — leave armed so the player can
	# pick a different center.
	if t.is_bomb or t.is_cotton_candy or t.is_stone:
		return
	board._armed_consumable = ""
	RunData.consume("detonator")
	board.busy = true
	await _execute_detonator(cell)
	board.busy = false
	board.detonator_used.emit()


func _execute_detonator(center: Vector2i) -> void:
	var cells: Array = []
	for offset in [Vector2i.ZERO, Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
		var c: Vector2i = center + offset
		if not board._in_bounds(c):
			continue
		var tile = board.grid[c.x][c.y]
		if tile == null:
			continue
		var t: Tile = tile as Tile
		if t.is_bomb or t.is_cotton_candy or t.is_stone:
			continue
		cells.append(c)
	if cells.is_empty():
		return
	var shards: Dictionary = board._shatter_for_consumable(cells)
	var tally: Dictionary = _tally(shards.cells)
	board._play_shards(shards.paths)
	await board._pop_matches(shards.cells, {})
	board._damage_jelly_for_consumable(shards.cells, shards.stones)
	board.score += int(tally.gained)
	board._show_score(shards.cells, int(tally.gained))
	board.score_changed.emit(board.score)
	if not tally.colors.is_empty():
		board.tiles_scored.emit(tally.colors)
	await _settle_and_cascade()


func _handle_color_convert_click(cell: Vector2i) -> void:
	var t = board.grid[cell.x][cell.y]
	if t == null:
		return
	var tile: Tile = t as Tile
	if tile.is_bomb or tile.is_super or tile.is_cotton_candy or tile.is_wildcard or tile.is_stone:
		return
	if tile.type == board._color_convert_target:
		return
	board._armed_consumable = ""
	RunData.consume("color_convert")
	board.busy = true
	tile.set_type(board._color_convert_target)
	board._color_convert_target = -1
	# Conversion can directly create a match — cascade to resolve it. Nothing moved,
	# so settle first only when the Blackout zone has to take the candy: gravity
	# would otherwise drop the new match into a Drought hole.
	var into_zone: bool = tile.type == RunData.blackout_color and cell.y >= board.blackout_defuse_top_row()
	await _settle_and_cascade("down", into_zone)
	board.busy = false
	board.color_convert_used.emit()


func arm_color_convert(to_color: int) -> void:
	if RunData.count_consumable("color_convert") <= 0:
		return
	if board.selected != Vector2i(-1, -1):
		board._set_highlight(board.selected, false)
		board.selected = Vector2i(-1, -1)
	board._color_convert_target = to_color
	board._armed_consumable = "color_convert"


# Super Converter (#152): a second press puts it away again.
func arm_super_converter() -> bool:
	if board._armed_consumable == "super_converter":
		board._armed_consumable = ""
		return false
	return RunData.super_maker() != "" and board._arm_consumable("super_converter")


# Any other target than a plain candy is ignored, so the item stays armed and unspent.
# The new super is wild: it can finish a match, which then pops at once.
func _handle_super_converter_click(cell: Vector2i) -> void:
	var jid: String = RunData.super_maker()
	if jid == "":
		board._armed_consumable = ""
		return
	var tile = board.grid[cell.x][cell.y]
	if tile == null or not board._can_become_super(tile as Tile):
		return
	board._armed_consumable = ""
	RunData.consume("super_converter")
	board.busy = true
	(tile as Tile).mark_super(BoardMatcher.joker_category_to_shape(Jokers.by_id(jid).category), [jid])
	Sfx.clink()
	if board._fx != null:
		board._fx.sparkle(board._grid_to_pos(cell.x, cell.y))
	await _settle_and_cascade("down", false)   # nothing moved, as for Color Convert
	board.busy = false
	board.super_converter_used.emit()


func _handle_sugar_crusher_click(cell: Vector2i) -> void:
	var tile = board.grid[cell.x][cell.y]
	if tile == null:
		return
	board._armed_consumable = ""
	RunData.consume("sugar_crusher")
	board.busy = true
	await _execute_sugar_crusher(cell)
	board.busy = false
	board.sugar_crusher_used.emit()


func _execute_sugar_crusher(cell: Vector2i) -> void:
	# Left half (columns 0-3) → destroy row; right half (columns 4-7) → destroy column.
	var all_cells: Array = []
	if cell.x <= 3:
		for x in range(Board.GRID_WIDTH):
			if board.grid[x][cell.y] != null:
				all_cells.append(Vector2i(x, cell.y))
	else:
		for y in range(Board.GRID_HEIGHT):
			if board.grid[cell.x][y] != null:
				all_cells.append(Vector2i(cell.x, y))
	# Filter: skip bombs and cotton candy.
	var score_cells: Array = []
	for c in all_cells:
		var t = board.grid[c.x][c.y]
		if t == null:
			continue
		var tile: Tile = t as Tile
		if tile.is_bomb or tile.is_cotton_candy or tile.is_stone:
			continue
		score_cells.append(c)
	if score_cells.is_empty():
		return
	# Score all cells (supers are included in pop but do NOT activate their effects).
	var shards: Dictionary = board._shatter_for_consumable(score_cells)
	var tally: Dictionary = _tally(shards.cells, true)
	board._play_shards(shards.paths)
	# Pop with empty spawn plan so supers are never promoted (they just disappear).
	await board._pop_matches(shards.cells, {})
	board._damage_jelly_for_consumable(shards.cells, shards.stones)
	board.score += int(tally.gained)
	board._show_score(shards.cells, int(tally.gained))
	board.score_changed.emit(board.score)
	if not tally.colors.is_empty():
		board.tiles_scored.emit(tally.colors)
	await _settle_and_cascade()


func arm_wildcard_candy() -> bool:
	if RunData.count_consumable("wildcard_candy") <= 0:
		return false
	if board._armed_consumable == "wildcard_candy":
		# Toggle off — only allowed before the first placement (charges full).
		if board._wildcard_charges_remaining == Board.WILDCARD_PLACEMENTS_PER_USE:
			board._armed_consumable = ""
			board._wildcard_charges_remaining = 0
		return false
	if not board._arm_consumable("wildcard_candy"):
		return false
	board._wildcard_charges_remaining = Board.WILDCARD_PLACEMENTS_PER_USE
	return true


# Handle a click while wildcard candy is armed. Converts the clicked tile to
# a wildcard if it's a normal candy (not super / bomb / cotton candy / already
# wildcard). Each successful placement decrements the charge counter; the item
# is consumed on the FIRST placement so partial-use can't be exploited via a
# cancel. The last placement clears the armed state.
func _handle_wildcard_candy_click(cell: Vector2i) -> void:
	var tile = board.grid[cell.x][cell.y]
	if tile == null:
		return
	var t: Tile = tile as Tile
	# Wildcards can only replace normal candies — converting a super/bomb/
	# cotton-candy would either erase a paid-for effect or unblock a boss
	# obstacle for free. Keep the click "armed" so the player can re-aim.
	if t.is_super or t.is_bomb or t.is_cotton_candy or t.is_wildcard or t.is_stone:
		return
	# Consume on first placement so a mid-use cancel can't refund the item.
	if board._wildcard_charges_remaining == Board.WILDCARD_PLACEMENTS_PER_USE:
		RunData.consume("wildcard_candy")
	t.set_wildcard(true)
	board._wildcard_charges_remaining -= 1
	board.wildcard_candy_placement.emit(board._wildcard_charges_remaining)
	if board._wildcard_charges_remaining <= 0:
		board._armed_consumable = ""
		board.wildcard_candy_used.emit()


func arm_swap_anywhere() -> bool:
	if RunData.count_consumable("swap_anywhere") <= 0:
		return false
	if board._armed_consumable == "swap_anywhere":
		# Toggle off: only if no first click yet.
		if board._swap_anywhere_first_cell == Vector2i(-1, -1):
			board._armed_consumable = ""
		return false
	if not board._arm_consumable("swap_anywhere"):
		return false
	board._swap_anywhere_first_cell = Vector2i(-1, -1)
	return true


func _handle_swap_anywhere_click(cell: Vector2i) -> void:
	var tile = board.grid[cell.x][cell.y]
	if tile == null:
		return
	var t: Tile = tile as Tile
	# Skip non-swappable tiles.
	if Board._is_unswappable(t):
		return
	if board._swap_anywhere_first_cell == Vector2i(-1, -1):
		# First click: set the source tile.
		board._swap_anywhere_first_cell = cell
		board._set_highlight(cell, true)
		return
	# Second click: attempt the swap.
	var from: Vector2i = board._swap_anywhere_first_cell
	board._set_highlight(from, false)
	board._swap_anywhere_first_cell = Vector2i(-1, -1)
	if from == cell:
		# Same cell clicked twice — deselect without disarming.
		return
	# Stay armed until the swap actually sticks: a reverted (matchless) swap
	# keeps the charge so the player can retry.
	await board._try_swap(from, cell)
	if board._last_swap_reverted:
		return
	board._armed_consumable = ""
	RunData.consume("swap_anywhere")
	board.swap_anywhere_used.emit()


# Seed Packets (#112). The armed kind is the item id ("seed_packet_<rarity>").
# Plants only on an in-bounds cell with no seed and no jelly; any other target
# is ignored, so the packet stays armed and unspent.
func _seed_packet_rarity(kind: String) -> String:
	return kind.trim_prefix("seed_packet_") if kind.begins_with("seed_packet_") else ""


func arm_seed_packet(rarity: String) -> bool:
	return board._arm_consumable("seed_packet_" + rarity)


func _handle_seed_packet_click(cell: Vector2i) -> void:
	var kind: String = board._armed_consumable
	var rarity: String = _seed_packet_rarity(kind)
	if rarity == "" or not board._in_bounds(cell):
		return
	if int(board.jelly_grid[cell.x][cell.y]) > 0:
		return
	if not board.place_seed(cell, rarity):
		return
	board._armed_consumable = ""
	RunData.consume(kind)
	board.seed_packet_used.emit()

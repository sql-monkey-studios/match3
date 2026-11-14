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
	if (tile as Tile).is_super:
		return
	board._armed_consumable = ""
	RunData.consume("cherry_pick")
	board.busy = true
	await _execute_cherry_pick(cell)
	board.busy = false


# Score and destroy a single tile without spending a swap, then run gravity +
# cascade so the board settles normally. Emits cherry_pick_used when done.
# Wildcard cherry-pick: scores as a neutral 1.0× (no shape multiplier, no
# color-collection credit). The wildcard never joined a match, so there's no
# "color it became" to attribute the pick to.
func _execute_cherry_pick(cell: Vector2i) -> void:
	var tile := board.grid[cell.x][cell.y] as Tile
	var scoring_color: int = -1 if tile.is_wildcard else tile.type
	var gained: int = int(BoardScorer.BASE_SCORE_PER_TILE * BoardScorer.shape_multiplier(scoring_color))
	if board._player_has_joker("shiny_candy") and tile.is_shiny:
		RunData.add_gold(Board.SHINY_GOLD_PER_TILE)
	await board._pop_matches([cell], {})
	board._damage_jelly_for_consumable([cell])
	board.score += gained
	board.score_changed.emit(board.score)
	if scoring_color >= 0:
		board.tiles_scored.emit({scoring_color: 1})
	await board._apply_gravity("down")
	await board._refill("down")
	await board._resolve_cascade()
	board.cherry_pick_used.emit()


# Handle a click while super cherry pick is armed. Works on both regular and
# super candies. Regular candies behave identically to Cherry Pick (reuses
# _execute_cherry_pick which emits cherry_pick_used — Main's handler refreshes
# both buttons). Super candies trigger their full activation.
func _handle_super_cherry_pick_click(cell: Vector2i) -> void:
	var tile = board.grid[cell.x][cell.y]
	if tile == null:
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
	# Free Lookahead banks are promoted once at the end of _try_swap (see the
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
	board.score_changed.emit(board.score)
	if wave.moves_refunded > 0:
		board.move_refunded.emit(wave.moves_refunded)
	# Count cotton candies popped by this Cherry Pick / Super Cherry Pick wave
	# so they credit toward the win condition (mirrors the cascade resolver).
	var _direct_cc: int = 0
	for cc_cell in pop_cells:
		var cc_tile = board.grid[cc_cell.x][cc_cell.y]
		if cc_tile != null and (cc_tile as Tile).is_cotton_candy:
			_direct_cc += 1
	await board._pop_matches(pop_cells, {})
	board._damage_jelly_for_consumable(pop_cells)
	if _direct_cc > 0:
		board.cotton_candy_destroyed.emit(_direct_cc)
	if not wave.skip_gravity:
		var gdir: String = "right" if wave.gravity_flipped else "down"
		await board._apply_gravity(gdir)
		await board._refill(gdir)
	await board._resolve_cascade()
	board.super_cherry_pick_used.emit()

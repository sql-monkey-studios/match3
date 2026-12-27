extends RefCounted
class_name BoardMatcher

# Pure match-detection helpers. No state, no RunData access, no signals.
# All functions take the board grid explicitly. A match is a line of 3 or more,
# or a 2×2 square (#161); only the super candy from a square needs a Square joker.
#
# Grid format: 2D array grid[x][y] -> Tile or null. Dimensions are inferred
# from the array so callers don't need to pass width/height.

const SHAPE_3: String = "3"
const SHAPE_4: String = "4"
const SHAPE_5: String = "5+"
const SHAPE_INTERSECTION: String = "intersection"
const SHAPE_SQUARE: String = "square"

# Sentinels for the flat type-grid the swap searches use (_flat_types):
#   -1 = takes part in no match (bomb, Blackout candy, cotton candy, stone, empty)
#   -2 = wildcard (counts as any color)
# Whether a tile may move is a separate question: _is_swappable.
const WILD_COLOR: int = -2
const NO_COLOR: int = -1


# Returns a deduplicated flat array of Vector2i cells currently in any match
# on the board. Used by swap validation (empty result = invalid swap) and by
# cascade resolution as the primary "what pops this wave?" source.
static func find_all_matches(grid: Array) -> Array:
	var matched: Dictionary = {}
	_collect_line_matches(grid, matched)
	_collect_square_matches(grid, matched)
	return matched.keys()


# Classify the current board's matches into shape groups. Each group is:
#   {shape, cells: Array[Vector2i], type: int, anchor: Vector2i}
# Line runs that share a cell are union-found into an INTERSECTION component.
static func classify_match_shapes(grid: Array) -> Array:
	var w: int = grid.size()
	var h: int = grid[0].size() if w > 0 else 0

	# Raw line runs (length >= 3) with orientation tag.
	var h_runs: Array = _scan_line_runs(grid, true)
	var v_runs: Array = _scan_line_runs(grid, false)

	# Union-find over all runs. Two runs merge if they share a cell.
	var all_runs: Array = h_runs + v_runs
	var parent: Array = []
	for i in range(all_runs.size()):
		parent.append(i)
	var cell_to_run: Dictionary = {}
	for i in range(all_runs.size()):
		for c in all_runs[i].cells:
			if cell_to_run.has(c):
				_dsu_union(parent, cell_to_run[c], i)
			else:
				cell_to_run[c] = i

	# Group runs by root.
	var components: Dictionary = {}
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

	# Build shape groups from components.
	var groups: Array = []
	for root in components.keys():
		var comp: Dictionary = components[root]
		var cells: Array = comp.cells.keys()
		var ttype: int = comp.type
		var shape: String
		var anchor: Vector2i
		if comp.has_h and comp.has_v:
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

	# Square groups. Overlapping 2×2 clusters are collapsed: once a cell is
	# claimed by a square group, further 2×2s sharing that cell are skipped.
	var claimed: Dictionary = {}
	for x in range(w - 1):
		for y in range(h - 1):
			var a = grid[x][y]
			if not _is_matchable(a):
				continue
			var b = grid[x + 1][y]
			var c = grid[x][y + 1]
			var d = grid[x + 1][y + 1]
			if not _is_matchable(b) or not _is_matchable(c) or not _is_matchable(d):
				continue
			var sq_color: int = _resolve_square_color(a, b, c, d)
			if sq_color < 0:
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
				"type": sq_color,
				"anchor": Vector2i(x + 1, y + 1),   # bottom-right of the cluster
			})
	return groups


# Walks rows (horizontal=true) or columns (horizontal=false) and emits every
# line run of length >= 3 as a dict {cells, type, orientation}.
#
# Wildcards (`Tile.is_wildcard`) extend a run without anchoring its color.
# Each scan PIVOTS from a non-wildcard matchable tile and walks outward —
# leftward over neighboring wildcards, rightward over same-color tiles and
# wildcards. A wildcard joins the first run that successfully emits (left-
# to-right): when a run of length >= 3 is emitted, its cells (including the
# wildcards it incorporated) are marked claimed and skipped by subsequent
# pivots in the same line scan.
#
# This handles the auto-spawned-super case (`X S + +`): the X-side run is too
# short to emit, so its wildcard incorporation is discarded; the + pivot then
# walks left over the unclaimed wildcard and emits a 3-run including the
# super. Pure-wildcard runs never match — there's no non-wildcard anchor to
# resolve a color from.
#
# Trade-off: a wildcard between two valid runs of different colors (e.g.
# [R R W B B]) is claimed by the LEFT run only. This makes scoring color
# attribution deterministic and avoids classify_match_shapes' union-find
# silently merging two same-orientation runs of different colors into one
# wonky-color component.
static func _scan_line_runs(grid: Array, horizontal: bool) -> Array:
	var w: int = grid.size()
	var h: int = grid[0].size() if w > 0 else 0
	var outer: int = h if horizontal else w
	var inner: int = w if horizontal else h
	var runs: Array = []
	for o in range(outer):
		var claimed: Dictionary = {}
		for i in range(inner):
			if claimed.has(i):
				continue
			var tile = grid[i][o] if horizontal else grid[o][i]
			if not _is_matchable(tile):
				continue
			if (tile as Tile).is_wildcard:
				continue  # wildcards don't pivot; non-wildcard pivots claim them
			var color: int = (tile as Tile).type
			# Walk left over UNCLAIMED adjacent wildcards.
			var start: int = i
			while start > 0 and not claimed.has(start - 1):
				var prev = grid[start - 1][o] if horizontal else grid[o][start - 1]
				if _is_matchable(prev) and (prev as Tile).is_wildcard:
					start -= 1
				else:
					break
			# Walk right over same-color non-wildcards and wildcards.
			var end_idx: int = i
			while end_idx + 1 < inner:
				var nxt = grid[end_idx + 1][o] if horizontal else grid[o][end_idx + 1]
				if not _is_matchable(nxt):
					break
				if (nxt as Tile).is_wildcard:
					end_idx += 1
				elif (nxt as Tile).type == color:
					end_idx += 1
				else:
					break
			if end_idx - start + 1 >= 3:
				var cells: Array = []
				for k in range(start, end_idx + 1):
					cells.append(Vector2i(k, o) if horizontal else Vector2i(o, k))
				runs.append({
					"cells": cells,
					"type": color,
					"orientation": "H" if horizontal else "V",
				})
				for k in range(start, end_idx + 1):
					claimed[k] = true
	return runs


# Square 2×2 helper: returns the resolved color (>= 0) if the four tiles form
# a valid match, or -1 if they don't. Wildcards adopt the color of the non-
# wildcards; a 2×2 with two different non-wildcard colors does NOT match. A
# 2×2 of four wildcards does NOT match (no anchor color).
static func _resolve_square_color(a, b, c, d) -> int:
	var color: int = -1
	for t in [a, b, c, d]:
		if (t as Tile).is_wildcard:
			continue
		var ct: int = (t as Tile).type
		if color < 0:
			color = ct
		elif ct != color:
			return -1
	return color


# Returns a Dictionary<Vector2i, true> of cells that would be involved in any
# match-producing single adjacent swap on the current board. Used by the
# Color Sense item as a hint overlay.
#
# "Involved" = the resulting match group's cells AND the two swap-source cells
# (so the highlighted region also points to the swap that unlocks the match).
#
# Simulates each adjacency by swapping Tile references in place, running
# find_all_matches, then reverting. Safe between cascades — find_all_matches
# is pure and the grid is only read by the matcher during the call.
static func find_potential_swap_match_cells(grid: Array) -> Dictionary:
	var out: Dictionary = {}
	var w: int = grid.size()
	var h: int = grid[0].size() if w > 0 else 0
	for x in range(w):
		for y in range(h):
			if not _is_swappable(grid[x][y]):
				continue
			if x + 1 < w and _is_swappable(grid[x + 1][y]):
				_collect_swap_matches(grid, x, y, x + 1, y, out)
			if y + 1 < h and _is_swappable(grid[x][y + 1]):
				_collect_swap_matches(grid, x, y, x, y + 1, out)
	return out


static func _collect_swap_matches(grid: Array, ax: int, ay: int, bx: int, by: int, out: Dictionary) -> void:
	var tmp = grid[ax][ay]
	grid[ax][ay] = grid[bx][by]
	grid[bx][by] = tmp
	var matches: Array = find_all_matches(grid)
	tmp = grid[ax][ay]
	grid[ax][ay] = grid[bx][by]
	grid[bx][by] = tmp
	if matches.is_empty():
		return
	out[Vector2i(ax, ay)] = true
	out[Vector2i(bx, by)] = true
	for c in matches:
		out[c] = true


# Idle hint (#92): the single best match-producing adjacent swap, or {} if none.
# "Best" = the swap whose resulting match covers the most cells (ties go to the
# first found, scanning x then y, horizontal before vertical, so it is stable).
# Returns {"a": Vector2i, "b": Vector2i, "size": int, "cells": Dictionary}
# where cells holds both swap cells plus every cell of the resulting matches.
# Same swap-in-place-then-revert simulation as find_potential_swap_match_cells.
static func find_best_swap(grid: Array) -> Dictionary:
	var best: Dictionary = {}
	for swap in _matching_swaps(grid):
		var one: Dictionary = _swap_result(grid, swap[0], swap[1])
		if best.is_empty() or one["size"] > best["size"]:
			best = one
	return best


# Single-match highlight (#147): when exactly one adjacent swap produces a match,
# returns find_best_swap's dict for it; {} when there are none or 2+ swaps.
static func find_only_swap(grid: Array) -> Dictionary:
	var swaps: Array = _matching_swaps(grid, 2)
	return _swap_result(grid, swaps[0][0], swaps[0][1]) if swaps.size() == 1 else {}


# The full match finder's view of one swap: do it, look, undo it.
static func _swap_result(grid: Array, a: Vector2i, b: Vector2i) -> Dictionary:
	var tmp = grid[a.x][a.y]
	grid[a.x][a.y] = grid[b.x][b.y]
	grid[b.x][b.y] = tmp
	var matches: Array = find_all_matches(grid)
	grid[b.x][b.y] = grid[a.x][a.y]
	grid[a.x][a.y] = tmp
	var cells: Dictionary = {a: true, b: true}
	for c in matches:
		cells[c] = true
	return {"a": a, "b": b, "size": matches.size(), "cells": cells}


# Returns true if any swap on the current board would create a match.
static func has_valid_move(grid: Array) -> bool:
	return not _matching_swaps(grid, 1).is_empty()


# The neighbour swaps that make a match, as [a, b] pairs, scanning x then y, right
# before down; stops at `limit` (0 = all). The deadlock check and both hints share it,
# so they always agree on what a move is (#461). It works on plain colors and looks
# only around the two swapped cells, so the board must hold no finished match yet.
static func _matching_swaps(grid: Array, limit: int = 0) -> Array:
	var types: Array = _flat_types(grid)
	var w: int = types.size()
	var h: int = types[0].size() if w > 0 else 0
	var swaps: Array = []
	for x in range(w):
		for y in range(h):
			if not _is_swappable(grid[x][y]):
				continue
			if x + 1 < w and _is_swappable(grid[x + 1][y]) and _swap_creates_match(types, x, y, x + 1, y):
				swaps.append([Vector2i(x, y), Vector2i(x + 1, y)])
				if swaps.size() == limit:
					return swaps
			if y + 1 < h and _is_swappable(grid[x][y + 1]) and _swap_creates_match(types, x, y, x, y + 1):
				swaps.append([Vector2i(x, y), Vector2i(x, y + 1)])
				if swaps.size() == limit:
					return swaps
	return swaps


static func _flat_types(grid: Array) -> Array:
	var types: Array = []
	for column in grid:
		var col: Array = []
		for tile in column:
			if not _is_matchable(tile):
				col.append(NO_COLOR)
			elif (tile as Tile).is_wildcard:
				col.append(WILD_COLOR)
			else:
				col.append((tile as Tile).type)
		types.append(col)
	return types


# Maps SHAPE_* -> joker category name (in Jokers.gd). SHAPE_3 is intentionally
# absent: on_match jokers fire on every match but don't spawn super candies.
static func shape_to_joker_category(shape: String) -> String:
	match shape:
		SHAPE_4:            return "shape_4"
		SHAPE_5:            return "shape_5"
		SHAPE_INTERSECTION: return "shape_intersection"
		SHAPE_SQUARE:       return "shape_square"
	return ""


# The other way round: the shape whose super candies a joker of `category` powers, or "".
static func joker_category_to_shape(category: String) -> String:
	for shape in [SHAPE_4, SHAPE_5, SHAPE_INTERSECTION, SHAPE_SQUARE]:
		if shape_to_joker_category(shape) == category:
			return shape
	return ""


# --- Internal helpers -------------------------------------------------------

# Free to move: there is a tile and Board lets the player swap it. Not the same as
# matchable: a bomb or Blackout candy moves but never matches (#461), a frozen candy
# matches but never moves (#156).
static func _is_swappable(tile) -> bool:
	return tile != null and not Board._is_unswappable(tile)


# True when a tile exists and is eligible for match detection.
# Cotton candy tiles and the active blackout color are never part of match groups.
# Wildcards are always matchable — their underlying `type` field is unused for
# matching, so they bypass the blackout-color check.
static func _is_matchable(tile) -> bool:
	if tile == null:
		return false
	var t: Tile = tile as Tile
	if t.is_cotton_candy:
		return false
	if t.is_bomb:
		return false
	if t.is_stone:
		return false   # a stone is a solid blocker; a wildcard never makes it matchable (#116)
	if t.is_wildcard:
		return true
	if RunData.blackout_color >= 0 and t.type == RunData.blackout_color:
		return false
	return true


static func _collect_line_matches(grid: Array, matched: Dictionary) -> void:
	# Reuse the same run scanner classify_match_shapes uses, just flatten the
	# results into the matched-cells dict. Avoids drift between the two paths
	# (find_all_matches vs. classify_match_shapes) when the wildcard rules grow.
	for run in _scan_line_runs(grid, true):
		for c in run.cells:
			matched[c] = true
	for run in _scan_line_runs(grid, false):
		for c in run.cells:
			matched[c] = true


static func _collect_square_matches(grid: Array, matched: Dictionary) -> void:
	var w: int = grid.size()
	var h: int = grid[0].size() if w > 0 else 0
	for x in range(w - 1):
		for y in range(h - 1):
			var a = grid[x][y]
			if not _is_matchable(a):
				continue
			var b = grid[x + 1][y]
			var c = grid[x][y + 1]
			var d = grid[x + 1][y + 1]
			if not _is_matchable(b) or not _is_matchable(c) or not _is_matchable(d):
				continue
			if _resolve_square_color(a, b, c, d) < 0:
				continue
			matched[Vector2i(x,     y)]     = true
			matched[Vector2i(x + 1, y)]     = true
			matched[Vector2i(x,     y + 1)] = true
			matched[Vector2i(x + 1, y + 1)] = true


static func _dsu_find(parent: Array, i: int) -> int:
	while parent[i] != i:
		parent[i] = parent[parent[i]]  # path compression
		i = parent[i]
	return i


static func _dsu_union(parent: Array, a: int, b: int) -> void:
	var ra: int = _dsu_find(parent, a)
	var rb: int = _dsu_find(parent, b)
	if ra != rb:
		parent[ra] = rb


static func _first_shared_cell(a_cells: Dictionary, b_cells: Dictionary) -> Vector2i:
	for k in a_cells.keys():
		if b_cells.has(k):
			return k
	# Shouldn't happen when called on a confirmed intersection component.
	return Vector2i(-1, -1)


static func _middle_cell(cells: Array, horizontal: bool) -> Vector2i:
	var sorted: Array = cells.duplicate()
	if horizontal:
		sorted.sort_custom(func(p, q): return p.x < q.x)
	else:
		sorted.sort_custom(func(p, q): return p.y < q.y)
	return sorted[sorted.size() / 2]


static func _swap_creates_match(types: Array, ax: int, ay: int, bx: int, by: int) -> bool:
	var a: int = types[ax][ay]
	var b: int = types[bx][by]
	if a == b:
		return false
	types[ax][ay] = b
	types[bx][by] = a
	var result: bool = _type_in_match(types, ax, ay) or _type_in_match(types, bx, by) \
			or _type_in_square(types, ax, ay) or _type_in_square(types, bx, by)
	types[ax][ay] = a
	types[bx][by] = b
	return result


# True when (x, y) is part of a line of three: some three cells in a row through it
# hold one color, wildcards filling in. Each three is judged on its own, so a wildcard
# between two colors counts for both sides (#461).
static func _type_in_match(types: Array, x: int, y: int) -> bool:
	if types[x][y] == NO_COLOR:
		return false
	var w: int = types.size()
	var col: Array = types[x]
	for i in range(maxi(x - 2, 0), mini(x, w - 3) + 1):
		if _one_color(types[i][y], types[i + 1][y], types[i + 2][y]):
			return true
	for j in range(maxi(y - 2, 0), mini(y, col.size() - 3) + 1):
		if _one_color(col[j], col[j + 1], col[j + 2]):
			return true
	return false


static func _type_in_square(types: Array, x: int, y: int) -> bool:
	if types[x][y] == NO_COLOR:
		return false
	for i in range(maxi(x - 1, 0), mini(x, types.size() - 2) + 1):
		var left: Array = types[i]
		var right: Array = types[i + 1]
		for j in range(maxi(y - 1, 0), mini(y, left.size() - 2) + 1):
			if _one_color(left[j], left[j + 1], right[j], right[j + 1]):
				return true
	return false


# Three or four cells that match: one color, wildcards filling in, at least one real color.
static func _one_color(a: int, b: int, c: int, d: int = WILD_COLOR) -> bool:
	var color: int = maxi(maxi(a, b), maxi(c, d))
	return color >= 0 and (a == color or a == WILD_COLOR) and (b == color or b == WILD_COLOR) \
			and (c == color or c == WILD_COLOR) and (d == color or d == WILD_COLOR)

extends RefCounted
class_name BoardMatcher

# Pure match-detection helpers. No state, no RunData access, no signals.
# All functions take the board grid explicitly and the include_squares flag
# (true when the player owns a Square joker — 2×2 clusters only count as
# matches in that case per the game design).
#
# Grid format: 2D array grid[x][y] -> Tile or null. Dimensions are inferred
# from the array so callers don't need to pass width/height.

const SHAPE_3: String = "3"
const SHAPE_4: String = "4"
const SHAPE_5: String = "5+"
const SHAPE_INTERSECTION: String = "intersection"
const SHAPE_SQUARE: String = "square"


# Returns a deduplicated flat array of Vector2i cells currently in any match
# on the board. Used by swap validation (empty result = invalid swap) and by
# cascade resolution as the primary "what pops this wave?" source.
static func find_all_matches(grid: Array, include_squares: bool) -> Array:
	var matched: Dictionary = {}
	_collect_line_matches(grid, matched)
	if include_squares:
		_collect_square_matches(grid, matched)
	return matched.keys()


# Classify the current board's matches into shape groups. Each group is:
#   {shape, cells: Array[Vector2i], type: int, anchor: Vector2i}
# Line runs that share a cell are union-found into an INTERSECTION component.
# Square groups are emitted only if include_squares is true.
static func classify_match_shapes(grid: Array, include_squares: bool) -> Array:
	var w: int = grid.size()
	var h: int = grid[0].size() if w > 0 else 0

	# Raw line runs (length >= 3) with orientation tag.
	var h_runs: Array = []
	for y in range(h):
		var run_start: int = 0
		for x in range(1, w + 1):
			var end_run: bool = x == w \
					or not _is_matchable(grid[x][y]) \
					or not _is_matchable(grid[run_start][y]) \
					or grid[x][y].type != grid[run_start][y].type
			if end_run:
				if x - run_start >= 3 and _is_matchable(grid[run_start][y]):
					var cells: Array = []
					for k in range(run_start, x):
						cells.append(Vector2i(k, y))
					h_runs.append({"cells": cells, "type": grid[run_start][y].type, "orientation": "H"})
				run_start = x
	var v_runs: Array = []
	for x in range(w):
		var run_start: int = 0
		for y in range(1, h + 1):
			var end_run: bool = y == h \
					or not _is_matchable(grid[x][y]) \
					or not _is_matchable(grid[x][run_start]) \
					or grid[x][y].type != grid[x][run_start].type
			if end_run:
				if y - run_start >= 3 and _is_matchable(grid[x][run_start]):
					var cells: Array = []
					for k in range(run_start, y):
						cells.append(Vector2i(x, k))
					v_runs.append({"cells": cells, "type": grid[x][run_start].type, "orientation": "V"})
				run_start = y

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

	# Square groups — only when the player owns a Square joker. Overlapping
	# 2×2 clusters are collapsed: once a cell is claimed by a square group,
	# further 2×2s sharing that cell are skipped.
	if include_squares:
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


# Returns true if any swap on the current board would create a match.
# Simulates every horizontal+vertical adjacency swap on a flat type grid.
static func has_valid_move(grid: Array, include_squares: bool) -> bool:
	var w: int = grid.size()
	var h: int = grid[0].size() if w > 0 else 0
	var types: Array = []
	for x in range(w):
		var col: Array = []
		for y in range(h):
			col.append(grid[x][y].type if _is_matchable(grid[x][y]) else -1)
		types.append(col)
	for x in range(w):
		for y in range(h):
			if types[x][y] < 0:
				continue  # obstacle or empty — not swappable
			if x + 1 < w and types[x + 1][y] >= 0:
				if _swap_creates_match(types, x, y, x + 1, y, include_squares):
					return true
			if y + 1 < h and types[x][y + 1] >= 0:
				if _swap_creates_match(types, x, y, x, y + 1, include_squares):
					return true
	return false


# Maps SHAPE_* -> joker category name (in Jokers.gd). SHAPE_3 is intentionally
# absent: on_match jokers fire on every match but don't spawn super candies.
static func shape_to_joker_category(shape: String) -> String:
	match shape:
		SHAPE_4:            return "shape_4"
		SHAPE_5:            return "shape_5"
		SHAPE_INTERSECTION: return "shape_intersection"
		SHAPE_SQUARE:       return "shape_square"
	return ""


# --- Internal helpers -------------------------------------------------------

# True when a tile exists and is eligible for match detection.
# Cotton candy tiles and the active blackout color are never part of match groups.
static func _is_matchable(tile) -> bool:
	if tile == null:
		return false
	var t: Tile = tile as Tile
	if t.is_cotton_candy:
		return false
	if t.is_bomb:
		return false
	if RunData.blackout_color >= 0 and t.type == RunData.blackout_color:
		return false
	return true


static func _collect_line_matches(grid: Array, matched: Dictionary) -> void:
	var w: int = grid.size()
	var h: int = grid[0].size() if w > 0 else 0
	for y in range(h):
		var run_start: int = 0
		for x in range(1, w + 1):
			var end_run: bool = x == w \
					or not _is_matchable(grid[x][y]) \
					or not _is_matchable(grid[run_start][y]) \
					or grid[x][y].type != grid[run_start][y].type
			if end_run:
				if x - run_start >= 3 and _is_matchable(grid[run_start][y]):
					for k in range(run_start, x):
						matched[Vector2i(k, y)] = true
				run_start = x
	for x in range(w):
		var run_start: int = 0
		for y in range(1, h + 1):
			var end_run: bool = y == h \
					or not _is_matchable(grid[x][y]) \
					or not _is_matchable(grid[x][run_start]) \
					or grid[x][y].type != grid[x][run_start].type
			if end_run:
				if y - run_start >= 3 and _is_matchable(grid[x][run_start]):
					for k in range(run_start, y):
						matched[Vector2i(x, k)] = true
				run_start = y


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
			if a.type == b.type and a.type == c.type and a.type == d.type:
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


static func _swap_creates_match(types: Array, ax: int, ay: int, bx: int, by: int, check_squares: bool) -> bool:
	var tmp: int = types[ax][ay]
	types[ax][ay] = types[bx][by]
	types[bx][by] = tmp
	var result: bool = _type_in_match(types, ax, ay) or _type_in_match(types, bx, by)
	if not result and check_squares:
		result = _type_in_square(types, ax, ay) or _type_in_square(types, bx, by)
	types[bx][by] = types[ax][ay]
	types[ax][ay] = tmp
	return result


static func _type_in_match(types: Array, x: int, y: int) -> bool:
	var w: int = types.size()
	var h: int = types[0].size() if w > 0 else 0
	var t: int = types[x][y]
	if t < 0:
		return false
	var run: int = 1
	var i: int = x - 1
	while i >= 0 and types[i][y] == t:
		run += 1
		i -= 1
	i = x + 1
	while i < w and types[i][y] == t:
		run += 1
		i += 1
	if run >= 3:
		return true
	run = 1
	var j: int = y - 1
	while j >= 0 and types[x][j] == t:
		run += 1
		j -= 1
	j = y + 1
	while j < h and types[x][j] == t:
		run += 1
		j += 1
	return run >= 3


static func _type_in_square(types: Array, x: int, y: int) -> bool:
	var w: int = types.size()
	var h: int = types[0].size() if w > 0 else 0
	var t: int = types[x][y]
	if t < 0:
		return false
	for dx in [-1, 0]:
		for dy in [-1, 0]:
			var ax: int = x + dx
			var ay: int = y + dy
			if ax < 0 or ay < 0 or ax + 1 >= w or ay + 1 >= h:
				continue
			if types[ax][ay]     == t \
					and types[ax + 1][ay]     == t \
					and types[ax][ay + 1]     == t \
					and types[ax + 1][ay + 1] == t:
				return true
	return false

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

# Sentinels for the flat type-grid used by has_valid_move / _swap_creates_match:
#   -1 = unmatchable (cotton candy, bomb, stone, blackout color, empty)
#   -2 = wildcard (counts as any color)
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
	var w: int = grid.size()
	var h: int = grid[0].size() if w > 0 else 0
	for x in range(w):
		for y in range(h):
			if not _is_swappable(grid[x][y]):
				continue
			if x + 1 < w and _is_swappable(grid[x + 1][y]):
				best = _better_swap(best, grid, Vector2i(x, y), Vector2i(x + 1, y))
			if y + 1 < h and _is_swappable(grid[x][y + 1]):
				best = _better_swap(best, grid, Vector2i(x, y), Vector2i(x, y + 1))
	return best


# Single-match highlight (#147): when exactly one adjacent swap produces a match,
# returns find_best_swap's dict for it; {} when there are none or 2+ swaps.
static func find_only_swap(grid: Array) -> Dictionary:
	var found: Dictionary = {}
	var count: int = 0
	var w: int = grid.size()
	var h: int = grid[0].size() if w > 0 else 0
	for x in range(w):
		for y in range(h):
			if not _is_swappable(grid[x][y]):
				continue
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var b: Vector2i = Vector2i(x, y) + d
				if b.x >= w or b.y >= h or not _is_swappable(grid[b.x][b.y]):
					continue
				var one: Dictionary = _better_swap({}, grid, Vector2i(x, y), b)
				if one.is_empty():
					continue
				count += 1
				if count > 1:
					return {}
				found = one
	return found


static func _better_swap(best: Dictionary, grid: Array, a: Vector2i, b: Vector2i) -> Dictionary:
	var tmp = grid[a.x][a.y]
	grid[a.x][a.y] = grid[b.x][b.y]
	grid[b.x][b.y] = tmp
	var matches: Array = find_all_matches(grid)
	tmp = grid[a.x][a.y]
	grid[a.x][a.y] = grid[b.x][b.y]
	grid[b.x][b.y] = tmp
	if matches.is_empty() or (not best.is_empty() and matches.size() <= int(best["size"])):
		return best
	var cells: Dictionary = {a: true, b: true}
	for c in matches:
		cells[c] = true
	return {"a": a, "b": b, "size": matches.size(), "cells": cells}


# Returns true if any swap on the current board would create a match.
# Simulates every horizontal+vertical adjacency swap on a flat type grid.
# Cell values: -1 = unmatchable, WILD_COLOR (-2) = wildcard, >= 0 = color.
static func has_valid_move(grid: Array) -> bool:
	var w: int = grid.size()
	var h: int = grid[0].size() if w > 0 else 0
	var types: Array = []
	for x in range(w):
		var col: Array = []
		for y in range(h):
			var tile = grid[x][y]
			if not _is_matchable(tile):
				col.append(NO_COLOR)
			elif (tile as Tile).is_wildcard:
				col.append(WILD_COLOR)
			else:
				col.append((tile as Tile).type)
		types.append(col)
	for x in range(w):
		for y in range(h):
			# Obstacle or empty, or a frozen candy (#156: it matches but never moves).
			if types[x][y] == NO_COLOR or not _is_swappable(grid[x][y]):
				continue
			if x + 1 < w and types[x + 1][y] != NO_COLOR and _is_swappable(grid[x + 1][y]):
				if _swap_creates_match(types, x, y, x + 1, y):
					return true
			if y + 1 < h and types[x][y + 1] != NO_COLOR and _is_swappable(grid[x][y + 1]):
				if _swap_creates_match(types, x, y, x, y + 1):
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


# The other way round: the shape whose super candies a joker of `category` powers, or "".
static func joker_category_to_shape(category: String) -> String:
	for shape in [SHAPE_4, SHAPE_5, SHAPE_INTERSECTION, SHAPE_SQUARE]:
		if shape_to_joker_category(shape) == category:
			return shape
	return ""


# --- Internal helpers -------------------------------------------------------

# Matchable and free to move. A frozen candy (#156) is matchable only.
static func _is_swappable(tile) -> bool:
	return _is_matchable(tile) and not (tile as Tile).is_frozen()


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
	var tmp: int = types[ax][ay]
	types[ax][ay] = types[bx][by]
	types[bx][by] = tmp
	var result: bool = _type_in_match(types, ax, ay) or _type_in_match(types, bx, by)
	if not result:
		result = _type_in_square(types, ax, ay) or _type_in_square(types, bx, by)
	types[bx][by] = types[ax][ay]
	types[ax][ay] = tmp
	return result


# Two flat-grid cells "agree" if neither is unmatchable and either both share
# a color OR at least one is a wildcard. Used by the swap-simulator scans.
static func _cells_agree(a: int, b: int) -> bool:
	if a == NO_COLOR or b == NO_COLOR:
		return false
	return a == b or a == WILD_COLOR or b == WILD_COLOR


# Walks outward from (x,y) along (dx,dy) and counts how many consecutive cells
# share a color (wildcards match either side). Returns the length of the run
# including the starting cell, along with the resolved non-wildcard color, or
# -1 if every cell in the run was a wildcard (no anchor).
static func _run_along(types: Array, x: int, y: int, dx: int, dy: int) -> Array:
	var w: int = types.size()
	var h: int = types[0].size() if w > 0 else 0
	var anchor_color: int = types[x][y]
	if anchor_color == NO_COLOR:
		return [0, -1]
	var run_color: int = -1 if anchor_color == WILD_COLOR else anchor_color
	var length: int = 1
	# Sweep both directions.
	for sign in [-1, 1]:
		var i: int = x + sign * dx
		var j: int = y + sign * dy
		while i >= 0 and j >= 0 and i < w and j < h:
			var c: int = types[i][j]
			if c == NO_COLOR:
				break
			if c == WILD_COLOR:
				length += 1
			elif run_color < 0:
				run_color = c
				length += 1
			elif c == run_color:
				length += 1
			else:
				break
			i += sign * dx
			j += sign * dy
	return [length, run_color]


static func _type_in_match(types: Array, x: int, y: int) -> bool:
	if types[x][y] == NO_COLOR:
		return false
	# Horizontal sweep.
	var h_run: Array = _run_along(types, x, y, 1, 0)
	if h_run[0] >= 3 and h_run[1] >= 0:
		return true
	# Vertical sweep.
	var v_run: Array = _run_along(types, x, y, 0, 1)
	return v_run[0] >= 3 and v_run[1] >= 0


static func _type_in_square(types: Array, x: int, y: int) -> bool:
	var w: int = types.size()
	var h: int = types[0].size() if w > 0 else 0
	if types[x][y] == NO_COLOR:
		return false
	for dx in [-1, 0]:
		for dy in [-1, 0]:
			var ax: int = x + dx
			var ay: int = y + dy
			if ax < 0 or ay < 0 or ax + 1 >= w or ay + 1 >= h:
				continue
			var cells: Array = [
				types[ax][ay], types[ax + 1][ay],
				types[ax][ay + 1], types[ax + 1][ay + 1],
			]
			# All four must be matchable, and the non-wildcards must agree on a
			# single color (at least one non-wildcard required — pure-wildcard
			# squares have no anchor, same as line runs).
			var bad: bool = false
			var sq_color: int = -1
			for c in cells:
				if c == NO_COLOR:
					bad = true
					break
				if c == WILD_COLOR:
					continue
				if sq_color < 0:
					sq_color = c
				elif c != sq_color:
					bad = true
					break
			if not bad and sq_color >= 0:
				return true
	return false

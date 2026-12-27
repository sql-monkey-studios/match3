extends RefCounted
class_name Scenarios

# Named test situations, shared by two tools:
#   - the playtest boot:  godot --path . -- --playtest scenario=<name>
#     opens the round with this exact board and highlights the swap to make;
#   - the headless runner: godot --headless --path . -s tools/scenario_runner.gd -- --all
#     makes that swap in the real Main scene, waits for the cascade, and checks
#     the result.
#
# A scenario is a Dictionary:
#   name         unique id (snake_case)
#   about        one line: what it shows
#   try          one line for a human: what to do and what to see
#   jokers       joker ids, left to right
#   joker_colors optional printed color 0-5 per joker (#135); left out, each is rolled
#   items        item ids applied as purchases (optional)
#   polish       joker id to polish for the round (optional)
#   gold, round  optional (defaults 500 and 1)
#   cells        {Vector2i(x, y): color 0-5, or "*" for a super candy}; every
#                other cell comes from BASE, a pattern with no matches
#   super_shape  matcher shape for "*" cells (default BoardMatcher.SHAPE_4);
#                their effects are the owned jokers for that shape, Mirror
#                copies included, exactly as a real spawn would pick them
#   upgrades     optional {upgrade id: copies} for shop upgrades (Upgrades.gd)
#   color_copies optional {candy color: copies} of the Color Starter (#485)
#   challenge    optional {"type": WIN_*, "tier": 1..3}: the round's optional challenge (#317),
#                handed to Main as RoundIntro would; read its payout in gold_gain
#   challenge_progress  optional int: raise the challenge's progress to this, so it starts done
#   board_state  optional extra Board.deserialize() keys (e.g. {"spark_count": 3})
#   round_start  optional bool: run Board.charge_round_start() (#189), bedrock_round_start()
#                (#482), spawn_seed_tiles() (#483), place_starting_supers() (#157), super_starter_round_start() (#485)
#                and glassworks_round_start() (#484) on the laid-out board
#   garden       optional RunData.garden rows, the seeds Perennials puts back (#483)
#   charged      optional [Vector2i]: cells holding a charged candy ("ch": true, #185);
#                "*" super cells may be charged too
#   glass        optional [Vector2i]: cells holding a glass candy ("gl": true, #122)
#   stones       optional {Vector2i: hit points 1-3}: cells holding a stone (#116)
#   bombs        optional {Vector2i: swaps left}: cells holding a Minefield bomb (#390)
#   frozen       optional {Vector2i: swaps left}: cells frozen by Tile Freeze (#156)
#   viruses      optional [Vector2i]: cells holding a Virus ("vi": true, #153)
#   swap         [Vector2i, Vector2i]: the move under test
#   end_round    optional bool: press End round after the swap (an open challenge
#                holds the round past its target, #387)
#   target       optional round score target (e.g. so one swap wins the round);
#                with it, the runner and autoplay play to round end and read that
#                round's stats from history. Only a Score round (WIN_SCORE) ends
#                on it; without a target the round must not end mid-scenario
#   expect       checks on RunData.round_stats.cur after the swap settles:
#                {"<stat>_min": n, "<stat>_max": n} for any stats_new() key,
#                plus gold_gain: the total change in RunData.gold over the
#                scenario (swap effects, Cash Cascade and, with `target`, the
#                whole round-end payout including interest). swaps_spent: the
#                net swaps the move cost, refunds netted (`swaps` counts commits)
#   expect_stones  optional {Vector2i: hit points}: after the swap settles, the
#                board must hold a stone with exactly those hit points at the
#                cell (0 = no stone there). Stones fall with gravity, so name
#                the cell the stone lands on
#   expect_stone_count  optional: how many stones the settled board holds
#   expect_super_count  optional: how many super candies the settled board holds
#   expect_wildcard_count  optional: how many wildcards that are not supers it holds
#   expect_glass  optional [Vector2i]: the settled board's glass candies, exactly
#   expect_bombs  optional {Vector2i: swaps left}: the settled board's bombs, exactly (#390)
#   expect_seeds  optional [Vector2i]: the settled board's seeds, exactly
#   expect_seed_timers  optional {Vector2i: waterings left} for some of them (#483)
#   expect_frozen optional {Vector2i: swaps left}: the settled board's frozen candies, exactly (#156)
#   boss         optional boss id put in RunData.current_boss_id after Main is up (e.g. Gravity Shift)
#   wedge_armed  optional bool: Gravity Wedge armed for the swap
#   blackout_color optional 0-5: the round's Blackout color, set after Main is up
#   expect_viruses_min  optional int: the settled board holds at least this many Viruses (#153)
#   expect_cells optional {Vector2i: color}: the settled board's candy color at those cells
#   expect_win_progress  optional {WIN_* type: min}: win_state progress of that condition at least that
#   wax          optional joker id put on Joker Wax after Main is up
#   sticky_armed optional bool: Sticky Candy armed for the swap
#   expect_run   optional {RunData field: value}: the field holds exactly that afterwards
#   expect_no_holes  optional bool: after the swap settles, no cell of the board may be empty (#321)
#
# To add one: append a dict to all(), keep the board free of matches before
# the swap (the runner checks), and run the runner on it.

const DEFAULT_GOLD: int = 500


# Base color for a cell with no override: (x + 2y) % 6. Horizontal neighbours
# differ by 1 and vertical ones by 2, so the base board has no 3-runs, and no
# super placed on it lines up with two same-colour neighbours by accident.
static func base_color(x: int, y: int) -> int:
	return (x + 2 * y) % 6


static func all() -> Array:
	# Spark Touch (#149): a lone super at (3,4). Swapping it up with (3,3) makes no match.
	var touch_board: Dictionary = {Vector2i(3, 4): "*"}
	var touch_swap: Array = [Vector2i(3, 4), Vector2i(3, 3)]
	# Row 4 is the test row. A super sits at (3,4) with colour 0 at (4,4); the
	# swap brings another 0 up from (5,5) into (5,4), so "* 0 0" matches and
	# the super activates.
	var row_clearer_board: Dictionary = {
		Vector2i(3, 4): "*",
		Vector2i(5, 5): 0,
	}
	var swap_row4: Array = [Vector2i(5, 4), Vector2i(5, 5)]
	# Same swap with no super: a plain "0 0 0" match on row 4, x 3..5.
	var plain_match_board: Dictionary = {
		Vector2i(3, 4): 0,
		Vector2i(5, 5): 0,
	}
	# Paint (#136): the plain match plus a second, untouched valid move in the top left
	# (a 1 at (2,1) next to the pair at (0,0),(1,0)), so the board is never a deadlock
	# when the cascade ends and the deadlock shuffle cannot scramble the repaint cells.
	var paint_board: Dictionary = plain_match_board.duplicate()
	paint_board[Vector2i(0, 0)] = 1
	paint_board[Vector2i(2, 1)] = 1
	var paint_instant_board: Dictionary = paint_board.duplicate()
	paint_instant_board[Vector2i(2, 7)] = 5
	paint_instant_board[Vector2i(3, 7)] = 5
	# Paint (#136): the repaint at (0,7) completes a 3-match in the bottom-left corner.
	var paint_corner_board: Dictionary = paint_board.duplicate()
	paint_corner_board[Vector2i(1, 7)] = 5
	paint_corner_board[Vector2i(2, 7)] = 5
	paint_corner_board[Vector2i(3, 7)] = 0   # its base color is 5, which would pre-match
	# Geode (#120): a 1-hit stone under the row-4 match, so a glass candy dropped in
	# its cell stays there; (3,5) and (4,6) keep any dropped color from matching.
	var geode_board: Dictionary = plain_match_board.duplicate()
	geode_board[Vector2i(3, 5)] = 2
	geode_board[Vector2i(4, 6)] = 3
	# Stone slams (#482): a vertical 3-match at the bottom of column 3, for a stone at (3,4).
	var dig_board: Dictionary = {Vector2i(3, 5): 0, Vector2i(3, 7): 0, Vector2i(4, 6): 0}
	var dig_swap: Array = [Vector2i(3, 6), Vector2i(4, 6)]
	# Chain lightning (#185): the plain 3-match on row 4, with every candy charged
	# (a charged super at (0,0): no jokers, so it carries no effects).
	var lightning_cap_board: Dictionary = plain_match_board.duplicate()
	lightning_cap_board[Vector2i(0, 0)] = "*"
	var lightning_cap_charged: Array = []
	for cx in range(8):
		for cy in range(8):
			lightning_cap_charged.append(Vector2i(cx, cy))
	# Seeds (#391): a match on the top row, so nothing near the seeds in rows 3, 5
	# and 7 ever clears and every growth icon stays as laid out. One row per rarity,
	# stages 0 to 3 left to right, over all six candy colors.
	# The 1s are a spare move, so no deadlock shuffle follows the swap.
	var growth_board: Dictionary = {Vector2i(3, 0): 0, Vector2i(4, 0): 0, Vector2i(5, 1): 0, Vector2i(6, 0): 4,
			Vector2i(0, 0): 1, Vector2i(1, 0): 1, Vector2i(2, 1): 1}
	var growth_seeds: Array = []
	var growth_cells: Array = []
	for row in [[3, "common", [6, 4, 3, 1]], [5, "uncommon", [10, 7, 4, 2]], [7, "rare", [15, 10, 6, 2]]]:
		for i in range(4):
			var gx: int = [0, 2, 5, 7][i]
			growth_seeds.append([gx, row[0], row[1], row[2][i]])
			growth_cells.append(Vector2i(gx, row[0]))
	# Glass (#122): every candy glass, so one swap chains to the cap.
	var all_cells: Array = lightning_cap_charged
	# A 2x2 and nothing else (#161): three 5s around (3,4) and a fourth at (4,6), swapped up into (4,5).
	var square_board: Dictionary = {Vector2i(3, 4): 5, Vector2i(4, 4): 5, Vector2i(3, 5): 5, Vector2i(4, 6): 5}
	# Four 0s in row 4, x 2..5, once the 0 at (3,5) swaps up; the seed above them
	# explodes over (3..5, 2..4), so over both middle cells of the match (#476).
	var seed_blast_board: Dictionary = {Vector2i(2, 4): 0, Vector2i(5, 4): 0, Vector2i(3, 5): 0}
	return [
		{
			"name": "square_no_joker",
			"about": "A 2x2 pops with no joker and leaves no super candy (#161).",
			"try": "Swap the highlighted candies: the four of one shape in a 2x2 pop. No super candy appears.",
			"jokers": [],
			"cells": square_board,
			"swap": [Vector2i(4, 5), Vector2i(4, 6)],
			"expect": {"long_min": 1, "big_pop_min": 4, "supers_max": 0},
			"expect_super_count": 0,
		},
		{
			"name": "tile_freeze_falls_around",
			"about": "Tile Freeze (#156): the frozen candy stays put while its column falls past it.",
			"try": "Swap the two highlighted candies: the frozen candy stays, the one above it drops past, and 3 becomes 2. Tile Freeze (1) is in the item buttons.",
			"jokers": [],
			"items": ["tile_freeze"],
			"cells": plain_match_board,
			"frozen": {Vector2i(4, 3): 3},
			"swap": swap_row4,
			"expect": {"big_pop_min": 3, "swaps_spent_min": 1, "swaps_spent_max": 1},
			"expect_frozen": {Vector2i(4, 3): 2},
			"expect_cells": {Vector2i(4, 3): 4},
			"expect_no_holes": true,
		},
		{
			"name": "virus_appears",
			"about": "Virus (chance forced to 100%): the match leaves a spiky candy on the board (#153).",
			"try": "Swap the highlighted candies: after the 3-match a candy grows spikes. Pop it and the candies next to it take its color.",
			"jokers": [],
			"cells": paint_board,   # its spare move: a deadlock shuffle would cure the Virus
			"swap": swap_row4,
			"board_state": {"virus_chance": 1.0},
			"expect": {"viruses_min": 1, "big_pop_min": 3},
			"expect_viruses_min": 1,
		},
		{
			# Row 7 is colors 2, 3, 4, 5, ... : the swap brings a 0 down to (2,7), next to the
			# 0 at (3,7) and the Virus at (4,7). It turns (5,7) and, above it, (4,6), which falls.
			"name": "virus_spread",
			"about": "Virus: popping it gives its color to the candies next to it (#153).",
			"try": "Swap the highlighted candies: the spiky candy pops with the 3-match, and the candies above and to its right take its color.",
			"jokers": [],
			# The 1s top left are a spare move, so no deadlock shuffle follows the swap.
			"cells": {Vector2i(2, 6): 0, Vector2i(3, 7): 0, Vector2i(4, 7): 0,
					Vector2i(0, 0): 1, Vector2i(1, 0): 1, Vector2i(2, 1): 1},
			"viruses": [Vector2i(4, 7)],
			"swap": [Vector2i(2, 6), Vector2i(2, 7)],
			"expect": {"virus_recolors_min": 2, "big_pop_min": 3},
			"expect_cells": {Vector2i(4, 7): 0, Vector2i(5, 7): 0},
		},
		{
			"name": "row_clearer_baseline",
			"about": "Row Clearer alone: activating its super clears one row.",
			"try": "Swap the two highlighted candies; the super clears its row (8 tiles).",
			"jokers": ["row_clearer"],
			"cells": row_clearer_board,
			"swap": swap_row4,
			"expect": {"supers_min": 1, "big_pop_min": 8, "big_pop_max": 15},
		},
		{
			"name": "mirror_row_clearer",
			"about": "Mirror copying Row Clearer adds Polish's extra row (#140).",
			"try": "Swap the two highlighted candies; the super clears its row AND the next one (16 tiles). Hover Mirror: 'Copying: Row Clearer'.",
			"jokers": ["mirror", "row_clearer"],
			"cells": row_clearer_board,
			"swap": swap_row4,
			"expect": {"supers_min": 1, "big_pop_min": 16},
		},
		{
			"name": "polish_row_clearer",
			"about": "Joker Polish on Row Clearer clears an extra row (#82).",
			"try": "Swap the two highlighted candies; the polished super clears two rows (16 tiles).",
			"jokers": ["row_clearer"],
			"polish": "row_clearer",
			"cells": row_clearer_board,
			"swap": swap_row4,
			"expect": {"supers_min": 1, "big_pop_min": 16},
		},
		{
			"name": "mirror_incompatible",
			"about": "Mirror next to a joker Polish can't double copies nothing (#140).",
			"try": "Hover Mirror: 'Incompatible: Reckless can't be copied'. Drag Row Clearer to Mirror's right and it switches to 'Copying: Row Clearer'. The swap clears only one row.",
			"jokers": ["mirror", "reckless", "row_clearer"],
			"cells": row_clearer_board,
			"swap": swap_row4,
			"expect": {"supers_min": 1, "big_pop_min": 8, "big_pop_max": 15},
		},
		{
			"name": "relay_super_to_super",
			"about": "Relay: Row Clearer fires, so the Area Bomb on Relay's right fires too (#141).",
			"try": "Hover Relay: 'Relaying: Row Clearer -> Area Bomb'. Swap the highlighted candies: the super clears its row, then a 3x3 blast around it (about 14 tiles).",
			"jokers": ["row_clearer", "relay", "area_bomb"],
			"cells": row_clearer_board,
			"swap": swap_row4,
			"expect": {"supers_min": 1, "big_pop_min": 13},
		},
		{
			"name": "relay_on_match_to_super",
			"about": "Relay: Penny fires on a plain match, so the Area Bomb on Relay's right fires there (#141).",
			"try": "Swap the highlighted candies to make a plain 3-match: Penny pays, and Relay sets off an Area Bomb blast on the match (about 9 tiles).",
			"jokers": ["penny", "relay", "area_bomb"],
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"big_pop_min": 9},
		},
		{
			"name": "edge_case_row",
			"about": "Edge Case: a 3-match along the top edge adds +10 base points per candy (#130).",
			"try": "Swap the highlighted candies: the 3-match lies on the top edge, so Edge Case adds 30 base points.",
			"jokers": ["edge_case"],
			"cells": {Vector2i(3, 0): 1, Vector2i(4, 0): 1},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"expect": {"edge_points_min": 30},
		},
		{
			"name": "deep_pockets_match",
			"about": "Deep Pockets: a plain 3-match at 400 gold adds 1.5 x sqrt(400) = 30 base points (#148).",
			"try": "Swap the highlighted candies to make a plain 3-match: Deep Pockets adds 30 base points on top of the match.",
			"jokers": ["deep_pockets"],
			"gold": 400,
			"cells": {Vector2i(3, 0): 1, Vector2i(4, 0): 1},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"expect": {"pocket_points_min": 30},
		},
		{
			"name": "second_copy",
			"about": "Two owned copies of Edge Case pay twice: +20 base points per top-edge candy (#285).",
			"try": "Swap the highlighted candies: the 3-match lies on the top edge, so the two Edge Cases add 60 base points.",
			"jokers": ["edge_case", "edge_case"],
			"cells": {Vector2i(3, 0): 1, Vector2i(4, 0): 1},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"expect": {"edge_points_min": 60},
		},
		{
			"name": "corner_pocket_swap",
			"about": "Corner Pocket: a match that ends in the top-left corner restores 1 swap (#130).",
			"try": "Swap the highlighted candies: the match reaches the corner, so the swap counter does not drop.",
			"jokers": ["corner_pocket"],
			"cells": {Vector2i(0, 0): 4, Vector2i(1, 0): 4},
			"swap": [Vector2i(2, 0), Vector2i(2, 1)],
			"expect": {"corner_refunds_min": 1, "corner_refunds_max": 1},
		},
		{
			"name": "magnet_once_per_swap",
			"about": "Magnet: the swap's own match recolors one candy; the cascade it drops into place recolors none (#451).",
			"try": "Swap the highlighted candies: one candy flashes and changes color on your match, and none on the match that falls into place after it.",
			"jokers": ["magnet"],
			"cells": {Vector2i(3, 4): 1, Vector2i(4, 5): 1, Vector2i(3, 3): 4},
			"swap": [Vector2i(4, 4), Vector2i(4, 5)],
			"expect": {"cascades_min": 1, "magnet_recolors_min": 1, "magnet_recolors_max": 1},
		},
		{
			"name": "ground_floor_row",
			"about": "Ground Floor: a 4-match along the bottom row adds +15 base points per candy (#131).",
			"try": "Swap the highlighted candies: the 4-run lies on the bottom row, so Ground Floor adds 60 base points.",
			"jokers": ["ground_floor"],
			"cells": {Vector2i(2, 7): 1, Vector2i(3, 7): 1, Vector2i(4, 6): 1},
			"swap": [Vector2i(4, 6), Vector2i(4, 7)],
			"expect": {"floor_points_min": 60},
		},
		{
			"name": "plumb_line_swap",
			"about": "Plumb Line: a vertical 3-run in a middle column restores 1 swap (#131).",
			"try": "Swap the highlighted candies: the match runs down column 4 (a middle column), so the swap counter does not drop.",
			"jokers": ["plumb_line"],
			"cells": {Vector2i(3, 2): 0, Vector2i(3, 3): 0, Vector2i(2, 4): 0},
			"swap": [Vector2i(2, 4), Vector2i(3, 4)],
			"expect": {"lane_refunds_min": 1, "lane_refunds_max": 1},
		},
		{
			"name": "jelly_farmer_peel",
			"about": "Jelly Farmer: a 3-match over jelly pays +25 per peeled layer and lays new jelly (#127).",
			"try": "Swap the highlighted candies: the 3-match on the top row peels 3 jelly layers (+75 base points) and, with the lay chance forced to 100%, lays fresh jelly under it.",
			"jokers": ["jelly_farmer"],
			"cells": {Vector2i(3, 0): 1, Vector2i(4, 0): 1},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"board_state": {"farmer_chance": 1.0, "jelly": _jelly_flat([Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)])},
			"expect": {"jelly_farmer_pay_min": 75, "jelly_farmer_laid_min": 3},
		},
		{
			"name": "jelly_starter_lay",
			"about": "Jelly Starter (chance forced to 100%): the match lays jelly under its three candies, and none of it peels in that wave (#485).",
			"try": "Make the highlighted swap: the 3-match on the top row pops and jelly appears under its three cells.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_JELLY_STARTER: 1},
			"boss": Bosses.BOSS_WAVE,   # no refill, so nothing matches over the new jelly
			"cells": {Vector2i(3, 0): 1, Vector2i(4, 0): 1},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"board_state": {"upgrade_chance": 1.0},
			"expect": {"starter_jelly_min": 3, "starter_jelly_max": 3, "starter_jelly_pay_max": 0, "jelly_max": 0},
		},
		{
			"name": "jelly_starter_peel",
			"about": "Jelly Starter: a 3-match over jelly scores 10 points per peeled layer (#485).",
			"try": "Make the highlighted swap: the 3-match on the top row peels 3 jelly layers, +30 base points (Jelly Starter in Match Stats, Last wave).",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_JELLY_STARTER: 1},
			"boss": Bosses.BOSS_WAVE,
			"cells": {Vector2i(3, 0): 1, Vector2i(4, 0): 1},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"board_state": {"upgrade_chance": 0.0, "jelly": _jelly_flat([Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)])},
			"expect": {"starter_jelly_pay_min": 30, "starter_jelly_pay_max": 30, "starter_jelly_max": 0, "jelly_min": 3},
		},
		{
			"name": "color_starter_repaint",
			"about": "Color Starter (chance forced to 100%): the match repaints a candy next to it to the owned color (#485).",
			"try": "Make the highlighted swap: a candy next to the match turns a hexagon (a second one may follow on a cascade).",
			"jokers": [],
			"color_copies": {5: 1},
			"cells": plain_match_board,
			"swap": swap_row4,
			"board_state": {"upgrade_chance": 1.0},
			"expect": {"color_repaints_min": 1, "big_pop_min": 3},
		},
		{
			"name": "color_starter_paint",
			"about": "Color Starter with Paint: the cascade Paint sets off rolls the starter like any wave (#485).",
			"try": "Make the highlighted swap: a candy next to the match turns a square, Paint's repaint completes the bottom row, and that match repaints another.",
			"jokers": ["paint"],
			"color_copies": {1: 1},
			"cells": paint_instant_board,
			"swap": swap_row4,
			"board_state": {"upgrade_chance": 1.0, "paint_color": 5, "paint_cells": [[1, 7]]},
			"expect": {"paint_cascades_min": 1, "paint_cascades_max": 1, "color_repaints_min": 2},
		},
		{
			"name": "charger_refill",
			"about": "Charger: candies that fall in after a match arrive charged (#186).",
			"try": "Swap the highlighted candies: the 3-match clears three candies and, with the charge chance forced to 100%, all three new candies that fall in show the charged spark.",
			"jokers": ["charger"],
			"cells": {Vector2i(3, 0): 1, Vector2i(4, 0): 1},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"board_state": {"charger_chance": 1.0},
			"expect": {"charged_spawned_min": 3},
		},
		{
			"name": "stonemason_refill",
			"about": "Stonemason: candies that fall in after a match arrive as 2-hit stones (#117).",
			"try": "Swap the highlighted candies: the 3-match clears three candies and, with the stone chance forced to 100%, the three new ones that fall into the top row are 2-hit stones.",
			"jokers": ["stonemason"],
			"cells": {Vector2i(3, 0): 1, Vector2i(4, 0): 1},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"board_state": {"stone_chance": 1.0, "stone_hp": 2},
			"expect": {"stones_spawned_min": 3, "impacts_max": 0},   # arriving is not a fall (#482)
			"expect_stones": {Vector2i(3, 0): 2, Vector2i(4, 0): 2, Vector2i(5, 0): 2},
			"expect_stone_count": 3,
		},
		{
			"name": "glassblower_refill",
			"about": "Glassblower: candies that fall in after a match arrive wrapped in glass (#123).",
			"try": "Swap the highlighted candies: the 3-match clears three candies and, with the glass chance forced to 100%, the three new ones that fall into the top row are glass.",
			"jokers": ["glassblower"],
			"cells": {Vector2i(3, 0): 1, Vector2i(4, 0): 1},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"board_state": {"glass_chance": 1.0},
			"expect": {"glass_spawned_min": 3},
		},
		{
			"name": "glassblower_shatter_count",
			"about": "Glassblower: a glass candy that shatters in a match adds permanent mult to the run (#124).",
			"try": "Make the highlighted swap: the glass candy (clear pane) shatters. With the Glassblower owned, each shell that breaks adds +0.05 mult for the rest of the run (shared joker mult cap).",
			"jokers": ["glassblower"],
			"glass": [Vector2i(4, 4)],
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"shatters_min": 1, "shatters_max": 1},
		},
		{
			"name": "devotion_on_color",
			"about": "Devotion: candies of its printed color score x1.25 (#137).",
			"try": "Make the highlighted swap: the circle 3-match scores 37, not 30. Hover Devotion: it is printed with a circle.",
			"jokers": ["devotion"],
			"joker_colors": [0],
			"cells": paint_board,
			"swap": swap_row4,
			"expect": {"best_wave_min": 37, "best_wave_max": 37},
		},
		{
			"name": "devotion_off_color",
			"about": "Devotion: candies of every other color score x0.9 (#137).",
			"try": "Make the highlighted swap: Devotion is printed with a square, so the circle 3-match scores 27, not 30.",
			"jokers": ["devotion"],
			"joker_colors": [1],
			"cells": paint_board,
			"swap": swap_row4,
			"expect": {"best_wave_min": 27, "best_wave_max": 27},
		},
		{
			"name": "devotion_two_colors",
			"about": "Devotion: each copy applies on its own, x1.25 and x0.9 (#137).",
			"try": "Make the highlighted swap: one Devotion matches the circles and one does not, so the 3-match scores 33.",
			"jokers": ["devotion", "devotion"],
			"joker_colors": [0, 1],
			"cells": paint_board,
			"swap": swap_row4,
			"expect": {"best_wave_min": 33, "best_wave_max": 33},
		},
		{
			"name": "devotion_blackout",
			"about": "Devotion printed in the Blackout color does nothing that round (#137).",
			"try": "Make the highlighted swap: Devotion is printed with the blacked-out color, so the circle 3-match scores a plain 30. Hover Devotion: the tooltip says so.",
			"jokers": ["devotion"],
			"joker_colors": [1],
			"blackout_color": 1,
			"cells": paint_board,
			"swap": swap_row4,
			"expect": {"best_wave_min": 30, "best_wave_max": 30},
		},
		{
			"name": "devotion_paint",
			"about": "Devotion: a match made by Paint's repaint takes the multiplier too (#137).",
			"try": "Make the highlighted swap: the repainted candy completes a 3-match in Devotion's color, which scores 37.",
			"jokers": ["paint", "devotion"],
			"joker_colors": [5, 5],
			"cells": paint_instant_board,
			"swap": swap_row4,
			"board_state": {"paint_color": 5, "paint_cells": [[1, 7]]},
			"expect": {"best_wave_min": 37, "best_wave_max": 37, "paint_cascades_min": 1, "paint_cascades_max": 1},
		},
		{
			"name": "paint_repaint",
			"about": "Paint: after a swap that makes a match, repaints 2 random plain candies per copy to that copy's printed color (#136).",
			"try": "Make the highlighted swap: after the match pops, 2 candies on the bottom row turn color 5 (a test color here; in a run each copy has its printed color). The test board names the two cells.",
			"jokers": ["paint"],
			"cells": paint_board,
			"swap": swap_row4,
			"board_state": {"paint_color": 5, "paint_cells": [[0, 7], [7, 7]]},
			"expect": {"paint_repainted_min": 2, "paint_repainted_max": 2, "paint_cascades_max": 0},
		},
		{
			"name": "printed_color_paint",
			"about": "Printed color: Paint repaints to the color printed on it (#135).",
			"try": "Make the highlighted swap: the two bottom corners turn squares, the color printed on Paint (see the icon on its slot).",
			"jokers": ["paint"],
			"joker_colors": [1],
			"cells": paint_board,
			"swap": swap_row4,
			"board_state": {"paint_cells": [[0, 7], [7, 7]]},
			"expect": {"paint_repainted_min": 2, "paint_repainted_max": 2, "paint_cascades_max": 0},
			"expect_cells": {Vector2i(0, 7): 1, Vector2i(7, 7): 1},
		},
		{
			"name": "printed_color_mirror",
			"about": "Printed color: a Mirror copying Paint paints Paint's color, not its own (#135).",
			"try": "Make the highlighted swap: 4 candies on the bottom row turn squares. Hover Mirror: it shows Paint's color.",
			"jokers": ["mirror", "paint"],
			"joker_colors": [0, 1],
			"cells": paint_board,
			"swap": swap_row4,
			"board_state": {"paint_cells": [[0, 7], [7, 7], [2, 7], [3, 7]]},
			"expect": {"paint_repainted_min": 4, "paint_repainted_max": 4, "paint_cascades_max": 0},
			"expect_cells": {Vector2i(0, 7): 1, Vector2i(7, 7): 1, Vector2i(2, 7): 1, Vector2i(3, 7): 1},
		},
		{
			"name": "printed_color_two_paints",
			"about": "Printed color: two Paints paint two colors, on 4 different candies (#135).",
			"try": "Make the highlighted swap: the bottom corners turn squares and two more bottom candies turn hexagons.",
			"jokers": ["paint", "paint"],
			"joker_colors": [1, 5],
			"cells": paint_board,
			"swap": swap_row4,
			"board_state": {"paint_cells": [[0, 7], [7, 7], [2, 7], [6, 7]]},
			"expect": {"paint_repainted_min": 4, "paint_repainted_max": 4, "paint_cascades_max": 0},
			"expect_cells": {Vector2i(0, 7): 1, Vector2i(7, 7): 1, Vector2i(2, 7): 5, Vector2i(6, 7): 5},
		},
		{
			"name": "paint_instant_match",
			"about": "Paint: a repaint that completes a match scores through one more cascade (#136, decided on the site).",
			"try": "Make the highlighted swap. The bottom row holds two color-5 candies side by side; the repainted candy joins them and the 3-match pops and scores.",
			"jokers": ["paint"],
			"cells": paint_instant_board,
			"swap": swap_row4,
			"board_state": {"paint_color": 5, "paint_cells": [[1, 7]]},
			"expect": {"paint_repainted_min": 1, "paint_repainted_max": 1, "paint_cascades_min": 1, "paint_cascades_max": 1},
		},
		{
			"name": "paint_keeps_shift_direction",
			"about": "Paint on a Gravity Shift round: the repaint cascade falls the way this swap fell, not the next swap's arrow (#136).",
			"try": "Make the highlighted swap with the arrow pointing down: the swap's match and the repaint's bottom-row match both drop the board down.",
			"jokers": ["paint"],
			"boss": Bosses.BOSS_GRAVITY_SHIFT,
			"cells": paint_instant_board,
			"swap": swap_row4,
			"board_state": {"paint_color": 5, "paint_cells": [[1, 7]], "pending_gravity": "down"},
			"expect": {"paint_cascades_min": 1, "paint_cascades_max": 1},
			"expect_cells": {Vector2i(1, 7): 1, Vector2i(2, 7): 2, Vector2i(3, 7): 3},
		},
		{
			"name": "paint_keeps_wedge_direction",
			"about": "Paint after an armed Gravity Wedge: the repaint cascade keeps the wedge's flipped gravity (#136).",
			"try": "Arm Gravity Wedge, make the highlighted swap: gravity runs right for the swap's match and for the repaint's bottom-row match.",
			"jokers": ["paint"],
			"wedge_armed": true,
			"cells": paint_instant_board,
			"swap": swap_row4,
			"board_state": {"paint_color": 5, "paint_cells": [[1, 7]]},
			"expect": {"paint_cascades_min": 1, "paint_cascades_max": 1},
			"expect_cells": {Vector2i(3, 7): 2},
		},
		{
			"name": "paint_chain_total",
			"round": 2,
			"about": "Paint: the swap's match and the repaint's match are ONE chain for the best-chain stat and the Cascade Score goal (#136).",
			"try": "Make the highlighted swap: the swap's match chain (60) and the repaint's 3-match (30) count as one 90-point chain.",
			"jokers": ["paint"],
			"challenge": {"type": RunData.WIN_CASCADE_SCORE, "tier": 1},
			"cells": paint_instant_board,
			"swap": swap_row4,
			"board_state": {"paint_color": 5, "paint_cells": [[1, 7]]},
			"expect": {"paint_cascades_min": 1, "paint_cascades_max": 1, "best_cascade_min": 90},
			"expect_win_progress": {RunData.WIN_CASCADE_SCORE: 90},
		},
		{
			"name": "paint_cascade_not_swap_match",
			"about": "Paint + Corner Pocket: the swap's own match is mid-board, so no swap comes back; the repaint's corner match is a follow-up, so it earns no refund either (#136).",
			"try": "Make the highlighted swap. The repaint completes a 3-match in the bottom-left corner and it pops, but Corner Pocket pays nothing: only the swap's own match counts.",
			"jokers": ["paint", "corner_pocket"],
			"cells": paint_corner_board,
			"swap": swap_row4,
			"board_state": {"paint_color": 5, "paint_cells": [[0, 7]]},
			"expect": {"paint_cascades_min": 1, "paint_cascades_max": 1, "corner_refunds_max": 0},
		},
		{
			"name": "hot_cells_pile_up",
			"about": "Hot Cells: a match on a glowing cell pays +75 and uses it up; the swap is the 3rd, so 1 more cell glows (cap 4) (#132).",
			"try": "Swap the highlighted candies: the 3-match covers the glowing cell at the top row (+75 base points, the glow goes out) and one new cell starts to glow.",
			"jokers": ["hot_cells"],
			"cells": {Vector2i(3, 0): 1, Vector2i(4, 0): 1},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"board_state": {"hot": [[4, 0], [0, 7], [7, 7], [0, 4]], "hot_swaps": 2},
			"expect": {"hot_points_min": 75, "hot_points_max": 75, "hot_consumed_min": 1, "hot_consumed_max": 1, "hot_spawned_min": 1, "hot_spawned_max": 1},
		},
		{
			"name": "hot_cells_upgrades",
			"about": "Hot Cells with Hotter x1 and Quicker x2: every swap lights 3 cells (#132).",
			"try": "Make the highlighted swap: 3 cells start to glow at once (the row shows Hotter and Quicker only while you own Hot Cells).",
			"jokers": ["hot_cells"],
			"upgrades": {Upgrades.UPGRADE_HOTTER: 1, Upgrades.UPGRADE_QUICKER: 2},
			"cells": {Vector2i(3, 0): 1, Vector2i(4, 0): 1},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"board_state": {"hot": [], "hot_swaps": 0},
			"expect": {"hot_spawned_min": 3, "hot_spawned_max": 3, "hot_points_max": 0},
		},
		{
			"name": "hot_cells_matchless",
			"about": "Hot Cells: a matchless swap (kept by Reckless) still counts toward the next spawn (#132).",
			"try": "Swap the highlighted candies: no match forms, but Reckless keeps the swap and it is the 3rd, so 2 cells start to glow.",
			"jokers": ["hot_cells", "reckless"],
			"swap": [Vector2i(0, 0), Vector2i(1, 0)],
			"board_state": {"hot": [], "hot_swaps": 2},
			"expect": {"swaps_min": 1, "hot_spawned_min": 2, "hot_spawned_max": 2, "hot_points_max": 0},
		},
		{
			"name": "leftover_taper",
			"about": "Leftover-swap pay tapers: the first 5 unused swaps pay 10g, the rest 1g (#258).",
			"try": "Make the highlighted swap: it wins the round (target 20) with 15 swaps left. Starting from 0g, the result should show 60g from leftover swaps (5x10 + 10x1) and no interest; without the taper it would be 150g.",
			"jokers": [],
			"gold": 0,   # so interest pays 0 and gold_gain is the taper alone
			"target": 20,
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"big_pop_min": 3, "gold_gain_min": 60, "gold_gain_max": 60},
		},
		{
			"name": "challenge_big_pop",
			"round": 2,
			"about": "Optional Bronze Big Pop challenge beside Score: the Blast pop meets it and the round pays its gold (#317).",
			"try": "Make the highlighted swap: Blast pops 9+ tiles, which beats the Bronze Big Pop challenge, and the round-end result adds 15g for it (75g in all from 0g).",
			"jokers": [],
			"gold": 0,
			"upgrades": {Upgrades.UPGRADE_BLAST: 1},
			"challenge": {"type": RunData.WIN_BIG_POP, "tier": 1},
			"target": 20,
			"cells": plain_match_board,
			"swap": swap_row4,
			"board_state": {"upgrade_chance": 1.0},
			"expect": {"big_pop_min": 9, "gold_gain_min": 75, "gold_gain_max": 75},
		},
		{
			"name": "challenge_missed",
			"round": 2,
			"about": "Optional Gold Big Pop challenge the swap cannot meet: the round goes on past the Score goal; End round wins and no challenge gold is paid (#317, #387).",
			"try": "Make the highlighted swap (it meets the target), then press End round: it pays 60g, no challenge gold.",
			"jokers": [],
			"gold": 0,
			"challenge": {"type": RunData.WIN_BIG_POP, "tier": 3},
			"target": 20,
			"cells": plain_match_board,
			"swap": swap_row4,
			"end_round": true,
			"expect": {"big_pop_min": 3, "gold_gain_min": 60, "gold_gain_max": 60},
		},
		{
			"name": "challenge_gold_reward",
			"round": 2,
			"about": "A finished Gold challenge: the round-end result shows its reward and the free Joker (#392).",
			"try": "Make the highlighted swap: the Gold challenge is already done, so the round ends and the result lists its reward.",
			"jokers": [],
			"gold": 0,
			"challenge": {"type": RunData.WIN_BIG_POP, "tier": 3},
			"challenge_progress": 999,
			"target": 20,
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"big_pop_min": 3, "gold_gain_min": 105, "gold_gain_max": 105},
		},
		{
			"name": "blast_upgrade",
			"about": "Blast upgrade (chance forced to 100%): the match also explodes a 3x3 (#260).",
			"try": "Make the highlighted swap: the 3-match also blows up a 3x3 around one of its candies (9+ tiles pop).",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_BLAST: 1},
			"cells": plain_match_board,
			"swap": swap_row4,
			"board_state": {"upgrade_chance": 1.0},
			"expect": {"big_pop_min": 9},
		},
		{
			"name": "spark_upgrade",
			"about": "Spark upgrade x9 (every 4th match) with 3 matches already counted: this match leaves a wildcard (#261).",
			"try": "Make the highlighted swap: one of the matched cells gets a rainbow wildcard candy instead of a plain refill.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_SPARK: 9},
			"board_state": {"spark_count": 3},
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"sparks_min": 1},
		},
		{
			"name": "spark_upgrade_not_yet",
			"about": "Spark upgrade x9 (every 4th match) with no matches counted yet: this swap leaves no wildcard (#261).",
			"try": "Make the highlighted swap: no wildcard appears (the swap and its cascades stay under 4 matches).",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_SPARK: 9},
			"board_state": {"spark_count": 0},
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"sparks_max": 0},
		},
		{
			"name": "lightning_upgrade",
			"about": "Lightning upgrade (chance forced to 100%): a plain match fires a 3-hop bolt from one of its candies (#262).",
			"try": "Make the highlighted swap: a bolt leaves one of the matched candies and pops up to 3 neighbouring candies with the match.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_LIGHTNING: 1},
			"cells": plain_match_board,
			"swap": swap_row4,
			"board_state": {"upgrade_chance": 1.0},
			"expect": {"lightning_min": 1, "lightning_max": 24, "lightning_credited_min": 1},
		},
		{
			"name": "crystallize_upgrade",
			"about": "Crystallize upgrade (chance forced to 100%): the match turns a candy on the board into glass (#430).",
			"try": "Make the highlighted swap: the 3-match pops and one other candy gets a glass shell.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_CRYSTALLIZE: 1},
			"cells": plain_match_board,
			"swap": swap_row4,
			"board_state": {"upgrade_chance": 1.0},
			"expect": {"upgrade_glass_min": 1},
		},
		{
			"name": "sow_upgrade",
			"about": "Sow upgrade (chance forced to 100%): the match plants a common seed in one of its cells, not watered yet (#430).",
			"try": "Make the highlighted swap: the 3-match on row 4 pops and a seed appears in one of its cells.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_SOW: 1},
			"cells": plain_match_board,
			"swap": swap_row4,
			"board_state": {"upgrade_chance": 1.0},
			"expect": {"upgrade_seeds_min": 1, "upgrade_seeds_max": 3},
		},
		{
			"name": "pickaxe_upgrade",
			"about": "Pickaxe upgrade (chance forced to 100%): one match breaks a 2-hit stone (#430).",
			"try": "Make the highlighted swap: the 3-match on row 4 pops and the 2-hit stone under it breaks at once.",
			"jokers": ["stonemason"],
			"upgrades": {Upgrades.UPGRADE_PICKAXE: 1},
			"cells": plain_match_board,
			"stones": {Vector2i(4, 5): 2},
			"swap": swap_row4,
			"board_state": {"upgrade_chance": 1.0, "stone_chance": 0.0},
			"expect": {"stone_double_hits_min": 1, "stone_double_hits_max": 1},
			"expect_stone_count": 0,
		},
		{
			"name": "pickaxe_with_boulder",
			"about": "Pickaxe needs no Stonemason: the Boulder upgrade opens it too (#482).",
			"try": "Make the highlighted swap: the 3-match on row 4 pops and the 2-hit stone under it breaks at once.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_PICKAXE: 1, Upgrades.UPGRADE_STONE_STARTER: 1},
			"cells": plain_match_board,
			"stones": {Vector2i(4, 5): 2},
			"swap": swap_row4,
			"board_state": {"upgrade_chance": 1.0},
			"expect": {"stone_double_hits_min": 1, "stone_double_hits_max": 1},
			"expect_stone_count": 0,
		},
		{
			"name": "stone_starter",
			"about": "Boulder upgrade: every 8th match turns a candy high on the board into a stone (#482).",
			"try": "Seven matches are counted already. Make the highlighted swap: a candy in the top half turns into a 2-hit stone.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_STONE_STARTER: 1},
			"cells": plain_match_board,
			"swap": swap_row4,
			"board_state": {"stone_count": 7},
			"expect": {"upgrade_stones_min": 1, "upgrade_stones_max": 1},
			"expect_stone_count": 1,
		},
		{
			"name": "bedrock_start",
			"about": "Bedrock x2: the round starts with 2 stones in the top half (#482).",
			"try": "Look at the board before swapping: 2 stones, 2 hits each, in the top four rows.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_BEDROCK: 2},
			"round_start": true,
			"cells": {Vector2i(5, 0): 3, Vector2i(6, 0): 3},
			"swap": [Vector2i(7, 0), Vector2i(7, 1)],   # top right corner: no stone falls or is hit
			"expect": {"bedrock_stones_min": 2, "bedrock_stones_max": 2},
			"expect_stone_count": 2,
		},
		{
			"name": "rockslide",
			"about": "Rockslide: 6 stones fit on the board instead of 4 (#482).",
			"try": "Make the highlighted swap: with 3 stones on the board already, all three new candies on the top row still arrive as stones.",
			"jokers": ["stonemason"],
			"upgrades": {Upgrades.UPGRADE_ROCKSLIDE: 1},
			"cells": {Vector2i(3, 0): 1, Vector2i(4, 0): 1},
			"stones": {Vector2i(0, 5): 3, Vector2i(0, 7): 3, Vector2i(7, 6): 3},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"board_state": {"stone_chance": 1.0, "stone_hp": 2},
			"expect": {"stones_spawned_min": 3, "stones_spawned_max": 3},
			"expect_stone_count": 6,
		},
		{
			"name": "dense_ore",
			"about": "Dense Ore: a broken 1-hit stone scores 20 points and a 2-hit stone 60 (#482).",
			"try": "Make the highlighted swap: the two stones under the match both break, and points rise from where they were. Match Stats lists them as Dense Ore.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_DENSE_ORE: 1, Upgrades.UPGRADE_PICKAXE: 1},
			"cells": geode_board,
			"stones": {Vector2i(4, 5): 1, Vector2i(3, 5): 2},
			"swap": swap_row4,
			"board_state": {"upgrade_chance": 1.0},
			"challenge": {"type": RunData.WIN_WAVE_SCORE, "tier": 1},
			"expect": {"ore_points_min": 80, "ore_points_max": 80, "best_wave_min": 110, "best_wave_max": 110, "best_cascade_min": 110},
			"expect_win_progress": {RunData.WIN_WAVE_SCORE: 110},
			"expect_stone_count": 0,
		},
		{
			"name": "lightning_basic",
			"about": "A charged candy in a match fires one 3-hop bolt that pops 3 more candies (#185).",
			"try": "Make the highlighted swap: the charged candy (zig-zag spark, top-left) sends a bolt through 3 neighbouring candies; they pop with the match (6 tiles).",
			"jokers": [],
			"charged": [Vector2i(4, 4)],
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"lightning_min": 3, "lightning_max": 3, "lightning_credited_min": 3, "lightning_wave_pop_min": 6},
		},
		{
			"name": "lightning_long_bolt",
			"about": "Long Bolt x2: the charged candy's bolt hops 5 times instead of 3 (#187).",
			"try": "Make the highlighted swap: the charged candy (top-left) sends one bolt through 5 neighbouring candies (3 without Long Bolt); they pop with the match.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_CHAIN_LENGTH: 2},
			"charged": [Vector2i(4, 4)],
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"lightning_min": 5, "lightning_max": 5, "lightning_credited_min": 5},
		},
		{
			"name": "lightning_fork",
			"about": "Fork x3: the charged candy fires 4 bolts of 3 hops instead of 1 (#188).",
			"try": "Make the highlighted swap: the charged candy fires 4 bolts at once; up to 12 neighbouring candies pop (3 without Fork).",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_FORK: 3},
			"charged": [Vector2i(4, 4)],
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"lightning_min": 6, "lightning_max": 24, "lightning_credited_min": 6},
		},
		{
			"name": "charge_rate_start",
			"about": "Overcharge x4 with Charger: 4 random candies start the round charged (#189).",
			"try": "Look at the board before swapping: 4 candies show the charged spark from the start.",
			"jokers": ["charger"],
			"upgrades": {Upgrades.UPGRADE_CHARGE_RATE: 4},
			"round_start": true,
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"charged_start_min": 4, "charged_start_max": 4},
		},
		{
			"name": "early_supers_start",
			"about": "Early jokers: the round starts with one super candy per copy, a Mirror's included (#157).",
			"try": "Look at the board before swapping: 3 super candies. Hover them: two fire Row Clearer, the square one has no power.",
			"jokers": ["row_clearer", "mirror", "early_four", "early_square"],
			"round_start": true,
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"starting_supers_min": 3, "starting_supers_max": 3},
		},
		{
			"name": "super_starter_wildcard",
			"about": "Super Starter with no super joker: the round starts with a wildcard candy, which is no super and leaves Echo unused (#485).",
			"try": "The wildcard candy is in the top row. Make the highlighted swap: moved down, it completes a row of 3.",
			"jokers": [],
			"items": ["echo"],
			"upgrades": {Upgrades.UPGRADE_SUPER_STARTER: 1},
			"round_start": true,   # with this seed the wildcard lands at (3, 0)
			"cells": {Vector2i(1, 1): 3, Vector2i(2, 1): 3},
			"swap": [Vector2i(3, 0), Vector2i(3, 1)],
			"expect": {"starter_wildcards_min": 1, "starter_wildcards_max": 1, "starter_supers_max": 0, "supers_max": 0, "big_pop_min": 3},
			"expect_wildcard_count": 0,
			"expect_run": {"echo_used": false},
		},
		{
			"name": "super_starter_super",
			"about": "Super Starter with Row Clearer: the round starts with a working super candy, and Echo doubles it (#485).",
			"try": "The super candy is near the bottom left. Make the highlighted swap: moved down, it matches and clears the bottom row.",
			"jokers": ["row_clearer"],
			"items": ["echo"],
			"upgrades": {Upgrades.UPGRADE_SUPER_STARTER: 1},
			"round_start": true,   # with this seed the super lands at (0, 6)
			"cells": {Vector2i(1, 7): 4, Vector2i(2, 7): 4},
			"swap": [Vector2i(0, 6), Vector2i(0, 7)],
			"expect": {"starter_supers_min": 1, "starter_supers_max": 1, "starter_wildcards_max": 0, "supers_min": 1, "big_pop_min": 8},
			"expect_super_count": 0,
			"expect_run": {"echo_used": true},
		},
		{
			"name": "super_converter",
			"about": "Super Converter (#152): turns a candy into a super.",
			"try": "Press Super Converter, click the left of the two circles in a row, then make the highlighted swap: the whole row clears.",
			"jokers": ["row_clearer", "penny"],
			"items": ["super_converter"],
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"big_pop_min": 3, "supers_max": 0},   # the runner makes the swap only: `super_converter` in the suite uses the item
		},
		{
			"name": "echo_skips_empty_super",
			"about": "Echo waits for a super candy with a power; one without any leaves it unused (#157).",
			"try": "Make the highlighted swap: the super candy pops once, with no power, and Echo is still ready.",
			"jokers": ["row_clearer"],
			"items": ["echo"],
			"super_shape": BoardMatcher.SHAPE_5,   # no 5-in-a-row joker, so no effects
			"cells": row_clearer_board,
			"swap": swap_row4,
			"expect": {"supers_min": 1, "supers_max": 1},
			"expect_run": {"echo_used": false},
		},
		{
			"name": "worn_path_grow",
			"about": "Worn Path: a scored candy is worth its cell's bonus, then the cell gains 1, up to 5 (#355).",
			"try": "Make the highlighted swap: the match scores 30 + 2 + 5, the cells then read +3, +5 (full, gold) and +1.",
			"jokers": ["worn_path"],
			"boss": Bosses.BOSS_WAVE,   # no refill, so nothing else scores
			"cells": plain_match_board,
			"swap": swap_row4,
			"board_state": {"worn": [[3, 4, 2], [4, 4, 5], [0, 0, 3]]},
			"expect": {"worn_points_min": 7, "worn_points_max": 7, "worn_growth_min": 2, "worn_growth_max": 2, "best_wave_min": 37, "best_wave_max": 37},
		},
		{
			"name": "lightning_chain",
			"about": "Every candy around the charged one is charged: the first hop recurses (#185).",
			"try": "Make the highlighted swap: the bolt hits a charged neighbour, which fires its own bolt (4 or more pops by lightning).",
			"jokers": [],
			"charged": [Vector2i(4, 4), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3), Vector2i(3, 5), Vector2i(4, 5), Vector2i(5, 4)],
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"lightning_min": 4, "lightning_max": 24},
		},
		{
			"name": "lightning_cap",
			"about": "Every candy is charged: one swap chains lightning until the 24-pop cap (#185).",
			"try": "Make the highlighted swap: bolts chain across the board and stop at 24 lightning pops. The charged super at the top-left survives (bolts skip supers).",
			"jokers": [],
			"charged": lightning_cap_charged,
			"cells": lightning_cap_board,
			"swap": swap_row4,
			"expect": {"lightning_min": 24, "lightning_max": 24},
		},
		{
			"name": "glass_shatter",
			"about": "A glass candy in a match scores x2 and shatters into 1 to 3 shards (#122).",
			"try": "Make the highlighted swap: the glass candy (clear pane) shatters and its shards pop up to 3 of its neighbours with the match.",
			"jokers": [],
			"glass": [Vector2i(4, 4)],
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"shatters_min": 1, "shatters_max": 1, "shard_pops_min": 1, "shard_pops_max": 3, "big_pop_min": 4},
		},
		{
			"name": "glass_chain_cap",
			"about": "Every candy is glass: one swap chains shatters until the cap of 10 per move (#122).",
			"try": "Make the highlighted swap: shards break shell after shell and stop at 10. The rest of the board keeps its glass.",
			"jokers": [],
			"glass": all_cells,
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"shatters_min": 10, "shatters_max": 10, "shard_pops_min": 7},
		},
		{
			"name": "glass_fine_crystal",
			"about": "Fine Crystal x2: a matched glass candy scores x4, so with its shards the first wave is worth 70 or more (#484).",
			"try": "Make the highlighted swap, then open Last wave under Match Stats: the glass candy scored x4.",
			"jokers": [],
			"boss": Bosses.BOSS_WAVE,   # no refill: one wave and its shards
			"upgrades": {Upgrades.UPGRADE_FINE_CRYSTAL: 2},
			"glass": [Vector2i(4, 4)],
			"cells": paint_board,
			"swap": swap_row4,
			"expect": {"shatters_min": 1, "shatters_max": 1, "best_wave_min": 70},
		},
		{
			"name": "glass_refraction",
			"about": "Refraction, chance forced to 100%: the shards leave glass instead of popping candies (#484).",
			"try": "Make the highlighted swap: the glass candy shatters, and each candy its shards reach turns into glass and stays.",
			"jokers": [],
			"boss": Bosses.BOSS_WAVE,
			"upgrades": {Upgrades.UPGRADE_REFRACTION: 1},
			"glass": [Vector2i(4, 4)],
			"cells": paint_board,
			"swap": swap_row4,
			"board_state": {"upgrade_chance": 1.0},
			"expect": {"shatters_min": 1, "shatters_max": 1, "refracted_min": 1, "refracted_max": 3, "shard_pops_max": 0, "big_pop_max": 3},
		},
		{
			"name": "glass_shatterstorm",
			"about": "Shatterstorm on a board full of glass: 12 shatters in the round's first swap, 20 points each (#484).",
			"try": "Make the highlighted swap: shell after shell breaks, 12 in all, and Last wave shows a Shatterstorm line.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_SHATTERSTORM: 1},
			"glass": all_cells,
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"shatters_min": 12, "shatters_max": 12, "shatter_best_min": 12, "shatter_points_min": 240, "shatter_points_max": 240},
		},
		{
			"name": "glass_glassworks",
			"about": "Glassworks x2: the round starts with 6 glass candies (#484).",
			"try": "Look at the board before swapping: 6 candies in glass.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_GLASSWORKS: 2},
			"round_start": true,
			"cells": paint_board,
			"swap": swap_row4,
			"expect": {"glassworks_glass_min": 6, "glassworks_glass_max": 6},
		},
		{
			"name": "shard_seeker_chain",
			"about": "Shard Seeker: a shard always breaks the neighbouring shell, so a chain starts (#125).",
			"try": "Make the highlighted swap: the glass candy at the left end of the match shatters and its shards go for the other glass candy diagonally next to it, so 2 shells break.",
			"jokers": [],
			"items": ["shard_seeker"],
			"glass": [Vector2i(3, 4), Vector2i(2, 3)],
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"shatters_min": 2, "shatters_max": 2},
		},
		{
			"name": "glass_shards_crack_stone",
			"about": "Shards are one hit on a stone they strike, diagonals included (#122).",
			"try": "Make the highlighted swap: the glass candy at the left end of the match shatters. Every candy its shards can reach is a stone, so the diagonal stones at the far left can only be cracked by a shard.",
			"jokers": [],
			"glass": [Vector2i(3, 4)],
			"stones": {Vector2i(2, 3): 3, Vector2i(2, 4): 3, Vector2i(2, 5): 3, Vector2i(3, 3): 3,
				Vector2i(3, 5): 3, Vector2i(4, 3): 3, Vector2i(4, 5): 3},
			"cells": plain_match_board,
			"swap": swap_row4,
			"expect": {"shatters_min": 1},
			"expect_stones": {Vector2i(2, 3): 2},
		},
		{
			"name": "stone_cracks",
			"about": "A 2-hit stone under a match takes one hit and stays (#116).",
			"try": "Make the highlighted swap: the 3-match on row 4 pops and the stone under it cracks once. It stays on the board.",
			"jokers": [],
			"cells": geode_board,
			"stones": {Vector2i(4, 5): 2},
			"swap": swap_row4,
			"expect": {"impacts_max": 0, "crushed_max": 0},   # it never fell (#482)
			"expect_stones": {Vector2i(4, 5): 1},
			"expect_stone_count": 1,
		},
		{
			"name": "stone_crush",
			"about": "A stone over a row match falls into the gap uncracked, crushes the 2 candies under it and slams (#482).",
			"try": "Make the highlighted swap: the stone drops into the row-4 gap, crushes the 2 candies under it, falls on to row 6 and slams into 3 pieces.",
			"jokers": [],
			"cells": plain_match_board,
			"stones": {Vector2i(4, 3): 1},
			"swap": swap_row4,
			"expect": {"crushed_min": 2, "crushed_max": 2, "impacts_min": 1, "impacts_max": 1, "impact_best_min": 3, "impact_best_max": 3, "stone_fall_max_max": 3},
			"expect_stone_count": 1,
			"expect_no_holes": true,
		},
		{
			"name": "stone_crush_heavy",
			"about": "Heavy Stones: the same stone crushes 3 candies, reaches the bottom row and slams into 5 pieces (#482).",
			"try": "Make the highlighted swap: the stone crushes its way to the bottom row and slams into 5 pieces.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_HEAVY_STONES: 1},
			"cells": plain_match_board,
			"stones": {Vector2i(4, 3): 1},
			"swap": swap_row4,
			"expect": {"crushed_min": 3, "crushed_max": 3, "impacts_min": 1, "impacts_max": 1, "impact_best_min": 5, "impact_best_max": 5, "stone_fall_max_max": 4},
			"expect_stones": {Vector2i(4, 7): 1},
			"expect_stone_count": 1,
			"expect_no_holes": true,
		},

		{
			"name": "stone_slam",
			"about": "A stone that falls 3 cells slams and breaks 3 pieces around it, unhurt itself (#482).",
			"try": "Make the highlighted swap: the candies under the stone pop, it drops to the bottom row, then it hops, slams down and breaks 3 candies next to it.",
			"jokers": [],
			"cells": dig_board,
			"stones": {Vector2i(3, 4): 3},
			"swap": dig_swap,
			"expect": {"impacts_min": 1, "impacts_max": 1, "impact_pops_min": 3, "impact_pops_max": 3,
				"impact_best_min": 3, "impact_best_max": 3, "stone_fall_max_min": 3, "stone_fall_max_max": 3, "cascades_min": 1},
			"expect_stones": {Vector2i(3, 7): 3},
			"expect_stone_count": 1,
			"expect_no_holes": true,
		},
		{
			"name": "stone_slam_adds_up",
			"about": "Falls add up over a swap: two falls of 1 cell and 2 crushed candies make one slam for 4 pieces (#482).",
			"try": "Make the highlighted swap: the match on row 6 drops the stone 1 cell and lines up a second match right under it, which drops it 1 more. Then it crushes the 2 candies under it, lands on the bottom row and slams once, breaking 4 candies.",
			"jokers": [],
			"cells": {Vector2i(4, 6): 2, Vector2i(5, 6): 2, Vector2i(6, 7): 2, Vector2i(4, 4): 1},
			"stones": {Vector2i(4, 3): 3},
			"swap": [Vector2i(6, 6), Vector2i(6, 7)],
			"expect": {"impacts_min": 1, "impacts_max": 1, "impact_best_min": 4, "impact_best_max": 4,
				"stone_fall_max_min": 4, "stone_fall_max_max": 4, "crushed_min": 2, "crushed_max": 2, "cascades_min": 2},
			"expect_stone_count": 1,
			"expect_no_holes": true,
		},
		{
			"name": "stone_dig_no_crack",
			"about": "A 1-hit stone right on top of a vertical match falls and slams instead of breaking (#482).",
			"try": "Make the highlighted swap: the 1-hit stone touches the match, but it drops, slams and is still there.",
			"jokers": [],
			"cells": dig_board,
			"stones": {Vector2i(3, 4): 1},
			"swap": dig_swap,
			"expect": {"impacts_min": 1, "impact_best_min": 3},
			"expect_stones": {Vector2i(3, 7): 1},
			"expect_stone_count": 1,
		},
		{
			"name": "stone_dig_stacked",
			"about": "A stone whose support breaks in the same match falls 2 cells and slams instead of cracking (#482).",
			"try": "Make the highlighted swap: the stone under the match breaks, and the one over it drops 2 cells, slams and is still there.",
			"jokers": [],
			"cells": geode_board,
			"stones": {Vector2i(4, 5): 1, Vector2i(4, 3): 1},
			"swap": swap_row4,
			"expect": {"impacts_min": 1, "impacts_max": 1, "impact_best_min": 2},
			"expect_stone_count": 1,
		},
		{
			"name": "stone_slam_neighbours",
			"about": "A slam sets off a super, shatters glass and hits another stone once (#482).",
			"try": "Make the highlighted swap: the stone lands in the corner and slams into all three pieces there. The super clears its row, the glass candy shatters and the stone beside it loses 1 hit (it lost 1 to the match before).",
			"jokers": ["row_clearer"],
			"cells": {Vector2i(0, 3): "*", Vector2i(0, 7): 0, Vector2i(1, 5): 0},
			"glass": [Vector2i(1, 6)],
			"stones": {Vector2i(0, 4): 3, Vector2i(1, 7): 3},
			"swap": [Vector2i(0, 5), Vector2i(1, 5)],
			"expect": {"impacts_min": 1, "impact_best_min": 3, "impact_best_max": 3, "supers_min": 1, "supers_max": 1,
				"shatters_min": 1, "shatters_max": 1, "big_pop_min": 8},
			"expect_stones": {Vector2i(1, 7): 1},
			"expect_stone_count": 2,
			"expect_no_holes": true,
		},
		{
			"name": "stone_slam_sideways",
			"about": "Under a Gravity Wedge a 1-hit stone falls sideways and slams there; the match beside it does not crack it (#482).",
			"try": "Make the highlighted swap: gravity runs right, the stone slides 3 cells to the edge, hops left and slams into 3 candies.",
			"jokers": [],
			"wedge_armed": true,
			"cells": {Vector2i(5, 4): 0, Vector2i(6, 4): 0, Vector2i(7, 5): 0},
			"stones": {Vector2i(4, 4): 1},
			"swap": [Vector2i(7, 4), Vector2i(7, 5)],
			"expect": {"impacts_min": 1, "impact_best_min": 3, "impact_best_max": 3},
		},
		{
			"name": "stone_slam_heavy",
			"about": "Heavy Stones: a stone that falls 3 cells breaks 4 pieces instead of 3 (#482).",
			"try": "Make the highlighted swap: the stone drops to the bottom row, slams and breaks 4 candies next to it.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_HEAVY_STONES: 1},
			"cells": dig_board,
			"stones": {Vector2i(3, 4): 3},
			"swap": dig_swap,
			"expect": {"impacts_min": 1, "impacts_max": 1, "impact_best_min": 4, "impact_best_max": 4, "stone_fall_max_max": 3},
			"expect_stones": {Vector2i(3, 7): 3},
			"expect_no_holes": true,
		},
		{
			"name": "stone_slam_breaks_stone",
			"about": "A stone broken by a slam pays Quarry, Geode, Gold Seam and Dense Ore once each (#482).",
			"try": "Make the highlighted swap: the match cracks the 2-hit stone in the corner, then the falling stone slams and breaks it. It leaves a seed and pays 2 gold.",
			"jokers": ["quarry"],
			"items": ["geode", "gold_seam"],
			"upgrades": {Upgrades.UPGRADE_DENSE_ORE: 1},
			"cells": {Vector2i(0, 7): 0, Vector2i(1, 5): 0},
			"stones": {Vector2i(0, 4): 3, Vector2i(1, 7): 2},
			"swap": [Vector2i(0, 5), Vector2i(1, 5)],
			"board_state": {"geode_chance": 1.0, "geode_kind": "seed", "stone_gold_chance": 1.0},
			"expect": {"impacts_min": 1, "quarry_stones_min": 1, "quarry_stones_max": 1, "geode_seeds_min": 1, "geode_seeds_max": 1,
				"stone_gold_min": 2, "stone_gold_max": 2, "ore_points_min": 60, "ore_points_max": 60},
			"expect_stone_count": 1,
		},
		{
			"name": "stone_slam_glassblower",
			"about": "Glassblower counts a shell that a slam breaks (#482).",
			"try": "Make the highlighted swap: the stone lands in the corner and slams into the glass candy, which shatters.",
			"jokers": ["glassblower"],
			"cells": {Vector2i(0, 7): 0, Vector2i(1, 5): 0},
			"glass": [Vector2i(1, 6)],
			"stones": {Vector2i(0, 4): 3},
			"swap": [Vector2i(0, 5), Vector2i(1, 5)],
			"board_state": {"glass_chance": 0.0},
			"expect": {"impacts_min": 1, "shatters_min": 1, "shatters_max": 1},
			"expect_run": {"glassblower_shatters": 1},
		},
		{
			"name": "stone_slam_gravity_flip",
			"about": "Gravity Flip turns gravity right: a 1-hit stone falls sideways into the gap, uncracked, and slams (#482).",
			"try": "Make the highlighted swap: the super turns gravity to the right, the stone beside the match slides 3 cells to the edge and slams into 3 candies.",
			"jokers": ["gravity_flip"],
			"super_shape": BoardMatcher.SHAPE_INTERSECTION,
			"cells": {Vector2i(5, 4): 0, Vector2i(6, 4): "*", Vector2i(7, 5): 0},
			"stones": {Vector2i(4, 4): 1},
			"swap": [Vector2i(7, 4), Vector2i(7, 5)],
			"expect": {"supers_min": 1, "impacts_min": 1, "impact_best_min": 3, "stone_fall_max_min": 3},
		},
		{
			"name": "stone_slam_gravity_shift",
			"about": "On a Gravity Shift round with the arrow left, a stone falls left and slams there (#482).",
			"try": "Make the highlighted swap: the board falls left, the 1-hit stone slides 3 cells to the edge and slams into 3 candies.",
			"jokers": [],
			"boss": Bosses.BOSS_GRAVITY_SHIFT,
			"cells": {Vector2i(1, 4): 0, Vector2i(2, 4): 0, Vector2i(0, 5): 0},
			"stones": {Vector2i(3, 4): 1},
			"swap": [Vector2i(0, 4), Vector2i(0, 5)],
			"board_state": {"pending_gravity": "left"},
			"expect": {"impacts_min": 1, "impact_best_min": 3, "impact_best_max": 3},
		},
		{
			"name": "stone_slam_freeze_frame",
			"about": "Freeze Frame holds the stone up; it falls and slams once the board thaws (#482).",
			"try": "Make the highlighted swap: the super pops with the match, the stone hangs over the gap for a moment, then drops 3 cells and slams.",
			"jokers": ["freeze_frame"],
			"super_shape": BoardMatcher.SHAPE_SQUARE,
			"cells": dig_board.merged({Vector2i(3, 5): "*"}, true),
			"stones": {Vector2i(3, 4): 1},
			"swap": dig_swap,
			"expect": {"supers_min": 1, "impacts_min": 1, "impacts_max": 1, "impact_best_min": 3, "stone_fall_max_max": 3},
			"expect_no_holes": true,
		},
		{
			"name": "stone_slam_spark_touch",
			"about": "A super set off by Spark Touch clears the cells under a stone; it falls and slams (#482).",
			"try": "Make the highlighted swap: no match, but the super clears its column. The stone in it takes 1 hit, drops 5 cells and slams.",
			"jokers": ["column_clearer", "spark_touch"],
			"cells": {Vector2i(3, 4): "*", Vector2i(0, 0): 1, Vector2i(2, 1): 1},
			"stones": {Vector2i(3, 2): 3},
			"swap": touch_swap,
			"expect": {"supers_min": 1, "impacts_min": 1, "impact_best_min": 5, "stone_fall_max_min": 5},
		},
		{
			"name": "stone_breaks",
			"about": "A 1-hit stone next to a match breaks and is gone (#116).",
			"try": "Make the highlighted swap: the 3-match on row 4 pops and the stone under it shatters.",
			"jokers": [],
			"cells": geode_board,
			"stones": {Vector2i(4, 5): 1},
			"swap": swap_row4,
			"expect_stone_count": 0,
		},
		{
			"name": "geode_glass_drop",
			"about": "Geode: a broken stone leaves a glass candy in its cell (#120).",
			"try": "Make the highlighted swap: the stone under the row-4 match breaks and a glass candy appears in its place.",
			"jokers": [],
			"items": ["geode"],
			"cells": geode_board,
			"stones": {Vector2i(4, 5): 1},
			"board_state": {"geode_chance": 1.0, "geode_kind": "glass"},
			"swap": swap_row4,
			"expect": {"geode_glass_min": 1, "geode_glass_max": 1},
			"expect_glass": [Vector2i(4, 5)],
			"expect_seeds": [],
			"expect_stone_count": 0,
		},
		{
			"name": "gold_seam_pay",
			"about": "Gold Seam: a broken stone pays 2 gold (#119).",
			"try": "Make the highlighted swap: the stone under the row-4 match breaks and 2 gold is paid.",
			"jokers": [],
			"items": ["gold_seam"],
			"cells": geode_board,
			"stones": {Vector2i(4, 5): 1},
			"board_state": {"stone_gold_chance": 1.0},
			"swap": swap_row4,
			"expect": {"stone_gold_min": 2, "stone_gold_max": 2},
			"expect_stone_count": 0,
		},
		{
			"name": "quarry_break",
			"about": "Quarry: a broken stone is counted and raises every scored tile (#118).",
			"try": "Make the highlighted swap: the stone under the row-4 match breaks, Quarry counts it, and the points/tile line reads 11.",
			"jokers": ["quarry"],
			"cells": geode_board,
			"stones": {Vector2i(4, 5): 1},
			"swap": swap_row4,
			"expect": {"quarry_stones_min": 1, "quarry_stones_max": 1},
			"expect_stone_count": 0,
		},
		{
			"name": "geode_seed_drop",
			"about": "Geode: a broken stone leaves a common seed in its cell (#120).",
			"try": "Make the highlighted swap: the stone under the row-4 match breaks and a new seed stays in that cell while candies fill it.",
			"jokers": [],
			"items": ["geode"],
			"cells": geode_board,
			"stones": {Vector2i(4, 5): 1},
			"board_state": {"geode_chance": 1.0, "geode_kind": "seed"},
			"swap": swap_row4,
			"expect": {"geode_seeds_min": 1, "geode_seeds_max": 1},
			"expect_seeds": [Vector2i(4, 5)],
			"expect_glass": [],
			"expect_stone_count": 0,
			"expect_no_holes": true,
		},
		{
			"name": "seed_rainfall",
			"about": "Rainfall: two copies, so a new common seed needs 4 waterings instead of 6 (#483).",
			"try": "Make the highlighted swap: the stone breaks and leaves a seed that hatches after 4 matches next to it.",
			"jokers": [],
			"items": ["geode"],
			"upgrades": {Upgrades.UPGRADE_RAINFALL: 2},
			"cells": geode_board,
			"stones": {Vector2i(4, 5): 1},
			"board_state": {"geode_chance": 1.0, "geode_kind": "seed"},
			"swap": swap_row4,
			"expect": {"geode_seeds_min": 1, "geode_seeds_max": 1, "rich_seeds_max": 0},
			"expect_seeds": [Vector2i(4, 5)],
			"expect_seed_timers": {Vector2i(4, 5): 4},
		},
		{
			"name": "seed_rich_soil",
			"about": "Rich Soil: with four copies a planted seed is never common (#483).",
			"try": "Make the highlighted swap: the stone breaks and leaves an uncommon or rare seed.",
			"jokers": [],
			"items": ["geode"],
			"upgrades": {Upgrades.UPGRADE_RICH_SOIL: 4},
			"cells": geode_board,
			"stones": {Vector2i(4, 5): 1},
			"board_state": {"geode_chance": 1.0, "geode_kind": "seed"},
			"swap": swap_row4,
			"expect": {"geode_seeds_min": 1, "geode_seeds_max": 1, "rich_seeds_min": 1, "rich_seeds_max": 1},
			"expect_seeds": [Vector2i(4, 5)],
		},
		{
			"name": "seed_bigger_garden",
			"about": "Bigger Garden: with one copy Sow (chance forced to 100%) plants a fourth seed, and no fifth (#483).",
			"try": "Make the highlighted swap: a fourth seed appears in the match.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_SOW: 1, Upgrades.UPGRADE_BIGGER_GARDEN: 1},
			"cells": plain_match_board,
			"swap": swap_row4,
			"board_state": {"upgrade_chance": 1.0, "seeds": [[0, 0, "rare", 15], [7, 0, "rare", 15], [0, 7, "rare", 15]]},
			"expect": {"upgrade_seeds_min": 1, "upgrade_seeds_max": 1},
		},
		{
			"name": "stone_ignores_far_match",
			"about": "A stone two cells away from a match is untouched (#116).",
			"try": "Make the highlighted swap: the stone does not crack.",
			"jokers": [],
			"cells": plain_match_board,
			"stones": {Vector2i(1, 1): 3},
			"swap": swap_row4,
			"expect_stones": {Vector2i(1, 1): 3},
			"expect_stone_count": 1,
		},
		{
			"name": "freeze_frame_settles",
			"about": "Freeze Frame holds gravity during the chain, then the board settles with no holes (#321).",
			"try": "Make the highlighted swap: the square super fires Freeze Frame, the row pops and the gap stays open while the chain runs out, then the candies fall and refill. The board ends full.",
			"jokers": ["freeze_frame"],
			"super_shape": BoardMatcher.SHAPE_SQUARE,
			"cells": row_clearer_board,
			"swap": swap_row4,
			"expect": {"supers_min": 1},
			"expect_no_holes": true,
		},
		{
			"name": "relay_inactive",
			"about": "Relay with nothing on its left does nothing (#141).",
			"try": "Hover Relay: 'Inactive: needs a joker on both sides'. The swap clears only the super's row. Drag Row Clearer to Relay's left to wire it.",
			"jokers": ["relay", "row_clearer", "area_bomb"],
			"cells": row_clearer_board,
			"swap": swap_row4,
			"expect": {"supers_min": 1, "big_pop_min": 8, "big_pop_max": 12},
		},
		{
			"name": "spark_touch_row",
			"about": "Spark Touch: a swap with no match fires the super from its own cell and costs 1 swap (#149).",
			"try": "Swap the super candy with the candy above it: both go back, the super clears its row, and 1 swap is spent.",
			"jokers": ["row_clearer", "spark_touch"],
			# The two 1s up top leave a spare move, so no deadlock shuffle moves the checked cells.
			"cells": {Vector2i(3, 4): "*", Vector2i(0, 0): 1, Vector2i(2, 1): 1},
			"swap": touch_swap,
			"expect": {"supers_min": 1, "supers_max": 1, "big_pop_min": 8, "swaps_min": 1, "swaps_max": 1,
				"swaps_spent_min": 1, "swaps_spent_max": 1},
			# The candy above went back and fell into row 4; row 4, not row 3, cleared.
			"expect_cells": {Vector2i(3, 4): 3, Vector2i(0, 4): 0},
		},
		{
			"name": "spark_touch_without_joker",
			"about": "The same swap without Spark Touch: Reckless keeps it at 2 swaps and the super does not fire (#149).",
			"try": "Make the highlighted swap: the super only moves up, nothing fires, and 2 swaps are spent.",
			"jokers": ["row_clearer", "reckless"],
			"cells": touch_board,
			"swap": touch_swap,
			"expect": {"supers_max": 0, "big_pop_max": 0, "swaps_spent_min": 2, "swaps_spent_max": 2},
		},
		{
			"name": "spark_touch_over_reckless",
			"about": "Spark Touch with Reckless and an armed Sticky Candy: neither runs; 1 swap (#149).",
			"try": "Make the highlighted swap: the super fires for 1 swap (not Reckless's 2) and Sticky Candy stays armed.",
			"jokers": ["row_clearer", "spark_touch", "reckless"],
			"sticky_armed": true,
			"cells": touch_board,
			"swap": touch_swap,
			"expect": {"supers_min": 1, "big_pop_min": 8, "swaps_spent_min": 1, "swaps_spent_max": 1},
			"expect_run": {"sticky_candy_armed": true},
		},
		{
			"name": "spark_touch_no_match_effects",
			"about": "Spark Touch: the swap made no match, so nothing that needs one fires or is used up (#149).",
			"try": "Make the highlighted swap: only the row clears. No Penny gold, no bolt, no repaint, and First Strike, Apprentice and Joker Wax are all still ready.",
			"jokers": ["row_clearer", "relay", "penny", "streak", "paint", "jelly_farmer", "spark_touch"],
			"items": ["first_strike", "apprentice"],
			"upgrades": {Upgrades.UPGRADE_LIGHTNING: 1, Upgrades.UPGRADE_BLAST: 1},
			"wax": "penny",
			# Drought holds the refill back, so no later cascade (a real match) can
			# fire these and hide what the activation wave did.
			"boss": Bosses.BOSS_WAVE,
			"cells": touch_board,
			"swap": touch_swap,
			"board_state": {"upgrade_chance": 1.0, "wave_threshold": 1000, "jelly": _jelly_flat([Vector2i(0, 4)])},
			"expect": {"supers_min": 1, "cascades_max": 0, "gold_gain_max": 0, "lightning_max": 0, "jelly_farmer_pay_max": 0,
				"paint_repainted_max": 0, "big_pop_min": 8, "big_pop_max": 8, "swaps_spent_min": 1, "swaps_spent_max": 1},
			"expect_run": {"first_strike_used": false, "apprentice_used": false, "wax_joker_id": "penny"},
		},
		{
			"name": "spark_touch_echo",
			"about": "Spark Touch with Echo: the first super activation of the round fires twice (#149).",
			"try": "Make the highlighted swap: the row super activates twice.",
			"jokers": ["row_clearer", "spark_touch"],
			"items": ["echo"],
			"cells": touch_board,
			"swap": touch_swap,
			"expect": {"supers_min": 2, "supers_max": 2, "swaps_spent_min": 1, "swaps_spent_max": 1},
		},
		{
			"name": "spark_touch_sniper",
			"about": "Spark Touch with Sniper: the touched super also sets off the other super on the board (#149).",
			"try": "Make the highlighted swap with the lower super: both supers fire and two rows clear.",
			"jokers": ["row_clearer", "sniper", "spark_touch"],
			"cells": {Vector2i(3, 4): "*", Vector2i(6, 1): "*"},
			"swap": touch_swap,
			"expect": {"supers_min": 2, "big_pop_min": 16, "swaps_spent_min": 1, "swaps_spent_max": 1},
		},
		{
			"name": "spark_touch_diagonal_two_supers",
			"about": "Spark Touch with Diagonal Hop: a diagonal swap of two supers fires both (#149).",
			"try": "Swap the two diagonal supers: both fire, for 1 swap.",
			"jokers": ["row_clearer", "diagonal_hop", "spark_touch"],
			"cells": {Vector2i(3, 4): "*", Vector2i(4, 3): "*"},
			"swap": [Vector2i(3, 4), Vector2i(4, 3)],
			"expect": {"supers_min": 2, "big_pop_min": 16, "swaps_spent_min": 1, "swaps_spent_max": 1},
		},
		{
			"name": "spark_touch_long_reach",
			"about": "Spark Touch ignores swaps two apart: Long Reach with Reckless keeps the old cost (#149).",
			"try": "Make the highlighted 2-space swap: nothing fires and Reckless charges 2 swaps.",
			"jokers": ["row_clearer", "long_reach", "reckless", "spark_touch"],
			"cells": touch_board,
			"swap": [Vector2i(3, 4), Vector2i(3, 2)],
			"expect": {"supers_max": 0, "swaps_spent_min": 2, "swaps_spent_max": 2},
		},
		{
			"name": "minefield_two_blasts",
			"about": "Minefield: two bombs run out on the same swap; the first blast drops the second bomb, which still explodes where it landed (#390).",
			"try": "Swap the highlighted candies: both bombs go off one after the other, 3 swaps lost each, and no bomb is left.",
			"boss": Bosses.BOSS_BOMB_TILES,
			"cells": MINEFIELD_CELLS,
			"bombs": {Vector2i(1, 4): 1, Vector2i(2, 1): 1},
			"swap": [Vector2i(7, 5), Vector2i(6, 5)],
			"expect": {"swaps_spent_min": 7, "swaps_spent_max": 7},
			"expect_bombs": {},
			"expect_no_holes": true,
		},
		{
			"name": "minefield_shared_blast",
			"about": "Minefield: two bombs side by side run out together; one blast takes both, and each still costs 3 swaps (#390).",
			"try": "Swap the highlighted candies: one explosion clears both bombs and 6 swaps are lost.",
			"boss": Bosses.BOSS_BOMB_TILES,
			"cells": MINEFIELD_CELLS,
			"bombs": {Vector2i(1, 2): 1, Vector2i(2, 2): 1, Vector2i(3, 0): 4},
			"swap": [Vector2i(7, 5), Vector2i(6, 5)],
			"expect": {"swaps_spent_min": 7, "swaps_spent_max": 7},
			"expect_bombs": {Vector2i(3, 0): 3},
			"expect_no_holes": true,
		},
		{
			"name": "minefield_blast_no_ready_match",
			"about": "Minefield: candies dropped by a blast never settle as a finished match (#408).",
			"try": "Swap the highlighted candies: the bomb explodes and the candies above it fall. No three in a row is left sitting on the board.",
			"boss": Bosses.BOSS_BOMB_TILES,
			# The blast drops the two 3s of row 1 next to the 3 at (5, 4).
			"cells": MINEFIELD_CELLS.merged({Vector2i(3, 1): 3, Vector2i(4, 1): 3, Vector2i(5, 4): 3}),
			"bombs": {Vector2i(3, 3): 1, Vector2i(0, 0): 4},
			"swap": [Vector2i(7, 5), Vector2i(6, 5)],
			"expect": {"swaps_spent_min": 4, "swaps_spent_max": 4, "big_pop_max": 4},
			"expect_bombs": {Vector2i(0, 0): 3},
			"expect_no_holes": true,
		},
		{
			"name": "minefield_defuse_no_ready_match",
			"about": "Minefield: candies that fall when a bomb is pushed into the defuse zone never settle as a finished match (#458).",
			"try": "Swap the bomb down into the green zone: it is defused and the candies above it fall. No three in a row is left sitting on the board.",
			"boss": Bosses.BOSS_BOMB_TILES,
			# The 3 above the bomb drops next to the two 3s of row 4.
			"cells": MINEFIELD_CELLS.merged({Vector2i(4, 4): 3, Vector2i(5, 4): 3}),
			"bombs": {Vector2i(3, 4): 4, Vector2i(0, 0): 4},
			"swap": [Vector2i(3, 4), Vector2i(3, 5)],
			"expect": {"swaps_spent_min": 1, "swaps_spent_max": 1, "big_pop_max": 0},
			"expect_bombs": {Vector2i(0, 0): 3},
			"expect_no_holes": true,
		},
		{
			"name": "seed_hatch_gold",
			"about": "Seeds: a finished common seed says what it gave (#391).",
			"try": "Make the highlighted swap: the seed above the match hatches and '+5' with the coin shows over it and in the hint.",
			"jokers": [],
			"cells": paint_board,   # the spare move keeps a shuffle from replacing the hint
			"board_state": {"seed_hatch": "gold", "seeds": [[3, 3, "common", 1]]},
			"swap": swap_row4,
			"expect": {"big_pop_min": 3, "gold_gain_min": 5, "gold_gain_max": 5},
			"expect_seeds": [],
		},
		{
			"name": "seed_harvest",
			"about": "Harvest: two seeds hatch in one wave for 50 and 60 points, part of that wave's score (#483).",
			"try": "Make the highlighted swap: both seeds above the match hatch, and their points show next to the reward.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_HARVEST: 1},
			"cells": paint_board,
			"board_state": {"seed_hatch": "gold", "seeds": [[3, 3, "common", 1], [5, 3, "common", 1]]},
			"swap": swap_row4,
			"expect": {"harvest_points_min": 110, "harvest_points_max": 110, "seeds_hatched_min": 2, "seeds_hatched_max": 2, "best_wave_min": 140, "best_wave_max": 140, "best_cascade_min": 140},
			"expect_seeds": [],
		},
		{
			"name": "seed_harvest_bomb",
			"about": "Harvest: a bomb's blast neither waters a seed nor scores one (#483).",
			"try": "Swap the highlighted candies: the bombs go off and the seed next to them is still there.",
			"boss": Bosses.BOSS_BOMB_TILES,
			"upgrades": {Upgrades.UPGRADE_HARVEST: 1},
			"cells": MINEFIELD_CELLS,
			"bombs": {Vector2i(1, 4): 1, Vector2i(2, 1): 1},
			"board_state": {"seeds": [[1, 5, "common", 1]]},
			"swap": [Vector2i(7, 5), Vector2i(6, 5)],
			"expect": {"harvest_points_max": 0, "seeds_hatched_max": 0},
			"expect_seeds": [Vector2i(1, 5)],
		},
		{
			"name": "seed_perennials",
			"about": "Perennials: last round's seeds are back with their growth, and the match waters one of them (#483).",
			"try": "Look at the board before swapping: two seeds are already growing. The swap grows the one above the match.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_PERENNIALS: 1},
			"garden": [[3, 3, "common", 2], [0, 7, "rare", 9]],
			"round_start": true,
			"cells": paint_board,
			"swap": swap_row4,
			"expect": {"garden_kept_min": 2, "garden_kept_max": 2, "seeds_left_min": 2, "seeds_left_max": 2},
			"expect_seeds": [Vector2i(3, 3), Vector2i(0, 7)],
			"expect_seed_timers": {Vector2i(3, 3): 3, Vector2i(0, 7): 6},
		},
		{
			"name": "seed_seedbed",
			"about": "Seedbed x2: the round starts with 2 seeds (#483).",
			"try": "Look at the board before swapping: 2 seeds in random cells.",
			"jokers": [],
			"upgrades": {Upgrades.UPGRADE_SEEDBED: 2},
			"round_start": true,
			"cells": paint_board,
			"swap": swap_row4,
			"expect": {"seedbed_seeds_min": 2, "seedbed_seeds_max": 2, "seeds_left_min": 2, "seeds_left_max": 2},
		},
		{
			"name": "seed_blast_keeps_new_super",
			"about": "Seeds: a seed explosion spares the super candy the same match makes (#476).",
			"try": "Make the highlighted swap: the seed above the match explodes and the new super candy is still there.",
			"jokers": ["row_clearer"],
			"boss": Bosses.BOSS_WAVE,   # no refill, so nothing matches the super away
			"cells": seed_blast_board,
			"board_state": {"seed_hatch": "explosion_small", "seeds": [[4, 3, "common", 1]]},
			"swap": [Vector2i(3, 4), Vector2i(3, 5)],
			"expect": {"long_min": 1, "supers_max": 0, "cascades_max": 0},
			"expect_seeds": [],
			"expect_super_count": 1,
		},
		{
			"name": "seed_blast_keeps_spark",
			"about": "Seeds: a seed explosion spares the wildcard Spark leaves in the same match (#476).",
			"try": "Make the highlighted swap: the seed above the match explodes and the new rainbow wildcard is still there.",
			"jokers": [],
			"boss": Bosses.BOSS_WAVE,   # no refill, so nothing matches the wildcard away
			"upgrades": {Upgrades.UPGRADE_SPARK: 9},
			"cells": plain_match_board.merged({Vector2i(5, 1): 4}),   # its own 1 would fall into a match
			"board_state": {"seed_hatch": "explosion_small", "seeds": [[4, 3, "common", 1]], "spark_count": 3},
			"swap": swap_row4,
			"expect": {"sparks_min": 1, "sparks_max": 1, "cascades_max": 0},
			"expect_seeds": [],
			"expect_wildcard_count": 1,
		},
		{
			"name": "seed_growth_stages",
			"about": "Seeds: the four growth icons in all three rarities, over the candies (#391).",
			"try": "Look at rows 4, 6 and 8 (common, uncommon, rare): seed, shoot, sprout, bud from left to right.",
			"jokers": [],
			"cells": growth_board,
			"board_state": {"seeds": growth_seeds},
			"swap": [Vector2i(5, 0), Vector2i(5, 1)],
			"expect": {"big_pop_min": 3},
			"expect_seeds": growth_cells,
		},
		{
			"name": "seed_hatch_joker",
			"about": "Seeds: a rare seed hatches a joker, shown on the board and in the joker row (#391).",
			"try": "Make the highlighted swap: the joker's name shows over the seed and in the hint, and it takes the first joker slot.",
			"jokers": [],
			"cells": paint_board,   # the spare move keeps a shuffle from replacing the hint
			"board_state": {"seed_hatch": "joker", "seeds": [[4, 3, "rare", 1]]},
			"swap": swap_row4,
			"expect": {"big_pop_min": 3},
			"expect_seeds": [],
			"expect_no_holes": true,
		},
	]


# A match waiting in column 6, clear of the bombs in columns 0 to 3 (#390).
const MINEFIELD_CELLS: Dictionary = {Vector2i(6, 6): 2, Vector2i(7, 5): 2}


# Flat column-major jelly array (Board.serialize order) with 1 layer on `cells`.
static func _jelly_flat(cells: Array) -> Array:
	var flat: Array = []
	for x in range(8):
		for y in range(8):
			flat.append(1 if cells.has(Vector2i(x, y)) else 0)
	return flat


static func by_name(name: String) -> Dictionary:
	for sc in all():
		if sc.name == name:
			return sc
	return {}


static func names() -> PackedStringArray:
	var out: PackedStringArray = []
	for sc in all():
		out.append(sc.name)
	return out


# Set RunData up for the scenario: a fresh run with its jokers, items and Polish.
static func apply_setup(sc: Dictionary) -> void:
	RunData.start_new_run()
	RunData.gold = int(sc.get("gold", DEFAULT_GOLD))
	set_round(int(sc.get("round", 1)))
	RunData.clear_saved_round_state()
	var jokers: Array = sc.get("jokers", [])
	var colors: Array = sc.get("joker_colors", [])
	for i in range(jokers.size()):
		if not RunData.has_joker_slot_available():
			RunData.bonus_joker_slots += 1
		RunData.add_joker(jokers[i], {}, int(colors[i]) if i < colors.size() else -1)
	for id in sc.get("items", []):
		if not RunData.apply_purchase(Items.by_id(id)):
			push_warning("[Scenarios] item '%s' did not apply" % id)
	var ups: Dictionary = sc.get("upgrades", {})
	for id in ups.keys():
		if Upgrades.by_id(id).is_empty():
			push_warning("[Scenarios] unknown upgrade '%s' skipped" % id)
			continue
		for _i in range(int(ups[id])):
			RunData.add_upgrade(id)
	var color_copies: Dictionary = sc.get("color_copies", {})
	for color in color_copies.keys():
		for _i in range(int(color_copies[color])):
			RunData.add_upgrade(Upgrades.UPGRADE_COLOR_STARTER, int(color))
	RunData.garden = Array(sc.get("garden", [])).duplicate(true)
	var ch: Dictionary = sc.get("challenge", {})
	if not ch.is_empty():
		RunData.pending_challenge_type = str(ch["type"])
		RunData.pending_challenge_tier = int(ch["tier"])


# Jump a fresh run to round `n`. start_new_run() rolled ante 1's boss and
# voucher, so re-roll both for the new ante (this also lets endless-only bosses
# appear past ante 8).
static func set_round(n: int) -> void:
	RunData.round_number = maxi(1, n)
	if RunData.get_ante() > 1:
		RunData._roll_boss()
		RunData._roll_ante_voucher()


# Round-scoped state, applied AFTER Main._ready (which clears round flags such
# as Joker Polish at a fresh round's start): Polish, the round's boss and an armed Gravity Wedge.
static func apply_round_state(sc: Dictionary) -> void:
	RunData.polished_joker_id = str(sc.get("polish", ""))
	if sc.has("boss"):
		RunData.current_boss_id = str(sc.boss)
	if sc.has("blackout_color"):
		RunData.blackout_color = int(sc.blackout_color)
	if sc.get("wedge_armed", false):
		RunData.gravity_wedge_armed = true
	if sc.has("wax"):
		RunData.wax_joker_id = str(sc.wax)
	if sc.get("sticky_armed", false):
		RunData.sticky_candy_armed = true
	if sc.has("challenge_progress"):
		RunData.raise_win_progress(str(sc.challenge.type), int(sc.challenge_progress))


# Fresh-round start hooks that Main ran before the scenario laid its own board
# over the round (key `round_start`, #189): run them again on the scenario board.
static func apply_round_start(sc: Dictionary, board: Node) -> void:
	if sc.get("round_start", false):
		board.charge_round_start()
		board.bedrock_round_start()
		board.spawn_seed_tiles()
		board.place_starting_supers(RunData.active_jokers())
		board.super_starter_round_start()
		board.glassworks_round_start()


# The board in Board.deserialize() format. Call after apply_setup, so supers
# pick up the scenario's jokers.
static func board_data(sc: Dictionary) -> Dictionary:
	var shape: String = str(sc.get("super_shape", BoardMatcher.SHAPE_4))
	var category: String = BoardMatcher.shape_to_joker_category(shape)
	var effect_ids: Array = []
	for j in RunData.get_jokers_for_shape(category):
		effect_ids.append(j.id)
	var cells: Dictionary = sc.get("cells", {})
	var charged: Array = sc.get("charged", [])
	var glass: Array = sc.get("glass", [])
	var viruses: Array = sc.get("viruses", [])
	var stones: Dictionary = sc.get("stones", {})
	var bombs: Dictionary = sc.get("bombs", {})
	var frozen: Dictionary = sc.get("frozen", {})
	var grid: Array = []
	for x in range(8):
		var col: Array = []
		for y in range(8):
			var v = cells.get(Vector2i(x, y), base_color(x, y))
			if typeof(v) == TYPE_STRING and v == "*":
				col.append({"t": base_color(x, y), "su": true, "st": shape, "ef": effect_ids.duplicate()})
			else:
				col.append({"t": int(v)})
			if charged.has(Vector2i(x, y)):
				(col.back() as Dictionary)["ch"] = true
			if glass.has(Vector2i(x, y)):
				(col.back() as Dictionary)["gl"] = true
			if viruses.has(Vector2i(x, y)):
				(col.back() as Dictionary)["vi"] = true
			if stones.has(Vector2i(x, y)):
				(col.back() as Dictionary)["sn"] = int(stones[Vector2i(x, y)])
				(col.back() as Dictionary)["sm"] = int(stones[Vector2i(x, y)])
			if bombs.has(Vector2i(x, y)):
				(col.back() as Dictionary)["bm"] = true
				(col.back() as Dictionary)["bt"] = int(bombs[Vector2i(x, y)])
			if frozen.has(Vector2i(x, y)):
				(col.back() as Dictionary)["fz"] = int(frozen[Vector2i(x, y)])
		grid.append(col)
	var data: Dictionary = {"grid": grid, "jelly": []}
	data.merge(sc.get("board_state", {}), true)
	return data

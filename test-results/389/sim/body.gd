extends RefCounted
const PLAIN := [
	{"jokers": [], "items": [], "up": {}},
	{"jokers": ["ground_floor","edge_case"], "items": ["cascade_bonus","spice_up","first_strike"], "up": {}},
	{"jokers": ["ground_floor","edge_case","hot_cells","jelly_farmer"], "items": ["cascade_bonus","spice_up","first_strike","sweet_spot","global_boost"], "up": {}},
	{"jokers": ["ground_floor","edge_case","hot_cells","jelly_farmer","connoisseur"], "items": ["cascade_bonus","cascade_bonus","spice_up","first_strike","sweet_spot","global_boost"], "up": {"searing":1}},
	{"jokers": ["ground_floor","edge_case","hot_cells","jelly_farmer","connoisseur"], "items": ["cascade_bonus","cascade_bonus","cascade_bonus","spice_up","spice_up","first_strike","sweet_spot","sweet_spot","global_boost","global_boost"], "up": {"searing":2,"hotter":1}},
	{"jokers": ["ground_floor","edge_case","hot_cells","jelly_farmer","connoisseur"], "items": ["cascade_bonus","cascade_bonus","cascade_bonus","cascade_bonus","spice_up","spice_up","first_strike","sweet_spot","sweet_spot","sweet_spot","global_boost","global_boost","compound_sweetness"], "up": {"searing":3,"hotter":2,"quicker":1}},
	{"jokers": ["ground_floor","edge_case","hot_cells","jelly_farmer","connoisseur"], "items": ["cascade_bonus","cascade_bonus","cascade_bonus","cascade_bonus","cascade_bonus","spice_up","spice_up","spice_up","first_strike","sweet_spot","sweet_spot","sweet_spot","global_boost","global_boost","compound_sweetness","compound_sweetness"], "up": {"searing":4,"hotter":3,"quicker":2,"blast":2}},
]
const LIGHT := [
	{"jokers": [], "items": [], "up": {"lightning":1}},
	{"jokers": ["charger"], "items": [], "up": {"lightning":2,"chain_length":1}},
	{"jokers": ["charger"], "items": ["cascade_bonus"], "up": {"lightning":3,"chain_length":1,"fork":1}},
	{"jokers": ["charger","connoisseur"], "items": ["cascade_bonus","cascade_bonus"], "up": {"lightning":3,"chain_length":2,"fork":1,"charge_rate":1}},
	{"jokers": ["charger","connoisseur","ground_floor"], "items": ["cascade_bonus","cascade_bonus","spice_up"], "up": {"lightning":4,"chain_length":2,"fork":2,"charge_rate":1}},
	{"jokers": ["charger","connoisseur","ground_floor","edge_case"], "items": ["cascade_bonus","cascade_bonus","cascade_bonus","spice_up","spice_up","sweet_spot"], "up": {"lightning":4,"chain_length":3,"fork":2,"charge_rate":2}},
	{"jokers": ["charger","charger","connoisseur","ground_floor","edge_case"], "items": ["cascade_bonus","cascade_bonus","cascade_bonus","cascade_bonus","spice_up","spice_up","sweet_spot","sweet_spot"], "up": {"lightning":5,"chain_length":3,"fork":3,"charge_rate":2}},
]
const TYPES := ["collect_color","cotton_candy","jelly","cascade_chain","super_activation","long_match","rainbow","big_pop","cascade_score","wave_score"]
# args: games-per-cell, build kind (plain|light), optional comma list of types.
# Random bot, except for collect_color, cotton_candy and jelly, where it takes the
# swap whose first match reaches the most goal cells (a player aims).
func run(tree: SceneTree) -> void:
	PlaytestBoot.no_save = true
	var args = OS.get_cmdline_user_args()
	var n: int = int(args[0])
	var kind: String = args[1]
	seed(389)
	for a in range(7):
		var cfg: Dictionary = (PLAIN if kind == "plain" else LIGHT)[a]
		for type in (args[2].split(",") if args.size() > 2 else TYPES):
			for t in range(n):
				var sc := {"round": [1,4,7,10,13,16,22][a] + (t % 2), "gold": 0, "jokers": cfg.jokers, "items": cfg.items, "upgrades": cfg.up}
				Scenarios.apply_setup(sc)
				RunData.animation_speed_multiplier = 0.001
				RunData.pending_challenge_type = type
				RunData.pending_challenge_tier = 3
				var main = load("res://scenes/Main.tscn").instantiate()
				tree.root.add_child(main)
				while main._joker_hud == null: await tree.process_frame
				for _i in 3: await tree.process_frame
				main.target_score = 1 << 40
				var board = main.board
				if RunData.challenge_type != type:
					main.free()
					continue
				var new_target: int = RunData.win_target(type)
				var old_target: int = RunData.compute_target_for(type)
				var spent: int = 0
				var guard: int = 0
				while spent < 16 and guard < 40:
					guard += 1
					while board.busy: await tree.process_frame
					RunData.moves_remaining = 10
					var mv: Array = _pick(board, type)
					if mv.is_empty():
						await tree.process_frame
						continue
					await board._try_swap(mv[0], mv[1])
					while board.busy: await tree.process_frame
					spent += 10 - RunData.moves_remaining
				var progress: int = _progress(type)
				print("C|%s|%d|%s|%d|%d|%d" % [kind, [1,2,3,4,5,6,8][a], type, progress, old_target, new_target])
				main.free()
				await tree.process_frame
func _progress(type: String) -> int:
	if type == "rainbow":
		var counts: Dictionary = RunData.win_state.get(type, {}).get("counts", {})
		var low: int = 1 << 30
		for c in range(6): low = mini(low, int(counts.get(c, 0)))
		return low
	return RunData.win_progress(type)
func _pick(board, type: String) -> Array:
	var opts: Array = []
	var best: Array = []
	var best_value: int = 0
	for x in range(8):
		for y in range(8):
			for d in [Vector2i(1,0), Vector2i(0,1)]:
				var p := Vector2i(x, y)
				var q: Vector2i = p + d
				if q.x > 7 or q.y > 7: continue
				if not BoardMatcher._is_matchable(board.grid[p.x][p.y]) or not BoardMatcher._is_matchable(board.grid[q.x][q.y]): continue
				if BoardMatcher._better_swap({}, board.grid, p, q, false).is_empty(): continue
				opts.append([p, q])
				var value: int = _value(board, type, p, q)
				if value > best_value:
					best_value = value
					best = [[p, q]]
				elif value == best_value and value > 0:
					best.append([p, q])
	if not best.is_empty(): return best[randi() % best.size()]
	return [] if opts.is_empty() else opts[randi() % opts.size()]
# Goal cells reached by the runs this swap makes (before any cascade).
func _value(board, type: String, p: Vector2i, q: Vector2i) -> int:
	if type != "collect_color" and type != "cotton_candy" and type != "jelly": return 0
	var kinds: Array = []
	for x in range(8):
		var col: Array = []
		for y in range(8):
			var t = board.grid[x][y]
			col.append(int(t.type) if t != null and BoardMatcher._is_matchable(t) else -1 - x * 8 - y)
		kinds.append(col)
	var keep: int = kinds[p.x][p.y]
	kinds[p.x][p.y] = kinds[q.x][q.y]
	kinds[q.x][q.y] = keep
	var matched: Dictionary = {}
	for c in [p, q]:
		for d in [Vector2i(1,0), Vector2i(0,1)]:
			var run: Array = [c]
			for sign in [1, -1]:
				var n: Vector2i = c + d * sign
				while n.x >= 0 and n.y >= 0 and n.x < 8 and n.y < 8 and kinds[n.x][n.y] == kinds[c.x][c.y]:
					run.append(n)
					n += d * sign
			if run.size() >= 3:
				for cell in run: matched[cell] = true
	var goal: Dictionary = {}
	for cell in matched:
		if type == "collect_color" and kinds[cell.x][cell.y] == RunData.win_color(): goal[cell] = true
		elif type == "jelly" and board.jelly_grid[cell.x][cell.y] > 0: goal[cell] = true
		elif type == "cotton_candy":
			for d in [Vector2i(1,0), Vector2i(-1,0), Vector2i(0,1), Vector2i(0,-1)]:
				var n: Vector2i = cell + d
				if n.x >= 0 and n.y >= 0 and n.x < 8 and n.y < 8 and board.grid[n.x][n.y] != null and board.grid[n.x][n.y].is_cotton_candy: goal[n] = true
	return goal.size()

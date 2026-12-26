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
func run(tree: SceneTree) -> void:
	PlaytestBoot.no_save = true
	var n: int = 25
	var swaps: int = 20
	var args = OS.get_cmdline_user_args()
	if args.size() > 0: n = int(args[0])
	seed(388)
	for bot in [args[1]]:
		for kind in [args[2]]:
			for a in range(7):
				var cfg: Dictionary = (PLAIN if kind == "plain" else LIGHT)[a]
				for t in range(n):
					var sc := {"round": [1,4,7,10,13,16,22][a], "gold": 0, "jokers": cfg.jokers, "items": cfg.items, "upgrades": cfg.up}
					Scenarios.apply_setup(sc)
					RunData.animation_speed_multiplier = 0.001
					var main = load("res://scenes/Main.tscn").instantiate()
					tree.root.add_child(main)
					while main._joker_hud == null: await tree.process_frame
					for _i in 3: await tree.process_frame
					main.target_score = 1 << 40
					var board = main.board
					var out: Array = []
					var spent: int = 0
					var guard: int = 0
					while spent < swaps and guard < 40:
						guard += 1
						while board.busy: await tree.process_frame
						RunData.moves_remaining = 10
						var mv: Array = _pick(board, bot)
						if mv.is_empty():
							await tree.process_frame
							continue
						await board._try_swap(mv[0], mv[1])
						while board.busy: await tree.process_frame
						spent += 10 - RunData.moves_remaining
						out.append([spent, board.score])
					print("R|%s|%s|%d|%s" % [bot, kind, [1,2,3,4,5,6,8][a], JSON.stringify(out)])
					main.free()
					await tree.process_frame
func _pick(board, bot: String) -> Array:
	if bot == "greedy":
		var m: Dictionary = BoardMatcher.find_best_swap(board.grid, false)
		return [] if m.is_empty() else [m.a, m.b]
	var opts: Array = []
	for x in range(8):
		for y in range(8):
			for d in [Vector2i(1,0), Vector2i(0,1)]:
				var p := Vector2i(x, y)
				var q: Vector2i = p + d
				if q.x > 7 or q.y > 7: continue
				if not BoardMatcher._is_matchable(board.grid[p.x][p.y]) or not BoardMatcher._is_matchable(board.grid[q.x][q.y]): continue
				if not BoardMatcher._better_swap({}, board.grid, p, q, false).is_empty(): opts.append([p, q])
	return [] if opts.is_empty() else opts[randi() % opts.size()]

extends RefCounted
## Body of tools/scenario_runner.gd (see that file for usage). Loaded at
## runtime: autoload names such as RunData are not compile-time identifiers
## while a -s script itself compiles, so nothing here can be a static
## dependency of the entry script.

const SEED: int = 20261208
const SETTLE_FRAME_LIMIT: int = 2000

var tree: SceneTree
var _passed: int = 0
var _failed: int = 0
var last_detail: String = ""   # score and key stats of the last scenario run, for the log


func _init(t: SceneTree) -> void:
	tree = t


# Scenario names from the args, or [] after printing why (bad or missing args).
func _wanted_names() -> PackedStringArray:
	var known: PackedStringArray = Scenarios.names()
	var out: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a == "--all":
			out = known
		elif a == "--list":
			for n in known:
				print("%s  %s" % [n, Scenarios.by_name(n).about])
			return PackedStringArray()
		elif a.begins_with("--scenario=") or a.begins_with("--scenarios="):
			for n in a.get_slice("=", 1).split(",", false):
				out.append(n.strip_edges())
		else:
			printerr("SCENARIO: unknown argument '%s'" % a)
			return PackedStringArray()
	if out.is_empty():
		printerr("SCENARIO: pass --all, --scenario=<name>, --scenarios=<a,b> or --list (known: %s)" % ", ".join(known))
		return out
	for n in out:
		if not known.has(n):
			printerr("SCENARIO: unknown scenario '%s' (known: %s)" % [n, ", ".join(known)])
			return PackedStringArray()
	return out


func _run_one(sc: Dictionary) -> Array[String]:
	var fails: Array[String] = []
	seed(SEED)
	Scenarios.apply_setup(sc)
	RunData.animation_speed_multiplier = 0.01   # tweens finish almost at once
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	var board: Board = main.board
	# Let Main and Board finish starting up: the board must be idle for a few
	# frames in a row before the scenario lays its own board over it.
	var idle: int = 0
	var waited: int = 0
	while idle < 5 and waited < SETTLE_FRAME_LIMIT:
		await tree.process_frame
		waited += 1
		idle = idle + 1 if not board.busy else 0
	# Without a `target`, the round must never end mid-scenario: _end_round files
	# round_stats.cur into history and resets it, so the checks would read zeros.
	# With one, the scenario plays to round end and its stats are read back from
	# that round's history entry.
	var ends_round: bool = sc.has("target")
	main.target_score = int(sc.target) if ends_round else 1 << 30
	Scenarios.apply_round_state(sc)   # after Main._ready, which clears round flags
	var data: Dictionary = Scenarios.board_data(sc)
	board.deserialize(data)
	await tree.process_frame
	if not BoardMatcher.find_all_matches(board.grid, false).is_empty():
		fails.append("the board already has a match before the swap; fix the scenario's cells")
	# The layout must still be ours right before the swap (#254: a CI run once
	# saw the swap do nothing at all; this tells us if something re-dealt it).
	var changed: Array = _changed_cells(board, data)
	if not changed.is_empty():
		fails.append("the board changed after the scenario laid it out, at %s" % str(changed.slice(0, 6)))
	RunData.round_stats["cur"] = RunData.stats_new()   # count only what the swap does
	Scenarios.apply_round_start(sc, board)   # after the reset, so its stats count
	var hist_before: int = (RunData.round_stats.get("hist", []) as Array).size()
	var gold_before: int = RunData.gold
	var swap: Array = sc.get("swap", [])
	if swap.size() != 2:
		fails.append("scenario has no swap")
	else:
		# Re-seed at the swap: something draws random numbers every frame, so
		# refills drifted with how many frames startup took.
		seed(SEED)
		await board._try_swap(swap[0], swap[1])
		var frames: int = 0
		while board.busy and frames < SETTLE_FRAME_LIMIT:
			await tree.process_frame
			frames += 1
		if board.busy:
			fails.append("the board never settled after the swap")
		if ends_round:
			var waited_end: int = 0
			while not main.round_over and waited_end < SETTLE_FRAME_LIMIT:
				await tree.process_frame
				waited_end += 1
			for i in range(5):
				await tree.process_frame   # let _end_round finish paying out
	var hist: Array = RunData.round_stats.get("hist", [])
	var stats: Dictionary = RunData.round_stats.get("cur", {})
	if ends_round:
		if hist.size() == hist_before or not main.round_over:
			fails.append("the round should have ended (target %d) but didn't" % int(sc.target))
		else:
			stats = hist.back()
	elif hist.size() != hist_before:
		fails.append("the round ended during the scenario, so its stats were reset; keep the target unreachable")
	stats = stats.duplicate()
	# Total gold change over the scenario (swap effects, Cash Cascade, and with a
	# target the whole round-end payout, interest included), not just one source.
	stats["gold_gain"] = RunData.gold - gold_before
	last_detail = "score %d, big_pop %d, supers %d, swaps %d, gold_gain %d" % [board.score, int(stats.get("big_pop", 0)),
			int(stats.get("supers", 0)), int(stats.get("swaps", 0)), int(stats.gold_gain)]
	if int(stats.get("swaps", 0)) == 0 and swap.size() == 2:
		fails.append("the swap never committed (no match after swapping %s and %s)" % [swap[0], swap[1]])
	var expect: Dictionary = sc.get("expect", {})
	for key in expect.keys():
		var limit: int = int(expect[key])
		var stat: String = key.trim_suffix("_min").trim_suffix("_max")
		var got: int = int(stats.get(stat, 0))
		if key.ends_with("_min") and got < limit:
			fails.append("%s: got %d, want at least %d" % [stat, got, limit])
		elif key.ends_with("_max") and got > limit:
			fails.append("%s: got %d, want at most %d" % [stat, got, limit])
	# Stones (#116): hit points at named cells, and how many remain.
	var want_stones: Dictionary = sc.get("expect_stones", {})
	for cell in want_stones.keys():
		var st = board.grid[cell.x][cell.y]
		var got_hp: int = (st as Tile).stone_hp if st != null and (st as Tile).is_stone else 0
		if got_hp != int(want_stones[cell]):
			fails.append("stone at %s: has %d hit points, want %d" % [str(cell), got_hp, int(want_stones[cell])])
	if sc.has("expect_stone_count") and board.count_stones() != int(sc.expect_stone_count):
		fails.append("stones left: %d, want %d" % [board.count_stones(), int(sc.expect_stone_count)])
	if sc.get("expect_no_holes", false):
		var holes: int = 0
		for gx in range(board.GRID_WIDTH):
			for gy in range(board.GRID_HEIGHT):
				if board.grid[gx][gy] == null:
					holes += 1
		if holes > 0:
			fails.append("the settled board has %d empty cells" % holes)
	main.queue_free()
	await tree.process_frame
	return fails


# Runs the scenarios named on the command line; returns the exit code.
func run() -> int:
	var names: PackedStringArray = _wanted_names()
	if names.is_empty():
		return 2
	PlaytestBoot.no_save = true
	for name in names:
		var sc: Dictionary = Scenarios.by_name(name)
		var fails: Array[String] = await _run_one(sc)
		if fails.is_empty():
			_passed += 1
			print("PASS  %s  (%s)" % [name, last_detail])
		else:
			_failed += 1
			print("FAIL  %s  (%s)" % [name, last_detail])
			for f in fails:
				print("      - %s" % f)
	print("%d passed, %d failed, %d total" % [_passed, _failed, _passed + _failed])
	return 1 if _failed > 0 else 0


# Cells whose tile no longer matches the laid-out data (type, super or charged flag).
func _changed_cells(board: Board, data: Dictionary) -> Array:
	var out: Array = []
	var grid_data: Array = data.get("grid", [])
	for x in range(grid_data.size()):
		for y in range((grid_data[x] as Array).size()):
			var want: Dictionary = grid_data[x][y]
			var t = board.grid[x][y]
			if t == null or (t as Tile).type != int(want.get("t", -1)) or (t as Tile).is_super != bool(want.get("su", false)) \
				or (t as Tile).is_charged != bool(want.get("ch", false)):
				out.append(Vector2i(x, y))
	return out

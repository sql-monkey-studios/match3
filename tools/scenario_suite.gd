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
	for i in range(3):
		await tree.process_frame
	var board: Board = main.board
	Scenarios.apply_round_state(sc)   # after Main._ready, which clears round flags
	board.deserialize(Scenarios.board_data(sc))
	if not BoardMatcher.find_all_matches(board.grid, false).is_empty():
		fails.append("the board already has a match before the swap; fix the scenario's cells")
	RunData.round_stats["cur"] = RunData.stats_new()   # count only what the swap does
	var swap: Array = sc.get("swap", [])
	if swap.size() != 2:
		fails.append("scenario has no swap")
	else:
		await board._try_swap(swap[0], swap[1])
		var frames: int = 0
		while board.busy and frames < SETTLE_FRAME_LIMIT:
			await tree.process_frame
			frames += 1
		if board.busy:
			fails.append("the board never settled after the swap")
	var stats: Dictionary = RunData.round_stats.get("cur", {})
	var expect: Dictionary = sc.get("expect", {})
	for key in expect.keys():
		var limit: int = int(expect[key])
		var stat: String = key.trim_suffix("_min").trim_suffix("_max")
		var got: int = int(stats.get(stat, 0))
		if key.ends_with("_min") and got < limit:
			fails.append("%s: got %d, want at least %d" % [stat, got, limit])
		elif key.ends_with("_max") and got > limit:
			fails.append("%s: got %d, want at most %d" % [stat, got, limit])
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
			print("PASS  %s" % name)
		else:
			_failed += 1
			print("FAIL  %s" % name)
			for f in fails:
				print("      - %s" % f)
	print("%d passed, %d failed, %d total" % [_passed, _failed, _passed + _failed])
	return 1 if _failed > 0 else 0

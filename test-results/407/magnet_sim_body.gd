extends RefCounted

# See magnet_sim.gd. A greedy player (BoardMatcher.find_best_swap: the swap that
# matches the most cells now) plays whole rounds, until the swaps run out, on the
# real Main scene. Within a config every loadout plays the same seeds, so seed n
# starts on the same board for each and the per-seed differences are paired. The
# two configs use different seeds, so B is a fresh set of boards, not A rescored.

const SWAP_CAP: int = 80

const LOADOUTS: Array = [
	{"name": "none", "jokers": [], "cost": 0},
	{"name": "magnet x1", "jokers": ["magnet"], "cost": 55},
	{"name": "magnet 2copies", "jokers": ["magnet", "magnet"], "cost": 175},
	{"name": "lone_wolf", "jokers": ["lone_wolf"], "cost": 45},
	{"name": "high_roller", "jokers": ["high_roller"], "cost": 70},
	{"name": "corner_pocket", "jokers": ["corner_pocket"], "cost": 65},
	{"name": "trickle", "jokers": ["trickle"], "cost": 38},
	{"name": "color_hoarder", "jokers": ["color_hoarder"], "cost": 35},
]

# Two points in a run: a bare first round, and ante 3 with the item that pays
# for cascades (the synergy the balance notes name for Magnet).
const CONFIGS: Array = [
	{"name": "A: round 1 (ante 1), no items", "round": 1, "items": []},
	{"name": "B: round 7 (ante 3), Cascade Bonus x2", "round": 7, "items": ["cascade_bonus", "cascade_bonus"]},
]

# The real Board, seeded before it lays its first grid, counting waves and groups.
const BOARD_SRC: String = """extends "res://scripts/Board.gd"
var sim_seed: int = 0
var sim_waves: int = 0
var sim_groups: int = 0

func _init_grid() -> void:
	seed(sim_seed)
	super()

func _dispatch_on_match_effects(groups: Array, wave: Dictionary) -> void:
	if not groups.is_empty():
		sim_waves += 1
		sim_groups += groups.size()
	super(groups, wave)
"""

var tree: SceneTree
var _board_script: GDScript


# Plays seeds shard, shard+of, shard+2*of, ... (every config and loadout for one
# seed before the next) and writes one CSV line per round, until the budget or
# rounds= is reached. report=a.csv,b.csv only reads those files and prints tables.
func run() -> void:
	PlaytestBoot.no_save = true
	var args: Dictionary = {"rounds": "1000", "budget": "600", "shard": "0", "of": "1", "out": "", "report": "", "only": ""}
	for a in OS.get_cmdline_user_args():
		args[a.get_slice("=", 0)] = a.get_slice("=", 1)
	if args.report != "":
		_report_files(args.report.split(","))
		return
	_board_script = GDScript.new()
	_board_script.source_code = BOARD_SRC
	if _board_script.reload() != OK:
		printerr("board script did not compile")
		return
	var out: FileAccess = FileAccess.open(args.out, FileAccess.WRITE)
	if out == null:
		printerr("cannot write out=%s" % args.out)
		return
	out.store_line("config,loadout,seed,score,swaps,start_swaps,groups,waves,target")
	var t0: int = Time.get_ticks_msec()
	var r: int = int(args.shard)
	var done: int = 0
	while r < int(args.rounds) and Time.get_ticks_msec() - t0 < float(args.budget) * 1000.0:
		for c in range(CONFIGS.size()):
			for li in range(LOADOUTS.size()):
				if args.only != "" and not args.only.split(",").has(str(li)):   # only=0,1,2: these loadouts (#451)
					continue
				var res: Dictionary = await _play(CONFIGS[c], LOADOUTS[li].jokers, c * 100000 + r)
				out.store_line("%d,%d,%d,%d,%d,%d,%d,%d,%d" % [c, li, r, int(res.score), res.swaps,
						res.start_swaps, res.groups, res.waves, res.target])
		out.flush()
		r += int(args.of)
		done += 1
	print("shard %s: %d seeds in %.0f s" % [args.shard, done, (Time.get_ticks_msec() - t0) / 1000.0])


# Only seeds with a row for every loadout of a config are counted.
func _report_files(paths: PackedStringArray) -> void:
	var data: Dictionary = {}   # config -> seed -> loadout -> row
	for path in paths:
		var f: FileAccess = FileAccess.open(path, FileAccess.READ)
		if f == null:
			printerr("cannot read %s" % path)
			continue
		f.get_csv_line()
		while not f.eof_reached():
			var v: PackedStringArray = f.get_csv_line()
			if v.size() < 9:
				continue
			var by_seed: Dictionary = data.get_or_add(int(v[0]), {})
			by_seed.get_or_add(int(v[2]), {})[int(v[1])] = {
				"score": float(v[3]), "swaps": int(v[4]), "start_swaps": int(v[5]),
				"groups": int(v[6]), "waves": int(v[7]), "target": int(v[8])}
	for c in range(CONFIGS.size()):
		var seeds: Array = data.get(c, {}).keys().filter(func(s: int) -> bool: return data[c][s].size() == LOADOUTS.size())
		seeds.sort()
		if seeds.is_empty():
			continue
		var rows: Dictionary = {}
		for li in range(LOADOUTS.size()):
			rows[li] = seeds.map(func(s: int) -> Dictionary: return data[c][s][li])
		_report(CONFIGS[c], rows)
	print("\nn = seeds (one whole round each) per loadout. grp/sw, wav/sw = match groups and waves per swap.")
	print("vs none = paired per-seed score difference. target% = rounds whose final score reached the normal target.")
	print("Limits: greedy one-swap-ahead player (most cells matched now); one joker type per loadout, no shape")
	print("jokers, supers, consumables, bosses or challenges; every swap is played (cap %d)." % SWAP_CAP)
	print("'2copies' is Magnet plus a Mirror (55 + 120 gold, two slots) or a Polished Magnet. The shop does not sell a")
	print("second Magnet yet (#285 will). Lone Wolf is shown at its best (no other joker). Joker Wax, Apprentice and Relay replays")
	print("of Magnet are not measured. A planning human may gain more or less than this player does.")


func _play(cfg: Dictionary, jokers: Array, r: int) -> Dictionary:
	seed(1000 + r)
	Scenarios.apply_setup({"jokers": jokers, "round": cfg.round, "items": cfg.items})
	RunData.animation_speed_multiplier = 0.01
	var main = load("res://scenes/Main.tscn").instantiate()
	var board = main.get_node("Board")
	board.set_script(_board_script)
	board.sim_seed = 500000 + r
	tree.root.add_child(main)
	await tree.process_frame
	var target: int = main.target_score
	var start_swaps: int = RunData.moves_remaining
	main.target_score = 1 << 30   # play every swap: the round never ends early
	var swaps: int = 0
	while swaps < SWAP_CAP and not main.round_over and RunData.moves_remaining > 0:
		while board.busy:
			await tree.process_frame
		var best: Dictionary = BoardMatcher.find_best_swap(board.grid)
		if best.is_empty():
			break
		seed(100000 + r * 100 + swaps)
		await board._try_swap(best.a, best.b)
		swaps += 1
	var out: Dictionary = {
		"score": float(board.score), "swaps": swaps, "start_swaps": start_swaps,
		"groups": board.sim_groups, "waves": board.sim_waves, "target": target,
	}
	main.queue_free()
	await tree.process_frame
	return out


func _quantile(sorted: Array, q: float) -> float:
	var pos: float = q * (sorted.size() - 1)
	var lo: int = int(floor(pos))
	var hi: int = mini(lo + 1, sorted.size() - 1)
	return lerpf(sorted[lo], sorted[hi], pos - lo)


func _report(cfg: Dictionary, rows: Dictionary) -> void:
	var target: int = rows[0][0].target
	print("\n=== %s | score target %d, %d starting swaps" % [cfg.name, target, rows[0][0].start_swaps])
	print("%-14s %4s %6s %6s %6s %6s %6s %18s %6s %7s %7s %7s" % [
		"loadout", "cost", "n", "mean", "p25", "median", "p75", "vs none (95% CI)", "swaps", "grp/sw", "wav/sw", "target%"])
	for li in range(LOADOUTS.size()):
		var scores: Array = []
		var swaps := 0
		var groups := 0
		var waves := 0
		var hit := 0
		var deltas: Array = []
		for i in range(rows[li].size()):
			var res: Dictionary = rows[li][i]
			scores.append(res.score)
			deltas.append(res.score - rows[0][i].score)
			swaps += res.swaps
			groups += res.groups
			waves += res.waves
			hit += 1 if res.score >= target else 0
		var n: int = scores.size()
		var mean: float = _mean(scores)
		var base: float = _mean(rows[0].map(func(x: Dictionary) -> float: return x.score))
		var d_mean: float = _mean(deltas)
		var var_sum := 0.0
		for d in deltas:
			var_sum += (d - d_mean) * (d - d_mean)
		var ci: float = 1.96 * sqrt(var_sum / maxi(n - 1, 1) / n)
		scores.sort()
		print("%-14s %4d %6d %6.0f %6.0f %6.0f %6.0f %+7.1f%% (+/-%4.1f%%) %6.1f %7.2f %7.2f %6.1f%%" % [
			LOADOUTS[li].name, LOADOUTS[li].cost, n, mean,
			_quantile(scores, 0.25), _quantile(scores, 0.5), _quantile(scores, 0.75),
			100.0 * d_mean / base, 100.0 * ci / base,
			float(swaps) / n, float(groups) / swaps, float(waves) / swaps, 100.0 * hit / n])


func _mean(values: Array) -> float:
	var total := 0.0
	for v in values:
		total += v
	return total / maxi(values.size(), 1)

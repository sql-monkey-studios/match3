extends RefCounted
var tree: SceneTree
var rng := RandomNumberGenerator.new()
var events: PackedStringArray = []
var main: Node
var board: Board
var counts: Dictionary = {}

const ITEMS := ["cherry", "super_cherry", "detonator", "sugar_crusher", "chromatic", "reshuffle",
	"wildcard", "color_convert", "super_converter", "tile_freeze", "barrel_roll", "sticky", "hazard"]
const PERMS := ["sweet_spot", "geode", "easy_money", "buffer", "cash_cascade", "spice_up", "greed_token",
	"compound_sweetness", "shard_seeker", "gold_seam", "first_strike", "echo", "apprentice",
	"tilt_circle", "tilt_square", "mult_circle", "mult_square"]
const BOSSES := ["", "", "", "blackout", "blackout", "bomb_tiles", "spreading_cc", "gravity_shift",
	"jelly_boss", "wave", "multi_debuff", "spreading_cc_endless", "gold_drain"]

func rec(a: Array, name: String) -> void:
	events.append("%s%s" % [name, str(a)])

func run() -> int:
	PlaytestBoot.no_save = true
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var first: int = int(args[0])
	var last: int = int(args[1])
	for s in range(first, last):
		await session(s)
	print("TOTALS %s" % str(counts))
	return 0

func frames_until_idle() -> void:
	var idle: int = 0
	var n: int = 0
	while idle < 5 and n < 3000:
		await tree.process_frame
		n += 1
		idle = 0 if board.busy else idle + 1
	if n >= 3000:
		print("STUCK")

func connect_signals() -> void:
	for sig in board.get_script().get_script_signal_list():
		var name: String = sig.name
		match (sig.args as Array).size():
			0: board.connect(name, func(): rec([], name))
			1: board.connect(name, func(a): rec([a], name))
			2: board.connect(name, func(a, b): rec([a, b], name))
			3: board.connect(name, func(a, b, c): rec([a, b, c], name))
			_: print("SKIPPED SIGNAL ", name)

func state() -> String:
	var out: PackedStringArray = []
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			var t = board.grid[x][y]
			if t == null:
				out.append("_")
				continue
			var parts: PackedStringArray = []
			for p in (t as Object).get_property_list():
				if not (int(p.usage) & PROPERTY_USAGE_SCRIPT_VARIABLE) or str(p.name).begins_with("_") or p.name == "is_selected":
					continue
				var v = t.get(p.name)
				if v is int or v is bool or v is String or v is Array:
					parts.append(str(v))
			out.append(",".join(parts))
	out.append("score=%d levels=%s" % [board.score, str(board.cell_levels)])
	var run_state: Array = []
	for f in RunData.SAVED_FIELDS:
		run_state.append([f, RunData.get(f)])
	out.append(str(run_state))
	if board.last_trace != null:
		out.append(str(board.last_trace.rows()))
	return "|".join(out)

func cells_where(f: Callable) -> Array:
	var out: Array = []
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			var t = board.grid[x][y]
			if t != null and f.call(t):
				out.append(Vector2i(x, y))
	return out

func pick(a: Array):
	return a[rng.randi() % a.size()]

func any_cell() -> Vector2i:
	return Vector2i(rng.randi() % Board.GRID_WIDTH, rng.randi() % Board.GRID_HEIGHT)

func valid_swaps() -> Array:
	var out: Array = []
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var a := Vector2i(x, y)
				var b: Vector2i = a + d
				if b.x >= Board.GRID_WIDTH or b.y >= Board.GRID_HEIGHT:
					continue
				var ta = board.grid[a.x][a.y]
				var tb = board.grid[b.x][b.y]
				if ta == null or tb == null:
					continue
				board.grid[a.x][a.y] = tb
				board.grid[b.x][b.y] = ta
				var ok: bool = not BoardMatcher.find_all_matches(board.grid).is_empty() or ta.is_super or tb.is_super
				board.grid[a.x][a.y] = ta
				board.grid[b.x][b.y] = tb
				if ok:
					out.append([a, b])
	return out

func give(id: String) -> void:
	RunData.apply_purchase(Items.by_id(id))

func act(kind: String) -> void:
	board._disarm()
	match kind:
		"swap":
			var v: Array = valid_swaps()
			if v.is_empty():
				return
			var s: Array = pick(v)
			await board._try_swap(s[0], s[1])
		"cherry", "super_cherry":
			var supers: Array = cells_where(func(t): return t.is_super)
			var cell: Vector2i = pick(supers) if (not supers.is_empty() and rng.randf() < 0.8) else any_cell()
			if kind == "cherry":
				give("cherry_pick")
				if board.arm_cherry_pick():
					await board._handle_cherry_pick_click(cell)
			else:
				give("super_cherry_pick")
				if board.arm_super_cherry_pick():
					await board._handle_super_cherry_pick_click(cell)
		"detonator":
			give("detonator")
			if board.arm_detonator():
				await board._handle_detonator_click(any_cell())
		"sugar_crusher":
			give("sugar_crusher")
			if board.arm_sugar_crusher():
				await board._handle_sugar_crusher_click(any_cell())
		"chromatic":
			give("chromatic_bomb")
			await board.use_chromatic_bomb(rng.randi() % 6)
		"reshuffle":
			give("reshuffle")
			await board.use_reshuffle()
		"wildcard":
			give("wildcard_candy")
			if board.arm_wildcard_candy():
				for i in range(4):
					await board._handle_wildcard_candy_click(any_cell())
					await frames_until_idle()
		"color_convert":
			give("color_convert")
			board.arm_color_convert(rng.randi() % 6)
			await board._handle_color_convert_click(any_cell())
		"super_converter":
			give("super_converter")
			if board.arm_super_converter():
				await board._handle_super_converter_click(any_cell())
		"tile_freeze":
			give("tile_freeze")
			if board.arm_tile_freeze():
				await board._handle_tile_freeze_click(any_cell())
		"barrel_roll":
			give("barrel_roll")
			if board.arm_barrel_roll():
				await board._handle_barrel_roll_click(any_cell())
		"sticky":
			give("sticky_candy")
			board.arm_sticky_candy()
		"hazard":
			match rng.randi() % 4:
				0: rec([board.spawn_glass(any_cell())], "glass")
				1: rec([board.spawn_stone(any_cell(), 1 + rng.randi() % 3)], "stone")
				2: board.spawn_bomb()
				3: rec([board.spawn_glass(any_cell()), board.spawn_glass(any_cell())], "glass2")

# The game reseeds itself at startup, so deal the board again from our own seed.
func redeal() -> void:
	RunData.apply_win_condition(RunData.WIN_SCORE)
	board.cell_levels.clear()
	board.hot_cells.clear()
	board._hot_swap_count = 0
	board.seeds.clear()
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			if board.grid[x][y] != null:
				board.grid[x][y].queue_free()
			var t: int = rng.randi() % 6
			while (x >= 2 and board.grid[x - 1][y].type == t and board.grid[x - 2][y].type == t) or (y >= 2 and board.grid[x][y - 1].type == t and board.grid[x][y - 2].type == t):
				t = rng.randi() % 6
			board.grid[x][y] = board._spawn_tile_at(x, y, t)
	board.start_hot_cells()
	board.roll_pending_gravity_direction()

func session(s: int) -> void:
	rng.seed = s * 7919 + 17
	seed(s)
	var ids: Array = []
	for j in Jokers.catalog():
		ids.append(j.id)
	var jokers: Array = []
	while jokers.size() < 6:
		var id: String = pick(ids)
		jokers.append(id)
	var items: Array = []
	var known: Array = []
	for i in Items.catalog():
		known.append(i.id)
	for i in range(6):
		var p: String = pick(PERMS)
		if known.has(p):
			items.append(p)
	var sc := {"round": 1 + 3 * (rng.randi() % 9) + (rng.randi() % 2), "jokers": jokers, "items": items, "gold": 120}
	Scenarios.apply_setup(sc)
	RunData.ante_boss_id = ""
	RunData.ante_voucher_id = ""
	for i in range(RunData.joker_colors.size()):
		if int(RunData.joker_colors[i]) >= 0:
			RunData.joker_colors[i] = rng.randi() % 6
	RunData.animation_speed_multiplier = 0.01
	main = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	board = main.board
	events.clear()
	await frames_until_idle()
	main.target_score = 1 << 30
	seed(s)
	redeal()
	await frames_until_idle()
	connect_signals()
	var boss: String = pick(BOSSES)
	if boss != "":
		seed(s + 1)
		RunData.current_boss_id = boss
		main._apply_boss_modifiers()
		if boss.begins_with("spreading_cc"):
			board.spawn_cotton_candy_tiles()
		if boss == "jelly_boss":
			board.spawn_jelly_tiles()
		await frames_until_idle()
	print("SESSION %d round=%d boss=%s jokers=%s items=%s" % [s, sc.round, boss, str(jokers), str(items)])
	for step in range(30):
		if board.closed or main.round_over:
			break
		RunData.moves_remaining = 99
		var kind: String = "swap" if rng.randf() < 0.5 else pick(ITEMS)
		events.clear()
		seed(s * 1000 + step)
		await act(kind)
		await frames_until_idle()
		var draw: int = randi()
		counts[kind] = int(counts.get(kind, 0)) + 1
		var st: String = state()
		print("%d.%d %s score=%d gold=%d rng=%d state=%s events=%s" % [s, step, kind, board.score, RunData.gold, draw,
			st.sha256_text().left(16), ";".join(events)])
	main.queue_free()
	await tree.process_frame
	await tree.process_frame

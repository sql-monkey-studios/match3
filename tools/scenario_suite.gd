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
var _call_hooks: bool = false   # also run the call_hooks check (#349): --all or --call-hooks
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
			_call_hooks = true
		elif a == "--call-hooks":
			_call_hooks = true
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
	if out.is_empty() and _call_hooks:
		return PackedStringArray(["call_hooks"])   # only the hooks check was asked for
	if out.is_empty():
		printerr("SCENARIO: pass --all, --scenario=<name>, --scenarios=<a,b>, --call-hooks or --list (known: %s)" % ", ".join(known))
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
	# Geode drops (#120): exactly these cells hold glass candies / seeds.
	if sc.has("expect_glass"):
		var got_glass: Array = []
		for gx in range(board.GRID_WIDTH):
			for gy in range(board.GRID_HEIGHT):
				if board.grid[gx][gy] != null and (board.grid[gx][gy] as Tile).is_glass:
					got_glass.append(Vector2i(gx, gy))
		var want_glass: Array = Array(sc.expect_glass).duplicate()
		want_glass.sort()
		got_glass.sort()
		if got_glass != want_glass:
			fails.append("glass candies at %s, want %s" % [str(got_glass), str(want_glass)])
	if sc.has("expect_seeds"):
		var got_seeds: Array = board.seeds.keys()
		var want_seeds: Array = Array(sc.expect_seeds).duplicate()
		want_seeds.sort()
		got_seeds.sort()
		if got_seeds != want_seeds:
			fails.append("seeds at %s, want %s" % [str(got_seeds), str(want_seeds)])
	var want_cells: Dictionary = sc.get("expect_cells", {})
	for cell in want_cells.keys():
		var ct = board.grid[cell.x][cell.y]
		var got_color: int = (ct as Tile).type if ct != null else -1
		if got_color != int(want_cells[cell]):
			fails.append("color at %s: %d, want %d" % [str(cell), got_color, int(want_cells[cell])])
	var want_win: Dictionary = sc.get("expect_win_progress", {})
	for wtype in want_win.keys():
		var wgot: int = RunData.win_progress(str(wtype))
		if wgot < int(want_win[wtype]):
			fails.append("win progress %s: got %d, want at least %d" % [str(wtype), wgot, int(want_win[wtype])])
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
	if _call_hooks:
		_report("theme_live", "a mood change restyles live controls, plain ones keep their look", await _run_theme_live())
		_report("text_fit", "every shop description fits its card", _run_text_fit())
		var hook_fails: Array[String] = await _run_call_hooks()
		if hook_fails.is_empty():
			_passed += 1
			print("PASS  call_hooks  (round_start, boss, round_end and the three buys reach the call link)")
		else:
			_failed += 1
			print("FAIL  call_hooks")
			for f in hook_fails:
				print("      - %s" % f)
	for name in names:
		if name == "call_hooks":
			continue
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


# Cells whose tile no longer matches the laid-out data (type, super, charged or glass flag).
func _changed_cells(board: Board, data: Dictionary) -> Array:
	var out: Array = []
	var grid_data: Array = data.get("grid", [])
	for x in range(grid_data.size()):
		for y in range((grid_data[x] as Array).size()):
			var want: Dictionary = grid_data[x][y]
			var t = board.grid[x][y]
			if t == null or (t as Tile).type != int(want.get("t", -1)) or (t as Tile).is_super != bool(want.get("su", false)) \
				or (t as Tile).is_charged != bool(want.get("ch", false)) \
				or (t as Tile).is_glass != bool(want.get("gl", false)):
				out.append(Vector2i(x, y))
	return out


# --- theme_live (#364) ---------------------------------------------------------
# On screen, under a CanvasLayer (where a root-window theme would not reach): a
# control with a type variation follows a mood change, a plain one does not.

func _run_theme_live() -> Array[String]:
	var fails: Array[String] = []
	var before: String = AeroTheme.mood
	var layer := CanvasLayer.new()
	var hud := Label.new()
	hud.theme_type_variation = "HudValue"
	var button := Button.new()
	button.theme_type_variation = "PrimaryButton"
	var plain := Label.new()
	for node in [hud, button, plain]:
		layer.add_child(node)
	tree.root.add_child(layer)
	await tree.process_frame
	var plain_color: Color = plain.get_theme_color("font_color")
	for mood in [AeroStyle.NIGHT, AeroStyle.DAY]:
		AeroTheme.set_mood(mood)
		await tree.process_frame
		if hud.get_theme_color("font_color") != AeroStyle.color("ink", mood):
			fails.append("HUD label did not turn %s" % mood)
		if not button.get_theme_stylebox("normal") is StyleBoxTexture:
			fails.append("PrimaryButton has no gel box in %s" % mood)
		if plain.get_theme_color("font_color") != plain_color:
			fails.append("a plain label changed in %s" % mood)
	AeroTheme.set_mood(before)
	layer.queue_free()
	return fails


# --- text_fit (#364) -----------------------------------------------------------
# Every shop description, at the smallest font its card may shrink to, fits the
# card. Jokers are measured with the Negative line, their longest form.

const CARD_DESC_SIZE: Vector2 = Vector2(248, 146)   # DescLabel after Shop._compact_card

func _run_text_fit() -> Array[String]:
	var fails: Array[String] = []
	var shop_script: GDScript = load("res://scripts/Shop.gd")
	var label := RichTextLabel.new()
	label.bbcode_enabled = true
	label.size = CARD_DESC_SIZE
	tree.root.add_child(label)
	for offer in Jokers.catalog() + Items.catalog() + Vouchers.catalog():
		var is_joker: bool = not Jokers.by_id(offer.id).is_empty()
		var text: String = offer.description
		if is_joker:
			text = "%s\n[b]Negative:[/b] +1 joker slot" % Jokers.with_copy_note(offer.id, text)
		label.text = "[center]%s[/center]" % text
		shop_script._fit_desc(label, [16, 14, 12, 11, 10] if is_joker else [16, 14, 12])
		var height: int = label.get_content_height()
		if height <= 0 or height > CARD_DESC_SIZE.y:
			fails.append("%s: text is %d px tall, the card has %d" % [offer.id, height, CARD_DESC_SIZE.y])
	label.queue_free()
	return fails


func _report(name: String, about: String, fails: Array[String]) -> void:
	if fails.is_empty():
		_passed += 1
		print("PASS  %s  (%s)" % [name, about])
		return
	_failed += 1
	print("FAIL  %s" % name)
	for f in fails:
		print("      " + f)


# --- call_hooks (#349) ---------------------------------------------------------
# The six one-line FeedbackOverlay.call_event hooks in Main and Shop fire at the
# right moments. A recording CallLink (tests/fake_call_link.gd) is injected into
# the autoload and marked joined; nothing is sent. The overlay gets a fresh real
# CallLink back afterwards.

func _kinds(link) -> Array:
	var out: Array = []
	for e in link.recorded:
		out.append(e.kind)
	return out


func _run_call_hooks() -> Array[String]:
	var fails: Array[String] = []
	var fake = load("res://tests/fake_call_link.gd").new()
	FeedbackOverlay.use_call_link(fake)
	fake.pretend_joined()
	seed(SEED)
	# H1: a won round records round_start, then round_end with result and the final score.
	fake.recorded.clear()
	var h1: Array[String] = await _run_one(Scenarios.by_name("leftover_taper"))
	fails.append_array(h1)
	var kinds: Array = _kinds(fake)
	var i_start: int = kinds.find("round_start")
	var i_end: int = kinds.find("round_end")
	if i_start < 0 or i_end < 0 or i_start > i_end:
		fails.append("H1: want round_start before round_end, got %s" % str(kinds))
	else:
		var st: Dictionary = fake.recorded[i_end].state
		if st.get("result", "") != "won" or int(st.get("score", 0)) < 20:
			fails.append("H1: round_end state should have result won and score >= 20, got %s" % str(st))
	# H2: a boss round records boss (with the boss id) before round_start.
	fake.recorded.clear()
	Scenarios.apply_setup({"round": 3})
	RunData.animation_speed_multiplier = 0.01
	var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
	tree.root.add_child(main)
	var waited: int = 0
	while not _kinds(fake).has("round_start") and waited < SETTLE_FRAME_LIMIT:
		await tree.process_frame
		waited += 1
	kinds = _kinds(fake)
	var i_boss: int = kinds.find("boss")
	if i_boss < 0 or kinds.find("round_start") < 0 or i_boss > kinds.find("round_start"):
		fails.append("H2: want boss before round_start on a boss round, got %s" % str(kinds))
	elif str(fake.recorded[i_boss].state.get("boss", "")) == "":
		fails.append("H2: the boss event should carry the boss id")
	main.queue_free()
	await tree.process_frame
	# H3: the three Shop buys each record a buy with the bought id.
	fake.recorded.clear()
	Scenarios.apply_setup({"round": 1})
	RunData.gold = 999
	var shop: Node = (load("res://scenes/Shop.tscn") as PackedScene).instantiate()
	tree.root.add_child(shop)
	await tree.process_frame
	await tree.process_frame
	var offer_id: String = ""
	var offer_index: int = -1
	for i in range(shop.current_offers.size()):
		if not shop.current_offers[i].is_empty():
			offer_index = i
			offer_id = str(shop.current_offers[i].get("id", ""))
			break
	var voucher_id: String = str(shop.current_voucher_offer.get("id", ""))
	var shown: Array = shop._shown_upgrade_ids()
	var upgrade_id: String = str(shown[0]) if not shown.is_empty() else ""
	if offer_index < 0 or voucher_id == "" or upgrade_id == "":
		fails.append("H3: the shop did not offer an item, a voucher and an upgrade (%d, '%s', '%s')" % [offer_index, voucher_id, upgrade_id])
	else:
		shop._on_buy_pressed(offer_index)
		shop._on_voucher_buy_pressed()
		shop._on_upgrade_buy_pressed(0)
		var buys: Array = []
		for e in fake.recorded:
			if e.kind == "buy":
				buys.append(str(e.state.get("item", "")))
		if buys != [offer_id, voucher_id, upgrade_id]:
			fails.append("H3: want buy items %s, got %s" % [str([offer_id, voucher_id, upgrade_id]), str(buys)])
	shop.queue_free()
	await tree.process_frame
	FeedbackOverlay.use_call_link(CallLink.new())
	return fails

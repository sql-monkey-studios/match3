extends RefCounted
## Body of tools/scenario_runner.gd (see that file for usage). Loaded at
## runtime: autoload names such as RunData are not compile-time identifiers
## while a -s script itself compiles, so nothing here can be a static
## dependency of the entry script.

const SEED: int = 20261208
const SETTLE_FRAME_LIMIT: int = 2000

var tree: SceneTree
var last_reported: String = "none"   # read by the runner's time limit (#384)
var last_report_ms: int = Time.get_ticks_msec()
var gave_up: Array[String] = []   # waits that hit their frame limit since the last report (#465); read by the runner
var errors   # tools/script_errors.gd, set by the runner
var _passed: int = 0
var _failed: int = 0
var _call_hooks: bool = false   # also run the call_hooks check (#349): --all or --call-hooks
var _shop_checks: bool = false  # also run the shop screen checks (#143, #135): --all or --shop-checks
var last_detail: String = ""   # score and key stats of the last scenario run, for the log


var _fx_seen: int = 0   # pop effects the last scenario started (#369)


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
			_shop_checks = true
		elif a == "--call-hooks":
			_call_hooks = true
		elif a == "--shop-checks":
			_shop_checks = true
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
	if out.is_empty() and (_call_hooks or _shop_checks):
		return PackedStringArray(["call_hooks"])   # only the extra checks were asked for
	if out.is_empty():
		printerr("SCENARIO: pass --all, --scenario=<name>, --scenarios=<a,b>, --call-hooks, --shop-checks or --list (known: %s)" % ", ".join(known))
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
	await _wait_for_start(board)   # before the scenario lays its own board over it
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
	if not BoardMatcher.find_all_matches(board.grid).is_empty():
		fails.append("the board already has a match before the swap; fix the scenario's cells")
	# The layout must still be ours right before the swap (#254: a CI run once
	# saw the swap do nothing at all; this tells us if something re-dealt it).
	var changed: Array = _changed_cells(board, data)
	if not changed.is_empty():
		fails.append("the board changed after the scenario laid it out, at %s" % str(changed.slice(0, 6)))
	RunData.round_stats["cur"] = RunData.stats_new()   # count only what the swap does
	seed(SEED)   # what a round start places lands in the same cells on every run
	Scenarios.apply_round_start(sc, board)   # after the reset, so its stats count
	var hist_before: int = (RunData.round_stats.get("hist", []) as Array).size()
	var gold_before: int = RunData.gold
	var swaps_before: int = RunData.moves_remaining
	var swap: Array = sc.get("swap", [])
	if swap.size() != 2:
		fails.append("scenario has no swap")
	else:
		# Re-seed at the swap: something draws random numbers every frame, so
		# refills drifted with how many frames startup took.
		seed(SEED)
		board._virus_rng.seed = SEED   # its own generator (#153)
		await board._try_swap(swap[0], swap[1])
		var frames: int = 0
		while board.busy and not board.closed and frames < SETTLE_FRAME_LIMIT:
			await tree.process_frame
			frames += 1
		_fx_seen = board._fx.pops
		# The Last wave view's lines must add up to the score they explain (#167).
		if board.last_trace == null:
			if board.score > 0:
				fails.append("the swap scored but left no score trace")
		else:
			var shown: float = board.last_trace.rows().back()[2]
			if shown < board.last_trace.gained - 0.001 or shown >= board.last_trace.gained + 1.001:
				fails.append("the last wave scored %d, its lines add up to %s" % [board.last_trace.gained, shown])
		if board.busy and not board.closed:
			fails.append("the board never settled after the swap")
		if sc.get("end_round", false):   # #387: an open challenge holds the round
			if not main.end_round_button.visible:
				fails.append("no End round button after the swap")
			main.end_round_button.pressed.emit()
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
	# Net swaps the move cost, refunds netted (the `swaps` stat counts commits).
	stats["swaps_spent"] = swaps_before - RunData.moves_remaining
	last_detail = "score %d, big_pop %d, supers %d, swaps %d, gold_gain %d" % [board.score, int(stats.get("big_pop", 0)),
			int(stats.get("supers", 0)), int(stats.get("swaps", 0)), int(stats.gold_gain)] + RunData.slam_note(stats)
	if int(stats.get("swaps", 0)) == 0 and swap.size() == 2:
		fails.append("the swap never committed (no match after swapping %s and %s)" % [swap[0], swap[1]])
	var expect: Dictionary = sc.get("expect", {})
	var known_stats: Array = RunData.stats_new().keys() + ["gold_gain", "swaps_spent"]
	for key in expect.keys():
		var limit: int = int(expect[key])
		var stat: String = key.left(-4)   # one suffix only: `x_max_min` is unknown too
		# A misspelt key would read 0 and pass any `_max` (#465).
		if not (key.ends_with("_min") or key.ends_with("_max")) or not known_stats.has(stat):
			fails.append("unknown key '%s' in expect: want <stat>_min or <stat>_max, the stat one of RunData.stats_new(), gold_gain or swaps_spent" % key)
			continue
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
	if sc.has("expect_super_count"):
		var supers: int = 0
		for gx in range(board.GRID_WIDTH):
			for gy in range(board.GRID_HEIGHT):
				if board.grid[gx][gy] != null and (board.grid[gx][gy] as Tile).is_super:
					supers += 1
		if supers != int(sc.expect_super_count):
			fails.append("super candies on the board: %d, want %d" % [supers, int(sc.expect_super_count)])
	if sc.has("expect_wildcard_count"):
		var wilds: int = 0
		for gx in range(board.GRID_WIDTH):
			for gy in range(board.GRID_HEIGHT):
				var wt: Tile = board.grid[gx][gy]
				if wt != null and wt.is_wildcard and not wt.is_super:
					wilds += 1
		if wilds != int(sc.expect_wildcard_count):
			fails.append("wildcards on the board: %d, want %d" % [wilds, int(sc.expect_wildcard_count)])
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
	# Minefield bombs (#390): exactly these cells hold bombs, with these swaps left.
	if sc.has("expect_bombs"):
		var got_bombs: Dictionary = {}
		for gx in range(board.GRID_WIDTH):
			for gy in range(board.GRID_HEIGHT):
				if board.grid[gx][gy] != null and (board.grid[gx][gy] as Tile).is_bomb:
					got_bombs[Vector2i(gx, gy)] = (board.grid[gx][gy] as Tile).bomb_timer
		if got_bombs != sc.expect_bombs:
			fails.append("bombs at %s, want %s" % [str(got_bombs), str(sc.expect_bombs)])
	if sc.has("expect_viruses_min"):
		var viruses: int = _virus_cells(board).size()
		if viruses < int(sc.expect_viruses_min):
			fails.append("Viruses on the board: %d, want at least %d" % [viruses, int(sc.expect_viruses_min)])
	if sc.has("expect_frozen"):
		var got_frozen: Dictionary = {}
		for gx in range(board.GRID_WIDTH):
			for gy in range(board.GRID_HEIGHT):
				if board.grid[gx][gy] != null and (board.grid[gx][gy] as Tile).is_frozen():
					got_frozen[Vector2i(gx, gy)] = (board.grid[gx][gy] as Tile).freeze_left
		if got_frozen != sc.expect_frozen:
			fails.append("frozen candies at %s, want %s" % [str(got_frozen), str(sc.expect_frozen)])
	if sc.has("expect_seeds"):
		var got_seeds: Array = board.seeds.keys()
		var want_seeds: Array = Array(sc.expect_seeds).duplicate()
		want_seeds.sort()
		got_seeds.sort()
		if got_seeds != want_seeds:
			fails.append("seeds at %s, want %s" % [str(got_seeds), str(want_seeds)])
	var want_timers: Dictionary = sc.get("expect_seed_timers", {})
	for cell in want_timers:
		var left: int = int(board.seeds.get(cell, {}).get("timer", -1))
		if left != int(want_timers[cell]):
			fails.append("seed at %s needs %d more waterings, want %d" % [str(cell), left, int(want_timers[cell])])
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
	var want_run: Dictionary = sc.get("expect_run", {})
	for field in want_run.keys():
		if RunData.get(str(field)) != want_run[field]:
			fails.append("RunData.%s is %s, want %s" % [str(field), str(RunData.get(str(field))), str(want_run[field])])
	# A settled board never shows a finished match: it would sit there unpopped (#382, #408).
	if not ends_round and not BoardMatcher.find_all_matches(board.grid).is_empty():
		fails.append("a finished match is left on the settled board at %s" % str(BoardMatcher.find_all_matches(board.grid)))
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


func _run_super_converter() -> Array[String]:
	var fails: Array[String] = []
	var main: Node = await _play_on_main({"jokers": ["row_clearer", "area_bomb", "penny"], "challenge": {}})
	var board: Board = main.board
	main.target_score = 1 << 30
	# [cell, whether the new super finishes a match there]: (3, 4) and (4, 4) are a pair.
	for row in [[Vector2i(0, 7), false], [Vector2i(5, 4), true]]:
		board.deserialize(Scenarios.board_data({"cells": {Vector2i(3, 4): 0}}))
		RunData.consumables.assign(["super_converter"])
		main._refresh_ui(board.score)
		RunData.round_stats["cur"] = RunData.stats_new()
		var swaps: int = RunData.moves_remaining
		var score: int = board.score
		main.item_button("super_converter").pressed.emit()
		if not board.is_super_converter_armed() or not main.hint_label.text.contains("Area Bomb"):
			fails.append("armed %s, hint '%s'" % [board.is_super_converter_armed(), main.hint_label.text])
		seed(SEED)
		board._dispatch_armed_click(row[0])
		await _play_on_idle(board)
		var tile: Tile = board.grid[row[0].x][row[0].y]
		var fired: int = int(RunData.round_stats["cur"].supers)
		if not row[1] and (not tile.is_super or tile.effects != ["area_bomb"] or tile.shape_type != BoardMatcher.joker_category_to_shape(Jokers.by_id("area_bomb").category) or board.score != score):
			fails.append("a lone candy became: super %s, %s, shape %s, score +%d" % [tile.is_super, tile.effects, tile.shape_type, board.score - score])
		if not row[1] and not board.serialize().grid[0][7].get("su", false):
			fails.append("the save does not hold the new super")
		if row[1] and (fired < 1 or int(RunData.round_stats["cur"].big_pop) < 8):
			fails.append("next to a pair it fired %d supers and popped %d" % [fired, int(RunData.round_stats["cur"].big_pop)])
		if RunData.count_consumable("super_converter") != 0 or board._armed_consumable != "" or RunData.moves_remaining < swaps:
			fails.append("after use: %d left, armed '%s', swaps %d of %d" % [RunData.count_consumable("super_converter"), board._armed_consumable, RunData.moves_remaining, swaps])
		if not BoardMatcher.find_all_matches(board.grid).is_empty():
			fails.append("a finished match on the board")
	# Tile Freeze (#156) only locks the place: a frozen candy converts and stays frozen.
	board.deserialize(Scenarios.board_data({}))
	(board.grid[0][7] as Tile).set_freeze(2)
	RunData.consumables.assign(["super_converter"])
	board.arm_super_converter()
	board._dispatch_armed_click(Vector2i(0, 7))
	await _play_on_idle(board)
	if not board.grid[0][7].is_super or board.grid[0][7].freeze_left != 2:
		fails.append("a frozen candy: super %s, frozen for %d" % [board.grid[0][7].is_super, board.grid[0][7].freeze_left])
	# The hint stays inside its space under the board, whatever the joker's name; the list shows the item.
	RunData.consumables.assign(["super_converter"])
	main._refresh_ui(board.score)
	if not main.left_items_label.get_parsed_text().contains("Super Converter ×1"):
		fails.append("the Consumables list reads: %s" % main.left_items_label.get_parsed_text())
	for j in Jokers.catalog():
		if Jokers.is_shape_category(j.category):
			RunData.joker_slots.assign([j.id])
			board._armed_consumable = ""
			main._use_super_converter()
			await tree.process_frame
			if not main.hint_label.text.contains(j.name) or main.hint_label.get_minimum_size().x > 576.0:
				fails.append("hint %d wide: %s" % [int(main.hint_label.get_minimum_size().x), main.hint_label.text])
	board._armed_consumable = ""
	RunData.joker_slots.assign(["row_clearer", "penny"])
	# Selling the jokers behind it puts an armed one away.
	main.item_button("super_converter").pressed.emit()
	RunData.joker_slots.assign(["penny"])
	main._on_joker_sold(0, {})
	if board.is_super_converter_armed() or RunData.count_consumable("super_converter") != 1:
		fails.append("still armed after its jokers were sold")
	main.item_button("super_converter").pressed.emit()
	if board.is_super_converter_armed() or not main.hint_label.text.contains("needs a joker"):
		fails.append("without a super joker: armed %s, hint '%s'" % [board.is_super_converter_armed(), main.hint_label.text])
	await _play_on_free(main)

	Scenarios.apply_setup({"round": 1, "gold": 500, "jokers": ["row_clearer"]})
	var shop: Node = await _open_shop()
	var in_pool := func() -> bool: return shop._combined_pool().any(func(o: Dictionary) -> bool: return o.id == "super_converter")
	if not in_pool.call():
		fails.append("the shop never offers it with a super joker")
	shop.current_offers[0] = shop._offer_from_id("super_converter")
	RunData.joker_slots.assign(["penny"])
	if in_pool.call():
		fails.append("the shop offers it without a super joker")
	shop._on_buy_pressed(0)
	if RunData.gold != 500 or RunData.count_consumable("super_converter") != 0:
		fails.append("sold without a super joker: %d gold, %d owned" % [RunData.gold, RunData.count_consumable("super_converter")])
	RunData.joker_slots.assign(["row_clearer"])
	shop._on_buy_pressed(0)
	if RunData.gold != 425 or RunData.count_consumable("super_converter") != 1:
		fails.append("buying it: %d gold, %d owned" % [RunData.gold, RunData.count_consumable("super_converter")])
	await _close_shop(shop)
	RunData.start_new_run()
	return fails


func _run_wave_view() -> Array[String]:
	var fails: Array[String] = []
	# Every item and a full row of scoring jokers: the longest list of lines.
	var items: Array = Items.catalog().filter(func(i: Dictionary) -> bool: return i.category == "permanent").map(func(i: Dictionary) -> String: return i.id)
	var main: Node = await _play_on_main({"jokers": ["worn_path", "lone_wolf", "last_stand", "connoisseur", "grizzled"], "items": items, "challenge": {}})
	main.target_score = 1 << 30
	var board: Board = main.board
	var label: RichTextLabel = main._wave_label
	var button: Button = main._wave_button
	if label.visible or not main.items_label.visible or button.text != "Last wave":
		fails.append("the view is not closed at first")
	button.pressed.emit()
	if not label.visible or main.items_label.visible or not label.get_parsed_text().contains("Make a match"):
		fails.append("opened before any match it shows: %s" % label.get_parsed_text())
	RunData.moves_remaining = 3   # Last Stand
	await _play_on_swap(main)
	await _play_on_idle(board)
	await tree.process_frame
	var text: String = label.get_parsed_text()
	if board.last_trace == null or not text.begins_with("Last wave: %d points" % board.last_trace.gained):
		fails.append("after a swap it shows: %s" % text.left(80))
	if text.contains("["):
		fails.append("a raw tag: %s" % text)
	if label.get_content_width() > label.size.x:
		fails.append("the lines are %d wide in a box of %d" % [label.get_content_width(), int(label.size.x)])
	var box: Rect2 = main.get_node("UI/StatsPanel").get_global_rect()
	for c in [label, button]:
		if not box.encloses(c.get_global_rect()):
			fails.append("%s is outside the Match Stats box: %s" % [c.name, c.get_global_rect()])
	for other in [main.gold_label, main.chips_formula_label, label]:
		if button.get_global_rect().intersects(other.get_global_rect()):
			fails.append("the button covers %s" % other.name)
	board._consumables._tally([Vector2i(0, 0)])
	board.score_changed.emit(board.score)
	if not label.get_parsed_text().begins_with("Last item: "):
		fails.append("after an item it shows: %s" % label.get_parsed_text().left(80))
	main.free()
	main = await _round_screen()
	if not main._wave_label.visible:
		fails.append("the view closed itself between rounds")
	main._wave_button.pressed.emit()
	if main._wave_label.visible or not main.items_label.visible:
		fails.append("a second press does not bring the items back")
	main.free()
	RunData.start_new_run()
	return fails


func _run_early_jokers() -> Array[String]:
	var fails: Array[String] = []
	# Normal round, then bosses that fill the board or bring a color that takes no super.
	for boss in ["", Bosses.BOSS_BLACKOUT, Bosses.BOSS_SPREADING_CC, Bosses.BOSS_BOMB_TILES]:
		RunData.start_new_run()
		Scenarios.set_round(1 if boss == "" else 3)
		if boss != "":
			RunData.ante_boss_id = boss
		RunData.clear_saved_round_state()
		RunData.animation_speed_multiplier = 0.01
		RunData.joker_slots = []
		for id in ["early_four", "early_five", "row_clearer"]:
			RunData.add_joker(id)
		RunData.consumables = ["joker_polish"]
		var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
		tree.root.add_child(main)
		var board: Board = main.board
		await _wait_for_start(board)
		var tag: String = "round 1" if boss == "" else boss
		var supers := func() -> Array:
			var out: Array = []
			for col in board.grid:
				for t in col:
					if t != null and t.is_super:
						out.append([t.shape_type, t.effects])
			out.sort()
			return out
		if supers.call() != [["4", ["row_clearer"]], ["5+", []]]:
			fails.append("%s: supers at the start: %s" % [tag, supers.call()])
		var saved: int = 0
		for col in board.serialize()["grid"]:
			saved += col.filter(func(c) -> bool: return c is Dictionary and c.get("su", false)).size()
		if saved != 2:
			fails.append("%s: %d supers in the save" % [tag, saved])
		main.item_button("joker_polish").pressed.emit()
		await tree.process_frame
		var pick: Array = tree.root.find_children("*", "Button", true, false).filter(
				func(b: Button) -> bool: return b.is_visible_in_tree() and b.text.contains("Early Four"))
		if pick.size() != 1:
			fails.append("%s: %d Early Four buttons in the Polish list" % [tag, pick.size()])
		else:
			pick[0].pressed.emit()
			await tree.process_frame
			if RunData.polished_joker_id != "early_four" or supers.call().size() != 3:
				fails.append("%s: after Polish: %s, supers %s" % [tag, RunData.polished_joker_id, supers.call()])
		if not BoardMatcher.find_all_matches(board.grid).is_empty():
			fails.append("%s: a finished match on the board" % tag)
		main.queue_free()
		await tree.process_frame
	RunData.start_new_run()
	return fails


# Blackout clears its zone as the round starts (#161): the refilled candies must
# not form a 2x2 or any other ready match.
func _run_start_board() -> Array[String]:
	var fails: Array[String] = []
	var bad: Array = []
	for i in range(40):
		RunData.start_new_run()
		Scenarios.set_round(3)
		RunData.clear_saved_round_state()
		RunData.ante_boss_id = Bosses.BOSS_BLACKOUT
		RunData.animation_speed_multiplier = 0.01
		var main: Node = (load("res://scenes/Main.tscn") as PackedScene).instantiate()
		tree.root.add_child(main)
		var board: Board = main.board
		await _wait_for_start(board)
		if RunData.blackout_color < 0 or board.busy:
			bad.append("run %d: not a settled Blackout round" % i)
		var matched: Array = BoardMatcher.find_all_matches(board.grid)
		if not matched.is_empty():
			bad.append("run %d: ready match at %s" % [i, str(matched)])
		main.queue_free()
		await tree.process_frame
	if not bad.is_empty():
		fails.append("%d bad starts, first: %s" % [bad.size(), str(bad.slice(0, 3))])
	return fails


# Runs the scenarios named on the command line; returns the exit code.
func run() -> int:
	var names: PackedStringArray = _wanted_names()
	if names.is_empty():
		return 2
	PlaytestBoot.no_save = true
	Board.viruses_on = false   # no other check meets a stray Virus (#153); a forced chance still wins
	if _call_hooks:
		_report("early_jokers", "a real round starts with the Early jokers' supers, saves them, and Joker Polish adds one (#157)", await _run_early_jokers())
		_report("super_converter", "the Super Converter turns a clicked candy into a working super, and is only sold with a super joker (#152)", await _run_super_converter())
		_report("wave_view", "the Last wave view opens in the Match Stats box, follows each score, fits and stays open next round (#167)", await _run_wave_view())
		_report("start_board", "a Blackout round starts with no 2x2 and no ready match, its opening sweep included (#161)", await _run_start_board())
		_report("theme_live", "a mood change restyles live controls, plain ones keep their look", await _run_theme_live())
		_report("night_toggle", "Settings changes the look at once and keeps it; the title screen and glossary follow", await _run_night_toggle())
		_report("round_look", "round pop-ups are solid and fit, no raw tags", await _run_round_look())
		_report("objective_tooltips", "every objective explains itself on hover, follows progress and takes no click (#394)", await _run_objective_tooltips())
		_report("shop_look", "the Shop in both looks: no raw tags, nothing overlaps, the tooltip is solid", await _run_shop_look())
		_report("tool_windows", "the Feedback window, its strips and the Debug Menu in both looks: readable, nothing covered", await _run_tool_windows())
		_report("covered_hover", "nothing in the shop lights up, and no super candy shows its text, under the Feedback window or the Glossary", await _run_covered_hover())
		_report("swipe", "drag to swap follows the direction, with real mouse events, and may end off the board", await _run_swipe())
		_report("juice", "effects never change a cascade; Reduce motion turns them off; hover lifts buttons and cards", await _run_juice())
		_report("burst_effects", "blast, glass, slams and lightning play to the end, restart cleanly and clear themselves (#473)", await _run_burst_effects())
		_report("seed_hud", "a hatched joker or consumable shows in the HUD at once and the hint names it; the icon layer is over the candies", await _run_seed_hud())
		_report("challenge_row", "the rainbow challenge row stays on one line for every tier (#395)", await _run_challenge_row())
		_report("text_fit", "every joker, item, voucher, upgrade and boss text fits its place in the shop", await _run_text_fit())
		var hook_fails: Array[String] = await _run_call_hooks()
		_report("call_hooks", "round_start, boss, round_end and the three buys reach the call link", hook_fails)
		_report("play_on", "past the Score goal an open challenge keeps the round going; every way out is a win", await _run_play_on())
		_report("busy_presses", "Sticky Candy and Gravity Wedge wait for the board; it stays shut once the round is over (#415)", await _run_busy_presses())
		_report("item_buttons", "Item buttons keep their texts, and the round screen never shows old values (#462)", await _run_item_buttons())
		_report("modal_focus", "How to Play and Glossary keep the keyboard, close on Escape and give the focus back", await _run_modal_focus())
		_report("challenge_reroll", "Foresight Permit redraws the challenge cards once; reopening the intro keeps them (#142)", await _run_challenge_reroll())
		_report("round_flow", "the Shop opens the round intro before round 2 of an ante only (#342)", await _run_round_flow())
		_report("cotton_routes", "every way a cotton candy leaves the board counts once toward the goal (#456)", await _run_cotton_routes())
		_report("defuse_settles", "a bomb pushed into the defuse zone leaves no finished match, a valid move and no score (#458)", await _run_defuse_settles())
		_report("bomb_spawn_moves", "newly spawned bombs never leave a board without a valid move (#454)", await _run_bomb_spawn_moves())
		_report("sfx", "real swaps: a plip each, one pop per pop event, climbing chimes, a clink on glass and a new super, nothing when Off (#426)", await _run_sfx())
		_report("candy_redraw", "a candy is redrawn when its state changes and only then; it keeps only the moving parts of its new state (#471)", await _run_candy_redraw())
		_report("virus_live", "with nothing owned and the real chance, matches soon leave a Virus (#153)", await _run_virus_live())
		_report("virus_routes", "a match, Blast, Cherry Pick, Detonator, a hatch explosion and a bomb blast each spread a Virus; Barrel Roll off the board does not (#153)", await _run_virus_routes())
		_report("virus_boards", "a Virus on every match group settles cleanly on a plain board, with Freeze Frame and under five bosses (#153)", await _run_virus_boards())
		_report("tile_freeze", "gravity flows around a frozen candy in all four directions, Barrel Roll refuses it, and three swaps thaw it (#156)", await _run_tile_freeze())
		_report("item_zones", "every item that moves candies sweeps the Blackout zone and defuses bombs at once (#468)", await _run_item_zones())
		_report("blackout_refill", "refills keep the Blackout color out of the whole zone, at every ante (#468)", await _run_blackout_refill())
		_report("item_free_swaps", "swaps banked by an item are in the bank, and in the save, when the item is done (#468)", await _run_item_free_swaps())
		_report("cash_cascade_result", "the round result names the Cash Cascade gold, and the ante 8 box holds its text (#468)", await _run_cash_cascade_result())
		_report("joker_pickers", "a long joker list stays on screen and every row can be reached; No polishable jokers shows (#468)", await _run_joker_pickers())
		_report("seed_garden", "Perennials keeps the seeds over the shop, a reload and Skip Token, and none pays twice (#483)", await _run_seed_garden())
		_report("glass_build", "a board full of glass settles with every glass upgrade, items leave refracted glass, a reload adds none (#484)", await _run_glass_build())
		_report("starter_cascades", "Jelly, Color and Super Starter with every chance forced settle cleanly next to Freeze Frame, Drought and Tile Freeze (#485)", await _run_starter_cascades())
		_report("stone_slams", "stone slams: at most 6 a move, full boards settle, consumables count, no match means no match bonuses (#482)", await _run_stone_slams())
	if _shop_checks:
		var shop_fails: Array[String] = await _run_wider_selection_shop()
		_report("wider_selection_shop", "4 cards fit, buy / reroll / mid-shop voucher / saved-shop restore, discounts on the 4th card", shop_fails)
		_report("second_copy_shop", "an owned joker is offered again as Copy 2 for more; selling the first drops the price (#285)", await _run_second_copy_shop())
		_report("printed_color_shop", "joker offers carry a color that survives reopening and buying (#135)", await _run_printed_color_shop())
		_report("printed_color_display", "the printed color shows on card, slot and tooltip; the Blackout note only in the round (#135)", await _run_printed_color_display())
		_report("starter_shop", "with no joker owned each starter's card shows in the Shop and can be bought for 30 (#485)", await _run_starter_shop())
	for name in names:
		if name == "call_hooks":
			continue
		var sc: Dictionary = Scenarios.by_name(name)
		var fails: Array[String] = await _run_one(sc)
		_report(name, last_detail, fails)
	# Errors between checks (a script that did not load, a scene being freed).
	var stray: Array[String] = errors.take()
	if not stray.is_empty():
		_report("no script errors outside the checks", "", stray)
	print("%d passed, %d failed, %d total" % [_passed, _failed, _passed + _failed])
	return 1 if _failed > 0 else 0


# Steps frames until `done` answers true. Reaching the frame limit fails the check
# that is running, naming `what` it waited for (#465).
func _wait_for(what: String, done: Callable) -> void:
	var frames: int = 0
	while not done.call():
		if frames >= SETTLE_FRAME_LIMIT:
			gave_up.append("gave up after %d frames waiting for %s" % [SETTLE_FRAME_LIMIT, what])
			return
		await tree.process_frame
		frames += 1


# Main and Board have started up once the board is idle 5 frames in a row.
func _wait_for_start(board: Board) -> void:
	var idle: Array[int] = [-1]   # the first look comes before any frame
	await _wait_for("the board to be idle for 5 frames as the round opens", func() -> bool:
		idle[0] = 0 if board.busy else idle[0] + 1
		return idle[0] >= 5)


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
				or (t as Tile).is_glass != bool(want.get("gl", false)) \
				or (t as Tile).is_virus != bool(want.get("vi", false)):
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
	var restyles: Array[int] = [0]
	button.theme_changed.connect(func() -> void: restyles[0] += 1)
	for mood in [AeroStyle.NIGHT, AeroStyle.DAY]:
		restyles[0] = 0
		AeroTheme.set_mood(mood)
		await tree.process_frame
		if restyles[0] != 1:   # one batch, or every control restyles per item (#463)
			fails.append("theme_changed came %d times for the switch to %s, not once" % [restyles[0], mood])
		if hud.get_theme_color("font_color") != AeroStyle.color("ink", mood):
			fails.append("HUD label did not turn %s" % mood)
		if not button.get_theme_stylebox("normal") is StyleBoxTexture:
			fails.append("PrimaryButton has no gel box in %s" % mood)
		if plain.get_theme_color("font_color") != plain_color:
			fails.append("a plain label changed in %s" % mood)
	AeroTheme.set_mood(before)
	layer.queue_free()
	return fails


# Runs the backdrop's dolphin into a leap in both looks, so its drawing code runs
# in the live tree (#425): a script error there fails the check.
func _dolphin_problems(screen: Node) -> Array[String]:
	var skies: Array = screen.get_children().filter(func(n: Node) -> bool: return n is AeroBackdrop)
	if skies.is_empty():
		return ["the screen has no backdrop"]
	var dolphins: AeroDolphins = skies[0].dolphins
	var mood: String = AeroTheme.mood
	for i in range(600):
		if dolphins.visible:
			break
		dolphins.advance(0.05)
	var leaping: bool = dolphins.visible
	for m in AeroStyle.MOODS:
		AeroTheme.set_mood(m)
		await tree.process_frame
	AeroTheme.set_mood(mood)
	if not leaping:
		return ["no dolphin leapt on the title screen"]
	return []


# --- night_toggle (#366) -------------------------------------------------------
# Flip "Night look" on the real Settings screen, then open the title screen and
# its glossary. Uses its own settings file, never the player's.

func _run_night_toggle() -> Array[String]:
	var fails: Array[String] = []
	var real_path: String = Settings.path
	var before: String = AeroTheme.mood
	Settings.path = "user://night_toggle_test.cfg"
	Settings.clear_cache()
	AeroTheme.set_mood(AeroStyle.DAY)
	var page: Control = load("res://scenes/SettingsScreen.tscn").instantiate()
	tree.root.add_child(page)
	await tree.process_frame
	if page.night_toggle.button_pressed:
		fails.append("the toggle should start off by day")
	page.night_toggle.button_pressed = true
	await tree.process_frame
	if AeroTheme.mood != AeroStyle.NIGHT or page.night_toggle.get_theme_color("font_color") != AeroStyle.color("ink", AeroStyle.NIGHT):
		fails.append("turning it on did not change the screen to night")
	page.free()
	Settings.clear_cache()
	if Settings.mood() != AeroStyle.NIGHT:
		fails.append("night was not kept for the next start")
	var menu: Control = load("res://scenes/StartMenu.tscn").instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	RunData.blackout_color = 0   # still set after leaving a Blackout round
	for node in menu.find_children("*", "Node2D", true, false):
		if node is Tile:
			fails.append("the title uses real Tiles, which show the last run's Blackout cross")
	RunData.blackout_color = -1
	menu._on_glossary_pressed()
	menu._on_how_to_play_pressed()
	await tree.process_frame
	for layer in [menu._glossary_layer, menu._how_to_play_layer]:
		var body: RichTextLabel = layer.find_children("*", "RichTextLabel", true, false)[0]
		if body.get_theme_color("default_color") != AeroStyle.color("ink", AeroStyle.NIGHT):
			fails.append("a title screen modal kept the old look")
	fails.append_array(await _confirm_problems(menu))
	fails.append_array(await _dolphin_problems(menu))
	menu.free()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.path))
	Settings.path = real_path
	Settings.clear_cache()
	AeroTheme.set_mood(before)
	return fails


# The New Game question: No is preselected and does nothing, Yes answers once.
func _confirm_problems(host: Node) -> Array[String]:
	var fails: Array[String] = []
	var answers: Array = []
	for pick in ["No", "Yes"]:
		var modal: CanvasLayer = GameUI.open_confirm(host, "Sure?", "Text", "Yes", "No", func(): answers.append(pick))
		await tree.process_frame
		var no: Button = modal.find_child("No", true, false)
		if not no.has_focus():
			fails.append("the confirm box should preselect No")
		(modal.find_child(pick, true, false) as Button).pressed.emit()
		await tree.process_frame
		if is_instance_valid(modal):
			fails.append("the confirm box stayed open after %s" % pick)
	if answers != ["Yes"]:
		fails.append("the confirm box should act on Yes only, got %s" % str(answers))
	return fails


# --- modal_focus (#375) --------------------------------------------------------
# How to Play and Glossary, driven by real key presses on the title screen and in
# the Shop: the keyboard never reaches the menu under the window.

func _run_modal_focus() -> Array[String]:
	var fails: Array[String] = []
	var menu: Control = load("res://scenes/StartMenu.tscn").instantiate()
	tree.root.add_child(menu)
	await tree.process_frame
	for title in ["How to Play", "Glossary"]:
		fails.append_array(await _modal_focus_problems(menu, title))
	menu.free()
	Scenarios.apply_setup({"round": 1})
	var shop: Node = await _open_shop()
	fails.append_array(await _modal_focus_problems(shop, "Glossary"))
	await _close_shop(shop)
	return fails


# Opens the window named `title` from its button on `screen` and closes it each
# of the three ways. Enter is only sent to a button known to hold the focus, so a
# broken window can never press New Game.
func _modal_focus_problems(screen: Node, title: String) -> Array[String]:
	var fails: Array[String] = []
	var where: String = "%s on %s" % [title, screen.name]
	var opener: Button = _button_with_text(screen, title)
	# Without a window these keys do move the focus, so staying put below means something.
	for keycode in [KEY_UP, KEY_TAB]:
		opener.grab_focus()
		await _key(keycode)
		if opener.has_focus():
			fails.append("%s: %s does not move the focus even with no window open" % [where, OS.get_keycode_string(keycode)])
	for way in ["Escape", "Got it", "a click outside"]:
		opener.grab_focus()
		await _key(KEY_ENTER)
		var close: Button = _button_with_text(screen, "Got it")
		if close == null:
			fails.append("%s: Enter did not open the window" % where)
			return fails
		if not close.has_focus():
			fails.append("%s: Got it does not take the focus" % where)
		else:
			for press in [[KEY_UP], [KEY_DOWN], [KEY_LEFT], [KEY_RIGHT], [KEY_TAB], [KEY_TAB, true]]:
				await _key(press[0], press.size() > 1)
				if not close.has_focus():
					var got: Control = tree.root.gui_get_focus_owner()
					fails.append("%s: %s%s moved the focus to '%s'" % [where, "Shift+" if press.size() > 1 else "",
							OS.get_keycode_string(press[0]), got.get("text") if got != null else "nothing"])
					close.grab_focus()
		if way == "Escape":
			await _key(KEY_ESCAPE)
		elif way == "Got it" and close.has_focus():
			await _key(KEY_ENTER)
		else:
			await _click(Vector2(20, 20))
		if _button_with_text(screen, "Got it") != null:
			fails.append("%s: %s did not close the window" % [where, way])
			_button_with_text(screen, "Got it").pressed.emit()
			await tree.process_frame
		if not opener.has_focus():
			fails.append("%s: after %s the focus is not back on the button that opened it" % [where, way])
	fails.append_array(await _modal_under_feedback_problems(screen, where, opener))
	fails.append_array(await _modal_mouse_problems(screen, where, opener))
	return fails


# The Feedback window opened on top of a text window and closed again: Escape
# must not close the window underneath, and Tab must not reach the screen.
func _modal_under_feedback_problems(screen: Node, where: String, opener: Button) -> Array[String]:
	var fails: Array[String] = []
	var feedback: Node = tree.root.get_node("FeedbackOverlay")
	opener.grab_focus()
	await _key(KEY_ENTER)
	var close: Button = _button_with_text(screen, "Got it")
	if close == null:
		return ["%s: Enter did not open the window" % where]
	feedback._open_modal()
	await tree.process_frame
	await _key(KEY_ESCAPE)
	if _button_with_text(screen, "Got it") == null:
		feedback._close_modal()
		await tree.process_frame
		return ["%s: Escape in the Feedback window closed the window under it" % where]
	if not feedback._modal_open():
		fails.append("%s: Escape closed the Feedback window" % where)
	feedback._close_modal()
	await tree.process_frame
	for i in 6:
		await _key(KEY_TAB)
		var got: Control = tree.root.gui_get_focus_owner()
		if got != null and got != close and screen.is_ancestor_of(got):
			fails.append("%s: after Feedback closed, Tab reached '%s' behind the window" % [where, got.get("text")])
			break
	await _key(KEY_ESCAPE)
	if _button_with_text(screen, "Got it") != null:
		fails.append("%s: Escape did not close the window after Feedback" % where)
		_button_with_text(screen, "Got it").pressed.emit()
		await tree.process_frame
	return fails


# Opened and closed with the mouse: no focus ring appears.
func _modal_mouse_problems(screen: Node, where: String, opener: Button) -> Array[String]:
	var fails: Array[String] = []
	var had: Control = tree.root.gui_get_focus_owner()
	if had != null:
		had.release_focus()
	await _click(opener.get_global_rect().get_center())
	var close: Button = _button_with_text(screen, "Got it")
	if close == null:
		return ["%s: a mouse click did not open the window" % where]
	if close.has_focus(true):
		fails.append("%s: a mouse click opens the window with a focus ring on Got it" % where)
	await _click(Vector2(20, 20))
	if opener.has_focus(true):
		fails.append("%s: a mouse click leaves a focus ring on the button that opened the window" % where)
	return fails


func _click(at: Vector2) -> void:
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		_mouse(click, at)
	await tree.process_frame


func _button_with_text(under: Node, text: String) -> Button:
	for button in under.find_children("*", "Button", true, false):
		if button.text == text:
			return button
	return null


# One key press and release, the way the keyboard sends them.
func _key(keycode: Key, shift: bool = false) -> void:
	for down in [true, false]:
		var event := InputEventKey.new()
		event.keycode = keycode
		event.physical_keycode = keycode
		event.shift_pressed = shift
		event.pressed = down
		tree.root.push_input(event)
	await tree.process_frame


# --- round_look (#367) ---------------------------------------------------------
# The real round and round-intro screens in both moods, with a full HUD.

func _run_round_look() -> Array[String]:
	var fails: Array[String] = []
	var before: String = AeroTheme.mood
	for mood in AeroStyle.MOODS:
		AeroTheme.set_mood(mood)
		Scenarios.apply_setup({"round": 1, "jokers": ["mirror", "sniper", "edge_case"]})
		RunData.joker_modifiers["sniper"] = {"is_negative": true}
		for item in Items.catalog():
			if item.category == "consumable":
				RunData.consumables.append(item.id)
			else:
				RunData.permanent_items.append(item.id)
		for u in Upgrades.catalog():
			if u.id != Upgrades.UPGRADE_COLOR_STARTER:
				RunData.upgrade_counts[u.id] = 1
		RunData.color_starter_copies = [1, 1, 1, 1, 1, 1]
		var main: Node = await _round_screen()
		for label in main.find_children("*", "RichTextLabel", true, false):
			var shown: String = label.get_parsed_text()
			if shown.contains("[hint") or shown.contains("[color") or shown.contains("[/"):
				fails.append("%s: %s shows a raw tag: %s" % [mood, label.name, shown.left(60)])
		for panel in [main.boss_banner, main.sc_tooltip, main.result_overlay, main.joker_tooltip]:
			if panel.theme_type_variation != &"SheetPanel" or panel.has_theme_stylebox_override("panel"):
				fails.append("%s: %s is not a solid sheet" % [mood, panel.name])
		var rim: StyleBoxFlat = main.joker_slots_root.get_node("Slot2").get_theme_stylebox("panel")
		if rim.border_color != Color(GameUI.NEGATIVE_HEX):
			fails.append("%s: a Negative joker lost its magenta rim" % mood)
		if main._gravity_arrow_label.get_global_rect().intersects(main.get_node("BoardWell").get_global_rect()):
			fails.append("%s: the gravity label sits on the board" % mood)
		var hint_rect: Rect2 = main.hint_label.get_global_rect()
		for b in [main.joker_polish_button, main.skip_token_button]:
			if b.get_global_rect().intersects(hint_rect):
				fails.append("%s: %s covers the hint" % [mood, b.name])
		for boss in Bosses.catalog():
			RunData.current_boss_id = boss.id
			RunData.blackout_color = 2
			main._show_boss_banner()
			await tree.process_frame
			if main.boss_banner_label.get_content_height() > main.boss_banner_label.size.y + 1.0 or not main.boss_banner.get_global_rect().encloses(main.boss_banner_label.get_global_rect()):
				fails.append("%s: the %s banner is cut off" % [mood, boss.id])
		# A tall joker tooltip stays off the slots it describes.
		main.boss_banner.hide()
		main.set_process(false)   # it hides the tooltip while no mouse is on the slot
		main._joker_hud.show_for_slot(0)
		await tree.process_frame
		if not main.joker_tooltip.visible or main.joker_tooltip.get_global_rect().intersects(main.joker_slots_root.get_node("Slot1").get_global_rect()):
			fails.append("%s: the joker tooltip is hidden or covers the slots" % mood)
		main.free()
		# Beating the game: text and both buttons inside the panel, not on each other.
		Scenarios.apply_setup({"round": 24})
		main = await _round_screen()
		main._end_round(true)
		await tree.process_frame
		var label: Label = main.result_label
		var overlay: Rect2 = main.result_overlay.get_global_rect()
		if label.get_minimum_size().y > label.size.y + 1.0 or not overlay.encloses(label.get_global_rect()):
			fails.append("%s: the win text does not fit its panel" % mood)
		for b in [main.primary_button, main._keep_going_button]:
			if not overlay.encloses(b.get_global_rect()) or b.get_global_rect().intersects(label.get_global_rect()):
				fails.append("%s: '%s' is outside the win panel or on its text" % [mood, b.text])
		main.free()
		# The fullest normal result: orchard, interest and a Gold challenge with its Joker (#393).
		Scenarios.apply_setup({"round": 2, "jokers": ["orchard_keeper"]})
		RunData.gold = 200
		RunData.orchard_hatches = 12
		main = await _round_screen()
		RunData.apply_challenge(RunData.WIN_BIG_POP, 3)
		RunData.raise_win_progress(RunData.WIN_BIG_POP, 64)
		main._end_round(true)
		await tree.process_frame
		label = main.result_label
		overlay = main.result_overlay.get_global_rect()
		var button: Rect2 = main.primary_button.get_global_rect()
		if not label.text.contains("Gold challenge done") or not label.text.contains("Joker: "):
			fails.append("%s: the result does not show the challenge reward: %s" % [mood, label.text])
		if not overlay.grow(-8.0).encloses(label.get_global_rect()) or not overlay.encloses(button) or button.intersects(label.get_global_rect()):
			fails.append("%s: the result text runs over its box: text %s, box %s, button %s" % [mood, label.get_global_rect(), overlay, button])
		main.free()
		Scenarios.apply_setup({"round": 2})
		var intro: Node = load("res://scenes/RoundIntro.tscn").instantiate()
		tree.root.add_child(intro)
		await tree.process_frame
		for card in [intro.score_card, intro.alt_card]:
			for b in card.find_children("*", "Button", true, false):
				if b.visible and not card.get_global_rect().encloses(b.get_global_rect()):
					fails.append("%s: '%s' hangs off its card" % [mood, b.text.left(20)])
		var title: String = (intro.alt_card.get_node("NameLabel") as RichTextLabel).text
		if not title.begins_with("[center]") or not title.ends_with("[/center]"):
			fails.append("%s: the challenge title is not centred: %s" % [mood, title])
		if intro.boss_preview.get_global_rect().intersects(intro.score_card.get_global_rect()):
			fails.append("%s: the boss preview covers a card" % mood)
		intro.free()
	AeroTheme.set_mood(before)
	RunData.start_new_run()
	return fails


# --- objective_tooltips (#394) -------------------------------------------------
# The hover texts on the real round, round-intro and shop screens.

func _run_objective_tooltips() -> Array[String]:
	var fails: Array[String] = []
	Scenarios.apply_setup({"round": 1})
	var main: Node = await _round_screen()
	var score: Label = main.score_label
	if score.tooltip_text != RunData.win_tooltip(RunData.WIN_SCORE, main.target_score) or score.mouse_filter != Control.MOUSE_FILTER_PASS:
		fails.append("the Score line does not explain the Score goal: %s" % score.tooltip_text)
	for type in RunData.WIN_CONDITIONS.keys():
		if type == RunData.WIN_SCORE:
			continue
		RunData.apply_win_condition(type, 2)
		RunData.set_win_target(type, 3)
		main._refresh_ui(0)
		var label: RichTextLabel = main.goal_label
		if score.visible or not label.visible:
			fails.append("the %s round does not show its goal line alone" % type)
		if label.tooltip_text != RunData.win_tooltip(type) or label.mouse_filter != Control.MOUSE_FILTER_PASS:
			fails.append("the %s line does not explain it: %s" % [type, label.tooltip_text])
		if label.get_global_rect().intersects(main.board.get_global_transform() * Rect2(0, 0, 576, 576)):
			fails.append("the %s line lies over the board" % type)
	RunData.apply_win_condition(RunData.WIN_SCORE)
	main._refresh_ui(0)
	if not score.visible or main.goal_label.visible:
		fails.append("a Score round does not show the Score line alone")
	# Progress and a changed target reach the hover text; a real hover opens it, wrapped.
	RunData.apply_win_condition(RunData.WIN_RAINBOW)
	main._refresh_ui(0)
	var rainbow: RichTextLabel = main.goal_label
	var before: String = rainbow.tooltip_text
	for i in range(RunData.win_target(RunData.WIN_RAINBOW)):
		RunData.bump_rainbow_color(0)
	main.board.score_changed.emit(main.board.score)
	if not before.contains("circle (") or rainbow.tooltip_text.contains("circle ("):
		fails.append("the Rainbow hover text does not follow progress: %s" % rainbow.tooltip_text)
	RunData.apply_win_condition(RunData.WIN_COTTON_CANDY)
	main._refresh_ui(0)
	RunData.add_win_target(RunData.WIN_COTTON_CANDY, 1)
	main.board.cotton_candy_target_changed.emit()
	var cotton: RichTextLabel = main.goal_label
	if not cotton.tooltip_text.contains("Destroy %d " % RunData.win_target(RunData.WIN_COTTON_CANDY)):
		fails.append("the hover text does not follow a changed target: %s" % cotton.tooltip_text)
	var tip: Rect2 = await _hover_tooltip(cotton)
	if not tip.has_area() or tip.size.x > AeroTheme.TOOLTIP_WIDTH + 60.0 or not Rect2(0, 0, 1280, 800).encloses(tip):
		fails.append("hovering the objective line shows no readable tooltip: %s" % tip)
	main.free()
	Scenarios.apply_setup({"round": 2})
	RunData.pending_challenge_type = RunData.WIN_BIG_POP
	RunData.pending_challenge_tier = 2
	main = await _round_screen()
	if main.challenge_label.tooltip_text != RunData.challenge_tooltip() or main.challenge_label.mouse_filter != Control.MOUSE_FILTER_PASS:
		fails.append("the challenge row does not explain it: %s" % main.challenge_label.tooltip_text)
	main.free()
	Scenarios.apply_setup({"round": 2})
	RunData.ante_boss_id = Bosses.BOSS_JELLY
	var intro: Node = load("res://scenes/RoundIntro.tscn").instantiate()
	tree.root.add_child(intro)
	await tree.process_frame
	var explain: String = RunData.win_explanation(RunData.WIN_SCORE, str(RunData.compute_target_for(RunData.WIN_SCORE)), -1)
	if intro.score_card.tooltip_text != explain or intro.score_btn.tooltip_text != explain:
		fails.append("the Score card does not explain the Score goal")
	if not intro.alt_card.tooltip_text.contains("Bronze, Silver and Gold"):
		fails.append("the challenge card does not explain its goal: %s" % intro.alt_card.tooltip_text)
	var intro_offer: Dictionary = RunData.challenge_offers[0]
	var tier: int = 0
	for b in intro.alt_card.find_children("*", "Button", true, false):
		if not b.visible:
			continue
		tier += 1
		var want: String = RunData.win_explanation(intro_offer["type"], str(RunData.challenge_target(intro_offer["type"], tier)), intro_offer["color"])
		if b.tooltip_text != want:
			fails.append("the tier %d button does not explain its goal: %s" % [tier, b.tooltip_text])
	if tier != 3:
		fails.append("expected 3 tier buttons, found %d" % tier)
	if intro.boss_preview.tooltip_text != RunData.boss_objective_tooltip(Bosses.BOSS_JELLY):
		fails.append("the intro's boss preview does not explain the boss goal")
	intro.free()
	var shop: Node = await _open_shop()
	if shop._boss_banner.tooltip_text != RunData.boss_objective_tooltip(Bosses.BOSS_JELLY):
		fails.append("the Shop's boss preview does not explain the boss goal: %s" % shop._boss_banner.tooltip_text)
	await _close_shop(shop)
	RunData.start_new_run()
	return fails


func _round_screen() -> Node:
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	tree.root.add_child(main)
	while main._joker_hud == null:
		await tree.process_frame
	await tree.process_frame
	await tree.process_frame
	return main


# --- defuse_settles (#458) -----------------------------------------------------
# Pushes a bomb into the defuse zone without a match, on 120 boards of a real
# Minefield round: every other one random, the rest with no valid move at all.

func _run_defuse_settles() -> Array[String]:
	var fails: Array[String] = []
	var main: Node = await _play_on_main({"round": 3, "challenge": {}}, Bosses.BOSS_BOMB_TILES)
	var board: Board = main.board
	RunData.set_win_target(RunData.WIN_DEFUSE_BOMBS, 1 << 30)
	var top: int = board.minefield_defuse_top_row()
	var defused: Array = []
	board.bomb_defused.connect(func(): defused.append(1))
	var played: int = 0
	var bad: Dictionary = {"finished match": 0, "no valid move": 0, "score": 0, "hole": 0, "swap cost": 0}
	seed(SEED)
	for i in range(120):
		var from: Vector2i = Vector2i(randi() % Board.GRID_WIDTH, top - 1)
		var to: Vector2i = from + Vector2i(0, 1)
		board.deserialize(Scenarios.board_data({"bombs": {from: 9, Vector2i(0, 0): 9}}))
		await tree.process_frame
		if i % 2 == 0:
			var plain: Array = []
			for x in range(Board.GRID_WIDTH):
				plain.append_array(board.grid[x].filter(func(t): return not t.is_bomb))
			board._shuffle_types(plain)
		elif BoardMatcher.has_valid_move(board.grid):
			fails.append("board %d: should start with no valid move" % i)
		if _swap_would_match(board, from, to):
			continue
		RunData.moves_remaining = 16
		main._moves_since_bomb_spawn = 0
		var score: int = board.score
		await board._try_swap(from, to)
		played += 1
		bad["finished match"] += int(not BoardMatcher.find_all_matches(board.grid).is_empty())
		bad["no valid move"] += int(not BoardMatcher.has_valid_move(board.grid))
		bad["score"] += int(board.score != score)
		bad["hole"] += int(board.grid.any(func(col): return col.has(null)))
		bad["swap cost"] += int(RunData.moves_remaining != 15)
	for what in bad:
		if bad[what] > 0:
			fails.append("%s after %d of %d defuses" % [what, bad[what], played])
	if played < 80 or defused.size() != played:
		fails.append("%d defuses in %d swaps, want one each and at least 80" % [defused.size(), played])
	await _play_on_free(main)
	RunData.start_new_run()
	return fails


# --- item_zones (#468) ---------------------------------------------------------
# A bomb (Minefield) or a Blackout candy sits one row above the zone, and each item
# brings it in without a match. The zone takes it as part of the same use.

func _run_item_zones() -> Array[String]:
	var fails: Array[String] = []
	for boss in [Bosses.BOSS_BOMB_TILES, Bosses.BOSS_BLACKOUT]:
		var bombs: bool = boss == Bosses.BOSS_BOMB_TILES
		var cases: Array = ["cherry_pick", "super_cherry_pick", "barrel_roll", "chromatic_bomb", "detonator", "sugar_crusher"]
		if not bombs:
			cases.append("color_convert")
		for item in cases:
			for attempt in range(3):
				var main: Node = await _play_on_main({"round": 3, "challenge": {}}, boss)
				var board: Board = main.board
				main.target_score = 1 << 30
				if bombs:
					RunData.set_win_target(RunData.WIN_DEFUSE_BOMBS, 1 << 30)
				else:
					RunData.blackout_color = 1   # not the color Chromatic Bomb takes here
				var top: int = board.minefield_defuse_top_row() if bombs else board.blackout_defuse_top_row()
				var at := Vector2i(2 if item == "barrel_roll" else 0, top - 1)
				var cells: Dictionary = {Vector2i(0, top): "*"} if item == "super_cherry_pick" else {}
				board.deserialize(Scenarios.board_data({"cells": cells, "bombs": {at: 9} if bombs else {}}))
				await tree.process_frame
				if item == "color_convert":
					at = Vector2i(2, top)   # inside the zone already: the item gives it the color
				var special: Tile = board.grid[at.x][at.y]
				if not bombs and item != "color_convert":
					special.set_type(1)
				RunData.consumables.assign([item])
				seed(SEED + attempt)
				match item:
					"cherry_pick":
						board._handle_cherry_pick_click(Vector2i(0, top))
					"super_cherry_pick":
						board._handle_super_cherry_pick_click(Vector2i(0, top))
					"barrel_roll":
						board._handle_barrel_roll_click(Vector2i(1, top - 1))
					"chromatic_bomb":
						board.use_chromatic_bomb((board.grid[0][top] as Tile).type)
					"detonator":
						board._handle_detonator_click(Vector2i(0, top + 1))
					"sugar_crusher":
						board._handle_sugar_crusher_click(Vector2i(0, top))
					"color_convert":
						board._color_convert_target = 1
						board._handle_color_convert_click(at)
				await _play_on_idle(board)
				var left: bool = is_instance_valid(special) and board.grid.any(func(col): return col.has(special))
				if left:
					fails.append("%s: the %s is still on the board in the zone" % [item, "bomb" if bombs else "Blackout candy"])
				await _play_on_free(main)
				if left:
					break
	fails.append_array(await _run_blast_zone())
	fails.append_array(await _run_swap_zone())
	fails.append_array(await _run_convert_over_hole())
	fails.append_array(await _run_armed_item_mid_cascade())
	RunData.start_new_run()
	return fails


# A blast clears three cells under a bomb, which lands in the defuse zone.
func _run_blast_zone() -> Array[String]:
	var main: Node = await _play_on_main({"round": 3, "challenge": {}}, Bosses.BOSS_BOMB_TILES)
	var board: Board = main.board
	main.target_score = 1 << 30
	RunData.set_win_target(RunData.WIN_DEFUSE_BOMBS, 1 << 30)
	var top: int = board.minefield_defuse_top_row()
	var faller := Vector2i(0, top - 3)
	board.deserialize(Scenarios.board_data({"cells": {}, "bombs": {faller: 9, Vector2i(1, top - 1): 1}}))
	await tree.process_frame
	var bomb: Tile = board.grid[faller.x][faller.y]
	seed(SEED)
	await board.tick_bomb_timers()
	await _play_on_idle(board)
	var left: bool = is_instance_valid(bomb) and board.grid.any(func(col): return col.has(bomb))
	await _play_on_free(main)
	var fails: Array[String] = []
	if left:
		fails.append("blast: the bomb that fell into the zone is still on the board")
	return fails


# A bomb swapped within the zone without a match defuses, and the one above it
# falls in and defuses too.
func _run_swap_zone() -> Array[String]:
	var main: Node = await _play_on_main({"round": 3, "challenge": {}}, Bosses.BOSS_BOMB_TILES)
	var board: Board = main.board
	main.target_score = 1 << 30
	RunData.set_win_target(RunData.WIN_DEFUSE_BOMBS, 1 << 30)
	var top: int = board.minefield_defuse_top_row()
	board.deserialize(Scenarios.board_data({"cells": {}, "bombs": {Vector2i(0, top): 9, Vector2i(1, top - 1): 9}}))
	await tree.process_frame
	var bomb: Tile = board.grid[1][top - 1]
	seed(SEED)
	await board._try_swap(Vector2i(0, top), Vector2i(1, top))
	await _play_on_idle(board)
	var left: bool = is_instance_valid(bomb) and board.grid.any(func(col): return col.has(bomb))
	await _play_on_free(main)
	var fails: Array[String] = []
	if left:
		fails.append("swap: the bomb that fell into the zone is still on the board")
	return fails


# Under the Drought boss a hole stays under one candy of the match Color Convert
# makes: the match still resolves.
func _run_convert_over_hole() -> Array[String]:
	var main: Node = await _play_on_main({"round": 3, "challenge": {}}, Bosses.BOSS_WAVE)
	var board: Board = main.board
	main.target_score = 1 << 30
	board.deserialize(Scenarios.board_data({"cells": {}}))
	await tree.process_frame
	for x in 3:
		(board.grid[x][3] as Tile).set_type(0 if x < 2 else 1)
	board.grid[0][4].free()
	board.grid[0][4] = null
	var before: int = board.score
	RunData.consumables.assign(["color_convert"])
	board._color_convert_target = 0
	seed(SEED)
	board._handle_color_convert_click(Vector2i(2, 3))
	await _play_on_idle(board)
	var scored: bool = board.score > before
	await _play_on_free(main)
	var fails: Array[String] = []
	if not scored:
		fails.append("color_convert over a hole: the match it made did not score")
	return fails


# Gravity Wedge and Joker Wax fire from inside a cascade: the round must not end
# (or be saved) from there, even with the goal reached and no swaps left.
func _run_armed_item_mid_cascade() -> Array[String]:
	var fails: Array[String] = []
	for sig in ["gravity_wedge_used", "joker_wax_used"]:
		var main: Node = await _play_on_main({"round": 3, "challenge": {}})
		var board: Board = main.board
		board.busy = true
		main.pending_win = true
		RunData.moves_remaining = 0
		board.emit_signal(sig)
		if main.round_over:
			fails.append("%s: the round ended in the middle of a cascade" % sig)
		board.busy = false
		await _play_on_free(main)
	return fails


# --- blackout_refill (#468) ----------------------------------------------------

func _run_blackout_refill() -> Array[String]:
	var fails: Array[String] = []
	for round_number in [3, 15]:   # ante 1: two rows; ante 5: the bottom row only
		var main: Node = await _play_on_main({"round": round_number, "challenge": {}}, Bosses.BOSS_BLACKOUT)
		var board: Board = main.board
		RunData.blackout_color = 0
		var top: int = board.blackout_defuse_top_row()
		var in_zone: int = 0
		var above: int = 0
		var first_fill: int = 0
		seed(SEED)
		for i in range(12):
			for x in range(Board.GRID_WIDTH):
				for y in [6, 7]:
					board.grid[x][y].free()
					board.grid[x][y] = null
			await board._refill("down")
			for x in range(Board.GRID_WIDTH):
				for y in [6, 7]:
					var blacked: bool = (board.grid[x][y] as Tile).type == 0
					in_zone += int(blacked and y >= top)
					above += int(blacked and y < top)
				for y in range(top, Board.GRID_HEIGHT):
					first_fill += int(board._random_type_avoid_match(x, y) == 0)
		if in_zone > 0 or first_fill > 0:
			fails.append("round %d: %d refilled and %d starting candies of the Blackout color in the zone" % [round_number, in_zone, first_fill])
		if top == Board.GRID_HEIGHT - 1 and above == 0:
			fails.append("round %d: row 6 is above the zone and should still get the Blackout color" % round_number)
		await _play_on_free(main)
	RunData.start_new_run()
	return fails


# --- tile_freeze (#156) --------------------------------------------------------

func _run_tile_freeze() -> Array[String]:
	var fails: Array[String] = []
	var main: Node = await _play_on_main({"jokers": ["row_clearer"], "challenge": {}})
	var board: Board = main.board
	main.target_score = 1 << 30
	# Gravity: frozen candies stay, the rest keep their order and pack toward the far
	# side, passing them; the refill then leaves no hole.
	var frozen: Array = [Vector2i(3, 3), Vector2i(3, 4), Vector2i(6, 6)]
	var gone: Array = [Vector2i(3, 6), Vector2i(3, 2), Vector2i(1, 4), Vector2i(5, 3), Vector2i(6, 7), Vector2i(6, 5)]
	for direction in Board.GRAVITY_DIRECTIONS:
		board.deserialize(Scenarios.board_data({}))
		for c in frozen:
			(board.grid[c.x][c.y] as Tile).set_freeze(3)
		var held: Array = frozen.map(func(c): return board.grid[c.x][c.y])
		for c in gone:
			board.grid[c.x][c.y].free()
			board.grid[c.x][c.y] = null
		var want: Array = []
		for i in Board.GRID_WIDTH:   # the board is square: a column or row, far side first
			var line: Array = range(Board.GRID_WIDTH).map(func(j):
				return Vector2i(i, j) if direction in ["down", "up"] else Vector2i(j, i))
			if direction in ["down", "right"]:
				line.reverse()
			var slots: Array = line.filter(func(c): return not frozen.has(c))
			var tiles: Array = slots.map(func(c): return board.grid[c.x][c.y]).filter(func(t): return t != null)
			want.append([slots, tiles])
		await board._apply_gravity(direction)
		for i in frozen.size():
			if board.grid[frozen[i].x][frozen[i].y] != held[i]:
				fails.append("%s: the frozen candy at %s moved" % [direction, frozen[i]])
		for entry in want:
			for i in entry[0].size():
				var c: Vector2i = entry[0][i]
				var expected = entry[1][i] if i < entry[1].size() else null
				if board.grid[c.x][c.y] != expected:
					fails.append("%s: wrong tile at %s" % [direction, c])
				elif expected != null and not expected.position.is_equal_approx(board._grid_to_pos(c.x, c.y)):
					fails.append("%s: the tile at %s was not moved on screen" % [direction, c])
		await board._refill(direction)
		if board.grid.any(func(col): return col.has(null)):
			fails.append("%s: a hole is left after the refill" % direction)
	# The HUD button arms it, a board press freezes, and the save then holds it.
	board.deserialize(Scenarios.board_data({"cells": {Vector2i(2, 4): 0, Vector2i(3, 4): 0, Vector2i(4, 4): 0, Vector2i(5, 5): 0}}))
	await tree.process_frame
	RunData.consumables.assign(["tile_freeze", "barrel_roll"])
	main._refresh_ui(board.score)
	main.item_button("tile_freeze").pressed.emit()
	board._on_board_press(board._grid_to_pos(0, 0))
	if (board.grid[0][0] as Tile).freeze_left != 3 or RunData.count_consumable("tile_freeze") != 0 or main.item_button("tile_freeze").visible:
		fails.append("button and press: freeze %d, button still shown %s" % [(board.grid[0][0] as Tile).freeze_left, main.item_button("tile_freeze").visible])
	# Barrel Roll over it is refused and stays armed.
	var before: Array = board.grid.map(func(col): return col.duplicate())
	board.arm_barrel_roll()
	await board._handle_barrel_roll_click(Vector2i(1, 1))
	if not board.is_barrel_roll_armed() or RunData.count_consumable("barrel_roll") != 1 or board.grid != before:
		fails.append("Barrel Roll over a frozen candy was not refused")
	main.item_button("barrel_roll").pressed.emit()   # the second press puts it away
	if board.is_barrel_roll_armed() or RunData.count_consumable("barrel_roll") != 1:
		fails.append("a second press did not put Barrel Roll away, unspent")
	# A half-made Swap Anywhere pick is dropped when Tile Freeze is armed.
	RunData.consumables.assign(["swap_anywhere", "tile_freeze"])
	board.arm_swap_anywhere()
	board._handle_swap_anywhere_click(Vector2i(2, 2))
	var picked: Tile = board.grid[2][2]
	board.arm_tile_freeze()
	if picked.is_selected or board._swap_anywhere_first_cell != Vector2i(-1, -1):
		fails.append("the Swap Anywhere pick stayed highlighted after arming Tile Freeze")
	board._armed_consumable = ""
	# A match of frozen candies pops them, and a super made from one is not frozen.
	for x in [2, 3, 4]:
		(board.grid[x][4] as Tile).set_freeze(3)
	var keeper: Tile = board.grid[0][0]
	var moves_before: int = RunData.moves_remaining
	seed(SEED)
	await board._try_swap(Vector2i(5, 4), Vector2i(5, 5))
	var supers: Array = []
	for col in board.grid:
		supers.append_array(col.filter(func(t): return t.is_super))
	if supers.is_empty() or supers.any(func(t): return t.is_frozen()):
		fails.append("the 4-match of frozen candies left %d supers, some frozen" % supers.size())
	# Three spent swaps: the matching one above, then two Sticky Candy swaps.
	for want_left in [2, 1, 0]:
		if want_left < 2:
			board.deserialize(board.serialize())   # a reload mid-round keeps the count
			await tree.process_frame
			keeper = board.grid[0][0]
			RunData.sticky_candy_armed = true
			await board._try_swap(Vector2i(6, 0), Vector2i(7, 0))
		if keeper != board.grid[0][0] or keeper.freeze_left != want_left:
			fails.append("after a swap: freeze %d, want %d" % [(board.grid[0][0] as Tile).freeze_left, want_left])
			break
	if RunData.moves_remaining != moves_before - 1:
		fails.append("swaps: %d spent, want the matching one" % (moves_before - RunData.moves_remaining))
	# Another item and a reverted swap leave the count alone, and a pick pops a frozen candy.
	board.deserialize(Scenarios.board_data({}))
	await tree.process_frame
	(board.grid[0][0] as Tile).set_freeze(3)
	RunData.consumables.assign(["cherry_pick", "cherry_pick"])
	await board._try_swap(Vector2i(6, 0), Vector2i(7, 0))
	if not board._last_swap_reverted:
		fails.append("the matchless swap did not revert")
	board.arm_cherry_pick()
	await board._handle_cherry_pick_click(Vector2i(7, 7))
	await _play_on_idle(board)
	if (board.grid[0][0] as Tile).freeze_left != 3:
		fails.append("a reverted swap or an item use changed the freeze to %d" % (board.grid[0][0] as Tile).freeze_left)
	var doomed: Tile = board.grid[7][7]
	doomed.set_freeze(3)
	board.arm_cherry_pick()
	await board._handle_cherry_pick_click(Vector2i(7, 7))
	await _play_on_idle(board)
	if is_instance_valid(doomed) and board.grid[7][7] == doomed:
		fails.append("Cherry Pick did not pop a frozen candy")
	await _play_on_free(main)
	RunData.start_new_run()
	return fails


# --- item_free_swaps (#468) ----------------------------------------------------

func _run_item_free_swaps() -> Array[String]:
	var fails: Array[String] = []
	var main: Node = await _play_on_main({"jokers": ["free_lookahead"], "challenge": {}})
	var board: Board = main.board
	main.target_score = 1 << 30
	var data: Dictionary = Scenarios.board_data({"cells": {Vector2i(3, 3): "*"}})
	data.grid[3][3]["ef"] = ["free_lookahead"]
	board.deserialize(data)
	await tree.process_frame
	RunData.consumables.assign(["super_cherry_pick"])
	var saved: Array = []   # the bank as the save after the item holds it
	board.super_cherry_pick_used.connect(func(): saved.append(int(board.serialize()["free_move"])))
	seed(SEED)
	board._handle_super_cherry_pick_click(Vector2i(3, 3))
	await _play_on_idle(board)
	if board.get_free_moves_armed() < 2 or saved.size() != 1 or saved[0] != board.get_free_moves_armed():
		fails.append("after the item the bank is %d and the save held %s, want 2 in both" % [board.get_free_moves_armed(), saved])
	await _play_on_free(main)
	RunData.start_new_run()
	return fails


# --- cash_cascade_result (#468) ------------------------------------------------

func _run_cash_cascade_result() -> Array[String]:
	var fails: Array[String] = []
	var main: Node = await _play_on_main({"items": ["cash_cascade"], "challenge": {}})
	RunData.max_cascade_depth_this_round = 3
	main._end_round(true)
	var want: String = "+%s (Cash Cascade" % CoinGlyph.amount(2)
	if not main.result_label.text.contains(want):
		fails.append("no '%s' line in the result: %s" % [want, main.result_label.text])
	await _play_on_free(main)

	# The fullest result there is, on the ante 8 win.
	main = await _play_on_main({"round": 24, "gold": 100, "jokers": ["orchard_keeper"], "items": ["cash_cascade"]})
	RunData.challenge_type = RunData.WIN_SUPER_ACTIVATION
	RunData.challenge_tier = 3
	RunData.win_state[RunData.WIN_SUPER_ACTIVATION] = {"progress": 1, "target": 1}
	RunData.win_condition_type = RunData.WIN_CASCADE_CHAIN
	RunData.win_state[RunData.WIN_CASCADE_CHAIN] = {"progress": 3, "target": 3}
	RunData.orchard_hatches = 2
	RunData.max_cascade_depth_this_round = 3
	main._end_round(true)
	await tree.process_frame
	var text_end: float = main.result_label.position.y + main.result_label.get_minimum_size().y
	if not main._is_run_win or text_end > main.primary_button.position.y \
			or not Rect2(Vector2.ZERO, Vector2(1280, 800)).encloses(main.result_overlay.get_global_rect()):
		fails.append("ante 8 result: text ends at %d, the buttons start at %d, box %s" % [text_end,
				main.primary_button.position.y, main.result_overlay.get_global_rect()])
	await _play_on_free(main)
	RunData.start_new_run()
	return fails


# --- joker_pickers (#468) ------------------------------------------------------

func _run_joker_pickers() -> Array[String]:
	var fails: Array[String] = []
	var main: Node = await _play_on_main({"jokers": ["stonks"], "items": ["joker_polish", "joker_wax"], "challenge": {}})
	main.item_button("joker_polish").pressed.emit()
	if main.hint_label.text != "No polishable jokers owned":
		fails.append("only Stonks owned: the hint reads '%s'" % main.hint_label.text)

	RunData.bonus_joker_slots = 200
	for joker in Jokers.catalog():
		if joker.id != "stonks":
			RunData.add_joker(joker.id)
	var on_match: Array = RunData.joker_slots.filter(func(id): return Jokers.by_id(id).get("category", "") == "on_match")
	var screen := Rect2(Vector2.ZERO, Vector2(1280, 800))
	for case in [["joker_polish", RunData.joker_slots.filter(RunData.can_polish).size()], ["joker_wax", on_match.size()]]:
		main.item_button(case[0]).pressed.emit()
		await tree.process_frame
		var layer: Node = main.get_child(-1)
		var panel: Control = layer.get_child(1) as Control
		var buttons: Array = panel.find_children("*", "Button", true, false)
		if case[1] < 15 or buttons.size() != case[1]:
			fails.append("%s: %d rows for %d jokers, want at least 15" % [case[0], buttons.size(), case[1]])
		# Hovering a row explains the joker (#473): Polish says what the second copy does.
		for joker in Jokers.catalog():
			var tip: String = str(joker.get("polish_text", joker.description)) if case[0] == "joker_polish" else joker.description
			for button in buttons:
				if button.text == joker.name and button.tooltip_text != tip:
					fails.append("%s: the hover text of %s is '%s'" % [case[0], joker.name, button.tooltip_text])
		fails.append_array(_cut_off_rows(case[0], panel))
		var tip_rect: Rect2 = await _hover_tooltip(buttons[0])
		if tip_rect.size == Vector2.ZERO or not screen.encloses(tip_rect):
			fails.append("%s: hovering a row shows no text, or off the screen: %s" % [case[0], tip_rect])
		if not screen.encloses(panel.get_global_rect()):
			fails.append("%s: the list runs off the screen: %s" % [case[0], panel.get_global_rect()])
		var scroll: Array = panel.find_children("*", "ScrollContainer", true, false)
		if not scroll.is_empty():
			(scroll[0] as ScrollContainer).ensure_control_visible(buttons.back())
			await tree.process_frame
		if not panel.get_global_rect().encloses((buttons.back() as Control).get_global_rect()):
			fails.append("%s: the last row cannot be reached: %s in %s" % [case[0], (buttons.back() as Control).get_global_rect(), panel.get_global_rect()])
		layer.free()
	# A short list has no scroll bar, so its rows are wider.
	JokerPicker.show_list(main, "Two jokers", ["penny", "streak"], func(_id: String) -> void: pass)
	await tree.process_frame
	fails.append_array(_cut_off_rows("a short list", main.get_child(-1).get_child(1)))
	main.get_child(-1).free()
	await _play_on_free(main)
	RunData.start_new_run()
	return fails


# Rows of a joker list that would lose their round ends when they grow under the
# mouse: cut off at the edge of the scroll area, or hidden by its scroll bar.
func _cut_off_rows(list: String, panel: Control) -> Array[String]:
	var fails: Array[String] = []
	var scroll: ScrollContainer = panel.find_children("*", "ScrollContainer", true, false)[0]
	var room: Rect2 = scroll.get_global_rect()
	var bar: VScrollBar = scroll.get_v_scroll_bar()
	if bar.visible:
		room.size.x = bar.get_global_rect().position.x - room.position.x
	for button in scroll.find_children("*", "Button", true, false):
		var row: Rect2 = Rect2(button.global_position, button.size)
		var grown: Rect2 = row.grow_individual(row.size.x * (AeroMotion.HOVER - 1.0) / 2.0, 0, row.size.x * (AeroMotion.HOVER - 1.0) / 2.0, 0)
		if grown.position.x < room.position.x or grown.end.x > room.end.x:
			fails.append("%s: %s is cut off under the mouse: %s in %s" % [list, button.text, grown, room])
			break
	var first: Control = scroll.find_children("*", "Button", true, false)[0]
	if first.global_position.y - first.size.y * (AeroMotion.HOVER - 1.0) / 2.0 < room.position.y:
		fails.append("%s: the first row's top is cut off under the mouse" % list)
	return fails


# --- bomb_spawn_moves (#454) ---------------------------------------------------
# The board's only move is a column of three in the rows bombs spawn in, and this
# swap brings the next two bombs: about one time in four they land on that move.

func _run_bomb_spawn_moves() -> Array[String]:
	var fails: Array[String] = []
	var main: Node = await _play_on_main({"round": 3, "challenge": {}}, Bosses.BOSS_BOMB_TILES)
	var board: Board = main.board
	var shuffles: Array = []
	board.board_shuffled.connect(func(): shuffles.append(1))
	var stuck: int = 0
	var bombs_off: int = 0
	seed(SEED)
	for i in range(80):
		board.deserialize(Scenarios.board_data({"cells": {Vector2i(6, 3): 2, Vector2i(7, 2): 2}}))
		await tree.process_frame
		if not BoardMatcher.has_valid_move(board.grid):
			fails.append("board %d: should start with a valid move" % i)
		RunData.moves_remaining = 16
		main._moves_since_bomb_spawn = Board.BOMB_SPAWN_INTERVAL - 1
		await main._on_move_made()
		var bombs: int = 0
		for col in board.grid:
			bombs += col.filter(func(t): return t.is_bomb).size()
		bombs_off += int(bombs < 1 or bombs > 2)   # both may pick the same candy
		stuck += int(not BoardMatcher.has_valid_move(board.grid))
	if stuck > 0:
		fails.append("no valid move after %d of 80 spawns" % stuck)
	if bombs_off > 0:
		fails.append("the bombs did not arrive on %d of 80 boards" % bombs_off)
	if stuck == 0 and shuffles.is_empty():
		fails.append("no spawn ever took the last move, so nothing was tested")
	await _play_on_free(main)
	RunData.start_new_run()
	return fails


func _swap_would_match(board: Board, a: Vector2i, b: Vector2i) -> bool:
	var grid: Array = board.grid.map(func(col): return col.duplicate())
	grid[a.x][a.y] = board.grid[b.x][b.y]
	grid[b.x][b.y] = board.grid[a.x][a.y]
	return not BoardMatcher.find_all_matches(grid).is_empty()


# --- cotton_routes (#456) ------------------------------------------------------
# Each case lays exactly one cotton candy on a real round whose goal is Cotton
# Candy, removes it one way, and wants the goal and the round stat up by 1.
# The match is (3,4) (4,4) (5,4) after PLAY_ON_SWAP. The seed at (4,3) is watered
# by a pop at (4,4); its small blast covers (3,2), which touches neither pop.

func _run_cotton_routes() -> Array[String]:
	var match_cells: Dictionary = {Vector2i(3, 4): 0, Vector2i(4, 4): 0, Vector2i(5, 5): 0}
	var hatch: Dictionary = {"seed_hatch": "explosion_small", "seeds": [[4, 3, SeedData.COMMON, 1]]}
	var swap: Callable = func(main: Node):
		main.board._try_swap(PLAY_ON_SWAP[0], PLAY_ON_SWAP[1])
	var cherry_pick: Callable = func(main: Node, cell: Vector2i):
		main.item_button("cherry_pick").pressed.emit()
		main.board._handle_cherry_pick_click(cell)
	var barrel_roll: Callable = func(main: Node):
		main.item_button("barrel_roll").pressed.emit()
		main.board._handle_barrel_roll_click(Vector2i(0, 3))   # pushes (0,4) off the left edge
	var fails: Array[String] = []
	fails.append_array(await _cotton_case("Cherry Pick", Vector2i(3, 4), cherry_pick.bind(Vector2i(3, 4))))
	fails.append_array(await _cotton_case("Barrel Roll off the edge", Vector2i(0, 4), barrel_roll))
	fails.append_array(await _cotton_case("seed hatch in a swap", Vector2i(3, 2), swap, match_cells, hatch))
	fails.append_array(await _cotton_case("seed hatch after Cherry Pick", Vector2i(3, 2), cherry_pick.bind(Vector2i(4, 4)), {}, hatch))
	fails.append_array(await _cotton_case("adjacent match", Vector2i(3, 3), swap, match_cells))
	var bomb_blast: Callable = func(main: Node):
		await main.board._detonate_bomb_at(Vector2i(3, 4))
	fails.append_array(await _cotton_case("bomb blast", Vector2i(3, 3), bomb_blast))
	# The Spreading boss with a spread due: the blast takes the last one, so none is added.
	var due: Dictionary = hatch.duplicate()
	due["spread_cc"] = Board.SPREAD_CC_THRESHOLD - 1
	fails.append_array(await _cotton_case("last one hatched away with a spread due", Vector2i(3, 2), swap, match_cells, due, Bosses.BOSS_SPREADING_CC))
	RunData.start_new_run()
	return fails


func _cotton_case(label: String, cotton: Vector2i, act: Callable, cells: Dictionary = {},
		board_state: Dictionary = {}, boss: String = "") -> Array[String]:
	var fails: Array[String] = []
	seed(SEED)
	Scenarios.apply_setup({"items": ["cherry_pick", "barrel_roll"], "round": 1 if boss == "" else 3})
	if boss != "":
		RunData.ante_boss_id = boss
	RunData.pending_win_condition = RunData.WIN_COTTON_CANDY
	RunData.animation_speed_multiplier = 0.01
	var main: Node = await _round_screen()
	var board: Board = main.board
	await _play_on_idle(board)
	main.target_score = 1 << 30
	var data: Dictionary = Scenarios.board_data({"cells": cells, "board_state": board_state})
	data.grid[cotton.x][cotton.y]["cc"] = true
	board.deserialize(data)
	await tree.process_frame
	RunData.round_stats["cur"] = RunData.stats_new()
	if boss != "":
		RunData.set_win_target(RunData.WIN_COTTON_CANDY, 1)
		if RunData.current_boss_id != boss:
			fails.append("%s: the boss did not apply" % label)
	if RunData.win_condition_type != RunData.WIN_COTTON_CANDY or RunData.win_progress(RunData.WIN_COTTON_CANDY) != 0:
		fails.append("%s: the round should start on an unstarted Cotton Candy goal" % label)
	if not BoardMatcher.find_all_matches(board.grid).is_empty():
		fails.append("%s: the board has a match before the action" % label)
	var credited: Array[int] = []
	board.cotton_candy_destroyed.connect(func(n: int): credited.append(n))
	seed(SEED)
	await act.call(main)
	await _play_on_idle(board)
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			if board.grid[x][y] != null and (board.grid[x][y] as Tile).is_cotton_candy:
				fails.append("%s: the cotton candy is still on the board at (%d, %d)" % [label, x, y])
	if not board.seeds.is_empty():
		fails.append("%s: the seed did not hatch" % label)
	var progress: int = RunData.win_progress(RunData.WIN_COTTON_CANDY)
	var stat: int = int(RunData.round_stats.cur.get("cotton", 0))
	if progress != 1 or credited.size() != 1:
		fails.append("%s: goal progress %d from %d credits, want 1 and 1" % [label, progress, credited.size()])
	if boss == "" and stat != 1:   # a boss case is won, which files the round stats away
		fails.append("%s: round stat %d, want 1" % [label, stat])
	if boss != "" and RunData.win_target(RunData.WIN_COTTON_CANDY) != 1:
		fails.append("%s: the goal grew to %d" % [label, RunData.win_target(RunData.WIN_COTTON_CANDY)])
	main.queue_free()
	await tree.process_frame
	return fails


# --- stone_slams (#482) --------------------------------------------------------
# What one scenario swap can't show: the limit of 6 per move, a board full of stones,
# a consumable's slam, and what a slam wave leaves alone.

func _slam_round(setup: Dictionary, data: Dictionary) -> Node:
	seed(SEED)
	Scenarios.apply_setup(setup)
	RunData.animation_speed_multiplier = 0.01
	var main: Node = await _round_screen()
	await _play_on_idle(main.board)
	main.target_score = 1 << 30
	RunData.moves_remaining = 999
	main.board.deserialize(data)
	await tree.process_frame
	RunData.round_stats["cur"] = RunData.stats_new()
	seed(SEED)
	return main


func _slam_board_problems(board: Board, label: String) -> Array[String]:
	var fails: Array[String] = []
	if board.busy:
		fails.append("%s: the board never settled" % label)
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			if board.grid[x][y] == null:
				fails.append("%s: empty cell at (%d, %d)" % [label, x, y])
	if not BoardMatcher.find_all_matches(board.grid).is_empty():
		fails.append("%s: a finished match is left" % label)
	if RunData.max_cascade_depth_this_round >= Board.MAX_CASCADE_ITERATIONS:
		fails.append("%s: the cascade ran into its safety cap" % label)
	return fails


# 20 swaps, each on a board with 40 stones dealt anew around the best swap (left alone, the
# stones sink and the candies stay on top, so nothing falls far).
func _stone_storm(setup: Dictionary, fails: Array[String], notes: PackedStringArray) -> void:
	var name: String = "storm, all upgrades" if setup.has("upgrades") else "storm"
	var main: Node = await _slam_round(setup, Scenarios.board_data({"cells": PLAY_ON_MATCH}))
	var board: Board = main.board
	var most: int = 0
	for i in range(20):
		for c in board._stone_cells().values():
			board._stone_at(c).set_stone(false)
		board._break_ready_matches()
		var best: Dictionary = BoardMatcher.find_best_swap(board.grid)
		if best.is_empty():
			fails.append("%s, swap %d: no swap to make" % [name, i])
			break
		var free: Array = []
		for x in range(Board.GRID_WIDTH):
			for y in range(Board.GRID_HEIGHT):
				if not best.cells.has(Vector2i(x, y)):
					free.append(Vector2i(x, y))
		free.shuffle()
		for c in free:
			if board.count_stones() < 40:
				board.spawn_stone(c, 3)
		if board.count_stones() != 40:
			fails.append("%s, swap %d: %d stones, want 40" % [name, i, board.count_stones()])
		var before: int = int(RunData.round_stats.cur.impacts)
		await board._try_swap(best.a, best.b)
		await _play_on_idle(board)
		var slams: int = int(RunData.round_stats.cur.impacts) - before
		most = maxi(most, slams)
		if slams > Board.IMPACTS_PER_MOVE:
			fails.append("%s, swap %d: %d slams" % [name, i, slams])
		fails.append_array(_slam_board_problems(board, "%s, swap %d" % [name, i]))
	var cur: Dictionary = RunData.round_stats.cur
	if int(cur.impacts) == 0:
		fails.append("%s: no stone ever slammed" % name)
	if setup.has("upgrades") and int(cur.ore_points) == 0:
		fails.append("%s: no stone ever broke" % name)
	notes.append("%s%s, most in a swap %d, ore %d" % [name, RunData.slam_note(cur), most, int(cur.ore_points)])
	await _play_on_free(main)


func _run_stone_slams() -> Array[String]:
	var fails: Array[String] = []
	var notes: PackedStringArray = []

	# Boards full of stones: once with nothing owned, once with every stone upgrade at its limit.
	var maxed: Dictionary = {"jokers": ["stonemason"], "upgrades": {"stone_starter": 6, "heavy_stones": 6, "dense_ore": 6, "rockslide": 4, "bedrock": 4, "pickaxe": 8}}
	for setup in [{}, maxed]:
		await _stone_storm(setup, fails, notes)
	var main: Node
	var board: Board

	# Eight stones over three empty rows, then what every consumable does after its pop.
	# Twice: the second use has its own 6.
	var rows: Dictionary = {}
	for x in range(Board.GRID_WIDTH):
		rows[Vector2i(x, 4)] = 3
	var hanging: Dictionary = Scenarios.board_data({"stones": rows})
	for x in range(Board.GRID_WIDTH):
		for y in [5, 6, 7]:
			hanging.grid[x][y] = null
	main = await _slam_round({}, hanging)
	board = main.board
	for use in [1, 2]:
		if use == 2:
			board.deserialize(hanging)
		RunData.round_stats["cur"] = RunData.stats_new()
		await board._apply_gravity("down")
		await board._refill("down")
		await board._resolve_cascade()
		if int(RunData.round_stats.cur.impacts) != 6:
			fails.append("8 falling stones, use %d: %d slams, want 6" % [use, int(RunData.round_stats.cur.impacts)])
		fails.append_array(_slam_board_problems(board, "8 falling stones, use %d" % use))
		notes.append("use %d%s" % [use, RunData.slam_note(RunData.round_stats.cur)])
	await _play_on_free(main)

	# A Detonator that clears 3 cells under a 1-hit stone: it drops, slams, and the slam is
	# a cascade step. First Strike, Joker Wax and Jelly Farmer wait for a match: the first
	# score after the blast is the slam's.
	var jelly: Array = []
	jelly.resize(64)
	jelly.fill(1)
	main = await _slam_round({"jokers": ["jelly_farmer"], "items": ["detonator", "first_strike"]},
			Scenarios.board_data({"stones": {Vector2i(3, 4): 1}, "board_state": {"jelly": jelly, "farmer_chance": 0.0}}))
	board = main.board
	var seen: Array = []
	board.score_changed.connect(func(_s: int) -> void:
		var cur: Dictionary = RunData.round_stats.cur
		seen.append([int(cur.impacts), int(cur.cascades), RunData.first_strike_used, int(cur.jelly_farmer_pay), RunData.wax_joker_id]))
	RunData.wax_joker_id = "jelly_farmer"
	main.item_button("detonator").pressed.emit()
	await board._handle_detonator_click(Vector2i(3, 6))
	await _play_on_idle(board)
	if seen.size() < 2 or seen[1] != [1, 1, false, 0, "jelly_farmer"]:
		fails.append("Detonator: [slams, cascades, First Strike used, Jelly Farmer pay, Joker Wax] per score %s, want [1, 1, false, 0, jelly_farmer] second" % str(seen))
	fails.append_array(_slam_board_problems(board, "Detonator"))
	notes.append("Detonator%s" % RunData.slam_note(RunData.round_stats.cur))
	await _play_on_free(main)

	# A seed that hatches into an explosion digs under a stone too: Cherry Pick right below a
	# 1-hit stone waters it, and the stone falls 3 cells instead of cracking.
	main = await _slam_round({"items": ["cherry_pick"]}, Scenarios.board_data({"stones": {Vector2i(3, 4): 1},
			"board_state": {"seed_hatch": "explosion_small", "seeds": [[3, 6, "common", 1]]}}))
	board = main.board
	await board._consumables._execute_cherry_pick(Vector2i(3, 5))
	await _play_on_idle(board)
	if int(RunData.round_stats.cur.stone_fall_max) < 3 or int(RunData.round_stats.cur.impacts) < 1:
		fails.append("Seed explosion under a stone: longest fall %d, %d slams, want 3 and at least 1" % [int(RunData.round_stats.cur.stone_fall_max), int(RunData.round_stats.cur.impacts)])
	fails.append_array(_slam_board_problems(board, "Seed explosion"))
	await _play_on_free(main)

	# After a Gravity Flip the stone hits the side it fell to, not the next way down.
	var flip: Dictionary = Scenarios.by_name("stone_slam_gravity_flip")
	Scenarios.apply_setup(flip)   # first: the super takes its effects from the jokers
	main = await _slam_round(flip, Scenarios.board_data(flip))
	board = main.board
	var hit_ways: Array = []   # per slam: [the way it hits, the way the stone last moved]
	var track: Array = board._stone_cells().values()
	board.score_changed.connect(func(_s: int) -> void:
		var at: Vector2i = board._stone_cells().values()[0]
		if at != track.back():
			track.append(at)
		if int(RunData.round_stats.cur.impacts) >= 1 and track.size() >= 2:
			hit_ways.append([board._stone_ways.values()[0], (track[-1] - track[-2]).sign()]))
	await board._try_swap(flip.swap[0], flip.swap[1])
	await _play_on_idle(board)
	if hit_ways.is_empty() or hit_ways[0][0] != hit_ways[0][1]:
		fails.append("Gravity Flip: [way the stone slams, way it last fell] %s, want the same" % str(hit_ways))
	await _play_on_free(main)

	# Drops that never score are no slam: a bomb blast under a stone, and a bomb swapped
	# into the defuse zone without a match.
	for drop in [["bomb blast", {Vector2i(3, 6): 1}, Vector2i(3, 4)], ["matchless defuse", {Vector2i(3, 4): 5}, Vector2i(3, 3)]]:
		main = await _slam_round({}, Scenarios.board_data({"bombs": drop[1], "stones": {drop[2]: 3}, "cells": {Vector2i(6, 6): 2, Vector2i(7, 5): 2}}))
		board = main.board
		if drop[0] == "bomb blast":
			board.busy = true
			await board.tick_bomb_timers()
			board.busy = false
		else:
			await board._try_swap(Vector2i(3, 4), Vector2i(3, 5))
		await _play_on_idle(board)
		var cur: Dictionary = RunData.round_stats.cur
		if int(cur.impacts) != 0 or int(cur.stone_fall_max) != 0:
			fails.append("%s: slams %d, counted fall %d, want 0 and 0" % [drop[0], int(cur.impacts), int(cur.stone_fall_max)])
		if board.has_active_bomb() or board._stone_at(drop[2]) != null:
			fails.append("%s: the bomb should be gone and the stone should have dropped" % drop[0])
		fails.append_array(_slam_board_problems(board, drop[0]))
		await _play_on_free(main)
	# A blast that breaks a stone pays no Dense Ore, then or with the next stone (#482).
	main = await _slam_round({"upgrades": {"dense_ore": 1}}, Scenarios.board_data({"bombs": {Vector2i(3, 6): 1},
			"stones": {Vector2i(3, 5): 1, Vector2i(0, 0): 1}, "cells": {Vector2i(6, 1): 2, Vector2i(7, 0): 2}}))
	board = main.board
	board.busy = true
	await board.tick_bomb_timers()
	board.busy = false
	if board.count_stones() != 1 or board.score != 0:
		fails.append("Dense Ore: a blast left %d stones and %d points, want 1 and 0" % [board.count_stones(), board.score])
	board._damage_jelly_for_consumable([Vector2i(1, 0)])
	if board.score != 20:
		fails.append("Dense Ore: the next stone paid %d, want its own 20" % board.score)
	await _play_on_free(main)

	# Freeze Frame: a stone that fell before the freeze waits for the thaw, so its slam
	# scores on a full board.
	var hung: Dictionary = Scenarios.board_data({"super_shape": BoardMatcher.SHAPE_SQUARE, "stones": {Vector2i(0, 4): 3},
			"cells": {Vector2i(3, 4): "*", Vector2i(5, 4): 0}})
	for cell in hung.grid[3]:
		if cell.has("su"):
			cell["ef"] = ["freeze_frame"]
	for y in [5, 6, 7]:
		hung.grid[0][y] = null
	main = await _slam_round({"jokers": ["freeze_frame"]}, hung)
	board = main.board
	var holes: Array = []   # per score: [slams so far, empty cells]
	board.score_changed.connect(func(_s: int) -> void:
		holes.append([int(RunData.round_stats.cur.impacts), board.grid.reduce(func(n: int, col: Array) -> int: return n + col.count(null), 0)]))
	await board._apply_gravity("down")
	await board._refill("down")
	await board._resolve_cascade()
	if int(RunData.round_stats.cur.supers) != 1 or holes.is_empty() or holes[0] != [0, 0] or not holes.has([1, 0]) or holes.has([1, 3]):
		fails.append("Freeze Frame: [slams, empty cells] per score %s, want a match, then a slam with no hole" % str(holes))
	fails.append_array(_slam_board_problems(board, "Freeze Frame"))
	await _play_on_free(main)

	# Drought: what a slam breaks goes to the bank, and nothing refills before it is full.
	main = await _slam_round({}, Scenarios.board_data({"cells": {Vector2i(3, 5): 0, Vector2i(3, 7): 0, Vector2i(4, 6): 0},
			"stones": {Vector2i(3, 4): 3}, "board_state": {"wave_threshold": 60}}))
	board = main.board
	RunData.current_boss_id = Bosses.BOSS_WAVE
	await board._try_swap(Vector2i(3, 6), Vector2i(4, 6))
	await _play_on_idle(board)
	var gaps: int = board.grid.reduce(func(n: int, col: Array) -> int: return n + col.count(null), 0)
	var banked: int = int(board.serialize().wave_cleared)
	if int(RunData.round_stats.cur.impacts) != 1 or banked < 6 or gaps != banked:
		fails.append("Drought: %d slams, %d banked, %d empty cells, want 1 slam, at least 6 banked and as many empty" % [int(RunData.round_stats.cur.impacts), banked, gaps])
	await _play_on_free(main)
	RunData.start_new_run()
	print("  stone_slams: %s" % "; ".join(notes))
	return fails


# --- challenge_row (#395) ------------------------------------------------------
# The real ChallengeLabel holds the rainbow chips on one line, at its longest.
func _run_challenge_row() -> Array[String]:
	var fails: Array[String] = []
	Scenarios.apply_setup({"round": 2})
	RunData.pending_challenge_type = RunData.WIN_RAINBOW
	RunData.pending_challenge_tier = 1
	var main: Node = await _round_screen()
	var label: RichTextLabel = main.challenge_label
	label.text = "too long for one line ".repeat(4)
	await tree.process_frame
	if label.get_line_count() < 2:
		fails.append("the measurement does not see a wrapped line")
	for tier in [1, 2, 3]:
		# [per-color target, count of every color]; [0, 0] = all six done.
		for case in [[9, 8], [10, 0], [12, 11], [20, 19], [0, 0]]:
			RunData.apply_win_condition(RunData.WIN_SCORE)
			RunData.apply_challenge(RunData.WIN_RAINBOW, tier)
			RunData.set_win_target(RunData.WIN_RAINBOW, case[0] if case[0] > 0 else 1)
			for c in range(6):
				for i in range(case[1] if case[0] > 0 else 1):
					RunData.bump_rainbow_color(c)
			main._refresh_ui(0)
			await tree.process_frame
			if not label.visible or label.get_line_count() != 1 or label.get_content_height() > label.size.y or label.get_content_width() > label.size.x:
				fails.append("tier %d target %d count %d: %d lines, %d x %d in %s" % [tier, case[0], case[1], label.get_line_count(), label.get_content_width(), label.get_content_height(), label.size])
			else:
				print("      challenge row tier %d target %d count %d: width %d of %d" % [tier, case[0], case[1], label.get_content_width(), int(label.size.x)])
	# As a boss objective the six chips sit in the taller goal row, as icons
	# and counts with no tag left in the text.
	RunData.apply_win_condition(RunData.WIN_RAINBOW)
	main._refresh_ui(0)
	await tree.process_frame
	var goal: RichTextLabel = main.goal_label
	if not goal.visible or goal.get_parsed_text().contains("[") or goal.get_line_count() > 2 or goal.get_content_height() > goal.size.y:
		fails.append("boss rainbow row: %d lines, %d high, reads '%s'" % [goal.get_line_count(), goal.get_content_height(), goal.get_parsed_text()])
	main.free()
	RunData.start_new_run()
	return fails


# --- text_fit (#364) -----------------------------------------------------------
# Every card text fits the normal 3-card shop, measured in the real Shop scene.
# The 4-card layout has the same check in wider_selection_shop (W8).

func _run_text_fit() -> Array[String]:
	var fails: Array[String] = []
	Scenarios.apply_setup({"round": 1})
	var shop: Node = await _open_shop()
	for f in await _card_text_overflow(shop, 0):
		fails.append(str(f))
	# Upgrades: these jokers and Lightning make every one of them offerable.
	for jid in ["hot_cells", "charger", "stonemason", "gardener", "glassblower"]:
		RunData.add_joker(jid)
	for owned in [0, 3]:
		for u in Upgrades.catalog():
			RunData.upgrade_counts = {"lightning": 1}
			RunData.color_starter_copies = [0, 0, 0, 0, 0, 0]
			if u.id == Upgrades.UPGRADE_COLOR_STARTER:
				RunData.color_starter_copies = [owned, owned, owned, owned, owned, owned]
				shop.current_upgrade_color = 0
			else:
				RunData.upgrade_counts[u.id] = owned
			shop.current_upgrade_ids = [u.id]
			if shop._shown_upgrade_ids() != [u.id]:
				if owned > 0:
					continue   # at its limit, so the row hides it (Quicker)
				fails.append("upgrade %s could not be shown" % u.id)
				continue
			shop._refresh_upgrade_row()
			await tree.process_frame
			for key in ["name_label", "desc_label", "status_label"]:
				var label: RichTextLabel = shop._upgrade_cards[0][key]
				if label.get_content_height() > label.size.y:
					fails.append("upgrade %s (%d owned) %s (%d > %d)" % [u.id, owned, key, label.get_content_height(), int(label.size.y)])
	# The boss banner, next to the normal joker row and a longer one.
	for bonus in [0, 3]:
		RunData.bonus_joker_slots = bonus
		for boss in Bosses.catalog():
			RunData.ante_boss_id = boss.id
			shop._refresh_boss_preview()
			await tree.process_frame
			if shop._boss_banner.get_content_height() > shop._boss_banner.size.y:
				fails.append("boss %s banner with %d extra slots (%d > %d)" % [boss.id, bonus, shop._boss_banner.get_content_height(), int(shop._boss_banner.size.y)])
	await _close_shop(shop)
	RunData.start_new_run()
	return fails


# --- tool_windows (#378) -------------------------------------------------------
# The Feedback window, its strips and the Debug Menu, in both moods and with the
# real screens under them.

func _run_tool_windows() -> Array[String]:
	var fails: Array[String] = []
	var before: String = AeroTheme.mood
	var fo = FeedbackOverlay
	var fake = load("res://tests/fake_call_link.gd").new()   # sends nothing
	fo.use_call_link(fake)
	for mood in AeroStyle.MOODS:
		AeroTheme.set_mood(mood)
		Scenarios.apply_setup({"round": 1})
		for scene_name in ["StartMenu", "SettingsScreen", "RoundIntro", "Main", "Shop", "DebugMenu"]:
			var screen: Node = await _round_screen() if scene_name == "Main" else load("res://scenes/%s.tscn" % scene_name).instantiate()
			if scene_name != "Main":
				tree.root.add_child(screen)
			await tree.process_frame
			await tree.process_frame
			var strips: Dictionary = {
				"Feedback": Rect2(fo.button_pos_for(scene_name), fo._button.size),
				"the call strip": Rect2(fo.call_pos_for(scene_name), fo._call_indicator.size),
				"the REC strip": Rect2(fo.rec_pos_for(scene_name), fo.rec_indicator.size),
				"the call message": Rect2(fo.toast_pos_for(scene_name, true), Vector2(fo.TOAST_W, fo.TOAST_H)),
			}
			var others: Array = screen.find_children("*", "Button", true, false)
			if scene_name == "Shop":
				for card in tree.get_nodes_in_group(AeroMotion.LIFT_GROUP):
					others.append(card)
			for strip in strips:
				for c in others:
					if c.is_visible_in_tree() and c.get_global_rect().intersects(strips[strip]):
						fails.append("%s: %s covers %s in %s" % [mood, strip, c.get("text") if c is Button else c.name, scene_name])
			if scene_name == "DebugMenu":
				fails.append_array(_plain_controls(screen, mood))
			screen.free()
		for strip in [fo._call_indicator, fo.rec_indicator]:
			for b in strip.find_children("*", "Button", true, false):
				if not Rect2(Vector2.ZERO, strip.size).encloses(b.get_rect()):
					fails.append("%s: %s hangs out of its strip: %s" % [mood, b.text, b.get_rect()])
		fo._open_modal()
		for joined in [false, true]:
			if joined:
				fake.pretend_joined()
				fo._refresh_call_section()
			await tree.process_frame
			fails.append_array(_plain_controls(fo._modal_layer, mood))
			fails.append_array(_feedback_form_problems(mood))
		fo._close_modal()
		await tree.process_frame
		fake = load("res://tests/fake_call_link.gd").new()
		fo.use_call_link(fake)
	fo.use_call_link(CallLink.new())
	AeroTheme.set_mood(before)
	RunData.start_new_run()
	return fails


# Text that can't be read on the solid sheet, and controls left in the old look.
func _plain_controls(root: Node, mood: String) -> Array[String]:
	var fails: Array[String] = []
	for c in root.find_children("*", "Control", true, false):
		if c is Label and c.text != "":
			for token in ["sheet_top", "sheet_bottom"]:
				var ink: Color = c.get_theme_color("font_color") * c.modulate
				var a: float = ink.srgb_to_linear().get_luminance()
				var b: float = AeroStyle.color(token, mood).srgb_to_linear().get_luminance()
				if (maxf(a, b) + 0.05) / (minf(a, b) + 0.05) < 4.5:
					fails.append("%s: '%s' is hard to read" % [mood, c.text.left(30)])
					break
		elif (c is Button or c is LineEdit or c is TextEdit) and c.theme_type_variation == &"":
			fails.append("%s: %s '%s' has the old look" % [mood, c.get_class(), c.text])
	return fails


func _feedback_form_problems(mood: String) -> Array[String]:
	var fails: Array[String] = []
	var fo = FeedbackOverlay
	var panel: Panel = fo._send_button.get_parent()
	var shown: Array = panel.get_children().filter(func(c): return c.visible)
	for i in range(shown.size()):
		var r: Rect2 = shown[i].get_rect()
		if not Rect2(Vector2.ZERO, panel.size).encloses(r):
			fails.append("%s: %s hangs out of the form" % [mood, shown[i]])
		for j in range(i + 1, shown.size()):
			if r.intersects(shown[j].get_rect()):
				fails.append("%s: %s overlaps %s %s" % [mood, shown[i], shown[j], shown[i].get("text")])
	for b in [fo._send_button, fo._cancel_button]:
		if b.size.y < 40.0:
			fails.append("%s: %s is too low for round ends" % [mood, b.text])
	# Every message the form can show fits its place, two lines at most.
	var messages: Array = [CallLink.TEXT_JOINING, CallLink.TEXT_NOT_FOUND, CallLink.TEXT_ENDED, CallLink.TEXT_FULL, CallLink.TEXT_REFUSED, fo.CALL_CODE_HELP,
			"Please describe the feedback first.", "Please keep it under 1000 characters (now 12345).", "Couldn't send (network error 31). Try again?",
			fo.hive_result_text(HTTPRequest.RESULT_TIMEOUT, 0), fo.hive_result_text(HTTPRequest.RESULT_CANT_CONNECT, 0), fo.hive_result_text(0, 429), fo.hive_result_text(0, 503)]
	for msg in messages:
		fo._status_label.text = msg
		if fo._status_label.get_minimum_size().y > fo.call_modal_rects().status.size.y:
			fails.append("%s: the message does not fit: %s" % [mood, msg])
	fo._status_label.text = ""
	for text in [CallScreen.TEXT_ENDED, CallScreen.TEXT_UNAVAILABLE, fo.RECORD_TEXT + fo.RECORD_TYPED_NOTE]:
		fo._call_record_text.text = text
		if fo._call_record_text.get_minimum_size().y > fo.call_modal_rects().call_record_text.size.y:
			fails.append("%s: the recording text does not fit: %s" % [mood, text])
	fo._refresh_record_row()
	return fails


# --- shop_look (#368) ----------------------------------------------------------
# The real Shop in both moods, with four offers, eight joker slots, every item
# owned and the Reroll boss button showing.

func _run_shop_look() -> Array[String]:
	var fails: Array[String] = []
	var before: String = AeroTheme.mood
	for mood in AeroStyle.MOODS:
		AeroTheme.set_mood(mood)
		Scenarios.apply_setup({"round": 1, "jokers": ["edge_case", "mirror", "sniper"]})
		RunData.joker_modifiers["sniper"] = {"is_negative": true}
		RunData.bonus_joker_slots = 3
		RunData.gold = 50
		RunData.purchased_vouchers.append_array([Vouchers.VOUCHER_WIDER_SELECTION, Vouchers.VOUCHER_CRYSTAL_BALL])
		for item in Items.catalog():
			(RunData.consumables if item.category == "consumable" else RunData.permanent_items).append(item.id)
		RunData.set_shop_state(["relay", "reshuffle", "mult_circle", ""], 0, [{"is_negative": true}, {}, {}, {}], ["blast", "spark", "lightning"])
		var shop: Node = await _open_shop()
		for label in shop.find_children("*", "RichTextLabel", true, false):
			var shown: String = label.get_parsed_text()
			if shown.contains("[hint") or shown.contains("[color") or shown.contains("[/"):
				fails.append("%s: %s shows a raw tag: %s" % [mood, label.name, shown.left(60)])
		# Every item you own is on the Items list, consumables too (#470).
		var owned_text: String = shop.items_label.get_parsed_text()
		for item in Items.catalog():
			if item.category == "consumable" and not owned_text.contains(item.name):
				fails.append("%s: the Items list leaves out %s" % [mood, item.name])
		# It fits its panel without scrolling, whatever you hold: a short list in the usual
		# size, a full bag in small text.
		var held: Array = RunData.consumables.duplicate()
		var passives: Array = RunData.permanent_items.duplicate()
		# The last number: copies of the Color Starter in each color; in all six it is the widest line.
		var bags: Array = [
			["two items", held.slice(0, 1), passives.slice(0, 1), {}, 0, 16, 0],
			["every consumable", held, [], {}, 0, 12, 0],
			["two of every consumable and more", held + held, passives.slice(0, 4), {"sow": 2, "blast": 1, "spark": 3, "stone_starter": 1}, 2, 11, 16],
		]
		for bag in bags:
			RunData.consumables.assign(bag[1])
			RunData.permanent_items.assign(bag[2])
			RunData.upgrade_counts = bag[3]
			RunData.pending_banked_swaps = bag[4]
			RunData.color_starter_copies = [bag[6], bag[6], bag[6], bag[6], bag[6], bag[6]]
			shop._refresh_items_label()
			var il: RichTextLabel = shop.items_label
			var font: int = il.get_theme_font_size("normal_font_size")
			if il.get_content_height() > il.size.y or font < bag[5]:
				fails.append("%s: the Items list with %s is %d px high in %d, at text size %d" % [mood, bag[0], il.get_content_height(), il.size.y, font])
		# The joker row grows with bonus slots; the panel makes room and every consumable still fits.
		RunData.consumables.assign(held)
		RunData.permanent_items.clear()
		RunData.upgrade_counts = {}
		RunData.color_starter_copies = [0, 0, 0, 0, 0, 0]
		RunData.pending_banked_swaps = 0
		var bonus: int = RunData.bonus_joker_slots
		for extra in range(0, 16):
			RunData.bonus_joker_slots = extra
			shop._refresh_all()
			var strip: Rect2 = Rect2()
			for slot in shop.get_node("JokerSlots").get_children():
				if slot is Control and slot.visible:
					strip = slot.get_global_rect() if strip.size == Vector2.ZERO else strip.merge(slot.get_global_rect())
			var slots: int = RunData.JOKER_SLOT_LIMIT + extra
			var il: RichTextLabel = shop.items_label
			var panel: Rect2 = shop.get_node("ItemsPanel").get_global_rect()
			if absf(strip.size.x - JokerHud.row_width(slots)) > 1.0:
				fails.append("%s: the joker row is %d px wide with %d slots" % [mood, int(strip.size.x), slots])
			if panel.intersects(strip) or not panel.encloses(il.get_global_rect()):
				fails.append("%s: with %d joker slots the Items panel %s runs into them %s, or its text %s leaves it" % [mood, slots, panel, strip, il.get_global_rect()])
			if il.get_content_height() > il.size.y:
				fails.append("%s: with %d joker slots every consumable is %d px high in %d" % [mood, slots, il.get_content_height(), il.size.y])
		RunData.bonus_joker_slots = bonus
		shop._refresh_all()
		if shop.find_children("*", "ColorRect", false, false).size() > 0:
			fails.append("%s: a full-screen background hides the sky" % mood)
		# Every button keeps its round ends (40 px), stays in its card and off the others.
		var buttons: Array = []
		for b in shop.find_children("*", "Button", true, false):
			if b.is_visible_in_tree():
				buttons.append(b)
		for i in range(buttons.size()):
			var r: Rect2 = buttons[i].get_global_rect()
			if r.size.y < 40.0:
				fails.append("%s: '%s' is only %d px high" % [mood, buttons[i].text, int(r.size.y)])
			if buttons[i].get_parent() is Panel and not buttons[i].get_parent().get_global_rect().grow(-6.0).encloses(r):
				fails.append("%s: '%s' touches the edge of %s" % [mood, buttons[i].text, buttons[i].get_parent().name])
			for j in range(i + 1, buttons.size()):
				if r.intersects(buttons[j].get_global_rect()):
					fails.append("%s: '%s' and '%s' overlap" % [mood, buttons[i].text, buttons[j].text])
		var feedback := Rect2(FeedbackOverlay.button_pos_for("Shop"), Vector2(FeedbackOverlay.BUTTON_W, FeedbackOverlay.BUTTON_H))
		for card in shop._upgrade_cards:
			if card.root.get_global_rect().intersects(feedback):
				fails.append("%s: the Feedback button covers an upgrade card" % mood)
		var row: Rect2 = shop._joker_hud._slots_root.get_node("Slot1").get_global_rect()
		if not shop.get_node("BossPanel").visible or shop.get_node("BossPanel").get_global_rect().intersects(row):
			fails.append("%s: the boss banner is hidden or runs under the joker row" % mood)
		var rim: StyleBoxFlat = shop._joker_hud._slots_root.get_node("Slot3").get_theme_stylebox("panel")
		if rim.border_color != Color(GameUI.NEGATIVE_HEX):
			fails.append("%s: a Negative joker lost its magenta rim" % mood)
		var tip: Panel = shop.joker_tooltip
		if tip.theme_type_variation != &"SheetPanel" or tip.has_theme_stylebox_override("panel"):
			fails.append("%s: the joker tooltip is not a solid sheet" % mood)
		# Hover text wraps instead of running across the screen (#396).
		var hover: Control = shop._upgrade_cards[0].root
		var tip_rect: Rect2 = await _hover_tooltip(hover)
		if tip_rect.size == Vector2.ZERO:
			fails.append("%s: hovering an upgrade shows no tooltip" % mood)
		elif tip_rect.size.x > 440.0 or not Rect2(0, 0, 1280, 800).encloses(tip_rect):
			fails.append("%s: the upgrade tooltip is too wide or off the screen: %s" % [mood, tip_rect])
		if ThemeDB.get_project_theme().get_stylebox("panel", "TooltipPanel").get("texture") != AeroStyle.sheet_box(mood).texture:
			fails.append("%s: hover text is not on a solid sheet" % mood)
		# A joker offer card explains itself on hover, over its labels too (#407).
		_mouse(InputEventMouseMotion.new(), Vector2.ZERO)
		await tree.process_frame
		var offer: Control = shop.cards[0].root
		var offer_rect: Rect2 = await _hover_tooltip(shop.cards[0].name_label)
		if offer.tooltip_text == "" or offer_rect.size == Vector2.ZERO:
			fails.append("%s: hovering a joker offer's name shows no tooltip" % mood)
		elif offer_rect.size.x > 440.0 or not Rect2(0, 0, 1280, 800).encloses(offer_rect):
			fails.append("%s: the joker offer tooltip is too wide or off the screen: %s" % [mood, offer_rect])
		await _close_shop(shop)
	AeroTheme.set_mood(before)
	RunData.start_new_run()
	return fails


# Rests the mouse on `c` (between its labels) until its tooltip opens; returns the
# tooltip's rectangle, or an empty one when none came.
func _hover_tooltip(c: Control) -> Rect2:
	for step in [Vector2.ZERO, Vector2.ONE]:
		var move := InputEventMouseMotion.new()
		move.position = c.get_global_rect().position + Vector2(4, 4) + step
		move.global_position = move.position
		move.relative = Vector2.ONE
		tree.root.push_input(move, true)
		await tree.process_frame
	# It opens after 0.5 s: look every frame, and give it 1 s before calling it missing.
	var limit: SceneTreeTimer = tree.create_timer(1.0)
	while limit.time_left > 0.0:
		await tree.process_frame
		for p in tree.root.find_children("*", "PopupPanel", true, false):
			if p.theme_type_variation == &"TooltipPanel" and p.visible and not p.is_queued_for_deletion():
				await tree.process_frame   # let its wrapped text settle its size
				return Rect2(p.position, p.size)
	return Rect2()


# --- seed_hud (#391) -----------------------------------------------------------
# A real swap in the real Main scene hatches a seed. What Main shows is read at
# the moment of the hatch, not after something else has refreshed the screen.

func _run_seed_hud() -> Array[String]:
	var fails: Array[String] = []
	for case in [["joker", "rare"], ["consumable", "uncommon"]]:
		var kind: String = case[0]
		var sc: Dictionary = Scenarios.by_name("seed_hatch_joker").duplicate(true)
		sc.board_state = {"seed_hatch": kind, "seeds": [[4, 3, case[1], 1]]}
		seed(SEED)
		Scenarios.apply_setup(sc)
		RunData.animation_speed_multiplier = 0.01
		var main: Node = await _round_screen()
		await _play_on_idle(main.board)
		main.target_score = 1 << 30
		main.board.deserialize(Scenarios.board_data(sc))
		await tree.process_frame
		if main.board.get_node("SeedBadgeLayer").z_index <= 0:
			fails.append("the seed icons are not drawn over the candies")
		var seen: Array = []
		# Connected after Main's own handler, so this reads what it left.
		main.board.seed_hatched.connect(func(_cell: Vector2i, res: Dictionary):
			var button: Button = _consumable_button(main, str(res.get("id", "")))
			seen.append({"res": res, "hint": main.hint_label.text,
					"slot": (main.joker_slots_root.get_node("Slot1/NameLabel") as Label).text,
					"button": button != null and button.visible}))
		seed(SEED)
		await main.board._try_swap(sc.swap[0], sc.swap[1])
		await _play_on_idle(main.board)
		if seen.size() != 1 or str(seen[0].res.kind) != kind:
			fails.append("%s: want one %s hatch, got %s" % [kind, kind, str(seen)])
		else:
			var got: Dictionary = seen[0]
			var want_hint: String = "Seed hatched: %s" % SeedData.hatch_text(got.res)
			if got.hint != want_hint:
				fails.append("%s: the hint reads '%s', want '%s'" % [kind, got.hint, want_hint])
			if kind == "joker" and got.slot != str(Jokers.by_id(str(got.res.id)).name):
				fails.append("joker: the first joker slot shows '%s' after hatching %s" % [got.slot, got.res.id])
			if kind == "consumable" and not got.button:
				fails.append("consumable: no button for the hatched %s" % got.res.id)
		if kind == "consumable":
			# Which consumable the seed gives is random, so announce every one it can.
			for it in Items.catalog():
				if it.category != "consumable" or it.rarity != SeedData.UNCOMMON:
					continue
				RunData.consumables = [it.id]
				main.board.seed_hatched.emit(Vector2i.ZERO, {"kind": "consumable", "id": it.id})
				var button: Button = _consumable_button(main, str(it.id))
				if button == null or not button.visible:
					fails.append("consumable: no button for %s" % it.id)
			# An older shuffle notice's timer must not wipe a newer hatch hint.
			main._on_board_shuffled()
			main.hint_label.text = "Seed hatched: +5 gold"
			await tree.create_timer(2.7).timeout
			if main.hint_label.text != "Seed hatched: +5 gold":
				fails.append("a shuffle timer replaced the hatch hint with '%s'" % main.hint_label.text)
		main.queue_free()
		await tree.process_frame
	RunData.start_new_run()
	return fails


# The HUD button that uses consumable `id`; null when Main has none.
func _consumable_button(main: Node, id: String) -> Button:
	return main.item_button(id)


# --- covered_hover (#431, #434) --------------------------------------------------
# The mouse rests on an upgrade card, then on a joker. Each lights up, stops while a
# pop-up is open over the shop, and lights up again once it closes. The same for a super
# candy's tooltip in a round.

func _run_covered_hover() -> Array[String]:
	var fails: Array[String] = []
	Scenarios.apply_setup({"round": 1, "jokers": ["edge_case"]})
	RunData.gold = 50
	RunData.set_shop_state(["relay", "reshuffle", "mult_circle", ""], 0, [{}, {}, {}, {}], ["blast", "spark", "lightning"])
	var shop: Node = await _open_shop()
	var glossary: Array = []
	var popups: Dictionary = {
		"Feedback": [FeedbackOverlay._open_modal, FeedbackOverlay._close_modal],
		"Glossary": [func(): glossary.append(GameUI.open_text_modal(shop, "Glossary", "text")), func(): glossary.pop_back().queue_free()],
	}
	var card: Control = shop._upgrade_cards[0].root
	var slot: Control = shop._joker_hud._slots_root.get_node("Slot1")
	for target in [card, slot]:
		var what: String = "upgrade card" if target == card else "joker"
		var at: Vector2 = target.get_global_rect().position + Vector2(8, 8)
		var frame: Panel = target.get_node("HoverFrame")
		if not await _lit(shop, at, frame):
			fails.append("the %s does not light up under the mouse" % what)
		for popup in popups:
			popups[popup][0].call()
			await tree.process_frame
			if await _lit(shop, at, frame):
				fails.append("the %s lights up under the %s window" % [what, popup])
			if target == slot and shop.joker_tooltip.visible:
				fails.append("the joker tooltip shows under the %s window" % popup)
			popups[popup][1].call()
			await tree.process_frame
			if not await _lit(shop, at, frame):
				fails.append("the %s stays dark after the %s window closed" % [what, popup])
	_mouse(InputEventMouseMotion.new(), Vector2.ZERO)
	await _close_shop(shop)
	fails.append_array(await _covered_super_candy())
	RunData.start_new_run()
	return fails


func _covered_super_candy() -> Array[String]:
	var fails: Array[String] = []
	Scenarios.apply_setup({"round": 1})
	var main: Node = await _round_screen()
	await _play_on_idle(main.board)
	var cell := Vector2i(4, 4)
	main.board.grid[cell.x][cell.y].is_super = true
	var glossary: Array = []
	var popups: Dictionary = {
		"Feedback": [FeedbackOverlay._open_modal, FeedbackOverlay._close_modal],
		"Glossary": [func(): glossary.append(GameUI.open_text_modal(main, "Glossary", "text")), func(): glossary.pop_back().queue_free()],
	}
	if not await _super_text(main, cell):
		fails.append("a super candy shows no text under the mouse")
	for popup in popups:
		popups[popup][0].call()
		await tree.process_frame
		if await _super_text(main, cell):
			fails.append("a super candy shows its text under the %s window" % popup)
		popups[popup][1].call()
		await tree.process_frame
		if not await _super_text(main, cell):
			fails.append("a super candy shows no text after the %s window closed" % popup)
	_mouse(InputEventMouseMotion.new(), Vector2.ZERO)
	main.queue_free()
	await tree.process_frame
	return fails


# As _lit, for the super candy at `cell`: is its tooltip on screen?
func _super_text(main: Node, cell: Vector2i) -> bool:
	var local: Vector2 = main.board._grid_to_pos(cell.x, cell.y)
	for step in [Vector2.ZERO, Vector2.ONE]:
		_mouse(InputEventMouseMotion.new(), main.board.get_global_transform() * local + step)
		await tree.process_frame
	main.board._update_super_candy_hover(local)
	return main.sc_tooltip.visible


# Headless, get_mouse_position() never moves, so the shop's two hover functions get the
# position from here. What the mouse is over does follow the events.
func _lit(shop: Node, at: Vector2, frame: Panel) -> bool:
	for step in [Vector2.ZERO, Vector2.ONE]:
		_mouse(InputEventMouseMotion.new(), at + step)
		await tree.process_frame
	shop._update_upgrade_hover(at)
	shop._joker_hud.update_hover(at)
	return frame.visible


# --- swipe (#429) ----------------------------------------------------------------
# Drag to swap in the real round screen, through the same events a mouse sends.

func _run_swipe() -> Array[String]:
	var fails: Array[String] = []
	var real_path: String = Settings.path
	Settings.path = "user://swipe_check_tmp.cfg"
	Settings.clear_cache()
	Settings.set_drag_swap_enabled(true)
	Scenarios.apply_setup({"round": 1})
	var main: Node = await _round_screen()
	await _play_on_idle(main.board)
	var swaps: Array = []
	main.board._swap_hook = func(a: Vector2i, b: Vector2i): swaps.append([a, b])
	var from := Vector2i(1, 4)
	var at: Vector2 = main.board.get_global_transform() * main.board._grid_to_pos(from.x, from.y)
	# [jokers, how far the mouse goes, the cell it should swap with]
	for case in [[[], Vector2(-30, 8), Vector2i(0, 4)], [[], Vector2(-330, 20), Vector2i(0, 4)],
			[[], Vector2(12, 170), Vector2i(1, 5)], [[], Vector2(6, 6), null],
			[["long_reach"], Vector2(-330, 20), Vector2i(0, 4)], [["long_reach"], Vector2(150, 0), Vector2i(3, 4)]]:
		RunData.joker_slots = case[0]
		swaps.clear()
		_left_button(true, at)
		for part in [0.5, 1.0]:
			_drag_to(at + case[1] * part)
			await tree.process_frame
		_left_button(false, at + case[1])
		var want: Array = [] if case[2] == null else [[from, case[2]]]
		if swaps != want or main.board._drag_origin != Vector2i(-1, -1):
			fails.append("jokers %s, drag %s: swapped %s, want %s" % [case[0], case[1], swaps, want])
	# The button was let go outside the window: the next move is not a swipe.
	RunData.joker_slots = []
	swaps.clear()
	_left_button(true, at)
	_mouse(InputEventMouseMotion.new(), at + Vector2(60, 0))
	if not swaps.is_empty() or main.board._drag_origin != Vector2i(-1, -1):
		fails.append("moving without the button held still swapped: %s" % str(swaps))
	_mouse(InputEventMouseMotion.new(), Vector2.ZERO)
	main.queue_free()
	await tree.process_frame
	DirAccess.remove_absolute(Settings.path)
	Settings.path = real_path
	Settings.clear_cache()
	RunData.start_new_run()
	return fails


func _left_button(down: bool, at: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = down
	_mouse(event, at)


func _drag_to(at: Vector2) -> void:
	var move := InputEventMouseMotion.new()
	move.button_mask = MOUSE_BUTTON_MASK_LEFT
	_mouse(move, at)


# --- sfx (#426) ----------------------------------------------------------------
# Which sounds real swaps start, read from Sfx.history.

func _run_sfx() -> Array[String]:
	var fails: Array[String] = []
	var real_path: String = Settings.path
	Settings.path = "user://sfx_check_tmp.cfg"
	DirAccess.remove_absolute(Settings.path)
	Settings.clear_cache()
	var heard: Array = []
	var listen: Callable = func(kind: String, _pitch: float) -> void: heard.append(kind)
	Sfx.played.connect(listen)

	# Three waves off one swap: a plip, then a pop per wave and a chime per follow-on.
	heard.clear()
	Sfx.history.clear()
	fails.append_array(await _run_one(Scenarios.by_name("square_no_joker")))
	if heard != ["plip", "pop", "chime", "pop", "chime", "pop"]:
		fails.append("a two-step cascade sounded %s" % str(heard))
	var pitches: Array = Sfx.history.filter(func(e: Dictionary) -> bool: return e.kind == "chime") \
			.map(func(e: Dictionary) -> float: return e.pitch)
	if pitches.size() != 2 or pitches[0] != 1.0 or pitches[1] <= pitches[0]:
		fails.append("chime pitches %s, want them to climb from 1" % str(pitches))
	if Sfx.history.any(func(e: Dictionary) -> bool: return not e.audible):
		fails.append("a sound was logged with no player playing it: %s" % str(Sfx.history))

	heard.clear()
	fails.append_array(await _run_one(Scenarios.by_name("glass_shatter")))
	if heard.slice(0, 3) != ["plip", "clink", "pop"] or heard.count("clink") != 1:
		fails.append("a glass shatter sounded %s" % str(heard))

	# Ten shells breaking in one wave are one clink.
	heard.clear()
	fails.append_array(await _run_one(Scenarios.by_name("glass_chain_cap")))
	if heard.count("clink") != 1 or heard.count("pop") != 1:
		fails.append("a ten-shell chain sounded %s" % str(heard))

	heard.clear()
	fails.append_array(await _run_one({"name": "sfx_super_forms", "jokers": ["row_clearer"],
			"cells": {Vector2i(0, 3): 1, Vector2i(3, 3): 1, Vector2i(2, 4): 1},
			"swap": [Vector2i(2, 4), Vector2i(2, 3)], "expect": {}}))
	if heard.slice(0, 3) != ["plip", "pop", "clink"] or heard.count("clink") != 1:
		fails.append("a swap that makes a super sounded %s" % str(heard))

	# A swap that goes back plips once; a consumable on a glass candy does not plip.
	Scenarios.apply_setup({"round": 1, "jokers": []})
	RunData.animation_speed_multiplier = 0.01
	var main: Node = await _round_screen()
	main.target_score = 1 << 30
	await _play_on_idle(main.board)
	main.board.deserialize(Scenarios.board_data({}))
	await tree.process_frame
	heard.clear()
	await main.board._try_swap(Vector2i(0, 0), Vector2i(1, 0))
	if heard != ["plip"]:
		fails.append("a reverted swap sounded %s" % str(heard))
	main.board.spawn_glass(Vector2i(3, 3))
	await tree.process_frame
	heard.clear()
	await main.board._handle_cherry_pick_click(Vector2i(3, 3))
	await _play_on_idle(main.board)
	if heard.slice(0, 2) != ["clink", "pop"] or heard.has("plip"):
		fails.append("Cherry Pick on a glass candy sounded %s" % str(heard))
	await _play_on_free(main)

	# Quiet is softer. Off starts no player at all.
	for level in [Settings.SFX_QUIET, Settings.SFX_OFF]:
		Settings.set_sfx_level(level)
		for p in Sfx.get_children():
			p.stop()
		heard.clear()
		Sfx.history.clear()
		fails.append_array(await _run_one(Scenarios.by_name("glass_shatter")))
		var volumes: Array = Sfx.history.map(func(e: Dictionary) -> float: return e.volume_db)
		if level == Settings.SFX_QUIET and (volumes.is_empty() or volumes.any(func(v: float) -> bool: return v != Sfx.QUIET_DB)):
			fails.append("Quiet played at %s" % str(volumes))
		var playing: int = Sfx.get_children().filter(func(p: Node) -> bool: return p.playing).size()
		if level == Settings.SFX_OFF and (not heard.is_empty() or not volumes.is_empty() or playing != 0):
			fails.append("Off still sounded %s, %d players running" % [heard, playing])

	Sfx.played.disconnect(listen)
	DirAccess.remove_absolute(Settings.path)
	Settings.path = real_path
	Settings.clear_cache()
	RunData.start_new_run()
	return fails


# --- candy_redraw (#471) -------------------------------------------------------

# A tile is drawn once per state and its moving parts only move. Each step below
# changes one tile that stays: it must redraw, and keep only the moving parts of
# its new state.
func _run_candy_redraw() -> Array[String]:
	var fails: Array[String] = []
	var scene: PackedScene = load("res://scenes/Tile.tscn")
	var tile: Tile = scene.instantiate()
	var draws: Array[int] = [0]
	tile.draw.connect(func() -> void: draws[0] += 1)
	tree.root.add_child(tile)
	var was_mood: String = AeroTheme.mood
	var was_blackout: int = RunData.blackout_color
	RunData.blackout_color = -1
	AeroTheme.set_mood(AeroStyle.DAY)
	await _frames(3)
	# Each step: what changes, the change, and the parts it leaves moving.
	var steps: Array = [
		["another colour", func() -> void: tile.set_type(2), []],
		["shiny", func() -> void: tile.set_shiny(true), ["gold"]],
		["charged", func() -> void: tile.set_charged(true), ["charge0", "charge1", "gold"]],
		["selected", func() -> void: tile.set_selected(true), ["charge0", "charge1", "gold", "select_back", "select_glow", "select_ring"]],
		["let go", func() -> void: tile.set_selected(false), ["charge0", "charge1", "gold"]],
		["super", func() -> void: tile.mark_super("4", []), ["charge0", "charge1", "halo", "sparkle0", "sparkle1", "sparkle2", "wedges"]],
		["plain again", func() -> void:
			tile.clear_super()
			tile.set_shiny(false)
			tile.set_charged(false), []],
		["wildcard", func() -> void: tile.set_wildcard(true), ["halo", "wedges"]],
		["cotton candy", func() -> void:
			tile.set_wildcard(false)
			tile.set_cotton_candy(true), ["halo", "halo_outer", "swirl"]],
		["a calm bomb", func() -> void:
			tile.set_cotton_candy(false)
			tile.set_bomb(true, 3), []],
		["a bomb tick", func() -> void: tile.tick_bomb(), ["fuse_spark", "urgency"]],
		["a stone", func() -> void: tile.set_stone(true, 3), []],
		["a cracked stone", func() -> void: tile.hit_stone(), []],
		["a candy again", func() -> void: tile.set_stone(false), []],
		["glass", func() -> void: tile.set_glass(true), []],
		["super again", func() -> void:
			tile.set_glass(false)
			tile.mark_super("4", []), ["halo", "sparkle0", "sparkle1", "sparkle2", "wedges"]],
		["the mood", func() -> void: AeroTheme.set_mood(AeroStyle.NIGHT), ["halo", "sparkle0", "sparkle1", "sparkle2", "wedges"]],
		["shiny again", func() -> void:
			tile.clear_super()
			tile.set_shiny(true), ["gold"]],
		["its colour blacked out", func() -> void: RunData.blackout_color = tile.type, ["blackout", "gold"]],
		["the blackout over", func() -> void: RunData.blackout_color = -1, ["gold"]],
		["frozen", func() -> void: tile.set_freeze(3), ["gold"]],
		["a swap off the freeze", func() -> void: tile.set_freeze(2), ["gold"]],
		["thawed", func() -> void: tile.set_freeze(0), ["gold"]],
		["a virus", func() -> void:
			tile.set_shiny(false)
			tile.set_virus(true), []],
		["cured", func() -> void: tile.set_virus(false), []],
	]
	for step in steps:
		var before: int = draws[0]
		step[1].call()
		await _frames(3)
		if draws[0] == before:
			fails.append("%s: the tile kept its old drawing" % step[0])
		var parts: Array = tile.moving_parts().keys()
		parts.sort()
		if parts != step[2]:
			fails.append("%s: moving parts %s, want %s" % [step[0], parts, step[2]])
		var settled: int = draws[0]
		var moved_from: String = var_to_str(tile.moving_parts())
		await tree.create_timer(0.15, true, false, true).timeout
		if draws[0] != settled:
			fails.append("%s: redrawn %d times with nothing changed" % [step[0], draws[0] - settled])
		if not step[2].is_empty() and var_to_str(tile.moving_parts()) == moved_from:
			fails.append("%s: nothing moved" % step[0])
	AeroTheme.set_mood(was_mood)
	RunData.blackout_color = was_blackout
	tile.queue_free()
	return fails


func _frames(count: int) -> void:
	for i in range(count):
		await tree.process_frame


# --- burst_effects (#473) ------------------------------------------------------

func _run_burst_effects() -> Array[String]:
	var fails: Array[String] = []
	var pos := func(c: Vector2i) -> Vector2: return Vector2(c) * 72.0
	var line: Array = [[Vector2i(0, 0), Vector2i(1, 1)]]
	var blast := BlastOverlay.new()
	var glass := GlassOverlay.new()
	var slam := SlamOverlay.new()
	var bolts := LightningOverlay.new()
	var plays: Dictionary = {
		blast: func(shapes: int, time: float): blast.play([Vector2i(1, 1), Vector2i(4, 4)].slice(0, shapes), pos, 72.0, time),
		glass: func(shapes: int, time: float): glass.play((line + line).slice(0, shapes), pos, time),
		slam: func(shapes: int, time: float): slam.play([{"cell": Vector2i(1, 1), "hits": [Vector2i(2, 1)]}, {"cell": Vector2i(4, 4), "hits": []}].slice(0, shapes), pos, 72.0, time),
		bolts: func(shapes: int, time: float): await bolts.play((line + line).slice(0, shapes), pos, time),
	}
	for fx: BurstOverlay in plays:
		var name: String = fx.get_script().get_global_name()
		tree.root.add_child(fx)
		for row in [[0, 0.1], [1, 0.0]]:
			plays[fx].call(row[0], row[1])
			if fx.is_playing():
				fails.append("%s: plays with %d shapes over %s s" % [name, row[0], row[1]])
		# A long play cut short by a new one: only the new shapes, from the start, and they end on time.
		if fx != bolts:
			plays[fx].call(1, 60.0)
			fx._set_t(0.5)
		var ended: Array = []
		var play := func() -> void:
			await plays[fx].call(2, 0.1)
			ended.append(fx.is_playing())
		play.call()
		if fx._shapes.size() != 2 or fx._t != 0.0:
			fails.append("%s: started with %d shapes at %s" % [name, fx._shapes.size(), fx._t])
		if (fx == bolts) != ended.is_empty():
			fails.append("%s: play() returned at once: %s" % [name, not ended.is_empty()])
		await _wait_for("%s to end" % name, func() -> bool: return not fx.is_playing())
		await tree.process_frame
		if fx._t != 1.0 or ended.size() != 1 or (fx == bolts and ended[0]):
			fails.append("%s: ended at %s, play() returned %s" % [name, fx._t, ended])
		fx.queue_free()
	return fails


# --- juice (#369) --------------------------------------------------------------
# The same swaps with and without effects must end on the same board and score.

func _run_juice() -> Array[String]:
	var fails: Array[String] = []
	var real_path: String = Settings.path
	Settings.path = "user://juice_check_tmp.cfg"
	DirAccess.remove_absolute(Settings.path)
	Settings.clear_cache()
	for name in ["mirror_row_clearer", "lightning_cap", "glass_chain_cap", "paint_chain_total", "seed_hatch_gold"]:
		var ends: Array = []
		for reduced in [false, true]:
			Settings.set_reduce_motion(reduced)
			_fx_seen = 0
			for f in await _run_one(Scenarios.by_name(name)):
				fails.append("%s, reduce motion %s: %s" % [name, reduced, f])
			ends.append(last_detail)
			if reduced == (_fx_seen > 0):
				fails.append("%s: %d pop effects with reduce motion %s" % [name, _fx_seen, reduced])
		if ends[0] != ends[1]:
			fails.append("%s ends differently with effects (%s) and without (%s)" % [name, ends[0], ends[1]])
	# Effects clean up after themselves.
	Settings.set_reduce_motion(false)
	RunData.animation_speed_multiplier = 0.1
	var fx := AeroFx.new()
	tree.root.add_child(fx)
	var b := Board.new()   # Score Burst shows its points; restoring a saved score does not
	b._fx = fx
	b.add_score(500)
	var silent: int = fx.count()
	b.add_score(100, true)
	if silent != 0 or fx.count() != 1:
		fails.append("score popups: %d for a restored score, %d after Score Burst" % [silent, fx.count()])
	b.free()
	for i in range(100):
		fx.pop(Vector2(200, 200), Color.RED, true)
		fx.score_popup(Vector2(200, 200), 100)
		fx.reward_popup(Vector2(200, 200), "+5 gold", Color.GREEN)
	await tree.create_timer(0.4).timeout
	if fx.count() != 0 or fx.get_child_count() != 0:
		fails.append("%d effects and %d nodes are left over" % [fx.count(), fx.get_child_count()])
	# A seed reward (#391) rises and grows in; with Reduce motion it stands still.
	for reduced in [false, true]:
		Settings.set_reduce_motion(reduced)
		fx.reward_popup(Vector2(200, 200), "+5 gold", Color.GREEN)
		var reward: Node2D = fx._rewards.back()
		await tree.create_timer(0.08).timeout
		var moved: bool = reward.position != Vector2(200, 200) or reward.scale != Vector2.ONE
		if moved == reduced:
			fails.append("seed reward with reduce motion %s: at %s, scale %s" % [reduced, reward.position, reward.scale])
		await tree.create_timer(0.3).timeout
	Settings.set_reduce_motion(false)
	fx.queue_free()
	RunData.animation_speed_multiplier = 1.0
	# Hover: a Buy button and its card grow, and go back; Reduce motion stops it.
	for reduced in [false, true]:
		Settings.set_reduce_motion(reduced)
		Scenarios.apply_setup({"round": 1, "jokers": []})
		RunData.gold = 500
		RunData.set_shop_state(["edge_case", "sniper", "mult_circle"], 0, [{}, {}, {}], ["blast"])
		var shop: Node = await _open_shop()
		var card: Panel = shop.get_node("Card1")
		var buy: Button = card.get_node("BuyButton")
		var motion := AeroMotion.new()   # not in the tree, so the real mouse stays out of it
		motion.update(buy)
		await tree.create_timer(AeroMotion.TIME * 2.0).timeout
		var grown: bool = buy.scale.x > 1.01 and card.scale.x > 1.005
		if grown == reduced:
			fails.append("hover with reduce motion %s: button %.3f, card %.3f" % [reduced, buy.scale.x, card.scale.x])
		motion.update(null)
		await tree.create_timer(AeroMotion.TIME * 2.0).timeout
		if not buy.scale.is_equal_approx(Vector2.ONE) or not card.scale.is_equal_approx(Vector2.ONE):
			fails.append("a button or card stays grown after the mouse leaves")
		motion.free()
		await _close_shop(shop)
	Settings.set_reduce_motion(false)
	for x in [2.0, 298.0, -3.0]:
		if not await _click_near_edge(x):
			fails.append("a click at x %.0f of a 300 px button is lost" % x)
	DirAccess.remove_absolute(Settings.path)
	Settings.path = real_path
	Settings.clear_cache()
	RunData.start_new_run()
	return fails


# Presses a hovered button `x` px from its left side with real mouse events, waits for
# its motion to finish, moves 1 px and releases. True when the button took the click.
func _click_near_edge(x: float) -> bool:
	var button := Button.new()
	button.theme_type_variation = "PrimaryButton"
	button.position = Vector2(400, 300)
	button.size = Vector2(300, 60)
	button.z_index = 100
	tree.root.add_child(button)
	var clicks: Array = []
	button.pressed.connect(func(): clicks.append(1))
	var at := Vector2(400 + x, 330)
	_mouse(InputEventMouseMotion.new(), Vector2(550, 330))
	await tree.create_timer(AeroMotion.TIME * 2.0).timeout
	_mouse(InputEventMouseMotion.new(), at)
	await tree.process_frame
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	_mouse(press, at)
	await tree.create_timer(AeroMotion.TIME * 2.0).timeout
	_mouse(InputEventMouseMotion.new(), at + Vector2(0, 1))
	var release := InputEventMouseButton.new()
	release.button_index = MOUSE_BUTTON_LEFT
	_mouse(release, at + Vector2(0, 1))
	_mouse(InputEventMouseMotion.new(), Vector2.ZERO)
	await tree.process_frame
	button.queue_free()
	return clicks.size() == 1


func _mouse(event: InputEventMouse, at: Vector2) -> void:
	event.position = at
	event.global_position = at
	tree.root.push_input(event, true)


# Every joker (and its Negative variant), item and voucher whose text does not fit
# its card, shown one by one in card `slot` of an open shop.
func _card_text_overflow(shop: Node, slot: int) -> Array:
	var card: Dictionary = shop.cards[slot]
	var pool: Array = []
	for j in Jokers.catalog():
		var plain: Dictionary = j.duplicate(true)
		plain["printed_color"] = pool.size() % 6   # joker offers always carry one (#135)
		pool.append(plain)
		var neg: Dictionary = plain.duplicate(true)
		shop._apply_negative_modifier(neg)
		pool.append(neg)
		if RunData.can_stack(j.id):
			var again: Dictionary = plain.duplicate(true)
			again["owned"] = 2   # the "Copy 3" line (#285)
			pool.append(again)
	for it in Items.catalog():
		pool.append(it.duplicate(true))
	var overflow: Array = []
	var had: Array = RunData.joker_slots.duplicate()
	for o in pool:
		RunData.joker_slots = [o.id, o.id] if o.has("owned") else []
		shop.current_offers[slot] = o
		shop._refresh_card(slot)
		await tree.process_frame
		var lbl: RichTextLabel = card.desc_label
		var nlbl: RichTextLabel = card.name_label
		var tag: String = "%s%s" % [str(o.get("id", "")), " (Negative)" if o.get("is_negative", false) else ""]
		if lbl.get_content_height() > lbl.size.y:
			overflow.append("%s desc (%d > %d)" % [tag, lbl.get_content_height(), int(lbl.size.y)])
		if nlbl.get_content_height() > nlbl.size.y:
			overflow.append("%s name (%d > %d)" % [tag, nlbl.get_content_height(), int(nlbl.size.y)])
	RunData.joker_slots = had
	for v in Vouchers.catalog():
		shop.current_voucher_offer = v
		shop._refresh_voucher_card()
		await tree.process_frame
		var vlbl: RichTextLabel = shop._voucher_card.desc_label
		if vlbl.get_content_height() > vlbl.size.y:
			overflow.append("voucher %s desc (%d > %d)" % [str(v.id), vlbl.get_content_height(), int(vlbl.size.y)])
	return overflow


# Every check ends here: a script error since the last one fails it (#384), because
# the error cut the check short and its list of problems is empty or incomplete.
# So does a wait that gave up (#465).
func _report(name: String, about: String, fails: Array[String]) -> void:
	var problems: Array[String] = gave_up.duplicate()
	gave_up.clear()
	problems.append_array(fails)
	problems.append_array(errors.take())
	last_reported = name
	last_report_ms = Time.get_ticks_msec()
	if problems.is_empty():
		_passed += 1
		print("PASS  %s  (%s)" % [name, about])
		return
	_failed += 1
	print("FAIL  %s  (%s)" % [name, about])
	for f in problems:
		print("      - " + f)


func _kinds(link) -> Array:
	var out: Array = []
	for e in link.recorded:
		out.append(e.kind)
	return out


# --- wider_selection_shop (#143) -----------------------------------------------
# The real Shop scene with and without the Wider Selection voucher: card count,
# layout (no overlap, on screen, clear of the buttons and the upgrade row),
# buying and rerolling the 4th offer, buying the voucher inside the shop, a
# shop saved with 3 offers loading after the voucher, and Bargain Hunter's
# discount on every card. Saving is off (PlaytestBoot.no_save).

func _open_shop() -> Node:
	var shop: Node = (load("res://scenes/Shop.tscn") as PackedScene).instantiate()
	tree.root.add_child(shop)
	await tree.process_frame
	await tree.process_frame
	return shop


func _close_shop(shop: Node) -> void:
	shop.queue_free()
	await tree.process_frame


func _shop_card_rects(shop: Node) -> Array:
	var out: Array = []
	for card in shop.cards:
		if (card.root as Control).visible:
			out.append((card.root as Control).get_global_rect())
	out.append((shop.voucher_card_panel as Control).get_global_rect())
	return out


func _layout_problems(shop: Node, label: String) -> Array[String]:
	var fails: Array[String] = []
	var rects: Array = _shop_card_rects(shop)
	var screen := Rect2(0, 0, 1280, 800)
	var blockers: Array = [
		["Reroll", (shop.get_node("RerollButton") as Control).get_global_rect()],
		["Next round", (shop.get_node("NextRoundButton") as Control).get_global_rect()],
		["upgrade header", (shop._upgrade_header as Control).get_global_rect()],
		["joker slots", (shop.get_node("JokerSlots") as Control).get_global_rect()],
	]
	for card in shop._upgrade_cards:
		blockers.append(["upgrade card", (card.root as Control).get_global_rect()])
	for i in range(rects.size()):
		var r: Rect2 = rects[i]
		if not screen.encloses(r):
			fails.append("%s: card %d is off screen %s" % [label, i, str(r)])
		for j in range(i + 1, rects.size()):
			if r.intersects(rects[j]):
				fails.append("%s: cards %d and %d overlap" % [label, i, j])
		for b in blockers:
			if r.intersects(b[1]):
				fails.append("%s: card %d overlaps %s" % [label, i, b[0]])
	return fails


# --- printed_color_shop (#135) -----------------------------------------------
# Joker offers carry a candy color in the real Shop scene: rolled when they appear,
# kept through leaving and reopening, and on the joker you buy.

func _offer_colors(shop: Node) -> Array:
	var out: Array = []
	for o in shop.current_offers:
		out.append(int(o.get("printed_color", -1)) if not o.is_empty() else -1)
	return out


# Jokers need a color 0..5, items must have none. Returns the problems.
func _color_problems(shop: Node, label: String) -> Array[String]:
	var fails: Array[String] = []
	for o in shop.current_offers:
		if o.is_empty():
			continue
		var color: int = int(o.get("printed_color", -1))
		if o.get("is_joker", false) and not RunData.is_candy_color(color):
			fails.append("%s: joker offer %s has no color" % [label, o.get("id", "")])
		elif not o.get("is_joker", false) and o.has("printed_color"):
			fails.append("%s: item %s has a color" % [label, o.get("id", "")])
	return fails


# The saved shop, as a reload reads it back.
func _shop_state_through_json() -> void:
	RunData._shop_state = JSON.parse_string(JSON.stringify(RunData.get_shop_state()))


func _run_printed_color_shop() -> Array[String]:
	var fails: Array[String] = []
	seed(SEED)
	# P1: fresh shop and rerolls.
	Scenarios.apply_setup({"round": 1})
	RunData.gold = 1000000
	var shop: Node = await _open_shop()
	fails.append_array(_color_problems(shop, "P1 fresh"))
	var seen: Dictionary = {}
	for i in range(80):
		shop._on_reroll_pressed()
		fails.append_array(_color_problems(shop, "P1 reroll"))
		for c in _offer_colors(shop):
			if c >= 0:
				seen[c] = true
		if not fails.is_empty():
			break
	if seen.size() != 6:
		fails.append("P1: over 80 rerolls want all six colors, saw %s" % str(seen.keys()))
	await _close_shop(shop)
	# P2: the joker you buy keeps the color on its card, for each of the six.
	for color in range(6):
		Scenarios.apply_setup({"round": 1})
		RunData.gold = 999
		var negative: bool = color == 5
		RunData.set_shop_state(["penny", "score_burst", "paint"], 0,
				[{"printed_color": color, "is_negative": negative}, {}, {"printed_color": (color + 1) % 6}], Upgrades.roll_row())
		shop = await _open_shop()
		shop._on_buy_pressed(0)
		if RunData.joker_slots != ["penny"] or RunData.joker_color_at(0) != color:
			fails.append("P2: bought a color %d Penny, got %s colored %s" % [color, str(RunData.joker_slots), str(RunData.joker_colors)])
		await _close_shop(shop)
	# P3: leaving and reopening keeps the colors; a shop saved without them gets them once.
	for saved_mods in [[{"printed_color": 4}, {}, {"printed_color": 0}], [{}, {}, {}]]:
		Scenarios.apply_setup({"round": 1})
		RunData.set_shop_state(["penny", "score_burst", "paint"], 0, saved_mods, Upgrades.roll_row())
		var first: Array = []
		for visit in range(3):
			_shop_state_through_json()
			shop = await _open_shop()
			fails.append_array(_color_problems(shop, "P3"))
			if visit == 0:
				first = _offer_colors(shop)
				if not saved_mods[0].is_empty() and first != [4, -1, 0]:
					fails.append("P3: the saved colors should be applied, got %s" % str(first))
			elif _offer_colors(shop) != first:
				fails.append("P3: reopening changed the colors from %s to %s (saved %s)" % [str(first), str(_offer_colors(shop)), str(saved_mods)])
			await _close_shop(shop)
	# P4: Wider Selection's 4th offer (bought here, or on restore) gets a color; the three keep theirs.
	for bought_in_shop in [true, false]:
		var jokers_fourth: int = 0
		for attempt in range(40):
			Scenarios.apply_setup({"round": 1})
			RunData.gold = 999
			RunData.ante_voucher_id = Vouchers.VOUCHER_WIDER_SELECTION
			RunData.set_shop_state(["penny", "score_burst", "paint"], 0, [{"printed_color": 3}, {}, {"printed_color": 1}], Upgrades.roll_row())
			if not bought_in_shop:
				RunData.purchased_vouchers.append(Vouchers.VOUCHER_WIDER_SELECTION)
			shop = await _open_shop()
			if bought_in_shop:
				shop._on_voucher_buy_pressed()
			fails.append_array(_color_problems(shop, "P4"))
			var colors: Array = _offer_colors(shop)
			if colors.size() != 4 or colors.slice(0, 3) != [3, -1, 1]:
				fails.append("P4: want the three saved colors and a 4th offer, got %s" % str(colors))
			elif shop.current_offers[3].get("is_joker", false):
				jokers_fourth += 1
				var saved: Array = RunData.get_shop_state().get("offer_modifiers", [])
				if saved.size() != 4 or int(saved[3].get("printed_color", -1)) != colors[3]:
					fails.append("P4: the 4th color was not saved: %s" % str(saved))
			await _close_shop(shop)
			if jokers_fourth >= 3 or not fails.is_empty():
				break
		if jokers_fourth == 0:
			fails.append("P4: no joker ever appeared in the 4th slot (bought in shop %s)" % str(bought_in_shop))
	RunData.start_new_run()
	return fails


# --- printed_color_display (#135) --------------------------------------------
# The color is shown on the card, the owned-joker slot and the tooltip; the Blackout
# note shows only in the round.

func _icon_path(slot: Node) -> String:
	var icon := slot.get_node_or_null("ColorIcon") as TextureRect
	if icon == null or not icon.visible or icon.texture == null:
		return ""
	return icon.texture.resource_path


func _tip_text(hud: JokerHud, index: int) -> String:
	hud.show_for_slot(index)
	return (hud._tip_desc as RichTextLabel).text


func _run_printed_color_display() -> Array[String]:
	var fails: Array[String] = []
	# Card: the icon sits on the rarity line of a joker, never on an item.
	Scenarios.apply_setup({"round": 1, "jokers": ["mirror", "paint", "penny"], "joker_colors": [0, 3, 2]})
	RunData.set_shop_state(["penny", "score_burst", "paint"], 0, [{"printed_color": 4, "is_negative": true}, {}, {"printed_color": 1}], Upgrades.roll_row())
	RunData.blackout_color = 3   # still set in the shop after a boss round
	var shop: Node = await _open_shop()
	shop.set_process(false)   # it hides the tooltip while no mouse is on the slot
	for want in [[0, 4], [2, 1]]:
		if not str(shop.cards[want[0]].name_label.text).contains(GameUI.shape_icon_bbcode(want[1], 20)):
			fails.append("card %d does not show color %d: %s" % [want[0], want[1], shop.cards[want[0]].name_label.text])
	if str(shop.cards[1].name_label.text).contains("assets/icons/candies"):
		fails.append("an item card shows a color")
	# Slots: the printed color, the copied one on a Mirror, nothing on an empty slot.
	var hud: JokerHud = shop._joker_hud
	var row: Control = shop.joker_slots_root
	for want in [["Slot1", 3], ["Slot2", 3], ["Slot3", 2]]:
		var slot: Panel = row.get_node(want[0])
		if _icon_path(slot) != GameUI.shape_icon_path(want[1]):
			fails.append("%s should show color %d, shows '%s'" % [want[0], want[1], _icon_path(slot)])
		elif (slot.get_node("NameLabel") as Control).get_rect().end.y > (slot.get_node("ColorIcon") as Control).position.y or (slot.get_node("ColorIcon") as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			fails.append("%s: the icon overlaps the name or takes the mouse" % want[0])
		else:
			var shown: Color = slot.modulate * (slot.get_node("ColorIcon") as Control).self_modulate
			if not shown.is_equal_approx(Color.WHITE):
				fails.append("%s: the slot tint shifts the icon color (%s)" % [want[0], shown])
	if _icon_path(row.get_node("Slot4")) != "":
		fails.append("an empty slot shows a color")
	# Tooltips.
	var tip: String = _tip_text(hud, 0)
	if not tip.contains("Printed color: " + GameUI.shape_icon_bbcode(3, 18)) or not tip.contains("Copying: Paint " + GameUI.shape_icon_bbcode(3, 18)):
		fails.append("the Mirror tooltip should show the copied color twice: %s" % tip)
	if not _tip_text(hud, 2).contains("Printed color: " + GameUI.shape_icon_bbcode(2, 18)):
		fails.append("the Penny tooltip does not show its color")
	if _tip_text(hud, 1).contains("Blacked out"):
		fails.append("the Blackout note shows in the shop")
	# Reorder and a slot without a color.
	RunData.move_joker(2, 0)
	hud.refresh_slots()
	if _icon_path(row.get_node("Slot1")) != GameUI.shape_icon_path(2):
		fails.append("the icon did not move with its joker")
	RunData.joker_colors = [-1, -1, -1]
	hud.refresh_slots()
	if _icon_path(row.get_node("Slot1")) != "" or _tip_text(hud, 0).contains("Printed color"):
		fails.append("a joker without a color still shows one")
	RunData.blackout_color = -1
	await _close_shop(shop)
	# A bonus (6th) slot gets the icon too.
	Scenarios.apply_setup({"round": 1, "jokers": ["penny", "penny", "penny", "penny", "penny", "paint"], "joker_colors": [0, 0, 0, 0, 0, 5]})
	var main: Node = await _round_screen()
	if _icon_path(main.joker_slots_root.get_node("Slot6")) != GameUI.shape_icon_path(5):
		fails.append("the 6th slot shows no color")
	main.queue_free()
	await tree.process_frame
	# Every joker's tooltip, with its color line, still fits clear of its slot in the
	# round, also at its longest: Negative, and printed in the Blackout color. One
	# round screen shows them all (#465).
	Scenarios.apply_setup({"round": 1, "jokers": ["penny", "sniper"], "joker_colors": [0, 1]})
	main = await _round_screen()
	main.set_process(false)
	hud = main._joker_hud
	# A text laid out in the box the scene starts with wraps one line taller than in
	# the box the last tooltip left behind, so each joker gets the starting box.
	var box: Vector2 = main.joker_tooltip_desc.size
	for j in Jokers.catalog():
		for negative in [false, true]:
			RunData.joker_slots.assign([str(j.id), "sniper"])
			RunData.joker_colors.assign([0, 1])
			RunData.joker_modifiers = {str(j.id): {"is_negative": true}} if negative else {}
			RunData.blackout_color = 0 if negative else -1
			hud.hide_tooltip()
			hud.refresh_slots()
			main.joker_tooltip_desc.text = ""
			main.joker_tooltip_desc.size = box
			hud.show_for_slot(0)
			await tree.process_frame
			if not main.joker_tooltip.visible or main.joker_tooltip_name.text != str(j.name):
				fails.append("the %s tooltip did not open" % j.id)
			if negative and not str(hud._tip_desc.text).contains("Negative"):
				fails.append("the %s tooltip is not the Negative one" % j.id)
			if main.joker_tooltip.get_global_rect().intersects(main.joker_slots_root.get_node("Slot1").get_global_rect()):
				fails.append("the %s tooltip covers its slot (negative %s, %d px tall)" % [j.id, str(negative), int(main.joker_tooltip.size.y)])
	main.free()
	RunData.blackout_color = -1
	RunData.joker_modifiers = {}
	# The feedback report names each joker's color.
	Scenarios.apply_setup({"round": 1, "jokers": ["paint", "penny"], "joker_colors": [5, 0]})
	main = await _round_screen()
	if not FeedbackOverlay._build_context().contains("paint:hexagon, penny:circle"):
		fails.append("the feedback context does not name the colors")
	main.queue_free()
	await tree.process_frame
	# Blackout note in the round, also on a Mirror copying that Paint.
	Scenarios.apply_setup({"round": 1, "jokers": ["mirror", "paint", "paint"], "joker_colors": [0, 2, 1]})
	main = await _round_screen()
	main.set_process(false)
	hud = main._joker_hud
	for case in [[2, [true, true, false]], [-1, [false, false, false]], [0, [false, false, false]]]:
		RunData.blackout_color = case[0]
		for i in range(3):
			if _tip_text(hud, i).contains("Blacked out") != case[1][i]:
				fails.append("Blackout color %d, slot %d: want the note %s" % [case[0], i, str(case[1][i])])
	RunData.blackout_color = -1
	main.queue_free()
	await tree.process_frame
	# The same for Devotion (#137), and the note names the joker.
	Scenarios.apply_setup({"round": 1, "jokers": ["mirror", "devotion", "devotion"], "joker_colors": [0, 2, 1]})
	main = await _round_screen()
	main.set_process(false)
	hud = main._joker_hud
	RunData.blackout_color = 2
	for want in [[0, true], [1, true], [2, false]]:
		if _tip_text(hud, want[0]).contains("this Devotion does nothing") != want[1]:
			fails.append("Devotion, slot %d: want the Blackout note %s" % [want[0], str(want[1])])
	RunData.blackout_color = -1
	main.queue_free()
	await tree.process_frame
	RunData.start_new_run()
	return fails


func _run_second_copy_shop() -> Array[String]:
	var fails: Array[String] = []
	Scenarios.apply_setup({"round": 1, "jokers": ["penny"]})
	RunData.gold = 1000
	RunData.set_shop_state(["penny", "score_burst", "cherry_pick"], 0, [{"printed_color": 2}, {}, {}], Upgrades.roll_row())
	var shop: Node = await _open_shop()
	var card: Dictionary = shop.cards[0]
	if card.cost_label.text != CoinGlyph.amount(30) or not card.name_label.text.contains("Copy 2") or not card.root.tooltip_text.contains("You own 1."):
		fails.append("the offer should read Copy 2 for 30, got '%s', '%s', '%s'" % [card.cost_label.text, card.name_label.text, card.root.tooltip_text])
	RunData.gold = 29
	shop._refresh_all()
	if not card.buy_button.disabled:
		fails.append("29 gold buys a 30 gold copy")
	# Selling the first copy with the offer on display makes it a first copy again.
	RunData.gold = 1000
	shop._joker_hud._tooltip_index = 0
	shop._joker_hud._on_sell_pressed()
	if card.cost_label.text != CoinGlyph.amount(20) or card.name_label.text.contains("Copy"):
		fails.append("after selling the first copy the offer should cost 20, got '%s', '%s'" % [card.cost_label.text, card.name_label.text])
	RunData.add_joker("penny")
	shop._refresh_all()
	var before: int = RunData.gold
	card.buy_button.pressed.emit()
	if before - RunData.gold != 30 or RunData.joker_slots != ["penny", "penny"] or RunData.joker_color_at(1) != 2:
		fails.append("buying should spend 30 and add a second Penny of the card's color, spent %d, jokers %s, colors %s" % [before - RunData.gold, RunData.joker_slots, RunData.joker_colors])
	if RunData.count_joker_copies("penny") != 2:
		fails.append("the second Penny does not count")
	await _close_shop(shop)
	RunData.start_new_run()
	return fails


func _run_wider_selection_shop() -> Array[String]:
	var fails: Array[String] = []
	seed(SEED)
	# W1: without the voucher the shop is unchanged: 3 cards at 50/340/630, none hidden wrongly.
	Scenarios.apply_setup({"round": 1})
	RunData.gold = 999
	var shop: Node = await _open_shop()
	var lefts: Array = []
	for card in shop.cards:
		lefts.append((card.root as Control).position.x)
	if shop.current_offers.size() != 3 or (shop.cards[3].root as Control).visible:
		fails.append("W1: want 3 offers and a hidden Card4, got %d offers, Card4 visible %s" % [shop.current_offers.size(), str((shop.cards[3].root as Control).visible)])
	if lefts.slice(0, 3) != [50.0, 340.0, 630.0] or (shop.voucher_card_panel as Control).position.x != 920.0:
		fails.append("W1: the 3-card layout moved: %s, voucher at %s" % [str(lefts), str((shop.voucher_card_panel as Control).position.x)])
	fails.append_array(_layout_problems(shop, "W1"))
	await _close_shop(shop)
	# W2: with the voucher: 4 distinct offers, Card4 shown and populated, layout clean.
	Scenarios.apply_setup({"round": 1})
	RunData.gold = 999
	RunData.purchased_vouchers.append(Vouchers.VOUCHER_WIDER_SELECTION)
	shop = await _open_shop()
	var ids: Array = []
	for o in shop.current_offers:
		ids.append(str(o.get("id", "")))
	var distinct: Dictionary = {}
	for id in ids:
		distinct[id] = true
	if ids.size() != 4 or ids.has("") or distinct.size() != 4:
		fails.append("W2: want 4 distinct offers, got %s" % str(ids))
	var card4: Dictionary = shop.cards[3]
	if not (card4.root as Control).visible or str(card4.cost_label.text) == "" or str(card4.buy_button.text) == "Sold":
		fails.append("W2: Card4 should show a live offer (visible %s, cost '%s', button '%s')" % [str((card4.root as Control).visible), str(card4.cost_label.text), str(card4.buy_button.text)])
	fails.append_array(_layout_problems(shop, "W2"))
	# W3: the 4th offer can be bought; its slot then reads sold and the other three stay.
	var gold_before: int = RunData.gold
	var cost4: int = int(shop.current_offers[3].get("cost", 0))
	var kept: Array = ids.slice(0, 3)
	shop._on_buy_pressed(3)
	var after: Array = []
	for o in shop.current_offers:
		after.append(str(o.get("id", "")))
	if RunData.gold != gold_before - cost4 or after != [kept[0], kept[1], kept[2], ""] or str(card4.buy_button.text) != "Sold":
		fails.append("W3: buying card 4 should spend %d and leave [3 kept, sold], got gold %d, offers %s, button '%s'" % [cost4, RunData.gold, str(after), str(card4.buy_button.text)])
	# W4: a reroll rolls 4 offers and saves 4 ids.
	shop._on_reroll_pressed()
	var saved_ids: Array = RunData.get_shop_state().get("offer_ids", [])
	if shop.current_offers.size() != 4 or saved_ids.size() != 4 or saved_ids.has(""):
		fails.append("W4: reroll should give and save 4 offers, got %d / %s" % [shop.current_offers.size(), str(saved_ids)])
	await _close_shop(shop)
	# W5: Bargain Hunter + Wider: every card, the 4th included, is 25% off its catalog price
	# (doubled again for a Negative joker, which is applied after the discount).
	Scenarios.apply_setup({"round": 1})
	RunData.purchased_vouchers.append_array([Vouchers.VOUCHER_WIDER_SELECTION, Vouchers.VOUCHER_BARGAIN_HUNTER])
	shop = await _open_shop()
	for i in range(shop.current_offers.size()):
		var o: Dictionary = shop.current_offers[i]
		var base: Dictionary = Items.by_id(str(o.get("id", "")))
		if base.is_empty():
			base = Jokers.by_id(str(o.get("id", "")))
		var want: int = int(float(base.get("cost", 0)) * 0.75)
		if o.get("is_negative", false):
			want = int(round(float(want) * RunData.NEGATIVE_COST_MULT))
		if int(o.get("cost", -1)) != want or str(shop.cards[i].cost_label.text) != CoinGlyph.amount(want):
			fails.append("W5: card %d (%s) should cost %dg with Bargain Hunter, got %s / '%s'" % [i, str(o.get("id", "")), want, str(o.get("cost", -1)), str(shop.cards[i].cost_label.text)])
	await _close_shop(shop)
	# W6: a shop saved with 3 offers loads after the voucher: the 3 stay, a fresh 4th is added and saved.
	Scenarios.apply_setup({"round": 1})
	var three: Array = ["score_burst", "cherry_pick", "global_boost"]
	RunData.set_shop_state(three, 0, [{}, {}, {}], Upgrades.roll_row())
	RunData.purchased_vouchers.append(Vouchers.VOUCHER_WIDER_SELECTION)
	shop = await _open_shop()
	var restored: Array = []
	for o in shop.current_offers:
		restored.append(str(o.get("id", "")))
	var saved4: Array = RunData.get_shop_state().get("offer_ids", [])
	if restored.size() != 4 or restored.slice(0, 3) != three or restored[3] == "" or three.has(restored[3]) or saved4 != restored:
		fails.append("W6: want the 3 saved offers plus a fresh saved 4th, got %s (saved %s)" % [str(restored), str(saved4)])
	if not (shop.cards[3].root as Control).visible:
		fails.append("W6: Card4 should show after the restore")
	await _close_shop(shop)
	# W7: buying the voucher in the shop opens the 4th slot at once, without rerolling the others.
	Scenarios.apply_setup({"round": 1})
	RunData.gold = 999
	RunData.ante_voucher_id = Vouchers.VOUCHER_WIDER_SELECTION
	shop = await _open_shop()
	var before: Array = []
	for o in shop.current_offers:
		before.append(str(o.get("id", "")))
	if before.size() != 3 or (shop.cards[3].root as Control).visible:
		fails.append("W7: before the purchase the shop should have 3 offers and a hidden Card4, got %s" % str(before))
	shop._on_voucher_buy_pressed()
	var now_ids: Array = []
	for o in shop.current_offers:
		now_ids.append(str(o.get("id", "")))
	if now_ids.size() != 4 or now_ids.slice(0, 3) != before or now_ids[3] == "" or before.has(now_ids[3]):
		fails.append("W7: buying the voucher should keep %s and add a fresh 4th, got %s" % [str(before), str(now_ids)])
	if not (shop.cards[3].root as Control).visible or str(shop.cards[3].buy_button.text) == "Sold":
		fails.append("W7: Card4 should be shown and populated right after the purchase")
	fails.append_array(_layout_problems(shop, "W7"))
	await _close_shop(shop)
	# W8: at the 4-card width every joker (and its Negative variant) and item card
	# description fits its text area, measured in the real Shop scene.
	Scenarios.apply_setup({"round": 1})
	RunData.purchased_vouchers.append(Vouchers.VOUCHER_WIDER_SELECTION)
	shop = await _open_shop()
	var overflow: Array = await _card_text_overflow(shop, 3)
	if not overflow.is_empty():
		fails.append("W8: text overflows the 4-card layout: %s" % ", ".join(overflow))
	await _close_shop(shop)
	# W9: a shop saved with 4 offers but loaded without the voucher (Debug Menu) shows 4
	# cards; the next reroll rolls 3 and the card row goes back to the 3-card layout.
	Scenarios.apply_setup({"round": 1})
	RunData.gold = 999
	RunData.set_shop_state(["score_burst", "cherry_pick", "global_boost", "tilt_circle"], 0, [{}, {}, {}, {}], Upgrades.roll_row())
	shop = await _open_shop()
	if shop.current_offers.size() != 4 or not (shop.cards[3].root as Control).visible:
		fails.append("W9: the 4-offer saved shop should show Card4, got %d offers" % shop.current_offers.size())
	shop._on_reroll_pressed()
	var w9: Array = []
	for card in shop.cards:
		w9.append((card.root as Control).position.x)
	if shop.current_offers.size() != 3 or (shop.cards[3].root as Control).visible or w9.slice(0, 3) != [50.0, 340.0, 630.0]:
		fails.append("W9: after the reroll want 3 offers, Card4 hidden, 3-card layout; got %d offers, Card4 %s, x %s" % [shop.current_offers.size(), str((shop.cards[3].root as Control).visible), str(w9)])
	await _close_shop(shop)
	return fails


# --- call_hooks (#349) ---------------------------------------------------------
# The six one-line FeedbackOverlay.call_event hooks in Main and Shop fire at the
# right moments. A recording CallLink (tests/fake_call_link.gd) is injected into
# the autoload and marked joined; nothing is sent. The overlay gets a fresh real
# CallLink back afterwards.

func _run_call_hooks() -> Array[String]:
	var fails: Array[String] = []
	# H0: the live autoload has the call screen this build should have (#409).
	var desktop = load("res://scripts/DesktopCallScreen.gd")
	var want: Script = desktop.choose(OS.has_feature("web"), ResourceLoader.exists(desktop.ADDON_SCRIPT))
	if FeedbackOverlay.call_screen.get_script() != want:
		fails.append("H0: FeedbackOverlay.call_screen should be %s" % want.resource_path)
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
	await _wait_for("the round_start call event on a boss round", func() -> bool: return _kinds(fake).has("round_start"))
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


# --- challenge_reroll (#142) ---------------------------------------------------
# Foresight Permit on the real intro, with one challenge card and with two.

func _run_challenge_reroll() -> Array[String]:
	var fails: Array[String] = []
	Scenarios.apply_setup({"round": 2})
	var plain: Node = await _open_intro()
	if plain._reroll_btn != null:
		fails.append("a reroll button without the voucher")
	plain.free()
	for vouchers in [[Vouchers.VOUCHER_FORESIGHT_PERMIT], [Vouchers.VOUCHER_FORESIGHT_PERMIT, Vouchers.VOUCHER_BRANCHING_PATH]]:
		Scenarios.apply_setup({"round": 2})
		RunData.purchased_vouchers = vouchers.duplicate()
		RunData.animation_speed_multiplier = 0.01
		var intro: Node = await _open_intro()
		var button: Button = intro._reroll_btn
		var rect: Rect2 = button.get_global_rect()
		if button.disabled or button.get_minimum_size().x > button.size.x or not Rect2(0, 0, 1280, 800).encloses(rect):
			fails.append("%s: the reroll button is off, too narrow or off the screen: %s" % [vouchers, rect])
		for other in [intro.score_card, FeedbackOverlay._button] + intro._alt_cards:
			if rect.intersects(other.get_global_rect()):
				fails.append("%s: the reroll button covers %s" % [vouchers, other.name])
		var before: Array = RunData.challenge_offers.duplicate(true)
		fails.append_array(_intro_card_faults(intro))
		button.pressed.emit()
		await tree.process_frame
		var after: Array = RunData.challenge_offers.duplicate(true)
		for o in after:
			if before.any(func(b: Dictionary) -> bool: return b["type"] == o["type"]):
				fails.append("%s: %s is still on offer after the reroll" % [vouchers, o["type"]])
		fails.append_array(_intro_card_faults(intro))
		button.pressed.emit()
		if not button.disabled or RunData.challenge_offers != after:
			fails.append("%s: a second reroll in the round" % [vouchers])
		intro.free()
		intro = await _open_intro()
		if RunData.challenge_offers != after or not intro._reroll_btn.disabled:
			fails.append("%s: reopening the intro changed the cards or gave the reroll back" % [vouchers])
		fails.append_array(_intro_card_faults(intro))
		# Taking the last card starts that challenge.
		var card: Panel = intro._alt_cards[-1]
		var screen: Node = await _screen_after(intro, func() -> void: _tier_buttons(card)[0].pressed.emit())
		if screen == null:
			fails.append("%s: taking the challenge opened no screen" % [vouchers])
			continue
		while screen._joker_hud == null:
			await tree.process_frame
		await _play_on_idle(screen.board)
		if RunData.challenge_type != after[-1]["type"]:
			fails.append("%s: took %s, playing '%s'" % [vouchers, after[-1]["type"], RunData.challenge_type])
		tree.current_scene = null
		screen.queue_free()
		await tree.process_frame
	RunData.start_new_run()
	return fails


func _open_intro() -> Node:
	var intro: Node = load("res://scenes/RoundIntro.tscn").instantiate()
	tree.root.add_child(intro)
	await tree.process_frame
	return intro


func _tier_buttons(card: Panel) -> Array:
	return card.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.visible)


# Each challenge card must show its own offer: the title and three tier buttons.
func _intro_card_faults(intro: Node) -> Array[String]:
	var fails: Array[String] = []
	var cards: Array = intro._alt_cards
	for i in range(cards.size()):
		var offer: Dictionary = RunData.challenge_offers[i]
		var title: String = str(RunData.win_card_texts(offer["type"], offer["color"])["name"]).trim_prefix("[center]").trim_suffix("[/center]")
		if not (cards[i].get_node("NameLabel") as RichTextLabel).text.contains(title):
			fails.append("card %d does not name its offer %s" % [i + 1, offer["type"]])
		var goals: Array = _tier_buttons(cards[i]).map(func(b: Button) -> String: return b.text.get_slice("\n", 1))
		var want: Array = [1, 2, 3].map(func(t: int) -> String: return RunData.challenge_goal_text(offer["type"], t, offer["color"]))
		if goals != want:
			fails.append("card %d tier buttons say %s, want %s" % [i + 1, goals, want])
	return fails


# --- round_flow (#342) ---------------------------------------------------------
# The real Shop's next-round button, pressed after rounds 1 to 4: only round 2 of
# an ante goes through RoundIntro. Round 1 of the next ante starts on Score with
# no challenge, whatever the boss round left behind.

func _run_round_flow() -> Array[String]:
	var fails: Array[String] = []
	for row in [[1, "RoundIntro"], [2, "Main"], [3, "Main"], [4, "RoundIntro"]]:
		var played: int = row[0]
		RunData.start_new_run()
		Scenarios.set_round(played)
		RunData.clear_saved_round_state()
		RunData.animation_speed_multiplier = 0.01
		if played == 3:
			RunData.win_condition_type = RunData.WIN_COLLECT_COLOR   # the boss round's
			RunData.challenge_type = "jelly"   # leftovers the next round must not keep
			RunData.pending_challenge_type = "jelly"
		var shop: Node = (load("res://scenes/Shop.tscn") as PackedScene).instantiate()
		tree.root.add_child(shop)
		var screen: Node = await _screen_after(shop, func() -> void: shop.next_round_button.pressed.emit())
		if screen == null:
			fails.append("after round %d: no screen opened" % played)
			continue
		var opened: String = screen.scene_file_path.get_file().get_basename()
		if opened != row[1]:
			fails.append("after round %d: opened %s, want %s" % [played, opened, row[1]])
		if opened == "Main":
			while screen._joker_hud == null:
				await tree.process_frame
			await _play_on_idle(screen.board)
			if played == 3 and (RunData.win_condition_type != RunData.WIN_SCORE or RunData.challenge_type != ""):
				fails.append("round %d: goal %s, challenge '%s', want Score and none" % [
						RunData.round_number, RunData.win_condition_type, RunData.challenge_type])
		tree.current_scene = null
		screen.queue_free()
		await tree.process_frame
	return fails


# The screen a press on `from` opens. One that opens none fails the check (#465).
func _screen_after(from: Node, press: Callable) -> Node:
	var path: String = from.scene_file_path
	tree.current_scene = from   # so the scene change replaces it
	await tree.process_frame
	press.call()
	await _wait_for("a press on %s to open another screen" % path.get_file(),
			func() -> bool: return tree.current_scene != null and tree.current_scene.scene_file_path != path)
	return tree.current_scene


# --- seed_garden (#483) --------------------------------------------------------

func _run_seed_garden() -> Array[String]:
	var fails: Array[String] = []
	var timers: Callable = func(board: Board) -> Dictionary:
		var out: Dictionary = {}
		for c in board.seeds:
			out[c] = [board.seeds[c].rarity, int(board.seeds[c].timer)]
		return out
	# Win a round with two seeds left, buy Perennials in the shop, and find them again.
	var main: Node = await _play_on_main({"round": 2, "challenge": {}, "upgrades": {Upgrades.UPGRADE_SOW: 1}}, Bosses.BOSS_TIGHT_DEADLINE)
	main.board.deserialize(Scenarios.board_data({"cells": PLAY_ON_MATCH, "board_state": {"upgrade_chance": 0.0, "seeds": [[0, 7, "common", 4], [7, 0, "rare", 9]]}}))
	await tree.process_frame
	seed(SEED)
	await main.board._try_swap(PLAY_ON_SWAP[0], PLAY_ON_SWAP[1])
	var want: Dictionary = timers.call(main.board)
	if not main.won_this_round or want.size() != 2 or RunData.garden.size() != 2:
		fails.append("round 2: won %s, seeds %s, kept %s" % [main.won_this_round, str(want), str(RunData.garden)])
	await _play_on_free(main)
	RunData.gold = 500
	var shop: Node = await _open_shop()
	shop.current_upgrade_ids = [Upgrades.UPGRADE_PERENNIALS]
	shop._on_upgrade_buy_pressed(0)
	if RunData.upgrade_count(Upgrades.UPGRADE_PERENNIALS) != 1:
		fails.append("shop: Perennials was not bought")
	var next: Node = await _screen_after(shop, func() -> void: shop.next_round_button.pressed.emit())
	while next._joker_hud == null:
		await tree.process_frame
	await _play_on_idle(next.board)
	if timers.call(next.board) != want:
		fails.append("round 3: seeds %s, want %s" % [str(timers.call(next.board)), str(want)])
	# Continue that round from its save.
	var saved: Dictionary = JSON.parse_string(JSON.stringify(next._round_state()))
	tree.current_scene = null
	await _play_on_free(next)
	RunData.set_saved_round_state(saved)
	main = await _round_screen()
	await _play_on_idle(main.board)
	if timers.call(main.board) != want:
		fails.append("continued: seeds %s, want %s" % [str(timers.call(main.board)), str(want)])
	await _play_on_free(main)

	# Skip Token while the swap that would hatch a seed is playing: kept, so not paid too.
	main = await _play_on_main({"challenge": {}, "upgrades": {Upgrades.UPGRADE_PERENNIALS: 1, Upgrades.UPGRADE_HARVEST: 1}})
	var board: Board = main.board
	board.deserialize(Scenarios.board_data({"cells": PLAY_ON_MATCH, "board_state": {"seed_hatch": "gold", "seeds": [[3, 3, "common", 1]]}}))
	await tree.process_frame
	var swap_done: Array[bool] = [false]
	var play: Callable = func() -> void:
		await board._try_swap(PLAY_ON_SWAP[0], PLAY_ON_SWAP[1])
		swap_done[0] = true
	play.call()
	if swap_done[0]:
		fails.append("Skip Token: the swap should still be playing")
	main._on_skip_token_pressed()
	var gold: int = RunData.gold
	await _wait_for("the swap behind the result to end", func() -> bool: return swap_done[0])
	if board.grid[3][4] == null or RunData.gold != gold or RunData.seed_hatches != 0 or board.seeds.size() != 1 or RunData.garden != [[3, 3, "common", 5]]:
		fails.append("Skip Token: gold %d -> %d, hatches %d, seeds %s, kept %s" % [gold, RunData.gold, RunData.seed_hatches, str(board.seeds), str(RunData.garden)])
	await _play_on_free(main)
	return fails


# --- starter_shop (#485) -------------------------------------------------------

func _run_starter_shop() -> Array[String]:
	var fails: Array[String] = []
	var ids: Array = [Upgrades.UPGRADE_JELLY_STARTER, Upgrades.UPGRADE_COLOR_STARTER, Upgrades.UPGRADE_SUPER_STARTER]
	seed(SEED)
	Scenarios.apply_setup({"round": 1})
	RunData.gold = 500
	var shop: Node = await _open_shop()
	shop.current_upgrade_ids = ids.duplicate()
	shop.current_upgrade_color = 0
	shop._refresh_upgrade_row()
	for i in range(ids.size()):
		var card: Dictionary = shop._upgrade_cards[i]
		var u: Dictionary = Upgrades.by_id(ids[i])
		if not (card.root as Control).visible or card.name_label.get_parsed_text().strip_edges() != u.name or card.buy_button.disabled:
			fails.append("%s: card visible %s, name '%s'" % [ids[i], (card.root as Control).visible, card.name_label.get_parsed_text()])
		var gold: int = RunData.gold
		card.buy_button.pressed.emit()
		if RunData.upgrade_count(ids[i]) != 1 or RunData.gold != gold - 30:
			fails.append("%s: %d owned after buying, gold %d -> %d" % [ids[i], RunData.upgrade_count(ids[i]), gold, RunData.gold])
	await _close_shop(shop)
	fails.append_array(await _run_color_card())
	RunData.start_new_run()
	return fails


# The Color Starter card's printed color (#485): shown by name, kept over a save and reload,
# rolled once when a save has none, rerolled with the row and -1 without the card.
func _run_color_card() -> Array[String]:
	var fails: Array[String] = []
	var color_id: String = Upgrades.UPGRADE_COLOR_STARTER
	var saved_color: Callable = func() -> int: return int(RunData.get_shop_state().get("upgrade_color", -2))
	# A shop holding the card, through JSON as a reload reads it; `color` null: saved without one.
	var lay_out: Callable = func(color) -> void:
		RunData.set_shop_state(["penny", "score_burst", "paint"], 0, [{}, {}, {}], [color_id])
		if color == null:
			RunData._shop_state.erase("upgrade_color")
		else:
			RunData._shop_state["upgrade_color"] = color
	Scenarios.apply_setup({"round": 1})
	for color in [3, null, -1, 6, "2"]:
		lay_out.call(color)
		var first: int = -2
		for visit in range(3):
			_shop_state_through_json()
			var shop: Node = await _open_shop()
			var got: int = shop.current_upgrade_color
			if visit == 0:
				first = got
			if not RunData.is_candy_color(got) or got != first or saved_color.call() != got or (color is int and color == 3 and got != 3):
				fails.append("saved color %s, visit %d: card %d, saved %d, first %d" % [str(color), visit, got, saved_color.call(), first])
			await _close_shop(shop)
	# Buy, reopen: the copy is on the card's color and the card keeps it.
	RunData.gold = 500
	lay_out.call(4)
	var shop: Node = await _open_shop()
	var card: Dictionary = shop._upgrade_cards[0]
	if not card.name_label.text.contains("cross.svg") or not card.root.tooltip_text.contains("Color Starter (cross)"):
		fails.append("card: name '%s', hover '%s'" % [card.name_label.text, card.root.tooltip_text])
	card.buy_button.pressed.emit()
	if RunData.color_starter_copies != [0, 0, 0, 0, 1, 0] or shop.status_label.text != "Purchased: Color Starter, cross (1 owned)" or shop.current_upgrade_color != 4:
		fails.append("buy: copies %s, color %d, '%s'" % [str(RunData.color_starter_copies), shop.current_upgrade_color, shop.status_label.text])
	await _close_shop(shop)
	_shop_state_through_json()
	shop = await _open_shop()
	if RunData.color_starter_copies != [0, 0, 0, 0, 1, 0] or shop.current_upgrade_color != 4 or saved_color.call() != 4:
		fails.append("reopen after buying: copies %s, color %d" % [str(RunData.color_starter_copies), shop.current_upgrade_color])
	# Rerolls: a card gets a color, a row without it saves -1.
	RunData.gold = 1000000
	var seen: Dictionary = {}
	var without: int = 0
	var owned_shown: int = 0   # cards printed with the one color owned (60%, not 1 in 6)
	var shown: int = 0
	for i in range(400):
		shop._reroll_count = 0
		shop._on_reroll_pressed()
		if shop.current_upgrade_ids.has(color_id):
			seen[shop.current_upgrade_color] = true
			shown += 1
			owned_shown += int(shop.current_upgrade_color == 4)
			if not RunData.is_candy_color(shop.current_upgrade_color) or saved_color.call() != shop.current_upgrade_color:
				fails.append("reroll %d: card color %d, saved %d" % [i, shop.current_upgrade_color, saved_color.call()])
		else:
			without += 1
			if saved_color.call() != -1:
				fails.append("reroll %d: no card in the row, saved color %d" % [i, saved_color.call()])
		if not fails.is_empty():
			break
	if seen.size() < 2 or without == 0:
		fails.append("rerolls: colors %s, %d rows without the card" % [str(seen.keys()), without])
	if owned_shown < shown * 0.38:
		fails.append("rerolls: the owned color on %d of %d cards" % [owned_shown, shown])
	# A shop saved without a color rolls one from the owned copies too.
	shop.current_upgrade_ids = [color_id]
	owned_shown = 0
	for i in range(400):
		shop._restore_upgrade_color(null)
		owned_shown += int(shop.current_upgrade_color == 4)
	if owned_shown < 400 * 0.38:
		fails.append("restore without a color: the owned color %d of 400 times" % owned_shown)
	await _close_shop(shop)
	return fails


# --- starter_cascades (#485) ---------------------------------------------------
# Jelly, Color (all six colors) and Super Starter with every chance forced, ten swaps each
# next to what holds candies back: Freeze Frame, Drought and Tile Freeze. Every swap must
# settle with no finished match, a valid move and no hole but the ones Drought leaves.

func _run_starter_cascades() -> Array[String]:
	var fails: Array[String] = []
	var cells: Array = []
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			cells.append(Vector2i(x, y))
	for way in ["freeze_frame", "drought", "tile_freeze"]:
		var drought: bool = way == "drought"
		var main: Node = await _play_on_main({"round": 3 if drought else 1, "challenge": {},
			"jokers": ["freeze_frame"] if way == "freeze_frame" else [],
			"color_copies": {0: 1, 1: 1, 2: 1, 3: 1, 4: 1, 5: 1},
			"upgrades": {Upgrades.UPGRADE_JELLY_STARTER: 1, Upgrades.UPGRADE_SUPER_STARTER: 4}},
			Bosses.BOSS_WAVE if drought else "")
		main.target_score = 1 << 40
		RunData.moves_remaining = 99
		RunData.win_condition_type = RunData.WIN_SCORE   # a boss round rolls its own; this one must not end
		var board: Board = main.board
		var start: Dictionary = RunData.round_stats.cur
		if int(start.starter_supers) + int(start.starter_wildcards) != 4 or (drought and RunData.current_boss_id != Bosses.BOSS_WAVE):
			fails.append("%s: round start placed %d supers and %d wildcards, boss '%s'" % [way, start.starter_supers, start.starter_wildcards, RunData.current_boss_id])
		var repaints: int = 0
		var jelly: int = 0
		var supers: int = 0
		var deepest: int = 0
		var most_holes: int = 0
		var slowest: int = 0
		var swaps: int = 0
		var failed_before: int = fails.size()
		# Board._ready reseeds, so start from a fixed board, with the supers placed on it again.
		board.deserialize(Scenarios.board_data({"cells": PLAY_ON_MATCH}))
		await tree.process_frame
		seed(SEED)
		board.super_starter_round_start()
		for i in range(10):
			seed(SEED + i)
			if way == "freeze_frame":   # a Freeze Frame super in every swap's match
				board.deserialize(Scenarios.board_data({"cells": PLAY_ON_SUPER, "super_shape": BoardMatcher.SHAPE_SQUARE}))
				await tree.process_frame
			elif way == "tile_freeze":
				for j in range(6):
					var t: Tile = board.grid[randi() % Board.GRID_WIDTH][randi() % Board.GRID_HEIGHT]
					if t != null:
						t.set_freeze(3)
			board.upgrade_chance_override = 1.0
			var move: Dictionary = BoardMatcher.find_best_swap(board.grid)
			if way == "freeze_frame":
				move = {"a": PLAY_ON_SWAP[0], "b": PLAY_ON_SWAP[1]}
			if move.is_empty():
				fails.append("%s: swap %d: no move to make" % [way, i])
				break
			RunData.round_stats["cur"] = RunData.stats_new()
			var before: int = Time.get_ticks_msec()
			await board._try_swap(move.a, move.b)
			await _play_on_idle(board)
			swaps += 1
			slowest = maxi(slowest, Time.get_ticks_msec() - before)
			var cur: Dictionary = RunData.round_stats.cur
			repaints += int(cur.color_repaints)
			jelly += int(cur.starter_jelly)
			supers += int(cur.supers)
			deepest = maxi(deepest, int(cur.cascades))
			if not BoardMatcher.find_all_matches(board.grid).is_empty():
				fails.append("%s: swap %d left a finished match" % [way, i])
			if not BoardMatcher.has_valid_move(board.grid):
				fails.append("%s: swap %d left no valid move" % [way, i])
			# Drought leaves holes, but above the candies only: gravity still ran.
			var holes: int = 0
			for x in range(Board.GRID_WIDTH):
				var seen_candy: bool = false
				for y in range(Board.GRID_HEIGHT):
					if board.grid[x][y] != null:
						seen_candy = true
						continue
					holes += 1
					if not drought or seen_candy:
						fails.append("%s: swap %d left a hole at (%d, %d)" % [way, i, x, y])
			most_holes = maxi(most_holes, holes)
			if fails.size() > failed_before:
				break
		if swaps != 10 or repaints == 0 or jelly == 0 or (way == "freeze_frame" and supers == 0) or (drought and most_holes == 0):
			fails.append("%s: %d swaps, %d repaints, %d jelly laid, %d supers, %d holes" % [way, swaps, repaints, jelly, supers, most_holes])
		print("      MEASURE starter_cascades %s: %d repaints and %d jelly in %d swaps, at most %d cascades and %d holes, slowest swap %d ms at 0.01x animation" % [way, repaints, jelly, swaps, deepest, most_holes, slowest])
		await _play_on_free(main)
	RunData.start_new_run()
	return fails


# --- virus (#153) --------------------------------------------------------------

# The game as it ships: nothing owned, no forced chance, real swaps until a match
# leaves a Virus. At 5% a match group, 100 waves without one would mean it is broken.
func _run_virus_live() -> Array[String]:
	var fails: Array[String] = []
	Board.viruses_on = true
	var main: Node = await _play_on_main({"round": 1, "challenge": {}})
	main.target_score = 1 << 40
	RunData.moves_remaining = 200
	var board: Board = main.board
	var waves: Array[int] = [0]
	board.tiles_scored.connect(func(_counts: Dictionary) -> void: waves[0] += 1)
	RunData.round_stats["cur"] = RunData.stats_new()
	board.deserialize(Scenarios.board_data({"cells": PLAY_ON_MATCH}))   # a fixed start, so it replays
	await tree.process_frame
	board._virus_rng.seed = SEED   # once: the same stream all the way
	seed(SEED)
	while int(RunData.round_stats.cur.viruses) == 0 and waves[0] < 100:
		var move: Dictionary = BoardMatcher.find_best_swap(board.grid)
		if move.is_empty():
			break
		await board._try_swap(move.a, move.b)
		await _play_on_idle(board)
	Board.viruses_on = false
	if int(RunData.round_stats.cur.viruses) == 0 or board.virus_chance_override >= 0.0:
		fails.append("no Virus after %d scored waves (forced chance %s)" % [waves[0], board.virus_chance_override])
	await _play_on_free(main)
	RunData.start_new_run()
	return fails


# Every way a candy leaves the board spreads a Virus; a push off the board is no pop.
func _run_virus_routes() -> Array[String]:
	var fails: Array[String] = []
	# [route, setup, board, the act]
	var routes: Array = [
		["match", {}, {"cells": PLAY_ON_MATCH, "viruses": [Vector2i(3, 4)]},
			func(b: Board) -> void: await b._try_swap(PLAY_ON_SWAP[0], PLAY_ON_SWAP[1])],
		["blast", {"upgrades": {Upgrades.UPGRADE_BLAST: 1}},
			{"cells": PLAY_ON_MATCH, "viruses": [Vector2i(4, 3)], "board_state": {"upgrade_chance": 1.0}},
			func(b: Board) -> void: await b._try_swap(PLAY_ON_SWAP[0], PLAY_ON_SWAP[1])],
		["cherry_pick", {"items": ["cherry_pick"]}, {"viruses": [Vector2i(3, 4)]},
			func(b: Board) -> void: await b._handle_cherry_pick_click(Vector2i(3, 4))],
		["detonator", {"items": ["detonator"]}, {"viruses": [Vector2i(4, 4)]},
			func(b: Board) -> void: await b._handle_detonator_click(Vector2i(3, 4))],
		["hatch explosion", {}, {"cells": PLAY_ON_MATCH, "viruses": [Vector2i(4, 2)],
				"board_state": {"seed_hatch": "explosion_small", "seeds": [[4, 3, "common", 1]]}},
			func(b: Board) -> void: await b._try_swap(PLAY_ON_SWAP[0], PLAY_ON_SWAP[1])],
		["bomb blast", {}, {"bombs": {Vector2i(1, 1): 1}, "viruses": [Vector2i(2, 1)]},
			func(b: Board) -> void: await b.tick_bomb_timers()],
		["barrel_roll", {"items": ["barrel_roll"]}, {"viruses": [Vector2i(0, 4)]},
			func(b: Board) -> void: await b._handle_barrel_roll_click(Vector2i(0, 3))],
	]
	for route in routes:
		var label: String = route[0]
		var setup: Dictionary = {"challenge": {}}
		setup.merge(route[1])
		var main: Node = await _play_on_main(setup)
		main.target_score = 1 << 40
		var board: Board = main.board
		board.deserialize(Scenarios.board_data(route[2]))
		await tree.process_frame
		RunData.round_stats["cur"] = RunData.stats_new()
		seed(SEED)
		board._virus_rng.seed = SEED
		if route[1].has("items"):
			main.item_button(label).pressed.emit()
		await route[3].call(board)
		await _play_on_idle(board)
		var cur: Dictionary = RunData.round_stats.cur
		var recolors: int = int(cur.virus_recolors)
		if label == "barrel_roll":
			if recolors != 0 or _virus_cells(board).size() != 0 or RunData.count_consumable(label) != 0:
				fails.append("%s: %d recolors, Viruses left at %s" % [label, recolors, _virus_cells(board)])
		elif recolors < 1:
			fails.append("%s: spread nothing" % label)
		# The lone pop: left, right and the fallen upper neighbour make three (V3a).
		if label == "cherry_pick" and int(cur.big_pop) < 3:
			fails.append("cherry_pick: popping a lone Virus set off no match (big_pop %d)" % cur.big_pop)
		fails.append_array(_virus_board_problems(board, label, false))
		await _play_on_free(main)
	RunData.start_new_run()
	return fails


func _virus_cells(board: Board) -> Array:
	var out: Array = []
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			if board.grid[x][y] != null and (board.grid[x][y] as Tile).is_virus:
				out.append(Vector2i(x, y))
	return out


# A finished match, no move, or a hole (Drought leaves them, above the candies only).
func _virus_board_problems(board: Board, label: String, drought: bool) -> Array[String]:
	var fails: Array[String] = []
	if not BoardMatcher.find_all_matches(board.grid).is_empty():
		fails.append("%s: a finished match is left" % label)
	if not BoardMatcher.has_valid_move(board.grid):
		fails.append("%s: no valid move" % label)
	for x in range(Board.GRID_WIDTH):
		var seen_candy: bool = false
		for y in range(Board.GRID_HEIGHT):
			if board.grid[x][y] != null:
				seen_candy = true
			elif not drought or seen_candy:
				fails.append("%s: a hole at (%d, %d)" % [label, x, y])
	return fails


# Ten swaps each with a Virus for every match group.
func _run_virus_boards() -> Array[String]:
	var fails: Array[String] = []
	var bosses: Dictionary = {"drought": Bosses.BOSS_WAVE, "blackout": Bosses.BOSS_BLACKOUT,
			"minefield": Bosses.BOSS_BOMB_TILES, "gravity shift": Bosses.BOSS_GRAVITY_SHIFT,
			"gold drain": Bosses.BOSS_GOLD_DRAIN}
	for way in ["plain", "freeze_frame", "drought", "blackout", "minefield", "gravity shift", "gold drain"]:
		var boss: String = bosses.get(way, "")
		var main: Node = await _play_on_main({"round": 3 if boss != "" else 1, "challenge": {},
				"jokers": ["freeze_frame"] if way == "freeze_frame" else []}, boss)
		main.target_score = 1 << 40
		RunData.moves_remaining = 99
		RunData.win_condition_type = RunData.WIN_SCORE   # a boss round rolls its own; this one must not end
		var board: Board = main.board
		if boss != "" and RunData.current_boss_id != boss:
			fails.append("%s: the boss is '%s'" % [way, RunData.current_boss_id])
		var hints: Array = []
		board.virus_appeared.connect(func() -> void:
			hints.append([main.hint_label.text, main.hint_label.get_minimum_size().x]))
		# Board._ready dealt a random board: start from a fixed one, so a failure replays.
		var start: Dictionary = {"cells": PLAY_ON_MATCH}
		if way == "minefield":
			start["bombs"] = {Vector2i(1, 1): 5, Vector2i(6, 2): 5}
		if way == "gravity shift":
			start["board_state"] = {"pending_gravity": "left"}
		if way == "blackout":
			RunData.blackout_color = 2   # Main rolled it after Board._ready reseeded
		board.deserialize(Scenarios.board_data(start))
		await tree.process_frame
		board._virus_rng.seed = SEED   # once: the same stream all the way
		var viruses: int = 0
		var recolors: int = 0
		var deepest: int = 0
		var swaps: int = 0
		var failed_before: int = fails.size()
		for i in range(10):
			if way == "freeze_frame":   # a Freeze Frame super in every swap's match, a Virus beside it
				board.deserialize(Scenarios.board_data({"cells": PLAY_ON_SUPER, "super_shape": BoardMatcher.SHAPE_SQUARE,
						"viruses": [Vector2i(4, 4)]}))
				await tree.process_frame
			board.virus_chance_override = 1.0
			if way == "gold drain":
				RunData.gold = 1000
				if i == 1:
					board.virus_chance_override = 0.0   # the drain hint comes back
			var move: Dictionary = BoardMatcher.find_best_swap(board.grid)
			if way == "freeze_frame":
				move = {"a": PLAY_ON_SWAP[0], "b": PLAY_ON_SWAP[1]}
			if move.is_empty():
				fails.append("%s: swap %d: no move to make" % [way, i])
				break
			RunData.round_stats["cur"] = RunData.stats_new()
			seed(SEED + i)
			await board._try_swap(move.a, move.b)
			await _play_on_idle(board)
			swaps += 1
			var cur: Dictionary = RunData.round_stats.cur
			# The Virus hint outlasts the drain's on the swap that made it, and only then.
			if way == "gold drain" and i < 2:
				var want: String = "A Virus!" if i == 0 else "Gold Drain"
				if RunData.gold >= 1000 or not main.hint_label.text.begins_with(want):
					fails.append("gold drain: swap %d: gold %d, the hint is '%s'" % [i, RunData.gold, main.hint_label.text])
			viruses += int(cur.viruses)
			recolors += int(cur.virus_recolors)
			deepest = maxi(deepest, int(cur.cascades))
			fails.append_array(_virus_board_problems(board, "%s: swap %d" % [way, i], way == "drought"))
			for c in _virus_cells(board):
				if (board.grid[c.x][c.y] as Tile).type == RunData.blackout_color:
					fails.append("%s: swap %d: a Virus in the Blackout color at %s" % [way, i, c])
			if fails.size() > failed_before:
				break
		if swaps != 10 or viruses == 0 or recolors == 0:
			fails.append("%s: %d swaps, %d Viruses, %d recolors" % [way, swaps, viruses, recolors])
		# A Virus an item's cascade made must not mute the drain on a later swap that made none.
		if way == "gold drain":
			board.deserialize(Scenarios.board_data({"cells": PLAY_ON_MATCH}))
			await tree.process_frame
			board.virus_chance_override = 1.0
			RunData.consumables.assign(["color_convert"])
			board.arm_color_convert(0)
			RunData.round_stats["cur"] = RunData.stats_new()
			await board._handle_color_convert_click(PLAY_ON_SWAP[0])
			await _play_on_idle(board)
			if int(RunData.round_stats.cur.viruses) == 0:
				fails.append("gold drain: the Color Convert match made no Virus")
			board.virus_chance_override = 0.0
			RunData.gold = 1000
			main._gold_drain_this_round = 0   # the ten swaps above used up the round's cap
			var after: Dictionary = BoardMatcher.find_best_swap(board.grid)
			await board._try_swap(after.a, after.b)
			await _play_on_idle(board)
			if RunData.gold >= 1000 or not main.hint_label.text.begins_with("Gold Drain"):
				fails.append("gold drain: the swap after an item's Virus: gold %d, the hint is '%s'" % [RunData.gold, main.hint_label.text])
		if hints.is_empty() or not str(hints[0][0]).begins_with("A Virus!") or float(hints[0][1]) > 576.0:
			fails.append("%s: the hint as a Virus appeared: %s" % [way, hints.slice(0, 1)])
		print("      MEASURE virus_boards %s: %d Viruses and %d recolors in %d swaps, at most %d cascades" % [way, viruses, recolors, swaps, deepest])
		await _play_on_free(main)
	RunData.start_new_run()
	return fails


# --- glass_build (#484) --------------------------------------------------------

func _run_glass_build() -> Array[String]:
	var fails: Array[String] = []
	var all: Array = []
	for x in range(8):
		for y in range(8):
			all.append(Vector2i(x, y))
	# Ten swaps with everything at its limit, on boards full of glass and, every other time,
	# with glass in a third of the cells, so the shards find plain candies too.
	var main: Node = await _play_on_main({"round": 2, "challenge": {}, "items": ["shard_seeker", "shard_seeker"], "upgrades": {
		Upgrades.UPGRADE_CRYSTALLIZE: 5, Upgrades.UPGRADE_FINE_CRYSTAL: 3, Upgrades.UPGRADE_REFRACTION: 4,
		Upgrades.UPGRADE_SHATTERSTORM: 5, Upgrades.UPGRADE_GLASSWORKS: 4}})
	main.target_score = 1 << 40
	var board: Board = main.board
	if board.count_glass() != 12:
		fails.append("round start: %d glass, want 12" % board.count_glass())
	var most: int = 0
	var refracted: int = 0
	var slowest: int = 0
	for i in range(10):
		board.deserialize(Scenarios.board_data({"cells": PLAY_ON_MATCH, "glass": all if i % 2 == 0 else all.filter(func(c: Vector2i) -> bool: return (c.x + c.y) % 3 == 1)}))
		await tree.process_frame
		RunData.round_stats["cur"] = RunData.stats_new()
		seed(SEED + i)
		var before: int = Time.get_ticks_msec()
		await board._try_swap(PLAY_ON_SWAP[0], PLAY_ON_SWAP[1])
		await _play_on_idle(board)
		slowest = maxi(slowest, Time.get_ticks_msec() - before)
		var cur: Dictionary = RunData.round_stats.cur
		most = maxi(most, int(cur.shatters))
		refracted += int(cur.refracted)
		if int(cur.shatters) > 20 or int(cur.shatter_best) != int(cur.shatters):
			fails.append("swap %d: %d shatters, best %d, want 20 at most" % [i, cur.shatters, cur.shatter_best])
		if not board._refracted.is_empty() or not board._late_points.is_empty() or not BoardMatcher.find_all_matches(board.grid).is_empty():
			fails.append("swap %d: something was left open" % i)
		if all.any(func(c: Vector2i) -> bool: return board.grid[c.x][c.y] == null):
			fails.append("swap %d: the board has a hole" % i)
	print("      MEASURE glass_build: at most %d shatters a swap, %d refracted in 10 swaps, slowest swap %d ms at 0.01x animation" % [most, refracted, slowest])
	if most != 20 or refracted == 0:
		fails.append("ten boards: at most %d shatters and %d refracted, want 20 and some" % [most, refracted])
	# Continue the round from its save: the same glass, not 12 more.
	board.deserialize(Scenarios.board_data({"glass": [Vector2i(1, 1), Vector2i(6, 2)]}))
	var saved: Dictionary = JSON.parse_string(JSON.stringify(main._round_state()))
	await _play_on_free(main)
	RunData.set_saved_round_state(saved)
	main = await _round_screen()
	await _play_on_idle(main.board)
	if main.board.count_glass() != 2:
		fails.append("continued: %d glass, want 2" % main.board.count_glass())
	await _play_on_free(main)

	# Every item that breaks glass: with the chance forced, the shards leave glass and nothing pops.
	var c := Vector2i(3, 3)
	var acts: Dictionary = {
		"cherry_pick": func(b: Board) -> void: await b._handle_cherry_pick_click(c),
		"super_cherry_pick": func(b: Board) -> void: await b._handle_super_cherry_pick_click(c),
		"detonator": func(b: Board) -> void: await b._handle_detonator_click(c),
		"sugar_crusher": func(b: Board) -> void: await b._handle_sugar_crusher_click(c),
		"chromatic_bomb": func(b: Board) -> void: await b.use_chromatic_bomb((b.grid[c.x][c.y] as Tile).type),
		"super_cherry_pick on a super": func(b: Board) -> void: await b._handle_super_cherry_pick_click(c),
	}
	for label in acts:
		var on_super: bool = label.contains(" ")
		main = await _play_on_main({"round": 2, "challenge": {}, "jokers": ["row_clearer"] if on_super else [], "items": [label.get_slice(" ", 0)],
			"upgrades": {Upgrades.UPGRADE_REFRACTION: 1, Upgrades.UPGRADE_SHATTERSTORM: 1}})
		main.target_score = 1 << 40
		board = main.board
		var glass: Array = [Vector2i(5, 3)] if on_super else [c]
		board.deserialize(Scenarios.board_data({"cells": {c: "*"} if on_super else {}, "glass": glass, "board_state": {"upgrade_chance": 1.0}}))
		await tree.process_frame
		RunData.round_stats["cur"] = RunData.stats_new()
		seed(SEED)
		if label != "chromatic_bomb":
			main.item_button(label.get_slice(" ", 0)).pressed.emit()
		await acts[label].call(board)
		await _play_on_idle(board)
		var cur: Dictionary = RunData.round_stats.cur
		if int(cur.shatters) < 1 or int(cur.refracted) < 1 or int(cur.shatter_points) != 20 * int(cur.shatters) or not board._refracted.is_empty():
			fails.append("%s: %d shatters, %d refracted, %d points" % [label, cur.shatters, cur.refracted, cur.shatter_points])
		await _play_on_free(main)
	return fails


# --- play_on (#387) ------------------------------------------------------------
# Past the Score goal the round goes on while an accepted challenge is open,
# through the real Main scene: real swaps, buttons and consumables. The challenge
# is Bronze Super Activation with a target of 1, so plain matches never meet it
# and a swap through a super does. Gold starts at 0 (no interest) and Bronze pays
# 15g. Leftover swaps pay 10g for the first 5 and 1g after (#258): 16 left pay
# 61g, 15 pay 60g, 14 pay 59g (and the 19 some cases set by hand pay 64g).
# The cases stay on round 1, which no longer offers a challenge (#342): they also
# cover a round 1 challenge saved before that change.

const PLAY_ON_SWAP: Array = [Vector2i(5, 4), Vector2i(5, 5)]
# Each keeps a spare move in the top left, so no deadlock shuffle follows the swap.
const PLAY_ON_MATCH: Dictionary = {Vector2i(3, 4): 0, Vector2i(5, 5): 0, Vector2i(0, 0): 1, Vector2i(2, 1): 1}
const PLAY_ON_SUPER: Dictionary = {Vector2i(3, 4): "*", Vector2i(5, 5): 0, Vector2i(0, 0): 1, Vector2i(2, 1): 1}


# A round screen 10 points short of its real Score goal.
func _play_on_main(setup: Dictionary = {}, boss: String = "") -> Node:
	seed(SEED)
	var sc: Dictionary = {"round": 1, "gold": 0,
			"challenge": {"type": RunData.WIN_SUPER_ACTIVATION, "tier": 1}}
	sc.merge(setup, true)
	Scenarios.apply_setup(sc)
	if boss != "":
		RunData.ante_boss_id = boss
	RunData.purchased_vouchers.append(Vouchers.VOUCHER_SKIP_TOKEN)
	RunData.animation_speed_multiplier = 0.01
	var main: Node = await _round_screen()
	if RunData.challenge_type != "":
		RunData.set_win_target(RunData.challenge_type, 1)
	await _play_on_idle(main.board)
	main.board.add_score(main.target_score - 10)
	return main


func _play_on_idle(board: Board) -> void:
	await tree.process_frame
	# A board closed at round end stays busy for good, so it counts as settled.
	await _wait_for("the board to settle", func() -> bool: return not board.busy or board.closed)


func _play_on_swap(main: Node, cells: Dictionary = PLAY_ON_MATCH) -> void:
	main.board.deserialize(Scenarios.board_data({"cells": cells}))
	await tree.process_frame
	seed(SEED)
	await main.board._try_swap(PLAY_ON_SWAP[0], PLAY_ON_SWAP[1])


# Starts a swap that makes no match on the base board and leaves it reverting.
func _play_on_revert(main: Node) -> void:
	main.board.deserialize(Scenarios.board_data({}))
	main.board._try_swap(Vector2i(0, 0), Vector2i(1, 0))   # not awaited


func _play_on_free(main: Node) -> void:
	main.queue_free()
	await tree.process_frame


func _holding_problems(main: Node, label: String) -> Array[String]:
	var fails: Array[String] = []
	if main.round_over:
		fails.append("%s: the round ended with the challenge still open" % label)
	if not main.end_round_button.visible:
		fails.append("%s: no End round button" % label)
	if main.skip_token_button.visible:
		fails.append("%s: Skip Token is still offered" % label)
	return fails


func _won_problems(main: Node, label: String, gold: int, paid_challenge: bool) -> Array[String]:
	var fails: Array[String] = []
	if not main.round_over or not main.won_this_round:
		fails.append("%s: the round should have ended as a win (over %s, won %s)" % [label, main.round_over, main.won_this_round])
		return fails
	if main.end_round_button.visible:
		fails.append("%s: End round is still shown" % label)
	if gold >= 0 and RunData.gold != gold:
		fails.append("%s: gold %d, want %d" % [label, RunData.gold, gold])
	if main.result_label.text.contains("challenge done") != paid_challenge:
		fails.append("%s: the challenge %s be paid: %s" % [label, "should" if paid_challenge else "should not", main.result_label.text])
	if RunData.challenge_type != "":
		fails.append("%s: the challenge was left on the run" % label)
	return fails


# --- item_buttons (#462) -------------------------------------------------------
# What each item button says when two are owned and when one is armed, then the
# three displays that used to go stale.
func _run_item_buttons() -> Array[String]:
	var fails: Array[String] = []
	var main: Node = await _play_on_main({"jokers": ["lone_wolf"], "challenge": {}})
	var board: Board = main.board
	var arm := func(kind: String) -> void: board._armed_consumable = kind
	# id, text with two owned, how it is armed, armed text, armed button disabled
	var rows: Array = [
		["score_burst", "Use Score Burst (×2)"],
		["cherry_pick", "Cherry Pick (2)", arm.bind("cherry_pick"), "Cherry Pick Armed!", true],
		["super_cherry_pick", "Super Cherry Pick (2)", arm.bind("super_cherry_pick"), "Super Cherry Pick Armed!", true],
		["barrel_roll", "Barrel Roll (2)", arm.bind("barrel_roll"), "Barrel Roll Armed!", false],
		["tile_freeze", "Tile Freeze (2)", arm.bind("tile_freeze"), "Tile Freeze Armed!", true],
		["chromatic_bomb", "Chromatic Bomb (2)"],
		["reshuffle", "Re-shuffle (2)"],
		["wildcard_candy", "Wildcard Candy (2)", board.arm_wildcard_candy, "Place 3 candies", false],
		["mystery_box", "Mystery Box (2)"],
		["detonator", "Detonator (2)", arm.bind("detonator"), "Detonator: click target", false],
		["color_convert", "Color Convert (2)", board.arm_color_convert.bind(0), "Color Convert: click a tile", false],
		["sugar_rush", "Use Sugar Rush (×2)"],
		["sticky_candy", "Sticky Candy (2)", func(): RunData.sticky_candy_armed = true, "Sticky: ARMED", true],
		["swap_anywhere", "Swap Anywhere (2)", arm.bind("swap_anywhere"), "Swap Anywhere Armed!", true],
		["sugar_crusher", "Sugar Crusher (2)", arm.bind("sugar_crusher"), "Sugar Crusher Armed!", true],
		["super_converter", "Super Converter (2)", arm.bind("super_converter"), "Super Converter: click a candy", false],
		["joker_wax", "Joker Wax (2)", func(): RunData.wax_joker_id = "lone_wolf", "Wax: armed", true],
		["gravity_wedge", "Gravity Wedge (2)", func(): RunData.gravity_wedge_armed = true, "Gravity Wedge: ARMED", true],
		["seed_packet_common", "Seed Packet (common) (2)", arm.bind("seed_packet_common"), "Seed Packet (common) Armed!", true],
		["seed_packet_uncommon", "Seed Packet (uncommon) (2)", arm.bind("seed_packet_uncommon"), "Seed Packet (uncommon) Armed!", true],
		["seed_packet_rare", "Seed Packet (rare) (2)", arm.bind("seed_packet_rare"), "Seed Packet (rare) Armed!", true],
		["joker_polish", "Joker Polish (2)", func(): RunData.polished_joker_id = "lone_wolf", "Polish: active (×2 left)", true],
	]
	for it in Items.catalog():
		if it.category == "consumable" and not rows.any(func(r): return r[0] == it.id):
			fails.append("%s: a consumable without a row in this check" % it.id)
	for row in rows:
		var id: String = row[0]
		var button: Button = _consumable_button(main, id)
		if button == null:
			fails.append("%s: no button" % id)
			continue
		RunData.consumables = []
		main._refresh_ui(0)
		if button.visible:
			fails.append("%s: shown with none owned" % id)
		RunData.consumables = [id, id]
		main._refresh_ui(0)
		if not button.visible or button.disabled or button.text != row[1]:
			fails.append("%s: shown %s, disabled %s, '%s', want '%s'" % [id, button.visible, button.disabled, button.text, row[1]])
		if row.size() > 2:
			row[2].call()
			main._refresh_ui(0)
			if not button.visible or button.disabled != row[4] or button.text != row[3]:
				fails.append("%s armed: shown %s, disabled %s, '%s', want '%s'" % [id, button.visible, button.disabled, button.text, row[3]])
			board._armed_consumable = ""
			RunData.sticky_candy_armed = false
			RunData.gravity_wedge_armed = false
			RunData.wax_joker_id = ""
			RunData.polished_joker_id = ""

	# Selling the polished joker frees the Polish button and its line in the list.
	RunData.consumables = ["joker_polish"]
	RunData.polished_joker_id = "lone_wolf"
	main._refresh_ui(0)
	main._joker_hud._tooltip_index = 0
	main._joker_hud._on_sell_pressed()
	var polish: Button = _consumable_button(main, "joker_polish")
	if polish.disabled or polish.text != "Joker Polish (1)" or main.left_items_label.text.contains("Polished:"):
		fails.append("polished joker sold: button '%s' (disabled %s), list '%s'" % [polish.text, polish.disabled, main.left_items_label.text])

	# An item out of a Mystery Box is in Match Stats at once.
	seed(SEED)
	RunData.permanent_items.clear()
	for i in range(100):
		if not RunData.permanent_items.is_empty():
			break
		RunData.consumables = ["mystery_box"]
		main._refresh_ui(0)
		_consumable_button(main, "mystery_box").pressed.emit()
	var shown: String = main.items_label.text
	main._refresh_items_label()
	if RunData.permanent_items.is_empty() or main.items_label.text != shown:
		fails.append("Mystery Box: got %s, Match Stats shows '%s'" % [RunData.permanent_items, shown])

	# Swaps banked by Free Lookahead are in the list, and go when one is used.
	RunData.consumables = []
	board._free_move_armed = 1
	await tree.process_frame
	await tree.process_frame
	if not main.left_items_label.text.contains("Banked Swaps: 1"):
		fails.append("Free Lookahead: the list shows '%s'" % main.left_items_label.text)
	main.get_node("UI/ConsumableButtons/FreeLookaheadButton").pressed.emit()
	await tree.process_frame
	await tree.process_frame
	if main.left_items_label.text.contains("Banked Swaps"):
		fails.append("Free Lookahead: the used swap is still listed")
	await _play_on_free(main)

	# One Sugar Rush lasts three matching swaps, counted down in the list, and the
	# other copy is still there to use after them (#457).
	main = await _play_on_main({"items": ["sugar_rush", "sugar_rush"]})
	var rush: Button = main.item_button("sugar_rush")
	rush.pressed.emit()
	for left in [3, 2, 1, 0]:
		if left < 3:
			await _play_on_swap(main)
			await _play_on_idle(main.board)
		var listed: String = main.left_items_label.text
		var counter_ok: bool = listed.contains("Sugar Rush ×%d[" % left) if left > 0 else not listed.contains("Sugar Rush ×")
		if RunData.sugar_rush_charges != left or RunData.count_consumable("sugar_rush") != 1 or not counter_ok \
				or rush.visible != (left == 0):
			fails.append("Sugar Rush with %d left: %d charges, %d owned, button shown %s, list '%s'" % [left,
					RunData.sugar_rush_charges, RunData.count_consumable("sugar_rush"), rush.visible, listed])
	rush.pressed.emit()
	if RunData.sugar_rush_charges != 3 or RunData.count_consumable("sugar_rush") != 0:
		fails.append("second Sugar Rush: %d charges, %d owned, want 3 and 0" % [RunData.sugar_rush_charges, RunData.count_consumable("sugar_rush")])
	await _play_on_free(main)
	RunData.start_new_run()
	return fails


# Presses while candies move, and the board after the round (#415).
func _run_busy_presses() -> Array[String]:
	var fails: Array[String] = []
	var main: Node = await _play_on_main({"items": ["sticky_candy", "gravity_wedge", "score_burst"], "challenge": {}})
	var board: Board = main.board
	for id in ["sticky_candy", "gravity_wedge"]:
		var press: Callable = main.item_button(id).pressed.emit
		var armed: String = id + "_armed"
		_play_on_revert(main)
		if not board.busy:
			fails.append("%s: the swap should still be playing" % id)
		press.call()
		if RunData.get(armed) or RunData.count_consumable(id) != 1:
			fails.append("%s: a press during a swap was taken" % id)
		await _play_on_idle(board)
		press.call()
		if not RunData.get(armed) or RunData.count_consumable(id) != 0:
			fails.append("%s: a press on a settled board did nothing" % id)
		RunData.set(armed, false)
	await _play_on_free(main)

	# Another item between two Wildcard placements: the button leads back to them (#459).
	main = await _play_on_main({"items": ["wildcard_candy", "cherry_pick", "reshuffle"], "challenge": {}})
	board = main.board
	var wild: Button = main.item_button("wildcard_candy")
	wild.pressed.emit()
	board._on_board_press(board._grid_to_pos(0, 0))
	main.item_button("cherry_pick").pressed.emit()
	if not board.is_cherry_pick_armed() or not wild.visible or wild.disabled or wild.text != "Place 2 candies":
		fails.append("wildcard: with Cherry Pick armed its button shows '%s' (visible %s)" % [wild.text, wild.visible])
	wild.pressed.emit()
	var placed: int = 0
	for x in [2, 4]:
		board._on_board_press(board._grid_to_pos(x, 0))
		if board.grid[x][0] != null and board.grid[x][0].is_wildcard:
			placed += 1
	if placed != 2 or wild.visible:
		fails.append("wildcard: %d of the 2 placements left worked after another item" % placed)
	await _play_on_idle(board)
	# Re-shuffle lets go of a picked candy.
	board._handle_click(Vector2i(6, 6))
	main.item_button("reshuffle").pressed.emit()
	if board.selected != Vector2i(-1, -1):
		fails.append("reshuffle: the picked candy stays selected")
	await _play_on_idle(board)
	await _play_on_free(main)

	# Skip Token ends the round while a swap is still going back: the board stays shut.
	main = await _play_on_main({"challenge": {}})
	board = main.board
	_play_on_revert(main)
	main._on_skip_token_pressed()
	if not main.round_over:
		fails.append("round end: Skip Token should have ended the round")
	for i in range(60):
		await tree.process_frame
	if not board.busy:
		fails.append("round end: the board opened again behind the result")
	board._on_board_press(board._grid_to_pos(3, 3))
	if board.selected != Vector2i(-1, -1):
		fails.append("round end: a candy can still be picked behind the result")
	await _play_on_free(main)

	# So does the swap that wins the round.
	main = await _play_on_main({"challenge": {}})
	await _play_on_swap(main)
	if not main.round_over or not main.board.busy:
		fails.append("winning swap: round over %s, board shut %s" % [main.round_over, main.board.busy])
	await _play_on_free(main)

	# The menu buttons still work on the result screen, though the board stays busy.
	for want in ["StartMenu", "DebugMenu"]:
		main = await _play_on_main({"challenge": {}})
		await _play_on_swap(main)
		var screen: Node = await _screen_after(main,
				main._on_quit_pressed if want == "StartMenu" else main._on_debug_menu_pressed)
		var opened: String = screen.scene_file_path.get_file().get_basename() if screen != null else "nothing"
		if opened != want:
			fails.append("result screen: the button opened %s, want %s" % [opened, want])
		tree.current_scene = null
		if screen != null:
			await _play_on_free(screen)
	return fails


func _run_play_on() -> Array[String]:
	var fails: Array[String] = []

	# AC-1: the goal swap holds the round; the swap that does the challenge wins it.
	var main: Node = await _play_on_main({"items": ["cherry_pick", "joker_polish"]})
	await _play_on_swap(main)
	fails.append_array(_holding_problems(main, "goal swap"))
	if not main.hint_label.text.contains("End round"):
		fails.append("goal swap: the hint does not say what to do: %s" % main.hint_label.text)
	var button: Rect2 = main.end_round_button.get_global_rect()
	if not main.get_viewport_rect().encloses(button):
		fails.append("layout: End round is off screen: %s" % button)
	for path in ["BoardWell", "UI/HintLabel", "UI/JokerPolishButton", "UI/ConsumableButtons/CherryPickButton",
			"UI/QuitButton", "UI/DebugMenuButton", "UI/JokerSlots"]:
		var other: Control = main.get_node(path)
		if other.get_global_rect().intersects(button):
			fails.append("layout: End round %s covers %s %s" % [button, path, other.get_global_rect()])
	await _play_on_swap(main, PLAY_ON_SUPER)
	fails.append_array(_won_problems(main, "challenge done", 59 + 15, true))
	await _play_on_free(main)

	# AC-1: or the swaps run out, still a win, and the missed challenge pays nothing.
	main = await _play_on_main()
	RunData.moves_remaining = 2
	await _play_on_swap(main)
	fails.append_array(_holding_problems(main, "one swap left"))
	await _play_on_swap(main)
	fails.append_array(_won_problems(main, "out of swaps", 0, false))
	await _play_on_free(main)

	# AC-2: End round keeps the leftover-swap gold. It waits for a moving board and
	# puts away an armed consumable.
	main = await _play_on_main({"items": ["detonator"]})
	await _play_on_swap(main)
	_play_on_revert(main)
	main.end_round_button.pressed.emit()
	if main.round_over:
		fails.append("End round acted while the board was busy")
	await _play_on_idle(main.board)
	RunData.moves_remaining = 19
	main.item_button("detonator").pressed.emit()
	main.end_round_button.pressed.emit()
	fails.append_array(_won_problems(main, "End round", 64, false))
	if main.item_button("detonator").visible or RunData.count_consumable("detonator") != 1:
		fails.append("End round: the armed Detonator should be put away unused (shown %s, owned %d)" % [main.item_button("detonator").visible, RunData.count_consumable("detonator")])
	await _play_on_free(main)

	# AC-3: no challenge, a challenge already done, and a boss round end as before.
	main = await _play_on_main({"challenge": {}})
	await _play_on_swap(main)
	fails.append_array(_won_problems(main, "no challenge", 60, false))
	await _play_on_free(main)
	main = await _play_on_main()
	RunData.add_win_progress(RunData.WIN_SUPER_ACTIVATION, 1)
	await _play_on_swap(main)
	fails.append_array(_won_problems(main, "challenge already done", 60 + 15, true))
	await _play_on_free(main)
	main = await _play_on_main({"round": 3}, Bosses.BOSS_TIGHT_DEADLINE)   # a Score boss
	await _play_on_swap(main)
	fails.append_array(_won_problems(main, "boss round", -1, false))
	await _play_on_free(main)

	# AC-4: Score Burst reaches the goal; Skip Token does nothing while holding.
	main = await _play_on_main({"items": ["score_burst"]})
	main.item_button("score_burst").pressed.emit()
	fails.append_array(_holding_problems(main, "Score Burst"))
	main.skip_token_button.pressed.emit()
	if main.round_over or RunData.skip_tokens_used_this_ante != 0:
		fails.append("Skip Token was spent while holding")
	await _play_on_free(main)
	# Score Burst while a matchless swap reverts: no swap follows to show the button.
	main = await _play_on_main({"items": ["score_burst"]})
	_play_on_revert(main)
	main.item_button("score_burst").pressed.emit()
	await _play_on_idle(main.board)
	fails.append_array(_holding_problems(main, "Score Burst mid-revert"))
	await _play_on_free(main)

	# AC-4: a consumable reaches the goal, and a later one does the challenge.
	main = await _play_on_main({"items": ["cherry_pick", "color_convert"]})
	main.item_button("cherry_pick").pressed.emit()
	main.board._handle_cherry_pick_click(Vector2i(0, 7))
	await _play_on_idle(main.board)
	fails.append_array(_holding_problems(main, "Cherry Pick"))
	main.board.deserialize(Scenarios.board_data({"cells": PLAY_ON_SUPER}))
	await tree.process_frame
	main.board.arm_color_convert(0)
	main.board._handle_color_convert_click(PLAY_ON_SWAP[0])
	await _play_on_idle(main.board)
	fails.append_array(_won_problems(main, "Color Convert does the challenge", 61 + 15, true))
	await _play_on_free(main)

	# AC-4: a round saved while holding comes back holding.
	main = await _play_on_main()
	await _play_on_swap(main)
	var saved: Dictionary = JSON.parse_string(JSON.stringify(main._round_state()))
	var score: int = main.board.score
	await _play_on_free(main)
	RunData.set_saved_round_state(saved)
	main = await _round_screen()
	await _play_on_idle(main.board)
	fails.append_array(_holding_problems(main, "reload"))
	if main.board.score != score or RunData.moves_remaining != 15 or not RunData.challenge_open():
		fails.append("reload: score %d (want %d), swaps %d (want 15), challenge open %s" % [main.board.score, score, RunData.moves_remaining, RunData.challenge_open()])
	main.end_round_button.pressed.emit()
	fails.append_array(_won_problems(main, "End round after reload", 60, false))
	await _play_on_free(main)

	# #388: the saved round keeps its goal. A save from before #388 has no
	# "target" key: ante 1 round 1 stays at 300, so a score of 320 is still won.
	main = await _play_on_main()
	main.target_score = 300
	main.board.add_score(320 - main.board.score)
	RunData.moves_remaining = 10
	saved = JSON.parse_string(JSON.stringify(main._round_state()))
	saved.erase("target")
	await _play_on_free(main)
	RunData.set_saved_round_state(saved)
	main = await _round_screen()
	await _play_on_idle(main.board)
	if main.target_score != 300:
		fails.append("old save: goal %d, want 300" % main.target_score)
	fails.append_array(_holding_problems(main, "old save"))
	main.end_round_button.pressed.emit()
	fails.append_array(_won_problems(main, "old save End round", 55, false))
	await _play_on_free(main)

	# A saved goal is used as written (345 is neither curve's) and saved back.
	main = await _play_on_main()
	saved = JSON.parse_string(JSON.stringify(main._round_state()))
	saved["target"] = 345.0
	await _play_on_free(main)
	RunData.set_saved_round_state(saved)
	main = await _round_screen()
	await _play_on_idle(main.board)
	if main.target_score != 345 or int(main._round_state().get("target", 0)) != 345:
		fails.append("saved goal: goal %d, saved back %s, want 345" % [main.target_score, str(main._round_state().get("target"))])
	await _play_on_free(main)

	# AC-4: Sugar Rush and Mystery Box wait for a still board, so neither saves or
	# ends a half-resolved one.
	main = await _play_on_main({"items": ["sugar_rush", "mystery_box"]})
	await _play_on_swap(main)
	_play_on_revert(main)
	main.item_button("sugar_rush").pressed.emit()
	main.item_button("mystery_box").pressed.emit()
	if RunData.count_consumable("sugar_rush") != 1 or RunData.count_consumable("mystery_box") != 1:
		fails.append("a consumable was used on a moving board")
	await _play_on_idle(main.board)
	await _play_on_free(main)

	# A Reckless swap costs 2: on the last swap the count stops at 0.
	main = await _play_on_main({"jokers": ["reckless"]})
	await _play_on_swap(main)
	RunData.moves_remaining = 1
	_play_on_revert(main)
	await _play_on_idle(main.board)
	fails.append_array(_won_problems(main, "Reckless last swap", -1, false))
	if RunData.moves_remaining != 0:
		fails.append("Reckless last swap: %d swaps left, want 0" % RunData.moves_remaining)
	await _play_on_free(main)
	RunData.start_new_run()
	return fails

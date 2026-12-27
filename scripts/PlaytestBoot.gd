extends RefCounted
class_name PlaytestBoot

# Dev playtest boot: skip the main menu and drop straight into a ready test
# setup. Only active when the game is started with user args after "--":
#
#   godot --path . -- --playtest scenario=mirror_row_clearer
#   godot --path . -- --playtest scene=shop jokers=mirror,lone_wolf items=joker_polish gold=500
#
# scenario=<name> (see scripts/Scenarios.gd) sets up that scenario's run, opens
# the round with its exact board and highlights the swap to make; the other
# keys then add to it. Keys (all optional):
#   scenario=<name>   a named Scenarios entry (unknown name: listed, then ignored)
#   scene=main|shop|menu|settings|intro|debug   where to open (default main: a fresh round;
#                     intro is the round intro, which the game only shows before
#                     round 2 of an ante (use round=2); menu the start menu)
#   mood=day|night    show that look (default: the saved setting, which is not changed)
#   jokers=a,b,c      joker ids, added left to right in this slot order; paint:5
#                     prints candy color 5 on it (#135), else one is rolled
#   items=x,y         item ids, each applied as if bought (repeat an id for copies)
#   gold=N            starting gold (default 500)
#   round=N           absolute round number (default 1)
#   save=1            allow saving (default: saving is off, so the real run is safe)
#   autoplay=1        with a scenario: make its swap automatically (self-playtest)
#   upgrades=a,a,b    shop upgrade ids (Upgrades.gd), one copy each (repeat for more);
#                     color_starter:5 gives the copy candy color 5 (#485), else one is rolled
#   vouchers=a,b      voucher ids (Vouchers.gd) already owned, e.g. vouchers=wider_selection
#   call=<CODE>       join that dev-call code right after boot (#349); call=env reads it
#                     from the CALL_PROBE_CODE environment variable. Debug builds only;
#                     the code is never printed. With shot= the screenshot waits (up to
#                     20 s) until the call is confirmed, so the indicator is in the PNG
#   name=<NAME>       the player name sent with call= (default: player)
#   record=1          with call=: tick the "record the game screen" box once the call is
#                     confirmed (#350). Debug builds only
#   seg=<5..60>       the recording's segment length in seconds (default 60)
#   shot=<png path>   with autoplay: once things settle (round end if the scenario
#                     has a target), save a screenshot there and quit. With
#                     scene=shop|menu|settings|intro: screenshot that screen once it
#                     has drawn, then quit
#
# Unknown ids are skipped with a warning so a typo never blocks the launch.
#
# In a web debug export the same keys come from the page URL, for example
# index.html?playtest&scene=shop&call=ABC234&record=1&seg=10 (see web_args).

# True while a playtest boot without save=1 is running: RunData.save_game does
# nothing, so a dev playtest never overwrites the player's real saved run. Lives
# here (not on RunData) so the save round-trip test's field sweep never sets it.
static var no_save: bool = false

# The scenario whose board Main should lay out on entry ({} for none).
static var pending_scenario: Dictionary = {}

# Self-playtest: make the scenario's swap automatically, then optionally save a
# screenshot to shot_path and quit (so a change can be checked by eye from the
# PNG without a human at the keyboard).
static var autoplay: bool = false
static var shot_path: String = ""
# The scene= the playtest opened. Only that screen takes the shot= screenshot,
# not, say, a shop reached later from a scenario run.
static var open_scene: String = ""
const SCENES: Dictionary = {
	"main": "res://scenes/Main.tscn",
	"shop": "res://scenes/Shop.tscn",
	"menu": "res://scenes/StartMenu.tscn",
	"settings": "res://scenes/SettingsScreen.tscn",
	"intro": "res://scenes/RoundIntro.tscn",
	"debug": "res://scenes/DebugMenu.tscn",
}
# True when call= asked to join a dev call: a shot= screenshot then waits for the
# join to be confirmed first (#349).
static var call_wanted: bool = false

# True once this process has booted a playtest (see claim_boot). no_save stays
# on for the rest of the process on purpose: everything after a playtest boot is
# still a playtest, so the real save is never written or deleted.
static var _booted: bool = false


# The parsed playtest config, or {} when the game wasn't started with --playtest.
static func parse(args: PackedStringArray) -> Dictionary:
	if not args.has("--playtest"):
		return {}
	var cfg: Dictionary = {"scene": "main", "jokers": [], "items": [], "gold": 500, "round": 1, "save": false, "scenario": ""}
	for a in args:
		var eq: int = a.find("=")
		if eq <= 0:
			continue
		var key: String = a.substr(0, eq).trim_prefix("--")
		var val: String = a.substr(eq + 1)
		match key:
			"scene":
				cfg.scene = val if SCENES.has(val) else "main"
			"mood":
				cfg.mood = val.strip_edges()
			"jokers", "items", "upgrades", "vouchers":
				var ids: Array = []
				for s in val.split(",", false):
					ids.append(s.strip_edges())
				cfg[key] = ids
			"gold":
				cfg.gold = int(val)
			"round":
				cfg.round = maxi(1, int(val))
			"save":
				cfg.save = val == "1" or val == "true"
			"scenario":
				cfg.scenario = val.strip_edges()
			"autoplay":
				cfg.autoplay = val == "1" or val == "true"
			"shot":
				cfg.shot = val.strip_edges()
			"call":
				cfg.call = val.strip_edges()
			"name":
				cfg.name = val.strip_edges()
			"record":
				cfg.record = val == "1" or val == "true"
			"seg":
				cfg.seg = clampi(int(val), CallScreen.MIN_SEG_MS / 1000, CallScreen.MAX_SEG_MS / 1000)
	return cfg


# Set up RunData from `cfg` and return the scene to open. Prints what it did.
static func apply(cfg: Dictionary) -> String:
	no_save = not bool(cfg.save)
	pending_scenario = {}
	autoplay = bool(cfg.get("autoplay", false))
	shot_path = str(cfg.get("shot", ""))
	if str(cfg.get("scenario", "")) != "":
		var sc: Dictionary = Scenarios.by_name(cfg.scenario)
		if sc.is_empty():
			push_warning("[Playtest] unknown scenario '%s'. Known: %s" % [cfg.scenario, ", ".join(Scenarios.names())])
		else:
			Scenarios.apply_setup(sc)
			pending_scenario = sc
			print("[Playtest] scenario %s: %s\n[Playtest] Try: %s" % [sc.name, sc.about, sc.try])
			cfg.scene = "main"
	if cfg.has("mood"):
		AeroTheme.set_mood(cfg.mood)
	if pending_scenario.is_empty():
		RunData.start_new_run()
		RunData.gold = int(cfg.gold)
		Scenarios.set_round(int(cfg.round))   # also re-rolls the ante's boss and voucher
		RunData.clear_saved_round_state()
	for entry in cfg.jokers:
		var id: String = str(entry).get_slice(":", 0)
		var color: String = str(entry).get_slice(":", 1) if str(entry).contains(":") else ""
		if Jokers.by_id(id).is_empty():
			push_warning("[Playtest] unknown joker id '%s' skipped" % id)
			continue
		if not RunData.has_joker_slot_available():
			RunData.bonus_joker_slots += 1   # a playtest may ask for more than 5
		RunData.add_joker(id, {}, int(color) if color.is_valid_int() else -1)
	for id in cfg.items:
		var item: Dictionary = Items.by_id(id)
		if item.is_empty():
			push_warning("[Playtest] unknown item id '%s' skipped" % id)
			continue
		if not RunData.apply_purchase(item):
			push_warning("[Playtest] item '%s' did not apply" % id)
	for id in cfg.get("vouchers", []):
		var voucher: Dictionary = Vouchers.by_id(id)
		if voucher.is_empty() or not RunData.apply_purchase(voucher):
			push_warning("[Playtest] voucher '%s' skipped" % id)
	for entry in cfg.get("upgrades", []):
		var id: String = str(entry).get_slice(":", 0)
		var color: String = str(entry).get_slice(":", 1) if str(entry).contains(":") else ""
		if Upgrades.by_id(id).is_empty():
			push_warning("[Playtest] unknown upgrade id '%s' skipped" % id)
			continue
		RunData.add_upgrade(id, int(color) if color.is_valid_int() else -1)
	print("[Playtest] %s · round %d · %dg · jokers %s colors %s · items %s · upgrades %s · color starter copies %s · saving %s" % [
		cfg.scene, RunData.round_number, RunData.gold, RunData.joker_slots, RunData.joker_colors,
		cfg.items, RunData.upgrade_counts, RunData.color_starter_copies, "on" if cfg.save else "off"])
	call_wanted = false
	if str(cfg.get("call", "")) != "":
		var code: String = OS.get_environment("CALL_PROBE_CODE") if str(cfg.call) == "env" else str(cfg.call)
		call_wanted = true
		print("[Playtest] call=<set> name=%s" % CallLink.clean_name(str(cfg.get("name", ""))))
		FeedbackOverlay.join_call(code, str(cfg.get("name", "")))
		FeedbackOverlay.record_seg_ms = int(cfg.get("seg", CallScreen.DEFAULT_SEG_MS / 1000)) * 1000
		if bool(cfg.get("record", false)):
			FeedbackOverlay.set_record_wanted(true)   # starts once the call is confirmed
	open_scene = cfg.scene
	return SCENES[open_scene]


# Called by Main._ready once the round is set up: lay out the pending
# scenario's board and highlight the swap to make. No-op without a scenario.
static func place_board(board: Node) -> void:
	if pending_scenario.is_empty():
		return
	var sc: Dictionary = pending_scenario
	pending_scenario = {}
	Scenarios.apply_round_state(sc)
	if sc.has("target"):
		board.get_parent().target_score = int(sc.target)   # e.g. one swap wins the round
		board.get_parent()._refresh_ui(board.score)        # show the new target in the HUD
	board.deserialize(Scenarios.board_data(sc))
	Scenarios.apply_round_start(sc, board)
	var cells: Dictionary = {}
	for c in sc.get("swap", []):
		cells[c] = true
	board._apply_hint_cells(cells)
	# What to try, in the right column's empty band between the joker row
	# (ends y ~532) and Save & Quit (starts y ~710). Under the board it covered
	# Main's "Click a tile..." hint; the lower-left column holds the consumable
	# buttons whenever any are owned.
	var note := Label.new()
	note.name = "PlaytestNote"
	note.text = "PLAYTEST: %s\nTry: %s" % [sc.about, sc.try]
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	note.position = Vector2(950, 540)
	note.size = Vector2(316, 146)
	note.clip_text = true
	note.add_theme_font_size_override("font_size", 12)
	note.theme_type_variation = "StripLabel"
	var backing: StyleBoxFlat = AeroStyle.strip_box(AeroTheme.mood)
	backing.set_content_margin_all(6.0)
	note.add_theme_stylebox_override("normal", backing)
	note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# On Main itself, below the UI CanvasLayer, so tooltips draw over the note.
	board.get_parent().add_child(note)
	if autoplay:
		_autoplay.call_deferred(board, sc)


# Make the scenario's swap, wait for it (and the round end, if the scenario has
# a target), then save a screenshot to shot_path and quit when one was asked for.
# shot= needs a windowed run: under --headless the dummy renderer has no
# viewport image, so the screenshot fails with an error and the run still quits.
static func _autoplay(board: Node, sc: Dictionary) -> void:
	var tree: SceneTree = board.get_tree()
	await tree.create_timer(0.6).timeout   # let the first frames draw
	if not await _wait_until(tree, func() -> bool: return not board.busy, 8.0):
		push_warning("[Playtest] board still busy after 8s; swapping anyway")
	var swap: Array = sc.get("swap", [])
	if swap.size() == 2:
		await board._try_swap(swap[0], swap[1])
	var main: Node = board.get_parent()
	if sc.get("end_round", false):   # #387: the scenario finishes by pressing End round
		main.end_round_button.pressed.emit()
	var settled := func() -> bool:
		# A finished round counts even when busy: End round leaves the board disabled.
		return main.round_over or (not board.busy and not sc.has("target"))
	if not await _wait_until(tree, settled, 8.0):
		push_warning("[Playtest] not settled after 8s (busy=%s); the screenshot may be mid-cascade" % board.busy)
	await tree.create_timer(1.2).timeout   # result overlay and toasts settle
	if shot_path != "":
		await _await_call(tree)
		_shoot(board)


# Called at the end of a screen's _ready: with shot= set, screenshot it once it
# has drawn and quit (its self-playtest; no autoplay needed). The round itself
# needs a scenario with autoplay=1 instead.
static func screen_ready(screen: Node, scene: String) -> void:
	if shot_path == "" or not _booted or open_scene != scene:
		return
	await screen.get_tree().create_timer(0.8).timeout
	await _await_call(screen.get_tree())
	_shoot(screen)


# With call= set, wait up to 20 s for the join to be confirmed (or refused) so the
# screenshot shows the indicator; on failure print the call's last status and go on.
static func _await_call(tree: SceneTree) -> void:
	if not call_wanted:
		return
	var settled := func() -> bool:
		return FeedbackOverlay.is_in_call() or FeedbackOverlay.call_link == null or not FeedbackOverlay.call_link.is_joined()
	await _wait_until(tree, settled, 20.0)
	if not FeedbackOverlay.is_in_call():
		printerr("[Playtest] call not confirmed: %s" % FeedbackOverlay.last_call_status)
	await tree.create_timer(0.3).timeout   # let the indicator draw


# Save the viewport to shot_path and quit: exit 0 when the PNG was written.
static func _shoot(node: Node) -> void:
	var tree: SceneTree = node.get_tree()
	var img: Image = null
	if DisplayServer.get_name() != "headless":
		img = node.get_viewport().get_texture().get_image()
	if img == null:
		printerr("[Playtest] screenshot %s failed: no viewport image (shot= needs a windowed run, not --headless)" % shot_path)
		tree.quit(1)
		return
	var err: int = img.save_png(shot_path)
	print("[Playtest] screenshot %s (%s)" % [shot_path, "ok" if err == OK else "error %d" % err])
	tree.quit(0 if err == OK else 1)


# Polls done() every 0.1s until it is true or timeout seconds pass. True when
# done() came true in time.
static func _wait_until(tree: SceneTree, done: Callable, timeout: float) -> bool:
	var waited: float = 0.0
	while not done.call():
		if waited >= timeout:
			return false
		await tree.create_timer(0.1).timeout
		waited += 0.1
	return true


# The playtest args in a page URL's query string: "?playtest&scene=shop&call=ABC234"
# gives ["--playtest", "scene=shop", "call=ABC234"]. A query without `playtest` (or an
# empty one) gives []. Keys and values are percent-decoded; the order is kept.
static func web_args(search: String) -> PackedStringArray:
	var out := PackedStringArray()
	var wanted: bool = false
	for part in search.trim_prefix("?").split("&", false):
		var eq: int = part.find("=")
		var key: String = (part if eq < 0 else part.substr(0, eq)).uri_decode()
		if key == "playtest":
			wanted = true
			out.append("--playtest")
		elif eq < 0:
			out.append(key)
		else:
			out.append(key + "=" + part.substr(eq + 1).uri_decode())
	return out if wanted else PackedStringArray()


# Called first thing by StartMenu._ready. True when it took over the launch.
static func try_boot(tree: SceneTree) -> bool:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if OS.has_feature("web"):
		args.append_array(web_args(str(JavaScriptBridge.eval("window.location.search", true))))
	var cfg: Dictionary = claim_boot(args)
	if cfg.is_empty():
		return false
	var scene: String = apply(cfg)
	tree.change_scene_to_file.call_deferred(scene)
	return true


# The playtest config to boot with, or {} when not to boot: only in debug
# builds (editor runs and debug exports; never a release build), and only once
# per process. --playtest stays in the args for the whole process, so without
# the once-only guard every return to the main menu (Return to Menu, Quit,
# the Settings and Debug back buttons) would wipe the run back to the playtest
# setup and the menu would never show.
static func claim_boot(args: PackedStringArray, debug_build: bool = OS.is_debug_build()) -> Dictionary:
	if _booted or not debug_build:
		return {}
	var cfg: Dictionary = parse(args)
	if not cfg.is_empty():
		_booted = true
	return cfg

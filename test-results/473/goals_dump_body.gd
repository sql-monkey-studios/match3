extends RefCounted

# The work of goals_dump.gd, in its own file because autoload names are not known yet
# while a `-s` script is compiled. Saving is off, so the real saved game is safe.

const PANEL := Rect2i(0, 8, 345, 180)
const COLUMNS: int = 4

var _tree: SceneTree
var _lines: PackedStringArray = []


func run(tree: SceneTree) -> void:
	_tree = tree
	PlaytestBoot.no_save = true
	var out: String = ""
	var shots: String = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
		elif arg.begins_with("--shots="):
			shots = arg.trim_prefix("--shots=")
	if out != "":
		await _dump()
		var file := FileAccess.open(out, FileAccess.WRITE)
		file.store_string("\n".join(_lines) + "\n")
		file.close()
		print("%d lines written" % _lines.size())
	if shots != "":
		await _shoot(shots)


func _round_screen(round_number: int, challenge: String = "") -> Node:
	seed(473)
	Scenarios.apply_setup({"round": round_number})
	RunData.pending_challenge_type = challenge
	RunData.pending_challenge_tier = 1 if challenge != "" else 0
	var main: Node = load("res://scenes/Main.tscn").instantiate()
	_tree.root.add_child(main)
	while main._joker_hud == null:
		await _tree.process_frame
	for i in range(3):
		await _tree.process_frame
	return main


# Every visible line in the goal panel, top to bottom.
func _note(what: String, main: Node) -> void:
	await _tree.process_frame
	_lines.append("== " + what)
	var found: PackedStringArray = []
	for c in main.get_node("UI").get_children():
		if not (c is Label or c is RichTextLabel) or not c.is_visible_in_tree() \
				or not Rect2(8, 14, 328, 166).intersects(c.get_global_rect()):
			continue
		var rich: bool = c is RichTextLabel
		found.append("%s size %d color %s mouse %d '%s' hover '%s'%s" % [c.get_global_rect(),
				c.get_theme_font_size("normal_font_size" if rich else "font_size"),
				c.get_theme_color("default_color" if rich else "font_color"), c.mouse_filter, c.text, c.tooltip_text,
				" content %d x %d" % [c.get_content_width(), c.get_content_height()] if rich else ""])
	found.sort()
	_lines.append_array(found)


# Every goal, from nothing done to all done, through the same calls the board makes.
func _dump() -> void:
	var types: Array = RunData.WIN_CONDITIONS.keys()
	var main: Node = await _round_screen(1)
	for ante in [1, 9]:
		for type in types:
			RunData.apply_win_condition(type, 2)
			RunData.set_win_target(type, RunData.compute_target_for(type) * ante if type != RunData.WIN_DEFUSE_BOMBS else ante)
			main._refresh_ui(0)
			await _note("%s x%d, start" % [type, ante], main)
			main._on_win_progress(type, 1)
			await _note("%s x%d, one done" % [type, ante], main)
			for i in range(3):
				RunData.bump_rainbow_color(i)
			main._on_score_changed(1234)
			await _note("%s x%d, score" % [type, ante], main)
			main.board.cotton_candy_target_changed.emit()
			await _note("%s x%d, more cotton candy" % [type, ante], main)
			RunData.set_win_target(type, 1)
			for i in range(6):
				RunData.bump_rainbow_color(i)
			main._on_win_progress(type, 1)
			main._on_score_changed(2345)
			await _note("%s x%d, all done" % [type, ante], main)
			main.pending_win = false
	# From each goal to each other one: nothing of the last goal stays behind.
	for a in types:
		for b in types:
			RunData.apply_win_condition(a, 2)
			main._refresh_ui(0)
			RunData.apply_win_condition(b, 2)
			main._refresh_ui(0)
			await _note("%s then %s" % [a, b], main)
	main.free()
	# A Score round with each challenge, and the end of a round with each goal.
	for type in types:
		if type != RunData.WIN_SCORE and type != RunData.WIN_DEFUSE_BOMBS:
			main = await _round_screen(2, type)
			if type == RunData.WIN_COLLECT_COLOR:   # its color is random
				RunData.win_state[type]["color"] = 0
				main._refresh_ui(0)
			await _note("challenge %s, start" % type, main)
			main._on_win_progress(type, 1)
			await _note("challenge %s, one done" % type, main)
			main.free()
		main = await _round_screen(1)
		RunData.apply_win_condition(type, 2)
		main._refresh_ui(0)
		main._end_round(false)
		await _note("%s, round lost" % type, main)
		main.free()


# The goal panel for every goal, a third done: day on top, night below.
func _shoot(path: String) -> void:
	var types: Array = RunData.WIN_CONDITIONS.keys()
	var rows: int = ceili(types.size() / float(COLUMNS))
	var sheet := Image.create(PANEL.size.x * COLUMNS, PANEL.size.y * rows * 2, false, Image.FORMAT_RGBA8)
	_tree.root.size = Vector2i(1280, 800)
	var mood_before: String = AeroTheme.mood
	var at: int = 0
	for mood in AeroStyle.MOODS:
		AeroTheme.set_mood(mood)
		var main: Node = await _round_screen(1)
		for type in types:
			RunData.apply_win_condition(type, 2)
			RunData.set_win_target(type, 9)
			RunData.add_win_progress(type, 3)
			for i in range(3):
				RunData.bump_rainbow_color(i)
			main._refresh_ui(0)
			for i in range(3):
				await _tree.process_frame
			await RenderingServer.frame_post_draw
			var shot: Image = _tree.root.get_texture().get_image()
			shot.convert(Image.FORMAT_RGBA8)
			sheet.blit_rect(shot, PANEL, Vector2i(at % COLUMNS * PANEL.size.x, at / COLUMNS * PANEL.size.y))
			at += 1
		main.free()
	AeroTheme.set_mood(mood_before)
	sheet.save_png(path)
	print("saved ", path)

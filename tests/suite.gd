extends RefCounted

# Headless test harness. Run:
#   godot --headless --path . -s tests/run.gd
# Prints one line per check and "N passed, M failed"; exits non-zero on failure.
# Covers BoardMatcher, BoardScorer, RunData save/load, and catalog invariants.
# See docs/agents/testing.md.

# RunData fields that are intentionally NOT written by RunData.save_game().
# Each entry documents why. A field that is not saved and not listed here makes
# the round-trip test fail; a listed field that IS saved also fails (stale entry).
const UNSAVED_ALLOWLIST: Dictionary = {
	"animation_speed_multiplier": "runtime-only debug setting (documented in RunData.gd)",
	"moves_remaining": "per-round counter; mid-round value travels in round_state, not top level",
	"_saved_round_state": "load-side holder for the round_state blob; written via the save_game argument",
	"debug_win_condition": "dev-only sticky Force Win Condition override (#173); never persisted",
	"_spawn_tilt_id_by_type": "lazily built lookup cache derived from the Items catalog",
	"voucher_rolled_on_load": "set by load_game for the Shop to save its new voucher roll (#342)",
}

var _passed: int = 0
var _failed: int = 0
var _tiles: Array = []
var _viruses_shipped: bool = false   # Board.viruses_on as run() found it (#153)
var _held_saves: Dictionary = {}   # path -> the bytes backed up, null when there was no save


func run() -> int:
	_recover_save(RunData.SAVE_PATH)   # first: a crashed run's backup (#466)
	_viruses_shipped = Board.viruses_on
	Board.viruses_on = false   # no other check meets a stray Virus (#153)
	_run_tests([
		_test_script_errors,
		_test_matcher,
		_test_squares_always,
		_test_idle_hint,
		_test_scorer,
		_test_modest_goals_rounding,
		_test_round_rule,
		_test_steady_hand_retired,
		_test_win_table,
		_test_objective_tooltips,
		_test_rebalance,
		_test_foresight_permit,
		_test_challenges,
		_test_catalogs,
		_test_content_fixes,
		_test_boss_reroll,
		_test_boss_ante_tooltip,
		_test_upgrade_hover_frame,
		_test_save_roundtrip,
		_test_settings_page,
		_test_aero_theme,
		_test_coin,
		_test_glossary,
		_test_aero_backdrop,
		_test_sun_flare,
		_test_bay_dolphins,
		_test_aero_text_fit,
		_test_mood_setting,
		_test_sfx_setting,
		_test_sfx_streams,
		_test_aero_fx,
		_test_items_hint_underline,
		_test_boss_banner_popup,
		_test_debug_win_sticky,
		_test_single_match_highlight,
		_test_swap_search,
		_test_drag_swap,
		_test_joker_reorder,
		_test_mirror,
		_test_playtest_boot,
		_test_relay,
		_test_edge_corner_jokers,
		_test_deep_pockets,
		_test_row_column_jokers,
		_test_hot_upgrades,
		_test_long_bolt,
		_test_lightning_boosters,
		_test_hot_cells,
		_test_jelly_farmer,
		_test_feedback_payload,
		_test_call_link,
		_test_call_link_node,
		_test_call_state,
		_test_version,
		_test_call_ui_layout,
		_test_leftover_taper,
		_test_upgrades,
		_test_wider_selection,
		_test_lightning,
		_test_charged_tile,
		_test_lightning_board,
		_test_stone,
		_test_stone_slam,
		_test_stone_digging,
		_test_stone_build,
		_test_stone_build_board,
		_test_dense_ore,
		_test_tile_freeze,
		_test_minefield_timers,
		_test_blast_no_ready_match,
		_test_glass,
		_test_virus_tile,
		_test_virus_appears,
		_test_virus_spreads,
		_test_shard_seeker,
		_test_geode,
		_test_gold_seam,
		_test_gold_helpers,
		_test_seeds,
		_test_seed_reward_text,
		_test_seed_packets,
		_test_arm_another_item,
		_test_gardener,
		_test_charger,
		_test_orchard_keeper,
		_test_stonemason,
		_test_growth_upgrades,
		_test_jelly_starter,
		_test_super_starter,
		_test_color_starter,
		_test_seed_boosters,
		_test_harvest,
		_test_glass_build,
		_test_shatterstorm,
		_test_refraction,
		_test_seed_frame,
		_test_garden,
		_test_glassblower,
		_test_glassblower_mult,
		_test_quarry,
		_test_paint,
		_test_paint_after_swap_order,
		_test_printed_colors,
		_test_devotion,
		_test_early_jokers,
		_test_worn_path,
		_test_score_trace,
		_test_connoisseur_colors_saved,
		_test_super_converter,
		_test_spark_touch,
		_test_blackout_wildcard_survives,
		_test_tooltip_wrap,
		_test_shuffle_no_ready_match,
		_test_shuffle_weights_passed_down,
		_test_shuffle_same_rolls,
		_test_blackout_candy,
		_test_magnet_convert_animation,
		_test_magnet_description,
		_test_537_card_texts,
		_test_magnet_fires_once_per_swap,
		_test_shop_offer_tooltip,
		_test_second_copy_offers,
		_test_voucher_discounts,
		_test_max_useful_copies,
		_test_dynamic_music,
		_test_wav_music_loops,
		_test_negative_buffer_slot,
		_test_scenario_stats_survive_round_end,
		_test_joker_hud_bonus_slots_wired,
		_test_boss_banner_clears_joker_row,
		_test_candy_shapes_distinct,
		_test_candy_palette,
		_test_tile_still_and_moving,
		_test_call_screen,
		_test_call_screen_node,
		_test_call_screen_ui,
		_test_call_screen_page_gave_up,
		_test_desktop_call_screen,
		_test_desktop_call_screen_addon,
		_test_run_isolation,
		_test_save_backup,
	])
	for t in _tiles:
		if is_instance_valid(t):
			t.free()
	print("%d passed, %d failed" % [_passed, _failed])
	return 1 if _failed > 0 else 0


# --- One test's changes to the run never reach the next (#466) ------------------

# Every test runs on RunData as run() found it: what it changes is put back
# before the next one starts, also when a script error stopped it half way.
func _run_tests(tests: Array) -> void:
	for test: Callable in tests:
		var run_data: Dictionary = _snapshot_run_data()
		test.call()
		_restore_run_data(run_data)
		_restore_save(RunData.SAVE_PATH)   # a test stopped before doing it itself


# Every script variable of RunData, containers copied all the way down.
func _snapshot_run_data() -> Dictionary:
	var snap: Dictionary = {}
	for p in RunData.get_script().get_script_property_list():
		if (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
			snap[p.name] = _copy(RunData.get(p.name))
	return snap


func _restore_run_data(snap: Dictionary) -> void:
	for field in snap:
		RunData.set(field, _copy(snap[field]))


func _test_run_isolation() -> void:
	RunData.permanent_items = ["kept"]
	RunData.win_state = {"rainbow": {"target": 6, "counts": {0: 1}}}
	var before: Dictionary = _snapshot_run_data()
	var seen: Dictionary = {}
	var leaks: Callable = func() -> void:
		RunData.permanent_items.append("leaked")   # in place, one level and three down
		RunData.win_state["rainbow"]["counts"][0] = 99
		for field in before:
			if field != "permanent_items" and field != "win_state":
				RunData.set(field, _sentinel(field, before[field]))
	var looks: Callable = func() -> void:
		seen.merge(_snapshot_run_data())
	_run_tests([leaks, looks])
	var leaked: Array = before.keys().filter(func(f: String) -> bool: return not _same(seen.get(f), before[f]))
	_check(before.size() > 40 and seen.size() == before.size() and leaked.is_empty(),
		"isolation: what one test does to RunData is gone before the next", "leaked: %s" % str(leaked))
	# Against literals too: a shallow snapshot shares its containers with RunData,
	# so `before` above would change along with them.
	_check(RunData.permanent_items == ["kept"] and RunData.win_state["rainbow"]["counts"][0] == 1,
		"isolation: what a test changes inside a list or a dictionary is put back",
		"%s %s" % [str(RunData.permanent_items), str(RunData.win_state)])
	_restore_run_data(before)


# --- Tests that write the save keep the developer's own on disk (#466) ---------

# Before a test writes over `path`: copy it to "<path>.testbak", or leave an empty
# "<path>.testnone" when there is no save. False means don't write.
func _back_up_save(path: String) -> bool:
	_recover_save(path)   # first, so a leftover backup is never overwritten
	if _has_save_backup(path):
		return false
	# Held in memory too: a second run on this machine may take the disk backup away.
	_held_saves[path] = FileAccess.get_file_as_bytes(path) if FileAccess.file_exists(path) else null
	if not FileAccess.file_exists(path):
		var none := FileAccess.open(path + ".testnone", FileAccess.WRITE)
		if none == null:
			return false
		none.close()
		return true
	# Copy, then rename, so a crash half way never leaves a cut-off backup.
	return DirAccess.copy_absolute(path, path + ".testbak.tmp") == OK \
			and DirAccess.rename_absolute(path + ".testbak.tmp", path + ".testbak") == OK


func _has_save_backup(path: String) -> bool:
	return FileAccess.file_exists(path + ".testbak") or FileAccess.file_exists(path + ".testnone")


func _restore_save(path: String) -> void:
	if FileAccess.file_exists(path + ".testbak"):
		if DirAccess.copy_absolute(path + ".testbak", path) != OK:
			print("SAVE  could not put your save back; it is at %s" % ProjectSettings.globalize_path(path + ".testbak"))
			return
		DirAccess.remove_absolute(path + ".testbak")
	elif FileAccess.file_exists(path + ".testnone"):
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(path)
		DirAccess.remove_absolute(path + ".testnone")
	elif _held_saves.has(path):
		if _held_saves[path] == null:
			DirAccess.remove_absolute(path)
		else:
			var f := FileAccess.open(path, FileAccess.WRITE)
			f.store_buffer(_held_saves[path])
			f.close()
	_held_saves.erase(path)


# A crashed run left its backup behind. Whatever is in the slot now (it may be a
# game played since) is kept at "<path>.testaside" (then ".testaside2", ...: an
# earlier one is never written over) before the backup goes back.
func _recover_save(path: String) -> void:
	if not _has_save_backup(path):
		return
	if FileAccess.file_exists(path):
		var aside: String = path + ".testaside"
		var n: int = 1
		while FileAccess.file_exists(aside):
			n += 1
			aside = "%s.testaside%d" % [path, n]
		if DirAccess.copy_absolute(path, aside) != OK:
			return   # leave both as they are; no test writes while a backup is there
		print("SAVE  a test run stopped early; its backup goes back, the file that was there is at %s" % ProjectSettings.globalize_path(aside))
	_restore_save(path)


func _write_text(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


# The save's text, "<none>" when there is no file.
func _read_text(path: String) -> String:
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else "<none>"


func _test_save_backup() -> void:
	var path: String = "user://save_backup_probe.json"   # never the real save
	var extras: Array = ["", ".testbak", ".testnone", ".testaside", ".testaside2", ".testbak.tmp"]
	var wipe: Callable = func() -> void:
		for extra in extras:
			DirAccess.remove_absolute(path + extra)
	var left_over: Callable = func() -> bool:
		return extras.slice(1).any(func(extra: String) -> bool: return FileAccess.file_exists(path + extra))
	wipe.call()

	_write_text(path, "mine")
	_check(_back_up_save(path) and _read_text(path + ".testbak") == "mine", "save backup: the save is copied to disk first")
	_write_text(path, "test")
	_restore_save(path)
	_check(_read_text(path) == "mine" and not left_over.call(), "save backup: and put back afterwards", _read_text(path))

	# A run that crashed after writing its own save: the next one puts yours back first.
	_back_up_save(path)
	_write_text(path, "test")
	_recover_save(path)
	_check(_read_text(path) == "mine" and _read_text(path + ".testaside") == "test" and not FileAccess.file_exists(path + ".testbak"),
		"save backup: a leftover backup is restored, what was in the slot is set aside", _read_text(path))
	_back_up_save(path)
	_write_text(path, "test again")
	_recover_save(path)
	_check(_read_text(path + ".testaside") == "test" and _read_text(path + ".testaside2") == "test again",
		"save backup: an earlier set-aside file is not written over")
	wipe.call()

	# A second run on this machine took the disk backup away, then this one wrote.
	_write_text(path, "mine")
	_back_up_save(path)
	DirAccess.remove_absolute(path + ".testbak")
	_write_text(path, "test")
	_restore_save(path)
	_check(_read_text(path) == "mine", "save backup: the copy in memory comes back without the file", _read_text(path))
	wipe.call()

	# ... and backing up again never takes the crashed test's save over a good backup.
	_write_text(path, "mine")
	_back_up_save(path)
	_write_text(path, "test")
	_back_up_save(path)
	_check(_read_text(path + ".testbak") == "mine", "save backup: a good leftover backup is not overwritten", _read_text(path + ".testbak"))
	_restore_save(path)
	_check(_read_text(path) == "mine", "save backup: the leftover comes back", _read_text(path))
	wipe.call()

	# No save at all: the test leaves none behind, also after a crash.
	_check(_back_up_save(path), "save backup: no save is remembered too")
	_write_text(path, "test")
	_restore_save(path)
	_check(_read_text(path) == "<none>" and not left_over.call(), "save backup: no save before, none after", _read_text(path))
	_back_up_save(path)
	_write_text(path, "test")
	_recover_save(path)
	_check(_read_text(path) == "<none>" and not FileAccess.file_exists(path + ".testnone"), "save backup: no save before a crash, none after the next run", _read_text(path))
	wipe.call()

	# The runner puts a save back when a test stopped before doing it itself.
	var had: String = _read_text(RunData.SAVE_PATH)
	var stops_early: Callable = func() -> void:
		if _back_up_save(RunData.SAVE_PATH):
			_write_text(RunData.SAVE_PATH, "test")
	_run_tests([stops_early])
	_check(_read_text(RunData.SAVE_PATH) == had and not FileAccess.file_exists(RunData.SAVE_PATH + ".testbak") and not FileAccess.file_exists(RunData.SAVE_PATH + ".testnone"),
		"save backup: the runner restores it after a test that stopped half way")


# --- The runners' script error collector (#384) --------------------------------

func _test_script_errors() -> void:
	var errors = load("res://tools/script_errors.gd").new()
	var none: Array[ScriptBacktrace] = []
	errors._log_error("f", "a.gd", 3, "code", "Invalid call", false, Logger.ERROR_TYPE_SCRIPT, none)
	errors._log_error("f", "a.gd", 3, "code", "Invalid call", false, Logger.ERROR_TYPE_SCRIPT, none)
	errors._log_error("f", "b.gd", 4, "code", "on purpose", false, Logger.ERROR_TYPE_ERROR, none)
	errors._log_error("f", "b.gd", 5, "code", "on purpose", false, Logger.ERROR_TYPE_WARNING, none)
	errors._log_error("f", "c.cpp", 6, "Failed to load script \"x.gd\"", "", false, Logger.ERROR_TYPE_ERROR, none)
	var found: Array = errors.take()
	_check(found.size() == 2 and found[0] == "script error: Invalid call (a.gd:3)" and found[1].contains("Failed to load script"),
		"script errors: script errors and scripts that don't load count, once each; pushed ones don't", str(found))
	_check(errors.take().is_empty(), "script errors: taking them starts a fresh list")


# Super Converter (#152): whose power it hands out, where it is offered, what it refuses.
func _test_super_converter() -> void:
	var item: Dictionary = Items.by_id("super_converter")
	for row in [[[], ""], [["penny", "quarry"], ""], [["row_clearer", "area_bomb", "penny"], "area_bomb"],
			[["row_clearer", "area_bomb", "mirror", "penny"], "area_bomb"], [["area_bomb", "mirror", "row_clearer"], "row_clearer"]]:
		RunData.joker_slots.assign(row[0])
		_check(RunData.super_maker() == row[1], "super converter: %s gives '%s'" % row, RunData.super_maker())
		_check(RunData.can_use_item(item) == (row[1] != ""), "super converter: usable with %s only if one makes supers" % [row[0]])
	for j in Jokers.catalog():
		if Jokers.is_shape_category(j.category):
			_check(BoardMatcher.joker_category_to_shape(j.category) != "", "super converter: %s has a shape" % j.id)

	# Random gifts leave it out unless it can be used.
	var rng := RandomNumberGenerator.new()
	for owned in [[], ["row_clearer"]]:
		RunData.joker_slots.assign(owned)
		var seen: Dictionary = {}
		for i in range(1500):
			rng.seed = i
			seen[SeedData._pick_item(rng, "", "rare").id] = true
		_check(seen.has("super_converter") == not owned.is_empty(), "super converter: a seed gives it only with a super joker (%s)" % [owned])

	# Everything but a plain candy is refused, and the item stays armed and unspent.
	RunData.joker_slots.assign(["row_clearer"])
	RunData.blackout_color = 5
	RunData.consumables.assign(["super_converter"])
	var b: Board = Board.new()
	b.grid = _grid([])
	_check(b.arm_super_converter() and b.is_super_converter_armed(), "super converter: arms")
	for change in [["mark_super", BoardMatcher.SHAPE_4, []], ["set_wildcard", true], ["set_bomb", true, 3],
			["set_cotton_candy", true], ["set_stone", true, 1], ["set_glass", true], ["set_type", 5]]:
		var t: Tile = Tile.new()
		t.set_type(1)
		b.grid[2][2].free()
		b.grid[2][2] = t
		t.callv(change[0], change.slice(1))
		b._handle_super_converter_click(Vector2i(2, 2))
		_check(b.is_super_converter_armed() and RunData.count_consumable("super_converter") == 1 and not t.effects.has("row_clearer"), "super converter: refuses a candy after %s" % change[0])
	_check(not b.arm_super_converter() and not b.is_super_converter_armed() and RunData.count_consumable("super_converter") == 1, "super converter: a second press puts it away unspent")
	RunData.joker_slots.assign(["penny"])
	_check(not b.arm_super_converter() and not b.is_super_converter_armed(), "super converter: can't be armed without a super joker")
	_free_board_tiles(b)
	b.free()
	RunData.blackout_color = -1
	RunData.joker_slots = []
	RunData.consumables = []


# Connoisseur counts the colors matched this round, also after a save and a reload (#467).
func _test_connoisseur_colors_saved() -> void:
	RunData.joker_slots = ["connoisseur"]
	var b: Board = _stone_board()
	b.deserialize({})   # sets up the jelly grid serialize() reads
	for type in [1, 1, 3, -1]:   # -1: only wildcards, no color
		b._track_match_colors({"type": type})
	var loaded: Board = _stone_board()
	loaded.deserialize(JSON.parse_string(JSON.stringify(b.serialize())))
	loaded._track_match_colors({"type": 3})   # seen before the save: not a new color
	for board in [b, loaded]:
		board.grid[0][0] = _grid([])[0][0]
		board._score_wave([Vector2i(0, 0)], _lightning_wave())
		var steps: Array = board.last_trace.rows().map(func(r: Array) -> Array: return [r[0].get_slice("\n", 0), r[1]])
		_check(steps.has(["Cascade", "×1.1"]) or steps.has(["Connoisseur", "×1.1"]), "connoisseur: two colors give +0.10, %s" % ("after a reload" if board == loaded else "before a save"), str(steps))
		board.free()


# The Last wave view (#167): its lines are the score's own steps and end at the score.
func _test_score_trace() -> void:
	RunData.round_stats = {}
	RunData.permanent_items = ["spice_up", "global_boost", "sweet_spot"]
	RunData.quarry_stones = 0
	RunData.blackout_color = -1
	RunData.sugar_rush_charges = 0
	RunData.joker_slots = ["worn_path", "edge_case", "lone_wolf", "patience_is_key", "connoisseur"]
	var b: Board = Board.new()
	b.grid = _grid([])
	var cells: Array = [Vector2i(0, 0), Vector2i(3, 3)]
	b.cell_levels = {Vector2i(0, 0): 4}
	(b.grid[3][3] as Tile).set_glass(true)
	(b.grid[5][5] as Tile).mark_super(BoardMatcher.SHAPE_4, [])
	b._color_match_count = {1: 1, 2: 1}
	var wave: Dictionary = _lightning_wave()
	b._add_chips(wave, 30, "edge_case")
	b._add_chips(wave, 10, "edge_case")
	b._add_chips(wave, 0, "gilded")
	wave.bonus_chips += 5   # points nobody named still show
	b._add_mult_bonus(wave, 0.5, "lone_wolf")
	wave["grizzled_mult"] = 1.1
	var gained: int = b._score_wave(cells, wave)
	var t: ScoreTrace = b.last_trace
	var got: Array = t.rows().map(func(r: Array) -> Array: return [r[0].get_slice("\n", 0), r[1]])
	var want: Array = [["2 candies", "×10"], ["Worn Path", "+4"], ["Candy boosts", "+1.2"], ["Sweet Spot", "+2.63"],
			["Glass", "+13.13"], ["Edge Case", "+40"], ["Other", "+5"], ["Spice Up", "×1.25"], ["Lone Wolf", "×1.5"],
			["Cascade", "×%s" % ScoreTrace._num(1.1 + Board.PATIENCE_MULT_PER_SUPER)], ["Grizzled", "×1.1"]]
	_check(got == want, "score trace: one line per step, named and in order", str(got))
	_check(int(t.rows().back()[2] + 0.0001) == gained and t.gained == gained, "score trace: the lines end at the score", "%s %d" % [t.rows().back()[2], gained])
	_check(t.bbcode().contains("Patience is Key +") and t.bbcode().contains("Connoisseur +0.1"), "score trace: a shared multiplier says who gave what", t.bbcode())
	# Halfway values round away from zero to hundredths, the same on every platform (#520).
	var halves: Array = [[2.625, "2.63"], [13.125, "13.13"], [0.125, "0.13"], [-2.625, "-2.63"], [12.0, "12"], [12.5, "12.5"], [1.25, "1.25"]]
	for h in halves:
		_check(ScoreTrace._num(h[0]) == h[1], "score trace: %s reads %s" % [h[0], h[1]], ScoreTrace._num(h[0]))

	b._score_wave([], _lightning_wave())
	_check(b.last_trace == t, "score trace: a wave without candies keeps the last one")
	var tally: Dictionary = b._consumables._tally([Vector2i(3, 3)])
	_check(b.last_trace.title == "Last item" and b.last_trace.gained == int(tally.gained) and _approx(b.last_trace.rows().back()[2], int(tally.gained)), "score trace: an item that scores shows too")

	# Items round each candy down by itself, so with many candies the lines must say so.
	RunData.joker_slots = []
	var many: Array = []
	for i in range(16):
		many.append(Vector2i(i % 4 + 2, i / 4 + 2))
	for item in ["global_boost", "sweet_spot"]:
		RunData.permanent_items = [item]
		var scored: int = int(b._consumables._tally(many, true).gained)
		var lines: Array = b.last_trace.rows()
		_check(_approx(lines.back()[2], scored) and lines.back()[0] == "Rounded down", "score trace: an item's lines end at its score (%s)" % item, "%d, %s" % [scored, lines])
	RunData.permanent_items = []
	b._consumables._tally(many, true)
	_check(b.last_trace.rows().size() == 2, "score trace: no rounding line when nothing was rounded", str(b.last_trace.rows()))
	var one: Dictionary = _lightning_wave()
	b._add_mult_bonus(one, 3.5, "score_nuke")
	b._score_wave([Vector2i(0, 0)], one)
	_check(b.last_trace.rows().back() == ["Score Nuke (at the limit)", "×4", 40.0], "score trace: one joker at the limit keeps its name and the note", str(b.last_trace.rows()))
	var full: Dictionary = _lightning_wave()
	b._add_mult_bonus(full, 2.0, "score_nuke")
	b._add_mult_bonus(full, 1.5, "dual_match")
	b._score_wave([Vector2i(0, 0)], full)
	_check(b.last_trace.rows().back()[0].begins_with("Jokers (at the limit)") and b.last_trace.rows().back()[1] == "×4", "score trace: the joker limit is named", str(b.last_trace.rows()))
	b._round_mult_lock = 1.75
	b._score_wave([Vector2i(0, 0)], _lightning_wave())
	_check(b.last_trace.rows().back() == ["Multiplier Lock", "×1.75", 17.5], "score trace: a locked multiplier is named", str(b.last_trace.rows()))
	_free_board_tiles(b)
	b.free()


# Worn Path (#355): cells gain points as candies score on them, for the round.
func _test_worn_path() -> void:
	RunData.round_stats = {}
	RunData.permanent_items = []
	RunData.quarry_stones = 0
	RunData.blackout_color = -1
	RunData.joker_slots = []
	var b: Board = Board.new()
	b.grid = _empty_board_grid()
	b.deserialize({})   # sets up the jelly grid serialize() reads
	b.grid = _grid([])
	var row: Array = [Vector2i(0, 0), Vector2i(1, 0)]
	var score := func(cells: Array) -> int: return b._score_wave(cells, _lightning_wave())
	_check(score.call(row) == 20 and b.cell_levels.is_empty(), "worn path: nothing grows without the joker")

	RunData.joker_slots = ["worn_path"]
	var got: Array = []
	for i in range(8):
		got.append(score.call([Vector2i(0, 0)]))
	_check(got == [10, 11, 12, 13, 14, 15, 15, 15], "worn path: +1 per scored candy after the first, up to +5", str(got))
	_check(score.call(row) == 25, "worn path: only the cells that scored grow")
	_check(b.cell_levels == {Vector2i(0, 0): 5, Vector2i(1, 0): 1}, "worn path: levels", str(b.cell_levels))
	var cur: Dictionary = RunData.round_stats["cur"]
	_check(int(cur.worn_growth) == 6 and int(cur.worn_points) == 30, "worn path: round stats", "%s %s" % [cur.worn_growth, cur.worn_points])

	# A Mirror doubles a cell's bonus, not its growth. The bonus sits in the base, so glass doubles it.
	RunData.joker_slots = ["mirror", "worn_path"]
	_check(score.call([Vector2i(0, 0)]) == 20 and score.call([Vector2i(1, 0)]) == 12 and b.cell_levels[Vector2i(1, 0)] == 2, "worn path: a second copy adds the bonus again, one level per pop")
	RunData.joker_slots = ["worn_path"]
	(b.grid[0][0] as Tile).set_glass(true)
	_check(score.call([Vector2i(0, 0)]) == 30, "worn path: glass doubles the cell's bonus too")

	# Items that score by themselves (Cherry Pick, Detonator, Sugar Crusher) count as well.
	_check(int(b._consumables._tally([Vector2i(1, 0)]).gained) == 12 and b.cell_levels[Vector2i(1, 0)] == 3, "worn path: a candy scored by an item reads and raises its cell")

	# Saved with the round, through JSON; a save without it, or with bad rows, is safe.
	var data: Dictionary = JSON.parse_string(JSON.stringify({"worn": b.serialize().worn}))
	b.deserialize(data)
	_check(b.cell_levels == {Vector2i(0, 0): 5, Vector2i(1, 0): 3}, "worn path: levels survive a save", str(b.cell_levels))
	b.deserialize({"worn": [[9, 0, 2], [1, 1], [2, 2, 99]]})
	_check(b.cell_levels == {Vector2i(2, 2): 5}, "worn path: bad rows are dropped and a level is capped", str(b.cell_levels))
	b.deserialize({})
	_check(b.cell_levels.is_empty(), "worn path: an older save has no raised cells")
	_free_board_tiles(b)
	b.free()
	RunData.joker_slots = []


# Early jokers (#157): super candies on the board at round start.
func _test_early_jokers() -> void:
	var fires: Dictionary = {"early_four": "row_clearer", "early_square": "", "early_cross": "", "early_five": ""}
	for id in fires:
		var j: Dictionary = Jokers.by_id(id)
		_check(j.get("category", "") == "passive" and int(j.cost) >= 60 and int(j.cost) <= 90 and Board.STARTING_SUPERS.has(id), "early: %s costs 60 to 90 and has a shape" % id)
		_check(RunData.can_polish(id) and RunData.can_stack(id), "early: %s can be polished and stacked" % id)
	_check(Board.STARTING_SUPERS.size() == 4, "early: one joker per match shape")
	RunData.blackout_color = 2
	RunData.round_stats = {}
	RunData.joker_slots = ["row_clearer", "mirror", "early_four", "penny", "early_five", "early_cross", "early_square"]
	var bad: Array = []
	for i in range(40):
		seed(700 + i)
		var b: Board = _early_board()
		var colors := func() -> Array: return b.grid.map(func(col: Array) -> Array: return col.map(func(t: Tile) -> int: return t.type))
		var before: Array = colors.call()
		b.place_starting_supers(RunData.active_jokers())
		if colors.call() != before:
			bad.append("board %d: other candies changed" % i)
		var shapes: Array = []
		for x in range(Board.GRID_WIDTH):
			for y in range(Board.GRID_HEIGHT):
				var t: Tile = b.grid[x][y]
				if not t.is_super:
					continue
				shapes.append(t.shape_type)
				if x == 0 or t.type == 2 or not t.is_wildcard:
					bad.append("board %d: a super on a taken cell %s" % [i, Vector2i(x, y)])
				if t.effects != (["row_clearer"] if t.shape_type == BoardMatcher.SHAPE_4 else []):
					bad.append("board %d: %s fires %s" % [i, t.shape_type, t.effects])
		shapes.sort()
		if shapes != ["4", "4", "5+", "intersection", "square"]:
			bad.append("board %d: %s" % [i, shapes])
		if not BoardMatcher.find_all_matches(b.grid).is_empty():
			bad.append("board %d: a finished match" % i)
		_free_board_tiles(b)
		b.free()
	_check(bad.is_empty(), "early: one super per copy, on plain candies, never in a finished match", str(bad.slice(0, 4)))
	_check(int(RunData.round_stats["cur"].get("starting_supers", 0)) == 200, "early: the stat counts them")
	RunData.blackout_color = -1

	# Pairs everywhere, so any super finishes a match: it is still placed, and the match broken up.
	var p: Board = _early_board()
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			(p.grid[x][y] as Tile).is_cotton_candy = false
			(p.grid[x][y] as Tile).set_type(((x / 2) + y) % 2)
	_check(BoardMatcher.find_all_matches(p.grid).is_empty(), "early: the crowded board starts without a match")
	p.place_starting_supers(["early_four"])
	_check(_count_supers(p) == 1 and BoardMatcher.find_all_matches(p.grid).is_empty(), "early: a crowded board gets its super and no finished match")
	p.place_starting_supers(["penny", "row_clearer"])
	_check(_count_supers(p) == 1, "early: other jokers place nothing")
	_free_board_tiles(p)
	p.free()
	RunData.joker_slots = []


# A match-free random board with cotton candy in column 0.
func _early_board() -> Board:
	var b: Board = Board.new()
	b.grid = _empty_board_grid()
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			var t: Tile = Tile.new()
			t.set_type(randi() % 6)
			t.is_cotton_candy = x == 0
			b.grid[x][y] = t
	b._break_ready_matches()
	return b


func _count_supers(b: Board) -> int:
	var n: int = 0
	for col in b.grid:
		n += col.filter(func(t: Tile) -> bool: return t.is_super).size()
	return n


# --- Spark Touch (#149) -------------------------------------------------------

func _test_spark_touch() -> void:

	var j: Dictionary = Jokers.by_id("spark_touch")
	_check(not j.is_empty() and j.name == "Spark Touch" and j.category == "passive" and j.rarity == "legendary" and int(j.cost) == 200,
		"spark touch: catalog entry (passive, legendary, 200g)")
	_check(int(j.get("weight", 0)) == 3 and Jokers.WEIGHT_RARE == 10, "spark touch: legendary shop weight is 3, rare stays 10")
	_check(Jokers.rarity_label("legendary") == "Legendary", "spark touch: rarity label")
	var ascii_ok: bool = true
	for ch in String(j.get("description", "?")):
		if ch.unicode_at(0) > 0x7F:
			ascii_ok = false
	_check(ascii_ok, "spark touch: description is ASCII")
	_check(AeroStyle.TOKENS.has("rarity_legendary") and AeroStyle.rarity_ink("legendary") == "accent_red", "spark touch: legendary has its own rim and name colour")
	_check(AeroStyle.color("rarity_legendary", AeroStyle.DAY) != AeroStyle.color("rarity_rare", AeroStyle.DAY), "spark touch: legendary rim differs from rare")
	_check(not RunData.can_polish("spark_touch") and Jokers.copy_note("spark_touch") != "", "spark touch: Polish can't double it")
	RunData.joker_slots = ["mirror", "spark_touch"]
	_check(RunData.count_joker_copies("spark_touch") == 1 and RunData.mirror_target(0) == "", "spark touch: Mirror can't copy it")

	# Deadlock: a board whose only move is a Spark Touch one is not dead. The
	# (x + 2y) % 6 board has no matching swap, a lone corner super included.
	var b: Board = Board.new()
	b.grid = _grid([])
	for x in range(8):
		for y in range(8):
			(b.grid[x][y] as Tile).type = (x + 2 * y) % 6
	(b.grid[0][0] as Tile).mark_super(BoardMatcher.SHAPE_4, [])
	_check(not BoardMatcher.has_valid_move(b.grid), "spark touch: the test board has no matching swap")
	var shuffles: Array = []
	b.board_shuffled.connect(func() -> void: shuffles.append(1))
	RunData.joker_slots = ["spark_touch"]
	b._resolve_deadlock()
	_check(shuffles.is_empty(), "spark touch: a board with a touch move is not shuffled")
	(b.grid[1][0] as Tile).set_stone(true, 1)
	(b.grid[0][1] as Tile).set_stone(true, 1)
	b._resolve_deadlock()
	_check(shuffles.size() == 1, "spark touch: a super walled in by stones is no move")
	for x in range(8):
		for y in range(8):
			(b.grid[x][y] as Tile).set_stone(false)
			(b.grid[x][y] as Tile).type = (x + 2 * y) % 6
	RunData.joker_slots = []
	b._resolve_deadlock()
	_check(shuffles.size() == 2, "spark touch: without the joker the same board is shuffled")

	# A sale while the board is busy (the Re-shuffle pulse, a swap going back) is
	# checked once the action ends.
	for x in range(8):
		for y in range(8):
			(b.grid[x][y] as Tile).type = (x + 2 * y) % 6
	b.busy = true
	b.recheck_deadlock()
	_check(shuffles.size() == 2, "spark touch: a sale mid-action doesn't shuffle under it")
	b.busy = false
	_check(shuffles.size() == 3, "spark touch: the sale is checked when the action ends")
	b.busy = true
	b.busy = false
	_check(shuffles.size() == 3, "spark touch: one sale is checked once")

	# A wave with no match groups: Relay may not carry a super joker's firing on
	# to an on-match joker.
	RunData.joker_slots = ["row_clearer", "relay", "streak"]
	b._streak_bonus = 4
	var wave: Dictionary = {"cascade_depth": 0, "bonus_chips": 0, "extra_destroys": {}, "super_fired": {"row_clearer": Vector2i(0, 0)}}
	b._dispatch_relays([], wave)
	_check(int(wave.bonus_chips) == 0, "spark touch: Relay fires no on-match joker without a match")
	b._dispatch_relays([{"cells": [Vector2i(0, 0)], "anchor": Vector2i(0, 0)}], wave)
	_check(int(wave.bonus_chips) == 4, "spark touch: Relay still fires it on a match")
	b.free()


# A wildcard (or super) that carries the Blackout color is not Blackout candy:
# the defuse-zone sweep must leave it alone (#460). A plain Blackout candy in
# the same zone still pops, so the sweep itself is confirmed to run.
func _test_blackout_wildcard_survives() -> void:
	var saved_color: int = RunData.blackout_color
	RunData.blackout_color = 2
	var b: Board = Board.new()
	b.grid = _grid([])
	for x in range(8):
		for y in range(8):
			(b.grid[x][y] as Tile).type = (x + 2 * y) % 6
	var bottom: int = Board.GRID_HEIGHT - 1
	var wild: Tile = b.grid[0][bottom] as Tile
	wild.type = 2
	wild.set_wildcard(true)
	var sup: Tile = b.grid[1][bottom] as Tile
	sup.type = 2
	sup.mark_super(BoardMatcher.SHAPE_4, [])
	var plain: Tile = b.grid[2][bottom] as Tile
	plain.type = 2
	plain.set_wildcard(false)
	b._pop_blackout_bottom_row(true)
	_check(b.grid[0][bottom] != null and (b.grid[0][bottom] as Tile).is_wildcard, "blackout wildcard: a wildcard on Blackout color survives the zone sweep")
	_check(b.grid[1][bottom] != null and (b.grid[1][bottom] as Tile).is_super, "blackout wildcard: a super on Blackout color survives the zone sweep")
	_check(b.grid[2][bottom] == null or (b.grid[2][bottom] as Tile).type != 2, "blackout wildcard: a plain Blackout candy in the zone is still swept")
	b.free()
	RunData.blackout_color = saved_color


# --- Boss ante hover tooltip (#326) -----------------------------------------

func _test_boss_ante_tooltip() -> void:
	var boss: Dictionary = Bosses.by_id(Bosses.BOSS_WAVE)
	var tip: String = Bosses.ante_tooltip(Bosses.BOSS_WAVE, 3)
	_check(tip.begins_with("Ante 3 boss: " + str(boss.get("name", ""))), "boss tooltip: names ante and boss")
	_check(tip.contains(str(boss.get("description", ""))), "boss tooltip: includes the description")
	_check(not tip.contains("defeated"), "boss tooltip: live boss is not marked defeated")
	_check(Bosses.ante_tooltip(Bosses.BOSS_WAVE, 3, true).contains("(defeated)"), "boss tooltip: post-boss shop marks it defeated")
	_check(Bosses.ante_tooltip("", 1) == "", "boss tooltip: no boss, no tooltip")
	_check(Bosses.ante_tooltip("nope", 1) == "", "boss tooltip: unknown boss, no tooltip")


# --- Boss banner never runs under a grown joker row (#327) ---------------------

func _test_boss_banner_clears_joker_row() -> void:
	var shop_script = load("res://scripts/Shop.gd")
	for limit in [5, 6, 7, 8]:
		var row_left: float = shop_script.JOKER_ROW_LEFT + (JokerHud.SHOP_CONTAINER_WIDTH - JokerHud.row_width(limit)) / 2.0
		_check(shop_script.boss_banner_right(limit) <= row_left - shop_script.BOSS_BANNER_GAP + 0.01 or shop_script.boss_banner_right(limit) <= shop_script.BOSS_BANNER_LEFT + 100.0,
			"327: boss banner ends left of the joker row with %d slots" % limit)
	_check(shop_script.boss_banner_right(5) == 470.0, "327: five slots keep the full banner width")
	_check(shop_script.boss_banner_right(6) < shop_script.boss_banner_right(5), "327: a Negative slot narrows the banner")


# --- Shop upgrade panel hover outline matches a hovered joker (#315) --------

func _test_upgrade_hover_frame() -> void:
	var shop: Control = load("res://scripts/Shop.gd").new()
	var frame: Panel = shop._make_upgrade_hover_frame()
	var style := frame.get_theme_stylebox("panel") as StyleBoxFlat
	_check(style != null and style.border_color == AeroTheme.color("ink") and not style.draw_center,
		"upgrade hover: outline uses the joker slot's hover colour, no fill")
	_check(not frame.visible and frame.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"upgrade hover: frame starts hidden and never takes the mouse")
	var panel := Panel.new()
	panel.position = Vector2(100, 100)
	panel.size = Vector2(200, 100)
	panel.add_child(frame)
	shop.add_child(panel)
	shop._upgrade_cards = [{"root": panel}]
	shop._update_upgrade_hover(Vector2(150, 150))
	_check(frame.visible, "upgrade hover: outline shows while the mouse is over the panel")
	shop._update_upgrade_hover(Vector2(500, 150))
	_check(not frame.visible, "upgrade hover: outline hides when the mouse leaves")
	panel.hide()
	shop._update_upgrade_hover(Vector2(150, 150))
	_check(not frame.visible, "upgrade hover: a hidden panel never shows the outline")
	shop.free()


# --- Boss preview / Crystal Ball reroll (#93) -------------------------------

func _test_boss_reroll() -> void:

	# Catalog entry survives with its id and the new text.
	var cb: Dictionary = Vouchers.by_id(Vouchers.VOUCHER_CRYSTAL_BALL)
	_check(not cb.is_empty() and cb.id == "crystal_ball", "crystal ball: catalog entry kept")
	_check(cb.get("description", "").to_lower().contains("reroll"), "crystal ball: description mentions reroll")

	# Pool respects the endless-only gate.
	var early: Array = RunData.boss_pool_for_ante(1)
	var late: Array = RunData.boss_pool_for_ante(9)
	_check(not early.has(Bosses.BOSS_MULTI_DEBUFF) and not early.has(Bosses.BOSS_SPREADING_CC_ENDLESS), "boss pool: ante 1 excludes endless-only")
	_check(late.has(Bosses.BOSS_MULTI_DEBUFF), "boss pool: ante 9 includes endless-only")

	# pick_different_boss never returns current; deterministic with seeded rng.
	var rng := RandomNumberGenerator.new()
	var never_same: bool = true
	var never_gated: bool = true
	for cur in early:
		for n in range(20):
			var pick: String = RunData.pick_different_boss(cur, 1, rng)
			if pick == cur or pick == "":
				never_same = false
			if Bosses.is_endless_only(pick):
				never_gated = false
	_check(never_same, "pick_different_boss: never current, never empty")
	_check(never_gated, "pick_different_boss: respects endless-only gate at ante 1")
	var r1 := RandomNumberGenerator.new()
	r1.seed = 42
	var r2 := RandomNumberGenerator.new()
	r2.seed = 42
	_check(RunData.pick_different_boss(early[0], 1, r1) == RunData.pick_different_boss(early[0], 1, r2), "pick_different_boss: deterministic with seed")
	_check(early.has(RunData.pick_different_boss(Bosses.BOSS_MULTI_DEBUFF, 1, rng)), "pick_different_boss: foreign current ok")

	# Gating + one-shot.
	RunData.purchased_vouchers = []
	RunData.boss_rerolled_this_run = false
	RunData.round_number = 1
	RunData.ante_boss_id = early[0]
	_check(not RunData.can_reroll_boss(), "reroll gate: needs Crystal Ball")
	RunData.purchased_vouchers = [Vouchers.VOUCHER_CRYSTAL_BALL]
	_check(RunData.can_reroll_boss(), "reroll gate: owned, unused, before boss round")
	RunData.round_number = 3
	_check(not RunData.can_reroll_boss(), "reroll gate: closed in the post-boss shop")
	RunData.round_number = 2
	_check(RunData.can_reroll_boss(), "reroll gate: open after round 2")
	var before: String = RunData.ante_boss_id
	_check(RunData.reroll_ante_boss(rng), "reroll: succeeds")
	_check(RunData.ante_boss_id != before and RunData.ante_boss_id != "" and RunData.boss_rerolled_this_run, "reroll: new boss, flag set")
	_check(not RunData.can_reroll_boss() and not RunData.reroll_ante_boss(rng), "reroll: only once per run")
	RunData.boss_rerolled_this_run = false
	RunData.ante_boss_id = ""
	_check(not RunData.can_reroll_boss(), "reroll gate: no boss, no reroll")


func _check(ok: bool, name: String, detail: String = "") -> void:
	if ok:
		_passed += 1
		print("PASS  " + name)
	else:
		_failed += 1
		print("FAIL  " + name + ("  -- " + detail if detail != "" else ""))


# --- Matcher ----------------------------------------------------------------

# Build an 8x8 grid[x][y]. Filler cells use colors 3/4/5 in a pattern that never
# forms a run. Rows overlay the filler: chars '0'-'2' = color, 'W' = wildcard,
# '.' = leave filler. Real Tile nodes are used (the matcher casts to Tile) but
# are never added to the scene tree.
func _grid(rows: Array) -> Array:
	var grid: Array = []
	for x in range(8):
		var col: Array = []
		for y in range(8):
			var t: Tile = Tile.new()
			_tiles.append(t)
			t.type = 3 + ((x + 2 * y) % 3)
			col.append(t)
		grid.append(col)
	for y in range(rows.size()):
		var row: String = rows[y]
		for x in range(row.length()):
			var ch: String = row[x]
			var t: Tile = grid[x][y]
			if ch == "W":
				t.is_wildcard = true
			elif ch != ".":
				t.type = int(ch)
	return grid


func _sorted(cells: Array) -> Array:
	var c: Array = cells.duplicate()
	c.sort_custom(func(a, b): return a.x < b.x or (a.x == b.x and a.y < b.y))
	return c


func _test_matcher() -> void:
	RunData.blackout_color = -1
	var g: Array = _grid(["000"])
	_check(BoardMatcher.find_all_matches(g).size() == 3, "matcher: 3-in-a-row")
	var groups: Array = BoardMatcher.classify_match_shapes(g)
	_check(groups.size() == 1 and groups[0].shape == BoardMatcher.SHAPE_3, "matcher: 3-run classified as 3")

	g = _grid(["0000"])
	groups = BoardMatcher.classify_match_shapes(g)
	_check(groups.size() == 1 and groups[0].shape == BoardMatcher.SHAPE_4 and groups[0].cells.size() == 4, "matcher: 4-in-a-row")

	g = _grid(["00000"])
	groups = BoardMatcher.classify_match_shapes(g)
	_check(groups.size() == 1 and groups[0].shape == BoardMatcher.SHAPE_5 and groups[0].cells.size() == 5, "matcher: 5-in-a-row")

	g = _grid(["0", "0", "0"])
	_check(BoardMatcher.find_all_matches(g).size() == 3, "matcher: vertical 3")

	# L shape: horizontal run on row 0 plus vertical run down from (0,0).
	g = _grid(["000", "0", "0"])
	groups = BoardMatcher.classify_match_shapes(g)
	_check(groups.size() == 1 and groups[0].shape == BoardMatcher.SHAPE_INTERSECTION and groups[0].cells.size() == 5, "matcher: L intersection")

	# T shape: horizontal run on row 1 crossing a vertical run at x=1.
	g = _grid([".0.", "000", ".0."])
	groups = BoardMatcher.classify_match_shapes(g)
	var tshape_ok: bool = false
	for gr in groups:
		if gr.shape == BoardMatcher.SHAPE_INTERSECTION and gr.type == 0:
			tshape_ok = true
	_check(tshape_ok, "matcher: T intersection")

	g = _grid(["00"])
	_check(BoardMatcher.find_all_matches(g).is_empty(), "matcher: 2-run does not match")

	# Wildcard pivot case `X S + +`: color 1, wild, 0, 0 -> the wild joins the right-hand run.
	g = _grid(["1W00"])
	var cells: Array = _sorted(BoardMatcher.find_all_matches(g))
	_check(cells == [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], "matcher: wildcard pivot X S + + joins right run", str(cells))
	g = _grid(["0W0"])
	_check(BoardMatcher.find_all_matches(g).size() == 3, "matcher: wildcard bridges two same-color tiles")
	g = _grid(["WWWWWWWW"])
	_check(BoardMatcher.find_all_matches(g).is_empty(), "matcher: all-wildcard run does not match")

	# Blackout exclusion: the blackout color cannot match, other colors still do.
	RunData.blackout_color = 0
	g = _grid(["000"])
	_check(BoardMatcher.find_all_matches(g).is_empty(), "matcher: blackout color excluded")
	g = _grid(["0W0"])
	_check(BoardMatcher.find_all_matches(g).is_empty(), "matcher: blackout tiles cannot anchor a wildcard run")
	g = _grid(["111"])
	_check(BoardMatcher.find_all_matches(g).size() == 3, "matcher: non-blackout color still matches")
	RunData.blackout_color = -1

	g = _grid(["000"])
	g[1][0].is_cotton_candy = true
	_check(BoardMatcher.find_all_matches(g).is_empty(), "matcher: cotton candy blocks match")
	g = _grid(["000"])
	g[1][0].is_bomb = true
	_check(BoardMatcher.find_all_matches(g).is_empty(), "matcher: bomb blocks match")

	# Swapping (1,0) with (1,1) turns row 0 into 000.
	g = _grid(["0.0", ".0."])
	_check(BoardMatcher.has_valid_move(g), "matcher: has_valid_move finds a swap")


# --- 2x2 squares are always a match (#161) ----------------------------------

# Four same-type candies in a 2x2 block, read off the tiles themselves.
func _square_count(grid: Array) -> int:
	var found: int = 0
	for x in range(Board.GRID_WIDTH - 1):
		for y in range(Board.GRID_HEIGHT - 1):
			var t: int = (grid[x][y] as Tile).type
			if (grid[x + 1][y] as Tile).type == t and (grid[x][y + 1] as Tile).type == t and (grid[x + 1][y + 1] as Tile).type == t:
				found += 1
	return found


func _test_squares_always() -> void:
	RunData.joker_slots = []
	RunData.blackout_color = -1
	RunData.win_condition_type = RunData.WIN_SCORE

	var g: Array = _grid(["00", "00"])
	_check(_sorted(BoardMatcher.find_all_matches(g)) == [Vector2i(0, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(1, 1)],
		"squares: a 2x2 is a match with no joker")
	var groups: Array = BoardMatcher.classify_match_shapes(g)
	_check(groups.size() == 1 and groups[0].shape == BoardMatcher.SHAPE_SQUARE and groups[0].cells.size() == 4, "squares: a 2x2 is classified as a square")

	# Two moves on this board: (2,1) <-> (1,1) makes a 2x2 and no line, (1,0) <-> (1,1)
	# makes a line of 3. Stones everywhere else. The hint takes the bigger one.
	g = _grid(["00", "010"])
	for x in range(8):
		for y in range(8):
			if not Vector2i(x, y) in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1)]:
				(g[x][y] as Tile).set_stone(true, 1)
	var best: Dictionary = BoardMatcher.find_best_swap(g)
	_check(not best.is_empty() and best.a == Vector2i(1, 1) and best.b == Vector2i(2, 1) and best.size == 4, "squares: the hint points at a swap that only makes a 2x2", str(best))

	var starting: int = 0
	var shuffled: int = 0
	for i in range(200):
		var b: Board = Board.new()
		seed(161 + i)
		b._init_grid()
		starting += _square_count(b.grid)
		_free_board_tiles(b)
		b.free()
		var d: Board = _dead_board()
		seed(161 + i)
		d._resolve_deadlock()
		shuffled += _square_count(d.grid)
		_free_board_tiles(d)
		d.free()
	_check(starting == 0, "squares: no starting board holds a 2x2", "%d in 200 boards" % starting)
	_check(shuffled == 0, "squares: no shuffled board holds a 2x2", "%d in 200 boards" % shuffled)
	randomize()

	var planner: Board = Board.new()
	planner.grid = _grid(["00", "00"])
	groups = BoardMatcher.classify_match_shapes(planner.grid)
	_check(planner._plan_super_candy_spawns(groups).is_empty(), "squares: no super candy without a Square joker")
	RunData.joker_slots = ["score_mirror"]
	var square_group: Array = [{"shape": BoardMatcher.SHAPE_SQUARE, "cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)], "type": 0, "anchor": Vector2i(1, 1)}]
	_check(planner._plan_super_candy_spawns(square_group).has(Vector2i(1, 1)), "squares: a Square joker makes a super candy from a 2x2")
	planner.free()


# --- Scorer -----------------------------------------------------------------

func _approx(a: float, b: float) -> bool:
	return absf(a - b) < 0.0001


func _test_scorer() -> void:
	RunData.permanent_items = []
	RunData.purchased_vouchers = []

	_check(BoardScorer.BASE_SCORE_PER_TILE == 10, "scorer: BASE_SCORE_PER_TILE is 10")
	_check(_approx(BoardScorer.shape_multiplier(0), 1.0), "scorer: shape_multiplier baseline 1.0")
	_check(_approx(BoardScorer.shape_multiplier(-1), 1.0), "scorer: neutral shape_multiplier 1.0")
	_check(_approx(BoardScorer.sweet_spot_mult(Vector2i(3, 3)), 1.0), "scorer: sweet_spot no copies")
	_check(_approx(BoardScorer.cascade_multiplier(3, 0.0), 1.0), "scorer: cascade_multiplier no stacks")

	var boost_id: String = Items.shape_multiplier_id_for_type(0)
	_check(boost_id != "", "scorer: shape boost item exists for type 0")
	RunData.permanent_items = [boost_id, boost_id, "global_boost"]
	_check(_approx(BoardScorer.shape_multiplier(0), 1.0 + 0.25 * 2 + 0.05), "scorer: shape_multiplier 1 + 0.25*2 + 0.05*1")
	_check(_approx(BoardScorer.shape_multiplier(1), 1.05), "scorer: other color gets only Sweet Glaze")
	_check(_approx(BoardScorer.shape_multiplier(-1), 1.05), "scorer: neutral gets Sweet Glaze only")

	RunData.permanent_items = ["sweet_spot", "sweet_spot"]
	_check(_approx(BoardScorer.sweet_spot_mult(Vector2i(2, 5)), 1.5), "scorer: sweet_spot inner corner 1 + 0.25*2")
	_check(_approx(BoardScorer.sweet_spot_mult(Vector2i(1, 3)), 1.0), "scorer: sweet_spot outside inner 4x4 (x=1)")
	_check(_approx(BoardScorer.sweet_spot_mult(Vector2i(6, 3)), 1.0), "scorer: sweet_spot outside inner 4x4 (x=6)")

	RunData.permanent_items = ["cascade_bonus", "cascade_bonus"]
	_check(_approx(BoardScorer.cascade_multiplier(0, 0.0), 1.0), "scorer: depth 0 never bonused")
	_check(_approx(BoardScorer.cascade_multiplier(2, 0.0), 1.0 + 0.25 * 2 * 2), "scorer: cascade 1 + 0.25*stacks*depth")
	_check(_approx(BoardScorer.cascade_multiplier(2, 3.0), 3.0), "scorer: mult lock overrides")

	_check(_approx(BoardScorer.cascade_multiplier(6, 2.0), 4.0), "scorer: live multiplier can exceed the lock (2 stacks, depth 6)")
	_check(_approx(BoardScorer.mult_lock_value(2), 2.0), "scorer: mult_lock_value 2 stacks depth 2 = 2.0")

	RunData.permanent_items = []
	_check(_approx(BoardScorer.mult_lock_value(0), 1.5), "scorer: mult_lock_value depth 0 no stacks = 1.5")
	_check(_approx(BoardScorer.mult_lock_value(1), 1.75), "scorer: mult_lock_value depth 1 no stacks = 1.75")
	_check(_approx(BoardScorer.mult_lock_value(3), 2.25), "scorer: mult_lock_value depth 3 no stacks = 2.25")
	_check(_approx(BoardScorer.cascade_multiplier(5, 1.5), 1.5), "scorer: lock floor holds without Cascade Bonus")
	RunData.permanent_items = ["cascade_bonus", "cascade_bonus", "cascade_bonus"]
	_check(_approx(BoardScorer.mult_lock_value(0), 1.5), "scorer: mult_lock_value depth 0 3 stacks = 1.5")
	_check(_approx(BoardScorer.mult_lock_value(3), 3.25), "scorer: mult_lock_value depth 3 3 stacks = live 3.25")
	RunData.permanent_items = ["cascade_bonus"]
	_check(_approx(BoardScorer.mult_lock_value(2), 2.0), "scorer: mult_lock_value 1 stack depth 2 = floor 2.0")
	for d in range(0, 8):
		_check(BoardScorer.mult_lock_value(d) >= BoardScorer.cascade_multiplier(d, 0.0) - 0.0001, "scorer: mult_lock_value >= live at depth %d" % d)

	_check(_approx(BoardScorer.grizzled_factor(9, 1), 1.3), "scorer: grizzled round 9, 1 copy = 1.3")
	_check(_approx(BoardScorer.grizzled_factor(9, 1, 1.3), 1.69), "scorer: grizzled replay compounds below the cap")
	_check(_approx(BoardScorer.grizzled_factor(9, 3), 2.0), "scorer: grizzled 3 copies capped at 2.0")
	_check(_approx(BoardScorer.grizzled_factor(9, 1, 1.9), 2.0), "scorer: grizzled cap applies to the total")
	_check(_approx(BoardScorer.grizzled_factor(0, 2), 1.0), "scorer: grizzled round 0 = 1.0")
	_check(BoardScorer.risk_taker_active(3) and BoardScorer.risk_taker_active(0) and not BoardScorer.risk_taker_active(4), "scorer: risk taker fires at <= 3 swaps")
	_check(BoardScorer.dual_match_active(0, 2) and not BoardScorer.dual_match_active(1, 2) and not BoardScorer.dual_match_active(0, 1), "scorer: dual match gate (depth 0, 2+ groups)")

	_check(_approx(BoardScorer.lone_wolf_bonus(0), 0.5), "scorer: lone_wolf_bonus solo = 0.5")
	_check(_approx(BoardScorer.lone_wolf_bonus(1), 0.4), "scorer: lone_wolf_bonus 1 other = 0.4")
	_check(_approx(BoardScorer.lone_wolf_bonus(4), 0.1), "scorer: lone_wolf_bonus full slots = 0.1")
	_check(_approx(BoardScorer.lone_wolf_bonus(5), 0.0) and _approx(BoardScorer.lone_wolf_bonus(9), 0.0), "scorer: lone_wolf_bonus floors at 0")
	_check(_approx(BoardScorer.JOKER_MULT_BONUS_CAP, 3.0), "scorer: joker mult bonus cap is 3.0")
	# The bucket as _score_wave applies it, on four candies worth 10 each.
	RunData.permanent_items = []
	RunData.joker_slots = []
	RunData.sugar_rush_charges = 0
	var scored: Board = Board.new()
	scored.grid = _grid(["0000"])
	var row: Array = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	var wave: Dictionary = _cascade_wave()
	wave.mult_bonus = 1.0 + 1.5 + 0.5 + 0.35 * 2.0 + 1.0
	var capped: int = scored._score_wave(row, wave)
	_check(capped == 160, "scorer: mult bucket caps at x4.0", str(capped))
	wave.mult_bonus = 1.5
	var dual: int = scored._score_wave(row, wave)
	_check(dual == 100, "scorer: Dual Match alone is x2.5", str(dual))
	_free_board_tiles(scored)
	scored.free()

	RunData.permanent_items = ["compound_sweetness"]
	_check(_approx(BoardScorer.cascade_multiplier(1, 0.0, 0), 1.0), "scorer: compound wave 0 no bonus")
	_check(_approx(BoardScorer.cascade_multiplier(1, 0.0, 3), 1.0 + 0.05 * 3), "scorer: compound works without cascade bonus")
	_check(_approx(BoardScorer.cascade_multiplier(1, 0.0, 99), 1.0 + 0.05 * BoardScorer.COMPOUND_SWEETNESS_WAVE_CAP), "scorer: compound wave index capped")

	RunData.permanent_items = []
	RunData.purchased_vouchers = [Vouchers.VOUCHER_CASCADE_BOOST]
	_check(_approx(BoardScorer.cascade_multiplier(0, 0.0), 1.0), "scorer: Cascade Boost depth 0 = 1.0")
	_check(_approx(BoardScorer.cascade_multiplier(1, 0.0), 1.5), "scorer: Cascade Boost depth 1 = 1.5 without the item")
	_check(_approx(BoardScorer.cascade_multiplier(3, 0.0), 1.5), "scorer: Cascade Boost is flat at depth 3")
	_check(_approx(RunData.cascade_flat_bonus(), 0.5), "scorer: cascade_flat_bonus 0.5 with voucher")
	RunData.permanent_items = ["cascade_bonus", "cascade_bonus"]
	_check(_approx(BoardScorer.cascade_multiplier(2, 0.0), 1.0 + 0.5 + 0.25 * 2 * 2), "scorer: Cascade Boost additive with 2 Cascade Bonus (2.5)")
	RunData.purchased_vouchers = []
	_check(_approx(RunData.cascade_flat_bonus(), 0.0), "scorer: cascade_flat_bonus 0 without voucher")


# roundi (#83): Modest Goals on 3 -> 3 (was 2).
func _test_modest_goals_rounding() -> void:
	RunData.round_number = 1
	RunData.purchased_vouchers = [Vouchers.VOUCHER_MODEST_GOALS]
	_check(RunData.compute_target_for(RunData.WIN_SUPER_ACTIVATION) == 3, "modest goals: 3 x 0.9 rounds to 3")
	_check(RunData.compute_target_for(RunData.WIN_COLLECT_COLOR) == 16, "modest goals: 18 x 0.9 = 16")


# --- Ante rounds (#342) -------------------------------------------------------

func _test_round_rule() -> void:
	var got: Array = []
	for r in range(1, 7):
		RunData.round_number = r
		got.append(RunData.is_challenge_round())
	_check(got == [false, true, false, false, true, false], "ante rounds: only round 2 of an ante has a challenge", str(got))


# Its only effect went with the repeat-pick rise (#342), so it was removed (#343).
# Loading a save that has it: _test_ante_round_saves.
func _test_steady_hand_retired() -> void:
	for id in RunData.REMOVED_VOUCHER_REFUNDS:
		_check(Vouchers.by_id(id).is_empty(), "%s: gone from the voucher catalog" % id)
	var owner: Dictionary = {"save_version": 7, "gold": 40, "ante_voucher_id": "pawn_shop",
			"purchased_vouchers": ["pawn_shop", "steady_hand", "endowment"]}
	var m: Dictionary = RunData._migrate_save(owner)
	_check(m["purchased_vouchers"] == ["pawn_shop", "endowment"] and m["gold"] == 215, "steady hand: an owner gets the 175 back and keeps the rest", str(m))
	_check(m["ante_voucher_id"] == "pawn_shop", "steady hand: another voucher on offer stays", str(m))
	_check(owner["gold"] == 40 and owner["purchased_vouchers"].size() == 3, "steady hand: input not mutated")
	_check(_same(RunData._migrate_save(m), m), "steady hand: refunded only once")
	var other: Dictionary = RunData._migrate_save({"save_version": 7, "gold": 40, "ante_voucher_id": "", "purchased_vouchers": ["pawn_shop"]})
	_check(other["gold"] == 40 and other["ante_voucher_id"] == "", "steady hand: a save without it gets no gold and no new offer", str(other))
	var bare: Dictionary = RunData._migrate_save({"save_version": 7})
	_check(bare == {"save_version": 8}, "steady hand: a save without voucher fields gains none", str(bare))


# --- Optional challenges (#317) -----------------------------------------------

# #389: Gold targets per type at [ante, round] [1,1] [2,2] [4,2] [8,2] [12,2].
const CHALLENGE_GOLD: Dictionary = {
	"collect_color": [24, 30, 40, 62, 80],
	"cotton_candy": [12, 15, 20, 31, 32],
	"jelly": [18, 23, 30, 40, 40],
	"cascade_chain": [10, 13, 17, 28, 40],
	"super_activation": [4, 5, 7, 10, 14],
	"long_match": [6, 8, 10, 15, 18],
	"rainbow": [5, 6, 8, 8, 9],
	"big_pop": [9, 11, 15, 23, 28],
	"cascade_score": [216, 540, 1620, 9600, 90037],
	"wave_score": [108, 270, 810, 4800, 45018],
}


# The caller has cleared vouchers.
func _test_challenge_targets() -> void:
	var rounds: Array = [1, 5, 11, 23, 35]
	for t in CHALLENGE_GOLD:
		var got: Array = []
		for r in rounds:
			RunData.round_number = r
			got.append(RunData.challenge_full_target(t))
		_check(got == CHALLENGE_GOLD[t], "challenge targets: %s table (#389)" % t, str(got))
		# Higher than the condition's own target at first, never below it later.
		RunData.round_number = 1
		_check(RunData.challenge_full_target(t) > RunData.compute_target_for(t), "challenge targets: %s raised at ante 1" % t)
		var lowest_margin: int = 0
		var last: int = 0
		var fell: bool = false
		for r in range(1, 60):
			RunData.round_number = r
			var full: int = RunData.challenge_full_target(t)
			lowest_margin = mini(lowest_margin, full - RunData.compute_target_for(t))
			fell = fell or (not RunData.is_boss_round() and full < last)
			last = full if not RunData.is_boss_round() else last
		_check(lowest_margin == 0 and not fell, "challenge targets: %s never below the condition or falling" % t)
	_check(RunData.challenge_full_target(RunData.WIN_DEFUSE_BOMBS) == 0, "challenge targets: none for defuse_bombs")
	# Modest Goals still applies.
	RunData.round_number = 1
	RunData.purchased_vouchers = [Vouchers.VOUCHER_MODEST_GOALS]
	_check(RunData.challenge_full_target(RunData.WIN_COLLECT_COLOR) == 22, "challenge targets: Modest Goals takes 10% off")
	RunData.purchased_vouchers = []
	# The cap holds in every round (a capped cotton candy board still has moves),
	# unless the condition's own target is already past it.
	for t in RunData.CHALLENGE_TARGET_CAPS:
		var past: Array = []
		for r in range(1, 36):
			RunData.round_number = r
			var limit: int = maxi(int(RunData.CHALLENGE_TARGET_CAPS[t]), RunData.compute_target_for(t))
			if RunData.challenge_full_target(t) > limit:
				past.append([r, RunData.challenge_full_target(t)])
		_check(past.is_empty(), "challenge targets: %s stays at the cap" % t, str(past.slice(0, 3)))
	# Cotton candy and jelly fill the board, so nothing takes them past the cap, however
	# deep the endless run (#419).
	var over: Array = []
	for r in range(1, 301):
		RunData.round_number = r
		for t in [RunData.WIN_COTTON_CANDY, RunData.WIN_JELLY]:
			var cap: int = int(RunData.CHALLENGE_TARGET_CAPS[t])
			if RunData.compute_target_for(t) > cap or RunData.challenge_full_target(t) > cap:
				over.append([t, r])
		var layers: int = RunData.jelly_boss_layers_for_ante(RunData.get_ante())
		if int(RunData.boss_objective(Bosses.BOSS_JELLY)["target"]) > 64 * layers:
			over.append(["jelly boss", r])
	_check(over.is_empty(), "targets: cotton candy and jelly never pass their cap", str(over.slice(0, 4)))
	# Below the cap nothing changed: antes 1 and 8, and the last ante before each cap.
	var kept: Array = []
	for r in [1, 22, 73, 46]:
		RunData.round_number = r
		kept.append([RunData.compute_target_for(RunData.WIN_COTTON_CANDY), RunData.compute_target_for(RunData.WIN_JELLY)])
	_check(kept == [[8, 12], [15, 26], [32, 40], [23, 40]], "targets: cotton candy and jelly unchanged below the cap", str(kept))
	# A board at the cap can still be played.
	RunData.round_number = 298   # ante 100
	var saved_win: String = RunData.win_condition_type
	RunData.apply_win_condition(RunData.WIN_COTTON_CANDY)
	var stuck: int = 0
	var wrong: int = 0
	for i in range(100):
		seed(4190 + i)
		var b: Board = Board.new()
		b.grid = _grid([])
		b.spawn_cotton_candy_tiles()
		stuck += 0 if BoardMatcher.has_valid_move(b.grid) else 1
		var placed: int = 0
		for x in range(Board.GRID_WIDTH):
			for y in range(Board.GRID_HEIGHT):
				placed += 1 if (b.grid[x][y] as Tile).is_cotton_candy else 0
		wrong += 0 if placed == RunData.win_target(RunData.WIN_COTTON_CANDY) else 1
		_free_board_tiles(b)
		b.free()
	_check(stuck == 0 and wrong == 0, "targets: a cotton candy board at ante 100 has a move and all its pieces", "%d stuck, %d short" % [stuck, wrong])
	RunData.apply_win_condition(saved_win)
	RunData.round_number = 1


func _test_challenges() -> void:
	RunData.purchased_vouchers = []
	RunData.permanent_items = []
	RunData.round_number = 1  # ante 1, round 1, not a boss round
	RunData.apply_win_condition(RunData.WIN_SCORE)

	_test_challenge_targets()

	# Targets: Gold tier is the full challenge target, lower tiers scale down.
	var full: int = RunData.challenge_full_target(RunData.WIN_COTTON_CANDY)
	_check(RunData.challenge_target(RunData.WIN_COTTON_CANDY, 3) == full, "challenge: Gold tier = full target")
	_check(RunData.challenge_target(RunData.WIN_COTTON_CANDY, 1) == maxi(1, roundi(float(full) * 0.5)), "challenge: Bronze = half")
	_check(RunData.challenge_target(RunData.WIN_COTTON_CANDY, 9) == 0, "challenge: unknown tier has no target")
	_check(RunData.challenge_gold(1) == 15 and RunData.challenge_gold(3) == 45, "challenge: ante 1 gold")
	RunData.round_number = 4  # ante 2
	_check(RunData.challenge_gold(1) == roundi(15.0 * 1.25), "challenge: gold grows 25% per ante")
	RunData.round_number = 1

	# apply: refused for Score, unknown tier, non-alt types and boss rounds.
	_check(not RunData.apply_challenge(RunData.WIN_SCORE, 1), "challenge: Score is not a challenge")
	_check(not RunData.apply_challenge(RunData.WIN_COTTON_CANDY, 0), "challenge: tier 0 refused")
	_check(not RunData.apply_challenge(RunData.WIN_DEFUSE_BOMBS, 1), "challenge: boss-only type refused")
	RunData.round_number = 3  # boss round
	_check(not RunData.apply_challenge(RunData.WIN_COTTON_CANDY, 1), "challenge: boss round refused")
	RunData.round_number = 1

	# A live challenge tracks beside Score and never replaces it.
	_check(RunData.apply_challenge(RunData.WIN_LONG_MATCH, 2), "challenge: Silver Long Match starts")
	_check(RunData.win_condition_type == RunData.WIN_SCORE, "challenge: Score stays the objective")
	_check(RunData.tracks_win(RunData.WIN_LONG_MATCH) and RunData.tracks_win(RunData.WIN_SCORE), "challenge: tracks_win both")
	_check(not RunData.tracks_win(RunData.WIN_JELLY), "challenge: other types not tracked")
	_check(not RunData.challenge_met(), "challenge: not met at 0")
	_check(RunData.challenge_open(), "challenge: unfinished one is open (#387)")
	_check(RunData.challenge_hud_text().find("Silver") != -1, "challenge: HUD names the tier")
	var need: int = RunData.win_target(RunData.WIN_LONG_MATCH)
	RunData.add_win_progress(RunData.WIN_LONG_MATCH, need)
	_check(RunData.challenge_met(), "challenge: met at target")
	_check(not RunData.challenge_open(), "challenge: a met one is not open (#387)")

	# Settling pays gold (Greed Token applies), clears, and a second call pays nothing.
	RunData.gold = 0
	var res: Dictionary = RunData.settle_challenge()
	_check(res.get("met", false) and RunData.gold == 30 and int(res["gold"]) == 30, "challenge: Silver pays 30g")
	_check(RunData.challenge_type == "" and RunData.settle_challenge().get("met", true) == false, "challenge: cleared after settle")

	# Missed challenge pays nothing.
	RunData.apply_win_condition(RunData.WIN_SCORE)
	RunData.apply_challenge(RunData.WIN_LONG_MATCH, 3)
	RunData.gold = 0
	_check(not RunData.settle_challenge().get("met", true) and RunData.gold == 0, "challenge: missed pays nothing")

	# Gold tier grants a Joker the player does not own; a full bar pays gold instead.
	RunData.joker_slots = []
	RunData.bonus_joker_slots = 0
	RunData.apply_win_condition(RunData.WIN_SCORE)
	RunData.apply_challenge(RunData.WIN_LONG_MATCH, 3)
	RunData.add_win_progress(RunData.WIN_LONG_MATCH, RunData.win_target(RunData.WIN_LONG_MATCH))
	RunData.gold = 0
	res = RunData.settle_challenge()
	_check(RunData.joker_slots.size() == 1 and res["joker"] == RunData.joker_slots[0], "challenge: Gold tier grants a Joker")
	_check(RunData.gold == 45, "challenge: Gold tier gold alongside the Joker")
	RunData.joker_slots = []
	for i in range(RunData.JOKER_SLOT_LIMIT):
		RunData.joker_slots.append(str(Jokers.catalog()[i]["id"]))
	RunData.apply_win_condition(RunData.WIN_SCORE)
	RunData.apply_challenge(RunData.WIN_LONG_MATCH, 3)
	RunData.add_win_progress(RunData.WIN_LONG_MATCH, RunData.win_target(RunData.WIN_LONG_MATCH))
	RunData.gold = 0
	res = RunData.settle_challenge()
	_check(res["joker"] == "" and RunData.gold == 45 + RunData.CHALLENGE_JOKER_FALLBACK_GOLD, "challenge: full Joker bar pays fallback gold")

	# Rainbow shows the per-color target once and a candy icon + count for each
	# color still short, in color order (#395). That it fits the row on one line
	# needs a live tree: `challenge_row` in tools/scenario_suite.gd.
	RunData.apply_win_condition(RunData.WIN_SCORE)
	RunData.apply_challenge(RunData.WIN_RAINBOW, 2)
	RunData.set_win_target(RunData.WIN_RAINBOW, 2)
	RunData.bump_rainbow_color(0)
	var icon: String = "[img=15]res://assets/icons/candies/%s.svg[/img]"
	var chips: String = "%s1 %s0 %s0 %s0 %s0 %s0" % [icon % "circle", icon % "square", icon % "triangle", icon % "diamond", icon % "cross", icon % "hexagon"]
	_check(RunData.challenge_hud_text() == AeroTheme.tint("[color=gold_text]Silver[/color] 2 each: " + chips), "challenge: rainbow shows progress per color with icons", RunData.challenge_hud_text())
	RunData.bump_rainbow_color(1)
	RunData.bump_rainbow_color(1)
	chips = "%s1 %s0 %s0 %s0 %s0" % [icon % "circle", icon % "triangle", icon % "diamond", icon % "cross", icon % "hexagon"]
	_check(RunData.challenge_hud_text() == AeroTheme.tint("[color=gold_text]Silver[/color] 2 each: " + chips), "challenge: a finished rainbow color drops off", RunData.challenge_hud_text())
	for c in range(6):
		RunData.bump_rainbow_color(c)
		RunData.bump_rainbow_color(c)
	_check(RunData.challenge_hud_text() == AeroTheme.tint("[color=gold_text]Silver[/color] Rainbow  all 6 colors done [x]"), "challenge: rainbow says when all colors are done", RunData.challenge_hud_text())

	# Pending hand-off from RoundIntro, and refusal clears it.
	RunData.apply_win_condition(RunData.WIN_SCORE)
	RunData.pending_challenge_type = RunData.WIN_JELLY
	RunData.pending_challenge_tier = 1
	_check(RunData.consume_pending_challenge() and RunData.challenge_type == RunData.WIN_JELLY, "challenge: pending consumed")
	_check(RunData.pending_challenge_type == "", "challenge: pending cleared")
	RunData.clear_challenge()
	_check(not RunData.win_state.has(RunData.WIN_JELLY), "challenge: clear drops its win_state entry")
	_check(not RunData.challenge_open(), "challenge: none accepted is not open (#387)")

	# Round advance drops a leftover challenge.
	RunData.apply_challenge(RunData.WIN_JELLY, 1)
	RunData.advance_round()
	_check(RunData.challenge_type == "", "challenge: advance_round clears")


# --- Foresight Permit (#142) --------------------------------------------------

func _offer_types() -> Array:
	return RunData.challenge_offers.map(func(o: Dictionary) -> String: return o["type"])


func _test_foresight_permit() -> void:
	RunData.joker_slots = []
	RunData.joker_colors = []
	RunData.ante_alt_offers_used = []

	# Every ante and boss, one card and two: a reroll shows only new conditions.
	var bad: Array = []
	for ante in [1, 4, 9]:
		RunData.round_number = (ante - 1) * RunData.ROUNDS_PER_ANTE + 2
		for boss in Bosses.catalog():
			RunData.ante_boss_id = boss.id
			for vouchers in [[Vouchers.VOUCHER_FORESIGHT_PERMIT], [Vouchers.VOUCHER_FORESIGHT_PERMIT, Vouchers.VOUCHER_BRANCHING_PATH]]:
				RunData.purchased_vouchers = vouchers
				RunData.challenge_offers = []
				RunData.challenge_rerolled = false
				RunData.ensure_challenge_offers()
				var before: Array = _offer_types()
				var done: bool = RunData.reroll_challenge_offers()
				var after: Array = _offer_types()
				var pool: Array = RunData.eligible_alt_pool()
				var ok: bool = done and before.size() == vouchers.size() and after.size() == vouchers.size()
				for i in range(after.size()):
					ok = ok and pool.has(after[i]) and not before.has(after[i]) and after.count(after[i]) == 1
					ok = ok and (int(RunData.challenge_offers[i]["color"]) >= 0) == (after[i] == RunData.WIN_COLLECT_COLOR)
				if not ok:
					bad.append([ante, boss.id, before, after])
	_check(bad.is_empty(), "foresight: a reroll replaces every card with a new, eligible condition", str(bad))

	# Once per round, and only with the voucher, in the challenge round.
	var shown: Array = _copy(RunData.challenge_offers)
	_check(not RunData.can_reroll_challenge() and not RunData.reroll_challenge_offers() and RunData.challenge_offers == shown,
			"foresight: a second reroll in the round does nothing")
	_check(not RunData.ensure_challenge_offers() and RunData.challenge_offers == shown, "foresight: cards already drawn are kept")
	RunData.challenge_rerolled = false
	RunData.purchased_vouchers = [Vouchers.VOUCHER_BRANCHING_PATH]
	_check(not RunData.can_reroll_challenge(), "foresight: needs the voucher")
	RunData.purchased_vouchers = [Vouchers.VOUCHER_FORESIGHT_PERMIT, Vouchers.VOUCHER_BRANCHING_PATH]
	_check(RunData.can_reroll_challenge(), "foresight: available with it")
	RunData.round_number = 4
	_check(not RunData.can_reroll_challenge(), "foresight: only in the challenge round")
	RunData.challenge_rerolled = true
	RunData.advance_round()
	_check(RunData.can_reroll_challenge() and RunData.challenge_offers.is_empty(), "foresight: the next challenge round has a new reroll and new cards")


# --- Fewer swaps, steeper curve (#388) ---------------------------------------

func _test_rebalance() -> void:
	var saved_items: Array = RunData.permanent_items.duplicate()
	var saved_bonus: int = RunData.pending_bonus_moves
	RunData.pending_bonus_moves = 0
	for row in [[[], 16], [["loose_pockets"], 17], [["spice_up"], 15], [["greed_token"], 14]]:
		RunData.permanent_items = row[0].duplicate()
		var swaps: int = RunData.get_starting_moves()
		_check(swaps == row[1], "rebalance: %d starting swaps with items %s" % [row[1], str(row[0])], str(swaps))
	RunData.permanent_items = saved_items
	RunData.pending_bonus_moves = saved_bonus

	var table: Array = RunData.ANTE_BASE_TARGETS
	var before: Array = [334, 600, 1100, 1900, 3300, 5700, 9700, 16000]
	_check(table == [400, 900, 1600, 2700, 4300, 6500, 10000, 16000], "rebalance: ante base targets", str(table))
	var rises: bool = true
	var not_lower: bool = table.size() == before.size()
	for i in range(table.size()):
		if i > 0 and table[i] <= table[i - 1]:
			rises = false
		if i < before.size() and table[i] < before[i]:
			not_lower = false
	_check(rises, "rebalance: every ante asks more than the one before", str(table))
	_check(not_lower, "rebalance: no ante asks less than before #388", str(table))


# --- Win-condition table (#89) ------------------------------------------------

# Expected values captured from the pre-refactor code on origin/main by driving
# the real Main scene (targets, HUD label text, win flag), except the three
# score-based ones (score, wave_score, cascade_score): #388 raised the curve, so
# those are worked out from the formula. Ante base 400 / 900 / 2700 / 16000 for
# antes 1 / 2 / 4 / 8, and 16000 x 1.75 for ante 9; Score ramps 0.9 / 1.0 / 1.1
# over the rounds, Wave Score is 0.25 and Cascade Score 0.50 of the base. Each
# row is ante 1, 2, 4, 8, 9, three rounds each.
const OLD_TARGETS: Dictionary = {
	"score": [360, 400, 440, 810, 900, 990, 2430, 2700, 2970, 14400, 16000, 17600, 25200, 28000, 30800],
	"collect_color": [18, 18, 18, 21, 21, 21, 27, 27, 27, 39, 39, 39, 42, 42, 42],
	"cotton_candy": [8, 8, 8, 9, 9, 9, 11, 11, 11, 15, 15, 15, 16, 16, 16],
	"jelly": [12, 12, 12, 14, 14, 14, 18, 18, 18, 26, 26, 26, 28, 28, 28],
	"cascade_chain": [7, 7, 7, 10, 10, 10, 16, 16, 16, 28, 28, 28, 31, 31, 31],
	"super_activation": [3, 3, 3, 4, 4, 4, 6, 6, 6, 10, 10, 10, 11, 11, 11],
	"long_match": [4, 4, 4, 5, 5, 5, 7, 7, 7, 11, 11, 11, 12, 12, 12],
	"rainbow": [4, 4, 4, 4, 4, 4, 5, 5, 5, 7, 7, 7, 8, 8, 8],
	"wave_score": [100, 100, 100, 225, 225, 225, 675, 675, 675, 4000, 4000, 4000, 7000, 7000, 7000],
	"big_pop": [6, 6, 6, 8, 8, 8, 12, 12, 12, 20, 20, 20, 22, 22, 22],
	"cascade_score": [200, 200, 200, 450, 450, 450, 1350, 1350, 1350, 8000, 8000, 8000, 14000, 14000, 14000],
}

# Ante 3 round 1 (base 1600) under Modest Goals, in WIN_TYPES order.
const OLD_VOUCHER_TARGETS: Dictionary = {
	"modest_goals": [1296, 22, 9, 14, 12, 5, 5, 5, 360, 9, 720],
}

# type -> target at ante 2 round 2, and Main's HUD label text at progress 0, target-1, target.
const OLD_HUD: Dictionary = {
	"big_pop": {"target": 8, "hud": ["[color=accent_red]Big Pop[/color]  0 / 8", "[color=accent_red]Big Pop[/color]  7 / 8", "[color=accent_red]Big Pop[/color]  8 / 8 [x]"]},
	"cascade_chain": {"target": 10, "hud": ["[color=accent_blue]Cascades[/color]  0 / 10", "[color=accent_blue]Cascades[/color]  9 / 10", "[color=accent_blue]Cascades[/color]  10 / 10 [x]"]},
	"cascade_score": {"target": 450, "hud": ["[color=accent_green]Best Cascade[/color]  0 / 450", "[color=accent_green]Best Cascade[/color]  449 / 450", "[color=accent_green]Best Cascade[/color]  450 / 450 [x]"]},
	"collect_color": {"target": 21, "hud": ["[img=22]res://assets/icons/candies/triangle.svg[/img]  0 / 21", "[img=22]res://assets/icons/candies/triangle.svg[/img]  20 / 21", "[img=22]res://assets/icons/candies/triangle.svg[/img]  21 / 21 [x]"]},
	"cotton_candy": {"target": 9, "hud": ["[color=accent_pink]Candy[/color]  0 / 9", "[color=accent_pink]Candy[/color]  8 / 9", "[color=accent_pink]Candy[/color]  9 / 9 [x]"]},
	"defuse_bombs": {"target": 6, "hud": ["[color=accent_red][B][/color] Defused  0 / 6", "[color=accent_red][B][/color] Defused  5 / 6", "[color=accent_red][B][/color] Defused  6 / 6 [x]"]},
	"jelly": {"target": 14, "hud": ["[color=accent_blue]Jelly[/color]  0 / 14", "[color=accent_blue]Jelly[/color]  13 / 14", "[color=accent_blue]Jelly[/color]  14 / 14 [x]"]},
	"long_match": {"target": 5, "hud": ["[color=accent_green]Long Matches[/color]  0 / 5", "[color=accent_green]Long Matches[/color]  4 / 5", "[color=accent_green]Long Matches[/color]  5 / 5 [x]"]},
	"rainbow": {"target": 4, "hud": ["[img=18]res://assets/icons/candies/circle.svg[/img]\u00a00/4  [img=18]res://assets/icons/candies/square.svg[/img]\u00a00/4  [img=18]res://assets/icons/candies/triangle.svg[/img]\u00a00/4  [img=18]res://assets/icons/candies/diamond.svg[/img]\u00a00/4  [img=18]res://assets/icons/candies/cross.svg[/img]\u00a00/4  [img=18]res://assets/icons/candies/hexagon.svg[/img]\u00a00/4", "[img=18]res://assets/icons/candies/circle.svg[/img]\u00a03/4  [img=18]res://assets/icons/candies/square.svg[/img]\u00a03/4  [img=18]res://assets/icons/candies/triangle.svg[/img]\u00a03/4  [img=18]res://assets/icons/candies/diamond.svg[/img]\u00a03/4  [img=18]res://assets/icons/candies/cross.svg[/img]\u00a03/4  [img=18]res://assets/icons/candies/hexagon.svg[/img]\u00a03/4", "[color=accent_green]Rainbow complete [x][/color]"]},
	"super_activation": {"target": 4, "hud": ["[color=gold_text]Supers[/color]  0 / 4", "[color=gold_text]Supers[/color]  3 / 4", "[color=gold_text]Supers[/color]  4 / 4 [x]"]},
	"wave_score": {"target": 225, "hud": ["[color=accent_orange]Best Wave[/color]  0 / 225", "[color=accent_orange]Best Wave[/color]  224 / 225", "[color=accent_orange]Best Wave[/color]  225 / 225 [x]"]},
}

# [type, win line, loss text, card title, card goal template] at ante 2 round 2,
# progress 3, from the pre-#89 strings in Main._end_round / RoundIntro (the
# Wave Score target in its loss line is the #388 one).
const OLD_TEXTS: Array = [
	["cotton_candy", "Destroyed 3 cotton candy", "Out of swaps!\nDestroyed 3 / 9 cotton candy", "Cotton Candy", "Destroy {t} cotton candy"],
	["jelly", "Cleared 3 jelly cells", "Out of swaps!\nCleared 3 / 14 jelly cells", "Jelly", "Clear {t} jelly cells"],
	["defuse_bombs", "Defused 3 bombs", "Bombs detonated!\nDefused 3 / 6 bombs", "", ""],
	["cascade_chain", "3 cascade events", "Out of swaps!\nCascades: 3 / 10", "Cascade Chain", "Set off {t} chain reactions"],
	["super_activation", "3 supers activated", "Out of swaps!\nSupers: 3 / 4", "Super Activation", "Activate {t} super candies"],
	["long_match", "3 long matches", "Out of swaps!\nLong matches: 3 / 5", "Long Match", "Make {t} matches of 4+ tiles"],
	["rainbow", "All 6 colors matched!", "Out of swaps!\nNot all colors matched", "Rainbow", "Clear each of 6 colors {t}+ times"],
	["wave_score", "Best wave: 3 pts", "Out of swaps!\nBest wave: 3 / 225", "Wave Score", "Score {t} from one clear"],
	["big_pop", "Best pop: 3 tiles", "Out of swaps!\nBest pop: 3 / 8 tiles", "Big Pop", "Clear {t} candies at once"],
	["cascade_score", "Best cascade: 3 pts", "", "Cascade Score", "Score {t} in one swap"],
]

const WIN_TYPES: Array = [
	"score", "collect_color", "cotton_candy", "jelly", "cascade_chain", "super_activation",
	"long_match", "rainbow", "wave_score", "big_pop", "cascade_score",
]


# --- Objective hover texts (#394) --------------------------------------------

func _test_objective_tooltips() -> void:
	RunData.purchased_vouchers = []
	RunData.round_number = 1
	RunData.clear_challenge()

	for t in RunData.WIN_CONDITIONS.keys():
		var raw: String = str(RunData.WIN_CONDITIONS[t].get("explain", ""))
		var filled: String = RunData.win_explanation(t, "7", 2)
		_check(raw.contains("{t}") and filled.contains("7") and not filled.contains("{") and not filled.contains("}"), "objective tooltip: %s is explained with its target" % t, filled)
		if t == RunData.WIN_SCORE:
			RunData.apply_win_condition(t)
			_check(RunData.win_tooltip(t, 360) == RunData.win_explanation(t, "360", -1), "objective tooltip: score takes the round's target")
			continue
		RunData.apply_win_condition(t, 2)
		if t == RunData.WIN_DEFUSE_BOMBS:
			RunData.set_win_target(t, 6)
		var tip: String = RunData.win_tooltip(t)
		_check(tip.begins_with(RunData.win_explanation(t, str(RunData.win_target(t)), 2)) and not tip.contains("{"), "objective tooltip: %s carries the live target" % t, tip)
	_check(RunData.win_explanation(RunData.WIN_COLLECT_COLOR, "21", 2).contains("triangle"), "objective tooltip: collect names the color")

	RunData.apply_win_condition(RunData.WIN_RAINBOW)
	RunData.set_win_target(RunData.WIN_RAINBOW, 2)
	RunData.bump_rainbow_color(0)
	RunData.bump_rainbow_color(1)
	RunData.bump_rainbow_color(1)
	var rainbow: String = RunData.win_tooltip(RunData.WIN_RAINBOW)
	_check(rainbow.ends_with("\nStill short: circle (1 more), triangle (2 more), diamond (2 more), cross (2 more), hexagon (2 more)."), "objective tooltip: rainbow lists the colors still short", rainbow)
	for c in range(6):
		RunData.bump_rainbow_color(c)
		RunData.bump_rainbow_color(c)
	_check(RunData.win_tooltip(RunData.WIN_RAINBOW).ends_with("\nAll 6 colors are done."), "objective tooltip: rainbow says when all colors are done")
	_check(not RunData.win_explanation(RunData.WIN_RAINBOW, "2", -1).contains("Still short"), "objective tooltip: a preview lists no short colors")

	RunData.apply_win_condition(RunData.WIN_SCORE)
	_check(RunData.challenge_tooltip() == "", "objective tooltip: no challenge, no text")
	RunData.apply_challenge(RunData.WIN_BIG_POP, 3)
	var chall: String = RunData.challenge_tooltip()
	_check(chall.begins_with("Optional Gold challenge: ") and chall.contains(RunData.win_tooltip(RunData.WIN_BIG_POP)) and chall.contains("costs nothing"), "objective tooltip: the challenge row explains its goal", chall)
	RunData.clear_challenge()

	# Boss rounds that force an objective preview it with the target Main will set.
	RunData.round_number = 4   # ante 2
	_check(RunData.boss_objective(Bosses.BOSS_BOMB_TILES) == {"type": RunData.WIN_DEFUSE_BOMBS, "target": 4}, "objective tooltip: Minefield's bombs")
	_check(RunData.boss_objective(Bosses.BOSS_JELLY) == {"type": RunData.WIN_JELLY, "target": 12}, "objective tooltip: Layered Jelly's layers")
	var cc: Dictionary = {"type": RunData.WIN_COTTON_CANDY, "target": RunData.compute_target_for(RunData.WIN_COTTON_CANDY)}
	_check(RunData.boss_objective(Bosses.BOSS_SPREADING_CC) == cc and RunData.boss_objective(Bosses.BOSS_SPREADING_CC_ENDLESS) == cc, "objective tooltip: Spreading Cotton Candy")
	_check(RunData.boss_objective(Bosses.BOSS_WAVE).is_empty() and RunData.boss_objective_tooltip(Bosses.BOSS_WAVE) == "", "objective tooltip: a boss that forces nothing has no objective text")
	_check(RunData.boss_objective_tooltip(Bosses.BOSS_JELLY) == "Boss round goal: " + RunData.win_explanation(RunData.WIN_JELLY, "12", -1), "objective tooltip: the boss preview text")


func _test_win_table() -> void:
	RunData.purchased_vouchers = []

	# Every WIN_* constant has a table entry (and defuse_bombs too).
	for t in WIN_TYPES:
		_check(RunData.WIN_CONDITIONS.has(t), "win table: entry for %s" % t)
	_check(RunData.WIN_CONDITIONS.has(RunData.WIN_DEFUSE_BOMBS), "win table: entry for defuse_bombs")
	_check(RunData.WIN_CONDITIONS.size() == 12, "win table: 12 entries (11 + defuse_bombs)")

	# compute_target_for: ante [1,2,4,8,9] x round 1..3, hard-coded (see the note
	# on OLD_TARGETS for where each row comes from).
	for t in WIN_TYPES:
		var got: Array = []
		for ante in [1, 2, 4, 8, 9]:
			for r in [1, 2, 3]:
				RunData.round_number = (ante - 1) * 3 + r
				got.append(RunData.compute_target_for(t))
		_check(got == OLD_TARGETS[t], "win table: compute_target_for(%s) matches the frozen table" % t, str(got))
	_check(RunData.compute_target_for(RunData.WIN_DEFUSE_BOMBS) == 0, "win table: defuse_bombs has no computed target")
	RunData.round_number = 7
	for v in OLD_VOUCHER_TARGETS:
		RunData.purchased_vouchers = [v]
		var got2: Array = []
		for t in WIN_TYPES:
			got2.append(RunData.compute_target_for(t))
		_check(got2 == OLD_VOUCHER_TARGETS[v], "win table: targets under %s match the frozen table" % v, str(got2))
	RunData.purchased_vouchers = []

	# HUD text + win check before/after progress (ante 2, round 2, color 2).
	RunData.round_number = 5
	for t in OLD_HUD.keys():
		RunData.apply_win_condition(t, 2)
		if t == RunData.WIN_DEFUSE_BOMBS:
			RunData.set_win_target(t, 6)
		var target: int = RunData.win_target(t)
		_check(target == OLD_HUD[t]["target"], "win table: %s target at ante 2" % t, str(target))
		var progs: Array = [0, target - 1, target]
		for i in range(3):
			_win_set_progress(t, progs[i])
			_check(RunData.win_hud_text(t) == AeroTheme.tint(OLD_HUD[t]["hud"][i]), "win table: %s HUD text at progress %d" % [t, progs[i]], RunData.win_hud_text(t))
		_win_set_progress(t, 0)
		_check(not RunData.win_met(t), "win table: %s not won at 0" % t)
		_win_set_progress(t, target - 1)
		_check(not RunData.win_met(t), "win table: %s not won at target-1" % t)
		_win_set_progress(t, target)
		_check(RunData.win_met(t), "win table: %s won at target" % t)
		_win_set_progress(t, target + 3)
		_check(RunData.win_met(t), "win table: %s won above target" % t)
		if RunData.WIN_CONDITIONS[t].get("needs_target", false):
			RunData.set_win_target(t, 0)
			_win_set_progress(t, 0)
			_check(not RunData.win_met(t), "win table: %s zero target never wins" % t)

	# Accumulate vs best-of semantics.
	RunData.apply_win_condition(RunData.WIN_CASCADE_CHAIN)
	RunData.bump_cascade_events()
	RunData.bump_cascade_events()
	_check(RunData.win_progress(RunData.WIN_CASCADE_CHAIN) == 2, "win table: bump_cascade_events accumulates")
	RunData.apply_win_condition(RunData.WIN_WAVE_SCORE)
	RunData.update_best_wave_score(50)
	RunData.update_best_wave_score(30)
	_check(RunData.win_progress(RunData.WIN_WAVE_SCORE) == 50, "win table: wave score keeps the best")
	RunData.apply_win_condition(RunData.WIN_RAINBOW)
	for c in range(6):
		for _n in range(RunData.win_target(RunData.WIN_RAINBOW)):
			RunData.bump_rainbow_color(c)
		if c < 5:
			_check(not RunData.is_rainbow_complete(), "win table: rainbow incomplete after color %d" % c)
	_check(RunData.is_rainbow_complete() and RunData.win_met(RunData.WIN_RAINBOW), "win table: rainbow complete once all 6 colors reach target")
	RunData.apply_win_condition(RunData.WIN_COLLECT_COLOR, 4)
	_check(RunData.win_color() == 4, "win table: collect color override kept")
	RunData.apply_win_condition(RunData.WIN_COTTON_CANDY)
	_check(RunData.win_color() == -1 and not RunData.win_state.has(RunData.WIN_COLLECT_COLOR), "win table: apply resets the previous condition's state")

	# Result / loss / debug / card texts (pre-#89 strings).
	RunData.round_number = 5
	RunData.apply_win_condition(RunData.WIN_COLLECT_COLOR, 2)
	RunData.set_win_progress(RunData.WIN_COLLECT_COLOR, 5)
	_check(RunData.win_result_line(RunData.WIN_COLLECT_COLOR) == "Collected 5 triangles", "win table: collect win line", RunData.win_result_line(RunData.WIN_COLLECT_COLOR))
	_check(RunData.loss_result_text(RunData.WIN_COLLECT_COLOR) == "Out of swaps!\nCollected 5 / 21 triangles", "win table: collect loss text", RunData.loss_result_text(RunData.WIN_COLLECT_COLOR))
	_check(RunData.win_debug_text(RunData.WIN_COLLECT_COLOR) == "   5 / 21  (color=2)", "win table: collect debug text", RunData.win_debug_text(RunData.WIN_COLLECT_COLOR))
	var card: Dictionary = RunData.win_card_texts(RunData.WIN_COLLECT_COLOR, 2)
	_check(card["name"] == "[center][img=24]res://assets/icons/candies/triangle.svg[/img] Collect[/center]" and card["goal"] == "Collect 21 triangle tiles", "win table: collect card text", str(card))
	for row in OLD_TEXTS:
		RunData.apply_win_condition(row[0], 2)
		if row[0] == RunData.WIN_DEFUSE_BOMBS:
			RunData.set_win_target(row[0], 6)
		RunData.set_win_progress(row[0], 3)
		_check(RunData.win_result_line(row[0]) == row[1], "win table: %s win line" % row[0], RunData.win_result_line(row[0]))
		_check(RunData.loss_result_text(row[0]) == row[2], "win table: %s loss text" % row[0], RunData.loss_result_text(row[0]))
		if row[3] != "":
			var c: Dictionary = RunData.win_card_texts(row[0], -1)
			_check(c["name"] == "[center]%s[/center]" % row[3] and c["goal"] == row[4].replace("{t}", str(RunData.win_target(row[0]))), "win table: %s card text" % row[0], str(c))
	_check(RunData.loss_result_text(RunData.WIN_SCORE) == "", "win table: score uses the generic loss text")

	# Alt pool: order, ante gate, super-source gate, blackout rainbow gate.
	RunData.joker_slots = []
	RunData.ante_boss_id = ""
	RunData.round_number = 1
	_check(RunData.eligible_alt_pool() == ["collect_color", "cotton_candy", "jelly", "cascade_chain", "long_match", "rainbow", "big_pop", "cascade_score"], "win table: ante 1 pool", str(RunData.eligible_alt_pool()))
	RunData.round_number = 10
	_check(RunData.eligible_alt_pool().has("wave_score"), "win table: wave score offered from ante 4")
	RunData.ante_boss_id = Bosses.BOSS_BLACKOUT
	_check(not RunData.eligible_alt_pool().has("rainbow"), "win table: no rainbow under Blackout")
	RunData.ante_boss_id = Bosses.BOSS_MULTI_DEBUFF
	_check(not RunData.eligible_alt_pool().has("rainbow"), "win table: no rainbow under Multi-Debuff")
	RunData.ante_boss_id = ""
	for j in Jokers.catalog():
		if j.get("category", "") == "shape_4":
			RunData.joker_slots = [j.id]
			break
	_check(RunData.eligible_alt_pool() == ["collect_color", "cotton_candy", "jelly", "cascade_chain", "super_activation", "long_match", "rainbow", "wave_score", "big_pop", "cascade_score"], "win table: ante 4 pool with a super source", str(RunData.eligible_alt_pool()))


# Set progress for any condition (rainbow: every color's count).
func _win_set_progress(t: String, p: int) -> void:
	if t == RunData.WIN_RAINBOW:
		for c in range(6):
			RunData.win_state[t]["counts"][c] = p
	else:
		RunData.set_win_progress(t, p)


# win_state migration (#89): a v1 save with the per-condition fields upgrades.
func _test_win_state_migration() -> void:
	var v1: Dictionary = {
		"save_version": 1, "scene": "main", "win_condition_type": "cotton_candy",
		"win_condition_color": -1, "win_condition_color_target": 0, "win_condition_color_progress": 0,
		"cotton_candy_target": 9, "cotton_candy_destroyed": 4,
		"jelly_target": 0, "jelly_destroyed": 0, "bombs_to_defuse": 0, "bombs_defused": 0,
		"cascade_events_this_round": 2, "cascade_events_target": 10,
		"supers_activated_this_round": 0, "supers_activated_target": 0,
		"long_matches_this_round": 0, "long_matches_target": 0,
		"rainbow_color_counts": {"0": 3, "5": 9}, "rainbow_color_target": 6,
		"best_wave_score_this_round": 0, "wave_score_target": 0,
		"best_pop_size_this_round": 0, "big_pop_target": 0,
		"best_cascade_score_this_round": 0, "cascade_score_target": 0,
	}
	var m: Dictionary = RunData._migrate_save(v1)
	var want: Dictionary = {
		"cotton_candy": {"progress": 4, "target": 9},
		"cascade_chain": {"progress": 2, "target": 10},
		"rainbow": {"target": 6, "counts": {0: 3, 5: 9}},
	}
	_check(m.get("save_version", -1) == RunData.SAVE_VERSION and RunData.SAVE_VERSION == 8, "win migrate: v1 stamped current (8)")
	_check(_same(m.get("win_state", null), want), "win migrate: v1 fields become win_state", str(m.get("win_state")))
	_check(not m.has("cotton_candy_target") and not m.has("rainbow_color_counts"), "win migrate: legacy keys dropped")
	_check(v1.has("cotton_candy_target"), "win migrate: input not mutated")
	_check(_same(RunData._migrate_save(m), m), "win migrate: idempotent on v2")

	# Active condition with all-zero values is kept (and collect color survives).
	var v1b: Dictionary = {"save_version": 1, "win_condition_type": "collect_color",
		"win_condition_color": 3, "win_condition_color_target": 21, "win_condition_color_progress": 0}
	var mb: Dictionary = RunData._migrate_save(v1b)
	_check(_same(mb["win_state"], {"collect_color": {"progress": 0, "target": 21, "color": 3}}), "win migrate: collect color + zero progress kept", str(mb["win_state"]))

	# Through a real file: loads into win_state with int-keyed rainbow counts.
	var fw: FileAccess = FileAccess.open(RunData.SAVE_PATH, FileAccess.WRITE)
	fw.store_string(JSON.stringify(v1))
	fw.close()
	RunData.win_state = {}
	RunData.load_game()
	_check(RunData.win_condition_type == "cotton_candy", "win migrate: type loads")
	_check(RunData.win_progress("cotton_candy") == 4 and RunData.win_target("cotton_candy") == 9, "win migrate: cotton candy progress/target load")
	_check(RunData.win_target("cascade_chain") == 10 and RunData.win_progress("cascade_chain") == 2, "win migrate: cascade chain loads")
	_check(RunData.win_state["rainbow"]["counts"].get(5, 0) == 9 and RunData.win_target("rainbow") == 6, "win migrate: rainbow counts get int keys")


# --- Catalogs ---------------------------------------------------------------

func _lookup(label: String, id: String) -> Dictionary:
	match label:
		"jokers": return Jokers.by_id(id)
		"items": return Items.by_id(id)
		"vouchers": return Vouchers.by_id(id)
		"bosses": return Bosses.by_id(id)
	return {}


func _check_catalog(label: String, list: Array, required: Array) -> void:
	_check(not list.is_empty(), "catalog %s: non-empty" % label)
	var seen: Dictionary = {}
	var dupes: Array = []
	var missing: Array = []
	var lookup_ok: bool = true
	for entry in list:
		var id: String = str(entry.get("id", ""))
		if id == "" or seen.has(id):
			dupes.append(id)
		seen[id] = true
		for key in required:
			if not entry.has(key) or (entry[key] is String and entry[key] == ""):
				missing.append("%s.%s" % [id, key])
		if _lookup(label, id).is_empty():
			lookup_ok = false
	_check(dupes.is_empty(), "catalog %s: unique non-empty ids" % label, str(dupes))
	_check(missing.is_empty(), "catalog %s: required keys present" % label, str(missing))
	_check(lookup_ok, "catalog %s: by_id resolves every entry" % label)


# Catalog ids with no handler reference outside their catalog file, each with its
# reason; a listed id that DOES have a handler fails (stale entry).
const NO_HANDLER_ALLOWLIST: Dictionary = {
}

const HANDLER_SOURCES: Array = [
	"res://scripts/Board.gd", "res://scripts/BoardConsumables.gd", "res://scripts/RunData.gd",
	"res://scripts/Main.gd", "res://scripts/Shop.gd",
	"res://scripts/BoardScorer.gd", "res://scripts/JokerHud.gd", "res://scripts/RoundIntro.gd",
]


# Names of consts in a catalog file whose string value equals `value`.
func _consts_for(catalog_src: String, value: String) -> Array:
	var out: Array = []
	for line in catalog_src.split("\n"):
		var s: String = line.strip_edges()
		if s.begins_with("const ") and s.ends_with("\"" + value + "\""):
			out.append(s.get_slice(":", 0).substr(6).strip_edges())
	return out


func _test_handlers() -> void:
	var haystack: String = ""
	for p in HANDLER_SOURCES:
		haystack += FileAccess.get_file_as_string(p) + "\n"
	_check(haystack.length() > 10000, "handlers: source files readable")
	var sets: Array = [
		["jokers", Jokers.catalog(), "res://scripts/Jokers.gd"],
		["items", Items.catalog(), "res://scripts/Items.gd"],
		["vouchers", Vouchers.catalog(), "res://scripts/Vouchers.gd"],
		["bosses", Bosses.catalog(), "res://scripts/Bosses.gd"],
	]
	for set in sets:
		var src: String = FileAccess.get_file_as_string(set[2])
		var missing: Array = []
		for entry in set[1]:
			var id: String = entry.id
			var keys: Array = ["\"" + id + "\""]
			if entry.has("effect"):
				keys.append("\"" + str(entry.effect) + "\"")
			for k in keys.duplicate():
				for c in _consts_for(src, k.trim_prefix("\"").trim_suffix("\"")):
					keys.append(c)
			var found: bool = false
			for k in keys:
				if haystack.contains(k):
					found = true
					break
			var allowed: bool = NO_HANDLER_ALLOWLIST.has(id)
			if allowed:
				_check(not found, "handlers: allowlisted %s '%s' really has no handler" % [set[0], id], "now handled; remove from NO_HANDLER_ALLOWLIST")
			elif not found:
				missing.append(id)
		_check(missing.is_empty(), "handlers: every %s entry has a handler" % set[0], str(missing))


func _test_catalogs() -> void:
	_test_handlers()
	var base: Array = ["id", "name", "description", "cost", "category", "effect"]
	_check_catalog("jokers", Jokers.catalog(), base + ["rarity"])
	_check_catalog("items", Items.catalog(), base + ["rarity"])
	_check_catalog("vouchers", Vouchers.catalog(), base)
	_check_catalog("bosses", Bosses.catalog(), ["id", "name", "description"])
	var all_colors: bool = true
	for t in range(6):
		if Items.shape_multiplier_id_for_type(t) == "":
			all_colors = false
	_check(all_colors, "catalog items: shape boost for every tile color")


# --- #168 colorblind accessibility: every candy type has its own shape ------

# Colour alone must never be the only difference between candy types: each type
# keeps a distinct shape name and HUD icon, a distinct colour and a
# distinct outline on the board.
func _test_candy_shapes_distinct() -> void:
	var names: Dictionary = {}
	var icons: Dictionary = {}
	for t in range(6):
		names[GameUI.shape_name(t)] = true
		icons[GameUI.shape_icon_path(t)] = true
	_check(names.size() == 6 and not names.has("candy"), "candy shapes: six distinct shape names")
	_check(icons.size() == 6 and not icons.has("") and _all_files_exist(icons.keys()), "candy shapes: six distinct HUD icons that exist")
	var colors_ok: bool = Tile.COLORS.size() == 6
	for i in range(Tile.COLORS.size()):
		for j in range(i + 1, Tile.COLORS.size()):
			var a: Color = Tile.COLORS[i]
			var b: Color = Tile.COLORS[j]
			if absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b) < 0.3:
				colors_ok = false
	_check(colors_ok, "candy shapes: six clearly different colours")
	# Colour is not the only difference: overlay any two outlines and a good part
	# of them must not overlap.
	var worst: float = 1.0
	for i in range(6):
		for j in range(i + 1, 6):
			worst = minf(worst, _outline_difference(CandyArt.outline(i), CandyArt.outline(j)))
	_check(worst > 0.10, "candy shapes: six clearly different outlines", "closest pair differs by %.2f" % worst)


# Share of the combined area that only one of the two outlines covers.
func _outline_difference(a: PackedVector2Array, b: PackedVector2Array) -> float:
	var both: float = 0.0
	for p in Geometry2D.intersect_polygons(a, b):
		both += _polygon_area(p)
	var total: float = _polygon_area(a) + _polygon_area(b) - both
	return 1.0 - both / total


func _polygon_area(p: PackedVector2Array) -> float:
	var sum: float = 0.0
	for i in range(p.size()):
		sum += p[i].cross(p[(i + 1) % p.size()])
	return absf(sum) * 0.5


# --- #365 glossy candies -----------------------------------------------------

# Colour blindness as RGB matrices in linear light (Machado et al. 2009, full
# strength).
const CVD: Dictionary = {
	"normal": [Vector3(1, 0, 0), Vector3(0, 1, 0), Vector3(0, 0, 1)],
	"protanopia": [Vector3(0.152286, 1.052583, -0.204868), Vector3(0.114503, 0.786281, 0.099216), Vector3(-0.003882, -0.048116, 1.051998)],
	"deuteranopia": [Vector3(0.367322, 0.860646, -0.227968), Vector3(0.280085, 0.672501, 0.047413), Vector3(-0.011820, 0.042940, 0.968881)],
	"tritanopia": [Vector3(1.255528, -0.076749, -0.178779), Vector3(-0.078411, 0.930809, 0.147602), Vector3(0.004733, 0.691367, 0.303900)],
}

func _lab_as_seen(c: Color, vision: String) -> Vector3:
	var l: Color = c.srgb_to_linear()
	var rgb := Vector3(l.r, l.g, l.b)
	var m: Array = CVD[vision]
	var v := Vector3(clampf(m[0].dot(rgb), 0, 1), clampf(m[1].dot(rgb), 0, 1), clampf(m[2].dot(rgb), 0, 1))
	var xyz := Vector3(v.dot(Vector3(0.4124, 0.3576, 0.1805)) / 0.9505, v.dot(Vector3(0.2126, 0.7152, 0.0722)), v.dot(Vector3(0.0193, 0.1192, 0.9505)) / 1.089)
	for i in range(3):
		xyz[i] = pow(xyz[i], 1.0 / 3.0) if xyz[i] > 0.008856 else 7.787 * xyz[i] + 16.0 / 116.0
	return Vector3(116.0 * xyz.y - 16.0, 500.0 * (xyz.x - xyz.y), 200.0 * (xyz.y - xyz.z))


func _palette_worst(colors: Array, vision: String) -> float:
	var worst: float = INF
	for i in range(colors.size()):
		for j in range(i + 1, colors.size()):
			worst = minf(worst, _lab_as_seen(colors[i], vision).distance_to(_lab_as_seen(colors[j], vision)))
	return worst


# A tile runs every frame only while something on it moves (#471).
func _test_tile_still_and_moving() -> void:
	var t := Tile.new()
	_check(not t.is_processing(), "tile motion: a plain candy stands still")
	t.set_bomb(true, 3)
	_check(not t.is_processing(), "tile motion: a calm bomb stands still")
	t.tick_bomb()
	_check(t.is_processing(), "tile motion: a bomb moves once its timer is 2")
	t.set_bomb(true, 5)
	_check(not t.is_processing(), "tile motion: a bomb given a new, longer timer stands still again")
	t.set_selected(true)
	_check(t.is_processing(), "tile motion: a selected calm bomb moves")
	t.set_selected(false)
	_check(not t.is_processing(), "tile motion: and stops when it is let go")
	t.set_bomb(false)
	t.set_shiny(true)
	_check(t.is_processing(), "tile motion: a shiny candy moves")
	t.set_stone(true, 2)
	_check(not t.is_processing(), "tile motion: a stone stands still")
	t.free()


func _test_candy_palette() -> void:
	for vision in CVD:
		var worst: float = _palette_worst(Tile.COLORS, vision)
		_check(worst >= 15.0, "candy palette: every pair stays apart (%s)" % vision, "closest pair %.1f" % worst)
	# The check has teeth: a brighter lime next to the old orange fails it.
	_check(_palette_worst([Color("f2991a"), Color("7ed321")], "deuteranopia") < 10.0, "candy palette: the check catches a lime that reads as orange")
	for t in range(6):
		var c: Color = Tile.COLORS[t]
		_check(GameUI.shape_color_hex(t) == "#" + c.to_html(false), "candy palette: HUD text colour matches the board (%s)" % GameUI.shape_name(t))
		var svg: String = FileAccess.get_file_as_string(GameUI.shape_icon_path(t)).replace("\r\n", "\n")
		_check(svg == CandyArt.icon_svg(t, c), "candy palette: the HUD icon is up to date (%s)" % GameUI.shape_name(t), "run tools/gen_candy_icons.gd")
		for well in ["well_top", "well_bottom"]:
			for mood in AeroStyle.MOODS:
				_check(_contrast(c, Color(AeroStyle.color(well, mood), 1.0)) >= 1.5, "candy palette: %s shows on the %s %s" % [GameUI.shape_name(t), mood, well])
	_check(GameUI.shape_color_hex(-1) == "#ffffff" and GameUI.shape_color_hex(6) == "#ffffff", "candy palette: unknown types stay white")


func _all_files_exist(paths: Array) -> bool:
	for p in paths:
		if not FileAccess.file_exists(p) and not ResourceLoader.exists(p):
			return false
	return true


# --- #82 content fixes -------------------------------------------------------

func _test_content_fixes() -> void:
	for id in ["bomb_diffuser", "antidote", "blackout_buster", "jelly_solvent", "cotton_spinner"]:
		_check(Items.by_id(id).is_empty(), "82: %s removed from item catalog" % id)
		_check(RunData.REMOVED_CONSUMABLE_REFUNDS.has(id), "82: %s has a refund entry" % id)
	_check(not Vouchers.by_id("lucky_spawn").is_empty(), "82: lucky_spawn still in voucher catalog")
	var offered: bool = false
	for v in Vouchers.available([]):
		if v.id == "lucky_spawn":
			offered = true
	_check(not offered, "82: lucky_spawn not in the offer pool")

	var v2: Dictionary = {"save_version": 2, "gold": 10,
		"consumables": ["antidote", "cherry_pick", "jelly_solvent"],
		"ante_voucher_id": "lucky_spawn", "purchased_vouchers": []}
	var m: Dictionary = RunData._migrate_save(v2)
	_check(m["consumables"] == ["cherry_pick"] and m["gold"] == 95, "82 migrate: removed consumables stripped and refunded", str(m))
	_check(m["save_version"] == 8 and not m.has("ante_voucher_id"), "82 migrate: stamped v8, unpurchased lucky_spawn offer erased")
	_check(v2["consumables"].size() == 3 and v2["gold"] == 10, "82 migrate: input not mutated")
	_check(_same(RunData._migrate_save(m), m), "82 migrate: idempotent on v3")
	# Buffer joker -> Buffer item (#248).
	var v4: Dictionary = {"save_version": 4, "joker_slots": ["buffer", "reckless", "buffer"],
		"joker_modifiers": {"buffer": {"is_negative": false}}, "permanent_items": ["easy_money"], "buffer_used": 1}
	var m4: Dictionary = RunData._migrate_save(v4)
	_check(m4["joker_slots"] == ["reckless"] and m4["permanent_items"] == ["easy_money", "buffer", "buffer"] and not m4["joker_modifiers"].has("buffer") and not m4.has("buffer_used"), "248 migrate: Buffer jokers become Buffer items", str(m4))
	_check(m4["save_version"] == 8 and _same(RunData._migrate_save(m4), m4) and v4["joker_slots"].size() == 3, "248 migrate: stamped v8, idempotent, input not mutated")
	_check(RunData._migrate_save({"save_version": 4, "joker_slots": ["reckless"]})["joker_slots"] == ["reckless"], "248 migrate: saves without Buffer unchanged")
	_check(RunData._migrate_save({"save_version": 4, "joker_slots": ["buffer"], "polished_joker_id": "buffer"})["polished_joker_id"] == "", "248 migrate: stale polished Buffer id cleared")
	_check(Jokers.by_id("buffer").is_empty() and not Items.by_id("buffer").is_empty(), "248: Buffer is an item, not a joker")
	var saved_perm: Array = RunData.permanent_items.duplicate()
	RunData.permanent_items = []
	_check(is_equal_approx(RunData.buffer_chance(), 0.0), "248: no Buffer = 0% free swap chance")
	RunData.permanent_items = ["buffer"]
	_check(is_equal_approx(RunData.buffer_chance(), RunData.BUFFER_CHANCE_PER_COPY), "248: one Buffer = per-copy chance")
	RunData.permanent_items = ["buffer", "buffer", "buffer"]
	_check(is_equal_approx(RunData.buffer_chance(), 3.0 * RunData.BUFFER_CHANCE_PER_COPY), "248: Buffer copies stack")
	RunData.permanent_items = ["buffer", "buffer", "buffer", "buffer", "buffer", "buffer", "buffer", "buffer", "buffer", "buffer"]
	_check(is_equal_approx(RunData.buffer_chance(), RunData.BUFFER_CHANCE_CAP), "248: Buffer chance is capped")
	# Buffer must not stack with Free Lookahead / Quick Hands refunds (net +1 swap).
	var buf_board: Board = Board.new()
	var stacked: int = 0
	var rolled: int = 0
	for _i in range(200):
		if buf_board._buffer_saves_swap(true):
			stacked += 1
		if buf_board._buffer_saves_swap(false):
			rolled += 1
	_check(stacked == 0, "248: Buffer never rolls when Free Lookahead/Quick Hands already refunded the swap")
	_check(rolled > 0, "248: Buffer still rolls when no other refund fired")
	buf_board.free()
	RunData.permanent_items = saved_perm
	var kept: Dictionary = RunData._migrate_save({"save_version": 2, "ante_voucher_id": "lucky_spawn", "purchased_vouchers": ["lucky_spawn"]})
	_check(kept["ante_voucher_id"] == "lucky_spawn" and kept["purchased_vouchers"] == ["lucky_spawn"], "82 migrate: purchased lucky_spawn stays")
	var bare: Dictionary = RunData._migrate_save({"save_version": 2, "scene": "shop"})
	_check(not bare.has("gold") and not bare.has("consumables"), "82 migrate: absent keys stay absent")

	# Match Mulligan merged into Sticky Candy (#83 C1).
	var v3: Dictionary = {"save_version": 3, "consumables": ["match_mulligan", "sticky_candy"], "mulligan_armed": true}
	var m3: Dictionary = RunData._migrate_save(v3)
	_check(m3["consumables"] == ["sticky_candy", "sticky_candy"], "83 migrate: match_mulligan becomes sticky_candy", str(m3))
	_check(m3.get("sticky_candy_armed", false) == true and not m3.has("mulligan_armed"), "83 migrate: mulligan_armed folds into sticky_candy_armed")
	_check(m3["save_version"] == 8 and _same(RunData._migrate_save(m3), m3), "83 migrate: stamped v8 and idempotent")
	_check(v3["consumables"][0] == "match_mulligan", "83 migrate: input not mutated")
	var m3b: Dictionary = RunData._migrate_save({"save_version": 3, "consumables": ["sticky_candy"], "mulligan_armed": false, "sticky_candy_armed": true})
	_check(m3b["sticky_candy_armed"] == true and not m3b.has("mulligan_armed"), "83 migrate: existing sticky_candy_armed kept")
	_check(Items.by_id("match_mulligan").is_empty() and not Items.by_id("sticky_candy").is_empty(), "83 catalog: match_mulligan removed, sticky_candy kept")

	# Gravity Flip spin (#83 C2): down -> right -> up -> left -> down.
	var gd: String = "down"
	var seq: Array = []
	for _i in range(5):
		gd = Board.next_spin_direction(gd)
		seq.append(gd)
	_check(seq == ["right", "up", "left", "down", "right"], "83 gravity flip: spin order", str(seq))
	_check(Board.next_spin_direction("down") == "right", "83 gravity flip: first step equals the old single flip")
	for d in Board.GRAVITY_DIRECTIONS:
		_check(Board.GRAVITY_SPIN_NEXT.has(d), "83 gravity flip: spin covers %s" % d)

	# Joker Polish (#82 D).
	for jid in RunData.POLISH_EXCLUDED:
		_check(not Jokers.by_id(jid).is_empty(), "82 polish: excluded id '%s' exists in joker catalog" % jid)
	_check(not RunData.can_polish("freeze_frame"), "82 polish: freeze_frame excluded")
	for jid in ["row_clearer", "column_clearer", "full_cross", "area_bomb", "demolisher", "color_sweep", "color_bomb", "void", "gravity_flip"]:
		_check(RunData.can_polish(jid) and str(Jokers.by_id(jid).get("polish_text", "")) != "", "82 polish: '%s' polishable with polish_text" % jid)
	_check(EffectShapes.adjacent_index(7, 8) == 6 and EffectShapes.adjacent_index(0, 8) == 1 and EffectShapes.adjacent_index(3, 8) == 4, "82 shapes: adjacent_index")
	_check(EffectShapes.row(3).size() == 8 and EffectShapes.column(0).size() == 8 and EffectShapes.row(8).is_empty(), "82 shapes: row/column lengths")
	_check(EffectShapes.row(3)[5] == Vector2i(5, 3) and EffectShapes.column(2)[4] == Vector2i(2, 4), "82 shapes: row/column cells")
	_check(EffectShapes.area(Vector2i(3, 3), 1).size() == 9 and EffectShapes.area(Vector2i(3, 3), 2).size() == 25, "82 shapes: area 3x3 / 5x5")
	_check(EffectShapes.area(Vector2i(0, 0), 1).size() == 4, "82 shapes: area clipped at the corner")
	_check(EffectShapes.diamond_arms(Vector2i(3, 3), 2).size() == 4 and EffectShapes.diamond_arms(Vector2i(0, 0), 2).size() == 2, "82 shapes: diamond_arms count (clipped at the corner)")
	_check(EffectShapes.clipped_manhattan(Vector2i(3, 3), 3, 4).size() == 37, "82 shapes: clipped_manhattan(3,4) = 37 cells")
	_check(EffectShapes.clipped_manhattan(Vector2i(0, 3), 3, 4).size() < 37, "82 shapes: clipped_manhattan fewer at an edge")
	_check(EffectShapes.clipped_manhattan(Vector2i(3, 3), 3, 4).has(Vector2i(6, 3)) and not EffectShapes.clipped_manhattan(Vector2i(3, 3), 3, 4).has(Vector2i(6, 6)), "82 shapes: clipped_manhattan trims corners")


# --- RunData save/load round trip -------------------------------------------

# Non-default value for a field, chosen by type. Overrides cover fields that
# load_game() validates (joker ids, per-color dictionaries, ...).
func _sentinel(field: String, current):
	match field:
		"joker_slots":
			return [Jokers.catalog()[0].id, Jokers.catalog()[1].id]
		"joker_colors":
			return [3, 5]
		"joker_modifiers":
			return {Jokers.catalog()[0].id: "negative"}
		"win_state":
			return {
				"collect_color": {"progress": 4, "target": 8, "color": 3},
				"cascade_chain": {"progress": 3, "target": 9},
				"rainbow": {"target": 5, "counts": {0: 1, 1: 2, 2: 3, 3: 4, 4: 5, 5: 6}},
			}
		"ante_voucher_id":
			return Vouchers.catalog()[0].id
		"ante_boss_id":
			return Bosses.catalog()[0].id
		"_shop_state":
			return {"offer_ids": ["a", "b"], "offer_modifiers": [], "reroll_count": 4}
		"upgrade_counts":
			return {Upgrades.catalog()[0].id: 3}   # load drops unknown ids
		"color_starter_copies":
			return [1, 0, 2, 0, 0, 3]
		"challenge_offers":
			return [{"type": RunData.WIN_COLLECT_COLOR, "color": 4}, {"type": RunData.WIN_JELLY, "color": -1}]
	match typeof(current):
		TYPE_INT:
			return 7 if current != 7 else 8
		TYPE_BOOL:
			return not current
		TYPE_FLOAT:
			return 1.75
		TYPE_STRING:
			return "sentinel_" + field
		TYPE_ARRAY:
			return ["sentinel_a", "sentinel_b"]
		TYPE_DICTIONARY:
			return {"sentinel": 1}
	return null


func _test_save_roundtrip() -> void:
	# Never clobber a real dev save: it is on disk before the first write.
	if not _back_up_save(RunData.SAVE_PATH):
		_check(false, "save: the real save is backed up first")
		return

	var fields: Array = []
	for p in RunData.get_script().get_script_property_list():
		if (p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0:
			fields.append(p.name)
	_check(fields.size() > 40, "save: reflected RunData fields (%d)" % fields.size())

	var baseline: Dictionary = {}
	for f in fields:
		baseline[f] = _copy(RunData.get(f))

	var sentinels: Dictionary = {}
	for f in fields:
		var s = _sentinel(f, baseline[f])
		if s == null:
			_check(false, "save: sentinel for %s" % f, "unsupported type %d" % typeof(baseline[f]))
			continue
		sentinels[f] = s
		RunData.set(f, _copy(s))
	RunData.save_game("main", {"probe": 1})

	# Wipe to defaults, then load.
	for f in fields:
		RunData.set(f, _copy(baseline[f]))
	var scene: String = RunData.load_game()
	_check(scene == "main", "save: load_game returns scene hint")

	var unsaved: Array = []
	for f in sentinels.keys():
		var got = RunData.get(f)
		var same: bool = _same(got, sentinels[f])
		if UNSAVED_ALLOWLIST.has(f):
			_check(not same, "save: allowlisted '%s' really is unsaved" % f, "now persisted; remove from UNSAVED_ALLOWLIST")
		else:
			_check(same, "save: field '%s' round-trips" % f, "sent %s got %s" % [str(sentinels[f]), str(got)])
			if not same:
				unsaved.append(f)
	_check(RunData.get_saved_round_state().get("probe", 0) == 1, "save: round_state blob round-trips")
	if not unsaved.is_empty():
		print("UNSAVED FIELDS (persist in RunData.save_game/load_game): " + str(unsaved))

	# Old save that still owns a removed consumable (color_sense, #92): loads
	# without crashing, drops it from inventory, refunds 15g.
	RunData.consumables = ["color_sense", "score_burst", "color_sense"]
	RunData.gold = 100
	RunData.save_game("main")
	# Re-stamp the file as version 2 so the v2 -> v3 migration step runs on load.
	var old_file: FileAccess = FileAccess.open(RunData.SAVE_PATH, FileAccess.READ)
	var old_save: Dictionary = JSON.parse_string(old_file.get_as_text())
	old_file.close()
	old_save["save_version"] = 2
	old_file = FileAccess.open(RunData.SAVE_PATH, FileAccess.WRITE)
	old_file.store_string(JSON.stringify(old_save))
	old_file.close()
	RunData.consumables = []
	RunData.gold = 0
	RunData.load_game()
	_check(RunData.consumables == ["score_burst"], "save: removed color_sense consumable dropped on load", str(RunData.consumables))
	_check(RunData.gold == 130, "save: removed color_sense refunded 15g each", str(RunData.gold))
	_test_save_migration()
	_test_printed_color_saves()
	_test_color_starter_saves()
	_test_ante_round_saves()
	_test_garden_save()
	_test_challenge_offer_saves()
	_test_round_stats()  # saves/loads: must run while the real save is backed up
	_test_win_state_migration()
	_restore_save(RunData.SAVE_PATH)


# Version-0 (no save_version) dicts upgrade; unknown keys are ignored. Runs
# inside _test_save_roundtrip so the dev's real save is already backed up.
func _test_save_migration() -> void:
	var legacy: Dictionary = {
		"scene": "shop", "gold": 42, "round_number": 4,
		"joker_slots": ["free_swap"], "joker_modifiers": {"free_swap": "negative"},
		"rainbow_color_counts": {"0": 3, "5": 9},
		"ante_boss_id": Bosses.catalog()[0].id,
		"ante_voucher_id": Vouchers.catalog()[0].id,
		"totally_unknown_key": {"x": 1}, "another_extra": 5,
	}
	var migrated: Dictionary = RunData._migrate_save(legacy)
	_check(not legacy.has("save_version"), "migrate: input dict not mutated")
	_check(migrated.get("save_version", -1) == RunData.SAVE_VERSION, "migrate: v0 stamped with current version")
	_check(migrated["joker_slots"] == ["reckless"], "migrate: free_swap renamed to reckless")
	_check(legacy["joker_slots"] == ["free_swap"], "migrate: original joker_slots untouched")
	_check(RunData._migrate_save(migrated) == migrated, "migrate: idempotent on current version")

	var fw: FileAccess = FileAccess.open(RunData.SAVE_PATH, FileAccess.WRITE)
	fw.store_string(JSON.stringify(legacy))
	fw.close()
	RunData.joker_slots = []
	RunData.joker_modifiers = {}
	var scene: String = RunData.load_game()
	_check(scene == "shop", "migrate: v0 file loads with extra keys")
	_check(RunData.gold == 42 and RunData.round_number == 4, "migrate: v0 scalar fields load")
	_check(RunData.joker_slots == ["reckless"], "migrate: v0 file joker renamed on load")
	_check(RunData.win_state.get("rainbow", {}).get("counts", {}).get(5, 0) == 9 and RunData.win_state["rainbow"]["counts"].get(0, 0) == 3, "migrate: JSON string keys become int keys")
	_check(RunData.ante_boss_id == Bosses.catalog()[0].id, "migrate: saved boss not re-rolled")
	_check(RunData.get("totally_unknown_key") == null, "migrate: unknown keys ignored")
	# Present-but-empty voucher/boss must NOT be re-rolled (only absent keys backfill).
	legacy["ante_boss_id"] = ""
	legacy["ante_voucher_id"] = ""
	fw = FileAccess.open(RunData.SAVE_PATH, FileAccess.WRITE)
	fw.store_string(JSON.stringify(legacy))
	fw.close()
	RunData.load_game()
	_check(RunData.ante_boss_id == "" and RunData.ante_voucher_id == "", "migrate: empty boss/voucher present in save not re-rolled")
	legacy.erase("ante_boss_id")
	legacy.erase("ante_voucher_id")
	fw = FileAccess.open(RunData.SAVE_PATH, FileAccess.WRITE)
	fw.store_string(JSON.stringify(legacy))
	fw.close()
	RunData.load_game()
	_check(RunData.ante_boss_id != "" and RunData.ante_voucher_id != "", "migrate: missing boss/voucher keys are backfilled")

	# free_swap rename also applies to joker_modifiers.
	var mm: Dictionary = RunData._migrate_save({"joker_slots": ["free_swap"], "joker_modifiers": {"free_swap": "negative"}})
	_check(mm["joker_modifiers"] == {"reckless": "negative"}, "migrate: joker_modifiers key renamed too")

	# Minimal dict: every missing field gets its default / type zero, never "0".
	fw = FileAccess.open(RunData.SAVE_PATH, FileAccess.WRITE)
	# next_ante_boss_id is the pre-#93 Crystal Ball field: an old save carrying it must still load.
	fw.store_string(JSON.stringify({"scene": "main", "ante_boss_id": "x", "ante_voucher_id": "x", "next_ante_boss_id": "x"}))
	fw.close()
	for f in RunData.SAVED_FIELDS:
		RunData.set(f, _sentinel(f, RunData.get(f)))
	RunData.load_game()
	for f in RunData.SAVED_FIELDS:
		if f == "ante_boss_id" or f == "ante_voucher_id":
			continue
		var got = RunData.get(f)
		var want
		if RunData.SAVE_DEFAULTS.has(f):
			want = RunData.SAVE_DEFAULTS[f]
		elif RunData.SAVE_MIN_VALUES.has(f):
			want = RunData.SAVE_MIN_VALUES[f]
		else:
			match typeof(got):
				TYPE_STRING: want = ""
				TYPE_INT: want = 0
				TYPE_BOOL: want = false
				TYPE_ARRAY: want = []
				_: want = {}
		_check(_same(got, want), "minimal save: '%s' defaults correctly" % f, "got %s want %s" % [str(got), str(want)])


# Runs inside _test_save_roundtrip (it calls save_game/load_game, so the dev real save must be backed up).
func _test_round_stats() -> void:
	var st: Dictionary = RunData.stats_new()
	RunData.stats_add(st, "cascades")
	RunData.stats_add(st, "cascades", 2)
	RunData.stats_max(st, "big_pop", 9)
	RunData.stats_max(st, "big_pop", 5)
	RunData.stats_color(st, "colors", 2, 4)
	RunData.stats_color(st, "colors", 2, 1)
	RunData.stats_color(st, "colors", 9, 7)  # out of range ignored
	_check(st["cascades"] == 3, "stats: add accumulates")
	_check(st["big_pop"] == 9, "stats: max keeps the largest")
	_check(st["colors"] == [0, 0, 5, 0, 0, 0], "stats: per-colour accumulates, bad colour ignored")
	var partial: Dictionary = {}
	RunData.stats_add(partial, "long")
	RunData.stats_color(partial, "color_waves", 1)
	_check(partial["long"] == 1 and partial["color_waves"][1] == 1 and partial["color_waves"].size() == 6, "stats: missing keys tolerated")

	var rs: Dictionary = {}
	for i in range(30):
		RunData.stats_roll(rs, {"round": i + 1}, 24)
	_check(rs["hist"].size() == 24 and rs["hist"][0]["round"] == 7 and rs["hist"][23]["round"] == 30, "stats: roll-over keeps only the last 24")
	_check(rs["cur"] == {}, "stats: roll clears current")

	var saved_rs: Dictionary = RunData.round_stats
	var saved_wc: String = RunData.win_condition_type
	var saved_round: int = RunData.round_number
	RunData.round_stats = {}
	RunData.round_number = 5
	RunData.win_condition_type = RunData.WIN_SCORE
	RunData.stat_begin_round()
	RunData.stat_add("supers", 2)
	RunData.stat_finish_round(true)
	var rec: Dictionary = RunData.round_stats["hist"][0]
	_check(RunData.round_stats["hist"].size() == 1 and rec["won"] == true and rec["round"] == 5 and rec["supers"] == 2, "stats: finish stamps and rolls a record")
	var line: String = RunData.round_stats_summary(3)
	_check(line.begins_with("R5 ") and line.contains("sup2") and line.to_ascii_buffer().size() == line.length(), "stats: summary is one ASCII line")

	# Save round trip with real-shaped stats (JSON turns ints into floats).
	RunData.save_game()
	var before: String = RunData.round_stats_summary(3)
	RunData.round_stats = {}
	RunData.load_game()
	_check(RunData.round_stats_summary(3) == before and before != "(none)", "stats: real-shaped round_stats survives save/load")
	RunData.round_stats = saved_rs
	RunData.win_condition_type = saved_wc
	RunData.round_number = saved_round


func _copy(v):
	if v is Array or v is Dictionary:
		return v.duplicate(true)
	return v


# Deep equality (dict/array aware).
# Printed colors in the save (#135): v5 -> v6, and bad values. Runs inside
# _test_save_roundtrip so the dev's real save is already backed up.
func _test_printed_color_saves() -> void:
	var v5: Dictionary = {"save_version": 5, "joker_slots": ["penny", "paint"], "paint_color": 2}
	var m: Dictionary = RunData._migrate_save(v5)
	_check(m["save_version"] == 8 and m.get("joker_colors") == [-1, 2] and not m.has("paint_color"), "printed color migrate: Paint keeps its run color, others are left to roll", str(m))
	_check(v5["paint_color"] == 2 and not v5.has("joker_colors"), "printed color migrate: input not mutated")
	_check(_same(RunData._migrate_save(m), m), "printed color migrate: a second run changes nothing")
	var buffered: Dictionary = RunData._migrate_save({"save_version": 4, "joker_slots": ["buffer", "paint", "buffer", "penny"], "paint_color": 4})
	_check(buffered["joker_slots"] == ["paint", "penny"] and buffered["joker_colors"] == [4, -1], "printed color migrate: colors line up after the Buffer jokers leave", str(buffered))
	var none: Dictionary = RunData._migrate_save({"save_version": 5, "paint_color": 1})
	_check(not none.has("joker_slots") and not none.has("joker_colors") and not none.has("paint_color"), "printed color migrate: no slots, no colors key")
	var v6: Dictionary = {"save_version": 6, "joker_slots": ["paint"], "joker_colors": [5]}
	var now: Dictionary = v6.duplicate(true)
	now["save_version"] = 8
	_check(_same(RunData._migrate_save(v6), now), "printed color migrate: only the version of a v6 save changes")

	_load_save_dict(v5)
	_check(RunData.joker_slots == ["penny", "paint"] and RunData.joker_color_at(1) == 2 and _is_printed(RunData.joker_color_at(0)) and RunData.joker_colors.size() == 2, "printed color load: a v5 file keeps Paint's color and rolls the rest", str(RunData.joker_colors))
	_load_save_dict({"save_version": 6, "joker_slots": ["penny", "not_a_joker", "paint"], "joker_colors": [1, 2, 3]})
	_check(RunData.joker_slots == ["penny", "paint"] and RunData.joker_colors == [1, 3], "printed color load: dropping an unknown joker drops its color", str(RunData.joker_colors))
	_load_save_dict({"save_version": 6, "joker_slots": ["penny", "penny", "penny", "penny", "penny"], "joker_colors": [2.0, "3", null, 9]})
	var bad: Array = RunData.joker_colors
	_check(bad.size() == 5 and bad.all(func(c) -> bool: return typeof(c) == TYPE_INT and _is_printed(c)) and bad[0] == 2, "printed color load: float, string, null, 9 and a short list all become 0..5", str(bad))
	_load_save_dict({"save_version": 6, "joker_slots": ["penny"], "joker_colors": [4, 1, 1]})
	_check(RunData.joker_colors == [4], "printed color load: extra colors are cut", str(RunData.joker_colors))
	_load_save_dict({"save_version": 6, "joker_slots": ["penny"], "joker_colors": "red"})
	_check(RunData.joker_colors.size() == 1 and _is_printed(RunData.joker_colors[0]), "printed color load: a non-array is rolled")


func _load_save_dict(data: Dictionary) -> String:
	var f: FileAccess = FileAccess.open(RunData.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()
	return RunData.load_game()


# Version 6 saves under the ante rounds of #342. Runs inside _test_save_roundtrip
# so the dev's real save is already backed up.
func _test_ante_round_saves() -> void:
	var boss: String = Bosses.catalog()[0].id
	var clicked: Dictionary = {
		"save_version": 6, "scene": "round_intro", "round_number": 4, "ante_boss_id": boss, "ante_voucher_id": "",
		"pending_win_condition": "collect_color", "pending_win_condition_color": 2,
		"pending_challenge_type": "jelly", "pending_challenge_tier": 2, "pending_challenge_color": 3,
	}
	var scene: String = _load_save_dict(clicked)
	_check(scene == "main", "ante saves: an intro saved for round 1 continues in the round", scene)
	var left: Array = [RunData.pending_win_condition, RunData.pending_win_condition_color,
			RunData.pending_challenge_type, RunData.pending_challenge_tier, RunData.pending_challenge_color]
	_check(left == ["", -1, "", 0, -1], "ante saves: that round starts with nothing pending", str(left))

	var round_two: Dictionary = clicked.duplicate(true)
	round_two["round_number"] = 5
	scene = _load_save_dict(round_two)
	_check(scene == "round_intro", "ante saves: an intro saved for round 2 stays an intro", scene)
	_check(RunData.pending_challenge_type == "jelly", "ante saves: that intro keeps what was pending", RunData.pending_challenge_type)
	_check(RunData.next_scene_hint() == "round_intro", "ante saves: round 2 opens the intro", RunData.next_scene_hint())
	RunData.round_number = 4
	_check(RunData.next_scene_hint() == "main", "ante saves: round 1 goes to the board", RunData.next_scene_hint())

	scene = _load_save_dict({
		"save_version": 6, "scene": "main", "round_number": 4, "ante_boss_id": boss, "ante_voucher_id": "",
		"challenge_type": "jelly", "challenge_tier": 2, "win_state": {"jelly": {"progress": 5, "target": 17}},
	})
	var kept: Array = [scene, RunData.challenge_type, RunData.challenge_tier,
			RunData.win_target("jelly"), RunData.win_progress("jelly")]
	_check(kept == ["main", "jelly", 2, 17, 5], "ante saves: a round 1 challenge in progress is kept", str(kept))

	# Repeat picks no longer raise anything: 21 and 30 are the zero-pick targets.
	_load_save_dict({
		"save_version": 6, "scene": "shop", "round_number": 5, "ante_boss_id": boss, "ante_voucher_id": "",
		"win_condition_picks": {"collect_color": 3}, "current_round_chosen_type": "collect_color",
	})
	var targets: Array = [RunData.round_number, RunData.compute_target_for(RunData.WIN_COLLECT_COLOR),
			RunData.challenge_full_target(RunData.WIN_COLLECT_COLOR)]
	_check(targets == [5, 21, 30], "ante saves: a save with repeat picks loads with first-pick targets", str(targets))
	_check(RunData.get("win_condition_picks") == null, "ante saves: the pick counts are gone")

	_load_save_dict({"save_version": 6, "ante_boss_id": boss, "ante_voucher_id": "steady_hand", "purchased_vouchers": []})
	_check(RunData.ante_voucher_id != "steady_hand" and RunData.ante_voucher_id != "",
			"ante saves: an unbought Steady Hand offer becomes another voucher", RunData.ante_voucher_id)
	_check(RunData.voucher_rolled_on_load, "ante saves: the Shop is told to save the new voucher")
	# Bought this ante (#343): the gold comes back, and so does the ante's voucher offer.
	for version in [6, 7]:
		_load_save_dict({"save_version": version, "gold": 40, "ante_boss_id": boss, "ante_voucher_id": "steady_hand", "purchased_vouchers": ["steady_hand"]})
		_check(RunData.purchased_vouchers == [] and RunData.gold == 215, "ante saves: a v%d Steady Hand is refunded" % version, "%s, %d" % [RunData.purchased_vouchers, RunData.gold])
		_check(not Vouchers.by_id(RunData.ante_voucher_id).is_empty() and RunData.voucher_rolled_on_load,
				"ante saves: ... and another voucher is on offer (v%d)" % version, RunData.ante_voucher_id)
	RunData.save_game("shop")
	RunData.load_game()
	_check(RunData.gold == 215, "ante saves: saving and loading again refunds nothing more", str(RunData.gold))


# The challenge cards survive quitting on the intro (#142). Runs inside
# _test_save_roundtrip, like the test above.
func _test_challenge_offer_saves() -> void:
	var save: Dictionary = {
		"save_version": 7, "scene": "round_intro", "round_number": 2, "ante_boss_id": Bosses.catalog()[0].id, "ante_voucher_id": "",
		"purchased_vouchers": [Vouchers.VOUCHER_FORESIGHT_PERMIT], "challenge_offers": [{"type": RunData.WIN_COLLECT_COLOR, "color": 3.0}], "challenge_rerolled": true,
	}
	_load_save_dict(save)
	_check(not RunData.ensure_challenge_offers() and RunData.challenge_offers == [{"type": RunData.WIN_COLLECT_COLOR, "color": 3}],
			"challenge saves: continuing shows the same card", str(RunData.challenge_offers))
	_check(not RunData.can_reroll_challenge(), "challenge saves: a used reroll stays used")
	# A save from before #142, and ones with nonsense in them, draw new cards.
	for raw in [null, "jelly", [7], [{"type": RunData.WIN_SCORE}], [{"type": "gone"}], [{"type": RunData.WIN_COLLECT_COLOR, "color": 9}], [{"type": RunData.WIN_COLLECT_COLOR, "color": "red"}]]:
		save["challenge_offers"] = raw
		_load_save_dict(save)
		_check(RunData.challenge_offers.is_empty() and RunData.ensure_challenge_offers() and RunData.challenge_offers.size() == 1,
				"challenge saves: %s draws a new card" % str(raw), str(RunData.challenge_offers))

	# The real screen writes them itself: quit after the first draw, and after a
	# reroll, then continue from the file.
	for vouchers in [[Vouchers.VOUCHER_FORESIGHT_PERMIT], [Vouchers.VOUCHER_FORESIGHT_PERMIT, Vouchers.VOUCHER_BRANCHING_PATH]]:
		save.erase("challenge_offers")
		save["challenge_rerolled"] = false
		save["purchased_vouchers"] = vouchers
		_load_save_dict(save)
		var intro: Node = load("res://scenes/RoundIntro.tscn").instantiate()
		intro._ready()   # the suite runs before the tree is live
		var shown: Array = _quit_and_continue()
		_check(shown.size() == vouchers.size() and RunData.challenge_offers == shown and RunData.can_reroll_challenge(),
				"challenge saves: quitting on the intro keeps its %d card(s)" % vouchers.size(), "%s, then %s" % [shown, RunData.challenge_offers])
		intro._reroll_btn.pressed.emit()
		var rerolled: Array = _quit_and_continue()
		_check(rerolled != shown and RunData.challenge_offers == rerolled and not RunData.can_reroll_challenge(),
				"challenge saves: quitting after a reroll keeps the new card(s) and the reroll used", "%s, then %s" % [rerolled, RunData.challenge_offers])
		intro.free()


# Forgets the challenge cards in memory and loads the save. Returns the cards
# that were on show.
func _quit_and_continue() -> Array:
	var shown: Array = _copy(RunData.challenge_offers)
	RunData.challenge_offers = []
	RunData.challenge_rerolled = false
	RunData.load_game()
	return shown


func _same(a, b) -> bool:
	if a is Dictionary and b is Dictionary:
		if a.size() != b.size():
			return false
		for k in b.keys():
			if not a.has(k) or not _same(a[k], b[k]):
				return false
		return true
	if a is Array and b is Array:
		if a.size() != b.size():
			return false
		for i in range(a.size()):
			if not _same(a[i], b[i]):
				return false
		return true
	return a == b


# --- Idle hint (#92) ---------------------------------------------------------

func _test_idle_hint() -> void:
	RunData.blackout_color = -1
	# Two available swaps: (2,0)<->(2,1) makes a 5-run; (2,4)<->(2,5) makes a 3-run.
	var g: Array = _grid(["00.00", "..0", "", "", "11.", "..1"])
	var before: Array = []
	for x in range(8):
		for y in range(8):
			before.append(g[x][y])
	var best: Dictionary = BoardMatcher.find_best_swap(g)
	_check(not best.is_empty(), "hint: finds a swap")
	_check(best.get("size", 0) == 5, "hint: prefers the largest match", str(best.get("size", 0)))
	var pair: Array = [best.get("a"), best.get("b")]
	pair.sort()
	_check(pair == [Vector2i(2, 0), Vector2i(2, 1)], "hint: swap cells are the 5-run swap", str(pair))
	_check(best.get("cells", {}).has(Vector2i(0, 0)) and best.get("cells", {}).has(Vector2i(4, 0)), "hint: cells include the whole match")
	var restored: bool = true
	var i: int = 0
	for x in range(8):
		for y in range(8):
			if g[x][y] != before[i]:
				restored = false
			i += 1
	_check(restored, "hint: grid left unmodified")

	# No swap available: a pattern with no adjacent swap producing a match.
	var empty_grid: Array = []
	for x in range(8):
		var col: Array = []
		for y in range(8):
			var t: Tile = Tile.new()
			_tiles.append(t)
			t.type = (x + y) % 2 + 3 * ((x / 2 + y / 2) % 2)
			col.append(t)
		empty_grid.append(col)
	_check(BoardMatcher.find_best_swap(empty_grid).is_empty(), "hint: empty result when no swap matches")

	# Catalog: Color Sense is gone; removed-id migration is pure and correct.
	_check(Items.by_id("color_sense").is_empty(), "hint: color_sense not in item catalog")
	var mig: Dictionary = RunData.strip_removed_consumables(["color_sense", "cherry_pick", "color_sense"])
	_check(mig["consumables"] == ["cherry_pick"] and mig["refund"] == 30, "hint: strip_removed_consumables drops + refunds", str(mig))

	# Settings toggle persists (test file only, never the real settings.cfg).
	var test_path: String = "user://settings_test_tmp.cfg"
	var real_path: String = Settings.path
	Settings.path = test_path
	Settings.clear_cache()
	_check(Settings.idle_hint_enabled(), "hint: setting defaults to on")
	Settings.set_idle_hint_enabled(false)
	Settings.clear_cache()
	_check(not Settings.idle_hint_enabled(), "hint: setting persists across reload")
	DirAccess.remove_absolute(test_path)
	Settings.path = real_path
	Settings.clear_cache()


# --- Single-match highlight (#147) -------------------------------------------

func _test_single_match_highlight() -> void:
	RunData.blackout_color = -1
	var test_path: String = "user://settings_test_tmp.cfg"
	var real_path: String = Settings.path
	Settings.path = test_path
	Settings.clear_cache()

	# Build a board with exactly one available swap by tweaking a no-swap pattern.
	var one_grid: Array = []
	for x in range(8):
		var col: Array = []
		for y in range(8):
			var t: Tile = Tile.new()
			_tiles.append(t)
			t.type = (x + y) % 2 + 3 * ((x / 2 + y / 2) % 2)
			col.append(t)
		one_grid.append(col)
	_check(BoardMatcher.find_only_swap(one_grid).is_empty(), "single: no swaps -> empty")
	var found: bool = false
	for x in range(8):
		for y in range(8):
			if found:
				break
			var orig: int = one_grid[x][y].type
			for ty in range(6):
				one_grid[x][y].type = ty
				if not BoardMatcher.find_only_swap(one_grid).is_empty():
					found = true
					break
				one_grid[x][y].type = orig
	_check(found, "single: constructed a one-swap board")

	var board: Board = Board.new()
	board.grid = one_grid
	board._tick_idle_hint(0.016)
	_check(not board._color_sense_cells.is_empty(), "single: one swap highlights immediately (no idle timer)")
	board._clear_idle_hint()
	Settings.set_idle_hint_enabled(false)
	board._tick_idle_hint(0.016)
	_check(board._color_sense_cells.is_empty(), "single: hint toggle off suppresses it")
	Settings.set_idle_hint_enabled(true)

	# Two available swaps: no immediate highlight.
	var two: Array = _grid(["00.00", "..0", "", "", "11.", "..1"])
	_check(BoardMatcher.find_only_swap(two).is_empty(), "single: 2+ swaps -> empty")
	var board2: Board = Board.new()
	board2.grid = two
	board2._tick_idle_hint(0.016)
	_check(board2._color_sense_cells.is_empty(), "single: 2+ swaps does not highlight immediately")
	board.free()
	board2.free()

	# #230: disable() clears a shown highlight (the _input early return no longer would).
	var board3: Board = Board.new()
	board3.grid = one_grid
	board3._tick_idle_hint(0.016)
	_check(not board3._color_sense_cells.is_empty() and board3._single_hint_active, "disable: highlight shown before disable")
	board3.disable()
	_check(board3._color_sense_cells.is_empty() and not board3._single_hint_active, "disable: clears hint highlight")
	board3.free()

	# Spark Touch (#149): a lone matching swap is not the only move while a Spark
	# Touch move exists, so it is not highlighted as the only one. Runs last: it
	# turns a corner candy into a super on the shared grid.
	RunData.joker_slots = ["spark_touch"]
	(one_grid[7][7] as Tile).mark_super(BoardMatcher.SHAPE_4, [])
	_check(not BoardMatcher.find_only_swap(one_grid).is_empty(), "single+touch: the lone matching swap still exists")
	var touch_board: Board = Board.new()
	touch_board.grid = one_grid
	_check(not touch_board._spark_touch_move().is_empty(), "single+touch: a Spark Touch move exists")
	touch_board._tick_idle_hint(0.016)
	_check(touch_board._color_sense_cells.is_empty() and not touch_board._single_hint_active,
		"single+touch: the lone matching swap is not highlighted as the only move")
	RunData.joker_slots = []
	touch_board.free()

	DirAccess.remove_absolute(test_path)
	Settings.path = real_path
	Settings.clear_cache()


# --- Swap search against the match finder (#461) -------------------------------

# Every swap the player can make that leaves a match, found the slow way: do the
# swap, run the match finder, undo it. In the hint's order (x, then y, right
# before down), so the first of equals is the same swap.
func _full_swap_search(grid: Array) -> Array:
	var hits: Array = []
	for x in range(grid.size()):
		for y in range(grid[0].size()):
			for d in [Vector2i(1, 0), Vector2i(0, 1)]:
				var b: Vector2i = Vector2i(x, y) + d
				if b.x >= grid.size() or b.y >= grid[0].size():
					continue
				var ta = grid[x][y]
				var tb = grid[b.x][b.y]
				if ta == null or tb == null or Board._is_unswappable(ta) or Board._is_unswappable(tb):
					continue
				grid[x][y] = tb
				grid[b.x][b.y] = ta
				var size: int = BoardMatcher.find_all_matches(grid).size()
				grid[x][y] = ta
				grid[b.x][b.y] = tb
				if size > 0:
					hits.append({"a": Vector2i(x, y), "b": b, "size": size})
	return hits


# A settled board (no finished match) that often has no move, or only one: the
# no-swap pattern with some candies changed at random and some specials mixed in.
func _random_search_grid(rng: RandomNumberGenerator, side: int) -> Array:
	while true:
		var grid: Array = []
		var made: Array = []
		for x in range(side):
			var col: Array = []
			for y in range(side):
				var t: Tile = Tile.new()
				made.append(t)
				t.type = (x + y) % 2 + 3 * ((x / 2 + y / 2) % 2)
				if rng.randf() < 0.12:
					t.type = rng.randi() % 6
				var roll: float = rng.randf()
				if roll < 0.06:
					t.is_wildcard = true
				elif roll < 0.12:
					t.is_bomb = true
				elif roll < 0.15:
					t.is_cotton_candy = true
				elif roll < 0.18:
					t.is_stone = true
				elif roll < 0.24:
					t.freeze_left = 3   # matches, but can't be moved
				col.append(t)
			grid.append(col)
		if BoardMatcher.find_all_matches(grid).is_empty():
			_tiles.append_array(made)
			return grid
		for t in made:
			t.free()
	return []


func _test_swap_search() -> void:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 461
	var wrong_move: int = 0
	var wrong_best: int = 0
	var wrong_only: int = 0
	var none: int = 0
	var one: int = 0
	for i in range(400):
		RunData.blackout_color = rng.randi() % 6 if i % 2 == 0 else -1
		var g: Array = _random_search_grid(rng, 8 if i % 10 == 0 else 5)
		var hits: Array = _full_swap_search(g)
		none += int(hits.is_empty())
		one += int(hits.size() == 1)
		if BoardMatcher.has_valid_move(g) == hits.is_empty():
			wrong_move += 1
		var best: Dictionary = {}
		for h in hits:
			if best.is_empty() or h.size > best.size:
				best = h
		if not _same_swap(BoardMatcher.find_best_swap(g), best):
			wrong_best += 1
		if not _same_swap(BoardMatcher.find_only_swap(g), hits[0] if hits.size() == 1 else {}):
			wrong_only += 1
	RunData.blackout_color = -1
	_check(none >= 40 and one >= 40, "swap search: the random boards cover no move and one move", "%d / %d" % [none, one])
	_check(wrong_move == 0, "swap search: has_valid_move agrees with the match finder", "%d of 400 wrong" % wrong_move)
	_check(wrong_best == 0, "swap search: find_best_swap picks the full search's swap", "%d of 400 wrong" % wrong_best)
	_check(wrong_only == 0, "swap search: find_only_swap agrees with the full search", "%d of 400 wrong" % wrong_only)

	var w: int = BoardMatcher.WILD_COLOR
	_check(BoardMatcher._type_in_square([[w, w], [w, 3]], 0, 0), "swap search: three wildcards and a candy are a square")
	_check(not BoardMatcher._type_in_square([[w, w], [w, w]], 0, 0), "swap search: four wildcards are not")
	_check(not BoardMatcher._type_in_square([[w, 2], [w, 3]], 0, 0), "swap search: two colors are not a square")

	# A click on an unchanged board searches nothing; a board that was busy is searched again.
	var board: Board = Board.new()
	board.grid = _grid(["00.00", "..0", "", "", "11.", "..1"])
	board._tick_idle_hint(0.016)
	var click: InputEventMouseButton = InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	board._idle_seconds = 5.0
	board._input(click)
	_check(board._idle_seconds == 0.0, "swap search: a click restarts the idle timer")
	_check(board._single_hint_checked, "swap search: a click on an unchanged board does not search again")
	board.busy = true
	board._tick_idle_hint(0.016)
	_check(not board._single_hint_checked, "swap search: a board that was busy is searched again")
	board.busy = false
	board._tick_idle_hint(0.016)
	board._place_starting_super(BoardMatcher.SHAPE_4)
	_check(not board._single_hint_checked, "swap search: a super placed on a still board is searched for")
	board.free()


func _same_swap(found: Dictionary, wanted: Dictionary) -> bool:
	if found.is_empty() or wanted.is_empty():
		return found.is_empty() and wanted.is_empty()
	return found.a == wanted.a and found.b == wanted.b and found.size == wanted.size


# --- Aero theme foundation (#364) -------------------------------------------

func _test_aero_theme() -> void:
	for token in AeroStyle.TOKENS:
		_check(AeroStyle.TOKENS[token].size() == AeroStyle.MOODS.size(), "aero: %s has a value for every mood" % token)
	_check(AeroStyle.color("ink", AeroStyle.DAY) != AeroStyle.color("ink", AeroStyle.NIGHT), "aero: day and night differ")

	AeroTheme.set_mood(AeroStyle.NIGHT)   # autoloads are not ready yet in this harness
	var theme: Theme = ThemeDB.get_project_theme()
	_check(theme != null and theme.resource_path == "res://assets/theme/aero_theme.tres", "aero: project theme is loaded")
	var bases: Dictionary = {
		"PrimaryButton": "Button", "SecondaryButton": "Button", "QuietButton": "Button",
		"GlassPanelContainer": "PanelContainer", "GlassText": "RichTextLabel",
		"SheetPanelContainer": "PanelContainer", "GlassToggle": "CheckButton",
		"SheetPanel": "Panel", "HudPanel": "Panel", "WellPanel": "Panel", "BannerText": "RichTextLabel",
		"GoalText": "RichTextLabel", "HudGold": "Label", "HudButton": "Button", "BuyButton": "Button", "BareButton": "Button",
		"ScreenTitle": "Label", "HudTitle": "Label", "HudValue": "Label", "GlassLabel": "Label",
		"SoftLabel": "Label", "SmallButton": "Button", "StripPanel": "Panel", "StripLabel": "Label", "SheetLine": "HSeparator",
		"AeroField": "LineEdit", "AeroTextBox": "TextEdit", "AeroSpin": "SpinBox", "AeroOption": "OptionButton", "AeroMenu": "PopupMenu", "AeroCheck": "CheckBox", "AeroScroll": "VScrollBar",
	}
	for v in bases:
		_check(theme.get_type_variation_base(v) == bases[v], "aero: variation %s is registered" % v)
	for t in ["Label", "Button", "Panel", "PanelContainer", "CheckButton", "LineEdit", "TextEdit", "OptionButton", "PopupMenu", "CheckBox"]:
		_check(theme.get_color_list(t).is_empty() and theme.get_stylebox_list(t).is_empty(), "aero: plain %s keeps its look" % t)

	# (The live switch on screen is the scenario runner's theme_live check: this
	# harness runs before the tree does.)
	AeroTheme.set_mood("dusk")
	_check(AeroTheme.mood == AeroStyle.DAY, "aero: unknown mood falls back to day")

	# Button text is readable on every part of the gel (WCAG AA, 4.5:1).
	var kinds: Dictionary = AeroStyle.GEL.duplicate()
	kinds["disabled"] = AeroStyle.GEL_DISABLED
	for kind in kinds:
		var worst: float = 99.0
		for stop in kinds[kind].stops:
			for state in (["normal"] if kind == "disabled" else ["normal", "hover", "pressed"]):
				worst = minf(worst, _contrast(kinds[kind].text, AeroStyle._state_color(stop, state)))
		_check(worst >= 4.5, "aero: %s text contrast" % kind, "%.2f" % worst)

	# The 9-slice source: clear corners, solid middle.
	var img: Image = AeroStyle.gel_box("PrimaryButton", "normal").texture.get_image()
	_check(img.get_pixel(0, 0).a == 0.0 and img.get_pixel(32, 32).a == 1.0, "aero: gel texture is a rounded shape")

	# Bold must stay bold: with only a default font it silently is not.
	var normal: Font = theme.get_font("normal_font", "RichTextLabel")
	var bold: Font = theme.get_font("bold_font", "RichTextLabel")
	_check(bold.get_string_size("Negative", 0, -1, 32).x > normal.get_string_size("Negative", 0, -1, 32).x, "aero: bold text is bolder")

	# Every character the game's texts may use (printable Latin-1 plus the dashes,
	# bullet and minus already on the web build) can be drawn.
	var missing: String = ""
	for code in range(0x20, 0x100):
		if (code < 0x7F or code > 0xA0) and not normal.has_char(code):
			missing += char(code)
	for ch in "\u2014\u2013\u2022\u2212":
		if not normal.has_char(ch.unicode_at(0)):
			missing += ch
	_check(missing == "", "aero: the font covers Latin-1", missing)


# The gold coin that replaces the word "gold" after an amount (#392).
func _test_coin() -> void:
	var theme: Theme = ThemeDB.get_project_theme()
	var fonts: Dictionary = {"default": theme.default_font}
	for item in ["normal_font", "bold_font", "italics_font", "bold_italics_font"]:
		fonts[item] = theme.get_font(item, "RichTextLabel")
	var missing: Array = []
	for key in fonts:
		var font: Font = fonts[key]
		for size in [11, 12, 14, 16, 24, 32, 48]:
			if not font.has_char(CoinGlyph.CHAR.unicode_at(0)) or font.get_string_size(CoinGlyph.CHAR, 0, -1, size).x < size * 0.6:
				missing.append("%s at %d" % [key, size])
	_check(missing.is_empty(), "coin: every theme font draws the coin at every size", str(missing))
	_check(CoinGlyph.amount(45) == "45" + CoinGlyph.CHAR, "coin: an amount is the number and the coin")
	var tall: Font = theme.default_font
	_check(tall.get_string_size("45" + CoinGlyph.CHAR, 0, -1, 32).y == tall.get_string_size("45", 0, -1, 32).y, "coin: a coin does not make its line taller")

	# No player-facing text goes back to "<number> gold", "<number>g" or "$<number>".
	# Debug tools, logs and feedback text keep the word.
	var dev_only: Array = ["DebugMenu.gd", "DebugMenu.tscn", "FeedbackOverlay.gd", "PlaytestBoot.gd", "Scenarios.gd"]
	var literal := RegEx.create_from_string("\"(?:[^\"\\\\]|\\\\.)*\"")
	var worded := RegEx.create_from_string("(?i)(\\d|%[ds])\\s*(bonus )?(g|gold)\\b|\\bgold: *[%\\d]|\\$[%\\d]")
	var bad: Array = []
	var scanned: int = 0
	for dir in ["res://scripts", "res://scenes"]:
		for file in DirAccess.get_files_at(dir):
			if dev_only.has(file) or not (file.ends_with(".gd") or file.ends_with(".tscn")):
				continue
			var lines: PackedStringArray = FileAccess.get_file_as_string(dir.path_join(file)).split("\n")
			for i in range(lines.size()):
				var line: String = lines[i].strip_edges()
				if line.begins_with("#") or line.begins_with("print") or line.begins_with("push_"):
					continue
				for found in literal.search_all(line):
					scanned += 1
					if worded.search(found.get_string()) != null:
						bad.append("%s:%d %s" % [file, i + 1, found.get_string()])
	_check(scanned > 500 and bad.is_empty(), "coin: no amount is written with the word gold", "%d literals, %s" % [scanned, bad])


# The Glossary (#529): every word a card uses has an entry, and the text renders on web.
# A new mechanic with its own word goes in this list.
func _test_glossary() -> void:
	var terms: Array = [
		"Base points", "Multiplier (mult)", "Wave", "Cascade", "Cascade depth", "Shape multiplier", "Sweet Spot",
		"Super candy", "Wildcard", "Charged candy", "Glass candy", "Virus", "Frozen candy", "Shiny", "Seed",
		"Stone", "Slam", "Crush", "Ore", "Cotton candy", "Jelly", "Bomb",
		"3-in-a-row", "4-in-a-row, 5+, Intersection (T/L/+), Square (2x2)", "Long match",
		"Ante", "Boss round", "Swap", "Banked swap", "Challenge", "Bronze / Silver / Gold", "Defuse zone",
		"Gold", "Interest", "Reroll", "Voucher", "Negative joker", "Second copy",
		"Upgrades row", "Stacks", "Upgrade requirements",
		"Printed color", "Copies", "Joker Polish", "Relay", "Hot cells", "Worn cells",
		"Mult Lock", "Score Mirror", "Echo", "First Strike", "Compound Sweetness",
	]
	var text: String = GameUI.glossary_text()
	var missing: Array = terms.filter(func(t: String) -> bool: return not text.contains("\n[b]%s[/b]: " % t))
	_check(missing.is_empty(), "glossary: every term has an entry", str(missing))
	var outside: Array = []
	for ch in text:
		if ch.unicode_at(0) > 0xFF and ch != CoinGlyph.CHAR:
			outside.append("U+%04X" % ch.unicode_at(0))
	_check(outside.is_empty(), "glossary: the text is Latin-1 plus the coin", str(outside))
	_check(not text.contains("%d") and not text.contains("%s"), "glossary: every number is filled in")
	var printed: String = text.get_slice("\n[b]Printed color[/b]: ", 1).get_slice("\n", 0)
	_check(printed.contains("Color Starter"), "glossary: Printed color covers the Color Starter card (#485)", printed)
	var untagged: String = text.replace("[b]", "").replace("[/b]", "")
	_check(not untagged.contains("["), "glossary: nothing but the headings reads as a tag")


# The backdrop (#366): text on it stays readable, and nothing it does touches the
# game's own random numbers.
func _test_aero_backdrop() -> void:
	for mood in AeroStyle.MOODS:
		var ink: Color = AeroStyle.color("ink", mood)
		for token in ["sky_top", "sky_mid", "sky_low", "sky_horizon", "hill_far_top", "hill_far_low", "hill_near_top", "hill_near_low", "sheet_top", "sheet_bottom"]:
			_check(_contrast(ink, AeroStyle.color(token, mood)) >= 4.5, "aero: %s text on %s" % [mood, token], "%.2f" % _contrast(ink, AeroStyle.color(token, mood)))
		for token in ["sheet_top", "sheet_bottom"]:
			_check(AeroStyle.color(token, mood).a == 1.0, "aero: a modal's sheet is solid (%s)" % mood)

	# Form fields and strips (#378): typed text, hints and selected text are readable,
	# and a field's outline shows on the sheet.
	for mood in AeroStyle.MOODS:
		for pair in [["ink", "field"], ["ink_soft", "field"], ["ink", "field_select"], ["accent_green", "sheet_top"], ["accent_orange", "sheet_bottom"], ["ink_soft", "sheet_bottom"]]:
			var ratio: float = _contrast(AeroStyle.color(pair[0], mood), AeroStyle.color(pair[1], mood))
			_check(ratio >= 4.5, "aero: %s %s on %s" % [mood, pair[0], pair[1]], "%.2f" % ratio)
		for under in ["field", "sheet_top", "sheet_bottom"]:
			var line: float = _contrast(AeroStyle.color("field_line", mood), AeroStyle.color(under, mood))
			_check(line >= 3.0, "aero: %s field outline on %s" % [mood, under], "%.2f" % line)
		var dot: float = _contrast(AeroStyle.color("rec_dot", mood), AeroStyle.color("sheet_top", mood))
		_check(dot >= 3.0, "aero: %s recording dot on its strip" % mood, "%.2f" % dot)

	# The round's HUD text (#367): every text colour on the HUD panel, over every
	# part of the backdrop, and on a solid sheet.
	for mood in AeroStyle.MOODS:
		for token in ["ink", "ink_soft", "gold_text", "accent_pink", "accent_blue", "accent_green", "accent_red", "accent_orange", "accent_violet"]:
			var c: Color = AeroStyle.color(token, mood)
			var worst: float = 99.0
			for sky_token in ["sky_top", "sky_mid", "sky_low", "sky_horizon", "hill_far_top", "hill_far_low", "hill_near_top", "hill_near_low", "water_top", "water_low"]:
				for panel in ["hud_top", "hud_bottom"]:
					worst = minf(worst, _contrast(c, AeroStyle.color(sky_token, mood).blend(AeroStyle.color(panel, mood))))
			for sheet in ["sheet_top", "sheet_bottom"]:
				worst = minf(worst, _contrast(c, AeroStyle.color(sheet, mood)))
			_check(worst >= 4.5, "aero: %s %s is readable on the HUD" % [mood, token], "%.2f" % worst)
	# Outlines that show what the mouse is on (3:1 is the target for lines).
	for mood in AeroStyle.MOODS:
		for token in [JokerHud.HOVER_TOKEN, JokerHud.TARGET_TOKEN]:
			for sheet in ["sheet_top", "sheet_bottom"]:
				_check(_contrast(AeroStyle.color(token, mood), AeroStyle.color(sheet, mood)) >= 3.0, "aero: %s joker outline %s shows on %s" % [mood, token, sheet])
		_check(_contrast(AeroStyle.color("well_hover", mood), Color(AeroStyle.color("well_bottom", mood), 1.0)) >= 3.0, "aero: %s colour picker outline shows" % mood)
	_check(AeroStyle.tint("[color=accent_red]a[/color] [color=#123456]b[/color]", AeroStyle.DAY) == "[color=#9c1010]a[/color] [color=#123456]b[/color]", "aero: tint fills in token names only")
	# Every rarity's name uses a text colour checked above, never the pale rim colour.
	for rarity in ["common", "uncommon", "rare", "legendary"]:
		_check(AeroStyle.rarity_ink(rarity) in ["ink_soft", "accent_blue", "gold_text", "accent_red"], "aero: %s has a readable text colour" % rarity)
	_check(AeroStyle.card_box("rare", true, AeroStyle.DAY).texture != AeroStyle.card_box("rare", false, AeroStyle.DAY).texture, "aero: a Negative card has its own rim")
	# Panels keep their pictures by name (#473): a shared name would show one panel's
	# look on another, and a lost one would draw the picture again on every call.
	var looks: Dictionary = {}
	var redrawn: int = 0
	for mood in AeroStyle.MOODS:
		var twice: Array = []
		for i in range(2):
			var boxes: Array = [AeroStyle.glass_box(mood), AeroStyle.sheet_box(mood), AeroStyle.hud_box(mood), AeroStyle.well_box(mood)]
			for rarity in ["", "common", "uncommon", "rare", "legendary", "upgrade"]:
				boxes.append(AeroStyle.card_box(rarity, false, mood))
			boxes.append(AeroStyle.card_box("rare", true, mood))
			twice.append(boxes)
		for i in range(twice[0].size()):
			looks[twice[0][i].texture.get_image().get_data()] = true
			redrawn += int(twice[0][i].texture != twice[1][i].texture)
	_check(looks.size() == 22, "aero: every panel has its own look in each mood", "%d of 22" % looks.size())
	_check(redrawn == 0, "aero: a panel's picture is drawn once", "%d drawn again" % redrawn)
	var bare: Array = []
	for kind in ["PrimaryButton", "SecondaryButton", "QuietButton", "HudButton", "BuyButton", "BareButton", "SmallButton", "GlassToggle", "AeroOption", "AeroMenu", "AeroCheck"]:
		for item in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			if not ThemeDB.get_project_theme().has_color(item, kind):
				bare.append("%s %s" % [kind, item])
	_check(bare.is_empty(), "aero: a button's text has a colour in every state", str(bare))
	var hinted := RichTextLabel.new()
	hinted.bbcode_enabled = true
	hinted.text = GameUI.hint("every candy's \"color\"", "Re-shuffle")
	_check(hinted.get_parsed_text() == "Re-shuffle", "hint: quotes and apostrophes don't break the tag", hinted.get_parsed_text())
	hinted.free()

	seed(7)
	var want: int = randi()
	seed(7)
	var sky := AeroBackdrop.new()
	for i in range(600):   # through a few dolphin leaps (#425)
		sky.dolphins.advance(0.05)
	_check(randi() == want, "backdrop: leaves the game's random numbers alone")
	randomize()   # later tests must not run on this fixed sequence
	_check(sky.layer < 0, "backdrop: draws behind the screen")
	var ok: bool = true
	for b in sky._bubbles:
		for t in [0.0, 13.0, 500.0]:
			var y: float = AeroBackdrop.bubble_position(b, t).y
			ok = ok and y >= -b.r - 0.01 and y <= AeroBackdrop.SIZE.y + b.r + 0.01
		ok = ok and AeroBackdrop.bubble_position(b, 1.0).y != AeroBackdrop.bubble_position(b, 2.0).y
	_check(ok, "backdrop: bubbles move and always come back into view")
	sky.free()

	# An old hidden copy of the menu lived in the scene file; the sky would show it.
	var menu: Node = load("res://scenes/StartMenu.tscn").instantiate()
	_check(menu.get_child_count() == 0, "title: the scene file adds nothing under the menu")
	menu.free()


# Sun flare and bokeh (#424): the same every time, clear of the middle where
# titles and panels sit, and drawn without moving anything that was already there.
func _test_sun_flare() -> void:
	var sky := AeroBackdrop.new()
	var again := AeroBackdrop.new()
	_check(sky._bokeh.size() >= 8 and sky._rays.size() >= 6, "flare: the sun has bokeh and rays", "%d bokeh, %d rays" % [sky._bokeh.size(), sky._rays.size()])
	_check(sky._bokeh == again._bokeh and sky._rays == again._rays, "flare: the same bokeh and rays every time")
	var circles: Array = sky._bokeh.duplicate()
	for g in AeroBackdrop.GHOSTS:
		circles.append({"pos": AeroBackdrop.ghost_position(g), "r": g.r})
	var in_text: Array = circles.filter(func(c: Dictionary) -> bool: return AeroBackdrop.STAR_FREE.grow(c.r).has_point(c.pos))
	_check(in_text.is_empty(), "flare: no circle reaches the titles and panels", str(in_text))
	var crossing: Array = []
	for ray in sky._rays:
		var tip: Vector2 = AeroBackdrop.SUN + Vector2.from_angle(ray.angle) * ray.length
		if AeroBackdrop.STAR_FREE.has_point(tip) or ray.length <= 130.0:   # and it shows past the sun's glow
			crossing.append(tip)
	_check(crossing.is_empty(), "flare: rays show past the glow and stop short of the middle", str(crossing))
	# Values from before #424: the new shapes take no numbers from the older ones.
	_check(sky._stars.size() == 76 and sky._stars[0].pos.is_equal_approx(Vector2(334.5563, 491.4143))
			and sky._stars[-1].pos.is_equal_approx(Vector2(459.0158, 59.24369))
			and is_equal_approx(sky._bubbles[0].x, 83.0286679949079)
			and sky._fireflies[-1].home.is_equal_approx(Vector2(1253.531, 676.4412)),
			"flare: stars, bubbles and fireflies are where they were")
	sky.free()
	again.free()


# The dolphin in the bay (#425): it leaps in the water either side of the board,
# never over it, and Reduce motion stops the leaps.
func _test_bay_dolphins() -> void:
	var board := Rect2(352, 112, 576, 576)
	var rng := RandomNumberGenerator.new()
	rng.seed = 1
	var near: Array = []
	var sides: Dictionary = {}
	var at_line: bool = true
	for i in range(200):
		var leap: Dictionary = AeroDolphins.make_leap(rng)
		for k in range(51):
			var at: Vector2 = AeroDolphins.leap_position(leap, lerpf(-AeroDolphins.LEAD, 1.0 + AeroDolphins.LEAD, k / 50.0))
			if board.grow(50.0).has_point(at) or at.x < 0.0 or at.x > 1280.0:
				near.append(at)
		sides[leap.from < 640.0] = true
		at_line = at_line and is_equal_approx(AeroDolphins.leap_position(leap, 0.0).y, AeroDolphins.LINE) \
				and is_equal_approx(AeroDolphins.leap_position(leap, 1.0).y, AeroDolphins.LINE) \
				and AeroDolphins.leap_position(leap, 0.5).y < AeroDolphins.LINE - 50.0
	_check(near.is_empty(), "dolphin: a leap never comes near the board", str(near.slice(0, 4)))
	_check(sides.size() == 2, "dolphin: it leaps on both sides of the board")
	_check(at_line, "dolphin: a leap starts and ends at the water line and rises above it")

	var real_path: String = Settings.path
	Settings.path = "user://dolphin_test_tmp.cfg"
	DirAccess.remove_absolute(Settings.path)
	Settings.clear_cache()
	var sea := AeroDolphins.new()
	var starts: Array = []
	var was: bool = false
	for i in range(2400):   # two minutes, a twentieth of a second at a time
		sea.advance(0.05)
		if sea.visible and not was:
			starts.append(i * 0.05)
		was = sea.visible
	var gaps: Array = []
	for i in range(1, starts.size()):
		gaps.append(starts[i] - starts[i - 1])
	_check(starts.size() >= 8 and starts[0] < 5.0, "dolphin: the first leap comes soon", str(starts))
	_check(gaps.all(func(g: float) -> bool: return g > 5.8 and g < 14.2), "dolphin: then one now and then", str(gaps))
	for i in range(2400):
		if sea.visible:
			break
		sea.advance(0.05)
	_check(sea.visible, "dolphin: a leap is in the air")
	Settings.set_reduce_motion(true)
	sea.advance(0.05)
	_check(not sea.visible, "dolphin: Reduce motion switched on mid-leap clears it")
	var drawn: bool = false
	for i in range(2400):
		sea.advance(0.05)
		drawn = drawn or sea.visible
	_check(not drawn, "dolphin: Reduce motion draws no leap")
	sea.free()
	DirAccess.remove_absolute(Settings.path)
	Settings.path = real_path
	Settings.clear_cache()


func _contrast(a: Color, b: Color) -> float:
	var la: float = a.srgb_to_linear().get_luminance() + 0.05
	var lb: float = b.srgb_to_linear().get_luminance() + 0.05
	return maxf(la, lb) / minf(la, lb)


# Every joker name fits its slot in the theme's font. (Card descriptions need a
# laid-out label: the scenario runner's text_fit check.)
func _test_aero_text_fit() -> void:
	var font: Font = ThemeDB.get_project_theme().default_font
	var wide: Array = []
	for j in Jokers.catalog():
		for word in str(j.name).split(" ", false):
			if font.get_string_size(word, 0, -1, Jokers.slot_font_size_for(j.name)).x > 56.0:
				wide.append(j.name)
	_check(wide.is_empty(), "text fit: every joker name fits its slot", str(wide))


# Sound effects level (#426): On / Quiet / Off under its own key.
func _test_sfx_setting() -> void:
	var real_path: String = Settings.path
	Settings.path = "user://sfx_test_tmp.cfg"
	DirAccess.remove_absolute(Settings.path)
	Settings.clear_cache()
	_check(Settings.sfx_level() == Settings.SFX_ON, "sfx: on by default")
	Settings.set_idle_hint_enabled(false)
	for level in [Settings.SFX_QUIET, Settings.SFX_OFF, Settings.SFX_ON]:
		Settings.set_sfx_level(level)
		Settings.clear_cache()
		_check(Settings.sfx_level() == level and not Settings.idle_hint_enabled(),
				"sfx: '%s' is saved next to the other settings" % level)
	Settings.set_sfx_level(Settings.SFX_OFF)
	Settings.set_sfx_level("loud")
	Settings.clear_cache()
	_check(Settings.sfx_level() == Settings.SFX_ON, "sfx: an unknown value is on")
	var cfg := ConfigFile.new()
	cfg.load(Settings.path)
	cfg.set_value("sound", "sfx", 7)
	cfg.save(Settings.path)
	Settings.clear_cache()
	_check(Settings.sfx_level() == Settings.SFX_ON, "sfx: a bad value in the file is on")

	var page: Control = load("res://scripts/SettingsScreen.gd").new()
	page._ready()
	var option: OptionButton = page.sfx_option
	_check(option != null and option.item_count == 3 and option.get_item_text(option.selected) == "On",
			"sfx: the Settings row starts on the saved level")
	option.item_selected.emit(2)
	Settings.clear_cache()
	_check(Settings.sfx_level() == Settings.SFX_OFF, "sfx: picking Off in Settings saves it")
	page.free()

	DirAccess.remove_absolute(Settings.path)
	Settings.path = real_path
	Settings.clear_cache()


# Every sound is made by Sfx itself: it exists, is short, and is not silent.
func _test_sfx_streams() -> void:
	var lengths: Array = []
	for kind in ["plip", "pop", "clink", "chime"]:
		var stream: AudioStreamWAV = Sfx.stream(kind)
		_check(stream != null and stream.format == AudioStreamWAV.FORMAT_16_BITS, "sfx: %s has a 16-bit stream" % kind)
		if stream == null:
			continue
		var peak: int = 0
		for i in range(0, stream.data.size() - 1, 2):
			peak = maxi(peak, absi(stream.data.decode_s16(i)))
		_check(peak > 3000 and peak < 24000, "sfx: %s is soft but not silent" % kind, str(peak))
		var seconds: float = stream.data.size() / 2.0 / stream.mix_rate
		_check(seconds > 0.05 and seconds < 1.0, "sfx: %s is short" % kind, str(seconds))
		lengths.append(seconds)
		_check(Sfx.stream(kind) == stream, "sfx: %s is built once" % kind)
	_check(lengths.size() == 4 and lengths.all(func(v: float) -> bool: return lengths.count(v) == 1), "sfx: four different sounds", str(lengths))
	_check(Sfx.chime_pitch(1) == 1.0, "sfx: the first follow-on wave chimes at the base note")
	_check(is_equal_approx(Sfx.chime_pitch(2), pow(2.0, 2.0 / 12.0)) and is_equal_approx(Sfx.chime_pitch(6), 2.0),
			"sfx: chimes climb a pentatonic ladder")
	var climbs: bool = true
	for depth in range(2, 12):
		climbs = climbs and Sfx.chime_pitch(depth) > Sfx.chime_pitch(depth - 1)
	_check(climbs and Sfx.chime_pitch(200) == Sfx.chime_pitch(11), "sfx: each wave is higher, up to a ceiling")


func _test_mood_setting() -> void:
	var real_path: String = Settings.path
	Settings.path = "user://mood_test_tmp.cfg"
	DirAccess.remove_absolute(Settings.path)
	Settings.clear_cache()
	_check(Settings.mood() == AeroStyle.DAY, "mood: day by default")
	Settings.set_idle_hint_enabled(false)
	Settings.set_mood(AeroStyle.NIGHT)
	Settings.clear_cache()
	_check(Settings.mood() == AeroStyle.NIGHT and not Settings.idle_hint_enabled(), "mood: saved next to the other settings")
	Settings.set_mood("dusk")
	_check(Settings.mood() == AeroStyle.DAY, "mood: an unknown value is day")

	# mood= in a playtest shows the look without saving it.
	var cfg: Dictionary = PlaytestBoot.parse(PackedStringArray(["--playtest", "scene=settings", "mood=night"]))
	_check(PlaytestBoot.apply(cfg).ends_with("SettingsScreen.tscn") and AeroTheme.mood == AeroStyle.NIGHT, "playtest: scene=settings mood=night")
	Settings.clear_cache()
	_check(Settings.mood() == AeroStyle.DAY, "playtest: mood= is never saved")
	for scene in PlaytestBoot.SCENES:
		_check(ResourceLoader.exists(PlaytestBoot.SCENES[scene]), "playtest: scene %s exists" % scene)
	_check(PlaytestBoot.parse(PackedStringArray(["--playtest", "scene=nope"])).scene == "main", "playtest: unknown scene opens a round")
	PlaytestBoot.open_scene = ""
	PlaytestBoot.no_save = false

	DirAccess.remove_absolute(Settings.path)
	Settings.path = real_path
	Settings.clear_cache()
	AeroTheme.set_mood(Settings.mood())


# Effects (#369): capped, off with Reduce motion, and never on the game's dice.
func _test_aero_fx() -> void:
	var real_path: String = Settings.path
	Settings.path = "user://fx_test_tmp.cfg"
	DirAccess.remove_absolute(Settings.path)
	Settings.clear_cache()
	_check(not Settings.reduce_motion(), "fx: motion is on by default")
	seed(7)
	var want: int = randi()
	seed(7)
	var fx := AeroFx.new()
	for i in range(200):
		fx.pop(Vector2(100, 100), Color.RED, true)
		fx.score_popup(Vector2(100, 100), 50 + i)
	_check(randi() == want, "fx: leaves the game's random numbers alone")
	randomize()   # later tests must not run on this fixed sequence
	_check(fx._pops.size() == AeroFx.MAX_POPS and fx._sparkles.size() == AeroFx.MAX_SPARKLES and fx._popups.size() == AeroFx.MAX_POPUPS, "fx: every kind stops at its cap")
	_check(fx._popups.back().get_meta("text") == "+249", "fx: the newest score is the one kept")
	fx.free()
	fx = AeroFx.new()
	fx.score_popup(Vector2(300, 300), 60)
	fx.score_popup(Vector2(300, 300), 90)
	_check(absf(fx._popups[0].position.y - fx._popups[1].position.y) >= AeroFx.POPUP_GAP, "fx: two scores in one place don't overprint")
	fx.score_popup(Vector2(0, 0), 0)
	_check(fx._popups.size() == 2, "fx: no popup for a wave that scored nothing")
	fx.free()
	# Seed rewards (#391): their own list, clear of each other and of the scores.
	seed(7)
	want = randi()
	seed(7)
	fx = AeroFx.new()
	fx.reward_popup(Vector2(300, 300), "+5 gold", Color.GREEN)
	for i in range(10):
		fx.score_popup(Vector2(300, 300), 100 + i)
	_check(fx._rewards.size() == 1 and fx._rewards[0].get_meta("text") == "+5 gold", "fx: a long cascade's scores do not evict a reward")
	_check(fx.count() == 1 + AeroFx.MAX_POPUPS, "fx: the count includes rewards")
	fx.free()
	fx = AeroFx.new()
	for i in range(20):
		fx.reward_popup(Vector2(100, 100), "New joker: %d" % i, Color.GREEN)
	_check(fx._rewards.size() == AeroFx.MAX_REWARDS and fx._rewards.back().get_meta("text") == "New joker: 19", "fx: rewards stop at their cap, newest kept")
	fx.sparkle(Vector2(100, 100))
	_check(fx._sparkles.size() == 1 and fx.pops == 0, "fx: a sparkle on its own counts no popped candy")
	_check(randi() == want, "fx: rewards leave the game's random numbers alone")
	randomize()
	fx.free()
	fx = AeroFx.new()
	var long_text: String = "New joker: A Very Long Joker Name Indeed, Longer Than Any Catalog Entry"
	for x in [0.0, 576.0]:
		fx.reward_popup(Vector2(x, 0.0), long_text, Color.GREEN)
	for r in fx._rewards:
		var at: Vector2 = r.position
		var half: float = r.get_meta("half")
		_check(half > 100.0 and at.x - half >= 0.0 and at.x + half <= AeroFx.AREA and at.y >= 0.0 and at.y <= AeroFx.AREA,
			"fx: a long reward stays on the board", "%s half %.0f" % [at, half])
	fx.free()
	fx = AeroFx.new()
	fx.score_popup(Vector2(300, 300), 60)
	fx.reward_popup(Vector2(300, 300), "+80 gold instead of a joker", Color.GREEN)
	fx.reward_popup(Vector2(300, 300), "New joker: Mirror", Color.GREEN)
	fx.score_popup(Vector2(420, 300), 90)
	var all: Array = fx._popups + fx._rewards
	var clear: bool = true
	for i in range(all.size()):
		for j in range(i + 1, all.size()):
			var gap: Vector2 = (all[i].position - all[j].position).abs()
			if gap.x < float(all[i].get_meta("half")) + float(all[j].get_meta("half")) and gap.y < AeroFx.POPUP_GAP:
				clear = false
	_check(clear, "fx: rewards and scores in one place don't overprint")
	fx.free()
	fx = AeroFx.new()
	Settings.set_reduce_motion(true)
	Settings.clear_cache()
	_check(Settings.reduce_motion(), "fx: Reduce motion is saved")
	fx.pop(Vector2(100, 100), Color.RED, true)
	_check(fx.count() == 0, "fx: Reduce motion stops the pops and sparkles")
	fx.score_popup(Vector2(100, 100), 50)
	_check(fx.count() == 1, "fx: Reduce motion keeps the score")
	fx.sparkle(Vector2(100, 100))
	_check(fx.count() == 1, "fx: Reduce motion stops the reward sparkles")
	fx.reward_popup(Vector2(100, 100), "+5 gold", Color.GREEN)
	_check(fx.count() == 2 and fx._rewards.size() == 1, "fx: Reduce motion keeps the reward")
	fx.free()
	DirAccess.remove_absolute(Settings.path)
	Settings.path = real_path
	Settings.clear_cache()


func _test_settings_page() -> void:
	var test_path: String = "user://settings_page_test_tmp.cfg"
	DirAccess.remove_absolute(test_path)  # hermetic: ignore leftovers from a crashed run
	var real_path: String = Settings.path
	Settings.path = test_path
	Settings.clear_cache()

	var page: Control = load("res://scripts/SettingsScreen.gd").new()
	page._ready()  # builds the UI in code; no tree needed
	var toggle: CheckButton = page.idle_hint_toggle
	_check(toggle != null and toggle.button_pressed, "settings page: toggle starts on (default)")
	toggle.button_pressed = false
	_check(not Settings.idle_hint_enabled(), "settings page: toggling off flips Settings")
	Settings.clear_cache()
	_check(not Settings.idle_hint_enabled(), "settings page: toggle persists to disk")
	_check(page.find_child("BackButton", true, false) is Button, "settings page: has Back button")
	_check(ResourceLoader.exists(page.BACK_SCENE), "settings page: back scene exists")
	page.free()

	var menu: Control = load("res://scripts/StartMenu.gd").new()
	menu._ready()
	_check(menu.find_child("SettingsButton", true, false) is Button, "start menu: has Settings button")
	_check(ResourceLoader.exists(menu.SETTINGS_SCENE), "start menu: settings scene exists")
	menu.free()

	DirAccess.remove_absolute(test_path)
	Settings.path = real_path
	Settings.clear_cache()

# --- Items text hides the [hint] dotted underline (#166) ---------------------

func _hint_underlined_in_scene(scene_path: String, node_name: String) -> Variant:
	var state: SceneState = (load(scene_path) as PackedScene).get_state()
	for i in state.get_node_count():
		if String(state.get_node_name(i)) != node_name:
			continue
		for j in state.get_node_property_count(i):
			if String(state.get_node_property_name(i, j)) == "hint_underlined":
				return state.get_node_property_value(i, j)
		return true  # engine default: underlined
	return null

func _test_items_hint_underline() -> void:
	for spec in [["res://scenes/Main.tscn", "ItemsLabel"], ["res://scenes/Main.tscn", "LeftItemsLabel"], ["res://scenes/Shop.tscn", "ItemsLabel"]]:
		_check(_hint_underlined_in_scene(spec[0], spec[1]) == false,
			"hint underline: %s/%s hides dotted underline" % [spec[0].get_file(), spec[1]])
	# Main's item lines still carry their hover description as [hint=...] BBCode.
	var main = load("res://scripts/Main.gd").new()
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.hint_underlined = false
	rt.text = main._wrap_hint("Item", "Sugar's \"rush\"")
	_check(rt.text.begins_with("[hint=") and rt.get_parsed_text() == "Item" and main._wrap_hint("Item", "") == "Item",
		"hint underline: Main wraps an item line in a hover tag that parses", rt.text)
	rt.free()
	main.free()

# --- Debug-picked win condition survives round restart (#173) ----------------

func _test_debug_win_sticky() -> void:
	# Main consumes the win condition on every round entry. Restart Round is another
	# entry, so a Debug pick has to apply again.
	var main = load("res://scripts/Main.gd").new()
	RunData.round_number = 1
	RunData.debug_win_condition = RunData.WIN_RAINBOW
	if OS.is_debug_build():
		for entry in ["the first entry", "Restart Round"]:
			RunData.win_condition_type = RunData.WIN_SCORE
			main._consume_pending_win_condition()
			_check(RunData.win_condition_type == RunData.WIN_RAINBOW, "debug win: the pick applies on %s" % entry, RunData.win_condition_type)
	RunData.debug_win_condition = ""
	main._consume_pending_win_condition()
	_check(RunData.win_condition_type == RunData.WIN_SCORE, "debug win: nothing forced when unset", RunData.win_condition_type)
	main.free()


# --- Drag-to-swap (#160) ------------------------------------------------------

func _test_drag_swap() -> void:
	var test_path: String = "user://settings_drag_test_tmp.cfg"
	DirAccess.remove_absolute(test_path)
	var real_path: String = Settings.path
	Settings.path = test_path
	Settings.clear_cache()

	_check(not Settings.drag_swap_enabled(), "drag: defaults to off (click mode)")
	Settings.set_drag_swap_enabled(true)
	Settings.clear_cache()
	_check(Settings.drag_swap_enabled(), "drag: setting persists across reload")
	_check(Settings.idle_hint_enabled(), "drag: setting leaves idle hint alone")

	var page: Control = load("res://scripts/SettingsScreen.gd").new()
	page._ready()
	_check(page.drag_swap_toggle != null and page.drag_swap_toggle.button_pressed, "drag: settings page toggle reflects setting")
	page.drag_swap_toggle.button_pressed = false
	Settings.clear_cache()
	_check(not Settings.drag_swap_enabled(), "drag: settings page toggle persists")
	page.free()

	var swaps: Array = []
	var armed: Array = []
	var board: Board = Board.new()
	board.grid = _grid([])
	board._swap_hook = func(a: Vector2i, b: Vector2i): swaps.append([a, b])
	board._armed_click_hook = func(c: Vector2i): armed.append(c)

	# Drag mode (#429): the direction decides, not the cell under the mouse.
	var none := Vector2i(-1, -1)
	var saved_jokers: Array = RunData.joker_slots
	RunData.joker_slots = []
	Settings.set_drag_swap_enabled(true)
	var mid: Vector2 = board._grid_to_pos(2, 2)
	board._on_board_press(mid)
	board._on_board_drag(mid + Vector2(10, 0))
	_check(swaps.is_empty() and board._drag_origin == Vector2i(2, 2), "drag: a few pixels are not a swipe yet")
	board._on_board_release(mid + Vector2(10, 0))
	_check(swaps.is_empty() and board._drag_origin == none, "drag: a click that slips does not swap")
	board._on_board_press(mid)
	board._on_board_drag(mid + Vector2(-30, 12))
	_check(swaps == [[Vector2i(2, 2), Vector2i(1, 2)]] and board._drag_origin == none, "drag: a short swipe left swaps at once, still inside its own cell")
	board._on_board_drag(mid + Vector2(-200, 12))
	board._on_board_release(mid + Vector2(-200, 12))
	_check(swaps.size() == 1, "drag: the rest of the same swipe does nothing")
	var far: Dictionary = {Vector2(300, 40): Vector2i(3, 2), Vector2(-900, 90): Vector2i(1, 2), Vector2(-60, 400): Vector2i(2, 3), Vector2(60, -400): Vector2i(2, 1)}
	for moved in far:
		swaps.clear()
		board._on_board_press(mid)
		board._on_board_drag(mid + moved)
		_check(swaps == [[Vector2i(2, 2), far[moved]]], "drag: a long swipe %s goes one cell that way" % str(moved), str(swaps))
	swaps.clear()
	board._on_board_press(board._grid_to_pos(0, 2))
	board._on_board_drag(board._grid_to_pos(0, 2) + Vector2(-100, 0))
	board._on_board_release(board._grid_to_pos(0, 2) + Vector2(-100, 0))
	_check(swaps.is_empty() and board._drag_origin == none, "drag: a swipe off the board does nothing")
	board._on_board_release(mid)
	_check(swaps.is_empty(), "drag: stray release ignored")
	# Diagonal Hop: eight directions. Without it a diagonal drag takes the nearer axis.
	RunData.joker_slots = ["diagonal_hop"]
	board._on_board_press(mid)
	board._on_board_drag(mid + Vector2(27, 8))   # starts flat, ends diagonal
	_check(swaps.is_empty(), "drag: Diagonal Hop does not swap before the release")
	board._on_board_release(mid + Vector2(300, 280))
	_check(swaps == [[Vector2i(2, 2), Vector2i(3, 3)]], "drag: Diagonal Hop swipes diagonally", str(swaps))
	# With either joker, a release on a cell it may swap with takes that cell, wherever
	# in it the drag began and ended. [joker, press, release, cell]
	for pick in [["long_reach", Vector2(146, 180), Vector2(284, 180), Vector2i(3, 2)],
			["long_reach", Vector2(214, 180), Vector2(292, 180), Vector2i(4, 2)],
			["diagonal_hop", Vector2(212, 180), Vector2(220, 250), Vector2i(3, 3)],
			["diagonal_hop", Vector2(180, 180), Vector2(220, 220), Vector2i(3, 3)]]:
		RunData.joker_slots = [pick[0]]
		swaps.clear()
		board._on_board_press(pick[1])
		board._on_board_drag(pick[1].lerp(pick[2], 0.5))
		board._on_board_release(pick[2])
		_check(swaps == [[Vector2i(2, 2), pick[3]]], "drag: %s from %s takes the cell at %s" % [pick[0], pick[1], pick[2]], str(swaps))
	# Long Reach: waits for the release; the distance picks one cell or two.
	RunData.joker_slots = ["long_reach"]
	for reach in [[80.0, Vector2i(3, 2)], [150.0, Vector2i(4, 2)], [900.0, Vector2i(4, 2)]]:
		swaps.clear()
		board._on_board_press(mid)
		board._on_board_drag(mid + Vector2(reach[0], 5))
		_check(swaps.is_empty(), "drag: Long Reach does not swap before the release")
		board._on_board_release(mid + Vector2(reach[0], 5))
		_check(swaps == [[Vector2i(2, 2), reach[1]]], "drag: Long Reach over %d px" % int(reach[0]), str(swaps))
	swaps.clear()
	board._on_board_press(board._grid_to_pos(1, 2))
	board._on_board_release(board._grid_to_pos(1, 2) + Vector2(-300, 0))
	_check(swaps == [[Vector2i(1, 2), Vector2i(0, 2)]], "drag: Long Reach takes one cell when two would leave the board", str(swaps))
	RunData.joker_slots = ["long_reach", "diagonal_hop"]
	swaps.clear()
	board._on_board_press(mid)
	board._on_board_release(mid + Vector2(140, 150))
	_check(swaps == [[Vector2i(2, 2), Vector2i(4, 4)]], "drag: both jokers reach two cells diagonally", str(swaps))
	RunData.joker_slots = saved_jokers
	swaps.clear()
	# The round ended or a cascade began mid-drag.
	board._on_board_press(mid)
	board.busy = true
	board._on_board_drag(mid + Vector2(60, 0))
	_check(swaps.is_empty() and board._drag_origin == none, "drag: no swap while the board is busy")
	board.busy = false
	# Armed consumable resolves on press, no drag started.
	board._armed_consumable = "color_convert"
	board._on_board_press(board._grid_to_pos(4, 4))
	_check(armed == [Vector2i(4, 4)] and board._drag_origin == Vector2i(-1, -1), "drag: armed consumable resolves on click")
	board._on_board_release(board._grid_to_pos(4, 5))
	_check(swaps.is_empty(), "drag: armed consumable does not swap on release")
	board._armed_consumable = ""

	# Click mode unchanged: first click selects, second adjacent click swaps; no drag state.
	Settings.set_drag_swap_enabled(false)
	board._on_board_press(board._grid_to_pos(1, 1))
	_check(board.selected == Vector2i(1, 1) and board._drag_origin == Vector2i(-1, -1), "click mode: first click selects")
	board._on_board_press(board._grid_to_pos(1, 2))
	_check(swaps.size() == 1 and swaps[0] == [Vector2i(1, 1), Vector2i(1, 2)], "click mode: second adjacent click swaps")
	board._on_board_release(board._grid_to_pos(1, 3))
	_check(swaps.size() == 1, "click mode: release does nothing")
	board.free()

	DirAccess.remove_absolute(test_path)
	Settings.path = real_path
	Settings.clear_cache()


# --- Reorderable joker slots (#139) ------------------------------------------

func _first_joker_of(category: String) -> String:
	for j in Jokers.catalog():
		if j.get("category", "") == category:
			return str(j.id)
	return ""


func _test_joker_reorder() -> void:
	RunData.joker_slots = []
	RunData.bonus_joker_slots = 5
	var shape: String = _first_joker_of("shape_4")
	var on_match: String = _first_joker_of("on_match")
	var passive: String = _first_joker_of("passive")
	_check(shape != "" and on_match != "" and passive != "", "reorder: catalog has shape_4, on_match and passive jokers")
	RunData.add_joker(shape)
	RunData.add_joker(on_match)
	RunData.add_joker(passive)
	_check(RunData.joker_slots == [shape, on_match, passive], "reorder: add_joker keeps buy order (no auto-sort)")
	_check(RunData.move_joker(2, 0), "reorder: move last to first")
	_check(RunData.joker_slots == [passive, shape, on_match], "reorder: others shift right")
	_check(RunData.move_joker(0, 2), "reorder: move first to last")
	_check(RunData.joker_slots == [shape, on_match, passive], "reorder: others shift left")
	_check(not RunData.move_joker(1, 1), "reorder: same slot is a no-op")
	_check(not RunData.move_joker(-1, 0) and not RunData.move_joker(0, 3), "reorder: out of range refused")
	_check(RunData.joker_slots == [shape, on_match, passive], "reorder: refused moves leave the order alone")
	_check(RunData.SAVED_FIELDS.has("joker_slots"), "reorder: slot order is a saved field")


# --- Mirror (#140) -------------------------------------------------------------

func _test_mirror() -> void:
	RunData.polished_joker_id = ""
	var x: String = _first_joker_of("on_match")
	_check(not Jokers.by_id("mirror").is_empty(), "mirror: in the catalog")
	_check(RunData.POLISH_EXCLUDED.has("mirror") and not RunData.can_polish("mirror"), "mirror: Polish can't target it")

	RunData.joker_slots = ["mirror", x]
	_check(RunData.active_jokers() == [x, x], "mirror: copies the joker to its right")
	_check(RunData.count_joker_copies(x) == 2, "mirror: counts as one more copy")
	_check(RunData.get_jokers_for_category("on_match").size() == 2, "mirror: copy shows up in category lookups")
	_check(RunData.mirror_target(0) == x, "mirror: target is the right neighbour")

	RunData.joker_slots = [x, "mirror"]
	_check(RunData.active_jokers() == [x] and RunData.count_joker_copies(x) == 1, "mirror: rightmost copies nothing")
	_check(RunData.mirror_target(1) == "", "mirror: rightmost has no target")

	RunData.joker_slots = ["mirror", "mirror", x]
	_check(RunData.active_jokers() == [x, x, x], "mirror: a chain of mirrors copies the same joker")

	RunData.joker_slots = ["mirror", "reckless"]
	_check(RunData.mirror_target(0) == "" and RunData.active_jokers() == ["reckless"], "mirror: Polish-excluded neighbour is incompatible")
	_check(RunData.count_joker_copies("reckless") == 1, "mirror: incompatible copy adds nothing")

	RunData.joker_slots = [x]
	_check(RunData.active_jokers() == [x], "mirror: no mirror leaves the list unchanged")

	# Copy notes: Mirror and Joker Polish name what they can't copy, each
	# excluded joker says so, others get nothing, and notes are hint-safe.
	var mnote: String = Jokers.copy_note("mirror")
	_check(mnote.contains(str(Jokers.by_id("reckless").name)) and mnote.contains(str(Jokers.by_id("stonks").name)), "copy note: Mirror lists excluded jokers")
	_check(not mnote.contains("Mirror"), "copy note: Mirror doesn't list itself")
	_check(Jokers.copy_note("joker_polish").contains("Mirror"), "copy note: Joker Polish lists Mirror too")
	_check(Jokers.copy_note("reckless") != "", "copy note: excluded joker says it can't be copied")
	_check(Jokers.copy_note(x) == "", "copy note: normal joker has none")
	var all_safe: bool = true
	for id in ["mirror", "joker_polish", "reckless"]:
		var n: String = Jokers.copy_note(id)
		if n.contains("\n") or n.contains("["):
			all_safe = false
	_check(all_safe, "copy note: single line, no BBCode (safe in [hint=])")

	# A Mirror copying a footprint super joker adds the extra footprint, like
	# Polish's second pass (review on #247): Row Clearer clears a second row.
	RunData.joker_slots = ["mirror", "row_clearer"]
	var rc_cat: String = Jokers.by_id("row_clearer").get("category", "")
	var rc_ids: Array = []
	for j in RunData.get_jokers_for_shape(rc_cat):
		rc_ids.append(j.id)
	_check(rc_ids == ["row_clearer", "row_clearer"], "mirror: super spawn carries the copied effect twice")
	var mboard: Board = Board.new()
	mboard.grid = _grid([])
	var mtile: Tile = mboard.grid[2][3]
	mtile.effects = rc_ids
	var mwave: Dictionary = {"extra_destroys": {}}
	mboard._activate_super_candy(mtile, Vector2i(2, 3), mwave)
	var rows_hit: Dictionary = {}
	for c in mwave.extra_destroys:
		rows_hit[c.y] = true
	_check(mwave.extra_destroys.size() == 16 and rows_hit.has(3) and rows_hit.has(4), "mirror: copied Row Clearer clears an extra row")
	# Without the Mirror, one Row Clearer clears one row.
	RunData.joker_slots = ["row_clearer"]
	mtile.effects = ["row_clearer"]
	mwave = {"extra_destroys": {}}
	mboard._activate_super_candy(mtile, Vector2i(2, 3), mwave)
	_check(mwave.extra_destroys.size() == 8, "mirror: a single Row Clearer still clears one row")
	mboard.free()

# Bonus slots (6th and later) are duplicated from Slot1 after Slot1 is wired.
# duplicate() copies node metadata, so wiring must not be tracked in metadata
# or the copies never get a gui_input connection and cannot be dragged (#245).
func _test_joker_hud_bonus_slots_wired() -> void:
	RunData.joker_slots = ["edge_case"]   # filled, so the copies start from a joker's look
	RunData.bonus_joker_slots = 2
	var root := Control.new()
	var template := Panel.new()
	template.name = "Slot1"
	var name_label := Label.new()
	name_label.name = "NameLabel"
	template.add_child(name_label)
	var cat_label := Label.new()
	cat_label.name = "CategoryLabel"
	template.add_child(cat_label)
	root.add_child(template)
	var tooltip := Panel.new()
	var header := Label.new()
	var tip_name := Label.new()
	var tip_cat := Label.new()
	var tip_desc := RichTextLabel.new()
	var sell := Button.new()
	var hud := JokerHud.new(root, header, tooltip, tip_name, tip_cat, tip_desc, sell, null)
	hud.refresh_slots()
	hud.refresh_slots()   # a second pass must not wire anything twice
	var limit: int = RunData.JOKER_SLOT_LIMIT + RunData.bonus_joker_slots
	var all_wired: bool = true
	for i in range(limit):
		var slot := root.get_node_or_null("Slot%d" % (i + 1)) as Panel
		if slot == null or slot.gui_input.get_connections().size() != 1:
			all_wired = false
	_check(all_wired, "joker hud: every slot, bonus slots included, has exactly one gui_input connection")
	var dash_sizes: Array = [(root.get_node("Slot2/NameLabel") as Label).get_theme_font_size("font_size")]
	RunData.joker_slots = []
	hud.refresh_slots()
	dash_sizes.append((root.get_node("Slot1/NameLabel") as Label).get_theme_font_size("font_size"))
	_check(dash_sizes == [JokerHud.EMPTY_SLOT_FONT_SIZE, JokerHud.EMPTY_SLOT_FONT_SIZE], "joker hud: an empty slot's dash has its own size, copied or emptied (#467)", str(dash_sizes))
	hud._drag_from = 1
	hud.set_enabled(false)
	_check(hud._drag_from == -1, "joker hud: disabling the HUD drops a pending drag")
	# The bonus slot count drops (a Negative joker sold): the panels past the new
	# limit hide and lose their index; they come back when the limit grows (#249).
	var last: Panel = root.get_node("Slot%d" % limit) as Panel
	RunData.bonus_joker_slots = 1
	hud.refresh_slots()
	_check(not last.visible and not last.has_meta("slot_index"), "joker hud: a slot past a lowered limit hides and loses its index")
	var kept: Panel = root.get_node("Slot%d" % (limit - 1)) as Panel
	_check(kept.visible and int(kept.get_meta("slot_index", -1)) == limit - 2, "joker hud: slots within the limit stay live")
	RunData.bonus_joker_slots = 2
	hud.refresh_slots()
	_check(last.visible and int(last.get_meta("slot_index", -1)) == limit - 1, "joker hud: a hidden slot comes back when the limit grows")
	for n in [root, tooltip, header, tip_name, tip_cat, tip_desc, sell]:
		n.free()


# --- Playtest boot args ---------------------------------------------------------

func _test_playtest_boot() -> void:
	_check(PlaytestBoot.parse(PackedStringArray(["scene=shop"])).is_empty(), "playtest: off without --playtest")
	var cfg: Dictionary = PlaytestBoot.parse(PackedStringArray(["--playtest", "scene=shop", "jokers=mirror, lone_wolf", "items=joker_polish,joker_polish", "gold=750", "round=4"]))
	_check(cfg.scene == "shop" and cfg.gold == 750 and cfg.round == 4, "playtest: scene, gold, round parsed")
	_check(cfg.jokers == ["mirror", "lone_wolf"], "playtest: jokers parsed in order, trimmed")
	_check(cfg.items == ["joker_polish", "joker_polish"], "playtest: repeated items kept")
	_check(cfg.save == false, "playtest: saving off by default")
	var d: Dictionary = PlaytestBoot.parse(PackedStringArray(["--playtest"]))
	_check(d.scene == "main" and d.gold == 500 and d.round == 1, "playtest: defaults")
	_check(not PlaytestBoot.no_save, "playtest: saving stays on when the game wasn't booted for a playtest")

	# Boots once per process, and never in a release build (#250 review).
	var args := PackedStringArray(["--playtest", "scenario=mirror_row_clearer"])
	PlaytestBoot._booted = false
	_check(PlaytestBoot.claim_boot(args, false).is_empty(), "playtest: never boots in a release build")
	_check(not PlaytestBoot.claim_boot(args, true).is_empty(), "playtest: first claim boots")
	_check(PlaytestBoot.claim_boot(args, true).is_empty(), "playtest: later menu loads don't re-boot")
	PlaytestBoot._booted = false

	# shot= only screenshots a shop the playtest opened itself (scene=shop), not
	# a shop reached later from a scenario or a main-scene boot (#272).
	var shop_cfg: Dictionary = PlaytestBoot.parse(PackedStringArray(["--playtest", "scene=shop", "shot=x.png"]))
	_check(PlaytestBoot.apply(shop_cfg).ends_with("Shop.tscn") and PlaytestBoot.open_scene == "shop", "playtest: scene=shop flags the shop shot")
	var main_cfg: Dictionary = PlaytestBoot.parse(PackedStringArray(["--playtest", "scene=main", "shot=x.png"]))
	_check(PlaytestBoot.apply(main_cfg).ends_with("Main.tscn") and PlaytestBoot.open_scene == "main", "playtest: scene=main never takes the shop shot")
	PlaytestBoot.shot_path = ""
	PlaytestBoot.open_scene = ""
	PlaytestBoot.no_save = false

	# Scenario upgrades go through add_upgrade and skip unknown ids (#272).
	Scenarios.apply_setup({"upgrades": {Upgrades.UPGRADE_BLAST: 3, "no_such_upgrade": 2}})
	_check(RunData.upgrade_count(Upgrades.UPGRADE_BLAST) == 3 and not RunData.upgrade_counts.has("no_such_upgrade"),
		"scenario: upgrades add copies and skip unknown ids")

	# A playtest never deletes the real save (losing a round calls delete_save).
	if _back_up_save(RunData.SAVE_PATH):
		_write_text(RunData.SAVE_PATH, "{}")
		PlaytestBoot.no_save = true
		RunData.delete_save()
		_check(FileAccess.file_exists(RunData.SAVE_PATH), "playtest: delete_save leaves the real save alone")
		PlaytestBoot.no_save = false
		_restore_save(RunData.SAVE_PATH)
	else:
		_check(false, "playtest: the real save is backed up first")

	# round=N re-rolls the boss for that ante (ante 1's roll would be wrong).
	RunData.start_new_run()
	Scenarios.set_round(25)   # ante 9: endless, endless-only bosses allowed
	_check(RunData.get_ante() == 9 and RunData.boss_pool_for_ante(9).has(RunData.ante_boss_id), "playtest: round=N rolls a boss from that ante's pool")
	RunData.start_new_run()


# --- Relay (#141) ----------------------------------------------------------------

func _test_relay() -> void:
	var on_match: String = _first_joker_of("on_match")
	_check(not Jokers.by_id("relay").is_empty() and RunData.POLISH_EXCLUDED.has("relay"), "relay: in the catalog, Polish/Mirror can't copy it")
	RunData.joker_slots = ["row_clearer", "relay", "area_bomb"]
	_check(RunData.relay_pair(1) == ["row_clearer", "area_bomb"], "relay: wires left to right")
	RunData.joker_slots = ["relay", "row_clearer"]
	_check(RunData.relay_pair(0).is_empty(), "relay: needs a joker on its left")
	RunData.joker_slots = ["row_clearer", "relay"]
	_check(RunData.relay_pair(1).is_empty(), "relay: needs a joker on its right")
	RunData.joker_slots = ["reckless", "relay", "row_clearer"]
	_check(RunData.relay_pair(1).is_empty(), "relay: passive left can't trigger it")
	RunData.joker_slots = ["row_clearer", "relay", "magpie"]
	_check(RunData.relay_pair(1).is_empty(), "relay: won't fire a Polish-excluded joker")
	RunData.joker_slots = ["row_clearer", "relay", "relay", on_match]
	_check(RunData.relay_pair(1).is_empty() and RunData.relay_pair(2).is_empty(), "relay: next to another Relay is inert (no loops)")
	RunData.joker_slots = ["row_clearer", "relay", "mirror", on_match]
	_check(RunData.relay_pair(1) == ["row_clearer", on_match], "relay: a Mirror neighbour counts as what it copies")
	_check(Jokers.copy_note("relay").begins_with("Can't fire passive jokers"), "relay: tooltip says what it can't fire")


# Edge Case and Corner Pocket (#130).
func _test_edge_corner_jokers() -> void:
	RunData.round_stats["cur"] = RunData.stats_new()
	# Geometry: 28 edge cells, 4 corners (known literals).
	var edges: int = 0
	var corners: int = 0
	for x in range(8):
		for y in range(8):
			if EffectShapes.is_edge_cell(Vector2i(x, y)):
				edges += 1
			if EffectShapes.is_corner_cell(Vector2i(x, y)):
				corners += 1
	_check(edges == 28 and corners == 4, "edge/corner: 28 edge cells, 4 corners")
	_check(EffectShapes.is_corner_cell(Vector2i(7, 7)) and not EffectShapes.is_corner_cell(Vector2i(0, 3)) and EffectShapes.is_edge_cell(Vector2i(0, 3)) and not EffectShapes.is_edge_cell(Vector2i(3, 3)), "edge/corner: spot checks")
	var top_run: Array = [Vector2i(3, 0), Vector2i(4, 0), Vector2i(5, 0)]
	var corner_run: Array = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	var inner_run: Array = [Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4)]
	_check(BoardScorer.edge_points(top_run, 1) == 30, "edge_points: top-row run = 30")
	_check(BoardScorer.edge_points(corner_run, 1) == 50, "edge_points: corner run = 50")
	_check(BoardScorer.edge_points(inner_run, 1) == 0, "edge_points: interior = 0")
	_check(BoardScorer.edge_points(top_run, 2) == 60, "edge_points: 2 copies doubles")
	for jid in ["edge_case", "corner_pocket"]:
		var j: Dictionary = Jokers.by_id(jid)
		var ascii_ok: bool = true
		for ch in String(j.name) + String(j.description):
			if ch.unicode_at(0) > 0xFF:
				ascii_ok = false
		_check(not j.is_empty() and j.category == "on_match" and ascii_ok, "catalog: %s is on_match with Latin-1 text" % jid)
	var board: Board = Board.new()
	RunData.joker_slots = ["edge_case"]
	var w: Dictionary = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group({"edge_case": true}, {"cells": top_run}, w)
	_check(w.bonus_chips == 30, "edge case: +30 for a top-row group")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group({"edge_case": true}, {"cells": inner_run}, w)
	_check(w.bonus_chips == 0, "edge case: nothing for an interior group")
	RunData.joker_slots = ["mirror", "edge_case"]
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group({"edge_case": true}, {"cells": top_run}, w)
	_check(w.bonus_chips == 60, "edge case: Mirror doubles it")
	_check(int(RunData.round_stats["cur"].get("edge_points", 0)) == 90, "edge case: edge_points stat counts")
	RunData.joker_slots = ["corner_pocket"]
	var own: Dictionary = {"corner_pocket": true}
	var g_corner: Dictionary = {"cells": corner_run}
	var g_plain: Dictionary = {"cells": inner_run}
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_wave(own, [g_corner], w)
	_check(w.moves_refunded == 1, "corner pocket: depth 0 corner refunds 1")
	w = {"bonus_chips": 0, "cascade_depth": 1, "moves_refunded": 0}
	board._apply_on_match_per_wave(own, [g_corner], w)
	_check(w.moves_refunded == 0, "corner pocket: cascade wave refunds nothing")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_wave(own, [g_plain], w)
	_check(w.moves_refunded == 0, "corner pocket: non-corner refunds nothing")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_wave(own, [g_corner, {"cells": [Vector2i(7, 7), Vector2i(7, 6), Vector2i(7, 5)]}], w)
	_check(w.moves_refunded == 1, "corner pocket: two corner groups still refund once")
	RunData.joker_slots = ["mirror", "corner_pocket"]
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_wave(own, [g_corner], w)
	_check(w.moves_refunded == 2, "corner pocket: Mirror doubles it")
	var d0: Dictionary = {"cascade_depth": 0}
	var d1: Dictionary = {"cascade_depth": 1}
	_check(board._on_match_would_fire("edge_case", [{"cells": top_run}], d0) and not board._on_match_would_fire("edge_case", [g_plain], d0), "would_fire: edge_case needs an edge cell")
	_check(board._on_match_would_fire("corner_pocket", [g_corner], d0) and not board._on_match_would_fire("corner_pocket", [g_corner], d1) and not board._on_match_would_fire("corner_pocket", [{"cells": top_run}], d0), "would_fire: corner_pocket needs depth 0 and a corner")
	var fresh: Dictionary = RunData.stats_new()
	_check(fresh.has("edge_points") and fresh.has("corner_refunds"), "stats_new has edge_points and corner_refunds")
	board.free()


# Deep Pockets (#148): base points = floor(sqrt(gold) x 1.5) per copy, per match group.
func _test_deep_pockets() -> void:
	RunData.round_stats["cur"] = RunData.stats_new()
	_check(BoardScorer.deep_pockets_chips(0, 1) == 0, "deep pockets: no gold, no chips")
	_check(BoardScorer.deep_pockets_chips(-5, 1) == 0, "deep pockets: negative gold, no chips")
	_check(BoardScorer.deep_pockets_chips(1, 1) == 1, "deep pockets: 1 gold = 1")
	_check(BoardScorer.deep_pockets_chips(99, 1) == 14, "deep pockets: 99 gold = 14 (rounds down)")
	_check(BoardScorer.deep_pockets_chips(100, 1) == 15, "deep pockets: 100 gold = 15")
	_check(BoardScorer.deep_pockets_chips(225, 1) == 22, "deep pockets: 225 gold = 22")
	_check(BoardScorer.deep_pockets_chips(225, 2) == 44, "deep pockets: each copy rounds down by itself")
	_check(BoardScorer.deep_pockets_chips(400, 1) == 30, "deep pockets: 400 gold = 30")
	_check(BoardScorer.deep_pockets_chips(400, 2) == 60, "deep pockets: 400 gold, 2 copies = 60")
	_check(BoardScorer.deep_pockets_chips(100, 0) == 0, "deep pockets: no copies, no chips")
	var j: Dictionary = Jokers.by_id("deep_pockets")
	var ascii_ok: bool = true
	for ch in String(j.name) + String(j.description).replace(CoinGlyph.CHAR, ""):
		if ch.unicode_at(0) > 0xFF:
			ascii_ok = false
	_check(int(j.get("cost", 0)) == 100, "catalog: deep_pockets costs 100")
	_check(not j.is_empty() and j.category == "on_match" and j.rarity == "rare" and ascii_ok, "catalog: deep_pockets is a rare on_match joker with Latin-1 text")
	var board: Board = Board.new()
	var own: Dictionary = {"deep_pockets": true}
	var g: Dictionary = {"cells": [Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4)]}
	RunData.joker_slots = ["deep_pockets"]
	RunData.gold = 100
	var w: Dictionary = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group(own, g, w)
	_check(w.bonus_chips == 15, "deep pockets: +15 chips at 100 gold")
	_check(int(w.get("chip_parts", {}).get("deep_pockets", 0)) == 15, "deep pockets: its points are noted under its name")
	_check(RunData.gold == 100, "deep pockets: adds no gold")
	_check(int(RunData.round_stats["cur"].get("pocket_points", 0)) == 15, "deep pockets: pocket_points stat counts")
	RunData.gold = 0
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group(own, g, w)
	_check(w.bonus_chips == 0, "deep pockets: nothing at 0 gold")
	# Every match group in a wave pays, not the wave once.
	RunData.gold = 100
	var g1: Dictionary = {"cells": g.cells, "type": 0}
	var g2: Dictionary = {"cells": [Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6)], "type": 1}
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._dispatch_on_match_effects([g1, g2], w)
	_check(w.bonus_chips == 30, "deep pockets: two match groups pay twice", str(w.bonus_chips))
	RunData.polished_joker_id = "deep_pockets"
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group(own, g, w)
	_check(RunData.can_polish("deep_pockets") and w.bonus_chips == 30, "deep pockets: Joker Polish doubles it", str(w.bonus_chips))
	RunData.polished_joker_id = ""
	# The joker's hover text says what it pays right now.
	var main = load("res://scripts/Main.gd").new()
	RunData.gold = 225
	var now_text: String = main._joker_desc_suffix("deep_pockets", j, 0)
	_check(now_text == "\n\nNow: +22 base points per match.", "deep pockets: hover text shows the current points", now_text)
	main.free()
	RunData.joker_slots = ["mirror", "deep_pockets"]
	RunData.gold = 100
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group(own, g, w)
	_check(w.bonus_chips == 30, "deep pockets: Mirror doubles it")
	# Penny pays first, whatever the slot order: 99 gold becomes 100 before the read.
	RunData.permanent_items = []
	RunData.joker_slots = ["deep_pockets", "penny"]
	RunData.gold = 99
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group({"deep_pockets": true, "penny": true}, g, w)
	_check(RunData.gold == 100 and w.bonus_chips == 15, "deep pockets: Penny pays before it reads gold", "%d %d" % [RunData.gold, w.bonus_chips])
	_check(board._on_match_would_fire("deep_pockets", [g], {"cascade_depth": 0}), "would_fire: deep_pockets with gold")
	RunData.gold = 0
	_check(not board._on_match_would_fire("deep_pockets", [g], {"cascade_depth": 0}), "would_fire: deep_pockets without gold does not")
	_check(RunData.stats_new().has("pocket_points"), "stats_new has pocket_points")
	board.free()


# Row and column jokers (#131): Ground Floor and Plumb Line, lines follow gravity.
func _test_row_column_jokers() -> void:
	RunData.round_stats["cur"] = RunData.stats_new()
	# Geometry for all four fall directions.
	for dir in ["down", "up", "left", "right"]:
		var n: int = 0
		for x in range(8):
			for y in range(8):
				if EffectShapes.is_bottom_line(Vector2i(x, y), dir):
					n += 1
		_check(n == 8 and EffectShapes.bottom_line_cells(dir).size() == 8, "bottom line: 8 cells for %s" % dir)
		_check(EffectShapes.lane_cells(dir).size() == 16, "lane cells: 16 for %s" % dir)
	_check(EffectShapes.is_bottom_line(Vector2i(3, 7), "down") and EffectShapes.is_bottom_line(Vector2i(3, 0), "up") and EffectShapes.is_bottom_line(Vector2i(0, 3), "left") and EffectShapes.is_bottom_line(Vector2i(7, 3), "right"), "bottom line: row 7 / row 0 / column 0 / column 7")
	_check(not EffectShapes.is_bottom_line(Vector2i(3, 6), "down") and not EffectShapes.is_bottom_line(Vector2i(3, 7), "up"), "bottom line: neighbours are not it")
	var vert3: Array = [Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4)]
	var vert_off: Array = [Vector2i(2, 2), Vector2i(2, 3), Vector2i(2, 4)]
	var horiz3: Array = [Vector2i(2, 4), Vector2i(3, 4), Vector2i(4, 4)]
	var horiz_row: Array = [Vector2i(1, 3), Vector2i(2, 3), Vector2i(3, 3)]
	_check(EffectShapes.is_lane_run(vert3, "down") and EffectShapes.is_lane_run(vert3, "up"), "lane run: vertical run in column 3 for up/down")
	_check(not EffectShapes.is_lane_run(vert3, "left") and not EffectShapes.is_lane_run(vert3, "right"), "lane run: vertical run is no lane run when falling sideways")
	_check(not EffectShapes.is_lane_run(vert_off, "down"), "lane run: column 2 is not a middle lane")
	_check(not EffectShapes.is_lane_run(horiz3, "down"), "lane run: horizontal run crossing the lane does not count falling down")
	_check(EffectShapes.is_lane_run(horiz_row, "left") and EffectShapes.is_lane_run(horiz_row, "right") and not EffectShapes.is_lane_run(horiz_row, "down"), "lane run: row 3 run counts for left/right only")
	# Scorer.
	var bottom3: Array = [Vector2i(2, 7), Vector2i(3, 7), Vector2i(4, 7)]
	var end_on_bottom: Array = [Vector2i(3, 5), Vector2i(3, 6), Vector2i(3, 7)]
	var row6: Array = [Vector2i(2, 6), Vector2i(3, 6), Vector2i(4, 6)]
	_check(BoardScorer.floor_points(bottom3, 1) == 45, "floor_points: bottom 3-run = 45")
	_check(BoardScorer.floor_points(end_on_bottom, 1) == 15, "floor_points: run ending on the bottom = 15")
	_check(BoardScorer.floor_points(row6, 1) == 0, "floor_points: row 6 = 0")
	_check(BoardScorer.floor_points(bottom3, 2) == 90, "floor_points: 2 copies doubles")
	_check(BoardScorer.floor_points(bottom3, 1, "up") == 0 and BoardScorer.floor_points([Vector2i(0, 2), Vector2i(0, 3), Vector2i(0, 4)], 1, "left") == 45, "floor_points: follows the direction")
	for jid in ["ground_floor", "plumb_line"]:
		var j: Dictionary = Jokers.by_id(jid)
		var ascii_ok: bool = true
		for ch in String(j.name) + String(j.description):
			if ch.unicode_at(0) > 0xFF:
				ascii_ok = false
		_check(not j.is_empty() and j.category == "on_match" and ascii_ok, "catalog: %s is on_match with Latin-1 text" % jid)
	var board: Board = Board.new()
	RunData.joker_slots = ["ground_floor"]
	var own_f: Dictionary = {"ground_floor": true}
	var w: Dictionary = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group(own_f, {"cells": bottom3}, w)
	_check(w.bonus_chips == 45, "ground floor: +45 for a bottom-row group")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group(own_f, {"cells": row6}, w)
	_check(w.bonus_chips == 0, "ground floor: nothing for a row-6 group")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0, "gravity_direction": "up"}
	board._apply_on_match_per_group(own_f, {"cells": bottom3}, w)
	_check(w.bonus_chips == 0, "ground floor: row 7 is not the bottom when gravity is up")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0, "gravity_direction": "right"}
	board._apply_on_match_per_group(own_f, {"cells": [Vector2i(7, 1), Vector2i(7, 2), Vector2i(7, 3)]}, w)
	_check(w.bonus_chips == 45, "ground floor: column 7 is the bottom when gravity is right")
	RunData.joker_slots = ["mirror", "ground_floor"]
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group(own_f, {"cells": bottom3}, w)
	_check(w.bonus_chips == 90, "ground floor: Mirror doubles it")
	_check(int(RunData.round_stats["cur"].get("floor_points", 0)) == 45 + 45 + 90, "ground floor: floor_points stat counts")
	RunData.joker_slots = ["plumb_line"]
	var own_p: Dictionary = {"plumb_line": true}
	var g_v: Dictionary = {"cells": vert3}
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_wave(own_p, [g_v], w)
	_check(w.moves_refunded == 1, "plumb line: depth 0 vertical run in a middle column refunds 1")
	w = {"bonus_chips": 0, "cascade_depth": 1, "moves_refunded": 0}
	board._apply_on_match_per_wave(own_p, [g_v], w)
	_check(w.moves_refunded == 0, "plumb line: cascade wave refunds nothing")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_wave(own_p, [{"cells": horiz3}], w)
	_check(w.moves_refunded == 0, "plumb line: horizontal run refunds nothing when falling down")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_wave(own_p, [{"cells": vert_off}], w)
	_check(w.moves_refunded == 0, "plumb line: column 2 refunds nothing")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_wave(own_p, [g_v, {"cells": [Vector2i(4, 1), Vector2i(4, 2), Vector2i(4, 3)]}], w)
	_check(w.moves_refunded == 1, "plumb line: two lane groups still refund once")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0, "gravity_direction": "left"}
	board._apply_on_match_per_wave(own_p, [g_v], w)
	_check(w.moves_refunded == 0, "plumb line: a vertical run does not count when gravity is left")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0, "gravity_direction": "left"}
	board._apply_on_match_per_wave(own_p, [{"cells": horiz_row}], w)
	_check(w.moves_refunded == 1, "plumb line: a row-3 run counts when gravity is left")
	RunData.joker_slots = ["mirror", "plumb_line"]
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_wave(own_p, [g_v], w)
	_check(w.moves_refunded == 2, "plumb line: Mirror doubles it")
	var d0: Dictionary = {"cascade_depth": 0}
	var d1: Dictionary = {"cascade_depth": 1}
	_check(board._on_match_would_fire("ground_floor", [{"cells": bottom3}], d0) and not board._on_match_would_fire("ground_floor", [{"cells": row6}], d0), "would_fire: ground_floor needs a bottom-line cell")
	_check(board._on_match_would_fire("plumb_line", [g_v], d0) and not board._on_match_would_fire("plumb_line", [g_v], d1) and not board._on_match_would_fire("plumb_line", [{"cells": vert_off}], d0), "would_fire: plumb_line needs depth 0 and a lane run")
	var fresh: Dictionary = RunData.stats_new()
	_check(fresh.has("floor_points") and fresh.has("lane_refunds"), "stats_new has floor_points and lane_refunds")
	board.free()


# Hot Cells (#132): upgrade numbers, gating and status lines.
func _test_hot_upgrades() -> void:
	RunData.upgrade_counts = {}
	_check(Upgrades.hot_interval(0) == 3 and Upgrades.hot_interval(1) == 2 and Upgrades.hot_interval(2) == 1 and Upgrades.hot_interval(3) == 1 and Upgrades.hot_interval(-4) == 3, "hot upgrades: interval 3,2,1,1")
	_check(Upgrades.hot_per_spawn(0) == 2 and Upgrades.hot_per_spawn(1) == 3 and Upgrades.hot_per_spawn(2) == 4, "hot upgrades: per spawn 2,3,4")
	_check(Upgrades.hot_cap(0) == 4 and Upgrades.hot_cap(1) == 6 and Upgrades.hot_cap(2) == 8, "hot upgrades: cap 4,6,8")
	_check(Upgrades.hot_spawn_room(3, 0) == 1 and Upgrades.hot_spawn_room(4, 0) == 0 and Upgrades.hot_spawn_room(0, 1) == 3 and Upgrades.hot_spawn_room(9, 0) == 0 and Upgrades.hot_spawn_room(0, 0) == 2, "hot upgrades: spawn room fills to the cap")
	_check(Upgrades.hot_payout(0) == 75 and Upgrades.hot_payout(1) == 100 and Upgrades.hot_payout(2) == 125, "hot upgrades: payout 75 + 25 per Searing")
	_check(Upgrades.cost_of(Upgrades.UPGRADE_HOTTER, 0) == 30 and RunData.upgrade_cost(Upgrades.UPGRADE_HOTTER) == 30, "hot upgrades: price formula unchanged")
	for id in [Upgrades.UPGRADE_HOTTER, Upgrades.UPGRADE_QUICKER, Upgrades.UPGRADE_SEARING]:
		var u: Dictionary = Upgrades.by_id(id)
		var latin1: bool = true
		for s in [String(u.get("name", "")), String(u.get("description", "")), Upgrades.status_line(id, 0), Upgrades.status_line(id, 1), Upgrades.status_line(id, 2)]:
			for ch in s:
				if ch.unicode_at(0) > 0xFF:
					latin1 = false
		_check(not u.is_empty() and latin1, "hot upgrades: %s is in the catalog with Latin-1 text" % id)
	# Gating: only while Hot Cells is owned.
	RunData.joker_slots = ["penny"]
	_check(not Upgrades.offerable(Upgrades.UPGRADE_HOTTER) and not Upgrades.offerable(Upgrades.UPGRADE_QUICKER) and not Upgrades.offerable(Upgrades.UPGRADE_SEARING), "hot gating: none offered without the joker")
	_check(Upgrades.offerable(Upgrades.UPGRADE_BLAST), "hot gating: Blast is always offered")
	var seen_hot: bool = false
	for _i in range(100):
		for id in Upgrades.roll_row():
			if Upgrades.by_id(id).get("requires_joker", "") == "hot_cells":
				seen_hot = true
	_check(not seen_hot, "hot gating: 100 rolls without the joker never show a Hot Cells upgrade")
	RunData.joker_slots = ["hot_cells"]
	var seen: Dictionary = {}
	for _i in range(100):
		for id in Upgrades.roll_row():
			seen[id] = true
	_check(seen.has(Upgrades.UPGRADE_HOTTER) and seen.has(Upgrades.UPGRADE_QUICKER) and seen.has(Upgrades.UPGRADE_SEARING), "hot gating: with the joker all three can roll")
	_check(Upgrades.shown_ids(["blast", "hotter", "quicker"]) == ["blast", "hotter", "quicker"], "hot gating: shown_ids keeps all with the joker, order kept")
	RunData.upgrade_counts = {Upgrades.UPGRADE_QUICKER: 2}
	_check(not Upgrades.offerable(Upgrades.UPGRADE_QUICKER) and Upgrades.offerable(Upgrades.UPGRADE_HOTTER), "hot gating: Quicker leaves the row at its floor")
	var seen_quicker: bool = false
	for _i in range(100):
		for id in Upgrades.roll_row():
			if id == Upgrades.UPGRADE_QUICKER:
				seen_quicker = true
	_check(not seen_quicker, "hot gating: a maxed Quicker never rolls")
	RunData.joker_slots = ["penny"]
	RunData.upgrade_counts = {Upgrades.UPGRADE_HOTTER: 1}
	_check(Upgrades.shown_ids(["blast", "hotter", "quicker"]) == ["blast"], "hot gating: shown_ids drops them after the joker is sold, order kept")
	_check(RunData.upgrade_count(Upgrades.UPGRADE_HOTTER) == 1, "hot gating: owned upgrades survive a sale")
	_check("".join(Upgrades.owned_lines()).contains("needs the Hot Cells joker"), "hot gating: owned line says it needs the joker")
	RunData.joker_slots = ["hot_cells"]
	_check(not "".join(Upgrades.owned_lines()).contains("needs the Hot Cells joker"), "hot gating: no note with the joker")
	# Status lines.
	_check(Upgrades.status_line("hotter", 0) == "Owned: 0 · next: 3 per spawn, up to 6", "hot status: Hotter 0")
	_check(Upgrades.status_line("hotter", 1) == "Owned: 1 · 3 per spawn, up to 6 (next: 4, up to 8)", "hot status: Hotter 1")
	_check(Upgrades.status_line("quicker", 0) == "Owned: 0 · next: every 2 swaps", "hot status: Quicker 0")
	_check(Upgrades.status_line("quicker", 1) == "Owned: 1 · every 2 swaps (next: every swap)", "hot status: Quicker 1")
	_check(Upgrades.status_line("quicker", 2) == "Owned: 2 · every swap (max)", "hot status: Quicker floor")
	_check(Upgrades.status_line("searing", 0) == "Owned: 0 · next: +100 per hot candy", "hot status: Searing 0")
	_check(Upgrades.status_line("searing", 1) == "Owned: 1 · +100 per hot candy (next: +125)", "hot status: Searing 1")


# Long Bolt (#187): +1 hop per copy, joker-gated (Charger or Lightning), max 6 copies.
func _test_long_bolt() -> void:
	RunData.upgrade_counts = {}
	RunData.joker_slots = ["penny"]
	var id: String = Upgrades.UPGRADE_CHAIN_LENGTH
	_check(not Upgrades.by_id(id).is_empty(), "long bolt: in the catalog")
	_check(Upgrades.chain_hops(0) == 3 and Upgrades.chain_hops(1) == 4 and Upgrades.chain_hops(6) == 9 and Upgrades.chain_hops(50) == 9 and Upgrades.chain_hops(-2) == 3, "long bolt: hops 3 + copies, capped at 9")
	_check(Lightning.chain_length() == 3, "long bolt: no copies, base 3 hops")
	RunData.upgrade_counts = {id: 2}
	_check(Lightning.chain_length() == 5 and Lightning.fork_count() == 1, "long bolt: 2 copies hop 5 times, forks unchanged")
	RunData.upgrade_counts = {id: 6}
	_check(Lightning.chain_length() == 9, "long bolt: 6 copies hop 9 times")
	# Gate: Charger joker or the Lightning upgrade.
	RunData.upgrade_counts = {}
	_check(not Upgrades.offerable(id), "long bolt gating: not offered with neither")
	RunData.joker_slots = ["charger"]
	_check(Upgrades.offerable(id), "long bolt gating: offered with the Charger joker")
	RunData.joker_slots = ["penny"]
	RunData.upgrade_counts = {Upgrades.UPGRADE_LIGHTNING: 1}
	_check(Upgrades.offerable(id), "long bolt gating: offered with the Lightning upgrade")
	var seen: bool = false
	for _i in range(100):
		if id in Upgrades.roll_row(10):
			seen = true
	_check(seen, "long bolt gating: it rolls once the gate is open")
	RunData.upgrade_counts = {}
	var never: bool = true
	for _i in range(100):
		if id in Upgrades.roll_row(10):
			never = false
	_check(never, "long bolt gating: never rolls with the gate closed")
	# Copy limit: leaves the row and cannot be bought at 6 copies.
	RunData.joker_slots = ["charger"]
	RunData.upgrade_counts = {id: 5}
	_check(Upgrades.offerable(id) and not Upgrades.at_max(id), "long bolt limit: 5 copies still offered")
	RunData.gold = 1000
	_check(RunData.buy_upgrade(id) and RunData.upgrade_count(id) == 6, "long bolt limit: the 6th copy buys")
	_check(not Upgrades.offerable(id) and Upgrades.at_max(id), "long bolt limit: leaves the row at 6 copies")
	var gold_before: int = RunData.gold
	_check(not RunData.buy_upgrade(id) and RunData.upgrade_count(id) == 6 and RunData.gold == gold_before, "long bolt limit: a 7th copy is refused and costs nothing")
	_check(not Upgrades.shown_ids([id, "blast"]).has(id), "long bolt limit: shown_ids drops it at the limit")
	# Status lines and inventory note.
	_check(Upgrades.status_line(id, 0) == "Owned: 0 · next: bolts hop 4 times", "long bolt status: 0")
	_check(Upgrades.status_line(id, 2) == "Owned: 2 · bolts hop 5 times (next: 6)", "long bolt status: 2")
	_check(Upgrades.status_line(id, 6) == "Owned: 6 · bolts hop 9 times (max)", "long bolt status: max")
	var latin1: bool = true
	var u: Dictionary = Upgrades.by_id(id)
	for t in [String(u.get("name", "")), String(u.get("description", "")), Upgrades.status_line(id, 0), Upgrades.status_line(id, 3), Upgrades.status_line(id, 6)]:
		for ch in t:
			if ch.unicode_at(0) > 0xFF:
				latin1 = false
	_check(latin1, "long bolt: Latin-1 text")
	RunData.joker_slots = ["penny"]
	RunData.upgrade_counts = {id: 1}
	_check("".join(Upgrades.owned_lines()).contains("needs the Charger joker or the Lightning upgrade"), "long bolt: owned line says what it needs")
	RunData.joker_slots = ["charger"]
	_check(not "".join(Upgrades.owned_lines()).contains("needs the"), "long bolt: no note with the Charger joker")


# Fork (#188) and Charge Rate (#189): chain lightning boosters.
func _test_lightning_boosters() -> void:
	RunData.round_stats["cur"] = RunData.stats_new()
	RunData.upgrade_counts = {}
	RunData.joker_slots = ["penny"]
	var fork: String = Upgrades.UPGRADE_FORK
	var rate: String = Upgrades.UPGRADE_CHARGE_RATE
	# A1: catalog entries, gates, limits, ASCII/Latin-1 text.
	var uf: Dictionary = Upgrades.by_id(fork)
	var ur: Dictionary = Upgrades.by_id(rate)
	_check(not uf.is_empty() and uf.kind == Upgrades.KIND_LIGHTNING_BOOST and int(uf.max_copies) == 4 and uf.requires_any_joker == ["charger"] and uf.requires_any_upgrade == [Upgrades.UPGRADE_LIGHTNING], "fork: catalog entry, gates and limit")
	_check(not ur.is_empty() and ur.kind == Upgrades.KIND_LIGHTNING_BOOST and int(ur.max_copies) == 10 and String(ur.requires_joker) == "charger", "charge rate: catalog entry, Charger gate and limit")
	var ascii_ok: bool = true
	for u in [uf, ur]:
		for ch in String(u.name) + String(u.description):
			if ch.unicode_at(0) > 126:
				ascii_ok = false
	_check(ascii_ok, "fork / charge rate: ASCII name and description")
	# A2: fork_bolts and fork_count.
	_check(Upgrades.fork_bolts(0) == 1 and Upgrades.fork_bolts(1) == 2 and Upgrades.fork_bolts(4) == 5 and Upgrades.fork_bolts(5) == 5 and Upgrades.fork_bolts(-1) == 1, "fork: bolts 1 + copies, capped at 5")
	_check(Lightning.fork_count() == 1, "fork: no copies, 1 bolt")
	RunData.upgrade_counts = {fork: 3}
	_check(Lightning.fork_count() == 4 and Lightning.chain_length() == 3, "fork: 3 copies fire 4 bolts, hops unchanged")
	# A3: offerable gating and limit.
	RunData.upgrade_counts = {}
	_check(not Upgrades.offerable(fork), "fork gating: not offered with neither")
	RunData.joker_slots = ["charger"]
	_check(Upgrades.offerable(fork), "fork gating: offered with Charger")
	RunData.joker_slots = ["penny"]
	RunData.upgrade_counts = {Upgrades.UPGRADE_LIGHTNING: 1}
	_check(Upgrades.offerable(fork), "fork gating: offered with the Lightning upgrade")
	RunData.joker_slots = ["charger"]
	RunData.upgrade_counts = {fork: 3}
	_check(Upgrades.offerable(fork), "fork limit: 3 copies still offered")
	RunData.gold = 10000
	_check(RunData.buy_upgrade(fork) and not Upgrades.offerable(fork) and not RunData.buy_upgrade(fork) and RunData.upgrade_count(fork) == 4, "fork limit: 4th copy buys, 5th refused")
	_check(Upgrades.status_line(fork, 0) == "Owned: 0 · next: 2 bolts per pop" and Upgrades.status_line(fork, 2) == "Owned: 2 · 3 bolts per pop (next: 4)" and Upgrades.status_line(fork, 4) == "Owned: 4 · 5 bolts per pop (max)", "fork: status lines")
	# A4: charge rate gating, math, status.
	RunData.upgrade_counts = {}
	RunData.joker_slots = ["penny"]
	RunData.upgrade_counts = {Upgrades.UPGRADE_LIGHTNING: 1}
	_check(not Upgrades.offerable(rate), "charge rate gating: the Lightning upgrade alone does not open it")
	RunData.upgrade_counts = {}
	RunData.joker_slots = ["charger"]
	_check(Upgrades.offerable(rate), "charge rate gating: offered with Charger")
	RunData.upgrade_counts = {rate: 10}
	_check(not Upgrades.offerable(rate), "charge rate limit: not offered at 10")
	_check(is_equal_approx(Upgrades.charge_rate_bonus(0), 0.0) and is_equal_approx(Upgrades.charge_rate_bonus(1), 0.03) and is_equal_approx(Upgrades.charge_rate_bonus(10), 0.30) and is_equal_approx(Upgrades.charge_rate_bonus(11), 0.30), "charge rate: 3% per copy, capped at 30%")
	_check(Upgrades.status_line(rate, 0) == "Owned: 0 · +0%, 0 at start (next: +3%, 1)" and Upgrades.status_line(rate, 10) == "Owned: 10 · +30%, 10 at start (max)", "charge rate: status lines")
	# _roll_charge adds the bonus only with Charger (seam: stat + flag over many rolls).
	var b: Board = Board.new()
	RunData.upgrade_counts = {rate: 10}
	RunData.joker_slots = ["penny"]
	var charged: int = 0
	for i in range(200):
		var t: Tile = Tile.new()
		b._roll_charge(t)
		if t.is_charged:
			charged += 1
		t.free()
	_check(charged == 0, "charge rate: no bonus without Charger")
	RunData.joker_slots = ["charger"]
	seed(189)
	charged = 0
	for i in range(1000):
		var t: Tile = Tile.new()
		b._roll_charge(t)
		if t.is_charged:
			charged += 1
		t.free()
	# 1 copy 8% + 30% = 38%.
	_check(charged >= 330 and charged <= 430, "charge rate: Charger + 10 copies charge about 38%% (got %d/1000)" % charged)
	b.free()
	# A5: round start charges.
	var b2: Board = Board.new()
	b2.grid = _empty_board_grid()
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			b2.grid[x][y] = Tile.new()
	(b2.grid[0][0] as Tile).is_super = true
	(b2.grid[1][0] as Tile).is_wildcard = true
	(b2.grid[2][0] as Tile).is_bomb = true
	(b2.grid[3][0] as Tile).is_cotton_candy = true
	(b2.grid[4][0] as Tile).is_stone = true
	(b2.grid[5][0] as Tile).set_charged(true)
	RunData.upgrade_counts = {rate: 4}
	var cells: Array = b2._round_start_charge_cells(4)
	var distinct: Dictionary = {}
	var plain: bool = true
	for c in cells:
		distinct[c] = true
		var t: Tile = b2.grid[c.x][c.y]
		if t.is_super or t.is_wildcard or t.is_bomb or t.is_cotton_candy or t.is_stone or t.is_charged:
			plain = false
	_check(cells.size() == 4 and distinct.size() == 4 and plain, "charge round start: 4 distinct plain candies")
	_check(b2._round_start_charge_cells(25).size() == 10 and b2._round_start_charge_cells(0).is_empty(), "charge round start: capped at 10, 0 gives none")
	b2.charge_round_start()
	var now_charged: int = 0
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			if (b2.grid[x][y] as Tile).is_charged:
				now_charged += 1
	_check(now_charged == 5 and int(RunData.round_stats["cur"].get("charged_start", 0)) == 4, "charge round start: 4 newly charged (plus the 1 already), stat counts them")
	RunData.joker_slots = ["penny"]
	b2.charge_round_start()
	now_charged = 0
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			if (b2.grid[x][y] as Tile).is_charged:
				now_charged += 1
	_check(now_charged == 5, "charge round start: nothing without Charger")
	_free_board_tiles(b2)
	b2.free()
	# A6: _needs_note names the right joker.
	RunData.joker_slots = ["penny"]
	RunData.upgrade_counts = {rate: 1}
	_check("".join(Upgrades.owned_lines()).contains("needs the Charger joker"), "needs note: charge rate names the Charger")
	RunData.upgrade_counts = {Upgrades.UPGRADE_HOTTER: 1}
	_check("".join(Upgrades.owned_lines()).contains("needs the Hot Cells joker"), "needs note: hotter still names Hot Cells")


# Hot Cells (#132): the joker on the Board.
func _test_hot_cells() -> void:
	RunData.round_stats["cur"] = RunData.stats_new()
	RunData.upgrade_counts = {}
	# Scorer + catalog.
	_check(BoardScorer.hot_points(2, 1) == 150 and BoardScorer.hot_points(0, 3) == 0 and BoardScorer.hot_points(1, 2) == 150 and BoardScorer.hot_points(1, 1, 100) == 100, "hot_points: 75 per hit per copy")
	var hj: Dictionary = Jokers.by_id("hot_cells")
	var ascii_ok: bool = true
	for ch in String(hj.get("name", "")) + String(hj.get("description", "")):
		if ch.unicode_at(0) > 0xFF:
			ascii_ok = false
	_check(not hj.is_empty() and hj.category == "on_match" and hj.rarity == "common" and int(hj.cost) == 40 and ascii_ok, "catalog: hot_cells is on_match, common, 40g, Latin-1")
	_check(RunData.stats_new().has("hot_points") and RunData.stats_new().has("hot_spawned") and RunData.stats_new().has("hot_consumed"), "stats_new has the hot cell keys")
	# Spawning.
	var b: Board = Board.new()
	_check(b.hot_cells.is_empty() and b._hot_swap_count == 0, "hot: a fresh Board starts empty")
	RunData.joker_slots = ["penny"]
	for _i in range(5):
		b.on_swap_committed()
	_check(b.hot_cells.is_empty() and b._hot_swap_count == 0, "hot: without the joker nothing ticks or spawns")
	b.start_hot_cells()
	_check(b.hot_cells.is_empty(), "hot: no round-start batch without the joker")
	RunData.joker_slots = ["hot_cells"]
	b.start_hot_cells()
	_check(b.hot_cells.size() == 2, "hot: the round starts with a batch of 2")
	b.on_swap_committed()
	b.on_swap_committed()
	_check(b.hot_cells.size() == 2, "hot: no spawn before the Nth swap")
	b.on_swap_committed()
	_check(b.hot_cells.size() == 4 and b._hot_swap_count == 0, "hot: the 3rd swap adds 2 more")
	var all_ok: bool = true
	for _i in range(30):
		b.on_swap_committed()
		var uniq: Dictionary = {}
		for c in b.hot_cells:
			uniq[c] = true
			if c.x < 0 or c.x > 7 or c.y < 0 or c.y > 7:
				all_ok = false
		if uniq.size() != b.hot_cells.size() or b.hot_cells.size() > 4:
			all_ok = false
	_check(all_ok and b.hot_cells.size() == 4, "hot: 30 more ticks never pass the cap, stay distinct and in bounds")
	# Fill to the cap.
	b.hot_cells = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	b._hot_swap_count = 2
	b.on_swap_committed()
	_check(b.hot_cells.size() == 4, "hot: at 3 of 4 a spawn of 2 adds only 1")
	# Upgrades change K, N and the cap, not copies.
	RunData.upgrade_counts = {Upgrades.UPGRADE_QUICKER: 2, Upgrades.UPGRADE_HOTTER: 1}
	b.hot_cells = []
	b._hot_swap_count = 0
	b.on_swap_committed()
	_check(b.hot_cells.size() == 3, "hot: Quicker 2 + Hotter 1 spawns 3 on every swap")
	for _i in range(5):
		b.on_swap_committed()
	_check(b.hot_cells.size() == 6, "hot: Hotter 1 caps at 6")
	RunData.upgrade_counts = {}
	RunData.joker_slots = ["mirror", "hot_cells"]
	b.hot_cells = []
	b._hot_swap_count = 2
	b.on_swap_committed()
	_check(b.hot_cells.size() == 2, "hot: a Mirror copy does not change the spawn count")
	# Payoff.
	RunData.joker_slots = ["hot_cells"]
	var own: Dictionary = {"hot_cells": true}
	var g1: Dictionary = {"cells": [Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2)]}
	var g2: Dictionary = {"cells": [Vector2i(3, 2), Vector2i(3, 3), Vector2i(3, 4)]}
	b.hot_cells = [Vector2i(3, 2), Vector2i(0, 7), Vector2i(7, 7)]
	var w: Dictionary = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	b._apply_on_match_per_wave(own, [{"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]}], w)
	_check(w.bonus_chips == 0 and not w.has("hot_hits"), "hot payoff: a miss pays 0")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	b._apply_on_match_per_wave(own, [g1], w)
	_check(w.bonus_chips == 75 and w.hot_hits.has(Vector2i(3, 2)), "hot payoff: +75 for a matched hot candy")
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	b._apply_on_match_per_wave(own, [g1, g2], w)
	_check(w.bonus_chips == 75, "hot payoff: a candy in two groups pays once")
	b._consume_hot_cells(w)
	_check(b.hot_cells.size() == 2 and not b.hot_cells.has(Vector2i(3, 2)), "hot payoff: paid cells are used up, unpaid stay")
	b.hot_cells = [Vector2i(3, 2), Vector2i(2, 2)]
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	b._apply_on_match_per_wave(own, [g1], w)
	_check(w.bonus_chips == 150, "hot payoff: two hot candies pay 150")
	# Replays pay again before the cell is used up (Wax / Apprentice / Relay).
	b._dispatch_on_match_effects_for_joker("hot_cells", [g1], w)
	_check(w.bonus_chips == 300, "hot replay: a replay in the same wave pays again")
	b._consume_hot_cells(w)
	_check(b.hot_cells.is_empty(), "hot replay: the cells are used up once, after the replay")
	b._consume_hot_cells(w)
	_check(b.hot_cells.is_empty(), "hot replay: consuming twice is harmless")
	# A cascade: a later wave pays a different hot cell; a paid cell never pays twice.
	b.hot_cells = [Vector2i(3, 2), Vector2i(3, 4)]
	var w1: Dictionary = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	b._apply_on_match_per_wave(own, [g1], w1)
	b._consume_hot_cells(w1)
	var w2: Dictionary = {"bonus_chips": 0, "cascade_depth": 1, "moves_refunded": 0}
	b._apply_on_match_per_wave(own, [g1], w2)
	_check(w1.bonus_chips == 75 and w2.bonus_chips == 0, "hot cascade: the used-up cell does not pay again")
	var w3: Dictionary = {"bonus_chips": 0, "cascade_depth": 1, "moves_refunded": 0}
	b._apply_on_match_per_wave(own, [g2], w3)
	_check(w3.bonus_chips == 75, "hot cascade: a later wave pays a different hot cell")
	# Only matched candies count: a blast over a hot cell is not a group cell.
	b.hot_cells = [Vector2i(6, 6)]
	var w4: Dictionary = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0, "extra_destroys": {Vector2i(6, 6): true}}
	b._apply_on_match_per_wave(own, [g1], w4)
	b._consume_hot_cells(w4)
	_check(w4.bonus_chips == 0 and b.hot_cells.size() == 1, "hot payoff: extra destroys pay nothing and leave the glow")
	# Copies and Searing.
	b.hot_cells = [Vector2i(3, 2)]
	RunData.joker_slots = ["mirror", "hot_cells"]
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	b._apply_on_match_per_wave(own, [g1], w)
	_check(w.bonus_chips == 150, "hot copies: Mirror doubles the points")
	RunData.upgrade_counts = {Upgrades.UPGRADE_SEARING: 2}
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	b._apply_on_match_per_wave(own, [g1], w)
	_check(w.bonus_chips == 250, "hot copies: Searing 2 and a copy pay (75 + 50) x 2")
	RunData.upgrade_counts = {}
	RunData.joker_slots = ["hot_cells"]
	_check(int(RunData.round_stats["cur"].get("hot_points", 0)) > 0, "hot: hot_points stat counts")
	# Would-fire.
	b.hot_cells = [Vector2i(3, 2)]
	_check(b._on_match_would_fire("hot_cells", [g1], {"cascade_depth": 0}) and not b._on_match_would_fire("hot_cells", [{"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]}], {"cascade_depth": 0}), "would_fire: hot_cells needs a hot group cell")
	# Save and load, including the JSON round trip (numbers come back as floats).
	b.grid = _grid([])
	b.jelly_grid = []
	for _x in range(Board.GRID_WIDTH):
		var jc: Array = []
		jc.resize(Board.GRID_HEIGHT)
		jc.fill(0)
		b.jelly_grid.append(jc)
	b.hot_cells = [Vector2i(1, 2), Vector2i(7, 0)]
	b._hot_swap_count = 2
	var data: Dictionary = b.serialize()
	_check(data.has("hot") and data.has("hot_swaps") and data.hot_swaps == 2, "hot save: serialize has the cells and the counter")
	var b2: Board = Board.new()
	b2.grid = _grid([])
	b2.deserialize(JSON.parse_string(JSON.stringify(data)))
	_check(b2.hot_cells == [Vector2i(1, 2), Vector2i(7, 0)] and b2._hot_swap_count == 2, "hot save: survives the JSON round trip")
	b2.deserialize({"grid": [], "jelly": []})
	_check(b2.hot_cells.is_empty() and b2._hot_swap_count == 0, "hot save: missing keys give an empty set and counter 0")
	b2.deserialize({"grid": [], "jelly": [], "hot": [[1, 1], [1, 1], [9, 0], [-1, 2], [3], "x", [1.0, 2.0, 3.0], ["a", 1], [4, 4]], "hot_swaps": -3})
	_check(b2.hot_cells == [Vector2i(1, 1), Vector2i(4, 4)] and b2._hot_swap_count == 0, "hot save: duplicates, out-of-bounds and wrong shapes are dropped, negative counter -> 0")
	b2.deserialize({"grid": [], "jelly": [], "hot": "nope"})
	_check(b2.hot_cells.is_empty(), "hot save: a non-array 'hot' loads clean")
	var many: Array = []
	for i in range(8):
		many.append([i, 0])
	b2.deserialize({"grid": [], "jelly": [], "hot": many})
	_check(b2.hot_cells.size() == 4, "hot save: truncated to the cap")
	b.free()
	b2.free()


# Jelly Farmer (#127).
func _jf_board() -> Board:
	var b: Board = Board.new()
	for x in range(8):
		var col: Array = []
		for y in range(8):
			col.append(0)
		b.jelly_grid.append(col)
	return b


func _test_jelly_farmer() -> void:
	RunData.round_stats["cur"] = RunData.stats_new()
	var j: Dictionary = Jokers.by_id("jelly_farmer")
	_check(not j.is_empty() and j.category == "on_match" and int(j.cost) == 65 and j.rarity == "uncommon", "jelly farmer: catalog entry (on_match, uncommon, 65g)")
	# Pure pay helper: 3 normal + 2 boss layers.
	_check(BoardScorer.jelly_farmer_pay(3, 2, 1) == 95, "jelly_farmer_pay: 3 normal + 2 boss = 95")
	_check(BoardScorer.jelly_farmer_pay(3, 2, 2) == 190, "jelly_farmer_pay: 2 copies double")
	_check(BoardScorer.jelly_farmer_pay(0, 0, 1) == 0, "jelly_farmer_pay: no layers = 0")
	var board: Board = _jf_board()
	var a := Vector2i(1, 1)
	var b := Vector2i(2, 1)
	var c := Vector2i(3, 1)
	# Peel order: a 3-layer cell with 1 boss layer peels regular layers first.
	board._jelly_set(a, 3, 1)
	_check(board._peel_preview([a]) == {"normal": 1, "boss": 0}, "peel preview: regular layer on top")
	board._damage_jelly_at([a])
	board._damage_jelly_at([a])
	_check(board.jelly_grid[a.x][a.y] == 1 and board._boss_layers_at(a) == 1, "peel order: two regular layers go first, boss layer stays")
	_check(board._peel_preview([a]) == {"normal": 0, "boss": 1}, "peel preview: last layer is the boss's")
	board._damage_jelly_at([a])
	_check(board.jelly_grid[a.x][a.y] == 0 and board._boss_layers_at(a) == 0, "peel order: boss layer peels last")
	board._jelly_set(b, 3, 3)
	_check(board._peel_preview([b, c]) == {"normal": 0, "boss": 1}, "peel preview: all-boss cell pays boss; empty cell nothing")
	# Clamp: boss never exceeds layers, layers never exceed the cap.
	board._jelly_set(c, 9, 9)
	_check(board.jelly_grid[c.x][c.y] == 3 and board._boss_layers_at(c) == 3, "jelly_set clamps to 3 layers and boss <= layers")
	board._jelly_set(c, 1, 3)
	_check(board._boss_layers_at(c) == 1, "jelly_set clamps boss to the cell's layers")
	# Lay roll: forced success queues a layer per cell; the cap holds.
	RunData.joker_slots = ["jelly_farmer"]
	var cells: Array = [a, b, Vector2i(4, 1)]
	board._jelly_set(a, 2, 0)
	board._jelly_set(b, 3, 0)
	board._jelly_set(Vector2i(4, 1), 0, 0)
	board.jelly_farmer_chance = 1.0
	var w: Dictionary = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group({"jelly_farmer": true}, {"cells": cells}, w)
	_check(board.jelly_grid[a.x][a.y] == 2, "farmer: rolling does not lay until the wave's peel is done")
	board._jelly_farmer_lay(w)
	_check(board.jelly_grid[a.x][a.y] == 3 and board.jelly_grid[b.x][b.y] == 3 and board.jelly_grid[4][1] == 1, "farmer: lay adds 1, a 3-layer cell stays at 3")
	_check(int(RunData.round_stats["cur"].get("jelly_farmer_laid", 0)) == 2, "farmer: laid stat counts layers actually laid")
	board.jelly_farmer_chance = 0.0
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group({"jelly_farmer": true}, {"cells": cells}, w)
	board._jelly_farmer_lay(w)
	_check(board.jelly_grid[a.x][a.y] == 3 and board.jelly_grid[4][1] == 1, "farmer: a failed roll lays nothing")
	# Two copies roll twice: both succeed, +2 on an empty cell.
	RunData.joker_slots = ["jelly_farmer", "jelly_farmer"]
	board.jelly_farmer_chance = 1.0
	board._jelly_set(Vector2i(4, 1), 0, 0)
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_on_match_per_group({"jelly_farmer": true}, {"cells": [Vector2i(4, 1)]}, w)
	board._jelly_farmer_lay(w)
	_check(board.jelly_grid[4][1] == 2, "farmer: two copies roll twice")
	# Payoff: before scoring, from the preview.
	RunData.joker_slots = ["jelly_farmer"]
	board._jelly_set(a, 1, 0)
	board._jelly_set(b, 1, 1)
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_jelly_farmer_pay([a, b, c], w)
	_check(w.bonus_chips == 25 + 10 + 10, "farmer pay: +25 regular, +10 per boss layer (b and c are boss)")
	RunData.joker_slots = []
	w = {"bonus_chips": 0, "cascade_depth": 0, "moves_refunded": 0}
	board._apply_jelly_farmer_pay([a, b], w)
	_check(w.bonus_chips == 0, "farmer pay: nothing without the joker")
	# would_fire needs a cell below the cap.
	var full: Array = [Vector2i(5, 5)]
	board._jelly_set(full[0], 3, 0)
	_check(not board._on_match_would_fire("jelly_farmer", [{"cells": full}], {"cascade_depth": 0}) and board._on_match_would_fire("jelly_farmer", [{"cells": [a]}], {"cascade_depth": 0}), "would_fire: jelly_farmer needs a cell under 3 layers")
	# Fuzz: boss <= jelly <= 3 always.
	var rng := RandomNumberGenerator.new()
	rng.seed = 127
	var ok: bool = true
	for _i in range(200):
		var cc := Vector2i(rng.randi_range(0, 7), rng.randi_range(0, 7))
		match rng.randi_range(0, 2):
			0:
				board._jelly_set(cc, rng.randi_range(0, 5), rng.randi_range(0, 5))
			1:
				board._damage_jelly_at([cc])
			2:
				board._jelly_farmer_lay({"farmer_lay": {cc: rng.randi_range(1, 3)}})
		for x in range(8):
			for y in range(8):
				var l: int = int(board.jelly_grid[x][y])
				var bl: int = int(board.jelly_boss_grid[x][y])
				if l < 0 or l > 3 or bl < 0 or bl > l:
					ok = false
	_check(ok, "fuzz: boss <= layers <= 3 over 200 random lay/peel steps")
	# Save round trip and compatibility (real serialize / deserialize).
	board.free()
	var sb: Board = Board.new()
	sb.grid = _empty_board_grid()
	var cols: Array = []
	for _x in range(Board.GRID_WIDTH):
		var col: Array = []
		for _y in range(Board.GRID_HEIGHT):
			col.append(null)
		cols.append(col)
	var jf: Array = []
	var bf: Array = []
	for i in range(Board.GRID_WIDTH * Board.GRID_HEIGHT):
		jf.append(0)
		bf.append(0)
	jf[0] = 3
	bf[0] = 2
	jf[63] = 1
	bf[63] = 5   # corrupt: more boss layers than layers
	sb.deserialize({"grid": cols, "jelly": jf, "jelly_boss": bf})
	_check(sb.jelly_grid[0][0] == 3 and sb._boss_layers_at(Vector2i(0, 0)) == 2, "save: boss layers restore")
	_check(sb._boss_layers_at(Vector2i(7, 7)) == 1, "save: boss layers clamp to the cell's layers")
	var data: Dictionary = sb.serialize()
	var sb2: Board = Board.new()
	sb2.grid = _empty_board_grid()
	sb2.deserialize(JSON.parse_string(JSON.stringify(data)))
	_check(sb2.jelly_grid[0][0] == 3 and sb2._boss_layers_at(Vector2i(0, 0)) == 2, "save: boss layers round-trip through JSON")
	var sb3: Board = Board.new()
	sb3.grid = _empty_board_grid()
	sb3.deserialize({"grid": cols, "jelly": jf})
	_check(sb3.jelly_grid[0][0] == 3 and sb3._boss_layers_at(Vector2i(0, 0)) == 0, "save: an old save without jelly_boss loads as all regular layers")
	for sbx in [sb, sb2, sb3]:
		_free_board_tiles(sbx)
		sbx.free()
	_check(Jokers.by_id("jelly_farmer").get("name", "") == "Jelly Farmer", "catalog: name")
	var fresh: Dictionary = RunData.stats_new()
	_check(fresh.has("jelly_farmer_laid") and fresh.has("jelly_farmer_pay"), "stats_new has the jelly farmer stats")


# Why the scenario runner (tools/scenario_suite.gd) keeps the round from
# ending: Main._end_round -> stat_finish_round files round_stats.cur into
# history and resets it, so a scenario whose cascade won the round read 0 for
# every stat (flaky mirror_row_clearer, match3#254). The runner now fails
# loudly if history grows; this pins the reset it guards against.
func _test_scenario_stats_survive_round_end() -> void:
	RunData.round_stats["cur"] = RunData.stats_new()
	var hist_before: int = (RunData.round_stats.get("hist", []) as Array).size()
	RunData.stat_add("supers")
	RunData.stat_add("big_pop", 16)
	RunData.stat_finish_round(true)
	_check(RunData.round_stats.get("cur", {}).is_empty(), "scenario stats: finishing the round resets cur")
	var hist: Array = RunData.round_stats.get("hist", [])
	_check(hist.size() == hist_before + 1 and int(hist[-1].get("supers", 0)) == 1 and int(hist[-1].get("big_pop", 0)) == 16,
			"scenario stats: the finished round's counts move to history")


# --- Build version (#435) ----------------------------------------------------------

# The repo keeps the build at "dev"; the Deploy workflow writes its run number
# with tools/stamp_version.sh just before an export.
func _test_version() -> void:
	_check(RunData.VERSION == RunData.VERSION_SERIES + "." + RunData.VERSION_BUILD, "version: series, a dot, then the build", RunData.VERSION)
	var committed: String = 'const VERSION_BUILD: String = "dev"'
	var source: String = FileAccess.get_file_as_string("res://scripts/RunData.gd")
	_check(source.replace("\r", "").split("\n").has(committed), "version: the committed build is \"dev\" (a number would conflict between PRs)")
	if OS.get_name() == "Windows":
		print("SKIP  version: stamp_version.sh needs bash")
		return
	var copy: String = "user://stamp_version_probe.gd"
	var script: String = ProjectSettings.globalize_path("res://tools/stamp_version.sh")
	var file: String = ProjectSettings.globalize_path(copy)
	var before: String = "# a script\n" + committed + "\nconst OTHER: int = 1\n"
	var output: Array = []   # keeps the script's messages out of the test log

	_write_text(copy, before)
	var code: int = OS.execute("bash", [script, "512", file], output, true)
	_check(code == 0 and _read_text(copy) == before.replace('"dev"', '"512"'), "version: stamp_version.sh writes the build number", "exit %d, %s" % [code, output])
	for bad in ["", "12a", "1.5", "-3"]:
		_write_text(copy, before)
		code = OS.execute("bash", [script, bad, file], output, true)
		_check(code != 0 and _read_text(copy) == before, "version: stamp_version.sh refuses '%s' and changes nothing" % bad, "exit %d" % code)
	_write_text(copy, "const OTHER: int = 1\n")
	code = OS.execute("bash", [script, "512", file], output, true)
	_check(code != 0 and _read_text(copy) == "const OTHER: int = 1\n", "version: stamp_version.sh fails on a file with no build line", "exit %d" % code)
	DirAccess.remove_absolute(copy)


# --- Tester feedback to the hive (#204) --------------------------------------------

func _test_feedback_payload() -> void:
	var overlay_script = load("res://scripts/FeedbackOverlay.gd")
	var p: Dictionary = overlay_script.hive_payload("Bug", "the board froze", "Sam", "Version: 0.1\nRound: 2")
	_check(p.game == "match3" and p.type == "Bug" and p.text == "the board froze" and p.name == "Sam", "feedback: payload carries game, type, text, name")
	_check(p.version == RunData.VERSION and str(p.context).contains("Round: 2"), "feedback: payload carries version and context")
	_check(JSON.parse_string(JSON.stringify(p)) is Dictionary, "feedback: payload is valid JSON")
	_check(overlay_script.HIVE_FEEDBACK_URL == "" or overlay_script.HIVE_FEEDBACK_URL.begins_with("https://"), "feedback: hive URL empty or https")
	# The keys and values the hub's parseGameReport accepts (claude-hive hub, #204).
	var keys: Array = p.keys()
	keys.sort()
	_check(keys == ["context", "game", "name", "text", "type", "version"], "feedback: payload has exactly the hub's keys")
	_check(overlay_script.TYPES == ["Bug", "Balance", "Confusing UI", "Idea", "Other"], "feedback: types match the hub's list")
	var ver := RegEx.new()
	ver.compile("^[0-9]+[.][0-9]+[.](dev|[0-9]+)$")
	_check(ver.search(str(p.version)) != null, "feedback: version is <series>.<build>")
	# The button never sits on Main's Debug Menu (940..1256 x 740..782) or Save & Quit (top 694).
	var mp: Vector2 = overlay_script.button_pos_for("Main")
	_check(mp.y + overlay_script.BUTTON_H <= 694.0 and mp.x >= 940.0, "feedback: button clears Main's bottom-right buttons")
	_check(overlay_script.button_pos_for("Shop") == overlay_script.BUTTON_POS_DEFAULT and overlay_script.BUTTON_POS_DEFAULT.x >= 1162.0, "feedback: shop button clears Start Round")
	_check(overlay_script.HIVE_NAME_MAX == 40 and overlay_script.HIVE_TEXT_MAX == 1000 and overlay_script.HIVE_CONTEXT_MAX == 6000, "feedback: limits fit within the hub (claude-hive feedback.ts)")
	_check(overlay_script.HIVE_FEEDBACK_URL.ends_with("/feedback/match3"), "feedback: hive URL is the match3 feedback route")
	var long_ctx: String = "x".repeat(overlay_script.HIVE_CONTEXT_MAX + 50)
	_check(str(overlay_script.hive_payload("Bug", "t", "", long_ctx).context).length() == overlay_script.HIVE_CONTEXT_MAX, "feedback: context capped at the game's limit")
	# Send results: only 2xx is sent; network/timeout errors and 429 get their own text.
	_check(overlay_script.hive_result_text(HTTPRequest.RESULT_SUCCESS, 201) == "", "feedback: 201 is sent")
	_check(overlay_script.hive_result_text(HTTPRequest.RESULT_SUCCESS, 302) != "", "feedback: a redirect is not sent")
	_check(overlay_script.hive_result_text(HTTPRequest.RESULT_SUCCESS, 429).contains("Too many"), "feedback: 429 says rate limited")
	_check(overlay_script.hive_result_text(HTTPRequest.RESULT_TIMEOUT, 0).contains("didn't answer"), "feedback: timeout has its own text")
	_check(overlay_script.hive_result_text(HTTPRequest.RESULT_CANT_CONNECT, 0).contains("Couldn't reach"), "feedback: network error uses the result")


# --- Shop upgrades row (#259) and Blast (#260) -------------------------------

func _test_upgrades() -> void:
	var blast: String = Upgrades.UPGRADE_BLAST
	# Chance curve: 20% for the first copy, +10% per extra copy, capped at 90% (#302).
	_check(Upgrades.chance(0) == 0.0, "upgrades: 0 copies never fire")
	_check(is_equal_approx(Upgrades.chance(1), 0.20), "upgrades: 1 copy = 20% (#302)")
	_check(is_equal_approx(Upgrades.chance(2), 0.30), "upgrades: 2 copies = 30%")
	_check(is_equal_approx(Upgrades.chance(5), 0.60), "upgrades: 5 copies = 60%")
	_check(is_equal_approx(Upgrades.chance(8), 0.90), "upgrades: 8 copies reach the 90% cap")
	_check(Upgrades.blast_cascade_chance(0) == 0.0, "314: no copies, no cascade blast")
	_check(is_equal_approx(Upgrades.blast_cascade_chance(1), 0.05), "314: one copy blasts 5% on a cascade wave")
	_check(is_equal_approx(Upgrades.blast_cascade_chance(8), 0.90 * Upgrades.BLAST_CASCADE_FACTOR), "314: cascade chance scales the capped chance")
	_check(Upgrades.blast_cascade_chance(3) < Upgrades.chance(3), "314: cascade chance is lower than the match chance")
	_check(is_equal_approx(Upgrades.chance(500), 0.90), "upgrades: capped at 90%, never 100%")
	# #325: a longer match rolls a better chance (4 = at least 50%, 5+ = guaranteed).
	_check(is_equal_approx(Upgrades.chance_for_match(1, 3), 0.20), "325: a 3-match keeps the normal chance")
	_check(is_equal_approx(Upgrades.chance_for_match(1, 4), 0.50), "325: a 4-match rolls 50%")
	_check(is_equal_approx(Upgrades.chance_for_match(1, 5), 1.0) and is_equal_approx(Upgrades.chance_for_match(1, 7), 1.0), "325: a 5+ match always fires")
	_check(is_equal_approx(Upgrades.chance_for_match(8, 4), 0.90), "325: copies above the floor still count on a 4-match")
	_check(Upgrades.chance_for_match(0, 5) == 0.0, "325: no copies owned, no proc even on a 5-match")
	_check(is_equal_approx(Upgrades.blast_cascade_chance(1, 5), 0.25) and is_equal_approx(Upgrades.blast_cascade_chance(1, 4), 0.125), "325: cascade waves keep the quarter factor on the match-length chance")
	_check(Upgrades.status_line("blast", 1) == "Owned: 1 · 20% per match (next: 30%)", "upgrades: chance status line")
	_check(Upgrades.status_line("blast", 8) == "Owned: 8 · 90% per match (max)", "upgrades: chance status at cap")
	# Price: 30g, +50% per copy owned.
	_check(Upgrades.cost_of(Upgrades.UPGRADE_BLAST, 0) == 30 and Upgrades.cost_of(Upgrades.UPGRADE_BLAST, 1) == 45 and Upgrades.cost_of(Upgrades.UPGRADE_BLAST, 2) == 68,
		"upgrades: cost 30 / 45 / 68")
	# #323: Lightning-build upgrades cost more; Blast and the rest keep 30g.
	_check(Upgrades.cost_of(Upgrades.UPGRADE_BLAST, 0) == 30, "323: Blast still starts at 30g")
	_check(Upgrades.cost_of(Upgrades.UPGRADE_LIGHTNING, 0) == 45 and Upgrades.cost_of(Upgrades.UPGRADE_LIGHTNING, 1) == 68, "323: Lightning 45g, then +50% per copy")
	_check(Upgrades.cost_of(Upgrades.UPGRADE_CHAIN_LENGTH, 0) == 45, "323: Long Bolt starts at 45g")
	_check(Upgrades.cost_of(Upgrades.UPGRADE_FORK, 0) == 90 and Upgrades.cost_of(Upgrades.UPGRADE_FORK, 1) == 135, "323: Forked Bolt is the priciest, 90g then 135g")
	_check(Upgrades.cost_of(Upgrades.UPGRADE_CHARGE_RATE, 0) == 45, "323: Overcharge starts at 45g")
	_check(Upgrades.cost_of(Upgrades.UPGRADE_SPARK, 0) == 30 and Upgrades.cost_of(Upgrades.UPGRADE_HOTTER, 2) == 68, "323: other upgrades keep the default price")
	# Row: all of them while there are at most ROW_SIZE, never a repeat.
	var row: Array = Upgrades.roll_row()
	_check(row.size() == mini(Upgrades.ROW_SIZE, Upgrades.catalog().size()), "upgrades: row size")
	var uniq: Dictionary = {}
	for id in row:
		uniq[id] = true
	_check(uniq.size() == row.size(), "upgrades: row has no repeats")
	# Buying: spends the current price, stacks, refuses when broke.
	RunData.upgrade_counts = {}
	RunData.gold = 80
	_check(RunData.buy_upgrade(blast) and RunData.gold == 50 and RunData.upgrade_count(blast) == 1,
		"upgrades: first Blast costs 30g")
	_check(RunData.buy_upgrade(blast) and RunData.gold == 5 and RunData.upgrade_count(blast) == 2,
		"upgrades: second Blast costs 45g and stacks")
	_check(not RunData.buy_upgrade(blast) and RunData.gold == 5 and RunData.upgrade_count(blast) == 2,
		"upgrades: can't buy when broke")
	_check(Upgrades.owned_lines().size() == 1 and str(Upgrades.owned_lines()[0]).contains("×2"),
		"upgrades: inventory line shows the count")
	_check(Upgrades.owned_lines().size() == 1 and str(Upgrades.owned_lines()[0]).contains("[hint="),
		"upgrades: Main inventory line keeps the hover (#344)")
	_check(Upgrades.owned_lines(false).size() == 1 and not str(Upgrades.owned_lines(false)[0]).contains("[hint=")
		and str(Upgrades.owned_lines(false)[0]).contains("×2"),
		"upgrades: shop inventory line has the count and no hover (#344)")
	# Spark (#261): N = 12 at one copy, -1 per extra copy, minimum 4.
	_check(Upgrades.spark_interval(0) == 0, "spark: 0 copies never fire")
	_check(Upgrades.spark_interval(1) == 12 and Upgrades.spark_interval(2) == 11
		and Upgrades.spark_interval(5) == 8, "spark: 12 / 11 / 8 at 1 / 2 / 5 copies")
	_check(Upgrades.spark_interval(9) == 4 and Upgrades.spark_interval(50) == 4, "spark: floor of 4")
	_check(Upgrades.by_id(Upgrades.UPGRADE_SPARK).get("kind", "") == Upgrades.KIND_EVERY_NTH, "spark: in the catalog")
	# Lightning (#262): a chance upgrade in the catalog; matched groups that roll
	# it become bolt origins (never a super spawn cell).
	_check(Upgrades.by_id(Upgrades.UPGRADE_LIGHTNING).get("kind", "") == Upgrades.KIND_CHANCE, "lightning upgrade: in the catalog")
	var lb: Board = Board.new()
	var lg1: Dictionary = {"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]}
	var lg2: Dictionary = {"cells": [Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5)]}
	RunData.upgrade_counts = {}
	_check(lb._lightning_upgrade_origins([lg1, lg2], {}).is_empty(), "lightning upgrade: no copies, no origins")
	RunData.upgrade_counts = {Upgrades.UPGRADE_LIGHTNING: 1}
	lb.upgrade_chance_override = 1.0   # force every roll (#302 caps the real chance at 90%)
	var lo: Array = lb._lightning_upgrade_origins([lg1, lg2], {})
	_check(lo.size() == 2 and lo[0] in lg1.cells and lo[1] in lg2.cells,
		"lightning upgrade: each rolling group gives one origin in its own cells")
	var lkeep: Dictionary = {Vector2i(0, 0): {}, Vector2i(1, 0): {}, Vector2i(0, 5): {}, Vector2i(1, 5): {}}
	var lo2: Array = lb._lightning_upgrade_origins([lg1, lg2], lkeep)
	_check(lo2 == [Vector2i(2, 0), Vector2i(2, 5)], "lightning upgrade: skips super spawn cells")
	var lall: Dictionary = {Vector2i(0, 0): {}, Vector2i(1, 0): {}, Vector2i(2, 0): {}}
	_check(lb._lightning_upgrade_origins([lg1], lall).is_empty(), "lightning upgrade: no free cell, no origin")
	# #325: with the real chance (no override) a 5-match always fires, a 3-match is only 20%.
	lb.upgrade_chance_override = -1.0
	var lg5: Dictionary = {"cells": [Vector2i(0, 1), Vector2i(1, 1), Vector2i(2, 1), Vector2i(3, 1), Vector2i(4, 1)]}
	var five_ok: bool = true
	for _i in 20:
		if lb._lightning_upgrade_origins([lg5], {}).size() != 1:
			five_ok = false
	_check(five_ok, "325: a 5-match always becomes a bolt origin")
	lb.upgrade_chance_override = 1.0
	lb.free()
	# Counter: every group counts; the group that reaches N gets a wildcard
	# cell (never a super spawn cell), and the counter carries the remainder.
	var sb: Board = Board.new()
	var g1: Dictionary = {"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]}
	var g2: Dictionary = {"cells": [Vector2i(0, 5), Vector2i(1, 5), Vector2i(2, 5)]}
	RunData.upgrade_counts = {}
	_check(sb._plan_spark_wildcards([g1, g2], {}).is_empty() and sb._spark_match_count == 0,
		"spark: no copies, no count")
	RunData.upgrade_counts = {Upgrades.UPGRADE_SPARK: 9}   # N = 4
	_check(sb._plan_spark_wildcards([g1, g2], {}).is_empty() and sb._spark_match_count == 2,
		"spark: 2 of 4 matches, no wildcard yet")
	var spawn_keep: Dictionary = {Vector2i(0, 5): {}, Vector2i(1, 5): {}}
	var sp: Array = sb._plan_spark_wildcards([g1, g2], spawn_keep)
	_check(sp == [Vector2i(2, 5)] and sb._spark_match_count == 0,
		"spark: 4th match leaves one wildcard, skipping super spawn cells")
	# A spark with no free cell stays banked and fires on the next group.
	var all_kept: Dictionary = {Vector2i(0, 0): {}, Vector2i(1, 0): {}, Vector2i(2, 0): {}}
	sb._spark_match_count = 3
	var carried: Array = sb._plan_spark_wildcards([g1, g2], all_kept)
	_check(carried.size() == 1 and carried[0] in g2.cells and sb._spark_match_count == 1,
		"spark: no free cell carries the spark to the next group")
	var empty_grid: Array = []
	for _x in range(Board.GRID_WIDTH):
		var col: Array = []
		col.resize(Board.GRID_HEIGHT)
		empty_grid.append(col)
	sb.grid = empty_grid
	# Placement: a wildcard in an empty cell (never the Blackout color), a
	# `sparks` stat, and an occupied cell left alone.
	var saved_blackout: int = RunData.blackout_color
	RunData.blackout_color = 2
	var sparks_before: int = int(RunData._stats_cur().get("sparks", 0))
	var placed_ok: bool = true
	for i in range(30):
		var cell := Vector2i(i % Board.GRID_WIDTH, (i / Board.GRID_WIDTH) % Board.GRID_HEIGHT)
		sb._place_spark_wildcards([cell])
		var pt = sb.grid[cell.x][cell.y]
		if pt == null or not (pt as Tile).is_wildcard or (pt as Tile).type == 2:
			placed_ok = false
	_check(placed_ok, "spark: places a wildcard, never the Blackout color")
	var first: Tile = sb.grid[0][0]
	sb._place_spark_wildcards([Vector2i(0, 0)])
	_check(sb.grid[0][0] == first, "spark: an occupied cell is left alone")
	var sparks_after: int = int(RunData._stats_cur().get("sparks", 0))
	_check(sparks_after - sparks_before == 30, "spark: each placement counts a spark")
	RunData.blackout_color = saved_blackout
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			if sb.grid[x][y] != null:
				sb.grid[x][y].free()
				sb.grid[x][y] = null
	sb.jelly_grid = []
	for _x in range(Board.GRID_WIDTH):
		var jcol: Array = []
		jcol.resize(Board.GRID_HEIGHT)
		jcol.fill(0)
		sb.jelly_grid.append(jcol)
	sb._spark_match_count = 3
	_check(int(sb.serialize().get("spark_count", -1)) == 3, "spark: counter saved mid-round")
	var sb2: Board = Board.new()
	sb2.grid = empty_grid.duplicate(true)
	sb2.deserialize({"grid": [], "jelly": [], "spark_count": 3})
	_check(sb2._spark_match_count == 3, "spark: counter restored on load")
	sb.free()
	sb2.free()


# --- Wider Selection voucher: shops offer 4 items (#143) ---------------------

func _test_wider_selection() -> void:
	var saved_vouchers: Array = RunData.purchased_vouchers
	var v: Dictionary = Vouchers.by_id(Vouchers.VOUCHER_WIDER_SELECTION)
	_check(not v.is_empty() and v.id == "wider_selection" and v.name == "Wider Selection", "143: Wider Selection is in the voucher catalog")
	_check(int(v.get("cost", 0)) == 150 and v.get("category", "") == "voucher",
		"143: Wider Selection costs 150 and is a voucher")
	_check(Vouchers.available([]).any(func(x): return x.id == "wider_selection"), "143: Wider Selection is offered while unowned")
	_check(not Vouchers.available(["wider_selection"]).any(func(x): return x.id == "wider_selection"), "143: Wider Selection is not offered once owned")
	var latin: bool = true
	for t in [str(v.get("name", "")), str(v.get("description", ""))]:
		for i in range(t.length()):
			latin = latin and t.unicode_at(i) <= 0xFF
	_check(latin, "143: Wider Selection text has no glyph above U+00FF")
	RunData.purchased_vouchers = []
	_check(RunData.effective_shop_offer_count() == 3, "143: a shop offers 3 items without the voucher")
	RunData.purchased_vouchers = [Vouchers.VOUCHER_WIDER_SELECTION]
	_check(RunData.effective_shop_offer_count() == 4, "143: a shop offers 4 items with the voucher")
	RunData.purchased_vouchers = [Vouchers.VOUCHER_NEGATIVE_MIRROR, Vouchers.VOUCHER_BARGAIN_HUNTER]
	_check(RunData.effective_shop_offer_count() == 3, "143: other vouchers leave the shop at 3 items")
	RunData.purchased_vouchers = saved_vouchers
	# Layout: 3 cards keep their old places; 4 cards plus the voucher card fit the
	# 1280-wide screen without overlapping each other.
	var shop_script = load("res://scripts/Shop.gd")
	var three: Array = shop_script.card_slots(3)
	_check(three == [Vector2(50, 280), Vector2(340, 280), Vector2(630, 280), Vector2(920, 280)], "143: three cards keep the old layout")
	for n in [3, 4]:
		var slots: Array = shop_script.card_slots(n)
		var ok: bool = slots.size() == n + 1
		for i in range(slots.size()):
			var r := Rect2(slots[i].x, 272.0, slots[i].y, 322.0)
			ok = ok and r.position.x >= 50.0 and r.end.x <= 1200.0 and slots[i].y >= 200.0
			if i > 0:
				ok = ok and slots[i].x >= slots[i - 1].x + slots[i - 1].y   # no overlap with the card on its left
		_check(ok, "143: %d cards + the voucher card fit side by side" % n)
	# Card4 exists in the scene with the same child nodes as Card1..3.
	var packed := load("res://scenes/Shop.tscn") as PackedScene
	var root: Node = packed.instantiate()
	var card4: Node = root.get_node_or_null("Card4")
	var kids_ok: bool = card4 != null
	if kids_ok:
		for nm in ["NameLabel", "TypeLabel", "DescLabel", "CostLabel", "BuyButton"]:
			kids_ok = kids_ok and card4.get_node_or_null(nm) != null
	_check(kids_ok, "143: Shop.tscn has Card4 with the card child nodes")
	root.free()


func _test_leftover_taper() -> void:
	RunData.purchased_vouchers = []
	_check(RunData.leftover_swap_gold(0) == 0, "taper: 0 swaps pay 0")
	_check(RunData.leftover_swap_gold(3) == 30, "taper: 3 swaps pay 10g each")
	_check(RunData.leftover_swap_gold(5) == 50, "taper: 5 swaps pay 50g")
	_check(RunData.leftover_swap_gold(10) == 55, "taper: 10 swaps pay 50g + 5x1g")
	_check(RunData.leftover_swap_gold(20) == 65, "taper: 20 swaps pay 50g + 15x1g")
	RunData.purchased_vouchers = [Vouchers.VOUCHER_GENEROUS_PENSION]
	_check(RunData.leftover_swap_gold(10) == 75, "taper: Generous Pension adds +2 to every swap (5x12 + 5x3)")


# --- Charged candies and chain lightning (#185) ------------------------------

# Open-board target test: every in-bounds cell is a valid target.
func _lightning_all_cells(c: Vector2i) -> bool:
	return c.x >= 0 and c.y >= 0 and c.x < Board.GRID_WIDTH and c.y < Board.GRID_HEIGHT


func _lightning_never(_c: Vector2i) -> bool:
	return false


func _lightning_always(_c: Vector2i) -> bool:
	return true


func _test_lightning() -> void:
	var all_cells: Callable = Callable(self, "_lightning_all_cells")
	var never: Callable = Callable(self, "_lightning_never")
	var always: Callable = Callable(self, "_lightning_always")
	_check(Lightning.chain_length() == 3 and Lightning.fork_count() == 1, "lightning: base is 3 hops, 1 bolt")
	_check(Lightning.POPS_PER_SWAP_CAP == 24, "lightning: cap is 24 pops per swap")
	# Random walk on an open board: exactly chain_length hops, each one 8-adjacent
	# to the cell before it, no cell hit twice, path starts at the origin.
	var walk_ok: bool = true
	var origin := Vector2i(3, 3)
	for s in range(60):
		seed(s)
		var res: Dictionary = Lightning.resolve([origin], all_cells, never, 3, 1, 24)
		var paths: Array = res.paths
		var hits: Array = res.hits
		if paths.size() != 1 or hits.size() != 3 or (paths[0] as Array).size() != 4 or paths[0][0] != origin:
			walk_ok = false
			continue
		var seen: Dictionary = {origin: true}
		for i in range(1, 4):
			var step: Vector2i = paths[0][i] - paths[0][i - 1]
			if maxi(absi(step.x), absi(step.y)) != 1 or seen.has(paths[0][i]) or hits[i - 1] != paths[0][i]:
				walk_ok = false
			seen[paths[0][i]] = true
	_check(walk_ok, "lightning: walks are 3 hops, 8-adjacent, no revisits")
	# Directions: over many seeds every one of the 8 neighbours gets picked as a first hop.
	var first_dirs: Dictionary = {}
	for s in range(200):
		seed(s)
		var r: Dictionary = Lightning.resolve([origin], all_cells, never, 1, 1, 24)
		first_dirs[(r.hits[0] as Vector2i) - origin] = true
	_check(first_dirs.size() == 8, "lightning: all 8 directions are used")
	# Boxed in: no valid neighbour = no hits and no path.
	var boxed: Dictionary = Lightning.resolve([origin], never, always, 3, 1, 24)
	_check((boxed.hits as Array).is_empty() and (boxed.paths as Array).is_empty(), "lightning: boxed-in origin hits nothing")
	# Corridor: only row 0 cells x 1..5 are targets; the walk follows it for exactly chain_length.
	var corridor := func(c: Vector2i) -> bool: return c.y == 0 and c.x >= 1 and c.x <= 5
	seed(1)
	var cr: Dictionary = Lightning.resolve([Vector2i(0, 0)], corridor, never, 3, 1, 24)
	_check(cr.hits == [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], "lightning: corridor walk runs exactly its chain length")
	var short := func(c: Vector2i) -> bool: return c.y == 0 and c.x >= 1 and c.x <= 2
	var sr: Dictionary = Lightning.resolve([Vector2i(0, 0)], short, never, 3, 1, 24)
	_check(sr.hits == [Vector2i(1, 0), Vector2i(2, 0)], "lightning: a walk that runs out of cells ends early")
	# Forks: two bolts from one origin, one shared no-revisit set.
	seed(5)
	var fk: Dictionary = Lightning.resolve([origin], all_cells, never, 3, 2, 24)
	var fk_uniq: Dictionary = {}
	for h in fk.hits:
		fk_uniq[h] = true
	_check((fk.paths as Array).size() == 2 and fk_uniq.size() == (fk.hits as Array).size() and (fk.hits as Array).size() == 6
		and fk.paths[0][0] == origin and fk.paths[1][0] == origin, "lightning: forks fire fork_count bolts from the origin")
	# Recursion only through charged candies: the hit (1,0) is charged, (2,0) is not.
	var row0 := func(c: Vector2i) -> bool: return c.y == 0 and c.x >= 1
	var charged_1_0 := func(c: Vector2i) -> bool: return c == Vector2i(1, 0)
	seed(2)
	var rc: Dictionary = Lightning.resolve([Vector2i(0, 0)], row0, charged_1_0, 1, 1, 24)
	_check(rc.hits == [Vector2i(1, 0), Vector2i(2, 0)] and (rc.paths as Array).size() == 2 and rc.paths[1][0] == Vector2i(1, 0),
		"lightning: a charged hit fires its own bolt")
	var rp: Dictionary = Lightning.resolve([Vector2i(0, 0)], row0, never, 1, 1, 24)
	_check(rp.hits == [Vector2i(1, 0)] and (rp.paths as Array).size() == 1, "lightning: a plain hit does not recurse")
	# Budget: stops at exactly the budget, even mid-bolt.
	seed(3)
	var small: Dictionary = Lightning.resolve([origin], all_cells, never, 3, 1, 2)
	_check((small.hits as Array).size() == 2, "lightning: a bolt stops when the budget runs out")
	var none: Dictionary = Lightning.resolve([origin], all_cells, never, 3, 1, 0)
	_check((none.hits as Array).is_empty(), "lightning: zero budget fires nothing")
	# Cap: every candy charged, so it chains until the 24-pop budget is spent.
	var cap_ok: bool = true
	for s in range(20):
		seed(s)
		var cap: Dictionary = Lightning.resolve([Vector2i(3, 3), Vector2i(4, 4)], all_cells, always, 3, 1, Lightning.POPS_PER_SWAP_CAP)
		var cap_uniq: Dictionary = {}
		for h in cap.hits:
			cap_uniq[h] = true
		if (cap.hits as Array).size() != 24 or cap_uniq.size() != 24:
			cap_ok = false
	_check(cap_ok, "lightning: an all-charged board stops at exactly 24 hits")


func _empty_board_grid() -> Array:
	var g: Array = []
	for _x in range(Board.GRID_WIDTH):
		var col: Array = []
		col.resize(Board.GRID_HEIGHT)
		g.append(col)
	return g


func _free_board_tiles(b: Board) -> void:
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			if b.grid[x][y] != null:
				b.grid[x][y].free()
				b.grid[x][y] = null


# The charged flag on Tile, matching, and the mid-round save (A1, A8).
func _test_charged_tile() -> void:
	var t: Tile = Tile.new()
	_tiles.append(t)
	_check(not t.is_charged, "charged: tiles start uncharged")
	t.set_charged(true)
	_check(t.is_charged and t.is_processing(), "charged: set_charged turns the flag and the flicker on")
	# _refresh_process keeps the redraw loop alive while any flag needs it.
	t.set_shiny(true)
	t.set_shiny(false)
	_check(t.is_processing(), "charged: clearing shiny does not stop a charged tile's flicker")
	t.set_charged(false)
	_check(not t.is_charged and not t.is_processing(), "charged: clearing the last flag stops processing")
	var sh: Tile = Tile.new()
	_tiles.append(sh)
	sh.set_shiny(true)
	sh.set_selected(true)
	sh.set_selected(false)
	_check(sh.is_processing(), "charged: deselecting a shiny tile keeps it processing")
	# Obstacles are never charged; a super keeps its charge.
	var b: Tile = Tile.new()
	_tiles.append(b)
	b.set_charged(true)
	b.set_bomb(true, 5)
	_check(not b.is_charged, "charged: becoming a bomb clears the charge")
	var cc: Tile = Tile.new()
	_tiles.append(cc)
	cc.set_charged(true)
	cc.set_cotton_candy(true)
	_check(not cc.is_charged, "charged: becoming cotton candy clears the charge")
	var su: Tile = Tile.new()
	_tiles.append(su)
	su.set_charged(true)
	su.mark_super("4", [])
	_check(su.is_charged and su.is_super, "charged: a super keeps its charge")
	# A charged candy matches like any other.
	RunData.blackout_color = -1
	var g: Array = _grid(["000"])
	(g[1][0] as Tile).set_charged(true)
	_check(BoardMatcher.find_all_matches(g).size() == 3, "charged: a charged candy still matches")
	# Save/load: "ch" written only for charged tiles, restored on load, absent = uncharged.
	var sb: Board = Board.new()
	sb.grid = _empty_board_grid()
	var cols: Array = []
	for _x in range(Board.GRID_WIDTH):
		var col: Array = []
		for _y in range(Board.GRID_HEIGHT):
			col.append(null)
		cols.append(col)
	cols[0][0] = {"t": 1, "ch": true}
	cols[0][1] = {"t": 2}
	cols[1][0] = {"t": 3, "su": true, "st": "4", "ef": [], "ch": true}
	sb.deserialize({"grid": cols, "jelly": []})
	_check((sb.grid[0][0] as Tile).is_charged and not (sb.grid[0][1] as Tile).is_charged
		and (sb.grid[1][0] as Tile).is_charged and (sb.grid[1][0] as Tile).is_super, "charged: deserialize restores the flag, missing key = uncharged")
	var data: Dictionary = sb.serialize()
	_check(data.grid[0][0].get("ch", false) == true and not data.grid[0][1].has("ch") and data.grid[1][0].get("ch", false) == true,
		"charged: serialize writes ch only for charged tiles")
	var sb2: Board = Board.new()
	sb2.grid = _empty_board_grid()
	sb2.deserialize(JSON.parse_string(JSON.stringify(data)))
	_check((sb2.grid[0][0] as Tile).is_charged and not (sb2.grid[0][1] as Tile).is_charged and (sb2.grid[1][0] as Tile).is_charged,
		"charged: round-trips through JSON")
	_free_board_tiles(sb)
	_free_board_tiles(sb2)
	sb.free()
	sb2.free()


# --- Stone (#116) -------------------------------------------------------------

func _stone_board() -> Board:
	var b: Board = Board.new()
	b.grid = _grid([])
	return b


# Drop the stone at `from` by `fall` cells: it trades places with the candy there, so the
# board stays full, and the board is told as a gravity pass tells it (#482).
func _drop_stone(b: Board, from: Vector2i, fall: int) -> void:
	var before: Dictionary = b._stone_cells()
	var stone: Tile = b.grid[from.x][from.y]
	b.grid[from.x][from.y] = b.grid[from.x][from.y + fall]
	b.grid[from.x][from.y + fall] = stone
	b._note_stone_falls(before)


# A stone that fell 2+ cells slams and breaks pieces around it (#482). Whole slam waves
# need a live tree: scenarios stone_slam* and the runner check stone_slams.
func _test_stone_slam() -> void:
	RunData.blackout_color = -1
	# [fall, Heavy Stones copies, pieces]
	for c in [[0, 0, 0], [1, 0, 0], [1, 3, 0], [2, 0, 2], [3, 0, 3], [4, 0, 4], [2, 1, 3], [3, 1, 4], [7, 1, 8], [7, 6, 8]]:
		_check(Upgrades.impact_pieces(c[0], c[1]) == c[2], "slam: a fall of %d with %d Heavy Stones breaks %d" % c, str(Upgrades.impact_pieces(c[0], c[1])))
	for c in [[1, 0], [2, 2], [3, 3], [4, 4]]:
		RunData.round_stats = {}
		var b: Board = _stone_board()
		b.spawn_stone(Vector2i(3, 1), 3)
		_drop_stone(b, Vector2i(3, 1), c[0])
		var land := Vector2i(3, 1 + int(c[0]))
		var wave: Dictionary = _lightning_wave()
		b._resolve_impacts(b._impact_sources(), wave)
		var hits: Array = wave.extra_destroys.keys()
		_check(hits.size() == c[1], "slam: a stone that fell %d breaks %d pieces" % c, str(hits))
		_check(hits.all(func(h: Vector2i) -> bool: return h != land and maxi(absi(h.x - land.x), absi(h.y - land.y)) == 1),
			"slam: only the 8 cells around the stone (fall %d)" % c[0], str(hits))
		var st: Dictionary = RunData._stats_cur()
		_check([st.impacts, st.impact_pops, st.impact_best, st.stone_fall_max] == [mini(c[1], 1), c[1], c[1], c[0]],
			"slam: round stats for a fall of %d" % c[0], str([st.impacts, st.impact_pops, st.impact_best, st.stone_fall_max]))
		_check(b._impact_sources().is_empty(), "slam: a stone slams once for its fall (%d)" % c[0])
		b.free()

	# Falls add up over the move, and are forgotten when it ends.
	var ab: Board = _stone_board()
	ab.spawn_stone(Vector2i(3, 1), 3)
	_drop_stone(ab, Vector2i(3, 1), 1)
	_check(ab._impact_sources().is_empty(), "slam: a fall of 1 is not enough")
	_drop_stone(ab, Vector2i(3, 2), 1)
	_check(ab._impact_sources() == [{"cell": Vector2i(3, 3), "count": 2}], "slam: two falls of 1 in one move count as 2", str(ab._impact_sources()))
	ab.free()
	ab = _stone_board()
	ab.spawn_stone(Vector2i(3, 1), 3)
	_drop_stone(ab, Vector2i(3, 1), 1)
	ab._stones_crushed[ab._stone_at(Vector2i(3, 2)).get_instance_id()] = true
	ab._resolve_cascade()   # nothing to match, crush or slam: the move ends
	_drop_stone(ab, Vector2i(3, 2), 1)
	_check(ab._impact_sources().is_empty(), "slam: a fall of 1 is not carried into the next move")
	_check(ab._crush_sources("down").size() == 1, "crush: and in the next move the stone can crush again")
	ab.free()
	# A Paint repaint still to come holds the move open.
	ab = _stone_board()
	ab.spawn_stone(Vector2i(3, 1), 3)
	_drop_stone(ab, Vector2i(3, 1), 1)
	ab._paint_pending = true
	ab._impact_budget = 1
	ab._stones_crushed[ab._stone_at(Vector2i(3, 2)).get_instance_id()] = true
	ab._resolve_cascade()
	_drop_stone(ab, Vector2i(3, 2), 1)
	_check(ab._impact_sources().size() == 1 and ab._impact_budget == 1, "slam: Paint's follow-up adds to the same totals and shares the limit")
	ab._paint_after_swap()
	_check(ab._impact_sources().is_empty() and ab._impact_budget == Board.IMPACTS_PER_MOVE, "slam: the totals and the limit end with Paint")
	ab.free()

	# Once it starts to fall, a stone crushes the candies under it.
	# [cells fallen, Heavy Stones, what is in the way at row 5, direction, cells crushed]
	for c in [[0, 0, "", "down", []], [1, 0, "", "down", [4, 5]], [1, 1, "", "down", [4, 5, 6]], [1, 6, "", "down", [4, 5, 6, 7]],
			[1, 0, "stone", "down", [4]], [1, 0, "bomb", "down", [4]], [1, 0, "cotton", "down", [4]], [1, 0, "hole", "down", [4, 6]],
			[1, 0, "super", "down", [4, 5]], [1, 0, "", "up", [2, 1]]]:
		RunData.upgrade_counts = {"heavy_stones": c[1]}
		var kb: Board = _stone_board()
		var start := Vector2i(3, 3 - int(c[0]))
		kb.spawn_stone(start, 3)
		if c[0] > 0:
			_drop_stone(kb, start, c[0])
		var at: Tile = kb.grid[3][5]
		match c[2]:
			"stone": kb.spawn_stone(Vector2i(3, 5), 3)
			"bomb": at.set_bomb(true, 5)
			"cotton": at.set_cotton_candy(true)
			"super": at.mark_super(BoardMatcher.SHAPE_SQUARE, [])
			"hole":
				at.free()
				kb.grid[3][5] = null
		var crushes: Array = kb._crush_sources(c[3])
		var rows: Array = crushes[0].path.map(func(v: Vector2i) -> int: return v.y) if not crushes.is_empty() else []
		_check(rows == c[4], "crush: fell %d, %d Heavy Stones, '%s' in the way, %s: rows %s" % c, str(rows))
		var kw: Dictionary = _lightning_wave()
		kb._resolve_crushes(crushes, kw)
		_check(kw.extra_destroys.size() == c[4].size() and kb._crush_sources(c[3]).is_empty(), "crush: they pop with the wave, once per move")
		kb.free()
	RunData.upgrade_counts = {}
	ab = _stone_board()
	ab.spawn_stone(Vector2i(3, 1), 3)
	_drop_stone(ab, Vector2i(3, 1), 1)
	ab._impact_budget = 0
	_check(ab._crush_sources("down").is_empty(), "crush: none once the move's slams are used up")
	ab.free()

	# A stone that came with the refill has no fall to count.
	ab = _stone_board()
	var none: Dictionary = ab._stone_cells()
	ab.spawn_stone(Vector2i(3, 5), 3)
	ab._note_stone_falls(none)
	_check(ab._impact_sources().is_empty(), "slam: a stone that just arrived does not slam")
	ab.free()

	# What a slam can break: no bombs or cotton candy; other stones yes.
	ab = _stone_board()
	ab.spawn_stone(Vector2i(0, 5), 3)
	_drop_stone(ab, Vector2i(0, 5), 2)   # lands in the corner: three neighbours
	(ab.grid[0][6] as Tile).set_bomb(true, 5)
	(ab.grid[1][6] as Tile).set_cotton_candy(true)
	(ab.grid[1][7] as Tile).set_bomb(true, 5)
	_check(ab._impact_sources().is_empty(), "slam: nothing breakable around it, no slam")
	(ab.grid[1][7] as Tile).set_bomb(false, 0)
	ab.spawn_stone(Vector2i(1, 7), 2)
	var cw: Dictionary = _lightning_wave()
	ab._resolve_impacts(ab._impact_sources(), cw)
	_check(cw.extra_destroys.keys() == [Vector2i(1, 7)], "slam: it kept its fall, and hits the stone beside it", str(cw.extra_destroys.keys()))
	ab.free()

	# Two stones after the same piece: one gets it, the other keeps its fall and the budget.
	ab = _stone_board()
	for x in [0, 1]:
		ab.spawn_stone(Vector2i(x, 5), 3)
		_drop_stone(ab, Vector2i(x, 5), 2)
	for c in [Vector2i(0, 6), Vector2i(1, 6), Vector2i(2, 6), Vector2i(2, 7)]:
		(ab.grid[c.x][c.y] as Tile).set_bomb(true, 5)
	(ab.grid[1][6] as Tile).set_bomb(false, 0)
	(ab.grid[0][7] as Tile).set_stone(false)
	(ab.grid[0][7] as Tile).set_bomb(true, 5)   # only (1,6) is left to break
	var pair: Dictionary = _lightning_wave()
	pair.extra_destroys[Vector2i(1, 6)] = true
	ab._resolve_impacts([{"cell": Vector2i(1, 7), "count": 2}], pair)
	_check(pair.extra_destroys.size() == 1 and ab._impact_sources().size() == 1 and ab._impact_budget == Board.IMPACTS_PER_MOVE,
		"slam: a piece already popping is not picked again, and an empty slam costs nothing")
	ab.free()

	# At most 6 a move, the longest falls first.
	ab = _stone_board()
	for x in range(8):
		ab.spawn_stone(Vector2i(x, 0), 3)
	for x in range(8):
		_drop_stone(ab, Vector2i(x, 0), [2, 3, 4, 5, 6, 7, 2, 3][x])
	var sources: Array = ab._impact_sources()
	_check(sources.map(func(i: Dictionary) -> int: return i.count) == [7, 6, 5, 4, 3, 3], "slam: 8 fallen stones give 6 slams, longest first", str(sources))
	ab._resolve_impacts(sources, _lightning_wave())
	ab.spawn_stone(Vector2i(0, 0), 3)
	_drop_stone(ab, Vector2i(0, 0), 5)
	_check(ab._impact_sources().is_empty(), "slam: the 7th slam of a move does nothing")
	ab.free()

	# A board without fallen stones draws no random number.
	ab = _stone_board()
	ab.spawn_stone(Vector2i(3, 1), 3)
	_drop_stone(ab, Vector2i(3, 1), 1)
	seed(482)
	var want: int = randi()
	seed(482)
	ab._resolve_impacts(ab._impact_sources(), _lightning_wave())
	_check(randi() == want, "slam: no fall of 2, no random draw")
	ab.free()

	# The Feedback screen's numbers: slams / most pieces from one / longest fall.
	_check(RunData.slam_note({}) == "" and RunData.slam_note({"impacts": 0, "stone_fall_max": 1}) == "", "slam: rounds without a slam say nothing")
	_check(RunData.slam_note({"impacts": 2, "impact_best": 4, "stone_fall_max": 5}) == " slam2/4/5", "slam: the round note")
	RunData.round_stats = {"hist": [{"impacts": 2.0, "impact_best": 4.0, "stone_fall_max": 5.0}, {}]}
	_check(RunData.round_stats_summary().count("slam2/4/5") == 1, "slam: the summary names it in the round that had one", RunData.round_stats_summary())

	# The overlay is safe outside the tree.
	var ov: SlamOverlay = SlamOverlay.new()
	ov.play([{"cell": Vector2i(1, 1), "hits": [Vector2i(2, 1)]}], func(c: Vector2i) -> Vector2: return Vector2(c), 72.0, 0.3)
	_check(not ov.is_playing(), "slam overlay: outside the tree play() is a safe no-op")
	ov.free()


# Digging under a stone drops it instead of cracking it, and a slam does not hurt the
# stone that made it (#482).
func _test_stone_digging() -> void:
	# [empty cells below, direction, direct hit, breaks]
	for c in [[2, "down", false, false], [1, "down", false, false], [2, "down", true, true],
			[2, "", false, true], [2, "right", false, true]]:
		var b: Board = _stone_board()
		b.spawn_stone(Vector2i(3, 3), 1)
		var cleared: Array = []
		for i in range(c[0]):
			var cell := Vector2i(3, 4 + i)
			b.grid[3][cell.y].free()
			b.grid[3][cell.y] = null
			cleared.append(cell)
		var direct: Array = [Vector2i(3, 3)] if c[2] else []
		var broken: Array = b._hit_stone_cells(cleared, direct, {}, c[1])
		_check((not broken.is_empty()) == c[3], "dig: a 1-hit stone over %d empty cells, gravity '%s', direct hit %s: breaks %s" % c, str(broken))
		b.free()
	# Sideways: the cells between the stone and the floor count, not the ones under it.
	var sb: Board = _stone_board()
	sb.spawn_stone(Vector2i(3, 3), 1)
	for x in [1, 2]:
		sb.grid[x][3].free()
		sb.grid[x][3] = null
	_check(sb._hit_stone_cells([Vector2i(2, 3), Vector2i(1, 3)], [], {}, "left").is_empty(), "dig: it follows gravity sideways")
	_check(sb._hit_stone_cells([Vector2i(2, 3), Vector2i(1, 3)], [], {}, "up").size() == 1, "dig: and only that way")
	sb.free()
	# A frozen candy stays put and the stone falls past it (#156): 1 empty cell, 2 cells down.
	var fb: Board = _stone_board()
	fb.spawn_stone(Vector2i(3, 3), 1)
	(fb.grid[3][4] as Tile).set_freeze(3)
	fb.grid[3][5].free()
	fb.grid[3][5] = null
	_check(fb._hit_stone_cells([Vector2i(2, 3)], [], {}, "down").is_empty(), "dig: a fall past a frozen candy counts in full")
	fb.free()
	# Stacked stones: when the lower one breaks, the one above falls in the same step.
	# [hits of the lower stone, direct hits, cells that break, hits left on the upper one]
	for c in [[1, [], [Vector2i(3, 3)], 2], [2, [], [], 1], [2, [Vector2i(3, 3)], [], 1], [1, [Vector2i(3, 2)], [Vector2i(3, 3)], 1]]:
		for flip in [false, true]:   # the same stack, listed from either end
			var tb: Board = _stone_board()
			tb.spawn_stone(Vector2i(3, 2), 2)
			tb.spawn_stone(Vector2i(3, 3), c[0])
			var dug: Array = [Vector2i(2, 3), Vector2i(2, 2)]
			for cell in dug:
				tb.grid[cell.x][cell.y].free()
				tb.grid[cell.x][cell.y] = null
			if flip:
				dug.reverse()
			var gone: Array = tb._hit_stone_cells(dug, c[1], {}, "down")
			var left: int = (tb.grid[3][2] as Tile).stone_hp
			_check(gone == c[2] and left == c[3], "dig: stacked stones, lower one %d hits, direct %s" % [c[0], c[1]], "%s, upper %d" % [gone, left])
			tb.free()
	# The same with gravity going up, where the floor is the other end.
	var ub: Board = _stone_board()
	ub.spawn_stone(Vector2i(3, 3), 1)
	ub.spawn_stone(Vector2i(3, 4), 1)
	_check(ub._hit_stone_cells([Vector2i(2, 3), Vector2i(2, 4)], [], {}, "up") == [Vector2i(3, 3)], "dig: stacked stones follow gravity too")
	ub.free()
	# A Geode that leaves glass where the lower stone broke holds the upper one up, so it is
	# cracked; a seed lies under the candies and does not, unless the cell had one: then it is
	# glass. [forced drop, seed already there, hits left on the upper stone, what is left]
	RunData.permanent_items = ["geode"]
	for c in [["glass", false, 1, "glass"], ["seed", false, 2, "seed"], ["seed", true, 1, "glass"]]:
		var kb: Board = _stone_board()
		kb.geode_chance_override = 1.0
		kb.geode_kind_override = c[0]
		if c[1]:
			kb.place_seed(Vector2i(3, 3), SeedData.COMMON)
		kb.spawn_stone(Vector2i(3, 2), 2)
		kb.spawn_stone(Vector2i(3, 3), 1)
		var out: Array = kb._hit_stone_cells([Vector2i(2, 3), Vector2i(2, 2)], [], {}, "down")
		_check(out == [Vector2i(3, 3)] and (kb.grid[3][2] as Tile).stone_hp == c[2], "dig: Geode drops %s (seed there: %s), upper stone keeps %d" % c.slice(0, 3), str(out))
		kb.geode_kind_override = "seed" if c[0] == "glass" else "glass"   # the drop is already rolled
		kb._break_stones(out)
		var left_glass: bool = kb.grid[3][3] != null and (kb.grid[3][3] as Tile).is_glass
		_check(left_glass == (c[3] == "glass") and kb.seeds.has(Vector2i(3, 3)) == (c[3] == "seed" or c[1]), "dig: and leaves the %s it rolled" % c[3])
		kb.free()
	RunData.permanent_items = []
	# A consumable digs the same way.
	var cb: Board = _stone_board()
	cb.jelly_grid = []
	for _x in range(Board.GRID_WIDTH):
		cb.jelly_grid.append([0, 0, 0, 0, 0, 0, 0, 0])
	cb.spawn_stone(Vector2i(3, 3), 3)
	for y in [4, 5]:
		cb.grid[3][y].free()
		cb.grid[3][y] = null
	cb._damage_jelly_for_consumable([Vector2i(3, 4), Vector2i(3, 5)])
	_check((cb.grid[3][3] as Tile).stone_hp == 3, "dig: a consumable that digs under a stone does not crack it")
	cb._damage_jelly_for_consumable([Vector2i(3, 4), Vector2i(3, 5)], [], "right")
	_check((cb.grid[3][3] as Tile).stone_hp == 2, "dig: unless the board falls another way")
	cb.free()
	# Landing stone (3,3) broke (3,2) and (4,3); (3,1) and (5,3) are other stones.
	var lb: Board = _stone_board()
	for c in [Vector2i(3, 3), Vector2i(3, 1), Vector2i(5, 3)]:
		lb.spawn_stone(c, 3)
	var owner: Dictionary = {Vector2i(3, 2): Vector2i(3, 3), Vector2i(4, 3): Vector2i(3, 3)}
	var hp: Callable = func() -> Array: return [Vector2i(3, 3), Vector2i(3, 1), Vector2i(5, 3)].map(func(c: Vector2i) -> int: return (lb.grid[c.x][c.y] as Tile).stone_hp)
	lb._hit_stone_cells([Vector2i(3, 2), Vector2i(4, 3)], [], owner)
	_check(hp.call() == [3, 2, 2], "slam: the pieces it broke hit other stones once, not the one that landed", str(hp.call()))
	lb._hit_stone_cells([Vector2i(3, 2), Vector2i(2, 3)], [], owner)
	_check(hp.call() == [2, 1, 2], "slam: a piece it did not break still hits the stone that landed", str(hp.call()))
	lb._hit_stone_cells([Vector2i(3, 2)], [Vector2i(3, 3)], owner)
	_check(hp.call()[0] == 1, "slam: and so does another stone's slam", str(hp.call()))
	lb.free()


# The stone build's shop upgrades (#482): who sees them, prices, limits, numbers, texts.
func _test_stone_build() -> void:
	RunData.joker_slots = []
	RunData.upgrade_counts = {}
	var boosters: Array = ["heavy_stones", "dense_ore", "rockslide", "bedrock", "pickaxe"]
	var offered: Callable = func() -> Array: return boosters.filter(func(id: String) -> bool: return Upgrades.offerable(id))
	_check(Upgrades.offerable("stone_starter") and offered.call().is_empty(), "stone build: with nothing owned only the Boulder is offered", str(offered.call()))
	RunData.joker_slots = ["stonemason"]
	_check(Upgrades.offerable("stone_starter") and offered.call() == boosters, "stone build: the Stonemason opens every booster", str(offered.call()))
	RunData.joker_slots = []
	RunData.upgrade_counts = {"stone_starter": 1}
	_check(Upgrades.offerable("stone_starter") and offered.call() == boosters, "stone build: so does the Boulder", str(offered.call()))
	RunData.upgrade_counts = {"dense_ore": 1}
	_check("".join(Upgrades.owned_lines()).contains("needs the Stonemason joker or the Boulder upgrade"), "stone build: an owned booster says what it needs", "".join(Upgrades.owned_lines()))

	# [id, first price, second price, copy limit (0 = none)]
	for row in [["stone_starter", 30, 45, 6], ["heavy_stones", 90, 135, 6], ["dense_ore", 45, 68, 0], ["rockslide", 45, 68, 4], ["bedrock", 45, 68, 4], ["pickaxe", 30, 45, 0]]:
		var id: String = row[0]
		_check(Upgrades.cost_of(id, 0) == row[1] and Upgrades.cost_of(id, 1) == row[2], "stone build: %s costs %d, then %d" % row.slice(0, 3))
		RunData.upgrade_counts = {"stone_starter": 1}
		RunData.upgrade_counts[id] = maxi(int(row[3]), 50 if row[3] == 0 else 0)
		_check(Upgrades.offerable(id) == (row[3] == 0), "stone build: %s copy limit %d" % [id, row[3]])
		for ch in String(Upgrades.by_id(id).description) + Upgrades.status_line(id, 1):
			if ch.unicode_at(0) > 255:
				_check(false, "stone build: %s uses a glyph the web font lacks" % id, ch)

	# Boulder: every 8th match, 1 sooner per extra copy and per Rockslide, never under 3.
	for c in [[0, 0, 0], [0, 4, 0], [1, 0, 8], [2, 0, 7], [6, 0, 3], [9, 0, 3], [1, 1, 7], [1, 4, 4], [3, 4, 3], [1, 9, 4]]:
		_check(Upgrades.stone_interval(c[0], c[1]) == c[2], "boulder: %d copies and %d Rockslide: every %d" % c, str(Upgrades.stone_interval(c[0], c[1])))
	RunData.upgrade_counts = {"stone_starter": 2, "rockslide": 4}
	_check(not Upgrades.offerable("stone_starter"), "boulder: not offered once another copy does nothing")
	_check(Upgrades.status_line("stone_starter", 2) == "Owned: 2 · every 3 matches (max)", "boulder: status line at the shortest interval", Upgrades.status_line("stone_starter", 2))
	for c in [[1, 0, 1], [2, 0, 2], [1, 1, 2], [2, 1, 3], [3, 2, 3]]:
		_check(Upgrades.arrival_hits(c[0], c[1]) == c[2], "dense ore: a %d-hit stone arrives with %d copies as %d" % c)
	for c in [[1, 1, 20], [2, 1, 60], [3, 1, 150], [3, 2, 300], [3, 0, 0]]:
		_check(Upgrades.ore_points(c[0], c[1]) == c[2], "dense ore: a %d-hit stone with %d copies pays %d" % c)
	for c in [[0, 4], [1, 6], [4, 12], [9, 12]]:
		_check(Upgrades.stone_cap(c[0]) == c[1], "rockslide: %d copies allow %d stones" % c)
	RunData.upgrade_counts = {}
	for c in [["stone_starter", 0, "Owned: 0 · next: every 8 matches"], ["stone_starter", 1, "Owned: 1 · every 8 matches (next: 7)"], ["stone_starter", 6, "Owned: 6 · every 3 matches (max)"],
			["heavy_stones", 0, "Owned: 0 · next: +1 crush and slam"], ["heavy_stones", 6, "Owned: 6 · +6 crush and slam (max)"],
			["dense_ore", 1, "Owned: 1 · 20 / 60 / 150 points (next: 40 / 120 / 300)"],
			["rockslide", 1, "Owned: 1 · up to 6 stones (next: 8)"], ["rockslide", 4, "Owned: 4 · up to 12 stones (max)"],
			["bedrock", 0, "Owned: 0 · next: 1 at round start"], ["bedrock", 4, "Owned: 4 · 4 at round start (max)"]]:
		_check(Upgrades.status_line(c[0], c[1]) == c[2], "stone build: %s status line, %d owned" % [c[0], c[1]], Upgrades.status_line(c[0], c[1]))
	for text in [Items.by_id("geode").description, Items.by_id("gold_seam").description, Jokers.by_id("quarry").description]:
		_check(String(text).contains("Stones come from Stonemason or the Boulder upgrade."), "stone build: every stone effect says where stones come from", text)


# The stone upgrades on a board: Boulder, Bedrock, Rockslide and Dense Ore's tougher stones (#482).
func _test_stone_build_board() -> void:
	RunData.blackout_color = -1
	RunData.joker_slots = []
	RunData.upgrade_counts = {}
	RunData.round_stats = {}
	var stones: Callable = func(b: Board) -> Array: return b._stone_cells().values()
	var group: Dictionary = {"cells": [Vector2i(0, 7), Vector2i(1, 7), Vector2i(2, 7)]}
	var b: Board = _stone_board()
	b.jelly_grid = range(Board.GRID_WIDTH).map(func(_x: int) -> Array: return [0, 0, 0, 0, 0, 0, 0, 0])

	# No copies: no stone, no count, no random draw.
	seed(482)
	var next: int = randi()
	seed(482)
	for _i in range(20):
		b._apply_growth_upgrades([group])
	b.bedrock_round_start()
	var plain := Tile.new()
	_check(not b._stonemason_roll(plain) and randi() == next and b.count_stones() == 0 and int(b.serialize().stone_count) == 0,
		"stone build: no copies, no effect and no random draw")
	plain.free()

	# Boulder: the 8th match, and no sooner; a 2-hit stone in the half farthest from the floor.
	RunData.upgrade_counts = {"stone_starter": 1}
	b._apply_growth_upgrades([group, group, group, group, group, group, group])
	_check(b.count_stones() == 0, "boulder: seven matches bring no stone")
	b._apply_growth_upgrades([group])
	var at: Array = stones.call(b)
	_check(at.size() == 1 and at[0].y < 4 and b._stone_at(at[0]).stone_hp == 2, "boulder: the 8th match makes a 2-hit stone in the top half", str(at))
	_check(int(RunData._stats_cur().upgrade_stones) == 1 and int(b.serialize().stone_count) == 0, "boulder: counted, and the count starts over")
	for c in [["up", func(s: Vector2i) -> bool: return s.y >= 4], ["left", func(s: Vector2i) -> bool: return s.x >= 4], ["right", func(s: Vector2i) -> bool: return s.x < 4]]:
		var sb: Board = _stone_board()
		sb._stone_match_count = 7
		sb._apply_growth_upgrades([group], c[0])
		_check(stones.call(sb).size() == 1 and c[1].call(stones.call(sb)[0]), "boulder: far from the floor when gravity runs %s" % c[0], str(stones.call(sb)))
		_free_board_tiles(sb)
		sb.free()

	# At the limit of 4 one stone is owed, however many matches go by, and comes later.
	for x in range(8):
		if b.count_stones() < 4:
			b.spawn_stone(Vector2i(x, 6), 1)
	for _i in range(30):
		b._apply_growth_upgrades([group])
	_check(b.count_stones() == 4 and int(b.serialize().stone_count) == 8, "boulder: no 5th stone, one is owed", "%d, %s" % [b.count_stones(), b.serialize().stone_count])
	for s in stones.call(b).slice(0, 2):
		b._stone_at(s).set_stone(false)
	b._apply_growth_upgrades([group])
	_check(b.count_stones() == 3 and int(b.serialize().stone_count) == 1, "boulder: exactly the one it owed", "%d, %s" % [b.count_stones(), b.serialize().stone_count])
	_free_board_tiles(b)

	# Only plain candies turn: everything else is left alone, the near half is the fallback.
	b.grid = _grid([])
	var specials: Array = [func(t: Tile): t.set_shiny(true), func(t: Tile): t.set_charged(true), func(t: Tile): t.set_glass(true),
			func(t: Tile): t.set_wildcard(true), func(t: Tile): t.set_bomb(true, 4), func(t: Tile): t.set_cotton_candy(true),
			func(t: Tile): t.set_freeze(3), func(t: Tile): t.mark_super(BoardMatcher.SHAPE_4, [])]
	for x in range(8):
		for y in range(8):
			if Vector2i(x, y) != Vector2i(5, 6):
				specials[(x + y) % 8].call(b.grid[x][y])
	b._stone_match_count = 7
	b._apply_growth_upgrades([group])
	_check(stones.call(b) == [Vector2i(5, 6)], "boulder: takes the only plain candy", str(stones.call(b)))
	b._stone_match_count = 7
	b._apply_growth_upgrades([group])
	_check(b.count_stones() == 1 and b._stone_match_count == 8, "boulder: with no plain candy left the stone is owed")
	_free_board_tiles(b)
	b.grid = _grid([])
	for x in range(8):
		for y in range(8):
			(b.grid[x][y] as Tile).set_type(2 if Vector2i(x, y) != Vector2i(1, 1) else 0)
	RunData.blackout_color = 2
	b._stone_match_count = 7
	b._apply_growth_upgrades([group])
	_check(stones.call(b) == [Vector2i(1, 1)], "boulder: never a Blackout candy", str(stones.call(b)))
	RunData.blackout_color = -1
	_free_board_tiles(b)

	# The count survives a mid-round save.
	b.grid = _grid([])
	b._stone_match_count = 5
	var saved: Dictionary = JSON.parse_string(JSON.stringify(b.serialize()))
	for c in [[saved, 5, "a round trip keeps it"], [{"grid": [], "jelly": []}, 0, "a save without it starts at 0"], [{"grid": [], "jelly": [], "stone_count": -3}, 0, "a bad value is 0"]]:
		var lb: Board = Board.new()
		lb.grid = _empty_board_grid()
		lb.deserialize(c[0])
		_check(lb._stone_match_count == c[1], "boulder save: %s" % c[2], str(lb._stone_match_count))
		_free_board_tiles(lb)
		lb.free()
	_free_board_tiles(b)

	# Bedrock: a stone per copy at round start, in the half farthest from the floor, and a move is left.
	for c in [[1, "down", 0], [4, "down", 0], [9, "up", 1]]:
		b.grid = _grid([])
		b.pending_gravity_direction = c[1]
		RunData.round_stats = {}
		RunData.upgrade_counts = {"bedrock": c[0], "dense_ore": c[2]}
		b.bedrock_round_start()
		var want: int = mini(c[0], 4)
		_check(stones.call(b).size() == want and int(RunData._stats_cur().bedrock_stones) == want, "bedrock: %d copies, %d stones" % [c[0], want], str(stones.call(b)))
		_check(stones.call(b).all(func(s: Vector2i) -> bool: return (s.y < 4) == (c[1] == "down") and b._stone_at(s).stone_hp == 2 + c[2]),
			"bedrock: 2 hits (3 with Dense Ore), far from the floor (%s)" % c[1], str(stones.call(b)))
		_check(BoardMatcher.has_valid_move(b.grid), "bedrock: the round starts with a move")
		_free_board_tiles(b)
	b.pending_gravity_direction = "down"

	# Rockslide: 5% more per refill with a Stonemason, nothing without, and 2 more stones.
	b.grid = _empty_board_grid()
	for c in [[[], 4, 0, 0], [["stonemason"], 0, 60, 140], [["stonemason"], 4, 255, 345]]:
		RunData.joker_slots = c[0]
		RunData.upgrade_counts = {"rockslide": c[1]}
		seed(482)
		var made: int = 0
		for _i in range(1000):
			var t := Tile.new()
			made += 1 if b._stonemason_roll(t) else 0
			t.free()
		_check(made >= c[2] and made <= c[3], "rockslide: %d copies with jokers %s, %d of 1000 refills are stones" % [c[1], c[0], made])
	RunData.joker_slots = ["stonemason"]
	RunData.upgrade_counts = {"rockslide": 1}
	b.grid = _grid([])
	b.stone_chance_override = 1.0
	for x in range(5):
		b.spawn_stone(Vector2i(x, 0), 1)
	for want in [true, false]:
		var t := Tile.new()
		_check(b._stonemason_roll(t) == want, "rockslide: a 6th stone fits, a 7th does not")
		t.free()
		b.spawn_stone(Vector2i(5, 0), 1)
	_free_board_tiles(b)
	# Dense Ore: refilled stones arrive tougher.
	b.grid = _empty_board_grid()
	RunData.upgrade_counts = {"dense_ore": 1}
	seed(482)
	var hits: Dictionary = {}
	for _i in range(200):
		var t := Tile.new()
		b._stonemason_roll(t)
		hits[t.stone_hp] = true
		t.free()
	_check(hits.size() == 2 and hits.has(2) and hits.has(3), "dense ore: Stonemason stones arrive with 2 or 3 hits", str(hits.keys()))
	b.free()
	RunData.joker_slots = []
	RunData.upgrade_counts = {}


# Dense Ore (#482): a broken stone scores, through the multipliers of the wave that broke it.
func _test_dense_ore() -> void:
	RunData.blackout_color = -1
	RunData.joker_slots = []
	RunData.permanent_items = ["first_strike"]
	RunData.first_strike_used = false
	RunData.sugar_rush_charges = 0
	var break_stones: Callable = func(b: Board) -> void:
		for c in [[Vector2i(1, 1), 1], [Vector2i(3, 3), 2], [Vector2i(5, 5), 3]]:
			b.spawn_stone(c[0], c[1])
		b._break_stones([Vector2i(1, 1), Vector2i(3, 3), Vector2i(5, 5)])
	for copies in [0, 1, 2]:
		RunData.round_stats = {}
		RunData.upgrade_counts = {"dense_ore": copies}
		var b: Board = _stone_board()
		b._score_wave([Vector2i(0, 0)], _lightning_wave().merged({"touch": true}, true))
		break_stones.call(b)
		var wave: Dictionary = _lightning_wave()
		wave.score_mirror_mult = 2.0
		var got: int = b._score_late(wave)
		_check(got == 460 * copies and b.score == got, "dense ore: 1, 2 and 3-hit stones pay 230 a copy, x2 for the wave (%d copies)" % copies, "%d, %d" % [got, b.score])
		_check(int(RunData._stats_cur().ore_points) == 230 * copies, "dense ore: the stat holds the base points")
		var last: Array = b.last_trace.rows().back()
		_check(b.last_trace.gained == 10 + got and (copies == 0 or last.slice(0, 2) == ["Dense Ore", "+%d" % got]), "dense ore: a line of its own in the Last wave view", str(last))
		_check(b._score_late(wave) == 0 and wave.bonus_chips == 0, "dense ore: each stone pays once, and the wave is left as it was")
		_check(not RunData.first_strike_used, "dense ore: does not use up First Strike")
		_free_board_tiles(b)
		b.free()
	# A wave that broke only stones gets an account of its own, not a line on the last one.
	RunData.upgrade_counts = {"dense_ore": 1}
	var ob: Board = _stone_board()
	ob._score_wave([Vector2i(0, 0)], _lightning_wave().merged({"touch": true}, true))   # keeps First Strike out of it
	var before: ScoreTrace = ob.last_trace
	var only_stones: Dictionary = _lightning_wave()
	ob._score_wave([], only_stones)
	ob.spawn_stone(Vector2i(1, 1), 1)
	ob._break_stones([Vector2i(1, 1)])
	ob._score_late(only_stones)
	_check(before.gained == 10 and ob.last_trace != before and ob.last_trace.gained == 20 and ob.last_trace.rows() == [["Dense Ore", "+20", 20.0]], "dense ore: a wave of stones alone does not add to the wave before it", str(ob.last_trace.rows()))
	_free_board_tiles(ob)
	ob.free()
	# An item's stones pay too; the no-moves crumble does not.
	RunData.upgrade_counts = {"dense_ore": 1}
	var ib: Board = _stone_board()
	ib.jelly_grid = range(Board.GRID_WIDTH).map(func(_x: int) -> Array: return [0, 0, 0, 0, 0, 0, 0, 0])
	ib.spawn_stone(Vector2i(3, 3), 1)
	ib._damage_jelly_for_consumable([Vector2i(2, 3)])
	_check(ib.score == 20, "dense ore: a stone an item breaks pays", str(ib.score))
	ib.spawn_stone(Vector2i(5, 5), 3)
	_drop_stone(ib, Vector2i(5, 5), 2)
	ib._crumble_all_stones()
	_check(ib._score_late(_lightning_wave()) == 0 and ib.score == 20 and ib._impact_sources().is_empty(), "stone build: the no-moves crumble pays nothing and slams nothing")
	ib.free()
	RunData.permanent_items = []
	RunData.upgrade_counts = {}


# Minefield bombs (#390): each rolls 3 to 5 swaps, and one placed during a swap keeps
# its full timer until the next one. Blasts need a live tree: scenarios minefield_*.
func _test_minefield_timers() -> void:
	var b: Board = _stone_board()
	var rolled: Dictionary = {}
	for i in range(200):
		b.spawn_bomb()
		for x in range(Board.GRID_WIDTH):
			for y in range(Board.GRID_HEIGHT):
				var t: Tile = b.grid[x][y] as Tile
				if t.is_bomb:
					rolled[t.bomb_timer] = true
					t.set_bomb(false, 0)
	var seen: Array = rolled.keys()
	seen.sort()
	_check(seen == [3, 4, 5], "minefield: bombs roll 3, 4 or 5 swaps, got %s" % str(seen))
	b._fresh_bombs.clear()
	(b.grid[0][0] as Tile).set_bomb(true, 5)
	b.grid[4][0].set_bomb(true, 4)
	b._fresh_bombs[b.grid[4][0].get_instance_id()] = true
	b.tick_bomb_timers()
	_check((b.grid[0][0] as Tile).bomb_timer == 4 and (b.grid[4][0] as Tile).bomb_timer == 4,
		"minefield: a bomb placed during this swap does not tick on it")
	b._fresh_bombs.clear()   # what the next swap does first
	b.tick_bomb_timers()
	_check((b.grid[0][0] as Tile).bomb_timer == 3 and (b.grid[4][0] as Tile).bomb_timer == 3,
		"minefield: from the next swap on it ticks like the others")
	_check(not b._bombs_detonating, "minefield: nothing to wait for while no bomb runs out")
	_free_board_tiles(b)


# A blast leaves no finished match (#408): plain candies are recolored, special ones kept.
func _test_blast_no_ready_match() -> void:
	RunData.joker_slots = []
	RunData.blackout_color = -1
	var left: int = 0
	var lost: int = 0
	var recolored: int = 0
	var strays: int = 0
	for i in range(40):
		seed(408 + i)
		var b: Board = _stone_board()
		# Row 0: a super, glass, plain. Row 3: shiny, charged, plain. Row 6: only glass.
		(b.grid[0][0] as Tile).mark_super(BoardMatcher.SHAPE_4, ["row_clearer"])
		for c in [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3)]:
			(b.grid[c.x][c.y] as Tile).set_type(5)
		(b.grid[1][0] as Tile).set_glass(true)
		(b.grid[3][3] as Tile).set_shiny(true)
		(b.grid[4][3] as Tile).set_charged(true)
		for x in range(3):
			(b.grid[x][6] as Tile).set_type(4)
			(b.grid[x][6] as Tile).set_glass(true)
		(b.grid[7][7] as Tile).set_bomb(true, 4)
		(b.grid[7][0] as Tile).set_stone(true, 2)
		(b.grid[6][0] as Tile).set_wildcard(true)
		b.seeds = {Vector2i(5, 3): {"rarity": "rare", "timer": 3}}
		if i == 0:
			var found: Array = BoardMatcher.find_all_matches(b.grid)
			_check(found.has(Vector2i(2, 0)) and found.has(Vector2i(5, 3)) and found.has(Vector2i(1, 6)), "blast clean-up: the test board starts with three finished matches", str(found))
		b._break_blast_matches()
		left += BoardMatcher.find_all_matches(b.grid).size()
		var kept: bool = (b.grid[0][0] as Tile).is_super and (b.grid[0][0] as Tile).effects == ["row_clearer"] \
				and (b.grid[1][0] as Tile).is_glass and (b.grid[3][3] as Tile).is_shiny and (b.grid[4][3] as Tile).is_charged \
				and (b.grid[0][6] as Tile).is_glass and (b.grid[1][6] as Tile).is_glass and (b.grid[2][6] as Tile).is_glass \
				and (b.grid[7][7] as Tile).bomb_timer == 4 and (b.grid[7][0] as Tile).stone_hp == 2 and (b.grid[6][0] as Tile).is_wildcard \
				and b.seeds == {Vector2i(5, 3): {"rarity": "rare", "timer": 3}}
		lost += 0 if kept else 1
		_free_board_tiles(b)
		# With a plain candy in the match, only that one changes color.
		b.grid = _grid([])
		for x in range(3):
			(b.grid[x][0] as Tile).set_type(5)
		(b.grid[0][0] as Tile).set_glass(true)
		(b.grid[1][0] as Tile).set_charged(true)
		b._break_blast_matches()
		recolored += 0 if (b.grid[0][0] as Tile).type == 5 and (b.grid[1][0] as Tile).type == 5 and (b.grid[2][0] as Tile).type != 5 else 1
		_free_board_tiles(b)
		# A board without a finished match is left alone.
		b.grid = _grid([])
		var types: Callable = func() -> Array: return b.grid.map(func(col): return col.map(func(t): return t.type))
		var before: Array = types.call()
		b._break_blast_matches()
		strays += 0 if types.call() == before else 1
		_free_board_tiles(b)
		b.free()
	_check(left == 0, "blast clean-up: no finished match is left", "%d matched cells" % left)
	_check(lost == 0, "blast clean-up: supers, wildcards, bombs, stones, glass, charge, shine and seeds stay", "%d of 40 boards" % lost)
	_check(recolored == 0, "blast clean-up: a plain candy changes color before a glass or charged one", "%d of 40 boards" % recolored)
	_check(strays == 0, "blast clean-up: a board with no finished match is not touched", "%d of 40 boards" % strays)


# The stone tile on Board.new() grids: state, matching, hits, blasts, the idle hint,
# deadlock handling and the mid-round save. Plain Tile grids, no tree.
func _test_stone() -> void:
	RunData.blackout_color = -1
	# Tile state: toughness clamps to 1..3, hits count down, a stone drops candy-only state.
	var t: Tile = Tile.new()
	_tiles.append(t)
	t.set_charged(true)
	t.set_shiny(true)
	t.set_stone(true, 9)
	_check(t.is_stone and t.stone_hp == 3 and t.stone_max == 3, "stone: toughness clamps to 3")
	_check(not t.is_charged and not t.is_shiny, "stone: becoming a stone clears charge and shine")
	_check(not t.hit_stone() and t.stone_hp == 2, "stone: a hit takes one hit point")
	t.set_stone_state(0, 2)
	_check(t.stone_hp == 1 and t.stone_max == 2, "stone: restored hit points clamp to 1..max")
	_check(t.hit_stone() and t.stone_hp == 0, "stone: the last hit reports it spent")
	t.set_stone(false)
	_check(not t.is_stone and t.stone_hp == 0, "stone: set_stone(false) clears it")

	# Matcher: a stone is never matchable and a wildcard does not change that.
	var g: Array = _grid(["000"])
	g[1][0].set_stone(true, 1)
	_check(BoardMatcher.find_all_matches(g).is_empty(), "stone: blocks a match")
	g = _grid(["0W0"])
	g[1][0].set_stone(true, 1)
	_check(BoardMatcher.find_all_matches(g).is_empty(), "stone: a wildcard-flagged stone is still not matchable")
	g = _grid(["0.0", ".0."])
	g[1][0].set_stone(true, 1)
	_check(not BoardMatcher.has_valid_move(g), "stone: it cannot be swapped into a match")
	# Idle hint ignores stones: the only swap would need the stone to move.
	_check(BoardMatcher.find_best_swap(g).is_empty(), "stone: the idle hint never picks a swap with a stone")
	g = _grid(["0.0", ".0."])
	g[0][1].set_stone(true, 1)
	_check(BoardMatcher.has_valid_move(g), "stone: a stone elsewhere does not hide a real swap")

	# Swaps are refused.
	var b: Board = _stone_board()
	(b.grid[2][2] as Tile).set_stone(true, 2)
	_check(Board._is_unswappable(b.grid[2][2]) and not Board._is_unswappable(b.grid[3][3]), "stone: _is_unswappable")
	b._try_swap(Vector2i(2, 2), Vector2i(3, 2))
	_check(b._last_swap_reverted and not b.busy, "stone: _try_swap refuses a swap with a stone")

	# spawn_stone: plain candies only.
	(b.grid[0][0] as Tile).mark_super("4", [])
	(b.grid[1][0] as Tile).set_bomb(true, 5)
	_check(b.spawn_stone(Vector2i(4, 4), 3) and (b.grid[4][4] as Tile).stone_hp == 3, "stone: spawn_stone turns a plain candy into a stone")
	_check(not b.spawn_stone(Vector2i(0, 0)) and not b.spawn_stone(Vector2i(1, 0)) and not b.spawn_stone(Vector2i(4, 4)) \
		and not b.spawn_stone(Vector2i(-1, 0)), "stone: spawn_stone refuses supers, bombs, stones and off-board cells")
	_check(b.count_stones() == 2, "stone: count_stones")

	# Hits: one per stone per clear, adjacent or direct, never diagonal.
	var broken: Array = b._hit_stone_cells([Vector2i(2, 1), Vector2i(1, 2), Vector2i(2, 3)])
	_check(broken.is_empty() and (b.grid[2][2] as Tile).stone_hp == 1, "stone: three cleared neighbours are still one hit")
	_check(b._hit_stone_cells([Vector2i(1, 1), Vector2i(3, 3)]).is_empty() and (b.grid[2][2] as Tile).stone_hp == 1,
		"stone: a diagonal clear does not hit")
	broken = b._hit_stone_cells([Vector2i(3, 2)])
	_check(broken == [Vector2i(2, 2)], "stone: the last hit point breaks it", str(broken))
	# A blast on a stone cell is one hit, even next to cleared cells.
	var direct: Array = b._extract_stones([Vector2i(4, 4)])
	_check(direct == [Vector2i(4, 4)], "stone: _extract_stones pulls stone cells out")
	var cells: Array = [Vector2i(4, 3), Vector2i(4, 4), Vector2i(0, 5)]
	direct = b._extract_stones(cells)
	_check(cells == [Vector2i(4, 3), Vector2i(0, 5)] and direct == [Vector2i(4, 4)], "stone: _extract_stones removes them from the set")
	broken = b._hit_stone_cells(cells, direct)
	_check(broken.is_empty() and (b.grid[4][4] as Tile).stone_hp == 2, "stone: blast + adjacent clear is one hit")
	broken = b._hit_stone_cells([Vector2i(4, 4)])
	_check(broken.is_empty() and (b.grid[4][4] as Tile).stone_hp == 1, "stone: a stone cell inside a cleared set takes one hit")

	# Type-keyed helpers skip stones (a stone keeps type 0 but is not a color).
	var vb: Board = _stone_board()
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			(vb.grid[x][y] as Tile).type = 1
	(vb.grid[3][3] as Tile).type = 0
	vb.spawn_stone(Vector2i(3, 3), 1)
	var wave: Dictionary = _lightning_wave()
	vb._collect_void_destroys(wave)
	_check(not wave.void_destroys.has(Vector2i(3, 3)), "stone: Void never queues a stone")
	wave = _lightning_wave()
	vb._collect_color_bomb_destroys(0, wave)
	_check(wave.extra_destroys.is_empty(), "stone: Color Bomb ignores a stone whose type matches")
	_check(vb._count_tiles_of_type(0) == 0, "stone: a stone is not counted as a color")
	_check(vb._roll_transmute_pair().is_empty(), "stone: Transmute does not treat a stone as a second color")
	_check(not vb._is_bolt_target(Vector2i(3, 3), {}), "stone: chain lightning does not target a stone")
	# Scatter skips stones (pool only holds candies).
	vb.grid[0][0].free()
	vb.grid[0][0] = null
	wave = _lightning_wave()
	for _i in range(5):
		vb._collect_scatter_destroys(wave)
	_check(not wave.extra_destroys.has(Vector2i(3, 3)), "stone: Scatter never picks a stone")
	vb.free()

	# Barrel Roll refuses a 3x3 whose rotation would push a stone off the edge.
	var rb3: Board = _stone_board()
	rb3.spawn_stone(Vector2i(0, 4), 3)
	var bc: BoardConsumables = BoardConsumables.new(rb3)
	_check(bc._barrel_roll_loses_stone(Vector2i(0, 3)), "stone: Barrel Roll at the edge would lose a stone")
	_check(not bc._barrel_roll_loses_stone(Vector2i(1, 4)), "stone: Barrel Roll fully on the board keeps its stones")
	_check(not bc._barrel_roll_loses_stone(Vector2i(5, 5)), "stone: Barrel Roll away from stones is fine")
	rb3.free()

	# A hatch blast / blast cell is one hit even next to cleared cells (consumable path).
	var hb: Board = _stone_board()
	hb.spawn_stone(Vector2i(4, 4), 3)
	hb.jelly_grid = []
	for _x in range(Board.GRID_WIDTH):
		var jc: Array = []
		for _y in range(Board.GRID_HEIGHT):
			jc.append(0)
		hb.jelly_grid.append(jc)
	hb._damage_jelly_for_consumable([Vector2i(4, 3), Vector2i(3, 4)], [])
	_check((hb.grid[4][4] as Tile).stone_hp == 2, "stone: a consumable clear next to a stone is one hit")
	hb.free()

	# Deadlock: no 4-cell seed window anywhere -> stones crumble and the board is playable.
	var db: Board = Board.new()
	db.grid = _grid([])
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			if (x + y) % 2 == 0:
				db.spawn_stone(Vector2i(x, y), 3)
	_check(db._seed_guaranteed_match() == false, "stone: no seed window on a checkerboard of stones")
	var crumbled: Array = [0]
	db.stone_broken.connect(func(n: int) -> void: crumbled[0] += n)
	db._resolve_deadlock()
	_check(db.count_stones() == 0 and crumbled[0] == 32, "stone: a stone-locked board crumbles its stones", str(crumbled[0]))
	_check(BoardMatcher.has_valid_move(db.grid), "stone: the board is playable after the crumble")
	db.free()
	# Seed picks a window that avoids a stone, and lands on the top-left window otherwise.
	var sb: Board = _stone_board()
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			(sb.grid[x][y] as Tile).type = 3 + (x + 2 * y) % 3
	_check(sb._seed_guaranteed_match(), "stone: seed succeeds on an open board")
	_check((sb.grid[0][0] as Tile).type == (sb.grid[1][0] as Tile).type and (sb.grid[1][0] as Tile).type == (sb.grid[2][1] as Tile).type,
		"stone: seed uses the top-left window on an open board")
	sb.spawn_stone(Vector2i(1, 0), 1)
	var before_type: int = (sb.grid[1][0] as Tile).type
	_check(sb._seed_window(0, 0, false).is_empty() and not sb._seed_window(0, 1, false).is_empty(), "stone: a seed window skips cells holding a stone")
	_check(sb._seed_guaranteed_match() and (sb.grid[1][0] as Tile).type == before_type and (sb.grid[1][0] as Tile).is_stone,
		"stone: the seed leaves a stone untouched")
	sb.free()

	# Save: hit points and toughness round-trip (also through JSON); old saves load as candies.
	var rb: Board = Board.new()
	rb.grid = _empty_board_grid()
	var cols: Array = []
	for _x in range(Board.GRID_WIDTH):
		var col: Array = []
		for _y in range(Board.GRID_HEIGHT):
			col.append(null)
		cols.append(col)
	cols[0][0] = {"t": 1}
	cols[0][1] = {"t": 0, "sn": 2, "sm": 3}
	cols[0][2] = {"t": 0, "sn": 9, "sm": 1}
	rb.deserialize({"grid": cols, "jelly": []})
	var s1: Tile = rb.grid[0][1] as Tile
	_check(s1.is_stone and s1.stone_hp == 2 and s1.stone_max == 3 and not (rb.grid[0][0] as Tile).is_stone, "stone: deserialize restores hit points")
	_check((rb.grid[0][2] as Tile).stone_hp == 1, "stone: a corrupt hit-point count clamps to the toughness")
	var data: Dictionary = rb.serialize()
	_check(data.grid[0][1].get("sn", 0) == 2 and data.grid[0][1].get("sm", 0) == 3 and not data.grid[0][0].has("sn"),
		"stone: serialize writes sn/sm only for stones")
	var rb2: Board = Board.new()
	rb2.grid = _empty_board_grid()
	rb2.deserialize(JSON.parse_string(JSON.stringify(data)))
	_check((rb2.grid[0][1] as Tile).is_stone and (rb2.grid[0][1] as Tile).stone_hp == 2 and (rb2.grid[0][1] as Tile).stone_max == 3,
		"stone: round-trips through JSON")
	_free_board_tiles(rb)
	_free_board_tiles(rb2)
	rb.free()
	rb2.free()
	b.free()



# Tile Freeze (#156): the tile state, the move finders, swap refusal, the three-swap
# countdown, the item's click, the shuffles and the mid-round save. Gravity tweens,
# so it is checked in the live `tile_freeze` check of tools/scenario_suite.gd.
func _test_tile_freeze() -> void:
	RunData.blackout_color = -1
	RunData.joker_slots = []
	var item: Dictionary = Items.by_id("tile_freeze")
	_check(item.get("name", "") == "Tile Freeze" and item.get("cost", 0) == 30 and item.get("category", "") == "consumable"
		and item.get("rarity", "") == "uncommon" and item.get("weight", 0) == Items.WEIGHT_UNCOMMON, "freeze: catalog entry", str(item))
	var latin: bool = true
	for ch in str(item.get("description", "?")):
		latin = latin and ch.unicode_at(0) <= 0xFF
	_check(latin, "freeze: description has no glyph above U+00FF")

	var t: Tile = Tile.new()
	_tiles.append(t)
	t.set_freeze(9)
	_check(Tile.FREEZE_SWAPS == 3 and t.freeze_left == 3 and t.is_frozen(), "freeze: clamps to 3 swaps")
	t.set_freeze(-4)
	_check(t.freeze_left == 0 and not t.is_frozen(), "freeze: clamps to 0")
	for obstacle in [func() -> void: t.set_stone(true, 1), func() -> void: t.set_bomb(true, 4), func() -> void: t.set_cotton_candy(true)]:
		t.set_stone(false)
		t.set_bomb(false)
		t.set_cotton_candy(false)
		t.set_freeze(3)
		obstacle.call()
		_check(not t.is_frozen(), "freeze: a tile that becomes an obstacle drops it")
		t.set_freeze(3)
		_check(not t.is_frozen(), "freeze: an obstacle cannot be frozen")

	# Move finders: a frozen candy still matches, but never swaps.
	var g: Array = _grid(["000"])
	g[1][0].set_freeze(3)
	_check(BoardMatcher.find_all_matches(g).size() == 3, "freeze: a frozen candy still matches")
	g = _grid(["0.0", ".0."])
	_check(BoardMatcher.has_valid_move(g) and not BoardMatcher.find_only_swap(g).is_empty(), "freeze: the test board has one move")
	g[1][0].set_freeze(3)
	_check(not BoardMatcher.has_valid_move(g), "freeze: a frozen candy cannot be swapped into a match")
	_check(BoardMatcher.find_best_swap(g).is_empty() and BoardMatcher.find_only_swap(g).is_empty()
		and BoardMatcher.find_potential_swap_match_cells(g).is_empty(), "freeze: the idle hint skips it")
	g[1][0].set_freeze(0)
	g[0][0].set_freeze(3)
	_check(BoardMatcher.has_valid_move(g) and not BoardMatcher.find_best_swap(g).is_empty(), "freeze: a frozen candy still completes another swap's match")

	# Every swap path refuses it.
	var b: Board = _stone_board()
	var swaps: Array = []
	b._swap_hook = func(a: Vector2i, c: Vector2i) -> void: swaps.append([a, c])
	(b.grid[2][2] as Tile).set_freeze(3)
	_check(Board._is_unswappable(b.grid[2][2]), "freeze: _is_unswappable")
	b._commit_swap(Vector2i(2, 2), Vector2i(3, 2))
	b._commit_swap(Vector2i(3, 2), Vector2i(2, 2))
	_check(swaps.is_empty(), "freeze: click and drag swaps are refused")
	b._try_swap(Vector2i(2, 2), Vector2i(3, 2))
	_check(b._last_swap_reverted and not b.busy, "freeze: _try_swap refuses it")
	b._armed_consumable = "swap_anywhere"
	b._handle_swap_anywhere_click(Vector2i(2, 2))
	_check(b._swap_anywhere_first_cell == Vector2i(-1, -1), "freeze: Swap Anywhere ignores it")
	RunData.joker_slots = ["spark_touch"]
	(b.grid[3][2] as Tile).mark_super("4", [])
	_check(b._spark_touch_cells(Vector2i(2, 2), Vector2i(3, 2)).is_empty(), "freeze: no Spark Touch with a frozen candy")
	RunData.joker_slots = []

	# Countdown: applied before move_made, so Main's save holds it.
	var at_emit: Array = []
	b.jelly_grid = range(Board.GRID_WIDTH).map(func(_x): return range(Board.GRID_HEIGHT).map(func(_y): return 0))
	b.move_made.connect(func() -> void: at_emit.append([(b.grid[2][2] as Tile).freeze_left, b.serialize().grid[2][2].get("fz", 0)]))
	for _i in range(4):
		b._commit_move()
	_check(at_emit == [[2, 2], [1, 1], [0, 0], [0, 0]], "freeze: three spent swaps, counted before move_made", str(at_emit))
	_free_board_tiles(b)
	b.free()

	# The item: refused targets leave it armed and unspent.
	var ib: Board = _stone_board()
	RunData.consumables.assign(["tile_freeze", "tile_freeze", "tile_freeze", "tile_freeze", "tile_freeze", "tile_freeze"])
	var used: Array = []
	ib.tile_freeze_used.connect(func() -> void: used.append(1))
	(ib.grid[0][0] as Tile).set_stone(true, 2)
	(ib.grid[1][0] as Tile).set_cotton_candy(true)
	(ib.grid[2][0] as Tile).set_bomb(true, 4)
	RunData.blackout_color = 0
	(ib.grid[3][0] as Tile).set_type(0)
	(ib.grid[4][0] as Tile).set_type(3)
	(ib.grid[4][0] as Tile).set_freeze(1)
	_check(ib.arm_tile_freeze() and ib.is_tile_freeze_armed(), "freeze: arms")
	for x in range(5):
		ib._handle_tile_freeze_click(Vector2i(x, 0))
	_check(ib.is_tile_freeze_armed() and RunData.count_consumable("tile_freeze") == 6 and used.is_empty()
		and (ib.grid[3][0] as Tile).freeze_left == 0 and (ib.grid[4][0] as Tile).freeze_left == 1,
		"freeze: stone, cotton candy, bomb, Blackout candy and a frozen tile are refused")
	RunData.blackout_color = -1
	(ib.grid[0][2] as Tile).mark_super("4", [])
	(ib.grid[1][2] as Tile).set_wildcard(true)
	(ib.grid[2][2] as Tile).set_glass(true)
	(ib.grid[3][2] as Tile).set_shiny(true)
	(ib.grid[4][2] as Tile).set_charged(true)
	for x in range(5):
		ib.arm_tile_freeze()
		ib._handle_tile_freeze_click(Vector2i(x, 2))
		_check((ib.grid[x][2] as Tile).freeze_left == 3 and not ib.is_tile_freeze_armed() and not ib.busy, "freeze: special candy %d is frozen" % x)
	_check(RunData.count_consumable("tile_freeze") == 1 and used.size() == 5 and (ib.grid[2][2] as Tile).is_glass, "freeze: one charge each, keeping the candy's state")
	_free_board_tiles(ib)
	ib.free()

	# Freezing the last move away shuffles before the save, around the frozen candy.
	var db: Board = Board.new()
	db.grid = _grid(["0.0", ".0."])
	db.jelly_grid = []
	RunData.consumables.assign(["tile_freeze"])
	var moves: Array = []
	db.tile_freeze_used.connect(func() -> void: moves.append(BoardMatcher.has_valid_move(db.grid)))
	db.arm_tile_freeze()
	db._handle_tile_freeze_click(Vector2i(1, 1))
	_check(moves == [true] and (db.grid[1][1] as Tile).type == 0 and (db.grid[1][1] as Tile).freeze_left == 3,
		"freeze: losing the last move shuffles first and leaves the candy", str(moves))

	# A freeze on its last swap causes no shuffle while that swap resolves.
	var lb: Board = Board.new()
	lb.grid = _grid(["0.0", ".0."])
	lb.jelly_grid = []
	(lb.grid[1][0] as Tile).set_freeze(1)
	_check(not lb._has_move_after_swap(), "freeze: outside a swap the last freeze still holds")
	lb._freeze_tick_due = true
	_check(lb._has_move_after_swap() and (lb.grid[1][0] as Tile).freeze_left == 1, "freeze: during a swap it counts as gone, and stays")
	(lb.grid[1][0] as Tile).set_freeze(2)
	_check(not lb._has_move_after_swap(), "freeze: a longer freeze still holds during a swap")
	_free_board_tiles(lb)
	lb.free()

	# A bomb blast's finished match between frozen candies thaws them.
	var xb: Board = _stone_board()
	for x in 3:
		(xb.grid[x][5] as Tile).set_type(5)
	(xb.grid[1][5] as Tile).set_wildcard(true)
	(xb.grid[0][5] as Tile).set_freeze(3)
	(xb.grid[2][5] as Tile).set_freeze(3)
	xb._break_blast_matches()
	_check(BoardMatcher.find_all_matches(xb.grid).is_empty(), "freeze: no finished match is left after a blast")
	_free_board_tiles(xb)
	xb.free()

	# Shuffles never retype a frozen candy.
	var sb: Board = _stone_board()
	for x in range(Board.GRID_WIDTH):
		(sb.grid[x][3] as Tile).set_type(1)
		(sb.grid[x][3] as Tile).set_freeze(3)
		(sb.grid[x][3] as Tile).set_type(1 if x < 2 else 2 + x % 2)
	var row_of := func() -> Array: return range(Board.GRID_WIDTH).map(func(x): return (sb.grid[x][3] as Tile).type)
	var row: Array = row_of.call()
	var all: Array = []
	for col in sb.grid:
		all.append_array(col)
	for i in range(5):
		sb._shuffle_types(all)
		var eligible: Array = sb._consumables._reshuffle_types()
		_check(not eligible.has(Vector2i(0, 3)) and row_of.call() == row, "freeze: shuffle %d leaves frozen candies" % i, str(row_of.call()))
	(sb.grid[0][5] as Tile).set_type(5)
	for x in 3:
		(sb.grid[x][5] as Tile).set_type(5)
	(sb.grid[1][5] as Tile).set_freeze(2)
	sb._break_ready_matches()
	_check((sb.grid[1][5] as Tile).type == 5 and BoardMatcher.find_all_matches(sb.grid).is_empty(), "freeze: a ready match is broken around the frozen candy")
	_check(sb._seed_window(1, 5, false).is_empty(), "freeze: a seed window skips a frozen candy")
	# No seed fits: the freezes thaw, stones stay.
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			(sb.grid[x][y] as Tile).set_freeze(3 if (x + y) % 2 == 0 else 0)
	(sb.grid[7][6] as Tile).set_stone(true, 2)
	_check(not sb._seed_guaranteed_match(), "freeze: no seed window on a checkerboard of freezes")
	sb._seed_or_crumble()
	_check(BoardMatcher.has_valid_move(sb.grid) and sb.count_stones() == 1
		and not sb.grid.any(func(col): return col.any(func(c): return c.is_frozen())), "freeze: the last resort thaws every tile")
	_free_board_tiles(sb)
	sb.free()

	# Save: only frozen cells carry "fz"; bad values are clamped or dropped.
	var rb: Board = Board.new()
	rb.grid = _empty_board_grid()
	var cols: Array = []
	for _x in range(Board.GRID_WIDTH):
		var col: Array = []
		col.resize(Board.GRID_HEIGHT)
		cols.append(col)
	cols[0][0] = {"t": 1}
	cols[0][1] = {"t": 1, "fz": 2}
	cols[0][2] = {"t": 1, "fz": 99}
	cols[0][3] = {"t": 1, "fz": -3}
	cols[0][4] = {"t": 1, "fz": "x"}
	cols[0][5] = {"t": 1, "fz": 2, "bm": true, "bt": 4}
	rb.deserialize({"grid": cols, "jelly": []})
	var got: Array = range(6).map(func(y): return (rb.grid[0][y] as Tile).freeze_left)
	_check(got == [0, 2, 3, 0, 0, 0], "freeze: load clamps and drops bad values", str(got))
	var data: Dictionary = rb.serialize()
	_check(data.grid[0][1].get("fz", 0) == 2 and not data.grid[0][0].has("fz") and not data.grid[0][3].has("fz"), "freeze: serialize writes fz for frozen tiles only")
	var rb2: Board = Board.new()
	rb2.grid = _empty_board_grid()
	rb2.deserialize(JSON.parse_string(JSON.stringify(data)))
	_check((rb2.grid[0][1] as Tile).freeze_left == 2, "freeze: round-trips through JSON")
	_free_board_tiles(rb)
	_free_board_tiles(rb2)
	rb.free()
	rb2.free()
	db.free()


func _lightning_wave() -> Dictionary:
	return {"extra_destroys": {}, "void_destroys": {}, "lightning_cells": {},
		"bonus_chips": 0, "score_mirror_mult": 1.0, "virtual_depth": 0}


# Board-side chain lightning on a Board.new() grid: targets, trigger set, wave
# integration, layers and scoring (A2, A4, A5, A6, A7). Plain Tile grids, no tree.
func _test_lightning_board() -> void:
	RunData.round_stats = {}
	RunData.first_strike_used = false
	RunData.sugar_rush_charges = 0
	RunData.joker_slots = []
	RunData.upgrade_counts = {}
	RunData.blackout_color = -1
	var b: Board = Board.new()
	b.grid = _grid([])
	b._lightning_budget = Lightning.POPS_PER_SWAP_CAP
	# Targets: plain and Blackout-colour candies yes; null, bomb, cotton candy, super, wildcard, blocked, off-board no.
	(b.grid[1][1] as Tile).set_bomb(true, 5)
	(b.grid[2][1] as Tile).set_cotton_candy(true)
	(b.grid[3][1] as Tile).mark_super("4", [])
	(b.grid[4][1] as Tile).set_wildcard(true)
	b.grid[0][0].free()
	b.grid[0][0] = null
	var blocked: Dictionary = {Vector2i(6, 1): true}
	_check(b._is_bolt_target(Vector2i(5, 1), blocked), "bolt target: a plain candy is valid")
	RunData.blackout_color = (b.grid[5][1] as Tile).type
	_check(not b._is_bolt_target(Vector2i(5, 1), blocked), "bolt target: a Blackout-colour candy above the zone is immune (#311)")
	(b.grid[5][Board.GRID_HEIGHT - 1] as Tile).type = RunData.blackout_color   # a real Blackout tile inside the zone
	_check(b._is_bolt_target(Vector2i(5, Board.GRID_HEIGHT - 1), blocked), "bolt target: a Blackout-colour candy in the zone is valid (#311)")
	RunData.blackout_color = -1
	_check(not b._is_bolt_target(Vector2i(0, 0), blocked), "bolt target: an empty cell is not")
	_check(not b._is_bolt_target(Vector2i(1, 1), blocked), "bolt target: a bomb is not")
	_check(not b._is_bolt_target(Vector2i(2, 1), blocked), "bolt target: cotton candy is not")
	_check(not b._is_bolt_target(Vector2i(3, 1), blocked), "bolt target: a super is not")
	_check(not b._is_bolt_target(Vector2i(4, 1), blocked), "bolt target: a wildcard is not")
	_check(not b._is_bolt_target(Vector2i(6, 1), blocked), "bolt target: a popping/blocked cell is not")
	_check(not b._is_bolt_target(Vector2i(-1, 0), blocked) and not b._is_bolt_target(Vector2i(8, 0), blocked),
		"bolt target: off the board is not")
	# Origins: charged tiles popping from a match, a blast (extra_destroys) or void_destroys; not spawn anchors or uncharged ones.
	for c in [Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2), Vector2i(4, 2), Vector2i(6, 2)]:
		(b.grid[c.x][c.y] as Tile).set_charged(true)
	var wave: Dictionary = _lightning_wave()
	wave.extra_destroys[Vector2i(2, 2)] = true
	wave.extra_destroys[Vector2i(7, 2)] = true   # popping but not charged
	wave.void_destroys[Vector2i(3, 2)] = true
	var matches: Array = [Vector2i(1, 2), Vector2i(4, 2), Vector2i(5, 2)]
	var origins: Array = b._lightning_origins(matches, wave, {Vector2i(4, 2): {}})
	_check(origins == [Vector2i(1, 2), Vector2i(2, 2), Vector2i(3, 2)],
		"lightning origins: charged match, blast and void cells; not spawn anchors or uncharged cells")
	_check(b._lightning_origins([Vector2i(6, 2)], _lightning_wave(), {}) == [Vector2i(6, 2)]
		and b._lightning_origins([], _lightning_wave(), {}).is_empty(), "lightning origins: a lone charged match fires, nothing popping fires nothing")
	_free_board_tiles(b)
	# Firing: one charged candy on an otherwise plain board.
	b.grid = _grid([])
	(b.grid[3][3] as Tile).set_charged(true)
	b._lightning_budget = Lightning.POPS_PER_SWAP_CAP
	var fw: Dictionary = _lightning_wave()
	var fblock: Dictionary = {Vector2i(3, 3): true, Vector2i(4, 3): true}
	seed(7)
	var paths: Array = b._fire_lightning([Vector2i(3, 3)], fw, fblock)
	var hits: Array = fw.lightning_cells.keys()
	var fire_ok: bool = paths.size() == 1 and paths[0][0] == Vector2i(3, 3) and hits.size() == 3
	for h in hits:
		if not fw.extra_destroys.has(h) or fblock.has(h) or h == Vector2i(3, 3):
			fire_ok = false
	_check(fire_ok, "lightning fire: 3 bolt hits join extra_destroys and lightning_cells, never a blocked cell")
	_check(b._lightning_budget == Lightning.POPS_PER_SWAP_CAP - 3 and int(RunData._stats_cur().get("lightning", 0)) == 3,
		"lightning fire: spends the budget and counts the lightning stat")
	_check((fw.lightning_cells as Dictionary).size() == (fw.extra_destroys as Dictionary).size(), "lightning fire: only bolt cells were added")
	# Scoring: bolt cells score like matched tiles (10 per plain cell, no jokers).
	var bolt_cells: Array = hits.duplicate()
	_check(b._score_wave(bolt_cells, _lightning_wave()) == 30, "lightning score: 3 bolt cells score 10 each, like matched tiles")
	_check(b._score_wave(fw.extra_destroys.keys(), _lightning_wave()) == 30, "lightning score: extra_destroys carry the bolt cells into the score set")
	# Layers: lightning-only cells are left out of the layer cells.
	var pop: Array = [Vector2i(1, 1), Vector2i(2, 2), Vector2i(3, 3)]
	var lw: Dictionary = _lightning_wave()
	lw.lightning_cells[Vector2i(2, 2)] = true
	_check(b._layer_cells(pop, lw) == [Vector2i(1, 1), Vector2i(3, 3)], "layer cells: the pop set minus lightning-only cells")
	b.jelly_grid = []
	for _x in range(Board.GRID_WIDTH):
		var jc: Array = []
		jc.resize(Board.GRID_HEIGHT)
		jc.fill(0)
		b.jelly_grid.append(jc)
	b.jelly_grid[1][1] = 1
	b.jelly_grid[2][2] = 1
	_check(b._damage_jelly_at(b._layer_cells(pop, lw)) == 1 and b.jelly_grid[2][2] == 1 and b.jelly_grid[1][1] == 0,
		"layer cells: jelly under a bolt cell is untouched, under a matched cell it peels")
	_free_board_tiles(b)
	# #312: a Blast-upgrade blast around the charged candy used to leave its bolt with no
	# target (every neighbour was already popping). The bolt now steps through the blasted
	# cells and pops candies beyond them; it never re-pops a blasted cell.
	RunData.upgrade_counts = {Upgrades.UPGRADE_BLAST: 1}
	b.upgrade_chance_override = 1.0
	var blast_ok: bool = true
	var blast_hit_any: bool = true
	for sd in range(1, 21):
		b.grid = _grid([])
		(b.grid[3][3] as Tile).set_charged(true)
		b._lightning_budget = Lightning.POPS_PER_SWAP_CAP
		var bw: Dictionary = _lightning_wave()
		b._apply_blast_upgrade([{"cells": [Vector2i(3, 3)], "type": 3}], bw)
		var blasted_cells: Dictionary = bw.extra_destroys.duplicate()
		if blasted_cells.size() != 9:
			blast_ok = false
		seed(sd)
		var bpaths: Array = b._fire_lightning(b._lightning_origins([Vector2i(3, 3)], bw, {}), bw, {Vector2i(3, 3): true})
		if bw.lightning_cells.is_empty() or bpaths.is_empty():
			blast_hit_any = false
		for h in bw.lightning_cells.keys():
			if blasted_cells.has(h):
				blast_ok = false
		_free_board_tiles(b)
	_check(blast_ok, "blast + lightning: bolts from a blasted charged candy never re-pop a blasted cell")
	_check(blast_hit_any, "blast + lightning: a charged candy in the middle of a blast still fires (20 seeds)")
	# Without a recorded blast the neighbourhood of already-popping cells still blocks a bolt.
	b.grid = _grid([])
	(b.grid[3][3] as Tile).set_charged(true)
	b._lightning_budget = Lightning.POPS_PER_SWAP_CAP
	var sw: Dictionary = _lightning_wave()
	for sdx in range(2, 5):
		for sdy in range(2, 5):
			sw.extra_destroys[Vector2i(sdx, sdy)] = true
	_check(b._fire_lightning([Vector2i(3, 3)], sw, {Vector2i(3, 3): true}).is_empty() and sw.lightning_cells.is_empty(),
		"blast + lightning: only Blast-upgrade cells are passable, other popping cells still block")
	_free_board_tiles(b)
	RunData.upgrade_counts = {}
	b.upgrade_chance_override = -1.0
	# Recursion + cap: every candy charged, one origin: chains until the 24-pop budget is gone.
	b.grid = _grid([])
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			(b.grid[x][y] as Tile).set_charged(true)
	b._lightning_budget = Lightning.POPS_PER_SWAP_CAP
	var cw: Dictionary = _lightning_wave()
	seed(11)
	b._fire_lightning([Vector2i(3, 3)], cw, {Vector2i(3, 3): true})
	_check((cw.lightning_cells as Dictionary).size() == 24 and b._lightning_budget == 0, "lightning cap: an all-charged board stops at 24 pops")
	_check(b._fire_lightning([Vector2i(4, 4)], _lightning_wave(), {}).is_empty(), "lightning cap: no bolts once the budget is spent")
	_free_board_tiles(b)
	b.free()



# Seed tiles (#111): watering rules, rarity timers, hatch pools, joker-full gold,
# the Board hooks and the mid-round save.
func _test_seeds() -> void:
	RunData.joker_slots = []
	RunData.bonus_joker_slots = 0
	# Timers by rarity.
	_check(SeedData.make_seed("common").timer == 6 and SeedData.make_seed("uncommon").timer == 10 and SeedData.make_seed("rare").timer == 15,
		"seed: timers are 6 / 10 / 15 by rarity")
	# Watering: once per wave however many cells clear; own cell or orthogonal neighbour only.
	var seeds: Dictionary = {Vector2i(3, 3): SeedData.make_seed("common")}
	SeedData.water(seeds, [Vector2i(3, 3), Vector2i(3, 4), Vector2i(2, 3), Vector2i(4, 3)])
	_check(seeds[Vector2i(3, 3)].timer == 5, "seed: many cleared cells in one wave water once")
	SeedData.water(seeds, [Vector2i(4, 4), Vector2i(2, 2), Vector2i(3, 5)])
	_check(seeds[Vector2i(3, 3)].timer == 5, "seed: diagonal and distant clears do not water")
	SeedData.water(seeds, [Vector2i(3, 2)])
	_check(seeds[Vector2i(3, 3)].timer == 4, "seed: an orthogonal neighbour waters")
	# Hatch at 0, removal, order.
	seeds = {Vector2i(1, 1): {"rarity": "common", "timer": 1}, Vector2i(5, 5): {"rarity": "rare", "timer": 1}}
	var hatched: Array = SeedData.water(seeds, [Vector2i(1, 1), Vector2i(5, 5)])
	_check(hatched.size() == 2 and hatched[0].cell == Vector2i(1, 1) and hatched[1].rarity == "rare" and seeds.is_empty(),
		"seed: timer 0 hatches and the seed leaves the layer")
	# Pools: every roll lands in its rarity's pool.
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var ok: bool = true
	for rarity in ["common", "uncommon", "rare"]:
		var kinds: Array = []
		for e in SeedData.POOLS[rarity]:
			kinds.append(e[0])
		for _i in range(60):
			if not kinds.has(SeedData.roll_hatch(rarity, rng).kind):
				ok = false
	_check(ok, "seed: hatch rolls stay inside the rarity's pool")
	# Grant: gold, consumable, joker, and the full-row gold fallback.
	RunData.gold = 0
	_check(SeedData.grant({"kind": "gold", "rarity": "common"}).gold == 5 and RunData.gold == 5, "seed: gold hatch pays gold")
	RunData.consumables = []
	var cres: Dictionary = SeedData.grant({"kind": "consumable", "rarity": "uncommon"}, rng)
	_check(cres.kind == "consumable" and RunData.consumables.size() == 1, "seed: consumable hatch adds a consumable")
	var jres: Dictionary = SeedData.grant({"kind": "joker", "rarity": "rare"}, rng)
	_check(jres.kind == "joker" and RunData.joker_slots.size() == 1 and RunData.joker_slots[0] == jres.id, "seed: joker hatch fills a slot")
	while RunData.has_joker_slot_available():
		RunData.joker_slots.append("filler")
	RunData.gold = 0
	var fres: Dictionary = SeedData.grant({"kind": "joker", "rarity": "rare"}, rng)
	_check(fres.kind == "gold" and RunData.gold == fres.gold and fres.gold > 0 and not RunData.has_joker_slot_available(),
		"seed: joker hatch with every slot full pays gold instead")
	# Explosions clip to the board.
	_check(SeedData.explosion_cells(Vector2i(0, 0), false, 8, 8).size() == 4 and SeedData.explosion_cells(Vector2i(4, 4), true, 8, 8).size() == 25,
		"seed: explosion footprints are 3x3 / 5x5, clipped to the board")
	# Board: watering wave, blasts never destroy a seed, hatch explosion cells, save/load.
	RunData.joker_slots = []
	var b: Board = Board.new()
	b.grid = _grid([])
	b.jelly_grid = []
	for _x in range(Board.GRID_WIDTH):
		var jc: Array = []
		jc.resize(Board.GRID_HEIGHT)
		jc.fill(0)
		b.jelly_grid.append(jc)
	RunData.gold = 0
	b.place_seed(Vector2i(2, 2), "common")
	_check(not b.place_seed(Vector2i(2, 2), "rare") and b.seeds[Vector2i(2, 2)].rarity == "common", "seed: one seed per cell")
	_check(b._water_seeds([Vector2i(2, 2), Vector2i(2, 3), Vector2i(1, 2)]).is_empty() and b.seeds[Vector2i(2, 2)].timer == 5,
		"seed: a wave waters the Board seed once and a big blast does not destroy it")
	var data: Dictionary = b.serialize()
	var b2: Board = Board.new()
	b2.grid = _grid([])
	b2.deserialize(data)
	_check(b2.seeds.size() == 1 and b2.seeds[Vector2i(2, 2)].timer == 5 and b2.seeds[Vector2i(2, 2)].rarity == "common", "seed: layer survives a mid-round save")
	b2.deserialize({"grid": [], "jelly": []})
	_check(b2.seeds.is_empty(), "seed: an old save with no seeds loads clean")
	var blasts: int = 0
	for _i in range(40):
		b.seeds = {Vector2i(4, 4): {"rarity": "common", "timer": 1}}
		var cells: Array = b._water_seeds([Vector2i(4, 4)])
		_check(b.seeds.is_empty(), "seed: a hatched seed is removed from the Board")
		if not cells.is_empty():
			blasts += 1
			if cells.size() != 9:
				ok = false
	_check(ok and blasts > 0 and blasts < 40, "seed: common hatches roll gold or a 3x3 explosion")
	# Rewards on screen (#391): one popup per hatch, at the seed, saying what it gave.
	var fx := AeroFx.new()
	b._fx = fx
	b.deserialize({"grid": [], "jelly": [], "seed_hatch": "gold",
			"seeds": [[1, 1, "common", 1], [5, 5, "uncommon", 1]]})
	b.grid = _grid([])
	b._water_seeds([Vector2i(1, 1), Vector2i(5, 5)])
	var shown: Array = fx._rewards.map(func(r): return r.get_meta("text"))
	_check(shown == ["+" + CoinGlyph.amount(5), "+" + CoinGlyph.amount(10)], "seed: each hatch gets a reward popup with its own text", str(shown))
	var spots: Array = fx._rewards.map(func(r): return r.position)
	_check(spots == [b._grid_to_pos(1, 1), b._grid_to_pos(5, 5)], "seed: each reward popup sits on its seed's cell", str(spots))
	_check(fx._sparkles.is_empty(), "seed: a gold hatch has no sparkles")
	_check(not b.serialize().has("seed_hatch"), "seed: the forced hatch is never saved")
	b.deserialize({"grid": [], "jelly": []})
	_check(b.seed_hatch_override == "", "seed: an old save loads with no forced hatch")
	RunData.joker_slots = []
	_free_board_tiles(b)
	b.grid = _grid([])
	b.seeds = {Vector2i(1, 1): {"rarity": "rare", "timer": 1}}
	b.seed_hatch_override = "super"
	b._water_seeds([Vector2i(1, 1)])
	var promoted: Array = []
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			if (b.grid[x][y] as Tile).is_wildcard:
				promoted.append(b._grid_to_pos(x, y))
	_check(fx._rewards.back().get_meta("text") == "Wildcard candy!" and promoted.size() == 1 and fx._sparkles.size() == 1
			and fx._sparkles[0].position == promoted[0], "seed: a super hatch sparkles on the candy it promoted")
	b.seed_hatch_override = ""
	b._fx = null
	fx.free()
	# A super never hatches where the wave is making one, or in a hatch blast (#423).
	RunData.joker_slots = []
	_free_board_tiles(b)
	var only: Vector2i = Vector2i(6, 6)
	var lost: int = 0
	for i in range(20):
		b.grid = _grid([])
		b.seeds = {Vector2i(1, 1): {"rarity": "rare", "timer": 1}}
		b.seed_hatch_override = "super"
		var plan: Dictionary = {}   # every cell but one is about to become a super
		for x in range(Board.GRID_WIDTH):
			for y in range(Board.GRID_HEIGHT):
				if Vector2i(x, y) != only:
					plan[Vector2i(x, y)] = {}
		b._water_seeds([Vector2i(1, 1)], plan)
		lost += 0 if (b.grid[only.x][only.y] as Tile).is_wildcard else 1
		_free_board_tiles(b)
	_check(lost == 0, "seed: a hatched super skips the cells this wave turns into supers (#423)", "%d of 20 landed on one" % lost)
	b.grid = _grid([])
	var taken: Dictionary = {}
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			taken[Vector2i(x, y)] = true
	_check(not b._hatch_super({"kind": "super"}, taken).has("cell"), "seed: with every cell taken the hatch reports no candy to upgrade")
	_free_board_tiles(b)
	b.seed_hatch_override = ""
	var both: int = 0
	var blown: int = 0
	var saved_consumables: Array = RunData.consumables.duplicate()
	for i in range(400):   # two uncommon seeds, natural rolls: some pairs are a blast and a super
		b.grid = _grid([])
		b.seeds = {Vector2i(2, 2): {"rarity": "uncommon", "timer": 1}, Vector2i(5, 5): {"rarity": "uncommon", "timer": 1}}
		var got: Dictionary = {}
		var note: Callable = func(_c: Vector2i, r: Dictionary) -> void: got[str(r.kind)] = r
		b.seed_hatched.connect(note)
		var blast_cells: Array = b._water_seeds([Vector2i(2, 2), Vector2i(5, 5)])
		b.seed_hatched.disconnect(note)
		if got.has("super") and not blast_cells.is_empty():
			both += 1
			blown += 1 if blast_cells.has(got["super"].get("cell")) else 0
		_free_board_tiles(b)
	RunData.consumables.assign(saved_consumables)
	_check(both > 0 and blown == 0, "seed: a hatched super is never inside another hatch's explosion (#423)", "%d of %d" % [blown, both])
	# Super hatch: a wildcard without a shape joker, a super with one.
	_free_board_tiles(b)
	b.grid = _grid([])
	var r1: Dictionary = b._hatch_super({"kind": "super"})
	var t1: Tile = b.grid[r1.cell.x][r1.cell.y]
	_check(t1.is_wildcard and not t1.is_super and r1.get("wildcard", false), "seed: super hatch with no shape joker leaves a wildcard")
	var shape_joker: String = ""
	for j in Jokers.catalog():
		if j.category == "shape_4":
			shape_joker = j.id
			break
	RunData.joker_slots = [shape_joker]
	_free_board_tiles(b)
	b.grid = _grid([])
	var r2: Dictionary = b._hatch_super({"kind": "super"})
	var t2: Tile = b.grid[r2.cell.x][r2.cell.y]
	_check(t2.is_super and t2.effects == [shape_joker], "seed: super hatch with a shape joker carries its effect")
	_free_board_tiles(b)
	b.free()
	b2.free()


# Seeds (#391): which growth icon shows, and what a hatch says it gave.
func _test_seed_reward_text() -> void:
	# [rarity, timer, stage], both edges of every run in the plan's table.
	var table: Array = [
		["common", 6, 0], ["common", 5, 0], ["common", 4, 1], ["common", 3, 2], ["common", 2, 2], ["common", 1, 3],
		["uncommon", 10, 0], ["uncommon", 8, 0], ["uncommon", 7, 1], ["uncommon", 6, 1], ["uncommon", 5, 2], ["uncommon", 3, 2], ["uncommon", 2, 3], ["uncommon", 1, 3],
		["rare", 15, 0], ["rare", 12, 0], ["rare", 11, 1], ["rare", 8, 1], ["rare", 7, 2], ["rare", 4, 2], ["rare", 3, 3], ["rare", 1, 3],
		["common", 99, 0], ["common", 0, 3], ["mythic", 6, 0], ["mythic", 1, 3],
	]
	for row in table:
		_check(SeedData.growth_stage(row[0], row[1]) == row[2], "seed stage: %s at timer %d is %d" % row,
			str(SeedData.growth_stage(row[0], row[1])))
	var texts: Array = [
		[{"kind": "gold", "gold": 5}, "+" + CoinGlyph.amount(5)],
		[{"kind": "gold", "gold": 80, "from_joker": true}, "+%s instead of a joker" % CoinGlyph.amount(80)],
		[{"kind": "consumable", "id": "cherry_pick"}, "+1 Cherry Pick"],
		[{"kind": "item", "id": "geode"}, "New item: Geode"],
		[{"kind": "joker", "id": "mirror"}, "New joker: Mirror"],
		[{"kind": "explosion_small"}, "Explosion!"],
		[{"kind": "explosion_big"}, "Big explosion!"],
		[{"kind": "super", "cell": Vector2i(1, 1)}, "Super candy!"],
		[{"kind": "super", "cell": Vector2i(1, 1), "wildcard": true}, "Wildcard candy!"],
		[{"kind": "super"}, "No candy to upgrade"],
	]
	for row in texts:
		_check(SeedData.hatch_text(row[0]) == row[1], "seed text: %s" % row[1], SeedData.hatch_text(row[0]))
	# Web safe: no name a hatch can print goes past Latin-1.
	var wide: Array = []
	for pair in [["item", Items.catalog()], ["joker", Jokers.catalog()]]:
		for entry in pair[1]:
			var text: String = SeedData.hatch_text({"kind": pair[0], "id": entry.id})
			for ch in text:
				if ch.unicode_at(0) > 0xFF:
					wide.append(text)
					break
	_check(wide.is_empty(), "seed text: no glyph above U+00FF in any reward name", str(wide))


# Seed Packet consumables (#112): arm, click an empty cell, plant a seed of the packet's rarity.
func _test_seed_packets() -> void:
	# Catalog: three single-use consumables, rarer = pricier, rarity shown (not the hatch).
	var last_cost: int = 0
	for r in ["common", "uncommon", "rare"]:
		var it: Dictionary = Items.by_id("seed_packet_" + r)
		_check(not it.is_empty() and it.category == "consumable" and it.rarity == r,
			"seed packet %s: consumable catalog entry with its rarity" % r)
		_check(it.cost > last_cost, "seed packet %s: pricier than the rarity below" % r)
		_check(str(it.name).containsn(r) and str(it.description).containsn(r),
			"seed packet %s: shows its rarity in name and description" % r)
		last_cost = int(it.cost)
	var b: Board = Board.new()
	b.grid = _grid([])
	b.jelly_grid = []
	for _x in range(Board.GRID_WIDTH):
		var jc: Array = []
		jc.resize(Board.GRID_HEIGHT)
		jc.fill(0)
		b.jelly_grid.append(jc)
	# Plants the packet's rarity on an empty cell, consumes it, signals use.
	var used: Array = []
	b.seed_packet_used.connect(func(): used.append(true))
	RunData.consumables = ["seed_packet_rare", "seed_packet_rare"]
	_check(b.arm_seed_packet("rare") and b.is_seed_packet_armed("rare") and not b.is_seed_packet_armed("common"),
		"seed packet: arming picks the clicked rarity")
	b._dispatch_armed_click(Vector2i(3, 3))
	_check(b.seeds.has(Vector2i(3, 3)) and b.seeds[Vector2i(3, 3)].rarity == "rare" and b.seeds[Vector2i(3, 3)].timer == 15,
		"seed packet: plants a rare seed on an empty cell")
	_check(RunData.count_consumable("seed_packet_rare") == 1 and not b.is_seed_packet_armed("rare") and used.size() == 1,
		"seed packet: one packet consumed, disarmed, signal emitted")
	# A cell with a seed refuses: stays armed, packet kept, seed untouched.
	RunData.consumables = ["seed_packet_common"]
	b.arm_seed_packet("common")
	b._dispatch_armed_click(Vector2i(3, 3))
	_check(b.seeds[Vector2i(3, 3)].rarity == "rare" and RunData.count_consumable("seed_packet_common") == 1
		and b.is_seed_packet_armed("common") and used.size() == 1,
		"seed packet: refuses a cell that already has a seed, packet kept and still armed")
	# A cell with jelly refuses.
	b.jelly_grid[5][5] = 2
	b._dispatch_armed_click(Vector2i(5, 5))
	_check(not b.seeds.has(Vector2i(5, 5)) and RunData.count_consumable("seed_packet_common") == 1 and b.is_seed_packet_armed("common"),
		"seed packet: refuses a cell with jelly, packet kept and still armed")
	# Re-aiming at an empty cell then works with the same armed packet.
	b._dispatch_armed_click(Vector2i(6, 6))
	_check(b.seeds.has(Vector2i(6, 6)) and b.seeds[Vector2i(6, 6)].rarity == "common" and b.seeds[Vector2i(6, 6)].timer == 6
		and RunData.count_consumable("seed_packet_common") == 0 and not b.is_seed_packet_armed("common"),
		"seed packet: re-aim to an empty cell plants a common seed and consumes the packet")
	# Cannot arm without owning one.
	_check(not b.arm_seed_packet("uncommon"), "seed packet: cannot arm without owning one")
	b.free()


# Arming another item (#459) keeps Wildcard placements already paid for and
# leaves no candy selected.
func _test_arm_another_item() -> void:
	var saved_cons: Array = RunData.consumables.duplicate()
	var b: Board = Board.new()
	b.grid = _grid([])
	for _x in range(Board.GRID_WIDTH):
		var jc: Array = []
		jc.resize(Board.GRID_HEIGHT)
		jc.fill(0)
		b.jelly_grid.append(jc)
	var none := Vector2i(-1, -1)
	RunData.consumables = ["wildcard_candy", "wildcard_candy", "cherry_pick", "color_convert", "seed_packet_common", "swap_anywhere", "barrel_roll", "super_converter"]
	var saved_slots: Array = RunData.joker_slots.duplicate()
	RunData.joker_slots = ["row_clearer"]   # Super Converter needs a super joker

	# Not placed yet: another item simply takes over, and nothing is spent.
	b.arm_wildcard_candy()
	b.arm_cherry_pick()
	_check(b.is_cherry_pick_armed() and b.wildcard_charges_remaining() == 0 and RunData.count_consumable("wildcard_candy") == 2,
		"arm another item: an unused Wildcard Candy is put away unspent")

	# One placed: the other two wait while a seed packet is used, then come back.
	b.arm_wildcard_candy()
	b._dispatch_armed_click(Vector2i(0, 0))
	_check(b.arm_seed_packet("common") and b.is_seed_packet_armed("common"), "arm another item: works between Wildcard placements")
	b._dispatch_armed_click(Vector2i(4, 4))
	_check(b.seeds.has(Vector2i(4, 4)) and b.is_wildcard_candy_armed() and b.wildcard_charges_remaining() == 2,
		"arm another item: the two Wildcard placements left are armed again after it")

	# The Wildcard button goes back to them too, without starting a second candy.
	b.arm_cherry_pick()
	b.arm_wildcard_candy()
	_check(b.is_wildcard_candy_armed() and b.wildcard_charges_remaining() == 2 and RunData.count_consumable("wildcard_candy") == 1,
		"arm another item: the Wildcard button resumes the candy in use")
	for arm in [b.arm_barrel_roll, b.arm_super_converter]:
		var armed: bool = arm.call()
		arm.call()   # a second press puts it away
		_check(armed and b.is_wildcard_candy_armed() and b.wildcard_charges_remaining() == 2,
			"arm another item: putting it away goes back to the Wildcard placements (%s)" % arm.get_method())
	b.arm_color_convert(1)
	b.arm_swap_anywhere()
	b.arm_swap_anywhere()
	b._dispatch_armed_click(Vector2i(2, 0))
	b._dispatch_armed_click(Vector2i(4, 0))
	_check(b.grid[2][0].is_wildcard and b.grid[4][0].is_wildcard and b._armed_consumable == ""
		and b.wildcard_charges_remaining() == 0 and RunData.count_consumable("wildcard_candy") == 1,
		"arm another item: all three placements were usable, for one candy")

	# Swap Anywhere's first candy is let go, whichever item comes next.
	var pick := Vector2i(6, 6)
	for next in [b.arm_cherry_pick, b.arm_color_convert.bind(1), b.disable]:
		b.arm_swap_anywhere()
		b._dispatch_armed_click(pick)
		_check(b.grid[6][6].scale != Vector2.ONE, "arm another item: the picked candy is enlarged")
		next.call()
		_check(b.grid[6][6].scale == Vector2.ONE and b._swap_anywhere_first_cell == none and b.selected == none,
			"arm another item: no candy stays selected (%s)" % next.get_method())
	_check(b._armed_consumable == "", "arm another item: the end of the round leaves nothing armed")
	b.free()
	RunData.joker_slots = saved_slots
	RunData.consumables = saved_cons


# Charger (#186): refilled candies roll to be charged.
func _test_charger() -> void:
	RunData.round_stats["cur"] = RunData.stats_new()
	var j: Dictionary = Jokers.by_id("charger")
	_check(not j.is_empty() and j.category == "passive" and j.rarity == "uncommon" and int(j.cost) == 65, "charger: catalog entry (passive, uncommon, 65g)")
	var ascii_ok: bool = true
	for ch in String(j.get("description", "")):
		if ch.unicode_at(0) > 126:
			ascii_ok = false
	_check(ascii_ok and String(j.description).contains("8%"), "charger: ASCII description naming 8%")
	# charge_chance: literals from the spec.
	_check(Lightning.charge_chance(0) == 0.0, "charge_chance: 0 copies = 0")
	_check(is_equal_approx(Lightning.charge_chance(1), 0.08), "charge_chance: 1 copy = 8%")
	_check(is_equal_approx(Lightning.charge_chance(2), 0.1536), "charge_chance: 2 copies = 1 - 0.92^2 = 15.36%")
	_check(is_equal_approx(Lightning.charge_chance(1, 0.03), 0.11), "charge_chance: rate_bonus adds")
	_check(Lightning.charge_chance(1, 5.0) == 1.0, "charge_chance: clamps at 1")
	# Refill roll via the Board seam.
	var b: Board = Board.new()
	RunData.joker_slots = []
	var charged: int = 0
	for i in range(50):
		var t: Tile = Tile.new()
		b._roll_charge(t)
		if t.is_charged:
			charged += 1
		t.free()
	_check(charged == 0 and int(RunData.round_stats["cur"].get("charged_spawned", 0)) == 0, "charger: no copies, nothing charged")
	b.charger_chance_override = 1.0
	for i in range(5):
		var t: Tile = Tile.new()
		b._roll_charge(t)
		_check(t.is_charged, "charger: override 1.0 charges the candy")
		t.free()
	_check(int(RunData.round_stats["cur"].get("charged_spawned", 0)) == 5, "charger: charged_spawned counts them")
	b.charger_chance_override = -1.0
	RunData.joker_slots = ["charger"]
	seed(186)
	charged = 0
	for i in range(1000):
		var t: Tile = Tile.new()
		b._roll_charge(t)
		if t.is_charged:
			charged += 1
		t.free()
	_check(charged >= 50 and charged <= 110, "charger: about 8%% of refills charge (got %d/1000)" % charged)
	# Mirror to the left of Charger counts as a second copy.
	RunData.joker_slots = ["mirror", "charger"]
	_check(RunData.count_joker_copies("charger") == 2 and is_equal_approx(Lightning.charge_chance(RunData.count_joker_copies("charger")), 0.1536), "charger: a Mirror counts as a second copy")
	_check(Jokers.by_id("charger").get("name", "") == "Charger" and RunData.stats_new().has("charged_spawned"), "charger: name and stat key")
	var b2: Board = Board.new()
	b2.grid = _empty_board_grid()
	b2.deserialize({"grid": [], "jelly": [], "charger_chance": 1.0})
	_check(b2.charger_chance_override == 1.0, "charger: board_state test hook is read by deserialize")
	b.free()
	b2.free()


# Stonemason (#117): refilled candies may arrive as stones, capped, weighted to weak stones.
func _test_stonemason() -> void:
	RunData.round_stats = {"cur": RunData.stats_new(), "hist": []}
	var j: Dictionary = Jokers.by_id("stonemason")
	_check(not j.is_empty() and j.name == "Stonemason" and j.category == "passive" and j.rarity == "uncommon" and int(j.cost) == 60, "stonemason: catalog entry (passive, uncommon, 60g)")
	var ascii_ok: bool = true
	for ch in String(j.get("description", "")):
		if ch.unicode_at(0) > 126:
			ascii_ok = false
	_check(ascii_ok and String(j.description).contains("10%"), "stonemason: ASCII description naming 10%")
	_check(RunData.stonemason_chance(0) == 0.0, "stonemason chance: 0 copies = 0")
	_check(is_equal_approx(RunData.stonemason_chance(1), 0.10), "stonemason chance: 1 copy = 10%")
	_check(is_equal_approx(RunData.stonemason_chance(2), 0.19), "stonemason chance: 2 copies = 1 - 0.9^2 = 19%")
	_check(RunData.stonemason_hp(0.0) == 1 and RunData.stonemason_hp(0.59) == 1 and RunData.stonemason_hp(0.6) == 2 and RunData.stonemason_hp(0.89) == 2 and RunData.stonemason_hp(0.9) == 3 and RunData.stonemason_hp(0.999) == 3, "stonemason hp: 60/30/10 split of the roll")
	_check(RunData.stats_new().has("stones_spawned"), "stonemason: stat key")
	var b: Board = Board.new()
	b.grid = _empty_board_grid()
	RunData.joker_slots = []
	var made: int = 0
	for i in range(200):
		var t: Tile = Tile.new()
		if b._stonemason_roll(t):
			made += 1
		t.free()
	_check(made == 0, "stonemason: no copies, no stones")
	b.stone_chance_override = 1.0
	b.stone_hp_override = 3
	var t1: Tile = Tile.new()
	_check(b._stonemason_roll(t1) and t1.is_stone and t1.stone_hp == 3 and t1.stone_max == 3, "stonemason: override 1.0 makes a 3-hit stone")
	_check(int(RunData.round_stats["cur"].get("stones_spawned", 0)) == 1, "stonemason: stones_spawned counts it")
	t1.free()
	# Cap: fill the board with stones up to the cap, then no more.
	var placed: Array = []
	for i in range(RunData.STONEMASON_STONE_CAP):
		var s: Tile = Tile.new()
		s.set_stone(true, 1)
		b.grid[i][0] = s
		placed.append(s)
	var over: Tile = Tile.new()
	_check(not b._stonemason_roll(over) and not over.is_stone, "stonemason: no new stone at the cap")
	over.free()
	for i in range(RunData.STONEMASON_STONE_CAP):
		b.grid[i][0] = null
		(placed[i] as Tile).free()
	# One copy: about 10% of refills, each new stone has 1-3 hits.
	b.stone_chance_override = -1.0
	b.stone_hp_override = 0
	RunData.joker_slots = ["stonemason"]
	seed(117)
	made = 0
	var hp_ok: bool = true
	for i in range(1000):
		var t: Tile = Tile.new()
		if b._stonemason_roll(t):
			made += 1
			if t.stone_hp < 1 or t.stone_hp > 3:
				hp_ok = false
		t.free()
	_check(made >= 60 and made <= 140 and hp_ok, "stonemason: about 10%% of refills become stones with 1-3 hits (got %d/1000)" % made)
	RunData.joker_slots = ["mirror", "stonemason"]
	_check(RunData.count_joker_copies("stonemason") == 2, "stonemason: a Mirror counts as a second copy")
	var b2: Board = Board.new()
	b2.grid = _empty_board_grid()
	b2.deserialize({"grid": [], "jelly": [], "stone_chance": 1.0, "stone_hp": 2})
	_check(b2.stone_chance_override == 1.0 and b2.stone_hp_override == 2, "stonemason: board_state test hooks are read by deserialize")
	b.free()
	b2.free()


# Glassblower (#123): refilled candies may arrive wrapped in glass, about 1 in 12 per copy.
func _test_glassblower() -> void:
	RunData.round_stats = {"cur": RunData.stats_new(), "hist": []}
	var j: Dictionary = Jokers.by_id("glassblower")
	_check(not j.is_empty() and j.name == "Glassblower" and j.category == "passive" and j.rarity == "uncommon" and int(j.cost) == 65, "glassblower: catalog entry (passive, uncommon, 65g)")
	var ascii_ok: bool = true
	for ch in String(j.get("description", "")):
		if ch.unicode_at(0) > 126:
			ascii_ok = false
	_check(ascii_ok and String(j.description).contains("1 in 12"), "glassblower: ASCII description naming 1 in 12")
	_check(RunData.glassblower_chance(0) == 0.0, "glassblower chance: 0 copies = 0")
	_check(is_equal_approx(RunData.glassblower_chance(1), 1.0 / 12.0), "glassblower chance: 1 copy = 1 in 12")
	_check(is_equal_approx(RunData.glassblower_chance(2), 1.0 - pow(11.0 / 12.0, 2.0)), "glassblower chance: 2 copies roll separately")
	_check(RunData.stats_new().has("glass_spawned"), "glassblower: stat key")
	var b: Board = Board.new()
	b.grid = _empty_board_grid()
	RunData.joker_slots = []
	var made: int = 0
	for i in range(200):
		var t: Tile = Tile.new()
		if b._glassblower_roll(t):
			made += 1
		t.free()
	_check(made == 0, "glassblower: no copies, no glass")
	b.glass_chance_override = 1.0
	var t1: Tile = Tile.new()
	_check(b._glassblower_roll(t1) and t1.is_glass, "glassblower: override 1.0 wraps the candy in glass")
	_check(int(RunData.round_stats["cur"].get("glass_spawned", 0)) == 1, "glassblower: glass_spawned counts it")
	t1.free()
	var st: Tile = Tile.new()
	st.set_stone(true, 1)
	_check(not b._glassblower_roll(st) and not st.is_glass, "glassblower: a stone takes no shell and is not counted")
	_check(int(RunData.round_stats["cur"].get("glass_spawned", 0)) == 1, "glassblower: a refused shell is not counted")
	st.free()
	b.glass_chance_override = -1.0
	RunData.joker_slots = ["glassblower"]
	seed(123)
	made = 0
	for i in range(1200):
		var t: Tile = Tile.new()
		if b._glassblower_roll(t):
			made += 1
		t.free()
	_check(made >= 70 and made <= 135, "glassblower: about 1 in 12 refills arrive as glass (got %d/1200)" % made)
	RunData.joker_slots = ["mirror", "glassblower"]
	_check(RunData.count_joker_copies("glassblower") == 2, "glassblower: a Mirror counts as a second copy")
	var b2: Board = Board.new()
	b2.grid = _empty_board_grid()
	b2.deserialize({"grid": [], "jelly": [], "glass_chance": 1.0})
	_check(b2.glass_chance_override == 1.0, "glassblower: board_state test hook is read by deserialize")
	b.free()
	b2.free()


# Printed colors (#135): every joker copy carries a candy color.
func _test_printed_colors() -> void:
	RunData.start_new_run()
	RunData.joker_colors = [1, 2]
	RunData.start_new_run()
	_check(RunData.joker_colors.is_empty(), "printed color: a new run starts with no colors")

	var seen: Dictionary = {}
	for i in range(600):
		seen[RunData.roll_printed_color()] = true
	_check(seen.size() == 6 and seen.has(0) and seen.has(5), "printed color: rolls cover exactly the six candy types", str(seen.keys()))

	RunData.add_joker("paint", {}, 4)
	_check(RunData.joker_color_at(0) == 4, "printed color: add_joker keeps the color passed in")
	RunData.add_joker("penny")
	RunData.add_joker("penny", {}, 9)
	_check(_is_printed(RunData.joker_color_at(1)) and _is_printed(RunData.joker_color_at(2)), "printed color: a missing or out-of-range color is rolled", str(RunData.joker_colors))
	_check(RunData.joker_color_at(-1) == -1 and RunData.joker_color_at(3) == -1, "printed color: no slot, no color")

	seed(1)
	var plain: int = randi()
	seed(1)
	RunData.add_joker("penny")
	_check(randi() == plain, "printed color: rolling one does not draw from the global generator")

	# Color follows its joker, also with two copies of one id.
	RunData.joker_slots = ["paint", "penny", "paint"]
	RunData.joker_colors = [1, 2, 3]
	RunData.move_joker(0, 2)
	_check(RunData.joker_slots == ["penny", "paint", "paint"] and RunData.joker_colors == [2, 3, 1], "printed color: reorder carries the color", str(RunData.joker_colors))
	RunData.sell_joker_at(1)
	_check(RunData.joker_colors == [2, 1], "printed color: selling drops that slot's color", str(RunData.joker_colors))
	RunData.remove_joker_at(0)
	_check(RunData.joker_colors == [1], "printed color: removing drops that slot's color", str(RunData.joker_colors))

	# Slots assigned directly (tests, tools) have no color; the slot operations pad and cut.
	RunData.joker_slots = ["paint", "penny"]
	RunData.joker_colors = []
	_check(RunData.joker_color_at(1) == -1, "printed color: a slot without a color reads -1")
	RunData.move_joker(0, 1)
	_check(RunData.joker_colors == [-1, -1], "printed color: move pads to the slot count", str(RunData.joker_colors))
	RunData.joker_colors = [5, 4, 3, 2]
	RunData.add_joker("penny", {}, 0)
	_check(RunData.joker_colors == [5, 4, 0], "printed color: add cuts stale colors first", str(RunData.joker_colors))

	# Jokers not bought in the shop get a color too.
	RunData.start_new_run()
	RunData.apply_challenge(RunData.WIN_BIG_POP, 3)
	RunData.raise_win_progress(RunData.WIN_BIG_POP, 64)
	var reward: Dictionary = RunData.settle_challenge()
	_check(str(reward.get("joker", "")) != "" and _is_printed(RunData.joker_color_at(0)), "printed color: a challenge reward joker has one", str(reward))
	var hatch: Dictionary = SeedData.grant({"kind": "joker", "rarity": SeedData.RARE})
	_check(hatch.kind == "joker" and _is_printed(RunData.joker_color_at(1)), "printed color: a hatched joker has one", str(hatch))

	# Copies: Mirror and Polish keep the original's color (D62).
	RunData.start_new_run()
	_copy_colors_case(["mirror", "paint"], [0, 3], "", [3, 3], "Mirror copies the color")
	_check(RunData.effective_color_at(0) == 3 and RunData.joker_color_at(0) == 0, "printed color: a copying Mirror shows the copied color and keeps its own")
	_copy_colors_case(["mirror", "mirror", "paint"], [0, 1, 4], "", [4, 4, 4], "chained Mirrors copy the color")
	_copy_colors_case(["paint", "mirror"], [2, 5], "", [2], "a Mirror copying nothing adds none")
	_check(RunData.effective_color_at(1) == 5, "printed color: a Mirror copying nothing shows its own")
	RunData.joker_slots = ["mirror", "reckless"]
	RunData.joker_colors = [2, 3]
	_check(RunData.effective_color_at(0) == 2 and RunData.joker_copy_colors("reckless") == [3], "printed color: an incompatible Mirror keeps its own color")
	_copy_colors_case(["paint", "paint"], [1, 2], "paint", [1, 2, 1], "Polish adds the first copy's color")
	_copy_colors_case(["mirror", "paint"], [0, 3], "paint", [3, 3, 3], "Polish plus Mirror")
	_copy_colors_case([], [], "paint", [-1], "Polish with no copy owned gives -1")
	RunData.polished_joker_id = ""

	# Tools name the color: scenarios, the playtest boot and the feedback context.
	Scenarios.apply_setup({"jokers": ["paint", "penny"], "joker_colors": [5, 1]})
	_check(RunData.joker_colors == [5, 1], "printed color: the scenario key joker_colors sets them", str(RunData.joker_colors))
	Scenarios.apply_setup({"jokers": ["paint"]})
	_check(_is_printed(RunData.joker_color_at(0)), "printed color: a scenario without the key still rolls one")
	PlaytestBoot.apply(PlaytestBoot.parse(PackedStringArray(["--playtest", "scene=shop", "jokers=paint:5,penny"])))
	_check(RunData.joker_slots == ["paint", "penny"] and RunData.joker_color_at(0) == 5 and _is_printed(RunData.joker_color_at(1)), "printed color: playtest jokers=paint:5", "%s %s" % [str(RunData.joker_slots), str(RunData.joker_colors)])
	PlaytestBoot.open_scene = ""
	PlaytestBoot.no_save = false
	RunData.start_new_run()


func _is_printed(color: int) -> bool:
	return color >= 0 and color < 6


func _copy_colors_case(slots: Array, colors: Array, polished: String, want: Array, label: String) -> void:
	RunData.joker_slots = slots.duplicate()
	RunData.joker_colors = colors.duplicate()
	RunData.polished_joker_id = polished
	var got: Array = RunData.joker_copy_colors("paint")
	_check(got == want and got.size() == RunData.count_joker_copies("paint"), "printed color: " + label, "got %s, %d copies" % [str(got), RunData.count_joker_copies("paint")])


# Paint (#136): after a match swap, repaints plain candies to its printed color (#135).
func _test_paint() -> void:
	RunData.round_stats = {"cur": RunData.stats_new(), "hist": []}
	var j: Dictionary = Jokers.by_id("paint")
	_check(not j.is_empty() and j.name == "Paint" and j.category == "passive" and j.rarity == "uncommon" and int(j.cost) == 65, "paint: catalog entry (passive, uncommon, 65g)")
	var ascii_ok: bool = true
	for ch in String(j.get("description", "")):
		if ch.unicode_at(0) > 126:
			ascii_ok = false
	_check(ascii_ok and String(j.description).contains("printed color"), "paint: ASCII description naming the printed color")
	_check(RunData.stats_new().has("paint_repainted") and RunData.stats_new().has("paint_cascades"), "paint: stat keys")
	_check(RunData.paint_candy_count(0) == 0 and RunData.paint_candy_count(1) == 2 and RunData.paint_candy_count(3) == 6, "paint: 2 candies per copy, 0 without copies")
	# A board of all color 4, with one cell of each excluded kind on row 0.
	var b: Board = Board.new()
	b.grid = _grid([])
	for x in range(8):
		for y in range(8):
			(b.grid[x][y] as Tile).type = 4
	(b.grid[0][0] as Tile).is_super = true
	(b.grid[1][0] as Tile).is_wildcard = true
	(b.grid[2][0] as Tile).is_bomb = true
	(b.grid[3][0] as Tile).is_cotton_candy = true
	(b.grid[4][0] as Tile).is_stone = true
	(b.grid[5][0] as Tile).is_glass = true
	(b.grid[6][0] as Tile).type = 5   # Blackout candy below
	(b.grid[7][0] as Tile).type = 0   # already the Paint color
	RunData.blackout_color = 5
	var elig: Array = b._paint_eligible_cells(0)
	var bad: bool = false
	for x in range(8):
		if elig.has(Vector2i(x, 0)):
			bad = true
	_check(elig.size() == 56 and not bad, "paint: super, wildcard, bomb, cotton candy, stone, glass, Blackout and already-painted candies are skipped (got %d)" % elig.size())
	RunData.blackout_color = 0
	_check(b._paint_eligible_cells(0).is_empty(), "paint: a Paint color equal to the Blackout color repaints nothing")
	RunData.blackout_color = 5
	var pick: Array = b._paint_pick(0, 2)
	var distinct: bool = pick.size() == 2 and pick[0] != pick[1]
	_check(distinct and elig.has(pick[0]) and elig.has(pick[1]), "paint: picks distinct eligible cells")
	_check(b._paint_pick(0, 100).size() == 56, "paint: free when fewer eligible candies than wanted, repaints as many as exist")
	_check(b._paint_pick(0, 0).is_empty(), "paint: a count of 0 picks nothing")
	# Repaint: copies scale the count, tiles change, the stat counts them.
	RunData.joker_slots = []
	_check(b._paint_repaint() == 0, "paint: not owned, nothing repainted")
	RunData.joker_slots = ["paint"]
	b.paint_color_override = 0
	_check(b._paint_repaint() == 2, "paint: one copy repaints 2")
	var painted: int = 0
	for x in range(8):
		for y in range(8):
			if (b.grid[x][y] as Tile).type == 0:
				painted += 1
	_check(painted == 3, "paint: the repainted tiles now hold the Paint color (got %d, expected 1 + 2)" % painted)
	_check(int(RunData.round_stats["cur"].get("paint_repainted", 0)) == 2, "paint: paint_repainted counts them")
	b.paint_color_override = -1
	RunData.joker_slots = ["paint", "paint"]
	RunData.joker_colors = [1, 2]
	_fill_color(b, 4)
	_check(b._paint_repaint() == 4 and _count_color(b, 1) == 2 and _count_color(b, 2) == 2, "paint: two copies repaint 2 each to their own color")
	RunData.joker_colors = [3, 3]
	_fill_color(b, 4)
	_check(b._paint_repaint() == 4 and _count_color(b, 3) == 4, "paint: two copies of one color paint 4 different cells")
	RunData.joker_slots = ["mirror", "paint"]
	RunData.joker_colors = [0, 2]
	_fill_color(b, 4)
	_check(b._paint_repaint() == 4 and _count_color(b, 2) == 4, "paint: a Mirror counts as a second copy, in Paint's color")
	# A copy printed in the Blackout color does nothing; the others still work.
	RunData.joker_slots = ["paint", "paint"]
	RunData.joker_colors = [5, 1]
	_fill_color(b, 4)
	_check(b._paint_repaint() == 2 and _count_color(b, 1) == 2 and _count_color(b, 5) == 0, "paint: the Blackout-colored copy repaints nothing")
	RunData.joker_colors = [-1, -1]
	_check(b._paint_repaint() == 0, "paint: a copy without a color repaints nothing")
	b.paint_color_override = 0
	_fill_color(b, 4)
	_check(b._paint_repaint() == 4 and _count_color(b, 0) == 4, "paint: the test hook replaces every copy's color")
	# The exact-cell hook only names eligible cells.
	RunData.joker_slots = ["paint"]
	b.paint_cells_override = [Vector2i(0, 0), Vector2i(3, 3), Vector2i(7, 7), Vector2i(3, 3)]
	var hooked: Array = b._paint_pick(1, 5)
	_check(hooked.has(Vector2i(3, 3)) and hooked.has(Vector2i(7, 7)) and not hooked.has(Vector2i(0, 0)), "paint: cell hook skips an excluded cell")
	_check(hooked.size() == 2, "paint: cell hook never repeats a cell (got %d)" % hooked.size())
	# board_state test hooks.
	var b2: Board = Board.new()
	b2.grid = _empty_board_grid()
	b2.deserialize({"grid": [], "jelly": [], "paint_color": 4, "paint_cells": [[1, 2], [3, 4]]})
	_check(b2.paint_color_override == 4 and b2.paint_cells_override == [Vector2i(1, 2), Vector2i(3, 4)], "paint: board_state test hooks are read by deserialize")
	b.free()
	b2.free()


func _fill_color(b: Board, color: int) -> void:
	for x in range(8):
		for y in range(8):
			(b.grid[x][y] as Tile).type = color


func _count_color(b: Board, color: int) -> int:
	var n: int = 0
	for x in range(8):
		for y in range(8):
			if (b.grid[x][y] as Tile).type == color:
				n += 1
	return n


# Paint (#136): while Paint is pending the swap cascade leaves the arrow roll and the deadlock
# shuffle for AFTER Paint (the repaint cascade falls this swap's way; a shuffle must not leave
# a ready match for Paint's follow-up). Matchless cascades run synchronously, so no tree is needed.
func _test_paint_after_swap_order() -> void:
	RunData.round_stats = {"cur": RunData.stats_new(), "hist": []}
	RunData.current_boss_id = Bosses.BOSS_GRAVITY_SHIFT
	RunData.joker_slots = []
	var b: Board = Board.new()
	var shuffles: Array = [0]
	var rolls: Array = [0]
	b.board_shuffled.connect(func() -> void: shuffles[0] += 1)
	b.gravity_direction_changed.connect(func(_d: String) -> void: rolls[0] += 1)
	# Control: with no Paint pending, a deadlocked board shuffles and the arrow rolls at once.
	b.grid = _deadlock_grid()
	b._resolve_cascade()
	_check(shuffles[0] == 1 and rolls[0] == 1, "paint order: no Paint pending, the cascade shuffles and rolls the arrow (got %d, %d)" % [shuffles[0], rolls[0]])
	_free_board_tiles(b)
	# Paint pending: neither happens at the end of the swap cascade ...
	shuffles[0] = 0
	rolls[0] = 0
	b.grid = _deadlock_grid()
	b._paint_pending = true
	b._resolve_cascade()
	_check(shuffles[0] == 0, "paint order: a pending Paint holds the deadlock shuffle back (got %d)" % shuffles[0])
	_check(rolls[0] == 0, "paint order: a pending Paint holds the Gravity Shift arrow roll back (got %d)" % rolls[0])
	# ... and a repaint of 0 candies runs both once, after Paint.
	b._paint_after_swap()
	_check(shuffles[0] == 1 and rolls[0] == 1, "paint order: Paint with nothing to repaint then shuffles and rolls once (got %d, %d)" % [shuffles[0], rolls[0]])
	_check(not b._paint_pending, "paint order: the pending flag ends with Paint")
	_free_board_tiles(b)
	# A repaint that sets off no match: same, once.
	shuffles[0] = 0
	rolls[0] = 0
	b.grid = _deadlock_grid()
	RunData.joker_slots = ["paint"]
	b.paint_color_override = 5
	b.paint_cells_override = [Vector2i(2, 2)]
	b._paint_pending = true
	b._resolve_cascade()
	b._paint_after_swap()
	_check(int(RunData.round_stats["cur"].get("paint_repainted", 0)) == 1, "paint order: the repaint ran")
	_check(shuffles[0] == 1 and rolls[0] == 1, "paint order: a matchless repaint shuffles and rolls once, after Paint (got %d, %d)" % [shuffles[0], rolls[0]])
	_free_board_tiles(b)
	b.free()


# An 8x8 board of four colors laid out so that no swap makes a match.
func _deadlock_grid() -> Array:
	var g: Array = _grid([])
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			(g[x][y] as Tile).type = x % 2 + 2 * (y % 2)
	return g


# Glassblower mult (#124): every shell shattered while owned adds permanent mult, inside
# the shared joker mult bucket and its cap (settled: tkneeland/match3:D32).
func _test_glassblower_mult() -> void:
	RunData.round_stats = {"cur": RunData.stats_new(), "hist": []}
	_check(String(Jokers.by_id("glassblower").description).contains("mult"), "glassblower mult: the description names the mult")
	_check(RunData.SAVED_FIELDS.has("glassblower_shatters"), "glassblower mult: counter is a saved field")
	_check(RunData.glassblower_mult_bonus(0, 1) == 0.0 and RunData.glassblower_mult_bonus(10, 0) == 0.0, "glassblower mult: nothing without shells or copies")
	_check(_approx(RunData.glassblower_mult_bonus(10, 1), 10.0 * RunData.GLASSBLOWER_MULT_PER_SHATTER), "glassblower mult: grows per shell")
	_check(_approx(RunData.glassblower_mult_bonus(10, 2), 20.0 * RunData.GLASSBLOWER_MULT_PER_SHATTER), "glassblower mult: pays per copy")
	# Shared cap: the bucket plus the grower never passes the cap.
	_check(_approx(BoardScorer.joker_mult_bucket(1.5, 0.5), 2.0), "glassblower mult: joins the bucket additively")
	_check(_approx(BoardScorer.joker_mult_bucket(2.5, 2.0), BoardScorer.JOKER_MULT_BONUS_CAP), "glassblower mult: shares the +3.0 cap with the other jokers")
	_check(_approx(BoardScorer.joker_mult_bucket(0.0, 99.0), BoardScorer.JOKER_MULT_BONUS_CAP), "glassblower mult: alone it stops at the cap")
	# Counting: only while owned, one per shell (not per copy), chains and consumables included.
	var b: Board = Board.new()
	b.grid = _grid([])
	RunData.joker_slots = []
	RunData.glassblower_shatters = 0
	b.spawn_glass(Vector2i(3, 3))
	b._glass_budget = Glass.SHATTERS_PER_MOVE
	b._shatter_glass([Vector2i(3, 3)], _lightning_wave())
	_check(RunData.glassblower_shatters == 0, "glassblower mult: a shell shattered without the joker is not counted")
	_free_board_tiles(b)
	b.grid = _grid([])
	RunData.joker_slots = ["mirror", "glassblower"]
	_check(RunData.count_joker_copies("glassblower") == 2, "glassblower mult: a Mirror makes it two copies")
	RunData.glassblower_shatters = 0
	b.spawn_glass(Vector2i(3, 3))
	b._glass_budget = Glass.SHATTERS_PER_MOVE
	var wave: Dictionary = _lightning_wave()
	b._shatter_glass([Vector2i(3, 3)], wave)
	_check(RunData.glassblower_shatters == 1, "glassblower mult: one shell with two copies counts 1, not 2 (got %d)" % RunData.glassblower_shatters)
	b._shatter_glass([Vector2i(3, 3)], wave)
	_check(RunData.glassblower_shatters == 1, "glassblower mult: a shell shatters, and counts, once")
	_free_board_tiles(b)
	# A chain: every shell the shards break counts too.
	b.grid = _grid([])
	RunData.glassblower_shatters = 0
	RunData.round_stats = {"cur": RunData.stats_new(), "hist": []}
	for x in range(8):
		b.spawn_glass(Vector2i(x, 4))
	b._glass_budget = Glass.SHATTERS_PER_MOVE
	b._shatter_glass([Vector2i(0, 4)], _lightning_wave())
	_check(RunData.glassblower_shatters == int(RunData.round_stats["cur"].get("shatters", 0)) and RunData.glassblower_shatters >= 1,
		"glassblower mult: the counter follows the shatters stat, chains included (got %d)" % RunData.glassblower_shatters)
	_free_board_tiles(b)
	# Scoring: the growth lifts a wave's score; zero shells changes nothing.
	b.grid = _grid([])
	RunData.joker_slots = ["glassblower"]
	RunData.glassblower_shatters = 0
	var base_score: int = b._score_wave([Vector2i(0, 0)], _lightning_wave())
	RunData.glassblower_shatters = 20   # +1.0 mult at 0.05 per shell
	var boosted: int = b._score_wave([Vector2i(0, 0)], _lightning_wave())
	_check(base_score == 10 and boosted == 20, "glassblower mult: 20 shells make a wave x2 (got %d then %d)" % [base_score, boosted])
	RunData.glassblower_shatters = 100000
	var capped: int = b._score_wave([Vector2i(0, 0)], _lightning_wave())
	_check(capped == 40, "glassblower mult: capped at x4 in the shared bucket (got %d)" % capped)
	var w2: Dictionary = _lightning_wave()
	w2["mult_bonus"] = 2.0
	_check(b._score_wave([Vector2i(0, 0)], w2) == 40, "glassblower mult: another joker's bucket and the grower share one cap")
	RunData.joker_slots = ["mirror", "glassblower"]
	RunData.glassblower_shatters = 10   # +0.5 per copy, 2 copies via the Mirror = +1.0
	_check(b._score_wave([Vector2i(0, 0)], _lightning_wave()) == 20, "glassblower mult: a Mirror doubles the per-shell value in the score")
	RunData.joker_slots = []
	_check(b._score_wave([Vector2i(0, 0)], _lightning_wave()) == 10, "glassblower mult: sold, the stored shells add nothing")
	_free_board_tiles(b)
	b.free()
	RunData.glassblower_shatters = 5
	RunData.start_new_run()
	_check(RunData.glassblower_shatters == 0, "glassblower mult: a new run resets the counter")


# Crystallize, Sow and Pickaxe upgrades (#430).
func _test_growth_upgrades() -> void:
	RunData.blackout_color = -1
	RunData.joker_slots = []
	RunData.upgrade_counts = {}
	RunData.round_stats["cur"] = RunData.stats_new()
	# Odds, price, texts.
	for row in [["crystallize", 0.10, 0.15, 17, "match"], ["sow", 0.10, 0.15, 17, "match"], ["pickaxe", 0.20, 0.30, 8, "hit"]]:
		var id: String = row[0]
		_check(Upgrades.flat_chance(id, 0) == 0.0 and is_equal_approx(Upgrades.flat_chance(id, 1), row[1]) and is_equal_approx(Upgrades.flat_chance(id, 2), row[2]), "430: %s odds for 0, 1 and 2 copies" % id)
		_check(is_equal_approx(Upgrades.flat_chance(id, row[3]), 0.90) and is_equal_approx(Upgrades.flat_chance(id, 100), 0.90), "430: %s stops at 90%%" % id)
		_check(Upgrades.cost_of(id, 0) == 30 and Upgrades.cost_of(id, 1) == 45, "430: %s costs 30, then 45" % id)
		_check(Upgrades.status_line(id, 1) == "Owned: 1 · %d%% per %s (next: %d%%)" % [roundi(row[1] * 100), row[4], roundi(row[2] * 100)], "430: %s status line" % id, Upgrades.status_line(id, 1))
		_check(Upgrades.status_line(id, 100).ends_with("(max)"), "430: %s status line at the cap" % id)
	# The row: glass, seeds and the Boulder from the first shop, Pickaxe only once stones come (#482).
	_check(Upgrades.offerable("crystallize") and Upgrades.offerable("sow") and not Upgrades.offerable("pickaxe"), "430: first shop offers Crystallize and Sow, not Pickaxe")
	RunData.joker_slots = ["stonemason"]
	_check(Upgrades.offerable("pickaxe"), "430: the Stonemason unlocks Pickaxe")
	RunData.joker_slots = []
	var seen: Dictionary = {}
	for i in range(60):
		for id in Upgrades.roll_row():
			seen[id] = true
	_check(seen.size() == 9, "430: the first shop's row draws from nine upgrades", str(seen.keys()))
	# No copies: nothing happens and no random number is drawn.
	var b: Board = _stone_board()
	b.jelly_grid = _empty_board_grid()
	var group: Dictionary = {"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]}
	b.upgrade_chance_override = 1.0
	seed(430)
	var next: int = randi()
	seed(430)
	b._apply_growth_upgrades([group])
	_check(randi() == next and b.seeds.is_empty() and _glass_count(b) == 0, "430: no copies, no effect and no random draw")
	# Glass: one plain candy per match, never a special one.
	RunData.upgrade_counts = {"crystallize": 1}
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			if Vector2i(x, y) != Vector2i(5, 5):
				(b.grid[x][y] as Tile).set_wildcard(true)
	b._apply_growth_upgrades([group, group])
	_check((b.grid[5][5] as Tile).is_glass and _glass_count(b) == 1, "430: Crystallize takes the only plain candy and nothing else")
	_check(int(RunData.round_stats["cur"]["upgrade_glass"]) == 1, "430: only a real new shell is counted")
	# Seeds: common, in a cell of the match, full timer, at most 3 on the board.
	RunData.upgrade_counts = {"sow": 1}
	b._apply_growth_upgrades([group, group])
	_check(b.seeds.size() == 2 and b.seeds.keys().all(func(c): return c in group.cells and b.seeds[c].rarity == "common" and b.seeds[c].timer == SeedData.make_seed("common").timer), "430: Sow plants in the match's cells", str(b.seeds))
	var far: Dictionary = {"cells": [Vector2i(0, 7), Vector2i(1, 7), Vector2i(2, 7)]}
	b._apply_growth_upgrades([far, far, far])
	_check(b.seeds.size() == 3, "430: Sow stops at 3 seeds on the board")
	_free_board_tiles(b)
	# Stones: a hit counts twice, never more, and only with a copy.
	for copies in [0, 1]:
		b.grid = _grid([])
		RunData.upgrade_counts = {"pickaxe": copies}
		b.spawn_stone(Vector2i(2, 2), 3)
		b.spawn_stone(Vector2i(5, 5), 2)
		var broken: Array = b._hit_stone_cells([Vector2i(2, 3), Vector2i(5, 4)])
		_check((b.grid[2][2] as Tile).stone_hp == (1 if copies else 2) and broken == ([Vector2i(5, 5)] if copies else []), "430: stone hits with %d Pickaxe" % copies, str(broken))
		_free_board_tiles(b)
	b.grid = _grid([])
	b.spawn_stone(Vector2i(2, 2), 1)
	RunData.round_stats["cur"] = RunData.stats_new()
	_check(b._hit_stone_cells([Vector2i(2, 3)]) == [Vector2i(2, 2)] and int(RunData.round_stats["cur"]["stone_double_hits"]) == 0, "430: a stone broken by the first hit needs no second")
	_free_board_tiles(b)
	b.free()


# Jelly Starter (#485): a match may lay jelly under its candies, and a peeled layer scores.
func _test_jelly_starter() -> void:
	RunData.joker_slots = []
	RunData.upgrade_counts = {}
	RunData.blackout_color = -1
	RunData.wax_joker_id = ""
	RunData.round_stats["cur"] = RunData.stats_new()
	var u: Dictionary = Upgrades.by_id("jelly_starter")
	_check(u.get("name", "") == "Jelly Starter" and Upgrades.offerable("jelly_starter") and Upgrades.cost_of("jelly_starter", 0) == 30 and Upgrades.cost_of("jelly_starter", 1) == 45,
		"jelly starter: on offer with nothing owned, 30 then 45")
	_check(is_equal_approx(Upgrades.flat_chance("jelly_starter", 1), 0.10) and is_equal_approx(Upgrades.flat_chance("jelly_starter", 2), 0.15), "jelly starter: 10%, +5% per extra copy")
	_check(Upgrades.status_line("jelly_starter", 1) == "Owned: 1 · 10% per match (next: 15%)", "jelly starter: status line", Upgrades.status_line("jelly_starter", 1))

	var b: Board = _jf_board()
	b.grid = _grid([])
	var cells: Array = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]
	var group: Dictionary = {"cells": cells, "type": 0}
	var layers: Callable = func() -> Array: return cells.map(func(c: Vector2i) -> int: return int(b.jelly_grid[c.x][c.y]))
	var total: Callable = func() -> int:
		var n: int = 0
		for col in b.jelly_grid:
			for v in col:
				n += int(v)
		return n
	var set_cells: Callable = func(l: int, boss: int) -> void:
		for c in cells:
			b._jelly_set(c, l, boss)

	# No copy: nothing laid, no random number drawn.
	b.upgrade_chance_override = 1.0
	seed(485)
	var next: int = randi()
	seed(485)
	b._apply_growth_upgrades([group])
	_check(randi() == next and total.call() == 0, "jelly starter: no copy, no jelly and no random draw")
	# A hit lays 1 layer under every cell of the match, up to 3.
	RunData.upgrade_counts = {"jelly_starter": 1}
	b._apply_growth_upgrades([group])
	_check(layers.call() == [1, 1, 1] and total.call() == 3, "jelly starter: 1 layer under every cell of the match", str(layers.call()))
	b._apply_growth_upgrades([group, group, group])
	_check(layers.call() == [3, 3, 3], "jelly starter: never above 3 layers", str(layers.call()))
	_check(int(RunData.round_stats["cur"].get("starter_jelly", 0)) == 9, "jelly starter: the stat counts the layers laid", str(RunData.round_stats["cur"].get("starter_jelly")))
	b.upgrade_chance_override = 0.0
	set_cells.call(0, 0)
	b._apply_growth_upgrades([group, group])
	_check(total.call() == 0, "jelly starter: a failed roll lays nothing")
	# Each group rolls its own 10% with one copy.
	b.upgrade_chance_override = -1.0
	seed(485)
	var hits: int = 0
	for i in range(2000):
		set_cells.call(0, 0)
		b._apply_growth_upgrades([group])
		if total.call() > 0:
			hits += 1
	_check(absf(hits / 2000.0 - 0.10) < 0.02, "jelly starter: one copy lays on about 1 match in 10", "%d of 2000" % hits)

	# Pay: 10 a layer, 4 for the Jelly boss's own, whatever the copies.
	var a := Vector2i(0, 5)
	var boss_cell := Vector2i(1, 5)
	var empty := Vector2i(2, 5)
	b._jelly_set(a, 1, 0)
	b._jelly_set(boss_cell, 1, 1)
	for copies in [1, 3]:
		RunData.upgrade_counts = {"jelly_starter": copies}
		var w: Dictionary = Board._new_wave()
		b._apply_jelly_starter_pay([a, boss_cell, empty], w)
		_check(w.bonus_chips == 14 and w.get("chip_parts", {}) == {"jelly_starter": 14}, "jelly starter: 10 a layer and 4 a boss layer with %d copies" % copies, str(w.bonus_chips))
	_check(int(RunData.round_stats["cur"].get("starter_jelly_pay", 0)) == 28, "jelly starter: the pay stat")
	_check(ScoreTrace.joker_name("jelly_starter") == "Jelly Starter", "jelly starter: its own line in the Last wave view")
	RunData.upgrade_counts = {}
	var none: Dictionary = Board._new_wave()
	b._apply_jelly_starter_pay([a, boss_cell], none)
	_check(none.bonus_chips == 0, "jelly starter: no pay without a copy")

	# Jelly Farmer: a layer pays 25 per Farmer copy plus 10.
	RunData.upgrade_counts = {"jelly_starter": 1}
	RunData.joker_slots = ["jelly_farmer", "jelly_farmer"]
	var both: Dictionary = Board._new_wave()
	b._apply_jelly_farmer_pay([a], both)
	b._apply_jelly_starter_pay([a], both)
	_check(both.bonus_chips == 60, "jelly starter: a layer pays both, 25 a Farmer copy and 10", str(both.bonus_chips))
	# Both can lay under one match, never above 3.
	b.upgrade_chance_override = 1.0
	b.jelly_farmer_chance = 1.0
	RunData.round_stats["cur"] = RunData.stats_new()
	set_cells.call(0, 0)
	var lay: Dictionary = Board._new_wave()
	b._apply_on_match_per_group({"jelly_farmer": true}, group, lay)
	b._jelly_farmer_lay(lay)
	b._apply_growth_upgrades([group])
	_check(layers.call() == [3, 3, 3] and int(RunData.round_stats["cur"]["starter_jelly"]) == 3, "jelly starter: lays on top of the Farmer's two", str(layers.call()))
	b._apply_growth_upgrades([group])
	_check(layers.call() == [3, 3, 3] and int(RunData.round_stats["cur"]["starter_jelly"]) == 3, "jelly starter: a full cell takes no more")

	# A Joker Wax replay of the Farmer neither pays nor lays the starter twice.
	RunData.joker_slots = ["jelly_farmer"]
	RunData.wax_joker_id = "jelly_farmer"
	b.jelly_farmer_chance = 0.0
	set_cells.call(1, 0)
	var waxed: Dictionary = Board._new_wave()
	b._dispatch_on_match_effects([group], waxed)
	b._dispatch_joker_wax_effects([group], waxed)
	b._apply_jelly_farmer_pay(cells, waxed)
	b._apply_jelly_starter_pay(cells, waxed)
	_check(RunData.wax_joker_id == "" and waxed.chip_parts.get("jelly_starter", 0) == 30, "jelly starter: a Wax replay pays it once", str(waxed.chip_parts))
	b._damage_jelly_at(cells)
	b._jelly_farmer_lay(waxed)
	b._apply_growth_upgrades([group])
	_check(layers.call() == [1, 1, 1], "jelly starter: a Wax replay lays it once", str(layers.call()))

	# Jelly boss: its layers are at the bottom, peel last and pay 4; a laid layer is progress, never more target.
	RunData.joker_slots = []
	RunData.set_win_target(RunData.WIN_JELLY, 40)
	set_cells.call(1, 1)
	b._apply_growth_upgrades([group])
	_check(layers.call() == [2, 2, 2] and cells.all(func(c: Vector2i) -> bool: return b._boss_layers_at(c) == 1), "jelly starter: lays over a boss layer and keeps it the boss's")
	_check(RunData.win_target(RunData.WIN_JELLY) == 40, "jelly starter: a laid layer never raises the target")
	var peeled: Array = []
	for i in range(3):
		var wave: Dictionary = Board._new_wave()
		b._apply_jelly_starter_pay(cells, wave)
		peeled.append([wave.bonus_chips, b._damage_jelly_at(cells)])
	_check(peeled == [[30, 3], [12, 3], [0, 0]], "jelly starter: laid layers peel first at 10, the boss's last at 4, each counting", str(peeled))
	_free_board_tiles(b)
	b.free()
	RunData.win_state = {}
	RunData.upgrade_counts = {}


# Super Starter (#485): each round starts with a super candy per copy, or a wildcard while no
# super joker is owned.
func _test_super_starter() -> void:
	RunData.joker_slots = []
	RunData.upgrade_counts = {}
	RunData.blackout_color = -1
	RunData.polished_joker_id = ""
	var u: Dictionary = Upgrades.by_id("super_starter")
	_check(u.get("name", "") == "Super Starter" and Upgrades.offerable("super_starter") and Upgrades.cost_of("super_starter", 0) == 30 and Upgrades.cost_of("super_starter", 1) == 45,
		"super starter: on offer with nothing owned, 30 then 45")
	var lines: Array = [0, 1, 4].map(func(n: int) -> String: return Upgrades.status_line("super_starter", n))
	_check(lines == ["Owned: 0 · next: 1 super at round start", "Owned: 1 · 1 super at round start (next: 2 supers)", "Owned: 4 · 4 supers at round start (max)"], "super starter: status lines", str(lines))
	var gold: int = RunData.gold
	RunData.gold = 1000
	RunData.upgrade_counts = {"super_starter": 3}
	_check(RunData.buy_upgrade("super_starter") and not RunData.buy_upgrade("super_starter") and RunData.upgrade_count("super_starter") == 4 and not Upgrades.offerable("super_starter"),
		"super starter: stops at 4 copies and leaves the row")
	RunData.gold = gold

	# The Early jokers draw the same random numbers as before the starter shared their code.
	RunData.upgrade_counts = {}
	RunData.joker_slots = ["early_four", "early_five"]
	var e: Board = _base_board()
	seed(485)
	e.place_starting_supers(["early_four", "early_five"])
	var after: int = randi()
	_check(_wild_cells(e) == [[Vector2i(2, 2), "5+", []], [Vector2i(6, 2), "4", []]] and after == 2836261664, "super starter: the Early jokers' supers land where they did", "%s, %d" % [_wild_cells(e), after])
	_free_board_tiles(e)
	e.free()

	# No copy: nothing placed, no random number drawn.
	RunData.joker_slots = ["row_clearer"]
	var z: Board = _base_board()
	seed(485)
	var next: int = randi()
	seed(485)
	z.super_starter_round_start()
	_check(randi() == next and _wild_cells(z).is_empty(), "super starter: no copy, nothing placed and no random draw")
	_free_board_tiles(z)
	z.free()

	# Jokers owned, and what each placed candy must be: [shape, effects], "" for a wildcard.
	var cases: Array = [
		["no joker", [], [["", []]]],
		["one shape", ["row_clearer"], [["4", ["row_clearer"]]]],
		["two shapes", ["row_clearer", "area_bomb"], [["4", ["row_clearer"]], ["intersection", ["area_bomb"]]]],
		["a Mirror", ["mirror", "row_clearer"], [["4", ["row_clearer", "row_clearer"]]]],
	]
	RunData.blackout_color = 2
	for c in cases:
		RunData.joker_slots = c[1]
		var seen: Dictionary = {}
		var bad: Array = []
		for copies in [1, 2, 3, 4]:
			for run in range(10):
				seed(4850 + 10 * copies + run)
				RunData.upgrade_counts = {"super_starter": copies}
				RunData.round_stats = {}
				RunData.round_stats["cur"] = RunData.stats_new()
				# A match-free board with something of every kind no super may go on, and
				# Blackout candies (color 2) among the rest.
				var b: Board = _base_board()
				for y in range(Board.GRID_HEIGHT):
					(b.grid[0][y] as Tile).set_cotton_candy(true)
					(b.grid[1][y] as Tile).set_stone(true, 2)
					(b.grid[2][y] as Tile).set_bomb(true, 5)
					(b.grid[3][y] as Tile).set_glass(true)
				(b.grid[4][4] as Tile).mark_super("5+", [])
				b.super_starter_round_start()
				var placed: Array = _wild_cells(b).filter(func(w: Array) -> bool: return w[0] != Vector2i(4, 4))
				if placed.size() != copies:
					bad.append("%d copies placed %s" % [copies, placed])
				for w in placed:
					var cell: Vector2i = w[0]
					var kind: Array = [w[1], w[2]]
					seen[str(kind)] = true
					if cell.x < 4 or (b.grid[cell.x][cell.y] as Tile).type == 2:
						bad.append("on a taken cell %s" % cell)
					if not c[2].has(kind):
						bad.append("placed %s" % str(kind))
				var want_supers: int = 0 if (c[1] as Array).is_empty() else copies
				var cur: Dictionary = RunData.round_stats["cur"]
				if int(cur.get("starter_supers", 0)) != want_supers or int(cur.get("starter_wildcards", 0)) != copies - want_supers:
					bad.append("stats %s / %s" % [cur.get("starter_supers"), cur.get("starter_wildcards")])
				if not BoardMatcher.find_all_matches(b.grid).is_empty():
					bad.append("a finished match")
				_free_board_tiles(b)
				b.free()
		_check(bad.is_empty() and seen.size() == (c[2] as Array).size(), "super starter: %s, 1 to 4 copies" % c[0], "%s %s" % [bad.slice(0, 4), seen.keys()])
	RunData.blackout_color = -1

	# Next to five Early supers, on random match-free boards.
	for jokers in [["row_clearer"], []]:
		RunData.joker_slots = jokers
		RunData.upgrade_counts = {"super_starter": 4}
		var bad: Array = []
		for run in range(40):
			seed(4900 + run)
			var p: Board = _base_board()
			for col in p.grid:
				for t in col:
					(t as Tile).set_type(randi() % 6)
			p._break_ready_matches()
			p.place_starting_supers(["early_four", "early_four", "early_five", "early_cross", "early_square"])
			p.super_starter_round_start()
			if _wild_cells(p).size() != 9 or not BoardMatcher.find_all_matches(p.grid).is_empty():
				bad.append("run %d: %d wild, %d matched" % [run, _wild_cells(p).size(), BoardMatcher.find_all_matches(p.grid).size()])
			_free_board_tiles(p)
			p.free()
		_check(bad.is_empty(), "super starter: no finished match next to five Early supers, jokers %s" % [jokers], str(bad.slice(0, 4)))

	# Pairs everywhere, so any wild candy finishes a match: it is still placed, and the match broken up.
	RunData.joker_slots = []
	RunData.upgrade_counts = {"super_starter": 1}
	var crowded: Board = _base_board()
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			(crowded.grid[x][y] as Tile).set_type(((x / 2) + y) % 2)
	crowded.super_starter_round_start()
	_check(_wild_cells(crowded).size() == 1 and BoardMatcher.find_all_matches(crowded.grid).is_empty(), "super starter: a crowded board gets its wildcard and no finished match")
	_free_board_tiles(crowded)
	crowded.free()

	# No quiet cell, and one that would finish a match no re-roll can break: a wildcard at (0, 0),
	# so wilding (1, 0) lines up two of them and any third candy. Wilding (6, 5) only finishes
	# a match with the two candies beside it, which can be re-rolled. All other candies are glass.
	for jokers in [[], ["row_clearer"]]:
		for open in [[Vector2i(1, 0), Vector2i(6, 5)], [Vector2i(1, 0)]]:
			RunData.joker_slots = jokers
			RunData.upgrade_counts = {"super_starter": 1}
			var bad: Array = []
			for run in range(20):
				seed(4950 + run)
				var t: Board = _base_board()
				(t.grid[4][5] as Tile).set_type(0)
				(t.grid[5][5] as Tile).set_type(0)
				for x in range(Board.GRID_WIDTH):
					for y in range(Board.GRID_HEIGHT):
						if not open.has(Vector2i(x, y)):
							(t.grid[x][y] as Tile).set_glass(true)
				(t.grid[0][0] as Tile).set_glass(false)
				(t.grid[0][0] as Tile).set_wildcard(true)
				t.super_starter_round_start()
				var placed: Array = _wild_cells(t).map(func(w: Array) -> Vector2i: return w[0]).filter(
						func(c: Vector2i) -> bool: return c != Vector2i(0, 0))
				var want: Array = [Vector2i(6, 5)] if open.has(Vector2i(6, 5)) else []
				if placed != want or not BoardMatcher.find_all_matches(t.grid).is_empty():
					bad.append("run %d: %s, %d matched" % [run, placed, BoardMatcher.find_all_matches(t.grid).size()])
				_free_board_tiles(t)
				t.free()
			_check(bad.is_empty(), "super starter: never a finished match, jokers %s, open %s" % [jokers, open], str(bad.slice(0, 4)))

	# Joker Polish places through the Early jokers' call, which the starter is no part of.
	RunData.joker_slots = ["early_four"]
	RunData.upgrade_counts = {"super_starter": 2}
	var q: Board = _base_board()
	RunData.polished_joker_id = "early_four"
	q.place_starting_supers(["early_four"])
	_check(_wild_cells(q).size() == 1, "super starter: a Polish used after round start places no extra super")
	RunData.polished_joker_id = ""
	_free_board_tiles(q)
	q.free()
	RunData.joker_slots = []
	RunData.upgrade_counts = {}


# The match-free (x + 2y) % 6 board, on Tiles of its own.
func _base_board() -> Board:
	var b: Board = Board.new()
	b.grid = _empty_board_grid()
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			var t: Tile = Tile.new()
			t.set_type((x + 2 * y) % 6)
			b.grid[x][y] = t
	return b


# [cell, super shape ("" for a plain wildcard), effects] of every wild candy, column by column.
func _wild_cells(b: Board) -> Array:
	var out: Array = []
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			var t: Tile = b.grid[x][y]
			if t.is_wildcard:
				out.append([Vector2i(x, y), t.shape_type if t.is_super else "", t.effects if t.is_super else []])
	return out


# Color Starter (#485): copies are kept per color, the card prints one color, and an owned
# color is printed more often.
func _test_color_starter() -> void:
	RunData.joker_slots = []
	RunData.upgrade_counts = {}
	RunData.color_starter_copies = [0, 0, 0, 0, 0, 0]
	RunData.blackout_color = -1
	var u: Dictionary = Upgrades.by_id("color_starter")
	_check(u.get("name", "") == "Color Starter" and Upgrades.offerable("color_starter") and RunData.upgrade_cost("color_starter") == 30, "color starter: on offer with nothing owned, for 30")
	# With nothing owned, the row draws from exactly the nine starters.
	var offered: Array = Upgrades.catalog().map(func(e: Dictionary) -> String: return e.id).filter(func(id: String) -> bool: return Upgrades.offerable(id))
	offered.sort()
	var starters: Array = ["blast", "color_starter", "crystallize", "jelly_starter", "lightning", "sow", "spark", "stone_starter", "super_starter"]
	_check(offered == starters, "starters: nine upgrades show with nothing owned", str(offered))
	_check(["jelly_starter", "color_starter", "super_starter"].all(func(id: String) -> bool: return RunData.upgrade_cost(id) == 30), "starters: each new one costs 30")
	var odds: Array = [0, 1, 2, 8, 20].map(func(n: int) -> int: return roundi(Upgrades.color_chance(n) * 100.0))
	_check(odds == [0, 20, 30, 90, 90], "color starter: 20%, +10% per extra copy, at most 90%", str(odds))

	# The printed color, by copies owned of each color: [copies, share of each color].
	var sixth: float = 1.0 / 6.0
	for row in [
		["none owned", [0, 0, 0, 0, 0, 0], [sixth, sixth, sixth, sixth, sixth, sixth]],
		["one color", [1, 0, 0, 0, 0, 0], [0.60, 0.08, 0.08, 0.08, 0.08, 0.08]],
		["3 and 1", [3, 1, 0, 0, 0, 0], [0.45, 0.15, 0.10, 0.10, 0.10, 0.10]],
		["all six", [3, 1, 1, 1, 1, 1], [0.375, 0.125, 0.125, 0.125, 0.125, 0.125]],
	]:
		var rng := RandomNumberGenerator.new()
		rng.seed = 485
		var got: Array = [0, 0, 0, 0, 0, 0]
		for i in range(6000):
			got[Upgrades.roll_color(row[1], rng)] += 1
		var off: Array = range(6).filter(func(c: int) -> bool: return absf(got[c] / 6000.0 - row[2][c]) > 0.02)
		_check(off.is_empty(), "color starter: printed colors with %s" % row[0], str(got))
	# Its own generator: a shop roll shifts no seeded refill.
	seed(485)
	var next: int = randi()
	seed(485)
	Upgrades.roll_color([1, 0, 0, 0, 0, 0])
	_check(randi() == next, "color starter: the color roll draws nothing from the global generator")

	# Buying keeps copies per color; the price counts them all.
	var gold: int = RunData.gold
	RunData.gold = 1000
	_check(RunData.buy_upgrade("color_starter", 0) and RunData.buy_upgrade("color_starter", 1), "color starter: two colors bought")
	_check(RunData.color_starter_copies == [1, 1, 0, 0, 0, 0] and RunData.upgrade_count("color_starter") == 2 and RunData.gold == 1000 - 30 - 45, "color starter: 1 of each, 30 then 45", str(RunData.color_starter_copies))
	_check(RunData.upgrade_cost("color_starter") == 68 and not RunData.upgrade_counts.has("color_starter"), "color starter: the third copy costs 68, and there is one record only")
	RunData.add_upgrade("color_starter")
	RunData.add_upgrade("color_starter", 6)
	_check(RunData.upgrade_count("color_starter") == 4, "color starter: a copy without a valid color gets one", str(RunData.color_starter_copies))
	RunData.add_upgrade("blast", 3)
	_check(RunData.upgrade_count("blast") == 1 and RunData.upgrade_count("color_starter") == 4, "color starter: other upgrades ignore the color")
	RunData.gold = gold
	RunData.upgrade_counts = {}

	# Status lines, in the shop (with the card's color) and without one.
	RunData.color_starter_copies = [1, 2, 0, 0, 0, 0]
	_check(Upgrades.status_line("color_starter", 3, 0) == "Owned: 3 (1 of this color) · 20% per match (next: 30%)", "color starter: status of the printed color", Upgrades.status_line("color_starter", 3, 0))
	_check(Upgrades.status_line("color_starter", 3, 2) == "Owned: 3 (0 of this color) · 0% per match (next: 20%)", "color starter: status of a color not owned", Upgrades.status_line("color_starter", 3, 2))
	_check(Upgrades.status_line("color_starter", 3) == "Owned: 3 · circle 20%, square 30%", "color starter: status of the owned colors", Upgrades.status_line("color_starter", 3))
	RunData.color_starter_copies = [8, 0, 0, 0, 0, 0]
	_check(Upgrades.status_line("color_starter", 8, 0) == "Owned: 8 (8 of this color) · 90% per match (max)", "color starter: status at the cap", Upgrades.status_line("color_starter", 8, 0))
	RunData.color_starter_copies = [0, 0, 0, 0, 0, 0]
	_check(Upgrades.status_line("color_starter", 0, 4) == "Owned: 0 · 0% per match (next: 20%)", "color starter: status with nothing owned", Upgrades.status_line("color_starter", 0, 4))
	_check(Upgrades.status_line("color_starter", 0) == "Owned: 0 · next: 20% per match", "color starter: status with no card and nothing owned", Upgrades.status_line("color_starter", 0))

	# The Items lists: one icon and count per owned color, plain hover text, Blackout named.
	_check(Upgrades.owned_lines(false).is_empty(), "color starter: nothing on the Items list without a copy")
	RunData.color_starter_copies = [2, 0, 0, 0, 0, 1]
	var bare: String = "".join(Upgrades.owned_lines(false))
	_check(bare.contains("Color Starter") and bare.contains("circle.svg[/img]\u00a0×2") and bare.contains("hexagon.svg[/img]\u00a0×1") and not bare.contains("square.svg") and not bare.contains("[hint"), "color starter: one icon and count per owned color", bare)
	var line: String = "".join(Upgrades.owned_lines())
	var hover: String = line.get_slice("[hint=\"", 1).get_slice("\"]", 0)
	_check(hover.contains("circle 30%") and hover.contains("hexagon 20%") and not hover.contains("[") and not hover.contains("Blackout"), "color starter: the hover text names the colors", hover)
	RunData.blackout_color = 0
	hover = "".join(Upgrades.owned_lines()).get_slice("[hint=\"", 1).get_slice("\"]", 0)
	_check(hover.contains("circle does nothing this round (Blackout)") and not hover.contains("hexagon does nothing"), "color starter: the hover says which color Blackout stops", hover)
	RunData.blackout_color = -1

	# A new run owns none.
	RunData.start_new_run()
	_check(RunData.color_starter_copies == [0, 0, 0, 0, 0, 0] and RunData.upgrade_count("color_starter") == 0, "color starter: a new run owns none")

	# Playtest and scenario setup put a copy on a named color.
	var cfg: Dictionary = PlaytestBoot.parse(PackedStringArray(["--playtest", "upgrades=color_starter:5,color_starter:5,color_starter:0,blast"]))
	var no_save: bool = PlaytestBoot.no_save
	PlaytestBoot.apply(cfg)
	PlaytestBoot.no_save = no_save
	_check(RunData.color_starter_copies == [1, 0, 0, 0, 0, 2] and RunData.upgrade_count("blast") == 1, "color starter: playtest upgrades=color_starter:5 sets the color", str(RunData.color_starter_copies))
	Scenarios.apply_setup({"color_copies": {2: 2, 4: 1}})
	_check(RunData.color_starter_copies == [0, 0, 2, 0, 1, 0], "color starter: scenario color_copies", str(RunData.color_starter_copies))
	_test_color_starter_repaint()


# The effect (#485): each color owned rolls its own chance to repaint a candy next to a match.
func _test_color_starter_repaint() -> void:
	RunData.joker_slots = []
	RunData.upgrade_counts = {}
	RunData.blackout_color = -1
	RunData.round_stats["cur"] = RunData.stats_new()
	# A board all of color 2, after a 3-match across the middle was popped.
	var b: Board = _base_board()
	var group: Dictionary = {"cells": [Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3)], "type": 2}
	for c in group.cells:
		b.grid[c.x][c.y].free()
		b.grid[c.x][c.y] = null
	# The cells up, down, left and right of it.
	var around: Array = [Vector2i(2, 3), Vector2i(6, 3), Vector2i(3, 2), Vector2i(4, 2), Vector2i(5, 2), Vector2i(3, 4), Vector2i(4, 4), Vector2i(5, 4)]
	var reset: Callable = func() -> void:
		for col in b.grid:
			for t in col:
				if t != null:
					(t as Tile).set_type(2)
	var painted: Callable = func() -> Dictionary:
		var out: Dictionary = {}
		for x in range(Board.GRID_WIDTH):
			for y in range(Board.GRID_HEIGHT):
				var t: Tile = b.grid[x][y]
				if t != null and t.type != 2:
					out[Vector2i(x, y)] = t.type
		return out
	reset.call()
	b.upgrade_chance_override = 1.0

	RunData.color_starter_copies = [0, 0, 0, 0, 0, 0]
	seed(485)
	var next: int = randi()
	seed(485)
	b._apply_growth_upgrades([group])
	_check(randi() == next and painted.call().is_empty(), "color starter: no copy, nothing repainted and no random draw")

	RunData.color_starter_copies = [1, 0, 0, 0, 0, 0]
	b._apply_growth_upgrades([group])
	var got: Dictionary = painted.call()
	_check(got.size() == 1 and around.has(got.keys()[0]) and got.values() == [0], "color starter: one candy next to the match takes the color", str(got))
	_check(int(RunData.round_stats["cur"].get("color_repaints", 0)) == 1, "color starter: the stat counts the repaints")

	# A candy is repainted once a wave, whatever the colors and matches.
	reset.call()
	RunData.round_stats["cur"] = RunData.stats_new()
	RunData.color_starter_copies = [1, 0, 0, 0, 1, 0]
	var groups: Array = []
	for i in range(10):
		groups.append(group)
	b._apply_growth_upgrades(groups)
	got = painted.call()
	_check(got.size() == 8 and got.keys().all(func(c: Vector2i) -> bool: return around.has(c)) and got.values().has(0) and got.values().has(4)
		and int(RunData.round_stats["cur"]["color_repaints"]) == 8, "color starter: no candy is repainted twice in a wave", str(got))
	b.upgrade_chance_override = 0.0
	reset.call()
	b._apply_growth_upgrades(groups)
	_check(painted.call().is_empty(), "color starter: a failed roll repaints nothing")
	b.upgrade_chance_override = 1.0

	# The same candies Paint skips: only the last of the eight is a bare candy.
	RunData.blackout_color = 5
	RunData.color_starter_copies = [3, 0, 0, 0, 0, 0]
	(b.grid[2][3] as Tile).mark_super("4", [])
	(b.grid[6][3] as Tile).set_wildcard(true)
	(b.grid[3][2] as Tile).set_bomb(true, 5)
	(b.grid[4][2] as Tile).set_cotton_candy(true)
	(b.grid[5][2] as Tile).set_stone(true, 2)
	(b.grid[3][4] as Tile).set_glass(true)
	(b.grid[4][4] as Tile).set_type(5)   # Blackout candy
	b._apply_growth_upgrades([group, group])
	got = painted.call()
	_check(got == {Vector2i(4, 4): 5, Vector2i(5, 4): 0},   # the Blackout candy itself is still color 5
		"color starter: never a super, wildcard, bomb, cotton candy, stone, glass or Blackout candy", str(got))
	_free_board_tiles(b)
	b.free()

	# A copy in the Blackout color does nothing.
	b = _base_board()
	for col in b.grid:
		for t in col:
			(t as Tile).set_type(2)
	b.upgrade_chance_override = 1.0
	RunData.color_starter_copies = [0, 0, 0, 0, 0, 2]
	seed(485)
	next = randi()
	seed(485)
	b._apply_growth_upgrades([{"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]}])
	_check(randi() == next and b.grid.all(func(col: Array) -> bool: return col.all(func(t: Tile) -> bool: return t.type == 2)), "color starter: the Blackout color is never painted and draws nothing")
	RunData.blackout_color = -1

	# Each color rolls its own chance: 1 copy of one about 20%, 7 of another about 80%.
	b.upgrade_chance_override = -1.0
	RunData.color_starter_copies = [1, 0, 0, 0, 7, 0]
	seed(485)
	var hits: Array = [0, 0, 0, 0, 0, 0]
	var row: Dictionary = {"cells": [Vector2i(3, 3), Vector2i(4, 3), Vector2i(5, 3)]}
	for i in range(2000):
		b._apply_growth_upgrades([row])
		for col in b.grid:
			for t in col:
				if (t as Tile).type != 2:
					hits[(t as Tile).type] += 1
					(t as Tile).set_type(2)
	_check(absf(hits[0] / 2000.0 - 0.20) < 0.03 and absf(hits[4] / 2000.0 - 0.80) < 0.03, "color starter: each color rolls its own chance", str(hits))
	_free_board_tiles(b)
	b.free()


# The saved copies per color (#485), bad data included. Runs inside _test_save_roundtrip
# so the dev's real save is already backed up.
func _test_color_starter_saves() -> void:
	var none: Array = [0, 0, 0, 0, 0, 0]
	for row in [
		["a save without the key", {}, none],
		["a string", {"color_starter_copies": "red"}, none],
		["a number", {"color_starter_copies": 5}, none],
		["a dictionary", {"color_starter_copies": {"0": 3}}, none],
		["extra entries", {"color_starter_copies": [1, 2, 3, 4, 5, 6, 7, 8]}, [1, 2, 3, 4, 5, 6]],
		["missing entries", {"color_starter_copies": [2]}, [2, 0, 0, 0, 0, 0]],
		["non-numbers", {"color_starter_copies": ["3", null, true, [1], {}, 2]}, [0, 0, 0, 0, 0, 2]],
		["out of range", {"color_starter_copies": [-4, 99, 2.9, 16, 17, 1e300]}, [0, 16, 2, 16, 16, 16]],
		["a second record", {"color_starter_copies": [0, 1, 0, 0, 0, 0], "upgrade_counts": {"color_starter": 5, "blast": 2}}, [0, 1, 0, 0, 0, 0]],
	]:
		var data: Dictionary = {"save_version": 8}
		data.merge(row[1])
		RunData.color_starter_copies = [7, 7, 7, 7, 7, 7]
		_load_save_dict(data)
		var got: Array = RunData.color_starter_copies
		_check(got == row[2] and got.all(func(n) -> bool: return typeof(n) == TYPE_INT), "color starter load: %s" % row[0], str(got))
	_check(RunData.upgrade_count("color_starter") == 1 and not RunData.upgrade_counts.has("color_starter") and RunData.upgrade_count("blast") == 2, "color starter load: upgrade_counts keeps no second record", str(RunData.upgrade_counts))
	_load_save_dict({"save_version": 8, "color_starter_copies": [16, 16, 16, 16, 16, 16]})
	_check(RunData.upgrade_count("color_starter") == 96 and RunData.upgrade_cost("color_starter") > 0, "color starter load: every color at the most still has a price", str(RunData.upgrade_cost("color_starter")))


# Seed build (#483): gate, Rich Soil, Rainfall, Bigger Garden and the rare pool.
func _test_seed_boosters() -> void:
	var ids: Array = ["harvest", "rich_soil", "rainfall", "bigger_garden", "seedbed", "perennials"]
	RunData.joker_slots = []
	RunData.upgrade_counts = {}
	_check(ids.all(func(id): return not Upgrades.offerable(id)), "483: no seed booster without Sow or the Gardener")
	RunData.upgrade_counts = {"sow": 1}
	_check(ids.all(func(id): return Upgrades.offerable(id)), "483: Sow opens the seed boosters")
	RunData.upgrade_counts = {}
	RunData.joker_slots = ["gardener"]
	_check(ids.all(func(id): return Upgrades.offerable(id)), "483: the Gardener opens the seed boosters")
	RunData.joker_slots = []
	_check(ids.all(func(id): return Upgrades.cost_of(id, 0) == (90 if id == "perennials" else 45)), "483: the boosters start at 45, Perennials at 90")
	_check(Upgrades.status_line("perennials", 0) == "Owned: 0 · next: seeds stay" and Upgrades.status_line("perennials", 1) == "Owned: 1 · seeds stay (max)", "483: Perennials status line", Upgrades.status_line("perennials", 1))
	RunData.upgrade_counts = {"sow": 1, "perennials": 1}
	_check(not Upgrades.offerable("perennials"), "483: one Perennials is all there is")
	RunData.upgrade_counts = {}
	_check(Upgrades.status_line("rich_soil", 1) == "Owned: 1 · 20% / 5% uncommon / rare (next: 40% / 10%)", "483: Rich Soil status line", Upgrades.status_line("rich_soil", 1))
	_check(Upgrades.status_line("rainfall", 4) == "Owned: 4 · 2 / 6 / 11 matches by rarity (max)", "483: Rainfall status line", Upgrades.status_line("rainfall", 4))
	_check(Upgrades.status_line("bigger_garden", 0) == "Owned: 0 · next: up to 4 seeds", "483: Bigger Garden status line", Upgrades.status_line("bigger_garden", 0))

	# Rainfall: 1 less per copy, never under 2, and the growth icon still runs from seed to bud.
	for row in [[0, [6, 10, 15]], [1, [5, 9, 14]], [4, [2, 6, 11]], [20, [2, 2, 2]]]:
		RunData.upgrade_counts = {"rainfall": row[0]}
		for i in range(3):
			var rarity: String = SeedData.TIMERS.keys()[i]
			var planted: int = SeedData.make_seed(rarity).timer
			_check(planted == row[1][i], "483: a %s seed with %d Rainfall" % [rarity, row[0]], str(planted))
			_check(SeedData.growth_stage(rarity, planted) == 0 and SeedData.growth_stage(rarity, 1) >= 2, "483: its icon with %d Rainfall" % row[0])
	RunData.upgrade_counts = {}

	# The rare pool: a joker 5% of the time, and the weights are percentages.
	var weights: int = 0
	for e in SeedData.POOLS[SeedData.RARE]:
		weights += int(e[1])
	_check(weights == 100, "483: the rare pool adds up to 100", str(weights))
	var rng := RandomNumberGenerator.new()
	rng.seed = 483
	var jokers: int = 0
	for _i in range(10000):
		if SeedData.roll_hatch(SeedData.RARE, rng).kind == "joker":
			jokers += 1
	_check(jokers > 400 and jokers < 600, "483: a rare seed hatches a joker about 5% of the time", "%d of 10000" % jokers)

	for text in [Upgrades.by_id("sow").description, Jokers.by_id("gardener").description, Items.by_id("geode").description]:
		_check(String(text).contains("a common seed") and String(text).contains("(rarer with Rich Soil)"), "483: every card that plants a seed names Rich Soil", text)

	# Rich Soil: no copy draws nothing, then the odds, for every seed the board plants itself.
	var b: Board = _stone_board()
	b.jelly_grid = _empty_board_grid()
	seed(483)
	var next: int = randi()
	seed(483)
	_check(b._planted_rarity() == "common" and randi() == next, "483: no Rich Soil, a common seed and no random draw")
	for copies in [1, 2, 4]:
		RunData.upgrade_counts = {"rich_soil": copies}
		RunData.round_stats["cur"] = RunData.stats_new()
		var got: Dictionary = {"common": 0, "uncommon": 0, "rare": 0}
		for _i in range(4000):
			got[b._planted_rarity()] += 1
		_check(absf(got.uncommon / 4000.0 - 0.20 * copies) < 0.04 and absf(got.rare / 4000.0 - 0.05 * copies) < 0.02 and (copies < 4 or got.common == 0),
			"483: Rich Soil odds with %d copies" % copies, str(got))
		_check(int(RunData.round_stats["cur"]["rich_seeds"]) == got.uncommon + got.rare, "483: rich seeds are counted")
	# With 4 copies nothing planted is common, wherever it comes from. A packet keeps its rarity.
	b.upgrade_chance_override = 1.0
	RunData.upgrade_counts = {"rich_soil": 4, "sow": 1}
	b._apply_growth_upgrades([{"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]}])
	b.geode_kind_override = "seed"
	b._geode_rolls[Vector2i(5, 5)] = "seed"
	b._geode_drop(Vector2i(5, 5))
	RunData.joker_slots = ["gardener"]
	for _i in range(400):
		b._gardener_roll(Vector2i(7, 7))
	_check(b.seeds.size() == 3 and b.seeds.values().all(func(s): return s.rarity != "common"), "483: Sow, Geode and Gardener seeds use Rich Soil", str(b.seeds))
	RunData.consumables = ["seed_packet_common"]
	for col in b.jelly_grid:
		col.fill(0)
	b.arm_seed_packet("common")
	b._dispatch_armed_click(Vector2i(3, 6))
	_check(b.seeds.has(Vector2i(3, 6)) and b.seeds[Vector2i(3, 6)].rarity == "common", "483: a common packet stays common")

	# Bigger Garden: the limit Sow and the Gardener share. A Geode drop ignores it.
	var far: Dictionary = {"cells": [Vector2i(0, 7), Vector2i(1, 7), Vector2i(2, 7)]}
	var near: Dictionary = {"cells": [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0)]}
	var mid: Dictionary = {"cells": [Vector2i(0, 3), Vector2i(1, 3), Vector2i(2, 3)]}
	for row in [[0, 3], [1, 4], [5, 8], [9, 8]]:
		b.seeds.clear()
		RunData.upgrade_counts = {"sow": 1, "bigger_garden": row[0]}
		b._apply_growth_upgrades([far, far, far, near, near, near, mid, mid, mid])
		_check(b.seeds.size() == row[1], "483: Sow stops at %d seeds with %d Bigger Garden" % [row[1], row[0]], str(b.seeds.size()))
		for i in range(300):
			b._gardener_roll(Vector2i(4 + i % 4, i % 8))
		_check(b.seeds.size() == row[1], "483: the Gardener shares that limit", str(b.seeds.size()))
	b._geode_rolls[Vector2i(5, 5)] = "seed"
	b._geode_drop(Vector2i(5, 5))
	_check(b.seeds.has(Vector2i(5, 5)) and b.seeds.size() == 9, "483: a Geode still drops at the limit")
	_free_board_tiles(b)
	b.free()
	RunData.upgrade_counts = {}
	RunData.joker_slots = []
	RunData.consumables = []


# Harvest (#483): a hatch scores, more for each earlier hatch of the run, through the
# multipliers of the wave (or item) that hatched it.
func _test_harvest() -> void:
	RunData.blackout_color = -1
	RunData.joker_slots = []
	RunData.permanent_items = ["first_strike"]
	RunData.first_strike_used = false
	RunData.sugar_rush_charges = 0
	RunData.seed_hatches = 3
	_check(Upgrades.status_line("harvest", 1) == "Owned: 1 · 80 points a hatch now (next: 160)", "harvest: status line", Upgrades.status_line("harvest", 1))
	var ripe: Callable = func(b: Board, cells: Array) -> void:
		for c in cells:
			b.seeds[c] = {"rarity": "common", "timer": 1}
	for copies in [0, 1, 2]:
		RunData.round_stats = {}
		RunData.seed_hatches = 0
		RunData.upgrade_counts = {"harvest": copies}
		var b: Board = _stone_board()
		b.seed_hatch_override = "gold"
		b._score_wave([Vector2i(0, 0)], _lightning_wave().merged({"touch": true}, true))
		ripe.call(b, [Vector2i(1, 1), Vector2i(5, 5)])
		b._water_seeds([Vector2i(1, 1), Vector2i(5, 5)])
		var wave: Dictionary = _lightning_wave()
		wave.score_mirror_mult = 2.0
		var got: int = b._score_late(wave)
		_check(got == 220 * copies and b.score == got, "harvest: two hatches in one wave pay 50 and 60 a copy, x2 for the wave (%d copies)" % copies, "%d, %d" % [got, b.score])
		_check(RunData.seed_hatches == 2 and int(RunData._stats_cur().seeds_hatched) == 2 and int(RunData._stats_cur().harvest_points) == 110 * copies, "harvest: hatches are counted with %d copies" % copies)
		var last: Array = b.last_trace.rows().back()
		_check(b.last_trace.gained == 10 + got and (copies == 0 or last.slice(0, 2) == ["Harvest", "+%d" % got]), "harvest: a line of its own in the Last wave view", str(last))
		_check(b._score_late(wave) == 0 and not RunData.first_strike_used, "harvest: pays once and leaves First Strike")
		_free_board_tiles(b)
		b.free()
	# Dense Ore in the same wave: both are paid, each with its own line, also without a scored candy.
	RunData.upgrade_counts = {"harvest": 1, "dense_ore": 1}
	for candies in [1, 0]:
		RunData.seed_hatches = 0
		var b: Board = _stone_board()
		b.seed_hatch_override = "gold"
		var wave: Dictionary = _lightning_wave().merged({"touch": true}, true)
		b._score_wave([Vector2i(0, 0)] if candies else [], wave)
		ripe.call(b, [Vector2i(1, 1)])
		b._water_seeds([Vector2i(1, 1)])
		b.spawn_stone(Vector2i(5, 5), 1)
		b._break_stones([Vector2i(5, 5)])
		_check(b._score_late(wave) == 70 and b.score == 70, "harvest: scores next to Dense Ore", str(b.score))
		var rows: Array = b.last_trace.rows()
		_check(rows.slice(-2).map(func(r: Array) -> String: return r[0]) == ["Harvest", "Dense Ore"] and b.last_trace.gained == 70 + 10 * candies, "harvest: both lines show (%d candies)" % candies, str(rows))
		_free_board_tiles(b)
		b.free()
	# A seed an item hatches pays too, and the count is part of the run.
	RunData.upgrade_counts = {"harvest": 1}
	var ib: Board = _stone_board()
	ib.jelly_grid = range(Board.GRID_WIDTH).map(func(_x: int) -> Array: return [0, 0, 0, 0, 0, 0, 0, 0])
	ib.seed_hatch_override = "gold"
	ripe.call(ib, [Vector2i(3, 3)])
	ib._damage_jelly_for_consumable([Vector2i(2, 3)])
	_check(ib.score == 60 and RunData.seed_hatches == 2, "harvest: a hatch from an item scores", "%d, %d" % [ib.score, RunData.seed_hatches])
	_free_board_tiles(ib)
	ib.free()
	_check(RunData.SAVED_FIELDS.has("seed_hatches"), "harvest: the count is saved")
	RunData.start_new_run()
	_check(RunData.seed_hatches == 0, "harvest: a new run counts from 0")
	RunData.permanent_items = []
	RunData.upgrade_counts = {}


# --- Glass build (#484) ---------------------------------------------------------

# The gate, the numbers, the status lines, Fine Crystal and Glassworks.
func _test_glass_build() -> void:
	var ids: Array = ["fine_crystal", "refraction", "shatterstorm", "glassworks"]
	RunData.start_new_run()
	RunData.blackout_color = -1
	var shown: Callable = func() -> int: return ids.filter(func(id: String) -> bool: return Upgrades.offerable(id)).size()
	RunData.permanent_items = ["geode", "shard_seeker"]
	_check(shown.call() == 0, "glass build: closed without Crystallize or the Glassblower, a Geode or Shard Seeker included")
	RunData.permanent_items = []
	RunData.upgrade_counts = {"crystallize": 1}
	_check(shown.call() == 4, "glass build: Crystallize opens all four")
	RunData.upgrade_counts = {}
	RunData.joker_slots = ["glassblower"]
	_check(shown.call() == 4, "glass build: the Glassblower opens all four")
	_check(ids.map(func(id: String) -> int: return Upgrades.cost_of(id, 0)) == [45, 90, 90, 45], "glass build: prices")
	RunData.upgrade_counts = {"fine_crystal": 30, "refraction": 4, "shatterstorm": 5, "glassworks": 4}
	_check(ids.filter(func(id: String) -> bool: return Upgrades.offerable(id)) == ["fine_crystal"], "glass build: copy limits 4, 5 and 4; Fine Crystal has none")
	RunData.joker_slots = []
	var lines: Dictionary = {
		"fine_crystal": ["Owned: 0 · next: glass scores ×3", "Owned: 1 · glass scores ×3 (next: 4)", "Owned: 9 · glass scores ×11 (next: 12)"],
		"refraction": ["Owned: 0 · 0% per shard (next: 20%)", "Owned: 1 · 20% per shard (next: 30%)", "Owned: 4 · 50% per shard (max)"],
		"shatterstorm": ["Owned: 0 · next: 20 points, 12 a swap", "Owned: 1 · 20 points, 12 a swap (next: 40 points, 14)", "Owned: 5 · 100 points, 20 a swap (max)"],
		"glassworks": ["Owned: 0 · next: 3 at round start", "Owned: 1 · 3 at round start (next: 6)", "Owned: 4 · 12 at round start (max)"],
	}
	for id in lines:
		var got: Array = [0, 1, 9 if id == "fine_crystal" else int(Upgrades.by_id(id).max_copies)].map(func(n: int) -> String: return Upgrades.status_line(id, n))
		_check(got == lines[id], "glass build: %s status lines" % id, str(got))
	_check(range(7).map(func(n: int) -> int: return Glass.shatter_limit(n)) == [10, 12, 14, 16, 18, 20, 20], "shatterstorm: 2 more shatters a copy, at most 20")
	_check(is_equal_approx(Upgrades.flat_chance("refraction", 9), 0.5), "refraction: never above 50%")

	# Fine Crystal: matches, items and the cascade share glass_mult.
	for copies in [0, 1, 2]:
		RunData.upgrade_counts = {"fine_crystal": copies}
		var b: Board = _stone_board()
		b.spawn_glass(Vector2i(0, 0))
		var wave_score: int = b._score_wave([Vector2i(0, 0), Vector2i(1, 0)], _lightning_wave())
		var item_score: int = int(b._consumables._tally([Vector2i(0, 0), Vector2i(1, 0)]).gained)
		_check(wave_score == 30 + 10 * copies and item_score == wave_score, "fine crystal: glass scores ×%d with %d copies, a plain candy stays at 10" % [2 + copies, copies], "%d, %d" % [wave_score, item_score])
		_free_board_tiles(b)
		b.free()

	# Glassworks: 3 a copy, only on candies that can take a shell.
	for copies in [0, 1, 4, 9]:
		RunData.round_stats = {}
		RunData.upgrade_counts = {"glassworks": copies}
		RunData.blackout_color = 0
		var b: Board = _stone_board()
		b.spawn_stone(Vector2i(1, 1), 2)
		(b.grid[2][2] as Tile).mark_super("4", [])
		b.glassworks_round_start()
		var want: int = 3 * mini(copies, 4)
		var blacked: int = 0
		for x in range(8):
			for y in range(8):
				var t: Tile = b.grid[x][y]
				if t.is_glass and (t.type == 0 or t.is_super or t.is_stone):
					blacked += 1
		_check(b.count_glass() == want and int(RunData._stats_cur().glassworks_glass) == want and blacked == 0, "glassworks: %d copies start with %d glass" % [copies, want], str(b.count_glass()))
		_free_board_tiles(b)
		b.free()
	RunData.blackout_color = -1
	var full: Board = _stone_board()
	for x in range(8):
		for y in range(8):
			if x + y > 0:
				full.spawn_stone(Vector2i(x, y), 1)
	full.glassworks_round_start()
	_check(full.count_glass() == 1, "glassworks: stops when no plain candy is left")
	_free_board_tiles(full)
	full.free()
	_check(RunData.glass_note({"shatters": 7, "refracted": 2, "shatter_best": 5}) == " glass7/2/5" and RunData.glass_note({}) == "", "glass build: the Feedback note")
	RunData.upgrade_counts = {}
	RunData.round_stats = {}


# Shatterstorm: the limit in every place that starts a move, and the points.
func _test_shatterstorm() -> void:
	RunData.start_new_run()
	RunData.blackout_color = -1
	RunData.permanent_items = ["first_strike"]
	for copies in [0, 1, 2]:
		RunData.round_stats = {}
		RunData.upgrade_counts = {"shatterstorm": copies}
		var b: Board = _stone_board()
		_check(b._glass_budget == 10 + 2 * copies, "shatterstorm: the round's first move may shatter %d" % (10 + 2 * copies), str(b._glass_budget))
		b._glass_budget = 0
		b._reset_move_limits()
		_check(b._glass_budget == 10 + 2 * copies, "shatterstorm: the next moves too (%d copies)" % copies)
		# Two lone shells, their neighbours stones, so that nothing else can shatter.
		for c in [Vector2i(0, 0), Vector2i(7, 7)]:
			b.spawn_glass(c)
		var wave: Dictionary = _lightning_wave()
		wave.score_mirror_mult = 2.0
		b._score_wave([Vector2i(4, 4)], wave.merged({"touch": true}))
		b._shatter_glass([Vector2i(0, 0), Vector2i(7, 7)], wave)
		var got: int = b._score_late(wave)
		_check(got == 80 * copies and b.score == got, "shatterstorm: two shells pay 20 each a copy, x2 for the wave (%d copies)" % copies, str(got))
		_check(int(RunData._stats_cur().shatter_points) == 40 * copies and int(RunData._stats_cur().shatter_best) == 2, "shatterstorm: stats (%d copies)" % copies)
		_check(not RunData.first_strike_used and b._score_late(wave) == 0, "shatterstorm: pays once and leaves First Strike")
		if copies > 0:
			_check(b.last_trace.rows().any(func(r: Array) -> bool: return r[0] == "Shatterstorm"), "shatterstorm: a line in the Last wave view", str(b.last_trace.rows()))
		# Past the limit a shell pops without a shatter, so without points.
		b.spawn_glass(Vector2i(3, 0))
		b._glass_budget = 0
		b._shatter_glass([Vector2i(3, 0)], _lightning_wave())
		_check(b._score_late(_lightning_wave()) == 0, "shatterstorm: a shell past the limit scores nothing extra")
		# An item starts its own move and pays too.
		b.jelly_grid = range(8).map(func(_x: int) -> Array: return [0, 0, 0, 0, 0, 0, 0, 0])
		b.score = 0
		var used: Dictionary = b._shatter_for_consumable([Vector2i(3, 0)])
		_check(b._glass_budget == 9 + 2 * copies, "shatterstorm: an item use has the raised limit")
		b._damage_jelly_for_consumable(used.cells, used.stones)
		_check(b.score == 20 * copies, "shatterstorm: an item's shatter scores (%d copies)" % copies, str(b.score))
		_free_board_tiles(b)
		b.free()
	RunData.upgrade_counts = {}
	RunData.permanent_items = []
	RunData.round_stats = {}


# Refraction, chance forced to 100% where the outcome matters.
func _test_refraction() -> void:
	RunData.start_new_run()
	RunData.blackout_color = -1
	var never: Callable = func(_c: Vector2i) -> bool: return false
	var three: Callable = func() -> int: return 3
	var origin := Vector2i(3, 3)
	# The pure core: refracted cells are no hits, keep their path and are asked once each.
	var asked: Array = []
	var res: Dictionary = Glass.resolve([origin], _all_neighbours_plain, func(c: Vector2i) -> bool: return c == Vector2i(4, 4),
		10, three, 5, false, func(c: Vector2i) -> bool: asked.append(c); return true)
	_check(res.shattered == [origin, Vector2i(4, 4)] and res.hits == [Vector2i(4, 4)] and res.refracted == asked
		and res.paths.size() == res.hits.size() + res.refracted.size(), "refraction: glass still breaks, every other pick is refracted once", str(res))
	var same: bool = true
	for sd in range(1, 30):
		seed(sd)
		var plain: Dictionary = Glass.resolve([origin], _all_neighbours_plain, never, 10)
		var next: int = randi()
		seed(sd)
		same = same and Glass.resolve([origin], _all_neighbours_plain, never, 10, Callable(), 0, false, never) == plain and randi() == next
	_check(same, "refraction: a shard that does not refract changes nothing")

	# On the board. The shards of (3, 3) hit its 8 neighbours (Shard Seeker x7: 8 shards or more).
	var ring: Array = Lightning.DIRS8.map(func(d: Vector2i) -> Vector2i: return origin + d)
	var fill: Callable = func() -> Board:
		RunData.permanent_items = range(7).map(func(_i: int) -> String: return "shard_seeker")
		RunData.upgrade_counts = {"refraction": 1}
		RunData.round_stats = {}
		var b: Board = _stone_board()
		b.jelly_grid = range(8).map(func(_x: int) -> Array: return [0, 0, 0, 0, 0, 0, 0, 0])
		b.upgrade_chance_override = 1.0
		b.spawn_glass(origin)
		return b
	var b: Board = fill.call()
	var wave: Dictionary = _lightning_wave()
	var hits: Array = b._shatter_glass([origin], wave)
	_check(hits.is_empty() and wave.extra_destroys.is_empty() and b._refracted.size() == 8 and b.count_glass() == 1
		and int(RunData._stats_cur().get("shard_pops", 0)) == 0, "refraction: 8 candies wait, none pops, scores or has a shell yet", str(hits))
	# A blast over one of them in the same wave: it pops as a plain candy, and its neighbour is not hit again.
	wave.extra_destroys[ring[0]] = true
	_check(b._shatter_glass([origin], wave).is_empty() and wave.shattered.size() == 1, "refraction: a waiting candy cannot shatter in the wave that made it")
	(b.grid[ring[0].x][ring[0].y] as Tile).free()
	b.grid[ring[0].x][ring[0].y] = null
	(b.grid[origin.x][origin.y] as Tile).set_glass(false)
	b._place_refracted()
	_check(b.count_glass() == 7 and int(RunData._stats_cur().refracted) == 7 and b._refracted.is_empty(), "refraction: those still there turn into glass", str(b.count_glass()))
	b.upgrade_chance_override = 0.0
	wave = _lightning_wave()
	b._shatter_glass([ring[1]], wave)
	_check(wave.shattered.has(ring[1]), "refraction: the new glass shatters in a later wave")
	b.grid[ring[0].x][ring[0].y] = Tile.new()
	_free_board_tiles(b)
	b.free()

	# A second shatter of the same wave does not hit a waiting candy.
	b = fill.call()
	wave = _lightning_wave()
	b._shatter_glass([origin], wave)
	b.upgrade_chance_override = 0.0
	b.spawn_glass(Vector2i(5, 3))
	wave.extra_destroys[Vector2i(5, 3)] = true
	hits = b._shatter_glass([origin], wave)
	_check(not hits.is_empty() and not hits.any(func(c: Vector2i) -> bool: return ring.has(c)), "refraction: later shards of the wave pass over a waiting candy", str(hits))
	_free_board_tiles(b)
	b.free()

	# Special candies are hit as without the upgrade.
	b = fill.call()
	b.spawn_glass(ring[0])
	b.spawn_stone(ring[1], 2)
	(b.grid[ring[2].x][ring[2].y] as Tile).mark_super("4", [])
	(b.grid[ring[3].x][ring[3].y] as Tile).set_wildcard(true)
	(b.grid[ring[4].x][ring[4].y] as Tile).set_bomb(3)
	(b.grid[ring[5].x][ring[5].y] as Tile).set_cotton_candy(true)
	b.place_seed(ring[6], "common")
	# Only the ring counts: the shell at ring[0] throws shards of its own.
	b._shatter_glass([origin], _lightning_wave())
	var in_ring: Array = ring.filter(func(c: Vector2i) -> bool: return b._refracted.has(c))
	_check(in_ring == [ring[7]], "refraction: glass, stone, super, wildcard, bomb, cotton candy and a candy on a seed never refract", str(in_ring))
	_free_board_tiles(b)
	b.free()
	# Blackout candy in the zone pops as today.
	b = fill.call()
	b.spawn_glass(Vector2i(3, 7))
	RunData.blackout_color = (b.grid[2][7] as Tile).type
	wave = _lightning_wave()
	b._shatter_glass([Vector2i(3, 7)], wave)
	_check(wave.extra_destroys.has(Vector2i(2, 7)) and not b._refracted.has(Vector2i(2, 7)), "refraction: Blackout candy never refracts")
	RunData.blackout_color = -1
	_free_board_tiles(b)
	b.free()
	# Items: the shells go on in the step every item runs after its pop.
	b = fill.call()
	var used: Dictionary = b._shatter_for_consumable([origin])
	_check(used.cells == [origin] and b._refracted.size() == 8, "refraction: an item's shards refract too", str(used.cells))
	b._damage_jelly_for_consumable(used.cells, used.stones)
	_check(b._refracted.is_empty() and int(RunData._stats_cur().refracted) == 8, "refraction: an item leaves the glass behind")
	_free_board_tiles(b)
	b.free()
	RunData.upgrade_counts = {}
	RunData.permanent_items = []
	RunData.round_stats = {}


# Every watering shows on the board (#483): the frame moves on each one, for each rarity.
func _test_seed_frame() -> void:
	RunData.upgrade_counts = {}
	var rect := Rect2(10, 20, 100, 100)
	var length: Callable = func(line: PackedVector2Array) -> float:
		var sum: float = 0.0
		for i in range(1, line.size()):
			sum += line[i - 1].distance_to(line[i])
		return sum
	for rainfall in [0, 4]:
		RunData.upgrade_counts = {"rainfall": rainfall}
		for rarity in SeedData.TIMERS:
			var total: int = SeedData.timer_for(rarity)
			for given in range(total + 1):
				var line: PackedVector2Array = SeedLayer.frame_line(rect, SeedData.growth_share(rarity, total - given))
				_check(is_equal_approx(length.call(line), 400.0 * given / total), "seed frame: %s, %d of %d waterings (Rainfall %d)" % [rarity, given, total, rainfall], str(line))
	RunData.upgrade_counts = {}
	_check(SeedLayer.frame_line(rect, 0.375) == PackedVector2Array([Vector2(10, 20), Vector2(110, 20), Vector2(110, 70)]), "seed frame: fills clockwise from the top left")
	# A match on any side of the seed grows it, whichever way the match runs; a corner does not.
	for m in [[[1, 4], [2, 4], [3, 4]], [[5, 4], [6, 4], [7, 4]], [[3, 3], [3, 4], [3, 5]], [[5, 4], [5, 5], [5, 6]], [[4, 1], [4, 2], [4, 3]], [[3, 5], [4, 5], [5, 5]], [[4, 3], [4, 4], [4, 5]]]:
		var seeds: Dictionary = {Vector2i(4, 4): {"rarity": "common", "timer": 6}}
		SeedData.water(seeds, m.map(func(c): return Vector2i(c[0], c[1])))
		_check(seeds[Vector2i(4, 4)].timer == 5, "seed: a match on its side grows it", str(m))
	var corner: Dictionary = {Vector2i(4, 4): {"rarity": "common", "timer": 6}}
	SeedData.water(corner, [Vector2i(5, 5), Vector2i(6, 5), Vector2i(7, 5)])
	_check(corner[Vector2i(4, 4)].timer == 6, "seed: a match that only touches its corner does not")


# Perennials and Seedbed (#483): what is on the board when a round starts.
func _test_garden() -> void:
	RunData.joker_slots = []
	RunData.upgrade_counts = {}
	RunData.round_stats = {}
	var b: Board = _stone_board()
	b.seeds = {Vector2i(6, 1): {"rarity": "rare", "timer": 4}, Vector2i(2, 3): {"rarity": "common", "timer": 5}}
	RunData.garden = b.garden_snapshot()
	_check(RunData.garden == [[2, 3, "common", 1], [6, 1, "rare", 11]], "garden: cell, rarity and waterings are kept", str(RunData.garden))
	var plant: Callable = func(upgrades: Dictionary) -> Dictionary:
		b.seeds.clear()
		RunData.upgrade_counts = upgrades
		b.spawn_seed_tiles()
		return b.seeds
	seed(483)
	var next: int = randi()
	seed(483)
	_check(plant.call({}).is_empty() and randi() == next, "garden: nothing is planted without the upgrades, and no random draw")
	_check(plant.call({"perennials": 1}) == {Vector2i(2, 3): {"rarity": "common", "timer": 5}, Vector2i(6, 1): {"rarity": "rare", "timer": 4}},
		"garden: the seeds come back with their growth", str(b.seeds))
	_check(RunData.garden.size() == 2, "garden: planting does not empty it")
	_check(int(RunData._stats_cur().seeds_left) == 2 and RunData.seed_note(RunData._stats_cur()) == " seed0/2" and RunData.seed_note({}) == "", "garden: the round note")
	plant.call({"perennials": 1, "rainfall": 4})
	_check(b.seeds[Vector2i(2, 3)].timer == 1 and b.seeds[Vector2i(6, 1)].timer == 1, "garden: Rainfall bought in between helps, but a seed needs 1 more", str(b.seeds))
	# From a save the numbers are floats; anything broken is left out.
	RunData.garden = [[2.0, 3.0, "common", 1.0], [2, 3, "rare", 0], [9, 1, "common", 0], [-1, 0, "common", 0], [1, 1, "golden", 0], [1, 1], "x", null, {}, [4, 4, "uncommon", -5]]
	_check(plant.call({"perennials": 1}) == {Vector2i(2, 3): {"rarity": "common", "timer": 5}, Vector2i(4, 4): {"rarity": "uncommon", "timer": 10}}, "garden: bad rows are skipped", str(b.seeds))
	# Seedbed: 1 a copy, up to the limit, after the kept seeds.
	RunData.garden = [[2, 3, "common", 1], [6, 1, "rare", 11]]
	for row in [[{"seedbed": 1}, 1], [{"seedbed": 3}, 3], [{"seedbed": 4}, 3], [{"seedbed": 4, "bigger_garden": 1}, 4], [{"seedbed": 9, "bigger_garden": 5}, 4], [{"seedbed": 4, "perennials": 1}, 3]]:
		RunData.round_stats = {}
		plant.call(row[0])
		_check(b.seeds.size() == row[1] and b.seeds.values().all(func(s): return row[0].has("perennials") or s == {"rarity": "common", "timer": 6}), "garden: Seedbed with %s" % str(row[0]), str(b.seeds))
	_check(b.seeds.has(Vector2i(2, 3)) and b.seeds.has(Vector2i(6, 1)) and int(RunData._stats_cur().seedbed_seeds) == 1, "garden: Seedbed fills up behind the kept seeds")
	RunData.garden = [[0, 0, "common", 0], [1, 0, "common", 0], [2, 0, "common", 0], [3, 0, "common", 0]]
	_check(plant.call({"perennials": 1, "seedbed": 2}).size() == 4, "garden: kept seeds may be over the limit, then Seedbed adds none")
	# Once the round is over nothing grows: the garden is already put away.
	b.seeds = {Vector2i(2, 3): {"rarity": "common", "timer": 1}}
	RunData.seed_hatches = 0
	b.closed = true
	b._water_seeds([Vector2i(2, 3)])
	_check(b.seeds.size() == 1 and RunData.seed_hatches == 0, "garden: no seed hatches after the round")
	_free_board_tiles(b)
	b.free()
	RunData.start_new_run()
	_check(RunData.garden.is_empty(), "garden: a new run starts without one")
	RunData.upgrade_counts = {}


# Inside _test_save_roundtrip, where the real save is backed up.
func _test_garden_save() -> void:
	RunData.start_new_run()
	RunData.garden = [[2, 3, "common", 1], [6, 1, "rare", 11]]
	RunData.seed_hatches = 4
	RunData.add_upgrade("perennials")
	RunData.save_game("shop")
	RunData.garden = []
	RunData.seed_hatches = 0
	RunData.upgrade_counts = {}
	RunData.load_game()
	var b: Board = _stone_board()
	b.spawn_seed_tiles()
	_check(b.garden_snapshot() == [[2, 3, "common", 1], [6, 1, "rare", 11]] and RunData.seed_hatches == 4, "garden: survives the save file", str(b.seeds))
	_free_board_tiles(b)
	b.free()
	# A save from before #483 has neither.
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(RunData.SAVE_PATH))
	old.erase("garden")
	old.erase("seed_hatches")
	var f: FileAccess = FileAccess.open(RunData.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	RunData.load_game()
	_check(RunData.garden == [] and RunData.seed_hatches == 0, "garden: an older save loads without one")


func _glass_count(b: Board) -> int:
	var n: int = 0
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			n += 1 if (b.grid[x][y] as Tile).is_glass else 0
	return n


# Orchard Keeper (#114): counts hatches while owned, pays 3 gold per hatch per copy.
func _test_orchard_keeper() -> void:
	var j: Dictionary = Jokers.by_id("orchard_keeper")
	_check(not j.is_empty() and j.name == "Orchard Keeper" and j.category == "passive" and j.rarity == "uncommon" and int(j.cost) == 70, "orchard keeper: catalog entry (passive, uncommon, 70g)")
	var ascii_ok: bool = true
	for ch in String(j.get("description", "")):
		if ch.unicode_at(0) > 255 and ch != CoinGlyph.CHAR:
			ascii_ok = false
	_check(ascii_ok and String(j.description).contains(CoinGlyph.amount(3)), "orchard keeper: description names 3 and the coin, no other glyphs above U+00FF")
	# Pay helper: literals from the spec (3 gold per hatch per copy, before Greed Token).
	_check(RunData.orchard_keeper_pay(3, 1) == 9, "orchard keeper pay: 3 hatched, 1 copy = 9")
	_check(RunData.orchard_keeper_pay(3, 2) == 18, "orchard keeper pay: 3 hatched, 2 copies = 18")
	_check(RunData.orchard_keeper_pay(0, 2) == 0 and RunData.orchard_keeper_pay(5, 0) == 0, "orchard keeper pay: nothing hatched or no copies = 0")
	# What Main pays at the end of a round, Greed Token on top.
	RunData.joker_slots = ["orchard_keeper"]
	RunData.orchard_hatches = 3
	RunData.permanent_items = []
	_check(RunData.orchard_keeper_gold() == 9, "orchard keeper gold: 3 hatched this run, 1 copy held = 9 (got %d)" % RunData.orchard_keeper_gold())
	RunData.permanent_items = ["greed_token"]
	_check(RunData.orchard_keeper_gold() == 11, "orchard keeper pay: Greed Token x1.25 turns 9 into 11 (got %d)" % RunData.orchard_keeper_gold())
	RunData.permanent_items = []
	# Counter via Board._water_seeds: only while owned, 1 per hatch not per copy.
	var b: Board = Board.new()
	b.grid = _grid([])
	RunData.orchard_hatches = 0
	RunData.joker_slots = []
	b.seeds = {Vector2i(4, 4): {"rarity": "common", "timer": 1}}
	b._water_seeds([Vector2i(4, 4)])
	_check(RunData.orchard_hatches == 0, "orchard keeper: a hatch without the joker is not counted")
	RunData.joker_slots = ["orchard_keeper"]
	b.seeds = {Vector2i(4, 4): {"rarity": "common", "timer": 1}}
	b._water_seeds([Vector2i(4, 4)])
	_check(RunData.orchard_hatches == 1, "orchard keeper: a hatch while owned adds 1")
	b.seeds = {Vector2i(4, 4): {"rarity": "common", "timer": 3}}
	b._water_seeds([Vector2i(4, 4)])
	_check(RunData.orchard_hatches == 1, "orchard keeper: watering without a hatch adds nothing")
	RunData.joker_slots = ["orchard_keeper", "orchard_keeper"]
	b.seeds = {Vector2i(4, 4): {"rarity": "common", "timer": 1}, Vector2i(1, 1): {"rarity": "common", "timer": 1}}
	b._water_seeds([Vector2i(4, 4), Vector2i(1, 1)])
	_check(RunData.orchard_hatches == 3, "orchard keeper: two hatches with two copies add 2, not 4 (got %d)" % RunData.orchard_hatches)
	_free_board_tiles(b)
	b.free()
	_check(RunData.SAVED_FIELDS.has("orchard_hatches"), "orchard keeper: counter is a saved field")


# Gardener (#113): passive joker, ~1 in 10 refilled cells plants a seed (common
# unless Rich Soil), at most GARDENER_SEED_CAP on the board, more with Bigger Garden.
func _test_gardener() -> void:
	var b: Board = Board.new()
	RunData.joker_slots = []
	seed(11)
	var planted_without: int = 0
	for i in range(100):
		if b._gardener_roll(Vector2i(i % Board.GRID_WIDTH, (i / Board.GRID_WIDTH) % Board.GRID_HEIGHT)):
			planted_without += 1
	_check(planted_without == 0 and b.seeds.is_empty(), "gardener: no seeds without the joker")
	RunData.joker_slots = ["gardener"]
	seed(12)
	var planted: int = 0
	for i in range(1000):
		b.seeds.clear()
		if b._gardener_roll(Vector2i(i % Board.GRID_WIDTH, (i / Board.GRID_WIDTH) % Board.GRID_HEIGHT)):
			planted += 1
	_check(planted >= 60 and planted <= 140, "gardener: plants about 1 in 10 refills (got %d/1000)" % planted)
	b.seeds.clear()
	seed(13)
	for i in range(200):
		b._gardener_roll(Vector2i(i % Board.GRID_WIDTH, (i / Board.GRID_WIDTH) % Board.GRID_HEIGHT))
	_check(b.seeds.size() == Board.GARDENER_SEED_CAP, "gardener: stops at the seed cap")
	_check(not b._gardener_roll(Vector2i(7, 7)), "gardener: no seed past the cap")
	var all_common: bool = true
	for c in b.seeds:
		if b.seeds[c].rarity != SeedData.COMMON:
			all_common = false
	_check(all_common, "gardener: planted seeds are common")
	b.free()


func _test_dynamic_music() -> void:
	var m := MusicIntensity.new()
	_check(m.target_intensity() == 0.0 and m.intensity == 0.0, "music: starts silent (intensity 0)")
	m.on_score(50, 100)
	_check(is_equal_approx(m.target_intensity(), MusicIntensity.W_SCORE * 0.5), "music: score progress raises the target")
	m.on_score(500, 100)
	_check(is_equal_approx(m.progress, 1.0), "music: progress caps at 1")
	m.on_score(10, 0)
	_check(m.progress == 0.0, "music: a target of 0 gives no progress")
	m.reset()
	for _i in 3:
		m.on_wave()
	var t3: float = m.target_intensity()
	for _i in 10:
		m.on_wave()
	_check(t3 > 0.0 and is_equal_approx(m.target_intensity(), MusicIntensity.W_CASCADE), "music: cascade depth raises the target and caps")
	m.on_move_made()
	_check(m.cascade_depth == 0 and m.streak == 1, "music: a cascading swap clears depth and starts a streak")
	m.on_wave()
	m.on_move_made()
	_check(m.streak == 0, "music: a swap with one wave breaks the streak")
	m.reset()
	for _s in 9:
		m.on_wave()
		m.on_wave()
		m.on_move_made()
	_check(is_equal_approx(m.target_intensity(), MusicIntensity.W_STREAK), "music: streak share caps")
	m.reset()
	m.on_score(100, 100)
	var up: float = m.step(0.5)
	_check(up > 0.0 and up < m.target_intensity(), "music: intensity rises toward the target by the attack rate")
	for _i in 100:
		m.step(0.5)
	_check(is_equal_approx(m.intensity, m.target_intensity()), "music: intensity settles on the target")
	m.on_score(0, 100)
	var down: float = m.step(1.0)
	_check(down < MusicIntensity.W_SCORE and down > 0.0, "music: intensity falls slower than it rises")
	_check(MusicIntensity.layer_gain(0, 3, 0.0) == 1.0, "music: base layer always plays")
	_check(MusicIntensity.layer_gain(1, 3, 0.2) == 0.0, "music: layer 1 silent below its band")
	_check(MusicIntensity.layer_gain(1, 3, 1.0) == 1.0, "music: layer 1 full at the top")
	var mid: float = MusicIntensity.layer_gain(2, 3, 0.8)
	_check(mid > 0.0 and mid < 1.0, "music: layer fades in across its band")
	_check(MusicIntensity.layer_gain(5, 3, 1.0) == 0.0 and MusicIntensity.layer_gain(0, 0, 1.0) == 0.0, "music: out-of-range layer has no gain")

	# The autoload node with no stems in the repo: silent no-op, no errors.
	var mus = load("res://scripts/Music.gd").new()
	_check(mus.find_stems("res://tests/no_such_dir").is_empty(), "music: no stems found for a missing folder")
	mus.begin_round(100)
	_check(not mus.active and mus.players.is_empty(), "music: no stems means inactive and no players")
	mus.on_score(50, 100)
	mus.on_wave()
	mus.on_move_made()
	mus.end_round()
	mus.free()

# A .wav stem has no `loop` property: it loops through loop_mode (#468).
func _test_wav_music_loops() -> void:
	var music = load("res://scripts/Music.gd")
	# [format, stereo, data bytes, frames]
	for spec in [[AudioStreamWAV.FORMAT_8_BITS, false, 1000, 1000], [AudioStreamWAV.FORMAT_16_BITS, true, 4000, 1000]]:
		var wav := AudioStreamWAV.new()
		wav.format = spec[0]
		wav.stereo = spec[1]
		var data := PackedByteArray()
		data.resize(spec[2])
		wav.data = data
		music.set_looping(wav)
		_check(wav.loop_mode == AudioStreamWAV.LOOP_FORWARD and wav.loop_begin == 0 and wav.loop_end == spec[3],
				"music: a wav stem of %d bytes loops over its whole length" % spec[2], "mode %d, %d to %d" % [wav.loop_mode, wav.loop_begin, wav.loop_end])
	var own := AudioStreamWAV.new()
	own.loop_mode = AudioStreamWAV.LOOP_PINGPONG
	own.loop_begin = 10
	own.loop_end = 20
	music.set_looping(own)
	_check(own.loop_mode == AudioStreamWAV.LOOP_PINGPONG and own.loop_begin == 10 and own.loop_end == 20, "music: a wav with its own loop points keeps them")
	for stream in [AudioStreamOggVorbis.new(), AudioStreamMP3.new()]:
		music.set_looping(stream)
		_check(stream.loop, "music: a %s stem loops" % stream.get_class())


# A version 4 save's Negative Buffer joker took its extra joker slot with it (#468).
func _test_negative_buffer_slot() -> void:
	var negative: Dictionary = {"save_version": 4, "joker_slots": ["reckless", "buffer"], "joker_modifiers": {"buffer": {"is_negative": true}}, "bonus_joker_slots": 2.0}
	var m: Dictionary = RunData._migrate_save(negative)
	_check(int(m["bonus_joker_slots"]) == 1, "buffer migrate: a Negative Buffer joker's slot goes with it", str(m["bonus_joker_slots"]))
	_check(int(RunData._migrate_save(m)["bonus_joker_slots"]) == 1 and negative["bonus_joker_slots"] == 2.0, "buffer migrate: once only, input not mutated")
	var plain: Dictionary = {"save_version": 4, "joker_slots": ["buffer"], "joker_modifiers": {}, "bonus_joker_slots": 1.0}
	_check(int(RunData._migrate_save(plain)["bonus_joker_slots"]) == 1, "buffer migrate: a plain Buffer joker leaves the slots alone")


# --- Boss modifier pop-up is solid and times out (#322) ----------------------

func _test_boss_banner_popup() -> void:
	var src: String = FileAccess.get_file_as_string("res://scripts/Main.gd")
	_check(src.contains("boss_banner.mouse_filter = Control.MOUSE_FILTER_STOP"), "boss banner: pop-up swallows clicks")
	_check(src.contains("get_tree().create_timer(BOSS_BANNER_SECONDS)"), "boss banner: pop-up auto-dismisses on a timer")


# Blackout candy (#310): tiles of the Blackout color take no shiny, charge or
# hatched super, and a fresh round strips what the pre-boss grid gave them.
func _test_blackout_candy() -> void:
	RunData.joker_slots = ["charger"]
	var b: Board = Board.new()
	var bt: Tile = Tile.new()
	bt.set_type(2)
	var ot: Tile = Tile.new()
	ot.set_type(3)
	RunData.blackout_color = 2
	_check(b._is_blackout_tile(bt) and not b._is_blackout_tile(ot), "blackout candy: only the Blackout color counts")
	b.charger_chance_override = 1.0
	b._roll_charge(bt)
	b._roll_charge(ot)
	_check(not bt.is_charged and ot.is_charged, "blackout candy: never rolls a charge, other colors still do")
	RunData.blackout_color = -1
	b._roll_charge(bt)
	_check(bt.is_charged, "blackout candy: no boss, no restriction")
	bt.set_charged(false)
	# Round-start charge and hatch skip it; strip clears early shiny/charged.
	b.grid = _empty_board_grid()
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			var t: Tile = Tile.new()
			t.set_type(2 if x == 0 else 3)
			b.grid[x][y] = t
	RunData.blackout_color = 2
	RunData.upgrade_counts = {Upgrades.UPGRADE_CHARGE_RATE: 10}
	var cells: Array = b._round_start_charge_cells(10)
	var skipped: bool = cells.size() == 10
	for c in cells:
		if c.x == 0:
			skipped = false
	_check(skipped, "blackout candy: round-start charge skips it")
	for i in range(30):
		var res: Dictionary = b._hatch_super({})
		if res.has("cell") and (res["cell"] as Vector2i).x == 0:
			skipped = false
	_check(skipped, "blackout candy: a hatched super never lands on it")
	for t in [b.grid[0][0], b.grid[0][1], b.grid[1][0]]:
		(t as Tile).set_shiny(true)
		(t as Tile).set_charged(true)
	b.strip_blackout_effects()
	_check(not (b.grid[0][0] as Tile).is_shiny and not (b.grid[0][1] as Tile).is_charged, "blackout candy: strip clears shiny and charge")
	_check((b.grid[1][0] as Tile).is_shiny and (b.grid[1][0] as Tile).is_charged, "blackout candy: strip leaves other colors alone")
	# #311: above the zone a Blackout tile is immune to bolts and the Blast upgrade;
	# inside the zone (bottom row, always part of it) it can be hit like any tile.
	_check(b._is_blackout_shielded(Vector2i(0, 0)), "blackout candy: shielded above the zone")
	_check(not b._is_blackout_shielded(Vector2i(0, Board.GRID_HEIGHT - 1)), "blackout candy: not shielded in the zone")
	_check(not b._is_blackout_shielded(Vector2i(1, 0)), "blackout candy: other colors never shielded")
	(b.grid[4][4] as Tile).free()   # fresh plain tile: the hatch test above may have made others supers
	var plain: Tile = Tile.new()
	plain.set_type(3)
	b.grid[4][4] = plain
	_check(not b._is_bolt_target(Vector2i(0, 0), {}) and b._is_bolt_target(Vector2i(4, 4), {}), "blackout candy: immune to chain lightning, other colors still targets")
	_check(b._is_bolt_target(Vector2i(0, Board.GRID_HEIGHT - 1), {}), "blackout candy: bolts may hit it in the zone")
	RunData.upgrade_counts = {Upgrades.UPGRADE_BLAST: 1}
	b.upgrade_chance_override = 1.0
	var bwave: Dictionary = {"extra_destroys": {}}
	b._apply_blast_upgrade([{"cells": [Vector2i(1, 1)], "type": 3}], bwave)
	_check(bwave.extra_destroys.has(Vector2i(1, 1)) and bwave.extra_destroys.has(Vector2i(2, 2)), "blackout candy: blast still hits other colors")
	_check(not bwave.extra_destroys.has(Vector2i(0, 1)) and not bwave.extra_destroys.has(Vector2i(0, 0)) and not bwave.extra_destroys.has(Vector2i(0, 2)), "blackout candy: blast skips it above the zone")
	# #313: a blast records its centre for the explosion animation, and the overlay's pure helpers hold.
	_check(bwave.get("blast_centers", []) == [Vector2i(1, 1)], "blast: the wave records the blast centre for the explosion animation (#313)")
	_check(BlastOverlay.fade(0.0) == 1.0 and BlastOverlay.fade(1.0) == 0.0 and BlastOverlay.fade(2.0) == 0.0, "blast overlay: fades from 1 to 0 and clamps")
	_check(is_equal_approx(BlastOverlay.ring_radius(0.0, 72.0), BlastOverlay.RING_START * 72.0) and BlastOverlay.ring_radius(1.0, 72.0) > BlastOverlay.ring_radius(0.0, 72.0),
		"blast overlay: the shock ring grows past the 3x3 over the play")
	var bov: BlastOverlay = BlastOverlay.new()
	bov.play([Vector2i(1, 1)], func(c: Vector2i) -> Vector2: return Vector2(c), 72.0, 0.4)   # not in the tree: clears at once, never errors
	_check(not bov.is_playing(), "blast overlay: outside the tree play() is a safe no-op")
	bov.free()
	RunData.blackout_color = -1
	RunData.upgrade_counts = {}
	_free_board_tiles(b)
	b.free()
	bt.free()
	ot.free()


# Magnet's text says when it really fires (#407, #451): on the swap's own match
# only, once per copy.
func _test_magnet_description() -> void:
	var d: String = str(Jokers.by_id("magnet").description)
	_check(d.contains("your swap") and d.contains("cascades do not set it off") and d.contains("most common color")
			and d.contains("Each copy"), "451: Magnet text names the swap, cascades and copies", d)
	var latin1: bool = true
	for ch in d:
		if ch.unicode_at(0) > 0xFF:
			latin1 = false
	_check(latin1 and Jokers.copy_note("magnet") == "", "407: Magnet text is Latin-1 and the copy rule is said once")


# What the text promises, on the Board itself (#451): two copies convert two candies
# on the swap's own wave, however many groups it has, and none on a cascade wave.
func _test_magnet_fires_once_per_swap() -> void:
	RunData.joker_slots = ["magnet", "magnet"]
	RunData.joker_colors = [-1, -1]
	var b: Board = Board.new()
	b.grid = _empty_board_grid()
	for i in range(14):
		var t: Tile = Tile.new()
		t.set_type(0 if i < 8 else 1)
		b.grid[i % 7][i / 7] = t
	var groups: Array = [{"type": 2, "cells": [Vector2i(7, 7)]}, {"type": 3, "cells": [Vector2i(6, 7)]}]
	var zeros := func() -> int:
		var n: int = 0
		for i in range(14):
			n += 1 if (b.grid[i % 7][i / 7] as Tile).type == 0 else 0
		return n
	var own: Dictionary = {"cascade_depth": 0, "moves_refunded": 0}
	var cascade: Dictionary = {"cascade_depth": 1, "moves_refunded": 0}
	b._dispatch_on_match_effects(groups, cascade)
	b._dispatch_on_match_effects_for_joker("magnet", groups, cascade)
	_check(zeros.call() == 8 and not b._on_match_would_fire("magnet", groups, cascade), "451: Magnet does nothing on a cascade wave, replays included", str(zeros.call()))
	b._dispatch_on_match_effects(groups, own)
	_check(zeros.call() == 10 and b._on_match_would_fire("magnet", groups, own), "451: Magnet converts once per copy on the swap's own wave, not per group", str(zeros.call()))
	b._dispatch_on_match_effects_for_joker("magnet", groups, own)
	_check(zeros.call() == 12, "451: a replay (Joker Wax, Apprentice, Relay) converts once more per copy", str(zeros.call()))
	_free_board_tiles(b)
	b.free()


# Shop joker offer cards show the name and full text on hover (#407).
func _test_shop_offer_tooltip() -> void:
	RunData.joker_slots = []
	var shop: Control = (load("res://scenes/Shop.tscn") as PackedScene).instantiate()
	var card: Dictionary = shop._card_refs(shop.get_node("Card1"))
	shop.cards = [card]
	var root: Panel = card.root

	var magnet: Dictionary = Jokers.by_id("magnet").duplicate(true)
	var plain: String = "Magnet\n" + str(magnet.description)
	shop.current_offers = [magnet]
	shop._refresh_card(0)
	_check(root.tooltip_text == plain, "407: joker offer card tooltip is the name and full text", root.tooltip_text)

	var negative: Dictionary = magnet.duplicate(true)
	negative["is_negative"] = true
	shop.current_offers = [negative]
	shop._refresh_card(0)
	_check(root.tooltip_text == plain + "\n\nNegative: +1 joker slot",
			"407: a Negative offer's tooltip adds the slot line without BBCode", root.tooltip_text)

	shop.current_offers = [{}]
	shop._refresh_card(0)
	_check(root.tooltip_text == "", "407: a sold-out card keeps no joker tooltip", root.tooltip_text)

	shop.current_offers = [magnet]
	shop._refresh_card(0)
	shop.current_offers = [Items.catalog()[0].duplicate(true)]
	shop._refresh_card(0)
	_check(root.tooltip_text == "", "407: an item offer keeps no joker tooltip", root.tooltip_text)

	var every_ok: bool = true
	for j in Jokers.catalog():
		shop.current_offers = [j.duplicate(true)]
		shop._refresh_card(0)
		var tip: String = root.tooltip_text
		# begins_with: the name, the description and, for some jokers, a copy note.
		if not tip.begins_with(str(j.name) + "\n" + Jokers.with_copy_note(j.id, str(j.description))) or tip.contains("[/"):
			every_ok = false
	_check(every_ok, "407: every joker offer has the tooltip, copy note included")
	shop.current_offers = [Jokers.by_id("mirror").duplicate(true)]
	shop._refresh_card(0)
	_check(root.tooltip_text.contains("Can't copy: "), "407: the tooltip carries the joker's copy note", root.tooltip_text)

	# The labels cover most of the card: they must pass the hover up to it.
	var passes: bool = true
	for n in range(1, 5):
		for nm in ["NameLabel", "DescLabel"]:
			var label: Control = shop.get_node("Card%d/%s" % [n, nm])
			passes = passes and label.mouse_filter == Control.MOUSE_FILTER_PASS
	_check(passes, "407: card labels let the hover reach the card's tooltip")
	shop.free()


# Second copies of an owned joker (#285): which ones the shop offers, and the price.
func _test_second_copy_offers() -> void:
	var shop: Control = (load("res://scenes/Shop.tscn") as PackedScene).instantiate()
	var offered := func() -> Array: return shop._combined_pool().filter(
			func(o: Dictionary) -> bool: return o.get("is_joker", false)).map(func(o: Dictionary) -> String: return o.id)
	RunData.purchased_vouchers = []
	RunData.joker_modifiers = {}
	RunData.joker_slots = []
	_check(offered.call().size() == Jokers.catalog().size(), "second copy: with none owned every joker is in the pool")
	# Owned alone: only the jokers a second copy does nothing for, or breaks, drop out.
	RunData.round_number = 1
	var gone: Array = []
	for j in Jokers.catalog():
		RunData.joker_slots = [j.id]
		if not offered.call().has(j.id):
			gone.append(j.id)
	gone.sort()
	_check(gone == ["diagonal_hop", "free_lookahead", "freeze_frame", "gardener", "long_reach", "magpie", "mirror", "mult_lock",
			"reckless", "relay", "shiny_candy", "sniper", "spark_touch", "stonks"], "second copy: the jokers never offered again", str(gone))

	# Offered only while one more copy adds something: [slots, round, joker, offered].
	for row in [
		[["row_clearer"], 1, "row_clearer", true], [["row_clearer", "row_clearer"], 1, "row_clearer", false],
		[["mirror", "row_clearer"], 1, "row_clearer", false], [["row_clearer", "mirror"], 1, "row_clearer", true],
		[["score_nuke", "score_nuke"], 1, "score_nuke", true], [["score_nuke", "score_nuke", "score_nuke"], 1, "score_nuke", false],
		[["penny", "penny", "penny", "penny"], 1, "penny", true],
		[["grizzled"], 15, "grizzled", true], [["grizzled", "grizzled"], 3, "grizzled", true],
		[["grizzled", "grizzled"], 24, "grizzled", false], [["grizzled"], 63, "grizzled", false],
		[["lone_wolf"], 1, "lone_wolf", true], [["lone_wolf", "penny", "oversize"], 1, "lone_wolf", true],
		[["lone_wolf", "penny", "oversize", "scatter"], 1, "lone_wolf", false],
	]:
		RunData.joker_slots = row[0]
		RunData.round_number = row[1]
		_check(offered.call().has(row[2]) == row[3], "second copy: %s in round %d %s %s" % [row[0], row[1], "offers" if row[3] else "does not offer", row[2]])
	RunData.round_number = 1
	RunData.joker_slots = ["row_clearer"]
	RunData.polished_joker_id = "row_clearer"
	_check(offered.call().has("row_clearer"), "second copy: last round's Joker Polish does not count as a copy")
	RunData.polished_joker_id = ""
	var row_offer: Dictionary = Jokers.by_id("row_clearer")
	_check(shop.offer_tooltip(row_offer).ends_with("costs more."), "second copy: the hover text says a copy helps", shop.offer_tooltip(row_offer))
	RunData.joker_slots = ["mirror", "row_clearer"]
	_check(shop.offer_tooltip(row_offer).ends_with("adds nothing."), "second copy: ... and says so when it would not", shop.offer_tooltip(row_offer))

	# Price: 1.5x per slot already holding it, after Bargain Hunter. A Mirror's copy and items don't count.
	var prices: Array = []
	for slots in [[], ["oversize"], ["mirror", "oversize"], ["oversize", "penny", "oversize"]]:
		RunData.joker_slots = slots
		prices.append(shop.offer_price(shop._offer_from_id("oversize")))
	_check(prices == [38, 57, 57, 86], "second copy: 38 base costs 57, a third 86", str(prices))
	RunData.joker_slots = ["oversize"]
	RunData.purchased_vouchers = [Vouchers.VOUCHER_BARGAIN_HUNTER]
	_check(shop.offer_price(shop._offer_from_id("oversize")) == 42, "second copy: Bargain Hunter first (28), then 1.5x", str(shop.offer_price(shop._offer_from_id("oversize"))))
	RunData.purchased_vouchers = []
	var item: Dictionary = Items.catalog()[0]
	RunData.permanent_items = [item.id]
	_check(shop.offer_price(item) == int(item.cost), "second copy: items keep their price")

	# Negative is stored per joker id, so copies never mix with it.
	var rolled_negative: bool = false
	for i in range(400):
		var offer: Dictionary = Jokers.by_id("oversize").duplicate(true)
		shop._roll_negative_offers([offer])
		rolled_negative = rolled_negative or offer.get("is_negative", false)
	_check(not rolled_negative, "second copy: another copy never rolls Negative")
	RunData.joker_modifiers = {"oversize": {"is_negative": true}}
	_check(not offered.call().has("oversize"), "second copy: a Negative joker is not offered again")
	RunData.joker_modifiers = {}

	# Buying never opens a money loop: a copy sells for less than it cost, Pawn Shop and Bargain Hunter included.
	RunData.purchased_vouchers = [Vouchers.VOUCHER_BARGAIN_HUNTER, Vouchers.VOUCHER_PAWN_SHOP]
	var loops: Array = []
	for j in Jokers.catalog():
		RunData.joker_slots = [j.id]
		if RunData.can_offer_joker(j.id) and shop.offer_price(shop._offer_from_id(j.id)) <= RunData.get_joker_sell_price(j.id):
			loops.append(j.id)
	_check(loops.is_empty(), "second copy: never sells for what it cost", str(loops))
	shop.free()


# Voucher discounts (#473): the prices, and that an offer costs the same when the shop
# rolls it and when it comes back from a save.
func _test_voucher_discounts() -> void:
	var shop: Control = load("res://scripts/Shop.gd").new()
	RunData.joker_slots = []
	RunData.joker_modifiers = {}
	# 25 and 38 gold in the catalog: both discounts round down, Shape Library first.
	for row in [
		[[], 25, 38], [[Vouchers.VOUCHER_SHAPE_LIBRARY], 12, 38],
		[[Vouchers.VOUCHER_BARGAIN_HUNTER], 18, 28],
		[[Vouchers.VOUCHER_BARGAIN_HUNTER, Vouchers.VOUCHER_SHAPE_LIBRARY], 9, 28],
	]:
		RunData.purchased_vouchers = row[0]
		var got: Array = [shop._offer_from_id("mult_circle").cost, shop._offer_from_id("oversize").cost]
		_check(got == [row[1], row[2]], "discounts: Circle Boost and Oversize with %s" % [row[0]], str(got))
		var rolled: Array = shop._roll_offers(10000)
		var differ: Array = rolled.filter(func(o: Dictionary) -> bool: return o.cost != shop._offer_from_id(o.id).cost)
		_check(rolled.size() > 100 and differ.is_empty(), "discounts: rolled and restored offers cost the same with %s" % [row[0]],
				str(differ.map(func(o: Dictionary) -> String: return o.id)))
	shop.free()


# RunData.MAX_USEFUL_COPIES against the real effects (#285): fire each super joker as
# 1 to 5 copies do, and find the last copy that ever changes the outcome.
func _test_max_useful_copies() -> void:
	RunData.joker_slots = []
	RunData.purchased_vouchers = []
	RunData.blackout_color = -1
	var b: Board = Board.new()
	b.grid = _empty_board_grid()
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			var t: Tile = Tile.new()
			t.set_type((x + 2 * y) % 6)
			b.grid[x][y] = t
	var cell := Vector2i(3, 4)
	for j in Jokers.catalog():
		if not Jokers.is_shape_category(j.category) or not RunData.can_polish(j.id):
			continue
		var useful: int = 1
		for s in range(12):   # some effects pick at random
			seed(1000 + s)
			RunData.gold = 1000
			RunData.consumables = []
			RunData.permanent_items = []
			RunData.pending_bonus_moves = 0
			RunData.moves_remaining = 10
			b._gravity_flip_carry = 0
			var wave: Dictionary = {"cascade_depth": 0, "virtual_depth": 0, "bonus_chips": 0, "extra_destroys": {}, "void_destroys": {},
					"moves_refunded": 0, "combo_seed_added": 0, "mult_surge_added": 0, "gravity_flipped": false, "transmutes": [], "score_mirror_mult": 1.0}
			var last: String = ""
			for copy in range(1, 6):
				b._dispatch_super_effect(j.id, b.grid[cell.x][cell.y], cell, wave, copy > 1)
				var seen: Dictionary = wave.duplicate(true)
				seen["mult_bonus"] = BoardScorer.joker_mult_bucket(float(wave.get("mult_bonus", 0.0)))
				seen.erase("mult_parts")   # a note for the Last wave view, not an effect
				var now: String = str([seen, RunData.gold, RunData.consumables, RunData.permanent_items, RunData.pending_bonus_moves,
						RunData.pending_banked_swaps, RunData.moves_remaining, b._gravity_flip_carry])
				if now != last:
					useful = maxi(useful, copy)
				last = now
		var listed: int = int(RunData.MAX_USEFUL_COPIES.get(j.id, 5))
		_check(useful == listed, "useful copies: %s stops at %d" % [j.id, listed], "its effect still changes at copy %d" % useful)
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			(b.grid[x][y] as Tile).free()
	b.free()


# Magnet recolor animation (#320): Board._apply_magnet recolors one tile and starts
# a visual-only flash on it; the Tile helper is a safe no-op outside the tree.
func _test_magnet_convert_animation() -> void:
	var t: Tile = Tile.new()
	t.set_type(2)
	t.play_convert(1, 0.4)   # not in the tree: a safe no-op
	_check(not t.is_converting(), "magnet animation: outside the tree play_convert() is a no-op (#320)")
	t._set_convert_t(0.5)   # mid-flash state
	_check(t.is_converting() and t.type == 2, "magnet animation: mid-flash the tile reports converting and keeps its new color")
	t._set_convert_t(1.0)
	_check(not t.is_converting(), "magnet animation: progress 1.0 means the flash is over")
	t.play_convert(2, 0.4)
	_check(not t.is_converting(), "magnet animation: no flash when the color did not change")
	t.play_convert(1, 0.0)
	_check(not t.is_converting(), "magnet animation: a zero duration plays nothing")
	t.free()
	# _apply_magnet still recolors exactly one tile to the most common color.
	var b: Board = Board.new()
	b.grid = _empty_board_grid()
	var types: Array = [0, 0, 0, 1]
	for i in range(types.size()):
		var mt: Tile = Tile.new()
		mt.set_type(types[i])
		b.grid[i][0] = mt
	b._apply_magnet()
	var zeros: int = 0
	for i in range(types.size()):
		if (b.grid[i][0] as Tile).type == 0:
			zeros += 1
	_check(zeros == 4, "magnet animation: Magnet still converts one tile to the most common color")
	_free_board_tiles(b)
	b.free()


# --- Call game state (#349) -----------------------------------------------------
# CallLink's pure rules (C1-C9), the node through its fake transport (N1-N10), the
# overlay's state and hook API (S1-S5) and the modal / indicator layout (U1). The
# suite never lets a real CallLink send: it uses statics or tests/fake_call_link.gd.

const CL = preload("res://scripts/CallLink.gd")
const CALL_NOW: int = 1_700_000_000_000


func _call_state_full(n: int) -> Dictionary:
	var jokers: Array = []
	for i in range(10):
		jokers.append("j%d_%s" % [i, "x".repeat(70)])
	return {"build": "0.349", "scene": "Main", "ante": 3, "round": n, "gold": 100 + n, "moves": 7,
		"score": 1000 + n, "target": 5000, "win": "score", "boss": "", "jokers": jokers}


func _call_small_state() -> Dictionary:
	return {"scene": "Shop", "gold": 12}


func _call_queue(count: int, state_of: Callable, now: int) -> Array:
	var out: Array = []
	for i in range(count):
		out.append({"id": i, "at": now - (count - i), "kind": "snapshot", "state": state_of.call(i)})
	return out


func _test_call_link() -> void:
	# C1: codes are trimmed, upper-cased and checked against the hub's alphabet.
	_check(CL.normalize_code(" abc234 ") == "ABC234", "call: normalize_code trims and upper-cases")
	_check(CL.normalize_code("ABC12O") == "" and CL.normalize_code("ABCDE") == "" and CL.normalize_code("ABCDEFG") == "" and CL.normalize_code("") == "", "call: normalize_code refuses bad characters and lengths")
	_check(CL.normalize_code("ABCDEF") == "ABCDEF" and CL.normalize_code("234567") == "234567", "call: normalize_code takes every alphabet character")
	# C2
	_check(CL.clean_name("") == "player" and CL.clean_name("   ") == "player", "call: a blank name becomes player")
	_check(CL.clean_name("x".repeat(60)).length() == 40 and CL.clean_name("  Sam ") == "Sam", "call: names are trimmed and cut to 40")
	# C3
	var now: int = CALL_NOW
	var old_new: Array = [{"id": 1, "at": now - 9 * 60 * 1000 - 1, "kind": "a", "state": {}}, {"id": 2, "at": now - 9 * 60 * 1000, "kind": "b", "state": {}}, {"id": 3, "at": now, "kind": "c", "state": {}}]
	var kept: Array = CL.prune(old_new, now)
	_check(kept.size() == 2 and kept[0].id == 2 and kept[1].id == 3, "call: prune drops events older than 9 minutes")
	var many: Array = _call_queue(230, func(_i): return {}, now)
	var capped: Array = CL.prune(many, now)
	_check(capped.size() == 200 and capped[0].id == 30 and capped[199].id == 229, "call: prune keeps the newest 200")
	# C4
	var big: Array = _call_queue(200, _call_state_full, now)
	var batch: Array = CL.next_batch(big, "Sam", "0.349", now)
	var body: String = CL.build_body("0.349", "Sam", now, batch)
	_check(batch.size() <= 50 and batch.size() > 1 and batch[0].id == 0, "call: next_batch is oldest first and at most 50", str(batch.size()))
	_check(body.to_utf8_buffer().size() <= 15000 and batch.size() < 50, "call: next_batch keeps the whole body under 15000 bytes", str(body.to_utf8_buffer().size()))
	var small: Array = _call_queue(3, func(_i): return _call_small_state(), now)
	_check(CL.next_batch(small, "Sam", "0.349", now).size() == 3, "call: next_batch returns a short queue whole")
	_check(CL.next_batch(_call_queue(80, func(_i): return _call_small_state(), now), "Sam", "0.349", now).size() == 50, "call: next_batch stops at 50 events")
	# C5: the dictionary holds integers (JSON.parse gives floats back, so check before stringifying).
	var ev: Array = [{"id": 1, "at": now - 5000, "kind": "scene", "state": {"scene": "Shop"}}, {"id": 2, "at": now + 9000, "kind": "round_end", "state": {"result": "won"}}]
	var d: Dictionary = CL.body_dict("0.349", "Sam", now, ev)
	var keys: Array = d.keys()
	keys.sort()
	_check(keys == ["events", "game", "player", "sentAt", "version"] and d.game == "match3" and d.version == "0.349" and d.player == "Sam", "call: body has exactly the hub's keys")
	_check(typeof(d.sentAt) == TYPE_INT and typeof(d.events[0].at) == TYPE_INT and typeof(d.events[1].at) == TYPE_INT, "call: sentAt and every at are integers")
	_check(d.events[1].at == now and d.events[0].at == now - 5000, "call: an event from a later clock is clamped to sentAt")
	var text: String = CL.build_body("0.349", "Sam", now, ev)
	_check(not text.contains(".0") and not text.contains("e+") and JSON.parse_string(text) is Dictionary, "call: body text has plain integers and parses back")
	_check(text.contains('"sentAt":1700000000000'), "call: sentAt is written as an epoch-ms integer")
	# C6
	var ok: Dictionary = CL.decide(HTTPRequest.RESULT_SUCCESS, 200, 10, 1, false, false)
	_check(ok.action == "ok", "call: 200 is ok")
	_check(CL.decide(HTTPRequest.RESULT_SUCCESS, 404, 10, -1, false, true).action == "not_found" and CL.decide(HTTPRequest.RESULT_SUCCESS, 404, 10, -1, false, true).text == "call code not found, check it", "call: 404 before confirmation is not_found")
	_check(CL.decide(HTTPRequest.RESULT_SUCCESS, 404, 10, -1, true, false).action == "ended" and CL.decide(HTTPRequest.RESULT_SUCCESS, 404, 10, -1, true, false).text == "call ended", "call: 404 after confirmation is ended")
	_check(CL.decide(HTTPRequest.RESULT_SUCCESS, 410, 10, -1, false, true).action == "ended" and CL.decide(HTTPRequest.RESULT_SUCCESS, 410, 10, -1, true, false).action == "ended", "call: 410 is always ended")
	var w: Dictionary = CL.decide(HTTPRequest.RESULT_SUCCESS, 429, 7, -1, true, false)
	_check(w.action == "wait" and w.wait_s == 7, "call: 429 waits the Retry-After seconds")
	_check(CL.decide(HTTPRequest.RESULT_CANT_CONNECT, 0, 10, -1, true, false).action == "backoff" and CL.decide(HTTPRequest.RESULT_TIMEOUT, 0, 10, -1, true, false).action == "backoff" and CL.decide(HTTPRequest.RESULT_SUCCESS, 503, 10, -1, true, false).action == "backoff", "call: network error, timeout and 5xx back off")
	_check(CL.decide(HTTPRequest.RESULT_SUCCESS, 400, 10, -1, true, false).action == "drop" and CL.decide(HTTPRequest.RESULT_SUCCESS, 413, 10, -1, true, false).action == "drop" and CL.decide(HTTPRequest.RESULT_SUCCESS, 418, 10, -1, true, false).action == "drop", "call: 400, 413 and other statuses drop the batch")
	_check(CL.decide(HTTPRequest.RESULT_SUCCESS, 400, 10, -1, false, true).action == "refused", "call: a 400 on the join batch refuses the join")
	_check(CL.decide(HTTPRequest.RESULT_SUCCESS, 200, 10, 0, false, true).action == "full" and CL.decide(HTTPRequest.RESULT_SUCCESS, 200, 10, 0, true, false).action == "ok", "call: accepted 0 on the join batch is a full call, later it is ignored")
	# C7, C8
	var steps: Array = []
	for n in range(6):
		steps.append(CL.backoff_seconds(n))
	_check(steps == [5, 10, 20, 40, 60, 60], "call: backoff is 5, 10, 20, 40, 60, 60 seconds")
	_check(CL.retry_after_seconds(PackedStringArray(["Content-Type: x", "retry-after: 12"])) == 12 and CL.retry_after_seconds(PackedStringArray(["RETRY-AFTER:3"])) == 3, "call: Retry-After is read case-insensitively")
	_check(CL.retry_after_seconds(PackedStringArray()) == 10 and CL.retry_after_seconds(PackedStringArray(["Retry-After: soon"])) == 10 and CL.retry_after_seconds(PackedStringArray(["Retry-After: 0"])) == 10, "call: a missing or garbled Retry-After is 10 seconds")
	# C9: every built event passes the hub's silent filters (claude-hive call-game.ts).
	var kind_re := RegEx.new()
	kind_re.compile("^[a-z_]{1,24}$")
	var key_re := RegEx.new()
	key_re.compile("^[a-z][a-z0-9_]{0,23}$")
	var overlay = load("res://scripts/FeedbackOverlay.gd").new()
	var fake9 = _call_fake()
	overlay.use_call_link(fake9)
	fake9.pretend_joined()
	RunData.joker_slots = []
	for i in range(12):
		RunData.joker_slots.append("j%d_%s" % [i, "y".repeat(90)])
	RunData.current_boss_id = "z".repeat(100)
	overlay.call_event("buy", {"item": "i".repeat(200)})
	var st: Dictionary = fake9.recorded[0].state
	var hub_ok: bool = st.size() <= 16 and st.size() >= 11
	for k in st.keys():
		hub_ok = hub_ok and key_re.search(str(k)) != null
		var v = st[k]
		if v is String:
			hub_ok = hub_ok and v.length() <= 80
		elif v is Array:
			hub_ok = hub_ok and v.size() <= 10
			for item in v:
				hub_ok = hub_ok and item is String and item.length() <= 80
		else:
			hub_ok = hub_ok and (v is int or v is bool)
	_check(hub_ok and st.item.length() == 80 and st.boss.length() == 80, "call: every queued state passes the hub's key and value rules")
	overlay.free()
	# The kinds are read out of the game's scripts: what call_event and queue_event
	# are given, and the leave event CallLink builds itself.
	var sends := RegEx.new()
	sends.compile("(?:call_event|queue_event)\\(\"([^\"]*)\"|\"kind\": \"([^\"]*)\", \"state\"")
	var kinds: Dictionary = {}
	for file in DirAccess.get_files_at("res://scripts"):
		if file.ends_with(".gd"):
			for found in sends.search_all(FileAccess.get_file_as_string("res://scripts/" + file)):
				kinds[found.get_string(1) + found.get_string(2)] = true
	var bad: Array = kinds.keys().filter(func(k: String) -> bool: return kind_re.search(k) == null)
	_check(kinds.has_all(["join", "scene", "round_start", "round_end", "boss", "buy", "snapshot", "leave"]) and bad.is_empty(),
		"call: every event kind the game sends matches the hub's pattern", "found %s, bad %s" % [str(kinds.keys()), str(bad)])


func _call_fake() -> Node:
	var link = load("res://tests/fake_call_link.gd").new()
	link.now_ms_override = CALL_NOW
	return link


func _call_reply(link: Node, code: int, obj: Dictionary = {"ok": true, "accepted": 1}, headers: PackedStringArray = PackedStringArray(), result: int = HTTPRequest.RESULT_SUCCESS) -> void:
	link._deliver(result, code, headers, JSON.stringify(obj).to_utf8_buffer())


func _call_sent_kinds(link: Node, index: int) -> Array:
	var parsed: Dictionary = JSON.parse_string(link.sent[index].body)
	var kinds: Array = []
	for e in parsed.events:
		kinds.append(e.kind)
	return kinds


# A joined, confirmed fake with one send already recorded (the join batch).
func _call_confirmed_fake() -> Node:
	var link = _call_fake()
	link.join("abc234", "Sam", "0.349", _call_small_state())
	_call_reply(link, 200)
	return link


func _test_call_link_node() -> void:
	# N1: join sends the join batch at once.
	var link = _call_fake()
	var statuses: Array = []
	var changes: Array = [0]
	link.status_changed.connect(func(t: String) -> void: statuses.append(t))
	link.state_changed.connect(func() -> void: changes[0] += 1)
	link.join("abc234", "Sam", "0.349", _call_small_state())
	_check(link.sent.size() == 1 and link.sent[0].url.ends_with("/calls/game/ABC234") and not link.sent[0].oneshot, "call node: join sends one batch to the code's URL")
	_check(_call_sent_kinds(link, 0) == ["join"] and JSON.parse_string(link.sent[0].body).player == "Sam", "call node: the join batch holds the join event and the player name")
	_check(link.is_joined() and not link.is_confirmed() and statuses == ["Joining..."], "call node: joined but not confirmed, status says Joining...")
	# N2: one request in flight at a time.
	link.now_ms_override += 5000
	link.tick()
	link.queue_event("scene", _call_small_state(), true)
	_check(link.sent.size() == 1, "call node: nothing more is sent while a request is in flight")
	link.free()
	# N3
	link = _call_fake()
	link.state_changed.connect(func() -> void: changes[0] += 1)
	var before: int = changes[0]
	link.join("abc234", "Sam", "0.349", _call_small_state())
	_call_reply(link, 200)
	_check(link.queued_count() == 0 and link.is_confirmed() and changes[0] > before, "call node: a 200 empties the queue, confirms and signals")
	link.queue_event("snapshot", _call_small_state(), false)
	_check(link.sent.size() == 1, "call node: a snapshot waits for the next tick")
	link.now_ms_override += 5000
	link.tick()
	_check(link.sent.size() == 2 and _call_sent_kinds(link, 1) == ["snapshot"], "call node: the tick sends the waiting snapshot")
	_call_reply(link, 200)
	link.queue_event("scene", _call_small_state(), true)
	_check(link.sent.size() == 3, "call node: a scene is sent at once when idle")
	_call_reply(link, 200)
	link.queue_event("round_end", _call_small_state(), true)
	_check(link.sent.size() == 4, "call node: a round_end is sent at once when idle")
	link.free()
	# N4: 429 keeps the queue and waits Retry-After.
	link = _call_confirmed_fake()
	link.queue_event("scene", _call_small_state(), true)
	_call_reply(link, 429, {}, PackedStringArray(["Retry-After: 7"]))
	_check(link.sent.size() == 2 and link.queued_count() == 1, "call node: 429 keeps the events")
	link.now_ms_override += 5000
	link.tick()
	_check(link.sent.size() == 2, "call node: still waiting 5 s into a 7 s Retry-After")
	link.now_ms_override += 2000
	link.tick()
	_check(link.sent.size() == 3, "call node: sends again once Retry-After has passed")
	link.free()
	# N5: backoff 5, 10, 20, then a 200 resets it.
	link = _call_confirmed_fake()
	link.queue_event("scene", _call_small_state(), true)
	var t0: int = link.now_ms_override
	var sent_n: int = link.sent.size()
	var waits: Array = [[503, 0, 5000], [200, HTTPRequest.RESULT_CANT_CONNECT, 10000], [503, 0, 20000]]
	var back_ok: bool = true
	for step in waits:
		_call_reply(link, step[0], {}, PackedStringArray(), step[1])
		var at: int = link.now_ms_override
		link.now_ms_override = at + step[2] - 1
		link.tick()
		back_ok = back_ok and link.sent.size() == sent_n
		link.now_ms_override = at + step[2]
		link.tick()
		sent_n += 1
		back_ok = back_ok and link.sent.size() == sent_n
	_check(back_ok, "call node: errors hold the next send 5, then 10, then 20 seconds")
	_call_reply(link, 200)
	link.queue_event("scene", _call_small_state(), true)
	_call_reply(link, 503)
	var at2: int = link.now_ms_override
	sent_n = link.sent.size()
	link.now_ms_override = at2 + 4999
	link.tick()
	var held: bool = link.sent.size() == sent_n
	link.now_ms_override = at2 + 5000
	link.tick()
	_check(held and link.sent.size() == sent_n + 1, "call node: a 200 resets the backoff to 5 seconds")
	link.free()
	# N6: 400 and 413 drop only that batch.
	for status in [400, 413]:
		link = _call_confirmed_fake()
		link.queue_event("scene", _call_small_state(), true)
		link.queue_event("snapshot", _call_small_state(), false)
		_call_reply(link, status)
		var kept_n: int = link.queued_count()
		link.now_ms_override += 5000
		link.tick()
		_check(kept_n == 1 and link.is_joined() and _call_sent_kinds(link, link.sent.size() - 1) == ["snapshot"], "call node: %d drops that batch and carries on" % status)
		link.free()
	# N7: 404 on the join batch.
	link = _call_fake()
	statuses = []
	link.status_changed.connect(func(t: String) -> void: statuses.append(t))
	link.join("abc234", "Sam", "0.349", _call_small_state())
	_call_reply(link, 404, {})
	_check(not link.is_joined() and not link.is_confirmed() and link.queued_count() == 0 and statuses.back() == "call code not found, check it", "call node: 404 on join stops with a code-not-found message")
	var sent_before: int = link.sent.size()
	link.queue_event("scene", _call_small_state(), true)
	_check(link.queued_count() == 0 and link.sent.size() == sent_before, "call node: nothing queues once the join was refused")
	link.free()
	# N8: 410 and 404 after confirmation end the call.
	for status in [410, 404]:
		link = _call_confirmed_fake()
		statuses = []
		link.status_changed.connect(func(t: String) -> void: statuses.append(t))
		link.queue_event("scene", _call_small_state(), true)
		_call_reply(link, status, {})
		_check(not link.is_joined() and link.queued_count() == 0 and statuses.back() == "call ended", "call node: %d after confirmation says call ended" % status)
		link.free()
	# N9: leave sends one one-shot batch with the queued events, and ignores a late answer.
	link = _call_confirmed_fake()
	statuses = []
	link.status_changed.connect(func(t: String) -> void: statuses.append(t))
	link.queue_event("scene", _call_small_state(), true)
	link.queue_event("round_end", _call_small_state(), true)
	var n_before: int = link.sent.size()
	link.leave(_call_small_state())
	var kinds: Array = _call_sent_kinds(link, link.sent.size() - 1)
	_check(link.sent.size() == n_before + 1 and link.sent.back().oneshot and kinds.slice(-2) == ["round_end", "leave"], "call node: leave sends one one-shot batch ending round_end, leave", str(kinds))
	_check(not link.is_joined() and link.queued_count() == 0, "call node: leave ends the session at once")
	var count_after: int = statuses.size()
	_call_reply(link, 410, {})
	_check(not link.is_joined() and statuses.size() == count_after, "call node: a late answer after leave is ignored")
	link.free()
	link = _call_fake()
	statuses = []
	link.status_changed.connect(func(t: String) -> void: statuses.append(t))
	link.join("abc234", "Sam", "0.349", _call_small_state())
	_call_reply(link, 200, {"ok": true, "accepted": 0})
	_check(not link.is_joined() and statuses.back() == "this call is full", "call node: a join answered accepted 0 says the call is full")
	link.free()
	link = _call_fake()
	statuses = []
	link.status_changed.connect(func(t: String) -> void: statuses.append(t))
	link.join("abc234", "Sam", "0.349", _call_small_state())
	_call_reply(link, 400, {})
	_check(not link.is_joined() and statuses.back() == "couldn't join the call (check your device clock)", "call node: a 400 on join says to check the clock")
	link.free()
	# N10: liveness, an empty batch after 30 idle seconds.
	link = _call_confirmed_fake()
	n_before = link.sent.size()
	link.now_ms_override += 29999
	link.tick()
	var idle_ok: bool = link.sent.size() == n_before
	link.now_ms_override += 1
	link.tick()
	_check(idle_ok and link.sent.size() == n_before + 1 and JSON.parse_string(link.sent.back().body).events == [], "call node: 30 idle seconds send an empty liveness batch")
	_call_reply(link, 200, {"ok": true, "accepted": 0})
	_check(link.is_joined() and link.is_confirmed(), "call node: accepted 0 to a liveness batch keeps the call")
	link.now_ms_override += 30000
	link.tick()
	_call_reply(link, 410, {})
	_check(not link.is_joined(), "call node: 410 to a liveness batch ends the call")
	link.free()


func _test_call_state() -> void:
	var overlay_script = load("res://scripts/FeedbackOverlay.gd")
	var overlay = overlay_script.new()
	var saved: Array = [RunData.joker_slots.duplicate(), RunData.current_boss_id, RunData.gold, RunData.win_condition_type]
	RunData.joker_slots = []
	for i in range(12):
		RunData.joker_slots.append("joker_%d" % i)
	RunData.current_boss_id = "gold_drain"
	RunData.gold = 123
	RunData.win_condition_type = RunData.WIN_SCORE
	# S1
	var st: Dictionary = overlay.call_state()
	var keys: Array = st.keys()
	keys.sort()
	_check(keys == ["ante", "boss", "build", "gold", "jokers", "moves", "round", "scene", "score", "target", "win"], "call state: exactly the 11 contract keys")
	_check(st.gold == 123 and st.boss == "gold_drain" and st.build == RunData.VERSION and st.win == "score", "call state: gold, boss, build and win are read from the run")
	_check(typeof(st.ante) == TYPE_INT and typeof(st.round) == TYPE_INT and typeof(st.moves) == TYPE_INT and typeof(st.score) == TYPE_INT and typeof(st.target) == TYPE_INT and st.scene is String, "call state: numbers are integers, scene is a string")
	_check(st.jokers.size() == 10 and st.jokers[0] == "joker_0" and st.jokers[8] == "joker_8" and st.jokers[9] == "+3 more", "call state: twelve jokers send nine ids and +3 more")
	RunData.joker_slots = ["a", "b"]
	_check(overlay.call_state().jokers == ["a", "b"], "call state: a short joker list is sent whole")
	RunData.joker_slots = saved[0]
	RunData.current_boss_id = saved[1]
	RunData.gold = saved[2]
	RunData.win_condition_type = saved[3]
	# S2: hooks are no-ops unless joined; a missing link is safe.
	overlay.call_event("scene")
	var fake = _call_fake()
	overlay.use_call_link(fake)
	overlay.call_event("scene")
	_check(fake.recorded.is_empty(), "call state: call_event records nothing while not joined")
	fake.pretend_joined()
	overlay.call_event("scene")
	_check(fake.recorded.size() == 1 and fake.recorded[0].kind == "scene" and fake.recorded[0].flush, "call state: a joined call_event queues a flushing scene")
	_check(overlay.is_in_call(), "call state: a confirmed link counts as in a call")
	# S4: extras ride beside the base keys.
	overlay.call_event("round_end", {"result": "won", "score": 321})
	var re: Dictionary = fake.recorded[1].state
	_check(fake.recorded[1].flush and re.result == "won" and re.score == 321 and re.size() <= 16, "call state: round_end carries result and the final score and flushes")
	overlay.call_event("buy", {"item": "lucky_seven"})
	_check(fake.recorded[2].state.item == "lucky_seven" and not fake.recorded[2].flush and fake.recorded[2].state.size() <= 16, "call state: buy carries the item id")
	overlay.call_event("snapshot")
	_check(not fake.recorded[3].flush and fake.recorded[3].state.has("jokers"), "call state: a snapshot does not flush")
	overlay.use_call_link(null)
	overlay.call_event("scene")
	_check(overlay.call_link == null and not overlay.is_in_call(), "call state: with no link, call_event does nothing and does not error")
	overlay.free()
	# S3: snapshots only on a base-state change.
	var base: Dictionary = {"gold": 5, "scene": "Main"}
	_check(not overlay_script.snapshot_due(base.duplicate(), base), "call state: an equal base state is not a snapshot")
	var richer: Dictionary = base.duplicate()
	richer.gold = 6
	_check(overlay_script.snapshot_due(base, richer), "call state: a gold change is a snapshot")
	_check(overlay_script.snapshot_due({}, base), "call state: the first snapshot is due")
	# S5: the scene watch.
	var shop := Node.new()
	shop.name = "Shop"
	var menu := Node.new()
	menu.name = "StartMenu"
	_check(overlay_script.scene_event_for("Main", null) == "", "call state: a null scene queues nothing")
	_check(overlay_script.scene_event_for("Shop", shop) == "", "call state: the same scene twice queues nothing")
	_check(overlay_script.scene_event_for("Shop", menu) == "StartMenu" and overlay_script.scene_event_for("", shop) == "Shop", "call state: a new scene name queues one scene event")
	shop.free()
	menu.free()
	# Playtest keys (PD9).
	var cfg: Dictionary = PlaytestBoot.parse(PackedStringArray(["--playtest", "call=abc234", "name=Sam"]))
	_check(cfg.get("call", "") == "abc234" and cfg.get("name", "") == "Sam", "call: playtest parses call= and name=")
	_check(PlaytestBoot.parse(PackedStringArray(["--playtest"])).get("call", "") == "", "call: playtest has no call by default")


func _test_call_ui_layout() -> void:
	var o = load("res://scripts/FeedbackOverlay.gd")
	var rects: Dictionary = o.call_modal_rects()
	var panel := Rect2(0, 0, o.MODAL_W, o.MODAL_H)
	var idle: Array = ["call_label", "call_code", "call_name", "call_join", "call_consent", "name_input", "status", "cancel", "send"]
	var joined: Array = ["call_joined", "call_leave", "name_input", "status", "cancel", "send"]
	var fits: bool = true
	var apart: bool = true
	for group in [idle, joined]:
		for i in range(group.size()):
			var a: Rect2 = rects[group[i]]
			fits = fits and panel.encloses(a)
			for j in range(i + 1, group.size()):
				if a.intersects(rects[group[j]]):
					apart = false
	_check(fits, "call layout: every modal control sits inside the panel")
	_check(apart, "call layout: no two modal controls overlap")
	# The indicator in each scene: on screen, off the Feedback button, clear of Main's corner buttons.
	var screen := Rect2(0, 0, 1280, 800)
	var ind_ok: bool = true
	for scene_name in ["StartMenu", "RoundIntro", "Main", "Shop", "DebugMenu", "SettingsScreen"]:
		var ir := Rect2(o.call_pos_for(scene_name), Vector2(o.CALL_IND_W, o.CALL_IND_H))
		var fr := Rect2(o.button_pos_for(scene_name), Vector2(o.BUTTON_W, o.BUTTON_H))
		ind_ok = ind_ok and screen.encloses(ir) and not ir.intersects(fr)
		if scene_name == "Main":
			ind_ok = ind_ok and not ir.intersects(Rect2(940, 740, 316, 42)) and ir.end.y <= 694.0
		if scene_name == "Shop":
			ind_ok = ind_ok and not ir.intersects(Rect2(880, 736, 280, 60))
	_check(ind_ok, "call layout: the indicator is on screen and clear of the Feedback button and Main/Shop buttons")
	# Web safety: no glyph above U+00FF in any call text.
	var texts: Array = [o.CALL_CODE_HELP, o.CALL_CONSENT, CL.TEXT_JOINING, CL.TEXT_NOT_FOUND, CL.TEXT_ENDED, CL.TEXT_FULL, CL.TEXT_REFUSED]
	var latin: bool = true
	for t in texts:
		for i in range(str(t).length()):
			latin = latin and str(t).unicode_at(i) <= 0xFF
	_check(latin, "call layout: call texts use only characters up to U+00FF")


# --- Call screen recording (#350): CallScreen core, shim source and node -------

const SCREEN_NOW: int = 1800000000000
const SCREEN_SESSION: String = "0123456789abcdef0123456789abcdef"


func _screen_meta(seq: int = 0, dur: int = 60000) -> Dictionary:
	return {"seq": seq, "at": SCREEN_NOW, "dur": dur, "session": SCREEN_SESSION, "type": "video/webm;codecs=vp9"}


func _test_call_screen() -> void:
	var CS = load("res://scripts/CallScreen.gd")
	# C7 (found by V5, the real-browser run): Godot's web bridge returns a JS boolean as int 1 or 0.
	_check(CS.js_truthy(true) and CS.js_truthy(1) and not CS.js_truthy(0) and not CS.js_truthy(false) and not CS.js_truthy(null) and not CS.js_truthy("1"), "screen js bool: bool and int 1/0 are read, null and strings are false")
	# C1: the upload URL.
	var player: String = "A&B=C? é"
	var url: String = CS.upload_url("https://hub.example", "ABC234", player, SCREEN_SESSION, 3, 1800000000000, 60000, 1800000060000)
	_check(url.get_slice("?", 0) == "https://hub.example/calls/screen/ABC234", "screen url: path is /calls/screen/<CODE>")
	var keys: Array = []
	var values: Dictionary = {}
	for pair in url.get_slice("?", 1).split("&"):
		var kv: PackedStringArray = pair.split("=")
		keys.append(kv[0])
		values[kv[0]] = kv[1].uri_decode()
	_check(keys == ["player", "session", "seq", "at", "dur", "sentAt"], "screen url: query keys are exactly player session seq at dur sentAt", str(keys))
	_check(values.get("player", "") == player, "screen url: a name with & = ? space and e-acute round-trips through uri_decode")
	_check(url.ends_with("&seq=3&at=1800000000000&dur=60000&sentAt=1800000060000"), "screen url: integers carry no .0 or exponent", url)
	_check(values.get("session", "") == SCREEN_SESSION, "screen url: the session id is passed as is")
	# C2: segment_ok.
	var ok_all: bool = CS.segment_ok(_screen_meta(0, 1), 1) and CS.segment_ok(_screen_meta(999, 180000), CS.MAX_SEGMENT_BYTES)
	_check(ok_all, "screen segment_ok: dur 1 and 180000, seq 999 and 6 MB are taken")
	_check(not CS.segment_ok(_screen_meta(0, 0), 10) and not CS.segment_ok(_screen_meta(0, 180001), 10), "screen segment_ok: dur 0 and 180001 are refused")
	_check(not CS.segment_ok(_screen_meta(-1), 10) and not CS.segment_ok(_screen_meta(1000), 10), "screen segment_ok: seq -1 and 1000 are refused")
	_check(not CS.segment_ok(_screen_meta(), 0) and not CS.segment_ok(_screen_meta(), 6 * 1024 * 1024 + 1), "screen segment_ok: size 0 and 6 MB + 1 are refused")
	var short_session: Dictionary = _screen_meta()
	short_session.session = SCREEN_SESSION.left(31)
	var upper_session: Dictionary = _screen_meta()
	upper_session.session = SCREEN_SESSION.to_upper()
	_check(not CS.segment_ok(short_session, 10) and not CS.segment_ok(upper_session, 10), "screen segment_ok: a 31-hex or uppercase session is refused")
	# C3: decide.
	var d_ok: bool = CS.decide(HTTPRequest.RESULT_SUCCESS, 200, 10).action == "ok" and CS.decide(HTTPRequest.RESULT_SUCCESS, 204, 10).action == "ok"
	_check(d_ok, "screen decide: 2xx is ok")
	_check(CS.decide(HTTPRequest.RESULT_SUCCESS, 404, 10).action == "stop" and CS.decide(HTTPRequest.RESULT_SUCCESS, 410, 10).action == "stop", "screen decide: 404 and 410 stop")
	_check(CS.decide(HTTPRequest.RESULT_SUCCESS, 507, 10).action == "full", "screen decide: 507 is full")
	var drops: bool = true
	for status in [413, 400, 411, 418]:
		drops = drops and CS.decide(HTTPRequest.RESULT_SUCCESS, status, 10).action == "drop"
	_check(drops, "screen decide: 413, 400, 411 and 418 drop the segment")
	var seven: Dictionary = CS.decide(HTTPRequest.RESULT_SUCCESS, 429, CS.retry_after_seconds(PackedStringArray(["Retry-After: 7"])))
	var unread: Dictionary = CS.decide(HTTPRequest.RESULT_SUCCESS, 429, CS.retry_after_seconds(PackedStringArray()))
	_check(seven.action == "wait" and seven.wait_s == 7 and unread.wait_s == 10, "screen decide: 429 waits Retry-After seconds, 10 without it")
	var errs: bool = CS.decide(HTTPRequest.RESULT_CANT_CONNECT, 0, 10).action == "backoff" and CS.decide(HTTPRequest.RESULT_TIMEOUT, 0, 10).action == "backoff" and CS.decide(HTTPRequest.RESULT_SUCCESS, 503, 10).action == "backoff"
	_check(errs, "screen decide: a network error, a timeout and 503 back off")
	_check(CS.decide(HTTPRequest.RESULT_SUCCESS, 410, 10).text == "screen recording stopped: the call ended" and CS.decide(HTTPRequest.RESULT_SUCCESS, 507, 10).text == "screen recording stopped: the call's limit was reached", "screen decide: the stop texts are the ticket's")
	# C4: back-off table.
	var back: Array = []
	for n in range(6):
		back.append(CS.backoff_seconds(n))
	_check(back == [5, 10, 20, 40, 60, 60], "screen backoff: 5, 10, 20, 40, 60, 60", str(back))
	# C5: prune.
	var queue: Array = [{"seq": 0, "at": SCREEN_NOW - 540001}, {"seq": 1, "at": SCREEN_NOW - 540000}, {"seq": 2, "at": SCREEN_NOW}]
	var kept: Array = []
	for s in CS.prune(queue, SCREEN_NOW):
		kept.append(s.seq)
	_check(kept == [1, 2], "screen prune: 9 minutes + 1 ms old is dropped, 9 minutes kept, order kept", str(kept))
	# C6: the shim source (pins AC3 and the privacy rule).
	var src: String = CS.shim_source(false)
	var dbg: String = CS.shim_source(true)
	var i_vp9: int = src.find("video/webm;codecs=vp9")
	var i_vp8: int = src.find("video/webm;codecs=vp8")
	var i_mp4: int = src.find("video/mp4")
	_check(src.contains("captureStream(15)") and src.contains("videoBitsPerSecond: 500000"), "screen shim: 15 fps and 500000 bit/s")
	_check(i_vp9 >= 0 and i_vp9 < i_vp8 and i_vp8 < i_mp4, "screen shim: the three types in order vp9, vp8, mp4")
	_check(src.contains("getRandomValues") and src.contains("visibilitychange"), "screen shim: crypto session id and visibilitychange")
	_check(src.contains("MAX_BUFFER = 2") and CS.MAX_BUFFER == 2 and CS.MAX_WAITING == 3, "screen shim: the buffer cap is 2 in the JS and in GDScript, 3 waiting in all")
	var private_ok: bool = true
	for word in ["getusermedia", "getdisplaymedia", "audio"]:
		private_ok = private_ok and not src.to_lower().contains(word) and not dbg.to_lower().contains(word)
	_check(private_ok, "screen shim: never getUserMedia, getDisplayMedia or audio")
	_check(not src.contains("_debugFirst") and dbg.contains("_debugFirst"), "screen shim: _debugFirst only in the debug source")
	_check(not src.contains("__DEBUG__") and not dbg.contains("__DEBUG__"), "screen shim: the debug token never reaches the page")
	var ascii: bool = true
	for i in range(dbg.length()):
		ascii = ascii and dbg.unicode_at(i) < 128
	_check(ascii, "screen shim: pure ASCII")
	var lines: int = src.split("\n").size()
	_check(lines >= 60 and lines <= 120, "screen shim: about 80 to 100 lines", str(lines))
	# The log line never holds the call code or the session id.
	var line: String = CS.log_line(2, 1800000000000, 200, "ok")
	_check(line == "[CallScreen] seq=2 at=1800000000000 status=200 action=ok", "screen log: one line per answer", line)


func _screen_fake() -> Node:
	var s = load("res://tests/fake_call_screen.gd").new()
	s.now_ms_override = SCREEN_NOW
	return s


# A started fake (code ABC234, player Sam) and the offered segments.
func _screen_started(seg_ms: int = 60000) -> Node:
	var s = _screen_fake()
	s.start("abc234", "Sam", seg_ms)
	return s


func _screen_reply(s: Node, code: int, headers: PackedStringArray = PackedStringArray(), result: int = HTTPRequest.RESULT_SUCCESS) -> void:
	s._deliver(result, code, headers, PackedByteArray())


func _screen_query(url: String) -> Dictionary:
	var out: Dictionary = {}
	for pair in url.get_slice("?", 1).split("&"):
		var kv: PackedStringArray = pair.split("=")
		out[kv[0]] = kv[1].uri_decode()
	return out


func _screen_seqs(s: Node) -> Array:
	var seqs: Array = []
	for entry in s.sent:
		seqs.append(int(_screen_query(entry.url).seq))
	return seqs


func _test_call_screen_node() -> void:
	var hex_re := RegEx.new()
	hex_re.compile("^[0-9a-f]{32}$")
	# N1: an unsupported page.
	var s = _screen_fake()
	s.supported_flag = false
	var statuses: Array = []
	s.status_changed.connect(func(t: String) -> void: statuses.append(t))
	_check(not s.available(), "screen node: available() is false when the page says unsupported")
	_check(not s.start("abc234", "Sam", 60000) and not s.is_recording() and s.sent.is_empty(), "screen node: start on an unsupported page answers false and sends nothing")
	_check(statuses.has("screen recording isn't available in this browser"), "screen node: the unavailable text is announced")
	s.free()
	# N2: start passes seg_ms and gives a new session each time.
	s = _screen_fake()
	_check(s.available() and s.start("abc234", "Sam", 10000) and s.is_recording(), "screen node: start on a supported page records")
	_check(s.last_start_ms == 10000 and s.js_count("m3rec.start(10000)") == 1, "screen node: the shim's start gets seg_ms")
	s.offer(0, SCREEN_NOW - 10000, 10000)
	s.tick()
	var first_session: String = _screen_query(s.sent[0].url).session
	_screen_reply(s, 200)
	s.start("abc234", "Sam", 10000)
	s.offer(0, SCREEN_NOW - 10000, 10000)
	s.tick()
	var second_session: String = _screen_query(s.sent[1].url).session
	_check(hex_re.search(first_session) != null and hex_re.search(second_session) != null and first_session != second_session, "screen node: two starts give two different 32-hex sessions in the URLs")
	s.free()
	# N3: one upload at a time, oldest first.
	s = _screen_started()
	s.offer(0, SCREEN_NOW - 60000)
	s.offer(1, SCREEN_NOW - 1000, 59000)
	s.tick()
	var q: Dictionary = _screen_query(s.sent[0].url)
	_check(s.sent.size() == 1 and s.sent[0].url.begins_with("https://hive-hub.fly.dev/calls/screen/ABC234?"), "screen node: tick takes the first segment and sends one upload to the code's URL")
	_check(q.seq == "0" and q.player == "Sam" and q.dur == "60000" and q.sentAt == str(SCREEN_NOW) and q.at == str(SCREEN_NOW - 60000) and hex_re.search(q.session) != null, "screen node: the query carries player, session, seq, at, dur, sentAt")
	_check(s.sent[0].headers == PackedStringArray(["Content-Type: video/webm"]) and s.sent[0].size == 1000, "screen node: Content-Type is video/webm (no codecs) and the body is the segment")
	s.tick()
	_check(s.sent.size() == 1, "screen node: a second tick while one is in flight sends nothing")
	_screen_reply(s, 200)
	s.tick()
	_check(s.sent.size() == 2 and _screen_seqs(s) == [0, 1], "screen node: after a 200 the next tick sends the second segment", str(_screen_seqs(s)))
	s.free()
	# N4: 429 waits Retry-After.
	s = _screen_started()
	s.offer(0, SCREEN_NOW - 60000)
	s.tick()
	_screen_reply(s, 429, PackedStringArray(["Retry-After: 7"]))
	s.now_ms_override += 5000
	s.tick()
	var held_429: bool = s.sent.size() == 1 and s.held_count() == 1
	s.now_ms_override += 2000
	s.tick()
	_check(held_429 and s.sent.size() == 2 and _screen_seqs(s) == [0, 0], "screen node: a 429 keeps the segment, nothing at +5 s, sent again at +7 s")
	s.free()
	# N5: back-off 5, 10, 20 s; a segment first tried 2 minutes ago is dropped.
	s = _screen_started()
	s.offer(0, SCREEN_NOW - 60000)
	s.tick()
	var sent_n: int = 1
	var back_ok: bool = true
	for step in [[503, 0, 5000], [200, HTTPRequest.RESULT_CANT_CONNECT, 10000], [503, 0, 20000]]:
		_screen_reply(s, step[0], PackedStringArray(), step[1])
		var at: int = s.now_ms_override
		s.now_ms_override = at + step[2] - 1
		s.tick()
		back_ok = back_ok and s.sent.size() == sent_n
		s.now_ms_override = at + step[2]
		s.tick()
		sent_n += 1
		back_ok = back_ok and s.sent.size() == sent_n
	_check(back_ok, "screen node: errors hold the next send 5, then 10, then 20 seconds")
	s.free()
	s = _screen_started()
	s.offer(0, SCREEN_NOW - 60000)
	s.offer(1, SCREEN_NOW - 1000, 59000)
	s.tick()
	_screen_reply(s, 503)
	s.now_ms_override += 120000
	s.tick()
	_check(s.sent.size() == 2 and _screen_seqs(s) == [0, 1], "screen node: a segment first tried 2 minutes ago is dropped and the next one goes", str(_screen_seqs(s)))
	s.free()
	# N6: 413 and 400 drop just that segment.
	for status in [413, 400]:
		s = _screen_started()
		s.offer(0, SCREEN_NOW - 60000)
		s.offer(1, SCREEN_NOW - 1000, 59000)
		s.tick()
		_screen_reply(s, status)
		s.tick()
		_check(s.is_recording() and _screen_seqs(s) == [0, 1], "screen node: %d drops that segment and the next is sent" % status, str(_screen_seqs(s)))
		s.free()
	# N7: 410 stops the video and throws it away.
	s = _screen_started()
	statuses = []
	s.status_changed.connect(func(t: String) -> void: statuses.append(t))
	s.offer(0, SCREEN_NOW - 60000)
	s.tick()
	s.offer(1, SCREEN_NOW - 1000, 59000)
	_screen_reply(s, 410)
	var stop_at: int = s.js_calls.find("m3rec.stop()")
	var discard_at: int = s.js_calls.find("m3rec.discard()")
	_check(stop_at >= 0 and discard_at > stop_at and s.discarded, "screen node: a 410 calls the shim's stop, then discard")
	_check(s.js_count("m3rec.stop()") == 1 and s.js_count("m3rec.discard()") == 1, "screen node: stop and discard are called once each")
	_check(not s.is_recording() and not s.is_draining() and s.held_count() == 0 and s._js("m3rec.peek()") == "", "screen node: after a 410 nothing is recording, held or buffered")
	_check(statuses.back() == "screen recording stopped: the call ended", "screen node: a 410 says the call ended")
	s.offer(2, SCREEN_NOW)
	for i in range(3):
		s.now_ms_override += 5000
		s.tick()
	_check(s.sent.size() == 1, "screen node: after a 410 later ticks send nothing")
	_check(s.is_blocked() and not s.start("abc234", "Sam", 60000), "screen node: after a 410 a re-tick may not start into the closed call")
	s.end_call()
	_check(not s.is_blocked() and s.start("abc234", "Sam", 60000), "screen node: the call ending clears the block, a new call may record")
	s.free()
	# N8: 507 stops the video, game state goes on.
	var link = _call_confirmed_fake()
	s = _screen_started()
	statuses = []
	s.status_changed.connect(func(t: String) -> void: statuses.append(t))
	s.offer(0, SCREEN_NOW - 60000)
	s.tick()
	s.offer(1, SCREEN_NOW - 1000, 59000)
	_screen_reply(s, 507)
	_check(s.js_count("m3rec.stop()") == 1 and s.discarded and not s.is_recording() and s.held_count() == 0, "screen node: a 507 stops, discards and empties the queue")
	_check(statuses.back() == "screen recording stopped: the call's limit was reached", "screen node: a 507 says the limit was reached")
	s.tick()
	_check(s.sent.size() == 1 and link.is_joined() and link.is_confirmed(), "screen node: after a 507 nothing more is sent and the call link is still joined")
	s.free()
	link.free()
	# N9: at most 3 waiting in all; stale and invalid segments are never sent.
	s = _screen_started()
	var most: int = 0
	var never_over: bool = true
	for n in range(5):
		s.offer(n, SCREEN_NOW - 60000 + n)
		s.tick()
		var total: int = s.waiting() + s.held_count()
		most = maxi(most, total)
		never_over = never_over and total <= 3
	_check(never_over and most == 3 and s.sent.size() == 1, "screen node: with 5 finished segments and a stalled upload, the shim buffer plus the held one is 3 at most", str(most))
	s.free()
	s = _screen_started()
	s.offer(7, SCREEN_NOW - 540001 - 60000)
	s.offer(8, SCREEN_NOW - 1000, 180001)
	s.tick()
	s.tick()
	_check(s.sent.is_empty() and s.held_count() == 0, "screen node: a segment over 9 minutes old or failing segment_ok is never sent")
	s.offer(9, SCREEN_NOW - 1000, 5000)
	s.tick()
	_check(_screen_seqs(s) == [9], "screen node: the next good segment still goes", str(_screen_seqs(s)))
	s.free()
	# N10: end_call finishes the last segment, then stops.
	s = _screen_started()
	s.final_on_stop = {"seq": 0, "at": SCREEN_NOW - 30000, "dur": 30000}
	s.end_call()
	_check(s.js_count("m3rec.stop()") == 1 and not s.is_recording() and s.is_draining(), "screen node: end_call stops the shim once and starts draining")
	s.busy_flag = true
	s.tick()
	_check(s.sent.size() == 1 and s.is_draining(), "screen node: the final segment is uploaded")
	_screen_reply(s, 200)
	s.tick()
	_check(s.is_draining(), "screen node: still draining while the page is busy")
	s.busy_flag = false
	s.tick()
	_check(not s.is_draining() and s.sent.size() == 1, "screen node: once drained nothing more is sent")
	s.end_call()
	s.tick()
	_check(s.js_count("m3rec.stop()") == 1 and s.sent.size() == 1, "screen node: a second end_call does not stop again")
	s.free()
	s = _screen_started()
	s.final_on_stop = {"seq": 0, "at": SCREEN_NOW - 30000, "dur": 30000}
	s.end_call()
	s.tick()
	_screen_reply(s, 410)
	for i in range(3):
		s.now_ms_override += 60000
		s.tick()
	_check(not s.is_draining() and s.sent.size() == 1, "screen node: a 410 on the final upload ends the drain without a retry")
	s.free()


# --- Call screen recording (#350): overlay wiring, layout and playtest keys -----

func _screen_starts(s: Node) -> int:
	var n: int = 0
	for c in s.js_calls:
		if str(c).begins_with("m3rec.start("):
			n += 1
	return n


func _test_call_screen_page_gave_up() -> void:
	# The page's recorder died (it cannot restart): REC must not stay lit over nothing.
	var s = _screen_started()
	var texts: Array = []
	s.status_changed.connect(func(t: String) -> void: texts.append(t))
	s._page_recording = false
	s.tick()
	_check(not s.is_recording() and not s.is_draining() and s.discarded, "screen: a page that stopped recording by itself ends the recording", str(s.js_calls))
	_check(texts == [CallScreen.TEXT_UNAVAILABLE], "screen: ...and says so", str(texts))


func _test_call_screen_ui() -> void:
	var OV = load("res://scripts/FeedbackOverlay.gd")
	# S1: the box is wired to the call and the screen.
	var o = OV.new()
	var link = _call_fake()
	var screen = _screen_fake()
	o.use_call_link(link)
	o.use_call_screen(screen)
	o.set_record_wanted(true)
	link.join("abc234", "Sam", "0.350", _call_small_state())
	_check(o.record_wanted() and _screen_starts(screen) == 0 and not screen.is_recording(), "screen ui: ticked before the join is confirmed, nothing starts")
	_call_reply(link, 200)
	_check(_screen_starts(screen) == 1 and screen.is_recording() and screen.js_count("m3rec.start(60000)") == 1, "screen ui: on confirmation the recording starts once, with the default segment")
	screen.offer(0, SCREEN_NOW - 5000, 5000)
	screen.tick()
	_check(screen.sent.size() == 1 and screen.sent[0].url.begins_with(CallScreen.HUB_URL + "/calls/screen/ABC234?"), "screen ui: segments go to the confirmed call's code")
	_screen_reply(screen, 200)
	_check(_screen_starts(screen) == 1, "screen ui: a later answer from the call does not start a second session")
	o.set_record_wanted(false)
	_check(screen.js_count("m3rec.stop()") == 1 and not screen.is_recording() and not o.record_wanted(), "screen ui: unticking stops the recording")
	screen.busy_flag = false
	screen.tick()   # the drain ends
	o.set_record_wanted(true)
	_check(_screen_starts(screen) == 2 and screen.is_recording(), "screen ui: ticking again while confirmed starts at once")
	o.set_record_wanted(false)
	o.set_record_wanted(true)
	screen.busy_flag = true
	screen.tick()
	_check(screen.is_draining() and _screen_starts(screen) == 2, "screen ui: a re-tick during the drain waits")
	screen.busy_flag = false
	screen.tick()
	_check(_screen_starts(screen) == 3 and screen.is_recording(), "screen ui: the re-tick starts once the drain has ended")
	link.leave(_call_small_state())
	_check(screen.js_count("m3rec.stop()") == 3 and not screen.is_recording() and not o.record_wanted(), "screen ui: leaving the call ends the recording and unticks the box")
	_check(not o.is_in_call(), "screen ui: the call is over")
	# A 410 from the screen route: the box stays disabled until the call ends.
	screen.busy_flag = false
	screen.tick()
	link.join("abc234", "Sam", "0.350", _call_small_state())
	_call_reply(link, 200)
	o.set_record_wanted(true)
	screen.offer(0, SCREEN_NOW - 5000, 5000)
	screen.tick()
	_screen_reply(screen, 410)
	_check(screen.is_blocked() and not screen.is_recording() and not o.record_wanted(), "screen ui: a screen 410 stops the recording and unticks the box")
	var starts: int = _screen_starts(screen)
	o.set_record_wanted(true)
	_check(not o.record_wanted() and _screen_starts(screen) == starts, "screen ui: while blocked the box cannot be ticked again")
	link.leave(_call_small_state())
	_check(not screen.is_blocked(), "screen ui: the call ending lifts the block")
	link.join("abc234", "Sam", "0.350", _call_small_state())
	_call_reply(link, 200)
	o.set_record_wanted(true)
	_check(_screen_starts(screen) == starts + 1 and screen.is_recording(), "screen ui: a rejoined call can record again")
	# A page that cannot record: the box refuses.
	var bare = _screen_fake()
	bare.supported_flag = false
	o.use_call_screen(bare)
	o.set_record_wanted(true)
	_check(not o.record_wanted() and bare.sent.is_empty(), "screen ui: an unsupported page refuses the box")
	o.free()
	# S2: the pointer ring.
	o = OV.new()
	link = _call_fake()
	screen = _screen_fake()
	o.use_call_link(link)
	o.use_call_screen(screen)
	_check(o.pointer_layer != null and not o.pointer_layer.visible and not o.rec_indicator.visible, "screen ui: no ring and no REC while not recording")
	link.join("abc234", "Sam", "0.350", _call_small_state())
	_call_reply(link, 200)
	o.set_record_wanted(true)
	_check(o.pointer_layer.visible and o.rec_indicator.visible, "screen ui: the ring and REC show while recording")
	_check(o.pointer_layer.layer > 110 and o.pointer_layer.layer == 120, "screen ui: the ring layer is above the modal (110)", str(o.pointer_layer.layer))
	_check(o.pointer_layer.get_child(0).mouse_filter == Control.MOUSE_FILTER_IGNORE, "screen ui: the ring never takes mouse input")
	_check(o.rec_indicator.get_parent() is CanvasLayer and o.rec_indicator.get_parent().layer > 100 and o.rec_indicator.get_parent().layer < 110, "screen ui: REC and Stop sit above the pickers (100), below the modal (110)")
	o._open_modal()
	_check(OV.RECORD_TYPED_NOTE in o._call_record_text.text, "screen ui: while recording, the box text says typing is recorded too")
	o._close_modal()
	# The desktop app has no page to record: the option is hidden, joining a call is not (#398).
	var native = _screen_fake()
	native.page_flag = false
	native.supported_flag = false
	var desk = OV.new()
	desk.use_call_link(_call_fake())
	desk.use_call_screen(native)
	desk._open_modal()
	_check(not desk._call_record_box.visible and not desk._call_record_text.visible, "screen ui: the desktop app hides the record option")
	_check(desk._call_join_button.visible, "screen ui: the desktop app can still join a call")
	desk._close_modal()
	desk.free()
	o.set_record_wanted(false)
	_check(not o.pointer_layer.visible and not o.rec_indicator.visible, "screen ui: the ring and REC are gone after Stop")
	o.free()
	# S3: nothing recording, nothing joined: the screen node is quiet and call_event is a no-op.
	o = OV.new()
	link = _call_fake()
	screen = _screen_fake()
	o.use_call_link(link)
	o.use_call_screen(screen)
	screen.tick()
	screen.tick()
	var other: Array = screen.js_calls.filter(func(c): return c != "m3rec.supported()")
	_check(other.is_empty() and screen.sent.is_empty(), "screen ui: an idle CallScreen makes no page call but supported()", str(other))
	o.call_event("scene")
	_check(link.recorded.is_empty(), "screen ui: call_event is still a no-op while not joined")
	o.use_call_screen(null)
	o.set_record_wanted(true)
	_check(not o.record_wanted(), "screen ui: with no screen the box does nothing and does not error")
	o.free()
	# U2: layout.
	var rects: Dictionary = OV.call_modal_rects()
	var panel := Rect2(0, 0, OV.MODAL_W, OV.MODAL_H)
	_check(OV.MODAL_H > 600.0 and OV.MODAL_H <= 700.0, "screen layout: the modal grew for the record row", str(OV.MODAL_H))
	var idle: Array = ["call_label", "call_code", "call_name", "call_join", "call_consent", "call_record", "call_record_text", "name_input", "status", "cancel", "send"]
	var joined: Array = ["call_joined", "call_leave", "call_record", "call_record_text", "name_input", "status", "cancel", "send"]
	var fits: bool = true
	var apart: bool = true
	for group in [idle, joined]:
		for i in range(group.size()):
			var a: Rect2 = rects[group[i]]
			fits = fits and panel.encloses(a)
			for j in range(i + 1, group.size()):
				if a.intersects(rects[group[j]]):
					apart = false
	_check(fits and apart, "screen layout: the record row sits inside the panel and overlaps nothing, idle or joined")
	var screen_rect := Rect2(0, 0, 1280, 800)
	var rec_ok: bool = true
	var toast_ok: bool = true
	for scene_name in ["StartMenu", "RoundIntro", "Main", "Shop", "DebugMenu", "SettingsScreen"]:
		var rr := Rect2(OV.rec_pos_for(scene_name), Vector2(OV.REC_IND_W, OV.REC_IND_H))
		var cr := Rect2(OV.call_pos_for(scene_name), Vector2(OV.CALL_IND_W, OV.CALL_IND_H))
		var fr := Rect2(OV.button_pos_for(scene_name), Vector2(OV.BUTTON_W, OV.BUTTON_H))
		rec_ok = rec_ok and screen_rect.encloses(rr) and not rr.intersects(cr) and not rr.intersects(fr) and rr.end.y <= 24.0 and rr.position.x >= 940.0
		var tr := Rect2(OV.toast_pos_for(scene_name, true), Vector2(OV.TOAST_W, OV.TOAST_H))
		toast_ok = toast_ok and screen_rect.encloses(tr) and not tr.intersects(rr) and not tr.intersects(cr) and not tr.intersects(fr)
		if scene_name == "Main":
			var debug_menu := Rect2(940, 740, 316, 42)
			rec_ok = rec_ok and not rr.intersects(debug_menu)
			toast_ok = toast_ok and not tr.intersects(debug_menu) and tr.end.y <= 694.0
		if scene_name == "Shop":
			rec_ok = rec_ok and not rr.intersects(Rect2(940, 24, 316, 40)) and not rr.intersects(Rect2(0, 24, 1280, 56))   # Gold and the title
	_check(rec_ok, "screen layout: the REC indicator is in the top-right corner, on screen and clear of the call indicator, the Feedback button, Gold and the title")
	_check(toast_ok, "screen layout: the call toast is clear of the REC row, the call indicator and the Feedback button in every scene")
	_check(OV.toast_pos_for("Main", false) == OV.button_pos_for("Main") + Vector2(OV.BUTTON_W - OV.TOAST_W, -26.0), "screen layout: the toast does not move when no call is on")
	var latin: bool = true
	for t in [OV.RECORD_TEXT, CallScreen.TEXT_ENDED, CallScreen.TEXT_FULL, CallScreen.TEXT_UNAVAILABLE, "REC", "Stop"]:
		for i in range(str(t).length()):
			latin = latin and str(t).unicode_at(i) <= 0xFF
	_check(latin, "screen layout: every new text uses only characters up to U+00FF")
	_check(OV.RECORD_TEXT == "Also record the game screen (only the game, no sound). Studio members can watch it for 30 days.", "screen layout: the record box carries the ticket's text")
	# P1: playtest keys and web_args.
	var web: PackedStringArray = PlaytestBoot.web_args("?playtest&scene=shop&call=ABC234&record=1&seg=10")
	_check(web == PackedStringArray(["--playtest", "scene=shop", "call=ABC234", "record=1", "seg=10"]), "playtest web: the example query gives the five args", str(web))
	_check(PlaytestBoot.web_args("").is_empty() and PlaytestBoot.web_args("?x=1").is_empty() and PlaytestBoot.web_args("?scene=shop").is_empty(), "playtest web: no playtest key gives no args")
	_check(PlaytestBoot.web_args("?playtest&name=Sam%20Lee").has("name=Sam Lee"), "playtest web: %20 is decoded")
	var cfg: Dictionary = PlaytestBoot.parse(web)
	_check(cfg.get("record", false) == true and cfg.get("seg", 0) == 10 and cfg.get("call", "") == "ABC234", "playtest web: parse reads record= and seg=")
	_check(PlaytestBoot.parse(PackedStringArray(["--playtest", "seg=2"])).seg == 5 and PlaytestBoot.parse(PackedStringArray(["--playtest", "seg=500"])).seg == 60, "playtest: seg= is clamped to 5..60")
	_check(not PlaytestBoot.parse(PackedStringArray(["--playtest"])).has("record"), "playtest: record is off by default")


# --- Desktop call recording (#409): the adapter over the recorder add-on -------

# A joined, not yet confirmed overlay with the adapter over a fake recorder.
func _desk_overlay() -> Dictionary:
	var rec = load("res://tests/fake_call_recorder.gd").new()
	var screen = load("res://scripts/DesktopCallScreen.gd").new(rec)
	var o = load("res://scripts/FeedbackOverlay.gd").new()
	var link = _call_fake()
	o.use_call_link(link)
	o.use_call_screen(screen)
	return {"o": o, "link": link, "screen": screen, "rec": rec}


func _desk_join(d: Dictionary, code: String = "abc234") -> void:
	d.link.join(code, "Sam", "0.409", _call_small_state())
	_call_reply(d.link, 200)


func _test_desktop_call_screen() -> void:
	var DS = load("res://scripts/DesktopCallScreen.gd")
	var web_screen = load("res://scripts/CallScreen.gd")
	# Which recorder on which build.
	_check(DS.choose(true, true) == web_screen and DS.choose(true, false) == web_screen, "desktop rec: the web build keeps the browser recorder, with or without the add-on")
	_check(DS.choose(false, true) == DS, "desktop rec: a desktop build with the add-on uses the desktop recorder")
	_check(DS.choose(false, false) == web_screen, "desktop rec: a desktop build without the add-on keeps CallScreen, which hides the option")
	var without: Node = web_screen.new()
	_check(not without.has_page(), "desktop rec: ...and it has no page to record")
	without.free()
	# The box, REC and Stop.
	var d: Dictionary = _desk_overlay()
	var o = d.o
	_check(d.rec.get_parent() == d.screen and not d.rec.show_badge, "desktop rec: the recorder is the screen's child, its own badge off")
	_check(d.screen.get_child_count() == 1, "desktop rec: the adapter has no HTTPRequest or Timer of its own")
	o._open_modal()
	_check(not o._call_record_box.button_pressed and d.rec.calls.is_empty(), "desktop rec: the box starts unticked and nothing is asked of the recorder")
	o.set_record_wanted(true)
	_check(o.record_wanted() and d.rec.calls.is_empty(), "desktop rec: ticked before the join is confirmed, nothing starts")
	_desk_join(d)
	_check(d.rec.calls == ["call_confirmed(ABC234,Sam)", "set_consent(true)"], "desktop rec: on confirmation the recorder gets the code once, then the consent", str(d.rec.calls))
	_check(d.screen.is_recording() and o.record_wanted() and o.rec_indicator.visible, "desktop rec: REC shows and the box stays ticked")
	_check(o._call_record_box.visible and not o._call_record_box.disabled and o._call_record_box.button_pressed, "desktop rec: the box is shown, enabled and ticked")
	_check(not o.pointer_layer.visible, "desktop rec: no ring from the game, the recorder draws its own")
	_check(not d.screen.is_draining(), "desktop rec: never draining")
	for child in o.rec_indicator.get_children():
		if child is Button:
			child.pressed.emit()   # the REC strip's Stop button
	_check(d.rec.calls.has("stop") and not d.screen.is_recording() and not o.record_wanted() and not o.rec_indicator.visible, "desktop rec: Stop stops the recorder and takes REC away", str(d.rec.calls))
	o.set_record_wanted(true)
	_check(d.screen.is_recording() and o.record_wanted() and o.rec_indicator.visible, "desktop rec: ticking again records again")
	o._close_modal()
	o.free()
	# A call that ends.
	d = _desk_overlay()
	o = d.o
	_desk_join(d)
	o.set_record_wanted(true)
	d.link.leave(_call_small_state())
	_check(d.rec.calls.count("call_ended") == 1 and not d.screen.is_recording() and not o.record_wanted() and not o.rec_indicator.visible, "desktop rec: leaving the call ends the recorder's call and unticks", str(d.rec.calls))
	_desk_join(d, "XYZ789")
	_check(not d.screen.is_recording() and not o.record_wanted(), "desktop rec: the next call starts unticked")
	o.set_record_wanted(true)
	_check(d.screen.is_recording() and d.rec.code == "XYZ789", "desktop rec: ...and records when ticked")
	o.free()
	# The hub closed the call (404/410).
	d = _desk_overlay()
	o = d.o
	var statuses: Array = []
	d.screen.status_changed.connect(func(t: String) -> void: statuses.append(t))
	_desk_join(d)
	o.set_record_wanted(true)
	o._open_modal()
	d.rec.hub_closed_call()
	_check(statuses == [CallScreen.TEXT_ENDED] and o.last_call_status == CallScreen.TEXT_ENDED, "desktop rec: the recorder's status text is passed on", str(statuses))
	_check(d.screen.is_blocked() and not d.screen.is_recording() and not o.record_wanted() and not o.rec_indicator.visible, "desktop rec: a closed call stops, unticks and blocks")
	_check(o._call_record_box.disabled and o._call_record_text.text == CallScreen.TEXT_ENDED, "desktop rec: ...the box is disabled and says why")
	var asked: int = d.rec.calls.size()
	o.set_record_wanted(true)
	_check(not o.record_wanted() and d.rec.calls.size() == asked, "desktop rec: ...and cannot be ticked again in that call")
	o._close_modal()
	d.link.leave(_call_small_state())
	_check(not d.screen.is_blocked(), "desktop rec: the call ending lifts the block")
	# A late 404/410 upload of the call that already ended says the same text.
	d.rec.hub_closed_an_old_call()
	_check(not d.screen.is_blocked(), "desktop rec: a late ENDED after end_call does not block")
	_desk_join(d, "XYZ789")
	_check(d.rec.code == "XYZ789" and not d.screen.is_recording(), "desktop rec: a confirmed join gives the recorder the code with the box unticked, so an old call's late answer says nothing", str(d.rec.calls))
	o.set_record_wanted(true)
	_check(o.record_wanted() and d.screen.is_recording() and o.rec_indicator.visible, "desktop rec: ...and a new call records")
	o.free()
	# A full hub (507): only unticks.
	d = _desk_overlay()
	o = d.o
	_desk_join(d)
	o.set_record_wanted(true)
	d.rec.hub_full()
	_check(not d.screen.is_blocked() and not d.screen.is_recording() and not o.record_wanted() and not o.rec_indicator.visible, "desktop rec: a full call stops and unticks without blocking")
	_check(o.last_call_status == CallScreen.TEXT_FULL and d.link.is_confirmed(), "desktop rec: ...says the limit was reached, and the call goes on")
	o.free()
	# A computer that cannot record: the box is shown, disabled, in desktop words.
	d = _desk_overlay()
	o = d.o
	d.rec.usable = false
	const HERE := "screen recording isn't available on this computer"
	o._open_modal()
	_check(o._call_record_box.visible and o._call_record_box.disabled and o._call_record_text.text == HERE, "desktop rec: an unusable computer shows the box disabled with the desktop wording", o._call_record_text.text)
	o.set_record_wanted(true)
	_check(not o.record_wanted() and o.last_call_status == HERE and d.rec.calls.is_empty(), "desktop rec: ...and a tick is refused with the same words")
	o._close_modal()
	o.free()
	var browser: Node = web_screen.new()
	_check(browser.unavailable_text() == web_screen.TEXT_UNAVAILABLE, "desktop rec: the browser keeps its own wording")
	browser.free()
	# "uploading, N left" after a call: the recorder's own is off with its badge.
	d = _desk_overlay()
	o = d.o
	d.rec.pending = 3
	_desk_join(d)
	o._process(0.0)
	_check(o.upload_note != null and not o.upload_note.visible, "desktop rec: no upload count during a call")
	d.link.leave(_call_small_state())
	o._process(0.0)
	_check(o.upload_note.visible and o.upload_note_label.text == "uploading, 3 left", "desktop rec: after the call it says what is left to upload", o.upload_note_label.text)
	d.rec.pending = 1
	o._process(0.0)
	_check(o.upload_note_label.text == "uploading, 1 left", "desktop rec: ...and counts down")
	_check(o.upload_note.theme_type_variation == &"StripPanel" and o.upload_note_label.theme_type_variation == &"GlassLabel", "desktop rec: ...in the Aero strip look (#378)")
	var note := Rect2(o.upload_note.position, o.upload_note.size)
	_check(note.position.x >= 940.0 and note.end.x <= 1280.0 and note.position.y >= 0.0 and note.end.y <= 24.0, "desktop rec: the count sits in the top-right corner, above every HUD", str(note))
	_check(o.upload_note.mouse_filter == Control.MOUSE_FILTER_IGNORE and o.upload_note_label.mouse_filter == Control.MOUSE_FILTER_IGNORE, "desktop rec: ...and never takes the mouse")
	d.rec.pending = 0
	o._process(0.0)
	_check(not o.upload_note.visible, "desktop rec: nothing left, nothing shown")
	o.free()
	var web: Node = web_screen.new()
	_check(web.pending_uploads() == 0, "desktop rec: the browser build counts nothing")
	web.free()


# --- The adapter over the REAL add-on (#409), its outside parts faked ----------

const RECORDER_ADDON: String = "res://addons/call_recorder/call_recorder.gd"
const RECORDER_TEST_FOLDER: String = "user://test_call_recorder"


func _addon_overlay() -> Dictionary:
	var parts = load("res://tests/fake_recorder_parts.gd")
	var rec = load(RECORDER_ADDON).new()
	var clock = parts.Clock.new()
	var native = parts.Native.new(clock)
	var transport = parts.Transport.new()
	rec.auto_drive = false
	rec.clock = clock
	rec.native = native
	rec.transport = transport
	rec.folder_root = RECORDER_TEST_FOLDER
	rec.log_sink = func(_line: String) -> void: pass
	var screen = load("res://scripts/DesktopCallScreen.gd").new(rec)
	rec._ready()   # the suite runs before the tree is live, so nothing else calls it
	var o = load("res://scripts/FeedbackOverlay.gd").new()
	var link = _call_fake()
	o.use_call_link(link)
	o.use_call_screen(screen)
	return {"o": o, "link": link, "screen": screen, "rec": rec, "native": native, "transport": transport}


func _addon_free(d: Dictionary) -> void:
	d.rec._exit_tree()   # deletes its run folder
	d.o.free()
	DirAccess.remove_absolute(RECORDER_TEST_FOLDER)


# Drawn frames until the warm-up is over (or a few more while recording).
func _addon_frames(d: Dictionary) -> void:
	for i in range(6):
		d.rec.frame()
		d.rec.tick()


# A finished segment goes into the upload that is then in flight.
func _addon_segment(d: Dictionary) -> void:
	d.native.made.back().segment()
	d.rec.frame()
	d.rec.tick()


func _test_desktop_call_screen_addon() -> void:
	if not ResourceLoader.exists(RECORDER_ADDON):
		if OS.get_environment("CI") != "":
			_check(false, "desktop rec add-on: installed under CI", "run tools/fetch_call_recorder.sh before the import")
		else:
			print("SKIP  desktop rec add-on: addons/call_recorder is not installed (bash tools/fetch_call_recorder.sh)")
		return
	var DS = load("res://scripts/DesktopCallScreen.gd")
	var made = DS.make()
	_check(made.get_script() == DS and made.recorder.get_script() == load(RECORDER_ADDON) and not made.recorder.show_badge, "desktop rec add-on: the factory builds the adapter over the add-on, its badge off")
	_check(made.recorder.hub_url == CallScreen.HUB_URL, "desktop rec add-on: it uploads to the same hub as the browser", made.recorder.hub_url)
	made.recorder.folder_root = RECORDER_TEST_FOLDER
	made.recorder._ready()   # the add-on parents its own nodes there; unready, they would leak
	made.recorder._exit_tree()
	made.free()
	# Record, through the warm-up, to a 410.
	var d: Dictionary = _addon_overlay()
	var o = d.o
	_check(d.rec.TEXT_ENDED == CallScreen.TEXT_ENDED and d.rec.TEXT_FULL == CallScreen.TEXT_FULL and d.rec.TEXT_UNAVAILABLE == d.screen.unavailable_text(), "desktop rec add-on: its texts are the ones the adapter reads and shows")
	_desk_join(d)
	o.set_record_wanted(true)
	_check(o.record_wanted() and o.rec_indicator.visible and not d.rec.is_recording(), "desktop rec add-on: REC and Stop are there from the tick, during the warm-up")
	o.set_record_wanted(false)
	_addon_frames(d)
	_check(not d.rec.is_recording() and not d.rec.consented() and not o.rec_indicator.visible, "desktop rec add-on: Stop during the warm-up means nothing is recorded")
	o.set_record_wanted(true)
	_addon_frames(d)
	_check(d.rec.is_recording() and o.record_wanted() and o.rec_indicator.visible, "desktop rec add-on: after the warm-up the game is recorded")
	_addon_segment(d)
	_check(d.transport.sent.size() == 1 and d.transport.sent[0].url.begins_with(CallScreen.HUB_URL + "/calls/screen/ABC234?player=Sam&"), "desktop rec add-on: the segment goes to the confirmed call's code")
	o._open_modal()
	d.transport.respond(410)
	d.rec.tick()
	_check(d.screen.is_blocked() and not d.rec.is_recording() and not o.record_wanted() and not o.rec_indicator.visible, "desktop rec add-on: a 410 stops, unticks and blocks")
	_check(o._call_record_box.disabled and o._call_record_text.text == CallScreen.TEXT_ENDED, "desktop rec add-on: ...the box says the call ended")
	o.set_record_wanted(true)
	_check(not o.record_wanted() and not d.rec.consented(), "desktop rec add-on: ...and cannot be ticked again in that call")
	o._close_modal()
	d.link.leave(_call_small_state())
	_desk_join(d)
	o.set_record_wanted(true)
	_check(not d.screen.is_blocked() and d.rec.is_recording(), "desktop rec add-on: a new call records")
	# The call ends with an upload in flight, which is then answered 410.
	_addon_segment(d)
	d.link.leave(_call_small_state())
	d.rec.tick()   # the stopped video has no last segment to add to the count
	o._process(0.0)
	_check(not d.rec.consented() and o.upload_note.visible and o.upload_note_label.text == "uploading, 1 left", "desktop rec add-on: leaving stops the video and counts what is left", o.upload_note_label.text)
	o.last_call_status = ""
	d.transport.respond(410)
	d.rec.tick()
	o._process(0.0)
	_check(o.last_call_status == CallScreen.TEXT_ENDED and not d.screen.is_blocked() and not o.upload_note.visible, "desktop rec add-on: a late 410 for the ended call is said but does not block", o.last_call_status)
	_desk_join(d, "XYZ789")
	o.set_record_wanted(true)
	_check(o.record_wanted() and d.rec.is_recording(), "desktop rec add-on: ...and the next call records")
	_addon_free(d)
	# Record to a 507.
	d = _addon_overlay()
	o = d.o
	_desk_join(d)
	o.set_record_wanted(true)
	_addon_frames(d)
	_addon_segment(d)
	d.transport.respond(507)
	d.rec.tick()
	_check(not d.screen.is_blocked() and not d.rec.is_recording() and not o.record_wanted() and not o.rec_indicator.visible, "desktop rec add-on: a 507 stops and unticks without blocking")
	_check(o.last_call_status == CallScreen.TEXT_FULL and d.link.is_confirmed(), "desktop rec add-on: ...says the limit was reached, and the call goes on")
	o.set_record_wanted(true)
	_check(o.record_wanted() and d.rec.is_recording(), "desktop rec add-on: ...and the box can still be ticked")
	_addon_free(d)
	# The library refuses inside the very call that ticks the box.
	d = _addon_overlay()
	o = d.o
	d.native.start_ok = false
	_desk_join(d)
	o._open_modal()
	o.set_record_wanted(true)
	_check(not o.record_wanted() and not o.rec_indicator.visible and d.native.made.size() == 1, "desktop rec add-on: a refusing library unticks once, with no retry", str(d.native.made.size()))
	_check(o._call_record_box.visible and o._call_record_box.disabled and o._call_record_text.text == d.screen.unavailable_text(), "desktop rec add-on: ...the box is left disabled with the desktop wording")
	o._close_modal()
	_addon_free(d)


# --- Geode (#120): a broken stone may leave a glass candy or a common seed ------

# A Board.new() grid with `cell` empty, as it is right after a stone breaks.
func _geode_board(cell: Vector2i) -> Board:
	var b: Board = _stone_board()
	_empty_cell(b, cell)
	return b


func _empty_cell(b: Board, cell: Vector2i) -> void:
	if b.grid[cell.x][cell.y] != null:
		b.grid[cell.x][cell.y].free()
		b.grid[cell.x][cell.y] = null


# The wiring into the break itself (_break_stones) needs a tree for its tween, so
# the geode_* scenarios cover it on the real board.
func _test_geode() -> void:
	RunData.blackout_color = -1
	RunData.permanent_items = []
	RunData.round_stats = {}
	var c := Vector2i(3, 3)

	var item: Dictionary = Items.by_id("geode")
	_check(item.get("category", "") == "permanent" and item.get("effect", "") == "geode"
		and item.get("rarity", "") == "uncommon" and int(item.get("cost", 0)) == 45,
		"geode: an uncommon 45g permanent item, not a joker", str(item))
	_check(RunData.geode_chance() == 0.0, "geode: no chance without the item")
	_check(not item.is_empty() and RunData.apply_purchase(item) and RunData.count_permanent("geode") == 1
		and is_equal_approx(RunData.geode_chance(), 0.30), "geode: one copy drops at 30%")
	RunData.permanent_items = ["geode", "geode"]
	_check(is_equal_approx(RunData.geode_chance(), 0.60), "geode: copies add up")
	RunData.permanent_items = ["geode", "geode", "geode", "geode"]
	_check(is_equal_approx(RunData.geode_chance(), 0.90), "geode: the chance caps at 90%")

	# Without the item nothing drops, even with the test hook forcing the chance.
	RunData.permanent_items = []
	var b: Board = _geode_board(c)
	b.geode_chance_override = 1.0
	b._geode_drop(c)
	_check(b.grid[c.x][c.y] == null and b.seeds.is_empty(), "geode: without the item nothing drops")

	RunData.permanent_items = ["geode"]
	b.geode_kind_override = "glass"
	b._geode_drop(c)
	var t = b.grid[c.x][c.y]
	_check(t != null and (t as Tile).is_glass and not (t as Tile).is_stone and not (t as Tile).is_super
		and b.seeds.is_empty(), "geode: a glass drop puts a glass candy in the cell")
	_check(t != null and (t as Tile).position == b._grid_to_pos(c.x, c.y), "geode: the glass candy sits in the stone's cell")
	_check(int(RunData._stats_cur().get("geode_glass", 0)) == 1, "geode: glass drops are counted")
	_empty_cell(b, c)

	b.geode_kind_override = "seed"
	b._geode_drop(c)
	_check(b.grid[c.x][c.y] == null and b.seeds.has(c) and str(b.seeds[c].rarity) == SeedData.COMMON
		and int(b.seeds[c].timer) == SeedData.timer_for(SeedData.COMMON),
		"geode: a seed drop plants a fresh common seed and leaves the cell to gravity")
	_check(int(RunData._stats_cur().get("geode_seeds", 0)) == 1, "geode: seed drops are counted")
	b.seeds[c] = {"rarity": SeedData.RARE, "timer": 4}
	b._geode_drop(c)
	_check(b.grid[c.x][c.y] != null and (b.grid[c.x][c.y] as Tile).is_glass
		and str(b.seeds[c].rarity) == SeedData.RARE and int(b.seeds[c].timer) == 4,
		"geode: a cell that already holds a seed gets glass and keeps its seed")

	# Mid-round save: the drop is ordinary board state; the test hooks are never saved.
	var other := Vector2i(5, 5)
	_empty_cell(b, other)
	b._geode_drop(other)
	for x in range(Board.GRID_WIDTH):   # a Board.new() grid has no jelly layer yet
		var jelly_col: Array = []
		jelly_col.resize(Board.GRID_HEIGHT)
		jelly_col.fill(0)
		b.jelly_grid.append(jelly_col)
	var data: Dictionary = b.serialize()
	_check(not data.has("geode_chance") and not data.has("geode_kind"), "geode save: the test hooks are never written")
	var rb: Board = Board.new()
	rb.grid = _empty_board_grid()
	rb.deserialize(JSON.parse_string(JSON.stringify(data)))
	_check((rb.grid[c.x][c.y] as Tile).is_glass and rb.seeds.has(c) and rb.seeds.has(other),
		"geode save: the glass candy and the seeds round-trip")
	_check(rb.geode_chance_override < 0.0 and rb.geode_kind_override == "", "geode save: a real save leaves the hooks off")
	rb.deserialize({"grid": [], "jelly": [], "geode_chance": 1.0, "geode_kind": "seed"})
	_check(rb.geode_chance_override == 1.0 and rb.geode_kind_override == "seed", "geode: scenarios set the hooks through board_state")
	_free_board_tiles(b)
	_free_board_tiles(rb)
	rb.free()

	# The deadlock crumble turns stones into candy. That is not a break: no drop.
	b.grid = _grid([])
	b.seeds.clear()
	b.geode_chance_override = 1.0
	b.geode_kind_override = ""
	b.spawn_stone(Vector2i(2, 2), 1)
	b.spawn_stone(Vector2i(6, 1), 3)
	b._crumble_all_stones()
	_check(b.count_stones() == 0 and b.count_glass() == 0 and b.seeds.is_empty(), "geode: a deadlock crumble drops nothing")

	# Blackout candy takes no effects, so a dropped glass candy is never that color.
	b.geode_kind_override = "glass"
	seed(120)
	var clean: bool = true
	for color in range(Board.NUM_TYPES):
		RunData.blackout_color = color
		for _i in range(40):
			_empty_cell(b, c)
			b._geode_drop(c)
			var g: Tile = b.grid[c.x][c.y] as Tile
			clean = clean and g != null and g.is_glass and g.type != color
	_check(clean, "geode: a glass drop is never the Blackout color")
	RunData.blackout_color = -1

	# The real rolls: about 30% of breaks drop with one copy, both kinds happen.
	b.geode_chance_override = -1.0
	b.geode_kind_override = ""
	seed(121)
	var glass_n: int = 0
	var seed_n: int = 0
	for _i in range(1000):
		_empty_cell(b, c)
		b.seeds.clear()
		b._geode_drop(c)
		if b.grid[c.x][c.y] != null:
			glass_n += 1
		elif b.seeds.has(c):
			seed_n += 1
	_check(glass_n + seed_n > 240 and glass_n + seed_n < 360, "geode: one copy drops about 30% of the time", "%d drops" % (glass_n + seed_n))
	_check(glass_n > 100 and seed_n > 100, "geode: glass and seeds are picked about evenly", "%d glass, %d seeds" % [glass_n, seed_n])

	# Scenario runner keys exist and name the item.
	for n in ["geode_glass_drop", "geode_seed_drop"]:
		_check(Scenarios.by_name(n).get("items", []).has("geode"), "geode: scenario %s owns the item" % n)

	_free_board_tiles(b)
	b.free()


# #472: what each gold trigger, interest, Portfolio and Risk Taker pay, so the shared
# helpers cannot drift. Easy Money x2 and one Greed Token (x1.25) throughout.
func _test_gold_helpers() -> void:
	RunData.start_new_run()
	RunData.permanent_items = ["easy_money", "easy_money", "greed_token"]
	RunData.round_number = 3
	var b: Board = Board.new()
	b.grid = _grid(["000"])
	RunData.joker_slots = ["magpie"]
	for row in [["gold_vein", 0, 65], ["gold_cube", 0, 40], ["magpie", 0, 10], ["jackpot", 0, 77],
			["interest_spike", 0, 2], ["interest_spike", 100, 27], ["interest_spike", 1000, 65]]:
		RunData.gold = row[1]
		b._dispatch_super_effect(row[0], b.grid[0][0], Vector2i(0, 0), Board._new_wave())
		_check(RunData.gold - int(row[1]) == int(row[2]), "gold helpers: %s at %dg pays %d" % row, "got %d" % (RunData.gold - int(row[1])))
	for row in [[Vouchers.VOUCHER_COMPOUND_INTEREST, 40, 15], [Vouchers.VOUCHER_RAISED_INTEREST_CAP, 1000, 127]]:
		RunData.purchased_vouchers = [row[0]]
		RunData.gold = row[1]
		b._dispatch_super_effect("interest_spike", b.grid[0][0], Vector2i(0, 0), Board._new_wave())
		_check(RunData.gold - int(row[1]) == int(row[2]), "gold helpers: interest with %s at %dg pays %d" % row, "got %d" % (RunData.gold - int(row[1])))
	RunData.purchased_vouchers = []
	RunData.joker_slots = ["penny"]
	RunData.gold = 0
	b._apply_on_match_per_group({"penny": true}, {"cells": [Vector2i(0, 0)]}, Board._new_wave())
	_check(RunData.gold == 3, "gold helpers: penny pays 3", "got %d" % RunData.gold)
	# Portfolio: a tenth of what the other jokers sell for, itself left out.
	RunData.joker_slots = ["portfolio", "stonks", "stonks"]
	RunData.stonks_value = 30
	var wave: Dictionary = Board._new_wave()
	b._apply_on_match_per_group({"portfolio": true}, {"cells": [Vector2i(0, 0)]}, wave)
	_check(int(wave.bonus_chips) == 6, "gold helpers: portfolio adds 6 chips for 60g of other jokers", "got %s" % str(wave.bonus_chips))
	_check(b._on_match_would_fire("portfolio", [], wave), "gold helpers: portfolio would fire at 60g")
	RunData.joker_slots = ["portfolio", "stonks"]
	RunData.stonks_value = 0
	_check(not b._on_match_would_fire("portfolio", [], wave), "gold helpers: portfolio would not fire at 5g")
	# Swaps left after this swap: only a swap's own cascade takes one off.
	RunData.moves_remaining = 4
	_check(not b._on_match_would_fire("risk_taker", [], wave), "gold helpers: risk taker waits at 4 swaps outside a swap")
	b._swap_in_progress = true
	_check(b._on_match_would_fire("risk_taker", [], wave), "gold helpers: risk taker fires at 4 swaps during a swap")
	_free_board_tiles(b)
	b.free()
	RunData.start_new_run()


# --- Gold Seam (#119): broken stones may pay gold ---------------------------------

# The wiring into the break itself (_break_stones) needs a tree for its tween, so
# the gold_seam_* scenario covers it on the real board.
func _test_gold_seam() -> void:
	RunData.permanent_items = []
	RunData.round_stats = {}
	RunData.gold = 0

	var item: Dictionary = Items.by_id("gold_seam")
	_check(item.get("category", "") == "permanent" and item.get("effect", "") == "gold_seam"
		and item.get("rarity", "") == "uncommon" and int(item.get("cost", 0)) == 45,
		"gold seam: an uncommon 45g permanent item, not a joker", str(item))
	_check(RunData.GOLD_SEAM_CHANCE == 0.25 and RunData.GOLD_SEAM_GOLD == 2, "gold seam: 1 in 4 for 2 gold")

	_check(not item.is_empty() and RunData.apply_purchase(item) and RunData.count_permanent("gold_seam") == 1, "gold seam: buying it adds a copy")
	RunData.permanent_items = []
	var b: Board = _stone_board()
	b.stone_gold_chance_override = 1.0
	b._stone_gold(3)
	_check(RunData.gold == 0 and int(RunData._stats_cur().get("stone_gold", 0)) == 0, "gold seam: without the item nothing pays")

	RunData.permanent_items = ["gold_seam"]
	b._stone_gold(3)
	_check(RunData.gold == 6 and int(RunData._stats_cur().get("stone_gold", 0)) == 6, "gold seam: a sure roll pays 2 gold per stone, counted")
	RunData.permanent_items = ["gold_seam", "gold_seam"]
	RunData.gold = 0
	b._stone_gold(3)
	_check(RunData.gold == 12, "gold seam: every copy rolls again, so copies stack")
	RunData.gold = 0
	b.stone_gold_chance_override = 0.0
	b._stone_gold(5)
	_check(RunData.gold == 0, "gold seam: a roll that misses pays nothing")
	b._stone_gold(0)
	_check(RunData.gold == 0, "gold seam: no stones, no roll")

	# The pay site multiplies by the gold gain multiplier (Greed Token: x1.25 per copy).
	RunData.permanent_items = ["gold_seam", "greed_token"]
	b.stone_gold_chance_override = 1.0
	b._stone_gold(2)
	_check(RunData.gold == 5, "gold seam: the pay is multiplied by the gold gain multiplier", str(RunData.gold))
	RunData.gold = 0
	b._stone_gold(1)
	_check(RunData.gold == 2, "gold seam: the multiplied pay rounds down (2 x 1.25 = 2)", str(RunData.gold))

	# The real roll: about 1 in 4 per stone per copy.
	RunData.permanent_items = ["gold_seam"]
	RunData.gold = 0
	b.stone_gold_chance_override = -1.0
	seed(119)
	for _i in range(1000):
		b._stone_gold(1)
	var hits: int = RunData.gold / RunData.GOLD_SEAM_GOLD
	_check(hits > 200 and hits < 300, "gold seam: one copy pays on about 25% of stones", "%d hits" % hits)

	# The deadlock crumble turns stones into candy. That is not a break: no roll.
	b.grid = _grid([])
	b.stone_gold_chance_override = 1.0
	b.spawn_stone(Vector2i(2, 2), 1)
	b.spawn_stone(Vector2i(6, 1), 3)
	RunData.gold = 0
	b._crumble_all_stones()
	_check(RunData.gold == 0, "gold seam: a deadlock crumble pays nothing")

	# Save: the test hook is never written, and scenarios set it through board_state.
	for x in range(Board.GRID_WIDTH):   # a Board.new() grid has no jelly layer yet
		var jelly_col: Array = []
		jelly_col.resize(Board.GRID_HEIGHT)
		jelly_col.fill(0)
		b.jelly_grid.append(jelly_col)
	_check(not b.serialize().has("stone_gold_chance"), "gold seam save: the test hook is never written")
	var rb: Board = Board.new()
	rb.grid = _empty_board_grid()
	rb.deserialize({"grid": [], "jelly": [], "stone_gold_chance": 1.0})
	_check(rb.stone_gold_chance_override == 1.0, "gold seam: scenarios set the hook through board_state")
	rb.deserialize({"grid": [], "jelly": []})
	_check(rb.stone_gold_chance_override < 0.0, "gold seam save: a real save leaves the hook off")
	_check(Scenarios.by_name("gold_seam_pay").get("items", []).has("gold_seam"), "gold seam: the scenario owns the item")
	rb.free()

	_free_board_tiles(b)
	b.free()


# --- Virus (#153) ------------------------------------------------------------

# A Virus is a plain candy with spikes. Its color is fixed: giving it another one
# makes it an ordinary candy again.
func _test_virus_tile() -> void:
	RunData.blackout_color = -1
	var t: Tile = Tile.new()
	_tiles.append(t)
	_check(not t.is_virus, "virus: tiles start without it")
	t.set_type(2)
	t.set_virus(true)
	_check(t.is_virus and not Board._is_unswappable(t), "virus: a Virus can still be swapped")
	var g: Array = _grid(["000"])
	(g[1][0] as Tile).set_virus(true)
	_check(BoardMatcher.find_all_matches(g).size() == 3, "virus: a Virus matches like its color")
	t.set_type(2)
	_check(t.is_virus, "virus: the same color again leaves it a Virus")
	t.set_type(4)
	_check(not t.is_virus, "virus: another color ends it")
	var ends: Dictionary = {
		"super": func(x: Tile) -> void: x.mark_super("4", []),
		"wildcard": func(x: Tile) -> void: x.set_wildcard(true),
		"stone": func(x: Tile) -> void: x.set_stone(true, 1),
		"bomb": func(x: Tile) -> void: x.set_bomb(true, 5),
		"cotton candy": func(x: Tile) -> void: x.set_cotton_candy(true),
	}
	for kind in ends.keys():
		var d: Tile = Tile.new()
		_tiles.append(d)
		d.set_virus(true)
		(ends[kind] as Callable).call(d)
		_check(not d.is_virus, "virus: becoming a %s ends it" % kind)
		d.set_virus(true)
		_check(not d.is_virus, "virus: a %s cannot become one" % kind)
	var glass: Tile = Tile.new()
	_tiles.append(glass)
	glass.set_glass(true)
	glass.set_virus(true)
	_check(glass.is_glass and not glass.is_virus, "virus: a glass candy cannot become one")
	glass.set_glass(false)
	glass.set_virus(true)
	glass.set_glass(true)
	_check(glass.is_virus and not glass.is_glass, "virus: a Virus takes no glass shell")
	glass.set_freeze(3)
	glass.set_charged(true)
	glass.set_shiny(true)
	_check(glass.is_virus and glass.is_frozen() and glass.is_charged and glass.is_shiny, "virus: a Virus can be frozen, charged and shiny")

	# Everything that picks a bare candy passes over it: Paint and Color Starter,
	# new glass, supers.
	var b: Board = Board.new()
	b.grid = _grid([])
	var v := Vector2i(1, 0)
	(b.grid[v.x][v.y] as Tile).set_virus(true)
	var color: int = (b.grid[v.x][v.y] as Tile).type
	_check(not b._paint_eligible_cells((color + 1) % 6).has(v) and not b._free_candy_cells().has(v) and not b.spawn_glass(v),
		"virus: Paint, new supers and new glass pass over it")
	(b.grid[0][1] as Tile).set_virus(true)
	RunData.color_starter_copies.fill(1)
	b.upgrade_chance_override = 1.0
	var near: Array = [(b.grid[1][0] as Tile).type, (b.grid[0][1] as Tile).type]
	b._color_starter_repaint([Vector2i(0, 0)], {})
	_check([(b.grid[1][0] as Tile).type, (b.grid[0][1] as Tile).type] == near
		and (b.grid[1][0] as Tile).is_virus and (b.grid[0][1] as Tile).is_virus, "virus: Color Starter never repaints one")
	RunData.color_starter_copies.fill(0)

	# A shuffle can give it another color (it ends) or the same one (it stays).
	seed(153)
	var tiles: Array = []
	var first: Dictionary = {}
	for x in range(8):
		for y in range(8):
			var tile: Tile = b.grid[x][y]
			tiles.append(tile)
			tile.set_virus(true)
			first[tile] = tile.type
	b._shuffle_types(tiles)
	var left: Array = tiles.filter(func(x: Tile) -> bool: return x.is_virus)
	_check(left.size() < 64 and left.all(func(x: Tile) -> bool: return x.type == first[x]),
		"virus: after a shuffle every Virus left still has its first color", "%d left" % left.size())
	_free_board_tiles(b)
	b.free()
	_test_virus_save()


func _test_virus_save() -> void:
	var a: Board = Board.new()
	a.grid = _empty_board_grid()
	a.deserialize(Scenarios.board_data({}))
	(a.grid[2][3] as Tile).set_virus(true)
	var color: int = (a.grid[2][3] as Tile).type
	var saved: Dictionary = JSON.parse_string(JSON.stringify(a.serialize()))
	_check(saved.grid[2][3].get("vi", false) == true and not (saved.grid[2][4] as Dictionary).has("vi"), "virus: only a Virus is saved as one")
	var b: Board = Board.new()
	b.grid = _empty_board_grid()
	b.deserialize(saved)
	_check((b.grid[2][3] as Tile).is_virus and (b.grid[2][3] as Tile).type == color, "virus: it survives save and load with its color")
	_check(not (b.grid[2][4] as Tile).is_virus, "virus: a cell without the key loads as a plain candy")
	var refused: Array = [{"su": true, "st": "4"}, {"wc": true}, {"sn": 2, "sm": 2}, {"bm": true, "bt": 4}, {"cc": true}, {"gl": true}]
	var col: Array = []
	for extra in refused:
		var cell: Dictionary = {"t": 1, "vi": true}
		cell.merge(extra)
		col.append(cell)
	b.deserialize(JSON.parse_string(JSON.stringify({"grid": [col]})))
	var kinds: Array = []
	for y in range(refused.size()):
		var tile: Tile = b.grid[0][y]
		_check(not tile.is_virus, "virus: bad save data is refused on %s" % str(refused[y].keys()[0]))
		kinds.append([tile.is_super, tile.is_wildcard, tile.is_stone, tile.is_bomb, tile.is_cotton_candy, tile.is_glass][y])   # the order of `refused`
	_check(not kinds.has(false), "virus: the refused cell still loads as what it is", str(kinds))
	_free_board_tiles(a)
	_free_board_tiles(b)
	a.free()
	b.free()


# How many Viruses are on the board; they are cured, ready for the next batch.
func _take_viruses(b: Board) -> Array:
	var cells: Array = []
	for x in range(8):
		for y in range(8):
			var t: Tile = b.grid[x][y]
			if t != null and t.is_virus:
				cells.append(Vector2i(x, y))
				t.set_virus(false)
	return cells


# A match group can leave a Virus on a random plain candy, with a generator of its own.
func _test_virus_appears() -> void:
	RunData.blackout_color = -1
	RunData.round_stats = {}
	_check(_viruses_shipped, "virus: every match can leave one, with nothing owned")
	Board.viruses_on = true
	var b: Board = Board.new()
	b.grid = _grid([])
	var waves: Array = [0]
	b.virus_appeared.connect(func() -> void: waves[0] += 1)
	b._virus_rng.seed = 153
	var hit: int = 0
	for _batch in range(100):
		b._roll_viruses(range(40))
		hit += _take_viruses(b).size()
	_check(Board.VIRUS_CHANCE == 0.05 and hit >= 170 and hit <= 230, "virus: about 5% of 4000 match groups leave one", "%d" % hit)
	waves[0] = 0
	RunData.round_stats = {}
	b.virus_chance_override = 1.0
	b._roll_viruses(range(3))
	_check(_take_viruses(b).size() == 3 and int(RunData.round_stats.cur.viruses) == 3 and waves[0] == 1,
		"virus: at chance 1 three groups make three, announced once for the wave")
	b._roll_viruses([])
	b.virus_chance_override = 0.0
	b._roll_viruses(range(50))
	Board.viruses_on = false
	b.virus_chance_override = -1.0
	b._roll_viruses(range(400))
	_check(_take_viruses(b).is_empty() and waves[0] == 1, "virus: none with no match, at chance 0 or with Viruses off")
	b.virus_chance_override = 1.0
	b._roll_viruses(range(1))
	_check(_take_viruses(b).size() == 1, "virus: a forced chance wins over Viruses off")

	seed(153)
	var next: int = randi()
	seed(153)
	b._roll_viruses(range(5))
	_check(randi() == next, "virus: appearing draws nothing from the game's random numbers")
	_take_viruses(b)

	# Only a plain candy: every other cell holds something it passes over.
	RunData.blackout_color = 5
	var others: Array = [
		func(t: Tile) -> void: t.mark_super("4", []),
		func(t: Tile) -> void: t.set_wildcard(true),
		func(t: Tile) -> void: t.set_bomb(true, 4),
		func(t: Tile) -> void: t.set_cotton_candy(true),
		func(t: Tile) -> void: t.set_stone(true, 1),
		func(t: Tile) -> void: t.set_glass(true),
		func(t: Tile) -> void: t.set_type(5),
	]
	for x in range(8):
		for y in range(8):
			var t: Tile = b.grid[x][y]
			t.set_type(1)
			(others[(x + y * 8) % others.size()] as Callable).call(t)
	var plain := Vector2i(4, 6)
	(b.grid[plain.x][plain.y] as Tile).free()
	b.grid[plain.x][plain.y] = Tile.new()
	var picked: Array = []
	for _i in range(5):
		b._roll_viruses(range(1))
		picked.append_array(_take_viruses(b))
	_check(picked.size() == 5 and picked.count(plain) == 5, "virus: it lands on a plain candy only", str(picked))
	(b.grid[plain.x][plain.y] as Tile).set_stone(true, 1)
	RunData.round_stats = {}
	b._roll_viruses(range(2))
	_check(_take_viruses(b).is_empty() and int(RunData.round_stats.get("cur", {}).get("viruses", 0)) == 0,
		"virus: with no plain candy nothing happens")
	_free_board_tiles(b)
	b.free()


# Pops `cells` as a match, an item or a blast does. No frame runs for the pop tween
# here, so the popped tiles are freed by hand.
func _virus_pop(b: Board, cells: Array, keep: Dictionary = {}) -> void:
	var gone: Array = []
	for c in cells:
		if not keep.has(c) and b.grid[c.x][c.y] != null:
			gone.append(b.grid[c.x][c.y])
	b._pop_matches(cells, keep)
	for t in gone:
		(t as Tile).free()


# A full board of colors 3 to 5 with a Virus of each given color.
func _virus_board(viruses: Dictionary) -> Board:
	var b: Board = Board.new()
	b.grid = _grid([])
	b.jelly_grid = []
	for x in range(8):
		var col: Array = []
		col.resize(8)
		col.fill(0)
		b.jelly_grid.append(col)
	for c in viruses:
		(b.grid[c.x][c.y] as Tile).set_type(int(viruses[c]))
		(b.grid[c.x][c.y] as Tile).set_virus(true)
	return b


func _virus_colors(b: Board, cells: Array) -> Array:
	return cells.map(func(c: Vector2i) -> int: return (b.grid[c.x][c.y] as Tile).type)


func _virus_done(b: Board) -> void:
	_free_board_tiles(b)
	b.free()


# When a Virus pops, the candies up, down, left and right of it take its color.
func _test_virus_spreads() -> void:
	RunData.blackout_color = -1
	RunData.round_stats = {}
	var v := Vector2i(3, 3)
	var beside: Array = [Vector2i(3, 2), Vector2i(3, 4), Vector2i(2, 3), Vector2i(4, 3)]
	var diagonal: Array = [Vector2i(2, 2), Vector2i(4, 4), Vector2i(2, 4), Vector2i(4, 2)]
	var b: Board = _virus_board({v: 0})
	(b.grid[3][2] as Tile).set_shiny(true)
	(b.grid[3][2] as Tile).set_charged(true)
	(b.grid[3][4] as Tile).set_freeze(3)
	b.jelly_grid[2][3] = 2
	b.seeds[Vector2i(2, 3)] = {"rarity": "common", "timer": 3}
	var across: Array = _virus_colors(b, diagonal)
	var scored: Array = [0]
	b.tiles_scored.connect(func(_counts: Dictionary) -> void: scored[0] += 1)
	seed(153)
	var next: int = randi()
	seed(153)
	_virus_pop(b, [v])
	_check(randi() == next, "virus: spreading draws nothing from the game's random numbers")
	_check(b.grid[v.x][v.y] == null and _virus_colors(b, beside) == [0, 0, 0, 0], "virus: the four candies next to it take its color")
	_check(_virus_colors(b, diagonal) == across, "virus: the diagonals do not change")
	var shiny: Tile = b.grid[3][2]
	_check(shiny.is_shiny and shiny.is_charged and (b.grid[3][4] as Tile).freeze_left == 3 and b.jelly_grid[2][3] == 2
		and b.seeds.has(Vector2i(2, 3)) and not shiny.is_virus, "virus: a recolored candy keeps its shine, charge, freeze, jelly and seed")
	_check(int(RunData.round_stats.cur.virus_recolors) == 4, "virus: each recolor is counted", str(RunData.round_stats.cur.virus_recolors))
	_check(scored[0] == 0 and b.score == 0 and b._count_colors([Vector2i(4, 3)]) == {0: 1}, "virus: a recolor gives no credit, the candy counts in its new color")
	_virus_done(b)

	# What Paint skips is skipped, and so is another Virus.
	RunData.blackout_color = 2
	var kinds: Array = [
		func(t: Tile) -> void: t.mark_super("4", []),
		func(t: Tile) -> void: t.set_wildcard(true),
		func(t: Tile) -> void: t.set_bomb(true, 4),
		func(t: Tile) -> void: t.set_cotton_candy(true),
		func(t: Tile) -> void: t.set_stone(true, 1),
		func(t: Tile) -> void: t.set_glass(true),
		func(t: Tile) -> void: t.set_type(2),
		func(t: Tile) -> void: t.set_virus(true),
	]
	b = _virus_board({Vector2i(1, 1): 0, Vector2i(5, 5): 0})
	var skipped: Array = []
	for i in range(kinds.size()):
		var at: Vector2i = (Vector2i(1, 1) if i < 4 else Vector2i(5, 5)) + [Vector2i.UP, Vector2i.DOWN, Vector2i.LEFT, Vector2i.RIGHT][i % 4]
		(kinds[i] as Callable).call(b.grid[at.x][at.y])
		skipped.append(at)
	var before: Array = _virus_colors(b, skipped)
	RunData.round_stats = {}
	_virus_pop(b, [Vector2i(1, 1), Vector2i(5, 5)])
	_check(_virus_colors(b, skipped) == before and int(RunData.round_stats.get("cur", {}).get("virus_recolors", 0)) == 0,
		"virus: supers, wildcards, bombs, cotton candy, stones, glass, Blackout candy and Viruses are skipped",
		"%s, was %s" % [_virus_colors(b, skipped), before])
	_virus_done(b)
	b = _virus_board({Vector2i(3, 3): 2})   # the Blackout color spreads nothing
	before = _virus_colors(b, beside)
	_virus_pop(b, [v])
	_check(_virus_colors(b, beside) == before, "virus: nothing is turned into the Blackout color")
	_virus_done(b)
	RunData.blackout_color = -1

	RunData.round_stats = {}
	b = _virus_board({Vector2i(0, 0): 1})
	_virus_pop(b, [Vector2i(0, 0)])
	_check(_virus_colors(b, [Vector2i(1, 0), Vector2i(0, 1)]) == [1, 1] and int(RunData.round_stats.cur.virus_recolors) == 2,
		"virus: in a corner it reaches the two candies there are")
	_virus_done(b)
	RunData.round_stats = {}
	b = _virus_board({Vector2i(2, 3): 0, Vector2i(4, 3): 1})
	_virus_pop(b, [Vector2i(2, 3), Vector2i(4, 3)])
	_check((b.grid[3][3] as Tile).type == 0 and int(RunData.round_stats.cur.virus_recolors) == 7,
		"virus: two Viruses recolor a shared neighbour once", str(RunData.round_stats.cur.virus_recolors))
	_virus_done(b)

	# One used up by making a super is not popped, spreads all the same, and only once.
	RunData.round_stats = {}
	b = _virus_board({v: 0})
	var keep: Dictionary = {v: true, Vector2i(4, 3): true}
	var held: int = (b.grid[4][3] as Tile).type
	_virus_pop(b, [v, Vector2i(4, 3)], keep)
	_check(b.grid[v.x][v.y] != null and not (b.grid[v.x][v.y] as Tile).is_virus and _virus_colors(b, beside.slice(0, 3)) == [0, 0, 0]
		and (b.grid[4][3] as Tile).type == held, "virus: used up by a super it still spreads, but not onto what the match leaves")
	(b.grid[3][2] as Tile).set_type(5)
	_virus_pop(b, [v])
	_check((b.grid[3][2] as Tile).type == 5 and int(RunData.round_stats.cur.virus_recolors) == 3, "virus: it spreads once")
	_virus_done(b)

	# Another joker's recolor ends it, and so it pops as an ordinary candy.
	b = _virus_board({v: 0})
	b._apply_transmute_now(0, 1)
	_check(not (b.grid[v.x][v.y] as Tile).is_virus, "virus: a Transmute ends it")
	_virus_done(b)

	# A bomb blast's cleanup re-rolls plain candies before it takes a Virus.
	seed(153)
	b = _virus_board({Vector2i(1, 0): 0})
	(b.grid[0][0] as Tile).set_type(0)
	(b.grid[2][0] as Tile).set_type(0)
	b._break_blast_matches()
	_check(BoardMatcher.find_all_matches(b.grid).is_empty() and (b.grid[1][0] as Tile).is_virus and (b.grid[1][0] as Tile).type == 0,
		"virus: the cleanup after a blast leaves it")
	_virus_done(b)
	RunData.round_stats = {}


# --- Glass (#122) ------------------------------------------------------------

func _all_neighbours_plain(c: Vector2i) -> bool:
	return c.x >= 0 and c.x < 8 and c.y >= 0 and c.y < 8


func _is_neighbour8(a: Vector2i, b: Vector2i) -> bool:
	return a != b and absi(a.x - b.x) <= 1 and absi(a.y - b.y) <= 1


func _test_glass() -> void:
	RunData.blackout_color = -1
	RunData.round_stats = {}
	RunData.first_strike_used = false
	RunData.sugar_rush_charges = 0
	RunData.joker_slots = []
	RunData.upgrade_counts = {}
	_test_glass_tile()
	_test_glass_resolve()
	_test_glass_board()
	_test_glass_save()


# The shell on a Tile: a candy still matches and swaps; anything that stops being a
# plain candy drops the shell.
func _test_glass_tile() -> void:
	var t: Tile = Tile.new()
	_tiles.append(t)
	_check(not t.is_glass, "glass: tiles start without a shell")
	t.set_glass(true)
	_check(t.is_glass and not Board._is_unswappable(t), "glass: a glass candy can still be swapped")
	var g: Array = _grid(["000"])
	(g[1][0] as Tile).set_glass(true)
	_check(BoardMatcher.find_all_matches(g).size() == 3, "glass: a glass candy matches like the candy inside")
	var drops: Dictionary = {
		"stone": func(x: Tile) -> void: x.set_stone(true, 1),
		"bomb": func(x: Tile) -> void: x.set_bomb(true, 5),
		"cotton candy": func(x: Tile) -> void: x.set_cotton_candy(true),
		"super": func(x: Tile) -> void: x.mark_super("4", []),
		"wildcard": func(x: Tile) -> void: x.set_wildcard(true),
	}
	for kind in drops.keys():
		var d: Tile = Tile.new()
		_tiles.append(d)
		d.set_glass(true)
		(drops[kind] as Callable).call(d)
		_check(not d.is_glass, "glass: becoming a %s drops the shell" % kind)


# The pure shard and chain resolver.
func _test_glass_resolve() -> void:
	_check(Glass.SHATTERS_PER_MOVE == 10 and Glass.SHARDS_MIN == 1 and Glass.SHARDS_MAX == 3 and Glass.SCORE_MULT == 2.0,
		"glass: 10 shatters per move, 1 to 3 shards, x2 score")
	var rolls_ok: bool = true
	var seen_rolls: Dictionary = {}
	seed(5)
	for _i in range(200):
		var n: int = Glass.roll_shards()
		seen_rolls[n] = true
		rolls_ok = rolls_ok and n >= 1 and n <= 3
	_check(rolls_ok and seen_rolls.size() == 3, "glass: the shard roll covers 1, 2 and 3 and nothing else")
	var never: Callable = func(_c: Vector2i) -> bool: return false
	var three: Callable = func() -> int: return 3
	var origin := Vector2i(3, 3)
	var res: Dictionary = Glass.resolve([origin], _all_neighbours_plain, never, 10, three)
	var ok: bool = res.shattered == [origin] and res.hits.size() == 3 and res.paths.size() == 3
	var distinct: Dictionary = {}
	for h in res.hits:
		distinct[h] = true
		ok = ok and _is_neighbour8(origin, h)
	_check(ok and distinct.size() == 3, "glass: one shatter throws its shards at distinct neighbours", str(res))
	# Diagonals are neighbours: over many seeds a shard reaches one.
	var diagonal: bool = false
	for sd in range(1, 21):
		seed(sd)
		for h in Glass.resolve([origin], _all_neighbours_plain, never, 10, three).hits:
			diagonal = diagonal or (h.x != origin.x and h.y != origin.y)
	_check(diagonal, "glass: shards reach diagonal neighbours")
	_check(Glass.resolve([Vector2i(0, 0)], _all_neighbours_plain, never, 10, func() -> int: return 9).hits.size() == 3,
		"glass: a corner shatter has only its 3 neighbours to hit")
	var none: Dictionary = Glass.resolve([origin], never, never, 10, three)
	_check(none.shattered == [origin] and none.hits.is_empty(), "glass: a shell with no target still shatters")
	# Chains: every candy glass stops at the cap, whatever the seed.
	var capped: bool = true
	for sd in range(1, 31):
		seed(sd)
		var all_glass: Dictionary = Glass.resolve([origin], _all_neighbours_plain, _all_neighbours_plain, 10, three)
		var shells: Dictionary = {origin: true}
		for h in all_glass.hits:
			shells[h] = true
		# Every shell a shard breaks is one of the 10: none is broken past the cap.
		capped = capped and all_glass.shattered.size() == 10 and shells.size() == 10
	_check(capped, "glass: a chain stops at 10 shatters and no shard breaks an 11th shell")
	var line: Array = []
	for x in range(8):
		line.append(Vector2i(x, 0))
		line.append(Vector2i(x, 7))
	var over: Dictionary = Glass.resolve(line, _all_neighbours_plain, _all_neighbours_plain, 10,
		func() -> int: return 1)
	var over_glass: int = 0
	for h in over.hits:
		if not line.has(h):
			over_glass += 1
	_check(over.shattered.size() == 10 and over.shattered == line.slice(0, 10) and over_glass == 0,
		"glass: with more matched shells than the cap, only the first 10 throw shards and no new shell is targeted")
	var spent: Dictionary = Glass.resolve([origin], _all_neighbours_plain, never, 0, three)
	_check(spent.shattered.is_empty() and spent.hits.is_empty(), "glass: nothing is thrown once the cap is spent")


# Board side on a Board.new() grid: placement, targets, the wave step, scoring.
func _test_glass_board() -> void:
	var b: Board = _stone_board()
	(b.grid[0][0] as Tile).mark_super("4", [])
	(b.grid[1][0] as Tile).set_bomb(true, 5)
	(b.grid[2][0] as Tile).set_cotton_candy(true)
	(b.grid[3][0] as Tile).set_wildcard(true)
	b.spawn_stone(Vector2i(4, 0), 2)
	_check(b.spawn_glass(Vector2i(4, 4)) and (b.grid[4][4] as Tile).is_glass, "glass: spawn_glass wraps a plain candy")
	var refused: bool = true
	for c in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0), Vector2i(4, 0), Vector2i(4, 4), Vector2i(-1, 0)]:
		refused = refused and not b.spawn_glass(c)
	_check(refused and b.count_glass() == 1, "glass: spawn_glass refuses supers, bombs, cotton candy, wildcards, stones, glass and off board")
	# Shard targets.
	var blocked: Dictionary = {Vector2i(6, 6): true}
	_check(b._is_shard_target(Vector2i(5, 5), blocked) and b._is_shard_target(Vector2i(4, 4), blocked)
		and b._is_shard_target(Vector2i(4, 0), blocked) and b._is_shard_target(Vector2i(0, 0), blocked)
		and b._is_shard_target(Vector2i(3, 0), blocked), "shard target: candy, glass, stone, super and wildcard")
	_check(not b._is_shard_target(Vector2i(1, 0), blocked) and not b._is_shard_target(Vector2i(2, 0), blocked)
		and not b._is_shard_target(Vector2i(6, 6), blocked) and not b._is_shard_target(Vector2i(8, 0), blocked),
		"shard target: not a bomb, cotton candy, a popping cell or off board")
	_check(not b._is_bolt_target(Vector2i(4, 4), {}), "glass: chain lightning skips a glass candy (Q41)")
	# Blackout candy takes no effects.
	RunData.blackout_color = (b.grid[5][2] as Tile).type
	_check(not b.spawn_glass(Vector2i(5, 2)) and not b._is_shard_target(Vector2i(5, 2), {}),
		"glass: Blackout candy takes no shell and is immune to shards above the zone")
	(b.grid[4][4] as Tile).type = RunData.blackout_color
	b.strip_blackout_effects()
	_check(not (b.grid[4][4] as Tile).is_glass, "glass: a fresh Blackout round strips shells from the blacked-out color")
	RunData.blackout_color = -1
	_free_board_tiles(b)

	# A deadlock shuffle re-rolls colors, never to Blackout (#385), so every shell stays.
	b.grid = _grid([])
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			(b.grid[x][y] as Tile).type = x % 2 + 2 * (y % 2)
			(b.grid[x][y] as Tile).set_glass(true)
	_check(not BoardMatcher.has_valid_move(b.grid), "glass: the shuffle test board starts deadlocked")
	RunData.blackout_color = 5
	seed(122)
	b._resolve_deadlock()
	var blacked: int = 0
	var shells: int = 0
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			var shuffled: Tile = b.grid[x][y] as Tile
			if shuffled.type == RunData.blackout_color:
				blacked += 1
			shells += 1 if shuffled.is_glass else 0
	_check(blacked == 0 and shells == 64, "glass: a deadlock shuffle keeps every shell and makes no Blackout candy",
		"%d blacked, %d shells" % [blacked, shells])
	RunData.blackout_color = -1
	_free_board_tiles(b)

	# x2 per tile, stacking with Sweet Spot.
	b.grid = _grid([])
	var plain: int = b._score_wave([Vector2i(0, 0)], _lightning_wave())
	b.spawn_glass(Vector2i(0, 0))
	_check(plain == 10 and b._score_wave([Vector2i(0, 0)], _lightning_wave()) == 20, "glass: a glass candy scores x2")
	_check(b._score_wave([Vector2i(0, 0), Vector2i(1, 0)], _lightning_wave()) == 30, "glass: only the glass tile is doubled")
	_free_board_tiles(b)

	# The wave step: a matched shell throws shards into extra_destroys.
	b.grid = _grid([])
	b.spawn_glass(Vector2i(3, 3))
	var matches: Array = [Vector2i(2, 3), Vector2i(3, 3), Vector2i(4, 3)]
	var wave: Dictionary = _lightning_wave()
	b._glass_budget = Glass.SHATTERS_PER_MOVE
	RunData.round_stats = {}
	seed(3)
	var hits: Array = b._shatter_glass(matches, wave)
	var ok: bool = hits.size() >= 1 and hits.size() <= 3
	for h in hits:
		ok = ok and wave.extra_destroys.has(h) and not matches.has(h) and _is_neighbour8(Vector2i(3, 3), h)
	_check(ok and wave.extra_destroys.size() == hits.size(), "glass wave: shard pops join extra_destroys and skip matched cells", str(hits))
	_check(b._glass_budget == 9 and int(RunData._stats_cur().get("shatters", 0)) == 1
		and int(RunData._stats_cur().get("shard_pops", 0)) == hits.size(), "glass wave: spends one of the 10 and counts the stats")
	_check(wave.get("shard_paths", []).size() == hits.size(), "glass wave: records one path per shard for the overlay")
	_check(b._shatter_glass(matches, wave).is_empty() and b._glass_budget == 9, "glass wave: a shell shatters once")
	_free_board_tiles(b)
	# A recolor can turn a glass candy into Blackout candy: the shell goes.
	b.grid = _grid([])
	b.spawn_glass(Vector2i(1, 1))
	b.spawn_glass(Vector2i(2, 2))
	(b.grid[1][1] as Tile).set_type(0)
	RunData.blackout_color = 0
	b._strip_blackout_glass()
	_check(not (b.grid[1][1] as Tile).is_glass and (b.grid[2][2] as Tile).is_glass,
		"glass: a candy recolored to the Blackout color loses its shell")
	RunData.blackout_color = -1
	_free_board_tiles(b)
	# A blast or super clear breaks a shell; an unscored (Void) destroy throws nothing.
	b.grid = _grid([])
	b.spawn_glass(Vector2i(1, 1))
	b.spawn_glass(Vector2i(6, 6))
	wave = _lightning_wave()
	wave.extra_destroys[Vector2i(1, 1)] = true
	wave.void_destroys[Vector2i(6, 6)] = true
	b._glass_budget = Glass.SHATTERS_PER_MOVE
	b._shatter_glass([], wave)
	_check(b._glass_budget == 9 and wave.shattered.has(Vector2i(1, 1)) and not wave.shattered.has(Vector2i(6, 6)),
		"glass wave: a blasted shell shatters, a Voided one does not")
	_free_board_tiles(b)
	# A shard on a stone is one hit; shard cells peel jelly like matched ones.
	b.grid = _grid([])
	b.spawn_glass(Vector2i(0, 0))
	for c in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 1)]:
		b.spawn_stone(c, 3)
	wave = _lightning_wave()
	b._glass_budget = Glass.SHATTERS_PER_MOVE
	var shard_pops_before: int = int(RunData._stats_cur().get("shard_pops", 0))
	hits = b._shatter_glass([Vector2i(0, 0)], wave)
	_check(int(RunData._stats_cur().get("shard_pops", 0)) == shard_pops_before, "glass wave: a shard on a stone is not counted as a shard pop")
	var cells: Array = hits.duplicate()
	var direct: Array = b._extract_stones(cells)
	_check(cells.is_empty() and direct.size() == hits.size(), "glass wave: a shard on a stone is a hit, not a pop")
	b._hit_stone_cells([Vector2i(0, 0)], direct)
	_check((b.grid[1][0] as Tile).stone_hp == 2, "glass wave: shatter plus shard is still one hit per stone per wave")
	_check(b._layer_cells(hits, wave) == hits, "glass wave: shard cells peel jelly, water seeds and clear cotton candy")
	_free_board_tiles(b)

	# Consumables: shells among the destroyed cells shatter; a fresh budget per use; supers are left alone.
	b.grid = _grid([])
	b.spawn_glass(Vector2i(3, 3))
	for d in Lightning.DIRS8:
		(b.grid[3 + d.x][3 + d.y] as Tile).mark_super("4", [])
	(b.grid[4][4] as Tile).clear_super()
	b._glass_budget = 0
	var used: Dictionary = b._shatter_for_consumable([Vector2i(3, 3)])
	_check(used.cells == [Vector2i(3, 3), Vector2i(4, 4)] and used.stones.is_empty() and b._glass_budget == 9,
		"glass consumable: starts a fresh 10 and shards skip supers it could not set off", str(used))
	_free_board_tiles(b)
	b.grid = _grid([])
	used = b._shatter_for_consumable([Vector2i(3, 3)])
	_check(used.cells == [Vector2i(3, 3)], "glass consumable: no shell, no shards")
	_free_board_tiles(b)
	b.free()


# The shell survives the mid-round save; old saves load as plain candy.
func _test_glass_save() -> void:
	var rb: Board = Board.new()
	rb.grid = _empty_board_grid()
	var cols: Array = []
	for _x in range(Board.GRID_WIDTH):
		var col: Array = []
		for _y in range(Board.GRID_HEIGHT):
			col.append(null)
		cols.append(col)
	cols[0][0] = {"t": 1}
	cols[0][1] = {"t": 2, "gl": true, "ch": true, "sh": true}
	rb.deserialize({"grid": cols, "jelly": []})
	_check((rb.grid[0][1] as Tile).is_glass and (rb.grid[0][1] as Tile).is_charged and (rb.grid[0][1] as Tile).is_shiny
		and not (rb.grid[0][0] as Tile).is_glass, "glass save: the shell loads with the candy; a save without the key has none")
	var data: Dictionary = rb.serialize()
	_check(data.grid[0][1].get("gl", false) == true and not data.grid[0][0].has("gl"), "glass save: gl is written only for glass candies")
	var rb2: Board = Board.new()
	rb2.grid = _empty_board_grid()
	rb2.deserialize(JSON.parse_string(JSON.stringify(data)))
	_check((rb2.grid[0][1] as Tile).is_glass and (rb2.grid[0][1] as Tile).type == 2 and not (rb2.grid[0][0] as Tile).is_glass,
		"glass save: round-trips through JSON")
	# Scenario boards place shells with the `glass` key.
	var sd: Dictionary = Scenarios.board_data({"glass": [Vector2i(2, 3)]})
	_check(sd.grid[2][3].get("gl", false) == true and not sd.grid[0][0].has("gl"), "glass: the scenario `glass` key places shells")
	_free_board_tiles(rb)
	_free_board_tiles(rb2)
	rb.free()
	rb2.free()


# --- Shard Seeker (#125): shards prefer glass, each copy adds a shard ----------------
func _test_shard_seeker() -> void:
	RunData.blackout_color = -1
	RunData.round_stats = {}

	var item: Dictionary = Items.by_id("shard_seeker")
	_check(item.get("category", "") == "permanent" and item.get("effect", "") == "shard_seeker"
		and item.get("rarity", "") == "uncommon" and int(item.get("cost", 0)) == 45,
		"shard seeker: an uncommon 45g permanent item", str(item))

	# Pure core: extra shards come on top of the roll, and may pass SHARDS_MAX.
	var origin := Vector2i(3, 3)
	var never: Callable = func(_c: Vector2i) -> bool: return false
	var one: Callable = func() -> int: return 1
	var three: Callable = func() -> int: return 3
	_check(Glass.resolve([origin], _all_neighbours_plain, never, 10, one, 2).hits.size() == 3,
		"shard seeker: 2 extra shards turn a 1-shard roll into 3 hits")
	_check(Glass.resolve([origin], _all_neighbours_plain, never, 10, three, 2).hits.size() == 5,
		"shard seeker: extra shards pass the usual maximum of 3")
	_check(Glass.resolve([origin], _all_neighbours_plain, never, 10, three, 0).hits.size() == 3
		and Glass.resolve([origin], _all_neighbours_plain, never, 10, three, -4).hits.size() == 3,
		"shard seeker: no extra shards without copies, and a negative count adds none")
	_check(Glass.resolve([Vector2i(0, 0)], _all_neighbours_plain, never, 10, three, 5).hits.size() == 3,
		"shard seeker: extra shards still need distinct cells (a corner has 3 neighbours)")

	# Glass preference: with one glass neighbour a single shard always finds it.
	var glass_cell := Vector2i(4, 4)
	var is_glass: Callable = func(c: Vector2i) -> bool: return c == glass_cell
	var found: bool = true
	var plain_misses: bool = false
	for sd in range(1, 31):
		seed(sd)
		var seeking: Dictionary = Glass.resolve([origin], _all_neighbours_plain, is_glass, 10, one, 0, true)
		found = found and seeking.hits.has(glass_cell)
		seed(sd)
		plain_misses = plain_misses or not Glass.resolve([origin], _all_neighbours_plain, is_glass, 10, one).hits.has(glass_cell)
	_check(found, "shard seeker: a shard always picks the neighbouring glass first")
	_check(plain_misses, "shard seeker: without the item the same shard is random and misses the glass")
	# No glass neighbour (or the cap is spent so glass is no target): any target.
	_check(Glass.resolve([origin], _all_neighbours_plain, never, 10, one, 0, true).hits.size() == 1,
		"shard seeker: with no glass around a shard hits any target")
	# The 10 shatters per move cap holds with extra shards and the preference: every
	# cell is glass, the budget is small, and nothing past it breaks.
	var capped: bool = true
	for sd in range(1, 21):
		seed(sd)
		var all_glass: Dictionary = Glass.resolve([origin], _all_neighbours_plain, _all_neighbours_plain, 3, three, 2, true)
		var broken: Dictionary = {origin: true}
		for h in all_glass.hits:
			broken[h] = true
		var glass_hits: int = all_glass.hits.size()
		capped = capped and all_glass.shattered.size() == 3 and glass_hits >= 2
		# Once the budget is spent a shard may only hit a cell that is not glass: with
		# every cell glass, hits are exactly the shells that were broken (budget 3, so 2
		# beyond the origin) and nothing more.
		capped = capped and glass_hits == 2 and broken.size() == 3
	_check(capped, "shard seeker: extra shards and the preference still stop at the shatter cap")
	var wide: Dictionary = Glass.resolve([origin], _all_neighbours_plain,
		func(c: Vector2i) -> bool: return c.x == 4 and c.y == 4, 1, three, 2, true)
	_check(wide.shattered == [origin] and not wide.hits.has(Vector2i(4, 4)) and wide.hits.size() == 5,
		"shard seeker: with the cap spent shards skip glass and hit other cells")

	# Board wiring: the item's copies feed _shatter_glass.
	var b: Board = _stone_board()
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			if (b.grid[x][y] as Tile).is_glass:
				(b.grid[x][y] as Tile).set_glass(false)
	b.spawn_glass(Vector2i(3, 3))
	b.spawn_glass(Vector2i(4, 4))
	var board_ok: bool = true
	for sd in range(1, 11):
		seed(sd)
		RunData.permanent_items = ["shard_seeker"]
		var wave: Dictionary = _lightning_wave()
		b._glass_budget = Glass.SHATTERS_PER_MOVE
		var hits: Array = b._shatter_glass([Vector2i(3, 3)], wave)
		# The shell next door breaks; the first shatter threw 2 to 4 shards (roll + 1).
		board_ok = board_ok and hits.has(Vector2i(4, 4)) and b._glass_budget == 8
		for c in [Vector2i(3, 3), Vector2i(4, 4)]:
			if not (b.grid[c.x][c.y] as Tile).is_glass:
				b.spawn_glass(c)
	_check(board_ok, "shard seeker: on the board a shard from an owned item breaks the neighbouring shell")
	# Each copy adds a shard: a lone shell next to plain candies throws 1 + copies at least.
	var min_hits: Array = []
	for copies in [0, 1, 2]:
		RunData.permanent_items = []
		for _i in range(copies):
			RunData.permanent_items.append("shard_seeker")
		var least: int = 99
		for sd in range(1, 21):
			seed(sd)
			(b.grid[4][4] as Tile).set_glass(false)
			var lone: Dictionary = _lightning_wave()
			b._glass_budget = Glass.SHATTERS_PER_MOVE
			least = mini(least, b._shatter_glass([Vector2i(3, 3)], lone).size())
		min_hits.append(least)
	_check(min_hits == [1, 2, 3], "shard seeker: each copy adds one shard to a shatter", str(min_hits))
	_free_board_tiles(b)


# --- Quarry (#118): broken stones permanently raise every scored tile -------------

# The wiring into the break itself (_break_stones) needs a tree for its tween, so the
# quarry_break scenario covers it on the real board.
func _test_quarry() -> void:
	RunData.round_stats = {"cur": RunData.stats_new(), "hist": []}
	RunData.joker_slots = []
	RunData.quarry_stones = 0

	var j: Dictionary = Jokers.by_id("quarry")
	_check(not j.is_empty() and j.name == "Quarry" and j.category == "passive" and j.rarity == "uncommon" and int(j.cost) == 65,
		"quarry: an uncommon 65g passive joker", str(j))
	var ascii_ok: bool = true
	for i in range(String(j.description).length()):
		if String(j.description).unicode_at(i) > 0xFF:
			ascii_ok = false
	_check(ascii_ok and String(j.description).contains("no cap"), "quarry: web-safe description naming the no cap rule")
	_check(RunData.SAVED_FIELDS.has("quarry_stones"), "quarry: the counter is a saved field")
	_check(RunData.stats_new().has("quarry_stones"), "quarry: stat key")
	_check(RunData.QUARRY_POINTS_PER_STONE == 1, "quarry: 1 point per stone (settled D50)")

	# The pure formula: per stone, per copy, no cap.
	_check(RunData.quarry_bonus(0, 1) == 0 and RunData.quarry_bonus(5, 0) == 0, "quarry bonus: nothing without stones or copies")
	_check(RunData.quarry_bonus(5, 1) == 5 and RunData.quarry_bonus(5, 2) == 10, "quarry bonus: 1 per stone per copy")
	_check(RunData.quarry_bonus(100000, 1) == 100000, "quarry bonus: no cap")

	# Counting: only while owned, only real breaks, one count per stone whatever the copies.
	var b: Board = Board.new()
	b.grid = _grid([])
	b._quarry_count(3)
	_check(RunData.quarry_stones == 0, "quarry: stones broken without the joker are not counted")
	RunData.joker_slots = ["quarry"]
	b._quarry_count(3)
	_check(RunData.quarry_stones == 3 and int(RunData.round_stats["cur"].get("quarry_stones", 0)) == 3, "quarry: each broken stone is counted, and in the round stat")
	b._quarry_count(0)
	_check(RunData.quarry_stones == 3, "quarry: no stones, no change")
	RunData.joker_slots = ["mirror", "quarry"]
	_check(RunData.count_joker_copies("quarry") == 2, "quarry: a Mirror counts as a second copy")
	b._quarry_count(1)
	_check(RunData.quarry_stones == 4, "quarry: a stone counts once however many copies")
	# The deadlock crumble turns stones into candy. That is not a break: nothing counts.
	RunData.quarry_stones = 0
	b.spawn_stone(Vector2i(2, 2), 1)
	b.spawn_stone(Vector2i(6, 1), 3)
	b._crumble_all_stones()
	_check(RunData.quarry_stones == 0, "quarry: a deadlock crumble counts nothing")
	_free_board_tiles(b)

	# Scoring: every scored tile is worth 10 + stones x copies before the multipliers.
	b.grid = _grid([])
	RunData.joker_slots = []
	RunData.quarry_stones = 7
	_check(BoardScorer.tile_base_points() == 10, "quarry scoring: without the joker the base stays 10")
	var plain: int = b._score_wave([Vector2i(0, 0)], _lightning_wave())
	_check(plain == 10, "quarry scoring: stones counted but no joker owned scores 10 (got %d)" % plain)
	RunData.joker_slots = ["quarry"]
	_check(BoardScorer.tile_base_points() == 17, "quarry scoring: 7 stones, one copy = 17 base points")
	var one: int = b._score_wave([Vector2i(0, 0)], _lightning_wave())
	_check(one == 17, "quarry scoring: a scored tile is worth 17 (got %d)" % one)
	var two_tiles: int = b._score_wave([Vector2i(0, 0), Vector2i(1, 0)], _lightning_wave())
	_check(two_tiles == 34, "quarry scoring: every scored tile gets it (got %d)" % two_tiles)
	RunData.joker_slots = ["mirror", "quarry"]
	_check(BoardScorer.tile_base_points() == 24, "quarry scoring: two copies make each stone worth 2 (10 + 14)")
	RunData.quarry_stones = 100000
	RunData.joker_slots = ["quarry"]
	_check(BoardScorer.tile_base_points() == 100010, "quarry scoring: no cap")
	_free_board_tiles(b)
	b.free()

	# A new run starts at 0. The save/load round trip is covered by the generic
	# test over every RunData field.
	RunData.quarry_stones = 42
	RunData.start_new_run()
	_check(RunData.quarry_stones == 0, "quarry: a new run resets the counter")
	_check(Scenarios.by_name("quarry_break").get("jokers", []).has("quarry"), "quarry: the scenario owns the joker")


# --- Hover texts wrap (#396) ---------------------------------------------------

func _test_tooltip_wrap() -> void:
	var font: Font = ThemeDB.fallback_font
	var long: String = "Each match has a chance to also explode a 3x3 around one of its tiles."
	var lines: PackedStringArray = AeroTheme.wrap_text("Blast\r\n" + long + "\nOwned: 0", font, 16, 200.0).split("\n")
	var widest: float = 0.0
	for line in lines:
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x)
	_check(widest <= 200.0 and lines.size() > 4, "tooltip: no line is wider than the limit", str(lines))
	_check(lines[0] == "Blast" and lines[-1] == "Owned: 0" and " ".join(lines.slice(1, -1)) == long, "tooltip: wrapping keeps every word and its own line breaks", str(lines))
	_check(AeroTheme.wrap_text("", font, 16, 200.0) == "" and AeroTheme.wrap_text("Unbreakableunbreakable", font, 16, 20.0) == "Unbreakableunbreakable", "tooltip: empty text and one long word stay as they are")


# --- A shuffle never leaves a finished match on the board (#382) ---------------

# A Board that counts how often it works out the Spawn Tilt weights (#466).
class CountingBoard extends Board:
	var weighings: int = 0

	func _spawn_weights() -> Array:
		weighings += 1
		return super()


# A board with no valid move and no match (2x2 squares included).
func _dead_board(b: Board = Board.new()) -> Board:
	b.grid = _grid([])
	for x in range(Board.GRID_WIDTH):
		for y in range(Board.GRID_HEIGHT):
			(b.grid[x][y] as Tile).type = x % 2 + 2 * (y % 2)
	return b


func _test_shuffle_no_ready_match() -> void:
	var saved_items: Array = RunData.permanent_items.duplicate()
	RunData.win_condition_type = RunData.WIN_SCORE
	for case in ["plain", "blackout", "tilt", "heavy tilt", "blockers", "walled", "seed", "seed supers", "seed walled super", "seed walled blackout", "cotton start", "reshuffle", "reshuffle blackout"]:
		RunData.joker_slots = []
		RunData.blackout_color = 5 if case.contains("blackout") else -1
		RunData.permanent_items.assign(saved_items)
		for n in range({"tilt": 40, "heavy tilt": 1000}.get(case, 0)):
			RunData.permanent_items.append("tilt_circle")
		var ready_left: int = 0
		var stuck: int = 0
		var moved: int = 0
		var blacked: int = 0
		var circles: int = 0
		var weighings: int = 0
		for i in range(40):
			var b: CountingBoard = _dead_board(CountingBoard.new())
			if case == "blockers":   # a walled-in super, a stone, a bomb and cotton candy
				(b.grid[0][0] as Tile).mark_super(BoardMatcher.SHAPE_4, [])
				for c in [Vector2i(1, 0), Vector2i(0, 1), Vector2i(5, 5)]:
					(b.grid[c.x][c.y] as Tile).set_stone(true, 2)
				(b.grid[3][4] as Tile).set_cotton_candy(true)
				(b.grid[6][2] as Tile).set_bomb(5)
			if case == "seed supers":   # on the first two seed windows and in the open
				for c in [Vector2i(2, 0), Vector2i(0, 2), Vector2i(5, 4)]:
					(b.grid[c.x][c.y] as Tile).mark_super(BoardMatcher.SHAPE_4, [])
			if case.contains("walled"):   # stones leave one window ("walled": every re-roll fails, so it is seeded)
				for x in range(Board.GRID_WIDTH):
					for y in range(Board.GRID_HEIGHT):
						if not Vector2i(x, y) in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1)]:
							(b.grid[x][y] as Tile).set_stone(true, 2)
			if case == "seed walled super":
				(b.grid[2][0] as Tile).mark_super(BoardMatcher.SHAPE_4, [])
			seed(1000 + i)
			match case:
				"seed", "seed supers":
					for x in range(Board.GRID_WIDTH):
						for y in range(Board.GRID_HEIGHT):
							(b.grid[x][y] as Tile).type = randi() % Board.NUM_TYPES
					b._seed_or_crumble()
				"seed walled blackout":
					b._seed_or_crumble()
				"cotton start":
					RunData.win_condition_type = RunData.WIN_COTTON_CANDY
					RunData.set_win_target(RunData.WIN_COTTON_CANDY, 6)
					b.spawn_cotton_candy_tiles()
					RunData.win_condition_type = RunData.WIN_SCORE
				"reshuffle", "reshuffle blackout":
					BoardConsumables.new(b)._reshuffle_types()
				_:
					if i == 0:
						_check(not BoardMatcher.has_valid_move(b.grid), "shuffle (%s): the test board starts with no move" % case)
					b._resolve_deadlock()
			ready_left += 0 if BoardMatcher.find_all_matches(b.grid).is_empty() else 1
			stuck += 0 if BoardMatcher.has_valid_move(b.grid) else 1
			if case == "blockers":
				var kept: bool = (b.grid[0][0] as Tile).is_super and (b.grid[5][5] as Tile).stone_hp == 2 and (b.grid[3][4] as Tile).is_cotton_candy and (b.grid[6][2] as Tile).is_bomb
				moved += 0 if kept else 1
			weighings += b.weighings
			for x in range(Board.GRID_WIDTH):
				for y in range(Board.GRID_HEIGHT):
					blacked += 1 if (b.grid[x][y] as Tile).type == RunData.blackout_color else 0
					circles += 1 if (b.grid[x][y] as Tile).type == 0 else 0
			_free_board_tiles(b)
			b.free()
		if case.contains("blackout"):
			_check(blacked == 0, "shuffle (%s): never the Blackout color (#385)" % case, "%d candies" % blacked)
		if case == "tilt":   # 40 copies: weight 3 of 8, against 1 of 6 without
			_check(circles > 40 * 64 * 0.25, "shuffle (tilt): Spawn Tilt counts (#385)", "%d of %d are circles" % [circles, 40 * 64])
		_check(weighings == 40, "shuffle (%s): the candy weights are worked out once per shuffle (#466)" % case, "%d times for 40" % weighings)
		_check(ready_left == 0, "shuffle (%s): no ready match is left" % case, "%d of 40 boards" % ready_left)
		_check(stuck == 0, "shuffle (%s): there is a valid move" % case, "%d of 40 boards" % stuck)
		if case == "blockers":
			_check(moved == 0, "shuffle (%s): special candies stay as they were" % case)


# Weights handed down are rolled against as they are, not counted again (#466).
func _test_shuffle_weights_passed_down() -> void:
	RunData.permanent_items = []
	RunData.blackout_color = -1
	var b: CountingBoard = CountingBoard.new()
	var other: int = 0
	for i in range(40):
		other += 0 if b._shuffle_type([0.0, 0.0, 1.5, 0.0, 0.0, 0.0]) == 2 else 1
	_check(other == 0 and b.weighings == 0, "shuffle: the weights handed down are the ones rolled (#466)",
		"%d other colors, counted %d times" % [other, b.weighings])
	b.free()


# The boards a fixed seed shuffles to, and the next random number after, recorded
# from the shuffle that worked the weights out for every candy (#466): the same
# rolls, in the same order.
func _test_shuffle_same_rolls() -> void:
	var tilted: Array = []
	for pair in [["tilt_circle", 3], ["tilt_diamond", 7], ["tilt_square", 1], ["tilt_star", 11], ["tilt_triangle", 2]]:
		for n in range(pair[1]):
			tilted.append(pair[0])
	for row in [
		["plain", [], -1, "15225151/23200305/31401532/10412133/04155014/20523231/51431102/02252235", 1719873245],
		["deadlock", tilted, -1, "23404413/30414042/04012031/05350143/53002253/02104424/23524013/00245321", 1601378581],
		["deadlock", tilted, 5, "23412033/30410143/12034224/44214413/00442021/42030334/23134123/40320410", 2273851271],
		["reshuffle", tilted, 5, "23412033/30410143/12034224/44214413/00442021/42030334/23134123/40320410", 2273851271],
		["seed", tilted, 5, "44325151/23400305/31001532/10010023/04155214/20520131/51430402/04034235", 4269536192],
		["walled", tilted, 5, "10134043/14023424/31131133/02213422/03420103/34313341/04130331/00402443", 1185364630],
	]:
		RunData.joker_slots = []
		RunData.permanent_items = row[1].duplicate()
		RunData.blackout_color = row[2]
		RunData.win_condition_type = RunData.WIN_SCORE
		var b: Board = _dead_board()
		if row[0] == "walled":
			for x in range(Board.GRID_WIDTH):
				for y in range(Board.GRID_HEIGHT):
					if not Vector2i(x, y) in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(2, 1)]:
						(b.grid[x][y] as Tile).set_stone(true, 2)
			(b.grid[2][0] as Tile).mark_super(BoardMatcher.SHAPE_4, [])
		seed(1007)
		match row[0]:
			"reshuffle":
				BoardConsumables.new(b)._reshuffle_types()
			"seed":
				for x in range(Board.GRID_WIDTH):
					for y in range(Board.GRID_HEIGHT):
						(b.grid[x][y] as Tile).type = randi() % Board.NUM_TYPES
				b._seed_or_crumble()
			_:
				b._resolve_deadlock()
		var next: int = randi()
		var got: PackedStringArray = []
		for y in range(Board.GRID_HEIGHT):
			var line: String = ""
			for x in range(Board.GRID_WIDTH):
				line += str((b.grid[x][y] as Tile).type)
			got.append(line)
		_check("/".join(got) == row[3] and next == row[4], "shuffle: %s, %d tilt copies, blackout %d: seed 1007 rolls the same board" % [row[0], row[1].size(), row[2]],
			"%s next %d" % ["/".join(got), next])
		_free_board_tiles(b)
		b.free()
	randomize()


# Devotion (#137): candies of a copy's printed color score x1.25, every other color x0.9.
# Expected scores are worked by hand: a candy is worth 10 before the multiplier.
func _test_devotion() -> void:
	RunData.permanent_items.clear()
	RunData.sugar_rush_charges = 0
	RunData.polished_joker_id = ""
	RunData.blackout_color = -1

	var j: Dictionary = Jokers.by_id("devotion")
	_check(not j.is_empty() and j.name == "Devotion" and j.category == "passive" and j.rarity == "uncommon" and int(j.cost) == 65, "devotion: catalog entry (passive, uncommon, 65g)")
	var desc: String = str(j.get("description", ""))
	var ascii_ok: bool = true
	for ch in desc:
		if ch.unicode_at(0) > 126:
			ascii_ok = false
	_check(ascii_ok and desc.contains("printed color") and desc.contains("x1.25") and desc.contains("x0.9") and desc.contains("Each copy"), "devotion: ASCII description with both multipliers", desc)

	_check(is_equal_approx(BoardScorer.devotion_mult(2, [2], -1), 1.25), "devotion: its color x1.25")
	_check(is_equal_approx(BoardScorer.devotion_mult(3, [2], -1), 0.9), "devotion: another color x0.9")
	_check(is_equal_approx(BoardScorer.devotion_mult(2, [], -1), 1.0), "devotion: no copies, no change")
	_check(is_equal_approx(BoardScorer.devotion_mult(-1, [2, 3], -1), 1.0), "devotion: no resolved color is neutral")
	_check(is_equal_approx(BoardScorer.devotion_mult(2, [-1], -1), 1.0), "devotion: a copy without a color does nothing")

	# Through _score_wave, on the top row (outside Sweet Spot's inner 4x4): four color-0 candies.
	var b: Board = Board.new()
	b.grid = _grid(["0000"])
	var row: Array = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)]
	RunData.joker_slots = []
	RunData.joker_colors = []
	_devotion_case(b, row, 40, "no joker scores 40")
	RunData.joker_slots = ["devotion"]
	RunData.joker_colors = [0]
	_devotion_case(b, row, 50, "on color: 40 x 1.25")
	RunData.joker_colors = [1]
	_devotion_case(b, row, 36, "off color: 40 x 0.9")
	RunData.joker_slots = ["devotion", "devotion"]
	RunData.joker_colors = [0, 1]
	_devotion_case(b, row, 45, "two copies of two colors: 40 x 1.25 x 0.9")
	RunData.joker_slots = ["mirror", "devotion"]
	RunData.joker_colors = [3, 0]
	_devotion_case(b, row, 62, "Mirror is a second copy in Devotion's color: 40 x 1.25 x 1.25")
	RunData.joker_slots = ["devotion"]
	RunData.joker_colors = [0]
	RunData.polished_joker_id = "devotion"
	_devotion_case(b, row, 62, "Polish is a second copy: 40 x 1.25 x 1.25")
	RunData.polished_joker_id = ""

	# Flat bonus points are not multiplied.
	var bonus_wave: Dictionary = _cascade_wave()
	bonus_wave.bonus_chips = 100
	var with_bonus: int = b._score_wave(row, bonus_wave)
	_check(with_bonus == 150, "devotion: flat bonus points are unchanged", "got %d" % with_bonus)

	# Item pops and the Blackout sweep build their own waves: not matches, no change.
	var item_score: int = b._score_wave(row, _lightning_wave())
	_check(item_score == 40, "devotion: a wave outside the cascade takes neither bonus nor penalty", "got %d" % item_score)

	# Stacks with the candy's own multipliers.
	(b.grid[0][0] as Tile).is_glass = true
	_devotion_case(b, [Vector2i(0, 0)], 25, "glass x2 and Devotion x1.25 stack")
	(b.grid[0][0] as Tile).is_glass = false

	# Blackout: a copy printed in that color does nothing, the other copy still works.
	for x in range(4):
		(b.grid[x][0] as Tile).type = 1
	RunData.blackout_color = 0
	_devotion_case(b, row, 40, "Blackout-colored copy: no penalty on other colors")
	RunData.joker_slots = ["devotion", "devotion"]
	RunData.joker_colors = [0, 1]
	_devotion_case(b, row, 50, "Blackout: only the other copy counts")
	RunData.blackout_color = -1

	# Wildcards: a grouped one follows its group's color, an ungrouped one is neutral.
	for x in range(4):
		(b.grid[x][0] as Tile).is_wildcard = true
	RunData.joker_slots = ["devotion"]
	RunData.joker_colors = [0]
	_devotion_case(b, row, 40, "ungrouped wildcards are neutral")
	var grouped: Dictionary = {}
	for c in row:
		grouped[c] = 0
	var on_group: int = b._score_wave(row, _cascade_wave(), grouped)
	for c in row:
		grouped[c] = 2
	var off_group: int = b._score_wave(row, _cascade_wave(), grouped)
	_check(on_group == 50 and off_group == 36, "devotion: grouped wildcards follow the group color", "got %d and %d" % [on_group, off_group])

	_free_board_tiles(b)
	b.free()


# A wave as _resolve_cascade builds it, as far as _score_wave reads it.
func _cascade_wave() -> Dictionary:
	var wave: Dictionary = _lightning_wave()
	wave["from_cascade"] = true
	return wave


func _devotion_case(b: Board, cells: Array, want: int, label: String) -> void:
	var got: int = b._score_wave(cells, _cascade_wave())
	_check(got == want, "devotion: " + label, "got %d, want %d" % [got, want])


# The card texts say what the rules do (#537): Compound Interest's divisor and
# Blackout's green-zone depth per ante, with Latin-1 text apart from the coin glyph.
func _test_537_card_texts() -> void:
	var ci_text: String = str(Vouchers.by_id(Vouchers.VOUCHER_COMPOUND_INTEREST).description)
	RunData.purchased_vouchers = []
	var plain: int = RunData.effective_interest_divisor()
	RunData.purchased_vouchers = [Vouchers.VOUCHER_COMPOUND_INTEREST]
	var owned: int = RunData.effective_interest_divisor()
	var c: String = CoinGlyph.CHAR
	var want: String = "Interest pays 10%s per full %d%s held, instead of per full %d%s." % [c, owned, c, plain, c]
	_check(ci_text == want, "537: Compound Interest text states the payout and both divisors", ci_text)

	var bl_text: String = str(Bosses.by_id(Bosses.BOSS_BLACKOUT).description)
	_check(bl_text.contains("2 rows in antes 1-4, then 1 row"), "537: Blackout text states the green zone depth per ante", bl_text)
	var b: Board = Board.new()
	var rule_ok: bool = true
	var rule_detail: String = ""
	for case in [[1, 2], [4, 2], [5, 1]]:
		RunData.round_number = (int(case[0]) - 1) * RunData.ROUNDS_PER_ANTE + 1
		var want_top: int = Board.GRID_HEIGHT - int(case[1])
		var got_top: int = b.blackout_defuse_top_row()
		if got_top != want_top:
			rule_ok = false
		rule_detail += "ante %d: got %d want %d; " % [case[0], got_top, want_top]
	b.free()
	_check(rule_ok, "537: blackout_defuse_top_row has the depths the Blackout text states", rule_detail)

	var latin1: bool = true
	for d in [ci_text, bl_text]:
		for ch in d:
			if ch.unicode_at(0) > 0xFF and ch != CoinGlyph.CHAR:
				latin1 = false
	_check(latin1, "537: card texts are Latin-1 apart from the coin glyph")

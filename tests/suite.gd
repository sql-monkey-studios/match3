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
	"_spawn_tilt_id_by_type": "lazily built lookup cache derived from the Items catalog",
}

var _passed: int = 0
var _failed: int = 0
var _tiles: Array = []


func run() -> int:
	_test_matcher()
	_test_scorer()
	_test_repeat_pick()
	_test_catalogs()
	_test_save_roundtrip()
	for t in _tiles:
		if is_instance_valid(t):
			t.free()
	print("%d passed, %d failed" % [_passed, _failed])
	return 1 if _failed > 0 else 0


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
	_check(BoardMatcher.find_all_matches(g, false).size() == 3, "matcher: 3-in-a-row")
	var groups: Array = BoardMatcher.classify_match_shapes(g, false)
	_check(groups.size() == 1 and groups[0].shape == BoardMatcher.SHAPE_3, "matcher: 3-run classified as 3")

	g = _grid(["0000"])
	groups = BoardMatcher.classify_match_shapes(g, false)
	_check(groups.size() == 1 and groups[0].shape == BoardMatcher.SHAPE_4 and groups[0].cells.size() == 4, "matcher: 4-in-a-row")

	g = _grid(["00000"])
	groups = BoardMatcher.classify_match_shapes(g, false)
	_check(groups.size() == 1 and groups[0].shape == BoardMatcher.SHAPE_5 and groups[0].cells.size() == 5, "matcher: 5-in-a-row")

	g = _grid(["0", "0", "0"])
	_check(BoardMatcher.find_all_matches(g, false).size() == 3, "matcher: vertical 3")

	# L shape: horizontal run on row 0 plus vertical run down from (0,0).
	g = _grid(["000", "0", "0"])
	groups = BoardMatcher.classify_match_shapes(g, false)
	_check(groups.size() == 1 and groups[0].shape == BoardMatcher.SHAPE_INTERSECTION and groups[0].cells.size() == 5, "matcher: L intersection")

	# T shape: horizontal run on row 1 crossing a vertical run at x=1.
	g = _grid([".0.", "000", ".0."])
	groups = BoardMatcher.classify_match_shapes(g, false)
	var tshape_ok: bool = false
	for gr in groups:
		if gr.shape == BoardMatcher.SHAPE_INTERSECTION and gr.type == 0:
			tshape_ok = true
	_check(tshape_ok, "matcher: T intersection")

	g = _grid(["00"])
	_check(BoardMatcher.find_all_matches(g, false).is_empty(), "matcher: 2-run does not match")
	g = _grid(["00", "00"])
	_check(BoardMatcher.find_all_matches(g, false).is_empty(), "matcher: 2x2 ignored without square joker")
	_check(BoardMatcher.find_all_matches(g, true).size() == 4, "matcher: 2x2 matches with include_squares")

	# Wildcard pivot case `X S + +`: color 1, wild, 0, 0 -> the wild joins the right-hand run.
	g = _grid(["1W00"])
	var cells: Array = _sorted(BoardMatcher.find_all_matches(g, false))
	_check(cells == [Vector2i(1, 0), Vector2i(2, 0), Vector2i(3, 0)], "matcher: wildcard pivot X S + + joins right run", str(cells))
	g = _grid(["0W0"])
	_check(BoardMatcher.find_all_matches(g, false).size() == 3, "matcher: wildcard bridges two same-color tiles")
	g = _grid(["WWWWWWWW"])
	_check(BoardMatcher.find_all_matches(g, false).is_empty(), "matcher: all-wildcard run does not match")

	# Blackout exclusion: the blackout color cannot match, other colors still do.
	RunData.blackout_color = 0
	g = _grid(["000"])
	_check(BoardMatcher.find_all_matches(g, false).is_empty(), "matcher: blackout color excluded")
	g = _grid(["0W0"])
	_check(BoardMatcher.find_all_matches(g, false).is_empty(), "matcher: blackout tiles cannot anchor a wildcard run")
	g = _grid(["111"])
	_check(BoardMatcher.find_all_matches(g, false).size() == 3, "matcher: non-blackout color still matches")
	RunData.blackout_color = -1

	g = _grid(["000"])
	g[1][0].is_cotton_candy = true
	_check(BoardMatcher.find_all_matches(g, false).is_empty(), "matcher: cotton candy blocks match")
	g = _grid(["000"])
	g[1][0].is_bomb = true
	_check(BoardMatcher.find_all_matches(g, false).is_empty(), "matcher: bomb blocks match")

	# Swapping (1,0) with (1,1) turns row 0 into 000.
	g = _grid(["0.0", ".0."])
	_check(BoardMatcher.has_valid_move(g, false), "matcher: has_valid_move finds a swap")


# --- Scorer -----------------------------------------------------------------

func _approx(a: float, b: float) -> bool:
	return absf(a - b) < 0.0001


func _test_scorer() -> void:
	var saved_items: Array = RunData.permanent_items.duplicate()
	var saved_vouchers: Array = RunData.purchased_vouchers.duplicate()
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

	RunData.permanent_items = ["compound_sweetness"]
	_check(_approx(BoardScorer.cascade_multiplier(1, 0.0, 0), 1.0), "scorer: compound wave 0 no bonus")
	_check(_approx(BoardScorer.cascade_multiplier(1, 0.0, 3), 1.0 + 0.05 * 3), "scorer: compound works without cascade bonus")
	_check(_approx(BoardScorer.cascade_multiplier(1, 0.0, 99), 1.0 + 0.05 * BoardScorer.COMPOUND_SWEETNESS_WAVE_CAP), "scorer: compound wave index capped")

	RunData.permanent_items = []
	RunData.purchased_vouchers = [Vouchers.VOUCHER_CASCADE_BOOST]
	_check(_approx(BoardScorer.cascade_multiplier(2, 0.0), 1.5), "scorer: Cascade Boost voucher adds a stack")

	RunData.permanent_items = saved_items
	RunData.purchased_vouchers = saved_vouchers


func _test_repeat_pick() -> void:
	var saved_picks: Dictionary = RunData.win_condition_picks.duplicate()
	var saved_vouchers: Array = RunData.purchased_vouchers.duplicate()
	RunData.purchased_vouchers = []
	for type in [RunData.WIN_COLLECT_COLOR, RunData.WIN_COTTON_CANDY, RunData.WIN_SCORE]:
		RunData.win_condition_picks[type] = 0
		var base: int = RunData.compute_target_for(type)
		for picks in range(4):
			RunData.win_condition_picks[type] = picks
			var f: float = RunData.repeat_pick_factor(type)
			_check(_approx(f, 1.0 + 0.5 * picks), "repeat_pick: %s picks=%d factor" % [type, picks])
			_check(absi(RunData.compute_target_for(type) - int(float(base) * f)) <= 1, "repeat_pick: %s picks=%d matches compute_target_for" % [type, picks])
	RunData.win_condition_picks[RunData.WIN_SCORE] = 2
	RunData.purchased_vouchers = [Vouchers.VOUCHER_STEADY_HAND]
	_check(_approx(RunData.repeat_pick_factor(RunData.WIN_SCORE), 1.0), "repeat_pick: Steady Hand forces 1.0")
	RunData.win_condition_picks = saved_picks
	RunData.purchased_vouchers = saved_vouchers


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


# Catalog ids with no handler reference outside their catalog file (currently none;
# the scaffolded VOUCHER_SKIP_INSURANCE / FORESIGHT_PERMIT / WIDER_SELECTION consts
# are not catalog entries, so they never reach this check).
# reason; a listed id that DOES have a handler fails (stale entry).
const NO_HANDLER_ALLOWLIST: Dictionary = {
}

const HANDLER_SOURCES: Array = [
	"res://scripts/Board.gd", "res://scripts/RunData.gd",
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
			if entry.has("modifier_type"):
				keys.append("\"" + str(entry.modifier_type) + "\"")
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
	_check_catalog("bosses", Bosses.catalog(), ["id", "name", "description", "modifier_type"])
	var all_colors: bool = true
	for t in range(6):
		if Items.shape_multiplier_id_for_type(t) == "":
			all_colors = false
	_check(all_colors, "catalog items: shape boost for every tile color")


# --- RunData save/load round trip -------------------------------------------

# Non-default value for a field, chosen by type. Overrides cover fields that
# load_game() validates (joker ids, per-color dictionaries, ...).
func _sentinel(field: String, current):
	match field:
		"joker_slots":
			return [Jokers.catalog()[0].id, Jokers.catalog()[1].id]
		"joker_modifiers":
			return {Jokers.catalog()[0].id: "negative"}
		"win_condition_picks":
			var d: Dictionary = {}
			for k in current.keys():
				d[k] = 2
			return d
		"rainbow_color_counts":
			return {0: 1, 1: 2, 2: 3, 3: 4, 4: 5, 5: 6}
		"ante_voucher_id":
			return Vouchers.catalog()[0].id
		"ante_boss_id":
			return Bosses.catalog()[0].id
		"_shop_state":
			return {"offer_ids": ["a", "b"], "offer_modifiers": [], "reroll_count": 4}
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
	# Never clobber a real dev save: back it up and restore afterward.
	# The backup also goes to disk (BACKUP_PATH) so a crash mid-test leaves the real
	# save recoverable; a stale backup from a crashed run is restored first.
	var BACKUP_PATH: String = "user://save_data.json.testbak"
	if FileAccess.file_exists(BACKUP_PATH):
		var stale: FileAccess = FileAccess.open(RunData.SAVE_PATH, FileAccess.WRITE)
		stale.store_buffer(FileAccess.get_file_as_bytes(BACKUP_PATH))
		stale.close()
		DirAccess.remove_absolute(BACKUP_PATH)
	var had_save: bool = FileAccess.file_exists(RunData.SAVE_PATH)
	var backup: PackedByteArray = PackedByteArray()
	if had_save:
		backup = FileAccess.get_file_as_bytes(RunData.SAVE_PATH)
		var bk: FileAccess = FileAccess.open(BACKUP_PATH, FileAccess.WRITE)
		bk.store_buffer(backup)
		bk.close()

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
	RunData.consumables = []
	RunData.gold = 0
	RunData.load_game()
	_check(RunData.consumables == ["score_burst"], "save: removed color_sense consumable dropped on load", str(RunData.consumables))
	_check(RunData.gold == 130, "save: removed color_sense refunded 15g each", str(RunData.gold))
	_test_save_migration()

	# Restore RunData defaults and the dev's real save file.
	for f in fields:
		RunData.set(f, _copy(baseline[f]))
	if had_save:
		var fw: FileAccess = FileAccess.open(RunData.SAVE_PATH, FileAccess.WRITE)
		fw.store_buffer(backup)
		fw.close()
	else:
		RunData.delete_save()
	DirAccess.remove_absolute("user://save_data.json.testbak")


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
	_check(RunData.rainbow_color_counts.get(5, 0) == 9 and RunData.rainbow_color_counts.get(3, -1) == 0, "migrate: JSON string keys become int keys")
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
	fw.store_string(JSON.stringify({"scene": "main", "ante_boss_id": "x", "ante_voucher_id": "x"}))
	fw.close()
	for f in RunData.SAVED_FIELDS:
		RunData.set(f, _sentinel(f, RunData.get(f)))
	RunData.load_game()
	for f in RunData.SAVED_FIELDS:
		if f == "ante_boss_id" or f == "ante_voucher_id" or f == "win_condition_picks" or f == "rainbow_color_counts":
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


func _copy(v):
	if v is Array or v is Dictionary:
		return v.duplicate(true)
	return v


# Deep equality (dict/array aware).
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
	var best: Dictionary = BoardMatcher.find_best_swap(g, false)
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
	_check(BoardMatcher.find_best_swap(empty_grid, false).is_empty(), "hint: empty result when no swap matches")

	# Catalog: Color Sense is gone; removed-id migration is pure and correct.
	_check(Items.by_id("color_sense").is_empty(), "hint: color_sense not in item catalog")
	var mig: Dictionary = RunData.strip_removed_consumables(["color_sense", "antidote", "color_sense"])
	_check(mig["consumables"] == ["antidote"] and mig["refund"] == 30, "hint: strip_removed_consumables drops + refunds", str(mig))

	# Settings toggle persists (test file only, never the real settings.cfg).
	var test_path: String = "user://settings_test_tmp.cfg"
	var real_path: String = Settings.path
	Settings.path = test_path
	Settings.reload()
	_check(Settings.idle_hint_enabled(), "hint: setting defaults to on")
	Settings.set_idle_hint_enabled(false)
	Settings.reload()
	_check(not Settings.idle_hint_enabled(), "hint: setting persists across reload")
	DirAccess.remove_absolute(test_path)
	Settings.path = real_path
	Settings.reload()

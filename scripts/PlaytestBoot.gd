extends RefCounted
class_name PlaytestBoot

# Dev playtest boot: skip the main menu and drop straight into a ready test
# setup. Only active when the game is started with user args after "--":
#
#   godot --path . -- --playtest scene=shop jokers=mirror,lone_wolf items=joker_polish gold=500
#
# Keys (all optional):
#   scene=main|shop   where to open (default main: a fresh round)
#   jokers=a,b,c      joker ids, added left to right in this slot order
#   items=x,y         item ids, each applied as if bought (repeat an id for copies)
#   gold=N            starting gold (default 500)
#   round=N           absolute round number (default 1)
#   save=1            allow saving (default: saving is off, so the real run is safe)
#
# Unknown ids are skipped with a warning so a typo never blocks the launch.

# True while a playtest boot without save=1 is running: RunData.save_game does
# nothing, so a dev playtest never overwrites the player's real saved run. Lives
# here (not on RunData) so the save round-trip test's field sweep never sets it.
static var no_save: bool = false


# The parsed playtest config, or {} when the game wasn't started with --playtest.
static func parse(args: PackedStringArray) -> Dictionary:
	if not args.has("--playtest"):
		return {}
	var cfg: Dictionary = {"scene": "main", "jokers": [], "items": [], "gold": 500, "round": 1, "save": false}
	for a in args:
		var eq: int = a.find("=")
		if eq <= 0:
			continue
		var key: String = a.substr(0, eq).trim_prefix("--")
		var val: String = a.substr(eq + 1)
		match key:
			"scene":
				cfg.scene = "shop" if val == "shop" else "main"
			"jokers", "items":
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
	return cfg


# Set up RunData from `cfg` and return the scene to open. Prints what it did.
static func apply(cfg: Dictionary) -> String:
	RunData.start_new_run()
	no_save = not bool(cfg.save)
	RunData.gold = int(cfg.gold)
	RunData.round_number = int(cfg.round)
	RunData.clear_saved_round_state()
	for id in cfg.jokers:
		if Jokers.by_id(id).is_empty():
			push_warning("[Playtest] unknown joker id '%s' skipped" % id)
			continue
		if not RunData.has_joker_slot_available():
			RunData.bonus_joker_slots += 1   # a playtest may ask for more than 5
		RunData.add_joker(id)
	for id in cfg.items:
		var item: Dictionary = Items.by_id(id)
		if item.is_empty():
			push_warning("[Playtest] unknown item id '%s' skipped" % id)
			continue
		RunData.apply_purchase(item)
	print("[Playtest] %s · round %d · %dg · jokers %s · items %s · saving %s" % [
		cfg.scene, RunData.round_number, RunData.gold, RunData.joker_slots,
		cfg.items, "on" if cfg.save else "off"])
	return "res://scenes/Shop.tscn" if cfg.scene == "shop" else "res://scenes/Main.tscn"


# Called first thing by StartMenu._ready. True when it took over the launch.
static func try_boot(tree: SceneTree) -> bool:
	var cfg: Dictionary = parse(OS.get_cmdline_user_args())
	if cfg.is_empty():
		return false
	var scene: String = apply(cfg)
	tree.change_scene_to_file.call_deferred(scene)
	return true

extends RefCounted
class_name Settings

# Player preferences, persisted separately from the run save (RunData.SAVE_PATH)
# so toggling one never touches, or is lost with, a run. Stored as a ConfigFile
# at user://settings.cfg. Reads are cached after first load.

const DEFAULT_PATH: String = "user://settings.cfg"
const SECTION: String = "gameplay"
const KEY_IDLE_HINT: String = "idle_hint"

# Overridable so tests never touch the real settings file.
static var path: String = DEFAULT_PATH
static var _idle_hint: bool = true
static var _loaded: bool = false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		_idle_hint = bool(cfg.get_value(SECTION, KEY_IDLE_HINT, true))


# (Not named reload(): that collides with the built-in Script.reload() and resets statics.)
# Forget the cache so the next read re-reads `path` (used by tests).
static func clear_cache() -> void:
	_loaded = false
	_idle_hint = true


static func idle_hint_enabled() -> bool:
	_ensure_loaded()
	return _idle_hint


static func set_idle_hint_enabled(on: bool) -> void:
	_ensure_loaded()
	_idle_hint = on
	var cfg := ConfigFile.new()
	cfg.load(path)  # keep any other keys; a missing file is fine
	cfg.set_value(SECTION, KEY_IDLE_HINT, on)
	cfg.save(path)

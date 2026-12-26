extends RefCounted
class_name Settings

# Player preferences, persisted separately from the run save (RunData.SAVE_PATH)
# so toggling one never touches, or is lost with, a run. Stored as a ConfigFile
# at user://settings.cfg. Reads are cached after first load.

const DEFAULT_PATH: String = "user://settings.cfg"
const SECTION: String = "gameplay"
const KEY_IDLE_HINT: String = "idle_hint"
const KEY_DRAG_SWAP: String = "drag_swap"
const SECTION_LOOK: String = "look"
const KEY_MOOD: String = "mood"
const KEY_REDUCE_MOTION: String = "reduce_motion"
const SECTION_SOUND: String = "sound"
const KEY_SFX: String = "sfx"
const SFX_ON: String = "on"
const SFX_QUIET: String = "quiet"
const SFX_OFF: String = "off"
const SFX_LEVELS: Array = [SFX_ON, SFX_QUIET, SFX_OFF]

# Overridable so tests never touch the real settings file.
static var path: String = DEFAULT_PATH
static var _idle_hint: bool = true
static var _drag_swap: bool = false
static var _mood: String = AeroStyle.DAY
static var _reduce_motion: bool = false
static var _sfx: String = SFX_ON
static var _loaded: bool = false


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(path) == OK:
		_idle_hint = bool(cfg.get_value(SECTION, KEY_IDLE_HINT, true))
		_drag_swap = bool(cfg.get_value(SECTION, KEY_DRAG_SWAP, false))
		_mood = _valid_mood(cfg.get_value(SECTION_LOOK, KEY_MOOD, AeroStyle.DAY))
		_reduce_motion = bool(cfg.get_value(SECTION_LOOK, KEY_REDUCE_MOTION, false))
		_sfx = _valid_sfx(cfg.get_value(SECTION_SOUND, KEY_SFX, SFX_ON))


# (Not named reload(): that collides with the built-in Script.reload() and resets statics.)
# Forget the cache so the next read re-reads `path` (used by tests).
static func clear_cache() -> void:
	_loaded = false
	_idle_hint = true
	_drag_swap = false
	_mood = AeroStyle.DAY
	_reduce_motion = false
	_sfx = SFX_ON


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


# Hold and swipe to swap (#160, #429). Off by default: click -> click stays the norm.
static func drag_swap_enabled() -> bool:
	_ensure_loaded()
	return _drag_swap


static func set_drag_swap_enabled(on: bool) -> void:
	_ensure_loaded()
	_drag_swap = on
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(SECTION, KEY_DRAG_SWAP, on)
	cfg.save(path)


# Day or night look (#298). Day by default; AeroTheme.set_mood shows it.
static func mood() -> String:
	_ensure_loaded()
	return _mood


static func set_mood(m: String) -> void:
	_ensure_loaded()
	_mood = _valid_mood(m)
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(SECTION_LOOK, KEY_MOOD, _mood)
	cfg.save(path)


# Turns off the decoration that moves (#369): AeroFx, AeroMotion, the backdrop.
static func reduce_motion() -> bool:
	_ensure_loaded()
	return _reduce_motion


static func set_reduce_motion(on: bool) -> void:
	_ensure_loaded()
	_reduce_motion = on
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(SECTION_LOOK, KEY_REDUCE_MOTION, on)
	cfg.save(path)


# Sound effects (#426): on, quiet or off. Sfx reads it on every sound.
static func sfx_level() -> String:
	_ensure_loaded()
	return _sfx


static func set_sfx_level(level: String) -> void:
	_ensure_loaded()
	_sfx = _valid_sfx(level)
	var cfg := ConfigFile.new()
	cfg.load(path)
	cfg.set_value(SECTION_SOUND, KEY_SFX, _sfx)
	cfg.save(path)


static func _valid_sfx(level: Variant) -> String:
	return str(level) if SFX_LEVELS.has(str(level)) else SFX_ON


static func _valid_mood(m: Variant) -> String:
	return str(m) if AeroStyle.MOODS.has(str(m)) else AeroStyle.DAY

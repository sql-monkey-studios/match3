extends CallScreen

# The call screen of a desktop build (#409): CallScreen's interface over the
# shared desktop recorder add-on (claude-hive game-recorder/README.md), which
# records the game's own picture, uploads it and draws the pointer ring. It is
# installed by tools/fetch_call_recorder.sh and never committed, so it is loaded
# at run time and is no autoload: a checkout without it boots as before. The
# recorder is this node's child and this node is a child of the FeedbackOverlay
# autoload, so both live as long as the game. No HTTPRequest and no Timer here.
# No class_name: preload it.

const ADDON_SCRIPT: String = "res://addons/call_recorder/call_recorder.gd"
const SELF_SCRIPT: String = "res://scripts/DesktopCallScreen.gd"
# The add-on's own TEXT_UNAVAILABLE (the suite pins it against the add-on).
const TEXT_UNAVAILABLE_DESKTOP: String = "screen recording isn't available on this computer"

# The add-on's CallRecorder node. Tests hand one to new().
var recorder: Node = null

var _starting: bool = false
var _in_call: bool = false   # start() was called and end_call() not yet
var _told_code: String = ""  # the call the recorder has been given


func _init(injected: Node = null) -> void:
	recorder = injected if injected != null else load(ADDON_SCRIPT).new()
	recorder.show_badge = false   # the game has its own REC, Stop and upload count
	recorder.recording_changed.connect(_on_recorder_changed)
	recorder.status_changed.connect(_on_recorder_status)
	add_child(recorder)


func _ready() -> void:
	pass   # none of CallScreen's HTTPRequest or Timer


# --- Which call screen --------------------------------------------------------

static func choose(is_web: bool, addon_present: bool) -> Script:
	return load(SELF_SCRIPT if addon_present and not is_web else "res://scripts/CallScreen.gd")


static func make() -> CallScreen:
	return choose(OS.has_feature("web"), ResourceLoader.exists(ADDON_SCRIPT)).new()


# --- CallScreen's interface ---------------------------------------------------

# The box is shown on every desktop build with the add-on; available() says
# whether it can be ticked.
func has_page() -> bool:
	return true


func needs_pointer_ring() -> bool:
	return false


func available() -> bool:
	return recorder.available()


func unavailable_text() -> String:
	return TEXT_UNAVAILABLE_DESKTOP


func pending_uploads() -> int:
	return recorder.pending_uploads()


# True from the tick on, through the recorder's warm-up, so REC and Stop always work.
func is_recording() -> bool:
	return recorder.consented()


# `_seg_ms` is the browser recorder's segment length; this one has its own.
func start(code: String, player: String, _seg_ms: int) -> bool:
	if _blocked:
		return false
	_in_call = true
	set_confirmed_call(code, player)
	_starting = true
	var on: bool = recorder.set_consent(true)
	_starting = false
	if on:
		recording_changed.emit()
	return on


func set_confirmed_call(code: String, player: String) -> void:
	if code != _told_code:
		_told_code = code
		recorder.call_confirmed(code, player)


func stop() -> void:
	recorder.stop()


func end_call() -> void:
	_blocked = false
	_in_call = false
	_told_code = ""
	recorder.call_ended()


# --- The recorder's signals ---------------------------------------------------

# The recorder emits while it is still being told to start; FeedbackOverlay must
# not react to that half-way state by asking again, so start() reports it itself.
func _on_recorder_changed() -> void:
	if not _starting:
		recording_changed.emit()


# A closed call blocks a restart until it ends. A late 404/410 upload of a call
# that has already ended says the same words and must not block the next one.
func _on_recorder_status(text: String) -> void:
	if text == TEXT_ENDED and _in_call:
		_blocked = true
	status_changed.emit(text)

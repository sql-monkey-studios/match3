extends Node
## Stands in for the desktop recorder add-on (addons/call_recorder/call_recorder.gd)
## in the headless suite (#409): the same public interface and the same order of
## signals, with no library and no network. The suite drives the add-on's own
## script too (tests/fake_recorder_parts.gd). Loaded at runtime.

signal recording_changed()
signal status_changed(text: String)

const TEXT_UNAVAILABLE := "screen recording isn't available on this computer"
const TEXT_ENDED := "screen recording stopped: the call ended"
const TEXT_FULL := "screen recording stopped: the call's limit was reached"

var show_badge := true
var usable := true            # false: this computer cannot record
var pending := 0              # finished segments still to upload
var code := ""
var player := ""
var calls: Array = []         # what the game asked for, in order

var _consent := false
var _blocked := false


func available() -> bool:
	return usable


func set_consent(on: bool) -> bool:
	calls.append("set_consent(%s)" % on)
	if on == _consent:
		return _consent
	if on and not usable:
		status_changed.emit(TEXT_UNAVAILABLE)
		return false
	if on and _blocked:
		return false
	_consent = on
	recording_changed.emit()
	return _consent


func consented() -> bool:
	return _consent


func call_confirmed(p_code: String, p_player: String) -> void:
	calls.append("call_confirmed(%s,%s)" % [p_code, p_player])
	var normalized := p_code.to_upper()
	if normalized == code:
		return
	if code != "":
		call_ended()
	code = normalized
	player = p_player
	_blocked = false


func call_ended() -> void:
	calls.append("call_ended")
	code = ""
	_consent = false
	_blocked = false
	recording_changed.emit()


func stop() -> void:
	calls.append("stop")
	set_consent(false)


func pending_uploads() -> int:
	return pending


# --- What the hub's answers do to the recorder -------------------------------

## 404 or 410 for a segment of the call that is on.
func hub_closed_call() -> void:
	_consent = false
	_blocked = true
	status_changed.emit(TEXT_ENDED)
	recording_changed.emit()


## 404 or 410 for a segment of a call that has already ended.
func hub_closed_an_old_call() -> void:
	status_changed.emit(TEXT_ENDED)


## 507: the call's limit.
func hub_full() -> void:
	_consent = false
	status_changed.emit(TEXT_FULL)
	recording_changed.emit()

extends "res://scripts/CallLink.gd"
## Recording CallLink for the headless suite and the scenario hooks check (#349):
## it never touches the network. `_send` records (url, body, oneshot) and returns
## OK; `queue_event` also records (kind, state, flush) so a test can see what the
## game asked for. Answers are fed by hand through `_deliver`. Loaded at runtime.

var sent: Array = []
var recorded: Array = []


func _ready() -> void:
	pass   # no Timer and no HTTPRequest: the test drives tick() and _deliver itself


func _send(url: String, _headers: PackedStringArray, body: String, oneshot: bool) -> int:
	sent.append({"url": url, "body": body, "oneshot": oneshot})
	return OK


func queue_event(kind: String, state: Dictionary, flush: bool) -> void:
	recorded.append({"kind": kind, "state": state.duplicate(true), "flush": flush})
	super.queue_event(kind, state, flush)


# Join without sending anything: the session starts confirmed, as if the hub had
# taken the join batch.
func pretend_joined() -> void:
	_joined = true
	_confirmed = true
	_code = "ABC234"
	_name = "test"
	_version = "0.test"
	_session += 1

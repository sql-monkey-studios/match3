extends "res://scripts/CallScreen.gd"
## Recording CallScreen for the headless suite (#350): it never touches a page or
## the network. `_js` is a scripted fake of window.m3rec (every call is recorded
## in `js_calls`), and `_send` records (url, headers, body size) and returns
## `send_error`. Answers are fed by hand through `_deliver`. Loaded at runtime.

var sent: Array = []
var js_calls: Array = []
var supported_flag: bool = true
var page_flag: bool = true   # false = the desktop app, which has no page
var busy_flag: bool = false
var send_error: int = OK
var discarded: bool = false
var last_start_ms: int = -1
# A segment the page finishes when `m3rec.stop()` is called.
var final_on_stop: Dictionary = {}

var _page: Array = []
var _starts: int = 0
var _dead: bool = false
var _page_recording: bool = false


func _ready() -> void:
	pass   # no Timer and no HTTPRequest: the test drives tick() and _deliver itself


# A finished segment appears in the page's buffer, which keeps at most MAX_BUFFER
# (dropping the oldest), like the real shim. A dead (discarded) session drops it.
func offer(seq: int, at: int, dur: int = 60000, size: int = 1000, type: String = "video/webm;codecs=vp9") -> void:
	if _dead:
		return
	_page.append({"seq": seq, "at": at, "dur": dur, "type": type, "size": size})
	while _page.size() > MAX_BUFFER:
		_page.pop_front()


func waiting() -> int:
	return _page.size()


func has_page() -> bool:
	return page_flag


func _js(expr: String) -> Variant:
	js_calls.append(expr)
	# Godot's web bridge returns a JavaScript boolean as the integer 1 or 0, so the fake does too.
	if expr == "m3rec.supported()":
		return 1 if supported_flag else 0
	if expr.begins_with("m3rec.start("):
		last_start_ms = int(expr.trim_prefix("m3rec.start(").trim_suffix(")"))
		if not supported_flag:
			return ""
		_starts += 1
		_page = []
		_dead = false
		discarded = false
		_page_recording = true
		return "ab" + String.num_int64(_starts, 16).pad_zeros(30)
	if expr == "m3rec.stop()":
		_page_recording = false
		if not final_on_stop.is_empty():
			offer(int(final_on_stop.seq), int(final_on_stop.at), int(final_on_stop.get("dur", 60000)))
		return null
	if expr == "m3rec.discard()":
		_page = []
		_dead = true
		discarded = true
		return null
	if expr == "m3rec.peek()":
		if _page.is_empty():
			return ""
		var p: Dictionary = _page[0]
		return JSON.stringify({"seq": p.seq, "at": p.at, "dur": p.dur, "type": p.type, "bytes": p.size})
	if expr == "m3rec.take()":
		if _page.is_empty():
			return null
		var t: Dictionary = _page.pop_front()
		var bytes := PackedByteArray()
		bytes.resize(int(t.size))
		return bytes
	if expr == "m3rec.waiting()":
		return _page.size()
	if expr == "m3rec.busy()":
		return 1 if busy_flag else 0
	if expr == "m3rec.recording()":
		return 1 if _page_recording else 0
	return null   # the shim source itself


func _send(url: String, headers: PackedStringArray, body: PackedByteArray) -> int:
	sent.append({"url": url, "headers": headers, "size": body.size()})
	return send_error


func js_count(expr: String) -> int:
	return js_calls.count(expr)

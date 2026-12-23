extends Node
class_name CallScreen

# Records the game's canvas for a recorded dev call and uploads it to the hive
# hub (#350): POST <hub>/calls/screen/<CODE>, one segment (about a minute of
# WebM) per request. Contract: claude-hive docs/plans/536-call-telemetry.md and
# docs/plans/350-call-screen-recording.md here.
#
# A small JS shim (SHIM_SRC, evaluated once) owns what must live in the browser:
# captureStream, MediaRecorder, the session id, the rotation timer and a buffer
# of finished segments. Everything else is GDScript so the headless suite can test
# it: the upload queue, the answer rules, retries. The seams are `_js` (the page),
# `_send` (out) and `_deliver` (in): tests/fake_call_screen.gd overrides `_js` and
# `_send` and feeds `_deliver` by hand. No RunData reference here.
#
# "At most 3 segments waiting" is one bound over two places: the shim buffer holds
# at most MAX_BUFFER (2) finished segments and this node holds one (`_held`).

signal recording_changed()
signal status_changed(text: String)

const HUB_URL: String = CallLink.HUB_URL
const MAX_SEGMENT_BYTES: int = 6 * 1024 * 1024
const MAX_DUR_MS: int = 180000
const MAX_SEQ: int = 999
# The shim's buffer cap (pinned against the JS literal in the suite) and the total.
const MAX_BUFFER: int = 2
const MAX_WAITING: int = 3
# The hub refuses an `at` more than 10 minutes behind sentAt; drop ours at 9.
const MAX_AGE_MS: int = 9 * 60 * 1000
# A segment still failing 2 minutes after its first try is dropped.
const RETRY_WINDOW_MS: int = 2 * 60 * 1000
const BACKOFF_SECONDS: Array = [5, 10, 20, 40, 60]
const DEFAULT_RETRY_AFTER_S: int = 10
const REQUEST_TIMEOUT_S: float = 90.0
const TICK_INTERVAL_S: float = 1.0
const DEFAULT_SEG_MS: int = 60000
const MIN_SEG_MS: int = 5000
const MAX_SEG_MS: int = 60000

const TEXT_ENDED: String = "screen recording stopped: the call ended"
const TEXT_FULL: String = "screen recording stopped: the call's limit was reached"
const TEXT_UNAVAILABLE: String = "screen recording isn't available in this browser"

# The page side. Pure ASCII. The token below is replaced by SHIM_DEBUG_SRC in
# debug builds only (the V5 driver reads the first segment back) and by nothing in
# release builds.
const DEBUG_TOKEN: String = "/*__DEBUG__*/"
const SHIM_DEBUG_SRC: String = "if (!R._debugFirst) { R._debugFirst = u; }"
const SHIM_SRC: String = """(function () {
  var TYPES = ['video/webm;codecs=vp9', 'video/webm;codecs=vp8', 'video/mp4'];
  var MAX_BUFFER = 2;
  var MIN_MS = 1000;
  var R = {};
  var S = null;
  var buf = [];
  function pick() {
    if (!window.MediaRecorder || !MediaRecorder.isTypeSupported) { return ''; }
    for (var i = 0; i < TYPES.length; i++) {
      if (MediaRecorder.isTypeSupported(TYPES[i])) { return TYPES[i]; }
    }
    return '';
  }
  function canvas() { return document.getElementById('canvas') || document.querySelector('canvas'); }
  function chromium() {
    var d = navigator.userAgentData;
    return !!(d && d.brands && d.brands.some(function (b) { return b.brand === 'Chromium'; }));
  }
  function release(s) {
    if (s.stream) { s.stream.getTracks().forEach(function (t) { t.stop(); }); }
  }
  function finish(s, seq, at, dur, blob) {
    if (dur < MIN_MS || !blob.size) { s.pending--; return; }
    blob.arrayBuffer().then(function (ab) {
      s.pending--;
      if (s.dead) { return; }
      var u = new Uint8Array(ab);
      /*__DEBUG__*/
      buf.push({ seq: seq, at: at, dur: dur, type: s.type, bytes: u });
      while (buf.length > MAX_BUFFER) { buf.shift(); }
    }, function () { s.pending--; });
  }
  function halt(s) {
    clearTimeout(s.timer);
    var r = s.rec;
    s.rec = null;
    if (r && r.state !== 'inactive') { s.pending++; r._counted = true; r.stop(); }
  }
  function begin(s) {
    if (S !== s || !s.on || s.rec) { return; }
    var rec;
    try {
      rec = new MediaRecorder(s.stream, { mimeType: s.type, videoBitsPerSecond: 500000 });
    } catch (e) { s.on = false; release(s); return; }
    var chunks = [], at = Date.now(), seq = s.seq++;
    rec.ondataavailable = function (e) { if (e.data && e.data.size) { chunks.push(e.data); } };
    rec.onstop = function () {
      if (!rec._counted) { s.pending++; }   // it stopped by itself: count it so finish() balances
      if (!s.on) { release(s); }
      finish(s, seq, at, Date.now() - at, new Blob(chunks, { type: s.type }));
    };
    s.rec = rec;
    rec.start();
    s.timer = setTimeout(function () { halt(s); begin(s); }, s.ms);
  }
  R.supported = function () {
    return !!(window.MediaRecorder && HTMLCanvasElement.prototype.captureStream && pick() && chromium());
  };
  R.start = function (ms) {
    R.stop();
    R.discard();
    var c = canvas();
    if (!c || !R.supported()) { return ''; }
    var a = new Uint8Array(16);
    crypto.getRandomValues(a);
    var id = Array.prototype.map.call(a, function (b) { return ('0' + b.toString(16)).slice(-2); }).join('');
    var s = { ms: ms, type: pick(), seq: 0, on: true, dead: false, pending: 0, rec: null, timer: 0, stream: null };
    try { s.stream = c.captureStream(15); } catch (e) { return ''; }
    S = s;
    begin(s);
    if (!s.rec) { release(s); S = null; return ''; }
    return id;
  };
  R.stop = function () {
    var s = S;
    if (!s || !s.on) { return; }
    s.on = false;
    if (s.rec) { halt(s); } else { clearTimeout(s.timer); release(s); }
  };
  R.discard = function () { buf = []; if (S) { S.dead = true; } };
  R.recording = function () { return !!(S && S.on); };
  R.busy = function () { return !!(S && !S.dead && (S.rec || S.pending > 0)); };
  R.waiting = function () { return buf.length; };
  R.peek = function () {
    if (!buf.length) { return ''; }
    var b = buf[0];
    return JSON.stringify({ seq: b.seq, at: b.at, dur: b.dur, type: b.type, bytes: b.bytes.length });
  };
  R.take = function () { return buf.length ? buf.shift().bytes : null; };
  document.addEventListener('visibilitychange', function () {
    var s = S;
    if (!s || !s.on) { return; }
    if (document.hidden) { halt(s); } else { begin(s); }
  });
  window.m3rec = R;
})();"""

# Test hook: when >= 0 it is the clock (epoch ms) instead of the system time.
var now_ms_override: int = -1
var hub_url: String = HUB_URL

var _shim_loaded: bool = false
var _recording: bool = false       # the shim is rotating segments
var _draining: bool = false        # stop() was called; the last segments are still going out
var _blocked: bool = false         # the hub said the call is closed (404/410): no restart until the call ends
var _code: String = ""
var _player: String = CallLink.DEFAULT_NAME
var _session: String = ""
var _held: Dictionary = {}         # {meta, body, first_try_ms} or empty: the one segment this node holds
var _in_flight: bool = false
var _wait_until_ms: int = 0        # no send before this (429 wait or back-off)
var _backoff_step: int = 0
var _request: HTTPRequest = null
var _timer: Timer = null


func _ready() -> void:
	_request = HTTPRequest.new()
	_request.timeout = REQUEST_TIMEOUT_S
	add_child(_request)
	_request.request_completed.connect(_deliver)
	_timer = Timer.new()
	_timer.wait_time = TICK_INTERVAL_S
	_timer.one_shot = false
	_timer.autostart = true
	add_child(_timer)
	_timer.timeout.connect(tick)


# --- Pure rules ---------------------------------------------------------------

# The page source: the shim, plus the debug hook only when `debug` is true.
static func shim_source(debug: bool) -> String:
	return SHIM_SRC.replace(DEBUG_TOKEN, SHIM_DEBUG_SRC if debug else "")


# The hub's upload URL. Every value is percent-encoded; integers are plain digits.
static func upload_url(hub: String, code: String, player: String, session: String, seq: int, at: int, dur: int, sent_at: int) -> String:
	var query: PackedStringArray = PackedStringArray([
		"player=" + player.uri_encode(),
		"session=" + session.uri_encode(),
		"seq=" + str(seq).uri_encode(),
		"at=" + str(at).uri_encode(),
		"dur=" + str(dur).uri_encode(),
		"sentAt=" + str(sent_at).uri_encode(),
	])
	return hub + "/calls/screen/" + code.uri_encode() + "?" + "&".join(query)


# Can this segment go to the hub? `meta` is {seq, dur, session, ...}.
static func segment_ok(meta: Dictionary, size: int) -> bool:
	var dur: int = int(meta.get("dur", 0))
	var seq: int = int(meta.get("seq", -1))
	if dur < 1 or dur > MAX_DUR_MS or seq < 0 or seq > MAX_SEQ:
		return false
	if size <= 0 or size > MAX_SEGMENT_BYTES:
		return false
	var session: String = str(meta.get("session", ""))
	if session.length() != 32:
		return false
	for i in range(session.length()):
		if not "0123456789abcdef".contains(session[i]):
			return false
	return true


# What to do with the hub's answer.
#   {action: "ok"|"stop"|"full"|"drop"|"wait"|"backoff", wait_s: int, text: String}
# `retry_after` is already parsed (retry_after_seconds).
static func decide(result: int, code: int, retry_after: int) -> Dictionary:
	if result != HTTPRequest.RESULT_SUCCESS:
		return {"action": "backoff", "wait_s": 0, "text": ""}
	if code >= 200 and code < 300:
		return {"action": "ok", "wait_s": 0, "text": ""}
	if code == 404 or code == 410:
		return {"action": "stop", "wait_s": 0, "text": TEXT_ENDED}
	if code == 507:
		return {"action": "full", "wait_s": 0, "text": TEXT_FULL}
	if code == 429:
		return {"action": "wait", "wait_s": retry_after, "text": ""}
	if code >= 500:
		return {"action": "backoff", "wait_s": 0, "text": ""}
	# 400, 411, 413 and any other 4xx: the segment is bad.
	return {"action": "drop", "wait_s": 0, "text": ""}


static func backoff_seconds(step: int) -> int:
	return int(BACKOFF_SECONDS[clampi(step, 0, BACKOFF_SECONDS.size() - 1)])


static func retry_after_seconds(headers: PackedStringArray) -> int:
	return CallLink.retry_after_seconds(headers)


# Drops segments (dicts with `at`) more than 9 minutes old. Order is kept.
static func prune(segments: Array, now_ms: int) -> Array:
	var out: Array = []
	for s in segments:
		if int(s.at) >= now_ms - MAX_AGE_MS:
			out.append(s)
	return out


# `video/webm;codecs=vp9` -> `video/webm`; anything unknown -> `video/webm`.
static func content_type(type: String) -> String:
	var base: String = type.get_slice(";", 0).strip_edges().to_lower()
	return base if base == "video/webm" or base == "video/mp4" else "video/webm"


# One line per answer. Never the call code or the session id.
static func log_line(seq: int, at: int, status: int, action: String) -> String:
	return "[CallScreen] seq=%d at=%d status=%d action=%s" % [seq, at, status, action]


# --- The session ----------------------------------------------------------------

func now_ms() -> int:
	if now_ms_override >= 0:
		return now_ms_override
	return int(Time.get_unix_time_from_system() * 1000.0)


func is_recording() -> bool:
	return _recording


# True from stop() until the last segment has been uploaded (or given up on).
func is_draining() -> bool:
	return _draining


# True after a 404/410 from the hub, until end_call(): start() refuses.
func is_blocked() -> bool:
	return _blocked


# How many segments this node holds (0 or 1); the shim buffer is the rest.
func held_count() -> int:
	return 0 if _held.is_empty() else 1


# Can this page record? False on native builds and in browsers the shim refuses.
func available() -> bool:
	_ensure_shim()
	return _js_bool("m3rec.supported()")


# Start a recording session for `code`. False when the box can't be honoured.
func start(code: String, player: String, seg_ms: int) -> bool:
	if _blocked:
		return false
	var normalized: String = CallLink.normalize_code(code)
	if normalized == "":
		return false
	if not available():
		status_changed.emit(TEXT_UNAVAILABLE)
		return false
	_reset_queue()
	var id: Variant = _js("m3rec.start(%d)" % clampi(seg_ms, MIN_SEG_MS, MAX_SEG_MS))
	if typeof(id) != TYPE_STRING or not _is_session(str(id)):
		return false
	_code = normalized
	_player = CallLink.clean_name(player)
	_session = str(id)
	_recording = true
	_draining = false
	recording_changed.emit()
	return true


# Stop recording: the current segment is finished, uploaded, then off.
func stop() -> void:
	if not _recording:
		return
	_js("m3rec.stop()")
	_recording = false
	_draining = true
	recording_changed.emit()


# The call ended or the tester left: finish, drain, then off. A new call may record.
func end_call() -> void:
	_blocked = false
	stop()


# Called by the 1 s Timer (and by tests).
func tick() -> void:
	if not _recording and not _draining:
		return
	if _recording and not _js_bool("m3rec.recording()"):
		# The page gave up (a recorder that cannot start): do not show REC over nothing.
		_hard_stop(TEXT_UNAVAILABLE)
		return
	if _in_flight or now_ms() < _wait_until_ms:
		return
	var now: int = now_ms()
	while true:
		if _held.is_empty():
			_pull()
		if _held.is_empty():
			break
		var verdict: String = _held_verdict(now)
		if verdict == "":
			_send_held(now)
			return
		_log(_held.meta, 0, verdict)
		_held = {}
		if verdict == "expired":
			_backoff_step = 0
	if _draining and not _js_bool("m3rec.busy()"):
		_draining = false
		recording_changed.emit()


# --- Internals ------------------------------------------------------------------

# True where there is a browser page to record. A desktop build without the
# recorder add-on has none, so the Feedback window hides the record option there
# (#398); DesktopCallScreen (#409) and tests override it.
func has_page() -> bool:
	return OS.has_feature("web")


# True when the game must draw the pointer ring into the picture itself.
# DesktopCallScreen overrides it: its recorder draws one.
func needs_pointer_ring() -> bool:
	return true


# What the box says where nothing can be recorded. DesktopCallScreen overrides it.
func unavailable_text() -> String:
	return TEXT_UNAVAILABLE


# Finished segments still to upload, for the "uploading, N left" after a call.
# The browser build shows none; DesktopCallScreen overrides it.
func pending_uploads() -> int:
	return 0


# The join was confirmed, before any tick. DesktopCallScreen overrides it: its
# recorder must know which call is on to ignore an earlier call's late answers.
func set_confirmed_call(_code: String, _player: String) -> void:
	pass


# The page. Tests override it. On a native build there is no page.
func _js(expr: String) -> Variant:
	if not OS.has_feature("web"):
		return null
	return JavaScriptBridge.eval(expr, true)


# The transport. Tests override it. Returns the Godot error.
func _send(url: String, headers: PackedStringArray, body: PackedByteArray) -> int:
	if _request == null:
		return ERR_UNCONFIGURED
	return _request.request_raw(url, headers, HTTPClient.METHOD_POST, body)


# The request's answer (all four request_completed arguments).
func _deliver(result: int, code: int, headers: PackedStringArray, _body: PackedByteArray) -> void:
	if not _in_flight or _held.is_empty():
		return   # an answer from before a stop or a restart
	var d: Dictionary = decide(result, code, retry_after_seconds(headers))
	_log(_held.meta, code, str(d.action))
	_apply(d)


func _ensure_shim() -> void:
	if _shim_loaded:
		return
	_js(shim_source(OS.is_debug_build()))
	_shim_loaded = true


func _js_bool(expr: String) -> bool:
	return js_truthy(_js(expr))


# Godot's web bridge hands a JavaScript boolean back as the integer 1 or 0
# (found by the real-browser run, V5), so accept both a bool and an int.
static func js_truthy(v: Variant) -> bool:
	if typeof(v) == TYPE_BOOL:
		return v
	if typeof(v) == TYPE_INT:
		return int(v) != 0
	return false


func _is_session(id: String) -> bool:
	return segment_ok({"seq": 0, "dur": 1, "session": id}, 1)


# Take the shim's oldest finished segment, if this node holds none.
func _pull() -> void:
	var peeked: Variant = _js("m3rec.peek()")
	if typeof(peeked) != TYPE_STRING or str(peeked) == "":
		return
	var parsed: Variant = JSON.parse_string(str(peeked))
	if not parsed is Dictionary:
		return
	var bytes: Variant = _js("m3rec.take()")
	if not bytes is PackedByteArray:
		return
	var p: Dictionary = parsed
	var meta: Dictionary = {"seq": int(p.get("seq", -1)), "at": int(p.get("at", 0)), "dur": int(p.get("dur", 0)), "type": str(p.get("type", "")), "session": _session}
	_held = {"meta": meta, "body": bytes, "first_try_ms": -1}


# "" when the held segment may be sent, else why it is dropped.
func _held_verdict(now: int) -> String:
	if prune([_held.meta], now).is_empty():
		return "stale"
	if not segment_ok(_held.meta, (_held.body as PackedByteArray).size()):
		return "invalid"
	if int(_held.first_try_ms) >= 0 and now - int(_held.first_try_ms) >= RETRY_WINDOW_MS:
		return "expired"
	return ""


func _send_held(now: int) -> void:
	var meta: Dictionary = _held.meta
	if int(_held.first_try_ms) < 0:
		_held.first_try_ms = now
	var url: String = upload_url(hub_url, _code, _player, _session, int(meta.seq), mini(int(meta.at), now), int(meta.dur), now)
	var headers: PackedStringArray = PackedStringArray(["Content-Type: " + content_type(str(meta.type))])
	_in_flight = true
	var err: int = _send(url, headers, _held.body)
	if err != OK:
		_log(meta, 0, "backoff")
		_apply(decide(HTTPRequest.RESULT_CANT_CONNECT, 0, DEFAULT_RETRY_AFTER_S))


func _apply(d: Dictionary) -> void:
	_in_flight = false
	match str(d.action):
		"ok", "drop":
			_held = {}
			_backoff_step = 0
			_wait_until_ms = 0
		"wait":
			_wait_until_ms = now_ms() + int(d.wait_s) * 1000
		"backoff":
			_wait_until_ms = now_ms() + backoff_seconds(_backoff_step) * 1000
			_backoff_step += 1
		"stop":
			_blocked = true
			_hard_stop(str(d.text))
		_:
			# full: stop the video, keep the box usable; game state goes on.
			_hard_stop(str(d.text))


# Stop the video and throw everything away (404, 410, 507).
func _hard_stop(text: String) -> void:
	var was_active: bool = _recording or _draining
	if _recording:
		_js("m3rec.stop()")
	_js("m3rec.discard()")
	_recording = false
	_draining = false
	_reset_queue()
	if was_active:
		recording_changed.emit()
	status_changed.emit(text)


# Forget the held segment and any request in flight.
func _reset_queue() -> void:
	if _in_flight and _request != null and is_instance_valid(_request):
		_request.cancel_request()
	_held = {}
	_in_flight = false
	_wait_until_ms = 0
	_backoff_step = 0


func _log(meta: Dictionary, status: int, action: String) -> void:
	print(log_line(int(meta.get("seq", -1)), int(meta.get("at", 0)), status, action))

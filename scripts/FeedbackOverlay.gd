extends CanvasLayer

# Playtester feedback widget. Autoloaded so a persistent bottom-right
# "Feedback" button is visible across every scene. Click → modal with
# Type / message / optional name → POSTs to the Match3 Feedback Google Form
# (entry IDs below). The Form's linked Sheet is the source of truth Claude
# reads when the user asks "what did the testers say?"
#
# A run-state snapshot is auto-attached as the Context field so reports
# stay actionable without re-asking testers what their build was.

const FORM_POST_URL: String = "https://docs.google.com/forms/d/e/1FAIpQLSfUChaKNWromZdVw1rLmyrH2E02oAApk5xlWLGqJ4I_XFRskA/formResponse"
const ENTRY_FEEDBACK: String = "entry.1686804"
const ENTRY_TYPE: String     = "entry.1366345654"
const ENTRY_NAME: String     = "entry.1616798117"
const ENTRY_CONTEXT: String  = "entry.1179478470"

# On since 2026-12-09 (#204): reports go to the hive hub (HIVE_FEEDBACK_URL),
# which posts them to #match3-bugs and files a needs-triage issue. Set false to
# hide the button.
const FEEDBACK_ENABLED: bool = true

# Hive route (#204, grill round 5): when set, Send posts a JSON report to this
# hive-hub endpoint (claude-hive hub, POST /feedback/<project>), which rate-limits
# it, posts it to #match3-bugs in the studio Discord and files a needs-triage
# issue. The hub answers CORS on every reply, so on web HTTPRequest's CORS fetch
# gets the real status too. The Google Form route below is only used while this
# is empty, and is retired with /tf.
const HIVE_FEEDBACK_URL: String = "https://hive-hub.fly.dev/feedback/match3"
# What the hub accepts (claude-hive hub/src/server/feedback.ts parseReport).
# The hub keeps up to 8000 characters of context; 6000 keeps the body under its 16 KB.
const HIVE_TEXT_MAX: int = 1000
const HIVE_CONTEXT_MAX: int = 6000
const HIVE_NAME_MAX: int = 40
# A stalled hub must not leave the modal on "Sending..." forever.
const REQUEST_TIMEOUT_SECONDS: float = 15.0

const DesktopCallScreen := preload("res://scripts/DesktopCallScreen.gd")

const TYPES: Array = ["Bug", "Balance", "Confusing UI", "Idea", "Other"]

const BUTTON_W: float = 104.0   # keeps a gap left of the shop's Start Round button (ends x~1160)
const BUTTON_H: float = 30.0
const BUTTON_MARGIN: float = 12.0
# Extra bottom inset so the button clears the StartMenu version label
# (and any other scene's bottom-edge HUD) instead of overlapping it.
const BUTTON_BOTTOM_INSET: float = 36.0
# Where the button sits: bottom-right by default, but in the round (Main) that
# corner is the Debug Menu button, so it moves up into the right column's empty
# band, right-aligned above Save & Quit (x 940..1256, top 694).
const BUTTON_POS_DEFAULT := Vector2(1280.0 - BUTTON_W - BUTTON_MARGIN, 800.0 - BUTTON_H - BUTTON_BOTTOM_INSET)
const BUTTON_POS_BY_SCENE: Dictionary = {
	"Main": Vector2(1256.0 - BUTTON_W, 694.0 - BUTTON_H - 8.0),
}
# In the Shop the space above the button is the last upgrade card and its Buy
# button, so the call indicator and the toast sit under Glossary, above the cards.
const CALL_POS_BY_SCENE: Dictionary = {
	"Shop": Vector2(1256.0 - CALL_IND_W, 212.0),
}
const TOAST_POS_BY_SCENE: Dictionary = {
	"Shop": Vector2(1256.0 - TOAST_W, 212.0 + CALL_IND_H + 6.0),
}
const MODAL_W: float = 520.0
const MODAL_H: float = 650.0   # grown for the "Join a call" section (#349) and its record row (#350)
const TOAST_SECONDS: float = 3.0

# --- Call game state (#349) ---------------------------------------------------
# While a tester is joined to a recorded dev call, the run state goes to the hive
# hub through a CallLink child. This autoload owns the UI (modal section and a
# small indicator), the scene watch, the 30 s snapshot timer and the state
# builder; Main and Shop call `call_event` from one appended line each.
const HIVE_HUB_URL: String = "https://hive-hub.fly.dev"
const CALL_IND_W: float = 172.0
const CALL_IND_H: float = 26.0
const CALL_IND_GAP: float = 6.0
const CALL_SNAPSHOT_SECONDS: float = 30.0
const CALL_FLUSH_KINDS: Array = ["scene", "round_end"]   # sent at once, not on the next 5 s tick
const CALL_VALUE_MAX: int = 80        # the hub drops a string value longer than this
const CALL_LIST_MAX: int = 10         # ... and a list longer than this
const CALL_CODE_HELP: String = "call codes are 6 letters and digits (no 0, 1, O, I or L)"
const CALL_CONSENT: String = "Shares your game state (not your voice or screen) with a recorded studio call."

# --- Call screen recording (#350) ---------------------------------------------
# The record box, the REC indicator (above the call indicator) and the pointer
# ring. CallScreen (a child) owns the recording; this autoload owns when it
# starts and ends (PD6) and what the tester sees (PD8, PD10).
const RECORD_TYPED_NOTE: String = " Typing here is recorded too."
const RECORD_TEXT: String = "Also record the game screen (only the game, no sound). Studio members can watch it for 30 days."
const REC_IND_W: float = 172.0
const REC_IND_H: float = 22.0
const REC_IND_GAP: float = 6.0
const TOAST_W: float = 240.0
const TOAST_H: float = 22.0
const REC_LAYER: int = 105           # above the pickers (100) so Stop always works, below the modal (110)
const RING_LAYER: int = 120          # above the modal (110)
const RING_RADIUS: float = 10.0

var _button: Button
var _modal_layer: CanvasLayer = null
var _request: HTTPRequest
var _feedback_input: TextEdit
var _name_input: LineEdit
var _type_button: OptionButton
var _send_button: Button
var _cancel_button: Button
var _status_label: Label
var _toast_label: Label = null
var _placed_for: Node = null   # the scene the button was last placed for

var call_link: CallLink = null    # null when FEEDBACK_ENABLED is off; tests swap it via use_call_link
var last_call_status: String = ""
var _call_indicator: Panel = null
var _call_ind_dot: Control = null
var _call_ind_label: Label = null
var _call_label: Label = null
var _call_code_input: LineEdit = null
var _call_name_input: LineEdit = null
var _call_join_button: Button = null
var _call_consent: Label = null
var _call_joined_label: Label = null
var _call_leave_button: Button = null
var call_screen: CallScreen = null   # swapped by tests via use_call_screen
var record_seg_ms: int = CallScreen.DEFAULT_SEG_MS   # playtest seg= changes it
var rec_indicator: Panel = null
var pointer_layer: CanvasLayer = null
var upload_note: Panel = null        # "uploading, N left" after a call (#409)
var upload_note_label: Label = null
var _pointer_ring: Control = null
var _ring_last: Vector2 = Vector2(-1, -1)
var _ring_held: bool = false
var _call_record_box: CheckBox = null
var _call_record_text: Label = null
var _record_wanted: bool = false     # the box is ticked
var _rec_started: bool = false       # this overlay started the current CallScreen session
var _joined_code: String = ""        # the call code while joined, else ""
var _call_name_memory: String = ""
var _last_scene_name: String = ""
var _last_base: Dictionary = {}    # base state of the last queued event (snapshot_due compares to it)


func _ready() -> void:
	if not FEEDBACK_ENABLED:
		return
	layer = 50  # above scene UI but below modal pickers (which use 100)
	_build_button()
	_request = HTTPRequest.new()
	_request.timeout = REQUEST_TIMEOUT_SECONDS
	add_child(_request)
	_request.request_completed.connect(_on_request_completed)
	_build_call_indicator()
	use_call_link(CallLink.new())
	use_call_screen(DesktopCallScreen.make())   # the browser recorder, or the desktop one (#409)
	var snapshot_timer := Timer.new()
	snapshot_timer.wait_time = CALL_SNAPSHOT_SECONDS
	snapshot_timer.autostart = true
	snapshot_timer.timeout.connect(_on_snapshot_tick)
	add_child(snapshot_timer)


func _build_button() -> void:
	_button = Button.new()
	_button.text = "Feedback"
	_button.theme_type_variation = "SmallButton"
	_button.add_theme_font_size_override("font_size", 13)
	_button.pressed.connect(_open_modal)
	add_child(_button)
	_place(_button, Rect2(BUTTON_POS_DEFAULT, Vector2(BUTTON_W, BUTTON_H)))


# The autoload outlives scene changes: re-place the button when the scene does.
func _process(_delta: float) -> void:
	_update_ring()
	_update_upload_note()
	if _button == null:
		return
	var scene: Node = get_tree().current_scene
	if scene == _placed_for:
		return
	_placed_for = scene
	var scene_name: String = scene.name if scene != null else ""
	_button.position = button_pos_for(scene_name)
	if _call_indicator != null:
		_call_indicator.position = call_pos_for(scene_name)
	if rec_indicator != null:
		rec_indicator.position = rec_pos_for(scene_name)
	var changed_to: String = scene_event_for(_last_scene_name, scene)
	if changed_to != "":
		_last_scene_name = changed_to
		call_event("scene")


static func button_pos_for(scene_name: String) -> Vector2:
	return BUTTON_POS_BY_SCENE.get(scene_name, BUTTON_POS_DEFAULT)


# The call indicator sits directly above the Feedback button, right-aligned with it
# (not in the Shop, see CALL_POS_BY_SCENE).
static func call_pos_for(scene_name: String) -> Vector2:
	return CALL_POS_BY_SCENE.get(scene_name, button_pos_for(scene_name) + Vector2(BUTTON_W - CALL_IND_W, -(CALL_IND_H + CALL_IND_GAP)))


# The REC indicator sits in the top-right corner, above every scene's HUD (the
# lowest HUD box there starts at y 24): the bottom-right corner is crowded (the
# Shop's last Buy button, the Debug Menu) and V5's screenshot showed REC covering it.
static func rec_pos_for(_scene_name: String) -> Vector2:
	return Vector2(1280.0 - REC_IND_W - 8.0, 1.0)


# Where the toast goes: just above the Feedback button, and above the call
# indicator when that is showing (not in the Shop, see TOAST_POS_BY_SCENE).
static func toast_pos_for(scene_name: String, in_call: bool) -> Vector2:
	if TOAST_POS_BY_SCENE.has(scene_name):
		return TOAST_POS_BY_SCENE[scene_name]
	var p: Vector2 = button_pos_for(scene_name) + Vector2(BUTTON_W - TOAST_W, -26.0)
	if in_call:
		p.y -= CALL_IND_H + CALL_IND_GAP
	return p


func _open_modal() -> void:
	if not FEEDBACK_ENABLED:
		return
	if _modal_layer != null and is_instance_valid(_modal_layer):
		return

	_modal_layer = CanvasLayer.new()
	_modal_layer.layer = 110
	add_child(_modal_layer)

	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = AeroTheme.color("modal_dim")
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_layer.add_child(bg)

	var panel := Panel.new()
	panel.size = Vector2(MODAL_W, MODAL_H)
	panel.position = Vector2((1280.0 - MODAL_W) * 0.5, (800.0 - MODAL_H) * 0.5)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	panel.theme_type_variation = "SheetPanel"
	_modal_layer.add_child(panel)

	var title := Label.new()
	title.text = "Send Feedback"
	title.theme_type_variation = "ScreenTitle"
	title.add_theme_font_size_override("font_size", 20)
	title.position = Vector2(16, 6)
	panel.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Helps us fix bugs and tune balance. Auto-attaches your current run state."
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.theme_type_variation = "SoftLabel"
	subtitle.position = Vector2(16, 36)
	panel.add_child(subtitle)

	var type_label := Label.new()
	type_label.text = "Type"
	type_label.theme_type_variation = "GlassLabel"
	type_label.add_theme_font_size_override("font_size", 13)
	type_label.position = Vector2(16, 64)
	panel.add_child(type_label)

	_type_button = OptionButton.new()
	_type_button.theme_type_variation = "AeroOption"
	_type_button.get_popup().theme_type_variation = "AeroMenu"
	for t in TYPES:
		_type_button.add_item(String(t))
		_type_button.get_popup().set_item_as_radio_checkable(_type_button.item_count - 1, false)   # the button shows the choice
	_type_button.selected = 0
	panel.add_child(_type_button)
	_place(_type_button, Rect2(16, 86, MODAL_W - 32, 30))

	var fb_label := Label.new()
	fb_label.text = "What's up?"
	fb_label.theme_type_variation = "GlassLabel"
	fb_label.add_theme_font_size_override("font_size", 13)
	fb_label.position = Vector2(16, 128)
	panel.add_child(fb_label)

	_feedback_input = TextEdit.new()
	_feedback_input.theme_type_variation = "AeroTextBox"
	_feedback_input.position = Vector2(16, 150)
	_feedback_input.size = Vector2(MODAL_W - 32, 220)
	_feedback_input.placeholder_text = "Describe the bug, idea, or thing that felt off..."
	_feedback_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	panel.add_child(_feedback_input)

	var name_label := Label.new()
	name_label.text = "Your name (optional)"
	name_label.theme_type_variation = "GlassLabel"
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.position = Vector2(16, 380)
	panel.add_child(name_label)

	_name_input = LineEdit.new()
	_name_input.theme_type_variation = "AeroField"
	_name_input.placeholder_text = "(anonymous if blank)"
	_name_input.max_length = HIVE_NAME_MAX   # the hub refuses longer names with a 400
	panel.add_child(_name_input)
	_place(_name_input, call_modal_rects().name_input)

	_build_call_section(panel)

	var rects: Dictionary = call_modal_rects()
	_status_label = Label.new()
	_status_label.theme_type_variation = "GlassLabel"
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", AeroTheme.color("accent_orange"))
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   # the longest messages ran under Cancel
	_status_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(_status_label)
	_place(_status_label, rects.status)

	_cancel_button = Button.new()
	_cancel_button.text = "Cancel"
	_cancel_button.theme_type_variation = "QuietButton"
	_cancel_button.pressed.connect(_close_modal)
	panel.add_child(_cancel_button)
	_place(_cancel_button, rects.cancel)

	_send_button = Button.new()
	_send_button.text = "Send"
	_send_button.theme_type_variation = "PrimaryButton"
	_send_button.pressed.connect(_on_send_pressed)
	panel.add_child(_send_button)
	_place(_send_button, rects.send)

	_feedback_input.grab_focus()
	_refresh_call_section()


# While this window is up, Escape does nothing: How to Play, the Glossary and the
# yes / no question under it would otherwise close on it, unseen (#375).
func _input(event: InputEvent) -> void:
	if _modal_open() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()


func _close_modal() -> void:
	if _modal_layer != null and is_instance_valid(_modal_layer):
		_modal_layer.queue_free()
	_modal_layer = null


func _on_send_pressed() -> void:
	var text: String = _feedback_input.text.strip_edges()
	if text.is_empty():
		_status_label.text = "Please describe the feedback first."
		return
	if HIVE_FEEDBACK_URL != "" and text.length() > HIVE_TEXT_MAX:
		_status_label.text = "Please keep it under %d characters (now %d)." % [HIVE_TEXT_MAX, text.length()]
		return
	_send_button.disabled = true
	_cancel_button.disabled = true
	_status_label.text = "Sending..."

	var type_idx: int = _type_button.selected
	if type_idx < 0 or type_idx >= TYPES.size():
		type_idx = TYPES.size() - 1  # fall back to "Other"
	var type_str: String = String(TYPES[type_idx])
	var name_str: String = _name_input.text.strip_edges()
	var context: String = _build_context()

	if HIVE_FEEDBACK_URL != "":
		var json_body: String = JSON.stringify(hive_payload(type_str, text, name_str, context))
		var json_headers := PackedStringArray(["Content-Type: application/json"])
		var hive_err: int = _request.request(HIVE_FEEDBACK_URL, json_headers, HTTPClient.METHOD_POST, json_body)
		if hive_err != OK:
			_status_label.text = "Couldn't send (network error %d). Try again?" % hive_err
			_send_button.disabled = false
			_cancel_button.disabled = false
		return

	var body_parts: PackedStringArray = PackedStringArray()
	body_parts.append("%s=%s" % [ENTRY_FEEDBACK, text.uri_encode()])
	body_parts.append("%s=%s" % [ENTRY_TYPE, type_str.uri_encode()])
	body_parts.append("%s=%s" % [ENTRY_NAME, name_str.uri_encode()])
	body_parts.append("%s=%s" % [ENTRY_CONTEXT, context.uri_encode()])
	var body: String = "&".join(body_parts)

	if OS.has_feature("web"):
		_submit_via_js(body)
		return

	var headers: PackedStringArray = PackedStringArray(["Content-Type: application/x-www-form-urlencoded"])
	var err: int = _request.request(FORM_POST_URL, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		_status_label.text = "Couldn't send (network error %d). Try again?" % err
		_send_button.disabled = false
		_cancel_button.disabled = false


# The JSON report sent to the hive hub (#204). One flat object so the hub can
# validate it simply; `type` is one of TYPES, `context` is the block from
# _build_context(), `version` maps the report to a merged PR.
static func hive_payload(type_str: String, text: String, name_str: String, context: String) -> Dictionary:
	return {
		"game": "match3",
		"type": type_str,
		"text": text,
		"name": name_str,
		"version": RunData.VERSION,
		"context": context.left(HIVE_CONTEXT_MAX),
	}


# The status line for a finished hive send, or "" when the hub took the report.
# Only a 2xx counts (the hub answers 201); a network, TLS or timeout failure
# arrives as `result` with code 0, and 429 is the hub's rate limit.
static func hive_result_text(result: int, code: int) -> String:
	if result == HTTPRequest.RESULT_TIMEOUT:
		return "The server didn't answer. Try again?"
	if result != HTTPRequest.RESULT_SUCCESS:
		return "Couldn't reach the server (error %d). Try again?" % result
	if code >= 200 and code < 300:
		return ""
	if code == 429:
		return "Too many reports right now. Try again in a few minutes."
	return "Send failed (HTTP %d). Try again?" % code


# Web path: Godot's HTTPRequest issues fetches in CORS mode, and Google Forms'
# formResponse endpoint doesn't return Access-Control-Allow-Origin headers, so
# the browser blocks the response and Godot reports RESULT_CONNECTION_ERROR.
# Bypass it by calling fetch() directly with mode:'no-cors' — the POST still
# reaches Google (form-urlencoded is a "simple" request, no preflight), the
# response just comes back opaque. Fire-and-forget; we optimistically show the
# success toast since the no-cors response carries no status we could inspect.
# Refs: https://developer.mozilla.org/en-US/docs/Web/API/Request/mode#no-cors
func _submit_via_js(body: String) -> void:
	if not Engine.has_singleton("JavaScriptBridge"):
		_status_label.text = "Web bridge unavailable. Try again?"
		_send_button.disabled = false
		_cancel_button.disabled = false
		return
	var js_url: String = JSON.stringify(FORM_POST_URL)
	var js_body: String = JSON.stringify(body)
	var js: String = (
		"fetch(%s,{method:'POST',mode:'no-cors',headers:{'Content-Type':'application/x-www-form-urlencoded'},body:%s})"
		+ ".catch(function(e){console.warn('feedback POST error',e);});"
	) % [js_url, js_body]
	JavaScriptBridge.eval(js, true)
	_close_modal()
	_show_toast("Thanks — feedback sent!")


func _on_request_completed(result: int, code: int, _resp_headers: PackedStringArray, _resp_body: PackedByteArray) -> void:
	# Hive route (native and web): see hive_result_text. Form route (native
	# only; web goes through _submit_via_js): Google Forms returns 200 or a 302
	# to "thanks", so anything in [200, 400) counts as accepted.
	var failed: String
	if HIVE_FEEDBACK_URL != "":
		failed = hive_result_text(result, code)
	elif result != HTTPRequest.RESULT_SUCCESS:
		failed = "Couldn't reach the server (error %d). Try again?" % result
	else:
		failed = "" if (code >= 200 and code < 400) else "Send failed (HTTP %d). Try again?" % code
	if failed == "":
		_close_modal()
		_show_toast("Thanks — feedback sent!")
		return
	if _status_label != null and is_instance_valid(_status_label):
		_status_label.text = failed
	if _send_button != null and is_instance_valid(_send_button):
		_send_button.disabled = false
	if _cancel_button != null and is_instance_valid(_cancel_button):
		_cancel_button.disabled = false


func _show_toast(msg: String) -> void:
	if _button == null:
		return   # no UI built (the headless suite builds the overlay without _ready)
	if _toast_label != null and is_instance_valid(_toast_label):
		_toast_label.queue_free()
	_toast_label = Label.new()
	_toast_label.text = msg
	_toast_label.add_theme_font_size_override("font_size", 13)
	_toast_label.theme_type_variation = "StripLabel"   # its own strip, readable on any screen
	_toast_label.add_theme_color_override("font_color", AeroTheme.color("accent_green"))
	_toast_label.size = Vector2(TOAST_W, TOAST_H)
	var scene: Node = get_tree().current_scene
	_toast_label.position = toast_pos_for(String(scene.name) if scene != null else "", is_in_call())   # clear of the button and the call indicator
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_toast_label)
	var captured: Label = _toast_label
	var t: SceneTreeTimer = get_tree().create_timer(TOAST_SECONDS)
	t.timeout.connect(func() -> void:
		if captured != null and is_instance_valid(captured):
			captured.queue_free()
		if _toast_label == captured:
			_toast_label = null)


# Assembles a human-readable snapshot of the current run for the Context
# field. Plain-text multiline — easier to skim in the Sheet than JSON.
# Best-effort: anything that can't be read from RunData is omitted, not
# faked. The function never throws; if any read fails the line is dropped.
func _build_context() -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Build: %s" % RunData.VERSION)

	var scene_name: String = "(unknown)"
	var scene_node: Node = get_tree().current_scene
	if scene_node != null:
		var path: String = scene_node.scene_file_path
		if path != "":
			scene_name = path.get_file().get_basename()
		else:
			scene_name = scene_node.name
	lines.append("Scene: %s" % scene_name)

	# Run progress
	var ante: int = RunData.get_ante()
	var round_in_ante: int = RunData.get_round_in_ante()
	lines.append("Ante: %d   Round %d  (round %d of %d in ante)" % [
		ante, RunData.round_number, round_in_ante, RunData.ROUNDS_PER_ANTE,
	])
	lines.append("Gold: %d   Swaps remaining: %d" % [RunData.gold, RunData.moves_remaining])

	# Win condition + target
	var win_t: String = RunData.win_condition_type
	var win_line: String = "Win: %s" % win_t
	if win_t == RunData.WIN_SCORE:
		win_line += "   target %d" % RunData.compute_target_for(RunData.WIN_SCORE)
	else:
		win_line += RunData.win_debug_text(win_t)
	lines.append(win_line)
	lines.append("Round stats: %s" % RunData.round_stats_summary(3))
	var cur_st = RunData.round_stats.get("cur", {})
	if cur_st is Dictionary and not cur_st.is_empty():
		lines.append("This round: cas%d lm%d sup%d pop%d bw%d bc%d sw%d" % [
			int(cur_st.get("cascades", 0)), int(cur_st.get("long", 0)),
			int(cur_st.get("supers", 0)), int(cur_st.get("big_pop", 0)),
			int(cur_st.get("best_wave", 0)), int(cur_st.get("best_cascade", 0)),
			int(cur_st.get("swaps", 0)),
		] + RunData.slam_note(cur_st))

	# Boss
	var boss_line: String = "Boss: "
	if RunData.current_boss_id != "":
		boss_line += RunData.current_boss_id
	elif RunData.ante_boss_id != "":
		boss_line += "(non-boss round; this ante's boss is %s)" % RunData.ante_boss_id
	else:
		boss_line += "(none)"
	lines.append(boss_line)

	# Jokers (preserve slot order, mark polished)
	if RunData.joker_slots.is_empty():
		lines.append("Jokers: (none)")
	else:
		var jparts: PackedStringArray = PackedStringArray()
		for i in range(RunData.joker_slots.size()):
			var jid: String = RunData.joker_slots[i]
			var marker: String = ""
			if RunData.polished_joker_id == jid:
				marker = "*"
			var color: int = RunData.joker_color_at(i)   # printed color (#135)
			var suffix: String = ":" + GameUI.shape_name(color) if color >= 0 else ""
			jparts.append("%s%s%s" % [marker, jid, suffix])
		lines.append("Jokers (%d): %s" % [RunData.joker_slots.size(), ", ".join(jparts)])
		if RunData.polished_joker_id != "":
			lines.append("Polished: %s" % RunData.polished_joker_id)

	# Permanent items (stacks)
	if not RunData.permanent_items.is_empty():
		var p_counts: Dictionary = {}
		for iid in RunData.permanent_items:
			p_counts[iid] = int(p_counts.get(iid, 0)) + 1
		var p_parts: PackedStringArray = PackedStringArray()
		for k in p_counts.keys():
			p_parts.append("%dx %s" % [int(p_counts[k]), String(k)])
		lines.append("Items: " + ", ".join(p_parts))

	# Consumables
	if not RunData.consumables.is_empty():
		var c_counts: Dictionary = {}
		for iid in RunData.consumables:
			c_counts[iid] = int(c_counts.get(iid, 0)) + 1
		var c_parts: PackedStringArray = PackedStringArray()
		for k in c_counts.keys():
			c_parts.append("%dx %s" % [int(c_counts[k]), String(k)])
		lines.append("Consumables: " + ", ".join(c_parts))

	# Vouchers
	if RunData.purchased_vouchers.is_empty():
		lines.append("Vouchers: (none)")
	else:
		lines.append("Vouchers: " + ", ".join(RunData.purchased_vouchers))

	return "\n".join(lines)


# --- Call game state (#349) ---------------------------------------------------

# Replace the CallLink child (frees the old one). Tests inject a recording fake;
# null leaves the overlay without a link, which makes every hook a no-op.
func use_call_link(link: CallLink) -> void:
	if call_link != null:
		if call_link.status_changed.is_connected(_on_call_status):
			call_link.status_changed.disconnect(_on_call_status)
		if call_link.state_changed.is_connected(_on_call_state_changed):
			call_link.state_changed.disconnect(_on_call_state_changed)
		if call_link.get_parent() == self:
			remove_child(call_link)
		call_link.queue_free()
	call_link = link
	if link != null:
		link.hub_url = HIVE_HUB_URL
		link.status_changed.connect(_on_call_status)
		link.state_changed.connect(_on_call_state_changed)
		add_child(link)
	_on_call_state_changed()


# True once the hub took the join batch: the tester is in the call.
func is_in_call() -> bool:
	return call_link != null and call_link.is_confirmed()


# The hook the game calls (one appended line each in Main and Shop). A no-op
# unless the tester has joined a call, so it is safe everywhere.
func call_event(kind: String, extra: Dictionary = {}) -> void:
	if call_link == null or not call_link.is_joined():
		return
	var base: Dictionary = call_state()
	_last_base = base
	var state: Dictionary = base.duplicate()
	for k in extra.keys():
		state[str(k)] = _call_value(extra[k])
	call_link.queue_event(kind, state, CALL_FLUSH_KINDS.has(kind))


# Join with a code the caller has already checked (Join button, playtest call=).
func join_call(code: String, who: String) -> void:
	if call_link == null:
		return
	_last_scene_name = _scene_name(_current_scene())
	var base: Dictionary = call_state()
	_last_base = base
	call_link.join(code, who, RunData.VERSION, base)


func leave_call() -> void:
	if call_link == null or not call_link.is_joined():
		return
	call_link.leave(call_state())


# The run state sent with every event: exactly these 11 keys (the `_build_context`
# fields, typed for the hub: numbers, strings and one list of strings).
func call_state() -> Dictionary:
	var scene: Node = _current_scene()
	var win: String = RunData.win_condition_type
	var target: int = RunData.compute_target_for(RunData.WIN_SCORE) if win == RunData.WIN_SCORE else RunData.win_target(win)
	var score: int = 0
	if scene != null:
		var board = scene.get("board")
		if board is Object and board.get("score") != null:
			score = int(board.score)
	return {
		"build": _call_value(RunData.VERSION),
		"scene": _call_value(_scene_name(scene)),
		"ante": RunData.get_ante(),
		"round": RunData.round_number,
		"gold": RunData.gold,
		"moves": RunData.moves_remaining,
		"score": score,
		"target": target,
		"win": _call_value(win),
		"boss": _call_value(RunData.current_boss_id),
		"jokers": call_jokers(RunData.joker_slots),
	}


# The hub drops a whole list over 10 entries, so more than 10 jokers send the
# first nine and "+N more". Each id is cut to the hub's 80-character limit.
static func call_jokers(ids: Array) -> Array:
	var out: Array = []
	if ids.size() <= CALL_LIST_MAX:
		for id in ids:
			out.append(str(id).left(CALL_VALUE_MAX))
		return out
	for i in range(CALL_LIST_MAX - 1):
		out.append(str(ids[i]).left(CALL_VALUE_MAX))
	out.append("+%d more" % (ids.size() - (CALL_LIST_MAX - 1)))
	return out


# A state value the hub keeps whole: strings cut to 80 characters.
static func _call_value(v):
	if v is String:
		return (v as String).left(CALL_VALUE_MAX)
	return v


# A snapshot is only worth sending when the base state changed since the last event.
static func snapshot_due(last_base: Dictionary, base: Dictionary) -> bool:
	return last_base.is_empty() or last_base != base


# The scene name to emit a `scene` event for, or "" for none: a null scene (the
# frame while change_scene_to_file swaps) and an unchanged name are ignored.
static func scene_event_for(last_name: String, scene: Node) -> String:
	if scene == null:
		return ""
	var n: String = _scene_name(scene)
	return "" if n == last_name else n


static func _scene_name(scene: Node) -> String:
	if scene == null:
		return ""
	var path: String = scene.scene_file_path
	return path.get_file().get_basename() if path != "" else str(scene.name)


func _current_scene() -> Node:
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	return tree.current_scene if tree != null else null


func _on_snapshot_tick() -> void:
	if call_link == null or not call_link.is_joined():
		return
	if snapshot_due(_last_base, call_state()):
		call_event("snapshot")


func _on_call_status(text: String) -> void:
	last_call_status = text
	if _modal_open() and _status_label != null:
		_status_label.text = text
	# "Joining..." is only for the modal; every end state also toasts when the modal is closed.
	if text == CallLink.TEXT_ENDED or (text != CallLink.TEXT_JOINING and not _modal_open()):
		_show_toast(text)


func _on_call_state_changed() -> void:
	if _call_indicator != null and is_instance_valid(_call_indicator):
		_call_indicator.visible = is_in_call()
		if call_link != null:
			_call_ind_label.text = "Call %s" % call_link.code()
	_sync_recording()
	_refresh_call_section()


func _modal_open() -> bool:
	return _modal_layer != null and is_instance_valid(_modal_layer)


# Rectangles of the modal controls that matter for the call section, in panel
# coordinates. One source for the build code and the layout test (U1).
static func call_modal_rects() -> Dictionary:
	var w: float = MODAL_W
	return {
		"name_input": Rect2(16, 402, w - 32, 28),
		"call_label": Rect2(16, 442, w - 32, 20),
		"call_code": Rect2(16, 466, 130, 28),
		"call_name": Rect2(154, 466, 240, 28),
		"call_join": Rect2(402, 466, w - 418, 28),
		"call_consent": Rect2(16, 502, w - 32, 32),
		"call_record": Rect2(16, 542, 32, 28),
		"call_record_text": Rect2(52, 540, w - 68, 40),
		"call_joined": Rect2(16, 466, w - 120, 28),
		"call_leave": Rect2(w - 100, 466, 84, 28),
		"status": Rect2(16, MODAL_H - 60, w - 250, 44),
		"cancel": Rect2(w - 226, MODAL_H - 56, 100, 40),
		"send": Rect2(w - 120, MODAL_H - 56, 104, 40),
	}


func _build_call_section(panel: Panel) -> void:
	var r: Dictionary = call_modal_rects()
	_call_label = Label.new()
	_call_label.text = "Join a call (optional)"
	_call_label.theme_type_variation = "GlassLabel"
	_call_label.add_theme_font_size_override("font_size", 13)
	panel.add_child(_call_label)
	_place(_call_label, r.call_label)

	_call_code_input = LineEdit.new()
	_call_code_input.theme_type_variation = "AeroField"
	_call_code_input.placeholder_text = "CODE"
	_call_code_input.max_length = CallLink.CODE_LENGTH
	_call_code_input.text_changed.connect(_on_call_code_changed)
	panel.add_child(_call_code_input)
	_place(_call_code_input, r.call_code)

	_call_name_input = LineEdit.new()
	_call_name_input.theme_type_variation = "AeroField"
	_call_name_input.placeholder_text = "player"
	_call_name_input.max_length = CallLink.NAME_MAX
	_call_name_input.text = _call_name_memory
	panel.add_child(_call_name_input)
	_place(_call_name_input, r.call_name)

	_call_join_button = Button.new()
	_call_join_button.theme_type_variation = "SmallButton"
	_call_join_button.text = "Join"
	_call_join_button.pressed.connect(_on_join_pressed)
	panel.add_child(_call_join_button)
	_place(_call_join_button, r.call_join)

	_call_consent = Label.new()
	_call_consent.text = CALL_CONSENT
	_call_consent.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_call_consent.add_theme_font_size_override("font_size", 11)
	_call_consent.theme_type_variation = "SoftLabel"
	panel.add_child(_call_consent)
	_place(_call_consent, r.call_consent)

	_call_joined_label = Label.new()
	_call_joined_label.theme_type_variation = "GlassLabel"
	_call_joined_label.add_theme_font_size_override("font_size", 13)
	_call_joined_label.clip_text = true
	panel.add_child(_call_joined_label)
	_place(_call_joined_label, r.call_joined)

	_call_leave_button = Button.new()
	_call_leave_button.theme_type_variation = "SmallButton"
	_call_leave_button.text = "Leave"
	_call_leave_button.pressed.connect(leave_call)
	panel.add_child(_call_leave_button)
	_place(_call_leave_button, r.call_leave)

	_call_record_box = CheckBox.new()
	_call_record_box.theme_type_variation = "AeroCheck"
	_call_record_box.toggled.connect(_on_record_toggled)
	panel.add_child(_call_record_box)
	_place(_call_record_box, r.call_record)

	_call_record_text = Label.new()
	_call_record_text.theme_type_variation = "GlassLabel"
	_call_record_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER   # level with its box
	_call_record_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_call_record_text.add_theme_font_size_override("font_size", 11)
	panel.add_child(_call_record_text)
	_place(_call_record_text, r.call_record_text)


# Call it after add_child: outside the tree a control measures itself with the
# default font, grows to that and never shrinks back (Stop was 30 px in a 22 px strip).
static func _place(c: Control, rect: Rect2) -> void:
	c.position = rect.position
	c.size = rect.size
	c.set_deferred("size", rect.size)   # again for the strips: at startup the theme is not filled in yet


# Show the join fields or the "In call" row, whichever fits the link's state.
func _refresh_call_section() -> void:
	if not _modal_open() or _call_label == null or not is_instance_valid(_call_label):
		return
	var joined: bool = call_link != null and call_link.is_joined()
	var idle_controls: Array = [_call_label, _call_code_input, _call_name_input, _call_join_button, _call_consent]
	for c in idle_controls:
		c.visible = not joined
	_call_joined_label.visible = joined
	_call_leave_button.visible = joined
	if call_link == null:
		for c in idle_controls:
			c.visible = false
	if joined:
		_call_joined_label.text = ("In call %s as %s" if call_link.is_confirmed() else "Joining %s as %s...") % [call_link.code(), call_link.player_name()]
	_refresh_record_row()


func _on_call_code_changed(text: String) -> void:
	var up: String = text.to_upper()
	if up != text:
		var caret: int = _call_code_input.caret_column
		_call_code_input.text = up
		_call_code_input.caret_column = caret


func _on_join_pressed() -> void:
	var code: String = CallLink.normalize_code(_call_code_input.text)
	if code == "":
		_status_label.text = CALL_CODE_HELP
		return
	var who: String = _call_name_input.text.strip_edges()
	if who == "":
		who = _name_input.text.strip_edges()
	_call_name_memory = who
	join_call(code, who)


# The always-visible "Call ABC123" indicator with a Leave button. The dot is
# drawn (a bullet glyph above U+00FF would tofu on the web build).
func _build_call_indicator() -> void:
	_call_indicator = Panel.new()
	_call_indicator.size = Vector2(CALL_IND_W, CALL_IND_H)
	_call_indicator.position = call_pos_for("")
	_call_indicator.visible = false
	_call_indicator.mouse_filter = Control.MOUSE_FILTER_STOP
	_call_indicator.theme_type_variation = "StripPanel"
	add_child(_call_indicator)
	_call_ind_dot = Control.new()
	_call_ind_dot.position = Vector2(8, 6)
	_call_ind_dot.size = Vector2(14, 14)
	_call_ind_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_call_ind_dot.draw.connect(func() -> void: _call_ind_dot.draw_circle(Vector2(7, 7), 5.5, AeroTheme.color("rec_dot")))
	_call_indicator.add_child(_call_ind_dot)
	_call_ind_label = Label.new()
	_call_ind_label.theme_type_variation = "GlassLabel"
	_call_ind_label.add_theme_font_size_override("font_size", 13)
	_call_ind_label.position = Vector2(26, 2)
	_call_ind_label.size = Vector2(84, 22)
	_call_ind_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_call_indicator.add_child(_call_ind_label)
	var leave := Button.new()
	leave.text = "Leave"
	leave.theme_type_variation = "SmallButton"
	leave.add_theme_font_size_override("font_size", 12)
	leave.pressed.connect(leave_call)
	_call_indicator.add_child(leave)
	_place(leave, Rect2(CALL_IND_W - 58, 2, 54, CALL_IND_H - 4))


# --- Call screen recording (#350) ---------------------------------------------

# Replace the CallScreen child (frees the old one). Tests inject a fake page.
func use_call_screen(screen: CallScreen) -> void:
	if call_screen != null:
		if call_screen.recording_changed.is_connected(_on_recording_changed):
			call_screen.recording_changed.disconnect(_on_recording_changed)
		if call_screen.status_changed.is_connected(_on_call_status):
			call_screen.status_changed.disconnect(_on_call_status)
		if call_screen.get_parent() == self:
			remove_child(call_screen)
		call_screen.queue_free()
	call_screen = screen
	_rec_started = false
	_record_wanted = false
	if screen != null:
		screen.recording_changed.connect(_on_recording_changed)
		screen.status_changed.connect(_on_call_status)
		add_child(screen)
	_ensure_rec_ui()
	_refresh_record_row()


func _is_recording() -> bool:
	return call_screen != null and call_screen.is_recording()


# True while the record box is ticked.
func record_wanted() -> bool:
	return _record_wanted


# Tick or untick the record box (the modal's box, the REC Stop button and the
# playtest key all come here). Ticking waits for the call to be confirmed.
func set_record_wanted(on: bool) -> void:
	if not on:
		_record_wanted = false
		if _rec_started:
			_rec_started = false
			call_screen.stop()   # the current segment is finished and uploaded, then off
		_refresh_record_row()
		return
	if call_screen == null or call_screen.is_blocked() or not call_screen.available():
		_record_wanted = false
		if call_screen != null and not call_screen.is_blocked():
			_on_call_status(call_screen.unavailable_text())
		_refresh_record_row()
		return
	_record_wanted = true
	_sync_recording()
	_refresh_record_row()


func _on_record_toggled(on: bool) -> void:
	set_record_wanted(on)


# The call state changed: end the recording when the call is over (or is another
# call), start it once the join is confirmed and the box is ticked.
func _sync_recording() -> void:
	if call_screen == null:
		return
	var joined: bool = call_link != null and call_link.is_joined()
	var code: String = call_link.code() if joined else ""
	var ended: bool = _joined_code != "" and code != _joined_code
	_joined_code = code
	if ended:
		# The call ended (or the tester joined another): consent is per call.
		_record_wanted = false
		_rec_started = false
		call_screen.end_call()
		_refresh_record_row()
	if joined and call_link.is_confirmed():
		call_screen.set_confirmed_call(call_link.code(), call_link.player_name())
	if not joined or not call_link.is_confirmed() or not _record_wanted:
		return
	if call_screen.is_recording() or call_screen.is_draining() or call_screen.is_blocked():
		return   # a re-tick during the drain starts when the drain ends
	if call_screen.start(call_link.code(), call_link.player_name(), record_seg_ms):
		_rec_started = true
	else:
		_record_wanted = false
		_refresh_record_row()


func _on_recording_changed() -> void:
	if _rec_started and not call_screen.is_recording():
		# The node stopped itself (a closed call, the call's limit).
		_rec_started = false
		_record_wanted = false
	_sync_recording()
	_refresh_record_row()


# The record box, its text, the REC indicator and the pointer ring follow the state.
func _refresh_record_row() -> void:
	var recording: bool = _is_recording()
	if rec_indicator != null and is_instance_valid(rec_indicator):
		rec_indicator.visible = recording
	if pointer_layer != null and is_instance_valid(pointer_layer):
		pointer_layer.visible = recording and call_screen.needs_pointer_ring()
		if _pointer_ring != null:
			_pointer_ring.queue_redraw()
	if not _modal_open() or _call_record_box == null or not is_instance_valid(_call_record_box):
		return
	var shown: bool = call_link != null and (call_screen == null or call_screen.has_page())
	_call_record_box.visible = shown
	_call_record_text.visible = shown
	if not shown:
		return
	var blocked: bool = call_screen != null and call_screen.is_blocked()
	var usable: bool = call_screen != null and not blocked and call_screen.available()
	_call_record_box.disabled = not usable
	_call_record_box.set_pressed_no_signal(_record_wanted)
	if blocked:
		_call_record_text.text = CallScreen.TEXT_ENDED
	elif usable:
		_call_record_text.text = RECORD_TEXT + (RECORD_TYPED_NOTE if _record_wanted else "")
	else:
		_call_record_text.text = call_screen.unavailable_text() if call_screen != null else CallScreen.TEXT_UNAVAILABLE


func _ensure_rec_ui() -> void:
	if rec_indicator == null:
		rec_indicator = Panel.new()
		rec_indicator.size = Vector2(REC_IND_W, REC_IND_H)
		rec_indicator.position = rec_pos_for("")
		rec_indicator.visible = false
		rec_indicator.mouse_filter = Control.MOUSE_FILTER_STOP
		rec_indicator.theme_type_variation = "StripPanel"
		var rec_layer := CanvasLayer.new()
		rec_layer.layer = REC_LAYER
		add_child(rec_layer)
		rec_layer.add_child(rec_indicator)
		var dot := Control.new()
		dot.position = Vector2(8, 6)
		dot.size = Vector2(14, 14)
		dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
		dot.draw.connect(func() -> void: dot.draw_circle(Vector2(7, 7), 5.5, AeroTheme.color("rec_dot")))
		rec_indicator.add_child(dot)
		var label := Label.new()
		label.text = "REC"
		label.theme_type_variation = "GlassLabel"
		label.add_theme_font_size_override("font_size", 13)
		label.position = Vector2(26, 2)
		label.size = Vector2(84, 22)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rec_indicator.add_child(label)
		var stop := Button.new()
		stop.text = "Stop"
		stop.add_theme_font_size_override("font_size", 12)
		stop.theme_type_variation = "SmallButton"
		stop.pressed.connect(set_record_wanted.bind(false))
		rec_indicator.add_child(stop)
		_place(stop, Rect2(REC_IND_W - 58, 2, 54, REC_IND_H - 4))
	if upload_note == null:
		# The desktop recorder's own count is off with its badge. It takes the REC
		# strip's corner: REC shows only in a call, this only outside one.
		upload_note = Panel.new()
		upload_note.size = Vector2(REC_IND_W, REC_IND_H)
		upload_note.position = rec_pos_for("")
		upload_note.visible = false
		upload_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		upload_note.theme_type_variation = "StripPanel"
		var note_layer := CanvasLayer.new()
		note_layer.layer = REC_LAYER
		add_child(note_layer)
		note_layer.add_child(upload_note)
		upload_note_label = Label.new()
		upload_note_label.theme_type_variation = "GlassLabel"
		upload_note_label.add_theme_font_size_override("font_size", 13)
		upload_note_label.position = Vector2(8, 2)
		upload_note_label.size = Vector2(REC_IND_W - 16, 18)
		upload_note_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		upload_note_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		upload_note.add_child(upload_note_label)
	if pointer_layer == null:
		pointer_layer = CanvasLayer.new()
		pointer_layer.layer = RING_LAYER
		pointer_layer.visible = false
		add_child(pointer_layer)
		_pointer_ring = Control.new()
		_pointer_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
		_pointer_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pointer_ring.draw.connect(_draw_ring)
		pointer_layer.add_child(_pointer_ring)


# Quitting loses what is not uploaded yet, so say how much is left after a call.
func _update_upload_note() -> void:
	if upload_note == null or not is_instance_valid(upload_note):
		return
	var in_call: bool = call_link != null and call_link.is_joined()
	var left: int = 0 if in_call or call_screen == null else call_screen.pending_uploads()
	upload_note.visible = left > 0
	if left > 0:
		upload_note_label.text = "uploading, %d left" % left


# The ring is drawn by Godot, so it is part of the canvas the video records.
func _draw_ring() -> void:
	var p: Vector2 = _pointer_ring.get_local_mouse_position()
	_pointer_ring.draw_arc(p, RING_RADIUS, 0.0, TAU, 32, AeroTheme.color("ring_edge"), 4.0, true)
	_pointer_ring.draw_arc(p, RING_RADIUS, 0.0, TAU, 32, AeroTheme.color("ring"), 2.0, true)
	if _ring_held:
		_pointer_ring.draw_circle(p, RING_RADIUS - 3.0, Color(AeroTheme.color("ring"), 0.9))


func _update_ring() -> void:
	if pointer_layer == null or not pointer_layer.visible or _pointer_ring == null or not _pointer_ring.is_inside_tree():
		return
	var mouse: Vector2 = _pointer_ring.get_local_mouse_position()
	var held: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	if mouse != _ring_last or held != _ring_held:
		_ring_last = mouse
		_ring_held = held
		_pointer_ring.queue_redraw()

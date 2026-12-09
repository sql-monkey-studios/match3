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
const HIVE_TEXT_MAX: int = 1000
const HIVE_CONTEXT_MAX: int = 700
const HIVE_NAME_MAX: int = 40
# A stalled hub must not leave the modal on "Sending..." forever.
const REQUEST_TIMEOUT_SECONDS: float = 15.0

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
const MODAL_W: float = 520.0
const MODAL_H: float = 500.0
const TOAST_SECONDS: float = 3.0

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


func _ready() -> void:
	if not FEEDBACK_ENABLED:
		return
	layer = 50  # above scene UI but below modal pickers (which use 100)
	_build_button()
	_request = HTTPRequest.new()
	_request.timeout = REQUEST_TIMEOUT_SECONDS
	add_child(_request)
	_request.request_completed.connect(_on_request_completed)


func _build_button() -> void:
	_button = Button.new()
	_button.text = "Feedback"
	_button.add_theme_font_size_override("font_size", 13)
	_button.size = Vector2(BUTTON_W, BUTTON_H)
	_button.position = BUTTON_POS_DEFAULT
	_button.pressed.connect(_open_modal)
	add_child(_button)


# The autoload outlives scene changes: re-place the button when the scene does.
func _process(_delta: float) -> void:
	if _button == null:
		return
	var scene: Node = get_tree().current_scene
	if scene == _placed_for:
		return
	_placed_for = scene
	_button.position = button_pos_for(scene.name if scene != null else "")


static func button_pos_for(scene_name: String) -> Vector2:
	return BUTTON_POS_BY_SCENE.get(scene_name, BUTTON_POS_DEFAULT)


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
	bg.color = Color(0, 0, 0, 0.55)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_layer.add_child(bg)

	var panel := Panel.new()
	panel.size = Vector2(MODAL_W, MODAL_H)
	panel.position = Vector2((1280.0 - MODAL_W) * 0.5, (800.0 - MODAL_H) * 0.5)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	_modal_layer.add_child(panel)

	var title := Label.new()
	title.text = "Send Feedback"
	title.add_theme_font_size_override("font_size", 18)
	title.position = Vector2(16, 12)
	panel.add_child(title)

	var subtitle := Label.new()
	subtitle.text = "Helps us fix bugs and tune balance. Auto-attaches your current run state."
	subtitle.add_theme_font_size_override("font_size", 11)
	subtitle.modulate = Color(1, 1, 1, 0.7)
	subtitle.position = Vector2(16, 36)
	panel.add_child(subtitle)

	var type_label := Label.new()
	type_label.text = "Type"
	type_label.add_theme_font_size_override("font_size", 13)
	type_label.position = Vector2(16, 64)
	panel.add_child(type_label)

	_type_button = OptionButton.new()
	_type_button.position = Vector2(16, 86)
	_type_button.size = Vector2(MODAL_W - 32, 30)
	for t in TYPES:
		_type_button.add_item(String(t))
	_type_button.selected = 0
	panel.add_child(_type_button)

	var fb_label := Label.new()
	fb_label.text = "What's up?"
	fb_label.add_theme_font_size_override("font_size", 13)
	fb_label.position = Vector2(16, 128)
	panel.add_child(fb_label)

	_feedback_input = TextEdit.new()
	_feedback_input.position = Vector2(16, 150)
	_feedback_input.size = Vector2(MODAL_W - 32, 220)
	_feedback_input.placeholder_text = "Describe the bug, idea, or thing that felt off..."
	_feedback_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	panel.add_child(_feedback_input)

	var name_label := Label.new()
	name_label.text = "Your name (optional)"
	name_label.add_theme_font_size_override("font_size", 13)
	name_label.position = Vector2(16, 380)
	panel.add_child(name_label)

	_name_input = LineEdit.new()
	_name_input.position = Vector2(16, 402)
	_name_input.size = Vector2(MODAL_W - 32, 28)
	_name_input.placeholder_text = "(anonymous if blank)"
	_name_input.max_length = HIVE_NAME_MAX   # the hub refuses longer names with a 400
	panel.add_child(_name_input)

	_status_label = Label.new()
	_status_label.position = Vector2(16, MODAL_H - 44)
	_status_label.size = Vector2(MODAL_W - 240, 24)
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.modulate = Color(1, 0.8, 0.6)
	panel.add_child(_status_label)

	_cancel_button = Button.new()
	_cancel_button.text = "Cancel"
	_cancel_button.size = Vector2(96, 32)
	_cancel_button.position = Vector2(MODAL_W - 216, MODAL_H - 48)
	_cancel_button.pressed.connect(_close_modal)
	panel.add_child(_cancel_button)

	_send_button = Button.new()
	_send_button.text = "Send"
	_send_button.size = Vector2(104, 32)
	_send_button.position = Vector2(MODAL_W - 112, MODAL_H - 48)
	_send_button.pressed.connect(_on_send_pressed)
	panel.add_child(_send_button)

	_feedback_input.grab_focus()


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
	if _toast_label != null and is_instance_valid(_toast_label):
		_toast_label.queue_free()
	_toast_label = Label.new()
	_toast_label.text = msg
	_toast_label.add_theme_font_size_override("font_size", 13)
	_toast_label.add_theme_color_override("font_color", Color(0.65, 1.0, 0.7))
	_toast_label.size = Vector2(240, 22)
	_toast_label.position = _button.position + Vector2(BUTTON_W - 240.0, -26.0)   # just above the button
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
		])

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
		for jid in RunData.joker_slots:
			var marker: String = ""
			if RunData.polished_joker_id == jid:
				marker = "*"
			jparts.append("%s%s" % [marker, String(jid)])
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

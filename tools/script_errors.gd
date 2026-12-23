extends Logger
## Collects script errors while the test runners work (#384). A GDScript error
## only aborts the function it is in: the caller goes on with an empty result, so
## a runner that looks at results alone counts a broken check as passed.
## tests/run.gd and tools/scenario_runner.gd register one with OS.add_logger.
## push_error / push_warning are left out: some checks cause them on purpose.

const MAX_KEPT: int = 200   # a broken cascade logs hundreds

var _lock := Mutex.new()    # Godot may log from any thread
var _found: Array[String] = []


# Never print in here: it would log again.
func _log_error(_function: String, file: String, line: int, code: String, rationale: String,
		_editor_notify: bool, error_type: int, script_backtraces: Array[ScriptBacktrace]) -> void:
	var text: String = rationale if rationale != "" else code
	if error_type != ERROR_TYPE_SCRIPT and not text.contains("Failed to load script"):
		return
	var at: String = "%s:%d" % [file, line]
	for trace in script_backtraces:
		if trace.get_frame_count() > 0:
			at = "%s:%d" % [trace.get_frame_file(0), trace.get_frame_line(0)]
			break
	_lock.lock()
	if _found.size() < MAX_KEPT:
		_found.append("script error: %s (%s)" % [text, at])
	_lock.unlock()


# The errors since the last call, each one once.
func take() -> Array[String]:
	_lock.lock()
	var out: Array[String] = []
	for e in _found:
		if not out.has(e):
			out.append(e)
	_found.clear()
	_lock.unlock()
	return out

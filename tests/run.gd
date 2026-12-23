extends SceneTree

# Headless test entry point. Run:
#   godot --headless --path . -s tests/run.gd
# Prints one line per check and "N passed, M failed"; exits non-zero on failure.
# The suite lives in tests/suite.gd and is loaded at runtime: autoload names
# (RunData) are not yet compile-time identifiers while a -s script itself is
# being compiled, so the suite must not be a static dependency of this file.
# A script error fails the run even when every check that still ran passed (#384).


var _errors


# Before the autoloads are created, so their errors are caught too.
func _init() -> void:
	_errors = load("res://tools/script_errors.gd").new()
	OS.add_logger(_errors)


func _initialize() -> void:
	var script = load("res://tests/suite.gd")
	var code: int = 1
	if script != null and script.can_instantiate():
		code = script.new().run()
	await process_frame   # the autoloads' _ready runs after this function's first part
	var found: Array = _errors.take()
	OS.remove_logger(_errors)
	for e in found:
		print("FAIL  " + e)
	if not found.is_empty():
		print("FAILED: %d script error(s); the tests they stopped did not finish" % found.size())
		code = 1
	quit(code)

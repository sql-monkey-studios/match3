extends SceneTree

# Headless test entry point. Run:
#   godot --headless --path . -s tests/run.gd
# Prints one line per check and "N passed, M failed"; exits non-zero on failure.
# The suite lives in tests/suite.gd and is loaded at runtime: autoload names
# (RunData) are not yet compile-time identifiers while a -s script itself is
# being compiled, so the suite must not be a static dependency of this file.


func _initialize() -> void:
	var suite = load("res://tests/suite.gd").new()
	quit(suite.run())

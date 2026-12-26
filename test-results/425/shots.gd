# Screenshots of the dolphin mid-leap (#425): the title screen by day and night,
# and a round. Needs a window (not --headless); point APPDATA at a scratch folder:
#   godot --path . -s test-results/425/shots.gd
extends SceneTree
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var s = load("res://test-results/425/shots_body.gd")
	var b = s.new()
	await b.run(self)
	quit(0)

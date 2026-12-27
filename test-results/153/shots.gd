# Screenshots of the Virus tile (#153): all six colors, plain and with shiny, charged,
# frozen and jelly, by day and by night; the hint as one appears; and one popping.
# Needs a window (not --headless); point APPDATA at a scratch folder:
#   godot --path . -s test-results/153/shots.gd
extends SceneTree


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var b = load("res://test-results/153/shots_body.gd").new()
	await b.run(self)
	quit(0)

# Screenshots of the three starter upgrades (#485): the shop cards by day and night,
# a round start with a super and with a wildcard, and a repaint. Needs a window (not
# --headless); point APPDATA at a scratch folder:
#   godot --path . -s test-results/485/shots.gd
extends SceneTree


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var b = load("res://test-results/485/shots_body.gd").new()
	await b.run(self)
	quit(0)

# Plays one full round of the real Main scene and saves start and end screenshots.
extends SceneTree
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var s = load("res://test-results/388/play_body.gd")
	var b = s.new()
	await b.run(self)
	quit(0)

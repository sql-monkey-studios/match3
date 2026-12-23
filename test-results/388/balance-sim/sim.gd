extends SceneTree
var b
func _initialize() -> void:
	_go.call_deferred()
func _go() -> void:
	var s = load("res://test-results/388/balance-sim/body.gd")
	b = s.new()
	await b.run(self)
	quit(0)

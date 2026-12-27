extends SceneTree
# Times the swap searches (#461): godot --headless --path . -s test-results/461/hint_times.gd
func _process(_d: float) -> bool:
	load("res://test-results/461/hint_times_body.gd").new().run()
	quit()
	return true

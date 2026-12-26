extends SceneTree

# Writes down what the goal panel shows for every round goal, and with a window also
# takes a picture of it in both moods. It finds the lines by where they are, not by
# node name, so the old and the new code can be compared.
#   godot --headless --path . -s test-results/473/goals_dump.gd -- --out=<file.txt>
#   godot --path . -s test-results/473/goals_dump.gd -- --shots=<file.png>


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	await load("res://test-results/473/goals_dump_body.gd").new().run(self)
	quit()

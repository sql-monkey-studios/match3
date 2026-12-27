extends SceneTree

# Writes down every visible control on the round, shop and challenge screens (place,
# size, text, font size, color, hover text, joker slot), and with a window also takes a
# picture of each, so the screens can be compared before and after a cleanup.
#   godot --headless --path . --quit-after 20000 -s test-results/467/screens_dump.gd -- --out=<file.txt>
#   godot --path . --quit-after 20000 -s test-results/467/screens_dump.gd -- --shots=<folder>


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	await load("res://test-results/467/screens_dump_body.gd").new().run(self)
	quit()

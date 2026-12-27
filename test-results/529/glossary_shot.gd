extends SceneTree

# Screenshots of the Glossary (#529) by day and by night, from the title screen and the
# shop, at the top and scrolled. Needs a window; saves no game:
#   APPDATA=$(mktemp -d) godot --path . -s test-results/529/glossary_shot.gd


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var dir: String = (get_script() as Script).resource_path.get_base_dir()
	var body = load(dir + "/glossary_shot_body.gd").new()
	body.tree = self
	quit(await body.run(dir))

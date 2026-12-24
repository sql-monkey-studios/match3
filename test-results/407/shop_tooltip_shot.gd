extends SceneTree

# Screenshot of a shop with Magnet's hover text up, and a check that no hover text
# shows under the open Glossary (#407). Needs a window; saves no game:
#   HOME=$(mktemp -d) godot --path . -s test-results/407/shop_tooltip_shot.gd


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var dir: String = (get_script() as Script).resource_path.get_base_dir()
	var body = load(dir + "/shop_tooltip_shot_body.gd").new()
	body.tree = self
	quit(await body.run(dir + "/shop_magnet_tooltip.png"))

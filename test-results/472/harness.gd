extends SceneTree
# Throwaway (match3 #472): plays seeded sessions through the real Main scene and
# prints every state change, to compare the refactor with its base.
var _suite

func _initialize() -> void:
	_main.call_deferred()

func _main() -> void:
	var path: String = (get_script() as Script).resource_path.get_base_dir() + "/body.gd"
	_suite = load(path).new()
	_suite.tree = self
	quit(await _suite.run())

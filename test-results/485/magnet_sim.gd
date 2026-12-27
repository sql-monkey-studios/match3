extends SceneTree

# Starter upgrade measurement (#485, plan step 5), adapted from test-results/407/.
# Never writes a save (PlaytestBoot.no_save); run it with a throwaway user folder as
# well (APPDATA on Windows, HOME elsewhere), so no user:// file of yours is touched:
#   godot --headless --fixed-fps 1 --path . -s test-results/485/magnet_sim.gd -- \
#       shard=0 of=10 rounds=600 budget=100000 out=rows_0.csv
# (run shards 0..9 side by side), then print the tables from their rows:
#   godot --headless --path . -s test-results/485/magnet_sim.gd -- report=rows_0.csv,...
# only=0,1,2 plays just those loadouts (positions in LOADOUTS).
# out= and report= paths are relative to the project folder or absolute.
# The committed magnet_rows.csv is the shard files joined: seeds 0-599.
# The body is loaded at runtime: autoload names are not compile-time
# identifiers while a -s script itself is being compiled.


func _initialize() -> void:
	_go.call_deferred()


func _go() -> void:
	var dir: String = (get_script() as Script).resource_path.get_base_dir()
	var body = load(dir + "/magnet_sim_body.gd").new()
	body.tree = self
	await body.run()
	quit()

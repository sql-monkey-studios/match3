extends SceneTree
## Headless scenario runner: plays the named situations in scripts/Scenarios.gd
## against the real game and checks the result. The same scenarios open for a
## human with `godot --path . -- --playtest scenario=<name>`.
##
##   godot --headless --path . -s tools/scenario_runner.gd -- --all
##   godot --headless --path . -s tools/scenario_runner.gd -- --scenario=mirror_row_clearer
##   godot --headless --path . -s tools/scenario_runner.gd -- --scenarios=a,b
##   godot --headless --path . -s tools/scenario_runner.gd -- --list
##
## For each scenario (tools/scenario_suite.gd): seed the RNG so refills are the
## same every run, set the run up (Scenarios.apply_setup), open Main.tscn, lay
## out the scenario's board, check that board has no match yet, reset the round
## stats, make the scenario's swap through Board._try_swap (the path a click
## takes), wait for the cascade to settle, then check `expect` against
## RunData.round_stats.cur. Ends with "N passed, M failed, T total"; exit code
## 1 on any failure, 2 on bad arguments or an unknown scenario name. Saving is
## off for the whole run, so it never touches the real saved game.
##
## The body lives in tools/scenario_suite.gd and is loaded at runtime: autoload
## names (RunData) are not compile-time identifiers while a -s script compiles.


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var suite = load("res://tools/scenario_suite.gd").new(self)
	var code: int = await suite.run()
	quit(code)

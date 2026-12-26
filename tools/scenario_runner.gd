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
## RunData.round_stats.cur. A script error during a check fails it, and so does a
## check that takes over CHECK_LIMIT_MS (tools/script_errors.gd, #384). A wait that
## reaches its frame limit fails its check too, and so does an unknown or misspelt
## key in `expect` (#465).
## Ends with "N passed, M failed, T total"; exit code 1 on any failure, 2 on bad arguments or an unknown scenario name. Saving is
## off for the whole run, so it never touches the real saved game.
##
## The body lives in tools/scenario_suite.gd and is loaded at runtime: autoload
## names (RunData) are not compile-time identifiers while a -s script compiles.


const CHECK_LIMIT_MS: int = 120000   # far above the slowest check: only one that hangs gets here

var _errors
var _suite


# Before the autoloads are created, so their errors are caught too.
func _init() -> void:
	_errors = load("res://tools/script_errors.gd").new()
	OS.add_logger(_errors)


func _initialize() -> void:
	_main.call_deferred()


func _main() -> void:
	var early: Array = _errors.take()
	if not early.is_empty():
		_stop("the game's scripts broke while starting", early)
		return
	var script = load("res://tools/scenario_suite.gd")
	if script == null or not script.can_instantiate():
		_stop("tools/scenario_suite.gd did not load", _errors.take())
		return
	_suite = script.new(self)
	_suite.errors = _errors
	var code: int = await _suite.run()
	# run() takes every error it lives to see, so one left here cut run() itself short.
	var left: Array = _errors.take()
	if not left.is_empty():
		_stop("the run stopped early", left)
		return
	OS.remove_logger(_errors)
	quit(code)


func _process(_delta: float) -> bool:
	if _suite != null and Time.get_ticks_msec() - _suite.last_report_ms > CHECK_LIMIT_MS:
		_stop("a check never finished; the last one that did was '%s'" % _suite.last_reported, _suite.gave_up + _errors.take())
	return false


func _stop(why: String, errors: Array) -> void:
	print("FAIL  %s" % why)
	for e in errors:
		print("      " + e)
	OS.remove_logger(_errors)
	_suite = null
	quit(1)

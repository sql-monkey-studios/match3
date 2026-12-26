extends SceneTree

# Writes down what CallLink and CallScreen decide for every answer the hub could
# give: each request result, each HTTP status from 0 to 599 and each flag, plus the
# back-off steps and the limits. Two versions with the same rules give the same file.
#   godot --headless --path . -s test-results/473/answers_dump.gd -- --out=<file>


func _initialize() -> void:
	var link: GDScript = load("res://scripts/CallLink.gd")
	var screen: GDScript = load("res://scripts/CallScreen.gd")
	var out: String = ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out = arg.trim_prefix("--out=")
	var lines: PackedStringArray = []
	for result in range(HTTPRequest.RESULT_TIMEOUT + 1):
		for code in range(600):
			lines.append("screen %d %d: %s" % [result, code, screen.decide(result, code, 7)])
			for accepted in [-1, 0, 1]:
				for confirmed in [false, true]:
					for is_join in [false, true]:
						lines.append("link %d %d %d %s %s: %s" % [result, code, accepted, confirmed, is_join, link.decide(result, code, 7, accepted, confirmed, is_join)])
	for step in range(-1, 9):
		lines.append("back-off %d: %d %d" % [step, link.backoff_seconds(step), screen.backoff_seconds(step)])
	for value in ["", "Retry-After: 12", "retry-after:3", "Retry-After: soon", "Retry-After: 0", "Retry-After: 99999", "X: 5"]:
		var headers := PackedStringArray([value])
		lines.append("header '%s': %d %d" % [value, link.retry_after_seconds(headers), screen.retry_after_seconds(headers)])
	lines.append("too old: %d %d" % [link.MAX_AGE_MS, screen.MAX_AGE_MS])
	var file := FileAccess.open(out, FileAccess.WRITE)
	file.store_string("\n".join(lines) + "\n")
	file.close()
	print("%d lines written" % lines.size())
	quit()

extends RefCounted
## The outside parts of the desktop recorder add-on, for the headless suite (#409):
## its clock, its native library and its transport. The suite hands them to the
## add-on's own call_recorder.gd, so no library is called and nothing is sent.
## Loaded at runtime.


class Clock extends RefCounted:
	var wall: int = int(Time.get_unix_time_from_system() * 1000.0)

	func now_ms() -> int:
		return wall

	func mono_us() -> int:
		return 1000000   # no wait, back-off or slow-machine window ever passes


class Native extends RefCounted:
	var clock: Clock
	var usable := true    # what the platform checks answer
	var start_ok := true  # false: the library refuses to start
	var made: Array = []

	func _init(c: Clock) -> void:
		clock = c

	func available() -> bool:
		return usable

	func make() -> Object:
		var instance := Instance.new()
		instance.clock = clock
		instance.start_ok = start_ok
		made.append(instance)
		return instance

	func game_picture(_node: Node) -> Dictionary:
		return {"handle": 1, "width": 1280, "height": 800}

	func blank_picture() -> Dictionary:
		return {"handle": 2, "width": 854, "height": 480}


class Instance extends RefCounted:
	var clock: Clock
	var start_ok := true
	var folder := ""
	var running := false
	var _out: Array = []
	var _files := 0

	func start(p_folder: String, _w: int, _h: int, _fps: int, _kbps: int) -> bool:
		folder = p_folder
		running = start_ok
		if running:
			DirAccess.make_dir_recursive_absolute(folder)
		return running

	func capture(_handle: int, _w: int, _h: int) -> void:
		pass

	# A finished one-minute segment, with its file, for the next poll().
	func segment() -> void:
		var path := folder.path_join("seg-%d-%d.mp4" % [get_instance_id(), _files])
		_files += 1
		var file := FileAccess.open(path, FileAccess.WRITE)
		file.store_string("video")
		file.close()
		_out.append({"path": path, "at": clock.wall - 60000, "dur": 60000, "bytes": 5, "error": ""})

	func poll() -> Array:
		var got := _out
		_out = []
		return got

	func stop() -> void:
		running = false

	func stats() -> Dictionary:
		return {"running": running, "finished": not running, "reason": "" if start_ok else "refused by the test"}


class Transport extends RefCounted:
	var sent: Array = []   # every request, {url, at, file, headers}
	var _answer: Dictionary = {}

	func send(request: Dictionary) -> int:
		sent.append(request.duplicate())
		return OK

	func respond(code: int) -> void:
		_answer = {"result": HTTPRequest.RESULT_SUCCESS, "code": code, "retry_after": 10}

	func poll() -> Dictionary:
		var answer := _answer
		_answer = {}
		return answer

	func cancel() -> void:
		_answer = {}

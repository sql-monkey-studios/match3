extends Node

# Dynamic music (#170). Autoload "Music". Plays whatever stem files exist in
# STEM_DIR as synchronized looping layers (sorted by file name: the first is
# the always-on base, later ones fade in as the round goes well) and sets each
# layer's volume from MusicIntensity. The soundtrack is human-composed (#171),
# so the repo ships no stems: with an empty STEM_DIR this node does nothing.
# Drop stems named in play order (01_base.ogg, 02_drums.ogg, ...) of equal
# length so they loop in sync.

const STEM_DIR: String = "res://assets/music/stems"
const STEM_EXTENSIONS: Array = ["ogg", "wav", "mp3"]
const SILENT_DB: float = -80.0

var model: MusicIntensity = MusicIntensity.new()
var players: Array = []   # AudioStreamPlayer, one per stem, index = layer
var active: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_process(false)


# Stem resource paths in layer order. Exports list imported files as
# "<name>.<ext>.import" / ".remap", so those suffixes are folded back to the
# resource path.
static func find_stems(dir: String = STEM_DIR) -> Array:
	var out: Array = []
	if not DirAccess.dir_exists_absolute(dir):
		return out
	for f in DirAccess.get_files_at(dir):
		var name: String = f
		for suffix in [".import", ".remap"]:
			if name.ends_with(suffix):
				name = name.trim_suffix(suffix)
		if name.get_extension().to_lower() in STEM_EXTENSIONS and not out.has(dir.path_join(name)):
			out.append(dir.path_join(name))
	out.sort()
	return out


# Make a stem loop. OGG and MP3 have `loop`; a WAV loops through loop_mode and
# needs its end frame (#468). A WAV imported with its own loop points keeps them.
static func set_looping(stream: AudioStream) -> void:
	if stream is AudioStreamWAV:
		var wav := stream as AudioStreamWAV
		if wav.loop_mode == AudioStreamWAV.LOOP_DISABLED:
			wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
			wav.loop_begin = 0
			wav.loop_end = roundi(wav.get_length() * wav.mix_rate)
	elif "loop" in stream:
		stream.loop = true


# Start a round. `target` is the round's score target (0 for non-score goals).
func begin_round(target: int) -> void:
	model.reset()
	model.on_score(0, target)
	_ensure_players()
	active = not players.is_empty()
	set_process(active)
	for p in players:
		p.volume_db = SILENT_DB
		p.play()


func end_round() -> void:
	active = false
	set_process(false)
	for p in players:
		p.stop()
	model.reset()


func on_score(score: int, target: int) -> void:
	model.on_score(score, target)


func on_wave() -> void:
	model.on_wave()


func on_move_made() -> void:
	model.on_move_made()


func _process(delta: float) -> void:
	apply_levels(model.step(delta))


# Set every layer's volume for intensity `level`.
func apply_levels(level: float) -> void:
	for i in players.size():
		var g: float = MusicIntensity.layer_gain(i, players.size(), level)
		players[i].volume_db = linear_to_db(g) if g > 0.0 else SILENT_DB


func _ensure_players() -> void:
	if not players.is_empty():
		return
	for path in find_stems():
		var stream: AudioStream = load(path)
		if stream == null:
			continue
		set_looping(stream)
		var p := AudioStreamPlayer.new()
		p.stream = stream
		p.volume_db = SILENT_DB
		add_child(p)
		players.append(p)

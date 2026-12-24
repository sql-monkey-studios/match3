extends Node

# Sound effects in the water-and-glass style (#426). Autoload "Sfx". All four
# sounds are synthesised here, once each, into an AudioStreamWAV: no audio files,
# nothing to credit. Decoration only: never await a call, it changes no game
# state and draws no random numbers. Settings.sfx_level() turns it down or off.

signal played(kind: String, pitch: float)

const PLIP: String = "plip"     # the player's swap
const POP: String = "pop"       # candies popping, once per pop event
const CLINK: String = "clink"   # a glass shell breaks, a super candy forms
const CHIME: String = "chime"   # a follow-on cascade wave

const MIX_RATE: int = 32000
const PLAYERS: int = 8          # sounds that can overlap without cutting off
const QUIET_DB: float = -12.0
# Semitones over the base note for cascade waves 1, 2, 3...: major pentatonic.
# The last one is the ceiling.
const CHIME_STEPS: Array = [0, 2, 4, 7, 9, 12, 14, 16, 19, 21, 24]
const HISTORY_CAP: int = 64
const FADE_SECONDS: float = 0.006

# The sounds started, newest last: {"kind", "pitch", "volume_db", "audible"}, read
# back from the player. For checks.
var history: Array = []

var _streams: Dictionary = {}   # kind -> AudioStreamWAV
var _players: Array = []        # AudioStreamPlayer
var _next: int = 0
var _frame_played: Dictionary = {}   # kind -> the process frame it last started in


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for kind in [PLIP, POP, CLINK, CHIME]:
		stream(kind)   # built at start-up, not in the middle of the first cascade


func plip() -> void:
	_play(PLIP)


func pop() -> void:
	_play(POP)


func clink() -> void:
	_play(CLINK)


# `depth` is the cascade wave: 1 for the first follow-on.
func chime(depth: int) -> void:
	_play(CHIME, chime_pitch(depth))


static func chime_pitch(depth: int) -> float:
	var step: int = CHIME_STEPS[clampi(depth - 1, 0, CHIME_STEPS.size() - 1)]
	return pow(2.0, step / 12.0)


# One sound of a kind per frame: several shells breaking at once clink once.
func _play(kind: String, pitch: float = 1.0) -> void:
	var level: String = Settings.sfx_level()
	if level == Settings.SFX_OFF or not is_inside_tree():
		return
	var frame: int = Engine.get_process_frames()
	if _frame_played.get(kind, -1) == frame:
		return
	_frame_played[kind] = frame
	var player: AudioStreamPlayer = _free_player()
	player.stream = stream(kind)
	player.pitch_scale = pitch
	player.volume_db = QUIET_DB if level == Settings.SFX_QUIET else 0.0
	player.play()
	history.append({"kind": kind, "pitch": player.pitch_scale, "volume_db": player.volume_db,
			"audible": player.playing and player.stream == stream(kind)})
	if history.size() > HISTORY_CAP:
		history.pop_front()
	played.emit(kind, pitch)


# An idle player, or the one that started longest ago.
func _free_player() -> AudioStreamPlayer:
	if _players.size() < PLAYERS:
		var made := AudioStreamPlayer.new()
		add_child(made)
		_players.append(made)
		return made
	for i in PLAYERS:
		var p: AudioStreamPlayer = _players[(_next + i) % PLAYERS]
		if not p.playing:
			_next = (_next + i + 1) % PLAYERS
			return p
	var oldest: AudioStreamPlayer = _players[_next]
	_next = (_next + 1) % PLAYERS
	return oldest


# --- Synthesis ---------------------------------------------------------------

func stream(kind: String) -> AudioStreamWAV:
	if not _streams.has(kind):
		match kind:
			PLIP:
				# A drop: a high sine that falls quickly.
				_streams[kind] = _wav(_sweep(0.13, 1500.0, 650.0, 32.0), 0.30)
			POP:
				# A bubble: a quick upward sweep.
				_streams[kind] = _wav(_sweep(0.09, 260.0, 920.0, 30.0), 0.42)
			CLINK:
				# Glass: inharmonic partials that die away fast.
				_streams[kind] = _wav(_ring(0.24, [[2093.0, 1.0, 22.0], [3301.0, 0.7, 30.0],
						[4837.0, 0.45, 40.0], [6451.0, 0.25, 55.0]]), 0.24)
			CHIME:
				# A small bell on C5; chime() raises it with pitch_scale.
				_streams[kind] = _wav(_ring(0.6, [[523.25, 1.0, 6.0], [1046.5, 0.45, 9.0],
						[1444.2, 0.25, 12.0], [2825.5, 0.1, 18.0]]), 0.28)
	return _streams.get(kind)


# A sine gliding from `from_hz` to `to_hz` with an exponential decay.
static func _sweep(seconds: float, from_hz: float, to_hz: float, decay: float) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * MIX_RATE))
	var phase: float = 0.0
	for i in out.size():
		var t: float = float(i) / MIX_RATE
		phase += TAU * from_hz * pow(to_hz / from_hz, t / seconds) / MIX_RATE
		out[i] = sin(phase) * exp(-decay * t) * minf(1.0, t / 0.004)
	return out


# A struck body: `partials` are [hz, level, decay].
static func _ring(seconds: float, partials: Array) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * MIX_RATE))
	for i in out.size():
		var t: float = float(i) / MIX_RATE
		var sum: float = 0.0
		for p in partials:
			sum += sin(TAU * p[0] * t) * p[1] * exp(-p[2] * t)
		out[i] = sum * minf(1.0, t / 0.002)
	return out


# Mono 16-bit, scaled so its loudest sample is `peak` of full scale, with a short
# fade at the end so it stops without a click.
static func _wav(samples: PackedFloat32Array, peak: float) -> AudioStreamWAV:
	var loudest: float = 0.000001
	for v in samples:
		loudest = maxf(loudest, absf(v))
	var fade: float = FADE_SECONDS * MIX_RATE
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		var gain: float = peak / loudest * minf(1.0, (samples.size() - 1 - i) / fade)
		data.encode_s16(i * 2, int(samples[i] * gain * 32767.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.data = data
	return wav

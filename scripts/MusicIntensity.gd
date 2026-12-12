extends RefCounted
class_name MusicIntensity

# Pure model behind dynamic music (#170): turns round performance into one
# 0..1 intensity value and maps it onto N stacked music layers. No audio and
# no nodes in here, so it is unit-testable headless; Music.gd drives the players.
#
# Intensity target = W_SCORE * round progress (score / target)
#                  + W_CASCADE * cascade depth of the swap in flight (capped)
#                  + W_STREAK * streak of consecutive cascading swaps (capped).
# The live value rises fast (ATTACK per second) and falls slowly (RELEASE per
# second) so the music builds with a good run and does not flicker.

const W_SCORE: float = 0.5        # @balance share of intensity from score progress
const W_CASCADE: float = 0.3      # @balance share from the current swap's cascade depth
const W_STREAK: float = 0.2       # @balance share from the cascading-swap streak
const CASCADE_CAP: int = 5        # @balance waves in one swap that max the cascade share
const STREAK_CAP: int = 5         # @balance cascading swaps in a row that max the streak share
const CASCADING_WAVES: int = 2    # a swap with this many waves or more counts toward the streak
const ATTACK: float = 0.6         # @balance intensity gained per second while below target
const RELEASE: float = 0.12       # @balance intensity lost per second while above target
const LAYER_FADE: float = 0.25    # width of the intensity band over which a layer fades in

var intensity: float = 0.0
var progress: float = 0.0
var cascade_depth: int = 0
var streak: int = 0


func reset() -> void:
	intensity = 0.0
	progress = 0.0
	cascade_depth = 0
	streak = 0


# Round progress from the score; a target of 0 (non-score win conditions) gives 0.
func on_score(score: int, target: int) -> void:
	progress = clampf(float(score) / float(target), 0.0, 1.0) if target > 0 else 0.0


# One scored cascade wave of the swap in flight.
func on_wave() -> void:
	cascade_depth += 1


# The swap has fully resolved: bank it into the streak and clear its cascade.
func on_move_made() -> void:
	if cascade_depth >= CASCADING_WAVES:
		streak += 1
	else:
		streak = 0
	cascade_depth = 0


func target_intensity() -> float:
	var c: float = minf(float(cascade_depth), float(CASCADE_CAP)) / float(CASCADE_CAP)
	var s: float = minf(float(streak), float(STREAK_CAP)) / float(STREAK_CAP)
	return clampf(W_SCORE * progress + W_CASCADE * c + W_STREAK * s, 0.0, 1.0)


# Move the live intensity toward the target by `delta` seconds; returns it.
func step(delta: float) -> float:
	var t: float = target_intensity()
	if intensity < t:
		intensity = minf(t, intensity + ATTACK * delta)
	else:
		intensity = maxf(t, intensity - RELEASE * delta)
	return intensity


# Gain 0..1 of layer `index` of `count`. Layer 0 is the base and always plays;
# layer i fades in across the band [i/count, i/count + LAYER_FADE].
static func layer_gain(index: int, count: int, level: float) -> float:
	if count <= 0 or index < 0 or index >= count:
		return 0.0
	if index == 0:
		return 1.0
	var start: float = float(index) / float(count)
	return clampf((level - start) / LAYER_FADE, 0.0, 1.0)

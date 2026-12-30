class_name FishSwim
extends RefCounted
## How a fish moves its body, worked out from how it really travels through the water.
##  * Tail beats follow the speed: one beat carries a fish about 0.7 of its length, at any speed (Bainbridge 1958;
##    0.6 to 0.8 measured). Beats are added up step by step, so a change of speed never makes the tail jump.
##  * A wave runs back along the body, hardly there at the head and a tenth of the length wide at the tail
##    (Videler & Hess 1984).
##  * When it isn't in a hurry it beats two or three times and then glides, body straight (burst and coast).
##  * It bends into its turns.
##  * The tail fin isn't driven at all: it hangs on the stalk, the water pushes against it and a spring (its rays) brings
##    it back. So it trails behind every beat, streams out in a glide and swings on a little when the fish stops.

const STRIDE := 0.7                                   # body lengths per beat
const WAVY := ["eel", "loach", "shark"]               # these swim with more of the body, and never stop beating

var phase := 0.0
var freq := 1.0                # beats a second
var amp := 0.3                 # 1 = steady swimming
var turn := 0.0
var fin := 0.0                 # the tail fin against the stalk, radians
var fin_v := 0.0
var tip := 0.0                 # the soft edge of the fin, which comes last
var stalk := 0.0               # sideways place of the tail stalk, in body lengths
var gliding := false
var left := 1.0                # beats, or seconds of gliding, to go
var pace := 0.0                # body lengths a second
var _ahead := Vector3.ZERO
var wavy := false
var soft := 1.0                # long flowing tails give more
var k := 6.283                 # waves along the body
var _sh := 0.0
var steps := 0.0               # wings of a ray

func _init(shape: String, start: float) -> void:
	phase = start
	wavy = shape in WAVY
	soft = {"betta": 1.8, "fancy": 1.8, "guppy": 1.5, "angel": 1.2}.get(shape, 1.0)
	k = 9.0 if wavy else 6.283

## len = the fish's real length, ahead = where it points, hold = 0..1 how still it holds its tail
func step(delta: float, speed: float, len: float, ahead: Vector3, curl: float, tremble: float, hold: float) -> void:
	delta = minf(delta, 0.1)
	if delta <= 0.0:
		return
	var now := speed / maxf(len, 0.01)
	var push := (now - pace) / 0.18                    # speeding up (body lengths a second, each second)
	pace += (now - pace) * (1.0 - exp(-delta / 0.18))
	# beat, or glide
	var want := clampf(pace / STRIDE, 0.7, 7.5)
	var wide := clampf(0.3 + pace * 0.42, 0.3, 1.0) + clampf(push * 0.06, 0.0, 0.5)
	if wavy or pace > 3.2 or push > 2.5:
		gliding = false
		left = maxf(left, 1.0)
	else:
		left -= delta * (1.0 if gliding else freq)
		if left <= 0.0:
			gliding = not gliding
			left = randf_range(0.35, 0.9) if gliding else float(randi_range(2, 3))
		if gliding:
			wide = 0.06
		else:
			want *= 1.2
	wide *= 1.0 - hold
	amp += (wide - amp) * (1.0 - exp(-delta / (0.16 if wide > amp else 0.3)))
	freq += (want - freq) * (1.0 - exp(-delta / 0.25))
	phase = fmod(phase + TAU * freq * delta, TAU * 1000.0)
	steps = fmod(steps + (2.2 + 1.6 * minf(pace, 1.6)) * delta, TAU * 1000.0)
	# into the turn
	var flat := Vector3(ahead.x, 0, ahead.z)
	var bend := 0.0
	if flat.length() > 0.01:
		flat = flat.normalized()
		if _ahead != Vector3.ZERO:
			bend = clampf(-_ahead.signed_angle_to(flat, Vector3.UP) / delta * 0.05, -0.13, 0.13)
		_ahead = flat
	turn += (bend + curl * 0.2 - turn) * (1.0 - exp(-delta / (0.05 if curl != 0.0 else 0.13)))
	# the stalk, and the fin that hangs on it
	var was := stalk
	_sh = fmod(_sh + delta * 40.0, TAU * 1000.0)      # courting fish tremble
	stalk = sway() * sin(phase) + tremble * 0.016 * sin(_sh) + turn
	var side := (stalk - was) / delta                 # body lengths a second, sideways
	var along := maxf(pace, 0.8)
	var pushed := -atan2(side, along) * 0.55 * soft + turn * 1.4
	var n := ceili(delta / 0.012)
	var d := delta / n
	for i in n:                                      # a spring in water: nearly dead beat
		fin_v += ((pushed - fin) * 420.0 / soft - fin_v * 34.0) * d
		fin += fin_v * d
	fin = clampf(fin, -0.75, 0.75)
	tip += (fin - tip) * (1.0 - exp(-delta / (0.07 * soft)))

## Half the width of the tail stalk's swing, in body lengths.
func sway() -> float:
	return (0.062 if not wavy else 0.08) * amp

func slope() -> float:                              # the way the stalk points at this moment
	return -cos(phase) * sway() * k + turn * 1.2

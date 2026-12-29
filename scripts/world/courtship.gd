class_name Courtship
extends RefCounted
## Leads a pair of fish through what their species really does: courting, laying the eggs, looking after them.
## The breeding itself (when, how many) is in tank.gd; this is what you see of it when you stand at the glass.
##
## A "date" is {m, f, acts, i, t, c, u, spot, out, egg, both}: c = where they meet, u = the line between them.
## The fish asks step() what to do while its state is "mate".

const STYLE := {
	# lock lips and tug to and fro, show off side by side, clean a leaf; then she lays row by row and he follows
	"angelfish": {"show": ["meet", "kiss", "side", "kiss", "clean"], "lay": ["clean", "rows"], "care": "both"},
	"discus": {"show": ["bow", "side", "shiver", "clean"], "lay": ["clean", "rows"], "care": "both"},
	"ram": {"show": ["shiver", "side", "clean"], "lay": ["clean", "rows"], "care": "both"},
	"kribensis": {"show": ["shiver", "bow", "clean"], "lay": ["clean", "rows"], "care": "both"},
	"clownfish": {"show": ["race", "side", "clean"], "lay": ["clean", "rows"], "care": "m"},
	"black_clown": {"show": ["race", "side", "clean"], "lay": ["clean", "rows"], "care": "m"},
	# the male builds a nest of bubbles, wraps himself round her under it and carries the eggs up
	"betta": {"show": ["shiver", "nest"], "lay": ["nest", "wrap", "gather", "wrap", "gather"], "care": "m"},
	"dwarf_gourami": {"show": ["shiver", "nest"], "lay": ["nest", "wrap", "gather", "wrap", "gather"], "care": "m"},
	"pearl_gourami": {"show": ["side", "nest"], "lay": ["nest", "wrap", "gather", "wrap", "gather"], "care": "m"},
	# her nose against his side: the T; then she sticks the eggs on the glass
	"cory": {"show": ["race", "tee"], "lay": ["tee", "stick", "tee", "stick"], "care": ""},
	"yellow_lab": {"show": ["shiver", "circle"], "lay": ["circle"], "care": ""},
	"zebra_danio": {"show": ["race"], "lay": ["race", "press"], "care": ""},
	"cherry_barb": {"show": ["shiver", "race"], "lay": ["race", "press"], "care": ""},
	"guppy": {"show": ["shiver", "dart"], "lay": ["shiver", "dart"], "care": ""},
	"platy": {"show": ["shiver", "dart"], "lay": ["shiver", "dart"], "care": ""},
	"molly": {"show": ["shiver", "dart"], "lay": ["shiver", "dart"], "care": ""},
	"swordtail": {"show": ["shiver", "dart"], "lay": ["shiver", "dart"], "care": ""},
	"cherry_shrimp": {"show": ["swirl"], "lay": ["swirl"], "care": ""},
	"mystery_snail": {"show": ["ride"], "lay": ["ride"], "care": ""},
}
const LONG := {"meet": 2.6, "kiss": 5.0, "side": 5.0, "clean": 6.0, "rows": 20.0, "bow": 5.0, "shiver": 5.0, "race": 5.0, "nest": 7.0,
	"wrap": 5.5, "gather": 4.5, "tee": 4.5, "stick": 3.5, "circle": 9.0, "press": 3.0, "dart": 3.5, "swirl": 8.0, "ride": 18.0, "fan": 14.0}
const CALM := ["wander", "school", "hover", "pair", "court", "patrol", "play", "current", "chase", "pick", "rest", "host", "go_plant", "thread", "graze", "nibble", "root", "sift", "air", "flare", "flee", "peck", "bury"]

var tank
var dates := []
var rest := {}          # species -> seconds until the next show
var fresh := {}         # clutch being laid: {egg, shown 0..1}
var _tick := 0.0

func _init(p_tank) -> void:
	tank = p_tank

func process(delta: float) -> void:
	for d in dates.duplicate():
		if not _alive(d):
			_end(d)
			continue
		_advance(d, delta)
		if d.m != null and d.f != null and d.i < d.acts.size() and not d.acts[d.i] in ["kiss", "wrap", "ride"]:
			_apart(d.m, d.f, delta, 0.05 * delta if not d.lock and d.wait > 2.0 else 0.0)
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 1.0
	for sp in rest:
		rest[sp] = float(rest[sp]) - 1.0
	if tank.cam_d > 5.0 or tank.feeding:
		return
	for sp in tank.td.get("court", {}):
		if dates.is_empty() and STYLE.has(sp) and float(rest.get(sp, 3.0)) <= 0.0:
			rest[sp] = randf_range(10.0, 22.0)
			start(sp, "show")
		elif not rest.has(sp):
			rest[sp] = randf_range(2.0, 8.0)
	for e in tank.td.get("eggs", []):
		if fresh.get("egg") != e and STYLE.has(e.sp) and STYLE[e.sp].care != "" and float(rest.get(e.sp, 0.0)) <= 0.0:
			if not dates.any(func(d): return d.egg == e):
				start(e.sp, "care", e)

## How deep two bodies are inside each other (metres, sideways), and which way b has to go.
static func overlap(a, b) -> Array:
	var fa: Vector3 = -a.transform.basis.z.normalized() * a.L * 0.42
	var fb: Vector3 = -b.transform.basis.z.normalized() * b.L * 0.42
	var c := Geometry3D.get_closest_points_between_segments(a.position - fa, a.position + fa, b.position - fb, b.position + fb)
	var d: Vector3 = c[1] - c[0]
	# bodies taper to nose and tail
	var ta := sqrt(maxf(0.1, 1.0 - pow(c[0].distance_to(a.position) / (a.L * 0.5), 2.0)))
	var tb := sqrt(maxf(0.1, 1.0 - pow(c[1].distance_to(b.position) / (b.L * 0.5), 2.0)))
	var tall: float = (a._bh * ta + b._bh * tb) * 0.46
	if absf(d.y) >= tall:
		return [0.0, Vector3.ZERO]
	var wide: float = (a._bw * ta + b._bw * tb) * 0.46 * sqrt(1.0 - pow(d.y / tall, 2.0))
	var flat := Vector3(d.x, 0, d.z)
	if flat.length() < 0.0005:
		flat = a.transform.basis.x.normalized() * 0.0005
	return [maxf(0.0, wide - flat.length()), flat.normalized()]

func _apart(a, b, delta: float, over: float) -> void:
	var o := overlap(a, b)
	if o[0] <= 0.0:
		return
	var by: Vector3 = o[1] * minf(o[0] * 0.5, delta * 0.12) + Vector3(0, over if b.position.y >= a.position.y else -over, 0)      # in each other's way: one goes over the other
	a.position = tank.clamp_point(a.position - by, minf(a.L * 0.1, 0.02))
	b.position = tank.clamp_point(b.position + by, minf(b.L * 0.1, 0.02))

func _alive(d: Dictionary) -> bool:
	for k in ["m", "f"]:
		var x = d[k]
		if x == null and d.acts == ["fan"]:
			continue
		if x == null or not is_instance_valid(x) or x.mate != self or x.state != "mate" or x.data.dead:
			return false
	return true

func _end(d: Dictionary) -> void:
	dates.erase(d)
	if fresh.get("egg") == d.egg and d.egg != null:
		fresh = {}
		tank._refresh_eggs()
	for k in ["m", "f"]:
		var x = d[k]
		if x != null and is_instance_valid(x) and x.state == "mate" and x.date == d:
			x._pick_action()
			x.ease_t = 1.5

func _free(sp: String, sex: String):
	var out := []
	for x in tank.fish_nodes:
		if is_instance_valid(x) and x.data.sp == sp and not x.data.dead and not x.data.sick and not Game.is_fry(x.data) \
				and Game.fish_sex(x.data) == sex and x.state in CALM and x.food_alert <= 0.0:
			out.append(x)
	return null if out.is_empty() else out.pick_random()

## what: "show" (courting), "lay" (the spawning itself, with its clutch) or "care" (minding the eggs).
func start(sp: String, what: String, egg = null) -> bool:
	var st: Dictionary = STYLE[sp]
	var m = _free(sp, "m") if what != "care" or st.care != "f" else null
	var f = _free(sp, "f") if what != "care" or st.care == "both" else null
	if what == "care":
		if m == null and f == null:
			return false
	elif m == null or f == null:
		return false
	var one = m if m != null else f
	var acts: Array = ["fan"] if what == "care" else st[what].duplicate()
	var d := {"m": m, "f": f, "sp": sp, "acts": acts, "i": 0, "t": 0.0, "wait": 0.0, "egg": egg, "spot": Vector3.ZERO, "out": Vector3.BACK, "lock": false, "c": Vector3.ZERO, "u": Vector3.RIGHT}
	if egg != null:
		d.spot = Vector3(egg.x, egg.y, egg.z)
		d.out = Vector3(egg.get("ox", 0.0), egg.get("oy", 0.0), egg.get("oz", 1.0))
	else:
		var s: Array = tank.egg_place(String(Data.BREED.get(sp, {}).get("spot", "floor")))
		d.spot = s[0]
		d.out = s[1]
	if not _find_room(d, one):
		return false
	for x in [m, f]:
		if x != null:
			x._pick_action()          # lets go of whatever it was doing
			x.state = "mate"
			x.mate = self
			x.date = d
			x.focus = null
			x.timer = 60.0
	dates.append(d)
	if what == "lay" and egg != null:
		fresh = {"egg": egg, "shown": 0.0}
		tank._refresh_eggs()
	return true

## Acts for which a fish may go right up to a surface.
func up_close(d: Dictionary) -> bool:
	return not d.is_empty() and d.acts[mini(d.i, d.acts.size() - 1)] in ["clean", "rows", "stick", "fan"]

## An open patch of water for two, preferably across the view.
func _find_room(d: Dictionary, x) -> bool:
	var other = d.f if d.f != null else x
	var L: float = maxf(x.L, other.L)
	var mid: Vector3 = (x.position + other.position) * 0.5
	for k in range(24):
		var u := Vector3.RIGHT.rotated(Vector3.UP, randf_range(-0.5, 0.5) * (1.0 if k < 12 else 3.0))
		var c: Vector3 = tank.clamp_point(mid + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-0.4, 1)) * L * (0.5 + k * 0.25), L * 0.8)
		c.x = clampf(c.x, -tank.W * 0.5 + L * 1.3, tank.W * 0.5 - L * 1.3)
		var tall: float = L * (0.72 if x.sp.shape in x.SAIL_FINS else 0.3)      # room for the long fins, above and below
		var low: float = tank.floor_y() + tall
		var high: float = minf(maxf(tank.water_h - tall - 0.02, 0.0), minf(x._highest(), other._highest()) - 0.025)
		c.y = clampf(c.y, low, high) if low < high else (tank.floor_y() + tank.water_h) * 0.5
		var ok := true
		for q in [-1.2, -0.55, 0.0, 0.55, 1.2]:
			ok = ok and not tank.inside_decor(c + u * L * q, L * 0.35)
			if absf(q) > 0.0:
				ok = ok and not tank.inside_decor(c + u.cross(Vector3.UP) * L * q * 0.7, L * 0.25)
		if ok:
			d.c = c
			d.u = -u if d.m != null and d.f != null and (d.m.position - d.f.position).dot(u) > 0.0 else u       # nobody has to swap sides
			return true
	return false

func _advance(d: Dictionary, delta: float) -> void:
	var act: String = d.acts[d.i]
	d.wait += delta
	if _ready(d, act):
		d.lock = true
	if d.lock:
		d.t += delta
	if act == "rows" and fresh.get("egg") == d.egg and d.egg != null:
		_show(clampf((d.t + 1.0) / (LONG.rows - 2.0), 0.0, 1.0))
	elif act in ["gather", "stick", "press"] and fresh.get("egg") == d.egg and d.egg != null and d.t > 1.5:
		_show(1.0 if d.i >= d.acts.size() - 1 else 0.5)
	if d.t > LONG[act] or d.wait > LONG[act] + (9.0 if act != "ride" else 60.0):      # snails take their time
		d.i += 1
		d.t = 0.0
		d.wait = 0.0
		d.lock = false
		if d.i >= d.acts.size():
			if act == "fan":
				rest[d.sp] = randf_range(2.0, 6.0)
			_end(d)

func _show(k: float) -> void:
	if k - float(fresh.shown) > 0.08 or k >= 1.0 and fresh.shown < 1.0:
		fresh.shown = k
		tank._refresh_eggs()

## Both in position? Until then the clock of the act stands still.
func _ready(d: Dictionary, act: String) -> bool:
	if d.lock or act in ["race", "swirl", "nest", "gather", "dart", "fan", "stick"]:
		return true
	if act == "kiss":
		return d.m._mouth().distance_to(d.f._mouth()) < d.m.L * 0.13
	if act == "ride":
		return d.m.position.distance_to(d.f.position) < d.f.L * 1.2
	if d.wait > 13.0 and not act in ["ride", "kiss"]:
		d.forced = d.get("forced", 0) + 1
		return true
	if d.wait > 4.0 and not act in ["ride", "kiss"] and d.m.vel.length() < d.m.L * 0.25 and d.f.vel.length() < d.f.L * 0.25:
		return true                  # as close as they'll get: something is in the way
	for x in [d.m, d.f]:
		if x.position.distance_to(x.target) > x.L * (0.3 if act != "rows" else 0.7):
			# side by side at one small spot they can't both be dead on it
			if not (act == "clean" and d.wait > 3.0 and x.position.distance_to(x.target) < x.L * 0.7):
				return false
	return true

# ------------------------------------------------------------------ the moves
## Steers one fish. Returns [speed, exact movement].
func step(x, _delta: float, spd: float) -> Array:
	var d: Dictionary = x.date
	if d.is_empty() or d.i >= d.acts.size():
		return [spd, false]
	var he: bool = x == d.m
	var o = d.f if he else d.m
	var L: float = x.L
	var u: Vector3 = d.u
	var c: Vector3 = d.c
	var t: float = d.t
	var s := -1.0 if he else 1.0         # he's on the near side of the line, she on the far side
	x.curl = 0.0
	x.roll = 0.0
	x.mate_o = -1.0
	match d.acts[d.i]:
		"meet", "bow":                   # nose to nose, all fins spread; cichlids bow
			x.look_dir = -u * s
			x.target = c + u * s * L * 0.85
			if d.acts[d.i] == "bow":
				var dip := maxf(0.0, sin(t * 2.4 + (0.0 if he else PI)))
				x.look_dir.y = -0.75 * dip
				x.quiver = 0.5 if dip > 0.6 else 0.0
			return _to(x, spd)
		"kiss":                          # lips locked, tugging each other to and fro
			var tug := 0.0
			var face := u
			if d.lock:
				tug = sin(t * 2.3) * 0.13 + sin(t * 5.1) * 0.03
				face = u.rotated(Vector3.UP, sin(t * 1.5) * 0.16)
			x.look_dir = -face * s + Vector3(0, 0.05 * sin(t * 3.1), 0)
			var lips: Vector3 = c + u * tug * L
			var far: float = x._mouth().distance_to(lips)
			var facing: float = (-x.transform.basis.z.normalized()).dot(-face * s)
			if not d.lock and (facing < 0.97 or absf(x._mouth().y - lips.y) > L * 0.05):
				x.target = c + u * s * L * 0.72 + Vector3(0, x.position.y - x._mouth().y, 0)       # line up first
				return _to(x, spd)
			x.mate_o = 0.55 + 0.2 * sin(t * 7.0 + s) if far < L * 0.12 else 0.8
			x.target = x.position + lips - face * s * L * 0.04 - x._mouth()
			return [maxf(spd * 0.8, 0.05) if far > L * 0.1 else 0.12, true]
		"side":                          # flank to flank, fins up, beating their tails at each other
			var drift := u * sin(t * 0.7) * L * 0.5
			var across := u.cross(Vector3.UP)
			if not d.has("flank") or d.flank[0] != d.i:       # each stays on the side it is already on
				d.flank = [d.i, -1.0 if (d.m.position - d.f.position).dot(across) > 0.0 else 1.0]
			across *= d.flank[1]
			x.look_dir = u
			x.target = c + drift + across * s * (x._bw * 0.5 + o._bw * 0.5 + L * 0.12) * 0.75 + u * s * L * 0.08
			x.quiver = 0.8 if d.lock and fmod(t + (0.0 if he else 1.1), 2.2) < 0.9 else 0.0
			return _to(x, spd * 1.2)
		"shiver":                        # he bends and trembles across her path; she turns her belly to him
			if he:
				var fwd: Vector3 = -o.transform.basis.z.normalized()
				fwd.y = 0.0
				x.target = o.position + fwd.normalized() * (o.L * 0.55 + x._bw + 0.01)
				x.look_dir = fwd.cross(Vector3.UP)
				if d.lock:
					x.quiver = 1.0
					x.curl = 0.5
				return _to(x, spd * 1.5)
			x.target = c + Vector3(0, sin(t * 1.2) * L * 0.05, 0)
			x.look_dir = u * 1.0
			x.roll = 0.25 * sin(t * 1.4) if d.lock else 0.0
			return _to(x, spd * 0.6)
		"clean":                         # both scrub the chosen spot with their mouths
			var al: Vector3 = _along(d.out)
			if not d.has("flank") or d.flank[0] != d.i:       # nobody has to swap sides here either
				d.flank = [d.i, -1.0 if (d.m.position - d.f.position).dot(al) > 0.0 else 1.0]
			var side: Vector3 = al * d.flank[1] * s * L * 0.22
			var nip := absf(sin(t * 5.5 + s)) * L * 0.09
			x.look_dir = _facing(d.out)
			x.mate_o = 0.2 + 0.6 * absf(cos(t * 5.5 + s))
			return _mouth_at(x, d.spot + side + d.out * (nip + 0.002), d.out, spd)
		"rows":                          # she glides over the spot leaving a row of eggs, he follows and fertilizes them
			var turn := fmod(t, 5.0) / 2.5          # 0..1 her pass, 1..2 his
			var mine: bool = turn < 1.0 if not he else turn >= 1.0
			var k := fmod(turn, 1.0)
			var way := Vector3.UP if absf(d.out.y) < 0.7 else u
			var level := _along(d.out)
			if mine and d.lock:
				x.target = d.spot + d.out * (maxf(x._bw, x._bh * (0.9 if absf(d.out.y) >= 0.7 else 0.0)) * 0.5 + 0.003) + way * lerpf(-0.4, 0.4, k) * L * 0.6
				x.look_dir = level + Vector3.UP * (0.8 if way == Vector3.UP else 0.0)
				x.quiver = 0.35
				return [maxf(spd * 0.7, 0.05), true]
			x.target = d.spot + d.out * L * 0.75 + level * s * L * (1.4 if x.sp.shape in x.SAIL_FINS else 1.15)
			x.look_dir = d.spot - x.position
			return _to(x, spd)
		"fan":                           # hangs in front of the eggs, fanning fresh water over them; chases off visitors
			var turnd: float = 0.35 if d.m != null and d.f != null else 0.0
			var bubbles: bool = Data.BREED.get(d.sp, {}).get("spot", "") == "nest"
			var o2: Vector3 = Vector3(0, -1, 0) if bubbles else d.out
			x.target = d.spot + (o2 + _along(o2) * s * turnd * 1.6).normalized() * L * 0.72 + Vector3(0, sin(t * 2.0 + s) * L * 0.03, 0)
			x.look_dir = d.spot - x.position
			if d.sp == "kribensis" and he and d.f != null:       # she fans, he keeps watch further out
				x.target = tank.clamp_point(d.spot + o2 * L + _along(o2) * sin(x.t * 0.4) * L * 2.2, L)
				x.look_dir = Vector3.ZERO
				return [spd * 0.7, false]
			if x.position.distance_to(x.target) < L * 0.4:
				x.quiver = 0.25
				x.mate_o = 0.25 + 0.2 * sin(t * 6.0)
			for v in tank.fish_nodes:
				if v != x and is_instance_valid(v) and (v.data.sp != d.sp or bubbles and not Game.is_fry(v.data)) and v.state in CALM and v.position.distance_to(d.spot) < L * 1.6 and v.L < L * 2.0:
					v.shy_away(d.spot)
			return _to(x, spd * 1.2)
		"nest":                          # he blows bubbles at the surface; she waits below, watching
			if he:
				var up: Vector3 = d.spot + Vector3(sin(t * 1.3) * 0.012, 0, cos(t * 1.7) * 0.008)
				x.look_dir = (u * 0.75 + Vector3.UP * 0.6).normalized()
				x.target = x.position + up - Vector3(0, 0.004, 0) - x._mouth()
				x.mate_o = 0.5 - 0.5 * cos(t * 6.0)
				if x.step_t <= 0.0 and x._mouth().distance_to(up) < 0.02:
					x.step_t = 0.9
					x._air_bubble()
				return [maxf(spd, 0.05), true]
			x.target = d.spot + Vector3(L * 0.5, -L * 1.9, 0)
			x.look_dir = d.spot - x.position
			return _to(x, spd * 0.7)
		"wrap":                          # the embrace under the nest
			var under: Vector3 = d.spot + Vector3(0, -maxf(x._bh, o._bh) * 0.9 - L * 0.35, 0)
			var sinking := maxf(0.0, t - 3.0) * 0.012
			var tight := smoothstep(0.0, 1.2, t) * (1.0 - smoothstep(4.2, 5.2, t))
			x.target = under + Vector3(0, -sinking, 0)
			if he:                       # he lies crosswise beneath her and bends his body up around her far side
				x.look_dir = (Vector3(0, 0, 1) + u * 0.55 + Vector3.UP * 0.12).normalized()
				x.target += Vector3(0, -(o._bh * 0.5 + lerpf(x._bh, x._bw, tight) * 0.5 + 0.001), 0)
				x.curl = 1.15 * tight
				x.roll = 1.35 * tight
			else:
				x.look_dir = u
				x.roll = -0.35 * tight
			x.quiver = 0.35 if tight > 0.9 else 0.0
			return _to(x, spd)
		"gather":                        # he picks up the sinking eggs and spits them into the nest
			if he:
				var half := fmod(t, 2.25) / 2.25
				var low: Vector3 = d.spot + Vector3(sin(d.i * 3.0 + floorf(t / 2.25)) * L * 0.4, -L * 1.5, 0)
				var at: Vector3 = low if half < 0.5 else d.spot - Vector3(0, 0.004, 0)
				x.look_dir = Vector3(at.x - x.position.x + u.x * L, (at.y - x.position.y), at.z - x.position.z + u.z * L).normalized()
				x.target = x.position + at - x._mouth()
				x.mate_o = 0.8 if fmod(half, 0.5) > 0.35 else 0.1
				return [maxf(spd * 1.6, 0.08), true]
			x.target = d.spot + Vector3(L * 1.2, -L * 1.6, 0)
			return _to(x, spd * 0.7)
		"tee":                           # her nose at his side, both trembling on the gravel
			var gy: float = tank.floor_y() + x._bh * 0.5 + 0.004
			var at := Vector3(c.x, gy, c.z)
			if he:
				x.target = at
				x.look_dir = u.cross(Vector3.UP)
			else:
				var there: bool = d.lock or Vector2(o.position.x - at.x, o.position.z - at.z).length() < o.L * 0.25
				x.target = at + u * (L * (0.5 if there else 1.2) + o._bw * 0.5 + 0.001)       # waits until he lies across
				x.look_dir = -u
				x.mate_o = 0.4
			x.quiver = 0.6 if d.lock else 0.0
			return _to(x, spd)
		"stick":                         # she cleans a patch of glass and presses the eggs on
			if he:
				x.target = d.spot + d.out * L * 1.6 + _along(d.out) * L * 0.6
				return _to(x, spd)
			x.look_dir = -d.out
			x.mate_o = 0.6 + 0.3 * sin(t * 14.0)
			return _mouth_at(x, d.spot + d.out * 0.002, d.out, spd * 1.4)
		"circle":                        # head to tail, round and round
			var a: float = t * 1.7 + (0.0 if he else PI)
			var r := L * 0.42
			x.target = c + Vector3(cos(a), 0, sin(a)) * r
			x.look_dir = Vector3(-sin(a), 0, cos(a))
			x.curl = -0.45 if d.lock else 0.0
			x.quiver = 0.7 if he and d.lock else 0.0
			return _to(x, spd * 1.4)
		"race":                          # he chases, she zigzags off
			if he:
				var back: Vector3 = o.transform.basis.z.normalized()
				x.target = tank.clamp_point(o.position + back * (o.L * 0.45 + L * 0.35), L * 0.5)
				return [spd * 2.1, false]
			if x.step_t <= 0.0 or x.position.distance_to(x.target) < L * 0.6:
				x.step_t = 1.2
				x.target = tank.random_point("mid" if x.sp.zone != "bottom" else "bottom", L)
				if d.t > LONG.race - 1.5:
					x.target = c
			return [spd * 1.7, false]
		"press":                         # side by side over the plants or gravel, a shudder, and the eggs drop
			x.look_dir = u
			x.target = d.spot + Vector3(0, x._bh * 0.6 + 0.012, 0) + u.cross(Vector3.UP) * s * (x._bw + o._bw) * 0.3
			x.quiver = 1.0 if d.lock else 0.0
			return _to(x, spd * 1.4)
		"dart":                          # livebearers: he slips up beside her for a moment, again and again
			if he:
				var near := fmod(t, 1.2) > 0.75
				var flank: Vector3 = o.transform.basis.x.normalized()
				x.target = o.position + flank * (x._bw + o._bw) * (0.55 if near else 1.6) + o.transform.basis.z.normalized() * o.L * (0.25 if near else 0.6)
				x.look_dir = -o.transform.basis.z.normalized()
				return [spd * 2.2, false]
			x.target = tank.clamp_point(c + Vector3(sin(t * 0.8), 0, cos(t * 0.8)) * L * 1.5, L)
			return [spd * 0.7, false]
		"swirl":                         # shrimp: the males rush about looking for her
			if he:
				var a2: float = t * 4.0
				x.target = o.position + Vector3(cos(a2), 0, sin(a2 * 1.3)) * L * 2.0
				return [spd * 3.0, false]
			x.target = x.position
			return [0.0, false]
		"ride":                          # snails: he climbs onto her shell and stays there while she carries on
			if he:
				x.target = o.position + Vector3(0, o.L * 0.55 if d.lock else 0.0, 0) + o.transform.basis.z.normalized() * o.L * 0.18
				x.look_dir = -o.transform.basis.z.normalized()
				return [maxf(spd * 1.5, 0.02), true]
			var ahead: Vector3 = x.position - x.transform.basis.z.normalized() * L * 1.2
			if absf(ahead.x) > tank.W * 0.5 - L * 0.6 or absf(ahead.z) > tank.D * 0.5 - L * 0.6:
				ahead = Vector3(0, x.position.y, 0)          # turns away from the glass
			x.target = ahead if d.lock else x.position
			return [spd * 0.3, false]
	return [spd, false]

## Swim there normally, then settle exactly.
func _to(x, spd: float) -> Array:
	var near: bool = x.position.distance_to(x.target) < x.L * 0.5
	return [maxf(spd * (0.7 if near else (1.3 if x.position.distance_to(x.target) < x.L * 1.5 else 2.4)), 0.03), near]      # a long way: hurry

## Bring the mouth, not the middle, to a point (coming straight at the surface from in front of it).
func _mouth_at(x, at: Vector3, out: Vector3, spd: float) -> Array:
	var lined: bool = (-x.transform.basis.z.normalized()).dot(x.look_dir.normalized()) > 0.9
	x.target = x.position + at - x._mouth()
	if not lined:
		x.target += out * x.L * 0.35
	var close: bool = x.position.distance_to(x.target) < x.L * 0.6
	return [maxf(spd * (0.8 if close else (1.3 if x.position.distance_to(x.target) < x.L * 1.5 else 2.4)), 0.04), close]

## Sideways along a surface that faces `out`.
func _along(out: Vector3) -> Vector3:
	return Vector3.RIGHT if absf(out.y) > 0.7 else out.cross(Vector3.UP).normalized()

func _facing(out: Vector3) -> Vector3:
	return Vector3(0.35, -0.6, -0.65) if out.y > 0.7 else -out

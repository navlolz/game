class_name PlantMotion
extends RefCounted
## How the plants of one tank move. Water plants are springy blades held at the bottom, in something 800 times thicker than air:
##  * The push of the water grows with the square of its speed, and a leaning plant catches less of it. So it leans far over
##    quite soon, and hardly any further after that (Luhar & Nepf 2011, flexible blades in a current).
##  * Eddies pass over the leaves and rock them, one plant after the other downstream (the "monami" of seagrass beds):
##    quicker and wider in a stronger current. In still water they hardly stir.
##  * Limp ribbons like vallisneria go with everything, stiff leathery leaves like anubias barely nod.
##  * Water brakes: a plant that was pushed swings back past upright a little, and settles in a second or two.
##  * Fish push the leaves apart. They close again behind the tail, and the whole plant is dragged along a little.
##  * The siphon's tube and the scrubbing pad are solid: leaves lie against them, the plant is bent out of their way and
##    springs back once they are gone. Running, the tube also draws the nearest leaves towards its mouth.

#              limp  leans 45 degrees at (m/s)  swings (rad/s)
const KINDS := {
	"ribbon": [1.0, 0.075, 3.0],
	"lawn": [0.55, 0.11, 6.0],
	"stem": [0.8, 0.1, 3.8],
	"sword": [0.6, 0.14, 4.6],
	"fern": [0.5, 0.16, 5.0],
	"broad": [0.25, 0.26, 7.0],
	"tentacles": [0.9, 0.09, 2.4],
}
const DAMP := 0.4
const NEAR := 3.2                 # metres from the glass where fish still part the leaves
const FAR := 9.0

var tank
var s := {}                       # plant node -> its state
var trails := {}                  # fish -> where its wake ends
var parted := 0                   # leaves being pushed right now (for the tests)
var tools := {}                   # what is being held in the water -> [one end, other end, radius, speed, pull, steps since it was last heard of]
var _look := 0.0
var _wait := 0.0

func _init(t) -> void:
	tank = t

static func kind_of(p: Dictionary, id: String) -> String:
	match String(p.kind):
		"grass": return "lawn" if id == "hairgrass" else "ribbon"
		"coral": return "tentacles" if id in ["anemone_bta", "coral_rainbow_bta"] else ""
		"stem", "sword", "fern", "broad": return String(p.kind)
	return ""                     # moss, balls and stony corals stay put

func _of(pl: Node3D) -> Dictionary:
	if s.has(pl):
		return s[pl]
	var id := String(pl.name).trim_prefix("Plant_").trim_prefix("Coral_").rstrip("0123456789")
	var k: String = pl.get_meta("motion", "")
	var o := {"kind": k, "q": Vector2.ZERO, "v": Vector2.ZERO, "to": Vector2.ZERO, "h": maxf(float(pl.get_meta("h", 0.1)), 0.02), "id": id, "sent": Vector2(9, 9), "n": 0}
	if k != "":
		var m: ShaderMaterial = pl.get_meta("mat")
		o["m"] = m
		o["turn"] = pl.rotation.y
		_water(pl, o)
	s[pl] = o
	return o

## Turned from the tank's directions into the plant's own, and back.
static func _in(v: Vector2, turn: float) -> Vector2:
	return v.rotated(turn)
static func _out(v: Vector2, turn: float) -> Vector2:
	return v.rotated(-turn)

## The current around this plant: how far it leans in it, and how it is rocked.
func _water(pl: Node3D, o: Dictionary) -> void:
	var K: Array = KINDS[o.kind]
	var push := Vector2.ZERO
	var fast := 0.0
	for part in [[0.3, 0.2], [0.6, 0.35], [0.95, 0.45]]:             # the top has the longest lever
		var f: Vector3 = tank.flow_at(pl.position + Vector3(0, o.h * part[0], 0))
		var f2 := Vector2(f.x, f.z)
		push += f2 * f2.length() * float(part[1])
		fast += f2.length() * float(part[1])
	var c := push.length() / (float(K[1]) * float(K[1]))
	o["to"] = push.normalized() * 0.92 * c / sqrt(1.0 + c * c) if c > 0.0001 else Vector2.ZERO
	var dir := push.normalized() if c > 0.0001 else Vector2(1, 0).rotated(pl.position.x * 7.0)
	var d2 := _in(dir, o.turn)
	var m: ShaderMaterial = o.m
	var rock: float = float(K[0]) * (0.012 + 0.10 * minf(fast / 0.12, 1.0))
	m.set_shader_parameter("wave", Vector3(d2.x, d2.y, rock))
	m.set_shader_parameter("beat", 0.9 + 3.2 * minf(fast / 0.15, 1.0))
	m.set_shader_parameter("sway", K[0])
	# the glass, seen from here
	var a := Vector2(-tank.W * 0.5 + 0.012 - pl.position.x, -tank.D * 0.5 + 0.012 - pl.position.z)
	var b := Vector2(tank.W * 0.5 - 0.012 - pl.position.x, tank.D * 0.5 - 0.012 - pl.position.z)
	var lo := Vector2(99, 99)
	var hi := Vector2(-99, -99)
	# a turned plant sees slanted panes: the biggest upright box that stays inside them
	var cs := absf(cos(o.turn))
	var sn := absf(sin(o.turn))
	if sn < 0.05 or cs < 0.05:
		for q in [a, Vector2(a.x, b.y), Vector2(b.x, a.y), b]:
			var r := _in(q, o.turn)
			lo = lo.min(r)
			hi = hi.max(r)
	else:
		var near := minf(minf(-a.x, b.x), minf(-a.y, b.y)) / (cs + sn)
		lo = -Vector2.ONE * maxf(near, 0.03)
		hi = -lo
	m.set_shader_parameter("lo_hi", Vector4(lo.x, lo.y, hi.x, hi.y))

## Something changed: the filter, the plants, their places.
func reset() -> void:
	s.clear()

## A nibble, a brush of the sponge: the plant is pulled that way and springs back.
func tug(pl: Node3D, way := Vector3.ZERO, power := 1.0) -> void:
	var o := _of(pl)
	if o.kind == "":
		return
	var w := Vector2(way.x, way.z)
	w = w.normalized() if w.length() > 0.001 else Vector2.RIGHT.rotated(randf() * TAU) * 0.5
	o.v = (o.v + w * 0.8 * power * float(KINDS[o.kind][0])).limit_length(2.5)

## Something solid held in the water by hand, from a to b (tank space). Tell it again every frame while it is there.
func hold(what: String, a: Vector3, b: Vector3, r: float, delta: float, pull := 0.0) -> void:
	var v := Vector3.ZERO
	if tools.has(what) and delta > 0.0:
		v = (tools[what][3] as Vector3).lerp((a - tools[what][0]) / delta, 0.35).limit_length(1.0)
	tools[what] = [a, b, r, v, pull, 0]

func _tools(plants: Array, delta: float) -> void:
	for what in tools.keys():
		var T: Array = tools[what]
		T[5] += 1
		if T[5] > 5:
			tools.erase(what)
			continue
		for e in plants:
			var pl: Node3D = e[0]
			var o: Dictionary = e[1]
			var c := pl.position
			# the place where the two come closest, half way up the plant
			var y: float = clampf(T[0].y - c.y, o.h * 0.4, o.h * 0.75) if absf(T[1].y - T[0].y) < 0.02 else o.h * 0.6
			var stalk := c + Vector3(0, y, 0) + moved(pl, y)
			var p := Geometry3D.get_closest_point_to_segment(stalk, T[0], T[1])
			var gap := Vector2(stalk.x - p.x, stalk.z - p.z)
			var far := gap.length()
			var wide: float = 0.05 + o.h * 0.25 + T[2]
			if far > wide * 1.5 or p.y > c.y + o.h + T[2]:
				continue
			var a: Vector3 = T[0] - c
			var b: Vector3 = T[1] - c
			var a2 := _in(Vector2(a.x, a.z), o.turn)
			var b2 := _in(Vector2(b.x, b.z), o.turn)
			o.push.append([-1.0, Vector4(a2.x, a.y, a2.y, T[2]), Vector4(b2.x, b.y, b2.y, 1.0)])
			var limp: float = KINDS[o.kind][0]
			var way := gap / far if far > 0.002 else Vector2(T[3].x, T[3].z).normalized()
			var core: float = T[2] + 0.018
			if far < core and absf(stalk.y - p.y) < T[2] + 0.02:       # right up against the stalk
				o.v += way * (core - far) / o.h * 260.0 * delta
			var near := clampf(1.0 - far / wide, 0.0, 1.0)
			o.v += Vector2(T[3].x, T[3].z) * near * limp * delta * 10.0 / maxf(o.h, 0.1)
			if T[4] > 0.0 and far > core:
				o.v -= way * near * limp * T[4] * delta * 6.0

## How far the plant's lean has moved a spot on it (tank directions): eggs on a leaf go along.
func moved(pl: Node3D, up: float) -> Vector3:
	var o := _of(pl)
	if o.kind == "" or up <= 0.0:
		return Vector3.ZERO
	var h := clampf(up / o.h, 0.0, 1.15)
	var d: Vector2 = o.q * h * h * (3.0 - h) * 0.5 * o.h
	return Vector3(d.x, sqrt(maxf(up * up - d.length_squared(), up * up * 0.04)) - up, d.y)

func step(delta: float) -> void:
	var cam: float = tank.cam_d
	if cam > FAR:
		return
	_wait += delta
	if cam > NEAR and _wait < 0.1:           # from across the shop a few steps a second will do
		return
	delta = minf(_wait, 0.1)
	_wait = 0.0
	_look -= delta
	var look := _look <= 0.0
	if look:
		_look = 0.7
		for pl in s.keys():
			if not is_instance_valid(pl) or pl.is_queued_for_deletion():
				s.erase(pl)
	var plants := []
	for pl in tank.plant_nodes:
		if is_instance_valid(pl) and not pl.is_queued_for_deletion():
			var o := _of(pl)
			if o.kind != "":
				if look:
					o.turn = pl.rotation.y
					_water(pl, o)
				o["push"] = []
				plants.append([pl, o])
	if plants.is_empty():
		return
	parted = 0
	if cam < NEAR:
		_fish(plants, delta)
		_tools(plants, delta)
	for e in plants:
		var o: Dictionary = e[1]
		var w: float = KINDS[o.kind][2] * clampf(sqrt(0.25 / o.h), 0.7, 1.6)       # tall ones swing slower
		var left := delta
		while left > 0.0001:                                   # small steps: a springy thing must not blow up on a slow computer
			var dt := minf(left, 0.02)
			left -= dt
			o.v += ((o.to - o.q) * w * w - o.v * 2.0 * DAMP * w) * dt
			o.q += o.v * dt
		if o.q.length() > 0.95:
			o.q = o.q.limit_length(0.95)
			o.v *= 0.5
		if (o.q - o.sent).length_squared() > 0.000004:
			o.sent = o.q
			o.m.set_shader_parameter("lean", _in(o.q, o.turn))
		_send(o)

func _send(o: Dictionary) -> void:
	var n: int = o.push.size()
	if n == 0:
		if o.n > 0:
			o.n = 0
			o.m.set_shader_parameter("push_n", 0)
		return
	if n > 4:
		o.push.sort_custom(func(x, y): return x[0] < y[0])
		n = 4
	var a := PackedVector4Array()
	var b := PackedVector4Array()
	for k in range(4):
		a.append(o.push[k][1] if k < n else Vector4.ZERO)
		b.append(o.push[k][2] if k < n else Vector4.ZERO)
	o.m.set_shader_parameter("push_a", a)
	o.m.set_shader_parameter("push_b", b)
	o.m.set_shader_parameter("push_n", n)
	o.n = n
	parted += n

func _fish(plants: Array, delta: float) -> void:
	var seen := {}
	for f in tank.fish_nodes:
		if not is_instance_valid(f) or f.is_queued_for_deletion():
			continue
		f.in_leaves = 0.0
		if f.data.dead or f.crawler or f.state == "hiding":
			continue
		var id: int = f.get_instance_id()
		var p: Vector3 = f.position
		var size: float = f.L * f.scale.x
		var end: Vector3 = trails.get(id, p)
		end = end.lerp(p, 1.0 - exp(-delta * 3.5))               # the gap closes a moment after it is gone
		if end.distance_to(p) > size * 2.2 + 0.03:
			end = p + (end - p).limit_length(size * 2.2 + 0.03)
		seen[id] = end
		var r := clampf(size * 0.24, 0.004, 0.05)
		for e in plants:
			var pl: Node3D = e[0]
			var o: Dictionary = e[1]
			var c := pl.position
			var gone := moved(pl, clampf(p.y - c.y, 0.0, o.h))
			var dx := p.x - c.x - gone.x
			var dz := p.z - c.z - gone.z
			var wide: float = 0.05 + o.h * 0.22 + size * 0.5
			var far := dx * dx + dz * dz
			if far > wide * wide * 2.0 or p.y > c.y + o.h + size * 0.4:
				continue
			var nose: Vector3 = p - f.transform.basis.z.normalized() * size * 0.3 - c
			var tail: Vector3 = end - c
			var a2 := _in(Vector2(nose.x, nose.z), o.turn)
			var b2 := _in(Vector2(tail.x, tail.z), o.turn)
			o.push.append([far, Vector4(a2.x, nose.y, a2.y, r), Vector4(b2.x, tail.y, b2.y, 0.0)])
			var deep := clampf(1.0 - sqrt(far) / wide, 0.0, 1.0)
			f.in_leaves = maxf(f.in_leaves, deep)
			# and it drags the whole plant along a little
			var way := Vector2(f.vel.x, f.vel.z)
			o.v += way * deep * float(KINDS[o.kind][0]) * clampf(size / 0.05, 0.3, 2.0) * delta * 4.0 / maxf(o.h, 0.1)
	trails = seen

class_name FlakePhysics
## How flakes of food fall, land and lie, after what is known about thin plates and light waste in water:
## - A flake falls slowly flat side down and about three times faster edge first, so a tilted one side-slips: it
##   flutters down in a zigzag, and now and then one tumbles.
## - It lands on the stones that are really there. On coarse gravel it can slip edge first into a gap and stick.
##   Gaps between sand grains are far too small, so on sand it always lies on top.
## - The water drags along the bottom in gusts. Light food lets go once that passes a critical speed (about 9 cm/s for
##   pellets that sink at 8 cm/s, so in proportion about 2 cm/s for a flake), hops along, and settles again below it.
##   Rough beds hold on tighter, and wedged flakes tighter still.

const EDGE_FAST := 3.0           # edge first : flat side first
const LET_GO := 1.15             # critical speed of the water at the bed, in sinking speeds
const WEDGED_HOLD := 4.5         # so much harder to pull out of a gap

## Height of what you'd touch at x, z: the top of a stone, or the bed between them.
static func surface(tank, x: float, z: float) -> float:
	var bed: GravelBed = tank.bed
	if bed == null or bed.ready_n < bed.count:
		return tank.floor_y() + 0.003
	var y := bed.ground(x, z)
	if bed.sandy:
		return y + 0.0009
	var r := bed.size * 0.63
	var at := Vector3(x, 0, z)
	for i in bed.near(at, r):
		if bed.moving.has(i) or bed.carried.has(i):
			continue
		var s: Vector3 = bed.pos[i]
		var rr: float = bed.rad[i]
		var d2 := (s.x - x) * (s.x - x) + (s.z - z) * (s.z - z)
		if d2 < rr * rr:
			y = maxf(y, s.y + sqrt(rr * rr - d2) * 0.82)
	return y

## Where a flat thing of radius r comes to rest at x, z: [height, normal, how deep the gap under its middle is].
static func support(tank, x: float, z: float, r: float) -> Array:
	var c := surface(tank, x, z)
	var h := [surface(tank, x + r, z), surface(tank, x - r, z), surface(tank, x, z + r), surface(tank, x, z - r)]
	var n := Vector3((h[1] - h[0]) / (2.0 * r), 1.0, (h[3] - h[2]) / (2.0 * r)).normalized()
	var gx := -n.x / n.y
	var gz := -n.z / n.y
	# lifted until it touches the highest of them and cuts through none
	var y := maxf(c, maxf(maxf(h[0] - gx * r, h[1] + gx * r), maxf(h[2] - gz * r, h[3] + gz * r)))
	return [y + 0.0007, n, (h[0] + h[1] + h[2] + h[3]) * 0.25 - c]

## The water right above the bed: the outlet's stream turns down at the glass and runs back along the bottom, in gusts,
## and fish passing close by stir it up.
static func bed_current(tank, p: Vector3, time: float) -> Vector3:
	var u := Vector3.ZERO
	if tank.flow_power > 0.0:
		var out := Vector3(tank.flow_dir.x, 0, tank.flow_dir.z).normalized()
		var rel: Vector3 = p - tank.flow_src
		rel.y = 0.0
		var side := rel - out * rel.dot(out)
		var off := maxf(0.0, side.length() - tank.flow_halfw)
		var far := clampf(rel.dot(out) / maxf(tank.D, 0.1), 0.15, 1.0)
		var wide: float = 0.1 + tank.D * 0.45
		u = (-out * (0.3 + 0.7 * far) + side.limit_length(wide) / wide * 0.5) * tank.flow_power * 0.56 * (0.25 + 0.75 * exp(-pow(off / wide, 2.0)))
		var gust := sin(time * 0.9 - p.x * 9.0 + p.z * 5.0) * 0.28 + sin(time * 2.3 + p.z * 17.0) * 0.2 + sin(time * 4.1 - p.x * 23.0) * 0.12
		u *= 1.0 + gust
		u += Vector3(-u.z, 0, u.x) * sin(time * 1.3 + p.x * 14.0) * 0.3
	for f in tank.fish_nodes:
		if not is_instance_valid(f) or f.data.dead:
			continue
		var reach: float = f.L * 0.8
		var d: float = f.position.distance_squared_to(p)
		if d < reach * reach * 2.0:
			u += f.vel * 0.7 * exp(-d / (reach * reach * 0.5))
	return u

## Does this pull get it off the bottom? A wedged flake has to be a lot closer to the intake.
static func holds(b: Node3D, tug: Vector3) -> bool:
	if not b.get_meta("landed", false) or not b.has_meta("phys"):
		return false
	var s: Dictionary = b.get_meta("phys")
	return tug.length() < float(b.get_meta("sink", 0.018)) * LET_GO * minf(float(s.hold), 2.0)

static func _turn(b: Node3D, n: Vector3, yaw: float, k: float) -> void:
	var axis := Vector3.UP.cross(n)
	var q := Quaternion(Vector3.UP, yaw)
	if axis.length() > 0.001:
		q = Quaternion(axis.normalized(), Vector3.UP.angle_to(n)) * q
	b.quaternion = b.quaternion.slerp(q, clampf(k, 0.0, 1.0))

static func _new_state(b: MeshInstance3D) -> Dictionary:
	var s: Vector3 = b.mesh.get_aabb().size * b.scale
	var chunk := s.y > maxf(s.x, s.z) * 0.35
	var a := randf() * TAU
	var st := {"mode": "fall", "v": Vector3.ZERO, "t": randf() * 100.0, "r": clampf((s.x + s.z) * 0.2, 0.002, 0.009), "thick": s.y * 0.42 if chunk else 0.0,
		"chunk": chunk, "axis": Vector3(cos(a), 0, sin(a)), "yaw": randf() * TAU, "swing": randf_range(0.35, 0.95), "w": randf_range(2.4, 3.8),
		"tumble": not chunk and randf() < 0.14, "check": 0.0, "at": b.position, "n": Vector3.UP, "hold": 1.0, "u": Vector3.ZERO, "look": randi() % 4, "hops": 0, "quiet": 0}
	if b.has_meta("surf") and not chunk:           # it slipped under edge first: that is how it starts to glide
		var f: Dictionary = b.get_meta("surf")
		st.axis = Vector3(sin(f.dip), 0, -cos(f.dip))
		st.yaw = f.yaw
		st.swing = 0.75
		st.t = PI * 0.5 / float(st.w)
		st.tumble = false
	b.set_meta("phys", st)
	return st

## One step for a piece of food that has left the surface.
static func step(tank, b: MeshInstance3D, delta: float) -> void:
	var s: Dictionary = b.get_meta("phys") if b.has_meta("phys") else _new_state(b)
	s.t += delta
	if s.mode != "fall" and b.position.distance_squared_to(s.at) > 0.000009:
		s.mode = "fall"                          # a fish had it in its mouth, or the filter tugged at it
	if s.mode == "fall":
		_fall(tank, b, s, delta)
	else:
		_lie(tank, b, s, delta)
	s.at = b.position
	b.set_meta("landed", s.mode in ["rest", "stuck"])

static func _fall(tank, b: MeshInstance3D, s: Dictionary, delta: float) -> void:
	var sink: float = b.get_meta("sink", 0.018)
	var p := b.position
	var n := Vector3.UP
	var drop := Vector3(0, -sink, 0)
	if not s.chunk:
		s.axis = (s.axis as Vector3).rotated(Vector3.UP, delta * 0.35 * sin(s.t * 0.4))
		var tilt: float = s.t * s.w if s.tumble else s.swing * sin(s.t * s.w)
		n = Vector3.UP.rotated(s.axis, tilt)
		var flat: Vector3 = n * Vector3.DOWN.dot(n)            # part of the weight pushing broadside
		drop = (flat + (Vector3.DOWN - flat) * EDGE_FAST) * sink * 0.78
		if s.tumble:
			drop += Vector3(s.axis.z, 0, -s.axis.x) * sink * 0.8
	var bed_y: float = tank.floor_y()
	var low := clampf((p.y - bed_y) / 0.05, 0.0, 1.0)
	var water: Vector3 = tank.flow_at(p) * 0.45 * low
	if low < 1.0:
		water += bed_current(tank, p, tank.water_t) * (1.0 - low)
	if tank.debris:
		water += tank.debris.draw_in(p)
	s.v = (s.v as Vector3).lerp(water + drop, minf(1.0, delta * 7.0))
	p += s.v * delta
	var c: Vector3 = tank.clamp_point(p, 0.0)
	p.x = c.x
	p.z = c.z
	if s.chunk:
		b.rotate_object_local(Vector3.RIGHT, delta * s.v.length() * 14.0)
	elif s.tumble:
		b.quaternion = Quaternion(s.axis, fposmod(s.t * s.w, TAU)) * Quaternion(Vector3.UP, s.yaw)
	else:
		_turn(b, n, s.yaw, delta * 9.0)
	if not tank.decor_nodes.is_empty():
		var q: Vector3 = tank.push_off_decor(p, 0.002)
		if q != p:
			p = tank.clamp_point(q, 0.0)
			p.y = q.y
			if q.y - b.position.y > -0.00005 and (s.v as Vector3).y < 0.0 and Vector2(q.x - b.position.x, q.z - b.position.z).length() < 0.0006:
				s.mode = "perch"                 # it came down on top of a decoration
				s.n = Vector3.UP
	b.position = p
	if p.y < bed_y + 0.035 and s.v.y < 0.0:
		var sup := support(tank, p.x, p.z, s.r)
		if p.y <= float(sup[0]) + float(s.thick):
			_land(tank, b, s, sup, n)

static func _land(tank, b: MeshInstance3D, s: Dictionary, sup: Array, n: Vector3) -> void:
	s.v = Vector3.ZERO
	s.check = randf_range(0.2, 0.5)
	var bed: GravelBed = tank.bed
	if not s.chunk and bed != null and not bed.sandy and bed.ready_n >= bed.count:
		# edge first over a gap: in it goes. Fine soil has smaller gaps than gravel.
		var chance := clampf(bed.size / 0.008, 0.3, 1.0) * (0.16 + 0.55 * sqrt(maxf(0.0, 1.0 - n.y * n.y))) * (1.0 if s.hops == 0 else 0.2)      # skimming along, it rarely stands on edge
		if randf() < chance and _wedge(tank, b, s):
			return
	s.mode = "rest"
	s.quiet = 0
	s.n = sup[1]
	s.y = float(sup[0]) + float(s.thick)
	s.hold = 1.0 if bed == null or bed.sandy else 1.15 + clampf(float(sup[2]) / 0.004, 0.0, 1.0) * 0.5
	b.position.y = maxf(b.position.y, s.y)

## Finds the gap nearest to it and leans it on the stone beside that gap, its lower edge down between the stones.
static func _wedge(tank, b: MeshInstance3D, s: Dictionary) -> bool:
	var bed: GravelBed = tank.bed
	var p := b.position
	var gap := Vector3.INF
	for k in range(9):
		var a := k * 0.785
		var q := p + (Vector3(cos(a), 0, sin(a)) * bed.size * 0.6 if k > 0 else Vector3.ZERO)
		q = bed._inside(q, 0.003)
		q.y = surface(tank, q.x, q.z)
		if gap == Vector3.INF or q.y < gap.y:
			gap = q
	var lean := Vector3.ZERO
	var best := INF
	var top_y := gap.y
	for i in bed.near(gap, bed.size * 1.3):
		var d: Vector3 = gap - bed.pos[i]
		d.y = 0.0
		top_y = maxf(top_y, bed.pos[i].y + bed.rad[i] * 0.82)
		if d.length() < best and d.length() > 0.0005:
			best = d.length()
			lean = d.normalized()
	if lean == Vector3.ZERO or top_y - gap.y < 0.0016:
		return false                             # nothing to slip into here
	var spot := Vector3(gap.x, top_y, gap.z)
	if tank.push_off_decor(spot, 0.004) != spot:
		return false                             # that gap is under a decoration
	s.mode = "stuck"
	s.quiet = 0
	s.n = (lean + Vector3.UP * randf_range(0.2, 0.75)).normalized()
	s.gap = Vector3(gap.x, minf(top_y, gap.y + float(s.r)) + float(s.r) * randf_range(0.1, 0.3), gap.z)
	s.y = s.gap.y
	s.hold = WEDGED_HOLD
	return true

static func _lie(tank, b: MeshInstance3D, s: Dictionary, delta: float) -> void:
	var p := b.position
	var sink: float = b.get_meta("sink", 0.018)
	s.look -= 1
	if s.look <= 0:                              # the gusts are slow: no need to ask every frame
		s.look = 5
		s.u = bed_current(tank, p, tank.water_t)
		if tank.debris:
			s.u += tank.debris.draw_in(p)
	var u: Vector3 = s.u
	var speed := u.length()
	var let_go: float = sink * LET_GO * float(s.hold)
	if speed > let_go:                           # a gust picks it up
		s.mode = "fall"
		s.tumble = false
		s.hops += 1
		s.v = u * 0.8 + Vector3(0, minf(0.016 + (speed - let_go) * 0.7, 0.05), 0)
		b.position.y = p.y + 0.0004
		return
	s.check -= delta
	if s.check <= 0.0 and s.mode != "perch":     # do the stones still lie as they did?
		s.check = randf_range(0.25, 0.5)
		var sup := support(tank, p.x, p.z, s.r)
		var y: float = float(sup[0]) + float(s.thick)
		if s.mode == "rest":
			if y < s.y - 0.003:
				s.mode = "fall"
				return
			s.y = y
			s.n = sup[1]
		elif absf(surface(tank, p.x, p.z) - (float(s.gap.y) - float(s.r) * 0.2)) > 0.011:
			s.mode = "fall"                      # dug out by a fish or the siphon
			return
	var k := speed / let_go
	if k < 0.2:                                  # lies perfectly still: nothing to work out
		s.quiet += 1
		if s.quiet > 50:
			return
	else:
		s.quiet = 0
	if s.mode == "stuck":
		p = p.lerp(s.gap, minf(1.0, delta * 7.0))
		var sway: Vector3 = (s.n + u.normalized() * minf(k, 1.0) * 0.3 * (1.0 + 0.5 * sin(s.t * 5.0))).normalized() if speed > 0.0001 else s.n
		_turn(b, sway, s.yaw, delta * 6.0)
	else:
		if k > 0.6 and s.mode == "rest":         # nearly afloat: it slides along
			var q := p + u * (k - 0.6) * delta
			q = tank.clamp_point(q, 0.0)
			var sup2 := support(tank, q.x, q.z, s.r)
			p.x = q.x
			p.z = q.z
			s.y = float(sup2[0]) + float(s.thick)
			s.n = sup2[1]
		if s.mode == "rest":
			p.y = maxf(s.y, lerpf(p.y, s.y, minf(1.0, delta * 8.0)))
		# the current gets under one edge and lets it down again
		var lift: Vector3 = -u.normalized() * clampf(k - 0.25, 0.0, 0.75) * (0.35 + 0.3 * sin(s.t * 4.0)) if speed > 0.0001 and not s.chunk else Vector3.ZERO
		if not s.chunk:
			_turn(b, (s.n + lift).normalized(), s.yaw, delta * 7.0)
			if s.mode == "rest":
				p.y += lift.length() * float(s.r) * minf(1.0, delta * 8.0)
	b.position = p

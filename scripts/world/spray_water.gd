class_name SprayWater
extends Node3D
## The water from the spray bottle. The spray is worked out anew every frame from where the nozzle is to where you point,
## so it always goes exactly there. Where its rays meet the part it wets that very spot, bounces off as droplets, and
## gathers into beads that run down the surface, leave a wet track and drip off the edge.

const RAYS := 9                 # that feel for the surface, every frame
const STREAKS := 130
const PUFFS := 26
const BEADS := 190
const RUNS := 12
const WASH := 17.0              # how fast the jet thins the suds

var game                        # the repair game: _ray(), bits, cam, _mud
var _soft: MultiMesh
var _wet: MultiMesh
var _ends := []                 # where the last rays ended: [place, hit]
var _off := []                  # every streak's place in the cone
var _puffs := []                # {p, v, s, t}
var _bits := []                 # flying: {p, v, s, t, c}
var _runs := []                 # beads on the surface: {l (in the part), s, go, t, c}
var _t := 0.0
var _part = null
var hits := 0                   # this frame, for the sound and the tests
var normal := Vector3.UP

func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_soft = _multi(q, STREAKS + PUFFS)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/spray.gdshader")
	m.render_priority = 3
	(get_child(0) as MultiMeshInstance3D).material_override = m
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 10
	s.rings = 5
	_wet = _multi(s, BEADS)
	var w := StandardMaterial3D.new()
	w.vertex_color_use_as_albedo = true
	w.vertex_color_is_srgb = true
	w.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	w.roughness = 0.06
	w.metallic_specular = 0.9
	(get_child(1) as MultiMeshInstance3D).material_override = w
	for i in STREAKS:
		_off.append([randf(), randf(), randf_range(0.8, 1.2)])

func _multi(mesh: Mesh, n: int) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = mesh
	m.instance_count = n
	m.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.custom_aabb = AABB(Vector3(-2, -0.5, -2), Vector3(4, 3.5, 4))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return m

func clear() -> void:
	_ends.clear()
	_puffs.clear()
	_bits.clear()
	_runs.clear()

## Every frame while a part is held. power 0..1 = how hard it comes out right now. from, at = nozzle and the place you
## point at, wide = radius of the wet spot there. Returns [cells soaked, cells rinsed].
func step(delta: float, p: Dictionary, power: float, from: Vector3, at: Vector3, wide: float) -> Vector2i:
	delta = minf(delta, 0.05)
	_t += delta
	if _part != p.node:
		_part = p.node
		clear()
	var n := Vector2i.ZERO
	hits = 0
	if power > 0.05:
		n = _shoot(delta, p, from, at, wide, power)
	_move(delta, p)
	_draw(from, at, wide, power)
	return n

func _shoot(delta: float, p: Dictionary, from: Vector3, at: Vector3, wide: float, power: float) -> Vector2i:
	var n := Vector2i.ZERO
	var cam: Camera3D = game.cam
	var mouse: Vector2 = game._mouse
	var here: Vector3 = game.to_global(at)
	var px := cam.unproject_position(here).distance_to(cam.unproject_position(here + cam.global_basis.x * wide))
	var back: Vector3 = (game.global_basis.inverse() * cam.global_basis.z).normalized()
	var spot: Array = []
	for i in RAYS:
		var o := Vector2.ZERO
		if i in [1, 2]:                 # for the lie of the surface
			o = Vector2(5, 0) if i == 1 else Vector2(0, 5)
		elif i > 2:
			o = Vector2.from_angle(randf() * TAU) * px * sqrt(randf())
		var h: Vector3 = game._ray(p, mouse + o)
		if i < 3:
			spot.append(h)
		if h == Vector3.INF:             # past it
			var b := cam.project_ray_origin(mouse + o)
			var e: Vector3 = game.to_local(b + cam.project_ray_normal(mouse + o) * (here - b).length())
			_end([from + (e - from) * 2.6, false])
			continue
		hits += 1
		var l: Vector3 = game.to_local(p.node.to_global(h))
		_end([l, true])
		var got: Vector2i = p.map.spray(h, maxf(wide * 0.36, p.map.cell * 1.25), true, delta * power * WASH)
		n += got
		var muddy: bool = got.x > 0 or p.map.dirty(h)
		var c: Color = Color(game._mud.lerp(Color(0.7, 0.75, 0.72), 0.3), 0.6) if muddy else Color(0.85, 0.93, 0.97, 0.34)
		var u: float = wide / 0.02
		# it bounces off, flat along the surface more than straight back
		if _bits.size() < BEADS - RUNS - 4 and randf() < 0.75 * power:
			var side := normal.cross(Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1))).normalized()
			_bits.append({"p": l + normal * 0.001, "v": (side * randf_range(0.12, 0.5) + normal * randf_range(0.08, 0.38)) * sqrt(u), "s": randf_range(0.0002, 0.00062) * sqrt(u), "t": 0.0, "c": c})
		if _runs.size() < RUNS and randf() < 0.05:
			_runs.append({"l": h, "s": randf_range(0.0011, 0.0019) * sqrt(u), "go": randf_range(0.6, 1.4), "t": randf() * 6.0, "c": c})
		if randf() < 0.012 and muddy:
			game.bits.chip(l, normal * 0.15 + side_of(back) * 0.1, float(p.map.cell) * randf_range(0.25, 0.5), game._mud)
	if hits > 0:
		if spot[0] != Vector3.INF and spot[1] != Vector3.INF and spot[2] != Vector3.INF:
			var c: Vector3 = (spot[2] - spot[0]).cross(spot[1] - spot[0])
			if c.length() > 0.0:
				c = (game.global_basis.inverse() * (p.node.global_basis * c)).normalized()
				normal = normal.lerp(c if c.dot(back) > 0.0 else -c, 0.4).normalized()
		else:
			normal = normal.lerp(back, 0.4).normalized()
		if _puffs.size() < PUFFS and randf() < 0.4 * power:
			_puffs.append({"p": at + normal * wide * 0.15, "v": normal * 0.07 + side_of(normal) * 0.05, "s": wide * randf_range(0.4, 0.75), "t": 0.0})
	return n

static func side_of(v: Vector3) -> Vector3:
	return v.cross(Vector3(randfn(0, 1), randfn(0, 1), randfn(0, 1))).normalized()

func _end(e: Array) -> void:
	_ends.append(e)
	if _ends.size() > RAYS * 2:
		_ends.pop_front()

func _move(delta: float, p: Dictionary) -> void:
	for i in range(_puffs.size() - 1, -1, -1):
		var q: Dictionary = _puffs[i]
		q.t += delta
		q.v *= exp(-delta * 3.0)
		q.p += q.v * delta
		if q.t > 0.45:
			_puffs.remove_at(i)
	for i in range(_bits.size() - 1, -1, -1):
		var q: Dictionary = _bits[i]
		q.t += delta
		q.v.y -= 6.0 * delta
		q.p += q.v * delta
		if q.t > 0.32:                     # the big ones go on down to the mat
			if q.s > 0.0005:
				game.bits.drop(q.p, q.v, q.s, q.c)
			_bits.remove_at(i)
	var cam: Camera3D = game.cam
	for i in range(_runs.size() - 1, -1, -1):
		var q: Dictionary = _runs[i]
		q.t += delta
		q.go -= delta * 0.35
		# water runs in fits and starts: it hangs, gathers, lets go
		var fast: float = maxf(0.0, 0.35 + sin(q.t * 5.0) + 0.5 * sin(q.t * 11.0)) * 0.05 * (q.s / 0.0015)
		var w: Vector3 = p.node.to_global(q.l)
		var next: Vector2 = cam.unproject_position(w - Vector3(0, fast * delta, 0) * game.global_basis.get_scale().y)
		var h: Vector3 = game._ray(p, next)
		if h == Vector3.INF or q.go <= 0.0 or h.distance_to(q.l) > 0.012 * maxf(1.0, q.s / 0.0015):
			if h == Vector3.INF or q.go > 0.0:          # over the edge
				game.bits.drop(game.to_local(w), Vector3.ZERO, q.s, q.c)
			_runs.remove_at(i)
			continue
		q.l = h
		if Engine.get_process_frames() % 4 == i % 4:
			p.map.spray(h, p.map.cell * 0.8, false, 0.04)

func _draw(from: Vector3, at: Vector3, wide: float, power: float) -> void:
	var cam: Camera3D = game.cam
	var eye: Vector3 = game.to_local(cam.global_position)
	var k := 0
	if power > 0.05 and not _ends.is_empty():
		var far := from.distance_to(at)
		for i in STREAKS:
			var o: Array = _off[i]
			var u := fposmod(_t * o[2] / 0.075 + o[0], 1.0)
			var e: Array = _ends[int(o[1] * 997.0 + floorf(_t * o[2] / 0.075 + o[0])) % _ends.size()]
			var to: Vector3 = e[0]
			var way := to - from
			var pos: Vector3 = from + way * u
			var long := far * randf_range(0.05, 0.11)
			var dir := way.normalized()
			var side := dir.cross(eye - pos).normalized()
			var thick: float = lerpf(0.0011, 0.0024, u) * far / 0.12 * o[2]
			var x := dir * long
			_soft.set_instance_transform(k, Transform3D(Basis(x, side * thick, dir.cross(side)), pos))
			var a: float = 0.75 * power * (1.0 if e[1] else 1.0 - u) * smoothstep(0.0, 0.06, u)
			_soft.set_instance_color(k, Color(0.84, 0.92, 0.96, a))
			k += 1
	var b := cam.global_basis.orthonormalized()
	b = (game.global_basis.inverse() * b).orthonormalized()
	for q in _puffs:
		var s: float = q.s * (1.0 + q.t * 3.0) * 2.0
		_soft.set_instance_transform(k, Transform3D(b.scaled(Vector3.ONE * s), q.p))
		_soft.set_instance_color(k, Color(0.86, 0.92, 0.95, 0.035 * (1.0 - q.t / 0.45) * minf(1.0, q.t * 20.0)))
		k += 1
	_soft.visible_instance_count = k
	k = 0
	for q in _bits:
		var v: Vector3 = q.v
		var s: float = q.s
		var y := v.normalized() if v.length() > 0.01 else Vector3.UP
		var x := y.cross(Vector3(0.3, 0.1, 0.9)).normalized()
		_wet.set_instance_transform(k, Transform3D(Basis(x * s, y * s * (1.0 + minf(v.length() * 1.2, 1.0)), x.cross(y) * s), q.p))
		_wet.set_instance_color(k, q.c)
		k += 1
	for q in _runs:
		var l: Vector3 = game.to_local(_part.to_global(q.l))
		var s: float = q.s
		_wet.set_instance_transform(k, Transform3D(b * Basis.from_scale(Vector3(s * 0.85, s * 1.35, s * 0.6)), l))
		_wet.set_instance_color(k, q.c)
		k += 1
	_wet.visible_instance_count = k

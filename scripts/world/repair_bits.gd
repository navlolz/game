extends Node3D
## Loose dirt and water at the repair bench. Flakes of gunk come off the brush, tumble down, bounce and stay lying on the
## mat; drops of water fall and leave wet spots that dry up. Each is one MultiMesh, moved by hand: far too small and too
## many for the physics engine.

const CHIPS := 220
const DROPS := 90
const GRAVITY := 6.0
const REACH := Rect2(-0.44, -0.31, 1.12, 0.62)     # the mat, in the bench's space; past it they fall on the wood

var floor_y := 0.0
var chips := []           # {p, v, b, w, s, rest}
var drops := []           # {p, v, s, age (-1 = in the air)}
var _cm: MultiMesh
var _dm: MultiMesh
var _next := 0
var _sweep := -1.0
var _calm := true

func setup(y: float) -> void:
	floor_y = y
	var g := Pen.new()
	g.rock(Vector3(1.0, 0.36, 0.8), Vector3.ZERO, Color.WHITE, 3.0, 0.75, 7)
	var tmp := g.commit(null, null)
	_cm = _multi(tmp.mesh, CHIPS, 0.75)
	tmp.free()
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = 14
	s.rings = 7
	_dm = _multi(s, DROPS, 0.04, 0.42)

func _multi(mesh: Mesh, n: int, rough: float, alpha := 1.0) -> MultiMesh:
	var m := MultiMesh.new()
	m.transform_format = MultiMesh.TRANSFORM_3D
	m.use_colors = true
	m.mesh = mesh
	m.instance_count = n
	m.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = m
	mi.custom_aabb = AABB(Vector3(-1.2, 0.0, -0.8), Vector3(2.8, 2.2, 1.6))
	var mat := StandardMaterial3D.new()
	mat.roughness = rough
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = true
	if alpha < 1.0:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.metallic_specular = 1.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.material_override = mat
	add_child(mi)
	return m

func chip(p: Vector3, v: Vector3, size: float, col: Color) -> void:
	var c := {"p": p, "v": v, "b": Basis.from_euler(Vector3(randf(), randf(), randf()) * TAU), "s": size * Vector3(randf_range(0.7, 1.3), randf_range(0.6, 1.2), randf_range(0.7, 1.3)),
		"w": Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * 18.0, "rest": false}
	if chips.size() < CHIPS:
		chips.append(c)
		_next = chips.size() - 1
	else:                      # the oldest one makes room
		_next = (_next + 1) % CHIPS
		chips[_next] = c
	_cm.set_instance_color(_next, col)
	_cm.visible_instance_count = chips.size()
	_calm = false

func drop(p: Vector3, v: Vector3, size: float, muddy := Color(0.78, 0.9, 0.96, 0.42)) -> void:
	if drops.size() < DROPS:
		drops.append({"p": p, "v": v, "s": size, "age": -1.0, "c": muddy})

## Wipes the mat: everything slides off to the right.
func sweep() -> void:
	if _sweep < 0.0 and not chips.is_empty():
		_sweep = -0.6
		_calm = false
		set_meta("sweeping", true)

func _process(delta: float) -> void:
	delta = minf(delta, 0.04)
	var sweeping := has_meta("sweeping")
	if sweeping:
		_sweep += delta * 2.6
	if not _calm:
		_calm = not sweeping
		for i in range(chips.size()):
			var c: Dictionary = chips[i]
			if sweeping and c.rest and c.p.x < _sweep:
				c.rest = false
				c.v = Vector3(randf_range(2.0, 2.9), randf_range(0.1, 0.5), randf_range(-0.2, 0.2))
			if not c.rest:
				_calm = false
				_fall(c, delta, sweeping)
			_cm.set_instance_transform(i, Transform3D(Basis(c.b) * Basis.from_scale(c.s), c.p))
		if sweeping and _sweep > 1.6:
			remove_meta("sweeping")
			_sweep = -1.0
			chips.clear()
			_cm.visible_instance_count = 0
			_calm = true
	if not drops.is_empty():
		var k := 0
		while k < drops.size():
			var d: Dictionary = drops[k]
			if d.age < 0.0:
				d.v.y -= GRAVITY * delta
				d.p += d.v * delta
				if d.p.y < _ground(d.p):
					d.p.y = _ground(d.p)
					d.age = 0.0
			else:
				d.age += delta
				if d.age > 7.0:
					drops.remove_at(k)
					continue
			k += 1
		for i in range(drops.size()):
			var d: Dictionary = drops[i]
			var s: float = d.s
			var b := Basis.from_scale(Vector3(s, s * 1.25, s))
			if d.age >= 0.0:           # it spreads, then dries
				var r := s * (1.0 + 1.6 * minf(d.age * 12.0, 1.0)) * sqrt(maxf(0.0, 1.0 - d.age / 7.0))
				b = Basis.from_scale(Vector3(r, maxf(r * 0.16, 0.0001), r))
			_dm.set_instance_transform(i, Transform3D(b, d.p))
			_dm.set_instance_color(i, d.c)
	_dm.visible_instance_count = drops.size()

func _ground(p: Vector3) -> float:
	if absf(p.x) > 0.95 or absf(p.z) > 0.35 or p.y < floor_y - 0.05:      # past the edge of the bench: down to the floor
		return 0.002
	return floor_y if REACH.has_point(Vector2(p.x, p.z)) else floor_y - 0.0062

func _fall(c: Dictionary, delta: float, sweeping: bool) -> void:
	c.v.y -= GRAVITY * delta
	c.v *= 1.0 - 1.2 * delta           # light stuff, the air slows it down
	c.p += c.v * delta
	c.b = (Basis(c.w.normalized(), c.w.length() * delta) * c.b).orthonormalized()
	var low: float = _ground(c.p) + c.s.y * 0.3
	if c.p.y < low and not (sweeping and c.p.x > 0.7):
		c.p.y = low
		if c.v.y < -0.25:
			c.v = Vector3(c.v.x * 0.55, -c.v.y * randf_range(0.18, 0.34), c.v.z * 0.55)
			c.w *= 0.6
		elif not sweeping:
			c.v = Vector3(c.v.x, 0, c.v.z) * exp(-delta * 14.0)
			c.w *= exp(-delta * 14.0)
			# ends up lying flat
			var up: Vector3 = c.b.y if c.b.y.y > 0.0 else -c.b.y
			var turn := Quaternion(up, Vector3.UP)
			c.b = (Basis(Quaternion.IDENTITY.slerp(turn, 1.0 - exp(-delta * 16.0))) * c.b).orthonormalized()
			if Vector2(c.v.x, c.v.z).length() < 0.008 and absf(c.b.y.y) > 0.995:
				c.rest = true
		else:
			c.v.y = 0.0

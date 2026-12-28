class_name FlakeFloat
## Food on top of the water, after what is known about small things that float:
## - A flake is so light that the skin of the water carries it. It lands with a tiny ring, rocks, and lies flat.
## - The water curves up or down around it, so floating things slide towards each other over the last
##   centimetre or so and cling together in rafts (the "Cheerios effect"; the pull fades over the capillary length, 2.7 mm).
##   Dry, airy flakes also gather along the glass, where the water climbs.
## - It rides the ripples and goes where the filter pushes the surface. Fish gulping beside it shove it aside.
## - It soaks up water: it gets darker and heavier, one edge dips, the skin lets go with a last ring, and it slips under.
## Real flakes float for one to three minutes; here a tenth of that, so the midwater fish get their share as well.

const CAPILLARY := 0.0027
const REACH := 0.02
const RING_SPEED := 0.24          # like the simulated ripples
const SINKING := 1.1              # seconds from the first dip to being under

static var _ring_mat: ShaderMaterial

## r: about how wide it is, for how close two can get.
static func start(b: MeshInstance3D, chunky: bool, fall := 0.0) -> void:
	var s: Vector3 = b.mesh.get_aabb().size * b.scale
	b.set_meta("surf", {"v": Vector2.ZERO, "r": clampf((s.x + s.z) * 0.25, 0.0015, 0.012), "spin": randf_range(-0.6, 0.6), "yaw": b.rotation.y,
		"rock": Vector2(randf_range(-1, 1), randf_range(-1, 1)).normalized() * (0.25 if chunky else 0.55), "t": randf() * 9.0, "chunk": chunky, "dip": randf() * TAU,
		"soak": 0.0, "on": randf() * 0.0009, "plunge": 0.006 if chunky else 0.0, "n": 0, "v0": fall})

## Every floating piece of a tank, once a frame.
static func step(tank, list: Array, delta: float) -> void:
	var dt := minf(delta, 0.05)
	var top: float = tank.water_h
	var close: bool = tank.cam_d < 2.6
	var rings: Array = tank.rings
	while not rings.is_empty() and tank.water_t - float(rings[0][1]) > 1.1:
		rings.pop_front()
	var near := []                                   # fish with their backs at the surface
	for f in tank.fish_nodes:
		if is_instance_valid(f) and not f.data.dead and f.position.y > top - 0.03 - f.L * 0.5:
			near.append(f)
	var hx: float = tank.W * 0.5 - 0.012
	var hz: float = tank.D * 0.5 - 0.012
	var n := list.size()
	var turn: int = Engine.get_process_frames() % 2
	for i in range(n):
		var b: MeshInstance3D = list[i]
		if not b.has_meta("surf"):
			start(b, b.mesh is SphereMesh)
		var s: Dictionary = b.get_meta("surf")
		s.t += dt
		var p := b.position
		var at := Vector2(p.x, p.z)
		var flow: Vector3 = tank.flow_at(p)
		var want := Vector2(flow.x, flow.z) * 0.55
		want += Vector2(sin(s.t * 0.5 + p.z * 11.0), cos(s.t * 0.43 + p.x * 9.0)) * 0.0022      # the air above it never quite rests
		var push := Vector2.ZERO
		var shift := Vector2.ZERO
		# its neighbours: half of them this frame, the other half the next
		if close and n < 160:
			for j in range(i % 2 if turn == 0 else 1 - i % 2, n, 2):
				if j == i:
					continue
				var o: MeshInstance3D = list[j]
				var dx := o.position.x - p.x
				if absf(dx) > 0.032:
					continue
				var d := Vector2(dx, o.position.z - p.z)
				var l := d.length()
				var so = o.get_meta("surf") if o.has_meta("surf") else null
				var touch: float = float(s.r) + (float(so.r) if so != null else 0.004)
				if l < 0.00001:
					push += Vector2(randf() - 0.5, randf() - 0.5) * 0.02
				elif l < touch * 0.94:                      # side by side, never through each other
					shift -= d / l * (touch * 0.94 - l) * 0.5       # an edge may lie on an edge
					if so != null:
						s.v = (s.v as Vector2).lerp(so.v, minf(1.0, dt * 5.0))       # a raft drifts as one
				elif l < touch + REACH:
					push += d / l * 0.042 * exp(-maxf(l - touch, 0.0) / (CAPILLARY * 2.0))
		# the climbing water at the glass draws airy flakes in
		var soaked := clampf(float(s.soak), 0.0, 1.0)
		var gx := hx - absf(p.x)
		var gz := hz - absf(p.z)
		push += Vector2(signf(p.x) * exp(-gx / 0.006), signf(p.z) * exp(-gz / 0.006)) * 0.02 * (1.0 - soaked)
		# ripples running through
		var lift := 0.0
		var lean := Vector2.ZERO
		for r in rings:
			var d: Vector2 = at - r[0]
			var l := d.length()
			var age: float = tank.water_t - float(r[1])
			var off := (l - RING_SPEED * age) / 0.014
			if absf(off) < 2.5 and l > 0.001:
				var k := float(r[2]) * exp(-off * off) * exp(-age * 2.2) / (1.0 + l * 9.0)
				lift += k * 0.013
				lean += d / l * off * k * 4.0
				push += d / l * k * 0.35
		for f in near:
			var d := at - Vector2(f.position.x, f.position.z)
			var reach: float = f.L * 0.5 + 0.012
			var l := d.length()
			if l < reach * 1.8:
				push += (Vector2(f.vel.x, f.vel.z) * 0.45 + d / maxf(l, 0.001) * 0.012) * exp(-pow(l / reach, 2.0))
		s.v = (s.v as Vector2).lerp((want + push).limit_length(0.16), minf(1.0, dt * (4.0 if s.chunk else 9.0)))
		at += (s.v as Vector2) * dt + shift.limit_length(0.4 * dt)
		p.x = clampf(at.x, -hx, hx)
		p.z = clampf(at.y, -hz, hz)
		# rocking to rest, then taking on water
		s.rock = (s.rock as Vector2) * exp(-dt * 3.2)
		var left: float = b.get_meta("float", 0.0)
		s.soak = clampf(1.0 - (left - SINKING) / 8.0, 0.0, 1.0)
		var dive := clampf(1.0 - left / SINKING, 0.0, 1.0)
		dive = dive * dive
		var tip := Vector2(cos(s.dip), sin(s.dip)) * dive * 0.75
		var rock: Vector2 = (s.rock as Vector2) * cos(s.t * 13.0)
		var slope := (tip + rock + lean.limit_length(0.35))
		s.yaw += (float(s.spin) * 0.35 + (s.v as Vector2).length() * 6.0 * signf(s.spin)) * dt
		s.plunge = lerpf(float(s.plunge), 0.0, minf(1.0, dt * 7.0))
		p.y = top + 0.0009 + float(s.on) * (1.0 - s.soak * 0.7) + clampf(lift, -0.004, 0.004) - float(s.plunge) * absf(cos(s.t * 11.0)) - dive * 0.005 - (0.002 if s.chunk else 0.0)
		b.position = p
		b.quaternion = Quaternion(Vector3(slope.y, 0, -slope.x).normalized(), slope.length()) * Quaternion(Vector3.UP, s.yaw) if slope.length() > 0.0001 else Quaternion(Vector3.UP, s.yaw)
		if not s.chunk and s.soak > 0.55 and not s.has("wet"):
			s.wet = true
			b.material_override = tank.wet_mat(b.material_override)
		if left <= dt:                                # the skin of the water closes over it
			tank.splash(p, 0.013, -0.05)
	_draw_skin(tank, list, close)

## The curved skin around each floating piece: a hair-thin bright and dark crescent.
static func _draw_skin(tank, list: Array, show: bool) -> void:
	var mi: MultiMeshInstance3D = tank.skin if is_instance_valid(tank.skin) else null
	if mi == null:
		if not show or list.is_empty():
			return
		mi = MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var q := PlaneMesh.new()
		q.size = Vector2(2, 2)
		mm.mesh = q
		mm.instance_count = 96
		mi.multimesh = mm
		if _ring_mat == null:
			_ring_mat = ShaderMaterial.new()
			_ring_mat.shader = preload("res://shaders/meniscus.gdshader")
			_ring_mat.render_priority = 2
		mi.material_override = _ring_mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = AABB(Vector3(-tank.W * 0.5, tank.water_h - 0.05, -tank.D * 0.5), Vector3(tank.W, 0.1, tank.D))
		tank.water_root.add_child(mi)
		tank.skin = mi
	mi.visible = show and not list.is_empty()
	if not mi.visible:
		return
	var n := mini(list.size(), 96)
	mi.multimesh.visible_instance_count = n
	for i in range(n):
		var b: MeshInstance3D = list[i]
		var s: Dictionary = b.get_meta("surf")
		var r: float = float(s.r) * 0.95 + CAPILLARY * 0.55
		r *= clampf(float(b.get_meta("float", 0.0)) / 0.25, 0.05, 1.0)
		mi.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(r, 1, r)), Vector3(b.position.x, tank.water_h + 0.0004, b.position.z)))

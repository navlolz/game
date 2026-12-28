class_name TankDebris
extends Node3D
## The small stuff in a tank: chewed-up food crumbs, fish droppings and floating gunk. It sinks, gets carried by
## the current, and whatever drifts close to a running filter is pulled in: onto the sponge, or up the intake.
## Purely something to watch (the tank's dirt number is counted elsewhere), so it only runs while you're near.

const MAX := 70
const CRUMB := 0
const POOP := 1
const GUNK := 2
var tank
var mm: MultiMesh
var items := []          # [kind, position, velocity, size, seconds left, basis, colour, owner, stuck-seconds, settled]
var intakes := []        # [position, radius of the part that catches things, reach, sponge?, tube top y]
var _spawn_t := 2.0
var _shown := 0
static var _mesh: ArrayMesh

func setup(t) -> void:
	tank = t
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = _lump()
	mm.instance_count = MAX
	mm.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3(-t.W * 0.5, 0, -t.D * 0.5), Vector3(t.W, t.H, t.D))
	add_child(mi)

## A soft, torn little lump.
static func _lump() -> ArrayMesh:
	if _mesh:
		return _mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var g := []
	for j in range(5):
		var row := []
		for i in range(8):
			var a := TAU * (i % 7) / 7.0
			var p := PI * j / 4.0
			var r := 0.78 + 0.22 * sin(a * 3.0 + j * 2.1) + 0.12 * cos(a * 5.0 + j)
			row.append(Vector3(cos(a) * sin(p), cos(p), sin(a) * sin(p)) * r)
		g.append(row)
	for j in range(4):
		for i in range(7):
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				st.add_vertex(g[q[1]][q[0]])
	st.index()
	st.generate_normals()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 0.75
	st.set_material(m)
	_mesh = st.commit()
	return _mesh

func add(kind: int, p: Vector3, v: Vector3, size: Vector3, col: Color, life: float, owner_fish = null) -> void:
	if items.size() >= MAX:
		items.pop_front()
	items.append([kind, p, v, size, life, Basis.from_euler(Vector3(randf() * TAU, randf() * TAU, randf() * TAU)), col, owner_fish, 0.0, false])

## Mouth too full: a puff of soggy, chewed flakes. Bigger torn scraps, plus a lot of fine mush.
func spew(from: Vector3, dir: Vector3, L: float) -> void:
	var n := clampi(int(8 + L * 80.0), 10, 22)
	for k in range(n):
		var c: Color = tank.FLAKE_COLORS.pick_random()
		c = c.lerp(Color(0.62, 0.46, 0.3), randf_range(0.35, 0.65)).darkened(randf_range(0.0, 0.25))       # wet and washed out
		c.a = randf_range(0.7, 0.95)
		var scrap := k < 7
		var r := (randf_range(0.0017, 0.003) if scrap else randf_range(0.0007, 0.0014)) * clampf(L / 0.12, 0.6, 1.2)
		var spread := Vector3(randf_range(-1, 1), randf_range(-0.8, 0.8), randf_range(-1, 1)) * 0.03
		add(CRUMB, from + spread * 0.03, dir * randf_range(0.05, 0.12) + spread, Vector3(r * randf_range(1.0, 1.8), r * (0.3 if scrap else 0.7), r), c, randf_range(18.0, 40.0))

## A dropping trails from the fish for a moment, then falls.
func poop(fish) -> void:
	var L: float = fish.L
	var r := clampf(L * 0.013, 0.0006, 0.0028)
	var c := Color(0.24, 0.17, 0.09).lerp([Color(0.5, 0.22, 0.1), Color(0.2, 0.24, 0.1), Color(0.3, 0.2, 0.1)].pick_random(), 0.4)
	add(POOP, fish.position, Vector3.ZERO, Vector3(r, r, r * randf_range(5.0, 9.0)), c, randf_range(60.0, 110.0), fish)
	items[-1][8] = randf_range(1.5, 4.0)            # how long it hangs on

func _process(delta: float) -> void:
	if tank.cam_d > 4.5:
		if not items.is_empty():
			items.clear()
			mm.visible_instance_count = 0
		return
	delta = minf(delta, 0.05)
	_spawn_t -= delta
	if _spawn_t <= 0.0:
		_spawn_t = randf_range(0.8, 2.0)
		var gunk := 0
		for it in items:
			if it[0] == GUNK:
				gunk += 1
		if gunk < int(clampf((float(tank.td.dirt) - 8.0) / 4.0, 0.0, 20.0)):
			var s := randf_range(0.0007, 0.0018)
			add(GUNK, Vector3(randf_range(-0.46, 0.46) * tank.W, randf_range(tank.floor_y() + 0.01, tank.water_h * 0.8), randf_range(-0.42, 0.42) * tank.D), Vector3.ZERO,
				Vector3(s * randf_range(1.0, 2.2), s * 0.7, s), Color(0.3, 0.26, 0.13, randf_range(0.45, 0.75)).lerp(Color(0.25, 0.32, 0.12, 0.6), randf() * 0.5), randf_range(25.0, 60.0))
	var k := 0
	while k < items.size():
		if _step(items[k], delta):
			k += 1
		else:
			items.remove_at(k)
	for i in range(items.size()):
		var it: Array = items[i]
		var fade := clampf(it[4] / 2.0, 0.0, 1.0)
		mm.set_instance_transform(i, Transform3D(it[5] * Basis.from_scale(it[3] * maxf(0.05, fade)), it[1]))
		mm.set_instance_color(i, it[6])
	mm.visible_instance_count = items.size()

## Moves one piece; false once it's gone.
func _step(it: Array, delta: float) -> bool:
	it[4] -= delta
	if it[4] <= 0.0:
		return false
	var p: Vector3 = it[1]
	if it[7] != null:                    # still hanging from the fish
		var f = it[7]
		it[8] -= delta
		if not is_instance_valid(f) or it[8] <= 0.0:
			it[7] = null
			it[8] = 0.0
			return true
		var b: Basis = f.transform.basis.orthonormalized()
		var h: float = f._bh if f._bh > 0.0 else f.L * 0.15
		it[1] = f.transform * Vector3(0, f._bot_y(0.12) * h if f._bh > 0.0 else 0.0, f.L * 0.13) + (b.z * 0.6 + Vector3.DOWN) * it[3].z * 0.8
		it[5] = Basis.looking_at((b.z * (0.35 + f.vel.length() * 8.0) + Vector3(sin(it[4] * 5.0) * 0.12, -1.0, 0)).normalized(), Vector3.RIGHT)
		it[2] = f.vel * 0.4
		return true
	if it[8] > 0.0:                      # caught on the filter
		it[8] -= delta
		it[3] *= 1.0 - minf(0.9, delta * 0.9)
		return it[8] > 0.0
	var fy: float = tank.floor_y() + it[3].y
	if tank.bed:
		fy = tank.bed.ground(p.x, p.z) + it[3].y + 0.0015
		if not it[9] and p.y < fy + 0.012 and it[0] != GUNK and not tank.bed.sandy:
			fy = FlakePhysics.surface(tank, p.x, p.z) + it[3].y      # on the stones, or down between them
		if tank.bed.suck_r > 0.0 and p.distance_to(tank.bed.suck_at) < 0.04:       # the gravel vacuum takes it
			it[1] = p.move_toward(tank.bed.suck_at + Vector3(0, 0.05, 0), delta * 0.4)
			return it[1].distance_to(tank.bed.suck_at) > 0.015
	var pulled := pull(p)
	if pulled.length() > 0.0:
		it[2] = it[2].lerp(pulled, minf(1.0, delta * 5.0))
		it[1] = p + it[2] * delta
		it[5] = it[5].rotated(Vector3.UP, delta * 3.0).orthonormalized()
		it[9] = false
		var c := caught(it[1])
		if c >= 0:
			it[8] = 2.2 if intakes[c][3] else 0.12
			tank.filter_gulp(intakes[c], it[1])
		return true
	if it[9]:
		return true
	var sink: float = [0.013, 0.03, 0.0015][it[0]]
	var flow: Vector3 = tank.flow_at(p) * (0.5 if it[0] != GUNK else 0.8)
	var sway := Vector3(sin(it[4] * 1.9 + it[3].x * 9000.0), 0, cos(it[4] * 1.5 + it[3].x * 7000.0)) * 0.004
	it[2] = it[2].lerp(flow + sway + Vector3(0, -sink, 0), minf(1.0, delta * 2.2))
	p += it[2] * delta
	it[5] = it[5].rotated(Vector3(0.6, 0.0, 0.8), delta * sin(it[4]) * 0.8).orthonormalized()
	var q: Vector3 = tank.clamp_point(p, 0.0)
	p.x = q.x
	p.z = q.z
	p.y = minf(p.y, tank.water_h - 0.006)
	if p.y <= fy:
		p.y = fy
		it[9] = true
		if it[0] == POOP:                # lies flat
			it[5] = Basis(Vector3.UP, randf() * TAU)
	it[1] = p
	return true

## How a running filter drags at a point: nothing until it's close, then faster and faster.
func pull(p: Vector3) -> Vector3:
	if tank.flow_power <= 0.0 or not tank._powered:
		return Vector3.ZERO
	for n in intakes:
		var d: Vector3 = n[0] - p
		if n[3]:                          # a sponge pulls all along its height
			d.y = n[0].y + clampf(p.y - n[0].y, -0.035, 0.035) - p.y
		var l := d.length()
		if l < n[2]:
			var k: float = 1.0 - (l - n[1]) / (n[2] - n[1])
			return d / maxf(l, 0.001) * lerpf(0.012, 0.16, clampf(k, 0.0, 1.0) * clampf(k, 0.0, 1.0)) + Vector3(-d.z, 0, d.x) * 0.15
	return Vector3.ZERO

## Farther out the water already moves towards the intake, slowly at first: light flakes go along with it.
func draw_in(p: Vector3) -> Vector3:
	var u := Vector3.ZERO
	if tank.flow_power > 0.0 and tank._powered:
		for n in intakes:
			var d: Vector3 = n[0] - p
			var l := d.length()
			var k: float = 1.0 - l / (float(n[2]) * 2.3)
			if k > 0.0:
				u += d / maxf(l, 0.001) * (0.012 + 0.075 * k * k)
	return u

## Which intake has hold of something at p (-1 = none).
func caught(p: Vector3) -> int:
	if tank.flow_power <= 0.0 or not tank._powered:
		return -1
	for i in range(intakes.size()):
		var d: Vector3 = intakes[i][0] - p
		var half := 0.042 if intakes[i][3] else 0.036
		if Vector2(d.x, d.z).length() < intakes[i][1] + 0.002 and absf(d.y) < half:
			return i
	return -1

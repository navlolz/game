class_name AquaBuild
## Builds decorations, live plants and bubble streams from primitive meshes.

const PLANT_SHADER := preload("res://shaders/plant.gdshader")

static func bubbles(parent: Node, pos: Vector3, height: float, amount := 12, spread := 0.01) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	var m := SphereMesh.new()
	m.radius = 0.004
	m.height = 0.008
	m.radial_segments = 6
	m.rings = 3
	m.material = Mk.mat(Color(0.85, 0.95, 1.0, 0.6), 0.1)
	p.mesh = m
	p.amount = Sfx.fx(amount)
	p.lifetime = maxf(height / 0.12, 0.5)
	p.direction = Vector3.UP
	p.spread = 6.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.1
	p.initial_velocity_max = 0.14
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = spread
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.6
	p.position = pos
	p.local_coords = true
	parent.add_child(p)
	return p

## Returns a Node3D; meta "hide" holds an Array of local hide points.
static func decor(id: String, water_h: float) -> Node3D:
	var d: Dictionary = Data.DECOR[id]
	var s: float = d.size
	var c: Color = d.color
	var root := Node3D.new()
	root.name = "Decor_" + id
	var dark := Color(0.04, 0.04, 0.05)
	var hide := []
	var doors := []
	match d.kind:
		"skull":
			# a classic aquarium skull ornament: a cranium resting flat on the gravel, big eye sockets,
			# a two-hole nose, stubby upper teeth and a jagged hole broken out of the back of the top.
			# Small fish swim in through the openings and can be seen inside through the eye sockets.
			_skull_shell(root, s, c)
			_skull_teeth(root, s, c)
			for sx in [-1.0, 1.0]:
				# straight and level through the middle of an eye socket, so the body clears its rim
				hide.append(Vector3(sx * s * 0.1, s * 0.5, -s * 0.05))
				doors.append(Vector3(sx * s * 0.16, s * 0.51, s * 0.8))
			hide.append(Vector3(0, s * 0.47, -s * 0.05))
			doors.append(Vector3(0, s * 1.0, -s * 0.8))                  # through the broken back
			root.set_meta("roam", Vector3(s * 0.19, s * 0.07, s * 0.2))   # room to swim around inside
			root.set_meta("max_fish", s * 0.45)                          # longest fish that fits in
		"castle":
			Mk.box(root, Vector3(s, s * 0.7, s * 0.7), c, Vector3(0, s * 0.35, 0))
			for x in [-1, 1]:
				for z in [-1, 1]:
					Mk.cyl(root, s * 0.15, s * 0.15, s * 1.0, c.lightened(0.05), Vector3(x * s * 0.5, s * 0.5, z * s * 0.35), 8)
					Mk.cyl(root, 0.0, s * 0.19, s * 0.3, Color(0.6, 0.15, 0.15), Vector3(x * s * 0.5, s * 1.15, z * s * 0.35), 8)
			Mk.box(root, Vector3(s * 0.28, s * 0.38, 0.01), dark, Vector3(0, s * 0.19, s * 0.355))
			for i in range(4):
				Mk.box(root, Vector3(s * 0.12, s * 0.1, s * 0.7), c, Vector3(-s * 0.3 + i * s * 0.2, s * 0.75, 0))
			hide.append(Vector3(0, s * 0.3, 0))
			doors.append(Vector3(0, s * 0.19, s * 0.5))
		"ship":
			var hull := Node3D.new()
			hull.rotation = Vector3(0.15, 0.3, 0.28)
			root.add_child(hull)
			Mk.box(hull, Vector3(s * 1.4, s * 0.45, s * 0.55), c, Vector3(0, s * 0.25, 0))
			Mk.prism(hull, Vector3(s * 0.55, s * 0.4, s * 0.45), c, Vector3(-s * 0.85, s * 0.27, 0)).rotation.z = PI * 0.5
			Mk.cyl(hull, s * 0.03, s * 0.04, s * 0.9, c.darkened(0.2), Vector3(s * 0.1, s * 0.9, 0), 6)
			Mk.box(hull, Vector3(s * 0.04, s * 0.35, s * 0.5), Color(0.8, 0.75, 0.6, 0.8), Vector3(s * 0.12, s * 0.95, 0))
			Mk.box(hull, Vector3(s * 0.3, s * 0.2, 0.01), dark, Vector3(s * 0.2, s * 0.22, s * 0.28))
			hide.append(hull.transform * Vector3(s * 0.1, s * 0.22, 0))
			doors.append(hull.transform * Vector3(s * 0.2, s * 0.22, s * 0.48))
		"chest":
			Mk.box(root, Vector3(s, s * 0.55, s * 0.62), c, Vector3(0, s * 0.275, 0))
			var lid := Mk.box(root, Vector3(s, s * 0.08, s * 0.62), c.darkened(0.1), Vector3(0, s * 0.6, -s * 0.2))
			lid.rotation.x = -0.9
			Mk.box(root, Vector3(s * 0.9, s * 0.05, s * 0.55), Color(1, 0.84, 0.2), Vector3(0, s * 0.53, 0)).material_override = \
				Mk.mat(Color(1, 0.84, 0.2), 0.3, 0.8, 0.4)
			Mk.box(root, Vector3(s * 1.02, s * 0.06, s * 0.64), Color(0.8, 0.65, 0.2), Vector3(0, s * 0.3, 0))
			bubbles(root, Vector3(0, s * 0.6, 0), water_h - s * 0.6, 6, 0.02)
		"driftwood":
			# gnarled, tapering branches with knots, broken twig stubs and weathered grain
			var wm := wood_mat(c, 0)
			var w1 := _wood_branch(root, s * 1.6, s * 0.1, s * 0.045, wm, 11)
			w1.position = Vector3(0, s * 0.35, 0)
			w1.rotation = Vector3(0.3, 0, 1.1)
			var w2 := _wood_branch(root, s * 0.9, s * 0.06, s * 0.02, wm, 23)
			w2.position = Vector3(s * 0.3, s * 0.6, 0.0)
			w2.rotation = Vector3(-0.3, 0, -0.5)
			var w3 := _wood_branch(root, s * 0.7, s * 0.05, s * 0.018, wm, 37)
			w3.position = Vector3(-s * 0.35, s * 0.55, s * 0.05)
			w3.rotation = Vector3(0.2, 0, 0.7)
		"cave":
			Mk.sphere(root, s * 0.5, c, Vector3(-s * 0.45, s * 0.3, 0), Vector3(0.7, 1.2, 1.0), 10)
			Mk.sphere(root, s * 0.5, c.darkened(0.1), Vector3(s * 0.45, s * 0.28, 0), Vector3(0.8, 1.1, 1.0), 10)
			Mk.sphere(root, s * 0.5, c.lightened(0.05), Vector3(0, s * 0.72, 0), Vector3(1.8, 0.55, 1.0), 10)
			Mk.box(root, Vector3(s * 0.6, s * 0.4, s * 0.1), dark, Vector3(0, s * 0.25, -s * 0.45))
			hide.append(Vector3(0, s * 0.25, 0))
			doors.append(Vector3(0, s * 0.25, s * 0.62))   # the open front (the back is closed off)
		"hut":
			Mk.sphere(root, s * 0.5, c, Vector3(0, 0, 0), Vector3(1, 1.1, 1), 12)
			Mk.sphere(root, s * 0.17, dark, Vector3(0, s * 0.12, s * 0.42), Vector3(1, 1.2, 0.4), 8)
			hide.append(Vector3(0, s * 0.18, 0))
			doors.append(Vector3(0, s * 0.12, s * 0.62))
		"diver":
			Mk.cyl(root, s * 0.16, s * 0.2, s * 0.55, Color(0.85, 0.8, 0.6), Vector3(0, s * 0.3, 0), 10)
			Mk.sphere(root, s * 0.22, Mk.mat(c, 0.3, 0.8), Vector3(0, s * 0.72, 0), Vector3.ONE, 12)
			Mk.sphere(root, s * 0.11, Color(0.1, 0.25, 0.3), Vector3(0, s * 0.74, s * 0.15), Vector3(1, 1, 0.5), 8)
			Mk.box(root, Vector3(s * 0.5, s * 0.08, s * 0.4), Color(0.3, 0.3, 0.3), Vector3(0, s * 0.03, 0))
			bubbles(root, Vector3(0, s * 0.95, 0), water_h - s, 5, 0.005)
		"volcano":
			var top := _volcano(root, s, c)
			bubbles(root, Vector3(0, top, 0), water_h - top, 18, 0.02)
			# a cone isn't a capsule: three stacked balls fit it far better than the automatic shape
			root.set_meta("solids_fixed", [
				[Vector3(0, -s * 0.12, 0), Vector3(0, -s * 0.12, 0), s * 0.62],
				[Vector3(0, s * 0.42, 0), Vector3(0, s * 0.42, 0), s * 0.3],
				[Vector3(0, s * 0.66, 0), Vector3(0, s * 0.66, 0), s * 0.2]])
		"log":
			var lg := Mk.cyl(root, s * 0.24, s * 0.26, s * 1.2, c, Vector3(0, s * 0.24, 0), 10)
			lg.rotation.z = PI * 0.5
			for sx in [-1, 1]:
				var e := Mk.cyl(root, s * 0.18, s * 0.18, 0.004, dark, Vector3(sx * s * 0.605, s * 0.24, 0), 10)
				e.rotation.z = PI * 0.5
			Mk.sphere(root, s * 0.12, Color(0.2, 0.45, 0.15), Vector3(s * 0.1, s * 0.48, 0), Vector3(1.6, 0.4, 1.2), 8)
			hide.append(Vector3(0, s * 0.24, 0))
			doors.append(Vector3(s * 0.75, s * 0.24, 0))
		"ruins":
			Mk.box(root, Vector3(s * 1.2, s * 0.08, s * 0.6), c.darkened(0.1), Vector3(0, s * 0.04, 0))
			for i in range(3):
				var hh := s * (0.9 - i * 0.25)
				Mk.cyl(root, s * 0.08, s * 0.09, hh, c, Vector3(-s * 0.45 + i * s * 0.45, hh * 0.5 + s * 0.08, -s * 0.1), 10)
			var fallen := Mk.cyl(root, s * 0.08, s * 0.08, s * 0.7, c, Vector3(s * 0.15, s * 0.16, s * 0.2), 10)
			fallen.rotation = Vector3(0, 0.4, PI * 0.5)
			Mk.box(root, Vector3(s * 0.6, s * 0.08, s * 0.22), c, Vector3(-s * 0.22, s * 0.95, -s * 0.1))
		"rocks":
			for i in range(5):
				var r := s * randf_range(0.2, 0.35)
				Mk.sphere(root, r, c.lightened(randf() * 0.1), Vector3(randf_range(-0.5, 0.5) * s, r * 0.7,
					randf_range(-0.3, 0.3) * s), Vector3(1.0, randf_range(0.6, 1.0), 1.0), 8)
	root.set_meta("hide", hide)
	root.set_meta("doors", doors)
	root.set_meta("size", s)
	root.set_meta("solids", root.get_meta("solids_fixed") if root.has_meta("solids_fixed") else _solids(root, s))
	return root

const VOLCANO_SHADER := preload("res://shaders/volcano.gdshader")

## Volcano ornament: a lumpy cone of basalt, steeper towards a sunken crater, with gullies where lava
## runs down and a few boulders at its foot. Returns the height of the crater floor (for the bubbles).
static func _volcano(root: Node3D, s: float, c: Color) -> float:
	var rng := RandomNumberGenerator.new()
	rng.seed = randi()
	var nz := FastNoiseLite.new()
	nz.seed = rng.randi()
	nz.frequency = 3.0
	var streams := Vector4(rng.randf(), 0.0, 0.0, 0.0)
	streams.y = fmod(streams.x + rng.randf_range(0.25, 0.4), 1.0)
	streams.z = fmod(streams.y + rng.randf_range(0.25, 0.4), 1.0)
	var H := s * 0.8
	var base_r := s * 0.62
	var rim_r := s * 0.17
	var na := 40
	var rings := []        # [radius scale, height, v] from the foot up the outside, then into the crater
	var nv := 16
	for j in range(nv + 1):
		var v := float(j) / nv
		# concave flank: a broad apron that steepens near the top
		rings.append([lerpf(rim_r, base_r, pow(1.0 - v, 1.7)), H * (1.0 - pow(1.0 - v, 1.25)), v])
	# the rim lip, then down the inside to the crater floor
	rings.append([rim_r * 0.88, H + s * 0.01, 1.04])
	rings.append([rim_r * 0.7, H - s * 0.05, 1.12])
	rings.append([rim_r * 0.35, H - s * 0.07, 1.25])
	rings.append([0.0, H - s * 0.075, 1.35])
	var grid := []
	var prev_r := []   # each ring may not stick out past the one below it (no overhanging flaps)
	prev_r.resize(na)
	prev_r.fill(INF)
	for j in range(rings.size()):
		var rr: float = rings[j][0]
		var y: float = rings[j][1]
		var v: float = rings[j][2]
		var row := []
		for i in range(na):
			var a := float(i) / na
			var ang := a * TAU
			var dir := Vector3(cos(ang), 0, sin(ang))
			var r := rr
			if v <= 1.0:
				# rocky lumps, ridges and the gullies the lava runs down
				var lump := nz.get_noise_3d(dir.x * 1.3, y / s * 2.0, dir.z * 1.3)
				var ridge := absf(nz.get_noise_3d(dir.x * 3.0 + 7.0, y / s * 5.0, dir.z * 3.0))
				r *= 1.0 + 0.13 * lump + 0.06 * ridge * (1.0 - v)
				for k in range(3):
					var d := absf(fmod(a - streams[k] + 1.5, 1.0) - 0.5)
					r -= s * 0.025 * maxf(0.0, 1.0 - d / 0.04) * smoothstep(0.1, 0.9, v)
				y += s * 0.025 * lump * v * (1.0 - v) * 4.0
				r = minf(r, prev_r[i])
				prev_r[i] = r
			if j == 0:
				y = -s * 0.03   # the foot is sunk a little into the gravel
			row.append([Vector3(dir.x * r, y if j == 0 else maxf(y, 0.0), dir.z * r), Vector2(a, v)])
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(grid.size() - 1):
		for i in range(na):
			var q := [[i, j], [i + 1, j + 1], [i + 1, j], [i, j], [i, j + 1], [i + 1, j + 1]]
			for k in q:
				var pv: Vector3 = grid[k[1]][k[0]][0] if k[0] < na else grid[k[1]][0][0]
				var uvv: Vector2 = grid[k[1]][k[0]][1] if k[0] < na else Vector2(1.0, grid[k[1]][0][1].y)
				st.set_uv(uvv)
				st.add_vertex(pv)
	st.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = VOLCANO_SHADER
	m.set_shader_parameter("rock", c)
	m.set_shader_parameter("streams", streams)
	m.set_shader_parameter("reach", Vector4(rng.randf_range(0.15, 0.35), rng.randf_range(0.35, 0.55), rng.randf_range(0.5, 0.75), 1.0))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	root.add_child(mi)
	# loose boulders and lava rocks around the foot
	for k in range(rng.randi_range(4, 6)):
		var a := rng.randf() * TAU
		var br := s * rng.randf_range(0.06, 0.11)
		var at := Vector3(cos(a), 0, sin(a)) * (base_r * rng.randf_range(0.95, 1.15))
		var b := Mk.sphere(root, br, c.darkened(rng.randf_range(0.0, 0.3)), at + Vector3(0, br * 0.4, 0),
			Vector3(1.0, rng.randf_range(0.55, 0.8), rng.randf_range(0.7, 1.0)), 7)
		b.rotation.y = rng.randf() * TAU
	return H - s * 0.07

const SKULL_CTR := Vector3(0, 0.47, -0.05)     # x skull size
const SKULL_RAD := Vector3(0.5, 0.48, 0.56)

## Skull surface point for a unit direction `d` from its centre (in units of the skull's size):
## a dome on top, a brow ridge over the eyes, cheekbones, a jutting upper jaw and a flat base.
static func skull_point(d: Vector3) -> Vector3:
	var r := SKULL_RAD
	var x := d.x * r.x * (1.0 + 0.32 * minf(d.y, 0.0))
	var z := d.z * r.z * (1.0 - 0.12 * maxf(0.0, d.z - 0.35))
	var y := d.y * r.y
	var f := 1.0
	for sx in [-1.0, 1.0]:
		f += 0.08 * exp(-(d - Vector3(sx * 0.6, -0.18, 0.75)).length_squared() / 0.02)   # cheekbones
	f += 0.1 * exp(-pow(d.y - 0.33, 2.0) / 0.006) * clampf((d.z - 0.55) * 4.0, 0.0, 1.0)  # brow ridge
	f += 0.06 * exp(-(pow(d.x / 0.07, 2.0) + pow((d.y + 0.02) / 0.16, 2.0))) * clampf((d.z - 0.7) * 5.0, 0.0, 1.0)  # bridge of the nose
	f += 0.1 * exp(-(d - Vector3(0, -0.55, 0.82)).length_squared() / 0.05)                # upper jaw
	var p := SKULL_CTR + Vector3(x, y, z) * f
	p.y = maxf(p.y, 0.0)   # sits flat on the gravel
	return p

## How far inside an opening a direction is (negative = inside, roughly in radians).
static func _skull_hole_f(d: Vector3) -> float:
	var best := 1.0
	if d.z > 0.3:
		for h in _skull_round_holes():
			var c: Vector2 = h[0]
			var rr: Vector2 = h[1]
			var q := Vector2((d.x - c.x) / rr.x, (d.y - c.y) / rr.y)
			best = minf(best, (q.length() - 1.0) * minf(rr.x, rr.y))
	# jagged hole broken out of the back of the top
	var ctr := Vector3(0, 0.62, -0.78).normalized()
	var ang := acos(clampf(d.dot(ctr), -1.0, 1.0))
	var side := atan2(d.x, d.y * 0.78 - d.z * 0.62)
	best = minf(best, ang - (0.43 + 0.07 * sin(side * 5.0) + 0.04 * sin(side * 11.0 + 1.3) + 0.02 * sin(side * 23.0)))
	return best

## Slides a direction that lies inside an opening onto its rim, so the holes get smooth edges.
static func _skull_snap(u: Vector3) -> Vector3:
	var h := _skull_hole_f(u)
	if h >= 0.0:
		return u
	for it in range(6):
		var e := 0.002
		var g := Vector3((_skull_hole_f((u + Vector3(e, 0, 0)).normalized()) - h) / e,
			(_skull_hole_f((u + Vector3(0, e, 0)).normalized()) - h) / e,
			(_skull_hole_f((u + Vector3(0, 0, e)).normalized()) - h) / e)
		g -= u * g.dot(u)   # along the surface
		if g.length_squared() < 0.000001:
			break
		u = (u - g * h / g.length_squared()).normalized()
		h = _skull_hole_f(u)
		if absf(h) < 0.0005:
			break
	return u

static func _skull_round_holes() -> Array:
	# [centre, radii] in the face's (x, y) direction space: two eye sockets and two nostrils
	return [[Vector2(-0.29, 0.1), Vector2(0.2, 0.18)], [Vector2(0.29, 0.1), Vector2(0.2, 0.18)],
		[Vector2(-0.06, -0.22), Vector2(0.05, 0.1)], [Vector2(0.06, -0.22), Vector2(0.05, 0.1)]]

## The cranium and upper jaw as a thin shell with a darker inside wall.
static func _skull_shell(root: Node3D, s: float, c: Color) -> void:
	var rings := 56
	var segs := 96
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dirs := []
	var inside := []
	for r in range(rings + 1):
		for k in range(segs + 1):
			var th := PI * float(r) / rings          # 0 = top
			var ph := TAU * float(k) / segs
			var u := Vector3(sin(th) * sin(ph), cos(th), sin(th) * cos(ph))
			dirs.append(u)
			inside.append(_skull_hole_f(u) < 0.0)
			st.set_uv(Vector2(float(k) / segs, float(r) / rings))
			var col := c
			# shadowed rims make the sockets and the broken edge look deep
			col = col.darkened(0.45 * (1.0 - smoothstep(0.0, 0.07, maxf(_skull_hole_f(u), 0.0))))
			st.set_color(col)
			st.add_vertex(skull_point(_skull_snap(u)) * s)
	for r in range(rings):
		for k in range(segs):
			var i0 := r * (segs + 1) + k
			var i1 := i0 + segs + 1
			var n_in := int(inside[i0]) + int(inside[i0 + 1]) + int(inside[i1]) + int(inside[i1 + 1])
			var dc: Vector3 = (dirs[i0] + dirs[i0 + 1] + dirs[i1] + dirs[i1 + 1]).normalized()
			# (the nostrils are smaller than a cell: there the cell's centre decides)
			if n_in == 4 or (dc.y < -0.08 and dc.y > -0.4 and dc.z > 0.6 and _skull_hole_f(dc) < 0.0):
				continue   # wholly in an opening (cells on the rim stay; their inner corners sit on the rim)
			st.add_index(i0); st.add_index(i0 + 1); st.add_index(i1)
			st.add_index(i0 + 1); st.add_index(i1 + 1); st.add_index(i1)
	st.generate_normals()
	var mesh := st.commit()
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.roughness = 0.9
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	root.add_child(mi)
	# the inside wall: same shell, a touch smaller and darker, only its inner face drawn
	var mi2 := MeshInstance3D.new()
	mi2.mesh = mesh
	var m2 := StandardMaterial3D.new()
	m2.albedo_color = Color(0.25, 0.22, 0.17)
	m2.roughness = 0.95
	m2.cull_mode = BaseMaterial3D.CULL_FRONT
	mi2.material_override = m2
	mi2.position = SKULL_CTR * s * 0.06
	mi2.scale = Vector3.ONE * 0.94
	mi2.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi2)

## Stubby upper teeth along the bottom of the upper jaw (no lower jaw, like the ornament).
static func _skull_teeth(root: Node3D, s: float, c: Color) -> void:
	var tooth := c.lightened(0.25)
	var n := 5
	for i in range(n):
		var dx := (i - (n - 1) * 0.5) * 0.13
		var dy := -0.72
		var dz := sqrt(maxf(0.0, 1.0 - dx * dx - dy * dy))
		var p := skull_point(Vector3(dx, dy, dz)) * s
		var h := s * randf_range(0.045, 0.07)
		var t := Mk.box(root, Vector3(s * 0.036, h, s * 0.035), tooth, Vector3(p.x, maxf(h * 0.5, p.y - h * 0.3), p.z))
		t.rotation.y = atan2(dx, dz)

## Which directions (from the skull's centre) are open.
static func _skull_hole(d: Vector3) -> bool:
	return _skull_hole_f(d) < 0.0

## Solid shape of a decoration as capsules [a, b, radius] in its local space, made from its meshes:
## fish are pushed out of these so they swim around decorations instead of through them.
## Thin panels (door openings, sails) and tiny details (teeth, coins) are skipped.
static func _solids(root: Node3D, s: float) -> Array:
	var out := []
	var stack := [[root, Transform3D.IDENTITY]]
	while not stack.is_empty():
		var it: Array = stack.pop_back()
		var node: Node = it[0]
		var xf: Transform3D = it[1]
		for c in node.get_children():
			if not (c is Node3D):
				continue
			var cx: Transform3D = xf * c.transform
			stack.append([c, cx])
			if not (c is MeshInstance3D) or c.mesh == null:
				continue
			var bb: AABB = c.mesh.get_aabb()
			var ext := [bb.size.x * cx.basis.x.length(), bb.size.y * cx.basis.y.length(), bb.size.z * cx.basis.z.length()]
			var mx: float = ext.max()
			var mn: float = ext.min()
			if mx < s * 0.2 or mn < s * 0.06:
				continue
			var li := ext.find(mx)
			var others := []
			for i in range(3):
				if i != li:
					others.append(ext[i])
			var r: float = (others[0] + others[1]) * 0.25
			var axis: Vector3 = [cx.basis.x, cx.basis.y, cx.basis.z][li].normalized()
			var center: Vector3 = cx * bb.get_center()
			var half := maxf(0.0, mx * 0.5 - r)
			out.append([center - axis * half, center + axis * half, r])
	return out

## Builds a live plant. Its height is in meta "h", its material in meta "mat".
static func plant(id: String, growth: float, bleach := 0.0) -> Node3D:
	var p: Dictionary = Data.PLANTS[id]
	if p.kind == "coral":
		return _coral(id, growth, bleach)
	var h: float = p.height * (0.45 + 0.55 * clampf(growth, 0.0, 1.0))
	var root := Node3D.new()
	root.name = "Plant_" + id
	var m := ShaderMaterial.new()
	m.shader = PLANT_SHADER
	m.set_shader_parameter("color", p.color)
	m.set_shader_parameter("height", maxf(h, 0.02))
	m.set_shader_parameter("sway", 1.0 if p.kind in ["grass", "stem", "sword", "fern"] else 0.3)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) + int(growth * 10)
	match p.kind:
		"grass":
			var n := 14 if id != "hairgrass" else 30
			var spread := 0.05 if id != "hairgrass" else 0.08
			for i in range(n):
				var base := Vector3(rng.randf_range(-spread, spread), 0, rng.randf_range(-spread * 0.6, spread * 0.6))
				var lean := Vector3(rng.randf_range(-0.3, 0.3), 1, rng.randf_range(-0.3, 0.3)).normalized()
				_leaf(st, base, lean, h * rng.randf_range(0.6, 1.0), 0.006 if id != "hairgrass" else 0.003, rng.randf() * TAU)
		"stem":
			for k in range(3):
				var bx := Vector3(rng.randf_range(-0.03, 0.03), 0, rng.randf_range(-0.02, 0.02))
				var sh := h * rng.randf_range(0.7, 1.0)
				_leaf(st, bx, Vector3.UP, sh, 0.003, 0.0)
				var nl := int(sh / 0.025)
				for j in range(nl):
					var y := 0.02 + j * 0.025
					for side in [0.0, PI]:
						var a: float = j * 1.3 + side
						var dir := Vector3(cos(a), 0.35, sin(a)).normalized()
						_leaf(st, bx + Vector3(0, y, 0), dir, 0.036 if id != "hornwort" else 0.022, 0.011, a)
		"sword", "fern":
			var n := 9 if p.kind == "sword" else 7
			for i in range(n):
				var a := i * TAU / n + rng.randf() * 0.3
				var dir := Vector3(cos(a) * 0.45, 1.0, sin(a) * 0.45).normalized()
				_leaf(st, Vector3.ZERO, dir, h * rng.randf_range(0.7, 1.0), 0.022 if p.kind == "sword" else 0.012, a + PI * 0.5)
		"broad":
			for i in range(7):
				var a := i * TAU / 7.0 + rng.randf() * 0.4
				var dir := Vector3(cos(a) * 0.8, 0.7, sin(a) * 0.8).normalized()
				_leaf(st, Vector3(0, 0.005, 0), dir, h * rng.randf_range(0.7, 1.0), 0.03, a + PI * 0.5)
	var has_mesh: bool = p.kind in ["grass", "stem", "sword", "fern", "broad"]
	if has_mesh:
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		root.add_child(mi)
	match p.kind:
		"moss":
			for i in range(12):
				var r := rng.randf_range(0.012, 0.022)
				Mk.sphere(root, r, m, Vector3(rng.randf_range(-0.06, 0.06), r * 0.6, rng.randf_range(-0.04, 0.04)),
					Vector3(1, 0.7, 1), 6)
		"ball":
			Mk.sphere(root, 0.028, m, Vector3(0, 0.026, 0), Vector3.ONE, 10)
		"coral":
			if id == "coral_mushroom":
				for i in range(5):
					var pos := Vector3(rng.randf_range(-0.04, 0.04), 0.01, rng.randf_range(-0.03, 0.03))
					Mk.cyl(root, 0.022, 0.012, 0.012, Mk.mat(p.color, 0.4, 0.0, 0.5), pos, 10)
			else:
				for i in range(9):
					var a := rng.randf() * TAU
					var top := Vector3(cos(a) * 0.03, h * rng.randf_range(0.6, 1.0), sin(a) * 0.03)
					_leaf(st, Vector3.ZERO, top.normalized(), top.length(), 0.005, a)
					Mk.sphere(root, 0.008, Mk.mat(p.color.lightened(0.3), 0.3, 0.0, 1.2), top, Vector3.ONE, 6)
				st.generate_normals()
				var mi2 := MeshInstance3D.new()
				mi2.mesh = st.commit()
				mi2.material_override = m
				root.add_child(mi2)
	root.set_meta("h", maxf(h, 0.04))
	root.set_meta("mat", m)
	return root

## Corals and anemones. bleach 0..100 fades them to white and kills their glow.
static func _coral(id: String, growth: float, bleach: float) -> Node3D:
	var p: Dictionary = Data.PLANTS[id]
	var g := clampf(growth, 0.0, 1.0)
	var h: float = p.height * (0.45 + 0.55 * g)
	var sc := 0.55 + 0.45 * g          # overall colony size
	var b := clampf(bleach / 100.0, 0.0, 1.0)
	var white := Color(0.95, 0.94, 0.9)
	var base_c: Color = p.color.lerp(white, b)
	var glow := 0.9 * (1.0 - b)
	var root := Node3D.new()
	root.name = "Coral_" + id
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) + 7
	var body := Mk.mat(base_c, 0.55, 0.0, glow * 0.35)
	var tip := Mk.mat(base_c.lightened(0.35).lerp(white, b * 0.5), 0.35, 0.0, glow)
	var rock := Mk.mat(Color(0.78, 0.74, 0.66).lerp(Color(0.6, 0.55, 0.5), 0.3), 0.95)
	# every frag sits on a little rock / plug
	Mk.sphere(root, 0.035 * sc, rock, Vector3(0, 0.008, 0), Vector3(1.3, 0.45, 1.1), 8)
	match id:
		"coral_zoa", "coral_gsp":
			# carpet of small polyps
			var n := int(10 + 16 * g)
			var r := 0.007 if id == "coral_zoa" else 0.004
			var ring := Mk.mat(Color(0.2, 0.9, 1.0).lerp(white, b), 0.4, 0.0, glow) if id == "coral_zoa" else tip
			for i in range(n):
				var a := rng.randf() * TAU
				var d := sqrt(rng.randf()) * 0.05 * sc
				var pos := Vector3(cos(a) * d, 0.016, sin(a) * d)
				Mk.cyl(root, r, r * 0.8, 0.012 if id == "coral_zoa" else 0.016, body, pos, 6)
				Mk.cyl(root, r * 1.15, r * 1.15, 0.002, ring, pos + Vector3(0, 0.007, 0), 8)
		"coral_duncan":
			for i in range(int(4 + 5 * g)):
				var a := rng.randf() * TAU
				var d := rng.randf() * 0.03 * sc
				var ht := rng.randf_range(0.02, 0.04) * sc
				var pos := Vector3(cos(a) * d, 0.01 + ht * 0.5, sin(a) * d)
				Mk.cyl(root, 0.006, 0.007, ht, Color(0.5, 0.45, 0.4).lerp(white, b), pos, 6)
				Mk.cyl(root, 0.016, 0.01, 0.008, body, pos + Vector3(0, ht * 0.5 + 0.004, 0), 10)
				Mk.sphere(root, 0.006, tip, pos + Vector3(0, ht * 0.5 + 0.009, 0), Vector3(1, 0.6, 1), 6)
		"coral_torch", "coral_hammer", "coral_frogspawn":
			# long fleshy tentacles on a branching skeleton; each type has its own tip shape
			for i in range(int(5 + 7 * g)):
				var a := rng.randf() * TAU
				var lean := Vector3(cos(a) * 0.35, 1.0, sin(a) * 0.35).normalized()
				var ln := h * rng.randf_range(0.6, 1.0)
				var top := Vector3(cos(a) * 0.015, 0.01, sin(a) * 0.015) + lean * ln
				var stalk := Mk.cyl(root, 0.006, 0.009, ln, body, (top + Vector3(0, 0.01, 0)) * 0.5, 6)
				var ax := Vector3.UP.cross(lean)
				if ax.length() > 0.001:
					stalk.rotate(ax.normalized(), Vector3.UP.angle_to(lean))
				match id:
					"coral_torch":
						Mk.sphere(root, 0.008, tip, top, Vector3.ONE, 6)
					"coral_hammer":
						var hm := Mk.box(root, Vector3(0.03, 0.01, 0.012), tip, top)
						hm.rotation.y = a
					"coral_frogspawn":
						for k in range(4):
							var o := Vector3(rng.randf_range(-0.01, 0.01), rng.randf_range(0.0, 0.008), rng.randf_range(-0.01, 0.01))
							Mk.sphere(root, 0.005, tip, top + o, Vector3.ONE, 5)
		"coral_acro":
			# branching staghorn with glowing tips
			_branch(root, Vector3(0, 0.01, 0), Vector3.UP, h * 0.45, 0.009 * sc, 3, body, tip, rng)
		"coral_kenya":
			_branch(root, Vector3(0, 0.01, 0), Vector3.UP, h * 0.4, 0.008 * sc, 3, body, tip, rng)
			for i in range(14):
				var pos := Vector3(rng.randf_range(-0.04, 0.04) * sc, rng.randf_range(0.3, 1.0) * h, rng.randf_range(-0.04, 0.04) * sc)
				Mk.sphere(root, 0.006, tip, pos, Vector3.ONE, 5)
		"coral_monti":
			# stacked plates
			for i in range(int(2 + 3 * g)):
				var y := 0.015 + i * 0.018
				var r := (0.06 - i * 0.008) * sc
				var pl := Mk.cyl(root, r, r * 0.9, 0.006, body, Vector3(rng.randf_range(-0.01, 0.01), y, rng.randf_range(-0.01, 0.01)), 14)
				pl.rotation = Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
				Mk.cyl(root, r * 1.02, r * 1.02, 0.002, tip, pl.position + Vector3(0, 0.003, 0), 14).rotation = pl.rotation
		"coral_brain":
			var dome := Mk.sphere(root, 0.05 * sc, body, Vector3(0, 0.02, 0), Vector3(1, 0.6, 1), 14)
			dome.name = "Dome"
			for i in range(6):   # meandering grooves
				var gr := Mk.box(root, Vector3(0.09 * sc, 0.004, 0.004), tip, Vector3(0, 0.02 + 0.03 * sc * 0.95, -0.03 * sc + i * 0.012 * sc))
				gr.rotation.y = sin(i * 1.7) * 0.4
				gr.position.y = 0.02 + 0.03 * sc * sqrt(maxf(0.0, 1.0 - pow((-0.03 + i * 0.012) / 0.05, 2.0)))
		"coral_leather":
			# toadstool: a stalk with a wide cap covered in tiny polyps
			Mk.cyl(root, 0.018 * sc, 0.022 * sc, h * 0.55, body, Vector3(0, h * 0.28, 0), 12)
			Mk.sphere(root, 0.055 * sc, body, Vector3(0, h * 0.58, 0), Vector3(1, 0.28, 1), 14)
			for i in range(18):
				var a := rng.randf() * TAU
				var d := sqrt(rng.randf()) * 0.05 * sc
				Mk.cyl(root, 0.002, 0.002, 0.008, tip, Vector3(cos(a) * d, h * 0.58 + 0.014 * sc, sin(a) * d), 4)
		"anemone_bta", "coral_rainbow_bta":
			# soft column with swaying bubble-tipped tentacles (clownfish love these)
			Mk.cyl(root, 0.025 * sc, 0.03 * sc, 0.02, Mk.mat(Color(0.85, 0.5, 0.4).lerp(white, b), 0.6), Vector3(0, 0.02, 0), 12)
			var m := ShaderMaterial.new()
			m.shader = PLANT_SHADER
			m.set_shader_parameter("color", base_c)
			m.set_shader_parameter("height", maxf(h, 0.02))
			m.set_shader_parameter("sway", 0.7)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var n := int(18 + 14 * g)
			for i in range(n):
				var a := i * TAU / n + rng.randf() * 0.2
				var d := rng.randf_range(0.005, 0.03) * sc
				var dir := Vector3(cos(a) * 0.6, 1.0, sin(a) * 0.6).normalized()
				var ln := h * rng.randf_range(0.55, 0.9)
				_leaf(st, Vector3(cos(a) * d, 0.028, sin(a) * d), dir, ln, 0.007, a + PI * 0.5)
				var tc := tip
				if id == "coral_rainbow_bta":
					tc = Mk.mat(Color.from_hsv(fmod(float(i) / n + 0.9, 1.0), 0.6, 1.0).lerp(white, b), 0.35, 0.0, glow)
				Mk.sphere(root, 0.006, tc, Vector3(cos(a) * d, 0.028, sin(a) * d) + dir * ln * 0.95, Vector3.ONE, 5)
			st.generate_normals()
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = m
			root.add_child(mi)
			root.set_meta("anemone", true)
		_:
			# mushroom coral (and anything else): flat discs
			for i in range(int(3 + 4 * g)):
				var pos := Vector3(rng.randf_range(-0.04, 0.04) * sc, 0.012, rng.randf_range(-0.03, 0.03) * sc)
				Mk.cyl(root, 0.022, 0.012, 0.01, body, pos, 10)
				Mk.sphere(root, 0.004, tip, pos + Vector3(0, 0.006, 0), Vector3(1, 0.5, 1), 5)
	root.set_meta("h", maxf(h, 0.04))
	var mm := ShaderMaterial.new()   # nibble wiggle expects a material meta; corals just ignore it
	mm.shader = PLANT_SHADER
	root.set_meta("mat", mm)
	root.set_meta("coral", true)
	StaticBatch.fuse(root)      # dozens of polyps and branches -> two or three meshes
	return root

## Recursive branching for staghorn / kenya tree corals.
static func _branch(root: Node3D, from: Vector3, dir: Vector3, length: float, r: float, depth: int,
		body: Material, tip: Material, rng: RandomNumberGenerator) -> void:
	var to := from + dir * length
	var c := Mk.cyl(root, r * 0.75, r, length, body, (from + to) * 0.5, 6)
	var axis := Vector3.UP.cross(dir)
	if axis.length() > 0.001:
		c.rotate(axis.normalized(), Vector3.UP.angle_to(dir))
	if depth <= 0:
		Mk.sphere(root, r * 1.1, tip, to, Vector3.ONE, 6)
		return
	for i in range(2 + (1 if rng.randf() < 0.4 else 0)):
		var a := rng.randf() * TAU
		var nd := (dir + Vector3(cos(a), 0.1, sin(a)) * 0.6).normalized()
		_branch(root, to, nd, length * 0.72, r * 0.75, depth - 1, body, tip, rng)

static func _leaf(st: SurfaceTool, base: Vector3, dir: Vector3, length: float, width: float, twist: float) -> void:
	# a real leaf: narrow stalk, widest past the middle, pointed tip, folded along the midrib,
	# arching outward and drooping under its own weight; every leaf a slightly different green
	var side := Vector3(cos(twist), 0, sin(twist)) * width
	var out := Vector3(dir.x, 0, dir.z)
	out = out.normalized() if out.length() > 0.01 else side.normalized()
	var fold := side.cross(dir).normalized() * width * 0.3
	var shade := 0.82 + 0.3 * fmod(absf(sin(twist * 12.9898 + length * 78.233)) * 437.0, 1.0)
	var tint := Color(shade * (0.95 + 0.1 * sin(twist * 3.0)), shade, shade * (0.9 + 0.12 * cos(twist * 5.0)))
	var segs := 7
	var prev := []
	var uvs := [0.0, 0.5, 1.0]
	for i in range(segs + 1):
		var t := float(i) / segs
		var wv := pow(sin(PI * clampf(t * 0.92 + 0.04, 0.0, 1.0)), 0.75) * (1.0 - 0.25 * t)
		if t < 0.08:
			wv *= 0.35
		if i == segs:
			wv = 0.0
		var droop := (out * 0.35 + Vector3(0, -0.4, 0)) * t * t * length * clampf(length * 4.0, 0.15, 1.0)
		var c := base + dir * length * t + droop
		var row := [c - side * wv, c + fold * wv, c + side * wv]
		if i > 0:
			var t0 := float(i - 1) / segs
			for k in range(2):
				var quad := [[prev[k], uvs[k], t0], [prev[k + 1], uvs[k + 1], t0], [row[k + 1], uvs[k + 1], t],
					[prev[k], uvs[k], t0], [row[k + 1], uvs[k + 1], t], [row[k], uvs[k], t]]
				for q in quad:
					st.set_color(tint)
					st.set_uv(Vector2(q[1], q[2]))
					st.add_vertex(q[0])
		prev = row

const WOOD_SHADER := preload("res://shaders/wood.gdshader")

## Wood material: mode 0 = weathered driftwood, 1 = furniture planks.
static func wood_mat(c: Color, mode: int, contrast := 1.0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WOOD_SHADER
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("contrast", contrast)
	m.set_shader_parameter("seed", randf() * 10.0)
	return m

## A driftwood branch along local Y (centred like a cylinder): thick at the bottom, tapering,
## gently bent and twisted, with knobbly knots and a couple of broken-off twig stubs.
static func _wood_branch(parent: Node, length: float, r_bot: float, r_top: float, mat: Material, sd: int) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = sd
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := 18
	var sides := 9
	var knots := []
	for k in range(3):
		knots.append([rng.randf_range(0.15, 0.85), rng.randf() * TAU, rng.randf_range(0.25, 0.5)])
	var bend := Vector2(rng.randf_range(-0.07, 0.07), rng.randf_range(-0.07, 0.07)) * length
	var grid := []
	for j in range(rings + 1):
		var t := float(j) / rings
		var c := Vector3(bend.x * sin(t * PI), -length * 0.5 + t * length, bend.y * sin(t * PI * 1.3))
		var r := lerpf(r_bot, r_top, pow(t, 0.8))
		if j == rings:
			r *= 0.55     # snapped-off end
		var row := []
		for i in range(sides + 1):
			var a := TAU * i / sides + t * 1.2          # slight twist
			var rr := r * (1.0 + 0.12 * sin(a * 3.0 + sd) + 0.06 * sin(a * 5.0 + t * 9.0))
			for kn in knots:
				var dt := absf(t - float(kn[0]))
				var da := absf(wrapf(a - float(kn[1]), -PI, PI))
				rr += r * float(kn[2]) * maxf(0.0, 1.0 - dt * 14.0) * maxf(0.0, 1.0 - da * 1.2)
			row.append([c + Vector3(cos(a), 0, sin(a)) * rr, Vector2(float(i) / sides, t * length * 10.0)])
		grid.append(row)
	for j in range(rings):
		for i in range(sides):
			for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
				var v: Array = grid[q[1]][q[0]]
				st.set_uv(v[1])
				st.add_vertex(v[0])
	# close the ends
	for j in [0, rings]:
		var cen := Vector3.ZERO
		for i in range(sides):
			cen += grid[j][i][0]
		cen /= sides
		for i in range(sides):
			var a: Vector3 = grid[j][i][0]
			var b: Vector3 = grid[j][i + 1][0]
			st.set_uv(Vector2(0.5, 0.0))
			if j == 0:
				st.add_vertex(cen); st.add_vertex(b); st.add_vertex(a)
			else:
				st.add_vertex(cen); st.add_vertex(a); st.add_vertex(b)
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	# broken twig stubs
	for k in range(2):
		var t := rng.randf_range(0.3, 0.75)
		var a := rng.randf() * TAU
		var r := lerpf(r_bot, r_top, t)
		var stub := Mk.cyl(mi, r * 0.18, r * 0.45, r * 2.2, mat, Vector3(cos(a) * r * 1.3, -length * 0.5 + t * length, sin(a) * r * 1.3), 6)
		stub.rotation = Vector3(sin(a) * 1.1, 0, -cos(a) * 1.1)
	return mi

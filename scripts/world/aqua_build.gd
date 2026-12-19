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
			# hollow cranium with real openings: you can watch small fish swimming around inside
			_skull_shell(root, s, c)
			# lower jaw, under the open mouth
			Mk.box(root, Vector3(s * 0.46, s * 0.1, s * 0.4), c.darkened(0.08), Vector3(0, s * 0.07, s * 0.12))
			Mk.prism(root, Vector3(s * 0.09, s * 0.1, s * 0.04), dark, Vector3(0, s * 0.45, s * 0.53)).rotation.x = PI
			# square-ish teeth along the top and bottom of the mouth slot
			for i in range(6):
				Mk.box(root, Vector3(s * 0.055, s * 0.06, s * 0.035), Color(0.95, 0.93, 0.85),
					Vector3(-s * 0.15 + i * s * 0.06, s * 0.375, s * 0.475))
			for i in range(5):
				Mk.box(root, Vector3(s * 0.055, s * 0.05, s * 0.035), Color(0.92, 0.9, 0.82),
					Vector3(-s * 0.12 + i * s * 0.06, s * 0.235, s * 0.41))
			hide.append(Vector3(0, s * 0.48, -s * 0.05))
			doors.append(Vector3(0, s * 0.3, s * 0.75))
			root.set_meta("roam", Vector3(s * 0.2, s * 0.12, s * 0.22))   # room to swim around inside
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
			var w1 := Mk.cyl(root, s * 0.05, s * 0.1, s * 1.6, c, Vector3(0, s * 0.35, 0), 7)
			w1.rotation = Vector3(0.3, 0, 1.1)
			var w2 := Mk.cyl(root, s * 0.02, s * 0.06, s * 0.9, c.darkened(0.1), Vector3(s * 0.3, s * 0.6, 0.0), 6)
			w2.rotation = Vector3(-0.3, 0, -0.5)
			var w3 := Mk.cyl(root, s * 0.02, s * 0.05, s * 0.7, c, Vector3(-s * 0.35, s * 0.55, s * 0.05), 6)
			w3.rotation = Vector3(0.2, 0, 0.7)
		"cave":
			Mk.sphere(root, s * 0.5, c, Vector3(-s * 0.45, s * 0.3, 0), Vector3(0.7, 1.2, 1.0), 10)
			Mk.sphere(root, s * 0.5, c.darkened(0.1), Vector3(s * 0.45, s * 0.28, 0), Vector3(0.8, 1.1, 1.0), 10)
			Mk.sphere(root, s * 0.5, c.lightened(0.05), Vector3(0, s * 0.72, 0), Vector3(1.8, 0.55, 1.0), 10)
			Mk.box(root, Vector3(s * 0.6, s * 0.4, s * 0.1), dark, Vector3(0, s * 0.25, -s * 0.45))
			hide.append(Vector3(0, s * 0.25, 0))
			doors.append(Vector3(0, s * 0.25, -s * 0.62))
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
			Mk.cyl(root, s * 0.15, s * 0.6, s * 0.75, c, Vector3(0, s * 0.37, 0), 10)
			Mk.cyl(root, s * 0.14, s * 0.18, s * 0.06, Color(1.0, 0.35, 0.05), Vector3(0, s * 0.76, 0), 10).material_override = \
				Mk.mat(Color(1.0, 0.35, 0.05), 0.5, 0.0, 2.0)
			bubbles(root, Vector3(0, s * 0.8, 0), water_h - s * 0.8, 18, 0.02)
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
	root.set_meta("solids", _solids(root, s))
	return root

## The skull's cranium as a thin, two-sided shell with holes: round eye sockets, a wide mouth slot
## and a broken-away temple on one side.
static func _skull_shell(root: Node3D, s: float, c: Color) -> void:
	var ctr := Vector3(0, s * 0.5, -s * 0.05)
	var rad := Vector3(0.5, 0.45, 0.55) * s
	var rings := 22
	var segs := 32
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r in range(rings):
		for k in range(segs):
			var cells := []
			for q in [[r, k], [r, k + 1], [r + 1, k + 1], [r + 1, k]]:
				var th := PI * float(q[0]) / rings          # 0 = top
				var ph := TAU * float(q[1]) / segs
				cells.append(Vector3(sin(th) * sin(ph), cos(th), sin(th) * cos(ph)))
			var d: Vector3 = (cells[0] + cells[1] + cells[2] + cells[3]).normalized()
			if _skull_hole(d):
				continue
			var v := []
			for u in cells:
				v.append(ctr + u * rad)
			for tri in [[0, 1, 2], [0, 2, 3]]:
				var a: Vector3 = v[tri[0]]
				var b: Vector3 = v[tri[1]]
				var cc: Vector3 = v[tri[2]]
				if (b - a).cross(cc - a).length_squared() < 1e-14:
					continue
				for i in tri:
					st.set_normal(Vector3(cells[i].x / rad.x, cells[i].y / rad.y, cells[i].z / rad.z).normalized())
					st.add_vertex(v[i])
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # the inside shows through the holes
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	root.add_child(mi)

## Which directions (from the skull's centre) are open.
static func _skull_hole(d: Vector3) -> bool:
	# eye sockets: two round holes high on the face
	for sx in [-1.0, 1.0]:
		if Vector2(d.x - sx * 0.33, d.y - 0.2).length() < 0.17 and d.z > 0.5:
			return true
	# mouth: a wide, low slot
	if d.z > 0.5 and d.y > -0.62 and d.y < -0.25 and absf(d.x) < 0.44:
		return true
	# broken temple on the left side, with a jagged edge
	var edge := -0.5 + 0.08 * sin(atan2(d.y, d.z) * 7.0)
	if d.x < edge and d.y > -0.25 and d.y < 0.7:
		return true
	return false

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
						_leaf(st, bx + Vector3(0, y, 0), dir, 0.03 if id != "hornwort" else 0.02, 0.008, a)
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
	var side := Vector3(cos(twist), 0, sin(twist)) * width
	var segs := 4
	for i in range(segs):
		var t0 := float(i) / segs
		var t1 := float(i + 1) / segs
		var w0 := sin(PI * (0.15 + 0.85 * t0)) * 0.5 + 0.5 * (1.0 - t0)
		var w1 := sin(PI * (0.15 + 0.85 * t1)) * 0.5 + 0.5 * (1.0 - t1)
		if i == segs - 1:
			w1 = 0.05
		var bend0 := Vector3(0, -0.15, 0) * t0 * t0 * length
		var bend1 := Vector3(0, -0.15, 0) * t1 * t1 * length
		var p0 := base + dir * length * t0 + bend0
		var p1 := base + dir * length * t1 + bend1
		var a := p0 - side * w0
		var b := p0 + side * w0
		var c := p1 + side * w1
		var d := p1 - side * w1
		st.set_uv(Vector2(0, t0)); st.add_vertex(a)
		st.set_uv(Vector2(1, t0)); st.add_vertex(b)
		st.set_uv(Vector2(1, t1)); st.add_vertex(c)
		st.set_uv(Vector2(0, t0)); st.add_vertex(a)
		st.set_uv(Vector2(1, t1)); st.add_vertex(c)
		st.set_uv(Vector2(0, t1)); st.add_vertex(d)

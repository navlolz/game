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
	p.amount = amount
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
	match d.kind:
		"skull":
			Mk.sphere(root, s * 0.5, c, Vector3(0, s * 0.48, -s * 0.05), Vector3(1.0, 0.9, 1.1))
			Mk.box(root, Vector3(s * 0.55, s * 0.2, s * 0.45), c.darkened(0.08), Vector3(0, s * 0.12, s * 0.12))
			for sx in [-1, 1]:
				Mk.sphere(root, s * 0.13, dark, Vector3(sx * s * 0.17, s * 0.5, s * 0.38), Vector3(1, 1.1, 0.6))
			Mk.prism(root, Vector3(s * 0.1, s * 0.12, s * 0.05), dark, Vector3(0, s * 0.33, s * 0.44)).rotation.x = PI
			for i in range(5):
				Mk.box(root, Vector3(s * 0.07, s * 0.08, s * 0.03), Color(0.95, 0.93, 0.85),
					Vector3(-s * 0.18 + i * s * 0.09, s * 0.21, s * 0.35))
			hide.append(Vector3(0, s * 0.45, -s * 0.05))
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
		"ship":
			var hull := Node3D.new()
			hull.rotation = Vector3(0.15, 0.3, 0.28)
			root.add_child(hull)
			Mk.box(hull, Vector3(s * 1.4, s * 0.45, s * 0.55), c, Vector3(0, s * 0.25, 0))
			Mk.prism(hull, Vector3(s * 0.55, s * 0.4, s * 0.45), c, Vector3(-s * 0.85, s * 0.27, 0)).rotation.z = PI * 0.5
			Mk.cyl(hull, s * 0.03, s * 0.04, s * 0.9, c.darkened(0.2), Vector3(s * 0.1, s * 0.9, 0), 6)
			Mk.box(hull, Vector3(s * 0.04, s * 0.35, s * 0.5), Color(0.8, 0.75, 0.6, 0.8), Vector3(s * 0.12, s * 0.95, 0))
			Mk.box(hull, Vector3(s * 0.3, s * 0.2, 0.01), dark, Vector3(s * 0.2, s * 0.22, s * 0.28))
			hide.append(Vector3(s * 0.1, s * 0.22, 0))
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
		"hut":
			Mk.sphere(root, s * 0.5, c, Vector3(0, 0, 0), Vector3(1, 1.1, 1), 12)
			Mk.sphere(root, s * 0.17, dark, Vector3(0, s * 0.12, s * 0.42), Vector3(1, 1.2, 0.4), 8)
			hide.append(Vector3(0, s * 0.18, 0))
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
	root.set_meta("size", s)
	return root

## Builds a live plant. Its height is in meta "h", its material in meta "mat".
static func plant(id: String, growth: float) -> Node3D:
	var p: Dictionary = Data.PLANTS[id]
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

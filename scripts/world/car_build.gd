class_name CarBuild
## Parked cars with smooth, lofted bodies: a rounded lower body, a tinted glass cabin with a painted
## roof, wheels with tyres, rims and hubcaps, head- and tail-lights, mirrors, door seams and handles.
## Local space: the car points along +Z, ground at y = 0.

## Superellipse ring (rounded rectangle) centred at (0, cy, z), half-width hw, half-height hh.
static func _ring(z: float, cy: float, hw: float, hh: float, n := 16, p := 4.0) -> PackedVector3Array:
	var out := PackedVector3Array()
	for i in range(n):
		var a := TAU * float(i) / n
		var c := cos(a)
		var s := sin(a)
		var x := hw * signf(c) * pow(absf(c), 2.0 / p)
		var y := hh * signf(s) * pow(absf(s), 2.0 / p)
		out.append(Vector3(x, cy + y, z))
	return out

## Joins a list of equal-sized rings into a closed, smooth-shaded surface with end caps.
static func loft(parent: Node3D, rings: Array, mat: Material) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var n: int = rings[0].size()
	for r in range(rings.size() - 1):
		var a: PackedVector3Array = rings[r]
		var b: PackedVector3Array = rings[r + 1]
		for i in range(n):
			var j := (i + 1) % n
			st.add_vertex(a[i]); st.add_vertex(b[j]); st.add_vertex(b[i])
			st.add_vertex(a[i]); st.add_vertex(a[j]); st.add_vertex(b[j])
	# caps
	for e in [0, rings.size() - 1]:
		var ring: PackedVector3Array = rings[e]
		var c := Vector3.ZERO
		for v in ring:
			c += v
		c /= n
		for i in range(n):
			var j := (i + 1) % n
			if e == 0:
				st.add_vertex(c); st.add_vertex(ring[i]); st.add_vertex(ring[j])
			else:
				st.add_vertex(c); st.add_vertex(ring[j]); st.add_vertex(ring[i])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	parent.add_child(mi)
	return mi

static func paint(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = 0.55
	m.roughness = 0.22
	m.metallic_specular = 0.8
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

## kind: "sedan", "hatch" or "suv"
static func build(parent: Node3D, pos: Vector3, yaw: float, color: Color, kind := "sedan") -> Node3D:
	var car := Node3D.new()
	car.position = pos
	car.rotation.y = yaw
	parent.add_child(car)
	var L := 4.5
	var Wd := 0.9            # half width
	var belt := 0.95         # top of the doors
	var roof := 1.42
	var clear := 0.28
	var cab0 := 0.3          # where the windscreen starts (fraction of length from the back)
	var cab1 := 0.72
	match kind:
		"hatch":
			L = 3.9
			roof = 1.45
			cab0 = 0.12
			cab1 = 0.7
		"suv":
			L = 4.7
			Wd = 0.95
			belt = 1.1
			roof = 1.75
			clear = 0.38
			cab0 = 0.1
			cab1 = 0.72
	var body_m := paint(color)
	# ---- lower body: rings along the length, ends rounded off
	var rings := []
	var N := 26
	for k in range(N + 1):
		var s := float(k) / N                      # 0 = rear, 1 = front
		var e := pow(1.0 - pow(absf(2.0 * s - 1.0), 7.0), 0.22)
		var top := belt
		if s > cab1:                               # bonnet slopes down to the front
			top = lerpf(belt, belt - 0.12, smoothstep(cab1, 1.0, s))
		elif s < cab0 and kind == "sedan":         # boot
			top = belt - 0.03
		var bot := clear + 0.06 * pow(absf(2.0 * s - 1.0), 4.0)
		var hh := (top - bot) * 0.5 * maxf(e, 0.35)
		var cy := (top + bot) * 0.5
		rings.append(_ring((s - 0.5) * L, cy, Wd * maxf(e, 0.55), hh, 20, 5.0))
	loft(car, rings, body_m)
	# ---- glass cabin with a painted roof on top
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.06, 0.08, 0.1)
	glass.metallic = 0.4
	glass.roughness = 0.04
	glass.metallic_specular = 1.0
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	var cr := []
	var M := 16
	for k in range(M + 1):
		var t := float(k) / M
		var s := lerpf(cab0, cab1, t)
		# windscreen and rear window rake
		var rise := smoothstep(0.0, 0.32, t) if kind != "suv" else smoothstep(0.0, 0.12, t)
		var fall := 1.0 - smoothstep(0.62, 1.0, t)
		var h := (roof - belt) * minf(rise, fall)
		h = maxf(h, 0.02)
		var hw := Wd * lerpf(0.86, 0.8, h / (roof - belt))
		cr.append(_ring((s - 0.5) * L, belt - 0.02 + h * 0.5, hw, h * 0.5 + 0.02, 16, 6.0))
	loft(car, cr, glass)
	# roof panel
	var rr := []
	var r0 := 0.3 if kind != "suv" else 0.15
	var r1 := 0.62 if kind != "suv" else 0.97
	for k in range(9):
		var t := lerpf(r0, r1, float(k) / 8.0)
		var s := lerpf(cab0, cab1, t)
		var hw := Wd * 0.8
		rr.append(_ring((s - 0.5) * L, roof + 0.005, hw * (1.0 - 0.05 * pow(absf(float(k) / 4.0 - 1.0), 4.0)), 0.025, 16, 6.0))
	loft(car, rr, body_m)
	# pillars between the windows (B-pillar)
	var dark := Mk.mat(Color(0.03, 0.03, 0.035), 0.4)
	var bz := (lerpf(cab0, cab1, 0.5) - 0.5) * L
	for sx in [-1, 1]:
		Mk.box(car, Vector3(0.02, roof - belt, 0.09), dark, Vector3(sx * Wd * 0.83, (roof + belt) * 0.5, bz))
	# ---- wheels: tyre, rim, hubcap, and a dark arch behind each
	var tyre := Mk.mat(Color(0.05, 0.05, 0.05), 0.9)
	var rim := Mk.mat(Color(0.75, 0.76, 0.78), 0.25, 0.9)
	var wr := 0.33 if kind != "suv" else 0.38
	for wz in [-L * 0.33, L * 0.32]:
		for sx in [-1, 1]:
			var wx: float = sx * (Wd - 0.12)
			var arch := Mk.cyl(car, wr + 0.06, wr + 0.06, 0.2, dark, Vector3(wx, wr + 0.02, wz), 18)
			arch.rotation.z = PI * 0.5
			var t := Mk.cyl(car, wr, wr, 0.22, tyre, Vector3(wx + sx * 0.02, wr, wz), 22)
			t.rotation.z = PI * 0.5
			var r := Mk.cyl(car, wr * 0.68, wr * 0.68, 0.02, rim, Vector3(wx + sx * 0.13, wr, wz), 18)
			r.rotation.z = PI * 0.5
			for sp in range(5):
				var spoke := Mk.box(car, Vector3(0.012, wr * 1.2, 0.05), rim, Vector3(wx + sx * 0.135, wr, wz))
				spoke.rotation.x = sp * TAU / 5.0
			var hub := Mk.cyl(car, wr * 0.18, wr * 0.18, 0.03, Mk.mat(Color(0.5, 0.5, 0.52), 0.3, 0.8), Vector3(wx + sx * 0.145, wr, wz), 10)
			hub.rotation.z = PI * 0.5
	# ---- lights, grille, bumpers, mirrors, handles
	var fz := L * 0.5
	var head := Mk.mat(Color(0.95, 0.95, 0.9), 0.1, 0.3, 0.6)
	var tail := Mk.mat(Color(0.7, 0.03, 0.03), 0.2, 0.1, 0.8)
	var hy := belt - 0.18
	for sx in [-1, 1]:
		var hl := Mk.sphere(car, 0.12, head, Vector3(sx * Wd * 0.62, hy, fz - 0.12), Vector3(1.3, 0.42, 0.35), 12)
		hl.rotation.y = sx * 0.3
		var tl := Mk.box(car, Vector3(0.32, 0.08, 0.03), tail, Vector3(sx * Wd * 0.6, hy + 0.06, -fz + 0.1))
		tl.rotation.y = -sx * 0.3
		var mirror := Mk.sphere(car, 0.07, body_m, Vector3(sx * (Wd + 0.04), belt + 0.06, (cab1 - 0.5) * L - 0.1), Vector3(0.6, 0.7, 1.0), 10)
		mirror.name = "Mirror"
		for dz in [0.15, -0.75]:
			Mk.box(car, Vector3(0.015, 0.025, 0.12), Mk.mat(Color(0.7, 0.7, 0.72), 0.3, 0.8),
				Vector3(sx * (Wd * 0.995), belt - 0.12, dz))
		# door seams
		for dz in [0.65, -0.3, -1.1]:
			Mk.box(car, Vector3(0.004, belt - clear - 0.2, 0.006), dark, Vector3(sx * Wd * 0.985, (belt + clear) * 0.5, dz))
	Mk.box(car, Vector3(Wd * 0.9, 0.12, 0.04), Mk.mat(Color(0.06, 0.06, 0.07), 0.4), Vector3(0, hy - 0.08, fz - 0.03))   # grille
	Mk.box(car, Vector3(Wd * 1.7, 0.1, 0.1), Mk.mat(Color(0.08, 0.08, 0.09), 0.7), Vector3(0, clear + 0.1, fz - 0.04))   # bumpers
	Mk.box(car, Vector3(Wd * 1.7, 0.1, 0.1), Mk.mat(Color(0.08, 0.08, 0.09), 0.7), Vector3(0, clear + 0.1, -fz + 0.04))
	Mk.box(car, Vector3(0.34, 0.11, 0.01), Mk.mat(Color(0.95, 0.95, 0.9), 0.5), Vector3(0, clear + 0.22, -fz - 0.005))     # plate
	return car

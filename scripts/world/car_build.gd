class_name CarBuild
## Parked cars: a pressed-metal body with a crease along the doors and real openings for the wheels, a
## cabin with separate windows between painted pillars, alloy wheels, lamps, seams, mirrors and trim.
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
	# caps: flat, so they don't pull the shading of the edges inwards
	st.set_smooth_group(-1)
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

## Half-round wheel arch on the side of a body: an optional dark opening and a raised lip round it.
static func arch(parent: Node3D, c: Vector3, sx: float, r: float, proud: float, lip_w: float, dark: Material, lip: Material) -> void:
	const N := 24
	if dark != null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in range(N):
			var p0 := Vector3(0, sin(PI * k / N) * r, cos(PI * k / N) * r)
			var p1 := Vector3(0, sin(PI * (k + 1) / N) * r, cos(PI * (k + 1) / N) * r)
			for q in ([Vector3.ZERO, p0, p1] if sx > 0 else [Vector3.ZERO, p1, p0]):
				st.set_normal(Vector3(sx, 0, 0))
				st.add_vertex(q)
		Mk._mi(st.commit(), dark, c + Vector3(sx * 0.014, 0, 0), parent)
	var rings := []
	for k in range(N + 1):
		var d := Vector3(0, sin(PI * k / N), cos(PI * k / N))
		var ring := PackedVector3Array()
		for q in [[0.0, 0.0], [proud * 0.8, 0.0], [proud, lip_w * 0.25], [proud * 0.8, lip_w * 0.8], [0.0, lip_w]]:
			ring.append(d * (r + q[1]) + Vector3(sx * (0.012 + q[0]), 0, 0))
		rings.append(ring)
	var two := lip.duplicate() as StandardMaterial3D
	two.cull_mode = BaseMaterial3D.CULL_DISABLED
	loft(parent, rings, two).position = c

const KINDS := {
	# L length, W half width, belt = bottom of the windows, nose = bonnet height at the front,
	# za..zd = foot of the windscreen, roof front, roof back, foot of the rear window; zf/zr axles; r wheel
	"sedan": {"L": 4.6, "W": 0.91, "belt": 0.93, "roof": 1.43, "clear": 0.22, "nose": 0.74, "za": 1.0, "zb": 0.22, "zc": -0.95, "zd": -1.62, "zf": 1.4, "zr": -1.36, "r": 0.335},
	"hatch": {"L": 4.0, "W": 0.88, "belt": 0.94, "roof": 1.47, "clear": 0.22, "nose": 0.77, "za": 0.98, "zb": 0.28, "zc": -1.4, "zd": -1.86, "zf": 1.22, "zr": -1.24, "r": 0.325},
	"suv": {"L": 4.65, "W": 0.94, "belt": 1.07, "roof": 1.72, "clear": 0.3, "nose": 0.93, "za": 1.02, "zb": 0.42, "zc": -1.9, "zd": -2.2, "zf": 1.42, "zr": -1.4, "r": 0.38},
}
const SIDE_V := [0.0, 0.05, 0.16, 0.3, 0.45, 0.58, 0.66, 0.7, 0.735, 0.77, 0.84, 0.92, 0.97]

## How far out the side panel is (as a fraction of the half width) v of the way up it.
static func _side(v: float) -> float:
	var x := 1.0 - 0.055 * pow(1.0 - v / 0.62, 2.0) if v < 0.62 else 1.0 - 0.05 * pow((v - 0.62) / 0.38, 2.0)
	return x + 0.009 * exp(-pow((v - 0.735) / 0.035, 2.0))        # pressed crease along the doors

static func _top(k: Dictionary, z: float) -> float:
	var h: float = k.L * 0.5
	if z > k.za:
		return lerpf(k.belt, k.nose, pow((z - k.za) / (h - k.za), 1.7))
	if z < k.zd:
		return k.belt + 0.025 * smoothstep(0.0, 0.3, k.zd - z)
	return k.belt

## Half width of the body at z (rounded corners in plan view).
static func _half(k: Dictionary, z: float) -> float:
	var h: float = k.L * 0.5
	var u := clampf((absf(z) - (h - 0.3)) / 0.3, 0.0, 1.0)
	return k.W * (1.0 - 0.05 * pow(absf(z) / h, 4.0)) * (1.0 - 0.3 * (1.0 - sqrt(1.0 - pow(u, 2.6))))

## A point on the side of the body.
static func _on_side(k: Dictionary, sx: float, y: float, z: float, out := 0.0) -> Vector3:
	return Vector3(sx * (_half(k, z) * _side(clampf((y - k.clear) / (_top(k, z) - k.clear), 0.0, 1.0)) + out), y, z)

## Where the rounded front (or back) corner is at x: distance from the car's middle.
static func _end_z(k: Dictionary, x: float) -> float:
	var h: float = k.L * 0.5
	var a := h - 0.6
	var b := h
	for i in range(14):
		var m := (a + b) * 0.5
		if _half(k, m) * 0.985 > x:
			a = m
		else:
			b = m
	return a

## A lamp cover wrapped round the corner from x0 (fraction of the half width) to the flank.
## end = 1 front, -1 rear.
static func _lamp(car: Node3D, k: Dictionary, sx: float, end: float, x0: float, x1: float, y: float, h0: float, h1: float, out: float, mat: Material) -> void:
	var rings := []
	for i in range(13):
		var t := i / 12.0
		var x: float = k.W * lerpf(x0, x1, t)
		var z := _end_z(k, x)
		# which way the surface faces there
		var dz := (_end_z(k, x + 0.01) - _end_z(k, x - 0.01)) / 0.02
		var n := Vector3(-dz, 0, 1).normalized()
		var hh := lerpf(h0, h1, t) * (0.35 if i in [0, 12] else (0.85 if i in [1, 11] else 1.0))
		var ring := PackedVector3Array()
		for a in range(12):
			var an := TAU * a / 12.0
			var q := Vector3(x, y + 0.03 * t + signf(sin(an)) * pow(absf(sin(an)), 0.6) * hh, z) + n * (cos(an) * 0.02 + out)
			ring.append(Vector3(sx * q.x, q.y, end * q.z))
		if sx * end < 0.0:
			ring.reverse()             # mirrored: turn it the right way out again
		rings.append(ring)
	loft(car, rings, mat)

static func _body_ring(k: Dictionary, z: float) -> PackedVector3Array:
	var h: float = k.L * 0.5
	var u := clampf((absf(z) - (h - 0.16)) / 0.16, 0.0, 1.0)
	var rnd := 1.0 - sqrt(1.0 - pow(u, 2.4))
	var top := _top(k, z) - 0.1 * rnd
	var bot: float = k.clear + 0.05 * rnd
	for wz in [k.zf, k.zr]:
		var R: float = k.r + 0.055
		if absf(z - wz) < R:
			bot = maxf(bot, k.r + sqrt(R * R - (z - wz) * (z - wz)))
	var hw := _half(k, z)
	var side := []
	for v in SIDE_V:
		var y := lerpf(bot, top, v)
		side.append(Vector2(hw * _side(clampf((y - k.clear) / (top - k.clear), 0.0, 1.0)), y))
	# over the shoulder onto the bonnet / boot, slightly crowned
	side.append(Vector2(hw * 0.915, top + 0.004))
	side.append(Vector2(hw * 0.84, top + 0.012))
	side.append(Vector2(hw * 0.45, top + 0.024))
	var out := PackedVector3Array()
	out.append(Vector3(0, bot, z))
	for q in side:
		out.append(Vector3(q.x, q.y, z))
	out.append(Vector3(0, top + 0.028, z))
	for i in range(side.size() - 1, -1, -1):
		out.append(Vector3(-side[i].x, side[i].y, z))
	return out

## Cabin: roof height above the belt at z, and the half width at a height above the belt.
static func _cab_h(k: Dictionary, z: float) -> float:
	var H: float = k.roof - k.belt
	if z > k.zb:
		return H * pow(clampf((k.za - z) / (k.za - k.zb), 0.0, 1.0), 0.86)
	if z < k.zc:
		return H * pow(clampf((z - k.zd) / (k.zc - k.zd), 0.0, 1.0), 0.8)
	return H

static func _cab_x(k: Dictionary, y: float) -> float:
	return k.W * lerpf(0.9, 0.725, clampf((y - k.belt) / (k.roof - k.belt), 0.0, 1.0))

static func _cab_ring(k: Dictionary, z: float) -> PackedVector3Array:
	var h := _cab_h(k, z)
	var y: float = k.belt + h
	var rr := minf(0.07, h * 0.5)
	var side := [Vector2(_cab_x(k, k.belt) + 0.004, k.belt - 0.03)]
	for t in [0.0, 0.33, 0.66, 1.0]:
		var yy := lerpf(k.belt, y - rr, t)
		side.append(Vector2(_cab_x(k, yy), yy))
	var xe := _cab_x(k, y - rr)
	side.append(Vector2(xe - rr * 0.18, y - rr * 0.45))
	side.append(Vector2(xe - rr * 0.55, y - rr * 0.1))
	side.append(Vector2(xe - rr * 1.1, y + 0.002))
	side.append(Vector2(xe * 0.5, y + 0.014))
	var out := PackedVector3Array()
	out.append(Vector3(0, k.belt - 0.03, z))
	for q in side:
		out.append(Vector3(q.x, q.y, z))
	out.append(Vector3(0, y + 0.018, z))
	for i in range(side.size() - 1, -1, -1):
		out.append(Vector3(-side[i].x, side[i].y, z))
	return out

## A pane in the side of the cabin: corners as (z, y), lying just outside the metal.
static func _side_pane(car: Node3D, k: Dictionary, sx: float, pts: Array, out: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := Vector3(sx, (_cab_x(k, k.belt) - _cab_x(k, k.roof)) / (k.roof - k.belt), 0).normalized()
	for t in range(1, pts.size() - 1):
		for q in [pts[0], pts[t], pts[t + 1]]:
			st.set_normal(n)
			st.add_vertex(Vector3(sx * (_cab_x(k, q.y) + out), q.y, q.x))
	Mk._mi(st.commit(), mat, Vector3.ZERO, car)

## Windscreen or rear window: follows the slope between two z's, inset from the pillars.
static func _screen(car: Node3D, k: Dictionary, z0: float, z1: float, inset: float, out: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var g := []
	for j in range(9):
		var z := lerpf(z0, z1, j / 8.0)
		var y: float = k.belt + _cab_h(k, z)
		var hx := _cab_x(k, y) - inset
		var row := []
		for i in range(9):
			var t := i / 4.0 - 1.0
			row.append(Vector3(hx * t, y + 0.018 * (1.0 - t * t) + out, z + signf(z0) * out * 0.7))
		g.append(row)
	for j in range(8):
		for i in range(8):
			for q in [g[j][i], g[j + 1][i + 1], g[j][i + 1], g[j][i], g[j + 1][i], g[j + 1][i + 1]]:
				st.add_vertex(q)
	st.generate_normals()
	Mk._mi(st.commit(), mat, Vector3.ZERO, car)

static func _line(car: Node3D, pts: Array, th: float, mat: Material) -> void:
	for i in range(pts.size() - 1):
		TruckBuild._beam(car, pts[i], pts[i + 1], th, mat)

## kind: "sedan", "hatch" or "suv"
static func build(parent: Node3D, pos: Vector3, yaw: float, color: Color, kind := "sedan") -> Node3D:
	var car := Node3D.new()
	car.position = pos
	car.rotation.y = yaw
	parent.add_child(car)
	var k: Dictionary = KINDS[kind]
	var h: float = k.L * 0.5
	var body_m := paint(color)
	var black := Mk.mat(Color(0.03, 0.03, 0.034), 0.6)
	var plastic := Mk.mat(Color(0.06, 0.06, 0.065), 0.8)
	var chrome := Mk.mat(Color(0.82, 0.83, 0.85), 0.14, 0.95)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.045, 0.06, 0.07)
	glass.metallic = 0.45
	glass.roughness = 0.04
	glass.metallic_specular = 1.0
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	# ---- body: a ring every so often, closer together round the wheel openings and the corners
	var zs := []
	for i in range(37):
		zs.append(lerpf(-h, h, i / 36.0))
	for i in range(1, 9):
		var u := h - 0.3 * pow(i / 9.0, 2.0)
		zs.append_array([u, -u])
	for wz in [k.zf, k.zr]:
		var R: float = k.r + 0.055
		zs.append_array([wz - R - 0.003, wz + R + 0.003])
		for i in range(1, 18):
			zs.append(wz - cos(PI * i / 18.0) * R)
	zs.sort()
	var rings := []
	var last := -99.0
	for z in zs:
		if z - last > 0.0025:
			rings.append(_body_ring(k, z))
			last = z
	loft(car, rings, body_m)
	# ---- cabin
	var cz := []
	for i in range(11):
		cz.append(lerpf(k.zd, k.zc, i / 10.0))
	for i in range(1, 6):
		cz.append(lerpf(k.zc, k.zb, i / 5.0))
	for i in range(1, 11):
		cz.append(lerpf(k.zb, k.za, i / 10.0))
	loft(car, cz.map(func(z): return _cab_ring(k, z)), body_m)
	_screen(car, k, k.za - 0.03, k.zb + 0.05, 0.045, 0.005, black)
	_screen(car, k, k.za - 0.06, k.zb + 0.075, 0.075, 0.009, glass)
	_screen(car, k, k.zd + 0.04, k.zc - 0.04, 0.07, 0.005, black)
	_screen(car, k, k.zd + 0.065, k.zc - 0.06, 0.1, 0.009, glass)
	# side windows: one dark opening, panes on top of it, so the pillar between them is black
	var y0: float = k.belt + 0.022
	var y1: float = k.roof - 0.095
	var slope_f: float = (k.za - k.zb) * 0.8
	var slope_r: float = (k.zc - k.zd) * (0.85 if kind == "sedan" else 0.75)
	var f0: float = k.za - 0.2
	var f1: float = f0 - slope_f
	var r0: float = k.zd + (0.3 if kind == "sedan" else 0.2)
	var r1: float = r0 + slope_r
	var mid: float = (k.zf + k.zr) * 0.5 - 0.02
	for sx in [-1.0, 1.0]:
		_side_pane(car, k, sx, [Vector2(r0, y0), Vector2(r1, y1), Vector2(f1, y1), Vector2(f0, y0)], 0.004, black)
		_side_pane(car, k, sx, [Vector2(mid + 0.04, y0 + 0.018), Vector2(mid + 0.02, y1 - 0.018), Vector2(f1 - 0.01, y1 - 0.018), Vector2(f0 - 0.045, y0 + 0.018)], 0.008, glass)
		_side_pane(car, k, sx, [Vector2(r0 + 0.045, y0 + 0.018), Vector2(r1 + 0.01, y1 - 0.018), Vector2(mid - 0.05, y1 - 0.018), Vector2(mid - 0.03, y0 + 0.018)], 0.008, glass)
		_line(car, [Vector3(sx * (_cab_x(k, y0) + 0.006), y0 - 0.006, r0 - 0.01), Vector3(sx * (_cab_x(k, y0) + 0.006), y0 - 0.006, f0 + 0.01)], 0.012, chrome)
		# door seams, handles, fuel flap
		var fz0: float = k.zf - k.r - 0.13
		var rz: float = k.zr + k.r + 0.02
		for z in [fz0, mid, rz]:
			var pts := []
			for i in range(8):
				var y := lerpf(k.clear + 0.1, k.belt - 0.012, i / 7.0)
				# the rear door's edge curves round the wheel opening
				var zz: float = z
				if z == rz:
					zz = z - 0.17 * smoothstep(0.45, 1.0, i / 7.0)
				pts.append(_on_side(k, sx, y, zz, -0.0015))
			_line(car, pts, 0.007, black)
		_line(car, [_on_side(k, sx, k.clear + 0.1, rz, -0.0015), _on_side(k, sx, k.clear + 0.1, fz0, -0.0015)], 0.007, black)
		for z in [mid + 0.14, rz + 0.02]:
			var hp := _on_side(k, sx, k.belt - 0.1, z, 0.0)
			Mk.box(car, Vector3(0.008, 0.035, 0.17), black, hp)
			Mk.box(car, Vector3(0.022, 0.02, 0.15), chrome if kind == "sedan" else body_m, hp + Vector3(sx * 0.014, 0.004, 0))
		# sill trim, and plastic arches on the SUV
		Mk.box(car, Vector3(0.05, 0.07, k.zf - k.zr - k.r * 2.0 - 0.13), plastic, Vector3(sx * k.W * 0.94, k.clear + 0.02, (k.zf + k.zr) * 0.5))
		if kind == "suv":
			for wz in [k.zf, k.zr]:
				arch(car, Vector3(sx * k.W * 0.965, k.r, wz), sx, k.r + 0.05, 0.03, 0.06, null, plastic)
			_line(car, [Vector3(sx * k.W * 0.66, k.roof + 0.05, k.zb - 0.1), Vector3(sx * k.W * 0.66, k.roof + 0.05, k.zc + 0.05)], 0.028, chrome)
			for z in [k.zb - 0.1, k.zc + 0.05]:
				Mk.box(car, Vector3(0.026, 0.07, 0.06), chrome, Vector3(sx * k.W * 0.66, k.roof + 0.02, z))
		# door mirror
		var mz: float = f0 - 0.1
		_line(car, [Vector3(sx * _cab_x(k, k.belt), k.belt + 0.05, mz), Vector3(sx * (k.W + 0.02), k.belt + 0.08, mz)], 0.03, black)
		var mirror := Mk.sphere(car, 0.1, body_m, Vector3(sx * (k.W + 0.07), k.belt + 0.11, mz), Vector3(0.95, 0.62, 0.55), 16)
		mirror.name = "Mirror"
		Mk.box(car, Vector3(0.15, 0.09, 0.006), chrome, Vector3(sx * (k.W + 0.07), k.belt + 0.11, mz - 0.057))
		# wheels
		for wz in [k.zf, k.zr]:
			_wheel(car, Vector3(sx * (k.W - 0.115), k.r, wz), sx, k.r)
	# dark wheel wells and underside
	Mk.box(car, Vector3(k.W * 1.1, 0.14, k.L * 0.86), black, Vector3(0, k.clear + 0.06, 0))
	for wz in [k.zf, k.zr]:
		Mk.box(car, Vector3(k.W * 1.62, 0.012, k.r * 1.5), black, Vector3(0, k.r * 2.0 + 0.045, wz))
		Mk.box(car, Vector3(k.W * 1.2, k.r * 1.6, k.r * 2.0), black, Vector3(0, k.r * 1.15, wz))
	_front(car, k, kind, black, plastic, chrome)
	_rear(car, k, kind, black, plastic, chrome)
	# bonnet shut lines, wipers, aerial
	for sx in [-1.0, 1.0]:
		var bl := []
		for i in range(7):
			var z := lerpf(k.za + 0.04, h - 0.2, i / 6.0)
			bl.append(Vector3(sx * _half(k, z) * 0.8, _top(k, z) + 0.0125, z))
		_line(car, bl, 0.006, black)
		TruckBuild._beam(car, Vector3(sx * 0.1 - 0.12, k.belt + 0.03, k.za - 0.01), Vector3(sx * 0.1 + 0.4, k.belt + 0.07, k.za - 0.05), 0.011, black)
	Mk.box(car, Vector3(k.W * 1.5, 0.012, 0.09), plastic, Vector3(0, k.belt + 0.022, k.za + 0.02))
	Mk.sphere(car, 0.05, body_m, Vector3(0, k.roof + 0.03, k.zc + 0.12), Vector3(0.35, 0.75, 1.3), 10)
	return car

static func _front(car: Node3D, k: Dictionary, kind: String, black: Material, plastic: Material, chrome: Material) -> void:
	var h: float = k.L * 0.5
	var y: float = k.nose - 0.15
	var lens := Mk.mat(Color(0.88, 0.9, 0.92), 0.05, 0.3)
	var lit := Mk.mat(Color(1, 1, 0.97), 0.1, 0.0, 0.9)
	for sx in [-1.0, 1.0]:
		# lamp cluster wrapping round the corner: dark housing, two projectors, a light strip
		_lamp(car, k, sx, 1.0, 0.44, 0.93, y + 0.015, 0.045, 0.055, 0.0, black)
		for q in [[0.53, 0.034], [0.66, 0.032]]:
			var lx: float = k.W * q[0]
			var c := Vector3(sx * lx, y + 0.028, _end_z(k, lx) + 0.014)
			TruckBuild._disc(car, q[1], 0.02, chrome, c)
			Mk.sphere(car, q[1] * 0.82, lens, c + Vector3(0, 0, 0.008), Vector3(1, 1, 0.45), 12)
		_lamp(car, k, sx, 1.0, 0.47, 0.9, y - 0.012, 0.006, 0.007, 0.008, lit)
		# fog lamp in its recess
		Mk.box(car, Vector3(0.2, 0.09, 0.03), black, Vector3(sx * k.W * 0.55, k.clear + 0.15, h - 0.005)).rotation.y = sx * 0.12
		TruckBuild._disc(car, 0.03, 0.02, lens, Vector3(sx * k.W * 0.55, k.clear + 0.15, h + 0.014))
	# grille with bars and a badge, lower intake, plate, chin
	var gh := 0.13 if kind != "suv" else 0.19
	Mk.box(car, Vector3(k.W * 0.78, gh, 0.03), black, Vector3(0, y, h))
	for i in range(4):
		Mk.box(car, Vector3(k.W * 0.74, 0.008, 0.014), chrome if kind != "hatch" else plastic, Vector3(0, y - gh * 0.36 + i * gh * 0.24, h + 0.014))
	TruckBuild._disc(car, 0.038, 0.012, chrome, Vector3(0, y + 0.005, h + 0.022))
	Mk.box(car, Vector3(k.W * 0.85, 0.09, 0.03), black, Vector3(0, k.clear + 0.13, h))
	_plate(car, Vector3(0, k.clear + 0.235, h + 0.012), 0.0)
	Mk.box(car, Vector3(k.W * 1.35, 0.035, 0.1), plastic, Vector3(0, k.clear + 0.045, h - 0.035))

static func _rear(car: Node3D, k: Dictionary, kind: String, black: Material, plastic: Material, chrome: Material) -> void:
	var h: float = k.L * 0.5
	var red := Mk.mat(Color(0.45, 0.015, 0.015), 0.12, 0.1, 0.35)
	var clear := Mk.mat(Color(0.8, 0.78, 0.76), 0.12, 0.2)
	var lit := Mk.mat(Color(0.95, 0.06, 0.04), 0.2, 0.0, 0.9)
	var y: float = k.belt - 0.2
	for sx in [-1.0, 1.0]:
		_lamp(car, k, sx, -1.0, 0.42, 0.95, y + 0.03, 0.05, 0.07, 0.0, red)
		_lamp(car, k, sx, -1.0, 0.45, 0.9, y + 0.05, 0.008, 0.01, 0.006, lit)
		Mk.box(car, Vector3(0.13, 0.03, 0.012), clear, Vector3(sx * k.W * 0.55, y + 0.012, -h - 0.018))
		Mk.box(car, Vector3(0.16, 0.035, 0.02), red, Vector3(sx * k.W * 0.55, k.clear + 0.17, -h - 0.004))      # reflector
	# boot or tailgate shut line, handle strip, plate, lower bumper, exhaust
	Mk.box(car, Vector3(k.W * 1.2, 0.007, 0.012), black, Vector3(0, k.clear + 0.27, -h - 0.002))
	Mk.box(car, Vector3(k.W * 0.66, 0.022, 0.016), chrome, Vector3(0, y + 0.055, -h - 0.008))
	TruckBuild._disc(car, 0.034, 0.012, chrome, Vector3(0, y + 0.115, -h + 0.004))
	_plate(car, Vector3(0, y - 0.045, -h - 0.008), PI)
	Mk.box(car, Vector3(k.W * 1.3, 0.1, 0.07), plastic, Vector3(0, k.clear + 0.075, -h + 0.02))
	for sx in ([1.0] if kind != "sedan" else [-1.0, 1.0]):
		TruckBuild._disc(car, 0.032, 0.12, chrome, Vector3(sx * k.W * 0.55, k.clear + 0.045, -h - 0.0))
		TruckBuild._disc(car, 0.025, 0.124, black, Vector3(sx * k.W * 0.55, k.clear + 0.045, -h - 0.001))

static func _plate(car: Node3D, p: Vector3, yaw: float) -> void:
	var b := Mk.box(car, Vector3(0.32, 0.11, 0.01), Mk.mat(Color(0.9, 0.9, 0.86), 0.45), p)
	b.rotation.y = yaw
	var out := Vector3(0, 0, 0.0065 if yaw == 0.0 else -0.0065)
	Mk.box(car, Vector3(0.24, 0.034, 0.001), Mk.mat(Color(0.12, 0.16, 0.32), 0.6), p + out - Vector3(0, 0.006, 0))
	Mk.box(car, Vector3(0.12, 0.01, 0.001), Mk.mat(Color(0.7, 0.2, 0.15), 0.6), p + out + Vector3(0, 0.036, 0))

## Tyre with a rounded shoulder, alloy rim with five split spokes, brake disc behind them, hub cap.
static func _wheel(car: Node3D, pos: Vector3, sx: float, r: float) -> void:
	var w := Node3D.new()
	w.position = pos
	car.add_child(w)
	var rubber := Mk.mat(Color(0.04, 0.04, 0.042), 0.92)
	var alloy := Mk.mat(Color(0.68, 0.69, 0.71), 0.28, 0.75)
	var dark := Mk.mat(Color(0.02, 0.02, 0.022), 0.7)
	var rr := r * 0.7
	var tr := []
	for q in [[-0.1, 0.72], [-0.108, 0.84], [-0.1, 0.95], [-0.075, 1.0], [0.075, 1.0], [0.1, 0.95], [0.108, 0.84], [0.1, 0.72]]:
		tr.append(_ring(q[0], 0, r * q[1], r * q[1], 28, 2.0))
	loft(w, tr, rubber).rotation.y = PI * 0.5
	var f := sx * 0.1
	TruckBuild._ringx(w, rr, 0.012, dark, f - sx * 0.002)
	TruckBuild._ringx(w, rr * 0.62, 0.012, Mk.mat(Color(0.4, 0.4, 0.41), 0.35, 0.8), f + sx * 0.001)
	# rim edge
	var lip := TorusMesh.new()
	lip.inner_radius = rr * 0.9
	lip.outer_radius = rr * 1.03
	lip.rings = 28
	lip.ring_segments = 6
	Mk._mi(lip, alloy, Vector3(f + sx * 0.003, 0, 0), w).rotation.z = PI * 0.5
	for i in range(5):
		for s in [-1.0, 1.0]:
			var a := i * TAU / 5.0
			var a2: float = a + s * 0.2
			TruckBuild._beam(w, Vector3(f + sx * 0.012, sin(a) * rr * 0.12, cos(a) * rr * 0.12), Vector3(f + sx * 0.007, sin(a2) * rr * 0.95, cos(a2) * rr * 0.95), rr * 0.1, alloy)
	TruckBuild._ringx(w, rr * 0.24, 0.03, alloy, f + sx * 0.012)
	TruckBuild._ringx(w, rr * 0.13, 0.034, dark, f + sx * 0.012)

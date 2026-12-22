class_name CarBuild
## Parked cars straight out of the 70s, 80s and early 90s: long square bodies with a crease along the doors
## and real openings for the wheels, separate windows, chrome bumpers, sealed-beam headlights, wood panels,
## vinyl roofs, two-tone paint, racing stripes, whitewalls and hubcaps.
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
	# cr = how round the corners are, tum = how far the cabin leans in at the top, mid = pillar between the doors
	"cruiser": {"L": 5.35, "W": 0.96, "belt": 0.94, "roof": 1.43, "clear": 0.24, "nose": 0.86, "za": 0.92, "zb": 0.3, "zc": -1.0, "zd": -1.5, "zf": 1.62, "zr": -1.5, "r": 0.345,
		"cr": 0.12, "tum": 0.78, "doors": 4, "lamps": "round4", "tail": "wide", "wheel": "white", "vinyl": true, "mid": -0.2},
	"wagon": {"L": 5.3, "W": 0.96, "belt": 0.95, "roof": 1.5, "clear": 0.25, "nose": 0.88, "za": 0.98, "zb": 0.36, "zc": -2.3, "zd": -2.62, "zf": 1.6, "zr": -1.48, "r": 0.345,
		"cr": 0.12, "tum": 0.8, "doors": 4, "lamps": "rect4", "tail": "tall", "wheel": "white", "wood": true, "rack": true, "mid": -0.2},
	"box": {"L": 3.95, "W": 0.84, "belt": 0.92, "roof": 1.42, "clear": 0.23, "nose": 0.84, "za": 0.9, "zb": 0.36, "zc": -1.42, "zd": -1.86, "zf": 1.2, "zr": -1.22, "r": 0.305,
		"cr": 0.14, "tum": 0.8, "doors": 2, "lamps": "round2", "tail": "block", "wheel": "steel", "mid": -0.42},
	"muscle": {"L": 4.85, "W": 0.95, "belt": 0.9, "roof": 1.31, "clear": 0.2, "nose": 0.8, "za": 0.78, "zb": 0.1, "zc": -0.75, "zd": -1.85, "zf": 1.46, "zr": -1.38, "r": 0.35,
		"cr": 0.14, "tum": 0.72, "doors": 2, "lamps": "round4", "tail": "wide", "wheel": "mag", "stripes": true, "mid": -0.55},
	"suv": {"L": 4.6, "W": 0.94, "belt": 1.1, "roof": 1.76, "clear": 0.36, "nose": 1.04, "za": 0.9, "zb": 0.48, "zc": -2.02, "zd": -2.24, "zf": 1.4, "zr": -1.36, "r": 0.39,
		"cr": 0.1, "tum": 0.84, "doors": 4, "lamps": "rect2", "tail": "tall", "wheel": "steel", "two": true, "rack": true, "mid": -0.15},
}
const SIDE_V := [0.0, 0.05, 0.16, 0.3, 0.45, 0.58, 0.66, 0.7, 0.735, 0.77, 0.84, 0.92, 0.97]

## How far out the side panel is (as a fraction of the half width) v of the way up it.
static func _side(v: float) -> float:
	var x := 1.0 - 0.055 * pow(1.0 - v / 0.62, 2.0) if v < 0.62 else 1.0 - 0.05 * pow((v - 0.62) / 0.38, 2.0)
	return x + 0.009 * exp(-pow((v - 0.735) / 0.035, 2.0))        # pressed crease along the doors

static func _top(k: Dictionary, z: float) -> float:
	var h: float = k.L * 0.5
	if z > k.za:
		return lerpf(k.belt, k.nose, pow((z - k.za) / (h - k.za), 1.3))
	if z < k.zd:
		return k.belt + 0.025 * smoothstep(0.0, 0.3, k.zd - z)
	return k.belt

## Half width of the body at z (rounded corners in plan view).
static func _half(k: Dictionary, z: float) -> float:
	var h: float = k.L * 0.5
	var cr: float = k.cr
	var u := clampf((absf(z) - (h - cr)) / cr, 0.0, 1.0)
	return k.W * (1.0 - 0.035 * pow(absf(z) / h, 4.0)) * (1.0 - cr * (1.0 - sqrt(1.0 - pow(u, 2.6))))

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
	var top := _top(k, z) - 0.05 * rnd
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
	return k.W * lerpf(0.91, k.tum, clampf((y - k.belt) / (k.roof - k.belt), 0.0, 1.0))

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

## kind: one of KINDS
static func build(parent: Node3D, pos: Vector3, yaw: float, color: Color, kind := "cruiser") -> Node3D:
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
	var roof_m: Material = body_m
	if k.get("vinyl", false):
		roof_m = Mk.mat(Color(0.93, 0.9, 0.82) if color.get_luminance() < 0.35 else Color(0.09, 0.07, 0.06), 0.75).duplicate()
		roof_m.cull_mode = BaseMaterial3D.CULL_DISABLED
	loft(car, cz.map(func(z): return _cab_ring(k, z)), roof_m)
	_screen(car, k, k.za - 0.03, k.zb + 0.05, 0.045, 0.005, black)
	_screen(car, k, k.za - 0.06, k.zb + 0.075, 0.075, 0.009, glass)
	_screen(car, k, k.zd + 0.04, k.zc - 0.04, 0.07, 0.005, black)
	_screen(car, k, k.zd + 0.065, k.zc - 0.06, 0.1, 0.009, glass)
	# side windows: one dark opening, panes on top of it, so the pillar between them is black
	var y0: float = k.belt + 0.022
	var y1: float = k.roof - 0.095
	var slope_f: float = (k.za - k.zb) * 0.8
	var slope_r: float = (k.zc - k.zd) * (0.85 if kind == "cruiser" else (0.7 if kind == "muscle" else 0.75))
	var f0: float = k.za - 0.2
	var f1: float = f0 - slope_f
	var r0: float = k.zd + (0.62 if kind == "muscle" else (0.26 if kind == "cruiser" else 0.2))
	var r1: float = r0 + slope_r
	var mid: float = k.mid
	var two_door: bool = int(k.doors) == 2
	for sx in [-1.0, 1.0]:
		_side_pane(car, k, sx, [Vector2(r0, y0), Vector2(r1, y1), Vector2(f1, y1), Vector2(f0, y0)], 0.004, black)
		_side_pane(car, k, sx, [Vector2(mid + 0.04, y0 + 0.018), Vector2(mid + 0.02, y1 - 0.018), Vector2(f1 - 0.01, y1 - 0.018), Vector2(f0 - 0.045, y0 + 0.018)], 0.008, glass)
		_side_pane(car, k, sx, [Vector2(r0 + 0.045, y0 + 0.018), Vector2(r1 + 0.01, y1 - 0.018), Vector2(mid - 0.05, y1 - 0.018), Vector2(mid - 0.03, y0 + 0.018)], 0.008, glass)
		_line(car, [Vector3(sx * (_cab_x(k, y0) + 0.006), y0 - 0.006, r0 - 0.01), Vector3(sx * (_cab_x(k, y0) + 0.006), y0 - 0.006, f0 + 0.01)], 0.012, chrome)
		# door seams, handles, fuel flap
		var fz0: float = k.zf - k.r - 0.13
		var rz: float = k.zr + k.r + 0.02
		for z in ([fz0, mid] if two_door else [fz0, mid, rz]):
			var pts := []
			for i in range(8):
				var y := lerpf(k.clear + 0.1, k.belt - 0.012, i / 7.0)
				# the rear door's edge curves round the wheel opening
				var zz: float = z
				if z == rz:
					zz = z - 0.17 * smoothstep(0.45, 1.0, i / 7.0)
				pts.append(_on_side(k, sx, y, zz, -0.0015))
			_line(car, pts, 0.007, black)
		_line(car, [_on_side(k, sx, k.clear + 0.1, mid if two_door else rz, -0.0015), _on_side(k, sx, k.clear + 0.1, fz0, -0.0015)], 0.007, black)
		for z in ([mid + 0.14] if two_door else [mid + 0.14, rz + 0.02]):
			var hp := _on_side(k, sx, k.belt - 0.1, z, 0.0)
			Mk.box(car, Vector3(0.008, 0.035, 0.17), black, hp)
			Mk.box(car, Vector3(0.022, 0.02, 0.15), chrome, hp + Vector3(sx * 0.014, 0.004, 0))
		# sill trim, and plastic arches on the SUV
		Mk.box(car, Vector3(0.05, 0.07, k.zf - k.zr - k.r * 2.0 - 0.13), plastic, Vector3(sx * k.W * 0.94, k.clear + 0.02, (k.zf + k.zr) * 0.5))
		for wz in [k.zf, k.zr]:       # bright lips round the wheel openings (black plastic on the 4x4)
			arch(car, Vector3(sx * k.W * (0.965 if kind == "suv" else 0.957), k.r, wz), sx, k.r + 0.05, 0.03 if kind == "suv" else 0.012, 0.06 if kind == "suv" else 0.018, null, plastic if kind == "suv" else chrome)
		_side_trim(car, k, sx, color, black, chrome)
		if k.get("rack", false):
			_line(car, [Vector3(sx * k.W * 0.66, k.roof + 0.05, k.zb - 0.1), Vector3(sx * k.W * 0.66, k.roof + 0.05, k.zc + 0.05)], 0.028, chrome)
			for z in [k.zb - 0.1, k.zc + 0.05]:
				Mk.box(car, Vector3(0.026, 0.07, 0.06), chrome, Vector3(sx * k.W * 0.66, k.roof + 0.02, z))
		# door mirror
		var mz: float = f0 - 0.1
		_line(car, [Vector3(sx * _cab_x(k, k.belt), k.belt + 0.05, mz), Vector3(sx * (k.W + 0.02), k.belt + 0.08, mz)], 0.03, black)
		var mirror := Mk.sphere(car, 0.09, chrome, Vector3(sx * (k.W + 0.07), k.belt + 0.11, mz), Vector3(0.95, 0.72, 0.4), 16)
		mirror.name = "Mirror"
		Mk.box(car, Vector3(0.13, 0.085, 0.006), glass, Vector3(sx * (k.W + 0.07), k.belt + 0.11, mz - 0.037))
		# wheels
		for wz in [k.zf, k.zr]:
			_wheel(car, Vector3(sx * (k.W - 0.115), k.r, wz), sx, k.r, k.wheel)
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
	# whip aerial on the wing
	TruckBuild._beam(car, Vector3(k.W * 0.8, k.belt + 0.01, k.za + 0.12), Vector3(k.W * 0.76, k.belt + 0.85, k.za - 0.05), 0.006, chrome)
	if k.get("stripes", false):
		_stripes(car, k, color)
	return car

## A strip of the flank from y0 to y1 between two z's, going over the wheel openings, just proud of the paint.
static func _flank(car: Node3D, k: Dictionary, sx: float, z0: float, z1: float, y0: float, y1: float, out: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	var nz := 72
	var g := []
	for i in range(nz + 1):
		var z := lerpf(z0, z1, float(i) / nz)
		var lo := y0
		for wz in [k.zf, k.zr]:
			var R: float = k.r + 0.075
			if absf(z - wz) < R:
				lo = maxf(lo, k.r + sqrt(R * R - (z - wz) * (z - wz)))
		lo = minf(lo, y1 - 0.004)
		var row := []
		for j in range(6):
			var y := lerpf(lo, y1, j / 5.0)
			row.append([_on_side(k, sx, y, z, out), Vector2(z * 0.9, y * 2.4)])
		g.append(row)
	for i in range(nz):
		for j in range(5):
			var q := [g[i][j], g[i + 1][j + 1], g[i + 1][j], g[i][j], g[i][j + 1], g[i + 1][j + 1]]
			if sx > 0.0:
				q.reverse()
			for e in q:
				st.set_uv(e[1])
				st.add_vertex(e[0])
	st.generate_normals()
	Mk._mi(st.commit(), mat, Vector3.ZERO, car)

static var _wood: StandardMaterial3D

## Printed wood-grain vinyl: long dark streaks along the car.
static func wood() -> StandardMaterial3D:
	if _wood == null:
		var img := Image.create(256, 128, false, Image.FORMAT_RGB8)
		for y in range(128):
			for x in range(256):
				var a := TAU * x / 256.0
				var n := Pen.noise(Vector3(cos(a) * 0.5, y * 0.09, sin(a) * 0.5)) + 0.5 * Pen.noise(Vector3(cos(a) * 1.6 + 7.0, y * 0.35, sin(a) * 1.6))
				img.set_pixel(x, y, Color(0.42, 0.22, 0.1).lerp(Color(0.2, 0.09, 0.04), clampf(0.5 + n, 0.0, 1.0)))
		img.generate_mipmaps()
		_wood = StandardMaterial3D.new()
		_wood.albedo_texture = ImageTexture.create_from_image(img)
		_wood.roughness = 0.35
		_wood.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _wood

static func _side_trim(car: Node3D, k: Dictionary, sx: float, color: Color, black: Material, chrome: Material) -> void:
	var h: float = k.L * 0.5
	var ends := [-h + 0.1, h - 0.1]
	if k.get("wood", false):
		var y0: float = k.clear + 0.2
		var y1: float = k.belt - 0.1
		_flank(car, k, sx, -h + 0.14, h - 0.35, y0, y1, 0.004, wood())
		var pale := Mk.mat(Color(0.72, 0.52, 0.3), 0.4)
		for y in [y0, y1]:
			for z in [[-h + 0.14, k.zr - k.r - 0.09], [k.zr + k.r + 0.09, k.zf - k.r - 0.09], [k.zf + k.r + 0.09, h - 0.35]] if y == y0 else [[-h + 0.14, h - 0.35]]:
				var pts := []
				for i in range(9):
					pts.append(_on_side(k, sx, y, lerpf(z[0], z[1], i / 8.0), 0.006))
				_line(car, pts, 0.022, pale)
		return
	if k.get("two", false):
		var c2 := Color(0.9, 0.86, 0.76) if color.get_luminance() < 0.5 else Color(0.35, 0.16, 0.08)
		_flank(car, k, sx, ends[0], ends[1], k.clear + 0.22, k.belt - 0.27, 0.004, paint(c2))
		for y in [k.clear + 0.23, k.belt - 0.27]:
			var pts := []
			for z in [k.zr + k.r + 0.09, mid_z(k), k.zf - k.r - 0.09] if y < k.belt - 0.4 else [ends[0], -h * 0.5, 0.0, h * 0.5, ends[1]]:
				pts.append(_on_side(k, sx, y, z, 0.005))
			_line(car, pts, 0.014, chrome)
		return
	# rub strip along the doors: black rubber in a chrome channel
	var y: float = k.clear + (k.belt - k.clear) * 0.5
	for z in [[ends[0] + 0.05, k.zr - k.r - 0.08], [k.zr + k.r + 0.08, k.zf - k.r - 0.08], [k.zf + k.r + 0.08, ends[1] - 0.05]]:
		var pts := []
		var top := []
		for i in range(7):
			pts.append(_on_side(k, sx, y, lerpf(z[0], z[1], i / 6.0), 0.006))
		top.append(_on_side(k, sx, y, z[0] + 0.012, 0.021))
		for i in range(6):                # joints halfway between the chrome's
			top.append(_on_side(k, sx, y, lerpf(z[0], z[1], (i + 0.5) / 6.0), 0.021))
		top.append(_on_side(k, sx, y, z[1] - 0.012, 0.021))
		_line(car, pts, 0.03, chrome)
		if absf(z[1] - z[0]) > 0.3:          # short stubs are chrome only
			_line(car, top, 0.018, black)

static func mid_z(k: Dictionary) -> float:
	return (k.zf + k.zr) * 0.5

## Twin racing stripes over the bonnet, roof and boot.
static func _stripes(car: Node3D, k: Dictionary, color: Color) -> void:
	var m := paint(Color(0.95, 0.94, 0.9) if color.get_luminance() < 0.6 else Color(0.05, 0.05, 0.06))
	var h: float = k.L * 0.5
	for sx in [-1.0, 1.0]:
		for span in [[k.za + 0.06, h - 0.1, false], [k.zc, k.zb, true], [-h + 0.1, k.zd - 0.02, false]]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			st.set_smooth_group(0)
			var g := []
			for i in range(13):
				var z := lerpf(span[0], span[1], i / 12.0)
				var y: float = (k.roof + 0.0215) if span[2] else _top(k, z) + 0.0315 - 0.05 * (1.0 - sqrt(1.0 - pow(clampf((absf(z) - (h - 0.16)) / 0.16, 0.0, 1.0), 2.4)))
				g.append([Vector3(sx * 0.07, y, z), Vector3(sx * 0.27, y - 0.005, z)])
			for i in range(12):
				var q := [g[i][0], g[i + 1][1], g[i][1], g[i][0], g[i + 1][0], g[i + 1][1]]
				if sx > 0.0:
					q.reverse()
				for v in q:
					st.add_vertex(v)
			st.generate_normals()
			Mk._mi(st.commit(), m, Vector3.ZERO, car)

## Chrome blade bumper standing off the body, wrapped round the corners, with a rubber strip and overriders.
static func _bumper(car: Node3D, k: Dictionary, end: float, kind: String) -> void:
	var h: float = k.L * 0.5
	var y: float = k.clear + 0.17
	var hh := 0.075 if kind != "box" else 0.06
	var g := Pen.new()
	var r := Pen.new()
	var c := Color(0.86, 0.87, 0.89)
	var w: float = k.W * 2.0 + 0.02
	g.box(Vector3(w, hh * 2.0, 0.1), Vector3(0, y, end * (h + 0.09)), c, 0.028)
	for sx in [-1.0, 1.0]:
		g.box(Vector3(0.055, hh * 1.9, 0.42), Vector3(sx * (k.W + 0.002), y, end * (h - 0.1)), c, 0.024)
		if kind != "suv":
			r.box(Vector3(0.055, hh * 2.0 + 0.05, 0.05), Vector3(sx * k.W * 0.42, y + 0.01, end * (h + 0.142)), Color(0.05, 0.05, 0.055), 0.015)
	r.box(Vector3(w - 0.12, 0.045, 0.02), Vector3(0, y + 0.012, end * (h + 0.14)), Color(0.05, 0.05, 0.055), 0.006)
	g.commit(car, Pen.mat(0.13, 0.95))
	r.commit(car, Pen.mat(0.75))

static func _front(car: Node3D, k: Dictionary, kind: String, black: Material, plastic: Material, chrome: Material) -> void:
	var h: float = k.L * 0.5
	var y: float = k.nose - 0.17
	var lens := Mk.mat(Color(0.9, 0.92, 0.93), 0.06, 0.25)
	var amber := Mk.mat(Color(0.95, 0.45, 0.05), 0.15, 0.0, 0.25)
	var gh := 0.21 if kind in ["cruiser", "wagon", "suv"] else 0.17
	# full-width dark panel framed in chrome, lamps at the ends, the grille between them
	var fw: float = k.W * 1.78
	Mk.box(car, Vector3(fw, gh, 0.03), black, Vector3(0, y, h + 0.004))
	for sy in [-1.0, 1.0]:
		Mk.box(car, Vector3(fw + 0.03, 0.016, 0.045), chrome, Vector3(0, y + sy * (gh * 0.5 + 0.004), h + 0.008))
	for sx in [-1.0, 1.0]:
		Mk.box(car, Vector3(0.016, gh, 0.045), chrome, Vector3(sx * (fw * 0.5 + 0.007), y, h + 0.008))
		var spots: Array = {"round4": [0.8, 0.6], "rect4": [0.785, 0.555], "round2": [0.76], "rect2": [0.75]}[k.lamps]
		for q in spots:
			var c := Vector3(sx * k.W * q, y, h + 0.024)
			if String(k.lamps).begins_with("round"):
				var r := gh * (0.42 if k.lamps == "round4" else 0.46)
				TruckBuild._disc(car, r + 0.008, 0.03, chrome, c)
				TruckBuild._disc(car, r - 0.006, 0.034, black, c)
				Mk.sphere(car, r - 0.01, lens, c + Vector3(0, 0, 0.01), Vector3(1, 1, 0.32), 16)
			else:
				var w := 0.17 if k.lamps == "rect4" else 0.24
				Mk.box(car, Vector3(w + 0.018, gh * 0.72, 0.02), chrome, c)
				Mk.box(car, Vector3(w, gh * 0.62, 0.03), lens, c)
				for i in range(4):
					Mk.box(car, Vector3(0.003, gh * 0.6, 0.032), Mk.mat(Color(0.65, 0.67, 0.7), 0.1, 0.4), c + Vector3((i - 1.5) * w * 0.24, 0, 0))
		# side marker and turn signal under the bumper
		Mk.box(car, Vector3(0.2, 0.05, 0.03), amber, Vector3(sx * k.W * 0.68, k.clear + 0.075, h - 0.004))
		var mk := _on_side(k, sx, k.clear + 0.36, h - 0.22, 0.004)
		Mk.box(car, Vector3(0.012, 0.045, 0.14), amber, mk)
	# grille: fine upright bars on the big ones, horizontal on the small ones
	var gw: float = k.W * (0.84 if spots_n(k) == 4 else 1.16)
	if kind in ["cruiser", "wagon"]:
		for i in range(19):
			Mk.box(car, Vector3(0.008, gh - 0.02, 0.02), chrome, Vector3(-gw * 0.5 + gw * i / 18.0, y, h + 0.022))
		Mk.box(car, Vector3(gw, 0.012, 0.026), chrome, Vector3(0, y, h + 0.022))
	elif kind == "suv":
		for i in range(7):
			Mk.box(car, Vector3(0.06, gh - 0.03, 0.02), chrome, Vector3((i - 3) * gw / 7.4, y, h + 0.02))
	else:
		for i in range(5):
			Mk.box(car, Vector3(gw, 0.007, 0.02), chrome, Vector3(0, y + (i - 2) * gh * 0.19, h + 0.02))
	Mk.box(car, Vector3(0.1, 0.035, 0.012), Mk.mat(Color(0.7, 0.08, 0.08), 0.3), Vector3(0, y, h + 0.036))
	if kind == "cruiser":       # bonnet ornament
		Mk.box(car, Vector3(0.008, 0.07, 0.03), chrome, Vector3(0, k.nose + 0.045, h - 0.09))
		TruckBuild._disc(car, 0.026, 0.006, chrome, Vector3(0, k.nose + 0.095, h - 0.09))
	if kind == "muscle":        # bonnet scoop
		Mk.box(car, Vector3(0.44, 0.05, 0.4), Mk.mat(Color(0.05, 0.05, 0.06), 0.4), Vector3(0, _top(k, 1.35) + 0.04, 1.35))
	_bumper(car, k, 1.0, kind)
	_plate(car, Vector3(0, k.clear + 0.18, h + 0.158), 0.0)
	Mk.box(car, Vector3(k.W * 1.5, 0.05, 0.08), plastic, Vector3(0, k.clear + 0.03, h - 0.03))

static func spots_n(k: Dictionary) -> int:
	return 4 if String(k.lamps).ends_with("4") else 2

static func _rear(car: Node3D, k: Dictionary, kind: String, black: Material, plastic: Material, chrome: Material) -> void:
	var h: float = k.L * 0.5
	var red := Mk.mat(Color(0.62, 0.02, 0.02), 0.14, 0.05, 0.3)
	var clear := Mk.mat(Color(0.88, 0.87, 0.85), 0.12, 0.2)
	var amber := Mk.mat(Color(0.95, 0.42, 0.04), 0.15, 0.0, 0.25)
	var y: float = k.belt - 0.17
	var z := -h - 0.006
	match String(k.tail):
		"wide":        # lamps right across, split into segments
			Mk.box(car, Vector3(k.W * 1.74, 0.15, 0.03), chrome, Vector3(0, y, z))
			Mk.box(car, Vector3(k.W * 1.71, 0.125, 0.034), black, Vector3(0, y, z))
			for sx in [-1.0, 1.0]:
				for i in range(3):
					Mk.box(car, Vector3(k.W * 0.16, 0.105, 0.04), red, Vector3(sx * k.W * (0.76 - i * 0.175), y, z))
				Mk.box(car, Vector3(k.W * 0.1, 0.105, 0.04), clear, Vector3(sx * k.W * 0.255, y, z))
		"tall":        # upright lamps on the corners of a wagon or 4x4
			for sx in [-1.0, 1.0]:
				Mk.box(car, Vector3(0.15, 0.36, 0.03), chrome, Vector3(sx * k.W * 0.86, y - 0.08, z))
				Mk.box(car, Vector3(0.125, 0.2, 0.04), red, Vector3(sx * k.W * 0.86, y - 0.012, z))
				Mk.box(car, Vector3(0.125, 0.06, 0.04), amber, Vector3(sx * k.W * 0.86, y - 0.15, z))
				Mk.box(car, Vector3(0.125, 0.045, 0.04), clear, Vector3(sx * k.W * 0.86, y - 0.21, z))
			Mk.box(car, Vector3(k.W * 1.3, 0.01, 0.014), black, Vector3(0, k.belt - 0.03, z))
			if k.get("wood", false):
				Mk.box(car, Vector3(k.W * 1.42, 0.25, 0.012), wood(), Vector3(0, y - 0.04, z))
		_:
			for sx in [-1.0, 1.0]:
				Mk.box(car, Vector3(0.36, 0.16, 0.03), black, Vector3(sx * k.W * 0.68, y, z))
				Mk.box(car, Vector3(0.15, 0.13, 0.04), red, Vector3(sx * k.W * 0.79, y, z))
				Mk.box(car, Vector3(0.09, 0.13, 0.04), amber, Vector3(sx * k.W * 0.62, y, z))
				Mk.box(car, Vector3(0.07, 0.13, 0.04), clear, Vector3(sx * k.W * 0.51, y, z))
	_bumper(car, k, -1.0, kind)
	_plate(car, Vector3(0, y - (0.0 if k.tail != "wide" else 0.005), z - 0.026), PI)
	Mk.box(car, Vector3(0.16, 0.018, 0.012), chrome, Vector3(k.W * 0.42, y - 0.12, z - 0.004))       # model name
	Mk.box(car, Vector3(k.W * 1.4, 0.08, 0.07), plastic, Vector3(0, k.clear + 0.05, -h + 0.02))
	for sx in ([1.0] if kind != "muscle" else [-1.0, 1.0]):
		TruckBuild._disc(car, 0.032, 0.14, chrome, Vector3(sx * k.W * 0.55, k.clear + 0.01, -h - 0.05))
		TruckBuild._disc(car, 0.025, 0.144, black, Vector3(sx * k.W * 0.55, k.clear + 0.01, -h - 0.051))

static func _plate(car: Node3D, p: Vector3, yaw: float) -> void:
	var b := Mk.box(car, Vector3(0.32, 0.11, 0.01), Mk.mat(Color(0.9, 0.9, 0.86), 0.45), p)
	b.rotation.y = yaw
	var out := Vector3(0, 0, 0.0065 if yaw == 0.0 else -0.0065)
	Mk.box(car, Vector3(0.24, 0.034, 0.001), Mk.mat(Color(0.12, 0.16, 0.32), 0.6), p + out - Vector3(0, 0.006, 0))
	Mk.box(car, Vector3(0.12, 0.01, 0.001), Mk.mat(Color(0.7, 0.2, 0.15), 0.6), p + out + Vector3(0, 0.036, 0))

## Fat-walled tyre on a period wheel. style: "white" = whitewall with a full chrome hubcap,
## "steel" = painted steel rim with slots and a small cap, "mag" = five-spoke mag wheel.
static func _wheel(car: Node3D, pos: Vector3, sx: float, r: float, style: String) -> void:
	var w := Node3D.new()
	w.position = pos
	car.add_child(w)
	var rubber := Mk.mat(Color(0.04, 0.04, 0.042), 0.92)
	var chrome := Mk.mat(Color(0.82, 0.83, 0.85), 0.16, 0.92)
	var dark := Mk.mat(Color(0.02, 0.02, 0.022), 0.7)
	var rr := r * 0.62
	var tr := []
	for q in [[-0.1, 0.64], [-0.112, 0.78], [-0.105, 0.94], [-0.078, 1.0], [0.078, 1.0], [0.105, 0.94], [0.112, 0.78], [0.1, 0.64]]:
		tr.append(_ring(q[0], 0, r * q[1], r * q[1], 28, 2.0))
	loft(w, tr, rubber).rotation.y = PI * 0.5
	var f := sx * 0.1
	var g := Pen.new()                     # turned face of the wheel, axis along x
	g.at = Transform3D(Basis(Vector3.FORWARD, sx * PI * 0.5), Vector3(f, 0, 0))
	var c := Color(0.86, 0.87, 0.89)
	TruckBuild._ringx(w, rr, 0.012, dark, f - sx * 0.002)
	match style:
		"white":
			var ww := TorusMesh.new()
			ww.inner_radius = r * 0.7
			ww.outer_radius = r * 0.8
			ww.rings = 28
			ww.ring_segments = 5
			var t := Mk._mi(ww, Mk.mat(Color(0.93, 0.92, 0.88), 0.7), Vector3(sx * 0.1, 0, 0), w)
			t.rotation.z = PI * 0.5
			t.scale = Vector3(1, 0.5, 1)
			g.lathe([[rr, -0.004], [rr * 1.02, 0.012], [rr * 0.95, 0.02], [rr * 0.86, 0.01], [rr * 0.62, 0.016]], c, 28)
			g.lathe([[rr * 0.62, 0.016], [rr * 0.4, 0.03]], c, 48, 1.0, 16, 0.008)
			g.lathe([[rr * 0.4, 0.03], [rr * 0.34, 0.042], [rr * 0.2, 0.052], [0, 0.055]], c, 24)
		"steel":
			g.lathe([[rr, -0.004], [rr * 1.02, 0.01], [rr * 0.94, 0.014], [rr * 0.86, -0.01]], c, 28)
			var paintc := Color(0.62, 0.63, 0.65)
			g.lathe([[rr * 0.86, -0.01], [rr * 0.62, 0.006], [rr * 0.4, 0.01]], paintc, 28)
			g.lathe([[rr * 0.4, 0.01], [rr * 0.38, 0.034], [rr * 0.24, 0.044], [0, 0.046]], c, 24)
			for i in range(10):
				var a := TAU * i / 10.0
				g.box(Vector3(rr * 0.14, 0.004, rr * 0.13), Vector3(sin(a) * rr * 0.73, 0.001, cos(a) * rr * 0.73), Color(0.02, 0.02, 0.02), 0.0, Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, 0.2))
		_:
			g.lathe([[rr, -0.004], [rr * 1.03, 0.014], [rr * 0.92, 0.02], [rr * 0.86, -0.012]], c, 28)
			for i in range(5):
				var a := TAU * i / 5.0
				g.box(Vector3(rr * 0.3, 0.02, rr * 0.72), Vector3(sin(a) * rr * 0.5, 0.008, cos(a) * rr * 0.5), Color(0.6, 0.61, 0.63), 0.006, Basis(Vector3.UP, a))
			g.lathe([[rr * 0.32, 0.0], [rr * 0.3, 0.03], [rr * 0.2, 0.036], [0, 0.036]], c, 20)
	g.commit(w, Pen.mat(0.18, 0.85))

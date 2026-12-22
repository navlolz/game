class_name Pen
## Builds one mesh out of many shaped pieces (turned profiles, bevelled boxes, tubes, lumpy stones,
## printed panels), so a detailed object is still a single draw. Colours are stored per vertex.

var v := PackedVector3Array()
var n := PackedVector3Array()
var c := PackedColorArray()
var u := PackedVector2Array()
var at := Transform3D.IDENTITY          # everything added is placed through this
var plain := Vector2.ZERO               # texture spot used by everything that isn't printed
var brick := false                      # give boxes and turned pieces surface coordinates (metres) as UVs

static var _mats := {}

## Plain material that shows the vertex colours.
static func mat(rough := 0.5, metal := 0.0, double := false, emit := 0.0) -> StandardMaterial3D:
	var key := "%.2f_%.2f_%s_%.2f" % [rough, metal, double, emit]
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = rough
		m.metallic = metal
		if double:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]

func empty() -> bool:
	return v.is_empty()

func commit(parent: Node, material: Material) -> MeshInstance3D:
	if v.is_empty():
		return null
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	a[Mesh.ARRAY_COLOR] = c
	a[Mesh.ARRAY_TEX_UV] = u
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return Mk._mi(m, material, Vector3.ZERO, parent)

func _vert(p: Vector3, nn: Vector3, col: Color, uv := Vector2.ZERO) -> void:
	v.append(at * p)
	n.append((at.basis * nn).normalized())
	c.append(col)
	u.append(uv)

## Triangle whose front faces the way its normals point.
func tri(a: Array, b: Array, d: Array, col: Color) -> void:
	var face: Vector3 = (b[0] - a[0]).cross(d[0] - a[0])
	var q := [a, d, b] if face.dot(a[1] + b[1] + d[1]) > 0.0 else [a, b, d]
	for e in q:
		_vert(e[0], e[1], col, e[2] if e.size() > 2 else plain)

func quad(p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, nn: Vector3, col: Color, uv := Rect2()) -> void:
	if not uv.has_area():
		tri([p0, nn], [p1, nn], [p2, nn], col)
		tri([p0, nn], [p2, nn], [p3, nn], col)
		return
	var a := [p0, nn, Vector2(uv.position.x, uv.end.y)]
	var b := [p1, nn, uv.end]
	var d := [p2, nn, Vector2(uv.end.x, uv.position.y)]
	var e := [p3, nn, uv.position]
	tri(a, b, d, col)
	tri(a, d, e, col)

## A profile of [radius, height] turned round the Y axis. squash flattens it front to back; ribs > 0 cuts
## grooves (depth rib_d); a colour per step can be given with cols. Sharp corners stay sharp.
func lathe(prof: Array, col: Color, sides := 16, squash := 1.0, ribs := 0, rib_d := 0.0, cols := []) -> void:
	var m := prof.size()
	var sn := []
	for j in range(m - 1):
		sn.append(Vector2(prof[j + 1][1] - prof[j][1], prof[j][0] - prof[j + 1][0]).normalized())
	var wide := 0.001
	for q in prof:
		wide = maxf(wide, q[0])
	for j in range(m - 1):
		var n0: Vector2 = sn[j]
		var n1: Vector2 = sn[j]
		if j > 0 and sn[j - 1].dot(sn[j]) > 0.72:
			n0 = (sn[j - 1] + sn[j]).normalized()
		if j < m - 2 and sn[j + 1].dot(sn[j]) > 0.72:
			n1 = (sn[j + 1] + sn[j]).normalized()
		var cc: Color = cols[j] if j < cols.size() else col
		for i in range(sides):
			var pts := []
			for e in [[i, j, n0], [i + 1, j, n0], [i + 1, j + 1, n1], [i, j + 1, n1]]:
				var a: float = TAU * e[0] / sides
				var r: float = prof[e[1]][0]
				if ribs > 0 and r > 0.001:
					r -= rib_d * (0.5 + 0.5 * cos(a * ribs))
				var d := Vector3(sin(a), 0, cos(a))
				pts.append([Vector3(d.x * r, prof[e[1]][1], d.z * r * squash), Vector3(d.x * e[2].x, e[2].y, d.z * e[2].x / squash)])
				if brick:
					pts[-1].append(Vector2(a * wide, prof[e[1]][1]))
			if prof[j][0] > 0.00001:
				tri(pts[0], pts[1], pts[2], cc)
			if prof[j + 1][0] > 0.00001:
				tri(pts[0], pts[2], pts[3], cc)

## Box with softened edges, centred on pos.
func box(size: Vector3, pos: Vector3, col: Color, bevel := 0.0, basis := Basis.IDENTITY) -> void:
	var keep := at
	at = at * Transform3D(basis, pos)
	var h := size * 0.5
	var b := minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	for ax in range(3):
		var a1 := (ax + 1) % 3
		var a2 := (ax + 2) % 3
		for s in [-1.0, 1.0]:
			var nn := Vector3.ZERO
			nn[ax] = s
			var q := []
			for k in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
				var p := Vector3.ZERO
				p[ax] = s * h[ax]
				p[a1] = k[0] * (h[a1] - b)
				p[a2] = k[1] * (h[a2] - b)
				q.append([p, nn, Vector2(p.x + pos.x, p.z + pos.z) if ax == 1 else Vector2(p[2 - ax] + pos[2 - ax], p.y + pos.y)] if brick else [p, nn])
			tri(q[0], q[1], q[2], col)
			tri(q[0], q[2], q[3], col)
		if b > 0.0:
			# the four chamfers running along this axis
			for s1 in [-1.0, 1.0]:
				for s2 in [-1.0, 1.0]:
					var nn := Vector3.ZERO
					nn[a1] = s1
					nn[a2] = s2
					var q := []
					for k in [[-1, 0], [1, 0], [1, 1], [-1, 1]]:
						var p := Vector3.ZERO
						p[ax] = k[0] * (h[ax] - b)
						p[a1] = s1 * (h[a1] - (b if k[1] == 0 else 0.0))
						p[a2] = s2 * (h[a2] - (0.0 if k[1] == 0 else b))
						q.append(p)
					quad(q[0], q[1], q[2], q[3], nn.normalized(), col)
	if b > 0.0:
		for sx in [-1.0, 1.0]:
			for sy in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					var nn := Vector3(sx, sy, sz).normalized()
					tri([Vector3(sx * h.x, sy * (h.y - b), sz * (h.z - b)), nn], [Vector3(sx * (h.x - b), sy * h.y, sz * (h.z - b)), nn],
						[Vector3(sx * (h.x - b), sy * (h.y - b), sz * h.z), nn], col)
	at = keep

## Round tube through a list of points; radii is one number or one per point. Closed ends.
func tube(pts: Array, radii, col: Color, sides := 8) -> void:
	var rows := []
	var side := Vector3.ZERO
	for i in range(pts.size()):
		var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		if side == Vector3.ZERO:
			side = d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT)
		side = (side - d * side.dot(d)).normalized()
		var up := d.cross(side)
		var r: float = radii[i] if radii is Array else radii
		var row := []
		for k in range(sides):
			var o := side * cos(TAU * k / sides) + up * sin(TAU * k / sides)
			row.append([pts[i] + o * r, o])
		rows.append(row)
	for i in range(rows.size() - 1):
		for k in range(sides):
			var k2 := (k + 1) % sides
			tri(rows[i][k], rows[i][k2], rows[i + 1][k2], col)
			tri(rows[i][k], rows[i + 1][k2], rows[i + 1][k], col)
	for e in [0, rows.size() - 1]:
		var nn: Vector3 = (pts[0] - pts[1]).normalized() if e == 0 else (pts[-1] - pts[-2]).normalized()
		for k in range(sides):
			tri([pts[e], nn], [rows[e][k][0], nn], [rows[e][(k + 1) % sides][0], nn], col)

static var _noise: FastNoiseLite

static func noise(p: Vector3) -> float:
	if _noise == null:
		_noise = FastNoiseLite.new()
		_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
		_noise.frequency = 1.0
		_noise.fractal_octaves = 3
	return _noise.get_noise_3dv(p)

## Lumpy, slightly angular stone: a ball of radii r pushed in and out by noise.
func rock(r: Vector3, pos: Vector3, col: Color, sd: float, rough := 0.3, seg := 14, basis := Basis.IDENTITY) -> void:
	var keep := at
	at = at * Transform3D(basis, pos)
	var f := func(a: float, b: float) -> Vector3:
		var d := Vector3(sin(b) * sin(a), cos(b), sin(b) * cos(a))
		var k := 1.0 + rough * Pen.noise(d * 1.3 + Vector3(sd * 3.7, sd, -sd * 2.1)) + rough * 0.3 * Pen.noise(d * 4.0 + Vector3(sd, 9, sd))
		# a few flat faces, like split stone
		for q in range(4):
			var pn := Vector3(sin(sd + q * 2.4), cos(sd * 1.7 + q * 1.9) * 0.7, cos(sd * 0.9 + q * 2.1)).normalized()
			k = minf(k, 0.86 / maxf(d.dot(pn), 0.05))
		return d * k * r
	var rings := seg / 2 + 1
	var g := []
	for j in range(rings + 1):
		var row := []
		for i in range(seg + 1):
			var a := TAU * (i % seg) / seg
			var b := clampf(PI * j / rings, 0.001, PI - 0.001)
			var p: Vector3 = f.call(a, b)
			var e := 0.04
			var nn: Vector3 = (f.call(a, b + e) - f.call(a, b - e)).cross(f.call(a + e, b) - f.call(a - e, b))
			if j == 0 or j == rings:
				nn = Vector3(0, 1 if j == 0 else -1, 0)
			nn = nn.normalized()
			row.append([p, nn if nn.dot(p) >= 0.0 else -nn])
		g.append(row)
	for j in range(rings):
		for i in range(seg):
			if j > 0:
				tri(g[j][i], g[j][i + 1], g[j + 1][i + 1], col)
			if j < rings - 1 or j == 0:
				tri(g[j][i], g[j + 1][i + 1], g[j + 1][i], col)
			elif j == rings - 1:
				tri(g[j][i], g[j + 1][i + 1], g[j + 1][i], col)
	at = keep

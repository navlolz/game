class_name DecorBuild
## The sculpted aquarium ornaments (castle, wreck, chest, caves, coconut, diver, log, ruins, rocks).
## Sizes are in units of the ornament's size s. build() returns the solid shapes fish swim around.

const SHADER := preload("res://shaders/ornament.gdshader")
const STONE := 1.0
const BLOCKS := 0.8
const WOOD_X := 0.6      # grain runs sideways
const WOOD_Y := 0.5      # grain runs up
const METAL := 0.2
const PLAIN := 0.0

static func _a(c: Color, kind: float) -> Color:
	return Color(c.r, c.g, c.b, kind)

static func build(root: Node3D, id: String, kind: String, s: float, c: Color) -> Array:
	var g := Pen.new()
	g.brick = true
	g.at = Transform3D(Basis.from_scale(Vector3.ONE * s), Vector3.ZERO)
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("sc", 1.0 / s)
	var solids := []
	match kind:
		"castle": solids = _castle(g, c)
		"ship": solids = _ship(g, c)
		"chest": solids = _chest(g, c)
		"cave":
			solids = _cave(g, id, c)
			if id != "rock_cave":
				m.set_shader_parameter("crust", Color(0.55, 0.2, 0.5) if id == "live_rock" else Color(0.85, 0.45, 0.75))
				m.set_shader_parameter("crust_amount", 0.9)
				m.set_shader_parameter("pits", 0.9)
		"hut":
			solids = _hut(g, c)
			m.set_shader_parameter("crust_amount", 0.12)
		"diver":
			solids = _diver(g, c)
			m.set_shader_parameter("crust_amount", 0.0)
		"log":
			solids = _log(g, c)
			m.set_shader_parameter("crust_amount", 0.5)
			m.set_shader_parameter("crust", Color(0.16, 0.32, 0.13))
		"ruins": solids = _ruins(g, c)
		"rocks":
			solids = _rocks(g, id, c)
			m.set_shader_parameter("pits", 1.0)
			m.set_shader_parameter("crust_amount", 0.1 if id == "lava_rock" else 0.6)
			if id != "lava_rock":
				m.set_shader_parameter("crust", Color(0.72, 0.4, 0.62))
	g.commit(root, m)
	var out := []
	for q in solids:
		out.append([q[0] * s, q[1] * s, q[2] * s])
	return out

static func _castle(g: Pen, c: Color) -> Array:
	var st := _a(c, BLOCKS)
	var lt := _a(c.lightened(0.1), BLOCKS)
	var trim := _a(c.lightened(0.18), STONE)
	var dark := _a(Color(0.025, 0.025, 0.03), PLAIN)
	var tiles := _a(Color(0.5, 0.14, 0.12), STONE)
	# rocky ground it stands on
	for k in range(12):
		var a := TAU * k / 12.0
		if absf(sin(a)) < 0.35 and cos(a) > 0.0:
			continue
		g.rock(Vector3(0.15, 0.08, 0.13), Vector3(sin(a) * 0.55, 0.02, cos(a) * 0.4), _a(c.darkened(0.25), STONE), k, 0.4, 8)
	# curtain walls, with a string course and battlements
	g.box(Vector3(1.0, 0.66, 0.7), Vector3(0, 0.33, 0), st)
	g.box(Vector3(1.02, 0.035, 0.74), Vector3(0, 0.655, 0), trim, 0.01)
	for sz in [-1.0, 1.0]:
		for k in range(5):
			g.box(Vector3(0.09, 0.1, 0.07), Vector3((k - 2) * 0.16, 0.72, sz * 0.33), lt, 0.008)
	for sx in [-1.0, 1.0]:
		for k in range(3):
			g.box(Vector3(0.07, 0.1, 0.09), Vector3(sx * 0.48, 0.72, (k - 1) * 0.15), lt, 0.008)
	# keep in the middle
	g.box(Vector3(0.4, 0.42, 0.32), Vector3(0, 0.88, -0.08), lt)
	g.box(Vector3(0.44, 0.03, 0.36), Vector3(0, 1.08, -0.08), trim, 0.008)
	for k in range(4):
		for sz in [-1.0, 1.0]:
			g.box(Vector3(0.06, 0.07, 0.05), Vector3((k - 1.5) * 0.12, 1.13, -0.08 + sz * 0.15), lt, 0.006)
	for sx in [-1.0, 1.0]:
		_window(g, Vector3(sx * 0.1, 0.93, 0.083), 0.045, 0.12, dark, trim)
	# corner towers: a flared machicolated top, merlons, tiled cone roof with a gilt ball
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var keep := g.at
			var h := 1.0 if sz > 0.0 else 1.06
			g.at = g.at * Transform3D(Basis.IDENTITY, Vector3(sx * 0.5, 0, sz * 0.35))
			g.lathe([[0.175, 0], [0.16, 0.06], [0.142, 0.14], [0.138, h - 0.2]], st, 14)
			g.lathe([[0.138, h - 0.2], [0.17, h - 0.13], [0.17, h - 0.03], [0.14, h - 0.03]], trim, 14)
			for k in range(7):
				var a := TAU * k / 7.0
				g.box(Vector3(0.065, 0.07, 0.035), Vector3(sin(a) * 0.153, h, cos(a) * 0.153), lt, 0.006, Basis(Vector3.UP, a))
			for r in range(5):        # rows of roof tiles
				var y0 := h - 0.02 + r * 0.064
				g.lathe([[0.158 - r * 0.031, y0 - 0.012], [0.16 - r * 0.031, y0], [0.122 - r * 0.029, y0 + 0.07]], tiles if r % 2 == 0 else _a(tiles.lightened(0.08), STONE), 16, 1.0, 16, 0.006)
			g.rock(Vector3.ONE * 0.022, Vector3(0, h + 0.33, 0), _a(Color(0.9, 0.7, 0.25), METAL), 1, 0.0, 6)
			g.at = keep
			_window(g, Vector3(sx * 0.5, 0.62, sz * 0.35 + sz * 0.139), 0.035, 0.13, dark, trim, sz)
			_window(g, Vector3(sx * 0.5, 0.34, sz * 0.35 + sz * 0.139), 0.03, 0.11, dark, trim, sz)
	# arched gate with stone surround and a raised portcullis
	_arch(g, Vector3(0, 0, 0.352), 0.13, 0.24, dark)
	for k in range(9):
		var a := PI * k / 8.0
		g.box(Vector3(0.055, 0.05, 0.05), Vector3(cos(a) * 0.155, 0.24 + sin(a) * 0.155, 0.36), trim, 0.008, Basis(Vector3(0, 0, 1), a))
	for sx in [-1.0, 1.0]:
		for k in range(4):
			g.box(Vector3(0.055 + 0.012 * (k % 2), 0.055, 0.05), Vector3(sx * 0.158, 0.03 + k * 0.06, 0.36), trim, 0.008)
	var iron := _a(Color(0.2, 0.19, 0.18), METAL)
	for k in range(5):
		var x := (k - 2) * 0.05
		g.box(Vector3(0.012, 0.13, 0.012), Vector3(x, 0.3 - absf(x) * 0.25, 0.362), iron)
	g.box(Vector3(0.23, 0.012, 0.012), Vector3(0, 0.26, 0.364), iron)
	# worn steps up to the gate
	for k in range(2):
		g.box(Vector3(0.34 - k * 0.05, 0.03, 0.08), Vector3(0, 0.012 + k * 0.02, 0.44 - k * 0.05), trim, 0.008)
	var out := [[Vector3(-0.15, 0.35, 0), Vector3(0.15, 0.35, 0), 0.35], [Vector3(0, 0.75, -0.08), Vector3(0, 1.0, -0.08), 0.2]]
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append([Vector3(sx * 0.5, 0.15, sz * 0.35), Vector3(sx * 0.5, 0.85, sz * 0.35), 0.16])
			out.append([Vector3(sx * 0.5, 1.1, sz * 0.35), Vector3(sx * 0.5, 1.2, sz * 0.35), 0.1])
	return out

static func _arch(g: Pen, p: Vector3, w: float, h: float, col: Color, side := 1.0) -> void:
	var nn := Vector3(0, 0, side)
	var pts := [Vector3(-w, 0, 0), Vector3(-w, h, 0)]
	for k in range(1, 8):
		pts.append(Vector3(-cos(PI * k / 8.0) * w, h + sin(PI * k / 8.0) * w, 0))
	pts.append_array([Vector3(w, h, 0), Vector3(w, 0, 0)])
	for k in range(1, pts.size() - 1):
		g.tri([p + pts[0], nn], [p + pts[k], nn], [p + pts[k + 1], nn], col)

static func _window(g: Pen, p: Vector3, w: float, h: float, dark: Color, trim: Color, side := 1.0) -> void:
	_arch(g, p + Vector3(0, -h * 0.5, side * 0.004), w * 0.5, h * 0.7, dark, side)
	g.box(Vector3(w * 1.9, h * 0.14, 0.02), p + Vector3(0, -h * 0.56, side * 0.004), trim)
	for sx in [-1.0, 1.0]:
		g.box(Vector3(w * 0.35, h * 0.9, 0.014), p + Vector3(sx * w * 0.68, -h * 0.05, side * 0.002), trim)
	g.box(Vector3(w * 1.6, h * 0.14, 0.018), p + Vector3(0, h * 0.42, side * 0.002), trim)

static func _ship(g: Pen, c: Color) -> Array:
	var keep := g.at
	g.at = g.at * Transform3D(Basis.from_euler(Vector3(0.15, 0.3, 0.28)), Vector3.ZERO)
	var xf := Transform3D(Basis.from_euler(Vector3(0.15, 0.3, 0.28)), Vector3.ZERO)
	var rib := _a(c.darkened(0.45), WOOD_Y)
	var rail := _a(c.darkened(0.25), WOOD_X)
	var dark := _a(Color(0.03, 0.025, 0.02), PLAIN)
	# hull: overlapping planks bent along the ship, -x is the bow
	var ns := 16
	var rows := 8
	var f := func(i: float, j: float, out: float) -> Vector3:
		var t := i / ns                                  # 0 bow .. 1 stern
		var beam: float = 0.29 * pow(clampf(t * 1.9 + 0.0, 0.0, 1.0), 0.6) * (1.0 - 0.28 * pow(maxf(t - 0.6, 0.0) / 0.4, 2.0))
		var keel: float = 0.0 + 0.2 * pow(maxf(0.0, 1.0 - t * 3.2), 2.0) + 0.05 * pow(maxf(t - 0.75, 0.0) * 4.0, 2.0)
		var top: float = 0.45 + 0.14 * pow(1.0 - t, 3.0) + 0.1 * smoothstep(0.62, 0.72, t)
		var v := j / rows
		var bow_x := -1.02 + 0.22 * pow(1.0 - v, 1.5)
		return Vector3(lerpf(bow_x, 0.72, t), lerpf(keel, top, v), beam * pow(sin(v * PI * 0.5 * 0.92 + 0.08), 0.62) + out)
	for sz in [-1.0, 1.0]:
		for j in range(rows):
			for i in range(ns):
				# planks missing where she struck the reef
				if sz > 0.0 and ((i in [9, 10, 11] and j in [2, 3, 4]) or (i == 12 and j == 3) or (i == 8 and j == 3)):
					continue
				var shade := 0.88 + 0.2 * absf(sin(j * 3.7 + floorf((i + j * 5) / 6.0) * 2.3))
				var col := _a(Color(c.r * shade, c.g * shade, c.b * shade), WOOD_X)
				var q := []
				for e in [[i, j, 0.012], [i + 1, j, 0.012], [i + 1, j + 1, 0.0], [i, j + 1, 0.0]]:
					var p: Vector3 = f.call(float(e[0]), float(e[1]), e[2])
					var du: Vector3 = f.call(e[0] + 0.1, float(e[1]), 0.0) - f.call(e[0] - 0.1, float(e[1]), 0.0)
					var dv: Vector3 = f.call(float(e[0]), j + 0.9, 0.0) - f.call(float(e[0]), j + 0.1, 0.0)
					var nn := du.cross(dv).normalized()
					if nn.z < 0.0:
						nn = -nn
					q.append([Vector3(p.x, p.y, p.z * sz), Vector3(nn.x, nn.y, nn.z * sz), Vector2(p.x, p.y)])
				g.tri(q[0], q[1], q[2], col)
				g.tri(q[0], q[2], q[3], col)
		# gunwale and railing posts
		var gw := []
		for i in range(0, ns + 1):
			var p: Vector3 = f.call(float(i), float(rows), 0.0)
			gw.append(Vector3(p.x, p.y + 0.01, p.z * sz))
			if i % 2 == 0 and i > 1 and i < 10 and i != 6:
				g.box(Vector3(0.018, 0.08, 0.018), Vector3(p.x, p.y + 0.05, p.z * sz * 0.96), rail)
		g.tube(gw, 0.018, rail, 6)
	# dark hold behind the hole, with the ribs showing
	g.box(Vector3(0.66, 0.26, 0.36), Vector3(0.18, 0.25, 0.0), dark)
	for k in range(4):
		var x := 0.0 + k * 0.12
		g.tube([Vector3(x, 0.06, 0.2), Vector3(x, 0.2, 0.245), Vector3(x + 0.01, 0.4, 0.26)], 0.016, rib, 5)
	# broken plank ends hanging in the hole
	for k in range(4):
		g.box(Vector3(0.09, 0.035, 0.01), Vector3(-0.04 + k * 0.13, 0.33 - 0.07 * (k % 2), 0.283), rail, 0.002, Basis(Vector3(0, 0, 1), -0.5 + k * 0.33))
	# transom, stern cabin with windows
	g.box(Vector3(0.03, 0.42, 0.42), Vector3(0.71, 0.36, 0), _a(c.darkened(0.1), WOOD_Y), 0.006)
	g.box(Vector3(0.3, 0.17, 0.42), Vector3(0.56, 0.59, 0), _a(c.lightened(0.06), WOOD_X), 0.01)
	g.box(Vector3(0.34, 0.025, 0.47), Vector3(0.56, 0.685, 0), rail, 0.006)
	for k in range(3):
		g.box(Vector3(0.012, 0.09, 0.075), Vector3(0.728, 0.58, (k - 1) * 0.12), dark)
		g.box(Vector3(0.016, 0.012, 0.095), Vector3(0.73, 0.58, (k - 1) * 0.12), _a(Color(0.8, 0.62, 0.25), METAL))
	for sz in [-1.0, 1.0]:
		for k in range(2):
			g.box(Vector3(0.07, 0.08, 0.01), Vector3(0.5 + k * 0.12, 0.6, sz * 0.212), dark)
	# deck planking and hatch
	for k in range(7):
		var z := (k - 3) * 0.068
		g.box(Vector3(1.08 - absf(z) * 1.5, 0.012, 0.064), Vector3(-0.16 + absf(z) * 0.55, 0.44, z), _a(c.lightened(0.1 + 0.05 * (k % 2)), WOOD_X), 0.002)
	g.box(Vector3(0.16, 0.03, 0.16), Vector3(-0.1, 0.455, 0), rail, 0.004)
	g.box(Vector3(0.12, 0.034, 0.12), Vector3(-0.1, 0.456, 0), dark)
	# mainmast with a torn sail, a snapped foremast, the bowsprit
	g.tube([Vector3(0.12, 0.4, 0), Vector3(0.1, 1.0, 0), Vector3(0.08, 1.38, 0.01)], [0.034, 0.026, 0.016], _a(c.darkened(0.15), WOOD_Y), 8)
	g.tube([Vector3(-0.42, 0.42, 0), Vector3(-0.43, 0.78, 0), Vector3(-0.44, 0.86, 0.03)], [0.03, 0.025, 0.006], _a(c.darkened(0.15), WOOD_Y), 7)
	g.tube([Vector3(-0.86, 0.52, 0), Vector3(-1.2, 0.72, 0)], [0.024, 0.012], rail, 6)
	g.tube([Vector3(0.1, 1.15, -0.32), Vector3(0.09, 1.16, 0), Vector3(0.1, 1.13, 0.3)], [0.008, 0.016, 0.008], rail, 6)
	g.lathe([[0.03, 1.2], [0.07, 1.22], [0.075, 1.28], [0.068, 1.28], [0.06, 1.23]], rail, 10)
	var cloth := _a(Color(0.78, 0.72, 0.58), PLAIN)
	for i in range(8):
		for j in range(5):
			if j == 4 and i in [1, 2, 5] or j == 3 and i == 5 or (i == 7 and j > 2):
				continue
			var q := []
			for e in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var u: float = e[0] / 8.0
				var v: float = e[1] / 5.0
				var by := 0.07 * sin(PI * v) * sin(PI * u) + 0.012 * sin(u * 25.0) * v
				q.append(Vector3(0.12 + by, 1.14 - v * 0.5 - 0.03 * sin(u * 19.0) * v, (u - 0.5) * (0.56 + 0.06 * v)))
			var col := _a(cloth.darkened(0.12 * float((i * 3 + j) % 3) * 0.5), PLAIN)
			g.quad(q[0], q[1], q[2], q[3], Vector3(1, 0.1, 0), col)
			g.quad(q[0], q[1], q[2], q[3], Vector3(-1, 0.1, 0), col)
	for sz in [-1.0, 1.0]:      # shrouds
		for k in range(3):
			g.tube([Vector3(-0.02 + k * 0.1, 0.46, sz * 0.27), Vector3(0.09, 1.2, 0)], 0.004, _a(Color(0.3, 0.25, 0.18), PLAIN), 3)
	g.at = keep
	# half buried in the sea bed
	for k in range(9):
		g.rock(Vector3(0.12, 0.07, 0.1), Vector3(-0.75 + k * 0.17, 0.0, 0.24 + 0.09 * sin(k * 2.3)), _a(Color(0.5, 0.45, 0.38), STONE), k + 3, 0.4, 7)
	return [[Vector3(-0.47, 0.11, 0.16), Vector3(0.36, 0.36, -0.06), 0.26], [Vector3(-0.84, -0.04, 0.25), Vector3(-0.86, 0.08, 0.28), 0.21],
		[xf * Vector3(0.56, 0.5, -0.05), xf * Vector3(0.56, 0.5, 0.05), 0.2], [Vector3(-0.01, 0.49, 0.08), Vector3(-0.2, 1.27, 0.26), 0.04]]

static func _chest(g: Pen, c: Color) -> Array:
	var wood := _a(c, WOOD_X)
	var iron := _a(Color(0.72, 0.55, 0.24), METAL)
	var dark := _a(Color(0.05, 0.035, 0.02), PLAIN)
	# planked box, a little wider at the top
	for k in range(4):
		var y := 0.07 + k * 0.125
		var w := 0.92 + k * 0.022
		var sh := 0.9 + 0.12 * (k % 2)
		g.box(Vector3(w, 0.118, 0.54 + k * 0.016), Vector3(0, y, 0), _a(Color(c.r * sh, c.g * sh, c.b * sh), WOOD_X), 0.012)
	g.box(Vector3(0.9, 0.01, 0.5), Vector3(0, 0.512, 0), dark)
	# lid: half barrel leaning back on its hinges
	var keep := g.at
	g.at = g.at * Transform3D(Basis(Vector3.RIGHT, -1.05), Vector3(0, 0.52, -0.29))
	for k in range(7):
		var am := PI * (k + 0.5) / 7.0
		var sh := 0.9 + 0.14 * (k % 2)
		g.box(Vector3(0.98, 0.135, 0.035), Vector3(0, sin(am) * 0.27, 0.29 - cos(am) * 0.27), _a(Color(c.r * sh, c.g * sh, c.b * sh), WOOD_X), 0.008, Basis(Vector3.RIGHT, am + PI))
	for sx in [-1.0, 1.0]:
		for k in range(7):        # wooden end panels of the lid
			var a0 := PI * k / 7.0
			var a1 := PI * (k + 1) / 7.0
			var x: float = sx * 0.47
			var ctr := Vector3(x, 0, 0.29)
			for sd in [-1.0, 1.0]:
				g.tri([ctr, Vector3(sd, 0, 0)], [Vector3(x, sin(a0) * 0.26, 0.29 - cos(a0) * 0.26), Vector3(sd, 0, 0)], [Vector3(x, sin(a1) * 0.26, 0.29 - cos(a1) * 0.26), Vector3(sd, 0, 0)], _a(c.darkened(0.2), WOOD_X))
	for x in [-0.4, 0.0, 0.4]:     # hoops over the lid
		var arc := []
		for k in range(11):
			var a := PI * k / 10.0
			arc.append(Vector3(x, sin(a) * 0.293, 0.29 - cos(a) * 0.293))
		for k in range(10):
			var mid: Vector3 = (arc[k] + arc[k + 1]) * 0.5
			g.box(Vector3(0.07, 0.096, 0.016), mid, iron, 0.004, Basis(Vector3.RIGHT, PI * (k + 0.5) / 10.0 + PI))
	g.box(Vector3(0.12, 0.13, 0.02), Vector3(0, -0.02, 0.585), iron, 0.006)      # hasp
	g.at = keep
	# iron straps, corners, rivets, lock and ring handles
	for x in [-0.4, 0.4]:
		for sz in [-1.0, 1.0]:
			g.box(Vector3(0.07, 0.5, 0.016), Vector3(x, 0.255, sz * 0.297), iron, 0.004)
			for k in range(4):
				g.rock(Vector3.ONE * 0.016, Vector3(x, 0.07 + k * 0.125, sz * 0.307), _a(iron.lightened(0.2), METAL), 2, 0.0, 6)
	for sz in [-1.0, 1.0]:
		g.box(Vector3(1.0, 0.045, 0.016), Vector3(0, 0.49, sz * 0.298), iron, 0.004)
		g.box(Vector3(0.96, 0.045, 0.016), Vector3(0, 0.025, sz * 0.28), iron, 0.004)
	g.box(Vector3(0.17, 0.19, 0.03), Vector3(0, 0.39, 0.303), iron, 0.012)
	g.box(Vector3(0.025, 0.06, 0.008), Vector3(0, 0.37, 0.32), dark)
	g.rock(Vector3.ONE * 0.022, Vector3(0, 0.405, 0.318), dark, 1, 0.0, 6)
	for sx in [-1.0, 1.0]:
		var ring := []
		for k in range(11):
			var a := PI * k / 10.0
			ring.append(Vector3(sx * (0.49 + 0.03 * sin(a)), 0.34 - sin(a) * 0.09, cos(a) * 0.1))
		g.tube(ring, 0.014, iron, 5)
	# heap of coins, spilling over, with gems and pearls
	var gold := _a(Color(1.0, 0.76, 0.2), METAL)
	g.rock(Vector3(0.43, 0.13, 0.23), Vector3(0, 0.5, 0), _a(Color(0.75, 0.5, 0.1), METAL), 5, 0.2, 12)
	for k in range(70):
		var a := k * 2.39996
		var q := sqrt((k + 0.5) / 70.0)
		var p := Vector3(sin(a) * q * 0.42, 0.515 + 0.125 * (1.0 - q * q) + 0.012 * (k % 3), cos(a) * q * 0.225)
		_coin(g, p, Vector3(sin(k * 1.7) * 0.6, 0, cos(k * 2.3) * 0.6), _a(gold.darkened(0.12 * (k % 3)), METAL))
	for k in range(9):
		_coin(g, Vector3(-0.2 + 0.4 * absf(sin(k * 4.1)), 0.02 + 0.012 * (k % 2), 0.4 + 0.12 * absf(cos(k * 2.7))), Vector3(sin(k) * 0.25, 0, cos(k) * 0.25), gold)
	for k in range(5):
		var gc: Color = [Color(0.9, 0.05, 0.12), Color(0.1, 0.35, 0.95), Color(0.05, 0.75, 0.3), Color(0.9, 0.05, 0.12), Color(0.6, 0.15, 0.85)][k]
		var kp := g.at
		g.at = g.at * Transform3D(Basis(Vector3(0.4, 0.2, 0.3).normalized(), k * 1.1), Vector3(-0.28 + k * 0.14, 0.62 - absf(k - 2) * 0.03, 0.08 * sin(k * 2.0)))
		g.lathe([[0, -0.045], [0.045, 0.0], [0.045, 0.01], [0.028, 0.028], [0, 0.028]], _a(gc, PLAIN), 6)
		g.at = kp
	for k in range(14):       # a string of pearls over the edge
		var t := k / 13.0
		g.rock(Vector3.ONE * 0.017, Vector3(0.12 + t * 0.2, 0.6 - 0.12 * t + 0.03 * sin(t * PI) - 0.25 * pow(maxf(t - 0.6, 0) * 2.5, 2.0), 0.14 + minf(t, 0.65) * 0.31), _a(Color(0.96, 0.94, 0.9), PLAIN), 1, 0.0, 6)
	return [[Vector3(-0.21, 0.28, 0), Vector3(0.21, 0.28, 0), 0.29], [Vector3(-0.33, 0.6, -0.25), Vector3(0.33, 0.6, -0.25), 0.18],
		[Vector3(-0.33, 0.85, -0.38), Vector3(0.33, 0.85, -0.38), 0.14], [Vector3(-0.33, 0.3, 0), Vector3(0.33, 0.3, 0), 0.18]]

static func _coin(g: Pen, p: Vector3, tilt: Vector3, col: Color) -> void:
	var kp := g.at
	g.at = g.at * Transform3D(Basis.from_euler(tilt), p)
	g.lathe([[0.04, 0], [0.042, 0.004], [0.042, 0.011], [0.036, 0.013], [0.034, 0.01], [0, 0.01]], col, 9)
	g.at = kp

## Stacked stones forming an arch with an open front.
static func _cave(g: Pen, id: String, c: Color) -> Array:
	var k0 := 0.0 if id == "rock_cave" else (20.0 if id == "live_rock" else 40.0)
	var n := 0.0
	var reef := id != "rock_cave"
	var rg := 0.42 if reef else 0.32
	for sx in [-1.0, 1.0]:
		for q in [[0.47, 0.12, 0.02, 0.33, 0.25, 0.44], [0.5, 0.4, -0.04, 0.29, 0.22, 0.38], [0.6, 0.06, 0.28, 0.17, 0.13, 0.17], [0.66, 0.1, -0.2, 0.15, 0.14, 0.2]]:
			n += 1.0
			var sh := 0.1 * sin(n * 2.7)
			g.rock(Vector3(q[3], q[4], q[5]), Vector3(sx * q[0], q[1], q[2]), _a(c.lightened(sh) if sh > 0.0 else c.darkened(-sh), STONE), k0 + n, rg, 16, Basis(Vector3.UP, n * 0.3))
	for q in [[-0.24, 0.72, 0.02, 0.44, 0.18, 0.4], [0.3, 0.7, -0.03, 0.44, 0.19, 0.4], [0.02, 0.83, 0.0, 0.36, 0.15, 0.32], [-0.42, 0.84, -0.08, 0.2, 0.12, 0.2]]:
		n += 1.0
		var sh := 0.1 * sin(n * 2.7)
		g.rock(Vector3(q[3], q[4], q[5]), Vector3(q[0], q[1], q[2]), _a(c.lightened(sh) if sh > 0.0 else c.darkened(-sh), STONE), k0 + n, rg, 16, Basis(Vector3.UP, sin(n) * 0.25))
	# back wall
	for q in [[-0.18, 0.18, 0.27, 0.27], [0.18, 0.2, 0.26, 0.29], [0.0, 0.44, 0.33, 0.18]]:
		n += 1.0
		g.rock(Vector3(q[2], q[3], 0.12), Vector3(q[0], q[1], -0.42), _a(c.darkened(0.35), STONE), k0 + n, rg, 12)
	if reef:      # little coral growths and sponges
		var cols := [Color(0.95, 0.45, 0.6), Color(0.95, 0.75, 0.3), Color(0.5, 0.85, 0.6), Color(0.65, 0.4, 0.9)]
		for k in range(10):
			var a := k * 2.4
			var base := Vector3(sin(a) * 0.5, 0.82 - 0.16 * absf(sin(a)), cos(a) * 0.24)
			for j in range(4):
				var b := j * 1.6 + k
				g.tube([base, base + Vector3(sin(b) * 0.03, 0.08, cos(b) * 0.03), base + Vector3(sin(b) * 0.055, 0.12 + 0.02 * j, cos(b) * 0.055)], [0.022, 0.017, 0.01], _a(cols[k % 4], PLAIN), 5)
	return [[Vector3(-0.47, 0.12, 0), Vector3(-0.47, 0.48, 0), 0.4], [Vector3(0.47, 0.17, 0), Vector3(0.47, 0.42, 0), 0.4],
		[Vector3(-0.47, 0.74, 0), Vector3(0.47, 0.74, 0), 0.36], [Vector3(-0.18, 0.25, -0.45), Vector3(0.18, 0.25, -0.45), 0.12]]

## Half-buried coconut shell with a round doorway cut in the front.
static func _hut(g: Pen, c: Color) -> Array:
	var door := Vector3(0, 0.3, 1).normalized()
	var kp := g.at
	# the shell is turned round the doorway's own axis, so the opening is perfectly round
	g.at = g.at * Transform3D(Basis(Quaternion(Vector3.UP, door)), Vector3.ZERO)
	var a0 := 0.42
	var outer := []
	var inner := []
	for k in range(17):
		var a := lerpf(a0, PI - 0.001, k / 16.0)
		outer.append([sin(a) * 0.5, cos(a) * 0.5])
		inner.append([sin(a) * 0.455, cos(a) * 0.455])
	outer.reverse()
	g.lathe(outer, _a(c, WOOD_Y), 30, 1.0, 45, 0.006)
	g.lathe(inner, _a(Color(0.5, 0.43, 0.34), STONE), 26)          # the pale dried flesh inside
	var r0 := sin(a0)
	var y0 := cos(a0)
	g.lathe([[r0 * 0.5, y0 * 0.5], [r0 * 0.515, y0 * 0.5 + 0.012], [r0 * 0.47, y0 * 0.49 + 0.008], [r0 * 0.455, y0 * 0.455]], _a(Color(0.93, 0.89, 0.8), STONE), 26)
	g.at = kp
	# coconut fibres and the three "eyes" on top
	for k in range(26):
		var a := k * 2.4
		var b := 0.25 + 0.95 * fmod(k * 0.618, 1.0)
		var d := Vector3(sin(b) * sin(a), cos(b), sin(b) * cos(a))
		if d.angle_to(door) < 0.55:
			continue
		var t := d.cross(Vector3(sin(k), 0.3, cos(k))).normalized()
		g.tube([d * 0.49, (d * 0.53 + t * 0.05), (d * 0.52 + t * 0.12)], [0.004, 0.003, 0.0015], _a(Color(0.55, 0.38, 0.22), PLAIN), 3)
	for k in range(3):
		var a := k * TAU / 3.0
		var d := Vector3(sin(a) * 0.13, 1.0, cos(a) * 0.13 - 0.3).normalized()
		g.rock(Vector3(0.035, 0.012, 0.035), d * 0.495, _a(Color(0.09, 0.05, 0.03), PLAIN), 1, 0.0, 8, Basis(Quaternion(Vector3.UP, d)))
	return [[Vector3(0, -0.06, 0), Vector3(0, 0.06, 0), 0.49], [Vector3(0, 0.03, 0.42), Vector3(0, 0.21, 0.42), 0.11]]

## Old-fashioned helmet diver: canvas suit, lead boots, copper helmet with barred ports, air hose.
static func _diver(g: Pen, c: Color) -> Array:
	var suit := _a(Color(0.72, 0.62, 0.42), STONE)
	var fold := _a(Color(0.55, 0.46, 0.3), STONE)
	var brass := _a(Color(0.86, 0.6, 0.24).lerp(c, 0.25), METAL)
	var lead := _a(Color(0.24, 0.25, 0.27), METAL)
	var dark := _a(Color(0.03, 0.07, 0.09), PLAIN)
	g.rock(Vector3(0.3, 0.05, 0.22), Vector3(0, 0.0, 0), _a(Color(0.55, 0.5, 0.42), STONE), 4, 0.3, 14)
	for sx in [-1.0, 1.0]:
		# leg: baggy canvas gathered at the ankle; boot with a thick sole
		g.tube([Vector3(sx * 0.085, 0.12, 0.0), Vector3(sx * 0.09, 0.17, 0.0), Vector3(sx * 0.095, 0.25, 0.015), Vector3(sx * 0.08, 0.36, 0.0)], [0.055, 0.075, 0.072, 0.085], suit, 12)
		g.tube([Vector3(sx * 0.088, 0.13, 0), Vector3(sx * 0.088, 0.145, 0)], 0.064, fold, 10)
		g.box(Vector3(0.11, 0.05, 0.19), Vector3(sx * 0.09, 0.06, 0.03), lead, 0.012)
		g.rock(Vector3(0.055, 0.05, 0.09), Vector3(sx * 0.09, 0.095, 0.03), _a(Color(0.3, 0.2, 0.12), STONE), 1, 0.05, 10)
		g.box(Vector3(0.115, 0.012, 0.025), Vector3(sx * 0.09, 0.115, 0.04), brass)
		# arm: one raised in greeting, one on the hip
		var arm := [Vector3(sx * 0.15, 0.51, 0), Vector3(sx * 0.25, 0.42, 0.03), Vector3(sx * 0.17, 0.33, 0.1)] if sx < 0.0 else \
			[Vector3(sx * 0.15, 0.51, 0), Vector3(sx * 0.27, 0.5, 0.04), Vector3(sx * 0.31, 0.65, 0.07)]
		g.tube(arm, [0.062, 0.058, 0.045], suit, 10)
		var hand: Vector3 = arm[2]
		var hd: Vector3 = (arm[2] - arm[1]).normalized()
		g.tube([hand - hd * 0.012, hand + hd * 0.012], 0.05, fold, 10)
		g.rock(Vector3(0.036, 0.045, 0.03), hand + hd * 0.05, _a(Color(0.38, 0.26, 0.15), STONE), 2, 0.1, 8, Basis(Quaternion(Vector3.UP, hd)))
		for k in range(3):
			g.tube([hand + hd * 0.07 + Vector3((k - 1) * 0.02, 0, 0), hand + hd * 0.115 + Vector3((k - 1) * 0.026, 0, 0)], 0.011, _a(Color(0.38, 0.26, 0.15), STONE), 5)
	# torso with canvas folds, belt with lead weights, crossed straps
	g.lathe([[0.1, 0.32], [0.15, 0.34], [0.165, 0.4], [0.155, 0.45], [0.165, 0.5], [0.15, 0.55], [0.1, 0.58]], suit, 16, 0.82)
	g.lathe([[0.168, 0.385], [0.176, 0.39], [0.176, 0.42], [0.168, 0.425]], _a(Color(0.25, 0.16, 0.09), STONE), 16, 0.84)
	for k in range(6):
		var a := (k - 2.5) * 0.5
		g.box(Vector3(0.05, 0.05, 0.025), Vector3(sin(a) * 0.182, 0.403, cos(a) * 0.155), lead, 0.006, Basis(Vector3.UP, a))
	g.box(Vector3(0.05, 0.045, 0.012), Vector3(0, 0.403, 0.172), brass, 0.006)
	# breastplate with wing nuts, then the helmet
	g.lathe([[0.175, 0.535], [0.18, 0.55], [0.16, 0.585], [0.12, 0.605]], brass, 20, 0.86)
	for k in range(10):
		var a := TAU * k / 10.0
		g.box(Vector3(0.018, 0.022, 0.018), Vector3(sin(a) * 0.165, 0.578, cos(a) * 0.142), _a(brass.lightened(0.2), METAL), 0.004, Basis(Vector3.UP, a))
	g.lathe([[0.125, 0.595], [0.137, 0.605], [0.137, 0.625], [0.122, 0.635]], _a(brass.darkened(0.15), METAL), 20)
	var hl := []
	for k in range(13):
		var a := lerpf(-0.75, PI * 0.5, k / 12.0)
		hl.append([cos(a) * 0.168, 0.735 + sin(a) * 0.17])
	g.lathe(hl, brass, 22)
	for d in [Vector3(0, 0, 1), Vector3(0.86, 0, 0.4), Vector3(-0.86, 0, 0.4), Vector3(0, 0.78, 0.62)]:
		var n: Vector3 = d.normalized()
		var pr := 0.075 if d == Vector3(0, 0, 1) else 0.05
		var kp := g.at
		g.at = g.at * Transform3D(Basis(Quaternion(Vector3.UP, n)), Vector3(0, 0.735, 0) + n * 0.145)
		g.lathe([[pr * 1.25, 0], [pr * 1.25, 0.028], [pr * 1.12, 0.036], [pr, 0.034], [pr * 0.96, 0.02]], _a(brass.lightened(0.08), METAL), 18)
		g.lathe([[pr * 0.98, 0.022], [pr * 0.5, 0.028], [0, 0.03]], dark, 14)
		for k in range(3):
			var x := (k - 1) * pr * 0.62
			var l := sqrt(pr * pr - x * x)
			g.tube([Vector3(x, 0.036, -l), Vector3(x, 0.042, 0), Vector3(x, 0.036, l)], 0.005, brass, 5)
		for k in range(6):
			var a := TAU * k / 6.0
			g.rock(Vector3.ONE * 0.009, Vector3(sin(a) * pr * 1.17, 0.036, cos(a) * pr * 1.17), _a(brass.lightened(0.25), METAL), 1, 0.0, 5)
		g.at = kp
	# air hose out of the back of the helmet
	g.tube([Vector3(0.05, 0.84, -0.11), Vector3(0.08, 0.92, -0.17), Vector3(0.16, 0.88, -0.24), Vector3(0.2, 0.68, -0.25), Vector3(0.22, 0.4, -0.2), Vector3(0.24, 0.15, -0.16), Vector3(0.3, 0.02, -0.08)], 0.018, _a(Color(0.35, 0.1, 0.08), PLAIN), 7)
	return [[Vector3(0, 0.22, 0), Vector3(0, 0.4, 0), 0.21], [Vector3(0, 0.71, 0), Vector3(0, 0.74, 0), 0.21], [Vector3(0.24, 0.5, 0.04), Vector3(0.31, 0.68, 0.07), 0.07],
		[Vector3(-0.13, 0.03, 0), Vector3(0.13, 0.03, 0), 0.12]]

## Hollow log: barky tube you can see through, ragged ends, a branch stub, moss on top.
static func _log(g: Pen, c: Color) -> Array:
	var ns := 14
	var nk := 22
	var f := func(i: float, k: float, inside: bool) -> Vector3:
		var a := TAU * k / nk
		var r := 0.255 + 0.018 * sin(a * 3.0 + i * 0.25) + 0.012 * sin(a * 7.0 + i * 0.6) + 0.01 * sin(i * 0.9)
		if inside:
			r = 0.19 + 0.01 * sin(a * 4.0 + i * 0.3)
		var e := 0.0        # splintered ends
		if i <= 0.001 or i >= ns - 0.001:
			e = 0.05 * absf(sin(a * 5.0)) * (1.0 if i <= 0.001 else -1.0)
		return Vector3(lerpf(-0.62, 0.62, i / ns) + e, 0.25 + cos(a) * r, sin(a) * r)
	for wall in [false, true]:
		for i in range(ns):
			for k in range(nk):
				var ridge := 0.82 + 0.25 * absf(sin(k * 2.1 + floorf(i / 3.0) * 1.3))
				var col := _a(Color(c.r * ridge, c.g * ridge, c.b * ridge), WOOD_X) if not wall else _a(Color(0.34, 0.24, 0.15), WOOD_X)
				var q := []
				for e in [[i, k], [i + 1, k], [i + 1, k + 1], [i, k + 1]]:
					var p: Vector3 = f.call(float(e[0]), float(e[1]), wall)
					if not wall:       # bark plates stand proud of the grooves between them
						var a: float = TAU * e[1] / nk
						var gr := 0.012 * absf(sin(e[1] * 2.1 + floorf(e[0] / 3.0) * 1.3))
						p += Vector3(0, cos(a), sin(a)) * gr
					var a2: float = TAU * e[1] / nk
					q.append([p, Vector3(0, cos(a2), sin(a2)) * (-1.0 if wall else 1.0), Vector2(p.x, a2 * 0.25)])
				g.tri(q[0], q[1], q[2], col)
				g.tri(q[0], q[2], q[3], col)
	for e in [0, ns]:       # sawn rims with growth rings
		var nn := Vector3(-1 if e == 0 else 1, 0, 0)
		for k in range(nk):
			for ring in range(3):
				var o := func(kk: float, t: float) -> Vector3:
					return (f.call(float(e), kk, false) as Vector3).lerp(f.call(float(e), kk, true), t)
				g.quad(o.call(float(k), ring / 3.0), o.call(k + 1.0, ring / 3.0), o.call(k + 1.0, (ring + 1) / 3.0), o.call(float(k), (ring + 1) / 3.0), nn,
					_a([Color(0.3, 0.2, 0.12), Color(0.62, 0.46, 0.3), Color(0.5, 0.35, 0.22)][ring], STONE))
	g.tube([Vector3(-0.22, 0.44, 0.06), Vector3(-0.27, 0.56, 0.1), Vector3(-0.34, 0.66, 0.11)], [0.075, 0.055, 0.045], _a(c.darkened(0.1), WOOD_Y), 9)
	# cushions of moss
	for k in range(9):
		var a := -0.5 + 1.0 * fmod(k * 0.618, 1.0)
		var x := -0.1 + 0.55 * fmod(k * 0.381, 1.0)
		g.rock(Vector3(0.09, 0.03, 0.07), Vector3(x, 0.25 + cos(a) * 0.262, sin(a) * 0.262), _a(Color(0.2, 0.42, 0.14).lightened(0.05 * (k % 3)), STONE), k, 0.5, 8, Basis(Vector3.RIGHT, a))
	return [[Vector3(0.35, 0.24, 0), Vector3(-0.35, 0.24, 0), 0.26], [Vector3(0.01, 0.48, 0), Vector3(0.19, 0.48, 0), 0.09], [Vector3(-0.27, 0.5, 0.09), Vector3(-0.34, 0.64, 0.11), 0.05]]

static func _column(g: Pen, c: Color, h: float, capital: bool) -> void:
	var st := _a(c, STONE)
	g.box(Vector3(0.24, 0.035, 0.24), Vector3(0, 0.017, 0), st, 0.006)
	g.lathe([[0.11, 0.035], [0.118, 0.05], [0.11, 0.068], [0.096, 0.075], [0.1, 0.088], [0.092, 0.1]], st, 18)
	var n := 5
	var prof := []
	for k in range(n + 1):
		prof.append([lerpf(0.09, 0.077, float(k) / n), lerpf(0.1, h - (0.09 if capital else 0.0), float(k) / n)])
	g.lathe(prof, st, 48, 1.0, 12, 0.012)
	if capital:
		g.lathe([[0.08, h - 0.09], [0.086, h - 0.08], [0.08, h - 0.07], [0.085, h - 0.06], [0.115, h - 0.035], [0.115, h - 0.03]], st, 18)
		g.box(Vector3(0.25, 0.035, 0.25), Vector3(0, h - 0.015, 0), st, 0.006)
	else:
		g.rock(Vector3(0.082, 0.05, 0.082), Vector3(0, h, 0), st, h * 9.0, 0.6, 10)   # snapped off

static func _ruins(g: Pen, c: Color) -> Array:
	var st := _a(c, STONE)
	for k in range(5):      # cracked paving, two steps
		g.box(Vector3(0.235, 0.05, 0.62), Vector3((k - 2) * 0.242, 0.022 + 0.004 * sin(k * 3.0), 0), _a(c.darkened(0.14 + 0.06 * (k % 2)), STONE), 0.01, Basis(Vector3.UP, 0.015 * sin(k * 5.0)))
		g.box(Vector3(0.21, 0.05, 0.36), Vector3((k - 2) * 0.216, 0.07, -0.1), _a(c.darkened(0.04 * (k % 3)), STONE), 0.01)
	var kp := g.at
	for q in [[-0.45, 0.88, true], [0.0, 0.8, true], [0.45, 0.36, false]]:
		g.at = kp * Transform3D(Basis.IDENTITY, Vector3(q[0], 0.093, -0.1))
		_column(g, c, q[1], q[2])
	# architrave resting on two of the columns, with a carved band and a broken end
	g.at = kp * Transform3D(Basis(Vector3(0, 0, 1), -0.09), Vector3(-0.22, 0.965, -0.1))
	g.box(Vector3(0.7, 0.075, 0.2), Vector3(0, 0.0, 0), st, 0.008)
	g.box(Vector3(0.74, 0.03, 0.25), Vector3(-0.01, 0.052, 0), _a(c.lightened(0.08), STONE), 0.008)
	for k in range(10):
		g.box(Vector3(0.028, 0.045, 0.012), Vector3(-0.31 + k * 0.066, -0.002, 0.103), _a(c.darkened(0.1), STONE), 0.003)
	g.rock(Vector3(0.05, 0.05, 0.1), Vector3(0.36, 0.0, 0), st, 3, 0.6, 9)
	# fallen column drums and rubble
	g.at = kp * Transform3D(Basis.from_euler(Vector3(0, 0.4, PI * 0.5)), Vector3(0.48, 0.17, 0.08))
	for k in range(3):
		var y0 := k * 0.235
		g.lathe([[0, y0], [0.076, y0], [0.082, y0 + 0.008], [0.082, y0 + 0.2], [0.076, y0 + 0.21], [0, y0 + 0.21]], st, 48, 1.0, 12, 0.012)
	g.at = kp
	for k in range(12):
		g.rock(Vector3(0.045, 0.035, 0.04) * (0.7 + 0.5 * fmod(k * 0.618, 1.0)), Vector3(-0.55 + k * 0.1, 0.07 if k % 3 else 0.12, 0.13 + 0.14 * sin(k * 1.9)), _a(c.darkened(0.08 * (k % 3)), STONE), k, 0.5, 7)
	return [[Vector3(-0.43, 0.04, 0), Vector3(0.43, 0.04, 0), 0.17], [Vector3(-0.45, 0.17, -0.1), Vector3(-0.45, 0.89, -0.1), 0.1],
		[Vector3(0, 0.17, -0.1), Vector3(0, 0.8, -0.1), 0.1], [Vector3(0.45, 0.17, -0.1), Vector3(0.45, 0.39, -0.1), 0.09],
		[Vector3(0.45, 0.17, 0.08), Vector3(-0.14, 0.17, 0.33), 0.085], [Vector3(-0.5, 1.0, -0.1), Vector3(0.06, 0.95, -0.1), 0.1]]

static func _rocks(g: Pen, id: String, c: Color) -> Array:
	var out := []
	var lava := id == "lava_rock"
	for q in [[-0.36, 0.17, -0.02, 0.29], [0.33, 0.18, -0.06, 0.32], [0.0, 0.16, 0.2, 0.25], [-0.02, 0.4, -0.05, 0.24], [0.52, 0.09, 0.2, 0.15], [-0.52, 0.08, 0.2, 0.14], [0.05, 0.12, -0.26, 0.22]]:
		var n := out.size()
		var sh := 0.12 * sin(n * 2.1)
		var col := c.lightened(sh) if sh > 0.0 else c.darkened(-sh)
		if lava and n % 3 == 1:
			col = col.lerp(Color(0.42, 0.16, 0.1), 0.6)       # rusty red scoria
		g.rock(Vector3(1.08, 0.85, 0.95) * q[3], Vector3(q[0], q[1], q[2]), _a(col, STONE), n + (3.0 if lava else 31.0), 0.5, 18 if q[3] > 0.2 else 10, Basis(Vector3.UP, n * 1.1))
		out.append([Vector3(q[0], q[1], q[2]), Vector3(q[0], q[1], q[2]), q[3] * 0.9])
	if not lava:        # broken coral branches scattered over the pile
		for k in range(16):
			var a := k * 2.4
			var r := 0.18 + 0.4 * fmod(k * 0.618, 1.0)
			var b := Vector3(sin(a) * r, 0.52 - r * 0.6, cos(a) * r * 0.55)
			var d := Vector3(cos(k * 1.3), 0.25, sin(k * 1.3)).normalized()
			var col := _a(c.lightened(0.05 * (k % 3)), STONE)
			g.tube([b - d * 0.09, b, b + d * 0.1], [0.03, 0.026, 0.017], col, 6)
			g.tube([b, b + (d + Vector3(0, 0.8, 0.4)).normalized() * 0.08], [0.02, 0.012], col, 5)
	return out

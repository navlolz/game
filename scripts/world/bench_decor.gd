class_name BenchDecor
## What makes the workbench somebody's favourite corner: the timber top, a pegboard with tools, a shelf with jars and a radio,
## a desk lamp, coffee, a plant and a string of little lights. Nothing here stands where aquariums or parts go: on the bench
## only the left end and the front right corner are used, on the wall nothing sticks out past z = WALL.
## Everything is drawn into a handful of meshes.

const TOP := JobBench.TOP
const FACE := -0.336             # the front of the pegboard
const WALL := -0.215
const BRASS := Color(0.78, 0.6, 0.28)
const IRON := Color(0.5, 0.52, 0.54)
const OAK := Color(0.7, 0.56, 0.4)

static func build(b: JobBench) -> void:
	var wood := Pen.new()        # timber
	var mat := Pen.new()         # paint, rubber, paper, clay
	var shine := Pen.new()       # enamel and plastic
	var metal := Pen.new()
	var glass := Pen.new()
	_table(wood, mat, metal)
	_wall(b, wood, metal)
	_tools(mat, shine, metal)
	_shelf(wood, mat, shine, metal, glass)
	_left_end(b, mat, shine, metal)
	_under(mat, shine, metal)
	_plant(b, mat, Vector3(0.79, 1.333, -0.275))
	_lights(b, mat)
	var wm := ShaderMaterial.new()
	wm.shader = preload("res://shaders/bench_wood.gdshader")
	wood.commit(b, wm)
	mat.commit(b, Surf.textured(Pen.mat(0.85), 2.4))
	shine.commit(b, Surf.textured(Pen.mat(0.32), 2.4))
	metal.commit(b, Surf.textured(Pen.mat(0.36, 0.75), 2.4))
	glass.commit(b, Mk.clear_mat(Color(0.86, 0.95, 0.94, 0.2))).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _table(w: Pen, m: Pen, s: Pen) -> void:
	for k in range(5):
		w.box(Vector3(1.9, 0.05, 0.1376), Vector3(0, TOP - 0.025, -0.276 + k * 0.138), OAK, 0.003)
	w.box(Vector3(1.84, 0.09, 0.03), Vector3(0, TOP - 0.1, 0.31), OAK.darkened(0.22), 0.004)
	w.box(Vector3(1.76, 0.03, 0.6), Vector3(0, 0.235, 0), OAK.darkened(0.12), 0.004)
	var paint := Color(0.17, 0.21, 0.22)
	for sx: float in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			m.box(Vector3(0.07, TOP - 0.05, 0.07), Vector3(sx * 0.88, (TOP - 0.05) * 0.5, sz * 0.28), paint, 0.006)
			m.box(Vector3(0.1, 0.012, 0.1), Vector3(sx * 0.88, 0.006, sz * 0.28), paint.darkened(0.3), 0.003)
			# the bolts through the apron and the shelf
			for y in [0.235, TOP - 0.1]:
				s.at = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(sx * 0.88, y, sz * 0.315 + (0.01 if sz > 0.0 and y > 0.5 else 0.0)))
				s.lathe([[0.0, 0.006], [0.006, 0.006], [0.0095, 0.002], [0.0095, 0]] if sz > 0.0 else [[0.0095, 0], [0.0095, -0.002], [0.006, -0.006], [0, -0.006]], IRON, 6)
				s.at = Transform3D.IDENTITY
		m.box(Vector3(0.05, 0.05, 0.5), Vector3(sx * 0.88, 0.2, 0), paint, 0.004)

## The pegboard in its frame, between the bench and the jobs board.
static func _wall(b: JobBench, w: Pen, _s: Pen) -> void:
	var p := Pen.new()
	p.box(Vector3(1.76, 0.6, 0.008), Vector3(0, 1.27, FACE - 0.004), Color.WHITE)
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://shaders/hardboard.gdshader")
	p.commit(b, pm)
	for y in [0.965, 1.575]:
		w.box(Vector3(1.82, 0.03, 0.022), Vector3(0, y, FACE + 0.002), OAK.darkened(0.32), 0.003)
	w.box(Vector3(1.82, 0.05, 0.016), Vector3(0, TOP + 0.025, FACE + 0.001), OAK.darkened(0.12), 0.002)      # nothing rolls off the back
	for x in [-0.895, 0.895]:
		w.box(Vector3(0.03, 0.58, 0.022), Vector3(x, 1.27, FACE + 0.002), OAK.darkened(0.32), 0.003)

## A steel hook in the board, with its little upturned tip.
static func _hook(s: Pen, x: float, y: float, reach := 0.026) -> void:
	s.tube([Vector3(x, y, FACE), Vector3(x, y - 0.001, FACE + reach), Vector3(x, y + 0.009, FACE + reach + 0.004)], [0.0018, 0.0018, 0.0014], IRON, 6)

static func _tools(m: Pen, h: Pen, s: Pen) -> void:
	var z := FACE + 0.014
	# screwdrivers, biggest to smallest, in a drilled rail
	h.box(Vector3(0.23, 0.016, 0.034), Vector3(-0.5, 1.47, FACE + 0.018), Color(0.13, 0.14, 0.15), 0.003)
	for k in range(5):
		var x := -0.592 + k * 0.046
		var q := 1.0 - k * 0.11
		var col: Color = [Color(0.78, 0.13, 0.1), Color(0.9, 0.62, 0.1), Color(0.12, 0.38, 0.62), Color(0.16, 0.5, 0.3), Color(0.78, 0.13, 0.1)][k]
		h.at = Transform3D(Basis.IDENTITY, Vector3(x, 1.476, FACE + 0.02))
		h.lathe([[0.004, 0], [0.0085 * q, 0.004], [0.0115 * q, 0.02 * q], [0.0095 * q, 0.036 * q], [0.0125 * q, 0.06 * q], [0.0115 * q, 0.08 * q], [0.006 * q, 0.088 * q], [0, 0.089 * q]], col, 12)
		h.at = Transform3D.IDENTITY
		s.tube([Vector3(x, 1.478, FACE + 0.02), Vector3(x, 1.372 + k * 0.012, FACE + 0.02), Vector3(x, 1.364 + k * 0.012, FACE + 0.02)], [0.0032 * q, 0.0032 * q, 0.0016], Color(0.72, 0.74, 0.76), 8)
	# pliers and side cutters
	for k in range(2):
		var o := Vector3(-0.3 + k * 0.085, 1.485, z)
		_hook(s, o.x, o.y - 0.012)
		var grip: Color = [Color(0.72, 0.12, 0.1), Color(0.1, 0.32, 0.58)][k]
		for sx: float in [-1.0, 1.0]:
			s.tube([o + Vector3(sx * 0.0015, 0.05 - k * 0.018, 0), o + Vector3(sx * 0.007, 0.02, 0), o + Vector3(sx * 0.006, 0.0, 0), o + Vector3(sx * 0.009, -0.012, 0)], [0.0022, 0.0065, 0.008, 0.005], Color(0.56, 0.58, 0.6), 8)
			h.tube([o + Vector3(sx * 0.009, -0.01, 0), o + Vector3(sx * 0.019, -0.04, 0), o + Vector3(sx * 0.02, -0.075, 0), o + Vector3(sx * 0.014, -0.105, 0)], [0.0052, 0.0066, 0.0066, 0.0048], grip, 8)
		s.at = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), o + Vector3(0, 0, 0.006))
		s.lathe([[0.0, 0.004], [0.006, 0.0035], [0.007, 0]], Color(0.4, 0.42, 0.44), 12)
		s.at = Transform3D.IDENTITY
	# an adjustable wrench hanging from the hole in its handle
	var wr := Vector3(-0.1, 1.5, z)
	_hook(s, wr.x, wr.y)
	s.box(Vector3(0.016, 0.13, 0.007), wr + Vector3(0, -0.07, 0), Color(0.62, 0.64, 0.66), 0.002)
	s.box(Vector3(0.024, 0.026, 0.007), wr + Vector3(0, 0.0, 0), Color(0.62, 0.64, 0.66), 0.003)
	s.box(Vector3(0.036, 0.032, 0.012), wr + Vector3(0.002, -0.146, 0), Color(0.62, 0.64, 0.66), 0.003, Basis(Vector3.BACK, 0.3))
	s.box(Vector3(0.012, 0.032, 0.011), wr + Vector3(-0.017, -0.17, 0), Color(0.62, 0.64, 0.66), 0.002, Basis(Vector3.BACK, 0.3))
	s.box(Vector3(0.012, 0.026, 0.011), wr + Vector3(0.013, -0.176, 0), Color(0.55, 0.57, 0.6), 0.002, Basis(Vector3.BACK, 0.3))
	# scissors
	var sc := Vector3(-0.79, 1.44, z - 0.004)
	_hook(s, sc.x - 0.018, sc.y + 0.045)
	for sx: float in [-1.0, 1.0]:
		var ring := []
		for k in range(13):
			var a := k * TAU / 12.0
			ring.append(sc + Vector3(sx * 0.018 + cos(a) * 0.0145, 0.028 + sin(a) * 0.019, sx * 0.001))
		h.tube(ring, 0.0036, Color(0.85, 0.35, 0.08), 7)
		s.tube([sc + Vector3(sx * 0.009, 0.012, sx * 0.0014), sc + Vector3(sx * 0.001, -0.02, sx * 0.0014), sc + Vector3(-sx * 0.005, -0.09, sx * 0.0014)], [0.0042, 0.0055, 0.0008], Color(0.74, 0.76, 0.78), 6)
	# a coil of clear green air hose
	var co := Vector3(-0.72, 1.17, FACE + 0.016)
	_hook(s, co.x, co.y + 0.078, 0.03)
	var loop := []
	for k in range(101):
		var a := k * TAU / 20.0
		var r := 0.076 + 0.007 * sin(k * 0.9) + 0.003 * cos(k * 2.3)
		loop.append(co + Vector3(cos(a) * r, sin(a) * r * 1.04, 0.009 * sin(k * 0.55)))
	h.tube(loop, 0.0032, Color(0.45, 0.72, 0.6), 7)
	m.box(Vector3(0.008, 0.02, 0.026), co + Vector3(0.078, 0.0, 0.0), Color(0.1, 0.1, 0.1), 0.002)
	# a net for shrimp and fry: wire frame with a green bag
	var ne := Vector3(-0.5, 1.115, z)
	_hook(s, ne.x, ne.y + 0.19)
	s.tube([ne + Vector3(0, 0.2, 0), ne + Vector3(0, 0.045, 0)], 0.0024, Color(0.7, 0.72, 0.74), 7)
	h.tube([ne + Vector3(0, 0.2, 0), ne + Vector3(0, 0.12, 0)], 0.0046, Color(0.1, 0.42, 0.3), 8)
	s.tube([ne + Vector3(-0.048, 0.045, 0), ne + Vector3(0.048, 0.045, 0), ne + Vector3(0.048, -0.03, 0), ne + Vector3(-0.048, -0.03, 0), ne + Vector3(-0.048, 0.045, 0)], 0.0018, Color(0.7, 0.72, 0.74), 6)
	for k in range(9):
		var t := (k + 1) / 10.0
		m.tube([ne + Vector3(-0.048 + 0.096 * t, 0.045, 0), ne + Vector3(-0.04 + 0.08 * t, 0.0, 0.017), ne + Vector3(-0.048 + 0.096 * t, -0.03, 0)], 0.0005, Color(0.2, 0.55, 0.4), 4)
		m.tube([ne + Vector3(-0.048, 0.045 - 0.075 * t, 0), ne + Vector3(0, 0.045 - 0.075 * t, 0.017 * sin(t * PI)), ne + Vector3(0.048, 0.045 - 0.075 * t, 0)], 0.0005, Color(0.2, 0.55, 0.4), 4)
	# bottle brush and an old toothbrush
	var br := Vector3(-0.325, 1.1, z)
	_hook(s, br.x, br.y + 0.205)
	s.tube([br + Vector3(0, 0.2, 0), br + Vector3(0, -0.01, 0)], 0.0014, Color(0.75, 0.77, 0.78), 6)
	for k in range(70):
		var a := k * 2.399
		var d := Vector3(cos(a), 0, sin(a) * 0.75)
		m.tube([br + Vector3(0, -0.005 + k * 0.0011, 0), br + Vector3(0, -0.005 + k * 0.0011, 0) + d * 0.0145], 0.0006, Color(0.92, 0.92, 0.88) if k % 5 else Color(0.2, 0.5, 0.7), 3)
	var tb := Vector3(-0.235, 1.115, z)
	_hook(s, tb.x, tb.y + 0.17)
	h.tube([tb + Vector3(0, 0.175, 0), tb + Vector3(0.001, 0.1, 0.001), tb + Vector3(0, 0.03, 0), tb + Vector3(0, -0.005, 0)], [0.005, 0.0055, 0.0028, 0.0045], Color(0.15, 0.6, 0.66), 8)
	m.box(Vector3(0.009, 0.026, 0.01), tb + Vector3(0, 0.006, 0.008), Color(0.93, 0.92, 0.86), 0.001)
	# spray bottle hung by its trigger
	var sp := Vector3(-0.08, 1.12, FACE + 0.036)
	_hook(s, sp.x, sp.y + 0.168, 0.034)
	h.at = Transform3D(Basis.IDENTITY, sp)
	h.lathe([[0, 0], [0.027, 0], [0.03, 0.006], [0.03, 0.085], [0.022, 0.108], [0.011, 0.12], [0.011, 0.128]], Color(0.72, 0.86, 0.9), 20)
	h.lathe([[0.0302, 0.02], [0.0304, 0.022], [0.0304, 0.07], [0.0302, 0.072]], Color(0.93, 0.9, 0.78), 20)
	h.at = Transform3D.IDENTITY
	h.box(Vector3(0.022, 0.018, 0.026), sp + Vector3(0, 0.135, 0), Color(0.85, 0.2, 0.12), 0.003)
	h.box(Vector3(0.056, 0.022, 0.018), sp + Vector3(-0.01, 0.154, 0), Color(0.85, 0.2, 0.12), 0.004)
	h.box(Vector3(0.007, 0.034, 0.01), sp + Vector3(-0.026, 0.13, 0), Color(0.93, 0.93, 0.9), 0.002, Basis(Vector3.BACK, 0.3))
	# paper pinned up: a note, a list and a photo of somebody's aquarium
	m.box(Vector3(0.064, 0.064, 0.001), Vector3(0.04, 1.51, FACE + 0.002), Color(0.96, 0.86, 0.42), 0.0, Basis(Vector3.BACK, 0.07))
	m.box(Vector3(0.09, 0.075, 0.001), Vector3(0.045, 1.415, FACE + 0.002), Color(0.95, 0.94, 0.9), 0.0, Basis(Vector3.BACK, -0.05))
	h.box(Vector3(0.076, 0.052, 0.001), Vector3(0.0455, 1.421, FACE + 0.0026), Color(0.1, 0.36, 0.5), 0.0, Basis(Vector3.BACK, -0.05))
	h.rock(Vector3(0.012, 0.006, 0.0008), Vector3(0.04, 1.424, FACE + 0.0034), Color(0.95, 0.5, 0.12), 1.0, 0.0, 10)
	for l in range(4):
		m.tube([Vector3(0.018, 1.527 - l * 0.011, FACE + 0.0028), Vector3(0.05 + 0.012 * sin(l * 2.0), 1.5285 - l * 0.011, FACE + 0.0028)], 0.0005, Color(0.2, 0.22, 0.4), 4)
	for q in [Vector3(0.042, 1.535, 0), Vector3(0.047, 1.447, 0)]:
		h.rock(Vector3(0.005, 0.005, 0.004), q + Vector3(0, 0, FACE + 0.005), Color(0.8, 0.12, 0.1), 2.0, 0.0, 10)

## A shelf on brackets: jars of small parts, a radio. Under it a rack of little drawers.
static func _shelf(w: Pen, m: Pen, h: Pen, s: Pen, g: Pen) -> void:
	var y := 1.325
	w.box(Vector3(0.74, 0.016, 0.115), Vector3(0.5, y, FACE + 0.0585), OAK.lightened(0.06), 0.003)
	for x in [0.17, 0.83]:
		s.box(Vector3(0.016, 0.075, 0.003), Vector3(x, y - 0.045, FACE + 0.002), Color(0.14, 0.14, 0.15))
		s.box(Vector3(0.016, 0.003, 0.09), Vector3(x, y - 0.0095, FACE + 0.046), Color(0.14, 0.14, 0.15))
		s.tube([Vector3(x, y - 0.075, FACE + 0.003), Vector3(x, y - 0.035, FACE + 0.026), Vector3(x, y - 0.011, FACE + 0.08)], 0.0028, Color(0.14, 0.14, 0.15), 6)
	var up := y + 0.008
	# four jam jars: screws, red impellers, ceramic rings, blue sponge
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in range(4):
		var o := Vector3(0.185 + k * 0.078, up, FACE + 0.05 + 0.007 * (k % 2))
		g.at = Transform3D(Basis.IDENTITY, o)
		g.lathe([[0, 0.001], [0.028, 0.001], [0.0305, 0.006], [0.0305, 0.068], [0.026, 0.078], [0.026, 0.084]], Color.WHITE, 22)
		g.at = Transform3D.IDENTITY
		h.at = Transform3D(Basis.IDENTITY, o + Vector3(0, 0.082, 0))
		h.lathe([[0.0, 0.0135], [0.026, 0.0135], [0.0285, 0.011], [0.0285, 0]], [Color(0.75, 0.14, 0.1), Color(0.86, 0.84, 0.76), Color(0.2, 0.42, 0.32), Color(0.86, 0.66, 0.2)][k], 22, 1.0, 22, 0.03)
		h.at = Transform3D.IDENTITY
		m.box(Vector3(0.03, 0.02, 0.0006), o + Vector3(0, 0.04, 0.0312), Color(0.94, 0.9, 0.78), 0.0)
		m.tube([o + Vector3(-0.009, 0.04, 0.0319), o + Vector3(0.0, 0.043, 0.0319), o + Vector3(0.009, 0.039, 0.0319)], 0.0006, Color(0.2, 0.2, 0.25), 4)
		for i in range([46, 13, 26, 16][k]):
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf()) * 0.021
			var p := o + Vector3(cos(a) * r, 0.007 + rng.randf() * 0.045, sin(a) * r)
			var turn := Basis.from_euler(Vector3(rng.randf(), rng.randf(), rng.randf()) * 6.0)
			match k:
				0: s.tube([p, p + turn * Vector3(0, 0.009, 0)], [0.0034, 0.0012], Color(0.72, 0.66, 0.5) if i % 3 else IRON, 6)
				1: h.box(Vector3(0.013, 0.009, 0.004), p, Color(0.78, 0.14, 0.1), 0.001, turn)
				2: m.tube([p, p + turn * Vector3(0, 0.009, 0)], 0.0045, Color(0.9, 0.87, 0.8), 8)
				3: m.box(Vector3(0.014, 0.012, 0.013), p, Color(0.14, 0.38, 0.7), 0.002, turn)
	# the radio
	var ra := Vector3(0.625, up, FACE + 0.052)
	h.box(Vector3(0.17, 0.098, 0.058), ra + Vector3(0, 0.052, 0), Color(0.42, 0.2, 0.1), 0.009)
	m.box(Vector3(0.082, 0.072, 0.003), ra + Vector3(-0.036, 0.053, 0.0295), Color(0.74, 0.64, 0.46), 0.002)
	for i in range(9):
		m.box(Vector3(0.08, 0.0022, 0.0018), ra + Vector3(-0.036, 0.0225 + i * 0.0076, 0.0314), Color(0.5, 0.4, 0.26))
	h.box(Vector3(0.06, 0.03, 0.003), ra + Vector3(0.042, 0.071, 0.0295), Color(0.95, 0.86, 0.6), 0.002)
	for i in range(11):
		m.box(Vector3(0.0008, 0.006 if i % 5 else 0.011, 0.001), ra + Vector3(0.018 + i * 0.0048, 0.073, 0.0313), Color(0.2, 0.14, 0.1))
	h.box(Vector3(0.0014, 0.024, 0.0014), ra + Vector3(0.0375, 0.071, 0.0316), Color(0.85, 0.15, 0.08))
	for x in [0.024, 0.06]:
		s.at = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), ra + Vector3(x, 0.031, 0.029))
		s.lathe([[0, 0.012], [0.008, 0.012], [0.0098, 0.01], [0.0102, 0]], BRASS, 20, 1.0, 20, 0.05)
		s.at = Transform3D.IDENTITY
	s.tube([ra + Vector3(0.07, 0.1, -0.018), ra + Vector3(-0.03, 0.2, -0.02)], [0.0018, 0.0009], Color(0.8, 0.82, 0.84), 6)
	# drawers, a different little thing in each
	var dr := Vector3(0.5, 1.185, FACE + 0.042)
	h.box(Vector3(0.52, 0.152, 0.004), dr + Vector3(0, 0, -0.038), Color(0.12, 0.2, 0.24))
	for i in range(4):
		h.box(Vector3(0.52, 0.004, 0.084), dr + Vector3(0, -0.075 + i * 0.05, 0.002), Color(0.12, 0.2, 0.24))
	for i in range(8):
		h.box(Vector3(0.004, 0.152, 0.084), dr + Vector3(-0.258 + i * 0.0737, 0, 0.002), Color(0.12, 0.2, 0.24))
	for r in range(3):
		for c in range(7):
			var o := dr + Vector3(-0.2212 + c * 0.0737, -0.05 + r * 0.05, 0.0)
			var tint: Color = [Color(0.72, 0.68, 0.55), Color(0.75, 0.2, 0.14), Color(0.2, 0.45, 0.65), Color(0.9, 0.88, 0.8), Color(0.25, 0.27, 0.28), Color(0.85, 0.62, 0.2), Color(0.3, 0.55, 0.4)][(c * 3 + r * 2) % 7]
			m.box(Vector3(0.062, 0.016 + 0.012 * absf(sin(c * 2.0 + r)), 0.05), o + Vector3(0, -0.01, 0.0), tint, 0.005)
			g.box(Vector3(0.067, 0.043, 0.0025), o + Vector3(0, 0, 0.041), Color.WHITE)
			h.box(Vector3(0.022, 0.006, 0.008), o + Vector3(0, -0.004, 0.046), Color(0.86, 0.9, 0.9), 0.0015)
			m.box(Vector3(0.036, 0.009, 0.0006), o + Vector3(0, 0.0125, 0.0427), Color(0.95, 0.93, 0.85))

## The left end: lamp, pens, tape, and coffee on a coaster. At the front right a folded cloth.
static func _left_end(b: JobBench, m: Pen, h: Pen, s: Pen) -> void:
	h.at = Transform3D(Basis.IDENTITY, Vector3(-0.72, TOP, -0.215))
	h.lathe([[0, 0.006], [0.032, 0.006], [0.036, 0.1], [0.042, 0.1], [0.04, 0], [0.034, 0]], Color(0.14, 0.36, 0.42), 24)
	for k in range(5):
		var a := k * 1.35
		h.tube([Vector3(sin(a) * 0.012, 0.01, cos(a) * 0.012), Vector3(sin(a) * 0.031, 0.15 + 0.01 * (k % 3), cos(a) * 0.031)], 0.0038, [Color(0.8, 0.15, 0.12), Color(0.1, 0.25, 0.7), Color(0.95, 0.75, 0.15), Color(0.1, 0.1, 0.1), Color(0.2, 0.55, 0.3)][k], 6)
	h.at = Transform3D(Basis.IDENTITY, Vector3(-0.745, TOP, 0.26))
	h.lathe([[0.03, 0], [0.05, 0], [0.05, 0.024], [0.03, 0.024], [0.03, 0]], Color(0.72, 0.56, 0.32), 28)
	m.at = h.at
	m.lathe([[0.027, 0], [0.0302, 0], [0.0302, 0.0243], [0.027, 0.0243], [0.027, 0]], Color(0.82, 0.76, 0.62), 24)
	# coaster and mug
	var mug := Vector3(-0.855, TOP, 0.13)
	m.at = Transform3D(Basis.IDENTITY, mug)
	m.lathe([[0, 0.005], [0.05, 0.005], [0.052, 0.003], [0.052, 0]], Color(0.62, 0.44, 0.26), 28)
	h.at = Transform3D(Basis.IDENTITY, mug + Vector3(0, 0.005, 0))
	h.lathe([[0, 0.078], [0.0355, 0.078]], Color(0.16, 0.075, 0.03), 28)
	var glaze := Color(0.16, 0.42, 0.44)
	h.lathe([[0.0355, 0.01], [0.0355, 0.092], [0.0375, 0.095], [0.04, 0.092], [0.0405, 0.03], [0.036, 0.004], [0.03, 0]], glaze, 32, 1.0, 0, 0.0, [glaze, Color(0.93, 0.9, 0.82), Color(0.93, 0.9, 0.82), Color(0.93, 0.9, 0.82), glaze, glaze.darkened(0.15), Color(0.7, 0.6, 0.48)])
	h.tube([Vector3(-0.038, 0.076, 0), Vector3(-0.058, 0.074, 0), Vector3(-0.067, 0.055, 0), Vector3(-0.06, 0.034, 0), Vector3(-0.038, 0.027, 0)], [0.006, 0.0056, 0.0056, 0.0056, 0.006], glaze, 10)
	h.at = Transform3D.IDENTITY
	m.at = Transform3D.IDENTITY
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.17)
	q.center_offset = Vector3(0, 0.085, 0)
	var sm := ShaderMaterial.new()
	sm.shader = preload("res://shaders/steam.gdshader")
	var st := Mk._mi(q, sm, mug + Vector3(0, 0.082, 0), b)
	st.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	st.visibility_range_end = 5.0
	# a folded cloth
	for k in range(3):
		m.box(Vector3(0.096 - k * 0.004, 0.006, 0.11 - k * 0.005), Vector3(0.888, TOP + 0.003 + k * 0.006, 0.272), [Color(0.72, 0.3, 0.2), Color(0.78, 0.36, 0.25), Color(0.74, 0.32, 0.22)][k], 0.0028, Basis(Vector3.UP, 0.05 * k - 0.04))
	for k in range(3):
		m.box(Vector3(0.09, 0.0004, 0.004), Vector3(0.888, TOP + 0.0182, 0.243 + k * 0.03), Color(0.93, 0.88, 0.76), 0.0, Basis(Vector3.UP, 0.06))
	# the lamp: a heavy foot, two sprung arms and an enamel shade
	var red := Color(0.7, 0.16, 0.1)
	var foot := Vector3(-0.855, TOP, -0.262)
	h.at = Transform3D(Basis.IDENTITY, foot)
	h.lathe([[0, 0.026], [0.014, 0.026], [0.02, 0.021], [0.062, 0.015], [0.07, 0.009], [0.07, 0]], red, 32)
	h.at = Transform3D.IDENTITY
	var a0 := foot + Vector3(0, 0.03, 0)
	var a1 := Vector3(-0.835, 1.255, -0.268)
	var a2 := Vector3(-0.655, 1.545, -0.17)
	for d in [-0.007, 0.007]:
		s.tube([a0 + Vector3(d, 0, 0), a1 + Vector3(d, 0, 0)], 0.0034, Color(0.8, 0.81, 0.82), 8)
		s.tube([a1 + Vector3(d, 0, d), a2 + Vector3(d, 0, d)], 0.0034, Color(0.8, 0.81, 0.82), 8)
	for pair in [[a0, a1], [a1, a2]]:          # the springs
		var spring := []
		var dir: Vector3 = (pair[1] - pair[0]).normalized()
		var sx := dir.cross(Vector3.BACK).normalized()
		var sy := dir.cross(sx)
		for k in range(97):
			var t := k / 96.0
			spring.append(pair[0].lerp(pair[1], 0.08 + 0.3 * t) + (sx * cos(t * TAU * 12.0) + sy * sin(t * TAU * 12.0)) * 0.0055 + sy * 0.013)
		s.tube(spring, 0.001, Color(0.62, 0.64, 0.66), 4)
	for j in [a0, a1, a2]:
		s.at = Transform3D(Basis(Vector3.BACK, PI * 0.5), j + Vector3(0.012, 0, 0))
		s.lathe([[0, 0], [0.009, 0], [0.011, 0.003], [0.011, 0.021], [0.009, 0.024], [0, 0.024]], Color(0.24, 0.24, 0.25), 14)
	s.at = Transform3D.IDENTITY
	var aim := (Vector3(0.08, TOP, 0.03) - a2).normalized()
	var by := -aim
	var bx := by.cross(Vector3.BACK).normalized()
	h.at = Transform3D(Basis(bx, by, bx.cross(by)), a2 + aim * 0.02)
	h.lathe([[0.0, 0.03], [0.012, 0.03], [0.021, 0.022], [0.023, -0.012], [0.034, -0.03], [0.058, -0.068], [0.063, -0.088], [0.0655, -0.09]], red, 32)
	h.lathe([[0.0655, -0.09], [0.061, -0.088], [0.055, -0.068], [0.031, -0.03], [0.0, -0.02]], Color(0.95, 0.93, 0.88), 32)
	h.at = Transform3D.IDENTITY
	Mk.sphere(b, 0.021, Mk.lit_mat(Color(1.0, 0.84, 0.56), 3.0), a2 + aim * 0.085, Vector3.ONE, 14).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	h.tube([foot + Vector3(-0.03, 0.008, -0.05), foot + Vector3(-0.05, 0.004, -0.075), foot + Vector3(-0.052, -0.1, -0.083), foot + Vector3(-0.05, -0.6, -0.08)], 0.003, Color(0.1, 0.1, 0.1), 6)
	b.lamp = SpotLight3D.new()
	b.lamp.light_color = Color(1.0, 0.8, 0.55)
	b.lamp.light_energy = 1.5
	b.lamp.spot_range = 1.9
	b.lamp.spot_angle = 56.0
	b.lamp.spot_angle_attenuation = 0.8
	b.lamp.spot_attenuation = 0.8
	b.add_child(b.lamp)
	b.lamp.transform = Transform3D(Basis.looking_at(aim, Vector3.UP), a2 + aim * 0.05)

## On the shelf underneath: a bucket with its handle, and a lidded box.
static func _under(m: Pen, h: Pen, s: Pen) -> void:
	h.at = Transform3D(Basis.IDENTITY, Vector3(-0.69, 0.25, 0.02))
	h.lathe([[0, 0], [0.11, 0], [0.135, 0.25], [0.145, 0.255], [0.145, 0.27], [0.128, 0.27], [0.105, 0.02], [0, 0.02]], Color(0.85, 0.42, 0.12), 28)
	var bail := []
	for k in range(13):
		var a := PI * k / 12.0
		bail.append(Vector3(-0.69 + cos(a) * 0.147, 0.505 - sin(a) * 0.05, 0.02 + sin(a) * 0.147))
	s.tube(bail, 0.0026, IRON, 6)
	m.at = Transform3D(Basis(Vector3.RIGHT, 0.12), Vector3(-0.69, 0.5, 0.02))      # a sponge and a rag in it
	m.box(Vector3(0.1, 0.035, 0.07), Vector3(-0.03, 0.0, -0.02), Color(0.9, 0.78, 0.25), 0.006, Basis(Vector3.UP, 0.5))
	m.box(Vector3(0.11, 0.02, 0.1), Vector3(0.03, -0.02, 0.035), Color(0.3, 0.5, 0.62), 0.008, Basis(Vector3.UP, -0.3))
	m.at = Transform3D.IDENTITY
	h.at = Transform3D(Basis(Vector3.UP, 0.06), Vector3(0.66, 0.25, 0))
	h.box(Vector3(0.3, 0.215, 0.34), Vector3(0, 0.1075, 0), Color(0.12, 0.38, 0.42), 0.01)
	h.box(Vector3(0.32, 0.026, 0.36), Vector3(0, 0.226, 0), Color(0.08, 0.28, 0.32), 0.008)
	for z in [-0.1, 0.0, 0.1]:
		h.box(Vector3(0.004, 0.16, 0.012), Vector3(-0.151, 0.1, z), Color(0.1, 0.33, 0.37), 0.001)
	h.box(Vector3(0.07, 0.035, 0.012), Vector3(0, 0.205, 0.178), Color(0.86, 0.66, 0.2), 0.003)
	h.at = Transform3D.IDENTITY
	m.at = Transform3D(Basis(Vector3.UP, 0.06), Vector3(0.66, 0.25, 0))
	m.box(Vector3(0.13, 0.06, 0.001), Vector3(0, 0.09, 0.1705), Color(0.93, 0.9, 0.8))
	m.at = Transform3D.IDENTITY

## Golden pothos in a clay pot, its vines hanging over the edge of the shelf.
static func _plant(b: JobBench, m: Pen, o: Vector3) -> void:
	m.at = Transform3D(Basis.IDENTITY, o)
	var clay := Color(0.72, 0.36, 0.2)
	m.lathe([[0, 0], [0.028, 0], [0.036, 0.05], [0.041, 0.05], [0.0425, 0.066], [0.037, 0.066], [0.036, 0.056], [0, 0.056]], clay, 28, 1.0, 0, 0.0, [clay, clay, clay, clay, clay.lightened(0.1), clay, Color(0.13, 0.08, 0.05), Color(0.13, 0.08, 0.05)])
	m.at = Transform3D.IDENTITY
	var lv := Pen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var base := o + Vector3(0, 0.058, 0)
	for k in range(9):         # upright ones in the pot
		var a := k * 2.4
		var tip := base + Vector3(cos(a) * 0.045, 0.03 + 0.035 * rng.randf(), sin(a) * 0.028 + 0.004)
		lv.tube([base, base.lerp(tip, 0.6) + Vector3(0, 0.012, 0), tip], 0.0011, Color(0.32, 0.5, 0.18), 5)
		_leaf(lv, tip, Vector3(cos(a), 0.15, sin(a) * 0.6 + 0.25), 0.036 + 0.01 * rng.randf(), rng)
	for vine in [[Vector3(-0.045, -0.01, 0.052), 0.2, -0.05], [Vector3(0.012, -0.01, 0.058), 0.27, 0.02], [Vector3(0.05, -0.01, 0.045), 0.15, 0.03]]:
		var pts := [base, base + Vector3(vine[0].x * 0.7, 0.03, vine[0].z * 0.75), base + vine[0]]
		var n := int(vine[1] / 0.03)
		for i in range(1, n + 1):
			var t := float(i) / n
			pts.append(base + vine[0] + Vector3(vine[2] * t + 0.007 * sin(i * 1.9), -vine[1] * t - 0.02, -0.012 * t + 0.004 * cos(i * 1.4)))
		lv.tube(pts, 0.0012, Color(0.36, 0.52, 0.2), 5)
		for i in range(2, pts.size()):
			var side := 1.0 if i % 2 else -1.0
			_leaf(lv, pts[i], Vector3(side * 0.8, -0.5, 0.55), lerpf(0.036, 0.022, float(i) / pts.size()), rng)
	lv.commit(b, Pen.mat(0.42, 0.0, true))

## A heart-shaped leaf, folded a little along its middle, with splashes of yellow.
static func _leaf(g: Pen, at: Vector3, dir: Vector3, l: float, rng: RandomNumberGenerator) -> void:
	dir = dir.normalized()
	var side := dir.cross(Vector3(0, 0.35, 1.0).normalized()).normalized()
	var up := side.cross(dir).normalized()
	if up.z < 0.0:
		up = -up
	var green := Color(0.16, 0.4, 0.12).lerp(Color(0.32, 0.55, 0.16), rng.randf())
	var gold := green.lerp(Color(0.78, 0.8, 0.3), 0.35 + 0.4 * rng.randf())
	const OUT := [[-0.1, 0.24], [0.0, 0.4], [0.2, 0.46], [0.45, 0.38], [0.7, 0.22], [0.9, 0.08], [1.0, 0.0]]
	for sx: float in [-1.0, 1.0]:
		var was := at
		for i in range(OUT.size()):
			var x: float = OUT[i][0]
			var y: float = OUT[i][1]
			var p: Vector3 = at + (dir * x + side * sx * y * 0.92 + up * (y * 0.28 - x * x * 0.18)) * l
			var mid0: Vector3 = at + (dir * maxf(float(OUT[maxi(i - 1, 0)][0]), 0.0) - up * pow(maxf(float(OUT[maxi(i - 1, 0)][0]), 0.0), 2.0) * 0.18) * l
			var mid1: Vector3 = at + (dir * maxf(x, 0.0) - up * maxf(x, 0.0) * maxf(x, 0.0) * 0.18) * l
			var nn := (up - side * sx * 0.3).normalized()
			var col := gold if (i * 3 + int(sx)) % 4 == 0 else green
			g.tri([mid0, nn], [was, nn], [p, nn], col)
			if i < OUT.size() - 1:
				g.tri([mid0, nn], [p, nn], [mid1, nn], col.darkened(0.08))
			was = p

## Little warm lights along the top of the pegboard.
static func _lights(b: JobBench, m: Pen) -> void:
	var pts := []
	var bulbs := Pen.new()
	for k in range(61):
		var t := k / 60.0
		var sag := absf(sin(t * PI * 4.0))
		pts.append(Vector3(-0.88 + 1.76 * t, 1.578 - 0.03 * sag, FACE + 0.02 + 0.006 * sag))
		if k % 5 == 2:
			var p: Vector3 = pts[-1]
			m.tube([p + Vector3(0, 0.001, 0), p + Vector3(0, -0.009, 0.001)], 0.0032, Color(0.08, 0.1, 0.08), 7)
			bulbs.rock(Vector3(0.0062, 0.0088, 0.0062), p + Vector3(0, -0.0165, 0.001), Color.WHITE, 1.0, 0.0, 10)
	m.tube(pts, 0.0013, Color(0.08, 0.1, 0.08), 5)
	bulbs.commit(b, Mk.lit_mat(Color(1.0, 0.74, 0.38), 3.2)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.glow = OmniLight3D.new()
	b.glow.light_color = Color(1.0, 0.68, 0.36)
	b.glow.light_energy = 0.45
	b.glow.omni_range = 1.1
	b.glow.position = Vector3(0.1, 1.5, -0.1)
	b.add_child(b.glow)

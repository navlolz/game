class_name StandBuild
## The cabinet under an aquarium, built like real ones: a face frame of posts and rails, panelled doors with knobs, a
## moulding round the top and a dark plinth. Walnut for fresh water, dark stained oak for salt water. The price board is
## slate in a wooden frame. Everything of wood is one mesh, so a cabinet is three draws.

const BOARD_Y := 0.565          # middle of the price board, and how far its face stands out from the cabinet
const BOARD_OUT := 0.013
const BOARD_H := 0.27
const PLINTH := 0.07
static var _mats := {}

static func wood(salt: bool) -> ShaderMaterial:
	if not _mats.has(salt):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/cabinet.gdshader")
		m.set_shader_parameter("photo", preload("res://assets/surf/oak_c.webp") if salt else preload("res://assets/surf/walnut_c.webp"))
		m.set_shader_parameter("detail", preload("res://assets/surf/oak_d.webp") if salt else preload("res://assets/surf/walnut_d.webp"))
		m.set_shader_parameter("stain", Vector3(0.26, 0.205, 0.145) if salt else Vector3(0.80, 0.68, 0.60))
		_mats[salt] = m
	return _mats[salt]

static func make(parent: Node3D, w: float, h: float, d: float, salt: bool) -> void:
	var g := Pen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(w * 1000.0) + int(d * 100.0)
	# a board: every one cut from another place
	var board := func(size: Vector3, pos: Vector3, lying: bool, bevel := 0.002, light := 0.5) -> void:
		g.box(size, pos, Color(clampf(light + rng.randf_range(-0.14, 0.14), 0.0, 1.0), rng.randf(), rng.randf(), 0.0 if lying else 1.0), bevel)
	var fz := d * 0.5
	var top := h - 0.03
	var tall := top - PLINTH
	var mid := PLINTH + tall * 0.5
	# carcass: back and sides, a frame in front of it
	board.call(Vector3(w - 0.03, tall, d - 0.036), Vector3(0, mid, -0.016), false, 0.0, 0.22)
	for s in [-1.0, 1.0]:
		board.call(Vector3(0.018, tall, d - 0.022), Vector3(s * (w * 0.5 - 0.009), mid, -0.011), false, 0.001)
	var post := 0.05
	for s in [-1.0, 1.0]:
		board.call(Vector3(post, tall, 0.022), Vector3(s * (w - post) * 0.5, mid, fz - 0.011), false)
	var low := 0.045          # rails between the posts
	var cut := BOARD_Y - BOARD_H * 0.5 - 0.035
	board.call(Vector3(w - post * 2.0, low, 0.022), Vector3(0, PLINTH + low * 0.5, fz - 0.011), true)
	board.call(Vector3(w - post * 2.0, top - cut, 0.022), Vector3(0, (top + cut) * 0.5, fz - 0.011), true)
	# top: a moulding in two steps the aquarium stands on
	board.call(Vector3(w + 0.016, 0.014, d + 0.016), Vector3(0, top + 0.006, 0), true, 0.005, 0.55)
	board.call(Vector3(w + 0.030, 0.018, d + 0.030), Vector3(0, top + 0.021, 0), true, 0.006, 0.62)
	# base moulding
	board.call(Vector3(w + 0.012, 0.024, d + 0.012), Vector3(0, PLINTH + 0.006, 0), true, 0.006, 0.45)
	# doors
	var room := w - post * 2.0
	var n := maxi(1, int(round(room / 0.42)))
	if n > 1 and n % 2 == 1:
		n += 1
	var dw := room / n
	var y0 := PLINTH + low
	var dh := cut - y0
	var hw := Pen.new()          # knobs and hinges
	var brass := Color(0.20, 0.17, 0.14) if salt else Color(0.62, 0.47, 0.24)
	for i in range(n):
		var x := -room * 0.5 + dw * (i + 0.5)
		var a := dw - 0.005
		var b := dh - 0.005
		var st := 0.045
		var z := fz - 0.004
		for s in [-1.0, 1.0]:
			board.call(Vector3(st, b, 0.018), Vector3(x + s * (a - st) * 0.5, y0 + dh * 0.5, z), false, 0.0022, 0.58)
			board.call(Vector3(a - st * 2.0, st, 0.018), Vector3(x, y0 + dh * 0.5 + s * (b - st) * 0.5, z), true, 0.0022, 0.58)
		board.call(Vector3(a - st * 2.0, b - st * 2.0, 0.006), Vector3(x, y0 + dh * 0.5, z - 0.002), false, 0.0, 0.42)
		# the raised middle of the panel
		if a - st * 2.0 > 0.09 and b - st * 2.0 > 0.09:
			board.call(Vector3(a - st * 2.0 - 0.05, b - st * 2.0 - 0.05, 0.008), Vector3(x, y0 + dh * 0.5, z + 0.002), false, 0.006, 0.52)
		var side := 1.0 if i % 2 == 0 else -1.0
		if n == 1:
			side = 1.0
		hw.at = Transform3D(Basis(Vector3(1, 0, 0), PI * 0.5), Vector3(x + side * (a - st) * 0.5, y0 + dh - 0.075, z + 0.009))
		hw.lathe([[0.0095, 0.0], [0.0095, 0.0016], [0.0045, 0.0032], [0.0042, 0.009], [0.0105, 0.0145], [0.0125, 0.0185], [0.0105, 0.0225], [0.0, 0.0242]], brass, 20)
		for q in [0.06, dh - 0.06]:
			hw.at = Transform3D(Basis.IDENTITY, Vector3(x - side * (a * 0.5 + 0.001), y0 + q, z + 0.0085))
			hw.lathe([[0.0, -0.02], [0.0036, -0.019], [0.0036, 0.019], [0.0, 0.02]], brass, 10)
	hw.at = Transform3D.IDENTITY
	# the price board: slate, framed
	var bw := minf(w * 0.94, 1.5) - 0.02
	var t := 0.02
	for s in [-1.0, 1.0]:
		board.call(Vector3(t, BOARD_H, 0.02), Vector3(s * (bw - t) * 0.5, BOARD_Y, fz + 0.008), false, 0.004, 0.75)
		board.call(Vector3(bw, t, 0.0205), Vector3(0, BOARD_Y + s * (BOARD_H - t) * 0.5, fz + 0.008), true, 0.004, 0.75)
	g.commit(parent, wood(salt))
	hw.commit(parent, Pen.mat(0.32, 0.85))
	var dark := Pen.new()
	dark.box(Vector3(bw - t, BOARD_H - t, 0.01), Vector3(0, BOARD_Y, fz + 0.0055), Color(0.055, 0.06, 0.062))
	dark.box(Vector3(w - 0.03, PLINTH, d - 0.03), Vector3(0, PLINTH * 0.5, -0.004), Color(0.03, 0.028, 0.027))
	dark.commit(parent, Pen.mat(0.85))

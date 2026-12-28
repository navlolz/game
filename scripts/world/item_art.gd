class_name ItemArt
## Shelf models of everything the store sells: printed tubs, jars, bottles, pouches, cartons, sacks,
## hang cards and glass tanks. All printed artwork comes from one picture (assets/labels.webp, drawn by
## tools/label_art), so an item is one mesh with one shared material.

const LABELS := preload("res://assets/labels.webp")
const COLS := 10.0
const ROWS := 8.0
const TILES := ["white", "flakes", "pellets", "bloodworms", "shark_food", "algae_wafers", "goldfish_food", "betta_food",
	"cichlid_pellets", "marine_food", "frozen_brine", "filter_sponge", "filter_hob", "filter_canister", "filter_media",
	"heater_50", "heater_150", "thermometer", "thermometer_glass", "led_basic", "led_full", "led_rgb", "led_reef",
	"led_actinic", "led_reef_pro", "gravel_natural", "gravel_black", "gravel_white", "gravel_pink", "gravel_blue",
	"aqua_soil", "aragonite", "live_sand", "crushed_coral", "conditioner", "medicine", "bacteria", "test_kit",
	"plant_fert", "salt_mix", "skimmer", "wavemaker", "coral_food", "reef_supplement", "refractometer",
	"reef_test_kit", "ro_water", "coral_glue", "frag_rack", "net", "air_pump", "air_stone", "algae_scraper",
	"gravel_vac", "co2_kit", "betta_bowl", "kit_10", "kit_29", "kit_75", "kit_nano_reef", "kit_reef_40", "barcode",
	"snack_chips", "snack_nacho", "snack_pretzel", "snack_crackers", "snack_gummies", "snack_cookies", "snack_choco",
	"snack_peanut", "snack_cola", "snack_orange", "snack_lemon", "snack_water", "vend_pad", "vend_pay", "vend_info", "vend_top", "vend_side", "repair_kit"]
const WHITE := Color(1, 1, 1)
const BLACK := Color(0.06, 0.06, 0.07)
const STEEL := Color(0.75, 0.78, 0.8)

## What each product looks like: [form, main colour, lid / accent colour]
const LOOK := {
	"flakes": ["tub", "e8681a", "f4f4f0"], "goldfish_food": ["tub", "f5b91a", "e2571c"],
	"pellets": ["jar", "6d4018", "2c1a0c"], "bloodworms": ["jar", "8e1420", "f2f2f2"],
	"betta_food": ["jar", "b02a86", "3a1050"], "cichlid_pellets": ["jar", "4a2894", "f2c21a"],
	"marine_food": ["jar", "14408f", "e8edf2"], "coral_food": ["jar", "c8522a", "1c1c22"],
	"shark_food": ["pouch", "12283c", "c43b3b"], "algae_wafers": ["pouch", "3d8a32", "0a2f6b"],
	"frozen_brine": ["pouch", "7ebbd8", "0a2f6b"], "filter_media": ["pouch", "c4d8e4", "111b26"],
	"conditioner": ["bottle", "4a9fd8", "0c3a5c"], "bacteria": ["bottle", "3fae66", "0c4a26"],
	"plant_fert": ["bottle", "2c7a34", "12241a"], "reef_supplement": ["bottle", "eef6f8", "0b4058"],
	"medicine": ["dropper", "8a4a1a", "f4f4f4"], "ro_water": ["jug", "9fd4f2", "1a66b0"],
	"salt_mix": ["sack", "2f7cc4", "0f4a96"],
	"thermometer": ["card", "c4deec"], "thermometer_glass": ["card", "d4e9f4"], "net": ["card", "1c8a72"],
	"air_stone": ["card", "b0d2e0"], "algae_scraper": ["card", "5fc4aa"], "coral_glue": ["card", "c2d4dc"],
	"frag_rack": ["card", "3c5664"], "repair_kit": ["card", "e07b1a"],
	"filter_sponge": ["box", "6fb7d6"], "filter_hob": ["box", "165089"], "filter_canister": ["box", "16232f"],
	"heater_50": ["box", "b8301e"], "heater_150": ["box", "7a1a18"], "led_basic": ["box", "1c2832"],
	"led_full": ["box", "7a4412"], "led_rgb": ["box", "3a1860"], "led_reef": ["box", "101f70"],
	"led_actinic": ["box", "10124a"], "led_reef_pro": ["box", "0c0d11"], "test_kit": ["box", "e8a01a"],
	"skimmer": ["box", "1a2a3a"], "wavemaker": ["box", "0e2c40"], "refractometer": ["box", "344854"],
	"reef_test_kit": ["box", "066a5e"], "air_pump": ["box", "8397a6"], "gravel_vac": ["box", "185888"],
	"co2_kit": ["box", "1c252c"],
	"snack_chips": ["crisps", "f7b81c"], "snack_nacho": ["crisps", "b3140c"], "snack_pretzel": ["crisps", "1c469a"],
	"snack_crackers": ["crisps", "f26a0c"], "snack_gummies": ["crisps", "1cb8a0"], "snack_cookies": ["crisps", "3a1a78"],
	"snack_choco": ["bar", "3a1a0c"], "snack_peanut": ["bar", "f7b82c"],
	"snack_cola": ["can", "a81018"], "snack_orange": ["can", "f0700f"], "snack_lemon": ["can", "3ab03a"],
	"snack_water": ["pet", "b8e2f8", "1c6ac0"],
}

static var _mat: StandardMaterial3D
static var _glass: StandardMaterial3D
static var _film: StandardMaterial3D

static func material() -> StandardMaterial3D:
	if _mat == null:
		_mat = StandardMaterial3D.new()
		_mat.albedo_texture = LABELS
		_mat.vertex_color_use_as_albedo = true
		_mat.vertex_color_is_srgb = true
		_mat.roughness = 0.34
		_mat.metallic_specular = 0.55
		_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return _mat

static func _clear(c: Color, double := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.04
	m.metallic_specular = 0.9
	if double:
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func pen() -> Pen:
	var p := Pen.new()
	p.plain = Vector2(0.5 / COLS, 0.5 / ROWS)      # middle of the white tile
	return p

## Part of a tile (0..1 both ways) as texture coordinates, kept off the tile's edge.
static func tile(id: String, part := Rect2(0, 0, 1, 1)) -> Rect2:
	var i := TILES.find(id)
	@warning_ignore("integer_division")
	var o := Vector2(i % int(COLS), i / int(COLS))
	var a := o + Vector2(0.014, 0.014) + part.position * 0.972
	return Rect2(a / Vector2(COLS, ROWS), part.size * 0.972 / Vector2(COLS, ROWS))

## Adds the model of a product. Origin = bottom centre, front = +Z.
static func build(parent: Node3D, pid: String, p: Dictionary, size: Vector3, pos: Vector3) -> void:
	var root := parent
	if pos != Vector3.ZERO:
		root = Node3D.new()
		root.position = pos
		parent.add_child(root)
	if p.shape == "tank":
		_tank(root, pid, size)
		return
	var look: Array = LOOK.get(pid, ["box", (p.color as Color).to_html(false)])
	var c := Color(look[1])
	var c2 := Color(look[2]) if look.size() > 2 else WHITE
	var g := pen()
	match look[0]:
		"tub": tub(g, pid, size, c, c2)
		"jar": _jar(g, pid, size, c, c2)
		"bottle": _bottle(g, pid, size, c, c2)
		"dropper": _dropper(g, pid, size, c, c2)
		"pouch": _pouch(g, pid, size, c, c2)
		"sack": _sack(g, pid, size, c)
		"jug": _jug(g, pid, size, c, c2)
		"crisps", "bar": _sack(g, pid, snack_size(pid), c)
		"can": _can(g, pid, snack_size(pid), c)
		"pet": _pet(g, pid, snack_size(pid), c, c2)
		"card": _card(root, g, pid, size, c)
		_:
			if p.shape == "bag":
				_sack(g, pid, size, c)
			else:
				_carton(g, pid, size, c)
	g.commit(root, material())

## Real sizes: snacks are the same size in a hand, in a box or in the machine.
static func snack_size(pid: String) -> Vector3:
	return {"crisps": Vector3(0.15, 0.2, 0.05), "bar": Vector3(0.075, 0.17, 0.028), "can": Vector3(0.066, 0.122, 0.066),
		"pet": Vector3(0.066, 0.212, 0.066)}[LOOK[pid][0]]

## Drinks can: printed body, necked-in top with a rim and a ring pull.
static func _can(g: Pen, id: String, s: Vector3, c: Color) -> void:
	var r := s.x * 0.5
	var h := s.y
	g.lathe([[0, 0.003], [r * 0.7, 0.0], [r * 0.8, 0.003], [r, 0.011]], STEEL, 20)
	_wrap(g, id, r, 0.011, h - 0.014)
	g.lathe([[r, h - 0.014], [r * 0.84, h - 0.003], [r * 0.84, h], [r * 0.79, h], [r * 0.77, h - 0.004], [0, h - 0.004]], STEEL, 20, 1.0, 0, 0.0, [c])
	g.box(Vector3(0.011, 0.0015, 0.02), Vector3(0, h - 0.0028, 0.002), Color(0.6, 0.62, 0.65), 0.0005)

## Half-litre water bottle: ribbed grip, printed sleeve, screw cap.
static func _pet(g: Pen, id: String, s: Vector3, c: Color, cap: Color) -> void:
	var r := s.x * 0.5
	var h := s.y
	var prof := [[0, 0.004], [r * 0.8, 0.0], [r, 0.01]]
	for k in range(5):
		prof.append([r * (0.93 if k % 2 == 0 else 1.0), 0.018 + k * 0.01])
	prof.append([r, h * 0.33])
	g.lathe(prof, c, 18)
	_wrap(g, id, r * 1.005, h * 0.33, h * 0.63)
	g.lathe([[r, h * 0.63], [r * 0.98, h * 0.7], [r * 0.75, h * 0.81], [r * 0.4, h * 0.88], [r * 0.4, h * 0.91]], c, 18)
	g.lathe([[r * 0.45, h * 0.905], [r * 0.45, h * 0.985], [r * 0.4, h], [0, h]], cap, 24, 1.0, 14, r * 0.03)

## Label wrapped right round a turned body: the artwork on the front and again on the back.
static func _wrap(g: Pen, id: String, r: float, y0: float, y1: float, squash := 1.0, r1 := -1.0) -> void:
	var n := 20
	if r1 < 0.0:
		r1 = r
	var uv := tile(id)
	for k in range(n):
		var q := []
		for e in [[k, 0], [k + 1, 0], [k + 1, 1], [k, 1]]:
			var a: float = TAU * e[0] / n - PI * 0.5
			var rr := r if e[1] == 0 else r1
			var f: float = float(k % 10 + (e[0] - k)) / 10.0
			q.append([Vector3(sin(a) * rr, y0 if e[1] == 0 else y1, cos(a) * rr * squash), Vector3(sin(a), 0, cos(a) / squash),
				Vector2(uv.position.x + uv.size.x * f, uv.end.y if e[1] == 0 else uv.position.y)])
		g.tri(q[0], q[1], q[2], WHITE)
		g.tri(q[0], q[2], q[3], WHITE)

## Fish-flake tub: printed can with a rolled foot and a wide flip-top shaker lid.
static func tub(g: Pen, id: String, s: Vector3, c: Color, lid: Color, open := false) -> void:
	var r := s.x * 0.5
	var h := s.y
	g.lathe([[0, 0], [r * 0.9, 0], [r * 0.96, h * 0.015], [r * 0.96, h * 0.06]], c, 20)
	_wrap(g, id, r * 0.95, h * 0.06, h * 0.78)
	g.lathe([[r * 0.95, h * 0.78], [r * 0.9, h * 0.8]], c, 20)
	g.lathe([[r * 0.9, h * 0.79], [r, h * 0.795], [r, h * 0.91], [r * 0.95, h * 0.945], [0, h * 0.945]], lid, 30, 1.0, 30, r * 0.025)
	if open:        # flipped back, showing the shaker holes
		for k in range(7):
			var a := TAU * k / 6.0
			var q := r * 0.5 if k < 6 else 0.0
			g.quad(Vector3(sin(a) * q - r * 0.1, h * 0.95, cos(a) * q + r * 0.1), Vector3(sin(a) * q + r * 0.1, h * 0.95, cos(a) * q + r * 0.1),
				Vector3(sin(a) * q + r * 0.1, h * 0.95, cos(a) * q - r * 0.1), Vector3(sin(a) * q - r * 0.1, h * 0.95, cos(a) * q - r * 0.1), Vector3.UP, BLACK)
		var keep := g.at
		g.at = g.at * Transform3D(Basis(Vector3.RIGHT, -1.9), Vector3(0, h * 0.95, -r * 0.85))
		g.at = g.at * Transform3D(Basis.IDENTITY, Vector3(0, 0, r * 0.8))
		g.lathe([[0, 0], [r * 0.8, 0], [r * 0.8, h * 0.04], [r * 0.74, h * 0.055], [0, h * 0.055]], lid.darkened(0.06), 20)
		g.at = keep
		return
	# the flip lid, its hinge and thumb tab
	g.lathe([[r * 0.8, h * 0.944], [r * 0.8, h * 0.985], [r * 0.74, h], [0, h]], lid.darkened(0.06), 20)
	g.box(Vector3(r * 0.5, h * 0.03, r * 0.16), Vector3(0, h * 0.965, r * 0.84), lid.darkened(0.14), r * 0.03)
	g.box(Vector3(r * 0.9, h * 0.035, r * 0.1), Vector3(0, h * 0.96, -r * 0.82), lid.darkened(0.2), r * 0.02)

## Plastic jar with a ribbed screw lid and a seal ring.
static func _jar(g: Pen, id: String, s: Vector3, c: Color, lid: Color) -> void:
	var r := s.x * 0.49
	var h := s.y * 0.92
	g.lathe([[0, h * 0.02], [r * 0.7, 0], [r * 0.9, 0], [r, h * 0.05], [r, h * 0.09]], c, 20)
	_wrap(g, id, r * 0.985, h * 0.09, h * 0.71)
	g.lathe([[r, h * 0.71], [r, h * 0.74], [r * 0.93, h * 0.79], [r * 0.84, h * 0.81], [r * 0.84, h * 0.83]], c, 20)
	g.lathe([[r * 0.86, h * 0.82], [r * 0.95, h * 0.825], [r * 0.95, h * 0.845], [r * 0.9, h * 0.85]], lid.lerp(WHITE, 0.2), 20)
	g.lathe([[r * 0.9, h * 0.85], [r * 0.96, h * 0.855], [r * 0.96, h * 0.97], [r * 0.9, h]], lid, 40, 1.0, 20, r * 0.05)
	g.lathe([[r * 0.9, h], [r * 0.78, h], [r * 0.76, h * 0.988], [0, h * 0.988]], lid, 20)

## Squeeze bottle: oval body, sloping shoulders, flip-top cap.
static func _bottle(g: Pen, id: String, s: Vector3, c: Color, cap: Color) -> void:
	var r := s.x * 0.5
	var h := s.y
	var q := 0.68
	g.lathe([[0, h * 0.02], [r * 0.75, 0], [r * 0.92, h * 0.01], [r, h * 0.05], [r, h * 0.1]], c, 20, q)
	_wrap(g, id, r * 0.99, h * 0.1, h * 0.62, q)
	g.lathe([[r, h * 0.62], [r, h * 0.66], [r * 0.93, h * 0.72], [r * 0.72, h * 0.775], [r * 0.42, h * 0.805], [r * 0.4, h * 0.82]], c, 20, q)
	g.lathe([[r * 0.44, h * 0.815], [r * 0.46, h * 0.82], [r * 0.46, h * 0.94], [r * 0.42, h * 0.95], [0, h * 0.95]], cap, 36, 1.0, 18, r * 0.03)
	g.lathe([[r * 0.42, h * 0.95], [r * 0.42, h * 0.985], [r * 0.36, h], [0, h]], cap.lightened(0.12), 14)
	g.box(Vector3(r * 0.24, h * 0.016, r * 0.12), Vector3(0, h * 0.965, r * 0.44), cap.lightened(0.2))

## Small amber medicine bottle with a dropper bulb.
static func _dropper(g: Pen, id: String, s: Vector3, c: Color, cap: Color) -> void:
	var r := s.x * 0.44
	var h := s.y * 0.95
	g.lathe([[0, h * 0.02], [r * 0.85, 0], [r, h * 0.03], [r, h * 0.07]], c, 20)
	_wrap(g, id, r * 0.985, h * 0.07, h * 0.55)
	g.lathe([[r, h * 0.55], [r, h * 0.58], [r * 0.9, h * 0.635], [r * 0.5, h * 0.67], [r * 0.45, h * 0.69]], c, 20)
	g.lathe([[r * 0.5, h * 0.685], [r * 0.54, h * 0.69], [r * 0.54, h * 0.79], [r * 0.48, h * 0.8]], cap, 32, 1.0, 16, r * 0.04)
	g.lathe([[r * 0.48, h * 0.8], [r * 0.3, h * 0.805], [r * 0.34, h * 0.86], [r * 0.33, h * 0.94], [r * 0.2, h * 0.99], [0, h]], Color(0.55, 0.08, 0.1), 14)

## Pillow-shaped front and back sheets, joined at crimped seams. f gives the thickness at (u, v) in 0..1.
static func _pillow(g: Pen, id: String, w: float, h: float, d: float, back: Color, belly: float, y0 := 0.0) -> void:
	var nu := 8
	var nv := 10
	var uv := tile(id)
	for side in [1.0, -1.0]:
		var f := func(u: float, v: float) -> Vector3:
			var e := pow(sin(PI * clampf(u, 0, 1)), 0.55)
			var t := pow(clampf(1.0 - v, 0, 1), 0.5) * pow(clampf(v * 9.0 + 0.35, 0, 1), 0.5) * (1.0 - belly) + pow(sin(PI * clampf(v, 0, 1)), 0.5) * belly
			var wr := 0.035 * Pen.noise(Vector3(u * 5.0, v * 4.0, side * 3.0 + TILES.find(id)))   # crinkles
			var ww := w * (1.0 - 0.05 * sin(PI * v))
			return Vector3((u - 0.5) * ww * side, y0 + v * h, side * (d * 0.5 * e * t * (1.0 + wr * 3.0) + 0.0006))
		var grid := []
		for j in range(nv + 1):
			var row := []
			for i in range(nu + 1):
				var u := float(i) / nu
				var v := float(j) / nv
				var p: Vector3 = f.call(u, v)
				var nn: Vector3 = ((f.call(u + 0.03, v) - f.call(u - 0.03, v)) as Vector3).cross(f.call(u, v + 0.03) - f.call(u, v - 0.03)).normalized()
				if nn.z * side < 0.0:
					nn = -nn
				row.append([p, nn, Vector2(uv.position.x + uv.size.x * u, uv.end.y - uv.size.y * v)])
			grid.append(row)
		for j in range(nv):
			for i in range(nu):
				g.tri(grid[j][i], grid[j][i + 1], grid[j + 1][i + 1], WHITE)
				g.tri(grid[j][i], grid[j + 1][i + 1], grid[j + 1][i], WHITE)

## Ribbed heat seal across a bag, seen from both sides.
static func _seal(g: Pen, w: float, y: float, h: float, c: Color) -> void:
	for k in range(3):
		g.box(Vector3(w, h / 3.2, 0.0022 if k % 2 == 0 else 0.0014), Vector3(0, y + h * (k + 0.5) / 3.0, 0), c.lightened(0.05 * (k % 2)))

## Stand-up pouch with a zip strip, a header with a hang hole and a gusseted bottom.
static func _pouch(g: Pen, id: String, s: Vector3, c: Color, c2: Color) -> void:
	var w := s.x * 1.08
	_pillow(g, id, w, s.y * 0.88, s.z * 0.78, c, 0.15)
	_seal(g, w, s.y * 0.88, s.y * 0.05, c)
	g.box(Vector3(w, s.y * 0.07, 0.0016), Vector3(0, s.y * 0.965, 0), c2)
	g.box(Vector3(w * 0.2, s.y * 0.018, 0.0024), Vector3(0, s.y * 0.968, 0), c2.darkened(0.6))

## Heavy plastic sack (gravel, salt): plump pillow with crimped ends.
static func _sack(g: Pen, id: String, s: Vector3, c: Color) -> void:
	var e := s.y * 0.045
	_seal(g, s.x * 0.95, 0.0, e, c.lightened(0.15))
	_pillow(g, id, s.x, s.y - e * 2.0, s.z * 0.82, c, 0.85, e)
	_seal(g, s.x * 0.95, s.y - e, e, c.lightened(0.15))

## Five-gallon water jug: ridged body, handle, blue cap.
static func _jug(g: Pen, id: String, s: Vector3, c: Color, cap: Color) -> void:
	var h := s.y * 0.98
	var r := minf(s.x * 0.36, s.z * 0.5)
	g.lathe([[0, h * 0.02], [r * 0.8, 0], [r * 0.96, h * 0.02], [r, h * 0.06], [r * 0.95, h * 0.09], [r, h * 0.12], [r, h * 0.16]], c, 22)
	_wrap(g, id, r * 0.96, h * 0.16, h * 0.56)
	g.lathe([[r, h * 0.56], [r, h * 0.6], [r * 0.95, h * 0.63], [r, h * 0.66], [r * 0.97, h * 0.72], [r * 0.8, h * 0.8], [r * 0.45, h * 0.86], [r * 0.32, h * 0.88], [r * 0.32, h * 0.92]], c, 22)
	g.lathe([[r * 0.36, h * 0.915], [r * 0.38, h * 0.92], [r * 0.38, h * 0.985], [r * 0.33, h], [0, h]], cap, 28, 1.0, 14, r * 0.02)
	g.tube([Vector3(r * 0.3, h * 0.89, 0), Vector3(r * 0.75, h * 0.93, 0), Vector3(r * 1.02, h * 0.86, 0), Vector3(r * 1.05, h * 0.74, 0), Vector3(r * 0.94, h * 0.68, 0)], r * 0.09, c.darkened(0.12))

## Retail carton: artwork front and back, specs and barcode on the sides, tucked top flap with a
## tamper sticker.
static func _carton(g: Pen, id: String, s: Vector3, c: Color) -> void:
	var h := s * 0.5
	var cy := h.y
	var b := minf(s.x, s.y) * 0.012
	g.box(Vector3(s.x, s.y, s.z), Vector3(0, cy, 0), c, b)
	var z := h.z + 0.0004
	var ix := h.x - b
	var iy := h.y - b
	var t := tile(id)
	g.quad(Vector3(-ix, cy - iy, z), Vector3(ix, cy - iy, z), Vector3(ix, cy + iy, z), Vector3(-ix, cy + iy, z), Vector3(0, 0, 1), WHITE, t)
	g.quad(Vector3(ix, cy - iy, -z), Vector3(-ix, cy - iy, -z), Vector3(-ix, cy + iy, -z), Vector3(ix, cy + iy, -z), Vector3(0, 0, -1), WHITE, t)
	var x := h.x + 0.0004
	var bz := h.z * 0.78
	var spec := tile("barcode", Rect2(0.06, 0.06, 0.88, 0.9))
	var y0 := cy - iy * 0.86
	var y1 := minf(y0 + bz * 2.3, cy + iy * 0.6)
	g.quad(Vector3(x, y0, bz), Vector3(x, y0, -bz), Vector3(x, y1, -bz), Vector3(x, y1, bz), Vector3(1, 0, 0), WHITE, spec)
	g.quad(Vector3(-x, y0, -bz), Vector3(-x, y0, bz), Vector3(-x, y1, bz), Vector3(-x, y1, -bz), Vector3(-1, 0, 0), WHITE, spec)
	# top: flap edge, slots at the corners, clear sticker holding it shut, name strip on the lid
	var y := s.y + 0.0004
	var dark := c.darkened(0.55)
	g.box(Vector3(s.x * 0.94, 0.0006, 0.0014), Vector3(0, y, h.z * 0.9), dark)
	for sx in [-1.0, 1.0]:
		g.box(Vector3(0.0014, 0.0006, s.z * 0.88), Vector3(sx * h.x * 0.94, y, 0), dark)
	var strip := tile(id, Rect2(0, 0.12, 1, 0.32))
	g.quad(Vector3(-ix * 0.8, y, h.z * 0.6), Vector3(ix * 0.8, y, h.z * 0.6), Vector3(ix * 0.8, y, -h.z * 0.6), Vector3(-ix * 0.8, y, -h.z * 0.6), Vector3.UP, WHITE, strip)
	g.lathe([[minf(s.z, s.x) * 0.09, y + 0.0005], [0, y + 0.0005]], Color(0.95, 0.95, 0.9), 12)

## Hang card with the real thing strapped to the front of it.
static func _card(root: Node3D, g: Pen, id: String, s: Vector3, c: Color) -> void:
	var w := s.x * 1.12
	var h := s.y
	g.box(Vector3(w, h, 0.002), Vector3(0, h * 0.5, -0.008), c)
	var t := tile(id)
	g.quad(Vector3(-w * 0.5, 0, -0.0066), Vector3(w * 0.5, 0, -0.0066), Vector3(w * 0.5, h, -0.0066), Vector3(-w * 0.5, h, -0.0066), Vector3(0, 0, 1), WHITE, t)
	g.quad(Vector3(w * 0.5, 0, -0.0094), Vector3(-w * 0.5, 0, -0.0094), Vector3(-w * 0.5, h, -0.0094), Vector3(w * 0.5, h, -0.0094), Vector3(0, 0, -1), WHITE, tile("barcode"))
	g.box(Vector3(w * 0.8, 0.003, 0.02), Vector3(0, 0.0015, 0.0), c.darkened(0.2))      # little foot it stands on
	var u := h * 0.62            # the free part of the card, under its title
	var tie := Color(0.93, 0.93, 0.93)
	match id:
		"net":
			var gr := Color(0.12, 0.12, 0.14)
			g.tube([Vector3(0, h * 0.99, 0.002), Vector3(0, u * 0.94, 0.002)], 0.0022, STEEL, 6)
			g.tube([Vector3(0, h * 1.06, 0.002), Vector3(0, h * 0.86, 0.002)], [0.003, 0.0034], gr, 8)
			var rim := []
			var bw := w * 0.4
			for k in range(21):
				var a := TAU * k / 20.0
				rim.append(Vector3(clampf(sin(a) * bw * 1.25, -bw, bw), u * 0.58 + clampf(cos(a) * u * 0.44, -u * 0.36, u * 0.36), 0.004))
			g.tube(rim, 0.0014, STEEL, 5)
			# mesh bag: a net of threads sagging forwards
			var mesh_c := Color(0.1, 0.55, 0.42)
			for i in range(-4, 5):
				var a := []
				var b := []
				for k in range(7):
					var q := k / 6.0
					var x := i / 4.0
					var bulge := 0.012 * sqrt(maxf(0.0, (1.0 - x * x) * (1.0 - pow(q * 2.0 - 1.0, 2.0)))) + 0.004
					a.append(Vector3(x * bw * 0.97, u * (0.23 + 0.7 * q), bulge))
					b.append(Vector3((q * 2.0 - 1.0) * bw * 0.97, u * (0.58 + 0.35 * x), bulge))
				g.tube(a, 0.0005, mesh_c, 3)
				g.tube(b, 0.0005, mesh_c, 3)
		"repair_kit":
			# an impeller, a rubber diaphragm, seals and a coil of heating wire
			g.at = Transform3D(Basis.IDENTITY, Vector3(-w * 0.22, u * 0.1, 0.004))
			g.lathe([[0, 0], [0.0075, 0], [0.0075, u * 0.3], [0.003, u * 0.32], [0.003, u * 0.62], [0, u * 0.62]], Color(0.2, 0.21, 0.24), 20)
			for k in range(6):
				g.box(Vector3(0.0085, u * 0.24, 0.0014), Basis(Vector3.UP, TAU * k / 6.0) * Vector3(0.0062, 0, 0) + Vector3(0, u * 0.46, 0), Color(0.95, 0.46, 0.12), 0.0004, Basis(Vector3.UP, TAU * k / 6.0))
			g.at = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(w * 0.18, u * 0.66, -0.005))
			g.lathe([[0, 0], [0.0125, 0], [0.013, 0.002], [0.0105, 0.004], [0.006, 0.0035], [0, 0.006]], Color(0.12, 0.12, 0.13), 26)
			for q in [[0.08, 0.26, 0.006], [0.27, 0.3, 0.0045], [0.2, 0.1, 0.0052]]:
				var ring := []
				for k in range(17):
					ring.append(Vector3(sin(TAU * k / 16.0) * q[2], cos(TAU * k / 16.0) * q[2], 0))
				g.at = Transform3D(Basis.IDENTITY, Vector3(w * q[0], u * q[1], -0.0045))
				g.tube(ring, 0.0011, Color(0.75, 0.16, 0.1), 6)
			g.at = Transform3D.IDENTITY
			_strap(g, Vector3(-w * 0.22, u * 0.24, 0.004), 0.0086, tie)
		"air_stone":
			for k in range(2):
				var x := (k - 0.5) * w * 0.42
				g.at = Transform3D(Basis.IDENTITY, Vector3(x, u * 0.16, 0.006))
				g.lathe([[0, 0], [0.0085, 0.001], [0.0095, 0.004], [0.0095, u * 0.5], [0.0075, u * 0.56], [0, u * 0.56]], Color(0.28, 0.5, 0.78), 14)
				g.lathe([[0.003, u * 0.55], [0.003, u * 0.6], [0.0022, u * 0.6], [0.0022, u * 0.75], [0, u * 0.75]], Color(0.92, 0.94, 0.95), 8)
				for j in range(46):      # gritty pores
					var a := j * 2.4
					g.box(Vector3.ONE * 0.0012, Vector3(sin(a) * 0.0094, 0.005 + fmod(j * 0.618, 1.0) * u * 0.47, cos(a) * 0.0094), Color(0.17, 0.33, 0.56) if j % 2 else Color(0.45, 0.67, 0.9))
				g.at = Transform3D.IDENTITY
				_strap(g, Vector3(x, u * 0.42, 0.006), 0.0104, tie)
		"thermometer":
			g.box(Vector3(w * 0.78, u * 0.42, 0.014), Vector3(0, u * 0.66, 0.002), Color(0.9, 0.92, 0.93), 0.003)
			g.box(Vector3(w * 0.6, u * 0.24, 0.001), Vector3(0, u * 0.7, 0.0094), Color(0.55, 0.62, 0.5))
			_digits(g, Vector3(-w * 0.2, u * 0.7, 0.0101), u * 0.17)
			g.box(Vector3(w * 0.14, u * 0.05, 0.002), Vector3(0, u * 0.51, 0.009), Color(0.2, 0.45, 0.7), 0.0006)
			var cable := []
			for k in range(26):
				var a := k * 0.75
				cable.append(Vector3(cos(a) * w * 0.28 - (0.0 if k > 0 else 0.0), u * 0.24 + sin(a) * u * 0.14, 0.0 + k * 0.00016))
			g.tube(cable, 0.0009, BLACK, 5)
			g.tube([Vector3(w * 0.3, u * 0.1, 0.006), Vector3(w * 0.3, u * 0.38, 0.006)], 0.0026, STEEL, 8)
		"thermometer_glass":
			var x0 := 0.0
			g.tube([Vector3(x0, u * 0.08, 0.004), Vector3(x0, u * 1.0, 0.004)], 0.0058, Color(0.9, 0.96, 0.98), 12)
			g.box(Vector3(0.0075, u * 0.72, 0.0006), Vector3(x0, u * 0.6, 0.0098), Color(1, 1, 1))
			g.box(Vector3(0.0075, u * 0.16, 0.0008), Vector3(x0, u * 0.56, 0.0099), Color(0.35, 0.8, 0.4))
			for k in range(13):
				g.box(Vector3(0.0036 if k % 3 == 0 else 0.0022, 0.0004, 0.0004), Vector3(x0 + 0.002, u * (0.28 + k * 0.054), 0.0104), BLACK)
			g.box(Vector3(0.0012, u * 0.42, 0.0006), Vector3(x0 - 0.0018, u * 0.4, 0.0104), Color(0.85, 0.05, 0.05))
			g.tube([Vector3(x0, u * 0.1, 0.0045), Vector3(x0, u * 0.2, 0.0045)], 0.0056, Color(0.8, 0.06, 0.08), 12)
			g.box(Vector3(0.016, 0.004, 0.012), Vector3(x0, u * 0.86, 0.004), Color(0.2, 0.22, 0.24), 0.001)
			for sx in [-1.0, 1.0]:
				_strap(g, Vector3(x0, u * (0.36 + sx * 0.18), 0.004), 0.0066, tie)
		"algae_scraper":
			g.at = Transform3D(Basis(Vector3(0, 0, 1), 0.0), Vector3(0, 0, 0.003))
			g.tube([Vector3(0, u * 0.08, 0), Vector3(0, u * 0.4, 0.002), Vector3(0, u * 0.7, 0)], [0.0046, 0.0036, 0.005], Color(0.1, 0.55, 0.5), 10)
			for k in range(6):
				g.lathe([[0.0052, u * (0.12 + k * 0.05)], [0.0052, u * (0.135 + k * 0.05)]], Color(0.05, 0.3, 0.28), 10)
			g.box(Vector3(w * 0.7, u * 0.24, 0.007), Vector3(0, u * 0.82, 0), Color(0.12, 0.62, 0.56), 0.002)
			g.box(Vector3(w * 0.66, u * 0.2, 0.007), Vector3(0, u * 0.82, 0.006), Color(0.93, 0.95, 0.95), 0.002)
			for j in range(60):
				g.box(Vector3(0.0022, 0.0022, 0.001), Vector3((fmod(j * 0.618, 1.0) - 0.5) * w * 0.62, u * (0.735 + fmod(j * 0.381, 1.0) * 0.17), 0.0096), Color(0.74, 0.8, 0.8))
			g.box(Vector3(w * 0.72, u * 0.03, 0.0012), Vector3(0, u * 0.955, 0), STEEL)
			g.at = Transform3D.IDENTITY
		"coral_glue":
			g.at = Transform3D(Basis(Vector3(0, 0, 1), 0.12), Vector3(0, u * 0.06, 0.003))
			g.lathe([[0, 0], [0.007, 0], [0.007, u * 0.2], [0.006, u * 0.22]], Color(0.12, 0.35, 0.5), 24, 1.0, 12, 0.0006)
			# the soft tube flattens towards its crimped end
			for k in range(8):
				var a := k / 8.0
				var b := (k + 1) / 8.0
				var za := lerpf(0.0072, 0.0014, a)
				var zb := lerpf(0.0072, 0.0014, b)
				var ya := u * (0.22 + a * 0.62)
				var yb := u * (0.22 + b * 0.62)
				var col := Color(0.95, 0.96, 0.97) if k not in [2, 3, 4] else (Color(0.92, 0.35, 0.25) if k != 3 else Color(0.1, 0.35, 0.5))
				var xa := lerpf(0.0085, 0.0125, a)
				var xb := lerpf(0.0085, 0.0125, b)
				for m in range(12):
					var q := []
					for e in [[m, 0], [m + 1, 0], [m + 1, 1], [m, 1]]:
						var t0: float = TAU * e[0] / 12.0
						var xx := xa if e[1] == 0 else xb
						var zz := za if e[1] == 0 else zb
						q.append([Vector3(sin(t0) * xx, ya if e[1] == 0 else yb, cos(t0) * zz), Vector3(sin(t0) / xx, 0, cos(t0) / zz).normalized()])
					g.tri(q[0], q[1], q[2], col)
					g.tri(q[0], q[2], q[3], col)
			g.box(Vector3(0.026, u * 0.07, 0.003), Vector3(0, u * 0.87, 0), STEEL)
			g.at = Transform3D.IDENTITY
		"frag_rack":
			var y := u * 0.55
			g.box(Vector3(w * 0.84, 0.003, 0.03), Vector3(0, y, 0.01), Color(0.13, 0.14, 0.16), 0.0008)
			g.box(Vector3(w * 0.84, u * 0.32, 0.005), Vector3(0, y - u * 0.13, -0.003), Color(0.1, 0.11, 0.12), 0.0015)
			for k in range(4):
				var x := (k - 1.5) * w * 0.2
				for zz in [0.004, 0.018]:
					g.at = Transform3D(Basis.IDENTITY, Vector3(x, y, zz))
					g.lathe([[0.0045, 0.0017], [0.0045, 0.003], [0, 0.003]], Color(0.92, 0.9, 0.84), 10)
			for k in range(4):
				var x := (k - 1.5) * w * 0.2
				g.at = Transform3D(Basis.IDENTITY, Vector3(x, y + 0.003, 0.018))
				var cc: Color = [Color(1, 0.4, 0.6), Color(0.3, 0.9, 0.6), Color(1, 0.65, 0.2), Color(0.6, 0.45, 1)][k]
				for j in range(4):
					var a := j * 1.7 + k
					g.tube([Vector3.ZERO, Vector3(sin(a) * 0.003, 0.007, cos(a) * 0.003), Vector3(sin(a) * 0.005, 0.012 + j * 0.001, cos(a) * 0.005)], [0.0016, 0.0013, 0.0008], cc, 5)
			g.at = Transform3D.IDENTITY
	# clear blister over the goods
	if id in ["thermometer", "coral_glue", "frag_rack"]:
		if _film == null:
			_film = _clear(Color(0.92, 0.97, 1.0, 0.13))
		var f := Pen.new()
		f.box(Vector3(w * 0.92, u * 0.98, 0.034), Vector3(0, u * 0.52, 0.0105), WHITE, 0.005)
		f.commit(root, _film).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

static func _strap(g: Pen, p: Vector3, r: float, c: Color) -> void:
	g.box(Vector3(r * 2.2, 0.0022, 0.001), p + Vector3(0, 0, r), c)
	for sx in [-1.0, 1.0]:
		g.box(Vector3(0.001, 0.0022, r + 0.012), p + Vector3(sx * r * 1.1, 0, -0.006), c)

## "78.0" in seven-segment digits.
static func _digits(g: Pen, p: Vector3, h: float) -> void:
	var seg := {"7": "abc", "8": "abcdefg", "0": "abcdef"}
	var w := h * 0.42
	var x := p.x
	for ch in "780":
		for q in seg[ch]:
			var e: Array = {"a": [0.5, 1, 1], "b": [1, 0.75, 0], "c": [1, 0.25, 0], "d": [0.5, 0, 1], "e": [0, 0.25, 0], "f": [0, 0.75, 0], "g": [0.5, 0.5, 1]}[q]
			g.box(Vector3(w * 0.8, h * 0.1, 0.0003) if e[2] == 1 else Vector3(h * 0.1, h * 0.38, 0.0003),
				Vector3(x + e[0] * w, p.y + (e[1] - 0.5) * h, p.z), Color(0.08, 0.1, 0.08))
		x += w * 1.5

## Boxed-up aquariums: real glass with black trim, silicone seams, a store sticker, and what comes with it.
static func _tank(root: Node3D, id: String, s: Vector3) -> void:
	if _glass == null:
		_glass = _clear(Color(0.72, 0.9, 0.95, 0.2), true)
	var g := pen()
	var gl := Pen.new()
	if id == "betta_bowl":
		var r := minf(s.x, s.y) * 0.46
		var y := r * 0.86
		var prof := []
		for k in range(11):
			var a := lerpf(-1.05, 0.95, k / 10.0)
			prof.append([cos(a) * r, y + sin(a) * r])
		prof.push_front([0, prof[0][1]])
		gl.lathe(prof, WHITE, 28)
		var top: float = prof[-1][1]
		var tr: float = prof[-1][0]
		g.lathe([[tr * 0.98, top], [tr * 1.06, top + r * 0.03], [tr * 1.02, top + r * 0.07], [tr * 0.95, top + r * 0.03]], Color(0.8, 0.92, 0.96), 28)
		g.lathe([[r * 0.42, 0], [r * 0.55, 0], [r * 0.5, r * 0.06], [r * 0.4, r * 0.05]], Color(0.75, 0.88, 0.93), 24)
		# pink pebbles and a little silk plant, as sold
		for k in range(60):
			var a := k * 2.4
			var q := sqrt(k / 60.0) * r * 0.6
			g.rock(Vector3(1, 0.75, 0.9) * r * 0.085, Vector3(sin(a) * q, r * (0.1 + 0.05 * (k % 3)) + q * 0.18, cos(a) * q), [Color(0.95, 0.45, 0.68), Color(1, 0.7, 0.84), Color(0.95, 0.95, 0.96)][k % 3], k, 0.2, 4)
		for k in range(7):
			var a := k * 0.9
			g.tube([Vector3(0, r * 0.2, 0), Vector3(sin(a) * r * 0.12, r * 0.6, cos(a) * r * 0.12), Vector3(sin(a) * r * 0.3, r * (0.95 + 0.06 * (k % 3)), cos(a) * r * 0.3)], [r * 0.02, r * 0.05, r * 0.008], Color(0.25, 0.62, 0.3) if k % 2 else Color(0.4, 0.78, 0.35), 4)
		_sticker(g, id, Vector3(0, y, r * 1.004), r * 0.95)
	else:
		var reef: bool = id in ["kit_nano_reef", "kit_reef_40"]
		var kit: bool = id in ["kit_10", "kit_29", "kit_nano_reef"]
		var w := s.x * 0.96
		var d := s.z * 0.92
		var h := s.y * (0.84 if kit else 0.93)
		var t := s.y * 0.055
		var trim := Color(0.045, 0.045, 0.05)
		for y in ([t * 0.5, h - t * 0.5] if not reef else [t * 0.35]):
			for sz in [-1.0, 1.0]:
				g.box(Vector3(w, t, t * 0.5), Vector3(0, y, sz * (d - t * 0.5) * 0.5), trim, t * 0.08)
			for sx in [-1.0, 1.0]:
				g.box(Vector3(t * 0.5, t, d - t), Vector3(sx * (w - t * 0.5) * 0.5, y, 0), trim, t * 0.08)
		var iw := w - t * 0.6
		var id2 := d - t * 0.6
		var gt := s.y * 0.012
		var gy0 := t * 0.3
		var gh := h - gy0 - (0.0 if reef else t * 0.3)
		for sz in [-1.0, 1.0]:
			gl.box(Vector3(iw, gh, gt), Vector3(0, gy0 + gh * 0.5, sz * (id2 - gt) * 0.5), WHITE)
		for sx in [-1.0, 1.0]:
			gl.box(Vector3(gt, gh, id2 - gt * 2.1), Vector3(sx * (iw - gt) * 0.5, gy0 + gh * 0.5, 0), WHITE)
			for sz in [-1.0, 1.0]:      # silicone in the corners
				g.box(Vector3(gt * 0.9, gh * 0.99, gt * 0.9), Vector3(sx * (iw * 0.5 - gt * 1.6), gy0 + gh * 0.5, sz * (id2 * 0.5 - gt * 1.6)), Color(0.1, 0.11, 0.12))
		g.box(Vector3(iw, gt, id2), Vector3(0, t * 0.55, 0), Color(0.16, 0.2, 0.22) if not reef else Color(0.03, 0.03, 0.04))
		if reef:       # black back wall with an overflow comb
			g.box(Vector3(iw * 0.985, gh * 0.96, gt), Vector3(0, gy0 + gh * 0.49, -id2 * 0.5 + gt * 3.0), Color(0.04, 0.04, 0.05))
			g.box(Vector3(iw * 0.3, gh * 0.8, d * 0.16), Vector3(iw * 0.2, gy0 + gh * 0.42, -id2 * 0.5 + d * 0.12), Color(0.06, 0.06, 0.07), gt)
			for k in range(9):
				g.box(Vector3(iw * 0.018, gh * 0.09, d * 0.16), Vector3(iw * (0.07 + k * 0.032), gy0 + gh * 0.85, -id2 * 0.5 + d * 0.12), Color(0.06, 0.06, 0.07))
		if kit:        # lid with a feeding hatch and the light underneath
			var ly := h + s.y * 0.05
			g.box(Vector3(w * 0.99, s.y * 0.1, d * 0.98), Vector3(0, ly, 0), trim.lightened(0.05), s.y * 0.02)
			g.box(Vector3(w * 0.5, s.y * 0.012, d * 0.4), Vector3(0, ly + s.y * 0.052, d * 0.2), trim.lightened(0.12), s.y * 0.004)
			g.box(Vector3(w * 0.12, s.y * 0.014, d * 0.06), Vector3(0, ly + s.y * 0.06, d * 0.36), Color(0.5, 0.52, 0.55), s.y * 0.004)
			# the little filter, food and heater packed inside
			var f := h * 0.09
			g.box(Vector3(w * 0.2, h * 0.42, d * 0.34), Vector3(-w * 0.26, f + h * 0.21, -d * 0.12), Color(0.1, 0.11, 0.13), h * 0.02)
			g.box(Vector3(w * 0.16, h * 0.12, d * 0.02), Vector3(-w * 0.26, f + h * 0.32, d * 0.055), Color(0.2, 0.5, 0.75))
			g.box(Vector3(w * 0.3, h * 0.2, d * 0.5), Vector3(w * 0.1, f + h * 0.1, -d * 0.05), Color(0.72, 0.58, 0.4), h * 0.01)
			g.at = Transform3D(Basis.IDENTITY, Vector3(w * 0.36, f, 0))
			tub(g, "flakes", Vector3(d * 0.24, h * 0.32, d * 0.24), Color("e8681a"), Color("f4f4f0"))
			g.at = Transform3D.IDENTITY
		_sticker(g, id, Vector3(-w * 0.2, h * 0.5, d * 0.5 + 0.0006), minf(w * 0.4, h * 0.9))
	g.commit(root, material())
	var mi := gl.commit(root, _glass)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## Printed picture of a product (for the sides of shipping boxes), or null if it has none.
static func picture(parent: Node3D, pid: String, w: float, h: float) -> MeshInstance3D:
	if not pid in TILES:
		return null
	var g := pen()
	var a := w * 0.5
	var b := h * 0.5
	g.quad(Vector3(-a, -b, 0), Vector3(a, -b, 0), Vector3(a, b, 0), Vector3(-a, b, 0), Vector3(0, 0, 1), WHITE, tile(pid))
	var mi := g.commit(parent, material())
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _sticker(g: Pen, id: String, p: Vector3, w: float) -> void:
	var a := w * 0.5
	var b := w * 0.25
	g.quad(p + Vector3(-a, -b, 0), p + Vector3(a, -b, 0), p + Vector3(a, b, 0), p + Vector3(-a, b, 0), Vector3(0, 0, 1), WHITE, tile(id))

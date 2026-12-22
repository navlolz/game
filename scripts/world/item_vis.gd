class_name ItemVis
## Small hand-held / counter-top models of purchased items: fish bags, plant bags, products, basket, money.

const ShelfScript := preload("res://scripts/world/shelf.gd")
const BagSwim := preload("res://scripts/world/bag_swim.gd")

static var _bag_mat: StandardMaterial3D
static var _water_mat: StandardMaterial3D

static func _mats() -> void:
	if _bag_mat == null:
		_bag_mat = StandardMaterial3D.new()
		_bag_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.28)
		_bag_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_bag_mat.roughness = 0.08
		_bag_mat.metallic_specular = 1.0
		_bag_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		_water_mat = StandardMaterial3D.new()
		_water_mat.albedo_color = Color(0.45, 0.75, 1.0, 0.3)
		_water_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_water_mat.roughness = 0.05

## Clear plastic bag of water with a few tiny fish inside. Origin = knot at the top.
static func fish_bag(sp_id: String, count: int) -> Node3D:
	_mats()
	var sp: Dictionary = Data.FISH[sp_id]
	var root = BagSwim.new()
	root.name = "FishBag"
	Mk.sphere(root, 0.07, _water_mat, Vector3(0, -0.14, 0), Vector3(1, 0.95, 1), 12)
	Mk.sphere(root, 0.075, _bag_mat, Vector3(0, -0.13, 0), Vector3(1, 1.15, 1), 12)
	Mk.cyl(root, 0.012, 0.05, 0.07, _bag_mat, Vector3(0, -0.045, 0), 10)
	Mk.cyl(root, 0.013, 0.013, 0.012, Color(0.95, 0.85, 0.2), Vector3(0, -0.01, 0), 8)   # twist tie
	Mk.prism(root, Vector3(0.04, 0.03, 0.004), _bag_mat, Vector3(0, 0.012, 0))
	var n := clampi(count, 1, 3)
	for i in range(n):
		var f := Node3D.new()
		var a := i * TAU / n + 0.4
		var crawl: bool = sp.shape in ["shrimp", "snail"]
		var fy := -0.185 if crawl else -0.15 + (i % 2) * 0.03
		f.position = Vector3(cos(a) * 0.025, fy, sin(a) * 0.025)
		f.rotation.y = a + PI * 0.5
		root.add_child(f)
		root.add_swimmer(f, a, fy, crawl)
		var l := clampf(sp.len * 0.9, 0.018, 0.05)
		if sp.shape in ["shrimp", "snail"]:
			Mk.sphere(f, l * 0.4, sp.c1, Vector3.ZERO, Vector3(0.8, 0.8, 1.4), 6)
		else:
			Mk.sphere(f, 0.5, sp.c1, Vector3.ZERO, Vector3(l * 0.3, l * 0.45, l), 8)
			Mk.prism(f, Vector3(0.002, l * 0.45, l * 0.35), sp.c2, Vector3(0, 0, l * 0.55)).rotation.x = PI * 0.5
	return root

## Bag with a little live plant inside.
static func plant_bag(plant_id: String) -> Node3D:
	_mats()
	var root := Node3D.new()
	root.name = "PlantBag"
	# tall clear pouch: water in the lower two thirds, an air pocket above, twisted shut at the top
	Mk.sphere(root, 0.055, _water_mat, Vector3(0, -0.15, 0), Vector3(1, 1.25, 0.8), 12)
	Mk.sphere(root, 0.06, _bag_mat, Vector3(0, -0.135, 0), Vector3(1, 1.55, 0.85), 12)
	Mk.cyl(root, 0.012, 0.045, 0.05, _bag_mat, Vector3(0, -0.03, 0), 10)
	Mk.cyl(root, 0.013, 0.013, 0.012, Color(0.95, 0.85, 0.2), Vector3(0, -0.006, 0), 8)   # twist tie
	Mk.prism(root, Vector3(0.035, 0.025, 0.004), _bag_mat, Vector3(0, 0.012, 0))
	# the plant sits in a little mesh cup with rockwool, scaled so it fits inside the bag
	Mk.cyl(root, 0.022, 0.017, 0.022, Color(0.12, 0.12, 0.12), Vector3(0, -0.21, 0), 10)
	Mk.cyl(root, 0.02, 0.02, 0.004, Color(0.86, 0.82, 0.68), Vector3(0, -0.198, 0), 10)
	var pl := AquaBuild.plant(plant_id, 0.7)
	var box := _aabb(pl, Transform3D.IDENTITY)
	var fit := 1.0
	if box.size.y > 0.001:
		fit = minf(0.15 / box.size.y, 0.08 / maxf(0.001, maxf(box.size.x, box.size.z)))
	pl.scale = Vector3.ONE * fit
	pl.position = Vector3(0, -0.197 - box.position.y * fit, 0)
	root.add_child(pl)
	return root

static var _cup_mat: StandardMaterial3D

## Clear plastic tissue-culture cup with a lid: the live plant stands in gel, fully visible.
## Origin = bottom center.
static func plant_cup(plant_id: String) -> Node3D:
	if _cup_mat == null:
		_cup_mat = StandardMaterial3D.new()
		_cup_mat.albedo_color = Color(0.94, 0.97, 1.0, 0.16)
		_cup_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_cup_mat.roughness = 0.05
		_cup_mat.metallic_specular = 1.0
	var root := Node3D.new()
	root.name = "PlantCup"
	var r := 0.04
	var h := 0.105
	Mk.cyl(root, r * 0.92, r * 0.92, 0.022, Mk.clear_mat(Color(0.75, 0.92, 0.7, 0.55)), Vector3(0, 0.012, 0), 14)   # growing gel
	Mk.cyl(root, r, r * 0.86, h, _cup_mat, Vector3(0, h * 0.5, 0), 16)          # cup wall (tapered)
	Mk.cyl(root, r * 1.06, r * 1.06, 0.008, _cup_mat, Vector3(0, h + 0.004, 0), 16)   # lid
	# printed front sticker: a green stripe and the plant's name
	var sz := r * 0.93 + 0.001
	Mk.box(root, Vector3(0.05, 0.024, 0.002), Color(0.97, 0.97, 0.95), Vector3(0, 0.032, sz))
	Mk.box(root, Vector3(0.05, 0.004, 0.0022), Color(0.2, 0.55, 0.25), Vector3(0, 0.042, sz))
	root.add_child(cup_label(plant_id))
	var pl := AquaBuild.plant(plant_id, 0.7)
	var box := _aabb(pl, Transform3D.IDENTITY)
	# tissue-culture plants are compact: keep them tall, squeeze the spread to fit the cup
	var sy := clampf((h - 0.035) / maxf(box.size.y, 0.001), 0.3, 1.6)
	if Data.PLANTS.has(plant_id) and Data.PLANTS[plant_id].kind == "moss":
		sy = minf(sy, 1.0)   # moss stays a low clump
	var sxz := minf(sy, (r * 1.8) / maxf(0.001, maxf(box.size.x, box.size.z)))
	pl.scale = Vector3(sxz, sy, sxz)
	var c := box.get_center()
	pl.position = Vector3(-c.x * sxz, 0.022 - box.position.y * sy, -c.z * sxz)
	root.add_child(pl)
	return root

## The plant's name, as printed on the cup's sticker (positioned for a cup standing at the origin).
static func cup_label(plant_id: String) -> Label3D:
	var t := Label3D.new()
	t.text = Data.PLANTS[plant_id].name if Data.PLANTS.has(plant_id) else ""
	t.font_size = 40
	t.pixel_size = 0.00018
	t.modulate = Color(0.08, 0.2, 0.1)
	t.outline_size = 0
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.width = 260.0
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.line_spacing = -8.0
	t.double_sided = false
	t.position = Vector3(0, 0.03, 0.04 * 0.93 + 0.001 + 0.0016)
	return t

## Bounds of every mesh under n (n's own transform excluded).
static func _aabb(n: Node, xf: Transform3D) -> AABB:
	var out := AABB()
	var first := true
	for c in n.get_children():
		if not (c is Node3D):
			continue
		var cx: Transform3D = xf * (c as Node3D).transform
		var b := AABB()
		var has := false
		if c is MeshInstance3D and (c as MeshInstance3D).mesh != null:
			b = cx * (c as MeshInstance3D).mesh.get_aabb()
			has = true
		elif c is MultiMeshInstance3D and (c as MultiMeshInstance3D).multimesh != null:
			b = cx * (c as MultiMeshInstance3D).multimesh.get_aabb()
			has = true
		var sub := _aabb(c, cx)
		if sub.size != Vector3.ZERO:
			b = sub if not has else b.merge(sub)
			has = true
		if has:
			out = b if first else out.merge(b)
			first = false
	return out

## Model of any purchasable product sized for a hand / counter. Origin = bottom center.
static func product(pid: String) -> Node3D:
	var p: Dictionary = Data.PRODUCTS[pid]
	if p.has("plant"):
		return plant_cup(p.plant)
	var root := Node3D.new()
	var size := Vector3(0.07, 0.12, 0.07)
	match p.size:
		"m":
			size = Vector3(0.12, 0.13, 0.09)
		"l":
			size = Vector3(0.18, 0.16, 0.12)
		"xl":
			size = Vector3(0.24, 0.18, 0.16)
	ShelfScript.make_item(root, p, size, Vector3.ZERO)
	return root

## Item for a cart entry {kind, id, qty}. Origin = bottom center (bags sit upright).
static func cart_item(it: Dictionary) -> Node3D:
	if it.kind == "fish":
		var holder := Node3D.new()
		var b := fish_bag(it.id, int(it.qty))
		b.position.y = 0.21
		holder.add_child(b)
		return holder
	return product(it.id)

static func basket() -> Node3D:
	var root := Node3D.new()
	root.name = "Basket"
	var c := Color(0.85, 0.15, 0.15)
	Mk.box(root, Vector3(0.36, 0.01, 0.24), c, Vector3(0, 0.005, 0))
	for s in [-1, 1]:
		Mk.box(root, Vector3(0.36, 0.14, 0.008), c, Vector3(0, 0.07, s * 0.12))
		Mk.box(root, Vector3(0.008, 0.14, 0.24), c, Vector3(s * 0.18, 0.07, 0))
	var h := Mk.box(root, Vector3(0.012, 0.012, 0.22), Color(0.2, 0.2, 0.2), Vector3(0, 0.2, 0))
	h.name = "Handle"
	for s in [-1, 1]:
		Mk.box(root, Vector3(0.01, 0.07, 0.01), Color(0.2, 0.2, 0.2), Vector3(0, 0.165, s * 0.105))
	return root

static func shopping_bag() -> Node3D:
	var root := Node3D.new()
	root.name = "ShoppingBag"
	var b := paper_bag(Vector2(0.14, 0.26), 0.28, false)
	b.position.y = 0.012 - (0.28 - 0.02 + HANDLE_UP)      # the handles meet inside the closed fingers
	root.add_child(b)
	return root

const HANDLE_UP := 0.125
const KRAFT := Color(0.68, 0.54, 0.38)
const PAPER_SHADER := preload("res://shaders/paper_bag.gdshader")
static var _paper_mats := {}

## Brown paper carrier bag, origin at the middle of its base. w = depth (x) and width (z), h = height.
## The sides are creased inwards like a real gusset, the mouth flares a little and has a folded-over
## rim with a wavy edge, and it has twisted-paper handles and the store's logo on both faces. With
## open = true the handles flop outwards so things can be dropped in; otherwise they meet above the middle.
static func paper_bag(w: Vector2, h: float, open: bool) -> Node3D:
	var root := Node3D.new()
	root.name = "PaperBag"
	var hx := w.x * 0.5
	var hz := w.y * 0.5
	# outline: the two wide faces are flat, the narrow ends fold in along the middle
	var ring := []
	var per := []
	for k in range(9):
		ring.append(Vector2(hx, lerpf(-hz, hz, k / 8.0)))
	for k in range(1, 6):
		ring.append(Vector2(lerpf(hx, -hx, k / 6.0), hz))
	for k in range(9):
		ring.append(Vector2(-hx, lerpf(hz, -hz, k / 8.0)))
	for k in range(1, 6):
		ring.append(Vector2(lerpf(-hx, hx, k / 6.0), -hz))
	var n := ring.size()
	var run := 0.0
	for k in range(n + 1):
		per.append(run)
		run += ring[k % n].distance_to(ring[(k + 1) % n])
	var rows := 14
	var grid := []
	for j in range(rows + 1):
		var v := float(j) / rows
		var row := []
		for k in range(n):
			var p: Vector2 = ring[k]
			var end := absf(p.y) > hz - 0.0001
			var mid := 1.0 - absf(p.x) / hx           # 1 on the crease down the middle of a narrow end
			if end:
				p.y -= signf(p.y) * mid * hz * (0.05 + 0.13 * v)
			else:
				# the faces belly out a little half way up
				p.x += signf(p.x) * sin(v * PI) * 0.006 * (1.0 - pow(absf(p.y) / hz, 2.0))
			p *= 1.0 + 0.035 * v
			# soft dents: paper is never flat
			p += p.normalized() * 0.0014 * sin(k * 1.1 + v * 7.0) * sin(v * 11.0 + k * 0.5) * smoothstep(0.0, 0.15, v)
			row.append(Vector3(p.x, h * v + (0.0008 * sin(k * 1.9) if j == rows else 0.0), p.y))
		grid.append(row)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(rows):
		for k in range(n):
			var k2 := (k + 1) % n
			for q in [[j, k, k], [j + 1, k2, k + 1], [j + 1, k, k], [j, k, k], [j, k2, k + 1], [j + 1, k2, k + 1]]:
				st.set_uv(Vector2(per[q[2]], h * q[0] / rows))
				st.add_vertex(grid[q[0]][q[1]])
	# base
	for k in range(n):
		for p in [Vector3(0, 0.001, 0), grid[0][(k + 1) % n], grid[0][k]]:
			st.set_uv(Vector2(p.x, p.z))
			st.add_vertex(p)
	st.index()
	st.generate_normals()
	var mk := "%.2f_%.2f" % [w.y, h]
	if not _paper_mats.has(mk):
		var pm := ShaderMaterial.new()
		pm.shader = PAPER_SHADER
		pm.set_shader_parameter("color", KRAFT)
		pm.set_shader_parameter("size", Vector3(w.x, h, w.y))
		_paper_mats[mk] = pm
	var mi := Mk._mi(st.commit(), _paper_mats[mk], Vector3.ZERO, root)
	mi.name = "Paper"
	# the rim is folded over to the outside: a second thickness of paper round the top
	var rim := SurfaceTool.new()
	rim.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(n):
		var k2 := (k + 1) % n
		var a0: Vector3 = grid[rows][k]
		var a1: Vector3 = grid[rows][k2]
		var out0 := Vector3(a0.x, 0, a0.z).normalized() * 0.0022
		var out1 := Vector3(a1.x, 0, a1.z).normalized() * 0.0022
		var dn := Vector3(0, -0.026, 0)
		for q in [a0, a1, a1 + out1, a0, a1 + out1, a0 + out0, a0 + out0, a1 + out1, a1 + out1 + dn, a0 + out0, a1 + out1 + dn, a0 + out0 + dn]:
			rim.set_uv(Vector2(per[k], q.y))
			rim.add_vertex(q)
	rim.generate_normals()
	Mk._mi(rim.commit(), _paper_mats[mk], Vector3.ZERO, root)
	# twisted paper handles
	for s in [-1.0, 1.0]:
		var pts := []
		for k in range(17):
			var a := PI * k / 16.0
			if open:
				var up := sin(a) * 0.085
				pts.append(Vector3(s * (hx * 1.035 + 0.004 + up * 0.95), h - 0.02 + up * 0.45, -cos(a) * minf(0.05, hz * 0.45)))
			else:
				# carried: both handles pulled up and together into one hand
				var k01 := pow(sin(a), 0.7)
				pts.append(Vector3(s * lerpf(hx * 1.03 + 0.003, 0.0035, k01), h - 0.02 + k01 * HANDLE_UP,
					-cos(a) * lerpf(minf(0.05, hz * 0.45), 0.03, k01)))
		_cord(root, pts, 0.0032, Mk.mat(KRAFT.darkened(0.14), 0.95))
	# printed logo on both faces
	for s in [-1.0, 1.0]:
		for ln in [[Game.store_name, 34, 0.55, 0.00030], ["AQUARIUMS & FISH", 24, 0.43, 0.00028]]:
			var t := Label3D.new()
			t.text = ln[0]
			t.font_size = ln[1] * 2
			t.pixel_size = ln[3]
			t.modulate = Color(0.08, 0.26, 0.36)
			t.outline_size = 0
			t.double_sided = false
			t.width = w.y * 0.8 / ln[3]
			t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.position = Vector3(s * (hx * 1.03 + 0.0085), h * ln[2], 0)
			t.rotation.y = s * PI * 0.5
			t.visibility_range_end = 6.0
			root.add_child(t)
	return root

## A thin cord through a list of points.
static func _cord(parent: Node, pts: Array, r: float, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rows := []
	for i in range(pts.size()):
		var d: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var a := d.cross(Vector3.RIGHT)
		if a.length() < 0.1:
			a = d.cross(Vector3.UP)
		a = a.normalized()
		var b := d.cross(a)
		var row := []
		for k in range(6):
			row.append(pts[i] + (a * cos(k * TAU / 6.0) + b * sin(k * TAU / 6.0)) * r)
		rows.append(row)
	for i in range(rows.size() - 1):
		for k in range(6):
			var k2 := (k + 1) % 6
			for p in [rows[i][k], rows[i + 1][k], rows[i + 1][k2], rows[i][k], rows[i + 1][k2], rows[i][k2]]:
				st.add_vertex(p)
	st.generate_normals()
	Mk._mi(st.commit(), mat, Vector3.ZERO, parent)

# ------------------------------------------------------------------ money
const NOTE_SHADER := preload("res://shaders/banknote.gdshader")
const COIN_SHADER := preload("res://shaders/coin.gdshader")
const BILL_COLORS := {100.0: Color(0.35, 0.62, 0.68), 50.0: Color(0.75, 0.42, 0.45), 20.0: Color(0.36, 0.64, 0.38),
	10.0: Color(0.86, 0.6, 0.28), 5.0: Color(0.5, 0.46, 0.78), 1.0: Color(0.7, 0.7, 0.64)}

static func is_coin(v: float) -> bool:
	return v < 1.0

static func denom_text(v: float) -> String:
	if v >= 1.0:
		return "$%d" % int(round(v))
	return "%d¢" % int(round(v * 100.0))

## Flat label lying on a surface, readable from a camera looking along local +X.
static func flat_label(parent: Node, text: String, font: int, pos: Vector3, col := Color(0.1, 0.15, 0.1)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = font
	l.pixel_size = 0.0007
	l.modulate = col
	l.outline_size = 0
	l.position = pos
	l.rotation = Vector3(-PI * 0.5, -PI * 0.5, 0)
	parent.add_child(l)
	return l

## A bill or coin lying flat. Long side of bills runs along local Z.
static func money_piece(v: float) -> Node3D:
	var root := Node3D.new()
	if is_coin(v):
		var r := {0.25: 0.0121, 0.1: 0.0089, 0.05: 0.0106, 0.01: 0.0095}
		var rad: float = r.get(snappedf(v, 0.01), 0.011) * 1.6   # a touch oversized so they read in game
		var copper := v < 0.02
		var cm := ShaderMaterial.new()
		cm.shader = COIN_SHADER
		cm.set_shader_parameter("metal_color", Color(0.78, 0.45, 0.28) if copper else Color(0.82, 0.83, 0.85))
		cm.set_shader_parameter("radius", rad)
		cm.set_shader_parameter("reeded", not copper and snappedf(v, 0.01) != 0.05)
		Mk.cyl(root, rad, rad, 0.0035 if v > 0.06 else 0.003, cm, Vector3(0, 0.0018, 0), 32)
		var t := flat_label(root, denom_text(v), 40, Vector3(0, 0.0042, 0), Color(0.08, 0.08, 0.1) if not copper else Color(0.25, 0.09, 0.03))
		t.pixel_size = rad * 0.021
		t.outline_size = 10
		t.outline_modulate = Color(0.93, 0.94, 0.95) if not copper else Color(0.95, 0.72, 0.52)
	else:
		var col: Color = BILL_COLORS.get(v, Color(0.6, 0.72, 0.58))
		Mk.box(root, Vector3(0.066, 0.0012, 0.156), Mk.mat(col.lerp(Color(0.85, 0.87, 0.8), 0.5), 0.9), Vector3(0, 0.0006, 0))
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.156, 0.066)
		q.mesh = qm
		var nm := ShaderMaterial.new()
		nm.shader = NOTE_SHADER
		nm.set_shader_parameter("tint", col)
		nm.set_shader_parameter("seed", float(int(v * 7.0) % 13))
		q.material_override = nm
		q.rotation = Vector3(-PI * 0.5, PI * 0.5, 0)
		q.position = Vector3(0, 0.00125, 0)
		root.add_child(q)
		var dk := Color(0.08, 0.2, 0.12)
		var big := flat_label(root, denom_text(v).trim_prefix("$"), 72, Vector3(-0.006, 0.0016, -0.048), dk)
		big.pixel_size = 0.00045 if v < 100.0 else 0.00036
		big.outline_size = 14
		big.outline_modulate = Color(0.95, 0.96, 0.9)
		for c in [Vector3(0.022, 0.0014, -0.064), Vector3(-0.022, 0.0014, 0.064)]:
			var sm := flat_label(root, denom_text(v).trim_prefix("$"), 22, c, dk)
			sm.pixel_size = 0.0004
		var tx := flat_label(root, "CORAL COVE RESERVE NOTE", 14, Vector3(0.024, 0.0014, 0.0), dk)
		tx.pixel_size = 0.00028
	return root

## Split an amount into bills/coins (largest first).
static func breakdown(amount: float, allow_hundreds := true) -> Array:
	var out := []
	var cents := int(round(amount * 100.0))
	var dens := [10000, 5000, 2000, 1000, 500, 100, 25, 10, 5, 1]
	if not allow_hundreds:
		dens.erase(10000)
	for d in dens:
		while cents >= d:
			out.append(d / 100.0)
			cents -= d
	return out

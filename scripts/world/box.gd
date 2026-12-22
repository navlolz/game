extends RigidBody3D
## A carryable delivery box. content = {type: product|fish|fixture, id, count}

var content: Dictionary
var main
var label: Label3D
var size := Vector3(0.45, 0.32, 0.35)

func setup(p_main, c: Dictionary) -> void:
	main = p_main
	content = {"type": c.type, "id": c.id, "count": int(c.count)}
	if c.get("delivery", false):
		content.delivery = true   # fresh off the truck: a stocker may carry it to storage
	collision_layer = 4
	collision_mask = 1 | 4 | 16      # shop, other boxes, the parked hand truck
	mass = 4.0
	var col := Color(0.72, 0.55, 0.35)
	var stripe := Color(0.9, 0.85, 0.7)
	match content.type:
		"fish":
			size = Vector3(0.42, 0.3, 0.42)
			col = Color(0.95, 0.96, 0.98)
			stripe = Color(0.2, 0.5, 0.95)
		"fixture":
			size = Vector3(1.0, 0.25, 0.6)
			col = Color(0.62, 0.48, 0.3)
			stripe = Color(0.25, 0.25, 0.25)
		"product":
			stripe = Data.PRODUCTS[content.id].color
	_build_look(col, stripe)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	add_child(cs)
	label = Mk.label(self, "", 20, Vector3(0, size.y * 0.5 + 0.002, 0), Color.WHITE)
	label.rotation.x = -PI * 0.5
	set_meta("interact", self)
	refresh()

const CARD_SHADER := preload("res://shaders/cardboard.gdshader")

## Cardboard (or an insulated white box for live fish) with tape, flap seams, a printed band,
## a shipping label with a barcode and "this side up" arrows.
func _build_look(col: Color, stripe: Color) -> void:
	var fish: bool = content.type == "fish"
	var m := ShaderMaterial.new()
	m.shader = CARD_SHADER
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("white", 1.0 if fish else 0.0)
	Mk.box(self, size, m)
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	# flap seam across the top
	Mk.box(self, Vector3(size.x * 0.995, 0.002, 0.003), Color(0.25, 0.18, 0.1) if not fish else Color(0.6, 0.62, 0.65), Vector3(0, hy + 0.0005, 0))
	# packing tape over the seam and down both ends
	var tape := StandardMaterial3D.new()
	tape.albedo_color = Color(0.78, 0.62, 0.38, 0.75) if not fish else Color(0.2, 0.45, 0.85, 0.9)
	tape.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tape.roughness = 0.15
	tape.metallic_specular = 0.9
	Mk.box(self, Vector3(size.x + 0.003, 0.0015, 0.05), tape, Vector3(0, hy + 0.0014, 0))
	for sx in [-1, 1]:
		Mk.box(self, Vector3(0.0015, size.y * 0.45, 0.05), tape, Vector3(sx * (hx + 0.001), hy - size.y * 0.225, 0))
	# printed band in the product's colour on the long sides
	var band := Mk.mat(stripe, 0.8)
	for sz in [-1, 1]:
		Mk.box(self, Vector3(size.x * 0.9, size.y * 0.22, 0.001), band, Vector3(0, -hy * 0.35, sz * (hz + 0.0006)))
	# shipping label with a barcode on the front
	var lab_root := Node3D.new()
	lab_root.position = Vector3(hx * 0.45, hy * 0.25, hz + 0.0012)
	add_child(lab_root)
	Mk.box(lab_root, Vector3(0.11, 0.075, 0.001), Mk.mat(Color(0.97, 0.97, 0.95), 0.7), Vector3.ZERO)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(content.id)
	var x := -0.045
	while x < 0.045:
		var bw := rng.randf_range(0.0012, 0.0035)
		Mk.box(lab_root, Vector3(bw, 0.025, 0.0004), Color(0.05, 0.05, 0.05), Vector3(x, -0.018, 0.0007))
		x += bw + rng.randf_range(0.001, 0.003)
	for k in range(3):
		Mk.box(lab_root, Vector3(0.07 - k * 0.012, 0.004, 0.0004), Color(0.3, 0.3, 0.3), Vector3(-0.012, 0.025 - k * 0.009, 0.0007))
	# "this side up" arrows on the back
	var arrow_c := Color(0.15, 0.15, 0.15) if not fish else Color(0.2, 0.45, 0.85)
	for k in [-1, 1]:
		var ar := Node3D.new()
		ar.position = Vector3(k * 0.035 - hx * 0.5, hy * 0.35, -hz - 0.0012)
		add_child(ar)
		Mk.box(ar, Vector3(0.006, 0.04, 0.0005), arrow_c, Vector3(0, -0.005, 0))
		var head := Mk.box(ar, Vector3(0.016, 0.016, 0.0005), arrow_c, Vector3(0, 0.016, 0))
		head.rotation.z = PI * 0.25
	if fish:
		_fish_pictures(hx, hy, hz)
		var t := Mk.label(self, "LIVE FISH  -  HANDLE WITH CARE", 26, Vector3(0, -hy * 0.35, hz + 0.003), Color.WHITE)
		t.pixel_size = 0.0007
		# hand holes on the ends
		for sx in [-1, 1]:
			Mk.box(self, Vector3(0.002, 0.03, 0.09), Color(0.15, 0.15, 0.17), Vector3(sx * (hx + 0.0016), hy * 0.45, 0))
	elif content.type == "product":
		var q := minf(size.y * 0.52, size.x * 0.4)
		for side in [1.0, -1.0]:
			var pic := ItemArt.picture(self, content.id, q, q)
			if pic:
				pic.position = Vector3(-hx * 0.45 * side, hy * 0.36, side * (hz + 0.0016))
				pic.rotation.y = 0.0 if side > 0.0 else PI
	StaticBatch.fuse(self)

## A printed photo of the species on the front and back, with its name underneath.
func _fish_pictures(hx: float, hy: float, hz: float) -> void:
	var m := StandardMaterial3D.new()
	m.albedo_texture = FishArt.portrait(content.id)
	m.roughness = 0.55
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var nm: String = Data.FISH[content.id].name
	for side in [1, -1]:
		var root := Node3D.new()
		root.position = Vector3(-hx * 0.4 * side, hy * 0.33, side * (hz + 0.0014))
		if side < 0:
			root.rotation.y = PI
		add_child(root)
		var q := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(0.2, 0.133)
		q.mesh = qm
		q.material_override = m
		root.add_child(q)
		var t := Mk.label(root, nm, 30, Vector3(0, 0.077, 0.0005), Color(0.1, 0.25, 0.55))
		t.pixel_size = 0.0006
		t.outline_size = 0

func title() -> String:
	match content.type:
		"fish":
			return "LIVE FISH: %s x%d" % [Data.FISH[content.id].name, content.count]
		"fixture":
			return Data.FIXTURES[content.id].name
	return "%s x%d" % [Data.PRODUCTS[content.id].name, content.count]

func refresh() -> void:
	label.text = title()
	label.pixel_size = minf(0.0025, size.x * 0.94 / maxf(1.0, label.text.length() * label.font_size * 0.56))      # stays on the lid

func consume(n: int) -> void:
	content.count -= n
	if content.count <= 0:
		queue_free()
		if main.player.held == self:
			main.player.held = null
			main.on_held_changed()
	else:
		refresh()

func add_units(n: int) -> void:
	content.count += n
	refresh()

## The hand truck this box is riding on, or null.
func truck():
	var p := get_parent()
	return p.get_parent() if p != null and p.get_parent() == main.hand_truck else null

func get_prompt(player, _hit := Vector3.ZERO) -> String:
	if player.pushing != null:
		return "[E] Load %s  (hold E: load everything nearby)" % title() if player.pushing.has_room(self) else "The hand truck is full   [Q] Let go"
	if player.held != null and truck() != null:
		return truck().get_prompt(player)
	if player.held != null:
		return title()
	return "[E] Pick up: " + title()

func interact(player, action: String, _hit := Vector3.ZERO) -> void:
	if player.held != null and truck() != null:
		truck().interact(player, action)
		return
	if action == "interact" and player.held == null:
		player.pick_up(self)

func to_save() -> Dictionary:
	return {"type": content.type, "id": content.id, "count": content.count, "delivery": content.get("delivery", false),
		"pos": [global_position.x, global_position.y, global_position.z]}

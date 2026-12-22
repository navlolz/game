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
	card = m
	lid = Node3D.new()          # the closed carton and its tape: hidden while the box is open
	add_child(lid)
	Mk.box(lid, size, m)
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	# flap seam across the top
	Mk.box(lid, Vector3(size.x * 0.995, 0.002, 0.003), Color(0.25, 0.18, 0.1) if not fish else Color(0.6, 0.62, 0.65), Vector3(0, hy + 0.0005, 0))
	# packing tape over the seam and down both ends
	var tape := StandardMaterial3D.new()
	tape.albedo_color = Color(0.78, 0.62, 0.38, 0.75) if not fish else Color(0.2, 0.45, 0.85, 0.9)
	tape.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tape.roughness = 0.15
	tape.metallic_specular = 0.9
	Mk.box(lid, Vector3(size.x + 0.003, 0.0015, 0.05), tape, Vector3(0, hy + 0.0014, 0))
	for sx in [-1, 1]:
		Mk.box(lid, Vector3(0.0015, size.y * 0.45, 0.05), tape, Vector3(sx * (hx + 0.001), hy - size.y * 0.225, 0))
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
	if content.type == "product":
		StaticBatch.fuse(self, [lid])
		StaticBatch.fuse(lid)
	else:
		StaticBatch.fuse(self)

# ---------------------------------------------------------------- open box
const WALL := 0.006
var card: ShaderMaterial
var lid: Node3D
var inside: Node3D           # the open carton: walls, bottom, flaps and what is in it. Built when first opened
var flaps := []              # [pivot, axis, how far it folds]
var goods: Array = []        # MultiMeshes of the product
var open_k := 0.0
var want_open := false
var incoming := 0            # on their way back into the box
var _keep_open := 0.0

func set_open(on: bool) -> void:
	if on:
		_keep_open = 0.5       # stays open for a moment, so sweeping along a shelf doesn't make it flap
	if on == want_open or content.type != "product" or (not on and _keep_open > 0.0):
		return
	want_open = on
	if on and inside == null:
		_build_inside()
	if main.player.held == self:
		Sfx.play("carton", -13.0, 1.0 if on else 0.8)
	set_process(true)

func _ready() -> void:
	set_process(false)

func _process(delta: float) -> void:
	_keep_open -= delta
	if want_open and _keep_open <= 0.0:
		set_open(false)
	open_k = move_toward(open_k, 1.0 if want_open else 0.0, delta * 4.5)
	if inside == null:
		return
	if main.player.held == self:      # tipped towards you, so you can look in
		var lean := smoothstep(0.0, 1.0, open_k)
		rotation.x = 0.42 * lean
		position = Vector3(-0.06, 0.12, 0.0) * lean
	var shut := open_k <= 0.0
	lid.visible = shut
	label.visible = shut
	inside.visible = not shut
	for i in range(flaps.size()):
		# the two long flaps lie on top: they go first when opening, last when closing
		var k := smoothstep(0.0, 0.7, open_k) if i < 2 else smoothstep(0.3, 1.0, open_k)
		flaps[i][0].basis = Basis(flaps[i][1], k * flaps[i][2])
	if shut and not want_open:
		set_process(false)

func _build_inside() -> void:
	inside = Node3D.new()
	inside.visible = false
	add_child(inside)
	var g := Pen.new()
	var h := size * 0.5
	var c := Color.WHITE
	for sx in [-1.0, 1.0]:
		g.box(Vector3(WALL, size.y, size.z), Vector3(sx * (h.x - WALL * 0.5), 0, 0), c)
	for sz in [-1.0, 1.0]:
		g.box(Vector3(size.x - WALL * 2.0, size.y, WALL), Vector3(0, 0, sz * (h.z - WALL * 0.5)), c)
	g.box(Vector3(size.x - WALL * 2.0, WALL, size.z - WALL * 2.0), Vector3(0, -h.y + WALL * 0.5, 0), c)
	g.commit(inside, card)
	for q in [[Vector3(0, h.y, h.z), Vector3.RIGHT, 2.35, Vector3(size.x * 0.995, 0.004, h.z), Vector3(0, -0.002, -h.z * 0.5)],
			[Vector3(0, h.y, -h.z), Vector3.RIGHT, -2.35, Vector3(size.x * 0.995, 0.004, h.z), Vector3(0, -0.002, h.z * 0.5)],
			[Vector3(h.x, h.y - 0.005, 0), Vector3.BACK, -2.2, Vector3(h.z, 0.004, size.z * 0.97), Vector3(-h.z * 0.5, -0.002, 0)],
			[Vector3(-h.x, h.y - 0.005, 0), Vector3.BACK, 2.2, Vector3(h.z, 0.004, size.z * 0.97), Vector3(h.z * 0.5, -0.002, 0)]]:
		var piv := Node3D.new()
		piv.position = q[0]
		inside.add_child(piv)
		var m: ShaderMaterial = card.duplicate()
		m.set_shader_parameter("size", q[3])
		Mk.box(piv, q[3], m, q[4])
		flaps.append([piv, q[1], q[2]])
	for d in Shelf.item_parts(content.id):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = d[0]
		mm.instance_count = room()
		for k in range(mm.instance_count):
			mm.set_instance_transform(k, item_place(k) * d[3])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = d[1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		inside.add_child(mmi)
		goods.append(mm)
	_show_goods()

## [across, deep, layers, scale]: how the product is packed. Things too big for the carton are drawn smaller.
func _packing() -> Array:
	var one: Vector3 = Shelf.layout(Data.PRODUCTS[content.id])[2]
	if Data.PRODUCTS[content.id].cat == "Snacks":
		one = Vector3(0.1, 0.13, 0.05)
	var free := size - Vector3(0.03, 0.03, 0.03)
	var k := minf(1.0, minf(free.x / one.x, minf(free.y / one.y, free.z / one.z)))
	one *= k
	return [maxi(1, int(free.x / one.x)), maxi(1, int(free.z / one.z)), maxi(1, int(free.y / one.y)), k, one]

func room() -> int:
	var q := _packing()
	return q[0] * q[1] * q[2]

## Place of the k-th item in the carton, bottom layer first.
func item_place(k: int) -> Transform3D:
	var q := _packing()
	var one: Vector3 = q[4]
	var cx: float = (size.x - WALL * 2.0) / q[0]
	var cz: float = (size.z - WALL * 2.0) / q[1]
	@warning_ignore("integer_division")
	var layer: int = k / (q[0] * q[1])
	@warning_ignore("integer_division")
	var row: int = (k / q[0]) % q[1]
	return Transform3D(Basis.from_scale(Vector3.ONE * q[3]), Vector3((k % q[0] - (q[0] - 1) * 0.5) * cx,
		-size.y * 0.5 + WALL + layer * one.y, (row - (q[1] - 1) * 0.5) * cz))

## (a stocker's box empties one by one, its count is already right)
func show_left(n: int) -> void:
	for mm in goods:
		mm.visible_instance_count = clampi(n, 0, room())

func _show_goods() -> void:
	if goods.is_empty():
		return      # not opened yet
	var n := mini(int(content.count) - incoming, room())
	for mm in goods:
		mm.visible_instance_count = maxi(0, n)

## Where the item on top is right now, in the world.
func top_item() -> Transform3D:
	set_open(true)
	return global_transform * item_place(clampi(int(content.count), 1, room()) - 1)

## An item from the shelf comes back in.
func fly_back(pid: String, from: Transform3D, way_out: Vector3) -> void:
	set_open(true)
	incoming += 1
	var k := clampi(int(content.count), 0, room() - 1)
	var last := [from]
	ItemFlight.send(main, pid, from, way_out, func():
		if is_instance_valid(self) and is_inside_tree():
			last[0] = global_transform * item_place(k)
		return last[0], Vector3(0, 0.24, 0), func():
		if is_instance_valid(self):
			incoming -= 1
			_show_goods())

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
	_show_goods()
	label.text = title()
	label.pixel_size = minf(0.0025, size.x * 0.94 / maxf(1.0, label.text.length() * label.font_size * 0.56))      # stays on the lid

func consume(n: int) -> void:
	content.count -= n
	if content.count <= 0:
		if main.player.held == self and content.type == "product":
			_fold_away()
		queue_free()
		if main.player.held == self:
			main.player.held = null
			main.on_held_changed()
	else:
		refresh()

## The empty carton folds flat and drops out of your hands: no trip to a bin for every box.
func _fold_away() -> void:
	set_open(true)
	var flat := Node3D.new()
	main.add_child(flat)
	flat.global_transform = global_transform
	for mm in goods:
		mm.visible_instance_count = 0
	inside.visible = true
	remove_child(inside)
	flat.add_child(inside)
	var down: Vector3 = flat.position + Vector3(0, -0.75, 0)
	var bin: Recycling = main.recycling          # (the box itself is gone when the callback runs)
	var keep: bool = bin.wanted()      # a stocker will come and pick it up
	var feet: Vector3 = main.player.global_position + main.player.global_basis * Vector3(randf_range(0.2, 0.5), 0, randf_range(-0.1, 0.35))
	var tw := flat.create_tween()
	tw.tween_interval(0.12)
	tw.tween_property(inside, "scale", Vector3(1.12, 0.05, 1.12), 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(Sfx.play.bind("carton", -15.0, 1.25))
	if keep:
		tw.tween_callback(func():
			bin.lay_down(feet, flat.global_transform)
			flat.queue_free())
		return
	tw.tween_property(flat, "position", down, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(flat, "scale", flat.scale * 0.45, 0.26)
	tw.tween_callback(flat.queue_free)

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

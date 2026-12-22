extends Node3D
## Store shelf with labelled product slots.

const LEVEL_H := 0.42
const DEPTH := 0.5
const PEG := preload("res://shaders/pegboard.gdshader")

var main
var fdata: Dictionary
var sd: Dictionary
var spec: Dictionary
var W := 1.3
var levels := 3
var cols := 2
var slot_nodes := []
var tag_labels := []

func setup(p_main, p_fdata: Dictionary) -> void:
	main = p_main
	fdata = p_fdata
	sd = fdata.shelf
	spec = Data.FIXTURES[fdata.type]
	W = spec.w
	levels = spec.levels
	cols = spec.cols
	_build()
	for i in range(sd.slots.size()):
		refresh_slot(i)

func _build() -> void:
	var metal := Mk.mat(Color(0.8, 0.82, 0.85), 0.35, 0.7)
	var top := 0.12 + levels * LEVEL_H
	# gondola shelving: pegboard back, slotted steel uprights, shelves with a lip, kick plate
	var pb := ShaderMaterial.new()
	pb.shader = PEG
	Mk.box(self, Vector3(W - 0.032, top, 0.02), pb, Vector3(0, top * 0.5, -DEPTH * 0.5 + 0.012))   # fits between the side panels
	var slot_mat := Mk.mat(Color(0.12, 0.12, 0.13), 0.8)
	for sx in [-1, 1]:
		var x: float = sx * (W * 0.5 - 0.038)   # just inside the end panel: flush faces would flicker
		Mk.box(self, Vector3(0.04, top + 0.04, 0.05), metal, Vector3(x, (top + 0.04) * 0.5, -DEPTH * 0.5 + 0.03))
		for k in range(int(top / 0.05)):
			Mk.box(self, Vector3(0.008, 0.022, 0.002), slot_mat, Vector3(x, 0.05 + k * 0.05, -DEPTH * 0.5 + 0.056)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# triangular end panel
		Mk.box(self, Vector3(0.015, top, DEPTH), Mk.mat(Color(0.9, 0.91, 0.93), 0.5, 0.3), Vector3(sx * (W * 0.5 - 0.0075), top * 0.5, 0))
	var shelf_mat := Mk.mat(Color(0.93, 0.94, 0.95), 0.4, 0.4)
	for l in range(levels + 1):
		var y := 0.1 + l * LEVEL_H
		Mk.box(self, Vector3(W - 0.03, 0.02, DEPTH - 0.02), shelf_mat, Vector3(0, y, 0))
		# folded front edge that holds the price strips
		Mk.box(self, Vector3(W - 0.03, 0.045, 0.012), shelf_mat, Vector3(0, y - 0.012, DEPTH * 0.5 - 0.006))
		# brackets
		for sx in [-1, 1]:
			Mk.box(self, Vector3(0.012, 0.035, DEPTH - 0.08), metal, Vector3(sx * (W * 0.5 - 0.05), y - 0.027, -0.02))
	# store-blue kick plate with a ventilated toe recess
	Mk.box(self, Vector3(W - 0.004, 0.1, 0.012), Mk.mat(Color(0.12, 0.35, 0.6), 0.35, 0.4), Vector3(0, 0.05, DEPTH * 0.5 - 0.01))
	Mk.box(self, Vector3(W - 0.02, 0.012, 0.03), Mk.mat(Color(0.05, 0.05, 0.05), 0.9), Vector3(0, 0.006, DEPTH * 0.5 - 0.03))
	StaticBatch.fuse(self)
	for i in range(levels * cols):
		var n := Node3D.new()
		n.position = slot_pos(i)
		add_child(n)
		slot_nodes.append(n)
		var lb := Mk.label(self, "", 14, slot_pos(i) + Vector3(0, -0.035, DEPTH * 0.5 + 0.0075), Color(0.1, 0.1, 0.1))
		lb.outline_size = 0
		tag_labels.append(lb)
		Mk.box(self, Vector3(W / cols - 0.06, 0.04, 0.004), Mk.mat(Color(1, 0.98, 0.85), 0.3), slot_pos(i) + Vector3(0, -0.035, DEPTH * 0.5 + 0.002))
		Mk.box(self, Vector3(W / cols - 0.06, 0.006, 0.0045), Mk.mat(Color(0.85, 0.15, 0.1), 0.4), slot_pos(i) + Vector3(0, -0.017, DEPTH * 0.5 + 0.0035))
	var body := Mk.collider(self, Vector3(W, top, DEPTH), Vector3(0, top * 0.5, 0))
	body.set_meta("interact", self)

func slot_pos(i: int) -> Vector3:
	@warning_ignore("integer_division")
	var l := i / cols
	var c := i % cols
	return Vector3(-W * 0.5 + (c + 0.5) * W / cols, 0.1 + 0.0125 + l * LEVEL_H, 0)

func slot_at(hit: Vector3) -> int:
	var lp := to_local(hit)
	var c := clampi(int((lp.x + W * 0.5) / (W / cols)), 0, cols - 1)
	var l := clampi(int((lp.y - 0.1) / LEVEL_H), 0, levels - 1)
	return l * cols + c

func refresh_slot(i: int) -> void:
	var n: Node3D = slot_nodes[i]
	var s: Dictionary = sd.slots[i]
	# every sale refreshes every shelf: only touch the slots that really changed
	var sig := "%s|%d|%.2f" % [s.pid, int(s.count), Game.get_price(s.pid) if s.pid != "" else 0.0]
	if n.get_meta("sig", "") == sig:
		return
	n.set_meta("sig", sig)
	for c in n.get_children():
		c.queue_free()
	if s.pid == "":
		tag_labels[i].text = "(empty)"
		return
	var p: Dictionary = Data.PRODUCTS[s.pid]
	tag_labels[i].text = "%s  %s" % [p.name.left(18), Mk.money(Game.get_price(s.pid))]
	var cap := Data.slot_capacity(s.pid)
	var nx := 3
	var nz := 4
	var size := Vector3(0.07, 0.13, 0.07)
	match p.size:
		"m":
			nx = 2; nz = 3; size = Vector3(0.15, 0.17, 0.12)
		"l":
			nx = 1; nz = 3; size = Vector3(0.26, 0.24, 0.13)
		"xl":
			nx = 1; nz = 1; size = Vector3(0.48, 0.32, 0.36)
	var sw := W / cols - 0.06
	var spots := []
	for k in range(mini(int(s.count), cap)):
		@warning_ignore("integer_division")
		var iz := k / nx
		var ix := k % nx
		var x := -sw * 0.5 + (ix + 0.5) * sw / nx
		var z := DEPTH * 0.5 - 0.06 - iz * (DEPTH - 0.08) / nz
		spots.append(Vector3(x, 0, z))
	if not StaticBatch.enabled:
		for v in spots:
			make_item(n, p, size, v)
		return
	# one model of the product, drawn once per item standing in the slot
	var parts := _item_parts(s.pid, p, size)
	for d in parts:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = d[0]
		mm.instance_count = spots.size()
		for k in range(spots.size()):
			mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, spots[k]) * d[3])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = d[1]
		mmi.cast_shadow = d[2]
		n.add_child(mmi)
	if p.shape == "pot" and p.has("plant"):      # printed names, only where you can read them
		for k in range(mini(nx, spots.size())):
			var nl := ItemVis.cup_label(p.plant)
			nl.position += spots[k]
			nl.visibility_range_end = 6.0
			n.add_child(nl)

static var _parts_cache := {}

static func _item_parts(pid: String, p: Dictionary, size: Vector3) -> Array:
	if not _parts_cache.has(pid):
		var proto := Node3D.new()
		make_item(proto, p, size, Vector3.ZERO)
		_parts_cache[pid] = StaticBatch.bake(proto)
		proto.free()
	return _parts_cache[pid]

static func make_item(parent: Node3D, p: Dictionary, size: Vector3, pos: Vector3) -> void:
	var c: Color = p.color
	match p.shape:
		"bottle":
			Mk.cyl(parent, size.x * 0.45, size.x * 0.5, size.y * 0.8, c, pos + Vector3(0, size.y * 0.4, 0), 10)
			Mk.cyl(parent, size.x * 0.3, size.x * 0.3, size.y * 0.2, Color(0.95, 0.95, 0.95), pos + Vector3(0, size.y * 0.9, 0), 8)
			Mk.cyl(parent, size.x * 0.51, size.x * 0.51, size.y * 0.3, Color(0.97, 0.97, 0.97), pos + Vector3(0, size.y * 0.4, 0), 10)
		"bag":
			Mk.box(parent, Vector3(size.x, size.y, size.z * 0.6), c, pos + Vector3(0, size.y * 0.5, 0))
			Mk.box(parent, Vector3(size.x * 0.7, size.y * 0.35, size.z * 0.62), Color(0.97, 0.97, 0.97), pos + Vector3(0, size.y * 0.6, 0))
		"pot":
			if p.has("plant"):
				var pc := ItemVis.plant_cup(p.plant)   # the real plant in a clear lidded cup
				pc.position = pos
				parent.add_child(pc)
			else:
				Mk.cyl(parent, size.x * 0.35, size.x * 0.28, size.y * 0.35, Color(0.15, 0.15, 0.15), pos + Vector3(0, size.y * 0.17, 0), 8)
		"tank":
			Mk.box(parent, size * Vector3(0.95, 0.85, 0.9), Mk.clear_mat(Color(0.7, 0.9, 1.0, 0.35)), pos + Vector3(0, size.y * 0.43, 0))
			Mk.box(parent, Vector3(size.x * 0.95, size.y * 0.06, size.z * 0.9), Color(0.1, 0.1, 0.1), pos + Vector3(0, size.y * 0.88, 0))
		"decor":
			Mk.box(parent, size * Vector3(1, 0.9, 1), Color(0.85, 0.8, 0.7), pos + Vector3(0, size.y * 0.45, 0))
			Mk.sphere(parent, size.x * 0.3, c, pos + Vector3(0, size.y * 0.5, size.z * 0.4), Vector3(1, 1, 0.4), 8)
		_:
			Mk.box(parent, size, c, pos + Vector3(0, size.y * 0.5, 0))
			Mk.box(parent, Vector3(size.x * 1.01, size.y * 0.25, size.z * 1.01), Color(0.97, 0.97, 0.97), pos + Vector3(0, size.y * 0.7, 0))

func refresh_all() -> void:
	for i in range(sd.slots.size()):
		refresh_slot(i)

func is_empty() -> bool:
	for s in sd.slots:
		if int(s.count) > 0:
			return false
	return true

func slot_with(pid: String) -> int:
	for i in range(sd.slots.size()):
		if sd.slots[i].pid == pid and int(sd.slots[i].count) > 0:
			return i
	return -1

func take(i: int, n: int) -> int:
	var s: Dictionary = sd.slots[i]
	var k := mini(n, int(s.count))
	s.count = int(s.count) - k
	refresh_slot(i)
	return k

func add(i: int, pid: String, n: int) -> int:
	var s: Dictionary = sd.slots[i]
	if s.pid != "" and s.pid != pid and int(s.count) > 0:
		return 0
	s.pid = pid
	var k := mini(n, Data.slot_capacity(pid) - int(s.count))
	if k <= 0:
		return 0
	s.count = int(s.count) + k
	refresh_slot(i)
	return k

func approach_point() -> Vector3:
	return global_transform * Vector3(0, 0, DEPTH * 0.5 + 0.65)

func get_prompt(player, hit := Vector3.ZERO) -> String:
	var i := slot_at(hit)
	var s: Dictionary = sd.slots[i]
	var desc := "Empty slot" if s.pid == "" else "%s (%d/%d)" % [Data.PRODUCTS[s.pid].name, s.count, Data.slot_capacity(s.pid)]
	var box = player.held
	if box == null:
		if s.pid != "" and int(s.count) > 0:
			return desc + "   [E] Take 1 out   [F] Take all out   [R] Pack up shelf"
		if s.pid != "":
			return desc + "   [F] Clear label   [R] Pack up shelf"
		return desc + "   [R] Pack up shelf"
	if box.content.type != "product":
		return desc
	if s.pid == "" or s.pid == box.content.id or int(s.count) == 0:
		return desc + "   [E] Stock 1   [F] Take 1 back"
	return desc + "   (different product)"

func interact(player, action: String, hit := Vector3.ZERO) -> void:
	var i := slot_at(hit)
	var s: Dictionary = sd.slots[i]
	var box = player.held
	if action == "pack" and box == null:
		main.pack_fixture(self)
		return
	if box == null:
		if action == "secondary" and s.pid != "" and int(s.count) == 0:
			s.pid = ""
			refresh_slot(i)
		elif s.pid != "" and int(s.count) > 0 and action in ["interact", "secondary"]:
			# take items off the shelf into a box in your hands (E = one, F = the whole slot)
			var pid0: String = s.pid
			var n := take(i, 1 if action == "interact" else int(s.count))
			var nb = main.spawn_box({"type": "product", "id": pid0, "count": n}, player.global_position + Vector3(0, 1.0, 0))
			player.pick_up(nb)
			if int(s.count) == 0:
				s.pid = ""
				refresh_slot(i)
		return
	if box.content.type != "product":
		return
	var pid: String = box.content.id
	if action == "interact":
		if s.pid != "" and s.pid != pid and int(s.count) > 0:
			Game.emit_signal("notify", "This slot holds a different product. Take it out first (E / F with empty hands).", Color(1, 0.7, 0.4))
			return
		if add(i, pid, 1) == 1:
			box.consume(1)
		else:
			Game.emit_signal("notify", "This slot is full.", Color(1, 0.7, 0.4))
	elif action == "secondary" and s.pid == pid and int(s.count) > 0:
		take(i, 1)
		box.add_units(1)

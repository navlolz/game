class_name Shelf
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
	var metal := Mk.mat(Color(0.11, 0.105, 0.1), 0.4, 0.4)
	# the woodwork, the same walnut as the aquarium stands: every board cut from another place
	var g := Pen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(W * 1000.0) + levels
	var board := func(size: Vector3, pos: Vector3, lying: bool, bevel := 0.002, light := 0.5) -> void:
		g.box(size, pos, Color(clampf(light + rng.randf_range(-0.12, 0.12), 0.0, 1.0), rng.randf(), rng.randf(), 0.0 if lying else 1.0), bevel)
	var top := 0.12 + levels * LEVEL_H
	# gondola shelving: pegboard back, slotted steel uprights, shelves with a lip, kick plate
	var pb := ShaderMaterial.new()
	pb.shader = PEG
	pb.set_shader_parameter("color", Color(0.80, 0.71, 0.56))
	Mk.box(self, Vector3(W - 0.032, top, 0.02), pb, Vector3(0, top * 0.5, -DEPTH * 0.5 + 0.012))   # fits between the side panels
	# the back faces the aisle behind: upright boards in a frame
	var bz := -DEPTH * 0.5
	var n_boards := maxi(4, int(round(W / 0.14)))
	for k in range(n_boards):
		var bw := (W - 0.032) / n_boards
		board.call(Vector3(bw - 0.001, top - 0.002, 0.006), Vector3(-(W - 0.032) * 0.5 + bw * (k + 0.5), top * 0.5, bz), false, 0.0012, 0.42)
	for q in [[top - 0.03, 0.06], [0.08, 0.16]]:
		board.call(Vector3(W - 0.032, q[1], 0.006), Vector3(0, q[0], bz - 0.005), true, 0.0016, 0.55)
	var slot_mat := Mk.mat(Color(0.12, 0.12, 0.13), 0.8)
	for sx in [-1, 1]:
		var x: float = sx * (W * 0.5 - 0.038)   # just inside the end panel: flush faces would flicker
		Mk.box(self, Vector3(0.04, top + 0.04, 0.05), metal, Vector3(x, (top + 0.04) * 0.5, -DEPTH * 0.5 + 0.03))
		for k in range(int(top / 0.05)):
			Mk.box(self, Vector3(0.008, 0.022, 0.002), slot_mat, Vector3(x, 0.05 + k * 0.05, -DEPTH * 0.5 + 0.056)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# end panel
		board.call(Vector3(0.015, top, DEPTH), Vector3(sx * (W * 0.5 - 0.0075), top * 0.5, 0), false, 0.0025, 0.5)
	for l in range(levels + 1):
		var y := 0.1 + l * LEVEL_H
		board.call(Vector3(W - 0.03, 0.02, DEPTH - 0.02), Vector3(0, y, 0), true, 0.0, 0.6)
		# front edge that holds the price strips
		board.call(Vector3(W - 0.03, 0.045, 0.012), Vector3(0, y - 0.012, DEPTH * 0.5 - 0.006), true, 0.0022, 0.5)
		# brackets
		for sx in [-1, 1]:
			Mk.box(self, Vector3(0.012, 0.035, DEPTH - 0.08), metal, Vector3(sx * (W * 0.5 - 0.05), y - 0.027, -0.02))
	# dark kick plate with a ventilated toe recess
	Mk.box(self, Vector3(W - 0.004, 0.1, 0.012), Mk.mat(Color(0.06, 0.055, 0.05), 0.5, 0.1), Vector3(0, 0.05, DEPTH * 0.5 - 0.01))
	Mk.box(self, Vector3(W - 0.02, 0.012, 0.03), Mk.mat(Color(0.05, 0.05, 0.05), 0.9), Vector3(0, 0.006, DEPTH * 0.5 - 0.03))
	# a warm strip light under the front edge of each shelf
	var strip := Mk.lit_mat(Color(1.0, 0.85, 0.6), 1.6)
	for l in range(1, levels + 1):
		Mk.box(self, Vector3(W - 0.1, 0.008, 0.02), strip, Vector3(0, 0.1 + l * LEVEL_H - 0.016, DEPTH * 0.5 - 0.04))
	_build_header(top, board)
	StaticBatch.fuse(self)
	Surf.dress(self)
	g.commit(self, StandBuild.wood(false))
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

const HEADER_FONT := preload("res://assets/righteous.woff2")
const HEADERS := {"Food": "FISH FOOD", "Filters": "FILTERS", "Heaters": "HEATERS", "Care": "TANK CARE", "Reef": "REEF KEEPING",
	"Substrate": "GRAVEL & SAND", "Lighting": "TANK LIGHTS", "Decor": "DECORATIONS", "Plants": "LIVE PLANTS", "Accessories": "ACCESSORIES"}
var header_labels := []

## The sign on top names whatever you put on the shelf.
func _build_header(top: float, board: Callable) -> void:
	var y := top + 0.17
	board.call(Vector3(W - 0.06, 0.2, 0.05), Vector3(0, y, 0.0), true, 0.004, 0.5)
	for s in [-1, 1]:
		Mk.box(self, Vector3(0.03, 0.1, 0.03), Mk.mat(Color(0.1, 0.1, 0.11), 0.4, 0.5), Vector3(s * (W * 0.5 - 0.1), top + 0.04, 0.0))
		Mk.box(self, Vector3(W - 0.09, 0.17, 0.004), Mk.mat(Color(0.62, 0.47, 0.24), 0.35, 0.5), Vector3(0, y, s * 0.0265))
		Mk.box(self, Vector3(W - 0.115, 0.145, 0.004), Mk.mat(Color(0.075, 0.08, 0.085), 0.4), Vector3(0, y, s * 0.029))
		var l := Mk.lit_label(self, "", 52, Vector3(0, y, s * 0.033))
		l.rotation.y = 0.0 if s > 0 else PI
		header_labels.append(l)

func _refresh_header() -> void:
	if header_labels.is_empty():
		return
	var count := {}
	var best := ""
	for s in sd.slots:
		if s.pid != "" and Data.PRODUCTS.has(s.pid):
			var c: String = Data.PRODUCTS[s.pid].cat
			count[c] = count.get(c, 0) + 1
			if best == "" or count[c] > count[best]:
				best = c
	var text: String = Game.store_name.to_upper() if best == "" else HEADERS.get(best, best.to_upper())
	if header_labels[0].text == text:
		return
	var wide := HEADER_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 52).x
	for l in header_labels:
		l.text = text
		l.pixel_size = minf(0.002, (W - 0.24) / maxf(wide, 1.0))

func is_vending() -> bool:
	return false

func slot_pos(i: int) -> Vector3:
	@warning_ignore("integer_division")
	var l := i / cols
	var c := i % cols
	return Vector3(-W * 0.5 + (c + 0.5) * W / cols, 0.1 + 0.0125 + l * LEVEL_H, 0)

## Shelves take everything except snacks (those need the vending machine).
func accepts(pid: String) -> bool:
	return Data.PRODUCTS[pid].cat != "Snacks"

func slot_at(hit: Vector3) -> int:
	var lp := to_local(hit)
	var c := clampi(int((lp.x + W * 0.5) / (W / cols)), 0, cols - 1)
	var l := clampi(int((lp.y - 0.1) / LEVEL_H), 0, levels - 1)
	return l * cols + c

var flying := {}      # slot -> items that belong to it already but are still in the air

## How many are to be seen standing in a slot.
func shown(i: int) -> int:
	return maxi(0, int(sd.slots[i].count) - int(flying.get(i, 0)))

## [across, deep, size of one] for a product.
static func layout(p: Dictionary) -> Array:
	match p.size:
		"m": return [2, 3, Vector3(0.15, 0.17, 0.12)]
		"l": return [1, 3, Vector3(0.26, 0.24, 0.13)]
		"xl": return [1, 1, Vector3(0.48, 0.32, 0.36)]
	return [3, 4, Vector3(0.07, 0.13, 0.07)]

## Where the k-th item of a slot stands, seen from the slot.
func item_spot(pid: String, k: int) -> Vector3:
	var g := layout(Data.PRODUCTS[pid])
	var nx: int = g[0]
	var sw := W / cols - 0.06
	@warning_ignore("integer_division")
	return Vector3(-sw * 0.5 + (k % nx + 0.5) * sw / nx, 0, DEPTH * 0.5 - 0.06 - (k / nx) * (DEPTH - 0.08) / float(g[1]))

static func item_parts(pid: String) -> Array:
	return _item_parts(pid, Data.PRODUCTS[pid], layout(Data.PRODUCTS[pid])[2])

func front_z() -> float:
	return DEPTH * 0.5

## An item that has just been added to a slot arrives through the air instead of popping up there.
## Call before add(): the slot keeps showing one less until it lands.
func expect(i: int, n := 1) -> void:
	flying[i] = int(flying.get(i, 0)) + n

func unexpect(i: int, n := 1) -> void:
	flying[i] = maxi(0, int(flying.get(i, 0)) - n)
	refresh_slot(i)

func fly_in(i: int, pid: String, from: Transform3D, k: int, wait := 0.0) -> void:
	var spot := item_spot(pid, k)
	var goal: Transform3D = slot_nodes[i].global_transform * Transform3D(Basis.IDENTITY, spot)
	var gate := global_transform.basis * Vector3(0, 0.05, front_z() - spot.z + 0.14)
	ItemFlight.send(main, pid, from, Vector3(0, 0.24, 0), func(): return goal, gate, _landed.bind(i), wait)

func _landed(i: int) -> void:
	unexpect(i)
	Sfx.play_3d("place", to_global(slot_pos(i)), -16.0, randf_range(0.9, 1.15))

func refresh_slot(i: int) -> void:
	var n: Node3D = slot_nodes[i]
	var s: Dictionary = sd.slots[i]
	# every sale refreshes every shelf: only touch the slots that really changed
	var sig := "%s|%d|%.2f" % [s.pid, shown(i), Game.get_price(s.pid) if s.pid != "" else 0.0]
	if n.get_meta("sig", "") == sig:
		return
	n.set_meta("sig", sig)
	_refresh_header()
	for c in n.get_children():
		c.queue_free()
	if s.pid == "":
		tag_labels[i].text = "(empty)"
		return
	var p: Dictionary = Data.PRODUCTS[s.pid]
	tag_labels[i].text = "%s  %s" % [_short(p.name), Mk.money(Game.get_price(s.pid))]
	var size: Vector3 = layout(p)[2]
	var spots := []
	for k in range(mini(shown(i), Data.slot_capacity(s.pid))):
		spots.append(item_spot(s.pid, k))
	var nx: int = layout(p)[0]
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

## Name for the price strip: no brackets, cut at a whole word when it's too long.
static func _short(nm: String) -> String:
	nm = nm.get_slice(" (", 0)
	while nm.length() > 20 and nm.contains(" "):
		nm = nm.left(nm.rfind(" "))
	return nm.trim_suffix(" &")

static var _parts_cache := {}

static func _item_parts(pid: String, p: Dictionary, size: Vector3) -> Array:
	if not _parts_cache.has(pid):
		var proto := Node3D.new()
		make_item(proto, p, size, Vector3.ZERO)
		_parts_cache[pid] = StaticBatch.bake(proto)
		proto.free()
	return _parts_cache[pid]

static func make_item(parent: Node3D, p: Dictionary, size: Vector3, pos: Vector3) -> void:
	if p.has("plant"):
		var pc := ItemVis.plant_cup(p.plant)   # the real plant in a clear lidded cup
		pc.position = pos
		parent.add_child(pc)
	elif p.has("decor"):
		var d := ItemVis.decor_piece(p.decor, size * Vector3(1.6, 1.3, 1.1))
		d.position = pos
		parent.add_child(d)
	else:
		ItemArt.build(parent, p.id, p, size, pos)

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

## Standing at the back panel: nothing to reach from here.
func from_behind(player) -> bool:
	return to_local(player.global_position).z < -0.05

func get_prompt(player, hit := Vector3.ZERO) -> String:
	if from_behind(player):
		return "The back of a %s: go round to the front" % ("machine" if is_vending() else "shelf")
	var i := slot_at(hit)
	var s: Dictionary = sd.slots[i]
	var desc := "Empty slot" if s.pid == "" else "%s (%d/%d)" % [Data.PRODUCTS[s.pid].name, s.count, Data.slot_capacity(s.pid)]
	var box = player.held
	if box == null:
		if s.pid != "" and int(s.count) > 0:
			return desc + "   [E] Take 1 out   [F] Take all out   [V] Move   [R] Pack up " + ("machine" if is_vending() else "shelf")
		if s.pid != "":
			return desc + "   [F] Clear label   [V] Move   [R] Pack up " + ("machine" if is_vending() else "shelf")
		return desc + "   [V] Move   [R] Pack up " + ("machine" if is_vending() else "shelf")
	if box.content.type != "product":
		return desc
	if not accepts(box.content.id):
		return desc + ("   (snacks go in the vending machine)" if not is_vending() else "   (snacks only)")
	if s.pid == "" or s.pid == box.content.id or int(s.count) == 0:
		if s.pid == box.content.id and int(s.count) > 0:
			return desc + ("" if int(s.count) >= Data.slot_capacity(s.pid) else "   [E] Stock (hold for more)") + "   [F] Take back"
		return desc + "   [E] Stock (hold for more)"
	return desc + "   (different product)"

## Holding the button down keeps stocking (or taking back) while you stay on the same slot.
func can_repeat(player, action: String, hit: Vector3, slot: int) -> bool:
	var box = player.held
	if box == null or not is_instance_valid(box) or box.content.type != "product" or slot_at(hit) != slot:
		return false
	var s: Dictionary = sd.slots[slot]
	if s.pid != box.content.id:
		return false
	return int(s.count) < Data.slot_capacity(s.pid) if action == "interact" else (action == "secondary" and int(s.count) > 0)

func interact(player, action: String, hit := Vector3.ZERO) -> void:
	if from_behind(player):
		return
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
	if not accepts(pid):
		if action == "interact":
			Game.emit_signal("notify", "The vending machine only takes snacks." if is_vending()
				else "Snacks are sold from a Snack Vending Machine (computer > Furniture).", Color(1, 0.7, 0.4))
		return
	if action == "interact":
		if s.pid != "" and s.pid != pid and int(s.count) > 0:
			Game.emit_signal("notify", "This slot holds a different product. Take it out first (E / F with empty hands).", Color(1, 0.7, 0.4))
			return
		var from: Transform3D = box.top_item()
		expect(i)
		if add(i, pid, 1) == 1:
			fly_in(i, pid, from, int(s.count) - 1)
			box.consume(1)
		else:
			unexpect(i)
			Game.emit_signal("notify", "This slot is full.", Color(1, 0.7, 0.4))
	elif action == "secondary" and s.pid == pid and int(s.count) > 0:
		var spot: Transform3D = slot_nodes[i].global_transform * Transform3D(Basis.IDENTITY, item_spot(pid, int(s.count) - 1))
		take(i, 1)
		box.fly_back(pid, spot, global_transform.basis * Vector3(0, 0.05, front_z() - to_local(spot.origin).z + 0.14))
		box.add_units(1)

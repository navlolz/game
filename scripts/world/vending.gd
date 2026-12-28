extends "res://scripts/world/shelf.gd"
## Glass-front snack machine. Works like a shelf that only takes snacks: twelve wire spirals in four rows,
## stocked by hand (or by the stocker). Shoppers type a code and pay; the spiral turns, the row moves up,
## the front snack drops into the bin, and they take it out through the flap.

const D := 0.8
const H := 1.86
const F := D * 0.5           # front face
const SF := 0.24             # front edge of the shelves; snacks fall between here and the glass
const GX := -0.115           # middle of the glass; the coin panel is on the right
const GW := 0.69
const ROW0 := 0.55
const ROW_H := 0.3
const CELL := 0.225
const STEP := 0.066          # one snack = one turn of the spiral
const PX := 0.35             # coin panel
const PAD := Vector2(0.15, 0.23)
const PAD_Y := 1.385
const STAND := Vector3(0.07, 0, F + 0.56)
const KEYS := "A12B34C56D78.90"

static var _shell: Array = []
static var _coil: ArrayMesh

var user = null              # the shopper at the machine
var screen: Label3D
var key_glow: MeshInstance3D
var key_t := 0.0
var screen_t := 0.0
var flap: Node3D
var flap_to := 0.0
var coils: MultiMesh
var sold: Node3D             # the snack on its way out
var sold_row := -1
var sold_t := 0.0
var fall := 0.0
var bounces := 0

func _build() -> void:
	if _shell.is_empty():
		var proto := Node3D.new()
		_model(proto)
		StaticBatch.fuse(proto)
		_shell = StaticBatch.bake(proto)
		Surf.dress_parts(_shell)
		proto.free()
		var w := Pen.new()
		var pts := []
		for k in range(8 * 14 + 1):
			var a := TAU * k / 14.0
			pts.append(Vector3(sin(a) * 0.082, -cos(a) * 0.082, SF - 0.005 - STEP * k / 14.0))
		w.tube(pts, 0.0022, Color(0.8, 0.82, 0.85), 4)
		var tmp := Node3D.new()
		_coil = w.commit(tmp, Pen.mat(0.25, 0.8)).mesh
		tmp.free()
	for part in _shell:
		var mi := Mk._mi(part[0], part[1], Vector3.ZERO, self)
		mi.transform = part[3]
		mi.cast_shadow = part[2]
	coils = MultiMesh.new()
	coils.transform_format = MultiMesh.TRANSFORM_3D
	coils.mesh = _coil
	coils.instance_count = levels * cols
	for i in range(levels * cols):
		_turn(i, 0.0)
	var ci := MultiMeshInstance3D.new()
	ci.multimesh = coils
	ci.material_override = Pen.mat(0.25, 0.8)
	ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ci)
	var glass := Mk.box(self, Vector3(GW, 1.27, 0.006), Mk.clear_mat(Color(0.8, 0.92, 1.0, 0.07)), Vector3(GX, 1.115, F - 0.025))
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# push flap: smoked plastic hanging from its top edge
	flap = Node3D.new()
	flap.position = Vector3(0, 0.425, F - 0.028)
	add_child(flap)
	var fl := Mk.box(flap, Vector3(0.67, 0.205, 0.006), Mk.clear_mat(Color(0.12, 0.13, 0.16, 0.45)), Vector3(0, -0.105, 0))
	fl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var push_l := Mk.label(flap, "PUSH", 30, Vector3(0, -0.15, 0.005), Color(0.95, 0.95, 0.95))
	push_l.outline_size = 0
	push_l.pixel_size = 0.0011
	push_l.visibility_range_end = 6.0
	screen = Mk.label(self, "", 24, Vector3(PX, 1.62, F + 0.0065), Color(1.0, 0.62, 0.12))
	screen.pixel_size = 0.0011
	screen.outline_size = 0
	screen.visibility_range_end = 8.0
	key_glow = Mk.box(self, Vector3(0.05, 0.046, 0.02), Mk.mat(Color(0.75, 1.0, 0.85, 0.6), 0.5, 0.0, 1.2), Vector3.ZERO)
	key_glow.visible = false
	_idle_screen()
	for i in range(levels * cols):
		var n := Node3D.new()
		n.position = slot_pos(i)
		add_child(n)
		slot_nodes.append(n)
		var lb := Mk.label(self, "", 13, slot_pos(i) + Vector3(0, -0.029, SF + 0.009), Color(0.08, 0.08, 0.1))
		lb.outline_size = 0
		lb.pixel_size = 0.0011
		lb.visibility_range_end = 6.0
		tag_labels.append(lb)
	var body := Mk.collider(self, Vector3(W, H, D), Vector3(0, H * 0.5, 0))
	body.set_meta("interact", self)

func _turn(i: int, a: float) -> void:
	coils.set_instance_transform(i, Transform3D(Basis(Vector3.BACK, a), slot_pos(i) + Vector3(0, 0.088, 0)))

static func _model(at: Node3D) -> void:
	var red := Color(0.72, 0.26, 0.06)
	var dark := Color(0.075, 0.05, 0.04)
	var grey := Color(0.17, 0.095, 0.06)
	var steel := Color(0.72, 0.74, 0.77)
	var W := 1.0
	var hw := W * 0.5
	var p := Pen.new()
	# cabinet: back, sides, top, floor of the snack compartment, levelling feet
	p.box(Vector3(W, H - 0.06, 0.03), Vector3(0, H * 0.5 + 0.03, -F + 0.015), dark, 0.005)
	for sx in [-1.0, 1.0]:
		p.box(Vector3(0.03, H - 0.06, D - 0.004), Vector3(sx * (hw - 0.015), H * 0.5 + 0.03, 0), red, 0.012)
	p.box(Vector3(W - 0.05, 0.03, D - 0.02), Vector3(0, H - 0.016, 0), red, 0.005)
	p.box(Vector3(W - 0.06, 0.4, 0.44), Vector3(0, 0.27, -0.14), dark)
	p.box(Vector3(W - 0.06, 0.13, D - 0.1), Vector3(0, 0.135, -0.02), dark)
	for sx in [-1.0, 1.0]:
		p.box(Vector3(0.14, 0.27, 0.27), Vector3(sx * (hw - 0.1), 0.335, 0.215), dark)
		for sz in [-1.0, 1.0]:
			p.tube([Vector3(sx * (hw - 0.08), 0.0, sz * (F - 0.08)), Vector3(sx * (hw - 0.08), 0.07, sz * (F - 0.08))], 0.018, steel, 10)
			p.tube([Vector3(sx * (hw - 0.08), 0.0, sz * (F - 0.08)), Vector3(sx * (hw - 0.08), 0.012, sz * (F - 0.08))], 0.034, dark, 12)
	p.box(Vector3(0.72, 0.004, 0.25), Vector3(0, 0.203, 0.22), grey)                     # bin floor
	# door: a frame round the glass, the panel and a lower fascia, one seam between door and cabinet
	p.box(Vector3(0.05, 1.33, 0.06), Vector3(GX - GW * 0.5 - 0.015, 1.115, F - 0.024), dark, 0.01)
	p.box(Vector3(0.24, 1.33, 0.05), Vector3(PX, 1.115, F - 0.024), grey, 0.008)
	p.box(Vector3(W - 0.062, 0.05, 0.06), Vector3(0, 0.452, F - 0.0245), dark, 0.01)
	p.box(Vector3(W - 0.062, 0.05, 0.06), Vector3(0, 1.758, F - 0.0245), dark, 0.01)
	p.box(Vector3(W - 0.062, 0.12, 0.048), Vector3(0, 0.12, F - 0.0255), red, 0.008)
	for sx in [-1.0, 1.0]:
		p.box(Vector3(0.12, 0.25, 0.048), Vector3(sx * (hw - 0.091), 0.303, F - 0.0255), red, 0.004)
	p.box(Vector3(0.7, 0.028, 0.06), Vector3(0, 0.193, F - 0.02), steel, 0.008)                # lip of the bin
	for i in range(9):                                                                          # cooling vent
		p.box(Vector3(0.05, 0.006, 0.004), Vector3(-0.28 + i * 0.07, 0.115, F), dark)
		p.box(Vector3(0.05, 0.006, 0.004), Vector3(-0.28 + i * 0.07, 0.098, F), dark)
	for y in [0.25, 1.62]:                                                                      # hinges
		p.tube([Vector3(-hw - 0.004, y - 0.05, F - 0.052), Vector3(-hw - 0.004, y + 0.05, F - 0.052)], 0.011, steel, 10)
	# T-handle lock in its round recess
	p.at = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(PX, 0.6, F))
	p.lathe([[0.034, -0.002], [0.034, 0.005], [0.029, 0.007], [0.027, 0.002], [0, 0.002]], steel, 24)
	p.lathe([[0.012, 0.002], [0.012, 0.018], [0, 0.018]], steel, 14)
	p.at = Transform3D()
	p.box(Vector3(0.012, 0.05, 0.01), Vector3(PX, 0.6, F + 0.018), steel, 0.004)
	# inside: light liner, trays with raised dividers, price rails
	p.box(Vector3(GW + 0.03, 1.3, 0.006), Vector3(GX, 1.115, -F + 0.036), Color(0.9, 0.92, 0.95))
	for sx in [-1.0, 1.0]:
		p.box(Vector3(0.012, 1.3, D - 0.1), Vector3(GX + sx * (GW * 0.5 - 0.002), 1.115, -0.02), Color(0.86, 0.88, 0.92))
	for l in range(4):
		var y := ROW0 + l * ROW_H
		var dz := SF + F - 0.04
		p.box(Vector3(GW - 0.03, 0.012, dz), Vector3(GX, y - 0.006, SF - dz * 0.5), Color(0.62, 0.64, 0.67))
		p.box(Vector3(GW - 0.03, 0.042, 0.006), Vector3(GX, y - 0.03, SF + 0.004), Color(0.97, 0.96, 0.9))
		p.box(Vector3(GW - 0.03, 0.004, 0.011), Vector3(GX, y - 0.007, SF + 0.005), steel)
		p.box(Vector3(GW - 0.03, 0.004, 0.011), Vector3(GX, y - 0.053, SF + 0.005), steel)
		for c in range(4):
			p.box(Vector3(0.003, 0.05, dz - 0.01), Vector3(GX + (c - 1.5) * CELL, y + 0.025, SF - 0.005 - dz * 0.5), steel)
	# coin panel hardware: display bezel, keypad bezel, card reader, note slot, coin slot, return button and cup
	p.box(Vector3(0.2, 0.085, 0.008), Vector3(PX, 1.62, F + 0.0005), dark, 0.004)
	p.box(Vector3(0.18, 0.064, 0.003), Vector3(PX, 1.62, F + 0.0045), Color(0.03, 0.015, 0.005))
	p.box(Vector3(PAD.x + 0.02, PAD.y + 0.02, 0.008), Vector3(PX, PAD_Y, F + 0.0005), Color(0.5, 0.51, 0.54), 0.004)
	p.box(Vector3(0.16, 0.107, 0.03), Vector3(PX, 1.185, F + 0.01), dark, 0.008)
	p.box(Vector3(0.075, 0.006, 0.02), Vector3(PX, 1.128, F + 0.02), steel, 0.002)
	p.box(Vector3(0.13, 0.075, 0.024), Vector3(PX, 0.99, F + 0.006), dark, 0.01)
	p.box(Vector3(0.082, 0.006, 0.004), Vector3(PX, 0.99, F + 0.0185), Color(0.25, 1.0, 0.45))
	p.box(Vector3(0.036, 0.055, 0.008), Vector3(PX - 0.05, 0.822, F + 0.004), steel, 0.003)
	p.box(Vector3(0.004, 0.034, 0.003), Vector3(PX - 0.05, 0.822, F + 0.0085), dark)
	p.at = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(PX + 0.05, 0.822, F))
	p.lathe([[0.019, 0.0], [0.019, 0.008], [0.014, 0.01], [0.014, 0.006], [0, 0.006]], steel, 20)
	p.at = Transform3D()
	p.box(Vector3(0.1, 0.055, 0.01), Vector3(PX, 0.68, F + 0.001), steel, 0.004)
	p.box(Vector3(0.078, 0.036, 0.003), Vector3(PX, 0.68, F + 0.006), dark)
	p.commit(at, Pen.mat(0.36))
	p = Pen.new()
	for q in [[Vector3(GX - GW * 0.5 + 0.004, 0.482, 0), Vector3(GX - GW * 0.5 + 0.004, 1.728, 0)], [Vector3(GX + GW * 0.5 - 0.004, 0.482, 0), Vector3(GX + GW * 0.5 - 0.004, 1.728, 0)],
			[Vector3(GX - GW * 0.5, 0.482, 0), Vector3(GX + GW * 0.5, 0.482, 0)], [Vector3(GX - GW * 0.5, 1.728, 0), Vector3(GX + GW * 0.5, 1.728, 0)],
			[Vector3(-hw + 0.012, 0.06, 0), Vector3(-hw + 0.012, H, 0)], [Vector3(hw - 0.012, 0.06, 0), Vector3(hw - 0.012, H, 0)],
			[Vector3(-hw + 0.02, H + 0.008, 0), Vector3(hw - 0.02, H + 0.008, 0)], [Vector3(-hw + 0.02, H + 0.268, 0), Vector3(hw - 0.02, H + 0.268, 0)]]:
		p.tube([q[0] + Vector3(0, 0, F + 0.003), q[1] + Vector3(0, 0, F + 0.003)], 0.009, Color(0.86, 0.87, 0.89), 10)
	p.commit(at, Pen.mat(0.15, 0.95))
	p = Pen.new()
	# printed parts: keys, card reader face, instructions, sides
	var g := ItemArt.pen()
	for k in range(15):
		var kp := _key_pos(k)
		p.box(Vector3(0.043, 0.039, 0.01), kp, Color(0.9, 0.91, 0.93), 0.004)
		_print(g, "vend_pad", kp + Vector3(0, 0, 0.0056), 0.037, 0.033, Basis.IDENTITY,
			Rect2((k % 3 + 0.08) / 3.0, (k / 3 + 0.08) / 5.0, 0.84 / 3.0, 0.84 / 5.0))
	_print(g, "vend_pay", Vector3(PX, 1.193, F + 0.0256), 0.142, 0.086, Basis.IDENTITY)
	_print(g, "vend_info", Vector3(PX, 0.895, F + 0.0016), 0.19, 0.335, Basis.IDENTITY)
	for sx in [-1.0, 1.0]:
		_print(g, "vend_side", Vector3(sx * (hw + 0.001), 0.95, 0), D - 0.06, 1.62, Basis(Vector3.UP, sx * PI * 0.5))
	g.commit(at, ItemArt.material())
	g = ItemArt.pen()
	p.commit(at, Pen.mat(0.36))
	p = Pen.new()
	# lit header with a rounded housing
	var hh := 0.275
	var hy := H + hh * 0.5
	p.box(Vector3(W, hh + 0.02, 0.2), Vector3(0, hy, F - 0.11), dark, 0.025)
	p.commit(at, Pen.mat(0.4))
	p = Pen.new()
	_print(g, "vend_top", Vector3(0, hy, F - 0.008), W - 0.05, hh - 0.03, Basis.IDENTITY)
	var lit := ItemArt.material().duplicate() as StandardMaterial3D
	lit.emission_enabled = true
	lit.emission_texture = ItemArt.LABELS
	lit.emission = Color.BLACK
	lit.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	lit.emission_energy_multiplier = 0.55
	g.commit(at, lit)
	g = ItemArt.pen()
	# LED strips up both sides of the glass
	for sx in [-1.0, 1.0]:
		p.box(Vector3(0.01, 1.24, 0.014), Vector3(GX + sx * (GW * 0.5 - 0.014), 1.115, F - 0.05), Color.WHITE, 0.003)
	p.commit(at, Mk.mat(Color(1.0, 0.95, 0.82), 0.3, 0.0, 1.5))
	p = Pen.new()

static func _key_pos(k: int) -> Vector3:
	return Vector3(PX + (k % 3 - 1) * PAD.x / 3.0, PAD_Y + (2 - k / 3) * PAD.y / 5.0, F + 0.009)

static func _print(g: Pen, id: String, at: Vector3, w: float, h: float, b: Basis, part := Rect2(0, 0, 1, 1)) -> void:
	var x := b.x * w * 0.5
	var y := Vector3(0, h * 0.5, 0)
	g.quad(at - x - y, at + x - y, at + x + y, at - x + y, b.z, Color.WHITE, ItemArt.tile(id, part))

func slot_pos(i: int) -> Vector3:
	@warning_ignore("integer_division")
	var l := levels - 1 - i / cols        # numbered from the top row, like a real one
	return Vector3(GX + (i % cols - (cols - 1) * 0.5) * CELL, ROW0 + l * ROW_H, 0)

func slot_at(hit: Vector3) -> int:
	var lp := to_local(hit)
	var c := clampi(int((lp.x - GX + cols * 0.5 * CELL) / CELL), 0, cols - 1)
	var l := clampi(int((lp.y - ROW0) / ROW_H), 0, levels - 1)
	return (levels - 1 - l) * cols + c

func is_vending() -> bool:
	return true

func accepts(pid: String) -> bool:
	return Data.PRODUCTS[pid].cat == "Snacks"

func approach_point() -> Vector3:
	return to_global(STAND)

func item_spot(_pid: String, k: int) -> Vector3:
	return Vector3(0, 0.007, SF - 0.038 - k * STEP)

func front_z() -> float:
	return F

func refresh_slot(i: int) -> void:
	var n: Node3D = slot_nodes[i]
	var s: Dictionary = sd.slots[i]
	var sig := "%s|%d|%.2f" % [s.pid, shown(i), Game.get_price(s.pid) if s.pid != "" else 0.0]
	if n.get_meta("sig", "") == sig:
		return
	n.set_meta("sig", sig)
	for c in n.get_children():
		c.queue_free()
	tag_labels[i].text = "%s  %s" % [code(i), Mk.money(Game.get_price(s.pid)) if s.pid != "" else "- - -"]
	if s.pid == "" or shown(i) <= 0:
		return
	for d in _item_parts(s.pid, Data.PRODUCTS[s.pid], Vector3.ZERO):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = d[0]
		mm.instance_count = shown(i)
		for k in range(shown(i)):
			mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, item_spot(s.pid, k)) * d[3])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = d[1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mmi)

func get_prompt(player, hit := Vector3.ZERO) -> String:
	return ("NO POWER   " if Game.power_out else "") + super(player, hit)

# ------------------------------------------------------------------ selling
func code(i: int) -> String:
	return "%s%d" % ["ABCD"[i / cols], i % cols + 1]

func busy() -> bool:
	return is_instance_valid(sold) or (user != null and is_instance_valid(user) and user.state == "snack" and user.target_node == self)

## Rows a shopper could buy from right now.
func on_sale() -> Array:
	var out := []
	if not Game.power_out:
		for i in range(sd.slots.size()):
			if sd.slots[i].pid != "" and int(sd.slots[i].count) > 0:
				out.append(i)
	return out

func _show(t: String, secs := 0.0) -> void:
	screen.text = t
	screen_t = secs

func _idle_screen() -> void:
	_show("" if Game.power_out else "MAKE A\nSELECTION")

## One key of the code: which = 0 the letter, 1 the number.
func press(i: int, which: int) -> void:
	var c := code(i)
	key_glow.position = _key_pos(KEYS.find(c[which]))
	key_glow.visible = true
	key_t = 0.18
	Sfx.play_3d("beep", to_global(Vector3(PX, PAD_Y, F)), -16.0, 1.1 + which * 0.12)
	_show(c[0] if which == 0 else "%s   %s" % [c, Mk.money(Game.get_price(sd.slots[i].pid))])

## Paid: the spiral starts turning. Returns the snack that will come out.
func vend(i: int) -> String:
	var pid: String = sd.slots[i].pid
	if take(i, 1) != 1:
		return ""
	Game.earn(Game.get_price(pid))
	Game.track("snacks_sold", 1)
	if is_instance_valid(sold):
		sold.queue_free()
	sold = ItemVis.product(pid)
	sold.position = slot_pos(i) + Vector3(0, 0.007, SF - 0.038)
	add_child(sold)
	sold_row = i
	sold_t = 0.0
	fall = 0.0
	bounces = 0
	slot_nodes[i].position.z = -STEP
	Sfx.play_3d("vend", to_global(slot_pos(i)), -9.0)
	_show("VENDING...")
	return pid

func landed() -> bool:
	return is_instance_valid(sold) and bounces >= 3

## Hand on the flap: 0 shut, 1 pushed right in.
func push(k: float) -> void:
	flap_to = k

func collect() -> Node3D:
	var n := sold if is_instance_valid(sold) else null
	sold = null
	return n

func done() -> void:
	user = null
	flap_to = 0.0
	if is_instance_valid(sold):
		sold.queue_free()
	_show("THANK YOU!", 3.0)

func _process(delta: float) -> void:
	if key_t > 0.0:
		key_t -= delta
		key_glow.visible = key_t > 0.0
	if screen_t > 0.0:
		screen_t -= delta
		if screen_t <= 0.0:
			_idle_screen()
	elif user == null and (screen.text == "") != Game.power_out:
		_idle_screen()
	flap.rotation.x = lerpf(flap.rotation.x, flap_to * 1.25, clampf(delta * 14.0, 0.0, 1.0))
	if sold_row >= 0 and sold_t < 1.1:
		# one full turn: the whole row moves up by one snack
		sold_t += delta
		var k := clampf(sold_t / 1.1, 0.0, 1.0)
		_turn(sold_row, TAU * k)
		slot_nodes[sold_row].position.z = -STEP * (1.0 - k)
		if is_instance_valid(sold):
			sold.position.z = SF - 0.038 + (STEP + 0.012) * k
			sold.rotation.x = 0.35 * smoothstep(0.75, 1.0, k)
		return
	if not is_instance_valid(sold) or bounces >= 3:
		return
	# over the edge: it tips forward and drops down the chute behind the glass
	fall += 9.8 * delta
	sold.position.y -= fall * delta
	sold.position.z = move_toward(sold.position.z, 0.3, delta * 0.4)
	var low := smoothstep(0.75, 0.3, sold.position.y)
	sold.rotation.x = lerpf(sold.rotation.x, PI * 0.5, clampf(delta * (2.0 + low * 14.0), 0.0, 1.0))
	if sold.position.y < 0.5:
		sold.position.x = lerpf(sold.position.x, 0.2, clampf(delta * 7.0, 0.0, 1.0))
		sold.position.z = lerpf(sold.position.z, 0.18, clampf(delta * 8.0, 0.0, 1.0))
	if sold.position.y < 0.24:
		sold.position.y = 0.24
		if bounces == 0:
			Sfx.play_3d("thunk", to_global(Vector3(0, 0.3, F)), -5.0, randf_range(0.92, 1.08))
			_show("PLEASE TAKE\nYOUR SNACK")
		bounces += 1
		fall *= -0.28
		if bounces >= 3:
			sold.rotation.x = PI * 0.5

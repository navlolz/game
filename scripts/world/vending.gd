extends "res://scripts/world/shelf.gd"
## Glass-front snack machine. Works like a shelf that only takes snacks: twelve wire spirals in four rows,
## stocked by hand (or by the stocker). Shoppers buy straight from it, the money goes to the store.

const D := 0.74
const H := 1.86
const GX := -0.115           # middle of the glass; the coin panel is on the right
const GW := 0.69
const ROW0 := 0.55
const ROW_H := 0.3
const CELL := 0.225

static var _shell: Array = []
var _drops := []             # snacks on their way down: [node, slot height, speed]

func _build() -> void:
	if _shell.is_empty():
		var proto := Node3D.new()
		_model(proto)
		StaticBatch.fuse(proto)
		_shell = StaticBatch.bake(proto)
		proto.free()
	for part in _shell:
		var mi := Mk._mi(part[0], part[1], Vector3.ZERO, self)
		mi.transform = part[3]
		mi.cast_shadow = part[2]
	var glass := Mk.box(self, Vector3(GW, 1.27, 0.006), Mk.clear_mat(Color(0.8, 0.92, 1.0, 0.07)), Vector3(GX, 1.115, D * 0.5 - 0.025))
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var t := Mk.label(self, "INSERT COINS", 20, Vector3(W * 0.5 - 0.15, 1.6, D * 0.5 + 0.0065), Color(0.3, 1.0, 0.5))
	t.pixel_size = 0.0011
	t.outline_size = 0
	t.visibility_range_end = 6.0
	for i in range(levels * cols):
		var n := Node3D.new()
		n.position = slot_pos(i)
		add_child(n)
		slot_nodes.append(n)
		var lb := Mk.label(self, "", 13, slot_pos(i) + Vector3(0, -0.029, D * 0.5 - 0.0545), Color(0.08, 0.08, 0.1))
		lb.outline_size = 0
		lb.pixel_size = 0.0011
		lb.visibility_range_end = 6.0
		tag_labels.append(lb)
	var body := Mk.collider(self, Vector3(W, H, D), Vector3(0, H * 0.5, 0))
	body.set_meta("interact", self)

func _model(at: Node3D) -> void:
	var red := Color(0.72, 0.06, 0.14)
	var dark := Color(0.09, 0.09, 0.11)
	var steel := Color(0.72, 0.74, 0.77)
	var p := Pen.new()
	var hw := W * 0.5
	var f := D * 0.5
	# cabinet: back, sides, top, base
	p.box(Vector3(W, H - 0.06, 0.03), Vector3(0, H * 0.5 + 0.03, -f + 0.015), dark, 0.005)
	for sx in [-1.0, 1.0]:
		p.box(Vector3(0.03, H - 0.06, D), Vector3(sx * (hw - 0.015), H * 0.5 + 0.03, 0), red, 0.012)
	p.box(Vector3(W - 0.05, 0.03, D - 0.02), Vector3(0, H - 0.016, 0), red, 0.005)
	p.box(Vector3(W - 0.06, 0.4, D - 0.1), Vector3(0, 0.27, -0.03), dark)
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			p.box(Vector3(0.07, 0.06, 0.07), Vector3(sx * (hw - 0.08), 0.03, sz * (f - 0.08)), dark, 0.01)
	# door frame round the glass, the coin panel, header and lower panel with the pick-up bin
	p.box(Vector3(0.05, 1.33, 0.05), Vector3(GX - GW * 0.5 - 0.015, 1.115, f - 0.024), dark, 0.006)
	p.box(Vector3(0.24, 1.33, 0.05), Vector3(hw - 0.15, 1.115, f - 0.024), Color(0.13, 0.13, 0.16), 0.008)
	p.box(Vector3(W - 0.062, 0.06, 0.05), Vector3(0, 0.455, f - 0.0245), dark, 0.006)
	p.box(Vector3(W - 0.062, 0.05, 0.05), Vector3(0, 1.758, f - 0.0245), dark, 0.004)
	p.box(Vector3(W - 0.062, 0.12, 0.048), Vector3(0, 0.12, f - 0.0255), red, 0.008)
	for sx in [-1.0, 1.0]:
		p.box(Vector3(0.12, 0.25, 0.048), Vector3(sx * (hw - 0.091), 0.303, f - 0.0255), red, 0.004)
	p.box(Vector3(W - 0.3, 0.03, 0.05), Vector3(0, 0.192, f - 0.023), steel, 0.006)
	p.box(Vector3(W - 0.3, 0.2, 0.012), Vector3(0, 0.315, f - 0.045), Color(0.2, 0.2, 0.23), 0.004, Basis(Vector3.RIGHT, 0.16))     # push flap
	p.box(Vector3(0.24, 0.016, 0.02), Vector3(0, 0.25, f - 0.03), steel, 0.004)
	# inside: light liner, shelves, price strips
	p.box(Vector3(W - 0.07, 1.3, 0.006), Vector3(0, 1.115, -f + 0.036), Color(0.9, 0.92, 0.95))
	p.box(Vector3(0.012, 1.3, D - 0.1), Vector3(GX - GW * 0.5 + 0.002, 1.115, -0.02), Color(0.86, 0.88, 0.92))
	p.box(Vector3(0.012, 1.3, D - 0.1), Vector3(GX + GW * 0.5 - 0.002, 1.115, -0.02), Color(0.86, 0.88, 0.92))
	for l in range(levels):
		var y := ROW0 + l * ROW_H
		p.box(Vector3(GW - 0.03, 0.012, D - 0.13), Vector3(GX, y - 0.006, -0.022), Color(0.55, 0.57, 0.6))
		p.box(Vector3(GW - 0.03, 0.04, 0.006), Vector3(GX, y - 0.03, f - 0.059), Color(0.97, 0.96, 0.9))
		for c in range(cols + 1):
			p.box(Vector3(0.003, 0.05, D - 0.14), Vector3(GX + (c - cols * 0.5) * CELL, y + 0.025, -0.022), steel)
	# coin panel: display, keypad, coin slot, note reader, change tray
	var px := hw - 0.15
	var pz := f + 0.001
	p.box(Vector3(0.18, 0.075, 0.008), Vector3(px, 1.6, pz), Color(0.02, 0.03, 0.03), 0.003)
	for k in range(12):
		p.box(Vector3(0.036, 0.032, 0.01), Vector3(px + (k % 3 - 1) * 0.045, 1.5 - k / 3 * 0.04, pz), Color(0.85, 0.86, 0.88), 0.004)
	p.box(Vector3(0.12, 0.08, 0.012), Vector3(px, 1.27, pz), steel, 0.004)
	p.box(Vector3(0.086, 0.008, 0.014), Vector3(px, 1.275, pz), dark)
	p.box(Vector3(0.05, 0.07, 0.012), Vector3(px - 0.05, 1.15, pz), steel, 0.004)
	p.box(Vector3(0.004, 0.036, 0.014), Vector3(px - 0.05, 1.155, pz), dark)
	p.box(Vector3(0.03, 0.03, 0.014), Vector3(px + 0.045, 1.15, pz), Color(0.75, 0.1, 0.1), 0.006)
	p.box(Vector3(0.11, 0.07, 0.014), Vector3(px, 0.72, pz), steel, 0.005)
	p.box(Vector3(0.085, 0.045, 0.016), Vector3(px, 0.72, pz), dark)
	p.commit(at, Pen.mat(0.38))
	# wire spirals, one mesh for all twelve
	var w := Pen.new()
	for i in range(levels * cols):
		var o := slot_pos(i)
		var pts := []
		for k in range(8 * 9 + 1):
			var a := TAU * k / 9.0
			pts.append(o + Vector3(sin(a) * 0.082, 0.088 - cos(a) * 0.082, f - 0.085 - (D - 0.18) * k / 72.0))
		w.tube(pts, 0.0024, Color(0.8, 0.82, 0.85), 4)
	w.commit(at, Pen.mat(0.25, 0.8))
	# lit pieces: header sign, strip lights down the sides, the green display
	var g := ItemArt.pen()
	var hh := 0.275
	var hy := H + hh * 0.5
	var hb := Pen.new()
	hb.box(Vector3(W, hh + 0.02, 0.2), Vector3(0, hy, f - 0.11), dark, 0.02)
	hb.commit(at, Pen.mat(0.4))
	_print(g, "vend_top", Vector3(0, hy, f - 0.008), W - 0.04, hh - 0.02, Basis.IDENTITY)
	var lit := ItemArt.material().duplicate() as StandardMaterial3D
	lit.emission_enabled = true
	lit.emission_texture = ItemArt.LABELS
	lit.emission = Color.BLACK
	lit.emission_operator = BaseMaterial3D.EMISSION_OP_ADD
	lit.emission_energy_multiplier = 0.55
	g.commit(at, lit)
	var side := ItemArt.pen()
	for sx in [-1.0, 1.0]:
		_print(side, "vend_side", Vector3(sx * (hw + 0.001), 0.98, 0), D - 0.08, 1.5, Basis(Vector3.UP, sx * PI * 0.5))
	side.commit(at, ItemArt.material())
	var li := Pen.new()
	for sx in [-1.0, 1.0]:
		li.box(Vector3(0.012, 1.24, 0.02), Vector3(GX + sx * (GW * 0.5 - 0.016), 1.115, f - 0.055), Color.WHITE, 0.003)
	li.commit(at, Mk.mat(Color(0.95, 0.98, 1.0), 0.3, 0.0, 1.6))

static func _print(g: Pen, id: String, at: Vector3, w: float, h: float, b: Basis) -> void:
	var x := b.x * w * 0.5
	var y := Vector3(0, h * 0.5, 0)
	g.quad(at - x - y, at + x - y, at + x + y, at - x + y, b.z, Color.WHITE, ItemArt.tile(id))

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
	return global_transform * Vector3(0.1, 0, D * 0.5 + 0.6)

func refresh_slot(i: int) -> void:
	var n: Node3D = slot_nodes[i]
	var s: Dictionary = sd.slots[i]
	var sig := "%s|%d|%.2f" % [s.pid, int(s.count), Game.get_price(s.pid) if s.pid != "" else 0.0]
	if n.get_meta("sig", "") == sig:
		return
	n.set_meta("sig", sig)
	for c in n.get_children():
		c.queue_free()
	tag_labels[i].text = "%s%d  %s" % ["ABCD"[i / cols], i % cols + 1, Mk.money(Game.get_price(s.pid)) if s.pid != "" else "- - -"]
	if s.pid == "" or int(s.count) <= 0:
		return
	var step := (D - 0.2) / 8.0
	for d in _item_parts(s.pid, Data.PRODUCTS[s.pid], Vector3.ZERO):
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = d[0]
		mm.instance_count = int(s.count)
		for k in range(int(s.count)):
			mm.set_instance_transform(k, Transform3D(Basis.IDENTITY, Vector3(0, 0.007, D * 0.5 - 0.11 - k * step)) * d[3])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = d[1]
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.add_child(mmi)

## Slots a shopper could buy from right now.
func on_sale() -> Array:
	var out := []
	if not Game.power_out:
		for i in range(sd.slots.size()):
			if sd.slots[i].pid != "" and int(sd.slots[i].count) > 0:
				out.append(i)
	return out

## One snack sold: the spiral turns, it drops into the bin and the money goes in the till. Returns the snack.
func vend(i: int) -> String:
	var pid: String = sd.slots[i].pid
	if take(i, 1) != 1:
		return ""
	var it := ItemVis.product(pid)
	it.position = slot_pos(i) + Vector3(0, 0.01, D * 0.5 - 0.075)
	add_child(it)
	_drops.append([it, 0.0, 0.0])
	Sfx.play_3d("beep", global_position + Vector3(0, 1.4, 0), -14.0, 0.8)
	var price := Game.get_price(pid)
	Game.earn(price)
	Game.track("snacks_sold", 1)
	return pid

func _process(delta: float) -> void:
	for d in _drops.duplicate():
		d[1] += delta
		if d[1] < 0.5:            # pushed forward by the turning spiral
			d[0].position.z += delta * 0.03
			continue
		d[2] += 9.8 * delta
		d[0].position.y -= d[2] * delta
		d[0].rotation.x += delta * 4.0
		if d[0].position.y < 0.3:
			d[0].queue_free()
			_drops.erase(d)
			Sfx.play_3d("drop", global_position + Vector3(0, 0.3, 0), -10.0, 1.3)

func get_prompt(player, hit := Vector3.ZERO) -> String:
	return ("NO POWER   " if Game.power_out else "") + super(player, hit)

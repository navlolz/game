class_name JobBench
extends Node3D
## The workbench in the back room with the jobs board over it. Requests hang on the board as slips of paper;
## special orders are packed here and aquariums are built to order, part by part, on the bench.
## Front = +Z.

const TOP := 0.9
const SPOT := Vector3(0.32, TOP + 0.004, 0.02)          # where an aquarium is built
const SIZES := {"kit_10": Vector3(0.52, 0.32, 0.27), "kit_29": Vector3(0.78, 0.44, 0.32), "kit_75": Vector3(0.98, 0.52, 0.42)}
const ROOMY := Vector3(0.52, 0.32, 0.27)                # parts laid out before there is a tank
const SUBSTRATE := preload("res://shaders/substrate.gdshader")

var main
var slips: Node3D
var goods: Node3D
var tank: Node3D
var parts := []                # what stands on the bench now: ids, as in the job
var part_nodes := []
var _uid := -1
var _done := false
var overlay: Control
var box: VBoxContainer
var cam: Camera3D
var open_part := -1            # which part of the aquarium is being chosen
var _sig := ""
var waiting: Node3D            # what somebody brought in for repair
var bottle: Node3D              # the spray bottle on the pegboard
var lamp: SpotLight3D           # the desk lamp, and the glow of the string of lights (BenchDecor)
var glow: OmniLight3D
var repair                     # the repair going on (repair_game.gd)

func setup(p_main) -> void:
	main = p_main
	BenchDecor.build(self)
	var g := Pen.new()
	var wood := Color(0.6, 0.42, 0.25)
	# board: cork in a wooden frame
	var cork := ShaderMaterial.new()
	cork.shader = preload("res://shaders/cork.gdshader")
	Mk.box(self, Vector3(1.72, 0.7, 0.02), cork, Vector3(0, 2.0, -0.33))
	for sy in [-1.0, 1.0]:
		g.box(Vector3(1.8, 0.05, 0.045), Vector3(0, 2.0 + sy * 0.37, -0.325), wood.darkened(0.35), 0.006)
	for sx in [-1.0, 1.0]:
		g.box(Vector3(0.05, 0.7, 0.045), Vector3(sx * 0.875, 2.0, -0.325), wood.darkened(0.35), 0.006)
	g.commit(self, Surf.textured(Pen.mat(0.7), 2.4))
	Mk.label(self, "JOBS", 52, Vector3(0, 2.52, -0.3), Color(1, 0.86, 0.5))
	slips = Node3D.new()
	add_child(slips)
	goods = Node3D.new()
	add_child(goods)
	waiting = Node3D.new()
	add_child(waiting)
	set_meta("interact", self)
	Mk.collider(self, Vector3(1.9, TOP, 0.7), Vector3(0, TOP * 0.5, 0))
	Mk.collider(self, Vector3(1.8, 1.5, 0.08), Vector3(0, 1.65, -0.33), false)

func get_prompt(player, _hit := Vector3.ZERO) -> String:
	if player.held != null:
		return "Jobs board (put the box down first)"
	var n := Game.jobs.filter(func(j): return j.state == "open").size()
	return "[E] Jobs board" + (" (%d to do)" % n if n > 0 else "")

func interact(player, action: String, _hit := Vector3.ZERO) -> void:
	if action == "interact" and player.held == null and not busy():
		open()

func busy() -> bool:
	return (overlay != null and is_instance_valid(overlay)) or repairing()

# ------------------------------------------------------------------ what you see
func refresh() -> void:
	if main.jobs == null:
		return
	_slips()
	_repairs()
	_packed()
	_aquarium()
	if overlay != null and is_instance_valid(overlay):
		_fill()

func repairing() -> bool:
	return repair != null and is_instance_valid(repair) and not repair.finished

## Clears the bench and starts working on it.
func start_repair(j: Dictionary) -> void:
	if j.state != "open" or repairing():
		return
	main.hud.close_panel(false)
	repair = Node3D.new()
	repair.set_script(preload("res://scripts/world/repair_game.gd"))
	add_child(repair)
	repair.setup(main, j)
	_show_bench()

func repair_closed() -> void:
	repair = null
	waiting.set_meta("sig", "")
	refresh()
	_show_bench()

func _show_bench() -> void:
	var on := not repairing()
	waiting.visible = on
	lamp.visible = on              # the repair brings its own light, with shadows
	goods.visible = on
	if tank != null:
		tank.visible = on

func _repairs() -> void:
	var here: Array = Game.jobs.filter(func(j): return j.kind == "repair")
	var sig := str(here.map(func(j): return [j.uid, j.state, j.clean.size(), j.get("packed", false)]))
	if repairing() or waiting.get_meta("sig", "-") == sig:
		return
	waiting.set_meta("sig", sig)
	for c in waiting.get_children():
		c.queue_free()
	if here.size() > 1 and RepairBuild.big(here[0]):
		here = [here[1], here[0]]
	for i in range(mini(here.size(), 2)):
		var j: Dictionary = here[i]
		var many: float = RepairBuild.parts(j.gear).size()
		var n := RepairBuild.whole(j.gear, 1.0 - j.clean.size() / many if j.state == "open" else 0.0, int(j.get("size", 0)))
		# the second one waits on the shelf underneath, and so does a big aquarium
		n.position = Vector3(-0.47, TOP + 0.001, 0.02) if i == 0 and not RepairBuild.big(j) else Vector3(-0.04, 0.251, -0.03 if RepairBuild.big(j) else 0.05)
		if j.get("packed", false):
			var s := RepairPack.size_for(n)
			var at := n.position
			n.free()
			n = RepairPack.finished_box(j, s)
			n.position = at
			waiting.add_child(n)
			continue
		waiting.add_child(n)
		var t := Mk.label(n, j.who, 30, Vector3(0.0, 0.004, 0.17), Color(0.95, 0.9, 0.7))
		t.rotation.x = -PI * 0.5

func _slips() -> void:
	var sig := str(Game.jobs.map(func(j): return [j.uid, j.state]))
	if sig == _sig:
		return
	_sig = sig
	for c in slips.get_children():
		c.queue_free()
	var n := 0
	for j in Game.jobs:
		if n >= 5:
			break
		var s := Node3D.new()
		s.position = Vector3(-0.68 + n * 0.34, 2.01 + (0.025 if n % 2 else -0.02), -0.316)
		s.rotation.z = [0.04, -0.05, 0.02, -0.03, 0.05][n]
		slips.add_child(s)
		var paper: Color = {"special": Color(0.98, 0.95, 0.72), "repair": Color(1.0, 0.8, 0.66)}.get(j.kind, Color(0.75, 0.9, 0.95))
		Mk.box(s, Vector3(0.29, 0.4, 0.002), Mk.mat(paper, 0.9), Vector3.ZERO)
		Mk.sphere(s, 0.012, Mk.mat(Color(0.85, 0.12, 0.1), 0.35), Vector3(0, 0.175, 0.008), Vector3.ONE, 10)
		var t := Mk.label(s, "%s\n\n%s\n\n%s" % [j.who, Jobs.what(j), ("FIXED" if j.kind == "repair" else "PACKED") if j.state == "ready" else "by day %d" % int(j.due)], 34, Vector3(0, -0.02, 0.003), Color(0.12, 0.14, 0.3))
		t.outline_size = 0
		t.pixel_size = 0.001
		t.width = 255
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		n += 1

## Special orders wait in the store's paper bags with a name on them.
func _packed() -> void:
	var want := []
	for j in Game.jobs:
		if j.kind == "special" and j.state == "ready":
			want.append(int(j.uid))
	var clear := _shown().is_empty()            # no aquarium in the way: right in the middle
	var brought: bool = Game.jobs.any(func(j): return j.kind == "repair")
	if brought and not clear:                   # no room at all: one bag on the shelf underneath
		want = want.slice(0, 1)
	if goods.get_meta("sig", []) == [clear, brought] + want:
		return
	goods.set_meta("sig", [clear, brought] + want)
	for c in goods.get_children():
		c.queue_free()
	for i in range(mini(want.size(), 2)):
		var b := ItemVis.paper_bag(Vector2(0.2, 0.12), 0.27, false)
		b.position = Vector3((0.25 if clear else -0.56) + i * 0.27, TOP, -0.12 + 0.1 * i)
		b.rotation.y = 0.12 - 0.3 * i
		if brought and not clear:
			b.position = Vector3(0.66, 0.49, 0.0)      # on top of the box
		goods.add_child(b)

func _shown() -> Dictionary:
	for j in Game.jobs:
		if j.kind == "setup":
			return j
	return {}

func _aquarium() -> void:
	var j := _shown()
	if j.is_empty() or int(j.uid) != _uid:
		if tank != null:
			tank.queue_free()
			tank = null
		parts = ["", "", "", "", "", ""]
		part_nodes = [null, null, null, null, null, null]
		_done = false
		_uid = -1
		if j.is_empty():
			return
		_uid = int(j.uid)
		tank = Node3D.new()
		tank.position = SPOT
		tank.visible = not repairing()
		add_child(tank)
	var fresh: bool = busy()          # only while you're watching do parts drop in
	var resized: bool = parts[0] != j.parts[0]
	for i in range(6):
		if j.parts[i] == parts[i] and not (resized and i < 5):
			continue
		var is_new: bool = j.parts[i] != parts[i]
		parts[i] = j.parts[i]
		if part_nodes[i] != null:
			part_nodes[i].queue_free()
			part_nodes[i] = null
		if parts[i] == "":
			continue
		var n := _part(i, parts[i])
		tank.add_child(n)
		part_nodes[i] = n
		if is_new and fresh:
			var at: Vector3 = n.position
			n.position = at + Vector3(0, 0.34, 0)
			var tw := n.create_tween()
			tw.tween_property(n, "position", at, 0.42).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
			tw.parallel().tween_callback(func(): Sfx.play("place", -8.0, 1.0 + i * 0.07)).set_delay(0.16)
	if j.state == "ready" and not _done:
		_done = true
		_fill_up(fresh)

func _size() -> Vector3:
	return SIZES.get(parts[0], ROOMY)

func _part(i: int, id: String) -> Node3D:
	var s := _size()
	var n := Node3D.new()
	var floor_y := 0.012 + s.y * 0.12
	match i:
		0:
			var g := Pen.new()
			var black := Color(0.05, 0.05, 0.055)
			for y in [0.009, s.y - 0.009]:
				for sz in [-1.0, 1.0]:
					g.box(Vector3(s.x, 0.018, 0.012), Vector3(0, y, sz * (s.z - 0.012) * 0.5), black, 0.002)
				for sx in [-1.0, 1.0]:
					g.box(Vector3(0.012, 0.018, s.z - 0.024), Vector3(sx * (s.x - 0.012) * 0.5, y, 0), black, 0.002)
			g.box(Vector3(s.x - 0.02, 0.005, s.z - 0.02), Vector3(0, 0.006, 0), Color(0.2, 0.24, 0.26))
			g.commit(n, Pen.mat(0.45))
			var gl := Pen.new()
			for sz in [-1.0, 1.0]:
				gl.box(Vector3(s.x - 0.016, s.y - 0.012, 0.004), Vector3(0, s.y * 0.5, sz * (s.z * 0.5 - 0.009)), Color.WHITE)
			for sx in [-1.0, 1.0]:
				gl.box(Vector3(0.004, s.y - 0.012, s.z - 0.026), Vector3(sx * (s.x * 0.5 - 0.009), s.y * 0.5, 0), Color.WHITE)
			var mi := gl.commit(n, Mk.clear_mat(Color(0.75, 0.92, 0.95, 0.14)))
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		1:
			var bm := BoxMesh.new()
			bm.size = Vector3(s.x - 0.028, s.y * 0.12, s.z - 0.028)
			var mi := MeshInstance3D.new()
			mi.mesh = bm
			mi.position.y = 0.01 + s.y * 0.06
			var m := ShaderMaterial.new()
			m.shader = SUBSTRATE
			m.set_shader_parameter("color", Data.SUBSTRATE_COLORS.get(id, Color(0.6, 0.5, 0.4)))
			m.set_shader_parameter("grain", 0.0045 if id == "aqua_soil" else 0.006)
			m.set_shader_parameter("mixed", 0.3 if id != "gravel_natural" else 0.55)
			mi.material_override = m
			n.add_child(mi)
		2:
			n.add_child(ItemVis.decor_piece(Data.PRODUCTS[id].decor, Vector3(s.x * 0.42, s.y * 0.55, s.z * 0.6)))
			n.position = Vector3(0, floor_y - 0.004, s.z * 0.08)
		3, 4:
			var p := AquaBuild.plant(Data.PRODUCTS[id].plant, 1.0)
			# no leaf through the glass: fitted to the height, the width and the depth
			var r := _reach(p, Transform3D.IDENTITY)
			p.scale = Vector3.ONE * minf(minf(1.0, (s.y - floor_y) * 0.82 / maxf(r.y, 0.03)), minf(s.x * 0.2 / maxf(r.x, 0.01), s.z * 0.42 / maxf(r.z, 0.01)))
			n.add_child(p)
			n.position = Vector3(s.x * (-0.27 if i == 3 else 0.27), floor_y - 0.003, -s.z * 0.05)
		5:
			n.add_child(ItemVis.product(id))
			n.position = Vector3(-0.5, -0.004, 0.2)
	return n

## How far a model reaches from its foot: sideways, up, and back or forth.
static func _reach(n: Node, t: Transform3D) -> Vector3:
	var out := Vector3.ZERO
	if n is MeshInstance3D and n.mesh != null:
		var b: AABB = t * n.mesh.get_aabb()
		out = Vector3(maxf(absf(b.position.x), absf(b.end.x)), b.end.y, maxf(absf(b.position.z), absf(b.end.z)))
	for c in n.get_children():
		if c is Node3D:
			var r := _reach(c, t * c.transform)
			out = Vector3(maxf(out.x, r.x), maxf(out.y, r.y), maxf(out.z, r.z))
	return out

## The last touch: the water goes in and the lid with its light goes on.
func _fill_up(slowly: bool) -> void:
	var s := _size()
	var h := s.y - 0.05
	var w := Mk.box(tank, Vector3(s.x - 0.03, h, s.z - 0.03), Mk.clear_mat(Color(0.35, 0.7, 0.85, 0.2)), Vector3(0, 0.014 + h * 0.5, 0))
	w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var lid := Node3D.new()
	lid.position.y = s.y
	tank.add_child(lid)
	Mk.box(lid, Vector3(s.x, 0.03, s.z), Mk.mat(Color(0.07, 0.07, 0.08), 0.5), Vector3(0, 0.015, 0))
	Mk.box(lid, Vector3(s.x * 0.7, 0.004, 0.05), Mk.mat(Color(0.95, 0.98, 1.0), 0.5, 0.0, 2.5), Vector3(0, -0.002, 0))
	if not slowly:
		return
	w.scale.y = 0.02
	w.position.y = 0.014
	lid.position.y = s.y + 0.3
	lid.visible = false
	Sfx.play("splash", -8.0, 0.8)
	var tw := tank.create_tween()
	tw.tween_property(w, "scale:y", 1.0, 1.5)
	tw.parallel().tween_property(w, "position:y", 0.014 + h * 0.5, 1.5)
	tw.tween_callback(func(): lid.visible = true)
	tw.tween_property(lid, "position:y", s.y, 0.35).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): Sfx.play("achievement", -12.0))

# ------------------------------------------------------------------ at the bench
func open() -> void:
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := Fun.game_panel("Jobs board", "calendar", Fun.TEAL, 540, Vector2(12, 100))
	var pc: PanelContainer = r[0]
	pc.anchor_bottom = 1.0
	pc.offset_right = 552
	pc.offset_bottom = -14
	overlay.add_child(pc)
	var v: VBoxContainer = r[1]
	v.get_parent().size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(Fun.key(main.hud._btn("Close [Esc]", main.hud.close_panel), Fun.RED))
	var sc: Array = main.hud._scroll(100)
	v.add_child(sc[0])
	box = sc[1]
	box.add_theme_constant_override("separation", 8)
	main.hud._open(overlay)
	overlay.set_meta("on_close", _closed)
	cam = Camera3D.new()
	cam.fov = 46
	add_child(cam)
	var vs := get_viewport().get_visible_rect().size
	var side := clampf(560.0 / maxf(vs.x, 1.0), 0.0, 0.5)           # share of the screen under the panel
	var dist := 1.55
	var look := Vector3(SPOT.x - side * dist * tan(deg_to_rad(23.0)) * vs.x / maxf(vs.y, 1.0), 1.16, 0.0)
	cam.transform = Transform3D(Basis.looking_at(Vector3(0, -0.24, -1), Vector3.UP), look + Vector3(0, 0.24, 1.0).normalized() * dist)
	cam.near = 0.05
	cam.make_current()
	open_part = -1
	_fill()

func _closed() -> void:
	if cam != null:
		cam.queue_free()
		cam = null
	overlay = null
	if main.player and main.player.cam:
		main.player.cam.make_current()

func _text(t: String, size := 17, col := Color(0.9, 0.94, 0.98)) -> Label:
	var l: Label = main.hud._lbl(t, size, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = 480
	return l

func _fill() -> void:
	var hud = main.hud
	hud._clear(box)
	if Game.jobs.is_empty():
		_card().add_child(_text("Nothing on the board right now. People text you when they need something: special orders from day %d, repairs from day %d, aquariums built to order from day %d." % [Jobs.SPECIAL_DAY, Jobs.REPAIR_DAY, Jobs.SETUP_DAY], 21, Fun.INK))
	for j in Game.jobs:
		if j.kind == "repair":
			_fill_repair(j)
	for j in Game.jobs:
		if j.kind == "special":
			_fill_special(j)
	for j in Game.jobs:
		if j.kind == "setup":
			_fill_setup(j)

func _card() -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pc.add_theme_stylebox_override("panel", Fun.card(Fun.PAPER, 10.0))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	pc.add_child(v)
	box.add_child(pc)
	return v

func _fill_repair(j: Dictionary) -> void:
	var hud = main.hud
	var g: Dictionary = RepairBuild.of(j)
	var into := _card()
	into.add_child(_text("%s for %s" % [Jobs.title(j), j.who], 20, Fun.INK))
	if j.state == "ready":
		into.add_child(_text("Fixed: %d of 5 stars. %s is coming to get it and pays %s." % [int(j.stars), j.who, Mk.money(float(j.pay))], 16, Color(0.13, 0.45, 0.25)))
		return
	into.add_child(_text("\"%s\"" % Jobs.complaint(j), 17, Fun.INK))
	into.add_child(_text("Due day %d. Pays up to %s if every part comes out spotless." % [int(j.due), Mk.money(Jobs.repair_pay(j, 1.0))], 15, Fun.SOFT))
	var id := Jobs.spare_for(j)
	if id != "" and not j.fixed:
		var n: int = main.jobs.stock(id)
		into.add_child(_text("Needs a new part: %s (%d in stock)%s" % [Data.item_name(id), n, "" if n > 0 else ". You can already clean the rest."], 16, Fun.INK if n > 0 else Fun.RED))
		if n < 1:
			_order_row(into, id, "product", 1)
	var b: Button = hud._btn("Accept and start" if j.clean.is_empty() and not j.fixed else "Carry on", func(): start_repair(j))
	Fun.with_icon(Fun.key(b, Fun.ORANGE), "gear", 24)
	b.custom_minimum_size.y = 46
	into.add_child(b)
	if j.clean.is_empty() and not j.fixed:
		var no: Button = hud._btn("No thanks", func():
			Sfx.play("click", -8.0)
			main.jobs.turn_down(j))
		no.custom_minimum_size.y = 40
		into.add_child(no)

func _boxful(id: String, type: String, boxes: int) -> String:
	var per: int = Jobs._per_box(id, type)
	return "a box of %d" % per if boxes == 1 else "%d boxes (%d)" % [boxes, per * boxes]

## Order what is missing right here; it comes with the next truck.
func _order_row(into: VBoxContainer, id: String, type: String, short: int) -> void:
	var jobs = main.jobs
	if jobs.coming(id, type) >= short:
		into.add_child(_text("Ordered: the truck brings it %s." % jobs.coming_at(id, type), 16, Color(0.13, 0.45, 0.25)))
		return
	if not jobs.can_order(id, type):
		return
	var n: int = Jobs.boxes_for(id, type, short - jobs.coming(id, type))
	var b: Button = main.hud._btn("Order %s for %s" % [_boxful(id, type, n), Mk.money(Game.unit_order_cost(type, id) * n)], func():
		if jobs.order(id, type, n):
			Sfx.play("click", -8.0)
			_fill())
	Fun.with_icon(Fun.key(b, Fun.GREEN), "truck", 24)
	b.custom_minimum_size.y = 44
	into.add_child(b)

func _fill_special(j: Dictionary) -> void:
	var hud = main.hud
	var into := _card()
	into.add_child(_text("Special order for %s" % j.who, 20, Fun.INK))
	into.add_child(_text("%s  -  pays %s, due day %d" % [Jobs.what(j), Mk.money(float(j.pay)), int(j.due)], 17, Fun.INK))
	if j.state == "ready":
		into.add_child(_text("Packed. %s is coming to get it." % j.who, 16, Color(0.13, 0.45, 0.25)))
	else:
		var n: int = main.jobs.stock(j.id, j.type)
		if n >= int(j.qty):
			into.add_child(hud._btn("Pack it", func():
				if main.jobs.pack(j):
					Sfx.play("carton", -8.0)))
		else:
			var where := "in your tanks" if j.type == "fish" else "in the store"
			into.add_child(_text("You have %d %s." % [n, where], 16, Fun.RED))
			_order_row(into, j.id, j.type, int(j.qty) - n)

func _fill_setup(j: Dictionary) -> void:
	var hud = main.hud
	var into := _card()
	var jobs = main.jobs
	into.add_child(_text("Aquarium for %s: %s" % [j.who, j.title], 20, Fun.INK))
	if j.state == "ready":
		into.add_child(_text("Finished: %d of 5 stars. %s is coming to get it and pays %s." % [int(j.stars), j.who, Mk.money(float(j.pay))], 16, Color(0.13, 0.45, 0.25)))
		return
	into.add_child(_text("\"%s\"" % Jobs.brief(j).text, 17, Fun.INK))
	into.add_child(_text("Due day %d. The closer you get to what they describe, the more they pay." % int(j.due), 15, Fun.SOFT))
	for i in range(JobData.PARTS.size()):
		var k := i
		var cur: String = j.parts[i]
		var name_l: Label = hud._fixed(hud._lbl(JobData.PARTS[i][1], 17, Fun.INK), 120)
		var wish: String = j.get("wish", {}).get(str(i), "") if cur == "" else ""
		var b: Button = hud._btn(Data.item_name(cur) if cur != "" else ("%s, %s" % [Data.item_name(wish), jobs.coming_at(wish) if jobs.coming(wish) > 0 else "just delivered"] if wish != "" and open_part != i else "Choose..." if open_part != i else "Pick one:"), func():
			open_part = -1 if open_part == k else k
			_fill())
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if cur != "":
			Fun.key(b, Fun.GREEN)
		var row: HBoxContainer = hud._hbox([name_l, b])
		if cur != "":
			row.add_child(hud._btn("Take out", func():
				jobs.remove(j, k)))
		into.add_child(row)
		if open_part != i:
			continue
		var pick: Array = JobData.options(i).filter(func(id): return jobs.stock(id) > 0 or jobs.can_order(id))
		pick = pick.filter(func(id): return jobs.stock(id) > 0) + pick.filter(func(id): return jobs.stock(id) < 1)       # what is here first
		for id in pick:
			var n: int = jobs.stock(id)
			var pid: String = id
			var what := "%d in stock" % n
			if n < 1:
				what = "on its way" if jobs.coming(id) > 0 else "order %s for %s" % [_boxful(id, "product", 1), Mk.money(Game.unit_order_cost("product", id))]
			var o: Button = hud._btn("%s  (%s)" % [Data.item_name(id), what], func():
				if jobs.stock(pid) > 0:
					open_part = _next_empty(j, k)
					jobs.place(j, k, pid)
				elif jobs.order_part(j, k, pid):
					Sfx.play("click", -8.0)
					open_part = _next_empty(j, k)
					_fill())
			o.alignment = HORIZONTAL_ALIGNMENT_LEFT
			Fun.key(o, Fun.BLUE if n > 0 else Fun.ORANGE)
			var pad := Control.new()
			pad.custom_minimum_size.x = 120
			o.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			into.add_child(hud._hbox([pad, o]))
	if jobs.complete(j):
		var fin: Button = hud._btn("Fill it with water and finish  (%s)" % Mk.money(jobs.setup_pay(j)), func(): jobs.finish_setup(j))
		Fun.key(fin, Fun.GREEN)
		fin.custom_minimum_size.y = 46
		fin.add_theme_font_size_override("font_size", 19)
		into.add_child(fin)

func _next_empty(j: Dictionary, after: int) -> int:
	for d in range(1, 6):
		var i := (after + d) % 6
		if j.parts[i] == "" and not j.get("wish", {}).has(str(i)):
			return i
	return -1

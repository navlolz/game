extends Node
## Do people really stay clear of things? Everything visible between shin and head height is drawn into a fine
## floor map (4 cm), and the bodies of all shoppers and staff are compared with it, frame by frame.
## Also: how far they walk compared with the shortest way, and how abruptly they turn.  SEED, SECS, LAYOUT=0: starting shop
const C := 0.04
const X0 := -16.0
const Z0 := -11.5
const NX := 850
const NZ := 700
var bad := 0
var grid := {}
var main

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func _name_of(n: Node) -> String:
	var parts := []
	while n != null and n != main:
		var nm := String(n.name)
		var sc = n.get_script()
		if sc != null:
			parts.push_front(String(sc.resource_path).get_file().get_basename())
			break
		if not nm.begins_with("@"):
			parts.push_front(nm)
		n = n.get_parent()
	return "/".join(parts.slice(0, 3))

func _put(p: Vector3, who: String) -> void:
	if p.y > 0.12 and p.y < 1.55:
		var k := int((p.x - X0) / C) + int((p.z - Z0) / C) * NX
		if not grid.has(k):
			grid[k] = who

func _draw(m: MeshInstance3D) -> void:
	if m.mesh == null or not m.is_visible_in_tree():
		return
	var box: AABB = m.global_transform * m.get_aabb()
	if box.position.y > 1.55 or box.end.y < 0.12 or box.position.z > 14.0 or box.end.z < -11.2 or box.size.length() < 0.06:
		return
	var who := _name_of(m)
	var f := m.mesh.get_faces()
	var x := m.global_transform
	if f.size() > 9000 and box.size.x < 1.0:          # finely modelled small thing: its points are close enough together
		for i in range(0, f.size(), 2):
			_put(x * f[i], who)
		return
	for i in range(0, f.size(), 3):
		var a := x * f[i]
		var b := x * f[i + 1]
		var c := x * f[i + 2]
		if minf(a.y, minf(b.y, c.y)) > 1.55 or maxf(a.y, maxf(b.y, c.y)) < 0.12:
			continue
		var n := int(ceilf(maxf(a.distance_to(b), maxf(b.distance_to(c), c.distance_to(a))) / 0.045))
		if n > 400:
			continue
		for u in range(n + 1):
			for v in range(n + 1 - u):
				_put(a + (b - a) * (float(u) / maxi(n, 1)) + (c - a) * (float(v) / maxi(n, 1)), who)

func _walk(n: Node) -> void:
	if n in main.customers or n in main.staff_nodes or n == main.player or n in main.door_panels or n in main.staff_doors:
		return
	if n is RigidBody3D or n == main.hand_truck:       # they move: looked at on their own
		return
	if n is MeshInstance3D:
		_draw(n)
	for c in n.get_children():
		_walk(c)

func _touch(p: Vector3, r: float) -> String:
	var q := int(ceilf(r / C))
	for i in range(-q, q + 1):
		for j in range(-q, q + 1):
			if Vector2(i, j).length() * C <= r:
				var k := int((p.x - X0) / C) + i + (int((p.z - Z0) / C) + j) * NX
				if grid.has(k):
					return grid[k]
	return ""

func _ready() -> void:
	var sd := int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 4
	seed(sd)
	Engine.max_fps = 0
	RenderingServer.render_loop_enabled = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	Game.money = 5000.0
	Game.xp = 99999
	for t in ["cashier", "aquarist", "stocker"]:
		Game.hire(t)
	main.refresh_staff()
	if OS.get_environment("LAYOUT") != "0":
		for f in [["shelf_small", Vector3(-4.0, 0, -1.0), 0.0], ["shelf_small", Vector3(-1.6, 0, -1.0), PI], ["tank_20", Vector3(2.2, 0, -1.2), PI * 0.5], ["tank_20", Vector3(4.6, 0, 0.4), 0.0], ["shelf_small", Vector3(5.6, 0, 2.6), PI * 0.5]]:
			var d: Dictionary = {"uid": Game.next_uid(), "type": f[0], "slot": "", "x": f[1].x, "z": f[1].z, "yaw": f[2]}
			if f[0].begins_with("shelf"): d["shelf"] = Game.new_shelf_data(f[0])
			else: d["tank"] = Game.new_tank_data(f[0])
			Game.fixtures.append(d)
			main._spawn_fixture(d)
			if d.has("shelf"):
				for sl in d.shelf.slots:
					sl.pid = "flakes"; sl.count = 6
			else:
				for q in 10: d.tank.fish.append(Game.new_fish("neon_tetra"))
		for d in [["plant", "", -2.9, 2.6], ["bench", "", 3.6, 4.4]]:
			if main.has_method("build_decor") and d[0] == "plant":
				Game.decor.items.append({"kind": "plant", "id": Data.GREENERY.keys()[0], "x": d[2], "z": d[3], "yaw": 0.0})
		main.build_decor()
	main.rebake_nav()
	for pid in ["flakes", "pellets", "net", "conditioner", "algae_wafers", "test_kit", "medicine"]:
		main.spawn_box({"type": "product", "id": pid, "count": 12, "delivery": true}, Vector3(randf_range(-6, 6), 0.4, randf_range(-9.4, -7.4)))
	Game.minutes = 10 * 60
	Game.set_open(true)
	main.player.global_position = Vector3(6.8, 0, 5.2)
	for i in 30:
		await get_tree().process_frame
	_walk(main)
	print("floor map: %d cells taken" % grid.size())
	var by := {}
	var tr := {}
	var secs := int(OS.get_environment("SECS")) if OS.has_environment("SECS") else 100
	var tot := {"staff": 0, "shopper": 0}
	var hit := {"staff": 0, "shopper": 0}
	var walked := 0.0
	var short := 0.0
	var turns := 0
	var legs := 0
	var boxes := 0
	var into := 0
	for i in range(60 * secs):
		await get_tree().process_frame
		if i % 900 == 0:
			for t in main.tanks:
				t.td.algae = randf_range(0, 40)
				t.td.dirt = randf_range(0, 50)
			for s in main.shelves:
				for sl in s.sd.slots:
					if sl.pid != "" and randf() < 0.5: sl.count = 1
		if i % 240 == 0 and main.customers.size() < 14:
			main._spawn_customer()
		if i % 3 != 0:
			continue
		for e in main.staff_nodes + main.customers:
			if not is_instance_valid(e) or e.global_position.z > 13.5:
				continue
			var kind: String = "staff" if e in main.staff_nodes else "shopper"
			var p: Vector3 = e.global_position
			if e._aside != Vector3.ZERO:
				p += e._aside
			tot[kind] += 1
			var what := _touch(p, 0.2)
			if what != "":
				hit[kind] += 1
				var key := "%s %s: %s" % [kind, "standing" if e.arrived else "walking", what]
				if not by.has(key): by[key] = [0, p, ""]
				by[key][0] += 1
				by[key][2] = String(e.state)
			if not e.arrived:
				for b in main.box_root.get_children() + [main.hand_truck]:
					if b != null and is_instance_valid(b) and b.is_inside_tree() and b.global_position.y < 1.0 and Vector2(b.global_position.x - p.x, b.global_position.z - p.z).length() < 0.4:
						boxes += 1
						break
			var id: int = e.get_instance_id()
			if not tr.has(id): tr[id] = {"p": p, "goal": Vector3.INF, "d": Vector3.ZERO, "len": 0.0, "from": p}
			var r: Dictionary = tr[id]
			var mv: Vector3 = p - r.p
			r.p = p
			if e.goal != r.goal:
				r.goal = e.goal
				legs += 1
			if mv.length() > 0.02:
				walked += mv.length()
				var dir := mv.normalized()
				if r.d != Vector3.ZERO and r.d.angle_to(dir) > 0.6: turns += 1
				r.d = dir
			elif e.arrived:
				r.d = Vector3.ZERO
	var ks := by.keys()
	ks.sort_custom(func(a, b): return by[a][0] > by[b][0])
	for k in ks.slice(0, 16):
		print("  HIT %4d  %s  near %.1f, %.1f (%s)" % [by[k][0], k, by[k][1].x, by[k][1].z, by[k][2]])
	print("PATHS seed %d: staff in things %.1f%%, shoppers %.1f%%, over boxes or the hand truck %d samples, %.0f m walked, a sharp turn every %.1f m, %d walks" % [sd, 100.0 * hit.staff / maxi(tot.staff, 1), 100.0 * hit.shopper / maxi(tot.shopper, 1), boxes, walked, walked / maxi(turns, 1), legs])
	ok(100.0 * hit.staff / maxi(tot.staff, 1) < 1.0, "staff walk into things")
	ok(100.0 * hit.shopper / maxi(tot.shopper, 1) < 1.0, "shoppers walk into things")
	print("PATHS ", "OK" if bad == 0 else "FAIL")
	get_tree().quit(1 if bad > 0 else 0)

extends Node
## Profiles the biggest store: every slot filled, tanks stocked, staff and shoppers. Prints the time each kind of
## object costs per frame, and (with a real renderer) draw calls for a few views.
var main

func _time(frames := 60) -> float:
	for k in range(5):
		await get_tree().process_frame
	var t := Time.get_ticks_usec()
	for k in range(frames):
		await get_tree().process_frame
	return (Time.get_ticks_usec() - t) / 1000.0 / frames

func _views(tag: String) -> void:
	for view in [["entrance", Vector3(0, 0.1, 5.0), 0.0], ["aisle", Vector3(4, 0.1, 0.0), -PI * 0.5], ["street", Vector3(0, 0.1, 9.0), PI]]:
		main.player.position = view[1]
		main.player.rotation.y = view[2]
		for k in range(12):
			await get_tree().process_frame
		var t2 := Time.get_ticks_usec()
		for k in range(6):
			await get_tree().process_frame
		print("BIGPERF %s %s: %d draws, %d objects, %dk prims, %.0f ms" % [tag, view[0],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
			(Time.get_ticks_usec() - t2) / 6000.0])

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	seed(5)
	Engine.max_fps = 0
	var rendered := DisplayServer.get_name() != "headless"
	_census()
	if rendered:
		await _views("new game")
		if OS.has_environment("ABLATE"):
			await _ablate()
			get_tree().quit()
			return
	else:
		if OS.has_environment("NEWGAME"):
			var total := 0.0
			var skip := OS.get_environment("NEWGAME").split(",")
			for n in [main] + main.find_children("*", "", true, false):
				if n.get_script() and n.get_script().resource_path.get_file() in skip:
					n.process_mode = Node.PROCESS_MODE_DISABLED
			for k in range(60):
				var t0 := Time.get_ticks_usec()
				await get_tree().process_frame
				var ms := (Time.get_ticks_usec() - t0) / 1000.0
				total += ms
				if ms > 40.0:
					print("BIGPERF slow frame %d: %.0f ms" % [k, ms])
			print("BIGPERF first 60 frames: %.0f ms in all" % total)
			for k in range(8):
				print("BIGPERF new game, second %d: %.2f ms/frame" % [k, await _time()])
			for what in [["fish", "fish.gd"], ["tanks", "tank.gd"], ["decor", "decor_item.gd"], ["main", "main.gd"]]:
				for n in [main] + main.find_children("*", "", true, false):
					if n.get_script() and n.get_script().resource_path.ends_with("/" + what[1]):
						n.process_mode = Node.PROCESS_MODE_DISABLED
				print("BIGPERF new game without %s: %.2f ms/frame" % [what[0], await _time()])
			get_tree().quit()
			return
		print("BIGPERF new game: %.2f ms/frame" % await _time())
	Game.xp = 1e6
	Game.money = 1e6
	Game.expansion = 3
	main._build_shell()
	var kinds: Array = Data.FIXTURES.keys()
	var prods: Array = Data.PRODUCTS.keys()
	var decs: Array = Data.DECOR.keys()
	var fresh: Array = Data.FISH.keys().filter(func(k): return Data.FISH[k].water == "fresh")
	var salt: Array = Data.FISH.keys().filter(func(k): return Data.FISH[k].water == "salt")
	var plants: Array = Data.PLANTS.keys()
	var k := 0
	var pi := 0
	for sl in Data.get_slots(3):
		if main.slot_taken(sl.id):
			continue
		var type: String = kinds[k % kinds.size()]
		var f := {"uid": Game.next_uid(), "type": type, "slot": sl.id}
		if Data.FIXTURES[type].kind == "tank":
			f.tank = Game.new_tank_data(type)
			f.tank.filter = 1 + k % 3
			var pool: Array = salt if Data.FIXTURES[type].water == "salt" else fresh
			for i in range(12):
				f.tank.fish.append(Game.new_fish(pool[(k * 3 + i / 4) % pool.size()]))
			for i in range(5):
				var pl: String = plants[(k * 5 + i) % plants.size()]
				if Data.PLANTS[pl].salt == (Data.FIXTURES[type].water == "salt"):
					f.tank.plants.append({"id": pl, "x": -0.3 + i * 0.12, "z": -0.05, "growth": 0.8})
			f.tank.decor.append({"id": decs[k % decs.size()], "x": 0.0, "z": 0.05, "rot": 0.3})
		else:
			f.shelf = Game.new_shelf_data(type)
			for x in f.shelf.slots:
				x.pid = prods[pi % prods.size()]
				x.count = 8
				pi += 1
		Game.fixtures.append(f)
		main._spawn_fixture(f)
		k += 1
	main.rebake_nav()
	for st in Data.STAFF:
		Game.hire(st)
	Game.set_open(true)
	for i in range(10):
		main._spawn_customer()
	for i in range(20):
		await get_tree().process_frame
	var nf := 0
	for t in main.tanks:
		nf += t.fish_nodes.size()
	print("BIGPERF tanks %d fish %d shelves %d nodes %d meshes %d labels %d particles %d" % [main.tanks.size(), nf, main.shelves.size(),
		get_tree().get_node_count(), main.find_children("*", "MeshInstance3D", true, false).size(),
		main.find_children("*", "Label3D", true, false).size(), main.find_children("*", "CPUParticles3D", true, false).size()])
	_census()
	if rendered:
		await _views("big store")
		get_tree().quit()
		return
	if not rendered:
		for what in ["walking map", "decorate"]:
			for w in range(30):
				await get_tree().process_frame
			var worst := 0.0
			if what == "decorate":
				main.build_decor()
			main.rebake_nav()
			for w in range(90):
				var t0 := Time.get_ticks_usec()
				await get_tree().process_frame
				worst = maxf(worst, (Time.get_ticks_usec() - t0) / 1000.0)
			print("BIGPERF worst frame after %s: %.0f ms" % [what, worst])
	print("BIGPERF big store: %.2f ms/frame" % await _time())
	var groups := {"fish": [], "tanks": main.tanks, "customers": main.customers, "staff": main.staff_nodes, "hud": [main.hud],
		"particles": main.find_children("*", "CPUParticles3D", true, false), "main": [main]}
	for t in main.tanks:
		groups.fish.append_array(t.fish_nodes)
	for g in groups:
		for n in groups[g]:
			if g == "particles":
				n.emitting = false
				n.visible = false
				n.set_process_internal(false)
			elif is_instance_valid(n):
				n.set_process(false)
		print("BIGPERF without %s too: %.2f ms/frame" % [g, await _time()])
	get_tree().quit()

## Which kinds of object the meshes belong to (nearest scripted ancestor, or top-level branch).
func _census() -> void:
	var n := {}
	for mi in main.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree():
			continue
		var p: Node = mi
		var who := ""
		while p != main:
			if String(p.name).begins_with("Decor_") or String(p.name).begins_with("Coral_") or String(p.name).begins_with("Plant_"):
				who = String(p.name).split("_")[0]
				break
			if p.get_script() != null:
				who = p.get_script().resource_path.get_file()
				break
			who = String(p.name)
			p = p.get_parent()
		n[who] = n.get(who, 0) + 1
	print("BIGPERF census ", n)

## Draw calls at the entrance with one top-level branch hidden at a time (biggest savings first).
func _ablate() -> void:
	main.player.position = Vector3(0, 0.1, 5.0)
	main.player.rotation.y = 0.0
	var base := await _draws()
	var res := []
	for c in main.get_children():
		if c is Node3D and c.visible and c != main.player:
			c.visible = false
			res.append([base - await _draws(), str(c.name) + " " + (c.get_script().resource_path.get_file() if c.get_script() else c.get_class())])
			c.visible = true
	res.sort_custom(func(a, b): return a[0] > b[0])
	for r in res.slice(0, 14):
		print("BIGPERF hide ", r)

func _draws() -> int:
	for k in range(3):
		await get_tree().process_frame
	return RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)

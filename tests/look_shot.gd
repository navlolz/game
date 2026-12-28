extends Node
## Pictures of a stocked store from a few spots. AT = hour, VIEWS = which ones, TAGN = file prefix.
func snap(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for k in range(4): await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	print("saved ", n)
	RenderingServer.render_loop_enabled = false
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	seed(5)
	var tag := OS.get_environment("TAGN")
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready: await get_tree().process_frame
	main.hud.help_panel.visible = false
	Game.money = 1284.5
	Game.xp = 2400
	Game.day = 9
	var by := {}
	for p in Data.PRODUCTS:
		var c: String = Data.PRODUCTS[p].cat
		if not by.has(c): by[c] = []
		by[c].append(p)
	print("saved cats ", by.keys())
	var cats := by.keys().filter(func(c): return c != "Snacks")
	var plan := {"back_0_0": "tank_75", "back_1_1": "reef_90", "isl_0_0_f": "shelf_large", "isl_0_0_b": "shelf_large", "isl_1_0_f": "shelf_large", "isl_1_0_b": "tank_40",
		"isl_1_1_f": "shelf_large", "isl_1_1_b": "tank_75", "isl_0_1_f": "tank_40", "isl_0_1_b": "shelf_large"}
	var k := 0
	for id in plan:
		if main.slot_taken(id): continue
		var type: String = plan[id]
		var f := {"uid": Game.next_uid(), "type": type, "slot": id}
		if Data.FIXTURES[type].kind == "tank":
			f.tank = Game.new_tank_data(type)
			var salt: bool = Data.FIXTURES[type].water == "salt"
			f.tank.filter = 2
			f.tank.light = 2
			var pool: Array = Data.FISH.keys().filter(func(q): return Data.FISH[q].water == ("salt" if salt else "fresh") and not q in ["shark", "bamboo_shark", "epaulette_shark", "coral_catshark", "blacktip_shark", "cownose_ray"] and Data.FISH[q].cost < 40.0)
			for i in range(12): f.tank.fish.append(Game.new_fish(pool[(k * 2 + i / 4) % pool.size()]))
			var pls: Array = Data.PLANTS.keys().filter(func(q): return Data.PLANTS[q].salt == salt)
			for i in range(6 if pls.size() else 0): f.tank.plants.append({"id": pls[(k + i) % pls.size()], "x": -0.36 + i * 0.14, "z": -0.08, "growth": 0.9})
			f.tank.decor.append({"id": ["castle", "skull"][k % 2], "x": 0.1, "z": 0.05, "rot": 0.3})
		else:
			f.shelf = Game.new_shelf_data(type)
			var c: String = cats[k % cats.size()]
			for i in range(f.shelf.slots.size()):
				f.shelf.slots[i].pid = by[c][i % by[c].size()]
				f.shelf.slots[i].count = 8
		Game.fixtures.append(f)
		main._spawn_fixture(f)
		k += 1
	for s in main.shelves:
		if s.sd.slots.size() == 6 and not s.is_vending():
			for i in range(6):
				s.sd.slots[i].pid = by[cats[0]][i % by[cats[0]].size()]
				s.sd.slots[i].count = 8
				s.refresh_slot(i)
	main.rebake_nav()
	Game.set_open(true)
	Game.minutes = float(OS.get_environment("AT")) * 60.0 if OS.has_environment("AT") else 11.0 * 60
	for i in range(6): main._spawn_customer()
	for i in range(700): await get_tree().process_frame
	Game.minutes = float(OS.get_environment("AT")) * 60.0 if OS.has_environment("AT") else 11.0 * 60
	main._update_daylight()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 68
	cam.make_current()
	var hud: bool = true
	for v in [["door", Vector3(1.4, 1.65, 5.3), Vector3(-0.6, 1.25, -5)], ["till", Vector3(2.2, 1.7, 3.4), Vector3(-7, 1.35, 1.2)],
			["back", Vector3(-3.6, 1.65, -2.4), Vector3(4.5, 1.35, -5.9)], ["aisle", Vector3(0.1, 1.65, 3.2), Vector3(7.5, 1.1, -1.6)], ["tanks", Vector3(-3.4, 1.35, -3.3), Vector3(-2.7, 0.95, -5.6)], ["salt", Vector3(4.6, 1.4, -3.2), Vector3(6.4, 0.9, -5.6)], ["counter", Vector3(-3.3, 1.55, 3.4), Vector3(-6.4, 1.15, 0.6)], ["street", Vector3(-1.5, 1.7, 13.5), Vector3(0, 2.0, 6)]]:
		if OS.has_environment("VIEWS") and not v[0] in OS.get_environment("VIEWS").split(","): continue
		cam.global_position = v[1]
		cam.look_at(v[2])
		main.player.global_position = Vector3(v[1].x, 0.05, v[1].z)
		main.player.visible = false
		for i in range(10): await get_tree().process_frame
		await snap("%s_%s" % [tag, v[0]])
	get_tree().quit()

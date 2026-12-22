extends Node
## The stocker carries a real box to the shelf, unpacks it, and brings the empty carton to the bin; flat cartons the
## player leaves on the floor get picked up too. No stock lost on the way. With SHOTS_DIR: pictures.
var main
var good := true
func ok(c: bool, what: String) -> void:
	if not c:
		good = false
		print("PROBLEM ", what)
func snap(n: String, from: Vector3, at: Vector3) -> void:
	if not OS.has_environment("SHOTS_DIR"):
		return
	var cam := Camera3D.new()
	cam.fov = 55
	add_child(cam)
	cam.global_position = from
	cam.look_at(at)
	cam.make_current()
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	print("saved ", n)
	RenderingServer.render_loop_enabled = false
	main.player.cam.make_current()
	cam.queue_free()
func total() -> int:
	var n := int(Game.backstock.get("flakes", 0))
	for s in main.shelves:
		for sl in s.sd.slots:
			if sl.pid == "flakes":
				n += int(sl.count)
	for e in main.staff_nodes:
		var h: Array = e.held_stock() if e.type == "stocker" else []
		if not h.is_empty():
			n += h[1]
	return n
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	for b in main.box_root.get_children():
		b.queue_free()
	Game.minutes = 600.0
	Game.money = 5000.0
	var p = main.player
	ok(not main.recycling.wanted(), "cartons stay on the floor without a stocker")
	Game.hire("stocker")
	await get_tree().process_frame
	var st = main.staff_nodes.filter(func(e): return e.type == "stocker")[0]
	var sh = main.shelves[0]
	Game.backstock = {"flakes": 20}
	for i in range(sh.sd.slots.size()):
		sh.sd.slots[i] = {"pid": "flakes" if i == 2 else "", "count": 0}
		sh.refresh_slot(i)
	var have := total()
	# the player empties two boxes and leaves the cartons
	p.global_position = Vector3(3.5, 0.05, -1.0)
	for k in range(2):
		var b = main.spawn_box({"type": "product", "id": "net", "count": 1}, Vector3(3, 1, 0))
		p.pick_up(b)
		b.consume(1)
		for w in range(50):
			await get_tree().physics_frame
	ok(main.recycling.loose.size() == 2, "%d cartons on the floor" % main.recycling.loose.size())
	await snap("trash_floor", Vector3(1.6, 1.6, 0.2), p.global_position)
	var shots := {}
	for f in range(60 * 55):
		await get_tree().physics_frame
		Game.minutes = 600.0
		ok(total() == have, "stock went from %d to %d in %s" % [have, total(), st.state])
		if not good:
			break
		var key: String = st.state
		if key in ["to_shelf", "stocking", "unpacking", "to_bin", "binning"] and not shots.has(key) and (key != "unpacking" or st.wait_t < 1.0) \
				and (key != "stocking" or st.wait_t < 1.0) and (key != "to_shelf" or st.global_position.z > -5.0) and (key != "binning" or st.flats.is_empty() or st.wait_t < 0.1):
			shots[key] = true
			var a: Vector3 = st.global_position
			await snap("trash_" + key, a + st.global_basis * Vector3(1.5, 1.7, -0.9), a + Vector3(0, 0.95, 0))
		if main.recycling.in_bin >= 3 and st.state in ["idle", "to_back"]:
			break
	ok(main.recycling.in_bin >= 3 and main.recycling.loose.is_empty(), "in the bin: %d, still about: %d, stocker %s" % [main.recycling.in_bin, main.recycling.loose.size(), st.state])
	ok(int(sh.sd.slots[2].count) == 12, "shelf not stocked: %s" % sh.sd.slots[2])
	for w in range(40):
		await get_tree().physics_frame
	await snap("trash_bin", Vector3(-0.2, 1.75, -8.9), main.recycling.global_position + Vector3(0, 0.5, 0))
	main.recycling.empty()
	await get_tree().process_frame
	ok(main.recycling.pile.get_child_count() == 0, "bin not emptied")
	print("TRASH OK" if good else "TRASH FAIL")
	get_tree().quit(0 if good else 1)

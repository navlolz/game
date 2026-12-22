extends Node3D
## Close-ups of the snack machine, full, in the store.
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	Game.minutes = 12 * 60
	main.hud.visible = false
	var f := {"uid": Game.next_uid(), "type": "vending", "slot": "", "shelf": Game.new_shelf_data("vending")}
	for s in Data.get_slots(Game.expansion):
		if not main.slot_taken(s.id) and s.id.begins_with("isl"):
			f.slot = s.id
			break
	var sn: Array = Data.PRODUCTS.keys().filter(func(k): return k.begins_with("snack_"))
	for i in range(12):
		f.shelf.slots[i] = {"pid": sn[i], "count": 8 - i % 4}
	Game.fixtures.append(f)
	var v = main._spawn_fixture(f)
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	cam.fov = 52
	await get_tree().create_timer(1.0).timeout
	for q in [["vend_front", Vector3(0.25, 1.45, 2.3), Vector3(0, 1.08, 0)], ["vend_close", Vector3(-0.25, 1.5, 1.15), Vector3(-0.1, 1.25, 0)]]:
		cam.global_position = v.to_global(q[1])
		cam.look_at(v.to_global(q[2]))
		for k in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(q[0] + ".png"))
		print("saved")
	get_tree().quit()

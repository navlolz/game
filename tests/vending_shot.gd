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
	var v = main.vendors[0]
	var sn: Array = Data.PRODUCTS.keys().filter(func(k): return k.begins_with("snack_"))
	for i in range(12):
		v.sd.slots[i] = {"pid": sn[i], "count": 8 - i % 4}
	v.refresh_all()
	var c := Node3D.new()
	c.set_script(load("res://scripts/world/customer.gd"))
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	cam.fov = 52
	await get_tree().create_timer(1.0).timeout
	for q in [["vend_front", Vector3(-1.0, 1.6, 2.6), Vector3(0, 1.08, 0)], ["vend_close", Vector3(0.3, 1.4, 1.1), Vector3(0.2, 1.15, 0)], ["vend_spot", Vector3(1.0, 1.75, 6.2), Vector3(0.0, 1.0, 0)]]:
		cam.global_position = v.to_global(q[1])
		cam.look_at(v.to_global(q[2]))
		for k in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(q[0] + ".png"))
		print("saved")
	# a shopper using it, step by step
	main.people_root.add_child(c)
	c.global_position = v.approach_point()
	c.setup(main, [])
	c.wants = [{"kind": "snack", "id": "", "qty": 1}]
	c._next_item()
	cam.global_position = v.to_global(Vector3(1.35, 1.5, 1.75))
	cam.look_at(v.to_global(Vector3(0.0, 0.85, 0.4)))
	Engine.time_scale = 0.6
	var want := {"use": func(): return c.snack_step == 2 and c.snack_t > 1.2, "turn": func(): return v.sold_row >= 0 and v.sold_t > 0.7, "drop": func(): return v.sold_t >= 1.1 and is_instance_valid(v.sold) and v.sold.position.y < v.slot_pos(v.sold_row).y - 0.12,
		"grab": func(): return c.snack_step == 4 and c.crouch_k > 0.93, "up": func(): return c.snack_step == 5 and c.crouch_k < 0.5}
	for k in want:
		for q in range(900):
			await get_tree().process_frame
			if want[k].call():
				break
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("vend_%s.png" % k))
		print("saved ", k)
	get_tree().quit()

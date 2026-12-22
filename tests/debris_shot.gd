extends Node3D
func snap(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for k in range(2):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	print("saved ", n)
	RenderingServer.render_loop_enabled = false
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	main.hud.visible = false
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	main.player.global_position = t.approach_point()
	t.td.filter = 1
	t.td.dirt = 45.0
	t.td.fish.clear()
	for q in ["fancy_goldfish", "comet"]:
		var fd = Game.new_fish(q) if Game.has_method("new_fish") else Game.make_fish(q)
		t.td.fish.append(fd)
	t.rebuild_contents()
	t.refresh_equipment()
	var cam := Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 26
	var d = t.get_debris()
	await get_tree().process_frame
	var n: Vector3 = t._intakes[0][0]
	for k in range(40):
		var a := randf() * PI
		var p := n + Vector3(cos(a) * randf_range(0.05, 0.2), randf_range(-0.05, 0.12), sin(a) * randf_range(0.05, 0.2))
		match k % 4:
			0: d.add(TankDebris.POOP, p, Vector3.ZERO, Vector3(0.0011, 0.0011, 0.007), Color(0.25, 0.17, 0.09), 60.0)
			1: d.add(TankDebris.GUNK, p, Vector3.ZERO, Vector3(0.0018, 0.001, 0.0012), Color(0.28, 0.28, 0.12, 0.7), 60.0)
			_:
				var b = t.drop_flake(p)
				b.set_meta("float", 0.0)
	for k in range(25):
		await get_tree().process_frame
	cam.global_position = t.water_root.to_global(n + Vector3(-0.12, 0.08, 0.62))
	cam.look_at(t.water_root.to_global(n + Vector3(-0.05, 0.02, 0)))
	await snap("filter_suck")
	t.food_bits.map(func(b): b.queue_free())
	t.food_bits.clear()
	var f = t.fish_nodes[0]
	f.position = Vector3(0, t.water_h * 0.55, 0.05)
	for k in range(30):
		await get_tree().process_frame
	f.state = "spew"
	f.timer = 1.5
	f.sift_t = 0.0
	f.sift_step = 0
	while f.sift_t < 1.05:
		await get_tree().process_frame
	var m: Vector3 = t.water_root.to_global(f._mouth())
	cam.fov = 20
	cam.global_position = m + f.transform.basis.x.normalized() * (0.5 if f.transform.basis.x.z > 0 else -0.5)
	cam.look_at(m)
	await snap("spew")
	t.debris.poop(f)
	t.debris.items[-1][8] = 9.0
	for k in range(20):
		await get_tree().process_frame
	var r: Vector3 = f.global_position
	cam.fov = 30
	cam.global_position = r + f.transform.basis.x.normalized() * (0.55 if f.transform.basis.x.z > 0 else -0.55)
	cam.look_at(r)
	await snap("poop")
	get_tree().quit()

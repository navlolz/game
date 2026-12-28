extends Node
## Aquariums as you see them walking up to them, and in the feeding game: nothing may glare.
func snap(nm: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in range(14):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(nm + ".png"))
	print("saved ", nm)
	RenderingServer.render_loop_enabled = false

func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	for i in range(170):
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	var t = main.tanks[0]
	var p = main.player
	p.set_physics_process(false)
	var want := OS.get_environment("VIEWS").split(",", false)
	for v in [["far", Vector3(0.5, 0, 2.6), -0.1, 0.1], ["near", Vector3(0.1, 0, 1.0), -0.15, 0.0], ["close", Vector3(-0.3, 0, 0.7), -0.3, 0.3], ["low", Vector3(0.2, 0, 1.0), 0.05, 0.0], ["side", Vector3(1.4, 0, 0.8), -0.15, 1.1]]:
		if not v[0] in want:
			continue
		p.global_position = t.global_transform * v[1]
		p.rotation.y = t.global_rotation.y + v[3]
		p.cam.rotation.x = v[2]
		for i in range(40):
			await get_tree().process_frame
		await snap("tl_" + v[0])
	if "feed" in want:
		p.global_position = t.global_transform * Vector3(0, 0, 1.0)
		t.start_feeding() if t.has_method("start_feeding") else main.start_feeding(t)
		for i in range(40):
			await get_tree().process_frame
		await snap("tl_feed")
	get_tree().quit()

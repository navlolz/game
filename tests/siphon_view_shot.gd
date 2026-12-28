extends Node
## The view in the gravel vacuum game: as it starts, zoomed in on the back left and back right corners, and turned.
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	t.td.dirt = 60.0
	t.refresh_visuals()
	main.start_siphon(t)
	var g = main.siphon_game
	for v in [["close", 0.1, 0.1, 0.34, 0.0], ["start", 0, 0, 9.0, 0.0], ["left", -0.5, -0.5, 0.34, 0.0], ["left_mid", -0.4, -0.3, 0.8, 0.0], ["right", 0.45, -0.4, 0.55, 0.0], ["turned", -0.2, -0.3, 0.8, 0.8]]:
		g.view_at = Vector3(v[1] * t.W, 0, v[2] * t.D)
		g.view_dist = minf(v[3], g._farthest())
		g.view_yaw = v[4]
		g.target = Vector3(clampf(v[1], -0.44, 0.44) * t.W, g.floor_top, clampf(v[2], -0.38, 0.4) * t.D)
		for i in range(80):
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for q in range(3):
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("view_%s.png" % v[0]))
		RenderingServer.render_loop_enabled = false
		print("saved ", v[0])
	get_tree().quit()

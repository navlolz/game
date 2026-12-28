extends Node
## Every gravel, sand and soil fully zoomed in, as in the gravel vacuum game. SUBS = only these.
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.game_ui.visible = false
	var t = main.tanks[0]
	t.td.dirt = float(OS.get_environment("DIRT"))
	t.td.plants = []
	t.td.decor = []
	for sub in Data.SUBSTRATE_COLORS:
		if OS.has_environment("SUBS") and not sub in OS.get_environment("SUBS").split(","):
			continue
		t.td.substrate = sub
		t.refresh_visuals()
		main.start_siphon(t)
		var g = main.siphon_game
		g.overlay.visible = false
		g.view_at = Vector3(0.05, 0, 0.1)
		g.view_dist = g.NEAREST
		g.target = Vector3(0.12, g.floor_top, 0.05)
		for i in range(60):
			await get_tree().process_frame
		g.pressing = OS.get_environment("SUCK") == "1"
		for i in range(50 if g.pressing else 1):
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for q in range(3):
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("sub_%s%s.png" % [sub, OS.get_environment("DIRT")]))
		RenderingServer.render_loop_enabled = false
		print("saved ", sub)
		main.hud.close_panel()
		for i in range(5):
			await get_tree().process_frame
	get_tree().quit()

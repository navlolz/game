extends Node
## Pictures of the panels beside the mini-games, the jobs board, a shopper's question and a tank's extra details.
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var h = main.hud
	h.help_panel.visible = false
	var t = main.tanks[0]
	t.td.algae = 65.0
	t.td.dirt = 45.0
	t.td.fish[0].sick = true
	main.player.global_position = t.global_transform * Vector3(0, 0, 1.0)
	for nm in OS.get_environment("ONLY").split(",", false):
		match nm:
			"feed": main.start_feeding(t)
			"scrub": main.start_scrub(t)
			"siphon": main.start_siphon(t)
			"more":
				h.tank_more = true
				h.open_tank(t)
			"jobs": main.job_bench.open()
			"till": main.register.interact(main.player, "interact")
		for i in range(70):
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for i in range(6):
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("pan_%s.png" % nm))
		RenderingServer.render_loop_enabled = false
		h.close_panel()
		for i in range(20):
			await get_tree().process_frame
	print("saved")
	get_tree().quit()

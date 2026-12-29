extends Node
## Needs a real renderer (Forward+): every mix of anti-aliasing, FSR and render resolution draws the store without errors,
## and SMAA really smooths. Prints how ragged the edges are and saves a crop of each.
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.visible = false
	Game.minutes = 11 * 60.0
	var c := Camera3D.new()
	add_child(c)
	c.fov = 66
	c.look_at_from_position(Vector3(1.2, 1.5, -2.6), Vector3(-0.2, 1.4, -6.0))
	c.make_current()
	var vp := get_viewport()
	var only := OS.get_environment("VAR").split(",", false)          # which of them, or all
	for q in [["off", 0, false, true, 1.0], ["smaa", 0, true, true, 1.0], ["2x", 1, false, true, 1.0], ["2x_smaa", 1, true, true, 1.0], ["4x_smaa", 2, true, true, 1.0], ["fsr67", 1, true, true, 0.67], ["stretch67", 1, true, false, 0.67]]:
		if not only.is_empty() and not q[0] in only:
			continue
		Sfx.gfx.merge({"msaa": q[1], "smaa": q[2], "fsr": q[3], "scale": q[4]}, true)
		Sfx.apply_graphics()
		RenderingServer.render_loop_enabled = true
		for k in range(3):
			await RenderingServer.frame_post_draw
		var im := vp.get_texture().get_image()
		RenderingServer.render_loop_enabled = false
		var ragged := 0.0
		for y in range(1, im.get_height() - 1, 2):
			for x in range(1, im.get_width() - 1, 2):
				ragged += maxf(0.0, absf(im.get_pixel(x, y).v * 2.0 - im.get_pixel(x - 1, y).v - im.get_pixel(x + 1, y).v) - 0.12)
		print("OK %-10s msaa %d smaa %d upscaler %d at %.2f, raggedness %.0f" % [q[0], vp.msaa_3d, int(vp.get("screen_space_aa")), vp.scaling_3d_mode, vp.scaling_3d_scale, ragged])
		im.save_png(OS.get_environment("SHOTS_DIR").path_join("aa_%s.png" % q[0]))
	get_tree().quit()

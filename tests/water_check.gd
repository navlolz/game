extends Node
## The simulated water against real water. Needs a screen (the graphics card does the work), so without one it only
## checks that nothing breaks. Counts frames: run with --fixed-fps 60.
var bad := 0
var w
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func snap(nm: String) -> void:
	if OS.has_environment("SHOTS_DIR"):
		get_viewport().disable_3d = false
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("water_%s.png" % nm))
		get_viewport().disable_3d = true
		print("saved ", nm)

func heights() -> Image:
	return w._vp[2].get_texture().get_image()

func size_of(im: Image) -> float:      # mean height over the whole surface, in mm
	var sum := 0.0
	for y in range(0, im.get_height(), 2):
		for x in range(0, im.get_width(), 2):
			sum += absf(im.get_pixel(x, y).b * 2.0 - 1.0 - 0.004)
	return sum / (im.get_width() * im.get_height() / 4.0) * 12.0

func _ready() -> void:
	var real := DisplayServer.get_name() != "headless"
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.game_ui.visible = false
	main.player.set_physics_process(false)
	main.player.set_process(false)
	var t = main.tanks[0]
	w = main.water
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.make_current()
	var g: Transform3D = t.water_root.global_transform
	t.set_hood_open(true)
	cam.global_position = g * Vector3(0.25, t.water_h + 0.42, 0.75)
	cam.look_at(g * Vector3(0.0, t.water_h, 0.0))
	for f in t.fish_nodes:
		f.set_process(false)
		f.position.y = t.floor_y() + 0.1
	t.flow_power = 0.0
	for i in range(40):
		await get_tree().process_frame
	ok(w.tank == t, "no waves in front of the player")
	RenderingServer.render_loop_enabled = true
	get_viewport().disable_3d = true
	for i in range(30):
		await get_tree().process_frame
	if real:
		ok(size_of(heights()) < 0.12, "still water is not flat: %.3f mm" % size_of(heights()))
		w.splash(t, Vector3(0, 0, 0), 0.016, 0.22)
		var cw: float = t.W / heights().get_width()
		var seen := []
		var peak := 0.0
		for i in range(150):
			await RenderingServer.frame_post_draw
			var im := heights()
			if i in [12, 24, 36]:
				# how far has the outermost ripple got?
				var y := int(im.get_height() * 0.5)
				var far := 0
				var most := 0.0
				var half := int(im.get_width() * 0.5)
				for x in range(half + 2, im.get_width()):       # the steepest part of the outer ring
					most = maxf(most, absf(im.get_pixel(x, y).r - 0.5))
				for x in range(half + 2, im.get_width()):
					if absf(im.get_pixel(x, y).r - 0.5) > most * 0.5:
						far = x
				peak = maxf(peak, most)
				seen.append([i / 60.0, (far - im.get_width() * 0.5) * cw])
			if i == 14: await snap("ring")
			if i == 60: await snap("bounce")
			if i == 149:
				var level := 0.0
				for q in range(0, im.get_width() * im.get_height(), 3):
					@warning_ignore("integer_division")
					level += im.get_pixel(q % im.get_width(), q / im.get_width()).b * 2.0 - 1.0 - 0.004
				ok(absf(level / (im.get_width() * im.get_height() / 3.0)) * 12.0 < 0.12, "the water level changed")
		var speed: float = (seen[2][1] - seen[0][1]) / (seen[2][0] - seen[0][0])
		print("ripples run at %.1f cm/s  %s   steepest slope %.2f" % [speed * 100.0, seen, peak * 1.2])
		ok(speed > 0.19 and speed < 0.31, "ripples run at %.2f m/s, real ones at 0.23 to 0.28" % speed)
		for i in range(300):
			await get_tree().process_frame
		var after := size_of(heights())
		print("5 s later %.3f mm" % after)
		ok(after < 0.12, "ripples never calm down")
	# everything on: filter, a feed, fish at the top
	t.refresh_visuals()
	t.refresh_equipment()
	for i in range(90):
		if i % 12 == 0:
			t.drop_flake(Vector3(randf_range(-0.3, 0.3), t.water_h - 0.004, randf_range(-0.1, 0.1)))
		await get_tree().process_frame
	ok(w.tank == t and w.drops.size() < 30, "drops pile up: %d" % w.drops.size())
	ok(t._surf_mat.get_shader_parameter("lid") == 0.0, "the open lid is forgotten when equipment is rebuilt")
	if real:
		await snap("busy")
		cam.global_position = g * Vector3(0.1, t.water_h * 0.45, 0.95)
		cam.look_at(g * Vector3(0.0, t.water_h * 0.72, 0.0))
		for i in range(20):
			await get_tree().process_frame
		await snap("below")
	# walking away stops it
	cam.global_position = g * Vector3(0, 1.0, 9.0)
	for i in range(60):
		await get_tree().process_frame
	ok(w.tank != t, "still working on a tank nobody is looking at")
	print("WATER OK" if bad == 0 else "WATER FAIL")
	get_tree().quit(0 if bad == 0 else 1)

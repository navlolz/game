extends Node
## Counts frames: run with --fixed-fps 60.
## Glass-scrubbing game on the smallest, starting and largest tank: a sweep cleans the glass, hard spots need rubbing,
## the finish clears the tank's algae, stopping halfway keeps the clean part, and nothing leaves the glass.
var main
var bad := 0
var _swap := ""
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func _shot(n: String) -> void:
	if OS.get_environment("SHOTS_DIR") == "":
		return
	RenderingServer.render_loop_enabled = true
	for q in range(3):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	print("saved ", n)
	RenderingServer.render_loop_enabled = false

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	if OS.get_environment("TANK") != "":
		_swap = OS.get_environment("TANK")
	while not main.world_ready:
		await get_tree().process_frame
	if OS.get_environment("SHOTS_DIR") != "":
		RenderingServer.render_loop_enabled = false
	var t = main.tanks[0]
	if _swap != "":
		var fx: Dictionary = t.fdata
		main.tanks.erase(t)
		t.free()
		fx.type = _swap
		t = main._spawn_fixture(fx)
		main.tanks.erase(t)
		main.tanks.push_front(t)
		await get_tree().process_frame
		print("tank ", _swap, " ", t.W)
	t.td.algae = 5.0
	main.start_scrub(t)
	ok(main.scrub_game == null, "opened on clean glass")
	# stop halfway
	var was0 := float(OS.get_environment("ALGAE")) if OS.get_environment("ALGAE") != "" else 70.0
	t.td.algae = float(OS.get_environment("ALGAE")) if OS.get_environment("ALGAE") != "" else 70.0
	t.refresh_visuals()
	main.start_scrub(t)
	var g = main.scrub_game
	ok(get_viewport().get_camera_3d() == g.cam, "camera not active")
	# the sponge goes where the mouse points, and a real mouse button presses it on
	for q in [Vector2(0.3, 0.6), Vector2(-0.35, 0.3)]:
		var spot := Vector3(q.x * t.W, q.y * t.water_h, t.D * 0.5)
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_LEFT
		e.pressed = true
		e.position = g.cam.unproject_position(t.water_root.to_global(spot))
		g._unhandled_input(e)
		ok(g.pressing and Vector2(g.target.x - spot.x, g.target.y - spot.y).length() < 0.01, "sponge misses the mouse: %s, not %s" % [g.target, spot])
		e.pressed = false
		g._unhandled_input(e)
		ok(not g.pressing, "sponge still pressed")
	ok(g.spots.size() > 1 or t.td.algae < 25.0, "no hard spots")
	for q in range(90):
		await get_tree().process_frame
	await _shot("scrub_0")
	for f in range(150):
		g.pressing = f > 10
		g.target = Vector3(lerpf(-0.45, 0.1, absf(fmod(f / 60.0, 2.0) - 1.0)) * t.W, t.water_h * (0.95 - f / 260.0), 0)
		await get_tree().process_frame
		_inside(g, t)
	ok(g.cleaned_fraction() > 0.05 or was0 < 40.0, "sweeping cleaned only %.2f" % g.cleaned_fraction())
	print("half: cleaned %.2f, streak %d, spots %d" % [g.cleaned_fraction(), g.best, g.spots.size()])
	await _shot("scrub_1")
	var was: float = g.start_algae
	main.hud.close_panel()
	await get_tree().process_frame
	ok((t.td.algae < was or was < 40.0) and t.td.algae > was * 0.15, "halfway algae %.1f" % t.td.algae)
	ok(get_viewport().get_camera_3d() == main.player.cam, "camera not restored")
	# all of it
	t.td.algae = float(OS.get_environment("ALGAE")) if OS.get_environment("ALGAE") != "" else 70.0
	t.clear_wipe_map()
	t.refresh_visuals()
	main.start_scrub(t)
	g = main.scrub_game
	var frames := 0
	var worst := 0
	while is_instance_valid(g) and not g.finished and frames < 60 * 60:
		frames += 1
		g.pressing = true
		if g.cleaned_fraction() < 0.93:
			var per := 80.0 * maxf(t.W, 0.4)          # a steady hand, 0.75 m/s
			var row := int(frames / per)
			var k := fmod(frames / per, 1.0)
			g.target = Vector3((k - 0.5) * t.W * (1.0 if row % 2 == 0 else -1.0), t.water_h - 0.02 - (row % (1 + int(ceil(t.water_h / (g.PAD.y * 0.85))))) * g.PAD.y * 0.85, 0)
		elif not g.spots.is_empty():
			g.target = g.spots[0][0].position + Vector3(sin(frames * 0.35) * 0.04, 0, 0)
		var t0 := Time.get_ticks_usec()
		g._process(0.0)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
		await get_tree().process_frame
		if is_instance_valid(g) and not g.finished:
			_inside(g, t)
			if frames == 300:
				await _shot("scrub_2")
			if g.shine > 0.5 and not has_meta("s3"):
				set_meta("s3", true)
				await _shot("scrub_3")
	if frames >= 60 * 50:
		print("half stuck at %.2f of %.1f, spots %d, missing %s" % [g.cleaned_fraction(), g.total, g.spots.size(), range(g.clean.size()).filter(func(i): return g.clean[i] == 0).map(func(i): return Vector2i(i % g.nx, i / g.nx)).slice(0, 30)], " of ", g.nx, "x", g.ny)
	print("whole glass took %.1f s of steady wiping, slowest step %.1f ms" % [frames / 60.0, worst / 1000.0])
	ok(frames < 60 * 50, "never finished")
	await get_tree().process_frame
	ok(t.td.algae < 5.0, "algae left %.1f" % t.td.algae)
	ok(t.glass_mat.get_shader_parameter("gleam") < 0.0, "gleam left on")
	ok(main.hud.current_panel == null, "panel left open")
	ok(get_viewport().get_camera_3d() == main.player.cam, "camera not restored at the end")
	print("SCRUB OK" if bad == 0 else "SCRUB FAIL")
	get_tree().quit(bad)

func _inside(g, t) -> void:
	var p: Vector3 = g.pad.position
	if absf(p.x) > t.W * 0.5 - 0.05 or p.z + 0.012 > t.D * 0.5 or p.y > t.water_h or p.y < t.floor_y() or not p.is_finite():
		ok(false, "sponge left the glass %s" % p)

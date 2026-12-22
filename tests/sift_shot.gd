extends Node3D
## Goldfish taking a mouthful of gravel and spitting it out; the siphon in the gravel.
func snap(n: String) -> void:
	for k in range(2):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	print("saved ", n)
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	Game.minutes = 12 * 60
	main.hud.visible = false
	var t = main.tanks[0]
	t.td.fish = [Game.new_fish("fancy_goldfish"), Game.new_fish("comet")]
	t.td.decor = []
	if OS.get_environment("SUB") != "":
		t.td.substrate = OS.get_environment("SUB")
		t.refresh_visuals()
	t.rebuild_contents()
	await get_tree().process_frame
	var b = t.get_bed()
	b.finish_building()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 38
	cam.near = 0.02
	cam.make_current()
	cam.global_position = t.to_global(Vector3(0.05, t.STAND_H + 0.17, t.D * 0.5 + 0.4))
	cam.look_at(t.to_global(Vector3(0.0, t.STAND_H + 0.09, 0)))
	var g = t.fish_nodes[0]
	g.position = Vector3(-0.1, 0.16, 0.08)
	for q in range(50):
		if g._start_habit("sift"):
			break
	g.target = Vector3(0.0, 0.05, 0.1)
	g.sift_fwd = Vector3(1, 0, 0.15).normalized()
	g.sift_left = 4
	Engine.time_scale = 0.5
	if OS.get_environment("MOUTH") != "":
		cam.fov = 11
		RenderingServer.render_loop_enabled = false
		g._pick_action()
		var me: Vector3 = g.global_position
		for q in range(200):
			await get_tree().process_frame
			if g.mouth_open < 0.12:
				break
		for pl in t.plant_nodes:
			pl.visible = false
		me = t.water_root.to_global(g._mouth())
		cam.global_position = me + g.transform.basis.x.normalized() * (0.4 if g.transform.basis.x.z > 0 else -0.4) - g.transform.basis.z.normalized() * 0.15
		cam.look_at(me)
		RenderingServer.render_loop_enabled = true
		await snap("mouth_0")
		RenderingServer.render_loop_enabled = false
		for q in range(900):
			await get_tree().process_frame
			var m: Vector3 = t.water_root.to_global(g._mouth())
			cam.global_position = m + g.transform.basis.x.normalized() * (0.36 if g.transform.basis.x.z > 0 else -0.36) - g.transform.basis.z.normalized() * 0.2 + Vector3(0, 0.03, 0)
			cam.look_at(m + Vector3(-0.02, 0, 0))
			if g.sift_step == 0 and g.mouth_open > 0.8:
				RenderingServer.render_loop_enabled = true
				await snap("mouth_a")
				RenderingServer.render_loop_enabled = false
				break
		for q in range(900):
			await get_tree().process_frame
			var m: Vector3 = t.water_root.to_global(g._mouth())
			cam.global_position = m + g.transform.basis.x.normalized() * (0.36 if g.transform.basis.x.z > 0 else -0.36) - g.transform.basis.z.normalized() * 0.2 + Vector3(0, 0.03, 0)
			cam.look_at(m + Vector3(0.02, 0, 0))
			if g.sift_step == 3 and g.sift_t > 0.06:
				RenderingServer.render_loop_enabled = true
				await snap("mouth_b")
				RenderingServer.render_loop_enabled = false
				break
		g._pick_action()
		g._start_habit("air")
		for q in range(900):
			await get_tree().process_frame
			var m: Vector3 = t.water_root.to_global(g._mouth())
			cam.global_position = m + Vector3(0.05, -0.05, 0.42)
			cam.look_at(m + Vector3(0, -0.02, 0))
			if g.sift_step == 1 and g.sift_t > 1.0 and g.mouth_open > 0.8:
				RenderingServer.render_loop_enabled = true
				await snap("mouth_c")
				RenderingServer.render_loop_enabled = false
				break
		get_tree().quit()
		return
	var seen := {}
	if OS.get_environment("SIPHON") != "":
		seen = {1: true, 3: true}
	for q in range(0 if seen.size() == 2 else 500):
		await get_tree().process_frame
		var key := -1
		if g.sift_step == 1:
			key = 1
		elif g.sift_step == 3 and g.sift_t > 0.12:
			key = 3
		if key > 0 and not seen.has(key) and g.state == "sift":
			seen[key] = true
			await snap("sift_%d%s" % [key, OS.get_environment("SUB")])
		if seen.size() == 2:
			break
	Engine.time_scale = 1.0
	if OS.get_environment("SUB") != "":
		get_tree().quit()
		return
	t.td.dirt = 70.0
	main.start_siphon(t)
	var sg = main.siphon_game
	for q in range(26):
		sg.target = Vector3(-0.1 + q * 0.004, sg.floor_top, 0.05)
		sg.pressing = true
		await get_tree().process_frame
	await snap("sift_siphon")
	get_tree().quit()

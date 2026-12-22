extends Node
## Pictures of the courtships. SHOTLIST="angelfish:show:kiss:2.0 betta:lay:wrap:2.5 ..." -> court_<n>.png
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.visible = false
	RenderingServer.render_loop_enabled = false      # only the pictures themselves are drawn
	var t = main.tanks[0]
	main.set_process(false)
	Game.minutes = 12 * 60
	main.player.visible = false
	var cam := Camera3D.new()
	cam.fov = 40
	cam.near = 0.01
	add_child(cam)
	cam.make_current()
	var n := 0
	for job in OS.get_environment("SHOTLIST").split(" "):
		var w := job.split(":")
		var sp := w[0]
		t.td.water = Data.FISH[sp].water
		t.td.fish = []
		t.td.eggs = []
		t.td.dirt = 0.0
		t.td.algae = 0.0
		for q in range(2):
			var f: Dictionary = Game.new_fish(sp)
			f.sex = ["m", "f"][q]
			f.hunger = 0.0
			t.td.fish.append(f)
		t.rebuild_contents()
		await get_tree().process_frame
		var egg = null
		if Data.BREED[sp].kind == "eggs" and w[1] != "show":
			var pl: Array = t.egg_place(Data.BREED[sp].get("spot", "floor"))
			egg = {"sp": sp, "n": 7, "t": 99.0, "x": pl[0].x, "y": pl[0].y, "z": pl[0].z, "ox": pl[1].x, "oy": pl[1].y, "oz": pl[1].z}
			t.td.eggs = [egg]
			t._refresh_eggs()
		for x in t.fish_nodes:
			x._pick_action()
			x.state = "wander"
		for q in range(30):
			if t.courtship.start(sp, w[1], egg):
				break
		if t.courtship.dates.is_empty():
			print("COURT no date for ", job)
			continue
		var d: Dictionary = t.courtship.dates[0]
		d.i = d.acts.find(w[2])
		var frames := 0
		while (d.i >= d.acts.size() or d.acts[d.i] != w[2] or not d.lock or d.t < float(w[3])) and frames < 1500 and t.courtship.dates.has(d):
			frames += 1
			t.cam_d = 1.0
			var mid: Vector3 = (t.fish_nodes[0].position + t.fish_nodes[1].position) * 0.5
			if w[1] == "care" or w[2] in ["rows", "clean", "stick"]:
				mid = mid.lerp(d.spot, 0.6)
			var L: float = t.fish_nodes[0].L
			cam.global_position = t.water_root.to_global(mid + Vector3(0.0, L * 0.25, clampf(L * 3.2, 0.12, 0.6)))
			cam.look_at(t.water_root.to_global(mid))
			await get_tree().process_frame
		RenderingServer.render_loop_enabled = true
		for q in range(3):
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("court_%d.png" % n))
		print("saved court ", n, " ", job, " frames ", frames)
		n += 1
		RenderingServer.render_loop_enabled = false
	get_tree().quit()

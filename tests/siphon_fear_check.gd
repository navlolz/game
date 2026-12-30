extends Node
## Run with --fixed-fps 60. The fish and the gravel siphon: timid ones keep away from it and bunch up, followers come
## along behind it, bold ones rush at it, nobody swims through it, leaves the water or stays upset afterwards.
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func _ready() -> void:
	seed(3)
	Engine.max_fps = 0
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	for set_ in [["neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra", "angelfish", "cory", "cory", "cory", "pleco"],
			["oscar", "jack_dempsey", "fancy_goldfish", "fancy_goldfish", "kuhli_loach", "cherry_shrimp", "cherry_shrimp", "mystery_snail", "betta"]]:
		t.td.fish.clear()
		for id in set_:
			t.td.fish.append(Game.new_fish(id))
		t.td.dirt = 80.0
		t.rebuild_contents()
		for i in range(240):
			await get_tree().physics_frame
		main.start_siphon(t)
		var g = main.siphon_game
		var gap := {}
		var beside := {}          # share of the time close to the tube
		var n := 0
		var early := 0
		var through := 0
		for i in range(60 * 34):
			g.pressing = fmod(i / 60.0, 6.0) < 5.0
			g.target = Vector3(sin(i / 60.0 * 0.3) * t.W * 0.4, g.floor_top, cos(i / 60.0 * 0.8) * t.D * 0.3)
			await get_tree().physics_frame
			if g.finished:
				break
			n += 1
			if i == 60 * 24:
				early = g.fear.trails + g.fear.rushes * 3
			for f in t.fish_nodes:
				var d := Vector2(f.position.x - g.siphon.position.x, f.position.z - g.siphon.position.z).length()
				gap[f.data.sp] = gap.get(f.data.sp, 0.0) + d
				beside[f.data.sp] = beside.get(f.data.sp, 0.0) + (1.0 if d < 0.2 else 0.0)
				if d < g.TUBE_R * 0.9 and i > 30 and not f.state in ["hiding", "go_hide"]:
					through += 1
				ok(absf(f.position.x) < t.W * 0.5 and absf(f.position.z) < t.D * 0.5 and f.position.y < t.water_h and f.position.is_finite(), "%s out of the water at %s" % [f.data.sp, f.position])
				if bad > 5:
					get_tree().quit(1 if bad else 0)
					return
		var line := []
		for sp in gap:
			gap[sp] /= float(n * set_.count(sp))
			beside[sp] /= float(n * set_.count(sp))
			line.append("%s %.2f m, close %.0f%%" % [sp, gap[sp], beside[sp] * 100.0])
		var fear = g.fear
		print("mean distance: ", ", ".join(line), " | bolts %d, trailing %d, rushes %d, through %d of %d" % [fear.darts, fear.trails, fear.rushes, through, n * set_.size()])
		ok(fear.trails + fear.rushes * 3 - early < early * 0.35, "still after it at the end: %d, then %d" % [early, fear.trails + fear.rushes * 3 - early])
		ok(fear.darts > 3, "nobody bolts")
		ok(fear.trails > 5, "nobody follows")
		ok(through < n * set_.size() * 0.004, "swimming through the tube")
		if "neon_tetra" in set_:
			ok(beside.neon_tetra < 0.21, "tetras don't keep clear of it: %.2f" % beside.neon_tetra)      # 0.22 would be chance
		else:
			ok(fear.rushes > 2, "no rushes")
		main.hud.close_panel()
		for i in range(60 * 8):
			await get_tree().physics_frame
		ok(not t.fish_nodes.any(func(f): return f.state == "wary"), "still upset")
	print("SIPHON FEAR FAIL %d" % bad if bad else "SIPHON FEAR OK")
	get_tree().quit(1 if bad else 0)

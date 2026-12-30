extends Node
## Run with --fixed-fps 60. Nobody swims through a snail's shell, whatever they are up to.
func _ready() -> void:
	seed(int(OS.get_environment("SEEDX")) + 6)
	Engine.max_fps = 0
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	t.td.fish.clear()
	for id in ["mystery_snail", "mystery_snail", "mystery_snail", "mystery_snail", "cory", "cory", "cory", "kuhli_loach", "pleco", "neon_tetra", "neon_tetra", "neon_tetra", "angelfish", "fancy_goldfish", "guppy", "betta"]:
		t.td.fish.append(Game.new_fish(id))
	if OS.has_environment("NOSNAIL"):
		t.td.fish = t.td.fish.slice(4)
	t.rebuild_contents()
	for i in 120:
		await get_tree().process_frame
	var n := 0
	var deep := 0
	var worst := {}
	var jump := 0.0
	var was := {}
	for i in range(60 * 35):
		if i % 900 == 300:                 # right through the middle of them, on purpose
			for f in t.fish_nodes:
				if not f.crawler:
					f.target = t.fish_nodes[0].position
		if i == 1500:
			t.feed()
		await get_tree().process_frame
		for f in t.fish_nodes:
			if not is_instance_valid(f) or f.crawler or f.state in ["hiding", "go_hide", "leave_hide", "mate"]:
				if is_instance_valid(f):
					was.erase(f.get_instance_id())
				continue
			if was.has(f.get_instance_id()):
				var far: float = f.position.distance_to(was[f.get_instance_id()][0])
				if far > jump and far > 0.05:
					print("  step %.3f m: %s, %s after %s, frame %d, %s to %s, decor moves %.3f" % [far, f.data.sp, f.state, was[f.get_instance_id()][1], i, was[f.get_instance_id()][0], f.position, t.push_out_of_decor(was[f.get_instance_id()][0], f.L * 0.3).distance_to(was[f.get_instance_id()][0])])
				jump = maxf(jump, far)
			was[f.get_instance_id()] = [f.position, f.state]
			for s in t.fish_nodes:
				if is_instance_valid(s) and s.sp.shape == "snail":
					n += 1
					var d: float = t.shell_overlap(f, s).length()
					if d > 0.006:
						deep += 1
						worst[f.data.sp] = maxf(worst.get(f.data.sp, 0.0), snappedf(d * 1000.0, 1.0))
	var ok := deep < n * 0.0006 and jump < 0.05
	print("%d of %d pairs more than 6 mm into a shell %s, longest step %.3f m" % [deep, n, worst, jump])
	print("SHELL OK" if ok or n == 0 and jump < 0.05 else "SHELL FAIL")
	get_tree().quit()

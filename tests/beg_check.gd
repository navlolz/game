extends Node3D
## Counts frames: run with --fixed-fps 60.
## Feeding time: hungry fish crowd under the tub and gulp at the surface, follow it, eat with their mouths,
## and calm down when it's put away. Full fish and sick fish stay out of it. SHOTS_DIR: pictures too.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)
func snap(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for k in range(2):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	print("saved ", n)
	RenderingServer.render_loop_enabled = false
var pairs := 0
var deep := 0
var turns := {}
## Lets game time pass, noting how often two bodies are well inside each other and who gets a go at the surface.
func wait(t, secs: float) -> int:
	var peak := 0
	var left := secs
	while left > 0.0:
		await get_tree().process_frame
		left -= get_process_delta_time()
		peak = maxi(peak, up_there(t))
		var l: Array = t.fish_nodes
		for i in range(l.size()):
			if l[i].state == "beg" and absf(l[i]._mouth().y - t.water_h) < 0.01:
				turns[l[i]] = true
			for j in range(i + 1, l.size()):
				if l[i].state in t.NO_SPACE or l[j].state in t.NO_SPACE:
					continue
				pairs += 1
				var by: float = t.body_overlap(l[i], l[j]).length()
				if by > (l[i]._bw + l[j]._bw) * 0.5 * 0.35:
					deep += 1
	return peak
func up_there(t) -> int:
	var n := 0
	for f in t.fish_nodes:
		if f.state == "beg" and absf(f._mouth().y - t.water_h) < 0.02:
			n += 1
	return n
func _ready() -> void:
	var pics := OS.get_environment("SHOTS_DIR") != ""
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	main.player.global_position = t.approach_point()
	t.td.fish.clear()
	for q in ["comet", "comet", "platy", "platy", "tiger_barb", "tiger_barb", "angelfish", "guppy", "guppy", "cory"]:
		var fd = Game.new_fish(q)
		fd.hunger = 70.0
		t.td.fish.append(fd)
	t.rebuild_contents()
	for k in range(30):
		await get_tree().process_frame
	main.start_feeding(t)
	var fg = main.feed_game
	if OS.get_environment("SIDE") != "":
		var cam := Camera3D.new()
		t.add_child(cam)
		cam.fov = 34
		cam.position = t.water_root.position + Vector3(0.1, t.water_h * 0.8, 1.1)
		cam.look_at(t.water_root.to_global(Vector3(0, t.water_h * 0.82, 0)))
		cam.make_current()
	fg.target = Vector3(0.1, t.water_h, 0.05)
	var peak: int = await wait(t, 7.0)
	ok(peak >= 3, "only %d fish came up to gulp" % peak)
	if pics:
		await snap("beg_1")
	fg.target = Vector3(-0.15, t.water_h, 0.0)
	await wait(t, 9.0)
	print("deep overlaps %.2f%%, %d fish got a turn" % [100.0 * deep / maxi(1, pairs), turns.size()])
	ok(deep < pairs * 0.01, "fish swim inside each other: %.2f%% of pairs" % [100.0 * deep / maxi(1, pairs)])
	ok(turns.size() >= 6, "only %d fish got a turn at the surface" % turns.size())
	pairs = 0
	deep = 0
	var mx := 0.0
	var n := 0
	for f in t.fish_nodes:
		if f.state == "beg":
			mx += f.position.x
			n += 1
	ok(n > 0 and mx / maxi(n, 1) < 0.05, "they didn't follow the tub (%.2f, %d)" % [mx / maxi(n, 1), n])
	fg._sprinkle(16)
	var dropped: int = 16
	var ate_far := 0
	var chewed := {}
	var high := -1.0
	var gone := 0.0
	var k := -1
	while gone < 22.0:
		await wait(t, 0.001)
		gone += get_process_delta_time()
		k += 1
		for f in t.fish_nodes:
			if f.state == "chew":
				chewed[f] = true
			if f.state in ["eat", "chew", "beg"] and f._fin_tip != Vector3.INF:
				high = maxf(high, (f.transform * f._fin_tip).y - t.water_h)
			if f.state == "eat" and f.sift_step == 1 and is_instance_valid(f.focus) and f._mouth().distance_to(f.focus.position) > f.L * 0.7 + 0.02:
				ate_far += 1
		if k == 100 and pics:
			await snap("beg_2")
	ok(chewed.size() >= 4, "only %d fish chewed" % chewed.size())
	print("tallest fin above the water: %.3f" % high)
	ok(high < 0.03, "a fin stands %.3f out of the water" % high)
	ok(ate_far < 30, "%d frames of sucking food in from far away" % ate_far)
	print("while eating: deep overlaps %.2f%%" % (100.0 * deep / maxi(1, pairs)))
	ok(deep < pairs * 0.015, "fish eat inside each other")
	var left := 0
	for b in t.food_bits:
		if is_instance_valid(b):
			left += 1
			ok(not b.has_meta("taken") or (is_instance_valid(b.get_meta("taken")) and b.get_meta("taken").focus == b), "a flake is stuck as taken")
	ok(left < dropped * 0.5, "%d of %d flakes left" % [left, dropped])
	for f in t.fish_nodes:
		f.data.hunger = 0.0
	await wait(t, 5.0)
	ok(up_there(t) == 0, "full fish still begging")
	for f in t.fish_nodes:
		f.data.hunger = 60.0
	main.hud.close_panel()
	await get_tree().process_frame
	await get_tree().process_frame
	ok(not t.feeding, "feeding never ended")
	for f in t.fish_nodes:
		ok(f.state != "beg", "still begging after the tub is gone")
		ok(f.position.is_finite() and f.position.y < t.water_h + 0.02, "fish out of the water %s" % f.position)
	print("BEG OK" if bad == 0 else "BEG FAIL")
	get_tree().quit(0 if bad == 0 else 1)

extends Node
## Fish wedged between decorations (or a decoration and the glass) always get moved to open water:
## thousands of random spots in crowded tanks.
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	t.set_process(false)
	seed(5)
	var bad := 0
	var worst := 0.0
	var far := 0.0
	var tries := 0
	for layout in range(12):
		t.td.decor = []
		t.rebuild_contents()
		await get_tree().process_frame
		await get_tree().process_frame
		for id in ["skull", "skull", "driftwood", "log", "castle", "rock_cave"]:
			t.add_decor(id)
		for i in range(1500):
			var r := randf_range(0.012, 0.025)
			var m := r / 0.6
			var p: Vector3 = t.clamp_point(Vector3(randf_range(-t.W, t.W) * 0.5, randf_range(0.05, t.water_h), randf_range(-t.D, t.D) * 0.5), m)
			var q: Vector3 = t.push_out_of_decor(t.clamp_point(t.push_out_of_decor(p, r), m), r)
			tries += 1
			far = maxf(far, p.distance_to(q))
			var pen: float = t._push_once(q, r * 0.5, null).distance_to(q)
			if pen > 0.001:
				bad += 1
				print("stuck ", q, " r ", r, " full ", t._push_once(q, r, null).distance_to(q), " again ", t.push_out_of_decor(q, r))
				worst = maxf(worst, pen)
	print("wedged %d of %d, worst %.4f m, biggest move %.3f m" % [bad, tries, worst, far])
	print("WEDGE OK" if bad == 0 else "WEDGE FAIL")
	get_tree().quit(0 if bad == 0 else 1)

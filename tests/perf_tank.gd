extends Node3D
## How long one frame takes with you standing at busy aquariums, and what each part of them costs.
func measure(n: int) -> float:
	for k in range(30):
		await get_tree().process_frame
	var s := []
	for k in range(n):
		var a := Time.get_ticks_usec()
		await get_tree().process_frame
		s.append((Time.get_ticks_usec() - a) / 1000.0)
	s.sort()
	return s[s.size() / 2]
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	main.player.set_physics_process(false)
	main.player.global_position = t.approach_point()
	main.player.look_at(Vector3(t.global_position.x, main.player.global_position.y, t.global_position.z))
	t.td.fish.clear()
	for q in ["comet", "comet", "oranda", "platy", "platy", "tiger_barb", "tiger_barb", "angelfish", "guppy", "guppy", "cory", "cory", "neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra"]:
		if not Data.FISH.has(q):
			continue
		t.td.fish.append(Game.new_fish(q))
	t.rebuild_contents()
	Engine.max_fps = 0
	for k in range(200):
		await get_tree().process_frame
	var all := await measure(400)
	print("TANK everything %.2f ms, %d draw calls, %d objects" % [all, RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)])
	for f in t.fish_nodes:
		f.set_process(false)
	print("TANK fish still: saves %.2f ms" % (all - await measure(300)))
	for x in ["bed", "debris"]:
		if x in t and t.get(x) != null:
			t.get(x).set_process(false)
			print("TANK and %s still: saves %.2f ms" % [x, all - await measure(300)])
	t.set_process(false)
	print("TANK tank still too: saves %.2f ms" % (all - await measure(300)))
	t.visible = false
	print("TANK hidden: saves %.2f ms" % (all - await measure(300)))
	main.set_process(false)
	print("TANK rest of the store still: saves %.2f ms" % (all - await measure(300)))
	print("PERFTANK OK")
	get_tree().quit()

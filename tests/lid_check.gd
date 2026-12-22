extends Node
## No fish of any freshwater kind ever sticks out of the water while it swims about.
## (needs --fixed-fps 60)
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	while t.td.fish.size() > 0:
		t._remove_fish_index(0)
	for sp in ["angelfish", "angelfish", "betta", "discus", "pearl_gourami", "guppy", "platy", "neon_tetra", "oscar"]:
		if Data.FISH.has(sp):
			t.add_fish(sp)
	var worst := {}
	for i in range(1500):
		await get_tree().process_frame
		for f in t.fish_nodes:
			var over: float = f.position.y - f._highest()
			worst[f.data.sp] = maxf(worst.get(f.data.sp, -1.0), over)
			if i % 60 == 0 and f.state in ["swim", "idle"]:
				f.target.y = t.water_h
	var bad := 0
	for k in worst:
		if worst[k] > 0.004:
			print("PROBLEM %s sticks out by %.1f cm" % [k, worst[k] * 100.0])
			bad += 1
	print("LID OK" if bad == 0 else "LID FAIL")
	get_tree().quit(bad)

extends Node
## Run with --fixed-fps 60. Tails move like real ones: no jumps, beats that match the speed, gliding in between,
## and the fin trailing behind the stalk.
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		if bad < 12:
			print("PROBLEM ", what)

func _ready() -> void:
	seed(5)
	Engine.max_fps = 0
	RenderingServer.render_loop_enabled = false
	# by itself, at steady speeds
	for q in [[0.05, 0.05], [0.05, 0.12], [0.05, 0.25], [0.2, 0.1], [0.2, 0.6]]:
		var s := FishSwim.new("slim", 0.0)
		var turns := 0
		var was := 0.0
		var going := 0
		for i in 1200:
			s.step(1.0 / 60.0, q[1], q[0], Vector3.FORWARD, 0.0, 0.0, 0.0)
			if not s.gliding:
				going += 1
				if was < 0.0 and s.stalk >= 0.0:
					turns += 1
			was = s.stalk
		var hz := turns / (going / 60.0)
		var bl: float = q[1] / q[0]
		print("%.2f m long, %.2f m/s (%.1f lengths/s): %.1f beats/s, gliding %.0f%%, tail edge +-%.2f lengths" % [q[0], q[1], bl, hz, 100.0 - going / 12.0, s.sway()])
		ok(hz < 8.0 and (bl < 2.0 or absf(hz - bl / 0.7) < bl / 0.7 * 0.4), "beats don't match the speed")
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	t.td.fish.clear()
	for id in ["neon_tetra", "neon_tetra", "neon_tetra", "guppy", "betta", "angelfish", "fancy_goldfish", "kuhli_loach", "oscar", "cory", "pleco", "cherry_shrimp"]:
		t.td.fish.append(Game.new_fish(id))
	t.rebuild_contents()
	var was := {}
	var jump := {}
	var fast := {}
	for i in range(60 * 30):
		await get_tree().process_frame
		if i == 600 or i == 1200:
			t.fish_nodes.map(func(f): f.vel *= 3.0)
		for f in t.fish_nodes:
			if f.tail_pivot == null or not f.swimmer:
				continue
			var a: float = f.tail_pivot.rotation.y
			var x: float = f.tail_pivot.position.x / f.L
			ok(is_finite(a) and absf(a) < 1.6 and absf(x) < 0.35, "%s tail at %.2f, %.2f" % [f.data.sp, a, x])
			if was.has(f):
				jump[f.data.sp] = maxf(jump.get(f.data.sp, 0.0), absf(a - was[f][0]))
				fast[f.data.sp] = maxf(fast.get(f.data.sp, 0.0), absf(x - was[f][1]))
			was[f] = [a, x]
	for id in jump:
		print("%s: at most %.2f rad and %.3f lengths a frame" % [id, jump[id], fast[id]])
		ok(jump[id] < 0.4 and fast[id] < 0.06, "%s twitches" % id)
	print("SWIM FAIL %d" % bad if bad else "SWIM OK")
	get_tree().quit()

extends Node
## The player never freezes on open floor: rounding in the physics used to wedge the body against the flat ground now and then.
## Starts thousands of times from corners it is pressed against; every start has to move. FIX=0: without the cure, to see the trouble.
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	seed(int(OS.get_environment("SEED")))
	var p = main.player
	main.set_process(false)
	p.set_physics_process(false)
	for t in main.tanks:
		t.process_mode = Node.PROCESS_MODE_DISABLED
	p.enabled = true
	Input.action_press("move_forward")
	Input.action_press("sprint")
	if OS.has_environment("MARGIN"):
		p.safe_margin = float(OS.get_environment("MARGIN"))
	if OS.get_environment("FIX") == "0":
		p.unwedge = false
	var frozen := 0
	var n := 90000
	var worst := 0
	for k in range(n):
		if k % 500 == 0:
			await get_tree().physics_frame
		# pressed against the door frame or a tank corner, with a heading that slides along it
		var door := k % 2 == 0
		p.global_position = Vector3(0.99985, 0.00094, -6.49996) if door else Vector3(-1.4, 0.00094, -4.71996)
		p.global_position += Vector3(randf_range(-0.05, 0.02), randf_range(-0.0001, 0.0001), randf_range(-0.0002, 0.0002))
		p.velocity = Vector3.ZERO
		p.rotation.y = atan2(-randf_range(0.6, 1.2), -1.0 if door else 1.0)
		var from: Vector3 = p.global_position
		var f := 0
		while f < 12 and Vector2(p.global_position.x - from.x, p.global_position.z - from.z).length() < 0.02:
			p._physics_process(1.0 / 60.0)
			f += 1
		worst = maxi(worst, f)
		if f >= 12:
			frozen += 1
			if frozen < 3:
				print("PROBLEM frozen at ", from, " y now ", p.global_position.y, " floor ", p.is_on_floor())
	print("WALK %s: froze %d times in %d starts, slowest start %d ticks" % ["OK" if frozen == 0 else "FAIL", frozen, n, worst])
	get_tree().quit(0 if frozen == 0 else 1)

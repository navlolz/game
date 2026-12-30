extends Node
## Run with --fixed-fps 60. Shoppers wait their turn: never two in the same place in front of a shelf or an aquarium,
## the line moves on, and everybody still gets served.
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		if bad < 12:
			print("PROBLEM ", what)

func _ready() -> void:
	seed(4)
	Engine.max_fps = 0
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	for i in 30:
		await get_tree().process_frame
	var Cust = load("res://scripts/world/customer.gd")
	var shelf = null
	for s in main.shelves:
		if s.sd.slots.any(func(q): return q.pid != "" and int(q.count) > 0):
			shelf = s
			break
	var pid := ""
	for q in shelf.sd.slots:
		if q.pid != "":
			pid = q.pid
			q.count = 9
			break
	var tank = main.tanks[0]
	tank.td.fish.clear()
	for i in 14:
		tank.td.fish.append(Game.new_fish("neon_tetra"))
	tank.rebuild_contents()
	for k in 7:             # all at once: four for the same shelf, three for the same aquarium
		var c = Cust.new()
		main.add_child(c)
		main.customers.append(c)
		c.global_position = Vector3(-1.5 + k * 0.5, 0, 4.6)
		c.setup(main, [{"kind": "product", "id": pid, "qty": 1}] if k < 4 else [{"kind": "fish", "id": "neon_tetra", "qty": 1}])
		c.patience = 9999.0
	var all: Array = main.customers.slice(-7)
	var close := {}
	var worst := 9.0
	var waited := {}
	var done := {}
	for i in range(60 * 75):
		await get_tree().process_frame
		for a in all.size():
			var c = all[a]
			if not is_instance_valid(c):
				done[a] = true
				continue
			if c.lined:
				waited[a] = true
			if c.state in ["to_queue", "queue", "waiting"]:
				done[a] = true
			for b in range(a + 1, all.size()):
				var o = all[b]
				if is_instance_valid(o) and c.arrived and o.arrived and c.place != Vector3.INF and o.place != Vector3.INF:
					var d := Vector2(c.global_position.x - o.global_position.x, c.global_position.z - o.global_position.z).length()
					worst = minf(worst, d)
					if d < 0.42:
						close["%d %d" % [a, b]] = close.get("%d %d" % [a, b], 0) + 1
		if done.size() == all.size():
			print("all served after %.0f s" % (i / 60.0))
			break
	print("%d of 7 waited their turn, nearest two standing people %.2f m" % [waited.size(), worst])
	ok(waited.size() >= 3, "nobody waits")
	ok(close.is_empty(), "standing in each other: %s" % close)
	ok(done.size() == all.size(), "only %d of 7 got through: %s" % [done.size(), all.filter(is_instance_valid).map(func(c): return c.state)])
	print("LINE FAIL %d" % bad if bad else "LINE OK")
	get_tree().quit()

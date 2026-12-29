extends Node
## (run with --fixed-fps 60) Plants: lean with the current (and stand up when it stops), part around a fish and close again, never blow up, stay in the tank.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	t.process_mode = Node.PROCESS_MODE_DISABLED
	t.cam_d = 0.5
	var mo = t.plants_move
	for id in ["vallisneria", "anubias", "hornwort", "amazon_sword", "java_fern", "hairgrass", "java_moss", "moss_ball"]:
		t.td.plants.append({"id": id, "x": randf_range(-0.7, 0.7), "z": randf_range(-0.15, 0.1), "growth": 1.0})
	t.rebuild_contents()
	for f in t.fish_nodes:
		f.position = Vector3(0, t.water_h - 0.02, 0.2)
	await get_tree().process_frame
	# a steady current along +x: limp ones lean far, stiff ones hardly, all of them downstream
	t.flow_src = Vector3(-1.0, t.water_h * 0.4, 0)
	t.flow_dir = Vector3.RIGHT
	t.flow_halfw = 0.0
	var lean := {}
	for power in [0.0, 0.15, 0.6, 5.0]:
		t.flow_power = power
		mo.reset()
		for k in range(500):
			mo.step(1.0 / 60.0)
		for pl in t.plant_nodes:
			var o: Dictionary = mo._of(pl)
			if o.kind == "":
				continue
			var q: Vector2 = o.q
			ok(q.is_finite() and q.length() <= 0.951, "%s bends %s" % [pl.name, q])
			ok(q.distance_to(o.to) < 0.02, "%s never settles: %s, should be %s" % [pl.name, q, o.to])
			if power == 0.0:
				ok(q.length() < 0.001, "%s leans in still water" % pl.name)
			lean["%s %.2f" % [o.kind, power]] = maxf(q.length(), lean.get("%s %.2f" % [o.kind, power], 0.0))
	for p in [0.15, 0.6]:
		ok(lean["ribbon %.2f" % p] > lean["broad %.2f" % p], "stiff leaves lean as far as limp ones")
	ok(lean["ribbon 0.60"] >= lean["ribbon 0.15"] and lean["ribbon 5.00"] < 0.96, "more current, more lean, up to a point")
	print("lean: ", lean)
	# a fish through the middle of the tallest one
	t.flow_power = 0.0
	mo.reset()
	for k in range(300):
		mo.step(1.0 / 60.0)
	var pl = null
	for x in t.plant_nodes:
		if x.get_meta("motion", "") == "ribbon":
			pl = x
	t.add_fish("neon_tetra")
	await get_tree().process_frame
	var fish = null
	for f in t.fish_nodes:
		if is_instance_valid(f) and not f.crawler:
			fish = f
	var most := 0
	var pulled := 0.0
	var tilt := 0.0
	for k in range(240):
		var x := -0.3 + k * 0.0025
		fish.position = pl.position + Vector3(x, 0.18, 0.0)
		fish.vel = Vector3(0.15, 0, 0)
		mo.step(1.0 / 60.0)
		var o: Dictionary = mo._of(pl)
		most = maxi(most, o.n)
		tilt = maxf(tilt, o.q.x)
		pulled = maxf(pulled, fish.in_leaves)
	ok(most >= 1 and pulled > 0.8, "leaves don't part (%d, %.2f)" % [most, pulled])
	# the siphon through it: it gives way, the tube never sits in its stalk, and it recovers
	fish.position = Vector3(9, 0.2, 9)
	for k in range(90):
		mo.step(1.0 / 60.0)
	var bent := 0.0
	var stuck := 0
	var solid := 0
	for k in range(200):
		var x: float = pl.position.x - 0.2 + k * 0.002
		var foot := Vector3(x, t.floor_y(), pl.position.z + 0.004)
		mo.hold("siphon", foot, Vector3(x, t.water_h, foot.z), 0.022, 1.0 / 60.0, 1.0)
		mo.step(1.0 / 60.0)
		var o: Dictionary = mo._of(pl)
		bent = maxf(bent, o.q.length())
		if o.n > 0 and o.push[0][2].w > 0.5: solid += 1
		var mid: Vector3 = pl.position + Vector3(0, o.h * 0.6, 0) + mo.moved(pl, o.h * 0.6)
		if Vector2(mid.x - x, mid.z - foot.z).length() < 0.012: stuck += 1
	print("tube: bent %.2f, solid %d, stalk inside %d" % [bent, solid, stuck])
	ok(bent > 0.12 and solid > 60, "the siphon passes through the plant")
	ok(stuck < 25, "the tube sits in the stalk for %d frames" % stuck)
	for k in range(260):
		mo.step(1.0 / 60.0)
	ok(mo.tools.is_empty() and mo._of(pl).n == 0 and mo._of(pl).q.length() < 0.06, "doesn't spring back after the siphon")
	ok(tilt > 0.005 and tilt < 0.6, "plant dragged by %.3f" % tilt)
	for k in range(300):
		mo.step(1.0 / 60.0)
	ok(mo._of(pl).n == 0 and mo._of(pl).q.length() < 0.01 and fish.in_leaves == 0.0, "doesn't come back to rest: %s" % mo._of(pl).q)
	# bites and brushes, on a slow computer too
	for k in range(200):
		t.wiggle_plant(t.plant_nodes.pick_random(), Vector3(1, 0, 0), 2.0)
		mo.step(0.2)
		for x in t.plant_nodes:
			ok(mo._of(x).q.is_finite() and mo._of(x).q.length() <= 0.951, "blows up")
	# eggs on a leaf go with it
	t.td.eggs = [{"sp": "angelfish", "n": 6, "x": pl.position.x + 0.01, "y": pl.position.y + 0.25, "z": pl.position.z, "ox": 1.0, "oy": 0.0, "oz": 0.0, "t": 5.0}]
	t._eggs_seen.clear()
	t._refresh_eggs()
	ok(t.egg_nodes.size() == 1 and t.egg_nodes[0].get_meta("leaf", null) == pl, "eggs not on the leaf")
	var home: Vector3 = t.egg_nodes[0].position
	t.flow_power = 0.6
	mo._look = 0.0
	for k in range(200):
		mo.step(1.0 / 60.0)
	t._eggs_on_leaves()
	ok(t.egg_nodes[0].position.distance_to(home) > 0.003, "eggs left behind by the leaf")
	# plants taken away in the middle of it
	t.td.eggs.clear()
	t.td.plants.clear()
	t.rebuild_contents()
	mo.step(0.05)
	await get_tree().process_frame
	mo._look = 0.0
	mo.step(0.05)
	ok(mo.s.is_empty() or t.plant_nodes.is_empty(), "remembers plants that are gone")
	# fish do swim through them
	for id in ["vallisneria", "vallisneria", "hornwort", "amazon_sword"]:
		t.td.plants.append({"id": id, "x": randf_range(-0.6, 0.6), "z": randf_range(-0.15, 0.1), "growth": 1.0})
	t.rebuild_contents()
	t.refresh_equipment()
	t.process_mode = Node.PROCESS_MODE_INHERIT
	var threads := 0
	var inside := 0
	var us := 0
	for k in range(60 * 40):
		await get_tree().process_frame
		t.cam_d = 0.5
		for f in t.fish_nodes:
			if k % 600 == 0 and not f.crawler:
				f.focus = null
				f._start_thread()
			if f.state == "thread":
				threads += 1
				inside += int(f.in_leaves > 0.4)
			ok(f.position.is_finite() and absf(f.position.x) <= t.W * 0.5 and absf(f.position.z) <= t.D * 0.5, "%s left the tank" % f.data.sp)
		if k % 10 == 0:
			var a := Time.get_ticks_usec()
			mo.step(1.0 / 60.0)
			us += Time.get_ticks_usec() - a
	ok(threads > 100 and inside > 30, "nobody swims through the plants (%d, %d)" % [threads, inside])
	print("COST %.3f ms a frame, %d fish, %d plants; threading %d frames, %d among the leaves" % [us / 240.0 / 1000.0, t.fish_nodes.size(), t.plant_nodes.size(), threads, inside])
	print("PLANTS OK" if bad == 0 else "PLANTS FAIL")
	get_tree().quit()

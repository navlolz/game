extends Node
## Headless check: store decoration (paint, trim, floor, posters), buying, saving and loading, and the new people.
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(5):
		await get_tree().process_frame
	Game.money = 5000.0
	var m0 := Game.money
	var ok := true
	var say := func(c: bool, what: String) -> bool:
		if not c:
			print("PROBLEM ", what)
		return c
	ok = say.call(Game.decor.mural == Data.DECOR_START.mural and Game.decor_score() == 0 and main.decor_root.get_child_count() == Data.DECOR_START.items.size(), "starter look") and ok
	ok = ok and Game.set_decor("wall", "ocean") and Game.set_decor("trim", "gold") and Game.set_decor("floor", "oak") and Game.set_decor("mural", "reef")
	ok = say.call(is_equal_approx(m0 - Game.money, 150.0 + 120.0 + 400.0 + 220.0), "spent %.2f" % (m0 - Game.money)) and ok
	# switching back to an owned/free option costs nothing
	var m1 := Game.money
	Game.set_decor("wall", "white")
	Game.set_decor("wall", "ocean")
	ok = say.call(is_equal_approx(m1, Game.money), "switching back should be free") and ok
	await get_tree().process_frame
	await get_tree().process_frame
	# all poster art renders
	for pid in Data.POSTERS:
		var tex := PosterArt.texture(pid)
		ok = say.call(tex != null and tex.get_width() == PosterArt.W, "poster art " + pid) and ok
	# put one of everything somewhere by hand
	var p = main.player
	var pl = main.placer
	var n0: int = Game.decor.items.size()
	p.position = Vector3(1.0, 0.1, -1.0)
	var placed := 0
	for kind in Data.DECOR_PLACED:
		for id in Data.DECOR_KINDS[kind]:
			main.hud._place_decor(kind, id)
			var done := false
			for k in range(60):
				p.rotation.y = randf_range(-PI, PI)
				p.cam.rotation.x = randf_range(-0.1, 0.3) if StoreDecor.on_wall(kind) else randf_range(-1.0, -0.3)
				await get_tree().physics_frame
				await get_tree().physics_frame
				if pl.ok:
					p._use("secondary")
					p._use("interact")
					done = not pl.active
					break
			placed += int(done)
			if not done:
				print("couldn't place ", kind, " ", id, ": ", pl.why)
				pl.cancel()
	ok = say.call(placed >= 18 and Game.decor.items.size() == n0 + placed, "placed %d" % placed) and ok
	for it in Game.decor.items:
		ok = say.call(absf(float(it.x)) <= 8.0 and absf(float(it.z)) <= 6.0, "outside: %s" % it) and ok
	# move one, cancel, put one away
	var node = main.decor_root.get_child(2)
	var keep: Dictionary = node.item.duplicate()
	node.interact(p, "pack")
	await get_tree().physics_frame
	p.drop()
	ok = say.call(not pl.active and main.decor_root.get_child(2).item == keep, "cancel should leave it where it was") and ok
	main.decor_root.get_child(2).interact(p, "pack")
	p._use("pack")
	ok = say.call(Game.decor.items.size() == n0 + placed - 1, "put away") and ok
	# furniture built on top of a plant puts it away
	Game.decor.items.append({"kind": "plant", "id": "fern", "x": -5.4, "z": -5.3, "yaw": 0.0})
	main.build_decor()
	main._clear_decor_at(Vector3(-5.5, 0, -5.35), 0.0, 0.6, 0.36)
	ok = say.call(not Game.decor.items.any(func(q): return q.kind == "plant" and is_equal_approx(float(q.x), -5.4)), "plant inside furniture") and ok
	# can't afford
	Game.money = 1.0
	ok = say.call(not Game.set_decor("floor", "walnut"), "bought without money") and ok
	Game.money = 1000.0
	# save and load, also a save from before decorations could be placed
	var score := Game.decor_score()
	ok = say.call(score == 10, "score %d" % score) and ok
	var count: int = Game.decor.items.size()
	main.save_now()
	Game.decor = Data.DECOR_START.duplicate(true)
	Game.load_game()
	ok = say.call(Game.decor.wall == "ocean" and Game.decor.mural == "reef" and Game.decor.items.size() == count and Game.decor_owned.has("poster:koi"), "load") and ok
	Game.decor = {"wall": "sand", "trim": "marine", "floor": "gray", "posters": {"1": "koi", "6": "neon", "8": "reef"}}
	main.save_now()
	Game.load_game()
	ok = say.call(Game.decor.wall == "sand" and Game.decor.items.filter(func(q): return q.kind == "poster").size() == 3, "old save") and ok
	main.build_decor()
	# people: spawn a customer and check the new body parts exist
	main._spawn_customer()
	var c = main.customers[-1]
	var people_ok: bool = c.knees.size() == 2 and c.body_root.get_child_count() > 8
	print("knees ", c.knees.size(), " parts ", c.body_root.get_child_count())
	ok = say.call(people_ok, "people") and ok
	print("DECOR OK" if ok else "DECOR FAIL")
	get_tree().quit(0 if ok else 1)

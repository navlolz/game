extends Node
## The hand truck: load eight boxes, push it round the shop, never through a wall, stock from it, store, save.
## (needs --fixed-fps 60)
var main
var p
var t
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func inside() -> bool:
	var q: Vector3 = t.global_position
	for sx in [-0.44, 0.44]:
		for sz in [-0.44, 0.44]:
			var c: Vector3 = t.to_global(Vector3(sx, 0, sz))
			if (absf(c.x) > 8.05 and c.z < 5.9) or c.z < -11.05 or (c.z > 6.05 and absf(c.x) > 1.3 and c.z < 6.2):
				return false
	return q.is_finite()

func hold(a: String, on: bool) -> void:
	if on: Input.action_press(a)
	else: Input.action_release(a)

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 3)
	p = main.player
	t = main.hand_truck
	# a new game: out of everybody's way
	for i in 5:
		await get_tree().physics_frame
	var q := PhysicsShapeQueryParameters3D.new()
	var deck := BoxShape3D.new()
	deck.size = Vector3(1.0, 0.8, 1.04)
	q.shape = deck
	q.transform = Transform3D(Basis.IDENTITY, t.global_position + Vector3(0, 0.55, 0))
	q.exclude = [t.body.get_rid()]
	for h in t.get_world_3d().direct_space_state.intersect_shape(q):
		ok(false, "starts inside %s at %s" % [h.collider.get_parent().name, h.collider.global_position])
	ok(t.global_position.distance_to(main.job_bench.global_position) > 3.0, "starts in front of the workbench")
	t.from_save({"x": 6.7, "z": -7.3, "yaw": 0.0})
	ok(t.global_position.distance_to(main.job_bench.global_position) > 3.0, "an old game leaves it in front of the workbench")
	for b in main.box_root.get_children():
		b.free()
	for i in range(9):
		main.spawn_box({"type": "fish" if i % 3 == 0 else "product", "id": "neon_tetra" if i % 3 == 0 else "flakes", "count": 6, "delivery": true},
			Vector3(3.0 + (i % 3) * 0.7, 0.3, -8.8 - (i / 3) * 0.6))
	await frames(40)
	main.hand_truck.position = Vector3(1.95, 0, -7.1)
	p.position = Vector3(2.0, 0.1, -8.6)
	t.interact(p, "interact")
	ok(p.pushing == t, "couldn't take the handle")
	await frames(5)
	p.rotation.y = -PI * 0.5       # toward the boxes
	await frames(60)
	ok(absf(wrapf(t.yaw - p.rotation.y, -PI, PI)) < 0.1, "truck didn't swing round")
	hold("move_forward", true)
	await frames(20)
	hold("move_forward", false)
	p.look_target = main.box_root.get_child(0)
	hold("interact", true)
	p._use("interact")
	await frames(240)
	hold("interact", false)
	ok(t.used() == 8, "holding E should fill the truck, it has %d" % t.used())
	ok(main.box_root.get_child_count() == 1, "one box should be left")
	ok(not t.load_box(main.box_root.get_child(0), true), "a ninth box went on")
	if OS.has_environment("SHOTS_DIR"):
		p.pitch = -0.35
		p.cam.rotation.x = -0.35
		await _shot("cart_a")
	# out through the door into the shop
	for wp in [Vector3(0.0, 0, -8.2), Vector3(0, 0, -4.0), Vector3(0, 0, -2.6)]:
		await go(wp)
	ok(p.position.z > -4.5, "didn't get through the staff door: %s" % p.position)
	if OS.has_environment("SHOTS_DIR"):
		p.pitch = -0.3
		p.cam.rotation.x = -0.3
		await _shot("cart_b")
	p.drop()
	ok(p.pushing == null and t.body.collision_layer != 0, "didn't let go")
	await frames(3)
	var b = t.boxes().filter(func(q): return q.content.type == "product")[-1]
	b.interact(p, "interact")
	ok(p.held == b and t.used() == 7, "couldn't take a box off")
	await frames(3)
	if OS.has_environment("SHOTS_DIR"):
		p.position = t.position + Vector3(1.9, 0.1, 1.5)
		p.look_at(Vector3(t.position.x, p.position.y, t.position.z))
		await _shot("cart_c")
		get_tree().quit()
		return
	var sh = main.shelves.filter(func(s): return not s.is_vending())[0]
	var n0: int = b.content.count
	sh.interact(p, "interact", sh.slot_world_pos(1) if sh.has_method("slot_world_pos") else sh.global_position)
	ok(not is_instance_valid(b) or b.content.count < n0, "couldn't stock from it")
	if p.held != null:
		t.interact(p, "interact")
		ok(p.held == null and t.used() == 8, "couldn't put it back")
	# save and load
	Game.minutes = 600.0
	main.save_now(true)
	var saved := Game.boxes.filter(func(q): return q.get("truck", false)).size()
	ok(saved == t.boxes().size(), "saved %d boxes on the truck" % saved)
	ok(absf(float(Game.hand_truck.x) - t.position.x) < 0.01, "parking spot not saved")
	# storage
	p.pushing = null
	t.interact(p, "interact")
	ok(p.pushing == t, "couldn't take it again")
	var prod: int = t.products()
	var before: int = main._backstock_total()
	ok(t.store_all() == prod and main._backstock_total() > before and t.products() == 0, "store all")
	# a loose box: offered without aiming at it, and never left inside the truck
	var bx = main.spawn_box({"type": "product", "id": "flakes", "count": 6}, t.to_global(Vector3(0.1, 0.4, 0.1)))
	for i in range(90):
		await get_tree().physics_frame
	var lp: Vector3 = t.to_local(bx.global_position)
	ok(absf(lp.x) > 0.4 or absf(lp.z) > 0.4, "a box stays inside the truck at %s" % lp)
	ok(p.look_target == bx and "Load" in p.prompt_text(), "the box next to the truck isn't offered: " + p.prompt_text())
	p._use("interact")
	ok(t.boxes().has(bx) or t.products() > 0, "couldn't load it")
	# drive around like a maniac: never through a wall, never stuck for good
	var far := 0.0
	var last: Vector3 = p.position
	for k in range(70):
		p.rotation.y = randf_range(-PI, PI)
		hold("move_forward", true)
		if randf() < 0.3: hold("sprint", true)
		if randf() < 0.3: hold("move_left", true)
		for i in range(45):
			await get_tree().physics_frame
			if not inside():
				ok(false, "truck outside at %s, player %s" % [t.position, p.position])
				break
		for a in ["move_forward", "sprint", "move_left"]:
			hold(a, false)
		far += last.distance_to(p.position)
		last = p.position
		if bad > 3: break
	ok(far > 25.0, "got stuck, moved only %.1f m" % far)
	print("drove %.0f m" % far)
	print("TRUCK OK" if bad == 0 else "TRUCK FAIL")
	get_tree().quit(bad)

func go(wp: Vector3) -> void:
	hold("move_forward", true)
	for i in range(260):
		var d: Vector3 = wp - p.position
		d.y = 0
		if d.length() < 0.25: break
		p.rotation.y = atan2(-d.x, -d.z)
		await get_tree().physics_frame
	hold("move_forward", false)

func _shot(nm: String) -> void:
	for i in range(12):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(nm + ".png"))
	print("saved ", nm)

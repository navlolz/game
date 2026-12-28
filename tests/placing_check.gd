extends Node
## Shelves and tanks go anywhere: move, turn, nudge, snap, refuse what blocks the shop, survive a save. (--fixed-fps 60)
var bad := 0
var main
var p
var m
func ok(c: bool, t: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM: ", t)
func wait(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
func start(cont: bool) -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(cont)
	while not main.world_ready:
		await get_tree().process_frame
	p = main.player
	m = main.mover
	main.hud.help_panel.visible = false
func snap(nm: String) -> void:
	var d := OS.get_environment("SHOTS_DIR")
	if d == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in range(8):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(d.path_join(nm + ".png"))
	print("saved ", nm)
	RenderingServer.render_loop_enabled = false
## Stand at `from` and look at a spot on the floor.
func look(from: Vector3, at: Vector3) -> void:
	p.global_position = from
	p.velocity = Vector3.ZERO
	var d: Vector3 = at - (from + Vector3(0, p.eye_h, 0))
	p.rotation.y = atan2(-d.x, -d.z)
	p.pitch = atan2(d.y, Vector2(d.x, d.z).length())
	p.cam.rotation.x = p.pitch
	await wait(45)
func reaches(q: Vector3) -> bool:
	var path := NavigationServer3D.map_get_path(main.get_world_3d().navigation_map, Vector3(0, 0, 5.0), q, true)
	return not path.is_empty() and Vector2(path[-1].x - q.x, path[-1].z - q.z).length() < 0.35
func key(k: int) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = true
	m.input(e)

func _ready() -> void:
	RenderingServer.render_loop_enabled = OS.get_environment("SHOTS_DIR") == ""
	await start(false)
	Game.money = 9000.0
	var sh = main.shelves[0]
	var t = main.tanks[0]
	var fish: int = t.td.fish.size()
	var home: Vector3 = sh.position
	m.start_move(sh)
	ok(m.active, "V doesn't pick the shelf up")
	await look(Vector3(3, 0.05, 2.5), Vector3(3.2, 0, -0.5))
	ok(m.ok, "can't stand in the open: " + m.why)
	ok(sh.position.distance_to(Vector3(3.2, 0, -0.5)) < 0.15, "the shelf isn't under the crosshair: %s" % sh.position)
	await snap("pl_move")
	m.turn(PI / 12.0)
	m.turn(PI / 12.0)
	await wait(40)
	ok(absf(sh.rotation.y - PI / 6.0) < 0.02, "the wheel doesn't turn it")
	var was: Vector3 = m.pos
	key(KEY_RIGHT)
	key(KEY_RIGHT)
	await wait(30)
	ok(absf(m.pos.x - was.x - 0.05) < 0.006 and absf(m.pos.z - was.z) < 0.006, "the arrows don't nudge it: %s %s" % [was, m.pos])
	# Q puts it back
	p.drop()
	ok(not m.active and sh.position.distance_to(home) < 0.01, "Q doesn't put it back")
	# off to a new place
	m.start_move(sh)
	await look(Vector3(3, 0.05, 2.5), Vector3(3.2, 0, -0.5))
	p._use("interact")
	ok(not m.active, "E doesn't put it down: " + m.why)
	await wait(90)
	ok(reaches(sh.approach_point()), "nobody can walk to the moved shelf")
	# the doorway, and in a person's way
	m.start_move(sh)
	await look(Vector3(0, 0.05, 1.5), Vector3(0, 0, 5.2))
	ok(not m.ok, "you can block the front door")
	await snap("pl_red")
	p._use("interact")
	ok(m.active, "placed in the doorway")
	# with its face against the wall nobody could use it
	m.yaw = PI
	await look(Vector3(5.5, 0.05, -2.5), Vector3(5.5, 0, -5.8))
	ok(not m.ok, "face to the wall is allowed")
	m.yaw = 0.0
	await wait(30)
	ok(m.ok, "back to the wall is refused: " + m.why)
	p._use("interact")
	await wait(60)
	# the big tank moves with its fish in it
	m.start_move(t)
	await look(Vector3(3.6, 0.05, 3.2), Vector3(3.6, 0, 0.2))
	ok(m.ok, "the tank can't stand there: " + m.why)
	await snap("pl_tank")
	p._use("interact")
	await wait(90)
	ok(not m.active and t.td.fish.size() == fish and t.fish_root.get_child_count() >= fish if "fish_root" in t else t.td.fish.size() == fish, "fish lost in the move")
	ok(reaches(t.approach_point()), "nobody can walk to the moved tank")
	# a new one out of its box, flush beside the shelf
	var b = main.spawn_box({"type": "fixture", "id": "shelf_small", "count": 1}, Vector3(0, 1, 2))
	p.pick_up(b)
	ok(m.active and m.box == b, "a carried shelf shows no preview")
	var n0: int = Game.fixtures.size()
	var side: Vector3 = sh.position - Vector3(sh.W + 0.1, 0, 0)
	await look(side + Vector3(0, 0.05, 3.0), side)
	ok(m.ok, "no room beside the other shelf: " + m.why)
	ok(absf(absf(m.pos.x - sh.position.x) - sh.W - 0.012) < 0.005 and absf(m.pos.z - sh.position.z) < 0.005, "it doesn't line up with its neighbour: %s %s" % [m.pos, sh.position])
	await snap("pl_snap")
	p._use("interact")
	await wait(5)
	ok(Game.fixtures.size() == n0 + 1 and main.shelves.size() == 2 and p.held == null, "the new shelf wasn't built")
	# carried outside and dropped: still a box
	b = main.spawn_box({"type": "fixture", "id": "tank_20", "count": 1}, Vector3(0, 1, 2))
	p.pick_up(b)
	await look(Vector3(0, 0.05, -8.5), Vector3(0, 0, -10))
	ok(m.active and not m.takes("interact") and not m.node.visible, "building in the back room")
	p.drop()
	await wait(3)
	ok(not m.active and is_instance_valid(b) and Game.fixtures.size() == n0 + 1 and main.tanks.size() == 1, "dropping the box did something odd")
	# a row across the whole shop: the last piece must be refused
	var refused := false
	for i in range(8):
		b = main.spawn_box({"type": "fixture", "id": "shelf_large", "count": 1}, Vector3(0, 1, 2))
		p.pick_up(b)
		m.yaw = 0.0
		m.turned = true
		var at := Vector3(-6.336 + i * 2.112, 0, -2.2)
		await look(at + Vector3(0, 0.05, 2.4), at)
		if m.ok:
			p._use("interact")
			await wait(3)
		else:
			refused = refused or m.why.begins_with("That would block")
			print("piece %d: %s" % [i, m.why])
			p.drop()
	ok(refused, "you can wall off the back of the shop")
	await wait(120)
	for f in main.fixture_root.get_children():
		ok(reaches(f.approach_point()), "nobody can walk to the %s at %s" % [f.fdata.type, f.position])
	ok(reaches(Vector3(0, 0, -5.3)), "the back room is cut off")
	await snap("pl_row")
	var worst := 0
	m.start_move(main.shelves[0])
	for i in range(30):
		m._checked = ""
		m.ok = true
		var t0 := Time.get_ticks_usec()
		m._check_way(true)
		worst = maxi(worst, Time.get_ticks_usec() - t0)
	print("walking map: %.1f ms at worst" % (worst / 1000.0))
	p.drop()
	# still there after a save
	var spots := {}
	for f in Game.fixtures:
		spots[int(f.uid)] = [f.x, f.z, f.yaw]
	main.save_now(true)
	main.queue_free()
	await get_tree().process_frame
	await start(true)
	ok(Game.fixtures.size() == spots.size(), "pieces lost in the save")
	for f in main.fixture_root.get_children():
		var s: Array = spots[int(f.fdata.uid)]
		ok(f.position.distance_to(Vector3(s[0], 0, s[1])) < 0.001 and absf(angle_difference(f.rotation.y, s[2])) < 0.001, "moved after loading")
	# a save from before: only the name of the spot
	print("PLACING OK" if bad == 0 else "PLACING FAIL")
	get_tree().quit(0 if bad == 0 else 1)

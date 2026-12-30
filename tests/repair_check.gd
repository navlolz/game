extends Node
## Run with --fixed-fps 60. The repair job: every piece of equipment and every fault, played with mouse events; the
## spare part leaves the stock once, the customer pays once, half-done work survives saving, an expired job gives the
## spare back, and the camera always comes home. PART=0..3 plays a quarter of them; without it, all.
var main
var bad := 0
const Robot := preload("res://tests/repair_robot.gd")

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _ready() -> void:
	seed(5)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.spawn_t = 1e9
	for a in Data.ACHIEVEMENTS:
		Game.achievements[a.id] = 1
	Engine.max_fps = 0
	RenderingServer.render_loop_enabled = false
	main.hud.help_panel.visible = false
	var part := OS.get_environment("PART")
	Game.day = 9
	Game.minutes = 9 * 60
	Game.set_open(true)
	Game.money = 5000.0
	Game.hire("cashier")
	if part == "" or part == "0":
		await _rules()
	var n := 0
	for g in RepairBuild.GEAR:
		for f in RepairBuild.GEAR[g].faults:
			n += 1
			if part != "" and n % 4 != int(part):
				continue
			await _one(g, f)
			if g == "tank":
				await _one(g, f, 1 if f[0] == "" else 2)
	print("REPAIR FAIL %d" % bad if bad else "REPAIR OK")
	get_tree().quit()

func _one(g: String, f: Array, size := 0) -> void:
	var what := "%s/%s%s" % [g, f[0], str(size) if size > 0 else ""]
	Game.minutes = 9 * 60
	Game.backstock = {f[2]: 1} if f[2] != "" else {}
	var j: Dictionary = main.jobs.new_repair(g, f[0])
	ok(j.kind == "repair" and Jobs.complaint(j) != "", what + ": no job")
	ok(Data.PRODUCTS.has(RepairBuild.GEAR[g].item) and (f[2] == "" or Data.PRODUCTS.has(f[2])), what + ": unknown item")
	if g == "tank":
		j["size"] = size
		main.jobs.changed()
	main.job_bench.start_repair(j)
	var r = main.job_bench.repair
	ok(r.cam.current, what + ": camera")
	var t := Time.get_ticks_msec()
	var f0 := Engine.get_physics_frames()
	var note := {}
	Robot.LEAVE = g == "heater" and f[0] == ""          # one of them goes without a box
	var fine: bool = await Robot.play(self, r, note)
	print("%-16s %3.0f s  %s" % [what, (Engine.get_physics_frames() - f0) / 60.0, note])
	ok(fine, "%s: %s" % [what, note.get("stuck", "?")])
	ok(not main.job_bench.busy(), what + ": still open")
	ok(main.player.cam.current, what + ": camera not back")
	ok(int(Game.backstock.get(f[2], 0)) == 0, what + ": spare not used")
	ok(j.state == "ready" and int(j.get("stars", 0)) == 5, "%s: %s, %s stars" % [what, j.state, j.get("stars", 0)])
	if fine:
		var before := Game.money
		var pay := float(j.pay)
		ok(bool(j.packed) != Robot.LEAVE, what + ": packed?")
		var plain := Jobs.repair_pay(j, 1.0)
		ok(absf(pay - (plain if Robot.LEAVE else snappedf(plain * Jobs.PACKED_TIP, 0.01))) < 0.02, "%s: pays %.2f" % [what, pay])
		ok(bool(j.packed) == (main.job_bench.waiting.find_children("*", "Label3D", true, false).any(func(l): return l.text == "REPAIRED WITH CARE")), what + ": no box on the bench")
		Game.set_open(true)
		for i in range(150 * 60):
			if not Game.jobs.has(j):
				break
			await get_tree().physics_frame
		ok(not Game.jobs.has(j), what + ": never picked up")
		ok(absf(Game.money - before - pay) < 0.06, "%s: paid %.2f, not %.2f" % [what, Game.money - before, pay])
	Game.jobs.erase(j)
	main.jobs.changed()

func _rules() -> void:
	var jobs = main.jobs
	Game.backstock = {}
	var j: Dictionary = jobs.new_repair("hob", "impeller")
	ok(jobs.new_repair().gear != "hob", "the same thing twice in a row")
	Game.jobs = [j]
	jobs.changed()
	ok(not jobs.finish_repair(j, 1.0), "finished with a broken part")
	main.job_bench.start_repair(j)
	var r = main.job_bench.repair
	while not r.ready_to_work:
		await get_tree().process_frame
	ok(not r.can_switch(), "switch before cleaning")
	for i in range(30):
		if r.next_off().is_empty():
			break
		r.click(r.next_off())
		await frames(40)
	ok(r.next_off().is_empty(), "won't come apart")
	r.pick_up(r.parts[3])
	ok(not r.swap() and r.held != null, "swapped without a spare")
	r.put_down()
	await frames(30)
	r.pick_up(r.parts[0])
	await frames(90)
	# left only scrubs and the part lies still, also when the stroke starts beside it; right only turns
	var bot = preload("res://tests/repair_robot.gd")
	var n: Node3D = r.held.node
	var was: Transform3D = n.global_transform
	var mid: Vector2 = r.cam.unproject_position(n.global_position)
	bot.button(r, MOUSE_BUTTON_LEFT, true, mid + Vector2(500, 260))
	for k in range(14):
		bot.move(r, mid + Vector2(500 - k * 38.0, 260 - k * 20.0))
		await frames(1)
	ok(r.scrubbing and not r.turning, "left doesn't scrub")
	ok(n.global_transform.is_equal_approx(was) or n.global_position.distance_to(was.origin) < 0.0005 and Quaternion(n.global_basis.orthonormalized()).angle_to(Quaternion(was.basis.orthonormalized())) < 0.01, "the part moves while you scrub")
	bot.button(r, MOUSE_BUTTON_LEFT, false, mid)
	bot.button(r, MOUSE_BUTTON_RIGHT, true, mid)
	for k in range(20):
		bot.move(r, mid + Vector2(k * 8.0, 0))
		await frames(1)
	bot.button(r, MOUSE_BUTTON_RIGHT, false, mid)
	ok(Quaternion(n.global_basis.orthonormalized()).angle_to(Quaternion(was.basis.orthonormalized())) > 0.3, "right doesn't turn it")
	# the water goes where the mouse is, at once, and really wets the part there
	bot.move(r, mid)
	bot.space(r, true)
	await frames(6)
	for q in [Vector2(-30, 0), Vector2(30, 0), Vector2(0, 20), Vector2(700, 0)]:
		bot.move(r, mid + q)
		await frames(2)
		var h: Vector3 = r._ray(r.held, r._mouse)
		var wet: Array = r.water._ends.slice(-SprayWater.RAYS).filter(func(e): return e[1])
		var end: Vector3 = wet[0][0] if not wet.is_empty() else Vector3.INF
		if h != Vector3.INF and end != Vector3.INF:
			var there: Vector2 = r.cam.unproject_position(r.to_global(end))
			ok(r.water.hits >= 1, "the water misses")
			ok(there.distance_to(r._mouse) < 90.0, "the water lands %.0f pixels away" % there.distance_to(r._mouse))
			ok(r.held.map.data[r.held.map._at(int((h.x - r.held.map.origin.x) / r.held.map.cell), int((h.y - r.held.map.origin.y) / r.held.map.cell), int((h.z - r.held.map.origin.z) / r.held.map.cell)) + 1] > 0, "dry where the water lands")
		elif q.x > 300.0:
			ok(r.water.hits == 0, "hits something beside the part")
	bot.space(r, false)
	await frames(30)
	ok(r.bottle.power <= 0.0 and r.water._bits.is_empty(), "goes on spraying")
	r.good_enough()
	ok(r.parts[0].done and float(j.clean.lid) < 0.9, "good enough")
	# the part comes while you sit there: the button works at once
	r.pick_up(r.parts[3])
	await frames(30)
	ok(r.act.text.begins_with("Order one") and not r.act.disabled, "can't order it here: " + r.act.text)
	var cash := Game.money
	Game.money = 500.0
	r._act()
	await frames(20)
	ok(jobs.coming("repair_kit") > 0 and r.act.disabled and r.act.text.begins_with("On its way"), "ordered, but: " + r.act.text)
	Game.pending_orders.clear()
	Game.money = cash
	Game.backstock = {"repair_kit": 1}
	await frames(40)
	ok(not r.act.disabled and r.act.text.begins_with("Fit a new one"), "the part is here, but: " + r.act.text)
	ok(r.swap() and not r.swap(), "swap")
	await frames(90)
	main.hud.close_panel()
	await frames(5)
	ok(main.player.cam.current and not main.job_bench.busy(), "leaving half way")
	# saved and loaded half way
	var d: Dictionary = JSON.parse_string(JSON.stringify(j))
	ok(d.fixed and d.clean.size() == 2 and d.gear == "hob", "lost in the save")
	for k in j:
		if d[k] is float and j[k] is int:
			d[k] = int(d[k])
	Game.jobs = [d]
	jobs.changed()
	main.job_bench.start_repair(d)
	r = main.job_bench.repair
	while not r.ready_to_work:
		await get_tree().process_frame
	ok(r.parts[3].done and not r.parts[3].broken and r.parts[0].done and not r.parts[1].done, "carrying on")
	main.hud.close_panel()
	await frames(5)
	# too late: they take it home, and you keep your spare part
	Game.day = int(d.due) + 1
	jobs.morning()
	ok(not Game.jobs.any(func(x): return x.uid == d.uid), "never expires")
	ok(int(Game.backstock.get("repair_kit", 0)) == 1, "spare not given back")
	Game.day = 9
	Game.jobs = []
	# the size of an aquarium is known before you say yes, and saying no costs nothing
	for k in range(3):
		var t: Dictionary = jobs.new_repair("tank", "")
		t["size"] = k
		var g: String = ["7 gallon", "20 gallon", "29 gallon"][k]
		ok(g in Jobs.title(t) and g in Jobs.what(t) and g in Jobs.complaint(t), "no size in the name: " + Jobs.title(t))
		var rep := Game.reputation
		jobs.turn_down(t)
		ok(Game.jobs.is_empty() and Game.reputation == rep, "turning it down")
	Game.day = 8
	for k in range(12):
		ok(int(jobs.new_repair("tank", "").size) == 0, "a big one too early")
	Game.day = 9
	Game.jobs = []
	jobs.changed()

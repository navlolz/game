extends Node
## Counts frames: run with --fixed-fps 60.
## Jobs: every question and brief uses real items; advice sells the item; special orders and built-to-order
## aquariums are packed, picked up, paid once at the till, survive saving, and expire without losing parts.
var main
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func until(f: Callable, secs: float) -> bool:
	for i in range(int(secs * 60)):
		if f.call():
			return true
		await get_tree().physics_frame
	return false

func give(id: String, n := 4) -> void:
	Game.backstock[id] = int(Game.backstock.get(id, 0)) + n

func shot(n: String) -> void:
	if OS.get_environment("SHOTS_DIR") == "":
		return
	RenderingServer.render_loop_enabled = true
	for q in range(3):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	RenderingServer.render_loop_enabled = false
	print("saved ", n)

func pickup(j: Dictionary, what: String) -> void:
	var before := Game.money
	var pay := float(j.pay)
	ok(await until(func(): return not Game.jobs.any(func(x): return x.uid == j.uid), 150.0), what + ": never picked up")
	ok(absf(Game.money - before - pay) < 0.06, "%s: paid %.2f, not %.2f" % [what, Game.money - before, pay])

func _ready() -> void:
	seed(5)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.spawn_t = 1e9              # no other shoppers, so every dollar can be told apart
	for a in Data.ACHIEVEMENTS:
		Game.achievements[a.id] = 1        # no rewards mixed in with the payments
	RenderingServer.render_loop_enabled = OS.get_environment("SHOTS_DIR") == ""
	var jobs = main.jobs
	for q in JobData.QUESTIONS:
		ok(q[1].size() >= 1 and q[2].size() >= 2, "too few answers: " + q[0])
		for id in q[1] + q[2]:
			ok(Data.PRODUCTS.has(id) or Data.FISH.has(id), "unknown item " + id)
		for id in q[1]:
			ok(not id in q[2], "both right and wrong: " + id)
	for b in JobData.BRIEFS:
		for i in range(6):
			var key: String = JobData.PARTS[i][0]
			for id in (JobData.CARE if key == "care" else b[key]):
				ok(id in JobData.options(i) and Data.PRODUCTS.has(id), "%s: %s can't be picked" % [b.title, id])
				ok(key == "tank" or Game.is_unlocked(Data.PRODUCTS[id].lic), "%s needs a licence for %s" % [b.title, id])
	# nothing asked before a cashier is hired, and nothing on the board in the first days
	Game.minutes = 9 * 60
	Game.set_open(true)
	await frames(10)
	ok(Game.jobs.is_empty() and jobs.asker == null, "jobs on day one")
	Game.money = 5000.0
	Game.hire("cashier")
	await frames(5)
	Game.day = 3

	# --- special order: a product, some of it on a shelf, some in storage, some in a box
	var j := {}
	for k in range(400):
		Game.jobs.clear()
		j = jobs.new_special()
		if j.type == "product" and int(j.qty) == 3:
			break
	ok(not jobs.pack(j) or jobs.stock(j.id) >= 0, "packed out of thin air")
	Game.backstock.erase(j.id)
	for s in main.shelves:
		for i in range(s.sd.slots.size()):
			if s.sd.slots[i].pid == j.id:
				s.take(i, 999)
	for b in jobs._boxes(j.id):        # one may have been delivered at the start
		b.free()
	ok(not jobs.pack(j), "packed without stock")
	give(j.id, 1)
	main.spawn_box({"type": "product", "id": j.id, "count": 1}, Vector3(2, 0.4, -8))
	for i in range(main.shelves[0].sd.slots.size()):
		if int(main.shelves[0].sd.slots[i].count) == 0:
			main.shelves[0].add(i, j.id, 1)
			break
	ok(jobs.stock(j.id) == 3, "counts %d of 3" % jobs.stock(j.id))
	main.job_bench.open()
	await shot("jobs_special")
	ok(jobs.pack(j), "could not pack")
	await frames(3)
	ok(jobs.stock(j.id) == 0, "%d left behind" % jobs.stock(j.id))
	ok(not jobs.pack(j), "packed twice")
	await shot("jobs_packed")
	main.hud.close_panel()
	ok(main.player.cam.current, "camera not back")
	ok(await until(func(): return main.customers.size() == 1, 60), "nobody came for it")
	var c = main.customers[0]
	# they give up halfway: nothing is lost, and they come back
	await until(func(): return c.state == "to_queue", 60)
	c.give_up()
	ok(j.state == "ready" and jobs.stock(j.id) == 0, "giving up lost or doubled the order")
	main.save_now(true)
	await pickup(j, "special order")
	ok(jobs.stock(j.id) == 0, "goods came back after paying")

	# --- special order: fish
	for k in range(600):
		Game.jobs.clear()
		j = jobs.new_special()
		if j.type == "fish":
			break
	var t = main.tanks[0]
	t.td.fish.clear()
	t.rebuild_contents()
	ok(not jobs.pack(j), "packed fish that aren't there")
	for k in range(int(j.qty) + 1):
		t.td.fish.append(Game.new_fish(j.id))
	for f in t.td.fish:
		f.sick = false
		f.dead = false
		if f.has("age"):
			f.age = 99.0
	t.rebuild_contents()
	ok(jobs.pack(j), "could not pack fish")
	ok(t.td.fish.size() == 1, "%d fish left in the tank, not 1" % t.td.fish.size())
	await pickup(j, "fish order")

	# --- built to order, for every brief: a perfect one and a poor one
	for b in JobData.BRIEFS:
		Game.jobs.clear()
		j = jobs.new_setup()
		j.title = b.title
		main.job_bench.open()
		if b.title == "River bank":
			for id in b.decor + b.plant + ["decor_skull", "plant_moss_ball", "kit_10", "kit_29"]:
				give(id)
			main.job_bench.open_part = 0
			main.job_bench._fill()
			await shot("jobs_brief")
		var worth := 0.0
		for i in range(6):
			var key: String = JobData.PARTS[i][0]
			var id: String = (JobData.CARE if key == "care" else b[key])[1 if i == 4 else 0]
			give(id, 1)
			var had: int = jobs.stock(id)
			ok(jobs.place(j, i, id), "could not place " + id)
			ok(jobs.stock(id) == had - 1, "placing %s took %d" % [id, had - jobs.stock(id)])
			worth += Game.get_price(id)
			await frames(2)
		ok(not jobs.place(j, 2, "gravel_blue"), "gravel as a decoration")
		if b.title in ["River bank", "Spooky tank", "Lost island"]:
			await frames(40)
			await shot("jobs_built_" + b.title.left(5).to_lower().strip_edges())
		ok(absf(jobs.match_score(j) - 1.0) < 0.001, b.title + ": a perfect one doesn't score full")
		ok(absf(jobs.setup_pay(j) - worth * 1.6) < 0.07, "%s pays %.2f for %.2f" % [b.title, jobs.setup_pay(j), worth])
		ok(jobs.finish_setup(j), "could not finish")
		ok(not jobs.finish_setup(j), "finished twice")
		if b.title == "River bank":
			await frames(150)
			await shot("jobs_done")
			main.hud.close_panel()
			main.player.global_position = Vector3(4.9, 0, -7.4)
			var rc := Camera3D.new()
			add_child(rc)
			rc.look_at_from_position(Vector3(4.9, 1.65, -7.3), Vector3(7.6, 1.35, -8.4))
			rc.make_current()
			await shot("jobs_room")
			rc.queue_free()
			main.player.cam.make_current()
		main.hud.close_panel()
		if b.title in ["River bank", "Spooky tank"]:
			await pickup(j, b.title)
			main.job_bench.refresh()
			ok(main.job_bench.tank == null, "the aquarium is still on the bench")
	# a poor one still sells, for less
	Game.jobs.clear()
	j = jobs.new_setup()
	j.title = "Princess castle"
	for id in ["kit_29", "gravel_black", "decor_skull", "plant_hornwort", "plant_hornwort", "bacteria"]:
		give(id, 1)
	for i in range(6):
		jobs.place(j, i, ["kit_29", "gravel_black", "decor_skull", "plant_hornwort", "plant_hornwort", "bacteria"][i])
	jobs.finish_setup(j)
	ok(int(j.stars) == 2, "poor match got %d stars" % j.stars)
	await pickup(j, "poor aquarium")

	# --- saved and loaded half built, then expired: the parts come back
	Game.jobs.clear()
	j = jobs.new_setup()
	give("kit_10", 1)
	var kits: int = Game.backstock.get("kit_10", 0)
	jobs.place(j, 0, "kit_10")
	main.save_now(true)
	Game.jobs = []
	Game.load_game()
	ok(Game.jobs.size() == 1 and Game.jobs[0].parts[0] == "kit_10" and Game.jobs[0].uid is int, "not saved: %s" % [Game.jobs])
	Game.day = int(Game.jobs[0].due) + 1
	jobs.morning()
	ok(not Game.jobs.any(func(x): return x.uid == j.uid), "still on the board after the due day")
	ok(int(Game.backstock.get("kit_10", 0)) == kits, "kit lost: %s of %d" % [Game.backstock.get("kit_10", 0), kits])

	# --- advice
	Game.jobs.clear()
	Game.minutes = 10 * 60
	Game.set_open(true)
	for id in ["algae_scraper", "medicine", "conditioner", "net"]:
		for s in main.shelves:
			for i in range(s.sd.slots.size()):
				if int(s.sd.slots[i].count) == 0:
					s.add(i, id, 6)
					break
	var asked := 0
	for round in range(3):
		main._spawn_customer()
		c = main.customers[-1]
		c.wants = [{"kind": "product", "id": "net", "qty": 1}, {"kind": "product", "id": "conditioner", "qty": 1}]
		if c.state == "to_item":
			c._next_item()
		jobs.next_ask = 0.0
		if not await until(func(): return jobs.asker != null, 60):
			ok(false, "nobody asked anything")
			break
		asked += 1
		c = jobs.asker
		ok(c.get_prompt(main.player) != "", "no prompt on them")
		if round == 2:      # nobody comes
			ok(await until(func(): return jobs.asker == null, 60), "waits forever")
			ok(c.state != "ask", "stuck asking")
			break
		# standing right inside them, looking away: still possible to talk
		main.player.enabled = true
		main.player.global_position = c.global_position + Vector3(0.05, 0, 0.05)
		main.player.cam.rotation.x = 1.3        # at the ceiling, or a shelf in front would rightly win
		await frames(4)
		ok(main.player.look_target == c, "can't talk to them from up close")
		main.hud.open_advice()
		if round == 0:
			main.player.global_position = c.global_position + Vector3(0, 0, 1.6)
			await shot("jobs_advice")
		var n: int = 0
		for i in range(3):
			if jobs.question.options[i].right == (round == 0):
				n = i
		var id: String = jobs.question.options[n].id
		main.hud.current_panel.get_meta("picks")[n].pressed.emit()
		main.hud.current_panel.get_meta("picks")[n].pressed.emit()
		if round == 0:
			await shot("jobs_advice_done")
			ok(c.current.id == id, "went for %s, not %s" % [c.current, id])
		main.hud.close_panel()
		ok(jobs.asker == null and c.state != "ask", "question still open")
		if round == 0:
			ok(await until(func(): return not is_instance_valid(c) or c.cart.any(func(x): return x.id == id), 60), "didn't take the " + id)
	ok(asked == 3, "asked %d times" % asked)
	# closing time with a question open
	main._spawn_customer()
	jobs.next_ask = 0.0
	await until(func(): return jobs.asker != null, 60)
	c = jobs.asker
	c.give_up()
	await frames(5)
	ok(jobs.asker == null and not is_instance_valid(c.ask_mark), "question mark left on somebody leaving")
	print("JOBS OK" if bad == 0 else "JOBS FAIL")
	get_tree().quit(bad)

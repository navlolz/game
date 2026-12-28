extends Node
## Counts frames: run with --fixed-fps 60.
## Applicants: who asks for work, hiring, pay, raises, saving, and that skills and traits really change the work.
## SHOTS_DIR: pictures too.
var bad := 0
var main

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func snap(n: String) -> void:
	if OS.get_environment("SHOTS_DIR") == "":
		return
	RenderingServer.render_loop_enabled = true
	for k in range(4):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	RenderingServer.render_loop_enabled = false
	print("saved ", n)

func press(text: String) -> bool:
	for b in main.hud.staff_page.find_children("*", "Button", true, false):
		if b.text.to_upper().begins_with(text) and not b.disabled and not b.is_queued_for_deletion():
			b.pressed.emit()
			await get_tree().process_frame
			return true
	return false

func _ready() -> void:
	RenderingServer.render_loop_enabled = false      # drawing only for the pictures
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	Game.money = 3000.0
	ok(Game.applicants.size() == 3, "3 applicants on day one, not %d" % Game.applicants.size())
	ok(Game.applicants.map(func(a): return a.type) == Data.STAFF.keys(), "one for each job")
	# lots of people: values, traits and pay stay sensible
	var cheap := [0.0, 0]
	var dear := [0.0, 0]
	for k in range(600):
		var a := Staff.person(Data.STAFF.keys()[k % 3], [])
		ok(a.skills.all(func(s): return s >= 1 and s <= 5), "skills %s" % [a.skills])
		ok(a.traits.all(func(t): return a.type in Staff.TRAITS[t]["for"]), "trait of another job %s" % [a])
		ok(a.pay > 0.45 and a.pay < 1.6, "pay %.2f" % a.pay)
		var sum: int = a.skills[0] + a.skills[1]
		var b: Array = cheap if sum <= 4 else dear
		if sum <= 4 or sum >= 8:
			b[0] += a.pay
			b[1] += 1
	ok(cheap[0] / cheap[1] < dear[0] / dear[1] - 0.2, "skill should cost more")
	# an old-style employee is average at the normal wage
	ok(Game.employee_wage({"type": "cashier", "name": "X"}) == Game.staff_wage("cashier") and Staff.walk({"type": "stocker"}) == 1.9, "plain employee")
	# the page: look, hire, ad, team
	Game.applicants[0].merge({"name": "Maya", "skills": [4, 3], "traits": ["quick_hands", "chatterbox"], "pay": 1.05}, true)
	Game.applicants[1].merge({"name": "Theo", "skills": [1, 5], "traits": ["whisperer"], "pay": 1.06}, true)
	Game.applicants[2].merge({"name": "Ruth", "skills": [2, 3], "traits": ["loyal", "butterfingers"], "pay": 0.9}, true)
	for k in range(150 if OS.get_environment("SHOTS_DIR") != "" else 1):
		await get_tree().process_frame
	main.hud.open_computer("Staff")
	await get_tree().process_frame
	await snap("ap_list")
	ok(await press("HIRE") and Game.employees.size() == 1 and Game.employees[0].name == "Maya" and Game.applicants.size() == 2, "hire from the page")
	ok(main.staff_nodes.size() == 1 and main.staff_nodes[0].info.look == Game.employees[0].look, "the person you hired walks in")
	await press("JOB AD")
	await snap("ap_ad")
	var m0 := Game.money
	ok(await press("PUT UP THE AD") and is_equal_approx(m0 - Game.money, Staff.AD_COST) and Game.applicants.all(func(a): return a.type == "cashier"), "ad")
	ok(not Game.hire_applicant(0), "a second cashier")
	Game.new_applicants()
	Game.hire_applicant(2)
	Game.hire_applicant(1)
	Game.new_applicants("stocker")
	Game.applicants[0].merge({"traits": ["strong_back", "runner"]}, true)
	Game.hire_applicant(0)
	Game.new_applicants("aquarist")
	Game.hire_applicant(0)
	ok(Game.employees.size() == 5, "full team %d" % Game.employees.size())
	# learning and raises
	Game.employees[0].days = 4
	Game.employees[0].skills = [4, 3]
	Staff.learn(Game.employees[0])
	ok(Game.employees[0].get("offer", -1) == 1, "asks for a raise")
	await press("YOUR TEAM")
	await snap("ap_team")
	var w0 := Game.employee_wage(Game.employees[0])
	ok(await press("RAISE") and Staff.skill(Game.employees[0], 1) == 4 and Game.employee_wage(Game.employees[0]) > w0 and not Game.employees[0].has("offer"), "raise")
	var loyal := {"type": "stocker", "name": "L", "skills": [2, 3], "traits": ["loyal"], "days": 4, "pay": 1.0}
	Staff.learn(loyal)
	ok(Staff.skill(loyal, 0) == 3 and loyal.pay == 1.0 and not loyal.has("offer"), "loyal gets better for free")
	var top := {"type": "stocker", "name": "T", "skills": [5, 5], "days": 30}
	Staff.learn(top)
	ok(not top.has("offer"), "nothing left to learn")
	# save and load
	main.save_now()
	var before := str([Game.employees.map(func(e): return [e.name, e.skills.map(func(s): return int(s)), e.traits, int(e.look)]), Game.applicants.size()])
	Game.employees = []
	Game.applicants = []
	Game.load_game()
	ok(before == str([Game.employees.map(func(e): return [e.name, e.skills.map(func(s): return int(s)), e.traits, int(e.look)]), Game.applicants.size()]), "save")
	ok(await press("LET GO") and Game.employees.size() == 5 and await press("REALLY?") and Game.employees.size() == 4, "let go asks first")
	main.hud.close_panel()
	# the work itself
	Game.employees = [{"type": "cashier", "name": "A", "skills": [5, 5], "traits": ["quick_hands"]}]
	main.refresh_staff()
	var fast: float = await till_time()
	Game.employees = [{"type": "cashier", "name": "B", "skills": [1, 1], "traits": []}]
	main.refresh_staff()
	var slow: float = await till_time()
	ok(fast * 2.0 < slow, "quick cashier %.0f frames, slow one %.0f" % [fast, slow])
	ok(Staff.line_nerves({"type": "cashier", "skills": [3, 5], "traits": ["people_person"]}) < 0.6, "patience")
	var t = main.tanks[0]
	for q in [[1, 5], [5, 1]]:
		t.td.dirt = 60.0
		main.do_tank_task({"tank": t, "kind": "water"}, {"type": "aquarist", "skills": [q[0], 3], "traits": []})
		q.append(t.td.dirt)
		if q[0] == 5:
			ok(t.td.dirt < 12.0, "thorough cleaning %.0f" % t.td.dirt)
		else:
			ok(t.td.dirt > 25.0, "sloppy cleaning %.0f" % t.td.dirt)
	var wc: int = Game.today.water_changes
	main.do_tank_task({"tank": t, "kind": "water"}, {"type": "aquarist", "traits": ["splashy"]})
	ok(Game.today.water_changes == wc + 2, "splashy")
	for f in t.td.fish:
		f.sick = true
	t.nurse(0.5)
	ok(t.sick_count() < t.td.fish.size() and t.sick_count() > 0, "whisperer")
	# two boxes at once, a fumble and a daydream don't lose anything
	Game.employees = [{"type": "stocker", "name": "C", "skills": [5, 5], "traits": ["strong_back", "butterfingers", "daydreamer"]}]
	main.refresh_staff()
	for b in main.box_root.get_children():
		b.queue_free()
	Game.backstock = {}
	for s in main.shelves:
		for sl in s.sd.slots:
			sl.pid = ""
			sl.count = 0
	await get_tree().process_frame
	for k in range(4):
		main.spawn_box({"type": "product", "id": "flakes", "count": 6, "delivery": true}, Vector3(1.5 + k * 0.5, 0.3, -8.5))
	var n = main.staff_nodes[0]
	n.dream_t = 3.0
	var two := false
	for k in range(60 * 60):
		await get_tree().process_frame
		two = two or n.second != null and is_instance_valid(n.second)
		if main.box_root.get_child_count() == 0 and n.carried == null and Game.backstock.get("flakes", 0) == 0 and n.state in ["idle", "to_back"]:
			break
	var have: int = int(Game.backstock.get("flakes", 0)) + n.held_stock().reduce(func(a, v): return v if v is int else a, 0)
	for s in main.shelves:
		for sl in s.sd.slots:
			if sl.pid == "flakes":
				have += int(sl.count)
	ok(two, "a strong back takes two boxes")
	ok(have == 24, "24 tubs delivered, %d there" % have)
	print("APPLICANTS OK" if bad == 0 else "APPLICANTS FAIL %d" % bad)
	get_tree().quit(1 if bad else 0)

func till_time() -> float:
	Game.set_open(true)
	Game.minutes = 600.0
	for q in main.customers.duplicate():
		if is_instance_valid(q):
			q.queue_free()
	main.customers.clear()
	var r = main.register
	for k in range(600):
		await get_tree().process_frame
		if r.cashier != null:
			break
	main.spawn_t = 9999.0
	main._spawn_customer()
	var c = main.customers[-1]
	c.cart = [{"kind": "product", "id": "flakes", "qty": 5, "price": 5.0}]
	c.pays_cash = false
	c.queue_index = r.join(c)
	c.global_position = r.customer_spot()
	c.state = "waiting"
	for k in range(1500):
		await get_tree().process_frame
		if r.cust == c and r.phase == "scan":
			break
	var f := 0.0
	while is_instance_valid(c) and r.cust == c and f < 3000:
		await get_tree().process_frame
		f += 1.0
	return f

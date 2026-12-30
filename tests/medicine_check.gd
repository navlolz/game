extends Node
## (run with --fixed-fps 60) Medicine by hand: fill the cup to the line (through real mouse events), pour it in; too much, too little, nothing at all.
var bad := 0
var main
var t
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func button(which: int, down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = which
	e.pressed = down
	e.position = get_viewport().get_visible_rect().size * Vector2(0.62, 0.45)
	Input.parse_input_event(e)

func frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func fill(g, to: float) -> void:
	button(1, true)
	for i in 900:
		await get_tree().process_frame
		if g.ml >= to:
			break
	button(1, false)
	await frames(40)

func empty(g, dabs: int) -> void:
	var xs := [-0.3, 0.0, 0.3]
	for k in 60:
		if g.stage != g.POUR:
			break
		g.target.x = xs[k % dabs] * t.W
		await frames(12)
		g.left = true
		for i in 75:
			await get_tree().process_frame
			if g.given > g.dose * (k + 1) / float(dabs):
				break
		g.left = false
		await frames(12)

func sicken() -> void:
	t.td.medicated = 0.0
	for f in t.td.fish:
		f.sick = true
		f.health = 90.0
	Game.backstock["medicine"] = 3

func _ready() -> void:
	seed(3)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	t = main.tanks[0]
	# looked, and left it
	sicken()
	main.start_medicine(t)
	await frames(20)
	main.hud.close_panel()
	await frames(5)
	ok(Game.backstock.medicine == 3 and t.td.medicated == 0.0, "looking at the bottle used it up")
	# just right
	main.start_medicine(t)
	var g = main.med_game
	print("dose %d ml, cup %d ml" % [g.dose, g.size])
	ok(get_viewport().get_camera_3d() == g.cam, "no camera")
	var took := 0
	button(1, true)
	while g.ml < g.dose * 0.97 and took < 900:
		took += 1
		await get_tree().process_frame
	button(1, false)
	await frames(30)
	print("filled %.1f ml in %.1f s" % [g.ml, took / 60.0])
	ok(g.ml > g.dose * 0.95 and g.ml < g.dose * 1.2, "filled %.1f" % g.ml)
	# over the line: pour some back
	await fill(g, g.dose * 1.25)
	var was: float = g.ml
	button(2, true)
	for i in 400:
		await get_tree().process_frame
		if g.ml <= g.dose * 1.02:
			break
	button(2, false)
	await frames(30)
	ok(g.ml < was and g.ml > g.dose * 0.7, "poured back to %.1f" % g.ml)
	if g.stage == g.FILL and g.ml < g.dose * 0.95:
		await fill(g, g.dose * 0.97)
	await frames(90)
	ok(g.stage == g.POUR, "doesn't go on by itself with %.1f" % g.ml)
	await frames(80)
	var had: float = g.ml
	await empty(g, 3)
	ok(g.stage == g.WATCH and absf(g.given - had) < 0.5, "poured %.1f of %.1f" % [g.given, had])
	ok(g.spots.size() >= 3, "all in one spot")
	var dye = g.dye
	ok(dye.parcels.size() > 100 and absf(dye.loose() - g.given / g.dose) < 0.08, "%d parcels, %.2f doses loose" % [dye.parcels.size(), dye.loose()])
	# the camera
	var c0: Vector3 = g.cam.position
	g._zoom(0.5)
	g.view_move.y -= 0.1
	await frames(60)
	ok(g.cam.position.distance_to(c0) > 0.1, "the camera doesn't zoom")
	ok(g.cam.position.z > t.D * 0.5 or g.cam.position.y > t.water_h, "the camera is in the water: %s" % g.cam.position)
	g._reset_view()
	for p in dye.parcels:
		ok(absf(p.p.x) < t.W * 0.5 and p.p.y < t.water_h and p.p.y > 0.0, "colour outside the tank")
	await frames(240)
	main.hud.close_panel()
	await frames(10)
	ok(Game.backstock.medicine == 2 and t.td.medicated >= 23.9, "medicated %.1f, left %d" % [t.td.medicated, Game.backstock.medicine])
	ok(t.sick_count() < t.td.fish.size(), "a perfect dose helps nobody")
	ok(get_viewport().get_camera_3d() == main.player.cam, "camera stuck")
	ok(is_instance_valid(dye) and dye.loose() > 0.4, "the dye is gone as soon as you look away")
	ok(t.med_tint < 0.5, "evenly blue at once: %.2f" % t.med_tint)
	for k in 7:
		await frames(360)
		print("  tint %.2f loose %.2f" % [t.td.get("dye", -1.0), dye.loose() if is_instance_valid(dye) else -1.0])
	var tint: float = t.med_tint
	print("dye ", t.td.get("dye"), " medicated ", t.td.medicated, " cared ", t.cared_for)
	ok(not is_instance_valid(dye) and tint > 0.5, "after a minute: cloud %s, tint %.2f" % [is_instance_valid(dye), tint])
	for h in 5:
		t.sim(1.0)
	t.refresh_visuals()
	ok(t.med_tint < tint * 0.55, "the blue doesn't fade: %.2f" % t.med_tint)
	for h in 14:
		t.sim(1.0)
	t.refresh_visuals()
	ok(t.med_tint == 0.0, "still blue the next day: %.2f" % t.med_tint)
	# too little
	sicken()
	main.start_medicine(t)
	g = main.med_game
	await fill(g, g.dose * 0.4)
	g._to_pour()
	await empty(g, 1)
	main.hud.close_panel()
	await frames(5)
	ok(t.td.medicated > 5.0 and t.td.medicated < 18.0, "half a dose lasts %.1f h" % t.td.medicated)
	# too much: to the brim, but never more than the cup holds
	sicken()
	main.start_medicine(t)
	g = main.med_game
	button(1, true)
	await frames(700)
	button(1, false)
	await frames(30)
	ok(g.ml <= g.size * 1.1, "the cup runs over")
	g._to_pour()
	await empty(g, 1)
	main.hud.close_panel()
	await frames(5)
	ok(t.td.fish[0].health < 90.0 and t.td.fish[0].health > 60.0, "an overdose does nothing")
	for x in main.tanks:
		pass
	for id in Data.FIXTURES:
		if Data.FIXTURES[id].get("kind", "") == "tank":
			var fake := {"spec": Data.FIXTURES[id]}
			var d: float = main.MedGame.dose_for(fake)
			ok(d >= 5.0 and d <= 190.0, "%s: %.0f ml" % [id, d])
			print("%s %.0f ml" % [id, d])
	print("MEDICINE OK" if bad == 0 else "MEDICINE FAIL")
	get_tree().quit(bad)

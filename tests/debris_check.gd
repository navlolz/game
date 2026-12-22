extends Node
## Counts frames: run with --fixed-fps 60.
## Droppings, chewed-up food and gunk: they appear, sink, and only what's close to the running filter is pulled in.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)
func wait(n: int) -> void:
	for k in range(n):
		await get_tree().process_frame
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	main.player.global_position = t.approach_point()
	await wait(10)
	t.set_process(true)
	for kind in [1, 2, 3]:
		t.td.filter = kind
		t.refresh_equipment()
		await wait(2)
		var d = t.get_debris()
		ok(t._intakes.size() == 1, "filter %d has %d intakes" % [kind, t._intakes.size()])
		var n: Array = t._intakes[0]
		ok(n[0].y > 0.0 and n[0].y < t.water_h and absf(n[0].x) < t.W * 0.5 and absf(n[0].z) < t.D * 0.5 + 0.02, "filter %d intake outside the water %s" % [kind, n[0]])
		d.items.clear()
		var ate := int(t.td.get("filter_ate", 0))
		d.add(TankDebris.POOP, n[0] + Vector3(0.07, 0, 0.05), Vector3.ZERO, Vector3(0.001, 0.001, 0.004), Color.BROWN, 60.0)
		d.add(TankDebris.GUNK, n[0] + Vector3(0.06, 0.02, 0.06), Vector3.ZERO, Vector3.ONE * 0.001, Color.BROWN, 60.0)
		var fl = t.drop_flake(n[0] + Vector3(-0.06, 0.02, 0.06))
		fl.set_meta("float", 0.0)
		var far := Vector3(-n[0].x * 0.8, t.floor_y(), t.D * 0.35)
		d.add(TankDebris.POOP, far, Vector3.ZERO, Vector3(0.001, 0.001, 0.004), Color.BLACK, 60.0)
		await wait(360)
		ok(int(t.td.get("filter_ate", 0)) - ate >= 3, "filter %d only took %d of 3" % [kind, int(t.td.get("filter_ate", 0)) - ate])
		var still := false
		for it in d.items:
			if it[6] == Color.BLACK:
				still = true
		ok(still, "filter %d took something from the far side" % kind)
	Game.power_out = true
	t.refresh_equipment()
	ok(t.get_debris().pull(t._intakes[0][0] + Vector3(0.05, 0, 0.03)) == Vector3.ZERO, "filter sucks with the power out")
	Game.power_out = false
	t.refresh_equipment()
	# overfeeding
	var f = t.fish_nodes[0]
	var spat := false
	for q in range(4800):
		f.data.hunger = 0.0
		if q % 12 == 0 and t.food_bits.size() < 12:
			var b = t.drop_flake(f.position + Vector3(randf_range(-0.03, 0.03), 0.0, randf_range(-0.03, 0.03)))
			b.set_meta("float", 0.0)
		await get_tree().process_frame
		for g in t.fish_nodes:
			g.data.hunger = 0.0
			if g.state == "spew" and g.sift_step == 1:
				spat = true
		if spat:
			break
	ok(spat, "an overfed fish never spat anything out")
	if spat:
		var crumbs := 0
		for it in t.debris.items:
			if it[0] == TankDebris.CRUMB:
				crumbs += 1
		ok(crumbs >= 5, "only %d crumbs" % crumbs)
	t.debris.items.clear()
	t.debris.poop(f)
	ok(t.debris.items[0][7] == f, "dropping not hanging from the fish")
	await wait(300)
	ok(t.debris.items.is_empty() or t.debris.items[0][7] == null, "dropping never let go")
	print("DEBRIS OK" if bad == 0 else "DEBRIS FAIL")
	get_tree().quit(0 if bad == 0 else 1)

extends Node
## Watches the staff work in a crowded shop: nobody walks through furniture or people, gets stuck, or slides sideways.
var bad := 0
func ok(c: bool, m: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM: ", m)

func _ready() -> void:      # runs with --fixed-fps 60
	seed(int(OS.get_environment("SEED")) if OS.has_environment("SEED") else 4)
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	Game.money = 5000.0
	Game.xp = 99999
	for t in ["cashier", "aquarist", "stocker"]:
		Game.hire(t)
	main.refresh_staff()

	# furniture in awkward places: a shelf right in front of another, a tank half in the way
	for f in [["shelf_small", Vector3(-4.0, 0, -1.0), 0.0], ["shelf_small", Vector3(-1.6, 0, -1.0), PI], ["tank_20", Vector3(2.2, 0, -1.2), PI * 0.5], ["tank_20", Vector3(4.6, 0, 0.4), 0.0], ["shelf_small", Vector3(5.6, 0, 2.6), PI * 0.5]]:
		var d: Dictionary = {"uid": Game.next_uid(), "type": f[0], "slot": "", "x": f[1].x, "z": f[1].z, "yaw": f[2]}
		if OS.get_environment("LAYOUT") == "0": break
		if f[0].begins_with("shelf"): d["shelf"] = Game.new_shelf_data(f[0])
		else: d["tank"] = Game.new_tank_data(f[0])
		Game.fixtures.append(d)
		main._spawn_fixture(d)
	main.rebake_nav()
	for pid in ["flakes", "pellets", "net", "conditioner", "algae_wafers", "test_kit", "medicine"]:
		main.spawn_box({"type": "product", "id": pid, "count": 12, "delivery": true}, Vector3(randf_range(-6, 6), 0.4, randf_range(-9.4, -7.4)))
	Game.minutes = 9 * 60
	Game.set_open(true)
	main.player.global_position = Vector3(0, 0, 3.5)
	var st := {}
	var solid := []
	for i in range(60 * int(OS.get_environment("SECS") if OS.has_environment("SECS") else "150")):
		await get_tree().process_frame
		if i % 900 == 0:       # work never runs out
			for t in main.tanks:
				t.td.algae = randf_range(0, 40)
				t.td.dirt = randf_range(0, 50)
			for s in main.shelves:
				for sl in s.sd.slots:
					if sl.pid != "" and randf() < 0.5: sl.count = 1
		if i % 60 == 0:
			solid = main.tanks + main.shelves
		for e in main.staff_nodes:
			if not is_instance_valid(e): continue
			var k: int = e.get_instance_id()
			if not st.has(k): st[k] = {"n": e.type, "last": e.global_position, "walk": 0.0, "in": 0, "bump": 0, "slide": 0, "stuck": 0, "worst": 0, "frames": 0, "jobs": 0, "s": "", "turns": 0, "far": 0}
			var r: Dictionary = st[k]
			var p: Vector3 = e.global_position
			var mv: Vector3 = p - r.last
			mv.y = 0
			r.last = p
			r.walk += mv.length()
			if e.state != r.s:
				if e.state in ["working", "stocking", "haul_to_storage"]:
					r.jobs += 1
					if e.state != "haul_to_storage":
						var pc = e.task.get("tank", e.task.get("shelf"))
						if pc != null and is_instance_valid(pc):
							var l: Vector3 = pc.to_local(p)
							if l.z < 0.0 or Vector2(p.x - pc.approach_point().x, p.z - pc.approach_point().z).length() > 1.3: r.far += 1
				r.s = e.state
			if not e.arrived:
				if mv.length() < 0.002:
					r.stuck += 1
					r.worst = maxi(r.worst, r.stuck)
				else: r.stuck = 0
				if mv.length() > 0.004:
					r.frames += 1
					var f: Vector3 = -e.global_basis.z
					if f.angle_to(mv.normalized()) > 0.9: r.slide += 1
					var body: Vector3 = e.body_root.global_position
					for s in solid:
						if not is_instance_valid(s): continue
						var l: Vector3 = s.to_local(body)
						var hw: float = s.W * 0.5 if "W" in s else 0.55
						var hd: float = s.D * 0.5 if "D" in s else 0.25
						if absf(l.x) < hw + 0.08 and absf(l.z) < hd + 0.08:
							r.in += 1
							break
					for o in main.customers + main.staff_nodes + [main.player]:
						if o != e and is_instance_valid(o) and Vector2(o.global_position.x - body.x, o.global_position.z - body.z).length() < 0.36:
							r.bump += 1
							break
	for k in st:
		var r: Dictionary = st[k]
		print("WALK %s: jobs %d, %.0f m, %.1f m a job, moving %d frames | in furniture %d, through people %d, sideways %d, longest wait %.1fs, wrong spot %d" % [r.n, r.jobs, r.walk, r.walk / maxi(r.jobs, 1), r.frames, r.in, r.bump, r.slide, r.worst / 60.0, r.far])
		if r.n != "cashier":
			ok(r.jobs >= 5, r.n + " hardly works")
			ok(r.in < 12, r.n + " walks through furniture")
			ok(r.bump < r.frames * 0.03 + 10, r.n + " walks through people")
			ok(r.slide < r.frames * 0.06 + 10, r.n + " slides sideways")
			ok(r.worst < 180, r.n + " gets stuck")
			ok(r.far == 0, r.n + " works from the wrong side")
	print("STAFF WALK OK" if bad == 0 else "STAFF WALK FAIL")
	get_tree().quit(bad)

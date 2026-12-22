extends Node
## Every species that breeds goes through its own courtship, spawning and egg care without leaving the tank,
## jumping, or hanging; angelfish really touch lips. PART=0..2 splits the species. Run with --fixed-fps 60.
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
	main.set_process(false)
	Game.minutes = 12 * 60
	var only := OS.get_environment("PART")
	var k := -1
	for sp in Data.BREED:
		k += 1
		ok(Courtship.STYLE.has(sp), sp + " has no courtship")
		if only != "" and k % 3 != int(only):
			continue
		t.td.water = Data.FISH[sp].water
		t.td.fish = []
		t.td.eggs = []
		t.td.court = {}
		for q in range(2):
			var f: Dictionary = Game.new_fish(sp)
			f.sex = ["m", "f"][q]
			f.hunger = 0.0
			t.td.fish.append(f)
		t.rebuild_contents()
		await get_tree().process_frame
		var m = t.fish_nodes[0]
		var f = t.fish_nodes[1]
		for what in ["show", "lay", "care"]:
			var st: Dictionary = Courtship.STYLE[sp]
			if what == "care" and st.care == "":
				continue
			var egg = null
			if Data.BREED[sp].kind == "eggs" and what != "show":
				var pl: Array = t.egg_place(Data.BREED[sp].get("spot", "floor"))
				egg = {"sp": sp, "n": 6, "t": 99.0, "x": pl[0].x, "y": pl[0].y, "z": pl[0].z, "ox": pl[1].x, "oy": pl[1].y, "oz": pl[1].z}
				t.td.eggs = [egg]
			for x in [m, f]:
				x._pick_action()
				x.state = "wander"
			var began := false
			for q in range(20):
				began = began or t.courtship.start(sp, what, egg)
			ok(began, "%s %s: can't start" % [sp, what])
			if not began:
				continue
			var d: Dictionary = t.courtship.dates[0]
			var frames := 0
			var jump := 0.0
			var lips := 9.0
			var locked := {}
			while t.courtship.dates.has(d) and frames < 60 * 100:
				var a: Vector3 = m.position
				var b: Vector3 = f.position
				if d.i < d.acts.size():
					if d.lock:
						locked[d.acts[d.i]] = true
						if d.acts[d.i] == "kiss" and d.t > 0.5:
							lips = minf(lips, m._mouth().distance_to(f._mouth()))
				await get_tree().process_frame
				frames += 1
				t.td.dirt = 0.0
				t.cam_d = 1.0
				t.courtship._tick = 9.0        # nothing starts on its own in here
				for x in t.td.fish:
					x.hunger = 0.0
				if frames > 5:
					jump = maxf(jump, maxf(a.distance_to(m.position), b.distance_to(f.position)))
				for x in [m, f]:
					var p: Vector3 = x.position
					if not p.is_finite() or absf(p.x) > t.W * 0.5 or absf(p.z) > t.D * 0.5 or p.y > t.water_h or p.y < 0.0:
						ok(false, "%s %s: outside the tank %s" % [sp, what, p])
						frames = 99999
						break
			ok(frames < 60 * 100, "%s %s never ended" % [sp, what])
			for act in d.acts:
				ok(locked.has(act), "%s %s: never got into place for '%s'" % [sp, what, act])
			if d.get("forced", 0) > 0:
				print("COURT forced ", sp, " ", what, " ", d.forced)
			ok(jump < 0.03, "%s %s: jumped %.3f" % [sp, what, jump])
			if sp == "angelfish" and what == "show":
				ok(lips < m.L * 0.13, "angelfish lips %.3f apart" % lips)
				print("COURT angelfish lips %.4f m apart, fish %.2f m" % [lips, m.L])
			ok(m.mate == null and f.mate == null, "%s %s: still paired" % [sp, what])
			ok(t.courtship.fresh.is_empty(), "%s %s: eggs left half laid" % [sp, what])
		# on its own: a species that is courting shows it to whoever stands at the glass; a scare ends it cleanly
		t.td.eggs = []
		t.td.court[sp] = 1.0
		for x in [m, f]:
			x._pick_action()
			x.state = "wander"
		t.courtship.rest.clear()
		t.courtship._tick = 0.0
		var waited := 0
		while t.courtship.dates.is_empty() and waited < 60 * 40:
			await get_tree().process_frame
			waited += 1
			t.cam_d = 1.0
			t.td.court[sp] = 1.0
			for x in t.td.fish:
				x.hunger = 0.0
		ok(not t.courtship.dates.is_empty(), sp + " never courts by itself")
		t.courtship._tick = 9.0
		f.data.sick = true
		f.state = "wander"
		for q in range(3):
			await get_tree().process_frame
		ok(t.courtship.dates.is_empty() and m.state != "mate", sp + ": kept going without a partner")
	print("COURTSHIP OK" if bad == 0 else "COURTSHIP FAIL")
	get_tree().quit(bad)

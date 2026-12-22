extends Node
## Proof check of the courtships: pictures of a whole act, one after another, from the front and from above, and
## numbers for how far the two bodies run into each other, into plants' pots and decorations, the glass or the gravel.
## JOB="angelfish:show" -> strip_<k>.png every STEP seconds
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.visible = false
	var pics := OS.get_environment("SHOTS_DIR") != ""
	if pics:
		RenderingServer.render_loop_enabled = false
	var t = main.tanks[0]
	main.set_process(false)
	Game.minutes = 12 * 60
	main.player.visible = false
	var cam := Camera3D.new()
	cam.fov = 40
	cam.near = 0.01
	add_child(cam)
	cam.make_current()
	var jobs := []
	if OS.get_environment("JOB") != "":
		jobs = Array(OS.get_environment("JOB").split(" "))
	else:
		var k := 0
		for sp in Courtship.STYLE:
			k += 1
			if OS.get_environment("PART") == "" or k % 3 == int(OS.get_environment("PART")):
				jobs.append(sp + ":show")
				jobs.append(sp + ":lay")
	var step := float(OS.get_environment("STEP")) if OS.get_environment("STEP") != "" else 1.5
	var n := 0
	for job in jobs:
		var w: PackedStringArray = job.split(":")
		var sp := w[0]
		t.td.water = Data.FISH[sp].water
		t.td.fish = []
		t.td.eggs = []
		t.td.dirt = 0.0
		t.td.algae = 0.0
		for q in range(2):
			var f: Dictionary = Game.new_fish(sp)
			f.sex = ["m", "f"][q]
			f.hunger = 0.0
			t.td.fish.append(f)
		t.rebuild_contents()
		await get_tree().process_frame
		var egg = null
		if Data.BREED[sp].kind == "eggs" and w[1] != "show":
			var pl: Array = t.egg_place(Data.BREED[sp].get("spot", "floor"))
			egg = {"sp": sp, "n": 7, "t": 99.0, "x": pl[0].x, "y": pl[0].y, "z": pl[0].z, "ox": pl[1].x, "oy": pl[1].y, "oz": pl[1].z}
			t.td.eggs = [egg]
		for x in t.fish_nodes:
			x._pick_action()
			x.state = "wander"
		for q in range(30):
			if t.courtship.start(sp, w[1], egg):
				break
		if t.courtship.dates.is_empty():
			print("PROBLEM no date for ", job)
			continue
		var d: Dictionary = t.courtship.dates[0]
		var m = t.fish_nodes[0]
		var f = t.fish_nodes[1]
		var frames := 0
		var into := {}          # act -> share of frames the two bodies overlap, deepest
		var spin := {}          # act -> fastest turn, degrees per second
		var rot := [m.transform.basis.get_rotation_quaternion(), f.transform.basis.get_rotation_quaternion()]
		var wet := {}
		while t.courtship.dates.has(d) and frames < 60 * 90:
			frames += 1
			t.cam_d = 1.0
			t.courtship._tick = 9.0
			var act: String = d.acts[d.i]
			if w.size() > 2 and act != w[2]:      # "betta:lay:wrap": only that act
				if d.i < d.acts.find(w[2]):
					d.i = d.acts.find(w[2])
					d.t = 0.0
					d.wait = 0.0
					d.lock = false
				else:
					break
			if OS.get_environment("DBG") != "" and frames % 60 == 0:
				print("saved dbg ", act, " lock ", d.lock, " wait %.1f" % d.wait, " off ", [m.position.distance_to(m.target) / m.L, f.position.distance_to(f.target) / f.L], m.position - m.target, " v ", m.vel.length(), " c ", d.c)
			await get_tree().process_frame
			for x in [m, f]:
				x.data.hunger = 0.0
			var e: Array = into.get(act, [0, 0.0, 0])
			var dep: float = Courtship.overlap(m, f)[0] / minf(m._bw, f._bw)
			e[2] += 1
			if dep > 0.15:
				e[0] += 1
				e[1] = maxf(e[1], dep)
			into[act] = e
			for q in range(2):
				var x = [m, f][q]
				var r: Quaternion = x.transform.basis.get_rotation_quaternion()
				if frames > 3:
					spin[act] = maxf(spin.get(act, 0.0), rad_to_deg(rot[q].angle_to(r)) * 60.0)
				rot[q] = r
				for s in [-0.42, 0.0, 0.42]:
					var p: Vector3 = x.position - x.transform.basis.z.normalized() * x.L * s
					if absf(p.z) > t.D * 0.5 - 0.004 or absf(p.x) > t.W * 0.5 - 0.004:
						wet[act + " glass"] = wet.get(act + " glass", 0) + 1
					if p.y > t.water_h:
						wet[act + " above water"] = wet.get(act + " above water", 0) + 1
					if p.y < t.floor_y() - 0.004:
						wet[act + " in gravel"] = wet.get(act + " in gravel", 0) + 1
					if t.inside_decor(p, 0.0):
						wet[act + " in decor"] = wet.get(act + " in decor", 0) + 1
			if pics and frames % int(step * 60) == 0 and (w.size() < 3 or d.lock):
				var mid: Vector3 = (m.position + f.position) * 0.5
				var apart: float = m.position.distance_to(f.position)
				var back: float = clampf(maxf(m.L * 2.4, apart * 1.6 + m.L * 1.2), 0.1, 0.9)
				cam.global_position = t.water_root.to_global(mid + Vector3(0, m.L * 0.25, back))
				cam.look_at(t.water_root.to_global(mid))
				RenderingServer.render_loop_enabled = true
				await RenderingServer.frame_post_draw
				await RenderingServer.frame_post_draw
				RenderingServer.render_loop_enabled = false
				get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("strip_%02d.png" % n))
				print("saved %d %s %s t=%.1f" % [n, job, act, d.t])
				n += 1
		var line := ""
		for a in into:
			line += "  %s: touch %d%% deep %.2f turn %d" % [a, 100 * into[a][0] / into[a][2], into[a][1], spin.get(a, 0.0)]
		print("STRIP ", job, line, "  ", wet if not wet.is_empty() else "")
	get_tree().quit()


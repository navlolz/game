extends Node
## Counts frames: run with --fixed-fps 60.
## Food on the bottom, for every substrate: it lands on what you see (never under it), lies still in still water,
## is moved by the current, sticks in the gaps of gravel but not of sand, comes loose when dug out, and stays in the tank.
var bad := 0
var main
var t
var cam
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func snap(n: String, at: Vector3, from: Vector3) -> void:
	if OS.get_environment("SHOTS_DIR") == "":
		return
	cam.global_position = t.water_root.to_global(from)
	cam.look_at(t.water_root.to_global(at))
	cam.make_current()
	RenderingServer.render_loop_enabled = true
	for q in range(3):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	RenderingServer.render_loop_enabled = false
	print("saved ", n)

func clear() -> void:
	for b in t.food_bits:
		b.queue_free()
	t.food_bits.clear()

func stragglers(what: String) -> void:
	for b in t.food_bits:
		var s: Dictionary = b.get_meta("phys")
		if s.mode == "fall":
			print("FALLING %s at %s v %s surface %.4f" % [what, b.position, s.v, FlakePhysics.surface(t, b.position.x, b.position.z)])

func modes() -> Dictionary:
	var m := {"fall": 0, "rest": 0, "stuck": 0, "perch": 0}
	for b in t.food_bits:
		m[b.get_meta("phys").mode] += 1
	return m

## How far each piece of food lies under what you see there (its middle).
func buried() -> int:
	var n := 0
	for b in t.food_bits:
		var s: Dictionary = b.get_meta("phys")
		if s.mode in ["rest", "stuck"] and b.position.y < FlakePhysics.surface(t, b.position.x, b.position.z) - 0.0004:
			n += 1
	return n

func drop(n: int, wide := 0.8) -> void:
	for i in range(n):
		var b = t.drop_flake(Vector3(randf_range(-0.5, 0.5) * wide * t.W, t.floor_y() + randf_range(0.06, 0.12), randf_range(-0.38, 0.38) * t.D))
		b.set_meta("float", 0.0)

func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	seed(3)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.visible = false
	cam = Camera3D.new()
	cam.fov = 24
	cam.near = 0.02
	add_child(cam)
	t = main.tanks[0]
	main.player.global_position = t.approach_point()
	t.td.fish.clear()
	t.td.plants.clear()
	t.td.decor.clear()
	t.rebuild_contents()
	var only := OS.get_environment("SUB")
	for sub in ["gravel_natural", "gravel_black", "aqua_soil", "crushed_coral", "gravel_white", "live_sand"]:
		if only != "" and only != sub:
			continue
		t.td.substrate = sub
		t.refresh_visuals()
		await frames(5)
		t.get_bed().finish_building()
		var sandy: bool = t.bed.sandy
		# --- still water
		t.flow_power = 0.0
		clear()
		drop(60)
		await frames(60 * 15)
		t.flow_power = 0.0
		var m := modes()
		stragglers(sub)
		ok(m.fall == 0, "%s: %d still falling after 15 seconds" % [sub, m.fall])
		ok(buried() == 0, "%s: %d lie under the surface" % [sub, buried()])
		ok((m.stuck == 0) if sandy else (m.stuck >= 5 and m.stuck <= 48), "%s: %d of 60 stuck between the stones" % [sub, m.stuck])
		var was := {}
		for b in t.food_bits:
			was[b] = b.position
			ok(b.get_meta("landed"), "%s: not marked as landed" % sub)
		await frames(180)
		var moved := 0
		for b in was:
			moved += 1 if b.position.distance_to(was[b]) > 0.002 else 0
		ok(moved == 0, "%s: %d moved in still water" % [sub, moved])
		var b0 = t.food_bits[0]
		for b in t.food_bits:
			if absf(b.position.x) < absf(b0.position.x) and b.position.z > 0.0:
				b0 = b
		await snap("flake_" + sub, b0.position, b0.position + Vector3(0.02, 0.07, 0.2))
		# --- the filter's current
		t.flow_src = Vector3(0, t.water_h - 0.03, -t.D * 0.4)
		t.flow_dir = Vector3(0, -0.3, 1).normalized()
		t.flow_halfw = 0.0
		var hopped := {}
		var jump := 0.0
		for k in range(60 * 20):
			t.flow_power = 0.13
			for b in t.food_bits:
				was[b] = b.position
			await get_tree().process_frame
			for b in t.food_bits:
				jump = maxf(jump, b.position.distance_to(was[b]))
				if b.get_meta("phys").mode == "fall":
					hopped[b] = true
				if absf(b.position.x) > t.W * 0.5 or absf(b.position.z) > t.D * 0.5 or not b.position.is_finite():
					ok(false, "%s: out of the tank at %s" % [sub, b.position])
		m = modes()
		print("FLAKES %s: %d lifted by the current, now %s, longest step %.4f" % [sub, hopped.size(), m, jump])
		ok(hopped.size() >= 8, "%s: the current moved only %d" % [sub, hopped.size()])
		ok(m.rest + m.stuck > 20, "%s: nearly all of it blown about" % sub)
		ok(jump < 0.008, "%s: jumped %.4f" % [sub, jump])
		ok(buried() == 0, "%s: %d buried after drifting" % [sub, buried()])
		b0 = t.food_bits[0]
		for b in t.food_bits:
			if b.position.z > b0.position.z:
				b0 = b
		await snap("flake_%s_flow" % sub, b0.position, b0.position + Vector3(-0.03, 0.08, 0.2))
		# --- dug out by a fish
		if not sandy:
			for b in t.food_bits:
				if b.get_meta("phys").mode == "stuck":
					var y0: float = b.position.y
					for q in range(12):
						t.bed.push(b.position, 0.03, 0.12)
					t.flow_power = 0.0
					await frames(150)
					ok(b.get_meta("phys").mode != "stuck" or absf(b.position.y - FlakePhysics.surface(t, b.position.x, b.position.z)) < 0.012, "%s: hangs in the air after digging (%.3f)" % [sub, y0])
					break
	# --- near the filter's intake it's pulled in, off the gravel too; far away it isn't
	t.td.substrate = "gravel_natural"
	t.refresh_visuals()
	await frames(3)
	t.get_bed().finish_building()
	for lvl in [1, 2, 3]:
		if only != "" and only != "gravel_natural":
			break
		t.td.filter = lvl
		t.refresh_equipment()
		t.get_debris()
		await frames(5)
		clear()
		var n0: Vector3 = t._intakes[0][0]
		var close := []
		var floor_ones := []
		var away := []
		for i in range(30):
			var a := randf() * TAU
			var r := randf_range(0.06, 0.2)
			var at: Vector3 = n0 + Vector3(cos(a) * r, randf_range(-0.05, 0.08), absf(sin(a)) * r)
			var on_floor := i % 2 == 0
			if on_floor:
				at.y = t.floor_y() + 0.02
			at = t.clamp_point(at, 0.0)
			var b = t.drop_flake(at)
			b.set_meta("float", 0.0)
			(floor_ones if on_floor else close).append(b)
		for i in range(10):
			var b = t.drop_flake(Vector3(-signf(n0.x + 0.001) * t.W * randf_range(0.2, 0.45), t.floor_y() + 0.05, randf_range(0.0, 0.3) * t.D))
			b.set_meta("float", 0.0)
			away.append(b)
		if lvl == 2:
			await frames(30)
			await snap("flake_intake", n0 + Vector3(0, -0.02, 0), n0 + Vector3(0.12, 0.1, 0.62))
		await frames(60 * 25)
		var gone := func(l: Array) -> int: return l.filter(func(b): return not is_instance_valid(b)).size()
		print("FLAKES filter %d (intake %.2f above the bottom): pulled in %d of 15 from the water, %d of 15 off the gravel, %d of 10 from far away" % [lvl, n0.y - t.floor_y(), gone.call(close), gone.call(floor_ones), gone.call(away)])
		ok(gone.call(close) >= 12, "filter %d leaves food drifting next to it" % lvl)
		ok(gone.call(floor_ones) >= 5, "filter %d leaves food lying next to it" % lvl)
		ok(gone.call(away) == 0, "filter %d takes food from across the tank" % lvl)
	# --- comes down on a decoration, and is eaten or falls apart in the end
	t.flow_power = 0.0
	clear()
	t.td.filter = 1
	t.td.decor = [{"id": "castle", "x": 0.0, "z": 0.0, "rot": 0.0}]
	t.rebuild_contents()
	await frames(3)
	t.refresh_equipment()
	t.flow_power = 0.0
	drop(40, 0.12)
	for b in t.food_bits:
		b.position.y = t.floor_y() + 0.26
	await frames(60 * 30)
	var inside := 0
	stragglers("castle")
	for b in t.food_bits:
		inside += 1 if t.push_off_decor(b.position, 0.0).distance_to(b.position) > 0.0015 else 0
	print("FLAKES on a castle: %s" % modes())
	ok(inside == 0, "%d inside the castle" % inside)
	ok(modes().fall == 0, "%d never settled on the castle" % modes().fall)
	await snap("flake_castle", Vector3(0, 0.12, 0), Vector3(0.1, 0.35, 0.65))
	await frames(60 * 45)
	ok(t.food_bits.is_empty(), "%d never fell apart" % t.food_bits.size())
	print("FLAKE OK" if bad == 0 else "FLAKE FAIL")
	get_tree().quit(bad)

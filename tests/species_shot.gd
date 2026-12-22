extends Node3D
## Contact sheet: every fish species side-on, in shop light. PARTS=0,1,2,3 (twelve to a page).
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	Game.minutes = 12 * 60
	main.hud.visible = false
	var t = main.tanks[0]
	t.td.light = 2
	t.refresh_visuals()
	var names := []
	for sp in Data.FISH:
		if not Data.FISH[sp].shape in ["jelly", "shrimp", "snail"]:
			names.append(sp)
	var box := Node3D.new()          # a dark studio far below the shop, same kind of lamp
	add_child(box)
	box.position = Vector3(0, -60, 0)
	Mk.box(box, Vector3(8, 6, 0.1), Color(0.05, 0.13, 0.17), Vector3(0, 0, -0.6))
	var lamp := OmniLight3D.new()
	lamp.position = Vector3(0.1, 1.0, 0.9)
	lamp.light_energy = 0.9
	lamp.omni_range = 5
	box.add_child(lamp)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0, 2.0)
	cam.fov = 28
	box.add_child(cam)
	cam.make_current()
	for pt in OS.get_environment("PARTS").split(","):
		var part := int(pt)
		var made := []
		for k in range(12):
			var i := part * 12 + k
			if i >= names.size():
				break
			t.td.fish = [Game.new_fish(names[i])]
			t.td.fish[0].sex = "m"
			t.rebuild_contents()
			await get_tree().process_frame
			var f = t.fish_nodes[0]
			f.set_process(false)
			f.get_parent().remove_child(f)
			t.fish_nodes.clear()
			box.add_child(f)
			if "mouth_node" in f and f.mouth_node:
				f.mouth_node.visible = true
			var k2: float = 0.25 / f.L
			f.position = Vector3(-0.6 + (k % 4) * 0.37, 0.3 - (k / 4) * 0.3, 0)
			if OS.get_environment("BIG") != "":
				k2 *= 1.3
				f.position.x = -0.55 + (k % 4) * 0.42
			var tip := 0.7 if "ray" in names[i] else (0.12 if "shark" in names[i] else 0.0)
			f.transform.basis = Basis(Vector3.RIGHT, tip) * Basis(Vector3.UP, PI * 0.5 + 0.12).scaled(Vector3.ONE * k2)
			var l := Mk.label(box, names[i], 12, f.position + Vector3(0, -0.13, 0.05))
			l.pixel_size = 0.0012
			made.append(l)
			made.append(f)
		for q in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("species_%d.png" % part))
		print("saved species ", part)
		for n in made:
			n.queue_free()
	get_tree().quit()

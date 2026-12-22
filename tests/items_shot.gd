extends Node3D
## Pictures of every product and every ornament, lined up (SHOTS_DIR = where to save them).
func _ready() -> void:
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.5, 0.55, 0.58)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.92, 0.92, 0.95)
	we.environment.ambient_light_energy = 0.35
	we.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.8, 0.5, 0)
	sun.light_energy = 0.55
	sun.shadow_enabled = true
	add_child(sun)
	var cam := Camera3D.new()
	cam.fov = 30
	add_child(cam)
	cam.current = true
	var groups := {"it_small": [], "it_big": [], "it_tank": [], "it_dec": [], "it_dec2": []}
	for pid in Data.PRODUCTS:
		var p: Dictionary = Data.PRODUCTS[pid]
		if p.has("plant"):
			continue
		if p.has("decor"):
			groups["it_dec" if groups.it_dec.size() < 8 else "it_dec2"].append(pid)
		elif p.shape == "tank":
			groups.it_tank.append(pid)
		else:
			groups["it_small" if p.size == "s" else "it_big"].append(pid)
	for name in groups:
		var holder := Node3D.new()
		add_child(holder)
		var ids: Array = groups[name]
		var tris := 0
		var cols: int = {"it_small": 9, "it_big": 10, "it_tank": 3}.get(name, 4)
		var cell: Vector2 = {"it_small": Vector2(0.115, 0.16), "it_big": Vector2(0.24, 0.27), "it_tank": Vector2(0.5, 0.42)}.get(name, Vector2(0.42, 0.36))
		for i in range(ids.size()):
			var n: Node3D
			if name.begins_with("it_dec"):
				n = AquaBuild.decor(Data.PRODUCTS[ids[i]].decor, 0.3)
			else:
				n = Node3D.new()
				var size: Vector3 = {"s": Vector3(0.07, 0.13, 0.07), "m": Vector3(0.15, 0.17, 0.12), "l": Vector3(0.26, 0.24, 0.13), "xl": Vector3(0.48, 0.32, 0.36)}[Data.PRODUCTS[ids[i]].size]
				load("res://scripts/world/shelf.gd").make_item(n, Data.PRODUCTS[ids[i]], size, Vector3.ZERO)
			@warning_ignore("integer_division")
			n.position = Vector3((i % cols - (cols - 1) * 0.5) * cell.x, -(i / cols) * cell.y, 0)
			n.rotation.y = 0.35 if i % 2 else -0.35
			holder.add_child(n)
			var t := 0
			for m in n.find_children("*", "MeshInstance3D", true, false):
				@warning_ignore("integer_division")
				t += m.mesh.get_faces().size() / 3
			tris = maxi(tris, t)
		var rows := ceilf(float(ids.size()) / cols)
		var mid := Vector3(0, -(rows - 1) * cell.y * 0.5 + cell.y * 0.42, 0)
		var dist := maxf(rows * cell.y, cols * cell.x * 0.6) / (2.0 * tan(deg_to_rad(15.0))) * 0.9
		cam.position = mid + Vector3(0, dist * 0.2, dist)
		cam.look_at(mid)
		for k in range(4):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(name + ".png"))
		print("saved ", name, " largest model ", tris, " triangles")
		holder.free()
	# hand-held things: bags of fish and plants, basket, open flake tub, delivery boxes
	var row := []
	for sp in ["neon_tetra", "guppy", "angelfish" if Data.FISH.has("angelfish") else "goldfish", "cherry_shrimp" if Data.FISH.has("cherry_shrimp") else "betta"]:
		row.append(ItemVis.fish_bag(sp, 3))
	row.append(ItemVis.plant_bag("java_fern"))
	row.append(ItemVis.basket())
	var fg = load("res://scripts/world/feed_game.gd").new()
	fg._build_tub()
	row.append(fg)
	for i in range(row.size()):
		row[i].position = Vector3((i - 3) * 0.24, 0.0 if i > 4 else 0.12, 0)
		row[i].rotation = Vector3(0.0 if i != 6 else 0.6, 0.5, 0)
		add_child(row[i])
		row[i].set_process(false)
	cam.position = Vector3(0, 0.25, 1.5)
	cam.look_at(Vector3(0, 0.02, 0))
	cam.fov = 34
	for k in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("it_held.png"))
	print("saved it_held")
	get_tree().quit()

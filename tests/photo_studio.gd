extends Node
## Takes the pictures the shop computer shows: every product, fish, shelf and tank, straight from its own 3D model.
## Run it (with a window) after changing a model; it writes assets/photos/<id>.webp. PART=0/3 does a third of them, ONLY=a,b just those.
const BIG := Vector2i(576, 432)
const SMALL := Vector2i(256, 192)
var view: SubViewport
var stand: Node3D
var cam: Camera3D
var main

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.visible = false
	Game.minutes = 12 * 60
	get_viewport().disable_3d = true
	_studio()
	var ids := []
	ids.append_array(Data.PRODUCTS.keys())
	ids.append_array(Data.FISH.keys())
	ids.append_array(Data.FIXTURES.keys())
	var only := OS.get_environment("ONLY").split(",", false)
	var part := OS.get_environment("PART").split("/", false)
	DirAccess.make_dir_recursive_absolute("res://assets/photos")
	var n := 0
	for i in range(ids.size()):
		if not only.is_empty() and not ids[i] in only:
			continue
		if part.size() == 2 and i % int(part[1]) != int(part[0]):
			continue
		await _shoot(ids[i])
		n += 1
	print("PHOTOS OK ", n)
	get_tree().quit()

func _studio() -> void:
	view = SubViewport.new()
	view.size = BIG
	view.own_world_3d = true
	view.transparent_bg = true
	view.msaa_3d = Viewport.MSAA_4X
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_CLEAR_COLOR
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.86, 0.9, 1.0)
	env.environment.ambient_light_energy = 0.75
	view.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, 35, 0)
	sun.light_energy = 0.85
	view.add_child(sun)
	cam = Camera3D.new()
	view.add_child(cam)
	stand = Node3D.new()
	view.add_child(stand)

func _fixture(id: String) -> Node3D:
	var spec: Dictionary = Data.FIXTURES[id]
	var f := {"uid": -5, "type": id, "slot": ""}
	var n := Node3D.new()
	if spec.kind == "tank":
		var td := Game.new_tank_data(id)
		td.dirt = 0.0
		var salt: bool = spec.water == "salt"
		if not spec.get("jelly", false):
			var pl := ["zoanthid", "torch_coral", "green_star_polyp", "zoanthid"] if salt else ["vallisneria", "amazon_sword", "ludwigia", "anubias"]
			var real := []
			for k in Data.PLANTS:
				if (Data.PLANTS[k].kind == "coral") == salt:
					real.append(k)
			for i in range(8):
				var p: String = pl[i % 4] if Data.PLANTS.has(pl[i % 4]) else real[(i * 3) % real.size()]
				td.plants.append({"id": p, "x": (i - 3.5) / 7.0 * (spec.w - 0.2), "z": -0.06 if i % 2 == 0 else 0.04, "growth": 0.85, "keep": true})
		f["tank"] = td
		n.set_script(preload("res://scripts/world/tank.gd"))
	else:
		var sh: Dictionary = Game.snack_machine().shelf if spec.kind == "vending" else Game.new_shelf_data(id)
		if spec.kind == "shelf":
			var stock := ["flakes", "hob_filter", "sponge_filter", "gravel_natural", "medicine", "betta_pellets", "castle", "heater_100"].filter(func(k): return Data.PRODUCTS.has(k))
			for i in range(sh.slots.size()):
				sh.slots[i] = {"pid": stock[i % stock.size()], "count": 5}
		f["shelf"] = sh
		n.set_script(preload("res://scripts/world/vending.gd") if spec.kind == "vending" else preload("res://scripts/world/shelf.gd"))
	stand.add_child(n)
	n.setup(main, f)
	return n

func _fish(id: String) -> Node3D:
	var t = main.tanks[0]
	t.td.fish = [Game.new_fish(id)]
	t.td.fish[0].sex = "m"
	t.rebuild_contents()
	await get_tree().process_frame
	var f = t.fish_nodes[0]
	f.set_process(false)
	f.get_parent().remove_child(f)
	t.fish_nodes.clear()
	stand.add_child(f)
	f.transform = Transform3D(Basis(Vector3.UP, PI * 0.5 - 0.22), Vector3.ZERO)
	return f

func _shoot(id: String) -> void:
	var n: Node3D
	var way := Vector3(0, 0.3, 1).normalized()
	if Data.FISH.has(id):
		n = await _fish(id)
		way = Vector3(0, 0.08, 1).normalized()
	elif Data.FIXTURES.has(id):
		n = _fixture(id)
		n.rotation.y = deg_to_rad(-22)
		way = Vector3(0, 0.22, 1).normalized()
	else:
		n = ItemVis.product(id)
		stand.add_child(n)
		n.rotation.y = deg_to_rad(-24)
	for i in range(3):
		await get_tree().process_frame
	# first from far off to find its outline, then as close as fits
	var bb := ItemVis._aabb(n, n.transform)
	var r := maxf(bb.size.length() * 0.5, 0.01)
	cam.fov = 24
	var dist := r / sin(deg_to_rad(12.0)) * 1.05
	cam.position = bb.get_center() + way * dist
	cam.near = r * 0.3
	cam.far = dist + r * 4.0
	cam.look_at(bb.get_center())
	var im := await _click()
	var used := im.get_used_rect()
	if used.size.x < 4 or used.size.y < 4:
		print("PROBLEM empty picture: ", id)
		n.queue_free()
		return
	var mid := (Vector2(used.position) + Vector2(used.size) * 0.5) - Vector2(BIG) * 0.5
	var zoom := minf(BIG.x * 0.94 / used.size.x, BIG.y * 0.92 / used.size.y)
	# aim at the middle of the outline, then narrow the lens
	var up := 2.0 * dist * tan(deg_to_rad(12.0)) / BIG.y
	cam.position += cam.global_transform.basis.x * mid.x * up - cam.global_transform.basis.y * mid.y * up
	cam.fov = clampf(rad_to_deg(2.0 * atan(tan(deg_to_rad(12.0)) / zoom)), 1.5, 60.0)
	im = await _click()
	im.fix_alpha_edges()
	im.resize(SMALL.x, SMALL.y, Image.INTERPOLATE_LANCZOS)
	im.save_webp("res://assets/photos/%s.webp" % id, true, 0.9)
	n.queue_free()
	await get_tree().process_frame

func _click() -> Image:
	for i in range(2):
		await RenderingServer.frame_post_draw
	return view.get_texture().get_image()

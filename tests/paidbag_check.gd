extends Node3D
## Every shopper who has paid carries the store's paper bag, whatever they bought. With SHOTS_DIR set (and a
## renderer) it also saves a picture of them.
func _ready() -> void:
	Game.new_game()
	var carts := [[{"kind": "fish", "id": "neon_tetra", "qty": 3, "price": 3.0}],
		[{"kind": "product", "id": "plant_java_fern", "qty": 1, "price": 8.0}],
		[{"kind": "product", "id": "flakes", "qty": 2, "price": 6.0}, {"kind": "fish", "id": "betta", "qty": 1, "price": 9.0}]]
	var ok := true
	var cs := []
	for i in range(3):
		var c := Node3D.new()
		c.set_script(load("res://scripts/world/customer.gd"))
		add_child(c)
		c.set_process(false)
		c.build_person(Color("3498db"), Color(0.2, 0.2, 0.3), Color("e0ac69"), Color("2c1b10"))
		c.position.x = (i - 1) * 0.95
		c.rotation.y = [0.0, 0.7, PI * 0.5][i]
		c.cart = carts[i]
		c.set_hands("carry")
		if not c.find_children("PaperBag", "", true, false).is_empty():
			print("bag before paying ", i); ok = false
		c.set_hands("paid")
		var b: Array = c.find_children("PaperBag", "", true, false)
		if b.size() != 1 or not b[0].is_visible_in_tree():
			print("no paper bag for cart ", i); ok = false
		cs.append(c)
	var dir := OS.get_environment("SHOTS_DIR")
	if dir != "":
		var l := DirectionalLight3D.new()
		l.rotation = Vector3(-0.8, 2.7, 0)
		add_child(l)
		var we := WorldEnvironment.new()
		we.environment = Environment.new()
		we.environment.background_mode = Environment.BG_COLOR
		we.environment.background_color = Color(0.5, 0.55, 0.57)
		we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		we.environment.ambient_light_color = Color.WHITE
		we.environment.ambient_light_energy = 0.5
		add_child(we)
		var cam := Camera3D.new()
		cam.fov = 45
		add_child(cam)
		cam.position = Vector3(0, 1.1, -2.6)
		cam.look_at(Vector3(0, 0.8, 0))
		cam.make_current()
		for k in range(8):
			for c in cs:
				c._animate(false, 0.05)
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(dir.path_join("paidbag.png"))
	print("PAIDBAG OK" if ok else "PAIDBAG FAIL")
	get_tree().quit(0 if ok else 1)

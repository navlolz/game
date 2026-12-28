extends Node
## Pictures of the cartoon people doing things: walking, hugging a box, paying, crouching, talking, blinking.
var ps := []
func _ready() -> void:
	seed(int(OS.get_environment("SD")))
	var sc = load("res://scripts/world/walker.gd")
	var root := Node3D.new()
	add_child(root)
	Mk.box(root, Vector3(20, 0.1, 20), Color(0.3, 0.22, 0.4), Vector3(0, -0.05, 0))
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.2, 0.16, 0.35)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.9, 0.85, 0.9)
	we.environment.ambient_light_energy = 0.5
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.5, 0)
	root.add_child(sun)
	var t0 := Time.get_ticks_usec()
	for i in range(14):
		var c := Node3D.new()
		c.set_script(sc)
		root.add_child(c)
		var col := Color.from_hsv(randf(), 0.6, 0.7)
		c.build_person(col, Color(0.2, 0.25, 0.4), [Color("f1c27d"), Color("8d5524"), Color("ffdbac"), Color("c68642")].pick_random(), [Color("2c1b10"), Color("b07a4a"), Color("d8c09a"), Color("8e8680")].pick_random(), i % 7 == 6)
		c.set_process(false)
		c.position = Vector3((i % 7 - 3) * 0.95, 0, -1.6 * float(i < 7))
		c.scale = Vector3.ONE
		c.rotation.y = PI
		match i:
			7, 8:
				c.rotation.y = PI * 0.5 if i == 7 else PI * 0.8
				c.walk_t = 1.4 if i == 7 else 4.6
			9:
				c.hugging = true
				Mk.box(c, Vector3(0.4, 0.3, 0.3), Color(0.7, 0.5, 0.3), Vector3(0, 1.0, -0.42))
			10:
				c.reaching = true
				c.rotation.y = PI * 0.75
			11:
				c.crouching = true
				c.rotation.y = PI * 0.6
			12:
				c.say("Got any bettas?", 9.0)
		ps.append(c)
	print("OK built in %.1f ms each" % ((Time.get_ticks_usec() - t0) / 14000.0))
	var cam := Camera3D.new()
	root.add_child(cam)
	cam.fov = 40
	cam.position = Vector3(0, 1.7, 5.6)
	cam.look_at(Vector3(0, 1.12, 0))
	for k in range(60):
		for i in range(14):
			if i in [7, 8]:
				ps[i].walk_t = 1.4 if i == 7 else 4.6
			ps[i]._animate(i in [7, 8], 1.0 / 60.0)
	ps[12].talk_t = 0.2
	ps[12]._animate(false, 0.01)
	if ps[13].get("lids"):
		ps[13].lids.visible = true
	if DisplayServer.get_name() == "headless":
		get_tree().quit()
		return
	for k in range(3):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("toon%s.png" % OS.get_environment("SD")))
	print("saved toon, draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), " tris ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()

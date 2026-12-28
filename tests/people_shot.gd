extends Node
## One screenshot: decorated store (paint, floor, posters) with a group of customers and staff.
var main
var f := 0
var ps := []

func _ready() -> void:
	seed(int(OS.get_environment("SD")))
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	main.hud.game_ui.visible = false
	Game.money = 99999.0
	for i in range(6):
		main._spawn_customer()
		var c = main.customers[-1]
		c.set_process(false)
		c.set_physics_process(false)
		c.global_position = Vector3(-2.6 + i * 1.05, 0, 1.2 + (i % 2) * 0.5)
		c.rotation.y = PI + randf_range(-0.4, 0.4)
		ps.append(c)
	for k in range(2):
		var e := Node3D.new()
		e.set_script(load("res://scripts/world/walker.gd"))
		main.add_child(e)
		e.main = main
		e.build_person([Color(0.16, 0.48, 0.5), Color(0.75, 0.45, 0.15)][k], Color(0.15, 0.15, 0.2),
			[Color("c68642"), Color("ffdbac")][k], Color("2c1b10"), true)
		e.global_position = Vector3([-3.8, 3.6][k], 0, 0.6)
		e.rotation.y = PI + [0.5, -0.5][k]
		ps.append(e)
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 58
	cam.global_position = Vector3(0.0, 1.5, 4.6)
	cam.look_at(Vector3(0.0, 0.9, -5.0))
	if OS.get_environment("CLOSE") == "1":
		cam.fov = 34
		cam.global_position = Vector3(0.0, 1.72, 5.0)
		cam.look_at(Vector3(0.0, 1.5, 0.0))
		for i in range(6):
			ps[i].global_position = Vector3(-1.7 + i * 0.68, 0, 1.2)
		for i in [6, 7]:
			ps[i].visible = false
	cam.make_current()

func _process(d: float) -> void:
	if ps.size() < 8:
		return
	f += 1
	for c in ps:
		c._animate(false, d)
	if f == 30:
		var dir := OS.get_environment("SHOTS_DIR")
		get_viewport().get_texture().get_image().save_png(dir.path_join("people%s%s.png" % [OS.get_environment("SD"), OS.get_environment("CLOSE")]))
		print("saved people")
		get_tree().quit()

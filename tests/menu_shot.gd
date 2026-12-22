extends Node3D
## Pictures: the New Game difficulty choice and the rack by the register.
func snap(n: String) -> void:
	for k in range(3):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	print("saved ", n)
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	for b in main.hud.main_menu.find_children("*", "Button", true, false):
		if b.is_visible_in_tree() and b.text.begins_with("New Game"):
			b.pressed.emit()
			break
	pass
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	var r: Node3D = main.register
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 45
	cam.global_position = r.to_global(Vector3(-0.4, 1.5, 1.6))
	cam.look_at(r.to_global(Vector3(0, 0.8, 0)))
	cam.make_current()
	for k in range(150):
		await get_tree().process_frame
	pass
	cam.global_position = r.to_global(Vector3(1.5, 1.0, -0.6))
	cam.look_at(r.to_global(Vector3(0, 0.8, 0)))
	cam.look_at(r.to_global(Vector3(0.43, 0.55, -0.75)))
	await snap("rack_b")
	cam.global_position = r.to_global(Vector3(-1.0, 1.35, 1.25))
	cam.look_at(r.to_global(Vector3(-0.2, 1.08, 0.2)))
	await snap("term_a")
	cam.global_position = r.to_global(Vector3(-0.1, 1.25, 1.45))
	cam.look_at(r.to_global(Vector3(-0.22, 1.04, 0.55)))
	await snap("term_b")
	get_tree().quit()

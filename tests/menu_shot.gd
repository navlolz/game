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
	await snap("menu_diff")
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
	await snap("rack_a")
	cam.global_position = r.to_global(Vector3(0.4, 1.3, -1.7))
	cam.look_at(r.to_global(Vector3(0, 0.8, 0)))
	await snap("rack_b")
	get_tree().quit()

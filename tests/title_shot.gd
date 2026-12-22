extends Node
## Pictures of the title screen (also run headless: the aquarium goes away cleanly when a store starts).
func snap(n: String) -> void:
	if not OS.has_environment("SHOTS_DIR"):
		return
	RenderingServer.render_loop_enabled = true
	for k in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	print("saved ", n)
	RenderingServer.render_loop_enabled = false
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	for i in range(200):
		await get_tree().process_frame
		if i == 10:
			RenderingServer.render_loop_enabled = false
	await snap("title_a")
	for b in main.hud.main_menu.find_children("*", "Button", true, false):
		if b.text.begins_with("New Game"):
			b.pressed.emit()
			break
	for i in range(400):
		await get_tree().process_frame
	await snap("title_b")
	var had: bool = main.hud.title_scene != null and main.hud.title_scene.tank.fish_nodes.size() > 20
	RenderingServer.render_loop_enabled = true
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	for i in range(20):
		await get_tree().process_frame
	var ok: bool = had and main.hud.title_scene == null and main.sun.visible and main.get_viewport().get_camera_3d() == main.player.cam
	print("TITLE OK" if ok else "TITLE FAIL")
	get_tree().quit(0 if ok else 1)

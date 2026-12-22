extends Node
## Pictures: the title screen and what a new player sees first.
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	for i in range(40):
		await get_tree().process_frame
	await snap("start_title")
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	for i in range(240):
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	await snap("start_view")
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.make_current()
	cam.fov = 45
	cam.look_at_from_position(Vector3(-2.3, 1.45, -3.0), Vector3(-2.5, 1.12, -5.3))
	main.hud.game_ui.visible = false
	await snap("start_tank")
	get_tree().quit()
func snap(n: String) -> void:
	for k in range(2):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	print("saved ", n)

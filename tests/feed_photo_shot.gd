extends Node
## Takes a real picture of the aquarium, posts it, and shows it on the phone and on the store computer.
func snap(nm: String) -> void:
	RenderingServer.render_loop_enabled = true
	for i in range(3):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(nm + ".png"))
	print("saved ", nm)
	RenderingServer.render_loop_enabled = false

func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	for i in range(170):
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	var t = main.tanks[0]
	var p = main.player
	p.global_position = t.global_transform * Vector3(0.1, 0, 1.15)
	p.rotation.y = t.global_rotation.y
	p.cam.rotation.x = -0.2
	p.set_physics_process(false)
	for i in range(20):
		await get_tree().process_frame
	main.hud.start_photo_mode()
	await snap("ff_mode")
	RenderingServer.render_loop_enabled = true
	await main.hud._snap_photo()
	await snap("ff_composer")
	for b in main.hud.current_panel.find_children("*", "Button", true, false):
		if b.text == "Post":
			b.pressed.emit()
			break
	await get_tree().process_frame
	await get_tree().process_frame
	await snap("ff_computer")
	main.hud.close_panel()
	main.hud.open_phone()
	await get_tree().process_frame
	main.hud.feed_tab = "profile"
	main.hud.current_panel.open_app("finfeed")
	for i in range(30):
		await get_tree().process_frame
	await snap("ff_phone")
	var seen := false
	for tr in main.hud.current_panel.screen.find_children("*", "TextureRect", true, false):
		if tr.has_meta("photo"):
			var c := InputEventMouseButton.new()
			c.button_index = MOUSE_BUTTON_LEFT
			c.pressed = true
			tr.gui_input.emit(c)
			seen = is_instance_valid(main.hud.current_panel.big_photo)
			break
	print("PHOTO OK" if seen else "PHOTO FAIL")
	await get_tree().process_frame
	await snap("ff_big")
	get_tree().quit()

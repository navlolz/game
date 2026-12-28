extends Node
## Pictures: panels in the retro style, and the store at night, without power, expanded and with other decor. WHAT picks the set.
var main
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	Game.money = 1284.5
	for i in range(120):
		await get_tree().process_frame
	var h = main.hud
	if OS.get_environment("WHAT") == "ui":
		await snap("ui_first")
		h.help_panel.visible = false
		h.open_computer()
		h.comp_open("Decorate")
		await snap("ui_decor")
		h.close_panel()
		h.open_tank(main.tanks[0])
		await snap("ui_tank")
		h.close_panel()
		h.open_storage()
		await snap("ui_storage")
		h.close_panel()
		h.open_phone()
		await snap("ui_phone")
		h.close_panel()
		h.open_report()
		await snap("ui_report")
	else:
		h.help_panel.visible = false
		var cam := Camera3D.new()
		main.add_child(cam)
		cam.fov = 70
		cam.make_current()
		cam.look_at_from_position(Vector3(-0.5, 1.65, 1.0), Vector3(5.4, 0.9, 6.0))
		await snap("ro_bench")
		cam.look_at_from_position(Vector3(2.4, 1.65, 4.6), Vector3(-4.5, 1.5, -4.0))
		Game.minutes = 21 * 60.0
		main._update_daylight()
		await snap("ro_night")
		Game.power_out = true
		main._update_daylight()
		await snap("ro_nopower")
		Game.power_out = false
		Game.minutes = 11 * 60.0
		Game.set_decor("wall", "cream")
		Game.set_decor("floor", "caramel")
		Game.set_decor("mural", "tide")
		await snap("ro_classic")
		Game.set_decor("wall", "grape")
		Game.set_decor("floor", "carpet")
		Game.set_decor("mural", "arcade")
		Game.expansion = 2
		Game.emit_signal("state_changed")
		for i in range(30):
			await get_tree().process_frame
		cam.look_at_from_position(Vector3(-1.0, 1.65, 3.5), Vector3(20, 1.2, -3.0))
		await snap("ro_big")
		cam.look_at_from_position(Vector3(-2, 1.7, 14), Vector3(1, 2.0, 6))
		await snap("ro_street")
	get_tree().quit()
func snap(n: String) -> void:
	for k in range(20):
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	for k in range(3):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	print("saved ", n)
	RenderingServer.render_loop_enabled = false

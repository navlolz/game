extends Node
## A tank with its heater on, then off, in a store with several lit tanks; prints how much warmer the picture gets.
var main
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	Game.minutes = 11 * 60
	await get_tree().create_timer(1.5).timeout
	main.hud.visible = false
	var t = main.tanks[0]
	t.td.heater = true
	t.refresh_equipment()
	var cam := Camera3D.new()
	cam.fov = 50
	add_child(cam)
	cam.make_current()
	var hp: Vector3 = t._heater_glow.global_position
	cam.global_position = hp + t.global_basis * Vector3(0.12, 0.12, 0.75)
	cam.look_at(hp + t.global_basis * Vector3(0.08, -0.03, 0))
	var imgs := []
	for on in [true, false]:
		t.water_temp = 25.5
		t.heater_heating = on
		t._apply_heater_lit()
		for k in range(5):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im := get_viewport().get_texture().get_image()
		im.save_png(OS.get_environment("SHOTS_DIR").path_join("heater_%s.png" % ("on" if on else "off")))
		imgs.append(im)
		print("saved heat=", t._sub_mat.get_shader_parameter("heat"), " pos=", t._sub_mat.get_shader_parameter("heat_pos"), " glow at ", t._heater_glow.global_position, " same mat ", t.substrate.material_override == t._sub_mat)
	print("saved")
	get_tree().quit()

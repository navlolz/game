extends Node
## The wall switch turns the store lights and the aquarium lights on and off, each tank has its own
## switch, and all of it survives saving. With SHOTS_DIR set it also saves pictures.
var main
var cam: Camera3D
func shot(n: String, p: Vector3, at: Vector3) -> void:
	var dir := OS.get_environment("SHOTS_DIR")
	if dir == "":
		return
	cam.make_current()
	cam.global_position = p
	cam.look_at(at)
	for k in range(5):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(dir.path_join(n + ".png"))
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	Game.minutes = 11 * 60
	cam = Camera3D.new()
	cam.fov = 60
	add_child(cam)
	if OS.get_environment("SHOTS_DIR") != "":
		await get_tree().create_timer(1.5).timeout
	main.hud.visible = false
	var sw = main.shell.find_child("LightSwitch", true, false)
	var t = main.tanks[0]
	var pl = main.player
	assert(sw != null and "Store lights off" in sw.get_prompt(pl), "no switch")
	assert(t.light.visible and main.interior_lights[0].visible, "lights should start on")
	await shot("sw_on", Vector3(1.0, 1.7, 1.5), Vector3(-0.6, 1.2, -6))
	await shot("sw_close", Vector3(1.4, 1.35, -5.3), Vector3(1.3, 1.25, -6))
	await shot("street", Vector3(-1.0, 1.7, 8.2), Vector3(4.5, 0.4, 14.5))
	sw.interact(pl, "interact")
	assert(not Game.store_lights and not main.interior_lights[0].visible and main.ceil_mat.emission_energy_multiplier == 0.0, "store lights still on")
	assert(t.light.visible, "aquarium light should be separate")
	await shot("sw_off", Vector3(1.0, 1.7, 1.5), Vector3(-0.6, 1.2, -6))
	sw.interact(pl, "secondary")
	assert(not t.light.visible and not t.reef_lit(), "aquarium light still on")
	assert("Light on" in Game.key_text(t.get_prompt(pl)) if Game.has_method("key_text") else "Light on" in t.get_prompt(pl), "tank prompt")
	await shot("sw_alloff", Vector3(1.0, 1.7, 1.5), Vector3(-0.6, 1.2, -6))
	t.interact(pl, "secondary")
	assert(t.light.visible, "tank switch didn't turn it on")
	t.interact(pl, "secondary")
	main.save_now()
	Game.store_lights = true
	t.td.lamp_off = false
	Game.load_game()
	assert(not Game.store_lights, "store switch not saved")
	assert(Game.fixtures.any(func(f): return f.has("tank") and f.tank.get("lamp_off", false)), "tank switch not saved")
	print("LIGHTS OK")
	get_tree().quit()

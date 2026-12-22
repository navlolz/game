extends Node3D
## Close-ups of the loose gravel: untouched, dug, and with the siphon in it.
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
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	Game.minutes = 12 * 60
	main.hud.visible = false
	var t = main.tanks[0]
	t.td.light = 2
	t.refresh_visuals()
	var b = t.get_bed()
	b.finish_building()
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 40
	cam.near = 0.02
	cam.make_current()
	cam.global_position = t.to_global(Vector3(0.12, t.STAND_H + 0.26, t.D * 0.5 + 0.35))
	cam.look_at(t.to_global(Vector3(0.08, t.STAND_H + 0.06, 0)))
	for sub in OS.get_environment("SUBS").split(","):
		t.td.substrate = sub
		t.refresh_visuals()
		b = t.get_bed()
		b.finish_building()
		b.set_far(0.0)
		for q in range(5):
			b.push(Vector3(0.1, 0.05, 0.07), 0.04, 0.3)
			for k in range(40):
				b._process(0.03)
		await snap("sub_" + sub)
	get_tree().quit()

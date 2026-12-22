extends Node
## Three quick views of the real new-game store: the room, a tank up close, the street front.
var main
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	Game.minutes = 11 * 60
	main.hud.help_panel.visible = false
	var t = main.tanks[0]
	for sp in ["guppy", "neon_tetra", "neon_tetra", "platy"]:
		t.add_fish(sp)
	t.add_plant("java_fern")
	var cam := Camera3D.new()
	cam.fov = 65
	add_child(cam)
	cam.make_current()
	var tp: Vector3 = t.global_position
	for v in [["room", Vector3(0, 1.7, 5.4), Vector3(0, 1.0, -3)], ["tank", t.global_transform * Vector3(0.25, 1.35, 1.1), tp + Vector3(0, 1.05, 0)],
			["front", Vector3(3, 1.8, 14.5), Vector3(0, 1.9, 6)]]:
		cam.global_position = v[1]
		cam.look_at(v[2])
		for k in range(6):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("look_%s.png" % v[0]))
		print("saved ", v[0])
	get_tree().quit()

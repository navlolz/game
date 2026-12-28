extends Node
## Takes the computer's and the phone's wallpaper: the store's own aquarium without fish. WALL_OUT = folder.
func _ready() -> void:      # runs with --fixed-fps 60
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	while OS.get_environment("FISH") == "" and not t.td.fish.is_empty():
		t._remove_fish_index(0)
	for i in range(60):
		await get_tree().process_frame
	main.hud.visible = false
	for c in t.find_children("*", "Label3D", true, false):
		c.visible = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.make_current()
	cam.near = 0.01
	var b = OS.get_environment("CAM").split_floats(",", false)      # x, height, distance, look x, look height, fov
	if b.size() < 6:
		b = [0.0, 0.3, 0.62, 0.0, 0.27, 52.0]
	b[1] += t.water_root.position.y
	b[4] += t.water_root.position.y
	cam.global_position = t.global_transform * Vector3(b[0], b[1], b[2])
	cam.look_at(t.global_transform * Vector3(b[3], b[4], 0.0))
	cam.fov = b[5]
	RenderingServer.render_loop_enabled = true
	for i in range(8):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("wall%s.png" % OS.get_environment("FISH")))
	print("saved ", t.W, " ", t.H)
	get_tree().quit()

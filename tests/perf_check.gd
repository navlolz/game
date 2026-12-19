extends Node
## Counts what the world asks the renderer to draw and how long building it takes.
var main

func _ready() -> void:
	var t0 := Time.get_ticks_msec()
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	print("PERF instantiate ms ", Time.get_ticks_msec() - t0)
	await get_tree().process_frame
	var t1 := Time.get_ticks_msec()
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	print("PERF world build ms ", Time.get_ticks_msec() - t1)
	for c in main.get_children():
		if c is Node3D:
			var n := 0
			for mi in c.find_children("*", "MeshInstance3D", true, false):
				if mi.mesh != null:
					n += 1
			if n > 50:
				print("PERF meshes under ", c.name, ": ", n)
	var tot := 0
	for mi in main.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null:
			tot += 1
	print("PERF meshes total ", tot)
	print("PERF lights ", main.find_children("*", "Light3D", true, false).size())
	for view in [["start", Vector3(0, 0.1, 2.5), 0.0], ["street", Vector3(0, 0.1, 9.0), PI]]:
		main.player.position = view[1]
		main.player.rotation.y = view[2]
		for k in range(20):
			await get_tree().process_frame
		var t2 := Time.get_ticks_usec()
		for k in range(10):
			await get_tree().process_frame
		print("PERF %s: %d draw calls, %d objects, %d primitives, %.1f ms/frame" % [view[0],
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),
			(Time.get_ticks_usec() - t2) / 10000.0])
	main.player.position = Vector3(0, 0.1, 2.5)
	main.player.rotation.y = 0.0
	for variant in ["no sun shadow", "no lamps either"]:
		if variant == "no sun shadow":
			main.sun.shadow_enabled = false
		else:
			for l in main.find_children("*", "Light3D", true, false):
				if not (l is DirectionalLight3D):
					l.visible = false
		for k in range(15):
			await get_tree().process_frame
		print("PERF start, %s: %d draw calls" % [variant,
			RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	print("PERF OK")
	get_tree().quit()

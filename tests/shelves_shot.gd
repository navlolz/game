extends Node
## Stocked shelves in the real store, as the player sees them.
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
	main.hud.visible = false
	var sets := [["flakes", "bloodworms", "conditioner", "medicine", "algae_wafers", "net"],
		["decor_skull", "decor_castle", "decor_shipwreck", "decor_chest", "decor_coconut", "decor_diver"],
		["filter_hob", "led_rgb", "gravel_natural", "gravel_black", "kit_10", "ro_water"]]
	var shelves := []
	for sl in Data.get_slots(0):
		if shelves.size() >= sets.size():
			break
		if main.slot_taken(sl.id):
			continue
		var type := "shelf_basic" if Data.FIXTURES.has("shelf_basic") else ""
		if type == "":
			for f in Data.FIXTURES:
				if Data.FIXTURES[f].kind != "tank":
					type = f
					break
		var f := {"uid": Game.next_uid(), "type": type, "slot": sl.id, "shelf": Game.new_shelf_data(type)}
		for i in range(f.shelf.slots.size()):
			var pid: String = sets[shelves.size()][i % 6]
			f.shelf.slots[i].pid = pid
			f.shelf.slots[i].count = Data.slot_capacity(pid)
		Game.fixtures.append(f)
		shelves.append(main._spawn_fixture(f))
	var cam := Camera3D.new()
	cam.fov = 55
	add_child(cam)
	cam.make_current()
	for i in range(shelves.size()):
		cam.global_position = shelves[i].global_transform * Vector3(0.15, 1.35, 1.75)
		cam.look_at(shelves[i].global_transform * Vector3(0, 0.75, 0))
		for k in range(5):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("sh_%d.png" % i))
		print("saved ", i, " draws ", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME))
	# the storage rack and two delivery boxes
	for pid in ["flakes", "filter_hob", "gravel_blue", "medicine", "led_rgb", "salt_mix", "net", "pellets"]:
		Game.backstock[pid] = 5
	main.refresh_storage_vis()
	var p: Vector3 = main.storage_vis.global_position
	for i in range(2):
		var b = main.spawn_box({"type": "product", "id": ["bacteria", "decor_skull"][i], "count": 12}, p + Vector3(-0.5 + i * 0.9, 0.3, 1.0)) if main.has_method("spawn_box") else null
		if b is Node3D:
			b.rotation.y = 0.3
	cam.global_position = p + Vector3(0.3, 1.6, 2.6)
	cam.look_at(p + Vector3(0, 0.7, 0))
	for k in range(5):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("sh_store.png"))
	print("saved store")
	get_tree().quit()

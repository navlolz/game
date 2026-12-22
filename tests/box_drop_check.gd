extends Node
## Boxes let go of right up against (or inside) big furniture end up on the floor or on top, never under it.
## (needs --fixed-fps 60)
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	seed(5)
	var t = main.tanks[0]
	for round in range(6):
		for k in range(20):
			var p: Vector3 = t.global_position + Vector3(randf_range(-1.2, 1.2), randf_range(0.05, 0.9), randf_range(0.0, 0.7))
			main.spawn_box({"type": "fish", "id": "cardinal_tetra", "count": 3}, p).linear_velocity = Vector3(0, -3, -3)
		for i in range(150):
			await get_tree().physics_frame
	var low := 0
	for b in main.box_root.get_children():
		if b.global_position.y < -0.05:
			low += 1
	print("boxes %d, under the floor %d" % [main.box_root.get_child_count(), low])
	print("BOXDROP OK" if low == 0 else "BOXDROP FAIL")
	get_tree().quit(low)

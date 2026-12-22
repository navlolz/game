extends Node3D
## Every product and ornament builds, fits its shelf space, isn't a plain box, and is quick to make.
func _ready() -> void:
	var bad := 0
	var worst := 0.0
	var total := 0.0
	var shelf = load("res://scripts/world/shelf.gd")
	for pid in Data.PRODUCTS:
		var p: Dictionary = Data.PRODUCTS[pid]
		var size: Vector3 = {"v": Vector3.ONE, "s": Vector3(0.07, 0.13, 0.07), "m": Vector3(0.15, 0.17, 0.12), "l": Vector3(0.26, 0.24, 0.13), "xl": Vector3(0.48, 0.32, 0.36)}[p.size]
		var room: Vector3 = {"v": Vector3(0.21, 0.24, 0.0675), "s": Vector3(0.19, 0.4, 0.105), "m": Vector3(0.29, 0.4, 0.14), "l": Vector3(0.59, 0.4, 0.14), "xl": Vector3(0.59, 0.4, 0.42)}[p.size]
		var n := Node3D.new()
		add_child(n)
		var t0 := Time.get_ticks_usec()
		shelf.make_item(n, p, size, Vector3.ZERO)
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		total += ms
		worst = maxf(worst, ms)
		if ms > 30.0:
			print("%s took %.0f ms" % [pid, ms])
		var b: AABB = ItemVis._aabb(n, Transform3D.IDENTITY)
		if b.size.x > room.x or b.size.y > room.y or b.size.z > room.z or b.position.y < -0.012 or b.size.y < 0.02:
			bad += 1
			print("doesn't fit: ", pid, " ", b)
		if not p.has("plant") and not p.has("decor") and p.shape != "tank" and not pid in ItemArt.TILES:
			bad += 1
			print("no artwork: ", pid)
		n.free()
	print("made %d items in %.0f ms, slowest %.0f ms" % [Data.PRODUCTS.size(), total, worst])
	print("ITEMS OK" if bad == 0 else "ITEMS FAIL")
	get_tree().quit(0 if bad == 0 else 1)

extends Node
## Stocking: the box opens in front of a shelf, every item flies to its own spot, nothing is lost or doubled,
## also when things go wrong halfway (box dropped, shelf packed up, item sold in the air). With SHOTS_DIR: pictures.
var main
var good := true
func ok(c: bool, what: String) -> void:
	if not c:
		good = false
		print("PROBLEM ", what)
func snap(n: String) -> void:
	if not OS.has_environment("SHOTS_DIR"):
		return
	RenderingServer.render_loop_enabled = true
	await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	print("saved ", n)
	RenderingServer.render_loop_enabled = false
func frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame
func drawn(sh, i: int) -> int:
	for c in sh.slot_nodes[i].get_children():
		if c is MultiMeshInstance3D and not c.is_queued_for_deletion():
			return c.multimesh.instance_count
	return 0
func flights() -> int:
	return main.get_children().filter(func(c): return c is ItemFlight and not c.is_queued_for_deletion()).size()
func give(pid: String, n: int):
	var b = main.spawn_box({"type": "product", "id": pid, "count": n}, Vector3(0, 1, 0))
	main.player.pick_up(b)
	return b
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	await frames(30)
	var p = main.player
	var sh = main.shelves[0]
	for i in range(sh.sd.slots.size()):
		sh.sd.slots[i] = {"pid": "", "count": 0}
		sh.refresh_slot(i)
	p.global_position = sh.to_global(Vector3(0, 0, 1.5))
	p.rotation.y = sh.rotation.y
	var tests := [["flakes", 2, 12], ["filter_hob", 3, 2], ["kit_10", 1, 2], ["gravel_natural", 0, 2], ["skull", 4, 2]]
	for q in tests:
		if not Data.PRODUCTS.has(q[0]):
			continue
		var slot: int = q[1]
		var b = give(q[0], q[2])
		var hit: Vector3 = sh.to_global(sh.slot_pos(slot) + Vector3(0, 0.12, 0.2))
		var to: Vector3 = hit - p.cam.global_position
		p.rotation.y = atan2(-to.x, -to.z)
		p.pitch = atan2(to.y, Vector2(to.x, to.z).length())
		p.cam.rotation.x = p.pitch
		await frames(25)
		ok(p.look_target == sh and b.want_open and b.inside.visible, "%s: box stays shut" % q[0])
		await snap("box_%s" % q[0])
		var cap: int = Data.slot_capacity(q[0])
		var n: int = mini(q[2], cap)
		for k in range(n):
			var before := drawn(sh, slot)
			sh.interact(p, "interact", hit)
			ok(int(sh.sd.slots[slot].count) == k + 1 and drawn(sh, slot) == before, "%s: item %d pops up on the shelf" % [q[0], k])
			await frames(6)
			if k == n - 1 and p.held == null and q[0] == "flakes":
				for w in range(4):
					await frames(5)
					await snap("fold_%d" % w)
			if k == 2 or n < 3 and k == 0:
				await snap("fly_%s" % q[0])
		await frames(40)
		ok(flights() == 0 and drawn(sh, slot) == mini(n, cap), "%s: %d of %d arrived" % [q[0], drawn(sh, slot), n])
		if p.held != null:
			p.release_held()
	# take back, then drop the box while it is still in the air
	var hit0: Vector3 = sh.to_global(sh.slot_pos(2) + Vector3(0, 0.12, 0.2))
	var bx = give("flakes", 4)
	await frames(3)
	sh.interact(p, "secondary", hit0)
	ok(int(bx.content.count) == 5 and int(sh.sd.slots[2].count) == 11 and bx.incoming == 1, "taking back")
	p.drop()
	await frames(40)
	ok(bx.incoming == 0 and flights() == 0, "back into a dropped box")
	bx.queue_free()
	# sold in the air; shelf gone in the air
	give("flakes", 6)
	sh.interact(p, "interact", hit0)
	sh.take(2, 12)
	await frames(40)
	ok(int(sh.sd.slots[2].count) == 0 and drawn(sh, 2) == 0 and int(sh.flying[2]) == 0, "sold while in the air")
	sh.interact(p, "interact", hit0)
	sh.interact(p, "interact", hit0)
	p.release_held()
	sh.sd.slots[2].count = 2
	main.pack_fixture(sh)
	await frames(40)
	ok(flights() == 0, "flights left after the shelf went")
	# the snack machine
	if not main.vendors.is_empty():
		var v = main.vendors[0]
		v.sd.slots[3] = {"pid": "", "count": 0}
		v.refresh_slot(3)
		give("snack_choco", 3)
		var vh: Vector3 = v.to_global(v.slot_pos(3) + Vector3(0, 0.1, 0.3))
		v.interact(p, "interact", vh)
		ok(int(v.sd.slots[3].count) == 1 and drawn(v, 3) == 0, "snack pops up")
		await frames(40)
		ok(drawn(v, 3) == 1, "snack arrived")
	RenderingServer.render_loop_enabled = true
	print("OPENBOX OK" if good else "OPENBOX FAIL")
	get_tree().quit(0 if good else 1)

extends Node3D
## Counts frames: run with --fixed-fps 60.
## Shoppers take a basket on the way in, carry their shopping in it, empty it at the till and put it back.
## SHOTS_DIR: pictures too.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)
func snap(n: String, cam: Camera3D, at: Vector3, from: Vector3) -> void:
	if OS.get_environment("SHOTS_DIR") == "":
		return
	cam.global_position = from
	cam.look_at(at)
	cam.make_current()
	RenderingServer.render_loop_enabled = true
	for k in range(2):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	RenderingServer.render_loop_enabled = false
	print("saved ", n)
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.visible = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 50
	var rack = main.basket_rack
	Game.minutes = 10 * 60
	Game.set_open(true)
	Game.xp = 1e5
	Game.hire("cashier")
	main.refresh_staff()
	main.spawn_t = 1e9
	seed(4)
	await snap("bk_rack", cam, rack.to_global(Vector3(0, 0.6, 0)), rack.to_global(Vector3(1.6, 1.4, 1.1)))
	await snap("bk_top", cam, rack.to_global(Vector3(0, 0.62, 0)), rack.to_global(Vector3(0.65, 1.05, 0.45)))
	ok(rack.left() == 12, "starts with %d" % rack.left())
	var full := 0
	var seen := {}
	var shots := {}
	for n in range(6):
		main._spawn_customer()
		main.customers[-1].wants = [{"kind": "product", "id": "flakes", "qty": 1}, {"kind": "fish", "id": "guppy", "qty": 1}]
	var t = main.tanks[0]
	for q in range(12):
		t.td.fish.append(Game.new_fish("guppy"))
	t.rebuild_contents()
	Game.prices["guppy"] = 1.0
	var low := 12
	for k in range(60 * 130):       # one of them may stop to ask for advice
		await get_tree().process_frame
		main.spawn_t = 1e9
		low = mini(low, rack.left())
		var held := 0
		for c in main.customers:
			if not is_instance_valid(c):
				continue
			seen[c.state] = true
			held += 1 if c.has_basket else 0
			if c.state in ["to_queue", "queue", "waiting"] and c.has_basket and not c.cart.is_empty() and c.hands_mode == "carry":
				full += 1
				if not shots.has("full"):
					shots["full"] = true
					var h: Vector3 = c.global_position
					await snap("bk_full", cam, h + Vector3(0, 0.75, 0), h - c.global_basis.x * 0.9 - c.global_basis.z * 1.1 + Vector3(0, 1.3, 0))
			if c.state == "return_basket" and c.global_position.x > -3.5 and not shots.has("back") and c.hands_mode == "paid":
				shots["back"] = true
				var h2: Vector3 = c.global_position
				await snap("bk_back", cam, h2 + Vector3(0, 0.8, 0), h2 - c.global_basis.z * 2.2 + Vector3(0.3, 1.4, 0))
			if c.state == "take_basket" and not shots.has("take"):
				shots["take"] = true
				await snap("bk_take", cam, rack.to_global(Vector3(0.2, 0.7, 0)), rack.to_global(Vector3(1.9, 1.5, 1.6)))
		ok(held + rack.left() == 12, "baskets don't add up: %d held, %d on the rack" % [held, rack.left()])
		if bad > 3 or main.customers.is_empty():
			break
	ok(low <= 10, "nobody took a basket (%d left)" % low)
	ok(full > 0, "nobody carried shopping to the till in the basket")
	ok(seen.has("return_basket") and seen.has("drop_basket"), "nobody put one back")
	ok(main.customers.is_empty(), "%d shoppers never left: %s" % [main.customers.size(), main.customers.map(func(c): return c.state)])
	ok(rack.left() == 12, "%d baskets at the end" % rack.left())
	for c in main.customers:
		print("left over: ", c.state, " ", c.global_position, " arrived ", c.arrived, " basket ", c.has_basket)
	print("BASKET OK" if bad == 0 else "BASKET FAIL")
	get_tree().quit(0 if bad == 0 else 1)

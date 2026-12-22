extends Node
## Pictures: the till from the cashier's place while serving, and the start of a new store.
func snap(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for k in range(4):
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(n + ".png"))
	print("saved ", n)
	RenderingServer.render_loop_enabled = false
func _ready() -> void:
	var only: bool = OS.has_environment("ROOM")
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	RenderingServer.render_loop_enabled = false
	while not main.world_ready:
		await get_tree().process_frame
	for i in range(80):
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	Game.minutes = 11 * 60
	var r = main.register
	main._spawn_customer()
	var c = main.customers[-1]
	var cart := []
	for id in ["flakes", "flakes", "filter_sponge", "gravel_natural", "snack_choco", "heater_50", "marine_food"]:
		if Data.PRODUCTS.has(id):
			cart.append({"kind": "product", "id": id, "qty": 1, "price": Data.PRODUCTS[id].price, "name": Data.PRODUCTS[id].name})
	c.cart = cart
	c.set_process(false)
	c.set_physics_process(false)
	c.global_position = r.customer_spot()
	c.state = "queue"
	r.queue = [c]
	r._put_items_on_counter(c)
	r.enter_player_mode()
	for i in range(4):
		r.scan_unit(i)
	for i in range(50):
		await get_tree().process_frame
	if not only:
		await snap("till_a")
	for i in range(r.units.size()):
		r.scan_unit(i)
	for i in range(60):
		await get_tree().process_frame
	if not only:
		await snap("till_b")
	main.hud.visible = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 50
	cam.make_current()
	cam.global_position = r.to_global(Vector3(-0.95, 1.6, -0.35))
	cam.look_at(r.to_global(Vector3(-0.1, 1.22, -0.86)))
	if not only:
		await snap("till_c")
	cam.global_position = r.to_global(Vector3(1.6, 1.6, -1.5))
	cam.look_at(r.to_global(Vector3(0.0, 1.1, -0.5)))
	if not only:
		await snap("till_d")
	cam.fov = 70
	cam.global_position = Vector3(0.6, 1.7, 5.0)
	cam.look_at(Vector3(0.1, 1.2, -5))
	await snap("start_a")
	cam.global_position = Vector3(3.5, 1.7, 1.5)
	cam.look_at(Vector3(-5.5, 1.5, -4.5))
	await snap("start_b")
	get_tree().quit()

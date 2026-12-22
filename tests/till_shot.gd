extends Node3D
## Quick close-ups of the checkout on its own (no store): items on the counter, then half of them bagged.
class Shopper extends Node3D:
	var cart := []
	var pays_cash := true
	var reaching := false
	var holds := []
	var happy := true
	var complaints := []
	func total() -> float: return 40.0
	func set_hands(_m) -> void: pass
	func say(_t, _d := 1.0) -> void: pass

func _ready() -> void:
	Game.new_game()
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0.55, 0.6, 0.62)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.92, 0.9, 0.86)
	we.environment.ambient_light_energy = 0.5
	we.environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	add_child(we)
	var l := OmniLight3D.new()
	l.position = Vector3(-0.6, 3.0, 0.8)
	l.omni_range = 7.0
	add_child(l)
	var reg := Node3D.new()
	reg.set_script(load("res://scripts/world/register.gd"))
	add_child(reg)
	reg.setup(null)
	reg.set_process(false)
	var c := Shopper.new()
	add_child(c)
	var pids: Array = Data.PRODUCTS.keys()
	for i in [0, 3, 9, 14, 20, 26, 33]:
		c.cart.append({"kind": "product", "id": pids[i], "qty": 1, "price": 5.0})
	c.cart.append({"kind": "fish", "id": "neon_tetra", "qty": 2, "price": 3.0})
	reg._put_items_on_counter(c)
	var cam := Camera3D.new()
	cam.fov = 55
	add_child(cam)
	cam.current = true
	var views := [["till_items", Vector3(-1.2, 1.85, 0.12), Vector3(0.05, 0.9, 0.12)], ["till_bag", Vector3(-0.35, 1.65, -0.15), Vector3(0.18, 1.06, -0.42)],
		["till_customer", Vector3(1.1, 1.45, 0.1), Vector3(0.1, 1.0, -0.25)], ["bag_carried", Vector3(1.0, 0.75, 1.9), Vector3(0.6, 0.5, 1.2)]]
	var sb := ItemVis.shopping_bag()
	sb.position = Vector3(0.6, 0.75, 1.2)
	add_child(sb)
	for i in range(views.size()):
		if i == 1:
			for k in range(6):
				reg.scan_unit(k)
			await get_tree().create_timer(0.6).timeout
		cam.position = views[i][1]
		cam.look_at(views[i][2])
		for k in range(3):
			await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(views[i][0] + ".png"))
		print("saved ", views[i][0])
	get_tree().quit()

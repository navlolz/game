extends Node
## Close-up screenshot of customers holding their shopping (before and after paying).
var main
var f := 0
var cs := []

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	main.hud.help_panel.visible = false
	var carts := [
		[{"kind": "fish", "id": "neon_tetra", "qty": 3, "price": 3.0}, {"kind": "product", "id": "flakes", "qty": 2, "price": 6.0},
			{"kind": "fish", "id": "betta", "qty": 1, "price": 10.0}],
		[{"kind": "product", "id": "flakes", "qty": 1, "price": 6.0}, {"kind": "fish", "id": "guppy", "qty": 2, "price": 3.0}, {"kind": "product", "id": "plant_java_fern", "qty": 1, "price": 8.0}],
	]
	var modes := ["carry", "paid"]
	for i in range(2):
		var c := Node3D.new()
		c.set_script(load("res://scripts/world/customer.gd"))
		main.add_child(c)
		c.main = main
		c.build_person(Color("3498db"), Color(0.2, 0.2, 0.3), Color("e0ac69"), Color("2c1b10"))
		c.set_process(false)
		c.global_position = Vector3(1.0 + i * 1.3, 0, 2.0)
		c.rotation.y = 0.0
		c.cart = carts[i]
		c.set_hands(modes[i])
		cs.append(c)
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 50
	cam.global_position = Vector3(1.65, 1.35, 0.2)
	cam.look_at(Vector3(1.65, 0.85, 2.0))
	cam.make_current()

func _process(d: float) -> void:
	f += 1
	for c in cs:
		c._animate(false, d)
	if f == 20:
		var dir := OS.get_environment("SHOTS_DIR")
		get_viewport().get_texture().get_image().save_png(dir.path_join("hands.png"))
		print("saved hands")
		get_tree().quit()

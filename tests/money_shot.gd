extends Node3D
## Close-up of every bill and coin on a counter, for checking the money's look.
func _ready() -> void:
	var cam := Camera3D.new()
	cam.position = Vector3(0, 0.32, 0.22)
	cam.fov = 45
	add_child(cam)
	cam.look_at(Vector3(0, 0, 0.0))
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-1.0, 0.4, 0)
	sun.shadow_enabled = true
	add_child(sun)
	var we := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.2, 0.2, 0.22)
	env.ambient_light_color = Color(0.6, 0.6, 0.65)
	env.ambient_light_energy = 0.6
	we.environment = env
	add_child(we)
	Mk.box(self, Vector3(1, 0.02, 1), Color(0.35, 0.3, 0.27), Vector3(0, -0.01, 0))
	var bills := [1.0, 5.0, 10.0, 20.0, 50.0, 100.0]
	for i in range(bills.size()):
		var p := ItemVis.money_piece(bills[i])
		p.position = Vector3(-0.17 + (i % 3) * 0.17, 0, -0.1 + (i / 3) * 0.08)
		p.rotation.y = PI * 0.5
		add_child(p)
	var coins := [0.01, 0.05, 0.1, 0.25]
	for i in range(coins.size()):
		var c := ItemVis.money_piece(coins[i])
		c.position = Vector3(-0.09 + i * 0.06, 0, 0.06)
		add_child(c)
	await get_tree().create_timer(0.5).timeout
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("money.png"))
	print("saved money")
	get_tree().quit()

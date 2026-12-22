extends Node
## Pictures of the store's decoration.  LOOK=mural,rug,greenery,sign  EXP=n
var main
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var tag := ""
	if OS.has_environment("LOOK"):
		var q := OS.get_environment("LOOK").split(",")
		tag = "_" + q[0]
		Game.decor.mural = q[0]
		for it in Game.decor.items:
			var i: int = {"rug": 1, "plant": 2, "sign": 3}.get(it.kind, 0)
			if i > 0:
				it.id = q[i]
		main._build_shell()
		main.build_decor()
	main.hud.game_ui.visible = false
	var cam := Camera3D.new()
	add_child(cam)
	cam.fov = 72
	cam.make_current()
	for v in [["dec_a", Vector3(1.5, 1.62, 4.6), Vector3(-4.5, 1.3, -4)], ["dec_b", Vector3(-1.0, 1.62, -1.5), Vector3(-8, 1.6, 3.2)],
			["dec_c", Vector3(-2.0, 1.62, -2.0), Vector3(6, 0.9, 5)]]:
		cam.position = v[1]
		cam.look_at(v[2])
		for i in range(8):
			await get_tree().process_frame
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(v[0] + tag + ".png"))
		print("saved ", v[0])
	get_tree().quit()

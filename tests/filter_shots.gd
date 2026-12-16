extends Node
## Screenshots of each filter type running, seen from a crouch. Run with xvfb-run.
var main
var f := 0
var tank
var tier := 1
var dir := ""

func _ready() -> void:
	dir = OS.get_environment("SHOTS_DIR")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	main.hud.help_panel.visible = false
	tank = main.tanks[0]
	main.player.crouch_toggle = true
	if OS.get_environment("ONLY_HOB") != "":
		tier = 2

func _setup_view(t: int) -> void:
	tank.td.filter = t
	tank.refresh_equipment()
	var front: Vector3 = tank.global_transform * Vector3(0.25, 0, tank.D * 0.5 + 0.85)
	main.player.global_position = front
	main.player.rotation.y = tank.global_rotation.y
	main.player.pitch = 0.0
	main.player.cam.rotation.x = 0.05

func _process(_d: float) -> void:
	f += 1
	if f == 2:
		_setup_view(tier)
		if tier == 2:
			main.player.global_position = tank.global_transform * Vector3(0.36, 0, tank.D * 0.5 + 0.45)
	if f == 150 or f == 300 or f == 450:
		get_viewport().get_texture().get_image().save_png(dir.path_join("filter_%d.png" % tier))
		print("saved filter ", tier, " eye=", main.player.cam.position.y)
		tier += 1
		if tier <= 3:
			_setup_view(tier)
		else:
			# standing view for comparison
			main.player.crouch_toggle = false
	if f == 520:
		get_viewport().get_texture().get_image().save_png(dir.path_join("filter_stand.png"))
		print("saved stand eye=", main.player.cam.position.y)
		get_tree().quit()

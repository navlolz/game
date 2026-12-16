extends Node
## Screenshot of a busy store + checkout UI. Run with xvfb-run.
var main
var f := 0
var shot_store := false
var done := false

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	Game.minutes = 9 * 60
	Game.sec_per_game_min = 0.08
	Game.set_open(true)
	main.hud.help_panel.visible = false
	main.player.global_position = Vector3(1.5, 0, -1.8)
	main.player.rotation.y = 2.1
	main.player.pitch = -0.15
	main.player.cam.rotation.x = -0.15

func _process(_d: float) -> void:
	f += 1
	if f == 500 and not shot_store:
		shot_store = true
		get_viewport().get_texture().get_image().save_png("user://shot_busy.png")
		print("busy saved, customers=", main.customers.size())
	var c = main.register.front_waiting()
	if f > 500 and c != null and not done and c.pays_cash:
		main.register.enter_player_mode()
		for k in range(main.register.units.size()):
			main.register.scan_unit(k)
		main.register.take_cash()
		main.register.add_change(1.0)
		main.register.add_change(0.25)
		done = true
		f = 10000
	if f == 10040:
		get_viewport().get_texture().get_image().save_png("user://shot_checkout.png")
		print("checkout saved")
		get_tree().quit()
	if f == 9000:
		print("no cash customer"); get_tree().quit()

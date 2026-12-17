extends SceneTree
## Headless check: "Save & Quit to Main Menu" saves and brings back the title screen.
## Run: godot --headless --path . -s res://tests/menu_quit_check.gd
func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	for i in range(5):
		await process_frame
	var main = current_scene
	main.hud._start(false)
	for i in range(5):
		await process_frame
	var G = root.get_node("Game")
	G.money = 4321.0
	main.hud._open_pause()
	main.hud.save_and_quit_to_menu()
	for i in range(8):
		await process_frame
	var m2 = current_scene
	var ok: bool = m2 != null and m2 != main and m2.hud.main_menu != null and not paused
	var saved_ok: bool = G.load_game() and is_equal_approx(G.money, 4321.0)
	print("new scene %s, main menu %s, paused %s, save kept money %s" % [m2 != main, m2.hud.main_menu != null, paused, saved_ok])
	print("MENU QUIT OK" if ok and saved_ok else "MENU QUIT FAIL")
	quit(0 if ok and saved_ok else 1)

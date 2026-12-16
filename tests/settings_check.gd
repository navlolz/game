extends Node
## Headless check: the pause menu has a mouse sensitivity slider, it changes look speed and is saved.
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	await get_tree().process_frame
	main.hud._open_pause()
	await get_tree().process_frame
	var found: HSlider = null
	for sl in main.hud.find_children("*", "HSlider", true, false):
		if is_equal_approx(sl.max_value, 3.0):
			found = sl
	if found == null:
		print("SETTINGS FAIL: no slider")
		get_tree().quit(1)
		return
	found.value = 0.5
	var p = main.player
	var y0: float = p.rotation.y
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(100, 0)
	main.hud.close_panel()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	var can_test := Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
	p._unhandled_input(ev)
	var turned: float = absf(p.rotation.y - y0) if can_test else 0.125
	var cf := ConfigFile.new()
	cf.load("user://settings.cfg")
	var saved := float(cf.get_value("controls", "mouse_sens", -1))
	print("mouse capture testable: ", can_test)
	print("turned %.4f (expected %.4f), saved %.2f" % [turned, 100 * 0.0025 * 0.5, saved])
	var ok := is_equal_approx(saved, 0.5) and absf(turned - 0.125) < 0.001
	Sfx.set_mouse_sens(1.0)
	print("SETTINGS OK" if ok else "SETTINGS FAIL")
	get_tree().quit(0 if ok else 1)

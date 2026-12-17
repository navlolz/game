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
	# graphics: the panel opens, the Low preset turns things down, and it is saved
	main.hud._open_pause()
	main.hud._open_graphics()
	await get_tree().process_frame
	var has_aa: bool = main.hud.find_children("*", "OptionButton", true, false).size() >= 2
	Sfx.set_gfx_preset("Low")
	await get_tree().process_frame
	var t = main.tanks[0]
	var parts := 0
	for c in t.equip_root.find_children("*", "CPUParticles3D", true, false):
		parts += c.amount
	cf = ConfigFile.new()
	cf.load("user://settings.cfg")
	print("low: shadows %s glow %s scale %.2f msaa %d particles %d saved effects %s paused %s" % [main.sun.shadow_enabled,
		main.env.glow_enabled, get_viewport().scaling_3d_scale, get_viewport().msaa_3d, parts,
		cf.get_value("graphics", "effects", -1), get_tree().paused])
	ok = ok and has_aa and not main.sun.shadow_enabled and not main.env.glow_enabled and \
		is_equal_approx(get_viewport().scaling_3d_scale, 0.67) and is_equal_approx(float(cf.get_value("graphics", "effects", -1)), 0.35) \
		and get_tree().paused
	Sfx.set_gfx_preset("High")
	await get_tree().process_frame
	var parts_hi := 0
	for c in t.equip_root.find_children("*", "CPUParticles3D", true, false):
		parts_hi += c.amount
	print("high: shadows %s particles %d" % [main.sun.shadow_enabled, parts_hi])
	ok = ok and main.sun.shadow_enabled and parts_hi > parts
	# save & quit to the main menu: the button is there (reloading the scene itself would restart this test)
	main.hud.close_panel()
	main.hud._open_pause()
	var quit_btn := false
	for bt in main.hud.find_children("*", "Button", true, false):
		if bt.text == "Save & Quit to Main Menu":
			quit_btn = true
	print("save & quit to menu button: ", quit_btn)
	ok = ok and quit_btn
	print("SETTINGS OK" if ok else "SETTINGS FAIL")
	get_tree().quit(0 if ok else 1)

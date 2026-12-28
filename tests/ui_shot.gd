extends Node
## Pictures of every window. ONLY = comma list.
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	for i in range(170):
		await get_tree().process_frame
	var h = main.hud
	h._cart_add("product", "flakes")
	Game.bills.append({"kind": "Water", "amount": 20.0, "issued": Game.day, "due": Game.day + 3, "paid": false, "late": false})
	var only := OS.get_environment("ONLY").split(",", false)
	for nm in ["hud", "desk", "Shop", "Equipment", "Prices", "Upgrades", "Expansion", "Staff", "Bills", "Decorate", "FinFeed", "Achievements", "Store", "pause", "gfx", "keys", "tank", "storage", "report", "help", "things"]:
		if not only.is_empty() and not nm in only:
			continue
		match nm:
			"hud": pass
			"desk": h.open_computer()
			"Equipment":
				h.shop_section = "Filters"
				h.open_computer("Shop")
			"Expansion":
				h.upg_section = "Expansion"
				h.open_computer("Upgrades")
			"pause": h._open_pause()
			"gfx": h._open_graphics()
			"keys": h._open_keybinds()
			"tank": h.open_tank(main.tanks[0])
			"storage": h.open_storage()
			"report": h.open_report()
			"things":
				h.decor_page = "Things to place"
				h.open_computer("Decorate")
			"help": h.help_panel.visible = true
			_: h.open_computer(nm)
		for i in range(4):
			await get_tree().process_frame
		await get_tree().create_timer(0.35).timeout
		RenderingServer.render_loop_enabled = true
		for i in range(3):
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("ui_%s.png" % nm))
		RenderingServer.render_loop_enabled = false
		get_tree().paused = false
		h.report_open = false
		h.close_panel()
		h.help_panel.visible = false
	print("saved")
	get_tree().quit()

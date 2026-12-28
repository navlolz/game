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
	if OS.get_environment("RICH") != "":          # a store that has been running for a while
		Game.money = 4820.0
		Game.today.merge({"revenue": 612.4, "customers": 31, "items_sold": 44, "fish_sold": 19, "stock_spent": 210.0, "other_spent": 80.0, "complaints": {"Tank is dirty": 2}}, true)
		Game.accrued = {"Electricity": 42.0, "Water": 18.0, "Rent": 90.0}
		Game.stats["customers"] = 31
		for q in [["discus", 1], ["sponge_filter", 1], ["hob_filter", 2]]:
			if Data.FISH.has(q[0]) or Data.PRODUCTS.has(q[0]):
				h._cart_add("fish" if Data.FISH.has(q[0]) else "product", q[0], )
		for k in Data.PRODUCTS.keys().slice(0, 9):
			Game.backstock[k] = 6
		main.social.publish_own("", "Fresh neons in the big tank today!", 6.0)
		for q in [["reefkid_92", "#d85a8a", "Got two guppies here and they are dancing around already. Super clean tanks!", 5], ["old_man_pike", "#4a8ad8", "Nice shop, but the line was a bit long.", 3], ["mossball", "#3aa870", "They helped me pick a filter. Thank you!!", 5]]:
			Game.posts.push_front({"id": Game.next_uid(), "user": q[0], "color": q[1], "text": q[2], "stars": q[3], "day": 1, "min": 700.0, "likes": 14, "liked": q[3] == 5, "photo": ""})
	var only := OS.get_environment("ONLY").split(",", false)
	for nm in ["hud", "desk", "Shop", "Equipment", "Prices", "Upgrades", "Expansion", "Staff", "Bills", "Decorate", "FinFeed", "Achievements", "Store", "pause", "gfx", "keys", "tank", "storage", "report", "help", "things", "phonefeed", "phoneme"]:
		if not only.is_empty() and not nm in only:
			continue
		match nm:
			"hud": pass
			"desk": h.open_computer()
			"phonefeed": h.open_phone("finfeed")
			"phoneme":
				h.feed_tab = "profile"
				h.open_phone("finfeed")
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

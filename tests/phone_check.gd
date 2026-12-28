extends Node
## Phone: every app opens; mobile orders add the fee; deals discount; bills pay; weather and texts work.
## With SHOTS_DIR set (run under xvfb) it also saves a screenshot of the home screen and each app.
var main
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	assert(Game.messages.size() >= 2, "starting texts missing")
	# a deal on food: the order cost drops, and phone orders add the 10% fee
	var base: float = Data.PRODUCTS["flakes"].cost * Data.PRODUCTS["flakes"].box
	Game.deal = {"cat": Data.PRODUCTS["flakes"].cat, "pct": 0.2, "day": Game.day}
	assert(absf(Game.unit_order_cost("product", "flakes") - base * 0.8) < 0.01, "deal not applied")
	var m0 := Game.money
	assert(Game.place_order([{"type": "product", "id": "flakes", "count": 1}], Game.MOBILE_FEE))
	assert(absf((m0 - Game.money) - snappedf(base * 0.8 * 1.1, 0.01)) < 0.02, "mobile fee wrong")
	# bills
	Game.bills.append({"kind": "Water", "amount": 20.0, "issued": Game.day, "due": Game.day + 3, "paid": false, "late": false})
	# weather drives the customer rate
	Game.weather = "rainy"
	var wet: float = main.customer_rate()
	Game.weather = "sunny"
	assert(main.customer_rate() > wet, "rain should slow customers")
	# a dirty tank texts you once the store is open
	main.tanks[0].td.dirt = 95.0
	main.tanks[0].refresh_visuals()
	Game.set_open(true)
	var n0 := Game.messages.size()
	main._alert_hour = -1
	main._tank_alerts()
	assert(Game.messages.size() > n0, "no tank alert text")
	# open the phone and every app
	main.hud.open_phone()
	await get_tree().process_frame
	var ph = main.hud.current_panel
	assert(ph != null and ph.has_meta("phone"), "phone didn't open")
	if OS.get_environment("SHOTS_DIR") != "":
		for i in range(170):
			await get_tree().process_frame
	var press := InputEventKey.new()
	press.keycode = KEY_6
	press.pressed = true
	ph._unhandled_key_input(press)
	assert(ph.app == "bank", "number key 6 should open the bank")
	press.keycode = KEY_0
	ph._unhandled_key_input(press)
	assert(ph.app == "", "0 should go back to the menu")
	await _shot("phone_home")
	for a in ["messages", "weather", "monitor", "bank", "orders", "finfeed"]:
		ph.open_app(a)
		await _shot("phone_" + a)
	assert(Game.unread_count() == 0, "messages not marked read")
	ph.open_app("bank")
	var bm := Game.money
	for b in Game.unpaid_bills():
		Game.pay_bill(b)
	assert(Game.money < bm, "bill not paid")
	# new day rolls the weather forward
	var fc: Array = Game.forecast.duplicate()
	Game.start_next_day()
	assert(Game.weather == fc[0] and Game.forecast.size() == 3, "forecast didn't advance")
	main.hud.close_panel()
	print("PHONE OK")
	get_tree().quit()

func _shot(n: String) -> void:
	for i in range(8):
		await get_tree().process_frame
	var d := OS.get_environment("SHOTS_DIR")
	if d != "":
		RenderingServer.render_loop_enabled = true
		for i in range(3):
			await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(d.path_join(n + ".png"))
		RenderingServer.render_loop_enabled = false
		print("saved ", n)

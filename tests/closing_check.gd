extends Node
## Headless check: a shopper who gives up puts their bagged fish back in the tank, and stragglers at
## closing time can't keep the night report from coming.
var main

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(5):
		await get_tree().process_frame
	var ok := true
	var t = main.tanks[0]
	for i in range(4):
		t.add_fish("guppy")
	Game.minutes = 10 * 60
	Game.set_open(true)
	for i in range(3):
		main._spawn_customer()
	for i in range(30):
		await get_tree().process_frame
	var c = main.customers[0]
	var before: int = t.td.fish.size()
	var n: int = t.take_fish("guppy", 2)
	c.cart.append({"kind": "fish", "id": "guppy", "qty": n, "price": 3.0, "tank": t})
	print("took ", n, " fish: ", before, " -> ", t.td.fish.size())
	c._abandon()
	print("after giving up: ", t.td.fish.size(), " fish, nodes ", t.fish_nodes.size())
	if n != 2 or t.td.fish.size() != before or t.fish_nodes.size() != before:
		ok = false
	Game.close_for_night()
	main._closing_watchdog(151.0)
	var leaving := 0
	for cu in main.customers:
		if is_instance_valid(cu) and cu.state == "leave":
			leaving += 1
	print("customers ", main.customers.size(), " leaving ", leaving)
	main._closing_watchdog(100.0)
	for i in range(10):
		await get_tree().process_frame
	print("after the watchdog: customers ", main.customers.size(), " report ", main.report_shown)
	if not main.customers.is_empty() or not main.report_shown:
		ok = false
	# a save made while the truck is still on the road keeps its order
	Game.pending_orders.clear()
	main._send_truck({"items": [{"type": "product", "id": "flakes", "count": 1}], "arrive_day": Game.day, "arrive_min": 600.0})
	main.save_now(true)
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	print("saved pending orders: ", d.pending_orders.size(), ", live pending orders: ", Game.pending_orders.size())
	if d.pending_orders.size() != 1 or Game.pending_orders.size() != 0:
		ok = false
	print("CLOSING OK" if ok else "CLOSING FAIL")
	get_tree().quit(0 if ok else 1)

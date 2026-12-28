extends Node
## Headless check: the player can take the register over from a hired cashier at any time (even
## mid-sale); the cashier waits in the back and returns to work afterwards.
var main

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(5):
		await get_tree().process_frame
	Engine.time_scale = 4.0
	var ok := true
	if OS.has_environment("SEED"):
		seed(int(OS.get_environment("SEED")))
	if Game.money != 300.0:
		ok = false
	Game.xp = 100000.0
	Game.hire("cashier")
	await get_tree().process_frame
	var reg = main.register
	var st = main.staff_nodes[0]
	await _until(func(): return reg.cashier == st)
	ok = ok and reg.cashier == st
	if not ok:
		print("PROBLEM check 1 failed")
		ok = false
	# a card-paying shopper at the till, already being served
	Game.set_open(true)
	main.spawn_t = 9999.0
	main._spawn_customer()
	var c = main.customers[0]
	c.pays_cash = false
	c.cart = [{"kind": "product", "id": "flakes", "qty": 2, "price": 5.0}]
	c.queue_index = reg.join(c)
	c.global_position = reg.customer_spot()
	c.state = "waiting"
	await _until(func(): return reg.phase == "scan" and reg.units.size() == 2 and reg.units[0].scanned)
	print("cashier serving, prompt: ", reg.get_prompt(main.player))
	reg.interact(main.player, "interact")
	await _until(func(): return st.arrived and st.state == "away")
	print("took over: busy ", reg.player_busy, ", cashier z %.1f" % st.global_position.z, ", phase ", reg.phase)
	ok = ok and reg.player_busy and reg.cashier == null and st.global_position.z < -6.5 and reg.phase == "scan"
	if not ok:
		print("PROBLEM check 2 failed")
		ok = false
	# the player finishes the sale
	for i in range(reg.units.size()):
		reg.scan_unit(i)
	ok = ok and reg.phase == "pay_card" and c.reaching
	if not ok:
		print("PROBLEM check 3 failed")
		ok = false
	for i in range(30):
		await get_tree().process_frame
	var d: float = reg.card_node.global_position.distance_to(c.holds[1].global_position)
	print("card to hand: %.3f m, height above belt %.2f" % [d, reg.card_node.position.y - 1.0])
	ok = ok and d < 0.08 and reg.card_node.position.y > 1.02
	if not ok:
		print("PROBLEM check 4 failed")
		ok = false
	reg.take_card()
	reg.card_entry = "1000"
	reg.key_press("OK")
	await _until(func(): return reg.cust == null)
	print("sold: money ", Game.money, ", reaching ", c.reaching if is_instance_valid(c) else false)
	ok = ok and reg.cust == null and Game.money >= 310.0
	if not ok:
		print("PROBLEM check 5 failed")
		ok = false
	main.hud.close_panel()
	await _until(func(): return reg.cashier == st)
	print("player left: busy ", reg.player_busy, ", cashier back ", reg.cashier == st)
	ok = ok and not reg.player_busy and reg.cashier == st
	if not ok:
		print("PROBLEM check 6 failed")
		ok = false
	print("TAKEOVER OK" if ok else "TAKEOVER FAIL")
	get_tree().quit(0 if ok else 1)

func _until(f: Callable) -> void:
	for i in range(3000):
		if f.call():
			return
		await get_tree().process_frame

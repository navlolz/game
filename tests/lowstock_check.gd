extends Node
## (run with --fixed-fps 60) "Reorder what's low": puts the right things in the cart, counts what is stored, boxed and on the way, and stays within the money.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var hud = main.hud
	var ids := func() -> Array: return main.low_stock().map(func(l): return l.id)
	for s in main.shelves + main.vendors:
		for sl in s.sd.slots:
			sl.pid = ""
			sl.count = 0
	Game.backstock.clear()
	for b in main.box_root.get_children():
		b.free()
	ok(ids.call().is_empty(), "something is low in an empty shop: %s" % [ids.call()])
	var pid := ""
	for k in Data.PRODUCTS:
		if Game.is_unlocked(Data.PRODUCTS[k].lic) and Data.PRODUCTS[k].cat == "Food":
			pid = k
			break
	var slot: Dictionary = main.shelves[0].sd.slots[0]
	slot.pid = pid
	slot.count = Data.slot_capacity(pid)
	ok(not pid in ids.call(), "a full shelf counts as low")
	slot.count = 1
	ok(pid in ids.call(), "one left isn't low")
	Game.backstock[pid] = 50
	ok(not pid in ids.call(), "storage isn't counted")
	Game.backstock.clear()
	main.spawn_box({"type": "product", "id": pid, "count": Data.PRODUCTS[pid].box}, Vector3(3, 0.4, -10))
	ok(not pid in ids.call(), "a box isn't counted")
	for b in main.box_root.get_children():
		b.free()
	# fish: a kind you sell, sold out
	var t = main.tanks[0]
	var n: int = t.species_counts().get("neon_tetra", 0)
	t.take_fish("neon_tetra", n - 4)
	ok(not "neon_tetra" in ids.call(), "4 neons left of 12 already count as low")
	t.take_fish("neon_tetra", 3)
	ok("neon_tetra" in ids.call(), "one neon left isn't low")
	# the button
	Game.money = 500.0
	hud.open_computer("Shop")
	await get_tree().process_frame
	ok(is_instance_valid(hud.low_btn) and "(2)" in hud.low_btn.text and not hud.low_btn.disabled, "the button says '%s'" % hud.low_btn.text)
	hud.low_btn.pressed.emit()
	ok(hud.cart.size() == 2 and hud.low_btn.disabled, "the cart holds %d, button off %s" % [hud.cart.size(), hud.low_btn.disabled])
	hud._add_low()
	ok(hud.cart.size() == 2 and hud.cart[0].count == 1, "pressing again orders double")
	hud._place_order()
	await get_tree().process_frame
	ok(Game.pending_orders.size() == 1 and hud.cart.is_empty(), "the order didn't go out")
	ok(ids.call().is_empty() and hud.low_btn.disabled, "what is on the truck is still low: %s" % [ids.call()])
	Game.pending_orders.clear()
	Game.money = 1.0
	hud._refresh_computer()
	await get_tree().process_frame
	hud._add_low()
	ok(hud.cart.is_empty(), "orders things there's no money for")
	print("LOW STOCK OK" if bad == 0 else "LOW STOCK FAIL")
	get_tree().quit(bad)

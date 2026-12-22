extends Node
## Everything the computer sells really arrives, late orders still come the same night, and the stocker
## keeps clearing boxes even when the staff are reset (new hire, new day) while they're fetching one.
var main
var bad := 0

func _check(ok: bool, what: String) -> void:
	if not ok:
		bad += 1
		print("PROBLEM: ", what)

func _wait_unloaded(secs: float) -> bool:
	var n := int(secs * 60)
	for i in range(n):
		await get_tree().physics_frame
		if Game.pending_orders.is_empty() and main.truck_order.is_empty():
			return true
	return false

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	Game.money = 9999999.0
	Game.store_open = false
	for b in main.box_root.get_children():
		b.queue_free()
	await get_tree().process_frame
	# one of everything
	var items := []
	for id in Data.PRODUCTS:
		items.append({"type": "product", "id": id, "count": 1})
	for id in Data.FISH:
		items.append({"type": "fish", "id": id, "count": 1})
	for id in Data.FIXTURES:
		items.append({"type": "fixture", "id": id, "count": 1})
	Game.minutes = 9 * 60.0
	_check(Game.place_order(items), "order refused")
	_check(await _wait_unloaded(60.0), "order never unloaded")
	await get_tree().process_frame
	var got := {}
	for b in main.box_root.get_children():
		got["%s/%s" % [b.content.type, b.content.id]] = true
	for it in items:
		_check(got.has("%s/%s" % [it.type, it.id]), "never arrived: %s %s" % [it.type, it.id])
	print("ordered %d kinds, %d arrived" % [items.size(), got.size()])
	for i in range(240):
		await get_tree().physics_frame
	for b in main.box_root.get_children():
		var p: Vector3 = b.global_position
		_check(p.y > -0.2 and p.z < -6.0 and p.z > -13.5, "box out of reach: %s at %s" % [b.content.id, p])
		b.queue_free()
	# late in the evening
	while main.truck != null and is_instance_valid(main.truck):
		await get_tree().process_frame
	for m in [20 * 60 + 25, 22 * 60, 23 * 60 + 30]:
		Game.closing = false
		Game.minutes = float(m)
		var day: int = Game.day
		Game.place_order([{"type": "product", "id": "flakes", "count": 1}])
		_check(int(Game.pending_orders[-1].arrive_day) == day, "order at %s waits until tomorrow" % Game.fmt_time(m))
		Game.pending_orders.clear()
	# staff reset while the stocker is on the way to a box
	Game.minutes = 9 * 60.0
	Game.closing = false
	for s in main.shelves:
		for i in range(s.sd.slots.size()):
			s.sd.slots[i].pid = ""
			s.sd.slots[i].count = 0
			s.refresh_slot(i)
	Game.backstock.clear()
	main.spawn_box({"type": "product", "id": "net", "count": 6, "delivery": true}, Vector3(3.0, 0.3, -9.0))
	Game.hire("stocker")
	var reset := 0
	var ok := false
	for i in range(60 * 100):
		await get_tree().physics_frame
		Game.minutes = 9 * 60.0
		var st = main.staff_nodes[0]
		if st.state == "to_box" and reset < 1:
			reset += 1
			main.refresh_staff()
		for s in main.shelves:
			if s.slot_with("net") >= 0:
				ok = true
		if ok:
			break
	_check(ok, "stocker gave up on a box after the staff were reset")
	for i in range(60 * 20):
		await get_tree().physics_frame
	var e = main.staff_nodes[0]
	_check(e.global_position.z < -6.0, "idle stocker waits on the shop floor at %s" % e.global_position)
	print("DELIVERY OK" if bad == 0 else "DELIVERY FAIL")
	get_tree().quit(0 if bad == 0 else 1)

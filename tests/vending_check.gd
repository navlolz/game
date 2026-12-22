extends Node
## Counts frames: run with --fixed-fps 60.
## The snack machine: takes only snacks, shelves refuse them, shoppers buy and pay, the stocker refills it,
## it packs up into boxes, and it survives saving and loading.
var main
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func start() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame

func _ready() -> void:
	await start()
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	Game.money = 5000.0
	ok(main.vendors.size() == 1 and int(main.vendors[0].sd.slots[0].count) == 5, "the store should start with a machine")
	main.pack_fixture(main.vendors[0])
	for q in main.box_root.get_children():
		q.free()
	var free := ""
	for s in Data.get_slots(Game.expansion):
		if not main.slot_taken(s.id):
			free = s.id
			break
	var b = main.spawn_box({"type": "fixture", "id": "vending", "count": 1}, Vector3(0, 1, 2))
	main.player.pick_up(b)
	main._rebuild_markers()
	ok(main.marker_root.get_children().filter(func(q): return q.position == Data.SNACK_CORNER.pos).size() >= 1, "no marker in the snack corner")
	main.place_fixture("snack_corner", b)
	await get_tree().process_frame
	ok(main.vendors.size() == 1, "machine not built")
	var v = main.vendors[0]
	# by hand: a snack box goes in, fish food doesn't, and snacks don't go on a shelf
	var snack = main.spawn_box({"type": "product", "id": "snack_chips", "count": 24}, Vector3(0, 1, 2))
	main.player.pick_up(snack)
	var hit0: Vector3 = v.to_global(v.slot_pos(0) + Vector3(0, 0.1, 0.35))
	ok(v.slot_at(hit0) == 0 and v.slot_at(v.to_global(v.slot_pos(11) + Vector3(0, 0.1, 0.35))) == 11, "wrong row under the crosshair")
	for k in range(10):
		v.interact(main.player, "interact", hit0)
	ok(int(v.sd.slots[0].count) == 8, "row holds %d, expected 8" % int(v.sd.slots[0].count))
	var sh = main.shelves[0]
	var before := JSON.stringify(sh.sd)
	sh.interact(main.player, "interact", sh.global_position + Vector3(0, 0.3, 0))
	ok(JSON.stringify(sh.sd) == before, "a shelf took snacks")
	main.player.drop()
	snack.queue_free()
	var food = main.spawn_box({"type": "product", "id": "flakes", "count": 5}, Vector3(0, 1, 2))
	main.player.pick_up(food)
	v.interact(main.player, "interact", v.to_global(v.slot_pos(4)))
	ok(v.sd.slots[4].pid == "", "the machine took fish food")
	main.player.drop()
	food.queue_free()
	# a shopper buys one
	Game.toggle_open() if Game.has_method("toggle_open") else null
	var c := Node3D.new()
	c.set_script(load("res://scripts/world/customer.gd"))
	main.people_root.add_child(c)
	c.global_position = v.approach_point() + Vector3(1.0, 0, 0)
	c.setup(main, [])
	c.wants = [{"kind": "snack", "id": "", "qty": 1}]
	c._next_item()
	var m0 := Game.money
	for k in range(1200):
		await get_tree().process_frame
		if c.snack != "" or not is_instance_valid(c):
			break
	ok(c.snack == "snack_chips", "shopper didn't get a snack (state %s)" % c.state)
	ok(absf(Game.money - m0 - 1.75) < 0.01, "money went up by %.2f" % (Game.money - m0))
	ok(int(v.sd.slots[0].count) == 7, "row not reduced")
	ok(c.crouch_k == 0.0 and not v.busy() and v.sold == null, "machine not free again")
	# packed up in the middle of a sale: the shopper just moves on
	c.wants = [{"kind": "snack", "id": "", "qty": 1}]
	c.snack = ""
	# power cut: nothing for sale
	Game.power_out = true
	ok(v.on_sale().is_empty(), "sells without power")
	Game.power_out = false
	# the stocker finds a row for a new snack, tops up the old one, and never puts them on a shelf
	Game.backstock = {"snack_cola": 20, "snack_chips": 4}
	v.sd.slots[0].count = 2
	var seen := {}
	for k in range(4):
		var t: Dictionary = main.find_stock_task(null)
		if t.is_empty() or t.kind != "stock":
			continue
		ok(t.shelf == v, "stocker sent snacks to a shelf")
		seen[t.pid] = true
	ok(seen.has("snack_cola") and seen.has("snack_chips"), "stocker tasks: %s" % [seen.keys()])
	main.stock_claims.clear()
	v.add(1, "snack_cola", 8)
	ok(main.available_items().filter(func(q): return String(q.id).begins_with("snack")).is_empty(), "snacks on the shopping list")
	# save, load, count again
	main.save_now(true)
	main.queue_free()
	await get_tree().process_frame
	await start()
	main.hud._start(true)
	while not main.world_ready:
		await get_tree().process_frame
	ok(main.vendors.size() == 1, "machine lost on load")
	if main.vendors.size() == 1:
		v = main.vendors[0]
		ok(v.sd.slots[1].pid == "snack_cola" and int(v.sd.slots[1].count) == 8, "stock lost on load: %s" % [v.sd.slots[1]])
		var boxes: int = main.box_root.get_child_count()
		main.pack_fixture(v)
		ok(main.vendors.is_empty() and main.box_root.get_child_count() == boxes + 3, "packing up gave %d boxes" % (main.box_root.get_child_count() - boxes))
	print("VENDING OK" if bad == 0 else "VENDING FAIL")
	get_tree().quit(0 if bad == 0 else 1)

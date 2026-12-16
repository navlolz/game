extends "res://scripts/world/walker.gd"
## A shopper: walks in, picks up items from shelves and fish from tanks, queues and pays.

var wants := []       # [{kind, id, qty}]
var cart := []        # [{kind, id, qty, price}]
var state := "enter"
var wait_t := 0.0
var patience := 90.0
var current := {}
var target_node = null
var happy := true
var pays_cash := false
var queue_index := -1
var bag: MeshInstance3D

func setup(p_main, p_wants: Array) -> void:
	main = p_main
	wants = p_wants
	walk_speed = randf_range(1.2, 1.6)
	var shirts := [Color("e74c3c"), Color("3498db"), Color("2ecc71"), Color("f1c40f"), Color("9b59b6"),
		Color("e67e22"), Color("1abc9c"), Color("ecf0f1"), Color("34495e"), Color("ff7eb3")]
	var skins := [Color("f1c27d"), Color("e0ac69"), Color("c68642"), Color("8d5524"), Color("ffdbac"), Color("6b4226")]
	var hairs := [Color("2c1b10"), Color("090806"), Color("b55239"), Color("e6cea8"), Color("71635a"), Color("504444")]
	build_person(shirts.pick_random(), Color(0.15, 0.2, 0.35).lerp(Color(0.3, 0.25, 0.2), randf()),
		skins.pick_random(), hairs.pick_random(), randf() < 0.2)
	pays_cash = randf() < 0.5
	patience = 100.0 * (1.5 if Game.upgrade_level("store_music") > 0 else 1.0) * \
		(2.0 if Game.upgrade_level("comfy_queue") > 0 else 1.0)
	_next_item()

func _next_item() -> void:
	if Game.locked_out:
		wants.clear()
	if wants.is_empty():
		if cart.is_empty():
			_leave()
		else:
			state = "to_queue"
			queue_index = main.register.join(self)
			go_to(main.register.queue_spot(queue_index))
		return
	current = wants.pop_front()
	state = "to_item"
	target_node = null
	if current.kind == "product":
		var r = main.find_shelf_with(current.id)
		if r.is_empty():
			_complain("Out of stock: %s" % Data.item_name(current.id), "Out of stock", 0.4)
			_delay_next()
			return
		target_node = r[0]
	else:
		var t = main.find_tank_with(current.id)
		if t == null:
			_complain("No %s?!" % Data.item_name(current.id), "Fish out of stock", 0.4)
			_delay_next()
			return
		target_node = t
	go_to(target_node.approach_point())

func _delay_next() -> void:
	state = "thinking"
	wait_t = 1.2

func _complain(text: String, reason: String, rep: float) -> void:
	say(text, 3.0, Color(1, 0.6, 0.5))
	Game.complain(reason)
	Game.change_rep(-rep)
	happy = false

func _tolerance() -> float:
	var t := randf_range(1.0, 1.45) * (0.9 + Game.reputation / 500.0)
	if Game.upgrade_level("store_music") > 0:
		t *= 1.1
	return t

func _at_item() -> void:
	if target_node == null or not is_instance_valid(target_node):
		_next_item()
		return
	face(target_node.global_position)
	var price := Game.get_price(current.id)
	var market := Data.market_price(current.id)
	if price > market * _tolerance():
		_complain("Too expensive!", "Prices too high", 0.6)
		_delay_next()
		return
	if current.kind == "product":
		var i: int = target_node.slot_with(current.id)
		if i < 0:
			_complain("Out of stock: %s" % Data.item_name(current.id), "Out of stock", 0.4)
		else:
			var n: int = target_node.take(i, current.qty)
			cart.append({"kind": "product", "id": current.id, "qty": n, "price": price})
	else:
		var tank = target_node
		if tank.dead_count() > 0:
			_complain("Ew! Dead fish in the tank!", "Dead fish on display", 1.5)
		elif tank.quality() < 45.0 or tank.td.algae > 60.0:
			_complain("Gross, that tank is filthy!", "Dirty tanks", 1.0)
		else:
			var n2: int = tank.take_fish(current.id, current.qty)
			if n2 > 0:
				cart.append({"kind": "fish", "id": current.id, "qty": n2, "price": price})
				say("Ooh, %s!" % Data.item_name(current.id), 2.0, Color(0.7, 1, 0.8))
			else:
				_complain("All the %s look sick..." % Data.item_name(current.id), "Sick fish", 0.8)
	_delay_next()

func total() -> float:
	var t := 0.0
	for c in cart:
		t += c.price * c.qty
	return snappedf(t, 0.01)

func item_count() -> int:
	var n := 0
	for c in cart:
		n += c.qty
	return n

func move_in_queue(i: int) -> void:
	queue_index = i
	if state in ["to_queue", "queue", "waiting"]:
		state = "to_queue"
		go_to(main.register.queue_spot(i))

func finish_checkout() -> void:
	if bag == null:
		bag = Mk.box(body_root, Vector3(0.25, 0.3, 0.12), Color(0.95, 0.95, 0.9), Vector3(0.3, 0.75, 0))
	if happy:
		say("Thanks!", 2.0, Color(0.7, 1, 0.7))
		Game.change_rep(0.6)
	_leave()

func _leave() -> void:
	state = "leave"
	go_to(main.exit_point)

func _process(delta: float) -> void:
	walk_process(delta)
	match state:
		"thinking":
			wait_t -= delta
			if wait_t <= 0.0:
				_next_item()
		"to_item":
			if arrived:
				state = "browse"
				wait_t = randf_range(1.0, 2.2)
				if target_node and is_instance_valid(target_node):
					face(target_node.global_position)
		"browse":
			wait_t -= delta
			if wait_t <= 0.0:
				_at_item()
		"to_queue":
			if arrived:
				state = "waiting" if queue_index == 0 else "queue"
				face(main.register.global_position)
		"queue", "waiting":
			patience -= delta
			if patience <= 0.0:
				_abandon()
		"leave":
			if arrived:
				main.customer_left(self)
				queue_free()

func _abandon() -> void:
	main.register.leave(self)
	_complain("I've waited forever! I'm leaving.", "Long checkout lines", 3.0)
	for c in cart:
		if c.kind == "product":
			Game.backstock[c.id] = Game.backstock.get(c.id, 0) + c.qty
	cart.clear()
	_leave()

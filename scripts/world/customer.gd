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
var complaints := []         # reasons, for their FinFeed review
var reviewed := false
var account := {}            # their FinFeed account (regulars come back with the same one)
var has_basket := false      # one from the rack by the door
var job := {}                # here for an order from the jobs board: it's waiting at the till
# one at a time at a shelf or an aquarium: whoever comes second waits behind the first
var line_node = null         # whose line they are in
var line_no := 0             # their number
var lined := false           # waiting, not at the front yet
var place := Vector3.INF     # where they stand, or are going to stand
var _line_t := 0.0
var _ahead_n := -1
static var _numbers := 0
const PERSONAL := 0.66       # metres between two people
var hands_mode := "carry"   # carry = basket + bags, counter = items put down, paid = shopping bag + bags

func setup(p_main, p_wants: Array) -> void:
	main = p_main
	wants = p_wants
	walk_speed = randf_range(1.2, 1.6)
	polite = true
	var shirts := [Color("2f3e56"), Color("3b3b3f"), Color("7a2e36"), Color("5b6b3a"), Color("9aa0a6"), Color("e9e6df"),
		Color("c9a227"), Color("2d6e73"), Color("4a6fa5"), Color("c48b9f"), Color("2f5233"), Color("1d1d1f"),
		Color("b5651d"), Color("6d5f8a"), Color("d8cbb3")]
	var pants := [Color("2b3a55"), Color("3d5a80"), Color("1f2a3c"), Color("b8a27a"), Color("1b1b1d"), Color("5a5a5e"),
		Color("4b3a2a"), Color("6b7b8c")]
	var skins := [Color("f1c27d"), Color("e0ac69"), Color("c68642"), Color("8d5524"), Color("ffdbac"), Color("6b4226"),
		Color("f3d3b8"), Color("a8714a")]
	var hairs := [Color("2c1b10"), Color("090806"), Color("6a4e3a"), Color("b07a4a"), Color("d8c09a"), Color("8e8680"),
		Color("504444"), Color("3b2418"), Color("c9c6c2")]
	var shirt: Color = shirts.pick_random()
	var trousers: Color = pants.pick_random()
	if main.social != null:
		account = main.social.account_for_visit()
		seed(int(account.look))   # the same person looks the same on every visit (just different clothes)
	build_person(shirt, trousers, skins.pick_random(), hairs.pick_random(), false)
	randomize()
	pays_cash = randf() < 0.5
	patience = 100.0 * (1.5 if Game.upgrade_level("store_music") > 0 else 1.0) * \
		(2.0 if Game.upgrade_level("comfy_queue") > 0 else 1.0)
	if not job.is_empty():
		cart = job.goods.duplicate(true)
		for it in cart:
			it.qty = int(it.qty)
		hands_mode = "counter"           # nothing in their hands until they've paid
		state = "to_pickup"
		go_to(main.basket_rack.stand_point())
		return
	if main.find_snacks() != null and randf() < 0.38:       # peckish: something from the machine on the way round
		wants.insert(randi() % (wants.size() + 1), {"kind": "snack", "id": "", "qty": 1})
	if main.basket_rack != null and wants.any(func(w): return w.kind != "snack") and randf() < 0.92:
		state = "to_basket"
		go_to(main.basket_rack.stand_point())
	else:
		_next_item()

## On the way in: the top basket off the stack. On the way out: back on it.
func _basket_process(delta: float) -> void:
	wait_t -= delta
	var rack = main.basket_rack
	if state == "take_basket" and wait_t <= 0.35 and not has_basket and rack.left() > 0:
		has_basket = true
		refresh_hands()
		rack.refresh()
		Sfx.play_3d("drop", rack.global_position + Vector3.UP * 0.5, -24.0, 1.7)
	elif state == "drop_basket" and wait_t <= 0.35 and has_basket:
		has_basket = false
		refresh_hands()
		rack.refresh()
		Sfx.play_3d("drop", rack.global_position + Vector3.UP * 0.5, -22.0, 1.5)
	if wait_t <= 0.35:
		reaching = false
	if wait_t <= 0.0:
		if state == "take_basket":
			_next_item()
		else:
			_step_out()
			state = "leave"
			go_to(main.exit_point)

func _next_item() -> void:
	_step_out()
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
	if current.kind == "snack":
		target_node = main.find_snacks()
		if target_node == null:
			_next_item()
			return
	elif current.kind == "product":
		var r = main.find_shelf_with(current.id)
		if r.is_empty():
			var pt = main.find_tank_with_plant(current.id)
			if pt != null:
				target_node = pt
				go_to(pt.approach_point())
				return
			_complain("Out of stock: %s" % Data.item_name(current.id), "Out of stock", 0.15)
			_delay_next()
			return
		target_node = r[0]
	else:
		var t = main.find_tank_with(current.id)
		if t == null:
			_complain("No %s?!" % Data.item_name(current.id), "Fish out of stock", 0.15)
			_delay_next()
			return
		target_node = t
	go_to(target_node.approach_point())

func _step_out() -> void:
	line_node = null
	lined = false
	place = Vector3.INF
	_ahead_n = -1

func _ahead_of_me() -> int:
	var n := 0
	for c in main.customers:
		if is_instance_valid(c) and c != self and c.line_node == line_node and c.line_no < line_no:
			n += 1
	return n

## Room to stand at p, without standing in anybody?
func _room_at(p: Vector3) -> bool:
	for c in main.customers:
		if is_instance_valid(c) and c != self and c.place != Vector3.INF and Vector2(c.place.x - p.x, c.place.z - p.z).length() < PERSONAL:
			return false
	return true

func _on_floor(p: Vector3, from: Vector3) -> bool:
	var q := NavigationServer3D.map_get_closest_point(main.nav_map, p)
	return Vector2(q.x - p.x, q.z - p.z).length() < 0.12 and _clear(from, p)

## Where number n in the line stands: the front one right before it, the others behind, or beside if there is no floor.
func _place_for(n: int, front: Vector3) -> Vector3:
	var back: Vector3 = front - line_node.global_position
	back.y = 0.0
	back = back.normalized() if back.length() > 0.01 else Vector3.BACK
	var side := Vector3(-back.z, 0, back.x)
	if n == 0:
		for x in [0.0, 0.45, -0.45, 0.7, -0.7]:
			if _room_at(front + side * x) and (x == 0.0 or _on_floor(front + side * x, front)):
				return front + side * x
		return front
	for far in [n, n + 1, n + 2]:
		for a in [0.0, 0.5, -0.5, 1.0, -1.0, 1.5, -1.5]:
			var p: Vector3 = front + back.rotated(Vector3.UP, a) * 0.8 * far
			if _room_at(p) and _on_floor(p, front):
				return p
	return global_position if _room_at(global_position) else front + back * 0.8 * n

## On the way to something: takes a number once they are near, and waits for their turn.
func _line_process(delta: float) -> void:
	var node = target_node if state == "to_item" else main.basket_rack
	if node == null or not is_instance_valid(node):
		if lined:
			_step_out()
			arrived = true
		return
	var front: Vector3 = node.approach_point() if state == "to_item" else node.stand_point()
	if line_node != node:
		if Vector2(global_position.x - front.x, global_position.z - front.z).length() > 2.6:
			return
		_step_out()
		line_node = node
		_numbers += 1
		line_no = _numbers
		_line_t = 0.0
	_line_t -= delta
	if _line_t > 0.0:
		return
	_line_t = 0.25
	var n := _ahead_of_me()
	if n == _ahead_n:
		return
	_ahead_n = n
	lined = n > 0
	place = _place_for(n, front)
	if Vector2(place.x - goal.x, place.z - goal.z).length() > 0.02:
		go_to(place)

func _delay_next() -> void:
	state = "thinking"
	wait_t = 1.2

func _complain(text: String, reason: String, rep: float) -> void:
	complaints.append(reason)
	say(text, 3.0, Color(1, 0.6, 0.5))
	Game.complain(reason)
	Game.change_rep(-rep)
	happy = false

func _tolerance() -> float:
	var t := randf_range(1.0, 1.45 - Game.diff("fussy") * 2.5) * (0.9 + Game.reputation / 500.0)
	if Game.upgrade_level("store_music") > 0:
		t *= 1.1
	return t

func _at_item() -> void:
	if target_node == null or not is_instance_valid(target_node):
		_next_item()
		return
	face(target_node.global_position)
	if current.kind == "snack":
		_pick_snack()
		return
	var price := Game.get_price(current.id)
	var market := Data.market_price(current.id)
	if price > market * _tolerance():
		_complain("Too expensive!", "Prices too high", 0.6)
		_delay_next()
		return
	if current.kind == "product" and target_node.has_method("take_plant"):
		# buying a live plant straight out of a display tank
		if target_node.td.algae > 60.0 or target_node.quality() < 45.0:
			_complain("Gross, that tank is filthy!", "Dirty tanks", 1.0)
		elif target_node.take_plant(current.id.substr(6)):
			cart.append({"kind": "product", "id": current.id, "qty": 1, "price": price})
			refresh_hands()
			say("What a nice %s!" % Data.item_name(current.id), 2.0, Color(0.7, 1, 0.8))
		else:
			_complain("Out of stock: %s" % Data.item_name(current.id), "Out of stock", 0.15)
	elif current.kind == "product":
		var i: int = target_node.slot_with(current.id)
		if i < 0:
			_complain("Out of stock: %s" % Data.item_name(current.id), "Out of stock", 0.15)
		else:
			var n: int = target_node.take(i, current.qty)
			cart.append({"kind": "product", "id": current.id, "qty": n, "price": price})
			refresh_hands()
	else:
		var tank = target_node
		if tank.dead_count() > 0:
			_complain("Ew! Dead fish in the tank!", "Dead fish on display", 1.5)
		elif tank.quality() < 45.0 or tank.td.algae > 60.0:
			_complain("Gross, that tank is filthy!", "Dirty tanks", 1.0)
		else:
			var n2: int = tank.take_fish(current.id, current.qty)
			if n2 > 0:
				cart.append({"kind": "fish", "id": current.id, "qty": n2, "price": price, "tank": tank})
				refresh_hands()
				say("Ooh, %s!" % Data.item_name(current.id), 2.0, Color(0.7, 1, 0.8))
			else:
				_complain("All the %s look sick..." % Data.item_name(current.id), "Sick fish", 0.8)
	_delay_next()

var snack := ""

var snack_row := -1
var snack_step := 0
var snack_t := 0.0
var snack_node: Node3D

func _pick_snack() -> void:
	var v = target_node
	var rows: Array = [] if v.busy() else v.on_sale()
	rows.shuffle()
	for i in rows:
		var pid: String = v.sd.slots[i].pid
		if Game.get_price(pid) <= Data.market_price(pid) * _tolerance():
			snack_row = i
			snack_step = 0
			snack_t = 0.0
			v.user = self
			face(v.to_global(v.STAND + Vector3(0, 0, -1)))
			reaching = true
			state = "snack"
			return
	if not rows.is_empty():
		say("That much for a snack?", 2.5, Color(1, 0.7, 0.5))
	_delay_next()

## At the machine: type the code, pay, wait for it to drop, squat down and take it out through the flap.
func _snack_process(delta: float) -> void:
	var v = target_node
	snack_t += delta
	if not is_instance_valid(v) or snack_t > 12.0:       # packed up under their nose
		reaching = false
		crouching = false
		if is_instance_valid(snack_node):
			snack_node.queue_free()
		if is_instance_valid(v):
			v.done()
		_delay_next()
		return
	match snack_step:
		0:
			if snack_t > 0.45:
				v.press(snack_row, 0)
				snack_step = 1
		1:
			if snack_t > 0.95:
				v.press(snack_row, 1)
				snack_step = 2
		2:
			if snack_t > 1.7:
				snack = ""
				if v.on_sale().has(snack_row):
					current.id = v.vend(snack_row)
					snack_step = 3
				else:
					say("Hey! It's not working!", 2.5, Color(1, 0.7, 0.5))
					snack_t = 99.0
				reaching = false
		3:
			if v.landed():
				crouching = true
				snack_step = 4
		4:
			v.push(smoothstep(0.55, 1.0, crouch_k))
			if crouch_k >= 1.0:
				snack_node = v.collect()
				if snack_node != null:
					snack_node.reparent(holds[1])
				snack_step = 5
				snack_t = 5.0
		5:
			# into the hand, then up again
			var k := clampf(delta * 9.0, 0.0, 1.0)
			if is_instance_valid(snack_node):
				snack_node.transform = snack_node.transform.interpolate_with(Transform3D(Basis.IDENTITY, Vector3(0, -0.1, 0)), k)
			if snack_t > 5.4:
				crouching = false
				v.push(smoothstep(0.55, 1.0, crouch_k))
				if crouch_k <= 0.0:
					v.done()
					snack = current.id
					say("Mmm, %s!" % Data.item_name(snack), 2.0, Color(0.7, 1, 0.8))
					Game.change_rep(0.1)
					if is_instance_valid(snack_node):
						snack_node.queue_free()
					refresh_hands()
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

## Builds what the customer is visibly holding from the cart.
## Left hand: shopping basket. Right hand: fish / plant bags. Once paid: the store's paper bag.
func refresh_hands() -> void:
	if holds.is_empty():
		return
	for h in holds:
		for ch in h.get_children():
			h.remove_child(ch)
			ch.queue_free()
	arm_swing = [0.4, 0.4]
	arm_out = [0.0, 0.0]
	if has_basket and hands_mode != "carry" or (has_basket and cart.is_empty()):
		# emptied out at the till, or not used yet: one hand is enough
		var empty := ItemVis.basket()
		empty.position = Vector3(-0.05, -0.2, 0.0) if hands_mode != "paid" else Vector3(0.05, -0.2, 0.0)
		empty.rotation.y = PI * 0.5
		var hand := 1 if hands_mode == "paid" else 0
		holds[hand].add_child(empty)
		arm_swing[hand] = 0.15
		arm_out[hand] = 0.14
	if snack != "" and not (has_basket and hands_mode == "paid") and hands_mode != "counter" and not (hands_mode == "carry" and not has_basket and _has_bags()):
		var sn := ItemVis.product(snack)          # the snack they bought, in the free hand
		sn.position = Vector3(0.0, -0.1, 0.0)
		holds[1].add_child(sn)
	if hands_mode == "counter" or cart.is_empty():
		return
	if hands_mode == "paid":
		_carry_paper_bag()
		return
	if has_basket:
		_carry_basket()
		return
	var bags := []
	var goods := []
	for it in cart:
		if it.kind == "fish":
			bags.append(ItemVis.fish_bag(it.id, int(it.qty)))
		elif Data.PRODUCTS[it.id].has("plant"):
			bags.append(ItemVis.plant_bag(Data.PRODUCTS[it.id].plant))
		else:
			goods.append(it)
	# right hand: up to 3 bags hanging from the fingers
	for k in range(mini(bags.size(), 3)):
		var b: Node3D = bags[k]
		b.position = Vector3(0.0, 0.0, (k - (mini(bags.size(), 3) - 1) * 0.5) * 0.09)
		b.rotation.y = k * 0.7
		holds[1].add_child(b)
	for k in range(3, bags.size()):
		bags[k].queue_free()
	if not bags.is_empty():
		arm_swing[1] = 0.22
		arm_out[1] = 0.12
	if goods.is_empty():
		return
	var carrier := ItemVis.basket()
	carrier.position = Vector3(-0.05, -0.2, 0.0)
	carrier.rotation.y = PI * 0.5
	var n := 0
	for it in goods:
		for _q in range(int(it.qty)):
			if n >= 4:
				break
			var m := ItemVis.product(it.id)
			m.scale = Vector3.ONE * 0.75
			@warning_ignore("integer_division")
			m.position = Vector3(-0.08 + (n % 2) * 0.16, 0.012, -0.05 + (n / 2) * 0.1)
			carrier.add_child(m)
			n += 1
	holds[0].add_child(carrier)
	arm_swing[0] = 0.15
	arm_out[0] = 0.14

## Everything goes into the basket: tubs and boxes standing, the bags of fish on top of them.
func _carry_basket() -> void:
	var carrier := ItemVis.basket()
	carrier.position = Vector3(-0.05, -0.2, 0.0)
	carrier.rotation.y = PI * 0.5
	var n := 0
	for it in cart:
		for _q in range(1 if it.kind == "fish" else int(it.qty)):
			if n >= 4:
				break
			var m := ItemVis.cart_item(it)
			m.scale = Vector3.ONE * (0.6 if it.kind == "fish" else 0.75)
			@warning_ignore("integer_division")
			m.position = Vector3(-0.08 + (n % 2) * 0.16, 0.012, -0.05 + (n / 2) * 0.1)
			m.rotation.y = n * 0.5 if it.kind == "fish" else 0.0
			carrier.add_child(m)
			n += 1
	holds[0].add_child(carrier)
	arm_swing[0] = 0.15
	arm_out[0] = 0.14

## Everything that was paid for (fish and plants too) went into the store's paper bag at the till:
## every shopper walks out with one, the top of their shopping showing.
func _carry_paper_bag() -> void:
	var bag := ItemVis.shopping_bag()
	var n := 0
	for it in cart:
		for _q in range(1 if it.kind == "fish" else int(it.qty)):
			if n >= 2:
				break
			var m := ItemVis.cart_item(it)
			m.scale = Vector3.ONE * 0.6
			m.position = Vector3(0, -0.373 + (0.17 if it.kind == "fish" else 0.21), -0.06 + n * 0.12)
			bag.add_child(m)
			n += 1
	holds[0].add_child(bag)
	arm_swing[0] = 0.12
	arm_out[0] = 0.2       # wide side along the leg, clear of it

func _has_bags() -> bool:
	return cart.any(func(it): return it.kind == "fish" or Data.PRODUCTS[it.id].has("plant"))

func set_hands(mode: String) -> void:
	hands_mode = mode
	refresh_hands()

func finish_checkout() -> void:
	set_hands("paid")
	if not job.is_empty():
		main.jobs.paid(job, self)
		job = {}
	elif happy:
		say("Thanks!", 2.0, Color(0.7, 1, 0.7))
		Game.change_rep(0.6)
	_leave()

func _leave() -> void:
	_step_out()
	if not reviewed and main.social != null:
		reviewed = true
		main.social.customer_left_store(self)
	if has_basket and main.basket_rack != null:
		state = "return_basket"
		go_to(main.basket_rack.stand_point())
		return
	state = "leave"
	go_to(main.exit_point)

var umbrella: Node3D
var _umb_open := 0.0
const UMB_COLORS := [Color(0.08, 0.09, 0.12), Color(0.55, 0.08, 0.1), Color(0.1, 0.22, 0.5), Color(0.12, 0.35, 0.2),
	Color(0.85, 0.65, 0.1), Color(0.45, 0.15, 0.45), Color(0.9, 0.9, 0.88)]

## Out in the rain shoppers walk under an umbrella; they fold it away when they come inside.
func _umbrella_process(delta: float) -> void:
	var want := Game.rain_now() > 0.08 and global_position.z > 6.3
	if umbrella == null:
		if not want:
			return
		umbrella = _build_umbrella()
	_umb_open = move_toward(_umb_open, 1.0 if want else 0.0, delta * 2.5)
	umbrella.visible = _umb_open > 0.02
	var canopy: Node3D = umbrella.get_node("Canopy")
	canopy.scale = Vector3(lerpf(0.12, 1.0, _umb_open), lerpf(2.2, 1.0, _umb_open), lerpf(0.12, 1.0, _umb_open))
	umbrella.position.y = lerpf(0.75, 0.98, _umb_open)

func _build_umbrella() -> Node3D:
	var u := Node3D.new()
	u.position = Vector3(0.2, 0.98, 0.1)       # held by the right hand, over the head
	u.rotation = Vector3(0.12, 0.0, 0.1)
	body_root.add_child(u)
	var col: Color = UMB_COLORS.pick_random()
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = col
	cloth.roughness = 0.45
	cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
	var metal := Mk.mat(Color(0.2, 0.2, 0.22), 0.3, 0.8)
	Mk.cyl(u, 0.007, 0.007, 1.12, metal, Vector3(0, 0.56, 0), 6)                     # shaft
	Mk.cyl(u, 0.016, 0.014, 0.12, Mk.mat(Color(0.12, 0.08, 0.05), 0.6), Vector3(0, 0.02, 0), 8)   # handle
	var canopy := Node3D.new()
	canopy.name = "Canopy"
	canopy.position = Vector3(0, 1.02, 0)
	u.add_child(canopy)
	# eight scalloped panels: a shallow dome with the cloth sagging between the ribs
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ribs := 8
	var seg := 6
	var R := 0.55
	for r in range(ribs):
		for k in range(seg * 2):
			var a0 := (r + float(k) / (seg * 2)) * TAU / ribs
			var a1 := (r + float(k + 1) / (seg * 2)) * TAU / ribs
			for ring in range(4):
				var t0 := float(ring) / 4.0
				var t1 := float(ring + 1) / 4.0
				var pts := []
				for pair in [[a0, t0], [a1, t0], [a1, t1], [a0, t1]]:
					var a: float = pair[0]
					var t: float = pair[1]
					var mid := absf(fmod(a / (TAU / ribs), 1.0) - 0.5) * 2.0     # 1 at a rib, 0 between
					var sag := (1.0 - mid) * 0.035 * t
					var rad := R * t * (1.0 - (1.0 - mid) * 0.06 * t)
					pts.append(Vector3(cos(a) * rad, 0.08 - 0.22 * t * t - sag, sin(a) * rad))
				for idx in [0, 1, 2, 0, 2, 3]:
					st.add_vertex(pts[idx])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = cloth
	canopy.add_child(mi)
	for r in range(ribs):
		var a := r * TAU / ribs
		Mk.sphere(canopy, 0.008, metal, Vector3(cos(a) * R * 0.99, 0.08 - 0.22, sin(a) * R * 0.99), Vector3.ONE, 4)
	Mk.sphere(canopy, 0.012, metal, Vector3(0, 0.1, 0), Vector3.ONE, 6)
	return u

func _process(delta: float) -> void:
	walk_process(delta)
	if state in ["to_item", "to_basket", "return_basket"]:
		_line_process(delta)
		if lined:
			if arrived and is_instance_valid(line_node):
				face(line_node.global_position)
			_umbrella_process(delta)
			return
	_umbrella_process(delta)
	match state:
		"to_basket", "return_basket":
			if arrived:
				state = "take_basket" if state == "to_basket" else "drop_basket"
				face(main.basket_rack.global_position)
				wait_t = 0.8
				reaching = true
		"take_basket", "drop_basket":
			_basket_process(delta)
		"to_pickup":
			if arrived:
				say("Hi! I'm here for my order.", 3.5)
				_next_item()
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
		"snack":
			_snack_process(delta)
		"to_queue":
			if arrived:
				state = "waiting" if queue_index == 0 else "queue"
				face(main.register.global_position)
		"queue", "waiting":
			if main.register.cust != self:
				var till = main.register.cashier
				patience -= delta * (Staff.line_nerves(till.info) if is_instance_valid(till) else 1.0)
			if patience <= 0.0:
				_abandon()
		"leave":
			if arrived:
				main.customer_left(self)
				queue_free()

func _abandon() -> void:
	_complain("I've waited forever! I'm leaving.", "Long checkout lines", 3.0)
	give_up()

## Puts everything back and walks out (no complaint): used for stragglers at closing time.
func give_up() -> void:
	main.register.leave(self)
	if not job.is_empty():
		cart.clear()                 # their order goes back on the workbench
	for c in cart:
		if c.kind == "product":
			Game.backstock[c.id] = Game.backstock.get(c.id, 0) + c.qty
		elif c.kind == "fish":
			# the bagged fish go back into the tank they came from
			var tk = c.get("tank")
			if not is_instance_valid(tk):
				tk = main.tank_for_fish(c.id, self)      # that tank was packed up meanwhile: any other that suits
			if tk != null and is_instance_valid(tk):
				for k in range(int(c.qty)):
					tk.return_fish(c.id)
	cart.clear()
	refresh_hands()
	_leave()

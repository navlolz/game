extends "res://scripts/world/walker.gd"
## Staff member. Types: cashier, aquarist, stocker.

var info: Dictionary
var type := ""
var state := "idle"
var wait_t := 0.0
var task := {}
var name_label: Label3D

func setup(p_main, p_info: Dictionary) -> void:
	main = p_main
	info = p_info
	type = info.type
	walk_speed = Staff.walk(info)
	polite = true
	if not info.has("look"):
		info.look = randi() % 1000000
	dress(type, int(info.look))
	name_label = Mk.label(self, "%s (%s)" % [info.name, Data.STAFF[type].name], 18, Vector3(0, 1.98, 0),
		Color(0.8, 1, 1), true)
	state = "idle"

## The same person looks the same every day, and on their application.
func dress(p_type: String, look: int) -> void:
	var shirt := Color(0.16, 0.48, 0.5)       # cashier: teal polo
	if p_type == "aquarist":
		shirt = Color(0.18, 0.36, 0.62)
	elif p_type == "stocker":
		shirt = Color(0.75, 0.45, 0.15)
	seed(look)
	build_person(shirt, Color(0.15, 0.15, 0.2), Color("f1c27d").lerp(Color("6b4226"), randf()),
		[Color("2c1b10"), Color("090806"), Color("6a4e3a"), Color("b07a4a")].pick_random(), true)
	randomize()

var pause_t := 0.0           # daydreaming, or picking up a box that slipped
var dream_t := randf_range(30.0, 70.0)

## The box slips out of their hands and is picked up again. Nothing breaks.
func _fumble() -> void:
	if not Staff.has(info, "butterfingers") or randf() > 0.2:
		return
	say("Oops!", 2.0, Color(1, 0.8, 0.6))
	pause_t = 2.6
	if carried != null and is_instance_valid(carried):
		var tw: Tween = carried.create_tween()
		tw.tween_property(carried, "position", Vector3(0, 0.22, -0.55), 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		tw.tween_interval(1.4)
		tw.tween_property(carried, "position", Vector3(0, 1.0, -0.38), 0.6)

func _process(delta: float) -> void:
	if Staff.has(info, "daydreamer"):
		dream_t -= delta
		if dream_t <= 0.0:
			dream_t = randf_range(45.0, 90.0)
			pause_t = maxf(pause_t, 4.0)
			say(["Hmm... where was I?", "I wonder what fish dream about...", "La la la..."].pick_random(), 3.5, Color(0.85, 0.9, 1))
	if pause_t > 0.0:
		pause_t -= delta
		walk_process(0.0)
		return
	hugging = carried != null and is_instance_valid(carried) or fish_box != null and is_instance_valid(fish_box) or not flats.is_empty()
	walk_process(delta)
	match type:
		"cashier":
			_cashier(delta)
		"aquarist":
			_aquarist(delta)
		"stocker":
			_stocker(delta)

func _cashier(_delta: float) -> void:
	# the player took over the till: make room and wait in the back until they're done
	if main.register.player_busy:
		if state != "away":
			state = "away"
			if main.register.cashier == self:
				main.register.cashier = null
				say("All yours, boss!", 2.0, Color(0.8, 1, 0.9))
			go_to(main.cashier_rest_point())
		return
	if state == "away":
		state = "idle"
	if state == "idle":
		go_to(main.register.cashier_spot())
		state = "going"
	elif state == "going" and arrived:
		state = "working"
		face(main.register.customer_spot())
		main.register.cashier = self

# ------------------------------------------------------------------ aquarist
var fish_box = null   # fish box the aquarist is carrying (stays in the box layer so saves keep it)
var resting := false  # waiting in the back room

func _aquarist(delta: float) -> void:
	if fish_box != null:
		if is_instance_valid(fish_box) and not fish_box.is_queued_for_deletion():
			fish_box.global_transform = Transform3D(global_basis, global_transform * Vector3(0, 1.0, -0.38))
		else:
			fish_box = null
	match state:
		"idle":
			wait_t -= delta
			if wait_t > 0.0:
				return
			task = main.find_tank_task(self)
			if task.is_empty():
				task = main.find_fish_box_task(self)
			if task.is_empty():
				# nothing needs doing: wait in the back room, out of the customers' way
				wait_t = 2.0
				if not resting:
					resting = true
					state = "to_back"
					go_to(main.aquarist_rest_point())
				elif not arrived:
					state = "to_back"
				return
			resting = false
			if task.kind == "fishbox":
				state = "to_fishbox"
				wait_t = 25.0
				go_to(task.box.global_position, 0.55)
				return
			state = "going"
			go_to(main.stand_at(task.tank, global_position, self))
		"to_back":
			wait_t -= delta
			if arrived:
				face(main.storage_rack_pos)
				state = "idle"
			elif wait_t <= 0.0:
				state = "idle"          # something may have come up on the way
		"going":
			if not is_instance_valid(task.tank):
				_release_task()
				return
			if arrived:
				face(task.tank.global_position)
				state = "working"
				wait_t = 3.0
				say(task.label + "...", 3.0, Color(0.7, 0.9, 1))
		"working":
			wait_t -= delta * Staff.pace(Staff.skill(info, 0))
			if wait_t <= 0.0:
				if is_instance_valid(task.tank):
					main.do_tank_task(task, info)
				_release_task()
		"to_fishbox":
			wait_t -= delta
			var b = task.box
			if not is_instance_valid(b) or b.get_parent() != main.box_root or b == main.player.held \
					or wait_t <= 0.0 or not is_instance_valid(task.tank):
				_release_task()
				return
			if arrived or global_position.distance_to(b.global_position) < 0.75:
				b.freeze = true
				b.collision_layer = 0
				b.collision_mask = 0
				fish_box = b
				say("Bringing %s to a tank" % Data.FISH[b.content.id].name, 2.0, Color(0.7, 0.9, 1))
				state = "carry_fish"
				go_to(main.stand_at(task.tank, global_position, self))
		"carry_fish":
			if fish_box == null or not is_instance_valid(task.tank):
				_drop_fish_box()
				_release_task()
				return
			if arrived:
				face(task.tank.global_position)
				state = "releasing"
				wait_t = 1.2
		"releasing":
			wait_t -= delta
			if wait_t > 0.0:
				return
			if fish_box == null or not is_instance_valid(task.tank):
				_drop_fish_box()
				_release_task()
				return
			var sp: String = fish_box.content.id
			if task.tank.can_add_fish(sp) == "" and task.tank.bioload() + float(Data.FISH[sp].size) <= task.tank.spec.cap:
				task.tank.add_fish(sp)
				fish_box.consume(1)
				wait_t = 0.6
				if fish_box.is_queued_for_deletion():
					fish_box = null
					say("All fish released", 2.0, Color(0.7, 0.9, 1))
					_release_task()
				return
			# this tank is full: try another one, or leave the box in the back
			if task.tank.has_meta("claimed") and task.tank.get_meta("claimed") == self:
				task.tank.remove_meta("claimed")
			var t2 = main.tank_for_fish(sp, self)
			if t2 != null:
				task.tank = t2
				t2.set_meta("claimed", self)
				state = "carry_fish"
				go_to(main.stand_at(t2, global_position, self))
				return
			say("No room for more %s" % Data.FISH[sp].name, 2.5, Color(1, 0.8, 0.5))
			state = "box_to_back"
			go_to(main.aquarist_rest_point())
		"box_to_back":
			if arrived or fish_box == null:
				if fish_box != null:
					fish_box.set_meta("no_room_until", Time.get_ticks_msec() + 60000)
				_drop_fish_box()
				_release_task()

## Put the carried fish box down in front of the aquarist.
func _drop_fish_box() -> void:
	if fish_box != null and is_instance_valid(fish_box):
		var p: Vector3 = global_transform * Vector3(0, 0.3, -0.5)
		fish_box.global_transform = Transform3D(global_basis, p)
		fish_box.collision_layer = 4
		fish_box.collision_mask = 1 | 4 | 16
		fish_box.freeze = false
		if fish_box.has_meta("claimed"):
			fish_box.remove_meta("claimed")
	fish_box = null

func _release_task() -> void:
	if task.has("box") and is_instance_valid(task.box) and task.box.has_meta("claimed") and task.box != fish_box:
		task.box.remove_meta("claimed")
	if task.has("tank") and is_instance_valid(task.tank):
		if task.tank.has_meta("claimed") and task.tank.get_meta("claimed") == self:
			task.tank.remove_meta("claimed")
	task = {}
	state = "idle"
	wait_t = 0.4

# ------------------------------------------------------------------ stocker
func _stocker(delta: float) -> void:
	match state:
		"idle":
			wait_t -= delta
			if wait_t > 0.0:
				return
			if _next_load():
				return
			if not flats.is_empty():
				_to_bin()
				return
			task = main.find_stock_task(self)
			if task.is_empty():
				# all stocked: wait in the back room, not in front of a shelf
				wait_t = 2.0
				if not resting:
					resting = true
					state = "to_back"
					go_to(main.stocker_rest_point(self))
				elif not arrived:
					state = "to_back"
				return
			resting = false
			if task.get("kind", "stock") == "trash":
				state = "to_flat"
				wait_t = 25.0
				go_to(task.flat.global_position, 0.55)
				return
			if task.get("kind", "stock") == "haul":
				state = "to_box"
				wait_t = 25.0
				go_to(task.box.global_position, 0.55)
				return
			state = "to_storage"
			go_to(main.storage_point)
		"to_back":
			wait_t -= delta
			if arrived:
				face(main.storage_rack_pos)
				state = "idle"
			elif wait_t <= 0.0:
				state = "idle"          # something may have come up on the way
		"to_box":
			wait_t -= delta
			if not is_instance_valid(task.box) or task.box.get_parent() != main.box_root or wait_t <= 0.0:
				_release_stock()   # the player took it, or it can't be reached
				return
			if arrived or global_position.distance_to(task.box.global_position) < 0.75:
				# pick the box up; its contents count as stored right away (safe if the game saves now)
				var b = task.box
				Game.backstock[b.content.id] = Game.backstock.get(b.content.id, 0) + int(b.content.count)
				say("Taking %s to storage" % Data.item_name(b.content.id), 2.0)
				b.freeze = true
				b.collision_layer = 0
				b.collision_mask = 0
				b.reparent(self, false)
				b.position = Vector3(0, 1.0, -0.38)
				b.rotation = Vector3.ZERO
				carried = b
				_take_second()
				state = "haul_to_storage"
				_fumble()
				go_to(main.storage_point)
		"haul_to_storage":
			if arrived:
				face(main.storage_rack_pos)
				if carried != null and is_instance_valid(carried):
					carried.queue_free()
				carried = null
				if second != null and is_instance_valid(second):
					second.queue_free()
				second = null
				main.refresh_storage_vis()
				_release_stock()
		"to_flat":
			wait_t -= delta
			if not is_instance_valid(task.flat) or wait_t <= 0.0:
				if is_instance_valid(task.flat):
					task.flat.queue_free()      # can't be reached: gone
				_release_stock()
				if not flats.is_empty():
					_to_bin()
				return
			if arrived or global_position.distance_to(task.flat.global_position) < 0.7:
				_take_flat(task.flat)
				var more = main.recycling.next_loose(global_position)
				if more != null and flats.size() < 6:
					more.set_meta("claimed", true)
					task.flat = more
					wait_t = 25.0
					go_to(more.global_position, 0.55)
				else:
					task = {}
					_to_bin()
		"unpacking":
			wait_t -= delta
			if carried != null and is_instance_valid(carried):
				carried.set_open(true)
			if wait_t <= 0.0:
				_drop_carried()
				var f := Recycling.flat_carton()
				add_child(f)
				f.position = Vector3(0, 1.0, -0.4)      # where the box was
				_take_flat(f)
				if not _next_load():
					_to_bin()
		"to_bin":
			if arrived:
				face(main.recycling.global_position)
				state = "binning"
				wait_t = 0.3
		"binning":
			wait_t -= delta
			if wait_t <= 0.0:
				wait_t = 0.22
				if flats.is_empty():
					_release_stock()
				else:
					var f = flats.pop_back()
					if is_instance_valid(f):
						main.recycling.toss(f)
		"to_storage":
			if arrived:
				state = "grab"
				wait_t = 1.5
				face(main.storage_rack_pos)
		"grab":
			wait_t -= delta * Staff.pace(Staff.skill(info, 0))
			if wait_t <= 0.0:
				var have: int = Game.backstock.get(task.pid, 0)
				task.qty = mini(have, task.qty)
				if task.qty <= 0 or not is_instance_valid(task.shelf):      # sold out, or the shelf was packed up
					_release_stock()
					return
				Game.backstock[task.pid] = have - task.qty
				if Game.backstock[task.pid] <= 0:
					Game.backstock.erase(task.pid)
				say("Got %d %s" % [task.qty, Data.item_name(task.pid)], 2.0)
				carried = main.spawn_box({"type": "product", "id": task.pid, "count": task.qty}, global_position)
				_carry(carried)
				_load_more(task.shelf)
				state = "to_shelf"
				_fumble()
				go_to(main.stand_at(task.shelf, global_position, self))
		"to_shelf":
			if not is_instance_valid(task.shelf):
				Game.backstock[task.pid] = Game.backstock.get(task.pid, 0) + task.qty
				_drop_carried()
				_release_stock()
				return
			if arrived:
				face(task.shelf.global_position)
				state = "stocking"
				wait_t = 2.0
		"stocking":
			wait_t -= delta * Staff.pace(Staff.skill(info, 0))
			if not is_instance_valid(task.shelf):        # packed up under the stocker's hands
				Game.backstock[task.pid] = Game.backstock.get(task.pid, 0) + task.qty
				_drop_carried()
				_release_stock()
				return
			if carried != null and is_instance_valid(carried) and wait_t < 1.4:
				carried.set_open(true)
			if wait_t <= 0.0:
				var sh = task.shelf
				var sl: int = task.slot
				var was: int = int(sh.sd.slots[sl].count) if sh.sd.slots[sl].pid == task.pid else 0
				sh.expect(sl, task.qty)
				var added: int = sh.add(sl, task.pid, task.qty)
				sh.unexpect(sl, task.qty - added)
				var box = carried if carried != null and is_instance_valid(carried) else null
				for k in range(added):      # out of the box, one after the other
					var top: Transform3D = box.top_item() if box != null else global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 1.05, -0.35))
					sh.fly_in(sl, task.pid, top, was + k, k * 0.09)
					if box != null:
						box.content.count = maxi(0, int(box.content.count) - 1)
						box.create_tween().tween_callback(box.show_left.bind(box.content.count)).set_delay(k * 0.09)
				var left: int = task.qty - added
				if left > 0:
					Game.backstock[task.pid] = Game.backstock.get(task.pid, 0) + left
				_release_stock()
				if box != null:
					state = "unpacking"
					wait_t = 0.45 + added * 0.09

var second = null    # a strong back takes another box along

func _take_second() -> void:
	if not Staff.has(info, "strong_back"):
		return
	for b in main.box_root.get_children():
		if b == carried or b.is_queued_for_deletion() or b.has_meta("claimed") or b.content.type != "product" or not Data.PRODUCTS.has(b.content.id) \
				or b == main.player.held or not b.content.get("delivery", false) or b.global_position.distance_to(global_position) > 2.6:
			continue
		Game.backstock[b.content.id] = Game.backstock.get(b.content.id, 0) + int(b.content.count)
		second = b
		_carry(b)
		b.position.y = 1.0 + 0.32
		return

var flats := []      # flattened cartons on the way to the bin

func _carry(b) -> void:
	b.freeze = true
	b.collision_layer = 0
	b.collision_mask = 0
	b.reparent(self, false)
	b.position = Vector3(0, 1.0, -0.38)
	b.rotation = Vector3.ZERO

## One trip, more than one shelf: a second carton on top (a third for a strong back) for the nearest other gap.
## Its goods stay in storage until its turn comes, so nothing is lost if the day ends halfway.
var more := []       # [task, box]
func _load_more(first) -> void:
	for k in range(2 if Staff.has(info, "strong_back") else 1):
		var t: Dictionary = main.next_gap(first.global_position)
		if t.is_empty():
			return
		var b = main.spawn_box({"type": "product", "id": t.pid, "count": t.qty}, global_position)
		_carry(b)
		b.position.y = 1.0 + 0.32 * (k + 1)
		more.append([t, b])

func _next_load() -> bool:
	while not more.is_empty():
		var m: Array = more.pop_front()
		var t: Dictionary = m[0]
		var have: int = int(Game.backstock.get(t.pid, 0))
		var gap := 0
		if is_instance_valid(t.shelf):
			var sl: Dictionary = t.shelf.sd.slots[t.slot]
			if sl.pid == t.pid:
				gap = Data.slot_capacity(t.pid) - int(sl.count)
		t.qty = mini(mini(int(t.qty), have), gap)
		if t.qty <= 0 or not is_instance_valid(m[1]):
			main.stock_claims.erase(t.key)
			if is_instance_valid(m[1]):
				m[1].queue_free()
			continue
		Game.backstock[t.pid] = have - int(t.qty)
		if Game.backstock[t.pid] <= 0:
			Game.backstock.erase(t.pid)
		task = t
		carried = m[1]
		carried.content.count = int(t.qty)
		carried.show_left(int(t.qty))
		create_tween().tween_property(carried, "position", Vector3(0, 1.0, -0.38), 0.3)
		for q in range(more.size()):
			if is_instance_valid(more[q][1]):
				create_tween().tween_property(more[q][1], "position", Vector3(0, 1.32 + 0.32 * q, -0.38), 0.3)
		state = "to_shelf"
		go_to(main.stand_at(t.shelf, global_position, self))
		return true
	return false

func _drop_carried() -> void:
	if carried != null and is_instance_valid(carried):
		carried.queue_free()
	carried = null

func _take_flat(f: Node3D) -> void:
	main.recycling.loose.erase(f)
	if f.get_parent() != self:
		f.reparent(self)
	flats.append(f)
	var tw := f.create_tween().set_parallel()
	tw.tween_property(f, "position", Vector3(0, (0.95 if more.is_empty() else 0.79) + flats.size() * 0.016, -0.36), 0.25)
	tw.tween_property(f, "rotation", Vector3(0, 0.1 * (flats.size() % 3 - 1), 0), 0.25)

func _to_bin() -> void:
	state = "to_bin"
	go_to(main.recycling.drop_point())

var carried = null   # box the stocker is carrying to the storage rack

func _release_stock() -> void:
	if task.has("key"):
		main.stock_claims.erase(task.key)
	if task.has("box") and is_instance_valid(task.box) and task.box.has_meta("claimed"):
		task.box.remove_meta("claimed")
	task = {}
	state = "idle"
	wait_t = 0.4

## Stock a stocker has taken off the storage rack and is carrying to a shelf: [pid, qty], or [].
func held_stock() -> Array:
	if type == "stocker" and state in ["to_shelf", "stocking"] and task.has("pid") and int(task.get("qty", 0)) > 0:
		return [task.pid, int(task.qty)]
	return []

func _exit_tree() -> void:
	# fired (or the staff were reset) mid-trip: the stock in their arms goes back on the rack
	var hs := held_stock()
	if not hs.is_empty():
		Game.backstock[hs[0]] = int(Game.backstock.get(hs[0], 0)) + hs[1]
		task.qty = 0
	# fired or the day ended while carrying fish: leave the box on the floor
	if fish_box != null and is_instance_valid(fish_box) and not fish_box.is_queued_for_deletion():
		_drop_fish_box()

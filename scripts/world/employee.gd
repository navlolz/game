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
	walk_speed = 1.9
	var shirt := Color(0.16, 0.48, 0.5)       # cashier: teal polo
	if type == "aquarist":
		shirt = Color(0.18, 0.36, 0.62)
	elif type == "stocker":
		shirt = Color(0.75, 0.45, 0.15)
	build_person(shirt, Color(0.15, 0.15, 0.2), Color("f1c27d").lerp(Color("6b4226"), randf()),
		[Color("2c1b10"), Color("090806"), Color("6a4e3a"), Color("b07a4a")].pick_random(), true)
	name_label = Mk.label(self, "%s (%s)" % [info.name, Data.STAFF[type].name], 18, Vector3(0, 1.98, 0),
		Color(0.8, 1, 1), true)
	state = "idle"

func _process(delta: float) -> void:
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
				return
			resting = false
			if task.kind == "fishbox":
				state = "to_fishbox"
				wait_t = 25.0
				go_to(task.box.global_position)
				return
			state = "going"
			go_to(task.tank.approach_point())
		"to_back":
			if arrived:
				face(main.storage_rack_pos)
				state = "idle"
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
			wait_t -= delta
			if wait_t <= 0.0:
				if is_instance_valid(task.tank):
					main.do_tank_task(task)
				_release_task()
		"to_fishbox":
			wait_t -= delta
			var b = task.box
			if not is_instance_valid(b) or b.get_parent() != main.box_root or b == main.player.held \
					or wait_t <= 0.0 or not is_instance_valid(task.tank):
				_release_task()
				return
			if arrived or global_position.distance_to(b.global_position) < 1.0:
				b.freeze = true
				b.collision_layer = 0
				b.collision_mask = 0
				fish_box = b
				say("Bringing %s to a tank" % Data.FISH[b.content.id].name, 2.0, Color(0.7, 0.9, 1))
				state = "carry_fish"
				go_to(task.tank.approach_point())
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
				go_to(t2.approach_point())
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
	wait_t = 1.0

# ------------------------------------------------------------------ stocker
func _stocker(delta: float) -> void:
	match state:
		"idle":
			wait_t -= delta
			if wait_t > 0.0:
				return
			task = main.find_stock_task(self)
			if task.is_empty():
				# all stocked: wait in the back room, not in front of a shelf
				wait_t = 2.0
				if not resting:
					resting = true
					state = "to_back"
					go_to(main.stocker_rest_point(self))
				return
			resting = false
			if task.get("kind", "stock") == "haul":
				state = "to_box"
				wait_t = 25.0
				go_to(task.box.global_position)
				return
			state = "to_storage"
			go_to(main.storage_point)
		"to_back":
			if arrived:
				face(main.storage_rack_pos)
				state = "idle"
		"to_box":
			wait_t -= delta
			if not is_instance_valid(task.box) or task.box.get_parent() != main.box_root or wait_t <= 0.0:
				_release_stock()   # the player took it, or it can't be reached
				return
			if arrived or global_position.distance_to(task.box.global_position) < 1.0:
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
				state = "haul_to_storage"
				go_to(main.storage_point)
		"haul_to_storage":
			if arrived:
				face(main.storage_rack_pos)
				if carried != null and is_instance_valid(carried):
					carried.queue_free()
				carried = null
				main.refresh_storage_vis()
				_release_stock()
		"to_storage":
			if arrived:
				state = "grab"
				wait_t = 1.5
				face(main.storage_rack_pos)
		"grab":
			wait_t -= delta
			if wait_t <= 0.0:
				var have: int = Game.backstock.get(task.pid, 0)
				task.qty = mini(have, task.qty)
				if task.qty <= 0:
					_release_stock()
					return
				Game.backstock[task.pid] = have - task.qty
				if Game.backstock[task.pid] <= 0:
					Game.backstock.erase(task.pid)
				say("Got %d %s" % [task.qty, Data.item_name(task.pid)], 2.0)
				state = "to_shelf"
				go_to(task.shelf.approach_point())
		"to_shelf":
			if not is_instance_valid(task.shelf):
				Game.backstock[task.pid] = Game.backstock.get(task.pid, 0) + task.qty
				_release_stock()
				return
			if arrived:
				face(task.shelf.global_position)
				state = "stocking"
				wait_t = 2.0
		"stocking":
			wait_t -= delta
			if wait_t <= 0.0:
				var sh = task.shelf
				var sl: int = task.slot
				var was: int = int(sh.sd.slots[sl].count) if sh.sd.slots[sl].pid == task.pid else 0
				sh.expect(sl, task.qty)
				var added: int = sh.add(sl, task.pid, task.qty)
				sh.unexpect(sl, task.qty - added)
				for k in range(added):      # out of their hands, one after the other
					sh.fly_in(sl, task.pid, global_transform * Transform3D(Basis.IDENTITY, Vector3(0, 1.05, -0.35)), was + k, k * 0.09)
				var left: int = task.qty - added
				if left > 0:
					Game.backstock[task.pid] = Game.backstock.get(task.pid, 0) + left
				_release_stock()

var carried = null   # box the stocker is carrying to the storage rack

func _release_stock() -> void:
	if task.has("key"):
		main.stock_claims.erase(task.key)
	if task.has("box") and is_instance_valid(task.box) and task.box.has_meta("claimed"):
		task.box.remove_meta("claimed")
	task = {}
	state = "idle"
	wait_t = 1.0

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

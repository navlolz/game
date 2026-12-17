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
	if state == "idle":
		go_to(main.register.cashier_spot())
		state = "going"
	elif state == "going" and arrived:
		state = "working"
		face(main.register.customer_spot())
		main.register.cashier = self

# ------------------------------------------------------------------ aquarist
func _aquarist(delta: float) -> void:
	match state:
		"idle":
			wait_t -= delta
			if wait_t > 0.0:
				return
			task = main.find_tank_task(self)
			if task.is_empty():
				# nothing needs doing: walk over and check on a tank instead of standing still
				wait_t = 3.0
				if not main.tanks.is_empty() and randf() < 0.6:
					var t = main.tanks.pick_random()
					task = {"tank": t, "kind": "check", "label": "Checking the water"}
					state = "going"
					go_to(t.approach_point())
				return
			state = "going"
			go_to(task.tank.approach_point())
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
				if is_instance_valid(task.tank) and task.kind != "check":
					main.do_tank_task(task)
				_release_task()
				if task.is_empty():
					wait_t = randf_range(2.0, 5.0)

func _release_task() -> void:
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
				wait_t = 4.0
				return
			if task.get("kind", "stock") == "haul":
				state = "to_box"
				wait_t = 25.0
				go_to(task.box.global_position)
				return
			state = "to_storage"
			go_to(main.storage_point)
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
				var added: int = task.shelf.add(task.slot, task.pid, task.qty)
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

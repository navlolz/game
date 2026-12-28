extends Node
## A player who does random things: uses everything in the store, presses every kind of button, hires, fires,
## builds, sleeps, saves and reloads. After every step the store must still make sense.
## SEED=n, SECS=real seconds to run, STAGE=0..3 expansions to start with.
var main
var bad := {}
var steps := 0
var presses := 0
var reloads := 0
var uses := {}
var rng := RandomNumberGenerator.new()
const SKIP := ["quit", "exit", "load a save", "load save", "import", "export", "download", "save file", "reset", "new game", "delete", "fullscreen", "main menu", "erase"]

func _env(n: String, d: int) -> int:
	return int(OS.get_environment(n)) if OS.get_environment(n) != "" else d

func _problem(k: String, detail := "") -> void:
	if not bad.has(k):
		print("PROBLEM (step %d, day %d %s): %s %s" % [steps, Game.day, Game.fmt_time(Game.minutes), k, detail])
	bad[k] = int(bad.get(k, 0)) + 1

func _load_world(new_game: bool) -> void:
	if main:
		main.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(not new_game)
	var n := 0
	while not main.world_ready:
		await get_tree().process_frame
		n += 1
		if n > 5000:
			_problem("world never finished loading")
			return

func _ready() -> void:
	rng.seed = _env("SEED", 1)
	seed(rng.seed)
	await _load_world(true)
	var stage := _env("STAGE", 0)
	Game.money = 20000.0
	if stage > 0:
		Game.expansion = stage
		Game.xp = 200000.0
		for l in Data.LICENSES:
			Game.licenses[l] = true
		main._build_shell()
		main.rebake_nav()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < _env("SECS", 45) * 1000:
		if rng.randf() < 0.2:
			main.jobs.next_ask = 0.0
		await _step()
		_audit()
		steps += 1
	print("%d steps, %d buttons, %d reloads, day %d, money %.0f, fixtures %d, used %s" % [steps, presses, reloads, Game.day, Game.money, Game.fixtures.size(), uses])
	print("orphans %d nodes %d" % [Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), Performance.get_monitor(Performance.OBJECT_NODE_COUNT)])
	print("MONKEY OK" if bad.is_empty() else "MONKEY FAIL %s" % bad)
	get_tree().quit(0 if bad.is_empty() else 1)

func _frames(n: int) -> void:
	for i in range(n):
		await get_tree().physics_frame

func _use(kind: String) -> void:
	uses[kind] = int(uses.get(kind, 0)) + 1

func _step() -> void:
	var r := rng.randf()
	if main.hud.report_open:
		_use("sleep")
		await _press_something(main.hud, "Go home")
		await _frames(3)
		return
	if await _hands_on():
		return
	if main.hud.current_panel != null and is_instance_valid(main.hud.current_panel):
		for i in range(rng.randi_range(1, 5)):
			await _press_something(main.hud.current_panel)
			if main.hud.report_open:
				return
		if rng.randf() < 0.5:
			main.hud.close_panel()
		return
	if r < 0.5:
		await _interact()
	elif r < 0.56:
		_use("computer")
		main.hud.open_computer()
	elif r < 0.6:
		_use("phone")
		main.hud.open_phone()
	elif r < 0.62:
		_use("jobs")
		if Game.jobs.size() < 5:
			if rng.randf() < 0.5:
				main.jobs.new_special()
			else:
				main.jobs.new_setup()
		var j: Dictionary = Game.jobs[rng.randi() % Game.jobs.size()]
		if rng.randf() < 0.6:
			for i in range(6):
				if j.kind == "setup" and j.state == "open":
					var o: Array = JobData.options(i)
					var id: String = o[rng.randi() % o.size()]
					Game.backstock[id] = int(Game.backstock.get(id, 0)) + 1
					main.jobs.place(j, i, id)
				elif j.kind == "special" and j.type == "product":
					Game.backstock[j.id] = int(Game.backstock.get(j.id, 0)) + 1
		main.job_bench.open()
	elif r < 0.625 and main.jobs.asker != null:
		_use("advice")
		main.hud.open_advice()
	elif r < 0.63:
		main.player.drop()
	elif r < 0.66 and not main.tanks.is_empty():
		var t = main.tanks[rng.randi() % main.tanks.size()]
		main.hud.open_tank(t)
	elif r < 0.68:
		_use("order")
		var items := []
		for i in range(rng.randi_range(1, 6)):
			var ty: String = ["product", "fish", "fixture"][rng.randi() % 3]
			var src: Dictionary = {"product": Data.PRODUCTS, "fish": Data.FISH, "fixture": Data.FIXTURES}[ty]
			items.append({"type": ty, "id": src.keys()[rng.randi() % src.size()], "count": rng.randi_range(1, 2)})
		Game.place_order(items)
	elif r < 0.7:
		var st: String = Data.STAFF.keys()[rng.randi() % 3]
		if rng.randf() < 0.7:
			Game.hire(st)
		elif not Game.employees.is_empty():
			_use("fire")
			Game.fire(rng.randi() % Game.employees.size())
	elif r < 0.71 and not Game.closing:
		Game.set_open(not Game.store_open)
	elif r < 0.715 and not Game.closing:
		Game.minutes = maxf(Game.minutes, 23 * 60.0)
	elif r < 0.725:
		reloads += 1
		var before := _worth()
		main.save_now(true)
		var mid := _worth()
		if before != mid:
			_problem("saving changed the store", "%s -> %s" % [before, mid])
		main.hud.close_panel()
		await _load_world(false)
		var after := _worth()
		if absf(before.money - after.money) > 0.02 or before.fish != after.fish or before.fixtures != after.fixtures or before.orders != after.orders:
			_problem("reload lost something", "%s -> %s" % [before, after])
		if before.stock != after.stock:
			_problem("reload changed stock", "%s -> %s" % [before, after])
	else:
		if Game.money < 3000.0:
			Game.money += 5000.0
		await _frames(rng.randi_range(5, 90))

func _worth() -> Dictionary:
	var stock := 0
	for k in Game.backstock:
		stock += int(Game.backstock[k])
	for s in main.shelves:
		for sl in s.sd.slots:
			stock += int(sl.count)
	for j in Game.jobs:
		for id in j.get("parts", []):
			stock += 1 if id != "" else 0
	for b in main.box_root.get_children():
		if not b.is_queued_for_deletion() and b.content.type == "product":
			stock += int(b.content.count)
	if main.player.held != null and is_instance_valid(main.player.held) and main.player.held.content.type == "product":
		stock += int(main.player.held.content.count)
	for e in main.staff_nodes:
		if is_instance_valid(e) and not e.held_stock().is_empty():
			stock += int(e.held_stock()[1])
	for c in main.customers:
		if is_instance_valid(c) and c.hands_mode != "paid" and c.job.is_empty():
			for it in c.cart:
				if it.kind == "product":
					stock += int(it.qty)
	var fish := 0
	for f in Game.fixtures:
		if f.has("tank"):
			fish += f.tank.fish.size()
	var orders: int = Game.pending_orders.size() + (0 if main.truck_order.is_empty() or Game.pending_orders.has(main.truck_order) else 1)
	for c in main.customers:
		if is_instance_valid(c) and c.hands_mode != "paid" and c.job.is_empty():
			for it in c.cart:
				if it.kind == "fish":
					fish += int(it.qty)
	return {"money": Game.money, "stock": stock, "fish": fish, "fixtures": Game.fixtures.size(), "orders": orders}

func _buttons(n: Node, out: Array) -> void:
	for c in n.get_children():
		if c is CanvasItem and not c.visible:
			continue
		if c is BaseButton and not c.disabled and c.is_visible_in_tree():
			out.append(c)
		_buttons(c, out)

func _press_something(root: Node, want := "") -> void:
	var bs := []
	if root == null or not is_instance_valid(root):
		return
	_buttons(root, bs)
	bs = bs.filter(func(b):
		var t: String = (b.text if "text" in b else "").to_lower() + " " + b.tooltip_text.to_lower()
		if want != "":
			return want.to_lower() in t
		for s in SKIP:
			if s in t:
				return false
		return true)
	if bs.is_empty():
		if want == "":
			main.hud.close_panel()
		else:
			_problem("no '%s' button" % want)
		return
	var b = bs[rng.randi() % bs.size()]
	presses += 1
	if b is OptionButton:
		if b.item_count > 0:
			b.select(rng.randi() % b.item_count)
			b.item_selected.emit(b.selected)
	elif b.toggle_mode:
		b.button_pressed = not b.button_pressed
	else:
		b.pressed.emit()
	await get_tree().process_frame

func _interact() -> void:
	var opts := []
	opts.append_array(main.shelves)
	opts.append_array(main.tanks)
	for b in main.box_root.get_children():
		if not b.is_queued_for_deletion():
			opts.append(b)
	for sb in main.find_children("*", "CollisionObject3D", true, false):
		if sb.has_meta("interact") and not opts.has(sb.get_meta("interact")):
			opts.append(sb.get_meta("interact"))
	var o = opts[rng.randi() % opts.size()]
	if not is_instance_valid(o):
		return
	if main.player.enabled and main.mover.can_move(o) and main.player.held == null and rng.randf() < 0.35:
		main.mover.start_move(o)
	if main.mover.active and main.player.enabled:
		_use("move")
		main.player.global_position = Vector3(rng.randf_range(-7.0, main.right_x() - 1.0), 0.05, rng.randf_range(-4.5, 4.5))
		main.player.rotation.y = rng.randf() * TAU
		main.player.pitch = rng.randf_range(-0.9, -0.2)
		main.player.cam.rotation.x = main.player.pitch
		for k in range(rng.randi_range(0, 5)):
			if rng.randf() < 0.5:
				main.mover.turn(PI / 12.0)
			else:
				main.mover.nudge(Vector2(rng.randi_range(-1, 1), rng.randi_range(-1, 1)))
		await _frames(rng.randi_range(2, 40))
		if rng.randf() < 0.1:
			return               # leaves it hanging and does something else
		if rng.randf() < 0.75:
			main.player._use("interact")
			if not main.mover.active:
				_use("placed")
		else:
			main.player.drop()
		return
	var hit: Vector3 = o.global_position + Vector3(rng.randf_range(-0.8, 0.8), rng.randf_range(0.1, 1.9), rng.randf_range(-0.4, 0.4))
	main.player.look_target = o
	main.player.look_hit = hit
	if main.player.enabled:
		o.get_prompt(main.player, hit)
		var act: String = ["interact", "interact", "secondary", "pack"][rng.randi() % 4]
		if act == "pack" and rng.randf() < 0.7:
			act = "interact"
		_use(o.get_script().resource_path.get_file().get_basename() + ":" + act)
		o.interact(main.player, act, hit)
	await _frames(rng.randi_range(1, 12))

## At the till or in a mini-game: play a little, then leave with Esc. True if there was one.
func _hands_on() -> bool:
	if main.hud.photo_mode:
		_use("photo")
		if rng.randf() < 0.5:
			main.hud._snap_photo()
			await _frames(8)
		if main.hud.photo_mode:
			_key(KEY_ESCAPE)
			await _frames(3)
		if main.hud.photo_mode:
			_problem("Esc doesn't leave the camera")
		return true
	if main.register.player_busy:
		_use("till")
		for i in range(rng.randi_range(3, 40)):
			if not main.register.player_busy:
				break
			var ar: Array = main.register.find_children("*", "Area3D", true, false).filter(func(a): return a.has_meta("act") and a.input_ray_pickable)
			if rng.randf() < 0.4 and main.register.cust != null:
				main.register._cashier_step()
			elif not ar.is_empty():
				ar[rng.randi() % ar.size()].get_meta("act").call()
			await _frames(6)
		_key(KEY_ESCAPE)
		await _frames(4)
		if main.register.player_busy and not main.hud.report_open:
			_problem("Esc doesn't leave the register")
			main.hud.close_panel()
		return true
	for g in ["siphon_game", "feed_game", "scrub_game"]:
		if main.get(g) != null and is_instance_valid(main.get(g)) and not main.get(g).is_queued_for_deletion() and not main.get(g).finished:
			_use(g)
			await _frames(rng.randi_range(5, 60))
			_key(KEY_ESCAPE)
			await _frames(200)
			if main.hud.current_panel != null and main.hud.current_panel.has_meta("minigame"):
				_problem("Esc doesn't leave " + g)
			return true
	return false

func _key(k: int) -> void:
	for p in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = p
		get_viewport().push_input(e)

func _audit() -> void:
	if not is_finite(Game.money):
		_problem("money is not a number")
	if Game.reputation < 0.0 or Game.reputation > 100.0:
		_problem("reputation out of range")
	for k in Game.backstock:
		if int(Game.backstock[k]) < 0:
			_problem("negative storage", k)
		if not Data.PRODUCTS.has(k):
			_problem("unknown thing in storage", k)
	if main.shelves.size() + main.tanks.size() + main.vendors.size() != Game.fixtures.size():
		_problem("furniture list out of step")
	for i in range(Game.fixtures.size()):
		for j in range(i):
			var fa: Dictionary = Game.fixtures[i]
			var fb: Dictionary = Game.fixtures[j]
			if Vector2(float(fa.x) - float(fb.x), float(fa.z) - float(fb.z)).length() < 0.4:
				_problem("two fixtures in one spot", "%s %s" % [fa.type, fb.type])
	for s in main.shelves:
		for sl in s.sd.slots:
			if int(sl.count) < 0 or int(sl.count) > maxi(Data.slot_capacity(sl.pid), 0):
				_problem("bad shelf count", str(sl))
	for t in main.tanks:
		if t.fish_nodes.size() != t.td.fish.size():
			_problem("fish shown and fish owned differ", "%d vs %d" % [t.fish_nodes.size(), t.td.fish.size()])
		if not is_finite(t.td.dirt) or t.td.dirt < 0.0 or t.td.dirt > 100.01 or t.td.algae < 0.0 or t.td.algae > 100.01:
			_problem("tank dirt out of range", "%s %s" % [t.td.dirt, t.td.algae])
		for f in t.fish_nodes:
			if is_instance_valid(f) and (not f.position.is_finite() or absf(f.position.x) > t.W * 0.5 + 0.03 or absf(f.position.z) > t.D * 0.5 + 0.03 or f.position.y < -0.05 or f.position.y > t.water_h + 0.08):
				_problem("fish outside its tank", "%s %s in %s" % [f.fd.sp if "fd" in f else "?", f.position, Vector3(t.W, t.water_h, t.D)])
	for b in main.box_root.get_children():
		if b.is_queued_for_deletion() or b.freeze:
			continue
		var p: Vector3 = b.global_position
		if p.y < -0.3:
			_problem("box fell through the floor", "%s %s" % [b.content.id, p])
		if int(b.content.count) <= 0:
			_problem("empty box left over", b.content.id)
	for c in main.customers:
		if not is_instance_valid(c):
			continue
		if not c.global_position.is_finite():
			_problem("shopper position broken")
	if main.customers.size() > main.crowd_limit() + 1:
		_problem("too many shoppers")
	if main.hud.current_panel == null and not main.register.player_busy and not main.player.enabled and not main.hud.report_open:
		_problem("player frozen with nothing open")

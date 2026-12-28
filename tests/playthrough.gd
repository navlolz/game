extends Node
## Plays the game from day 1 with the starting money and no favours: walks with the movement keys, looks at things
## and uses them, waits for the truck, carries every box, serves at the till item by item, and looks after tanks that
## really get dirty, hungry and sick. Orders cost what they cost. Reports each day, and where the time went.
## Run: godot --headless --fixed-fps 30 --path . res://tests/playthrough.tscn   (DAYS=n, SEED=n, LOAD=1 to go on from the save)
var main
var p
var days := int(OS.get_environment("DAYS")) if OS.get_environment("DAYS") != "" else 3
var spent := {}            # what the player was doing -> seconds
var doing := "idle"
var trouble := {}
var bought := []
var next_pc := 0.0
var no_room := {}          # boxes nothing can be done with right now -> game minute to try again
var done_all := 0
var walked := 0.0
var last_pos := Vector3.ZERO
var deaths := 0

func _ready() -> void:
	seed(int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 1)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(OS.get_environment("LOAD") == "1", 1)
	while not main.world_ready:
		await get_tree().process_frame
	p = main.player
	if OS.get_environment("NOJOBS") == "1":
		main.jobs.next_ask = 1e9
		main.jobs.set_process(false)
		Game.new_day.connect(func(_d): Game.jobs.clear())
	last_pos = p.global_position
	Game.notify.connect(func(t, _c = null):
		if "died" in t or "wedged" in t or "LOCKED" in t or "POWER" in t or "SHUT" in t:
			fuss(t.left(60)))
	play()

func _process(d: float) -> void:
	if p == null:
		return
	spent[doing] = float(spent.get(doing, 0.0)) + d
	walked += Vector2(p.global_position.x - last_pos.x, p.global_position.z - last_pos.z).length()
	last_pos = p.global_position

func fuss(t: String) -> void:
	if OS.get_environment("TRACE") == "1":
		print("TRACE %s %s | at %s looking at %s, held %s" % [Game.fmt_time(Game.minutes), t, p.global_position.snapped(Vector3.ONE * 0.01), p.look_target, p.held])
	trouble[t] = int(trouble.get(t, 0)) + 1

func wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

# ------------------------------------------------------------------ hands and feet
func aim(at: Vector3) -> void:
	var to: Vector3 = at - p.cam.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	p.pitch = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.4, 1.4)
	p.cam.rotation.x = p.pitch
	await get_tree().physics_frame
	await get_tree().physics_frame
	await get_tree().physics_frame

func walk(to: Vector3, near := 0.3) -> bool:
	var tries := 0
	while tries < 4:
		tries += 1
		var path := NavigationServer3D.map_get_path(main.nav_map, p.global_position, to, true)
		for k in range(10):
			if path.is_empty():
				await wait(0.1)
				path = NavigationServer3D.map_get_path(main.nav_map, p.global_position, to, true)
		if path.is_empty():
			path = PackedVector3Array([to])
		elif Vector2(path[-1].x - to.x, path[-1].z - to.z).length() > 0.05:
			path.append(to)
		path = around_truck(path)
		var i := 0
		var still := 0.0
		var was: Vector3 = p.global_position
		Input.action_press("move_forward")
		Input.action_press("sprint")
		while i < path.size():
			var d: Vector3 = path[i] - p.global_position
			d.y = 0.0
			if near > 1.0 and i >= path.size() - 2 and Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() < near:
				i = path.size()
				break
			if d.length() < (near if i == path.size() - 1 else 0.22):
				i += 1
				continue
			p.rotation.y = atan2(-d.x, -d.z)
			if d.length() < 0.6:
				Input.action_release("sprint")
			else:
				Input.action_press("sprint")
			await get_tree().physics_frame
			var moved: Vector3 = p.global_position - was
			was = p.global_position
			still = still + 1.0 / 60.0 if Vector2(moved.x, moved.z).length() < 0.01 else 0.0
			if still > 0.7:
				break
		Input.action_release("move_forward")
		Input.action_release("sprint")
		if i >= path.size():
			return true
		if OS.get_environment("TRACE") == "1":
			var hits := []
			for k in range(p.get_slide_collision_count()):
				var c = p.get_slide_collision(k).get_collider()
				hits.append("%s/%s" % [c.get_parent().name, c.global_position.snapped(Vector3.ONE * 0.1)] if c != null else "?")
			print("TRACE %s stuck at %s going to %s, step %d/%d %s, enabled %s panel %s, against %s" % [Game.fmt_time(Game.minutes), p.global_position.snapped(Vector3.ONE * 0.01), to.snapped(Vector3.ONE * 0.01), i, path.size(), path[i].snapped(Vector3.ONE * 0.01), p.enabled, main.hud.current_panel, hits])
		if Vector2(to.x - p.global_position.x, to.z - p.global_position.z).length() < 1.1:
			return true      # close enough to reach it
		# step aside and try again
		p.rotation.y += [1.9, -1.9, PI, 0.9][tries - 1]
		Input.action_press("move_forward")
		await wait(0.45)
		Input.action_release("move_forward")
	fuss("could not walk to %s" % str(to.snapped(Vector3.ONE * 0.5)))
	return false

## The hand truck stands on the floor: anybody would walk round it.
func around_truck(path: PackedVector3Array) -> PackedVector3Array:
	var c: Vector3 = main.hand_truck.global_position
	var out := PackedVector3Array()
	var from: Vector3 = p.global_position
	for q in path:
		var a := Vector2(from.x, from.z)
		var b := Vector2(q.x, q.z)
		var m := Vector2(c.x, c.z)
		var n := Geometry2D.get_closest_point_to_segment(m, a, b)
		if n.distance_to(m) < 0.85 and a.distance_to(b) > 0.2:
			var best := Vector3.INF
			for k in range(12):
				var w := c + Vector3(cos(k * TAU / 12.0), 0, sin(k * TAU / 12.0)) * 1.05
				var on := NavigationServer3D.map_get_closest_point(main.nav_map, w)
				if Vector2(on.x - w.x, on.z - w.z).length() < 0.1 and Vector2(w.x, w.z).distance_to(n) < Vector2(best.x, best.z).distance_to(n):
					best = w
			if best != Vector3.INF:
				out.append(best)
		out.append(q)
		from = q
	return out

func use(node, points: Array, action := "interact", ok := Callable()) -> bool:
	for at in points:
		await aim(at)
		if p.look_target == node and (not ok.is_valid() or ok.call()):
			p._use(action)
			await wait(0.12)
			return true
	return false

func button(root: Node, text: String) -> bool:
	for b in root.find_children("*", "Button", true, false):
		if (text in b.text or text == b.name) and b.is_visible_in_tree() and not b.disabled:
			await wait(0.45)      # find it, move the mouse, click
			if is_instance_valid(b):
				b.pressed.emit()
				await wait(0.1)
				return true
	return false

# ------------------------------------------------------------------ the day
func play() -> void:
	while true:
		if main.hud.report_open:
			await night()
			continue
		if Game.closing:
			doing = "closing"
			if waiting() and not main.register.cashier:
				await serve()
			await wait(0.3)
			continue
		await turn()

func waiting() -> bool:
	return main.register.front_waiting() != null or main.register.cust != null

func turn() -> void:
	if Game.minutes >= 20 * 60 and Game.store_open and main.customers.size() < 3 or Game.minutes >= 22 * 60:
		await sign_door()
		return
	if main.jobs.asker != null and is_instance_valid(main.jobs.asker) and p.held == null:
		await advise()
		return
	if p.held != null:
		await place_held()
		return
	if waiting() and main.register.cashier == null and Game.staff_count("cashier") == 0:
		await serve()
		return
	if not Game.store_open and Game.minutes >= 8 * 60 and Game.minutes < 20 * 60 and (Game.day > 1 or main.tanks[0].td.fish.size() > 0):
		await sign_door()
		return
	if Game.minutes >= next_pc:
		await computer()
		return
	var t = worst_tank()
	if t != null:
		await care(t)
		return
	var b = next_box()
	if b != null:
		await fetch(b)
		return
	if await job_board():
		return
	if await restock_from_storage():
		return
	doing = "idle"
	if OS.get_environment("TRACE") == "1" and int(Game.minutes) % 60 < 1:
		print("TRACE %s idle: boxes %s orders %s truck %s storage %s" % [Game.fmt_time(Game.minutes), main.box_root.get_children().map(func(b): return b.content), Game.pending_orders, main.truck_order, Game.backstock])
	await wait(0.5)

func sign_door() -> void:
	doing = "door"
	var was: bool = Game.store_open
	await walk(Vector3(1.75, 0, 4.7))
	for y in [1.45, 1.4, 1.5, 1.35, 1.55]:
		await aim(Vector3(1.75, y, 5.92))
		if p.look_target != null and p.prompt_text().contains("sign") or p.prompt_text().contains("Close for the night"):
			p._use("interact")
			break
	await wait(0.2)
	if Game.store_open == was and not Game.closing:
		fuss("could not flip the sign: %s" % p.prompt_text())

# ------------------------------------------------------------------ till
func serve() -> void:
	doing = "till"
	var r = main.register
	await walk(r.cashier_spot())
	if not await use(r, [r.global_position + Vector3(0, 0.9, 0), r.global_position + Vector3(0, 0.6, 0), r.global_position + Vector3(0.1, 1.0, 0.4), r.global_position + Vector3(0.1, 1.0, -0.4)]):
		fuss("could not reach the register")
		return
	var quiet := 0.0
	while quiet < 3.0 and not main.hud.report_open and r.player_busy:
		if r.cust == null:
			quiet += 0.25
			await wait(0.25)
			continue
		quiet = 0.0
		match r.phase:
			"scan":
				for i in range(r.units.size()):
					if r.phase == "scan" and i < r.units.size() and not r.units[i].scanned:
						r.scan_unit(i)
						await wait(0.5)
			"pay_cash":
				await wait(0.6)
				r.take_cash()
				await wait(0.6)
			"change":
				var left := snappedf(r.change_due() - r.change_counted(), 0.01)
				if left < 0.005:
					await wait(0.4)
					r.give_change()
				else:
					for v in [20.0, 10.0, 5.0, 1.0, 0.25, 0.1, 0.05, 0.01]:
						if left >= v - 0.001:
							r.add_change(v)
							break
					await wait(0.4)
			"pay_card":
				await wait(0.6)
				r.take_card()
				await wait(0.5)
			"card":
				for ch in str(int(round(r.cust.total() * 100.0))):
					r.key_press(ch)
					await wait(0.25)
				r.key_press("OK")
				await wait(0.5)
			_:
				await wait(0.2)
		await wait(0.05)
	if r.player_busy:
		main.hud.close_panel()
	await wait(0.2)

# ------------------------------------------------------------------ boxes
func next_box():
	var best = null
	for b in main.box_root.get_children():
		if b.is_queued_for_deletion() or b.has_meta("claimed") or no_room.get(b.get_instance_id(), 0.0) > Game.minutes + Game.day * 1440:
			continue
		if Game.staff_count("stocker") > 0 and b.content.type == "product" and Data.PRODUCTS[b.content.id].cat != "Snacks" and main.box_root.get_child_count() < 9:
			continue      # that's their job
		if Game.staff_count("aquarist") > 0 and b.content.type == "fish" and Game.minutes < 600:
			continue
		var d: float = p.global_position.distance_to(b.global_position)
		if b.content.type == "fish":
			d -= 30.0      # living things first
		if best == null or d < p.global_position.distance_to(best.global_position) - (30.0 if best.content.type == "fish" else 0.0):
			best = b
	return best

func fetch(b) -> void:
	doing = "carrying"
	var at: Vector3 = b.global_position
	var side: Vector3 = (p.global_position - at)
	side.y = 0.0
	await walk(at + side.normalized() * 0.9 if side.length() > 0.9 else p.global_position)
	if not is_instance_valid(b) or b.is_queued_for_deletion():
		return
	at = b.global_position
	for q in [Vector3.ZERO, Vector3(0, 0.15, 0), Vector3(0.1, 0.1, 0), Vector3(-0.1, 0.1, 0)]:
		await aim(at + q)
		if p.look_target != null and is_instance_valid(p.look_target) and p.look_target.get_parent() == main.box_root:
			p._use("interact")
			await wait(0.15)
			break
	if p.held == null:
		no_room[b.get_instance_id()] = Game.minutes + Game.day * 1440 + 20
		fuss("could not pick up a box of %s" % b.content.id)

func give_up_box(why: String) -> void:
	if why != "":
		fuss(why)
	if p.held != null:
		no_room[p.held.get_instance_id()] = Game.minutes + Game.day * 1440 + 60
		p.drop()
		await wait(0.2)

func place_held() -> void:
	doing = "carrying"
	var c: Dictionary = p.held.content
	match c.type:
		"fish":
			var t = tank_for(c.id)
			if t == null:
				await walk(Vector3(2.0, 0, -9.0))
				await give_up_box("no tank with room for %s" % c.id)
				return
			await walk(t.approach_point())
			if not await use(t, tank_points(t), "secondary"):
				await give_up_box("could not use the tank with a fish box")
		"fixture":
			var sl := free_slot(c.id)
			if sl.is_empty():
				await give_up_box("no free spot for a %s" % c.id)
				return
			var front: Vector3 = sl.pos + Basis(Vector3.UP, sl.rot) * Vector3(0, 0, 1.4)
			await walk(front)
			for z in [0.0, 0.12, -0.12]:
				await aim(sl.pos + Vector3(0, 0, z))
				await wait(0.4)
				if main.mover.ok:
					p._use("interact")
					await wait(0.3)
					break
			if p.held != null:
				await give_up_box("could not build a %s at %s" % [c.id, sl.id])
		"product":
			await place_product(c)

func place_product(c: Dictionary) -> void:
	var pr: Dictionary = Data.PRODUCTS[c.id]
	if Game.day == 1 and (pr.has("plant") or pr.has("decor")) and main.tanks[0].td.plants.size() + main.tanks[0].td.decor.size() < 14 and not Game.stats.has("shown_" + c.id):
		Game.stats["shown_" + c.id] = 1
		var t = main.tanks[0]
		await walk(t.approach_point())
		await use(t, tank_points(t))
		return
	var spot := shelf_spot(c.id)
	if spot.is_empty():
		var rack: Vector3 = main.storage_rack_pos
		await walk(main.storage_point)
		for q in [Vector3(0, 1.2, 0), Vector3(0, 0.8, 0), Vector3(0.4, 1.0, 0)]:
			await aim(rack + q)
			if p.look_target != null and p.look_target.has_meta("storage_rack"):
				p._use("interact")
				await wait(0.15)
				return
		await give_up_box("could not reach the storage rack")
		return
	var sh = spot[0]
	var i: int = spot[1]
	await walk(sh.approach_point())
	if not await use(sh, slot_points(sh, i), "interact", func(): return sh.slot_at(p.look_hit) == i):
		await give_up_box("could not reach slot %d of a %s" % [i, sh.fdata.type])
		return
	Input.action_press("interact")
	var was := -1
	while p.held != null and int(sh.sd.slots[i].count) != was:
		was = int(sh.sd.slots[i].count)
		await wait(0.4)
	Input.action_release("interact")
	await wait(0.1)

func shelf_spot(pid: String) -> Array:
	var second := []
	for sh in main.shelves + main.vendors:
		if not sh.accepts(pid):
			continue
		for i in range(sh.sd.slots.size()):
			var s: Dictionary = sh.sd.slots[i]
			if main.stock_claims.has("%d_%d" % [sh.fdata.uid, i]):
				continue
			if s.pid == pid and int(s.count) < Data.slot_capacity(pid):
				return [sh, i]
			if second.is_empty() and (s.pid == "" or int(s.count) == 0 and int(Game.backstock.get(s.pid, 0)) == 0 and not coming(s.pid)):
				second = [sh, i]
	return second if not on_shelf(pid) else []

func on_shelf(pid: String) -> bool:
	for sh in main.shelves + main.vendors:
		for s in sh.sd.slots:
			if s.pid == pid:
				return true
	return false

func slot_points(sh, i: int) -> Array:
	var out := []
	for x in range(-9, 10, 2):
		for y in range(2, 20):
			var q: Vector3 = sh.to_global(Vector3(x * 0.1, y * 0.1, 0.1))
			if sh.slot_at(q) == i:
				out.append(q)
	out.shuffle()
	return out.slice(0, 30)

func restock_from_storage() -> bool:
	if Game.staff_count("stocker") > 0:
		return false
	for sh in main.shelves + main.vendors:
		for s in sh.sd.slots:
			if s.pid != "" and int(s.count) <= Data.slot_capacity(s.pid) * 0.4 and int(Game.backstock.get(s.pid, 0)) > 0:
				doing = "carrying"
				await walk(main.storage_point)
				for q in [Vector3(0, 1.2, 0), Vector3(0, 0.8, 0), Vector3(0.4, 1.0, 0)]:
					await aim(main.storage_rack_pos + q)
					if p.look_target != null and p.look_target.has_meta("storage_rack"):
						p._use("interact")
						break
				await wait(0.5)
				for l in main.hud.find_children("*", "Label", true, false):
					if l.text.begins_with(Data.PRODUCTS[s.pid].name + " x") and l.is_visible_in_tree():
						if await button(l.get_parent(), "Take a box") or await button(l.get_parent().get_parent(), "Take a box"):
							return true
				fuss("could not take %s out of storage" % s.pid)
				main.hud.close_panel()
				return false
	return false

# ------------------------------------------------------------------ tanks
func tank_points(t) -> Array:
	var y: float = t.STAND_H + t.H * 0.5
	return [t.to_global(Vector3(0, y, 0)), t.to_global(Vector3(0.2, y, 0)), t.to_global(Vector3(0, 0.5, 0)), t.to_global(Vector3(-0.3, y - 0.1, 0))]

func tank_for(sp: String):
	var best = null
	var bs := -INF
	for t in main.tanks:
		if t.can_add_fish(sp) != "" or t.bioload() + Data.FISH[sp].size > t.spec.cap:
			continue
		var s: float = t.spec.cap - t.bioload() + (100.0 if t.species_counts().has(sp) else 0.0)
		if s > bs:
			bs = s
			best = t
	return best

func worst_tank():
	var aq: bool = Game.staff_count("aquarist") > 0
	for t in main.tanks:
		if t.has_meta("claimed"):
			continue
		if t.dead_count() > 0 or t.sick_count() > 0 and t.td.medicated <= 0.0 and int(Game.backstock.get("medicine", 0)) > 0:
			if not aq:
				return t
		if not aq and (t.avg_hunger() > 45.0 and t.td.fish.size() > 0 or t.quality() < 68.0 and t.td.dirt > 20.0 or t.td.algae > 32.0):
			return t
	return null

func care(t) -> void:
	doing = "tanks"
	await walk(t.approach_point())
	if not await use(t, tank_points(t)):
		fuss("could not open a tank")
		t.set_meta("claimed", self)
		get_tree().create_timer(30.0).timeout.connect(func(): if is_instance_valid(t): t.remove_meta("claimed"))
		return
	await wait(0.5)
	if t.dead_count() > 0:
		deaths += t.dead_count()
		await button(main.hud, "ead fish")
	if t.sick_count() > 0 and t.td.medicated <= 0.0 and int(Game.backstock.get("medicine", 0)) > 0:
		await button(main.hud, "Give medicine")
	if t.avg_hunger() > 25.0:
		await button(main.hud, "Quick feed")
	if t.td.dirt > 15.0:
		await button(main.hud, "Quick water change")
	if t.td.algae > 15.0:
		await button(main.hud, "Scrub algae")
	if main.hud.find_children("*", "Button", true, false).size() > 0:
		main.hud.close_panel()
	await wait(0.15)

# ------------------------------------------------------------------ the office
func coming(id: String) -> bool:
	for o in Game.pending_orders + ([main.truck_order] if not main.truck_order.is_empty() else []):
		for it in o.items:
			if it.id == id:
				return true
	for b in main.box_root.get_children():
		if not b.is_queued_for_deletion() and b.content.id == id:
			return true
	return p.held != null and p.held.content.id == id

func reserve() -> float:
	var r := 40.0
	for b in Game.unpaid_bills():
		r += b.amount
	for k in Game.accrued:
		r += Game.accrued[k]
	for e in Game.employees:
		r += Data.STAFF[e.type].wage
	return r

func free_slot(type: String) -> Dictionary:
	if Data.FIXTURES[type].kind == "vending":
		return {} if main.slot_taken("snack_corner") else Data.SNACK_CORNER
	for s in Data.get_slots(Game.expansion):
		if not main.slot_taken(s.id):
			return s
	return {}

func free_slots() -> int:
	var n := 0
	for s in Data.get_slots(Game.expansion):
		if not main.slot_taken(s.id):
			n += 1
	return n

func computer() -> void:
	doing = "computer"
	next_pc = Game.minutes + 100.0
	await walk(Vector3(-6.5, 0, -9.35))
	for q in [Vector3(-6.5, 0.9, -10.3), Vector3(-6.5, 0.6, -10.3), Vector3(-6.2, 0.9, -10.3)]:
		await aim(q)
		if p.look_target != null and p.prompt_text().contains("computer"):
			p._use("interact")
			break
	if not main.hud.current_panel != null:
		fuss("could not use the computer")
		return
	await wait(0.8)
	for b in Game.unpaid_bills():
		if Game.money > b.amount + 20.0:
			Game.pay_bill(b)
			await wait(0.6)
	if Game.day >= 2 and Game.staff_count("cashier") == 0 and Game.money > 220:
		await staff("cashier")
	if main.tanks.size() >= 4 and Game.staff_count("aquarist") == 0 and Game.money > 900:
		await staff("aquarist")
	if main.shelves.size() >= 5 and Game.staff_count("stocker") == 0 and Game.money > 1100:
		await staff("stocker")
	if main.tanks.size() >= 14 and Game.staff_count("aquarist") == 1 and Game.money > 3000:
		await staff("aquarist")
	if main.shelves.size() >= 14 and Game.staff_count("stocker") == 1 and Game.money > 3000:
		await staff("stocker")
	var cart := []
	var purse := [Game.money - 40.0]
	var add := func(type: String, id: String) -> bool:
		var c: float = Game.unit_order_cost(type, id)
		if c > purse[0]:
			return false
		cart.append({"type": type, "id": id, "count": 1})
		purse[0] -= c
		return true
	for t in main.tanks:
		if t.sick_count() > 0 and int(Game.backstock.get("medicine", 0)) == 0 and not coming("medicine"):
			add.call("product", "medicine")
			break
	var picked := {}
	for o in job_orders():
		if not coming(o[1]) and not picked.has(o[1]) and add.call(o[0], o[1]):
			picked[o[1]] = true
	# fish: what sold out, then something new
	for t in main.tanks:
		var have: Dictionary = t.species_counts()
		var room: float = t.spec.cap * 0.95 - t.bioload()
		var ids := []
		for sp in Data.FISH:
			var f: Dictionary = Data.FISH[sp]
			if Game.is_unlocked(f.lic) and f.get("water", "fresh") == t.spec.water and t.can_add_fish(sp) == "" and not have.has(sp):
				ids.append(sp)
		ids.shuffle()
		var kinds := have.size()
		for sp in have.keys() + ids:
			var f: Dictionary = Data.FISH[sp]
			if picked.has(sp) or coming(sp) or f.size * f.batch > room or int(have.get(sp, 0)) > 2 or (not have.has(sp) and kinds >= 5):
				continue
			if t.can_add_fish(sp) == "" and add.call("fish", sp):
				picked[sp] = true
				room -= f.size * f.batch
				if not have.has(sp):
					kinds += 1
	# goods running low, then something new for every empty slot
	var empty := 0
	for sh in main.shelves + main.vendors:
		for s in sh.sd.slots:
			if s.pid == "" or int(s.count) == 0 and int(Game.backstock.get(s.pid, 0)) == 0 and not coming(s.pid) and not Game.is_unlocked(Data.PRODUCTS[s.pid].lic):
				empty += 1 if not sh.is_vending() else 0
			elif int(s.count) + int(Game.backstock.get(s.pid, 0)) <= Data.slot_capacity(s.pid) * 0.4 and not coming(s.pid) and not picked.has(s.pid):
				if add.call("product", s.pid):
					picked[s.pid] = true
	for v in main.vendors:
		for s in v.sd.slots:
			if s.pid == "" and purse[0] > 80.0:
				for k in Data.PRODUCTS:
					if Data.PRODUCTS[k].cat == "Snacks" and not on_shelf(k) and not coming(k) and not picked.has(k):
						add.call("product", k)
						picked[k] = true
						break
	for b in main.box_root.get_children():
		if b.content.type == "product" and not on_shelf(b.content.id):
			empty -= 1
	var cats := {}
	empty = mini(empty, 3)       # a few new lines at a time: unsold stock is money asleep
	while empty > 0:
		var best := ""
		var bv := 0.0
		for pid in Data.PRODUCTS:
			var pr: Dictionary = Data.PRODUCTS[pid]
			if pr.cat == "Snacks" or picked.has(pid) or on_shelf(pid) or coming(pid) or int(Game.backstock.get(pid, 0)) > 0 or not Game.is_unlocked(pr.lic) \
					or Game.unit_order_cost("product", pid) > purse[0] * 0.3:
				continue
			var v: float = (pr.price - pr.cost) / (1.0 + 2.0 * int(cats.get(pr.cat, 0)))
			if v > bv:
				bv = v
				best = pid
		if best == "" or not add.call("product", best):
			break
		picked[best] = true
		cats[Data.PRODUCTS[best].cat] = int(cats.get(Data.PRODUCTS[best].cat, 0)) + 1
		empty -= 1
	await wait(1.0 + cart.size() * 0.9)      # finding things in the shop and putting them in the cart
	if not cart.is_empty():
		if not Game.place_order(cart):
			fuss("order refused")
	await invest()
	await wait(0.3)
	main.hud.close_panel()
	await wait(0.2)

func staff(type: String) -> void:
	await wait(1.0)
	if Game.hire(type):
		bought.append("hired " + type)

func invest() -> void:
	var spare: float = Game.money - reserve() - 90.0 - 30.0 * main.shelves.size()      # money for stock comes first
	var opts := []
	if free_slots() > 0:
		var fix := false
		for type in Data.FIXTURES:
			fix = fix or coming(type)
		if not fix:
			opts.append(["fixture", next_fixture(spare)])
	elif Game.expansion < 3 and Game.level() >= Data.EXPANSIONS[Game.expansion].level:
		opts.append(["expansion", ""])
	elif Game.expansion < 3 or true:
		for l in Data.LICENSES:
			if not Game.licenses.has(l) and Game.level() >= Data.LICENSES[l].level:
				opts.append(["license", l])
		for u in Data.UPGRADES:
			if Game.upgrade_level(u) < Data.UPGRADES[u].max and Game.level() >= Data.UPGRADES[u].level:
				opts.append(["upgrade", u])
	# what brings in customers pays for the rest; the comforts wait until there is money to spare
	for u in ["advertising", "store_music"]:
		if Game.day >= 3 and Game.upgrade_level(u) < Data.UPGRADES[u].max and Game.level() >= Data.UPGRADES[u].level:
			opts.append(["upgrade", u])
	for u in Data.UPGRADES:
		if Game.upgrade_level(u) < Data.UPGRADES[u].max and Game.level() >= Data.UPGRADES[u].level and spare > Game.upgrade_cost(u) * 3.0:
			opts.append(["upgrade", u])
	# a licence now and then before the store is full: new things to sell are the fun part
	if Game.day >= 4:
		for l in ["lic_equipment", "lic_planted", "lic_reef", "lic_cichlid"]:
			if not Game.licenses.has(l) and Game.level() >= Data.LICENSES[l].level and spare > Data.LICENSES[l].cost * 1.4:
				opts.push_front(["license", l])
				break
	var cost := func(o: Array) -> float:
		match o[0]:
			"fixture": return float(Data.FIXTURES[o[1]].cost)
			"license": return float(Data.LICENSES[o[1]].cost)
			"upgrade": return Game.upgrade_cost(o[1])
		return float(Data.EXPANSIONS[Game.expansion].cost)
	opts.sort_custom(func(a, b): return cost.call(a) < cost.call(b))
	if opts.is_empty():
		if Game.expansion == 3 and free_slots() == 0 and done_all == 0:
			done_all = Game.day
			print("DAY everything bought on day %d" % Game.day)
		return
	var o: Array = opts[0]
	var c: float = cost.call(o)
	if spare < c * 1.1:
		return
	await wait(2.0)
	match o[0]:
		"fixture": Game.place_order([{"type": "fixture", "id": o[1], "count": 1}])
		"license": Game.buy_license(o[1])
		"upgrade": Game.buy_upgrade(o[1])
		"expansion": Game.buy_expansion()
	bought.append("%s $%d" % [o[1] if o[1] != "" else "EXPANSION %d" % Game.expansion, int(c)])

func count(type: String) -> int:
	return Game.fixtures.filter(func(f): return f.type == type).size()

func next_fixture(spare: float) -> String:
	if main.shelves.size() < main.tanks.size() * 1.5:
		return "shelf_large" if spare > 700.0 else "shelf_small"
	if Game.is_unlocked("lic_shark") and Game.licenses.has("lic_shark") and count("shark_300") == 0:
		return "shark_300"
	if Game.licenses.has("lic_reef"):
		if count("jelly_30") == 0 and spare > 1500.0:
			return "jelly_30"
		if main.tanks.size() % 2 == 0:
			return "reef_150" if spare > 6000.0 else ("reef_90" if spare > 2500.0 else "salt_40")
	if Game.licenses.has("lic_exotic") and spare > 2500.0:
		return "tank_125"
	return "tank_75" if Game.licenses.has("lic_equipment") else "tank_40"

# ------------------------------------------------------------------ night
func night() -> void:
	doing = "report"
	var t: Dictionary = Game.today
	var tot := 0.0
	for k in spent:
		if k != "report":
			tot += spent[k]
	var parts := []
	for k in ["till", "carrying", "tanks", "advice", "special", "setup", "repair", "computer", "door", "idle", "closing"]:
		parts.append("%s %d%%" % [k, int(round(100.0 * float(spent.get(k, 0.0)) / maxf(tot, 1.0)))])
	print("DAY %2d  served %3d  sales %6.0f  stock %5.0f  wages+bills %5.0f  cash %6.0f  lvl %d  rep %3.0f  tanks %d shelves %d fish %d  | %s | walked %dm | %s" % [Game.day, t.customers, t.revenue,
		t.stock_spent, float(t.bills_paid) + Game.employees.reduce(func(a, e): return a + Data.STAFF[e.type].wage, 0.0), Game.money, Game.level(), Game.reputation, main.tanks.size(), main.shelves.size(),
		main.tanks.reduce(func(a, k): return a + k.td.fish.size(), 0), ", ".join(parts), int(walked), "; ".join(bought)])
	if not t.get("complaints", {}).is_empty():
		print("DAY     complaints ", t.complaints)
	if not trouble.is_empty():
		print("DAY     trouble ", trouble)
	if deaths > 0:
		print("DAY     dead fish %d" % deaths)
	trouble = {}
	deaths = 0
	bought = []
	spent = {}
	walked = 0.0
	no_room = {}
	next_pc = 0.0
	if Game.day >= days or done_all > 0 and Game.day >= done_all + 2:
		main.save_now()
		print("DAY saved")
		get_tree().quit()
		await wait(5.0)
	await wait(1.0)
	if not await button(main.hud, "Go home"):
		fuss("no way home")
	await wait(0.5)

# ------------------------------------------------------------------ jobs
var job_totals := {}

func advise() -> void:
	doing = "advice"
	var c = main.jobs.asker
	await walk(c.global_position, 1.3)
	if main.jobs.asker != c or not is_instance_valid(c):
		return
	if not await use(c, [c.global_position + Vector3(0, 1.4, 0), c.global_position + Vector3(0, 1.0, 0), c.global_position + Vector3(0, 0.6, 0)]):
		fuss("could not talk to the customer who asked")
		var hit = p.ray.get_collider()
		print("TALK %s from %s, state %s, in the way: %s" % [c.global_position, p.global_position, c.state, hit.get_path() if hit != null else "nothing"])
		await wait(1.0)
		return
	await wait(5.0)      # read and choose; now and then the wrong one
	if main.hud.current_panel == null or not main.hud.current_panel.has_meta("picks"):
		return
	var picks: Array = main.hud.current_panel.get_meta("picks")
	var want := randf() < 0.85
	for i in range(3):
		if main.jobs.question.options[i].right == want:
			picks[i].pressed.emit()
			break
	await wait(1.5)
	main.hud.close_panel()

func to_bench() -> bool:
	await walk(Vector3(6.3, 0, -8.35))
	return await use(main.job_bench, [main.job_bench.to_global(Vector3(0, 0.7, 0.3)), main.job_bench.to_global(Vector3(0, 1.9, -0.3)), main.job_bench.to_global(Vector3(0.4, 0.5, 0.3))])

func job_board() -> bool:
	if not Game.store_open or OS.get_environment("NOJOBS") == "1":
		return false
	var jobs = main.jobs
	for j in Game.jobs:
		if j.state != "open":
			continue
		if j.kind == "special" and jobs.stock(j.id, j.type) >= int(j.qty):
			doing = "special"
			if await to_bench():
				await wait(2.0)
				jobs.pack(j)
				await wait(1.0)
			main.hud.close_panel()
			return true
		if j.kind == "repair" and (j.fixed or Jobs.spare_for(j) == "" or jobs.stock(Jobs.spare_for(j)) > 0):
			doing = "repair"
			if await to_bench():
				await wait(3.0)
				main.job_bench.start_repair(j)
				var t0 := Engine.get_physics_frames()
				preload("res://tests/repair_robot.gd").PX = 12.0       # an unhurried hand
				await preload("res://tests/repair_robot.gd").play(self, main.job_bench.repair)
				print("REPAIR %s (%s) %.0f s, %d stars, %.2f" % [j.gear, j.fault, (Engine.get_physics_frames() - t0) / float(Engine.physics_ticks_per_second), int(j.get("stars", 0)), float(j.pay)])
			main.hud.close_panel()
			return true
		if j.kind == "setup":
			var picks := setup_parts(j)
			if "" in picks:
				continue
			doing = "setup"
			if await to_bench():
				await wait(6.0)        # read what they want
				for i in range(6):
					jobs.place(j, i, picks[i])
					await wait(3.0)
				await wait(2.0)
				jobs.finish_setup(j)
				await wait(4.0)
			main.hud.close_panel()
			return true
	return false

## What would go in: something they like if it's in the store ("" = nothing at all fits).
func setup_parts(j: Dictionary) -> Array:
	var out := []
	for i in range(6):
		var best := ""
		for id in JobData.options(i):
			if main.jobs.stock(id) - out.count(id) > 0 and (Jobs.liked(j, i, id) or best == "" and Game.day >= int(j.due)):
				best = id
				if Jobs.liked(j, i, id):
					break
		out.append(best)
	return out

## What to order for the jobs on the board.
func job_orders() -> Array:
	var out := []
	for j in Game.jobs:
		if j.state != "open" or OS.get_environment("NOJOBS") == "1":
			continue
		if j.kind == "repair":
			var sp := Jobs.spare_for(j)
			if sp != "" and not j.fixed and main.jobs.stock(sp) < 1:
				out.append(["product", sp])
		elif j.kind == "special":
			if main.jobs.stock(j.id, j.type) < int(j.qty):
				out.append([j.type, j.id])
		else:
			for i in range(6):
				if not JobData.options(i).any(func(id): return Jobs.liked(j, i, id) and main.jobs.stock(id) > 0):
					for id in JobData.options(i):
						if Jobs.liked(j, i, id):
							out.append(["product", id])
							break
	return out

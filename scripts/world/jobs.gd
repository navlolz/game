class_name Jobs
extends Node
## Jobs only the owner can do: special orders, aquariums built to order, and repairs.
## Orders live in Game.jobs (saved). Goods that are packed wait on the workbench; the customer comes in for them
## and pays at the till like everybody else.

const SPECIAL_DAY := 3
const SETUP_DAY := 5
const REPAIR_DAY := 3
const MOST_REPAIRS := 2       # on the bench at the same time
var main
var next_drop := 0.0          # game minute somebody may bring in another repair
var _wish_t := 1.0
var _coming := {}             # job id -> seconds until the customer drops in

func setup(p_main) -> void:
	main = p_main
	Game.new_day.connect(func(_d): morning())
	_plan_drop()

# ------------------------------------------------------------------ the day's requests
func morning() -> void:
	_coming.clear()
	_plan_drop()
	for j in Game.jobs.duplicate():
		if j.state != "open":
			continue
		if Game.day > int(j.due):
			_give_back(j)
			Game.jobs.erase(j)
			Game.change_rep(-1.0)
			Game.text_msg(j.who, "I came by and took my %s home again. Never mind." % RepairBuild.of(j).name if j.kind == "repair" else "I needed that yesterday, so I got it somewhere else. Never mind.", "job")
		elif Game.day == int(j.due):
			Game.text_msg(j.who, "Just checking: will my %s be ready today?" % ("aquarium" if j.kind == "setup" else (RepairBuild.of(j).name if j.kind == "repair" else Data.item_name(j.id))), "job")
	if Game.day >= SPECIAL_DAY and count("special") < 2 and randf() < 0.6:
		new_special()
	if Game.day >= SETUP_DAY and Game.day % 3 == SETUP_DAY % 3 and count("setup") == 0:
		new_setup()
	# a repair every morning, now and then two
	if repairs_open():
		for k in range(2 if randf() < 0.35 else 1):
			if count("repair") < MOST_REPAIRS:
				new_repair()
	changed()

func count(kind: String) -> int:
	return Game.jobs.filter(func(j): return j.kind == kind).size()

func setup_job() -> Dictionary:
	for j in Game.jobs:
		if j.kind == "setup" and j.state == "open":
			return j
	return {}

func _name() -> String:
	var free := JobData.NAMES.filter(func(n): return not Game.jobs.any(func(j): return j.who == n))
	return free.pick_random()

func new_special() -> Dictionary:
	var pool := []
	for pid in Data.PRODUCTS:
		var pr: Dictionary = Data.PRODUCTS[pid]
		if pr.cat != "Snacks" and Game.is_unlocked(pr.lic) and float(pr.price) >= 12.0:
			pool.append(["product", pid, randi_range(1, 3) if pr.price < 60.0 else 1, pr.price])
	for sp in Data.FISH:
		var f: Dictionary = Data.FISH[sp]
		if Game.is_unlocked(f.lic) and not f.get("shark", false) and not f.shape in ["ray", "jelly"] and _can_keep(sp):
			pool.append(["fish", sp, randi_range(4, 6) if f.school else randi_range(1, 2), f.price])
	pool = pool.filter(func(o): return not Game.jobs.any(func(j): return j.kind == "special" and j.id == o[1]))
	var o: Array = pool.pick_random()
	var j := {"uid": Game.next_uid(), "kind": "special", "who": _name(), "type": o[0], "id": o[1], "qty": o[2], "state": "open", "due": Game.day + 2,
		"pay": snappedf(float(o[3]) * o[2] * 1.5 + 15.0, 0.01), "goods": []}
	Game.jobs.append(j)
	Game.text_msg(j.who, "Hi! Could you get me %s by the end of day %d? I'd pay %s." % [what(j), int(j.due), Mk.money(j.pay)] + _where(), "job")
	changed()
	return j

func _can_keep(sp: String) -> bool:
	return main.tanks.any(func(t): return t.is_salt() == (Data.FISH[sp].water == "salt"))

func new_setup() -> Dictionary:
	var last: String = Game.stats.get("last_brief", "")
	var able := JobData.BRIEFS.filter(func(b): return b.title != last)
	var b: Dictionary = able.pick_random()
	Game.stats["last_brief"] = b.title
	var j := {"uid": Game.next_uid(), "kind": "setup", "who": _name(), "title": b.title, "state": "open", "due": Game.day + 2, "parts": ["", "", "", "", "", ""],
		"pay": 0.0, "goods": []}
	Game.jobs.append(j)
	Game.text_msg(j.who, "Do you build aquariums to order? I have an idea: \"%s\"." % b.title + _where(), "job")
	changed()
	return j

## Somebody drops off a filthy or broken piece of equipment. Never the same kind twice in a row.
func new_repair(gear := "", fault := "?") -> Dictionary:
	var last: String = Game.stats.get("last_repair", "")
	if gear == "":
		var able := RepairBuild.GEAR.keys().filter(func(k): return maxi(Game.day, REPAIR_DAY) >= int(RepairBuild.GEAR[k].day) and k != last \
			and not Game.jobs.any(func(j): return j.kind == "repair" and j.gear == k))
		if able.is_empty():
			return {}
		gear = able.pick_random()
	Game.stats["last_repair"] = gear
	var g: Dictionary = RepairBuild.GEAR[gear]
	if fault == "?":
		fault = g.faults.pick_random()[0]
	var j := {"uid": Game.next_uid(), "kind": "repair", "who": _name(), "gear": gear, "fault": fault, "fixed": false, "clean": {}, "state": "open",
		"due": Game.day + 2, "pay": 0.0, "goods": []}
	if gear == "tank":
		var fits := range(RepairBuild.TANKS.size()).filter(func(k): return Game.day >= int(RepairBuild.TANKS[k].day))
		j["size"] = fits.pick_random() if not fits.is_empty() else 0
	Game.jobs.append(j)
	Game.text_msg(j.who, "%s I left it on your workbench." % complaint(j), "job")
	changed()
	return j

static func complaint(j: Dictionary) -> String:
	for f in RepairBuild.GEAR[j.gear].faults:
		if f[0] == j.fault:
			# aquariums: how big it is, right in the message
			return f[1].replace("aquarium", RepairBuild.of(j).name) if j.gear == "tank" else f[1]
	return ""

static func spare_for(j: Dictionary) -> String:
	for f in RepairBuild.GEAR[j.gear].faults:
		if f[0] == j.fault:
			return f[2]
	return ""

## Takes the spare part out of stock and fits it.
func use_spare(j: Dictionary) -> bool:
	var id := spare_for(j)
	if j.state != "open" or j.fixed or id == "" or stock(id) < 1:
		return false
	_take(id, "product", 1)
	j.fixed = true
	j["parts"] = [id]           # goes back to you if they come and take it home
	return true

## Your work, a little more in a store with a name, and the spare part at your own price. Clean pays better.
static func repair_pay(j: Dictionary, clean: float) -> float:
	var p := float(RepairBuild.of(j).pay) * (1.0 + 0.06 * (Game.level() - 1)) * (0.6 + 0.4 * clean)
	var id := spare_for(j)
	if id != "":
		p += minf(Game.get_price(id), Data.market_price(id) * 1.25)
	return snappedf(p, 0.01)

const PACKED_TIP := 1.1          # they like it when it comes in a box with their name on

func finish_repair(j: Dictionary, clean: float, packed := false) -> bool:
	if j.state != "open" or (spare_for(j) != "" and not j.fixed):
		return false
	j.stars = clampi(1 + int(round(clean * 4.0)), 1, 5)
	j.packed = packed
	j.pay = snappedf(repair_pay(j, clean) * (PACKED_TIP if packed else 1.0), 0.01)
	j.goods = [{"kind": "product", "id": RepairBuild.of(j).item, "qty": 1, "price": j.pay}]
	Game.track("repairs")
	_ready_to_go(j)
	return true

func _where() -> String:
	return " (It's on the jobs board in your back room.)"

## What there is to do, with the size of an aquarium: "Clean a 20 gallon aquarium".
static func title(j: Dictionary) -> String:
	var n: String = RepairBuild.of(j).name
	var a := "an" if n[0] in "aeiou" else "a"
	if j.fault == "":
		return "Clean %s %s" % [a, n]
	return "Clean %s %s and fix its light" % [a, n] if j.gear == "tank" else "Fix %s %s" % [a, n]

## No thanks: they pick it up again, and nobody is cross.
func turn_down(j: Dictionary) -> void:
	if j.state != "open" or not j.clean.is_empty() or j.fixed:
		return
	Game.jobs.erase(j)
	Game.text_msg(j.who, "No problem, I'll pick it up again.", "job")
	changed()

static func what(j: Dictionary) -> String:
	return "%d x %s" % [int(j.qty), Data.item_name(j.id)] if j.kind == "special" else (title(j) if j.kind == "repair" else String(j.title))

static func brief(j: Dictionary) -> Dictionary:
	for b in JobData.BRIEFS:
		if b.title == j.title:
			return b
	return JobData.BRIEFS[0]

func changed() -> void:
	if main.job_bench != null:
		main.job_bench.refresh()

# ------------------------------------------------------------------ stock
## Delivery boxes standing around that nobody is busy with.
func _boxes(id: String) -> Array:
	return main.box_root.get_children().filter(func(b): return not b.is_queued_for_deletion() and b.content.type == "product" \
		and b.content.id == id and not b.has_meta("claimed") and int(b.content.count) > 0)

## How many are in the store: storage, boxes and shelves, or healthy grown fish in the tanks.
func stock(id: String, type := "product") -> int:
	var n := 0
	if type == "fish":
		for t in main.tanks:
			n += int(t.species_counts(true).get(id, 0))
		return n
	n = int(Game.backstock.get(id, 0))
	for b in _boxes(id):
		n += int(b.content.count)
	for s in main.shelves:
		for sl in s.sd.slots:
			if sl.pid == id:
				n += int(sl.count)
	return n

## How many are on their way: ordered, or on the truck. And when the first of them gets here ("" = nothing coming).
func coming(id: String, type := "product") -> int:
	var n := 0
	for o in _orders():
		for it in o.items:
			if it.type == type and it.id == id:
				n += int(it.count) * _per_box(id, type)
	return n

func coming_at(id: String, type := "product") -> String:
	for o in _orders():
		if o.items.any(func(it): return it.type == type and it.id == id):
			return ("tomorrow, " if int(o.arrive_day) > Game.day else "around ") + Game.fmt_time(float(o.arrive_min))
	return ""

func _orders() -> Array:
	var out: Array = Game.pending_orders.duplicate()
	if main.truck != null and is_instance_valid(main.truck) and not main.truck_order.is_empty() and not out.has(main.truck_order):
		out.append(main.truck_order)
	return out

static func _per_box(id: String, type: String) -> int:
	return int(Data.FISH[id].batch) if type == "fish" else int(Data.PRODUCTS[id].box)

## Boxes to order for `short` more of them.
static func boxes_for(id: String, type: String, short: int) -> int:
	return maxi(1, ceili(float(short) / _per_box(id, type)))

func can_order(id: String, type := "product") -> bool:
	return Game.is_unlocked(Data.FISH[id].lic if type == "fish" else Data.PRODUCTS[id].lic)

## Orders straight from the jobs board, at the same price as on the computer.
func order(id: String, type: String, boxes: int) -> bool:
	if not can_order(id, type) or not Game.place_order([{"type": type, "id": id, "count": boxes}]):
		return false
	changed()
	return true

## The part picked for an aquarium to order isn't in stock: it is ordered, and goes in by itself once it is here.
func order_part(j: Dictionary, part: int, id: String) -> bool:
	if coming(id) <= 0 and not order(id, "product", 1):
		return false
	if not j.has("wish"):
		j["wish"] = {}
	j.wish[str(part)] = id
	changed()
	return true

func _wishes() -> void:
	for j in Game.jobs:
		if j.kind != "setup" or j.state != "open" or not j.has("wish"):
			continue
		for k in j.wish.keys():
			var part := int(k)
			var id: String = j.wish[k]
			if j.parts[part] != "":
				j.wish.erase(k)
			elif stock(id) > 0 and place(j, part, id):
				j.wish.erase(k)
				Game.emit_signal("notify", "%s arrived: it's in the aquarium for %s." % [Data.item_name(id), j.who], Color(0.6, 1, 0.7))
			elif coming(id) <= 0 and _boxes_any(id) == 0:
				j.wish.erase(k)            # sold or used up meanwhile
				changed()

func _boxes_any(id: String) -> int:
	return main.box_root.get_children().filter(func(b): return not b.is_queued_for_deletion() and b.content.get("id", "") == id).size() + int(main.player.held != null and is_instance_valid(main.player.held) and main.player.held.content.get("id", "") == id)

func _take(id: String, type: String, want: int) -> int:
	var got := 0
	if type == "fish":
		for t in main.tanks:
			if got < want:
				got += t.take_fish(id, want - got)
		return got
	var b := mini(want, int(Game.backstock.get(id, 0)))
	if b > 0:
		Game.backstock[id] = int(Game.backstock[id]) - b
		if Game.backstock[id] <= 0:
			Game.backstock.erase(id)
		main.refresh_storage_vis()
	got = b
	for bx in _boxes(id):
		if got < want:
			var n := mini(want - got, int(bx.content.count))
			bx.consume(n)
			got += n
	for s in main.shelves:
		for i in range(s.sd.slots.size()):
			if got < want and s.sd.slots[i].pid == id and int(s.sd.slots[i].count) > 0:
				got += s.take(i, want - got)
	return got

func _store(id: String) -> void:
	Game.backstock[id] = int(Game.backstock.get(id, 0)) + 1
	main.refresh_storage_vis()

func _give_back(j: Dictionary) -> void:
	for id in j.get("parts", []):
		if id != "":
			_store(id)

# ------------------------------------------------------------------ special orders
func pack(j: Dictionary) -> bool:
	if j.state != "open" or stock(j.id, j.type) < int(j.qty):
		return false
	var n := _take(j.id, j.type, int(j.qty))
	j.goods = [{"kind": j.type, "id": j.id, "qty": n, "price": snappedf(float(j.pay) / n, 0.01)}]
	j.pay = snappedf(j.goods[0].price * n, 0.01)      # to the cent, as the till adds it up
	_ready_to_go(j)
	return true

# ------------------------------------------------------------------ built to order
func place(j: Dictionary, part: int, id: String) -> bool:
	if j.state != "open" or not id in JobData.options(part) or stock(id) < 1:
		return false
	remove(j, part)
	_take(id, "product", 1)
	j.parts[part] = id
	changed()
	return true

func remove(j: Dictionary, part: int) -> void:
	if j.parts[part] == "":
		return
	_store(j.parts[part])
	j.parts[part] = ""
	changed()

static func liked(j: Dictionary, part: int, id: String) -> bool:
	var key: String = JobData.PARTS[part][0]
	return id in (JobData.CARE if key == "care" else brief(j)[key])

## Share of the parts that fit what they asked for, 0..1.
static func match_score(j: Dictionary) -> float:
	var n := 0
	for i in range(j.parts.size()):
		if j.parts[i] != "" and liked(j, i, j.parts[i]):
			n += 1
	return float(n) / j.parts.size()

func complete(j: Dictionary) -> bool:
	return not "" in j.parts

## The parts at your own prices, plus your work: a perfect match earns the most.
func setup_pay(j: Dictionary) -> float:
	var worth := 0.0
	for id in j.parts:
		if id != "":
			worth += _part_price(j, id)
	return snappedf(worth, 0.01)

static func _part_price(j: Dictionary, id: String) -> float:
	return snappedf(minf(Game.get_price(id), Data.market_price(id) * 1.25) * _mark(j), 0.01)

static func _mark(j: Dictionary) -> float:
	return 1.15 + 0.45 * match_score(j)

func finish_setup(j: Dictionary) -> bool:
	if j.state != "open" or not complete(j):
		return false
	j.goods = []
	j.pay = 0.0
	for id in j.parts:
		var price := _part_price(j, id)
		var had := false
		for g in j.goods:
			if g.id == id:
				g.qty += 1
				had = true
		if not had:
			j.goods.append({"kind": "product", "id": id, "qty": 1, "price": price})
		j.pay += price
	j.stars = 1 + int(round(match_score(j) * 4.0))
	_ready_to_go(j)
	return true

func _ready_to_go(j: Dictionary) -> void:
	j.state = "ready"
	_coming[int(j.uid)] = randf_range(12.0, 25.0)
	Game.text_msg(j.who, "Great, I'm on my way!" if Game.store_open else "Great! I'll come by when you're open.", "job")
	Game.emit_signal("state_changed")
	changed()

# ------------------------------------------------------------------ picking up
func _pickups(delta: float) -> void:
	for j in Game.jobs:
		if j.state != "ready" or main.customers.any(func(c): return is_instance_valid(c) and c.job == j):
			continue
		var id := int(j.uid)
		_coming[id] = float(_coming.get(id, randf_range(15.0, 60.0))) - delta
		if _coming[id] <= 0.0:
			_coming[id] = 90.0          # if they walk out without it, they try again later
			main.spawn_pickup(j)

## Paid at the till.
func paid(j: Dictionary, c) -> void:
	Game.jobs.erase(j)
	Game.track("jobs_done")
	if j.kind == "repair":
		Game.change_rep((float(j.stars) - 1.0) * 0.6)
		c.say(["Well... it runs.", "It runs, thanks.", "Nice, thanks!", "It looks almost new!", "WOW! Is that really mine?"][clampi(int(j.stars) - 1, 0, 4)], 4.0, Color(0.7, 1, 0.7))
		Game.emit_signal("notify", "%s picked up the %s: %d of 5 stars, %s." % [j.who, RepairBuild.of(j).name, int(j.stars), Mk.money(float(j.pay))], Color(0.6, 1, 0.7))
	elif j.kind == "setup":
		Game.change_rep(float(j.stars) - 1.0)
		c.say(["Hmm. Not quite what I had in mind...", "It's all right.", "Nice, thanks!", "Oh, that's lovely!", "WOW! It's perfect!"][clampi(int(j.stars) - 1, 0, 4)], 4.0, Color(0.7, 1, 0.7))
		Game.emit_signal("notify", "%s picked up the \"%s\": %d of 5 stars." % [j.who, j.title, int(j.stars)], Color(0.6, 1, 0.7))
	else:
		Game.change_rep(1.0)
		c.say("You found it! Thank you!", 4.0, Color(0.7, 1, 0.7))
		Game.emit_signal("notify", "%s picked up the special order." % j.who, Color(0.6, 1, 0.7))
	changed()

func _process(delta: float) -> void:
	if main == null or not main.world_ready:
		return
	if not Game.stats.has("repairs_open") and repairs_open():
		Game.stats["repairs_open"] = 1
		if count("repair") == 0:
			new_repair()
		if Game.stats.get("repairs", 0) == 0:
			Game.emit_signal("notify", "You now fix equipment for customers! The first piece is on the workbench in the back room.", Color(1, 0.9, 0.5))
	_wish_t -= delta
	if _wish_t <= 0.0:
		_wish_t = 1.0
		_wishes()
	if not Game.store_open:
		return
	_pickups(delta)
	# a finished repair doesn't leave you idle until tomorrow: people drop things off during the day too
	if Game.minutes >= next_drop:
		_plan_drop()
		if repairs_open() and _waiting_repairs() == 0 and count("repair") < MOST_REPAIRS and Game.minutes < 18.0 * 60.0:
			new_repair()

## From day 3 on, or as soon as somebody works at the till, at the tanks and at the shelves: then you have the time.
static func repairs_open() -> bool:
	return Game.day >= REPAIR_DAY or Game.stats.has("repairs_open") \
		or Data.STAFF.keys().all(func(t): return Game.staff_count(t) > 0)

func _waiting_repairs() -> int:
	return Game.jobs.filter(func(j): return j.kind == "repair" and j.state == "open").size()

func _plan_drop() -> void:
	next_drop = maxf(Game.minutes, float(Game.OPEN_MIN)) + randf_range(100.0, 170.0)

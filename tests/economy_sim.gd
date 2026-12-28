extends Node
## A robot shopkeeper plays the real game and reports how the money goes, day by day.
## It keeps tanks clean and fed (one water change per tank a day), restocks every hour, hires a cashier
## from day 2, pays bills straight away and buys the cheapest useful thing it can afford.
## Run: godot --headless --fixed-fps 15 --path . res://tests/economy_sim.tscn   (DAYS=n, SEED=n,
## SNACKS=0: take the snack machine out,
## ENDGAME=1: go on until every upgrade, license and expansion is owned and every spot is filled, plus three days; then save,
## STAGE=1..3: skip ahead to a furnished store with that many expansions and buy nothing more)
var main
var days := int(OS.get_environment("DAYS")) if OS.get_environment("DAYS") != "" else 14
var last_hour := -1
var invested := 0.0
var bought := []
var stage := int(OS.get_environment("STAGE"))
var endgame := OS.get_environment("ENDGAME") == "1"
var complete_on := 0

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false, int(OS.get_environment("DIFF")) if OS.get_environment("DIFF") != "" else 1)
	while not main.world_ready:
		await get_tree().process_frame
	seed(int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 1)
	for b in main.box_root.get_children():       # unpack the welcome boxes
		if b.content.type == "product":
			Game.backstock[b.content.id] = Game.backstock.get(b.content.id, 0) + int(b.content.count)
		elif b.content.type == "fish":
			for i in range(int(b.content.count)):
				main.tanks[0].add_fish(b.content.id)
		b.queue_free()
	if OS.get_environment("SNACKS") == "0":
		for v in main.vendors.duplicate():
			main.vendors.erase(v)
			v.queue_free()
	if stage > 0:
		_skip_ahead()

func _skip_ahead() -> void:
	Game.expansion = stage
	Game.xp = [0, 12000, 34000, 90000][stage]
	Game.reputation = 90.0
	Game.money = 3000.0 * stage
	var full := OS.get_environment("FULL") == "1"      # everything there is to own, from the start (then saved)
	Game.upgrades = {"advertising": stage, "store_music": 1, "comfy_queue": 1}
	for l in (["lic_planted", "lic_equipment"] if stage == 1 else ["lic_planted", "lic_equipment", "lic_cichlid", "lic_reef"] + (["lic_exotic"] if stage == 3 else [])):
		Game.licenses[l] = true
	if full:
		Game.money = 60000.0
		for u in Data.UPGRADES:
			Game.upgrades[u] = Data.UPGRADES[u].max
		for l in Data.LICENSES:
			Game.licenses[l] = true
	main._build_shell()
	for st in ["cashier", "aquarist", "stocker"]:
		Game.hire(st)
	if OS.has_environment("SKILL"):       # how good the staff are, 1 to 5, at the pay that goes with it
		var lv := int(OS.get_environment("SKILL"))
		for e in Game.employees:
			e.skills = [lv, lv]
			e.traits = []
			e.pay = 0.55 + 0.15 * lv
		main.refresh_staff()
	var k := 0
	for sl in Data.get_slots(stage):
		if main.slot_taken(sl.id):
			continue
		var type: String = ["shelf_small", "tank_75", "shelf_large", "salt_40" if stage > 1 else "tank_40"][k % 4]
		if full:
			type = ["shelf_large", "tank_125", "salt_40", "shelf_large", "reef_150", "tank_75", "shelf_large", "reef_90", "jelly_30", "shark_300"][k % 10]
		var f := {"uid": Game.next_uid(), "type": type, "slot": sl.id}
		if Data.FIXTURES[type].kind == "tank":
			f.tank = Game.new_tank_data(type)
		else:
			f.shelf = Game.new_shelf_data(type)
		Game.fixtures.append(f)
		main._spawn_fixture(f)
		k += 1
	main.rebake_nav()

func _reserve() -> float:
	var r := 60.0
	for b in Game.unpaid_bills():
		r += b.amount
	for k in Game.accrued:
		r += Game.accrued[k]
	return r

var self_t := 0.0
func _process(d: float) -> void:
	if not main.world_ready:
		return
	var reg = main.register
	if reg.cashier == null and reg.cust != null:       # serving by hand: a little slower than staff
		self_t += d
		if self_t > 1.3:
			self_t = 0.0
			reg._cashier_step()
	if main.report_shown:
		main.report_shown = false
		var t: Dictionary = Game.today
		var run: float = t.revenue - t.stock_spent + invested - t.wages - t.bills_paid
		print("DAY %2d  served %3d  sales %6.0f  stock %5.0f  wages %3.0f  bills %4.0f  day profit %6.0f  invested %5.0f  cash %6.0f  lvl %d  rep %3.0f  %s" % [Game.day, t.customers,
			t.revenue, t.stock_spent - invested, t.wages, t.bills_paid, run, invested, Game.money, Game.level(), Game.reputation, ", ".join(bought)])
		var sn: int = int(Game.stats.get("snacks_sold", 0)) - snack_seen
		snack_seen += sn
		print("      snacks sold %d, about $%.0f in, $%.0f spent on stock" % [sn, sn * 1.6, snack_cost])
		snack_cost = 0.0
		invested = 0.0
		bought = []
		if endgame and Game.day % 5 == 0:
			main.save_now()
		if endgame and complete_on > 0 and Game.day >= complete_on + 3:
			for t2 in main.tanks:
				t2.process_mode = Node.PROCESS_MODE_INHERIT
			main.save_now()
			print("DAY saved")
			get_tree().quit()
			return
		if Game.day >= days:
			if OS.get_environment("FULL") == "1":
				for t2 in main.tanks:
					t2.process_mode = Node.PROCESS_MODE_INHERIT
				main.save_now()
			get_tree().quit()
			return
		main.hud.report_open = false
		main.hud.close_panel()
		main.report_shown = true
		main.sleep_and_start_next_day()
		return
	if Game.closing:
		return
	var h := int(Game.minutes / 30.0)
	if h == last_hour:
		return
	last_hour = h
	if Game.minutes >= Game.OPEN_MIN and Game.minutes < Game.CLOSE_MIN and not Game.store_open:
		Game.set_open(true)
	if Game.minutes >= Game.CLOSE_MIN and Game.store_open:
		Game.set_open(false)
		return
	for b in Game.unpaid_bills():
		Game.pay_bill(b)
	if Game.day >= 2 and Game.staff_count("cashier") == 0 and Game.money > 150:
		Game.hire("cashier")
	if endgame:
		for st in ["aquarist", "stocker"]:
			if Game.money > 1500 and Game.staff_count(st) == 0:
				Game.hire(st)
	_tend(h == 16)
	_restock()
	if stage == 0:
		_invest()

func _tend(morning: bool) -> void:
	for t in main.tanks:
		t.process_mode = Node.PROCESS_MODE_DISABLED      # tanks are looked after perfectly here
		for f in t.fish_nodes:
			f.process_mode = Node.PROCESS_MODE_DISABLED
		t.td.dirt = 5.0
		t.td.algae = 0.0
		for f in t.td.fish:
			f.hunger = 0.0
			f.health = 100.0
			f.sick = false
		if endgame:      # surplus babies are given away, a tank full of snails sells nothing
			var n: Dictionary = t.species_counts()
			for sp in n:
				if int(n[sp]) > 24:
					t.take_fish(sp, int(n[sp]) - 24)
		if morning:
			Game.today.water_changes += 1

func _restock() -> void:
	for sh in main.shelves:
		for i in range(sh.sd.slots.size()):
			var s: Dictionary = sh.sd.slots[i]
			if s.pid == "" or (int(s.count) == 0 and Game.backstock.get(s.pid, 0) <= 0 and not _buy_box(s.pid)):
				var pid := _new_product()
				if pid == "" or (Game.backstock.get(pid, 0) <= 0 and not _buy_box(pid)):
					continue
				s.pid = pid
				s.count = 0
			if int(s.count) < Data.slot_capacity(s.pid):
				if Game.backstock.get(s.pid, 0) <= 0 and int(s.count) <= Data.slot_capacity(s.pid) / 3:
					_buy_box(s.pid)
				var n: int = sh.add(i, s.pid, int(Game.backstock.get(s.pid, 0)))
				Game.backstock[s.pid] = int(Game.backstock.get(s.pid, 0)) - n
	_snacks()
	for t in main.tanks:
		var have: Dictionary = t.species_counts()
		var ids := []
		for sp in Data.FISH:
			var f: Dictionary = Data.FISH[sp]
			if Game.is_unlocked(f.lic) and f.get("water", "fresh") == t.spec.water and t.can_add_fish(sp) == "":
				ids.append(sp)
		ids.shuffle()
		for sp in have.keys() + ids:
			var f: Dictionary = Data.FISH[sp]
			if have.size() >= 5 and not have.has(sp) or int(have.get(sp, 0)) > int(f.batch) / 2:
				continue
			var cost := Game.unit_order_cost("fish", sp)
			if t.bioload() + f.size * f.batch > t.spec.cap * 1.1 or Game.money < cost + 40.0 or t.can_add_fish(sp) != "":
				continue
			Game.spend(cost, "stock_spent")
			for k in range(int(f.batch)):
				t.add_fish(sp)
			have = t.species_counts()

## Every row of the machine filled, each with a snack of its own.
var snack_cost := 0.0
var snack_seen := 0
func _snacks() -> void:
	for v in main.vendors:
		var used := {}
		for q in v.sd.slots:
			if int(q.count) > 0:
				used[q.pid] = true
		for i in range(v.sd.slots.size()):
			var s: Dictionary = v.sd.slots[i]
			if int(s.count) > 2:
				continue
			var pid: String = s.pid
			if pid == "":
				for k in Data.PRODUCTS:
					if Data.PRODUCTS[k].cat == "Snacks" and not used.has(k):
						pid = k
						break
			if pid == "":
				continue
			used[pid] = true
			if int(Game.backstock.get(pid, 0)) <= 0:
				var was := Game.money
				if not _buy_box(pid):
					continue
				snack_cost += was - Game.money
			var n: int = v.add(i, pid, int(Game.backstock.get(pid, 0)))
			Game.backstock[pid] = int(Game.backstock.get(pid, 0)) - n

func _buy_box(pid: String) -> bool:
	var c := Game.unit_order_cost("product", pid)
	if Game.money < c + 40.0:
		return false
	Game.spend(c, "stock_spent")
	Game.backstock[pid] = int(Game.backstock.get(pid, 0)) + int(Data.PRODUCTS[pid].box)
	return true

func _new_product() -> String:
	var used := {}
	for sh in main.shelves:
		for s in sh.sd.slots:
			used[s.pid] = true
	var best := ""
	var bv := 0.0
	for pid in Data.PRODUCTS:
		var p: Dictionary = Data.PRODUCTS[pid]
		if used.has(pid) or p.cat == "Snacks" or not Game.is_unlocked(p.lic):
			continue
		var c: float = Game.unit_order_cost("product", pid)
		if Game.backstock.get(pid, 0) > 0:
			return pid
		var v: float = (p.price - p.cost)
		if c < Game.money * 0.4 and v > bv:       # dearest thing it can comfortably afford
			bv = v
			best = pid
	return best

func _invest() -> void:
	var opts := []
	for sl in Data.get_slots(Game.expansion):
		if not main.slot_taken(sl.id):
			var tanks_n: int = main.tanks.size()
			var type := "shelf_small" if main.shelves.size() < tanks_n * 2 else ("tank_75" if Game.is_unlocked("lic_equipment") else "tank_40")
			if Game.is_unlocked("lic_reef") and type.begins_with("tank") and tanks_n % 2 == 0:
				type = "salt_40"
			opts.append(["fixture", type, float(Data.FIXTURES[type].cost), sl.id])
			break
	for u in (Data.UPGRADES.keys() if endgame else ["advertising", "store_music", "comfy_queue"]):
		if Game.upgrade_level(u) < Data.UPGRADES[u].max and Game.level() >= Data.UPGRADES[u].level:
			opts.append(["upgrade", u, Game.upgrade_cost(u), ""])
	for l in Data.LICENSES:
		if (l != "lic_shark" or endgame) and not Game.licenses.has(l) and Game.level() >= Data.LICENSES[l].level:
			opts.append(["license", l, float(Data.LICENSES[l].cost), ""])
	if Game.expansion < 3 and Game.level() >= Data.EXPANSIONS[Game.expansion].level:
		opts.append(["expansion", "expansion %d" % (Game.expansion + 1), float(Data.EXPANSIONS[Game.expansion].cost), ""])
	opts.sort_custom(func(a, b): return a[2] < b[2])
	if endgame:      # like a sensible player: fill the room, then save up for the next expansion, then the extras
		var prio := {"fixture": 0, "expansion": 1, "license": 2, "upgrade": 3}
		opts.sort_custom(func(a, b): return a[2] < b[2] if prio[a[0]] == prio[b[0]] else prio[a[0]] < prio[b[0]])
		if Game.day <= 6 and opts.size() > 1 and opts[0][0] == "expansion":
			opts.append(opts.pop_front())
	if opts.is_empty() and endgame and complete_on == 0 and Game.expansion == 3:
		complete_on = Game.day
		print("DAY everything bought on day %d" % Game.day)
	if opts.is_empty() or Game.money < opts[0][2] * 1.15 + _reserve():
		return
	var o: Array = opts[0]
	var before := Game.money
	match o[0]:
		"fixture":
			Game.spend(o[2], "stock_spent")
			var f := {"uid": Game.next_uid(), "type": o[1], "slot": o[3]}
			if Data.FIXTURES[o[1]].kind == "tank":
				f.tank = Game.new_tank_data(o[1])
			else:
				f.shelf = Game.new_shelf_data(o[1])
			Game.fixtures.append(f)
			main._spawn_fixture(f)
			main.rebake_nav()
			invested += o[2]
		"upgrade": Game.buy_upgrade(o[1])
		"license": Game.buy_license(o[1])
		"expansion": Game.buy_expansion()
	if Game.money < before:
		bought.append("%s $%d" % [o[1], int(o[2])])

extends Node
## (run with --fixed-fps 60) Parents and their young: only the kinds that really do it, the right parent, the right length of time.
var bad := 0
var t
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func put(sp: String, sex: String) -> Dictionary:
	var f := Game.new_fish(sp)
	f.sex = sex
	f.hunger = 5.0
	t.td.fish.append(f)
	return f

func family(sp: String, sexes := "mf", age := 0.0, others := 3) -> void:
	t.td.fish = []
	t.td.eggs = []
	for c in sexes:
		put(sp, c)
	for i in others:
		put("platy", "f")
	t.rebuild_contents()
	var pl: Array = t.egg_place(String(Data.BREED[sp].get("spot", "floor")))
	t._add_fry(sp, 6, pl[0], {"ox": pl[1].x, "oy": pl[1].y, "oz": pl[1].z})
	for f in t.td.fish:
		if Game.is_fry(f):
			f.age = age * float(Data.BREED[sp].grow)

func nodes(fry: bool, sp: String) -> Array:
	return t.fish_nodes.filter(func(x): return is_instance_valid(x) and x.data.sp == sp and Game.is_fry(x.data) == fry)

func run(secs: float, each := Callable()) -> void:
	for i in int(secs * 60):
		await get_tree().process_frame
		if each.is_valid():
			each.call()

func _ready() -> void:
	seed(3)
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	t = main.tanks[0]
	main.player.global_position = t.to_global(Vector3(0, 0, 1.4)) * Vector3(1, 0, 1) + Vector3(0, main.player.global_position.y, 0)
	main.player.set_physics_process(false)
	Game.minutes = 11 * 60
	# who does it at all
	var carers := Data.BREED.keys().filter(func(k): return BroodCare.OF.has(k))
	carers.sort()
	ok(carers == ["angelfish", "betta", "discus", "dwarf_gourami", "kribensis", "pearl_gourami", "ram"], "guarding fry: %s" % [carers])
	for sp in ["guppy", "platy", "zebra_danio", "cory", "yellow_lab", "clownfish"]:
		family(sp)
		ok(not t.broods.busy(sp) and t.broods.who(sp) == "", "%s guards its fry" % sp)
	var part := OS.get_environment("PART")
	var mine: Array = carers if part == "" else ([] if part == "3" else carers.filter(func(k): return carers.find(k) % 3 == int(part)))
	for sp in mine:
		var age: float = BroodCare.OF[sp].until * 0.75
		var seen := {"near": 0.0, "n": 0, "guard": 0, "carry": 0, "chase": 0, "out": 0, "hidden": 0, "jump": 0.0}
		var was := {}
		var other := {}
		family(sp, "mf", age)
		ok(t.broods.busy(sp), "%s isn't minding its fry" % sp)
		ok(t.broods.who(sp) == ("both parents" if BroodCare.OF[sp].who == "both" else "the father"), "%s: minded by %s" % [sp, t.broods.who(sp)])
		var watch := func():
			for g in t.broods.groups.values():
				if g.cargo != null and is_instance_valid(g.cargo):
					seen.carry += 1
				if g.foe != null:
					seen.chase += 1
				for x in g.fry:
					if is_instance_valid(x):
						seen.near += x.position.distance_to(g.mid)
						seen.n += 1
						seen.hidden += int(not x.visible)
						seen.out += int(absf(x.position.x) > t.W * 0.5 or absf(x.position.z) > t.D * 0.5 or x.position.y > t.water_h or x.position.y < t.floor_y() - 0.01)
						if was.has(x) and x.visible:
							seen.jump = maxf(seen.jump, x.position.distance_to(was[x]))
						was[x] = x.position
				for x in [g.lead, g.guard] + g.fry:
					if x != null and is_instance_valid(x) and not x.state in ["guard", "brood"]:
						other[x.state] = int(other.get(x.state, 0)) + 1
				seen.guard += int(g.lead != null and g.lead.state == "guard") + int(g.guard != null and g.guard.state == "guard")
		await run(5.0)
		was.clear()
		await run(22.0, watch)
		var L: float = nodes(false, sp)[0].L
		var per: int = 2 if BroodCare.OF[sp].who == "both" else 1
		var near: float = seen.near / maxf(seen.n, 1) / L
		print("%s: fry %.2f lengths from their parent, on guard %.0f%%, carried %.1f s, chasing %.1f s, biggest step %.3f m %s" % [sp, near, 100.0 * seen.guard / (22.0 * 60 * per), seen.carry / 60.0, seen.chase / 60.0, seen.jump, other])
		ok(near < 1.6, "%s: the fry aren't with their parent (%.2f lengths)" % [sp, near])
		ok(seen.guard > 22.0 * 60 * per * 0.6, "%s: hardly on guard" % sp)
		ok(seen.out == 0, "%s: fry outside the water %d times" % [sp, seen.out])
		ok(seen.jump < 0.05, "%s: a fry jumped %.3f m" % [sp, seen.jump])
		ok(not (BroodCare.OF[sp].fetch and seen.carry == 0), "%s never fetched a stray" % sp)
		ok(BroodCare.OF[sp].fetch or seen.hidden == 0, "%s: a fry vanished" % sp)
		# later they're on their own, all of them visible
		for f in t.td.fish:
			if Game.is_fry(f):
				f.age = (BroodCare.OF[sp].until + 0.05) * float(Data.BREED[sp].grow)
		await run(9.0)
		ok(not t.broods.busy(sp) and t.broods.groups.is_empty(), "%s never stops guarding" % sp)
		ok(nodes(true, sp).all(func(x): return x.visible and x.state != "brood"), "%s: the young ones don't leave home" % sp)
		ok(nodes(false, sp).all(func(x): return x.state != "guard"), "%s: parents still on guard" % sp)
	if part in ["0", "1", "2"]:
		done()
		return
	# the first days: a bunch where the eggs were
	for sp in ["kribensis", "angelfish"]:
		family(sp, "mf", 0.0)
		await run(8.0)
		for x in nodes(true, sp):
			ok(not x.visible or x.position.distance_to(Vector3(x.data.nx, x.data.ny, x.data.nz)) < 0.09, "%s: a newborn is %.2f m from the nest" % [sp, x.position.distance_to(Vector3(x.data.nx, x.data.ny, x.data.nz))])
	family("betta", "mf", 0.0)
	t._refresh_eggs()
	ok(t.egg_nodes.size() == 1, "the nest is gone while the larvae still hang in it (%d)" % t.egg_nodes.size())
	for f in t.td.fish:
		if Game.is_fry(f):
			f.age = 20.0
	t._refresh_eggs()
	ok(t.egg_nodes.is_empty(), "the nest stays for good")
	# a father alone; no father, no guard (bubble nesters); parents sold in the middle of it
	family("betta", "f", 0.03)
	ok(not t.broods.busy("betta"), "a betta mother guards")
	family("kribensis", "m", 0.2)
	await run(4.0)
	ok(t.broods.who("kribensis") == "the father", "a widower doesn't carry on")
	t.take_fish("kribensis", 5)
	await run(5.0)
	ok(not t.broods.busy("kribensis") and nodes(true, "kribensis").all(func(x): return x.visible), "orphans are still guarded or have vanished")
	# guarded fry get eaten less
	var left := []
	for guard in ["mf", ""]:
		var alive := 0
		for r in 12:
			t.td.fish = []
			for i in 6:
				put("angelfish", "f" if guard != "" else "m")
			for c in guard:
				put("kribensis", c)
			for i in 8:
				var f := put("kribensis", "m")
				f.age = 1.0
				f.kin = 7
			t.td.court = {}
			for h in 30:
				t._sim_breeding(1.0, 90.0, 0.5)
			alive += t.td.fish.filter(func(f): return Game.is_fry(f)).size()
		left.append(alive)
	print("of 96 fry, 30 hours on: %d with parents, %d without" % left)
	ok(96 - left[0] < (96 - left[1]) * 0.6, "parents don't help: %s" % [left])
	# a mouthful of eggs
	family("yellow_lab", "mf", 0.0, 0)
	t.td.fish = t.td.fish.filter(func(f): return not Game.is_fry(f))
	t.td.fish[1].gravid = 30.0
	t.td.fish[1].gest_total = 30.0
	t.td.fish[1].hunger = 50.0
	t.rebuild_contents()
	t.feed()
	await run(12.0)
	var mum = nodes(false, "yellow_lab").filter(func(x): return x.data.has("gravid"))[0]
	ok(mum.pouch > 0.0 and mum.bites == 0, "a brooding lab eats (%d bites), pouch %s" % [mum.bites, mum.pouch])
	ok("mouthful" in t.breeding_text("yellow_lab"), "text: " + t.breeding_text("yellow_lab"))
	mum.data.erase("gravid")
	await run(0.5)
	ok(mum.pouch == 0.0, "the pouch stays")
	# through a save
	family("angelfish", "mf", 0.2)
	var back = JSON.parse_string(JSON.stringify(t.td.fish))
	t.td.fish = back
	t.rebuild_contents()
	await run(3.0)
	ok(t.broods.busy("angelfish") and t.broods.groups.size() == 1, "a loaded game forgets the family")
	done()

func done() -> void:
	print("PARENTS OK" if bad == 0 else "PARENTS FAIL")
	get_tree().quit(bad)

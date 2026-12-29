extends Node
## (run with --fixed-fps 60) Bullying (fish_temper.gd): only the kinds with evidence do it, only to whom they should, never deadly, and what helps in real life helps.
var bad := 0
var t
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func stock(water: String, list: Array, plants := 0, decor := 0) -> void:
	t.td.water = water
	t.td.fish = []
	for q in list:
		var f := Game.new_fish(q[0])
		if q.size() > 1:
			f.sex = q[1]
		f.erase("age")
		t.td.fish.append(f)
	t.td.plants = []
	for i in plants:
		t.td.plants.append({"id": "anubias", "x": -0.4 + i * 0.06, "z": -0.1, "growth": 1.0, "health": 100.0})
	t.td.decor = []
	for i in decor:
		t.td.decor.append({"id": "skull", "x": -0.4 + i * 0.25, "z": 0.05})

func worst(hours := 8) -> float:
	for h in hours:
		FishTemper.settle(t, t.living_fish(), 1.0)
	var w := 0.0
	for f in t.td.fish:
		w = maxf(w, float(f.get("bullied", 0.0)))
	return w

func many(sp: String, n: int) -> Array:
	var out := []
	for i in n:
		out.append([sp, "m" if i % 2 == 0 else "f"])
	return out

func _ready() -> void:
	seed(7)
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	t = main.tanks[0]
	for sp in FishTemper.OF:
		ok(Data.FISH.has(sp), sp + " is no fish we sell")
	for sp in Data.FISH:
		ok(main.hud._shop_card("fish", sp, "") != null, "card " + sp)
		stock(Data.FISH[sp].water, many(sp, 4) + [["neon_tetra" if Data.FISH[sp].water == "fresh" else "banggai"]], 0, 1)
		var w := worst()
		ok((w > 0.0) == FishTemper.OF.has(sp), "%s: bullying %.2f" % [sp, w])
		if w > 0.0:
			print("%s %.2f" % [sp, w])
	stock("fresh", [["betta", "m"], ["betta", "f"]])
	ok(worst() == 0.0, "a male and a female betta fight")
	stock("fresh", [["betta", "m"], ["betta", "m"]])
	ok(worst() >= FishTemper.HARD, "two male bettas get along")
	stock("salt", many("clownfish", 2))
	ok(worst() == 0.0, "a pair of clownfish fights")
	stock("salt", [["powder_blue_tang"], ["yellow_tang"], ["banggai"]])
	worst()
	ok(FishTemper.suffers(t.td.fish[1]) and not t.td.fish[2].has("bullied"), "powder blue tang: the wrong ones suffer")
	stock("fresh", many("tiger_barb", 3) + many("neon_tetra", 3))
	var few := worst()
	stock("fresh", many("tiger_barb", 10) + many("neon_tetra", 3))
	var lots := worst()
	stock("fresh", many("tiger_barb", 3) + many("neon_tetra", 3), 8, 2)
	var green := worst()
	print("tiger barbs: 3 %.2f, 10 %.2f, 3 with cover %.2f" % [few, lots, green])
	ok(few > lots and few > green, "company or cover doesn't calm tiger barbs")
	# a bad week together: worn down, never dead of it; better soon after
	stock("fresh", many("betta", 4).map(func(q): return ["betta", "m"]))
	for h in 24 * 7:
		t.td.dirt = 0.0
		t.td.algae = 0.0
		for f in t.td.fish:
			f.hunger = 10.0
			f.sick = false
		t.sim(1.0)
	var low := 100.0
	for f in t.td.fish:
		low = minf(low, f.health)
		ok(not f.dead, "bullied to death")
	ok(low < 70.0 and low >= 50.0, "after a week of fighting: health %.0f" % low)
	t.rebuild_contents()
	main.hud.open_tank(t)
	# they really go for each other
	var seen := 0
	var wrong := 0
	var tab := {}
	stock("fresh", [["betta", "m"], ["betta", "m"], ["betta", "f"], ["neon_tetra"], ["neon_tetra"]])
	worst()
	t.rebuild_contents()
	for k in 60 * 90:
		await get_tree().process_frame
		for f in t.fish_nodes:
			if is_instance_valid(f) and f.state == "chase" and is_instance_valid(f.focus) and not tab.has([f, f.habit_n]):
				tab[[f, f.habit_n]] = 1
				seen += 1
				if f.data.sp != "betta" or f.focus.data.sp != "betta" or Game.fish_sex(f.focus.data) != "m":
					wrong += 1
	print("chases in a minute and a half: ", seen)
	ok(seen >= 2 and wrong == 0, "chases %d, of the wrong ones %d" % [seen, wrong])
	t.td.fish.remove_at(1)
	ok(worst(24) == 0.0, "still upset a day after the bully left")
	print("TEMPER OK" if bad == 0 else "TEMPER FAIL")
	get_tree().quit(bad)

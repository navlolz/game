extends Node
## (run with --fixed-fps 60) Schooling: only for the kinds that do it; close and all one way when new or frightened, loose when settled; never on top of each other.
var bad := 0
var t
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

## [how much they face one way 0..1, mean distance to the nearest other in body lengths, mean spread in body lengths, share of touching pairs]
func look(sp: String) -> Array:
	var way := Vector3.ZERO
	var near := 0.0
	var mid := Vector3.ZERO
	var fs := []
	for f in t.fish_nodes:
		if is_instance_valid(f) and f.data.sp == sp:
			fs.append(f)
			mid += f.position / 1.0
	mid /= fs.size()
	var spread := 0.0
	var touch := 0
	for f in fs:
		var d: Vector3 = -f.global_basis.z
		way += Vector3(d.x, 0, d.z).normalized()
		var best := INF
		for o in fs:
			if o != f:
				best = minf(best, f.position.distance_to(o.position))
		near += best / f.L
		touch += int(best < f.L * 0.22)
		spread += f.position.distance_to(mid) / f.L
	var n := float(fs.size())
	return [way.length() / n, near / n, spread / n, touch / n]

func watch(sp: String, secs: float) -> Array:
	var sum := [0.0, 0.0, 0.0, 0.0]
	var k := 0
	for i in int(secs * 60.0):
		await get_tree().process_frame
		if i % 10 == 0:
			var l := look(sp)
			for q in 4:
				sum[q] += l[q]
			k += 1
	return sum.map(func(x): return snappedf(x / k, 0.01))

func stock(sp: String, n: int) -> void:
	t.td.water = Data.FISH[sp].water
	t.td.fish = []
	for i in n:
		var f := Game.new_fish(sp)
		f.hunger = 5.0
		t.td.fish.append(f)
	t.td.plants = []
	t.td.decor = []
	t._shoals.clear()
	t.rebuild_contents()

func _ready() -> void:
	seed(int(OS.get_environment("SEED")) if OS.get_environment("SEED") != "" else 11)
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	t = main.tanks[0]
	t.td.auto_feed = false
	for sp in Data.FISH:
		ok(Data.FISH[sp].school or not Shoal.ONE_WAY.has(sp), sp + " is no schooling fish")
	for sp in ["neon_tetra", "zebra_danio", "green_chromis"]:
		stock(sp, 12)
		var sh: Shoal = t.shoal(sp)
		for i in 150:
			await get_tree().process_frame
		sh.left = 100.0
		var tight: Array = await watch(sp, 9.0)
		var most := 0
		for f in t.fish_nodes:
			most += int(f.state == "school")
		sh.schooling = false
		sh.excited = 0.0
		sh.left = 1000.0
		for i in 360:
			await get_tree().process_frame
		var loose: Array = await watch(sp, 9.0)
		print("%s  school: one way %.2f near %.2f spread %.2f touching %.2f (%d in it)   shoal: one way %.2f near %.2f spread %.2f touching %.2f" % ([sp] + tight.slice(0, 4) + [most] + loose))
		ok(tight[0] > 0.8, sp + " doesn't turn as one")
		ok(loose[0] < tight[0] - 0.15, sp + " never loosens up")
		ok(tight[2] < loose[2], sp + ": the school is no tighter than the shoal")
		ok(tight[1] > 0.45 and tight[1] < 2.5, sp + ": spacing")
		ok(tight[3] < 0.08 and loose[3] < 0.12, sp + ": swim through each other")
		ok(most >= 9, sp + ": only %d take part" % most)
		sh.scare()
		ok(sh.schooling, sp + " doesn't bunch up when scared")
		for f in t.fish_nodes:
			ok(absf(f.position.x) < t.W * 0.5 and absf(f.position.z) < t.D * 0.5 and f.position.y > 0.0 and f.position.y < t.water_h, sp + " left the tank")
	# left to themselves they do some of both
	stock("neon_tetra", 14)
	var sc := 0
	for i in 60 * 60:
		await get_tree().process_frame
		if i % 60 == 0:
			sc += int(t.shoal("neon_tetra").schooling)
	print("a first minute: schooling %d of 60 s" % sc)
	ok(sc > 5, "hardly ever school")
	for sp in ["angelfish", "oscar", "betta", "discus", "pleco"]:
		stock(sp, 5)
		for i in 60:
			await get_tree().process_frame
			for f in t.fish_nodes:
				ok(f.state != "school", sp + " schools")
	stock("tiger_barb", 10)
	for i in 120:
		await get_tree().process_frame
	ok(not t.shoal("tiger_barb").schooling, "tiger barbs keep company, they don't swim as one")
	stock("neon_tetra", 1)
	for i in 120:
		await get_tree().process_frame
	ok(Shoal.lonely(t, "neon_tetra") and t.fish_nodes[0].state != "school", "a single neon schools")
	stock("neon_tetra", 30)
	var t0 := Time.get_ticks_usec()
	for i in 200:
		for f in t.fish_nodes:
			t.shoal("neon_tetra").brake(f)
	print("COST brake %.3f ms a frame for 30 fish" % ((Time.get_ticks_usec() - t0) / 200000.0))
	print("SCHOOL OK" if bad == 0 else "SCHOOL FAIL")
	get_tree().quit(bad)

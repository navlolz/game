extends Node
## How fast a tank gets dirty, films over and turns green when nobody looks after it.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func _run(t, load: float, plants: int, change_every: int, light := 1, filter := 1) -> Array:
	t.td.fish = []
	var n := 0
	while t.bioload() < load * float(t.spec.cap) and n < 300:
		t.td.fish.append(Game.new_fish("neon_tetra"))
		n += 1
	t.td.plants = []
	for i in plants:
		t.td.plants.append({"id": "java_fern", "growth": 1.0, "x": 0.0, "z": 0.0})
	t.td.dirt = 5.0
	t.td.algae = 0.0
	t.td.bloom = 0.0
	t.td.light = light
	t.td.filter = filter
	var out := []
	for d in 14:
		if change_every > 0 and d > 0 and d % change_every == 0:
			t.water_change()
		for h in 13:
			t.sim(1.0)
			for f in t.td.fish:
				f.hunger = 0.0
				f.health = 100.0
				f.sick = false
				f.dead = false
		for h in 11:
			t.sim(1.0, true)
		out.append([t.td.dirt, t.td.algae, t.td.bloom])
	return out

func _ready() -> void:
	seed(5)
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	get_tree().paused = true
	var t = main.tanks[0]
	var res := {}
	for q in [["full, never cleaned", 1.0, 0, 0], ["full, planted, never", 1.0, 8, 0], ["half, never", 0.5, 0, 0], ["full, weekly change", 1.0, 0, 7], ["full, every 4 days", 1.0, 0, 4], ["full, strong light, never", 1.0, 0, 0, 2]]:
		var r := _run(t, q[1], q[2], q[3], q[4] if q.size() > 4 else 1)
		res[q[0]] = r
		var s := ""
		for d in [0, 2, 4, 6, 9, 13]:
			s += "  d%d %d/%d/%d" % [d + 1, r[d][0], r[d][1], r[d][2]]
		print("%-26s dirt/glass/green%s" % [q[0], s])
	ok(res["full, never cleaned"][3][2] < 5.0, "green water within four days")
	ok(res["full, never cleaned"][13][2] > 30.0, "never gets green, however neglected")
	ok(res["full, every 4 days"].all(func(v): return v[2] < 5.0), "green water in a tank that is looked after")
	ok(res["full, planted, never"][13][2] < res["full, never cleaned"][13][2] * 0.7, "plants don't help")
	ok(res["half, never"][6][2] < 5.0, "a half-full tank turns green in a week")
	print("GREENWATER ", "OK" if bad == 0 else "FAIL")
	get_tree().quit(1 if bad > 0 else 0)

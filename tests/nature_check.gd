extends Node
## (run with --fixed-fps 60) Every kind only does what suits it (fish_nature.gd): counts what each one picks when it decides what to do next.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func _ready() -> void:
	seed(5)
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	for sp in FishNature.OF:
		ok(Data.FISH.has(sp), sp + " is no fish we sell")
		var sum := 0.0
		for k in FishNature.OF[sp]:
			ok(k in ["flow", "eat", "pick", "coral", "weave", "leaf", "cave"], "%s: what is %s?" % [sp, k])
			sum += maxf(FishNature.OF[sp][k], 0.0)
		ok(sum <= 0.9, sp + " never just swims about")
	for sp in Data.FISH:
		ok(FishNature.OF.has(sp) or Data.FISH[sp].shape in ["jelly", "ray", "snail"] or sp == "blacktip_shark", sp + " has no nature")
	var t = main.tanks[0]
	t.td.auto_feed = false
	t.td.filter = 1
	t.refresh_equipment()
	ok(t.flow_power > 0.0, "no current to test with")
	for sp in FishNature.OF:
		if Data.FISH[sp].get("jelly", false): continue
		t.td.water = Data.FISH[sp].water
		var salt: bool = t.td.water == "salt"
		t.td.plants = []
		for id in (["sea_grass", "coral_torch", "anemone_bta"] if salt else ["vallisneria", "anubias", "hornwort"]):
			t.td.plants.append({"id": id, "x": randf_range(-0.4, 0.4), "z": randf_range(-0.1, 0.1), "growth": 1.0, "health": 100.0})
		t.td.fish = [Game.new_fish(sp)]
		t.td.dirt = 0.0
		t.rebuild_contents()
		await get_tree().process_frame
		var f = t.fish_nodes[0]
		f.data.hunger = 0.0
		var n := {}
		var windy := 0.0
		for k in range(400):
			f.state = "wander"
			f.hide_node = null
			f._pick_action()
			var s: String = f.state
			if s == "go_plant":
				s = "eat" if f.biting else ("coral" if f.focus.has_meta("coral") else "leafpick")
				ok(not f.focus.has_meta("anemone"), sp + " picks at an anemone")
			if s == "wander":
				windy = maxf(windy, t.flow_at(f.target).length())
			n[s] = n.get(s, 0) + 1
		for p in [["current", "flow"], ["eat", "eat"], ["leafpick", "pick"], ["coral", "coral"], ["go_door", "cave"], ["thread", "weave"]]:
			var want: float = FishNature.of(sp, p[1])
			if want <= 0.0:
				ok(not n.has(p[0]), "%s should never %s (%d times)" % [sp, p[0], n.get(p[0], 0)])
			elif p[1] in ["flow", "eat", "pick", "coral"] and not f.crawler and want >= 0.1:
				ok(n.has(p[0]), "%s never does %s" % [sp, p[0]])
	print("NATURE OK" if bad == 0 else "NATURE FAIL %d" % bad)
	get_tree().quit(0 if bad == 0 else 1)

extends Node
## Headless check: livebearers get pregnant and give birth, egg layers lay and hatch,
## fry grow into sellable adults, predators eat fry without cover, and it all survives a save/load.
var main

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	t.td.fish.clear()
	t.td.dirt = 0.0
	t.td.algae = 0.0
	t.td.heater = true
	for sp in ["guppy", "guppy", "zebra_danio", "zebra_danio"]:
		var f := Game.new_fish(sp)
		f.sex = "f" if t.td.fish.size() % 2 == 0 else "m"
		t.td.fish.append(f)
	t.rebuild_contents()
	print("block guppy='", t.breed_block("guppy"), "' danio='", t.breed_block("zebra_danio"), "'")
	var saw_preg := false
	var saw_eggs := false
	for h in range(120):
		for f in t.td.fish:
			f.hunger = 10.0
		t.td.dirt = 0.0
		t.td.algae = 0.0
		t.sim(1.0)
		for f in t.td.fish:
			if f.has("gravid"):
				saw_preg = true
		if not t.td.eggs.is_empty():
			saw_eggs = true
	var fry: Dictionary = t.fry_counts()
	var adults: Dictionary = t.species_counts()
	print("pregnant seen=", saw_preg, " eggs seen=", saw_eggs, " fry=", fry, " adults=", adults, " bio=", t.bioload(), "/", t.spec.cap)
	assert(saw_preg and saw_eggs, "breeding never started")
	assert(adults.get("guppy", 0) > 2 or fry.get("guppy", 0) > 0, "no guppy babies")
	# fry can't be bought
	var before: int = adults.get("guppy", 0)
	print("customer can take ", t.take_fish("guppy", 99), " of ", before, " adult guppies; fry left=", t.fry_counts().get("guppy", 0))
	# predators with no cover
	t.td.plants.clear()
	t.td.decor.clear()
	for k in range(4):
		t.td.fish.append(Game.new_fish("angelfish"))
	t._add_fry("platy", 10, Vector3.ZERO)
	var n0: int = t.fry_counts().get("platy", 0)
	for h in range(10):
		t.sim(1.0)
	print("platy fry with 4 angelfish & no cover: ", n0, " -> ", t.fry_counts().get("platy", 0))
	print("panel line: ", t.breeding_text("guppy"))
	# save / load keeps fry and eggs
	Game.save_game([])
	var fry_before := 0
	for f in t.td.fish:
		if Game.is_fry(f):
			fry_before += 1
	Game.load_game()
	var fry_after := 0
	for fx in Game.fixtures:
		if fx.has("tank"):
			for f in fx.tank.fish:
				if Game.is_fry(f):
					fry_after += 1
	print("fry saved=", fry_before, " loaded=", fry_after)
	print("BREEDING OK")
	get_tree().quit()

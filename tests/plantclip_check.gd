extends Node
## Headless check: plants keep clear of every decoration, whichever is added first, and in old saves.
var main

func _worst(t) -> float:
	var w := 0.0
	for p in t.td.plants:
		w = maxf(w, t.plant_overlap(p.id, p.x, p.z))
	return w

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while main.tanks.is_empty():
		await get_tree().process_frame
	var t = main.tanks[0]
	print("tank ", t.W, " x ", t.D)
	var ok := true
	print("starting tank overlap %.3f" % _worst(t))
	var plants := []
	for id in Data.PLANTS:
		if not Data.PLANTS[id].salt:
			plants.append(id)
	for dec in Data.DECOR:
		var worst := [0.0, 0.0, 0.0]
		for order in range(3):
			for rep in range(2):
				t.td.plants = []
				t.td.decor = []
				t.rebuild_contents()
				var chosen := []
				for k in range(4):
					chosen.append(plants[(k * 3 + rep * 5) % plants.size()])
				if order == 0:
					t.add_decor(dec)
					for p in chosen:
						t.add_plant(p)
				elif order == 1:
					for p in chosen:
						t.add_plant(p)
					t.add_decor(dec)
				else:
					# an old save with plants right in the decoration
					t.td.decor.append({"id": dec, "x": 0.1, "z": 0.0, "rot": 0.2})
					for p in chosen:
						t.td.plants.append({"id": p, "x": 0.1, "z": 0.05, "growth": 0.9})
					t.rebuild_contents()
				worst[order] = maxf(worst[order], _worst(t))
		var bad: bool = worst.max() > 0.1
		ok = ok and not bad
		print("%-12s decor first %.3f  plants first %.3f  old save %.3f%s" % [dec, worst[0], worst[1], worst[2], "  <-- BAD" if bad else ""])
	print("PLANTCLIP OK" if ok else "PLANTCLIP FAIL")
	get_tree().quit(0 if ok else 1)

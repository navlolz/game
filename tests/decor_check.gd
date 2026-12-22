extends Node
## Headless check: store decoration (paint, trim, floor, posters), buying, saving and loading, and the new people.
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(5):
		await get_tree().process_frame
	Game.money = 5000.0
	var m0 := Game.money
	var ok := true
	ok = ok and Game.set_decor("wall", "ocean")
	ok = ok and Game.set_decor("trim", "gold")
	ok = ok and Game.set_decor("floor", "oak")
	for i in range(4):
		ok = ok and Game.set_decor("poster", Data.POSTERS.keys()[i], i)
	ok = ok and Game.set_decor("poster", "koi", 7)
	var spent := m0 - Game.money
	if Game.achievements.has("decor_8"):
		for a in Data.ACHIEVEMENTS:
			if a.id == "decor_8":
				spent += float(a.reward)   # the Interior Designer achievement paid out along the way
	var expect := 150.0 + 120.0 + 400.0
	for i in range(4):
		expect += float(Data.POSTERS[Data.POSTERS.keys()[i]].cost)
	expect += float(Data.POSTERS.koi.cost) if not Data.POSTERS.keys().slice(0, 4).has("koi") else 0.0
	# switching back to an owned/free option costs nothing
	var m1 := Game.money
	Game.set_decor("wall", "white")
	Game.set_decor("wall", "ocean")
	var free_switch := is_equal_approx(m1, Game.money)
	await get_tree().process_frame
	await get_tree().process_frame
	# count posters in the store
	var posters := 0
	for n in main.shell.get_children():
		for c in n.get_children():
			if c is MeshInstance3D and c.material_override is StandardMaterial3D and c.material_override.albedo_texture != null:
				posters += 1
	# all poster art renders
	var art_ok := true
	for pid in Data.POSTERS:
		var tex := PosterArt.texture(pid)
		art_ok = art_ok and tex != null and tex.get_width() == PosterArt.W
	# can't afford
	Game.money = 1.0
	var refused := not Game.set_decor("floor", "walnut")
	Game.money = 1000.0
	# save and load
	main.save_now()
	Game.decor = {"wall": "white", "trim": "marine", "floor": "gray", "posters": {}}
	Game.load_game()
	var loaded: bool = Game.decor.wall == "ocean" and Game.decor.floor == "oak" and Game.decor.posters.size() == 5 \
		and Game.decor_owned.has("poster:koi")
	# people: spawn a customer and check the new body parts exist
	main._spawn_customer()
	var c = main.customers[-1]
	var people_ok: bool = c.knees.size() == 2 and c.body_root.get_child_count() > 8
	print("knees ", c.knees.size(), " parts ", c.body_root.get_child_count())
	print("bought %s spent %.0f (expected %.0f) free switch %s posters on walls %d art %s refused %s loaded %s score %d people %s" % [
		ok, spent, expect, free_switch, posters, art_ok, refused, loaded, Game.decor_score(), people_ok])
	var all_ok: bool = ok and is_equal_approx(spent, expect) and free_switch and posters == 5 and art_ok and refused and loaded and people_ok
	print("DECOR OK" if all_ok else "DECOR FAIL")
	get_tree().quit(0 if all_ok else 1)

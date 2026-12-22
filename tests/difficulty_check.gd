extends Node
## Counts frames: run with --fixed-fps 60.
## New Game asks how hard; the choice changes the numbers, survives saving, and old saves count as Normal.
## Also: a box held through a wall is let go on the player's side of it.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	var press := func(text: String):
		for b in main.hud.main_menu.find_children("*", "Button", true, false):
			if b.is_visible_in_tree() and b.text.begins_with(text):
				b.pressed.emit()
				return true
		return false
	ok(press.call("New Game"), "no New Game button")
	await get_tree().process_frame
	ok(press.call("Back"), "no Back button")
	await get_tree().process_frame
	ok(press.call("New Game"), "menu didn't come back")
	await get_tree().process_frame
	ok(press.call("Hard"), "no Hard button")
	while not main.world_ready:
		await get_tree().process_frame
	ok(Game.difficulty == 2 and Game.money == Data.DIFFICULTY[2].money, "hard not used: %d $%.0f" % [Game.difficulty, Game.money])
	var cost := []
	var rent := []
	var wage := []
	var rep := []
	Game.xp = 40000.0
	for d in range(3):
		Game.difficulty = d
		cost.append(Game.unit_order_cost("product", "flakes"))
		rent.append(Game.rent_for(2))
		wage.append(Game.staff_wage("cashier"))
		Game.reputation = 50.0
		Game.change_rep(-10.0)
		rep.append(Game.reputation)
	for a in [cost, rent, wage]:
		ok(a[0] < a[1] and a[1] < a[2], "not getting harder: %s" % [a])
	ok(rep[0] > rep[1] and rep[1] > rep[2], "reputation: %s" % [rep])
	Game.difficulty = 2
	var d := {}
	Game.save_game([])
	Game.difficulty = 0
	Game.load_game()
	ok(Game.difficulty == 2, "difficulty not saved")
	# wall drop
	var p = main.player
	var i := 0
	for spot in [[Vector3(3.0, 0.1, 5.75), PI], [Vector3(-3.0, 0.1, 5.75), PI], [Vector3(0, 0.1, -8.6), 0.0]]:
		p.set_physics_process(false)
		p.global_position = spot[0]
		p.rotation.y = spot[1]
		p.cam.rotation = Vector3.ZERO
		await get_tree().physics_frame
		await get_tree().physics_frame
		var box = main.box_root.get_child(0)
		main.player.pick_up(box) if main.player.has_method("pick_up") else main.player.hold(box)
		await get_tree().physics_frame
		p.drop()
		for k in range(90):
			await get_tree().physics_frame
		var q: Vector3 = box.global_position
		var z_out: bool = q.z > 6.1 if spot[1] != 0.0 else q.z < -11.0
		ok(not z_out and q.y > -0.2, "box %d went through the wall: %s" % [i, q])
		i += 1
	print("DIFFICULTY OK" if bad == 0 else "DIFFICULTY FAIL")
	get_tree().quit(0 if bad == 0 else 1)

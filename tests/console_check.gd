extends Node
## Dev console commands run without errors and do what they say.
var main

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var dev
	for c in main.get_children():
		if c.has_method("_c_help"):
			dev = c
	assert(dev != null)
	dev.toggle()
	var m0: float = Game.money
	for cmd in ["help", "money 5000", "rep 90", "unlock", "deliver", "time 17:30", "speed 2", "fish tetra",
			"spawn neon tetra 3", "spawn guppy", "dirty 80", "algae 50", "info", "hungry", "feed", "sick", "heal",
			"clean", "customer 2", "bogus", "night", "speed 1"]:
		dev._submit(cmd)
		if cmd == "money 5000":
			print("money ", m0, " -> ", Game.money)
			assert(is_equal_approx(Game.money, m0 + 5000.0))
		await get_tree().process_frame
	print("money at end ", Game.money)
	assert(Game.reputation > 80.0)   # tank events can nudge it a little
	assert(Game.closing)
	print(dev.log_lbl.get_parsed_text().right(600))
	dev.toggle()
	print("CONSOLE OK")
	get_tree().quit()

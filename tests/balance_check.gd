extends Node
## Reputation climbs slowly, levels need the new sales totals, old saves keep their level, costs grow with the store.
func _ready() -> void:
	Game.new_game()
	for i in range(45):
		Game.change_rep(0.6)
	assert(Game.reputation > 55.0 and Game.reputation < 65.0, "one good day")
	for i in range(45 * 60):
		Game.change_rep(0.6)
	assert(Game.reputation == 100.0, "100% can still be reached")
	Game.xp = 899.0
	assert(Game.level() == 1)
	Game.xp = 900.0
	assert(Game.level() == 2 and Game.next_level_xp() == 3600.0)
	# a save from before the change, at old level 6 (400 * 25)
	Game.xp = 10000.0
	Game.save_game([])
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	d.version = 1
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	f.store_string(JSON.stringify(d))
	f.close()
	Game.load_game()
	assert(Game.level() == 6, "old save keeps its level")
	Game.save_game([])
	Game.load_game()
	assert(Game.level() == 6, "and isn't scaled twice")
	var last := 0.0
	Game.hire("cashier")
	for e in range(4):
		Game.expansion = e
		Game.reset_today()
		var r := Game.end_day_finances()
		var cost: float = r.wages + r.rent + r.electric + r.water
		print("expansions %d: wages %d rent %d power %d water %d" % [e, r.wages, r.rent, r.electric, r.water])
		assert(cost > last)
		last = cost
	print("BALANCE OK")
	get_tree().quit()

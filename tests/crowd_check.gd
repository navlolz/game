extends Node
## Advertising and a good name must really bring in more shoppers, and one cashier must keep up with the biggest crowd.
## Run with --fixed-fps 60: on a busy computer the real clock lets too few shoppers by to compare.
var main
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(10):
		await get_tree().process_frame
	Game.xp = 99999
	Game.money = 99999
	Game.reputation = 50
	Game.hire("cashier")
	var a: int = await _count(0)
	Game.reputation = 100
	var b: int = await _count(3)
	print("CROWD served plain ", a, " advertised ", b)
	print("CROWD ", "OK" if b > a * 1.35 else "FAIL")
	get_tree().quit(0 if b > a * 1.35 else 1)

func _count(ads: int) -> int:
	Game.upgrades["advertising"] = ads
	if not Game.store_open:
		Game.set_open(true)
	for i in range(60 * 45):      # settle in
		await _hold()
	var before: int = Game.today.customers
	for i in range(60 * 150):
		await _hold()
	return int(Game.today.customers) - before

func _hold() -> void:
	Game.minutes = 10 * 60
	for s in main.shelves:
		for sl in s.sd.slots:
			if sl.pid != "":
				sl.count = maxi(int(sl.count), 3)
	await get_tree().process_frame

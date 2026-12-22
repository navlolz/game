extends Node
## Headless check: food floats, sinks slowly, lands on the gravel, and fish chase and eat it.
## Run: godot --headless --path . res://tests/feeding_check.tscn

var main
var tank
var start := 0
var f := 0
var landed_seen := false
var chasing_max := 0
var landed_now := {}
var ground_eaten := 0

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(5):
		await get_tree().process_frame
	tank = main.tanks[0]
	while tank.td.fish.size() > 6:      # a small group, so that some food gets as far as the bottom
		tank._remove_fish_index(0)
	for sp in ["guppy", "guppy", "guppy", "cory", "cory"]:
		tank.add_fish(sp)
	for i in range(30):
		await get_tree().process_frame
	tank.feed()
	start = tank.food_bits.size()
	print("dropped ", start, " bits, fish ", tank.fish_nodes.size(), " water_h ", tank.water_h, " ", tank.td.fish.map(func(x): return x.sp))

func _physics_process(_d: float) -> void:
	if start == 0:
		return
	f += 1
	var chasing := 0
	for fn in tank.fish_nodes:
		if is_instance_valid(fn) and fn.state == "eat":
			chasing += 1
	chasing_max = maxi(chasing_max, chasing)
	for k in landed_now.keys():
		if not is_instance_valid(k) or not tank.food_bits.has(k):
			ground_eaten += 1
			landed_now.erase(k)
	for b in tank.food_bits:
		if is_instance_valid(b) and b.get_meta("landed", false):
			landed_seen = true
			landed_now[b] = true
	if f % 300 == 0 and not tank.food_bits.is_empty():
		var b = tank.food_bits[0]
		print("t=%.0f y=%.3f float=%.2f landed=%s life=%.1f" % [f / 60.0, b.position.y, b.get_meta("float"), b.get_meta("landed"), b.get_meta("life")])
	if f == 120:
		print("after 2s: bits left ", tank.food_bits.size(), " fish chasing ", chasing)
	if f == 60 * 75 or tank.food_bits.is_empty():
		var eaten: int = start - tank.food_bits.size()
		print("after %.1fs: eaten %d of %d, landed seen %s, eaten off the gravel %d, most chasing at once %d" % [f / 60.0, eaten, start, landed_seen, ground_eaten, chasing_max])
		var ok := eaten >= start / 2 and chasing_max >= 3 and ground_eaten > 0
		print("FEEDING OK" if ok else "FEEDING FAIL")
		get_tree().quit(0 if ok else 1)

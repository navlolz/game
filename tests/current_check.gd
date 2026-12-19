extends Node
## Headless check: fish in a tank with each filter type spend time playing in the current and get pushed by it.
var main
var f := 0
var tank
var tier := 1
var counts := {}

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	tank = main.tanks[0]
	_use_filter(1)

func _use_filter(t: int) -> void:
	tank.td.filter = t
	tank.refresh_equipment()
	counts = {"current": 0, "samples": 0, "max_flow": 0.0}

func _process(_d: float) -> void:
	if not main or not main.world_ready or main.tanks.is_empty() or tank == null:
		return
	f += 1
	for fish in tank.fish_nodes:
		if not is_instance_valid(fish):
			continue
		counts.samples += 1
		if fish.state == "current":
			counts.current += 1
		counts.max_flow = maxf(counts.max_flow, tank.flow_at(fish.position).length())
	if f % 3000 == 0:
		print("filter ", tier, " power=", tank.flow_power, " fish-in-current=", "%.0f%%" % (100.0 * counts.current / maxi(counts.samples, 1)),
			" max flow felt=", snappedf(counts.max_flow, 0.001))
		tier += 1
		if tier > 3:
			Game.power_out = true
			tank.refresh_equipment()
			print("power out -> power=", tank.flow_power, " flow at src=", tank.flow_at(tank.flow_src))
			get_tree().quit()
		else:
			_use_filter(tier)

extends Node
## Heater cycles on and off: LED/glow follow the thermostat, and go dark on a power cut.
var main

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var tank = null
	for n in main.find_children("*", "Node3D", true, false):
		if n.has_method("install") and "td" in n and n.get("_heater_timer") != null:
			tank = n
			break
	assert(tank != null, "no tank")
	tank.td.heater = true
	tank.refresh_equipment()
	await get_tree().process_frame
	var seen := {}
	for i in range(4):
		tank._heater_timer = 0.0
		await get_tree().process_frame
		await get_tree().process_frame
		var on: bool = tank.heater_heating
		seen[on] = true
		assert(tank._heater_glow.visible == on, "glow doesn't follow thermostat")
	assert(seen.size() == 2, "heater never toggled")
	tank.heater_heating = true
	Game.power_out = true
	tank.refresh_equipment()
	await get_tree().process_frame
	assert(not tank._heater_glow.visible, "glow on during power cut")
	print("HEATER OK")
	get_tree().quit()

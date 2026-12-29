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
		if n.has_method("install") and "td" in n and n.get("water_temp") != null:
			tank = n
			break
	assert(tank != null, "no tank")
	tank.td.heater = true
	tank.refresh_equipment()
	await get_tree().process_frame
	# the cap and the cord: went missing twice
	var top: MeshInstance3D = tank._heater_cap
	assert(is_instance_valid(top) and top.is_inside_tree() and top.mesh != null, "heater has no cap and cord")
	var box: AABB = top.transform * top.mesh.get_aabb()
	assert(box.end.y > tank.STAND_H + tank.H and box.position.z < -tank.D * 0.5, "cord doesn't leave the tank")
	var seen := {}
	for temp in [27.0, 24.0, 27.0]:
		tank.water_temp = temp
		await get_tree().process_frame
		await get_tree().process_frame
		var on: bool = tank.heater_heating
		seen[on] = true
		assert(on == (temp < 25.0), "thermostat didn't switch at %.1f" % temp)
		assert(tank._heater_glow.visible == on, "glow doesn't follow thermostat")
	assert(seen.size() == 2, "heater never toggled")
	# glass thermometer: the red line rises with the temperature
	tank.td.thermo = true
	tank.refresh_equipment()
	tank.water_temp = 20.0
	tank._update_thermo()
	var lo: float = tank._thermo_col.scale.y
	tank.water_temp = 27.0
	tank._update_thermo()
	assert(tank._thermo_col.scale.y > lo + 0.005, "thermometer line doesn't move")
	tank.heater_heating = true
	Game.power_out = true
	tank.refresh_equipment()
	await get_tree().process_frame
	assert(not tank._heater_glow.visible, "glow on during power cut")
	print("HEATER OK")
	get_tree().quit()

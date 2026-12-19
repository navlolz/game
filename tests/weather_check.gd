extends Node
## Weather: every type rolls and loads, rain makes the street wet, the rain sound and thunder get
## made, lightning flashes, fog only on the right days, customers open umbrellas outside.
var main

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	# rolls cover every type
	var seen := {}
	for k in range(400):
		seen[Game._roll_weather()] = true
	assert(seen.size() == Game.WEATHER.size(), "some weather never rolls: %s" % str(seen.keys()))
	# sunny: dry, no fog
	Game.weather = "sunny"
	Game.minutes = 12 * 60
	for k in range(5):
		await get_tree().process_frame
	assert(Game.rain_now() == 0.0 and not main.env.fog_enabled, "sunny day has rain or fog")
	# storm: rain, wet street, sound, thunder
	Game.weather = "storm"
	Game.rain_force = 1.0
	main.weather_fx.wet = -1.0
	var frames := 0
	while main.weather_fx._beds.size() < 2 and frames < 2000:
		await get_tree().process_frame
		frames += 1
	print("rain sound ready after ", frames, " frames")
	assert(main.weather_fx._beds.size() == 2, "rain sound wasn't made")
	assert(main.weather_fx.wet > 0.9, "street isn't wet in a storm")
	assert(float(main.outdoor_mats[0].get_shader_parameter("wet")) > 0.9, "materials didn't get wet")
	assert(main.weather_fx.rain_p.emitting and main.env.fog_enabled, "no rain particles / haze")
	main.weather_fx.strike()
	frames = 0
	while main.weather_fx._thunder.size() < 3 and frames < 3000:
		await get_tree().process_frame
		frames += 1
	print("thunder ready after ", frames, " frames")
	assert(main.weather_fx._thunder.size() == 3, "thunder wasn't made")
	main.weather_fx._flash_seq = [[0.0, 1.0]]
	await get_tree().process_frame
	await get_tree().process_frame
	assert(main.weather_fx.flash > 0.5, "no lightning flash")
	# customers: umbrella outside, folded inside
	main._spawn_customer()
	var c = main.customers[main.customers.size() - 1]
	c.global_position = Vector3(0, 0, 9.0)
	for k in range(60):
		await get_tree().process_frame
	assert(c.umbrella != null and c.umbrella.visible, "no umbrella in the rain")
	c.global_position = Vector3(0, 0, 2.0)
	for k in range(60):
		await get_tree().process_frame
	assert(not c.umbrella.visible, "umbrella still open inside")
	# rain stops: the street dries slowly
	Game.weather = "partly"
	Game.rain_force = -1.0
	await get_tree().process_frame
	await get_tree().process_frame
	assert(main.weather_fx.wet > 0.5, "dried instantly")
	assert(not main.weather_fx.rain_p.emitting, "still raining")
	# fog
	Game.weather = "foggy"
	Game.minutes = 8 * 60
	for k in range(5):
		await get_tree().process_frame
	assert(main.env.fog_enabled and Game.fog_now() > 0.8, "no fog on a foggy morning")
	# saving keeps the new types
	Game.weather = "storm"
	Game.forecast = ["foggy", "partly", "rainy"]
	var d: Dictionary = Game.call("to_dict") if Game.has_method("to_dict") else {}
	if not d.is_empty():
		Game.weather = "sunny"
		Game.from_dict(d)
		assert(Game.weather == "storm", "weather wasn't saved")
	print("WEATHER OK")
	get_tree().quit()

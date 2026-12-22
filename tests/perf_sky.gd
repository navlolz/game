extends Node
## What the sky costs: frame time with its reflections refreshed every frame, in steps, or not at all.
var main
func _ms(n := 8) -> float:
	for k in range(4):
		await get_tree().process_frame
	var t := Time.get_ticks_usec()
	for k in range(n):
		await get_tree().process_frame
	return (Time.get_ticks_usec() - t) / 1000.0 / n
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	print("SKY as is: %.0f ms" % await _ms())
	main.env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	print("SKY no reflections: %.0f ms" % await _ms())
	main.env.reflected_light_source = Environment.REFLECTION_SOURCE_BG
	main.env.sky.process_mode = Sky.PROCESS_MODE_INCREMENTAL
	print("SKY incremental: %.0f ms" % await _ms())
	main.env.sky.radiance_size = Sky.RADIANCE_SIZE_64
	print("SKY incremental 64: %.0f ms" % await _ms())
	main.env.sky.process_mode = Sky.PROCESS_MODE_QUALITY
	print("SKY quality 64: %.0f ms" % await _ms())
	main.sky_mat.shader = Shader.new()
	main.env.background_mode = Environment.BG_COLOR
	print("SKY plain colour: %.0f ms" % await _ms())
	get_tree().quit()

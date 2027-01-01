extends Node
## Headless: closes the game at the worst moment, while the walking map is being drawn on another thread. The process has
## to end cleanly (exit code 0). SEED picks how long before.
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	for k in range(12):
		main.rebake_nav()
		await get_tree().process_frame
	for k in range(int(OS.get_environment("SEED"))):
		await get_tree().process_frame
	main.rebake_nav()
	print("QUIT OK" if main._drawing.size() > 0 else "QUIT FAIL: nothing was being drawn")
	get_tree().quit()

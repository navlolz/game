extends Node
var main
var f := 0
var dir := ""

func _ready() -> void:
	dir = OS.get_environment("SHOTS_DIR")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.open_computer()

func _process(_d: float) -> void:
	if not main.world_ready:
		return
	f += 1
	if f == 30:
		get_viewport().get_texture().get_image().save_png(dir.path_join("desk.png"))
		main.hud.shop_section = "Filters"
		main.hud.comp_open("Shop")
		main.hud._cart_add("product", main.hud._shop_entries()[0][1])
	if f == 60:
		get_viewport().get_texture().get_image().save_png(dir.path_join("shop.png"))
		print("saved")
		get_tree().quit()

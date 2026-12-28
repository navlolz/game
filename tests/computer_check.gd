extends Node
## Store computer: desktop, every app, shop sections, search and cart.
var main

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var hud = main.hud
	hud.open_computer()
	await get_tree().process_frame
	assert(hud.comp_body.get_child_count() > 0)
	for a in hud.APPS:
		hud.comp_open(a[0])
		await get_tree().process_frame
	hud.upg_section = "Expansion"
	hud.comp_open("Upgrades")
	await get_tree().process_frame
	hud.comp_open("Shop")
	for sec in hud._shop_sections():
		hud.shop_section = sec
		hud._refresh_computer()
		await get_tree().process_frame
		assert(hud.shop_list.get_child_count() > 0, "empty section " + sec)
	hud.shop_search = "tetra"
	hud._fill_shop_list()
	var n: int = hud._shop_entries().size()
	print("search tetra -> ", n)
	assert(n > 0)
	hud._cart_add("fish", hud._shop_entries()[0][1])
	assert(hud.cart.size() == 1)
	hud.comp_open("")
	await get_tree().process_frame
	hud.close_panel()
	for id in Data.PRODUCTS.keys() + Data.FISH.keys() + Data.FIXTURES.keys() + Data.PLANTS.keys() + Data.DECOR.keys():
		assert(Thumbs.path(id) != "", "no photo of " + id)      # run tests/photo_studio.tscn
	print("COMPUTER OK")
	get_tree().quit()

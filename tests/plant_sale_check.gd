extends Node
## Customers can buy grown plants out of a tank; the aquarist replants the spot from storage.
var main
var t
var aq
var f := 0
var pl := "java_fern"

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(10):
		await get_tree().process_frame
	Game.money = 99999
	Game.xp = 99999
	Game.minutes = 9 * 60
	t = main.tanks[0]
	t.td.algae = 0.0
	t.td.dirt = 0.0
	for fd in t.td.fish:
		fd.hunger = 0.0
	assert(t.add_plant(pl))
	t.td.plants[-1].growth = 1.0
	var found := false
	for it in main.available_items():
		if it.id == "plant_" + pl: found = true
	assert(found, "tank plant not offered to customers")
	assert(main.find_tank_with_plant("plant_" + pl) == t)
	for id in ["vallisneria", "amazon_sword"]:
		assert(not t.sellable_plants().has(id) and not t.take_plant(id), "display plants must stay")
	t.keep_plants(true)
	assert(t.sellable_plants().is_empty() and t.plants_kept())
	t.keep_plants(false)
	assert(t.sellable_plants().has("vallisneria"))
	t.keep_plants(true)
	t.td.plants[-1].keep = false
	var n0: int = t.td.plants.size()
	assert(t.take_plant(pl), "couldn't take plant")
	assert(t.td.plants.size() == n0 - 1 and t.plant_nodes.size() == t.td.plants.size())
	Game.backstock["plant_" + pl] = 2
	Game.hire("aquarist")
	for i in range(5):
		await get_tree().process_frame
	for e in main.staff_nodes:
		if e.type == "aquarist": aq = e
	print("sold one; waiting for replant")

func _physics_process(_d: float) -> void:
	if aq == null:
		return
	f += 1
	Game.minutes = 9 * 60
	if t.td.get("sold_spots", []).is_empty():
		assert(int(Game.backstock.get("plant_" + pl, 0)) == 1)
		assert(t.plant_nodes.size() == t.td.plants.size())
		print("PLANTSALE OK at frame ", f)
		get_tree().quit()
	elif f > 60 * 200:
		print("PLANTSALE FAIL ", aq.state)
		get_tree().quit(1)

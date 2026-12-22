extends Node
## Headless check: stock in a stocker's arms or a shopper's basket survives a save, and a stocker
## who's let go mid-trip puts the stock back on the rack.
var main

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(5):
		await get_tree().process_frame
	var ok := true
	Game.xp = 100000.0
	Game.hire("stocker")
	main.refresh_staff()
	await get_tree().process_frame
	Game.set_open(true)
	main._spawn_customer()
	await get_tree().process_frame
	var st = main.staff_nodes[0]
	st.task = {"pid": "flakes", "qty": 5, "shelf": main.shelves[0]}
	st.state = "to_shelf"
	Game.backstock.erase("flakes")
	var c = main.customers[0]
	c.cart.append({"kind": "product", "id": "flakes", "qty": 2, "price": 6.0})
	main.save_now(true)
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.READ)
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	print("saved flakes: ", d.backstock.get("flakes", 0), ", live: ", Game.backstock.get("flakes", 0))
	if int(d.backstock.get("flakes", 0)) != 7 or Game.backstock.has("flakes"):
		ok = false
	st.state = "to_shelf"
	Game.fire(0)
	main.refresh_staff()
	await get_tree().process_frame
	print("after letting the stocker go: ", Game.backstock.get("flakes", 0))
	if int(Game.backstock.get("flakes", 0)) != 5:
		ok = false
	# an algae-covered tank with no heater gets scrubbed, not endless water changes
	var t = main.tanks[0]
	t.td.algae = 100.0
	t.td.dirt = 0.0
	t.td.heater = false
	t.td.fish.clear()
	var task: Dictionary = main.find_tank_task(null)
	print("task for a clean-water algae tank: ", task.get("kind", "none"), " (quality %.0f)" % t.quality())
	if task.get("kind", "") != "scrub":
		ok = false
	print("CARRY OK" if ok else "CARRY FAIL")
	get_tree().quit(0 if ok else 1)

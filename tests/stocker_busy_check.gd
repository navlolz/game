extends Node
## A pile of delivery boxes must not keep the stocker from filling empty shelves,
## and the box with a sold-out product is fetched before the others.
var main
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(10):
		await get_tree().process_frame
	var bad := 0
	for b in main.box_root.get_children():
		b.free()
	Game.backstock.clear()
	for s in main.shelves:
		for i in range(s.sd.slots.size()):
			s.sd.slots[i].pid = "flakes"
			s.sd.slots[i].count = 8
	for id in ["decor_volcano", "gravel_black", "decor_skull"]:
		main.spawn_box({"type": "product", "id": id, "count": 4, "delivery": true}, Vector3(1, 0.3, -3))
	var slots: Array = main.shelves[0].sd.slots
	slots[0].pid = "decor_skull"
	slots[0].count = 0
	Game.backstock["net"] = 5
	var t: Dictionary = main.find_stock_task(null)      # the skull label must stay: its box is here
	if t.kind != "haul" or t.box.content.id != "decor_skull":
		bad += 1
		print("PROBLEM first job ", t)
	slots[1].pid = ""
	slots[1].count = 0
	t = main.find_stock_task(null)
	if t.kind != "stock" or t.pid != "net" or t.slot != 1:
		bad += 1
		print("PROBLEM second job ", t)
	t = main.find_stock_task(null)
	if t.kind != "haul":
		bad += 1
		print("PROBLEM third job ", t)
	print("STOCKER BUSY ", "OK" if bad == 0 else "FAIL")
	get_tree().quit(bad)

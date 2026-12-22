extends Node
## Counts frames: run with --fixed-fps 60.
## Snacks: every one is on the computer, can be ordered there, comes with the truck, and the hired stocker
## carries the boxes to the vending machine and fills it.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)
func in_machine(v, pid: String) -> int:
	var n := 0
	for s in v.sd.slots:
		if s.pid == pid:
			n += int(s.count)
	return n
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	ok("Snacks" in main.hud._shop_sections(), "no Snacks tab on the computer")
	main.hud.shop_section = "Snacks"
	main.hud.shop_search = ""
	var listed := []
	for e in main.hud._shop_entries():
		listed.append(e[1])
	for k in Data.PRODUCTS:
		if Data.PRODUCTS[k].cat == "Snacks":
			ok(k in listed, k + " not on the computer")
			ok(Game.is_unlocked(Data.PRODUCTS[k].lic), k + " needs a licence")
	print("snacks on the computer: ", listed.size())
	Game.money = 5000.0
	Game.xp = 99999.0 if Game.xp is float else 99999
	var v = main.vendors[0]
	for s in v.sd.slots:
		s.pid = ""
		s.count = 0
	for i in range(v.sd.slots.size()):
		v.refresh_slot(i)
	ok(Game.hire("stocker"), "couldn't hire a stocker")
	var want: Array = listed.slice(0, 4)
	var items := []
	for pid in want:
		items.append({"type": "product", "id": pid, "count": 1})
	ok(Game.place_order(items), "order refused")
	Engine.time_scale = 4.0
	for f in range(60 * 200):
		await get_tree().process_frame
		if want.all(func(p): return in_machine(v, p) > 0):
			break
	for pid in want:
		ok(in_machine(v, pid) > 0, "stocker never loaded " + pid)
	var got := want.map(func(p): return in_machine(v, p))
	print("loaded by the stocker: ", got, "  spare boxes ", main.boxes.size() if "boxes" in main else -1)
	# running low: tops the row up from a second box
	for s in v.sd.slots:
		if s.pid == want[0]:
			s.count = 1
	for i in range(v.sd.slots.size()):
		v.refresh_slot(i)
	Game.place_order([{"type": "product", "id": want[0], "count": 1}])
	for f in range(60 * 200):
		await get_tree().process_frame
		if in_machine(v, want[0]) > 3:
			break
	ok(in_machine(v, want[0]) > 3, "stocker didn't top the row up")
	print("SNACK ORDER OK" if bad == 0 else "SNACK ORDER FAIL")
	get_tree().quit(0 if bad == 0 else 1)

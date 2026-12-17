extends Node
## Headless check: hired aquarists and stockers actually go and do their jobs.
var main
var f := 0
var aq
var st
var log_states := {}
var t0_algae := 0.0
var flakes0 := 0
var done_tasks := 0

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(10):
		await get_tree().process_frame
	Game.money = 99999
	Game.minutes = 9 * 60
	Game.hire("aquarist")
	Game.hire("stocker")
	for i in range(5):
		await get_tree().process_frame
	for e in main.staff_nodes:
		if e.type == "aquarist": aq = e
		if e.type == "stocker": st = e
	var t = main.tanks[0]
	t.td.algae = 60.0
	t.td.dirt = 70.0
	for fd in t.td.fish:
		fd.hunger = 80.0
	t0_algae = t.td.algae
	# empty the flakes slot so the stocker has work; flakes wait in the storage rack
	var sh = main.shelves[0]
	sh.sd.slots[0].count = 1
	sh.refresh_slot(0)
	Game.backstock["flakes"] = 20
	main.refresh_storage_vis()
	# a delivery box left on the floor: the stocker should carry it to storage
	main.spawn_box({"type": "product", "id": "pellets", "count": 10, "delivery": true}, Vector3(1.5, 0.3, -3.0))
	print("aq ", aq != null, " st ", st != null)

func _physics_process(_d: float) -> void:
	if aq == null:
		return
	f += 1
	for e in [aq, st]:
		var k: String = e.type + ":" + e.state
		if not log_states.has(k):
			log_states[k] = f
			print("%5d %s  pos %s" % [f, k, e.global_position])
	if f == 60 * 90:
		var t = main.tanks[0]
		var sl = main.shelves[0].sd.slots[0]
		print("tank algae %.0f dirt %.0f hunger %.0f; shelf flakes %d, backstock %s" % [t.td.algae, t.td.dirt, t.avg_hunger(), sl.count, Game.backstock])
		var floor_boxes := 0
		for b in main.box_root.get_children():
			if b.content.id == "pellets":
				floor_boxes += 1
		# the pellets end up in storage or straight on a shelf
		var pellets_on_shelf := 0
		for s2 in main.shelves:
			for sl2 in s2.sd.slots:
				if sl2.pid == "pellets":
					pellets_on_shelf += int(sl2.count)
		print("pellet boxes left on the floor %d, pellets in storage %d, on shelves %d" % [floor_boxes, Game.backstock.get("pellets", 0), pellets_on_shelf])
		var ok: bool = t.td.algae < 30.0 and t.avg_hunger() < 50.0 and int(sl.count) > 5 and floor_boxes == 0 \
			and Game.backstock.get("pellets", 0) + pellets_on_shelf == 10
		print("STAFF OK" if ok else "STAFF FAIL")
		get_tree().quit(0 if ok else 1)

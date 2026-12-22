extends Node
## Stocker shelves new products even when every slot carries an old sold-out label,
## and hauls boxes the player picked up and set down.
var main
var st
var f := 0

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(10):
		await get_tree().process_frame
	Game.money = 99999
	Game.minutes = 9 * 60
	Game.xp = 99999
	Game.hire("stocker")
	for i in range(5):
		await get_tree().process_frame
	for e in main.staff_nodes:
		if e.type == "stocker": st = e
	# every slot: labelled with flakes, sold out; nothing in storage
	Game.backstock.clear()
	for s in main.shelves:
		for i in range(s.sd.slots.size()):
			s.sd.slots[i].pid = "flakes"
			s.sd.slots[i].count = 0
			s.refresh_slot(i)
	for b in main.box_root.get_children():
		b.queue_free()
	main.spawn_box({"type": "product", "id": "gravel_black", "count": 6, "delivery": true}, Vector3(1.5, 0.3, -3.0))
	main.spawn_box({"type": "product", "id": "decor_volcano", "count": 4, "delivery": true}, Vector3(1.0, 0.3, -3.5))
	var b2 = main.spawn_box({"type": "product", "id": "decor_skull", "count": 4}, Vector3(0.5, 0.3, -3.0))
	b2.set_meta("dropped_ms", -60000)      # set down a (real) minute ago
	print("shelves ", main.shelves.size(), " stocker ", st != null)

func _on_shelf(pid: String) -> int:
	var n := 0
	for s in main.shelves:
		for sl in s.sd.slots:
			if sl.pid == pid: n += int(sl.count)
	return n

func _physics_process(_d: float) -> void:
	if st == null:
		return
	f += 1
	Game.minutes = 9 * 60
	if f % 600 == 0:
		print(f, " sand ", _on_shelf("gravel_black"), " volcano ", _on_shelf("decor_volcano"), " skull ", _on_shelf("decor_skull"), " boxes ", main.box_root.get_child_count(), " st ", st.state)
	if _on_shelf("gravel_black") > 0 and _on_shelf("decor_volcano") > 0 and _on_shelf("decor_skull") > 0:
		print("STOCKER OK at frame ", f)
		get_tree().quit()
	elif f > 60 * 300:
		print("STOCKER FAIL")
		get_tree().quit(1)

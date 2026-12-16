extends Node
## Headless check: packing up a stocked shelf boxes its stock instead of refusing.
## Run: godot --headless --path . res://tests/pack_shelf_check.tscn

var main

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(5):
		await get_tree().process_frame
	var sh = main.shelves[0]
	var pids := Data.PRODUCTS.keys()
	sh.add(0, pids[0], Data.slot_capacity(pids[0]))
	sh.add(1, pids[1], 2)
	var want := 0
	for s in sh.sd.slots:
		want += int(s.count)
	var units_before := 0
	for b in main.box_root.get_children():
		if b.content.type == "product":
			units_before += int(b.content.count)
	var shelves_before: int = main.shelves.size()
	main.pack_fixture(sh)
	for i in range(3):
		await get_tree().process_frame
	var got := 0
	var fixture_boxes := 0
	for b in main.box_root.get_children():
		if b.is_queued_for_deletion():
			continue
		if b.content.type == "product":
			got += int(b.content.count)
		elif b.content.type == "fixture":
			fixture_boxes += 1
	var ok: bool = want > 0 and got - units_before == want and fixture_boxes >= 1 and main.shelves.size() == shelves_before - 1
	print("stocked=", want, " boxed=", got, " shelf boxes=", fixture_boxes, " units before=", units_before)
	print("PACK SHELF OK" if ok else "PACK SHELF FAIL")
	get_tree().quit(0 if ok else 1)

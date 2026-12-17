extends Node
## Headless check: items can be taken off a shelf one at a time (or a whole slot) with empty hands,
## and a slot labelled for a product that ran out takes any other product.
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(5):
		await get_tree().process_frame
	var ok := true
	var sh = main.shelves[0]
	var p = main.player
	# the starter shelf has no slot reserved for a product it doesn't have
	for i in range(1, sh.sd.slots.size()):
		if sh.sd.slots[i].pid != "":
			print("slot %d pre-labelled %s" % [i, sh.sd.slots[i].pid]); ok = false
	var before: int = sh.sd.slots[0].count
	# take one flake out with empty hands (E)
	var hit: Vector3 = sh.global_transform * sh.slot_pos(0) if sh.has_method("slot_pos") else Vector3.ZERO
	sh.interact(p, "interact", hit if hit != Vector3.ZERO else sh.global_position)
	var i0: int = sh.slot_at(hit if hit != Vector3.ZERO else sh.global_position)
	print("slot looked at: ", i0, " held: ", p.held.title() if p.held else "nothing")
	if p.held == null or p.held.content.count != 1 or p.held.content.id != sh.sd.slots[i0].pid and sh.sd.slots[i0].pid != "":
		ok = false
	# put it back (E stocks 1), then take the whole slot (F)
	sh.interact(p, "interact", hit if hit != Vector3.ZERO else sh.global_position)
	if p.held != null:
		print("box not used up when putting the item back"); ok = false
	sh.interact(p, "secondary", hit if hit != Vector3.ZERO else sh.global_position)
	print("took all: ", p.held.content.count if p.held else -1, " (slot had ", before, ")")
	if p.held == null or p.held.content.count != before or sh.sd.slots[i0].count != 0 or sh.sd.slots[i0].pid != "":
		ok = false
	p.release_held()
	# a label left on an empty slot doesn't block a different product
	sh.sd.slots[i0] = {"pid": "net", "count": 0}
	if sh.add(i0, "pellets", 2) != 2:
		print("empty labelled slot refused another product"); ok = false
	print("SHELF TAKE OK" if ok else "SHELF TAKE FAIL")
	get_tree().quit(0 if ok else 1)

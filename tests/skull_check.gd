extends Node
## Headless check: both starting skulls fit (even after planting the java ferns), and fish swim around
## decorations instead of through them, entering hiding spots through the doorway.
var main
var t
var f := 0
var worst := 0.0
var worst_who := ""
var hid := 0
var seen_hiding := {}

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(5):
		await get_tree().process_frame
	t = main.tanks[0]
	var ok := true
	for i in range(6):
		t.add_plant("java_fern")
	var box = null
	for b in main.box_root.get_children():
		if b.content.id == "decor_skull":
			box = b
	main.player.pick_up(box)
	var d0: int = t.td.decor.size()
	t.interact(main.player, "interact")
	t.interact(main.player, "interact")
	print("skulls placed: ", t.td.decor.size() - d0, " (plants ", t.td.plants.size(), ")")
	if t.td.decor.size() - d0 != 2:
		ok = false
	for id in ["driftwood", "log", "castle", "rock_cave"]:
		t.add_decor(id)
	for sp in ["neon_tetra", "neon_tetra", "guppy", "guppy", "cory", "cory", "kuhli_loach", "pleco"]:
		if Data.FISH.has(sp):
			t.add_fish(sp)
	if not ok:
		print("SKULL FAIL")
		get_tree().quit(1)

func _physics_process(_d: float) -> void:
	if t == null:
		return
	f += 1
	for fn in t.fish_nodes:
		if not is_instance_valid(fn) or fn.data.dead:
			continue
		if fn.state in ["go_hide", "hiding", "leave_hide"]:
			if fn.state == "hiding" and not seen_hiding.has(fn):
				seen_hiding[fn] = true
				hid += 1
			continue
		var p: Vector3 = fn.position
		# how far the fish's body (half its own clearance) sits inside a decoration
		var pen: float = t.push_out_of_decor(p, fn.L * 0.15).distance_to(p)
		if pen > worst:
			worst = pen
			worst_who = "%s in state %s" % [fn.data.sp, fn.state]
	if f == 60 * 60:
		print("worst penetration into decorations: %.4f m (%s); fish that hid inside: %d" % [worst, worst_who, hid])
		var ok := worst < 0.003 and hid > 0
		print("SKULL OK" if ok else "SKULL FAIL")
		get_tree().quit(0 if ok else 1)

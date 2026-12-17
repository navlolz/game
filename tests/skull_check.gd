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
var skull_in := {}
var skull_cross := 0
var skull_bad := 0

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
		if fn.state in ["go_hide", "hiding", "leave_hide"] and fn.hide_node != null and is_instance_valid(fn.hide_node) \
				and String(fn.hide_node.name).begins_with("Decor_skull"):
			# going in or out of a skull: the fish must cross the skull's surface through the open mouth
			var sz: float = fn.hide_node.get_meta("size", 0.1)
			var lp: Vector3 = fn.hide_node.transform.affine_inverse() * fn.position / sz
			var e := Vector3(lp.x / 0.5, (lp.y - 0.5) / 0.45, (lp.z + 0.05) / 0.55)
			var inside := e.length() < 1.0
			if skull_in.has(fn) and skull_in[fn] != inside:
				skull_cross += 1
				var m := Vector3(lp.x / 0.22, (lp.y - 0.25) / 0.136, (lp.z - 0.36) / 0.099)
				if absf(m.x) > 1.2 or absf(m.y) > 1.3:
					skull_bad += 1
					print("crossed the skull outside the mouth at ", lp)
			skull_in[fn] = inside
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
		print("skull entries/exits: %d, through the skull wall instead of the mouth: %d" % [skull_cross, skull_bad])
		var ok := worst < 0.003 and hid > 0 and skull_bad == 0
		print("SKULL OK" if ok else "SKULL FAIL")
		get_tree().quit(0 if ok else 1)

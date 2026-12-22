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
var skull_last := {}
var skull_swim := 0.0
var skull_who := {}
var unwatched := false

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
	if f % 60 == 1:
		# stand in front of the tank: fish nobody can see take coarser steps (tank.fish_step), and only what
		# the player can see has to be clean
		main.player.global_position = t.approach_point()
		if f > 60 and t.fish_step > 0.0:
			print("the watched tank isn't updating every frame"); unwatched = true
	if f % 900 == 120:
		# send a small fish into a skull, so the test always sees one swimming around inside
		for fn in t.fish_nodes:
			if is_instance_valid(fn) and fn.data.sp == "neon_tetra" and fn.state not in ["go_door", "go_hide", "hiding", "leave_hide"]:
				for k in range(40):
					var hp = t.get_hide_point(fn.L)
					if hp != null and String(hp.node.name).begins_with("Decor_skull"):
						fn._start_hide(hp, 12.0)
						break
				break
	for fn in t.fish_nodes:
		if not is_instance_valid(fn) or fn.data.dead:
			continue
		if fn.state in ["go_hide", "hiding", "leave_hide"] and fn.hide_node != null and is_instance_valid(fn.hide_node) \
				and String(fn.hide_node.name).begins_with("Decor_skull"):
			# going in or out of a skull: the fish must cross the skull's surface through the open mouth
			var sz: float = fn.hide_node.get_meta("size", 0.1)
			var lp: Vector3 = fn.hide_node.transform.affine_inverse() * fn.position / sz
			var e := (lp - AquaBuild.SKULL_CTR) / AquaBuild.SKULL_RAD
			# inside the real (bumpy) shell, not just the egg shape it's built from
			var shell_r: float = (AquaBuild.skull_point(e.normalized()) - AquaBuild.SKULL_CTR).length()
			var inside := (lp - AquaBuild.SKULL_CTR).length() < shell_r
			if skull_in.has(fn) and skull_in[fn] != inside:
				skull_cross += 1
				# allowed only through an opening (eye sockets, mouth slot, broken temple), give or take an edge
				var dn := e.normalized()
				var through := false
				for o in [Vector3.ZERO, Vector3(0.09, 0, 0), Vector3(-0.09, 0, 0), Vector3(0, 0.09, 0), Vector3(0, -0.09, 0),
						Vector3(0.06, 0.06, 0), Vector3(-0.06, 0.06, 0), Vector3(0.06, -0.06, 0), Vector3(-0.06, -0.06, 0)]:
					if AquaBuild._skull_hole((dn + o).normalized()):
						through = true
				if not through:
					skull_bad += 1
					print("crossed the skull wall at ", lp, " dir ", dn)
			skull_in[fn] = inside
			if fn.state == "hiding":
				if skull_last.has(fn):
					skull_swim += fn.position.distance_to(skull_last[fn])
				skull_last[fn] = fn.position
				skull_who[fn.data.sp + " (%.0f cm, skull %.0f cm)" % [fn.L * 100, sz * 100]] = true
		var at_door: bool = fn.state == "go_door" and fn.hide_node != null and is_instance_valid(fn.hide_node) \
			and fn.hide_node.has_meta("roam") and fn.position.distance_to(fn.hide_door) < fn.L * 1.5
		if fn.state in ["go_hide", "hiding", "leave_hide"] or at_door:   # going in through the opening
			if fn.state == "hiding" and not seen_hiding.has(fn):
				seen_hiding[fn] = true
				hid += 1
			continue
		if f < 10:
			continue      # the decorations were just dropped on top of them: give the fish a moment to move
		var p: Vector3 = fn.position
		# how far the fish's body (half its own clearance) sits inside a decoration
		var pen: float = t.push_out_of_decor(p, fn.L * 0.15).distance_to(p)
		if pen > worst:
			worst = pen
			worst_who = "%s in state %s at %s" % [fn.data.sp, fn.state, p]
			for d in t.decor_nodes:
				if t._push_once(p, fn.L * 0.15, d).distance_to(p) < pen * 0.5:
					worst_who += " (inside %s at %s)" % [d.name, d.position]
	if f == 60 * 60:
		print("crowded tank: worst penetration into decorations: %.4f m (%s); fish that hid inside: %d" % [worst, worst_who, hid])
		# now a normal tank with one skull and some plants: a fish sent into it must get in and swim around
		skull_in.clear()
		skull_last.clear()
		skull_swim = 0.0
		t.td.decor = []
		t.rebuild_contents()
	if f == 60 * 60 + 5:   # once the old ones are gone, so the new node gets its proper name
		t.add_decor("skull")
	if f == 60 * 100:
		print("skull entries/exits: %d, through the skull wall instead of the mouth: %d" % [skull_cross, skull_bad])
		print("swam %.2f m inside the skull; fish inside: %s" % [skull_swim, skull_who.keys()])
		print("worst over the whole test: %.4f m (%s)" % [worst, worst_who])
		var ok := not unwatched and worst < 0.003 and hid > 0 and skull_bad == 0 and skull_swim > 0.05
		print("SKULL OK" if ok else "SKULL FAIL")
		get_tree().quit(0 if ok else 1)

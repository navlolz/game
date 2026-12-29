extends Node
## The real fish in the tank reflections: every fish has its copy, copies go when the fish, the tank or the setting goes. (--fixed-fps 60)
var bad := 0
var main
var fm
func ok(c: bool, t: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM: ", t)
func wait(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame
		if fm and is_instance_valid(fm) and fm.is_inside_tree():
			fm._sync()                      # no screen, so nothing asks for a picture
func total() -> int:
	var n := 0
	for s in fm.slots:
		for f in s.fish:
			for k in s.fish[f].sets:
				n += s.fish[f].sets[k].size()
		for f in s.still:
			for k in s.still[f].sets:
				n += s.still[f].sets[k].size()
	return n
func _ready() -> void:
	seed(3)
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
		if fm and is_instance_valid(fm) and fm.is_inside_tree():
			fm._sync()                      # no screen, so nothing asks for a picture
	main.hud.help_panel.visible = false
	fm = main.get_node("FishMirror")
	fm.force = true
	Sfx.gfx.raytrace = true
	Sfx.gfx.effects = 1.0
	var t = main.tanks[0]
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.make_current()
	var c: Vector3 = t.water_root.global_position + t.global_basis * Vector3(0, t.water_h * 0.5, 0)
	cam.global_position = c + t.global_basis * Vector3(0.4, 0.0, 1.2)
	cam.look_at(c)
	await wait(30)
	ok(t.real_mirror, "the tank in front of you should show its real fish")
	ok(fm.drawn > 0, "nothing mirrored")
	ok(fm.slots[0].fish.size() == t.fish_nodes.size(), "copies %d, fish %d" % [fm.slots[0].fish.size(), t.fish_nodes.size()])
	# geometry: the line from the eye to a mirrored fish, bounced off the glass, leads to the fish
	var half: Vector3 = t._mirror.mesh.size * 0.5
	for k in 200:
		var p := Vector3(randf_range(-1, 1) * half.x, randf_range(-1, 1) * half.y, randf_range(-1, 1) * half.z)
		var e := Vector3(randf_range(-0.9, 0.9) * half.x, randf_range(-0.9, 0.9) * half.y, 1.5)
		for pane in 4:
			var ax: int = [0, 0, 1, 2][pane]
			var side: float = [-1.0, 1.0, 1.0, -1.0][pane]
			var v := FishMirror.flipped(p, half, [pane])
			var on := e + (v - e) * ((half[ax] * side - e[ax]) / (v[ax] - e[ax]))
			var n := Vector3.ZERO
			n[ax] = -side
			var off := (v - e).normalized().bounce(n)
			ok(off.dot((p - on).normalized()) > 0.99999, "pane %d mirrors to the wrong place" % pane)
			ok((FishMirror._flip(half, [pane]) * p).distance_to(v) < 1e-4, "matrix and point disagree")
	# fish come and go
	for sp in ["angelfish", "betta", "pleco", "cherry_shrimp", "mystery_snail", "fancy_goldfish", "discus"]:
		t.add_fish(sp)
	await wait(40)
	ok(fm.slots[0].fish.size() == mini(32, t.fish_nodes.size()), "new fish are missing")
	ok(total() == fm.live, "lost track of parts: %d, %d" % [total(), fm.live])
	t.take_fish("neon_tetra", 5)
	await wait(3)
	ok(fm.slots[0].fish.size() == mini(32, t.fish_nodes.size()), "sold fish still in the mirror")
	t.td.fish[0].dead = true
	await wait(120)
	t.remove_dead()
	await wait(3)
	ok(fm.slots[0].fish.size() == mini(32, t.fish_nodes.size()), "dead fish still in the mirror")
	t.rebuild_contents()
	await wait(5)
	ok(fm.slots[0].fish.size() == mini(32, t.fish_nodes.size()) and total() == fm.live, "after rebuilding: %d %d" % [total(), fm.live])
	# what one frame costs with a full tank, in each view
	for v in [Vector3(0.0, 0.05, 1.2), Vector3(-1.6, 0.0, 0.2), Vector3(-0.3, -0.2, 0.7)]:
		cam.global_position = c + t.global_basis * v
		cam.look_at(c)
		await wait(20)
		var us := Time.get_ticks_usec()
		for i in 200:
			fm._sync()
		print("COST %.2f ms a frame, %d fish, %d parts" % [(Time.get_ticks_usec() - us) / 200000.0, t.fish_nodes.size(), fm.drawn])
	# more tanks: the nearest two have it, a third doesn't
	Game.expansion = 3
	main.call("_apply_expansion") if main.has_method("_apply_expansion") else null
	var more := []
	for i in 3:
		var n := {"uid": Game.next_uid(), "type": t.fdata.type, "slot": "at_%d" % (900 + i), "tank": Game.new_tank_data(t.fdata.type)}
		n.tank.fish = [Game.new_fish("guppy"), Game.new_fish("guppy")]
		var node = main.make_fixture(n, t.position + Vector3(0.0, 0.0, 3.0 + i * 0.8), 0.7 * i)
		main.tanks.append(node)
		more.append(node)
	cam.global_position = more[1].global_position + Vector3(0, 1.3, 2.6)
	cam.look_at(more[1].global_position + Vector3(0, 1.0, 0))
	await wait(40)
	ok(main.tanks.filter(func(q): return q.real_mirror).size() == 2, "two tanks should have it: %d" % main.tanks.filter(func(q): return q.real_mirror).size())
	ok(total() == fm.live, "with more tanks: %d %d" % [total(), fm.live])
	Sfx.gfx.effects = 0.7
	await wait(3)
	ok(main.tanks.filter(func(q): return q.real_mirror).size() == 1, "medium settings: one tank")
	for q in more:                                    # sold while it's on show
		main.tanks.erase(q)
		q.queue_free()
	await wait(5)
	ok(total() == fm.live, "tank sold: %d %d" % [total(), fm.live])
	cam.global_position = c + t.global_basis * Vector3(0.4, 0.0, 1.2)
	cam.look_at(c)
	await wait(20)
	ok(t.real_mirror and fm.drawn > 0, "back at the first tank")
	cam.look_at(cam.global_position + t.global_basis * Vector3(0, 0, 5))
	await wait(3)
	ok(fm.live == 0 and not t.real_mirror, "looking away should cost nothing: %d" % fm.live)
	cam.look_at(c)
	var us0 := Time.get_ticks_usec()
	fm._sync()
	print("COST %.2f ms when a tank comes into view" % ((Time.get_ticks_usec() - us0) / 1000.0))
	await wait(3)
	ok(fm.live > 0, "and looking back brings them back")
	Sfx.gfx.raytrace = false
	await wait(20)
	ok(fm.live == 0, "switched off: %d" % fm.live)
	Sfx.gfx.raytrace = true
	await wait(20)
	ok(fm.live > 0, "switched on again")
	main.queue_free()                                  # quitting to the menu in the middle of it
	await wait(3)
	print("FISH MIRROR OK" if bad == 0 else "FISH MIRROR FAIL %d" % bad)
	get_tree().quit()

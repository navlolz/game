extends Node
## Counts frames: run with --fixed-fps 60.
## Loose stones: they get pushed, picked up, spat out, leave hollows, pile up, and always come to rest on the bed.
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func settle(b, n := 600) -> int:
	for k in range(n):
		await get_tree().process_frame
		if b.moving.is_empty():
			return k
	return -1

## Height of the bed averaged over the patch that gets dug.
func around(b, c: Vector3) -> float:
	var sum := 0.0
	for q in range(25):
		sum += b.ground(c.x + (q % 5 - 2) * 0.01, c.z + (int(q / 5.0) - 2) * 0.01)
	return sum / 25.0

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var t = main.tanks[0]
	for f in t.fish_nodes:
		f.set_process(false)
	var b = t.get_bed()
	b.finish_building()
	var n: int = b.count
	print("stones %d, size %.1f mm" % [n, b.size * 1000.0])
	ok(n > 1500, "too few stones")
	var us := Time.get_ticks_usec()
	var c := Vector3(0.12, t.floor_y(), 0.05)
	var before := around(b, c)
	var got: int = b.push(c, 0.05, 0.25)
	ok(got > 20, "push moved only %d" % got)
	var most := 0.0
	for k in range(30):
		us = Time.get_ticks_usec()
		b._process(1.0 / 60.0)
		most = maxf(most, (Time.get_ticks_usec() - us) / 1000.0)
	print("worst frame %.2f ms with %d moving" % [most, got])
	var k: int = await settle(b)
	ok(k >= 0, "stones never came to rest")
	ok(around(b, c) < before - 0.0005, "no hollow left behind (%.4f)" % (b.ground(c.x, c.z) - t.floor_y()))
	# mouthful and spit
	var fish = t.fish_nodes[0]
	fish.position = c + Vector3(0, 0.03, 0)
	var m: Array = b.pick(c, 0.03, 8, fish, Vector3(0, 0, -0.02))
	ok(m.size() == 8 and b.carried.size() == 8, "picked %d" % m.size())
	for q in range(20):
		await get_tree().process_frame
	b.spit(m, fish.position, Vector3(0.1, 0.02, 0))
	ok(b.carried.is_empty() and b.moving.size() >= 8, "not spat out")
	k = await settle(b)
	ok(k >= 0, "spat stones never came to rest")
	# lots of digging in one place never breaks anything
	for q in range(40):
		b.push(c, 0.04, 0.3)
		await get_tree().process_frame
	k = await settle(b, 900)
	ok(k >= 0, "still moving after a lot of digging: %d" % b.moving.size())
	var total := 0
	for q in b.bins:
		total += q.size()
	var rest := 0
	for q in b.hgrid:
		rest += q.size()
	ok(total == n and rest == n, "lost stones: %d in bins, %d resting of %d" % [total, rest, n])
	for i in range(n):
		var p: Vector3 = b.pos[i]
		if absf(p.x) > t.W * 0.5 or absf(p.z) > t.D * 0.5 or absf(p.y - b.ground(p.x, p.z)) > 0.02 or not p.is_finite():
			ok(false, "stone out of place %s" % p)
			break
	# a fresh bed stays plain until every stone lies there (half a bed was a dark band across the tank)
	t.td.substrate = "gravel_black" if t.td.substrate != "gravel_black" else "gravel_blue"
	t.refresh_visuals()
	b = t.get_bed()
	b.set_far(0.0)
	var half := 0
	while b.ready_n < b.count:
		ok(not b.mmi.visible and not b.under_i.visible and not b.wall_i.visible, "stones show while only %d of %d lie there" % [b.ready_n, b.count])
		ok(float(t._sub_mat.get_shader_parameter("loose")) == 0.0 and float(t._sub_mat.get_shader_parameter("deep")) == 0.0, "dark layer shows before the stones")
		half += 1
		b._process(1.0 / 60.0)
	ok(half > 3, "bed was laid at once")
	for q in range(30):
		b._process(1.0 / 60.0)
	b.set_far(0.0)
	ok(b.mmi.visible and b.under_i.visible and is_equal_approx(float(b.mat.get_shader_parameter("grow")), 1.0), "stones never showed")
	# every kind of substrate
	for sub in Data.SUBSTRATE_COLORS:
		t.td.substrate = sub
		t.refresh_visuals()
		b = t.get_bed()
		b.finish_building()
		var vol := 0.0
		for h in b.heights:
			vol += h
		b.push(c, 0.04, 0.2)
		var mm2: Array = b.pick(c + Vector3(0.05, 0, 0), 0.03, 20, fish, Vector3(0, 0, -0.02))
		for q in range(15):
			await get_tree().process_frame
		var low: float = b.ground(c.x + 0.05, c.z)
		b.spit(mm2, c + Vector3(0.05, 0.05, 0), Vector3(0.1, 0, 0))
		for q in range(60):
			await get_tree().process_frame
		ok(await settle(b) >= 0, "%s never settles" % sub)
		var vol2 := 0.0
		for h in b.heights:
			vol2 += h
		ok(absf(vol2 - vol) < maxf(0.02, b.heights.size() * 0.00005),     # under a twentieth of a millimetre on average
			 "%s: volume went from %.3f to %.3f" % [sub, vol, vol2])
		if b.sandy:
			ok(low < t.floor_y() - 0.001, "%s: no pit where the mouthful came from" % sub)
			ok(b.held.is_empty() and b.landing.is_empty(), "sand still in the air")
		print("%s: %d grains of %.1f mm" % [sub, b.count, b.size * 1000.0])
	print("GRAVEL OK" if bad == 0 else "GRAVEL FAIL")
	get_tree().quit(0 if bad == 0 else 1)

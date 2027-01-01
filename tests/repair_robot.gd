extends RefCounted
## Plays a repair with the mouse, at the pace of a person: takes it apart, scrubs every part all round, swaps what is
## broken, puts it back together and switches it on.
static var LEAVE := false     # hands it over without packing it
static var PX := 26.0    # how far the mouse goes in a sixtieth of a second

static func button(r, i: int, down: bool, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = i
	e.pressed = down
	e.position = at
	r._unhandled_input(e)

static func move(r, at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	r._unhandled_input(e)

static func space(r, down: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = KEY_SPACE
	e.pressed = down
	r._unhandled_input(e)

static func secs(host: Node, s: float) -> void:
	await host.get_tree().create_timer(s, false, true).timeout

static func spot(r, p: Dictionary) -> Vector2:
	# a pixel where the part really is under the mouse
	var mid: Vector2 = r.cam.unproject_position(p.node.global_position)
	for k in range(500):
		var q := mid + Vector2.from_angle(k * 2.4) * sqrt(k) * 7.0
		if r._under(q) == p:
			return q
	return Vector2.INF

static func play(host: Node, r, note := {}) -> bool:
	while not r.ready_to_work:
		await secs(host, 0.05)
	await secs(host, 0.8)
	var tries := 0
	while not r.next_off().is_empty() and not r.all_done():
		tries += 1
		if tries > 60:
			note.stuck = "can't take off " + r.next_off().d.id
			return false
		var at := spot(r, r.next_off())
		if at == Vector2.INF:          # hidden inside: click on the outside
			at = spot(r, r.body())
		if at != Vector2.INF:
			move(r, at)
			button(r, MOUSE_BUTTON_LEFT, true, at)
			button(r, MOUSE_BUTTON_LEFT, false, at)
		await secs(host, 0.45)
	await secs(host, 0.6)
	for p in r.parts:
		if p.done and not p.broken:
			continue
		var at := spot(r, p)
		if at == Vector2.INF:
			note.stuck = "can't click " + p.d.id
			return false
		button(r, MOUSE_BUTTON_LEFT, true, at)
		button(r, MOUSE_BUTTON_LEFT, false, at)
		if r.held != p:
			note.stuck = "didn't pick up " + p.d.id
			return false
		await secs(host, 0.8)
		if p.broken:
			if not r.swap():
				note.stuck = "no spare for " + p.d.id
				return false
		else:
			var t0 := Time.get_ticks_msec()
			note[p.d.id] = await scrub(host, r, p)
			if not p.done:
				note.stuck = "%s stays at %.2f" % [p.d.id, p.map.cleaned()]
				return false
		for k in range(60):
			if r.held == null:
				break
			await secs(host, 0.05)
		await secs(host, 0.5)
	tries = 0
	while not r.can_switch():
		tries += 1
		if tries > 40:
			note.stuck = "can't put back " + str(r.next_on().get("d", {}).get("id", "?"))
			return false
		if not r.next_on().is_empty():
			var at := spot(r, r.next_on())
			if at != Vector2.INF:
				button(r, MOUSE_BUTTON_LEFT, true, at)
				button(r, MOUSE_BUTTON_LEFT, false, at)
		await secs(host, 0.6)
	r._act()
	for k in range(200):
		if r.can_pack():
			break
		await secs(host, 0.05)
	if not r.can_pack():
		note.stuck = "doesn't run"
		return false
	await secs(host, 1.2)
	if LEAVE:
		r.main.hud.close_panel()
		return true
	r._act()
	for k in range(200):
		if r.pack != null and r.pack.taping:
			break
		await secs(host, 0.05)
	# pulls the tape across
	var g = r.pack
	var a: Vector2 = r.cam.unproject_position(g.to_global(Vector3(-g.size.x * 0.5, g.size.y, 0)))
	var b: Vector2 = r.cam.unproject_position(g.to_global(Vector3(g.size.x * 0.55, g.size.y, 0)))
	button(r, MOUSE_BUTTON_LEFT, true, a)
	for k in range(45):
		move(r, a.lerp(b, (k + 1) / 45.0))
		await host.get_tree().physics_frame
	button(r, MOUSE_BUTTON_LEFT, false, b)
	for k in range(120):
		if not is_instance_valid(r) or r.finished:
			return true
		await secs(host, 0.05)
	note.stuck = "packing doesn't end"
	return false

## Zigzags over what is in front, then turns it a quarter and goes on. Returns how many seconds it took.
static func scrub(host: Node, r, p: Dictionary) -> float:
	var used := 0.0
	for side in range(34):
		var b := Rect2(r.cam.unproject_position(p.node.global_position), Vector2.ZERO)
		var box: AABB = p.node.mesh.get_aabb()
		for k in range(8):
			b = b.expand(r.cam.unproject_position(p.node.global_transform * box.get_endpoint(k)))
		var step := 0.0
		var o: Vector3 = r.to_global(r.hold_at)
		step = r.cam.unproject_position(o).distance_to(r.cam.unproject_position(o + r.cam.global_basis.x * r.brush_size(p))) * 1.5
		# a few squirts over what is in front, until all of it is wet (or rinsed)
		space(r, true)
		var c0 := b.get_center()
		for k in range(4 if b.size.length() > 0.0 else 0):
			var q: Vector2 = c0 + [Vector2(-0.2, -0.2), Vector2(0.2, -0.2), Vector2(0.2, 0.2), Vector2(-0.2, 0.2)][k] * b.size
			for m in range(18):
				move(r, r._mouse.lerp(q, 0.3))
				used += 1.0 / 60.0
				await host.get_tree().physics_frame
			if p.done:
				break
		space(r, false)
		var y := b.position.y + step * 0.4 + (1e6 if p.has("rinse") else 0.0)
		var way := 1.0
		while y < b.end.y and not p.done and not p.has("rinse"):
			var x0 := b.position.x if way > 0.0 else b.end.x
			var x := x0
			var down := false
			while absf(x - x0) <= b.size.x and not p.done and not p.has("rinse"):
				var at := Vector2(x, y + sin(x * 0.05) * step * 0.3)
				if not down and r._ray(p, at) != Vector3.INF:
					button(r, MOUSE_BUTTON_LEFT, true, at)
					down = true
				move(r, at)
				x += way * PX
				used += 1.0 / 60.0
				await host.get_tree().physics_frame
			button(r, MOUSE_BUTTON_LEFT, false, Vector2(x, y))
			way = -way
			y += step
		if p.done:
			break
		# turn it: right button and drag
		var c := b.get_center()
		var drag: Vector2 = [Vector2(150, 0), Vector2(150, 0), Vector2(150, 0), Vector2(60, 140), Vector2(0, 160)][side % 5]
		button(r, MOUSE_BUTTON_RIGHT, true, c)
		for k in range(12):
			move(r, c + drag * (k + 1) / 12.0)
			used += 1.0 / 60.0
			await host.get_tree().physics_frame
		button(r, MOUSE_BUTTON_RIGHT, false, c + drag)
		await secs(host, 0.2)
		used += 0.2
	return snappedf(used, 0.1)

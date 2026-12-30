extends Node3D
## Platform hand truck for the back room: load up to eight delivery boxes, push them all to the shop
## floor in one trip and stock straight from it. A big furniture carton takes the space of four boxes.

const CAP := 8
const DECK := Vector2(0.94, 0.88)       # width, depth
const TOP := 0.2                        # height of the deck
const SIZE := Vector3(0.96, 0.9, 1.0)   # what bumps into things
const BODY_BIT := 16                    # only the player and loose boxes bump into a parked one
const REACH := 0.98                     # how far in front of the player it rolls

var main
var pusher = null
var yaw := 0.0
var body: StaticBody3D
var grip: Area3D
var stack: Node3D
var wheels := []
var _roll := 0.0
var _last := Vector3.ZERO
var rattle: AudioStreamPlayer3D
var _speed := 0.0

func setup(p_main) -> void:
	main = p_main
	_build()
	body = StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = SIZE
	cs.shape = sh
	cs.position = Vector3(0, SIZE.y * 0.5 + 0.03, 0.02)
	body.add_child(cs)
	body.collision_layer = BODY_BIT
	body.collision_mask = 0
	add_child(body)
	# what the crosshair finds: the deck and the push bar (the boxes on it are found by themselves)
	grip = Area3D.new()
	for q in [[Vector3(DECK.x, 0.2, DECK.y), Vector3(0, 0.12, 0)], [Vector3(0.7, 0.85, 0.08), Vector3(0, 0.62, 0.47)]]:
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = q[0]
		c.shape = s
		c.position = q[1]
		grip.add_child(c)
	grip.collision_layer = 2
	grip.collision_mask = 0
	grip.monitoring = false
	grip.set_meta("interact", self)
	add_child(grip)
	stack = Node3D.new()
	add_child(stack)
	yaw = rotation.y
	_last = global_position

func _build() -> void:
	var steel := Pen.new()
	var red := Color(0.72, 0.1, 0.09)
	# deck: ribbed blue-grey carpeted top in a rolled steel frame with rubber corner bumpers
	steel.box(Vector3(DECK.x, 0.035, DECK.y), Vector3(0, TOP - 0.0225, 0), red, 0.012)
	for sx in [-1.0, 1.0]:
		steel.box(Vector3(0.03, 0.05, DECK.y - 0.06), Vector3(sx * 0.36, TOP - 0.062, 0), red.darkened(0.35), 0.005)
	var h: Array = []            # push bar: one bent tube with a cross brace
	for p in [[-0.33, TOP], [-0.33, 0.9], [-0.31, 0.965], [-0.25, 0.99], [0.25, 0.99], [0.31, 0.965], [0.33, 0.9], [0.33, TOP]]:
		h.append(Vector3(p[0], p[1], 0.42 + (p[1] - TOP) * 0.07))
	steel.tube(h, 0.016, Color(0.78, 0.79, 0.81), 12)
	steel.tube([Vector3(-0.33, 0.52, 0.442), Vector3(0.33, 0.52, 0.442)], 0.011, Color(0.78, 0.79, 0.81), 10)
	steel.commit(self, Surf.textured(Pen.mat(0.34, 0.45)))
	var soft := Pen.new()
	soft.box(Vector3(DECK.x - 0.05, 0.006, DECK.y - 0.05), Vector3(0, TOP - 0.003, 0), Color(0.13, 0.14, 0.16), 0.002)
	for i in range(11):
		soft.box(Vector3(DECK.x - 0.08, 0.003, 0.014), Vector3(0, TOP + 0.0005, -0.36 + i * 0.072), Color(0.2, 0.21, 0.23))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			soft.box(Vector3(0.06, 0.045, 0.06), Vector3(sx * (DECK.x * 0.5 - 0.015), TOP - 0.0225, sz * (DECK.y * 0.5 - 0.015)), Color(0.06, 0.06, 0.065), 0.014)
	soft.tube([Vector3(-0.2, 0.99, 0.475), Vector3(0.2, 0.99, 0.475)], 0.021, Color(0.07, 0.07, 0.075), 12)
	soft.commit(self, Surf.textured(Pen.mat(0.85)))
	# casters: a fork and a rubber wheel on each corner
	var fork := Pen.new()
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var o := Vector3(sx * 0.36, 0, sz * 0.33)
			fork.box(Vector3(0.07, 0.008, 0.08), o + Vector3(0, TOP - 0.09, 0), Color(0.7, 0.71, 0.73))
			for e in [-1.0, 1.0]:
				fork.box(Vector3(0.005, 0.07, 0.03), o + Vector3(e * 0.024, 0.08, 0), Color(0.7, 0.71, 0.73))
			var w := Pen.new()
			w.at = Transform3D(Basis(Vector3.BACK, PI * 0.5), Vector3.ZERO)
			w.lathe([[0.0, -0.016], [0.044, -0.016], [0.05, -0.01], [0.05, 0.01], [0.044, 0.016], [0.0, 0.016]], Color(0.09, 0.09, 0.1), 18)
			w.lathe([[0.0, -0.018], [0.02, -0.018], [0.02, 0.018], [0.0, 0.018]], Color(0.75, 0.75, 0.72), 6)
			var wn := Node3D.new()
			wn.position = o + Vector3(0, 0.07, 0)
			add_child(wn)
			w.commit(wn, Surf.textured(Pen.mat(0.7)))
			wheels.append(wn)
	fork.commit(self, Surf.textured(Pen.mat(0.35, 0.7)))

# ------------------------------------------------------------------ the load
func boxes() -> Array:
	return stack.get_children().filter(func(b): return not b.is_queued_for_deletion() and int(b.content.count) > 0)

static func _units(b) -> int:
	return 4 if b.content.type == "fixture" else 1

func used() -> int:
	var n := 0
	for b in boxes():
		n += _units(b)
	return n

func has_room(b) -> bool:
	return used() + _units(b) <= CAP

func load_box(b, quiet := false) -> bool:
	if not has_room(b):
		if not quiet:
			Game.emit_signal("notify", "The hand truck is full.", Color(1, 0.8, 0.4))
		return false
	b.content.erase("delivery")
	b.freeze = true
	b.collision_layer = 0 if pusher != null else 2
	b.collision_mask = 0
	b.scale = Vector3.ONE
	if b.get_parent() != null:
		b.get_parent().remove_child(b)
	stack.add_child(b)
	arrange()
	if not quiet:
		Sfx.play("drop", -14.0, 1.15)
	return true

## Furniture cartons lie at the bottom, everything else is stacked two by two on top.
func arrange() -> void:
	var list := boxes()
	var y := TOP
	for b in list:
		if b.content.type == "fixture":
			b.position = Vector3(0, y + b.size.y * 0.5, -0.05)
			b.rotation = Vector3.ZERO
			y += b.size.y + 0.004
	var i := 0
	var tops := [y, y, y, y]
	for b in list:
		if b.content.type != "fixture":
			var k := i % 4
			b.position = Vector3(-0.232 if k % 2 == 0 else 0.232, float(tops[k]) + b.size.y * 0.5, -0.215 if k < 2 else 0.215)
			b.rotation = Vector3(0, sin(float(i) * 2.7) * 0.025, 0)
			tops[k] = float(tops[k]) + b.size.y + 0.003
			i += 1

## A box was picked up or emptied: the ones above settle down.
var _count := 0
func _settle() -> void:
	var n := boxes().size()
	if n != _count:
		_count = n
		arrange()

# ------------------------------------------------------------------ pushing
func get_prompt(player, _hit := Vector3.ZERO) -> String:
	if player.held != null:
		return "[E] Put %s on the hand truck  (%d / %d)" % [player.held.title(), used(), CAP] if has_room(player.held) else "The hand truck is full"
	return "[E] Push the hand truck  (%d / %d loaded)" % [used(), CAP]

func interact(player, action: String, _hit := Vector3.ZERO) -> void:
	if action != "interact":
		return
	if player.held != null:
		var b = player.held
		if not has_room(b):
			load_box(b)      # says it's full
			return
		player.held = null
		load_box(b)
		main.on_held_changed()
	elif pusher == null:
		grab(player)

func _pose(p, y: float) -> Transform3D:
	var bs := Basis(Vector3.UP, y)
	return Transform3D(bs, Vector3(p.global_position.x, 0.0, p.global_position.z) + bs * Vector3(0, 0, -REACH))

## Would the truck hit a wall or furniture standing like this?
func _blocked(xf: Transform3D) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := BoxShape3D.new()
	sh.size = SIZE - Vector3(0.02, 0.1, 0.02)
	q.shape = sh
	q.transform = xf * Transform3D(Basis.IDENTITY, Vector3(0, SIZE.y * 0.5 + 0.09, 0.02))
	q.collision_mask = 1
	return not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

func grab(player) -> void:
	# take it by the handle: the player steps behind the bar, wherever they reached for it from
	var spot := global_position + Basis(Vector3.UP, yaw) * Vector3(0, 0, REACH)
	var from: Vector3 = player.global_position
	var q := PhysicsShapeQueryParameters3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.28
	cap.height = 1.6
	q.shape = cap
	q.collision_mask = 1
	var found := false
	for k in range(4):         # handle side first, then any side with room to stand
		var y: float = yaw + [0.0, PI, PI * 0.5, -PI * 0.5][k]
		spot = global_position + Basis(Vector3.UP, y) * Vector3(0, 0, REACH)
		q.transform = Transform3D(Basis.IDENTITY, Vector3(spot.x, 0.95, spot.z))
		if get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() \
				and not _blocked(Transform3D(Basis(Vector3.UP, y), global_position)):
			yaw = y
			found = true
			break
	if not found:
		Game.emit_signal("notify", "The hand truck is wedged in - make some room around it.", Color(1, 0.8, 0.4))
		return
	pusher = player
	player.global_position = Vector3(spot.x, from.y, spot.z)
	player.rotation.y = yaw
	player.start_pushing(self)
	body.collision_layer = 0
	grip.collision_layer = 0
	for b in boxes():
		b.collision_layer = 0
	follow(0.0)
	Sfx.play("pickup", -10.0, 0.8)

func let_go() -> void:
	if pusher == null:
		return
	pusher.stop_pushing()
	pusher = null
	body.collision_layer = BODY_BIT
	grip.collision_layer = 2
	for b in boxes():
		b.collision_layer = 2
	Sfx.play("drop", -16.0, 0.8)

## Called by the player before every step: the truck swings round toward where they face, as far as
## there is room, and the player's body gets a matching bumper in front.
func follow(delta: float) -> void:
	var diff := wrapf(pusher.rotation.y - yaw, -PI, PI)
	var step := clampf(diff, -6.0 * delta, 6.0 * delta)
	while absf(step) > 0.002:
		if not _blocked(_pose(pusher, yaw + step)):
			yaw = wrapf(yaw + step, -PI, PI)
			break
		step *= 0.5
	var r := Basis(Vector3.UP, yaw - pusher.rotation.y)
	pusher.bumper.transform = Transform3D(r, r * Vector3(0, 0, 0.02 - REACH) + Vector3(0, SIZE.y * 0.5 + 0.1, 0))

## ... and after it, once the player stands where they stand.
func place() -> void:
	global_transform = _pose(pusher, yaw)
	var moved := global_position - _last
	_last = global_position
	var along := moved.dot(-global_transform.basis.z)
	if moved.length() < 1.0:
		_roll -= along / 0.05
		for w in wheels:
			w.rotation.x = _roll
		_speed = lerpf(_speed, moved.length() / maxf(0.001, get_physics_process_delta_time()), 0.2)
	# loose boxes in the way get nudged along
	for b in main.box_root.get_children():
		var l: Vector3 = to_local(b.global_position)
		if absf(l.x) < 0.68 and absf(l.z) < 0.7 and l.y < 1.1 and not b.freeze:
			var out: Vector3 = b.global_position - global_position
			out.y = 0.0
			if out.length() > 0.01:
				b.sleeping = false
				var push: Vector3 = out.normalized() * 1.3
				b.linear_velocity = Vector3(push.x, b.linear_velocity.y, push.z)

func _physics_process(_d: float) -> void:
	_settle()
	if pusher != null:
		_shove()
	if pusher == null:
		_speed = 0.0
	if _speed > 0.15:
		if rattle == null:
			_make_rattle()
		if not rattle.playing:
			rattle.play()
		rattle.volume_db = linear_to_db(clampf(_speed / 4.0, 0.05, 1.0)) - 17.0
		rattle.pitch_scale = 0.75 + _speed * 0.09
	elif rattle != null and rattle.playing:
		rattle.stop()

## Loose boxes in the way slide off to the side the truck pushes them to.
func _shove() -> void:
	for b in main.box_root.get_children():
		if b.freeze or b.collision_layer != 4 or b.global_position.y - global_position.y > 0.7:
			continue
		var p := to_local(b.global_position)
		var over := Vector2(SIZE.x * 0.5 + 0.2 - absf(p.x), SIZE.z * 0.5 + 0.2 - absf(p.z))
		if over.x <= 0.0 or over.y <= 0.0:
			continue
		var out := Vector3(signf(p.x), 0, 0) if over.x < over.y else Vector3(0, 0, signf(p.z))
		if out == Vector3.ZERO:
			out = Vector3.RIGHT
		b.sleeping = false
		var v := global_transform.basis * out * (1.2 + 8.0 * minf(over.x, over.y))
		b.linear_velocity = Vector3(v.x, b.linear_velocity.y, v.z)

## Rubber wheels rolling over tile: a low rumble with a soft tick now and then.
func _make_rattle() -> void:
	var rate := 22050
	var b := PackedFloat32Array()
	b.resize(rate)
	var lo := 0.0
	var lo2 := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	for i in range(rate):
		lo += (rng.randf_range(-1, 1) - lo) * 0.045
		lo2 += (lo - lo2) * 0.12
		var t := fmod(float(i) / rate, 0.25)
		b[i] = lo2 * 2.2 * (0.8 + 0.2 * sin(TAU * i / rate * 4.0)) + lo * 0.9 * exp(-t * 90.0)
	for i in range(400):          # no click where it starts over
		var k := i / 400.0
		b[rate - 400 + i] = lerpf(b[rate - 400 + i], b[0], k)
	rattle = AudioStreamPlayer3D.new()
	rattle.stream = Sfx.make_wav(b, true)
	rattle.bus = "SFX"
	rattle.unit_size = 3.0
	add_child(rattle)

# ------------------------------------------------------------------ storage and saving
## Everything storable goes on the rack in one go. Returns how many boxes went.
func store_all() -> int:
	var n := 0
	for b in boxes():
		if b.content.type == "product":
			Game.backstock[b.content.id] = int(Game.backstock.get(b.content.id, 0)) + int(b.content.count)
			stack.remove_child(b)
			b.queue_free()
			n += 1
	return n

func products() -> int:
	return boxes().filter(func(b): return b.content.type == "product").size()

func to_save() -> Dictionary:
	return {"x": global_position.x, "z": global_position.z, "yaw": yaw}

const START := Vector3(3.3, 0, -6.75)     # against the front wall: clear of the door, the deliveries and the workbench

func from_save(d: Dictionary) -> void:
	var x := float(d.get("x", START.x))
	var z := float(d.get("z", START.z))
	if absf(x - 6.7) < 0.02 and absf(z + 7.3) < 0.02:       # where it used to start: in front of the workbench
		x = START.x
		z = START.z
	if is_finite(x) and is_finite(z) and x > -8.0 and x < main.right_x() and z > -11.0 and z < 30.0:
		position = Vector3(x, 0, z)
		yaw = float(d.get("yaw", 0.0))
	rotation.y = yaw
	_last = position

class_name FixturePlacer
extends Node3D
## Putting shelves, aquariums and snack machines anywhere on the shop floor.
## V picks up the piece you look at (stock, fish and all), a delivered one shows up in front of you as you carry
## its box. It follows the crosshair; the wheel turns it, F gives it a quarter turn, the arrow keys nudge it by a
## couple of centimetres, E puts it down, Q leaves it where it was. It slides flush against walls and neighbours,
## and it never closes off the shop: customers and staff can always walk to everything.

const CELL := 0.15                # the walking map
const BODY := 0.3                 # room a person needs to each side
const REACH := 5.0

var main
var active := false
var node: Node3D = null           # the piece itself, moved live
var box = null                    # the box it comes out of, when it is new
var fdata := {}
var pos := Vector3.ZERO
var yaw := 0.0
var turned := false               # new pieces face you until you turn them yourself
var ok := false
var why := ""
var _home := Transform3D.IDENTITY
var _layers := {}
var _half := Vector2.ONE          # half width, half depth
var _pin = null                   # nudged with the keys: it stays put until you look somewhere else
var _print: MeshInstance3D        # its footprint on the floor
var _arrow: MeshInstance3D
var _red := false
var _map := {}
var _checked := ""
var _why_map := ""
var _wait := 0.0

func setup(p_main) -> void:
	main = p_main
	_print = _flat(Vector2.ONE)
	_arrow = _flat(Vector2(0.5, 0.05))

func _flat(size: Vector2) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var q := PlaneMesh.new()
	q.size = size
	m.mesh = q
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.no_depth_test = false
	m.material_override = mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.visible = false
	add_child(m)
	return m

# ------------------------------------------------------------------ picking up and putting down
func can_move(n) -> bool:
	return n is Node3D and is_instance_valid(n) and (n in main.tanks or n in main.shelves or n in main.vendors)

func start_move(n: Node3D) -> void:
	if active or not can_move(n):
		return
	if main.placer.active:
		main.placer.cancel()
	if main.player.pushing != null:
		main.player.pushing.let_go()
	box = null
	fdata = n.fdata
	yaw = n.rotation.y
	turned = true
	_begin(n)
	Sfx.play("pickup", -8.0)

func start_box(b) -> void:
	if active:
		cancel()
	if main.placer.active:
		main.placer.cancel()
	box = b
	var type: String = b.content.id
	fdata = {"uid": Game.next_uid(), "type": type, "slot": ""}
	if Data.FIXTURES[type].kind == "tank":
		fdata.tank = Game.new_tank_data(type)
	else:
		fdata.shelf = Game.new_shelf_data(type)
	turned = false
	yaw = 0.0
	_begin(main.make_fixture(fdata, Vector3(0, -50, 0), 0.0))

func _begin(n: Node3D) -> void:
	node = n
	active = true
	_home = node.transform
	_pin = null
	_red = false
	_checked = ""
	_why_map = ""
	_layers = {}
	for c in node.find_children("*", "CollisionObject3D", true, false):
		_layers[c] = c.collision_layer
		c.collision_layer = 0
	var f := _foot(node)
	_half = f.half
	(_print.mesh as PlaneMesh).size = _half * 2.0 + Vector2(0.16, 0.16)
	(_arrow.mesh as PlaneMesh).size = Vector2(minf(_half.x, 0.6), 0.05)
	_map = _build_map()
	_follow()

func _end() -> void:
	for c in _layers:
		if is_instance_valid(c):
			c.collision_layer = _layers[c]
	_tint(false)
	active = false
	node = null
	box = null
	_layers = {}
	_map = {}
	_print.visible = false
	_arrow.visible = false

func cancel() -> void:
	if not active:
		return
	var n := node
	var fresh: bool = box != null
	if fresh and is_instance_valid(box):
		box.visible = true
	if fresh:
		_end()
		n.queue_free()
	else:
		n.transform = _home
		n.visible = true
		_end()

func _put_down() -> void:
	_follow()
	_check_way(true)
	if not ok:
		Sfx.play("click", -10.0, 0.6)
		return
	var n := node
	var f := fdata
	var was_box = box
	n.transform = Transform3D(Basis(Vector3.UP, yaw), pos)
	f.x = pos.x
	f.z = pos.z
	f.yaw = yaw
	f.slot = "at_%d" % int(f.uid)
	n.set_meta("slot", f.slot)
	_end()
	main.fixture_placed(n, f, was_box)
	Sfx.play("drop", -6.0, 0.8)

# ------------------------------------------------------------------ where it goes
static func _foot(n: Node3D) -> Dictionary:
	for c in n.find_children("*", "CollisionShape3D", true, false):
		if c.shape is BoxShape3D and c.get_parent().is_in_group("navsrc"):
			var b: BoxShape3D = c.shape
			return {"half": Vector2(b.size.x, b.size.z) * 0.5}
	return {"half": Vector2(0.6, 0.3)}

static func _square(a: float) -> bool:
	return absf(sin(a * 2.0)) < 0.01

func _reach_box(half: Vector2, a: float) -> Vector2:
	var c := absf(cos(a))
	var s := absf(sin(a))
	return Vector2(half.x * c + half.y * s, half.x * s + half.y * c)

func _in_store(p: Vector3) -> bool:
	return p.x > -8.0 and p.x < main.right_x() and p.z > -6.0 and p.z < 6.0

func _follow() -> void:
	var cam: Camera3D = main.player.cam
	var o := cam.global_position
	why = ""
	ok = false
	if not _in_store(o):
		why = "Walk into the store to place it"
		return
	if not turned:
		yaw = snappedf(main.player.rotation.y, PI * 0.5)
	var d := -cam.global_transform.basis.z
	var fd := Vector2(d.x, d.z)
	var dist := REACH
	if d.y < -0.05:
		dist = minf(dist, o.y / -d.y * fd.length())
	fd = fd.normalized() * maxf(dist, _half.y + 0.6)
	var aim := Vector3(o.x + fd.x, 0, o.z + fd.y)
	if _pin != null and aim.distance_to(_pin) > 0.6:
		_pin = null
	if _pin == null:
		pos = _snap(_clamp(aim))
	else:
		pos = _clamp(pos)
	ok = _fits()

func _clamp(p: Vector3) -> Vector3:
	var e := _reach_box(_half, yaw)
	var rx: float = main.right_x()
	return Vector3(clampf(p.x, -7.9 + e.x, rx - 0.1 - e.x), 0, clampf(p.z, -5.9 + e.y, 5.9 - e.y))

## Flush against a wall or a neighbour when it's nearly there anyway.
func _snap(p: Vector3) -> Vector3:
	if not _square(yaw):
		return p
	var e := _reach_box(_half, yaw)
	var rx: float = main.right_x()
	for w in [[0, -7.9 + e.x], [0, rx - 0.1 - e.x], [2, -5.9 + e.y], [2, 5.9 - e.y]]:
		if absf(p[w[0]] - w[1]) < 0.2:
			p[w[0]] = w[1]
	var best := 0.35
	var out := p
	for n in main.fixture_root.get_children():
		if n == node or n.is_queued_for_deletion() or not _square(n.rotation.y - yaw):
			continue
		var h: Vector2 = _reach_box(_foot(n).half, n.rotation.y - yaw)      # its size along our own axes
		var l: Vector3 = (p - n.position).rotated(Vector3.UP, -yaw)
		var gx := absf(l.x) - h.x - _half.x
		var gz := absf(l.z) - h.y - _half.y
		if absf(gx) < 0.22 and gz < -0.1 and absf(gx) < best:      # side by side
			best = absf(gx)
			var z: float = l.z
			for q in [h.y - _half.y, _half.y - h.y, 0.0]:
				if absf(l.z - q) < 0.15:
					z = q
			out = n.position + Vector3((h.x + _half.x + 0.012) * signf(l.x), 0, z).rotated(Vector3.UP, yaw)
		elif absf(gz) < 0.22 and gx < -0.1 and absf(gz) < best:    # back to back
			best = absf(gz)
			var x: float = l.x
			for q in [h.x - _half.x, _half.x - h.x, 0.0]:
				if absf(l.x - q) < 0.15:
					x = q
			out = n.position + Vector3(x, 0, (h.y + _half.y + 0.012) * signf(l.z)).rotated(Vector3.UP, yaw)
	out.y = 0.0
	return _clamp(out)

func _fits() -> bool:
	var e := _reach_box(_half, yaw)
	if absf(pos.x) < 1.25 + e.x and (pos.z + e.y > 4.0 or pos.z - e.y < -4.9):
		why = "Keep the doorway clear"
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(_half.x * 2.0 - 0.02, 1.4, _half.y * 2.0 - 0.02)
	q.shape = sh
	q.transform = Transform3D(Basis(Vector3.UP, yaw), pos + Vector3(0, 0.8, 0))
	q.collision_mask = 1 | 4 | 8 | 16
	var hits := get_world_3d().direct_space_state.intersect_shape(q, 4)
	if hits.is_empty():
		return true
	why = "Something is in the way"
	for h in hits:
		var c = h.collider
		if c.collision_layer & 24:
			why = "You're standing there" if c == main.player else "Someone is standing there"
		elif c.collision_layer & 4:
			why = "A box is in the way"
	return false

# ------------------------------------------------------------------ can everybody still get around?
func _cell(p: Vector3) -> Vector2i:
	return Vector2i(int(floor((p.x + 8.0) / CELL)), int(floor((p.z + 6.0) / CELL)))

func _stamp(grid: PackedByteArray, w: int, h: int, at: Transform3D, half: Vector2) -> void:
	var inv := at.affine_inverse()
	var e := _reach_box(half + Vector2(BODY, BODY), at.basis.get_euler().y)
	var a := _cell(at.origin - Vector3(e.x, 0, e.y)).clamp(Vector2i.ZERO, Vector2i(w - 1, h - 1))
	var b := _cell(at.origin + Vector3(e.x, 0, e.y)).clamp(Vector2i.ZERO, Vector2i(w - 1, h - 1))
	for y in range(a.y, b.y + 1):
		for x in range(a.x, b.x + 1):
			var l := inv * Vector3((x + 0.5) * CELL - 8.0, at.origin.y, (y + 0.5) * CELL - 6.0)
			if absf(l.x) < half.x + BODY and absf(l.z) < half.y + BODY:
				grid[y * w + x] = 1

func _build_map() -> Dictionary:
	var w := int(round((main.right_x() + 8.0) / CELL))
	var h := int(round(12.0 / CELL))
	var grid := PackedByteArray()
	grid.resize(w * h)
	var edge := int(ceil(BODY / CELL))
	for y in range(h):
		for x in range(w):
			if x < edge or y < edge or x >= w - edge or y >= h - edge:
				grid[y * w + x] = 1
	for root in [main.fixture_root, main.register, main.basket_rack, main.decor_root]:
		for c in root.find_children("*", "CollisionShape3D", true, false):
			if not (c.shape is BoxShape3D) or not c.get_parent().is_in_group("navsrc") or node.is_ancestor_of(c):
				continue
			_stamp(grid, w, h, c.global_transform.orthonormalized(), Vector2(c.shape.size.x, c.shape.size.z) * 0.5)
	var m := {"w": w, "h": h, "grid": grid, "goals": []}
	var goals := [["the back room", Vector3(0, 0, -5.3)], ["the till", main.register.customer_spot()],
		["the cash register", main.register.cashier_spot()], ["the baskets", main.basket_rack.to_global(Vector3(0.62, 0, -0.12))]]
	for i in range(1, 4):
		goals.append(["the line at the till", main.register.queue_spot(i)])
	for n in main.fixture_root.get_children():
		if n != node and not n.is_queued_for_deletion():
			goals.append([Data.FIXTURES[n.fdata.type].name, n.approach_point()])
	# (whatever nobody could get to before isn't this piece's fault)
	var seen := _flood(m, grid)
	for g in goals:
		if _near(m, seen, g[1]):
			m.goals.append(g)
	return m

func _flood(m: Dictionary, grid: PackedByteArray) -> PackedByteArray:
	var w: int = m.w
	var h: int = m.h
	var seen := grid.duplicate()
	var c := _cell(Vector3(0, 0, 5.2))
	var todo := PackedInt32Array([c.y * w + c.x])
	seen[todo[0]] = 2
	while not todo.is_empty():       # (the outer cells are always blocked, so no edge checks)
		var next := PackedInt32Array()
		for k in todo:
			for n in [k - 1, k + 1, k - w, k + w]:
				if n >= 0 and n < w * h and seen[n] == 0:
					seen[n] = 2
					next.append(n)
		todo = next
	return seen

## Within a step of the spot counts: people stop as close as they can get.
func _near(m: Dictionary, seen: PackedByteArray, p: Vector3) -> bool:
	var c := _cell(p)
	for y in range(maxi(c.y - 2, 0), mini(c.y + 3, m.h)):
		for x in range(maxi(c.x - 2, 0), mini(c.x + 3, m.w)):
			if seen[y * m.w + x] == 2:
				return true
	return false

func _check_way(now := false) -> void:
	if not ok or _map.is_empty():
		return
	var key := "%.2f %.2f %.2f" % [pos.x, pos.z, yaw]
	if key != _checked and (now or _wait <= 0.0):
		_checked = key
		_wait = 0.12
		_why_map = ""
		var grid: PackedByteArray = _map.grid.duplicate()
		var t := Transform3D(Basis(Vector3.UP, yaw), pos)
		_stamp(grid, _map.w, _map.h, t, _half)
		var seen := _flood(_map, grid)
		if not _near(_map, seen, t * Vector3(0, 0, _half.y + 0.7)):
			_why_map = "Leave room to stand in front of it"
		else:
			for g in _map.goals:
				if not _near(_map, seen, g[1]):
					_why_map = "That would block the way to %s" % g[0]
					break
	if _why_map != "":
		ok = false
		why = _why_map

func _physics_process(delta: float) -> void:
	if not active:
		return
	if not is_instance_valid(node) or (box != null and not is_instance_valid(box)):
		_end()
		return
	_wait -= delta
	_follow()
	_check_way()
	var there := why != "Walk into the store to place it"
	node.visible = there
	if box != null:
		box.visible = not there       # you see the piece itself instead
	_print.visible = there
	_arrow.visible = there
	if not there:
		return
	var to := Transform3D(Basis(Vector3.UP, yaw), pos)
	var k := 1.0 - exp(-delta * 18.0)
	node.transform = to if node.position.y < -10.0 else node.transform.orthonormalized().interpolate_with(to, k)
	_print.transform = Transform3D(to.basis, pos + Vector3(0, 0.03, 0))
	_arrow.transform = Transform3D(to.basis, to * Vector3(0, 0.032, _half.y + 0.14))
	var col := Color(0.35, 1.0, 0.6, 0.5) if ok else Color(1.0, 0.2, 0.15, 0.55)
	(_print.material_override as StandardMaterial3D).albedo_color = col
	(_arrow.material_override as StandardMaterial3D).albedo_color = col
	_tint(not ok)

func _tint(red: bool) -> void:
	if red == _red or not is_instance_valid(node):
		return
	_red = red
	for m in node.find_children("*", "GeometryInstance3D", true, false):
		m.material_overlay = preload("res://scripts/world/decor_placer.gd")._red() if red else null

# ------------------------------------------------------------------ keys
func turn(by: float) -> void:
	turned = true
	yaw = wrapf(snappedf(yaw + by, PI / 12.0), -PI, PI)
	Sfx.play("click", -16.0, 1.2)

func nudge(dir: Vector2) -> void:
	var cam: Camera3D = main.player.cam
	if not _in_store(cam.global_position):
		return
	var q := snappedf(main.player.rotation.y, PI * 0.5)
	pos = _clamp(pos + Vector3(dir.x, 0, dir.y).rotated(Vector3.UP, q) * 0.025)
	var d := -cam.global_transform.basis.z
	var fd := Vector2(d.x, d.z)
	var dist := REACH if d.y > -0.05 else minf(REACH, cam.global_position.y / -d.y * fd.length())
	fd = fd.normalized() * maxf(dist, _half.y + 0.6)
	_pin = Vector3(cam.global_position.x + fd.x, 0, cam.global_position.z + fd.y)

## The wheel and the arrow keys. True if it was for us.
func input(event: InputEvent) -> bool:
	if not active:
		return false
	if event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			turn(PI / 12.0 * (1.0 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0))
		return true
	if event is InputEventKey and event.pressed:
		var way: Dictionary = {KEY_LEFT: Vector2.LEFT, KEY_RIGHT: Vector2.RIGHT, KEY_UP: Vector2.UP, KEY_DOWN: Vector2.DOWN}
		if way.has(event.keycode):
			nudge(way[event.keycode])
			return true
	return false

## With a box in your hands outside the store, the keys keep doing what they always do.
func takes(_action: String) -> bool:
	return active and not (box != null and why == "Walk into the store to place it")

func use(action: String) -> void:
	match action:
		"interact":
			_put_down()
		"secondary":
			turn(PI * 0.5)
		"move":
			if box == null:
				cancel()
		"pack":
			if box == null:
				var n := node
				cancel()
				main.pack_fixture(n)

func prompt() -> String:
	var nm: String = Data.FIXTURES[fdata.type].name
	if why == "Walk into the store to place it":
		return "%s: %s%s" % [nm, why, "" if box != null else "   [Q] Put back"]
	var keys := "   [Wheel] Turn   [Arrows] Nudge   [Q] %s" % ("Drop the box" if box != null else "Put back")
	if not ok:
		return "%s: %s%s" % [nm, why, keys]
	return "[E] Place %s%s" % [nm, keys]

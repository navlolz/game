extends Node3D
## Choosing where a decoration goes: a preview follows the crosshair over the floor or along the walls.
## E puts it down, F turns it (floor things), R puts it away, Q cancels.

var main
var active := false
var item: Dictionary
var origin = null         # the piece being moved, hidden meanwhile
var ghost = null
var ok := false
var why := ""
var turn := 0.0

func setup(p_main) -> void:
	main = p_main

func start(it: Dictionary, from = null) -> void:
	cancel()
	if main.mover.active:
		main.mover.cancel()
	if main.player.pushing != null:
		main.player.pushing.let_go()
	item = it.duplicate()
	origin = from
	turn = float(it.get("yaw", 0.0))
	if origin != null:
		origin.visible = false
		for c in origin.find_children("*", "CollisionObject3D", true, false):
			c.collision_layer = 0
	ghost = Node3D.new()
	ghost.set_script(preload("res://scripts/world/decor_item.gd"))
	add_child(ghost)
	ghost.setup(main, item, true)
	active = true
	Sfx.play("pickup", -10.0)

func _finish() -> void:
	active = false
	if ghost != null and is_instance_valid(ghost):
		ghost.queue_free()
	ghost = null
	origin = null

func cancel() -> void:
	if not active:
		return
	var was = origin
	_finish()
	if was != null:
		main.build_decor()

func _where() -> bool:
	var cam: Camera3D = main.player.cam
	var o := cam.global_position
	var d := -cam.global_transform.basis.z
	var rx: float = main.right_x()
	var h := StoreDecor.half(item.kind, item.id)
	if o.z < -6.0 or o.z > 6.0 or o.x < -8.0 or o.x > rx:
		why = "Walk into the store to place it"
		return false
	if StoreDecor.on_wall(item.kind):
		var best := 9.0
		for w in [[Vector3(-7.988, 0, 0), Vector3.RIGHT, PI * 0.5], [Vector3(rx - 0.012, 0, 0), Vector3.LEFT, -PI * 0.5], [Vector3(0, 0, -5.988), Vector3.BACK, 0.0]]:
			var into: float = d.dot(w[1])
			if into > -0.05:
				continue
			var t: float = (w[0] - o).dot(w[1]) / into
			if t > 0.0 and t < best:
				best = t
				var p := o + d * t
				p.y = clampf(p.y, 0.45 + h.y, (3.1 if main.retro else 3.32) - h.y)      # under the neon tubes
				if w[2] == 0.0:
					p.x = clampf(p.x, -7.95 + h.x, rx - 0.05 - h.x)
				else:
					p.z = clampf(p.z, -5.95 + h.x, 5.95 - h.x)
				item.x = p.x
				item.y = p.y
				item.z = p.z
				item.yaw = w[2]
		if best >= 9.0:
			why = "Look at a wall"
			return false
		if item.yaw == 0.0 and absf(item.x) < 1.05 + h.x and item.y - h.y < 2.5:
			why = "That's the back-room door"
			return false
		for it in Game.decor.items:
			if StoreDecor.on_wall(it.kind) and (origin == null or not is_same(it, origin.item)) and is_equal_approx(float(it.yaw), float(item.yaw)):
				var h2 := StoreDecor.half(it.kind, it.id)
				var along := absf(float(it.x) - item.x) if item.yaw == 0.0 else absf(float(it.z) - item.z)
				if along < h.x + h2.x and absf(float(it.y) - item.y) < h.y + h2.y:
					why = "Something hangs there already"
					return false
		return true
	# on the floor, up to a few steps away
	var fd := Vector2(d.x, d.z)
	var dist := 4.5
	if d.y < -0.05:
		dist = minf(dist, o.y / -d.y * fd.length())
	fd = fd.normalized() * maxf(dist, 0.9)
	var c := absf(cos(turn))
	var s := absf(sin(turn))
	var ex := h.x * c + h.z * s
	var ez := h.x * s + h.z * c
	item.x = clampf(o.x + fd.x, -7.97 + ex, rx - 0.03 - ex)
	item.z = clampf(o.z + fd.y, -5.93 + ez, 5.96 - ez)
	item.yaw = turn
	if not StoreDecor.solid(item.kind):
		return true
	if absf(item.x) < 1.25 + ex and (item.z + ez > 4.0 or item.z - ez < -4.9):
		why = "Keep the doorway clear"
		return false
	var q := PhysicsShapeQueryParameters3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(h.x, h.y, h.z) * 2.0 - Vector3(0.02, 0.1, 0.02)
	q.shape = sh
	q.transform = Transform3D(Basis(Vector3.UP, turn), Vector3(item.x, h.y + 0.1, item.z))
	q.collision_mask = 1 | 8 | 16
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		why = "Something is in the way"
		return false
	return true

func _physics_process(_d: float) -> void:
	if not active:
		return
	why = ""
	ok = _where()
	ghost.item = item
	ghost.pose()
	ghost.visible = why != "Walk into the store to place it"
	# a red wash when it can't go there
	for m in ghost.find_children("*", "GeometryInstance3D", true, false):
		m.material_overlay = null if ok else _red()

static var _no: StandardMaterial3D
static func _red() -> StandardMaterial3D:
	if _no == null:
		_no = StandardMaterial3D.new()
		_no.albedo_color = Color(1, 0.1, 0.05, 0.45)
		_no.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_no.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _no

func prompt() -> String:
	var nm: String = Data.DECOR_KINDS[item.kind][item.id].name
	var keys := "   [Q] Cancel" + ("   [R] Put away" if origin != null else "")
	if not ok:
		return "%s: %s%s" % [nm, why, keys]
	return "[E] Place %s%s%s" % [nm, "" if StoreDecor.on_wall(item.kind) else "   [F] Turn", keys]

func use(action: String) -> void:
	match action:
		"interact":
			if not ok:
				Sfx.play("click", -10.0, 0.6)
				return
			if origin != null:
				for k in ["x", "y", "z", "yaw"]:
					if item.has(k):
						origin.item[k] = item[k]
			else:
				Game.decor.items.append(item.duplicate())
			_finish()
			Sfx.play("drop", -12.0, 1.2)
			main.build_decor()
			Game.track_max("decor_score", Game.decor_score())
		"secondary":
			if not StoreDecor.on_wall(item.kind):
				turn = wrapf(turn + PI * 0.125, -PI, PI)
				Sfx.play("click", -14.0)
		"pack":
			if origin != null:
				var it: Dictionary = origin.item
				Game.decor.items = Game.decor.items.filter(func(x): return not is_same(x, it))
				_finish()
				main.build_decor()
				Game.emit_signal("notify", "Put away. You still own it: place it again from the computer (Decorate).", Color(0.7, 0.9, 1))
			else:
				cancel()

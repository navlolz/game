class_name RepairPack
extends Node3D
## Packing up a finished repair: the test water goes away, the thing sinks into a carton, the flaps fold shut, you pull
## the tape across, and the customer's name goes on.

const FLAP := 0.004
var game
var j: Dictionary
var size := Vector3.ONE
var carton: Node3D
var tape: MeshInstance3D
var roll: Node3D
var k := 0.0                  # how far the tape is, 0-1
var taping := false           # the player's turn
var done := false
var by_itself := false
var pressing := false
var _v := 0.0
var _rip: AudioStreamPlayer
var _was := Vector2.ZERO

## How big a carton something needs.
static func size_for(n: Node3D) -> Vector3:
	var all := AABB()
	var first := true
	for m in n.find_children("*", "MeshInstance3D", true, false):
		if not m.visible or m.mesh == null or m.is_queued_for_deletion():
			continue
		var t := Transform3D.IDENTITY
		var q: Node = m
		while q != n:
			if q is Node3D:
				t = q.transform * t
			q = q.get_parent()
		var b: AABB = t * m.mesh.get_aabb()
		all = b if first else all.merge(b)
		first = false
	return Vector3(2.0 * maxf(absf(all.position.x), absf(all.end.x)), all.end.y, 2.0 * maxf(absf(all.position.z), absf(all.end.z))) + Vector3(0.024, 0.02, 0.024)

## A carton standing on its origin, flaps in meta "flaps": [pivot, axis, how far they open].
static func make_carton(s: Vector3) -> Node3D:
	var n := Node3D.new()
	var card := ShaderMaterial.new()
	card.shader = preload("res://shaders/cardboard.gdshader")
	card.set_shader_parameter("size", Vector3(9, 9, 9))
	var g := Pen.new()
	var w := 0.005
	for sx in [-1.0, 1.0]:
		g.box(Vector3(w, s.y, s.z), Vector3(sx * (s.x - w) * 0.5, s.y * 0.5, 0), Color.WHITE)
	for sz in [-1.0, 1.0]:
		g.box(Vector3(s.x - w * 2.0, s.y, w), Vector3(0, s.y * 0.5, sz * (s.z - w) * 0.5), Color.WHITE)
	g.box(Vector3(s.x - w * 2.0, w, s.z - w * 2.0), Vector3(0, w * 0.5, 0), Color.WHITE)
	g.commit(n, card)
	var flaps := []
	var short := minf(s.z * 0.5, s.x * 0.5) - 0.001
	for q in [[Vector3(0, s.y, s.z * 0.5), Vector3.RIGHT, 2.5, Vector3(s.x * 0.996, FLAP, s.z * 0.499), Vector3(0, FLAP * 1.5, -s.z * 0.25)],
			[Vector3(0, s.y, -s.z * 0.5), Vector3.RIGHT, -2.5, Vector3(s.x * 0.996, FLAP, s.z * 0.499), Vector3(0, FLAP * 1.5, s.z * 0.25)],
			[Vector3(s.x * 0.5, s.y, 0), Vector3.BACK, -2.4, Vector3(short, FLAP, s.z * 0.97), Vector3(-short * 0.5, FLAP * 0.5, 0)],
			[Vector3(-s.x * 0.5, s.y, 0), Vector3.BACK, 2.4, Vector3(short, FLAP, s.z * 0.97), Vector3(short * 0.5, FLAP * 0.5, 0)]]:
		var piv := Node3D.new()
		piv.position = q[0]
		n.add_child(piv)
		var m: ShaderMaterial = card.duplicate()
		m.set_shader_parameter("size", q[3])
		Mk.box(piv, q[3], m, q[4])
		flaps.append([piv, q[1], q[2]])
	n.set_meta("flaps", flaps)
	return n

## The long flaps lie on top: they open first and close last.
static func open(n: Node3D, o: float) -> void:
	var f: Array = n.get_meta("flaps")
	for i in range(4):
		var e := smoothstep(0.0, 0.62, o) if i < 2 else smoothstep(0.38, 1.0, o)
		f[i][0].basis = Basis(f[i][1], e * f[i][2])

## Tape over the seam, down a little at both ends; o = how much of it is stuck on, from the left.
static func tape_mesh(s: Vector3, o: float) -> ArrayMesh:
	var end := minf(0.05, s.y * 0.35)
	var y := s.y + FLAP * 2.0 + 0.0006
	var x := s.x * 0.5 + 0.0006
	var way := [Vector2(-x, y - end), Vector2(-x, y), Vector2(x, y), Vector2(x, y - end)]
	var left := (s.x + end * 2.0) * o
	var w := tape_width(s) * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var u := 0.0
	for i in range(3):
		var a: Vector2 = way[i]
		var b: Vector2 = way[i + 1]
		var l := a.distance_to(b)
		if left <= 0.0:
			break
		b = a.lerp(b, minf(1.0, left / l))
		var up: Vector3 = [Vector3.LEFT, Vector3.UP, Vector3.RIGHT][i]
		for q in [[a, -w, u], [a, w, u], [b, w, u + l], [a, -w, u], [b, w, u + l], [b, -w, u + l]]:
			st.set_normal(up)
			st.set_uv(Vector2(q[2], q[1] / w))
			st.add_vertex(Vector3(q[0].x, q[0].y, q[1]))
		left -= l
		u += l
	return st.commit()

static func tape_width(s: Vector3) -> float:
	return clampf(s.z * 0.2, 0.018, 0.048)

static func tape_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.80, 0.62, 0.36, 0.86)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = 0.22
	m.metallic_specular = 0.6
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func sticker(n: Node3D, s: Vector3, job: Dictionary) -> Node3D:
	var at := Node3D.new()
	n.add_child(at)
	var h := minf(s.y * 0.62, 0.12)
	var w := minf(s.x * 0.62, h * 1.8)
	h = minf(h, w / 1.4)
	at.position = Vector3(0, s.y * 0.5, s.z * 0.5 + 0.0012)
	var paper := StandardMaterial3D.new()
	paper.albedo_color = Color(0.96, 0.95, 0.91)
	paper.roughness = 0.8
	Mk.box(at, Vector3(w, h, 0.0008), paper, Vector3.ZERO)
	var band := StandardMaterial3D.new()
	band.albedo_color = Color(0.07, 0.38, 0.52)
	Mk.box(at, Vector3(w, h * 0.2, 0.0006), band, Vector3(0, h * 0.4, 0.0004))
	for q in [["REPAIRED WITH CARE", h * 0.4, 0.11, Color(0.96, 0.95, 0.9)], [String(job.who), h * 0.08, 0.26, Color(0.1, 0.13, 0.25)], [String(RepairBuild.of(job).name), -h * 0.24, 0.13, Color(0.3, 0.32, 0.38)]]:
		var t := Mk.label(at, q[0], 48, Vector3(0, q[1], 0.0011), q[3])
		t.outline_size = 0
		t.pixel_size = minf(h * q[2] / 48.0 * 1.25, w * 0.92 / maxf(1.0, t.font.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 48).x if t.font != null else q[0].length() * 27.0))
		t.double_sided = false
	return at

## Shut, taped and with its name on: how it waits on the bench.
static func finished_box(job: Dictionary, s: Vector3) -> Node3D:
	var n := make_carton(s)
	open(n, 0.0)
	Mk._mi(tape_mesh(s, 1.0), tape_mat(), Vector3.ZERO, n)
	sticker(n, s, job)
	return n

# ------------------------------------------------------------------ doing it
func setup(p_game) -> void:
	game = p_game
	j = game.job
	var held_by: Node3D = game.root
	carton = make_carton(size)
	open(carton, 1.0)
	add_child(carton)
	position = game.SPOT + (Vector3(0, 0, -0.1) if game.big else Vector3.ZERO)
	carton.position = Vector3(1.5, 0, 0)
	_rip = AudioStreamPlayer.new()
	_rip.bus = "SFX"
	_rip.stream = Sfx.sounds.get("brush_dry")
	_rip.volume_db = -80.0
	add_child(_rip)
	var from := held_by.transform
	var high := Transform3D(Basis.IDENTITY, position + Vector3(0, size.y + 0.05, 0))
	var low := Transform3D(Basis.IDENTITY, position + Vector3(0, 0.0055, 0))
	var tw := create_tween()
	tw.tween_method(func(t: float): held_by.transform = from.interpolate_with(high, smoothstep(0.0, 1.0, t)), 0.0, 1.0, 0.6)
	tw.parallel().tween_property(carton, "position", Vector3.ZERO, 0.55).set_delay(0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_callback(func(): Sfx.play("carton", -13.0, 0.9)).set_delay(0.45)
	tw.tween_interval(0.1)
	tw.tween_method(func(t: float): held_by.transform = high.interpolate_with(low, smoothstep(0.0, 1.0, t)), 0.0, 1.0, 0.65)
	tw.tween_callback(func(): Sfx.play("plastic", -20.0, 0.85))
	tw.tween_interval(0.1)
	tw.tween_callback(func(): Sfx.play("carton", -13.0, 0.8))
	tw.tween_method(func(t: float): open(carton, 1.0 - t), 0.0, 1.0, 0.7)
	tw.tween_callback(_start_tape)

func _start_tape() -> void:
	game.root.visible = false              # inside, out of sight
	tape = Mk._mi(tape_mesh(size, 0.001), tape_mat(), Vector3.ZERO, carton)
	tape.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	roll = Node3D.new()
	add_child(roll)
	var w := tape_width(size)
	var r := w * 0.9
	var g := Pen.new()
	g.at = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
	g.lathe([[r * 0.62, -w * 0.5], [r, -w * 0.5], [r, w * 0.5], [r * 0.62, w * 0.5], [r * 0.62, -w * 0.5]], Color(0.74, 0.55, 0.3), 40)
	g.lathe([[r * 0.56, -w * 0.5], [r * 0.62, -w * 0.5], [r * 0.62, w * 0.5], [r * 0.56, w * 0.5], [r * 0.56, -w * 0.5]], Color(0.86, 0.8, 0.7), 40)
	g.commit(roll, RepairBuild.clean_mat(0.4))
	taping = true
	_place_roll()
	if _rip.stream != null:
		_rip.play()
	game._refresh()

func _place_roll() -> void:
	var r := tape_width(size) * 0.9
	roll.position = Vector3(lerpf(-size.x * 0.5 - r * 0.2, size.x * 0.5 + r * 0.2, k), size.y + FLAP * 2.0 + r, 0)
	roll.rotation.z = -k * size.x / r

func mouse(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressing = event.pressed
		_was = event.position
	elif event is InputEventMouseMotion:
		if pressing and taping:
			var c: Camera3D = game.cam
			var wide := maxf(60.0, c.unproject_position(to_global(Vector3(size.x * 0.5, size.y, 0))).x - c.unproject_position(to_global(Vector3(-size.x * 0.5, size.y, 0))).x)
			pull(maxf(0.0, event.position.x - _was.x) / wide)
		_was = event.position

func pull(way: float) -> void:
	k = minf(1.0, k + way)
	_v += way

func _process(delta: float) -> void:
	if not taping:
		return
	if by_itself:
		pull(delta * 1.3)
	var speed := _v / maxf(delta, 0.004)
	_v = 0.0
	_rip.pitch_scale = lerpf(_rip.pitch_scale, 1.25 + minf(speed * 0.12, 0.35), 0.3)
	_rip.volume_db = linear_to_db(lerpf(db_to_linear(_rip.volume_db), clampf(speed * 0.14, 0.0001, 0.2), 1.0 - exp(-delta * 18.0)) + 0.00005)
	tape.mesh = tape_mesh(size, clampf(k, 0.001, 1.0))
	_place_roll()
	if k >= 1.0:
		_label()

func _label() -> void:
	taping = false
	done = true
	_rip.stop()
	Sfx.play("carton", -14.0, 1.15)
	var up := roll.create_tween()
	up.tween_property(roll, "position", roll.position + Vector3(0.5, 0.35, 0.2), 0.45).set_ease(Tween.EASE_IN)
	up.tween_callback(roll.queue_free)
	var s := sticker(carton, size, j)
	var to := s.position
	s.position = to + Vector3(0.05, 0.04, 0.22)
	s.rotation = Vector3(-0.4, 0.3, 0.25)
	var tw := s.create_tween()
	tw.tween_interval(0.15)
	tw.tween_property(s, "position", to, 0.35).set_trans(Tween.TRANS_CUBIC)
	tw.parallel().tween_property(s, "rotation", Vector3(0, 0, -0.03), 0.35)
	tw.tween_callback(func():
		Sfx.play("place", -11.0, 1.25)
		Sfx.play("achievement", -9.0, 1.1)
		for i in range(10):
			game._sparkle(position + Vector3(randf_range(-0.6, 0.6) * size.x, randf_range(0.1, 1.15) * size.y, size.z * 0.5 + 0.03), randf_range(0.01, 0.026))
		game._refresh())
	tw.tween_interval(1.7)
	tw.tween_callback(func(): game.main.hud.close_panel())
	game._refresh()

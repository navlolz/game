extends Node3D
## Medicine by hand. First fill the measuring cup from the bottle: hold the left mouse button to tip it, let go near
## the line (the right one pours some back). Then hold the cup over the water and pour it in, here and there: the
## colour sinks, curls and spreads. The right dose cures best; too little wears off early, too much is hard on the fish.
## Lives under the tank's water_root.

const FILL := 0
const POUR := 1
const WATCH := 2
const CUP_H := 0.064
const R0 := 0.0195          # the cup's inside, bottom and top
const R1 := 0.0265
const SIZES := [15.0, 30.0, 60.0, 100.0, 250.0]
const DYE := Color(0.0, 0.1, 0.42)
const AIR := 0.075          # how high over the water the cup is held

var tank
var main
var cam: Camera3D
var overlay: Control
var stage := FILL
var size := 30.0            # ml up to the top mark
var dose := 10.0
var ml := 0.0               # in the cup now
var given := 0.0            # in the water
var spots := {}             # where it went in
var finished := false
var left := false
var right := false
var cup: Node3D
var bottle: Node3D
var liquid: ShaderMaterial
var stream: MeshInstance3D
var stream_mat: StandardMaterial3D
var tip := 0.0              # bottle, 0 upright .. 1 upside down
var lean := 0.0             # cup, the same; below 0: back into the bottle
var flow := 0.0             # ml a second right now
var target := Vector3.ZERO
var good_for := 0.0
var num: Label
var info: Label
var next: Button
var gauge: Fun.Gauge
var _pts := PackedVector3Array()
var _mouse := Vector2(-1, -1)
var _cam_k := 0.0
var _cam_x := 0.0
const SHARE := 1.0 / 210.0      # of the dose, in every parcel of dye
var dye: DyeCloud
var _owed := 0.0
var _splash_t := 0.0
var _snd: AudioStreamPlayer
var _watch := 0.0

func setup(t, m) -> void:
	tank = t
	main = m
	dose = dose_for(tank)
	for s in SIZES:
		size = s
		if s >= dose * 1.3:
			break
	tank.set_hood_open(true)
	_build_things()
	_build_overlay()
	main.hud._open(overlay)
	overlay.set_meta("on_close", finish)
	cam = Camera3D.new()
	cam.fov = 45
	cam.near = 0.01
	add_child(cam)
	target = Vector3(0, tank.water_h, 0)
	dye = DyeCloud.new()
	dye.name = "DyeCloud"
	tank.water_root.add_child(dye)
	dye.setup(tank)
	dye.set_meta("pouring", true)
	_reset_view()
	_place(0.0, true)
	_view(0.0)
	cam.make_current()
	tank.cared_for = true

## What the label says: 5 ml for every 10 gallons.
static func dose_for(t) -> float:
	return maxf(5.0, snappedf(float(String(t.spec.name).to_int()) * 0.5, 5.0)) if String(t.spec.name).to_int() > 0 else snappedf(t.spec.cap * 0.5, 5.0)

# ------------------------------------------------------------------ bottle, cup, stream
func _build_things() -> void:
	bottle = Node3D.new()
	add_child(bottle)
	var g := ItemArt.pen()
	var c := Color("5a2c0c")
	var r := 0.021
	g.lathe([[0, 0.002], [r * 0.85, 0], [r, 0.003], [r, 0.007]], c, 24)
	ItemArt._wrap(g, "medicine", r * 0.99, 0.007, 0.055)
	g.lathe([[r, 0.055], [r, 0.059], [r * 0.9, 0.065], [r * 0.52, 0.07], [r * 0.46, 0.073], [r * 0.46, 0.08], [r * 0.54, 0.081], [r * 0.54, 0.084], [r * 0.4, 0.0845], [r * 0.36, 0.076]], c, 24)
	g.commit(bottle, ItemArt.material())
	cup = Node3D.new()
	add_child(cup)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	while _pts.size() < 600:          # the room inside the cup, as points: how full it is at any tilt
		var p := Vector3(rng.randf_range(-R1, R1), rng.randf() * CUP_H, rng.randf_range(-R1, R1))
		if Vector2(p.x, p.z).length() <= lerpf(R0, R1, p.y / CUP_H):
			_pts.append(p)
	liquid = ShaderMaterial.new()
	liquid.shader = preload("res://shaders/cup_liquid.gdshader")
	liquid.set_shader_parameter("color", DYE)
	var lq := Pen.new()
	lq.lathe([[0, 0.0005], [R0 - 0.0006, 0.0005], [R1 - 0.0006, CUP_H], [0, CUP_H]], Color.WHITE, 28)
	lq.commit(cup, liquid)
	var shell := Pen.new()
	shell.lathe([[0, -0.002], [R0 + 0.001, -0.002], [R1 + 0.001, CUP_H], [R1 + 0.0028, CUP_H + 0.0006], [R1 + 0.0026, CUP_H + 0.0022], [R1, CUP_H + 0.001], [R0, 0.0]], Color.WHITE, 32)
	var glass := ShaderMaterial.new()
	glass.shader = preload("res://shaders/clear_cup.gdshader")
	glass.render_priority = 2
	shell.commit(cup, glass)
	# the marks, printed on the outside; the dose in red
	var marks := Pen.new()
	var n := 5
	for i in range(1, n * 2 + 1):
		_mark(marks, size * i / (n * 2), 0.0, 0.42 if i % 2 == 0 else 0.24, 0.0005, Color(0.1, 0.12, 0.14))
	_mark(marks, dose, -0.32, 0.5, 0.0012, Color(0.86, 0.1, 0.08))
	var pm := Pen.mat(0.6, 0.0, true)
	marks.commit(cup, pm)
	for i in range(1, n + 1):
		var v := size * i / n
		if absf(v - dose) > size * 0.06:
			_number(v, Color(0.1, 0.12, 0.14), 0.62)
	_number(dose, Color(0.86, 0.1, 0.08), -0.52)
	for c2 in [bottle, cup]:
		for k in c2.get_children():
			if k is GeometryInstance3D:
				k.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream = MeshInstance3D.new()
	stream.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stream_mat = StandardMaterial3D.new()
	stream_mat.albedo_color = Color(DYE.r + 0.01, DYE.g + 0.08, DYE.b + 0.2, 0.92)
	stream_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	stream_mat.roughness = 0.12
	add_child(stream)
	_snd = AudioStreamPlayer.new()
	_snd.stream = Sfx.sounds.get("run_water")
	_snd.bus = "SFX" if AudioServer.get_bus_index("SFX") >= 0 else "Master"
	_snd.volume_db = -60.0
	add_child(_snd)

## How high v ml stands in the upright cup. The brim holds a tenth more than the top mark.
func _height(v: float) -> float:
	var want := clampf(v / (size * 1.1), 0.0, 1.0)
	var lo := 0.0
	var hi := 1.0
	for i in 18:
		var y := (lo + hi) * 0.5
		var r := lerpf(R0, R1, y)
		var got := y * (R0 * R0 + R0 * r + r * r) / (R0 * R0 + R0 * R1 + R1 * R1)
		if got < want:
			lo = y
		else:
			hi = y
	return lo * CUP_H

func _mark(g: Pen, v: float, from: float, to: float, thick: float, col: Color) -> void:
	var y := _height(v)
	var r := lerpf(R0, R1, y / CUP_H) + 0.0013
	var seg := 8
	for i in seg:
		var a0 := lerpf(from, to, float(i) / seg)
		var a1 := lerpf(from, to, float(i + 1) / seg)
		var d0 := Vector3(sin(a0), 0, cos(a0))
		var d1 := Vector3(sin(a1), 0, cos(a1))
		var up := Vector3(0, thick * 0.5, 0)
		var at := Vector3(0, y, 0)
		g.quad(at + d0 * r - up, at + d1 * r - up, at + d1 * r + up, at + d0 * r + up, ((d0 + d1) * 0.5).normalized(), col)

func _number(v: float, col: Color, a: float) -> void:
	var y := _height(v)
	var r := lerpf(R0, R1, y / CUP_H) + 0.0014
	var l := Label3D.new()
	l.text = "%d" % int(v) if absf(v - roundf(v)) < 0.01 else "%.1f" % v
	l.font_size = 40
	l.pixel_size = 0.00013
	l.outline_size = 0
	l.modulate = col
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.double_sided = false
	l.position = Vector3(sin(a) * r, y, cos(a) * r)
	l.rotation.y = a
	l.render_priority = 3
	l.outline_render_priority = 2
	cup.add_child(l)

# ------------------------------------------------------------------ panel
func _build_overlay() -> void:
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := Fun.game_panel("Medicine", "medicine", Fun.PINK, 340)
	overlay.add_child(r[0])
	var v: VBoxContainer = r[1]
	v.add_child(Fun.keys([[["Left mouse"], "hold to pour"], [["Right mouse"], "pour some back / turn"], [["W", "A", "S", "D"], "move"], [["Wheel"], "zoom"], [["R"], "whole view"]]))
	var m := Fun.meter("medicine", "Cup", Fun.PINK)
	gauge = m[1]
	num = m[2]
	num.custom_minimum_size.x = 96
	v.add_child(m[0])
	info = Fun.wrap(Fun.small("", Color(1, 0.96, 0.88), 20), 304)
	v.add_child(info)
	next = Fun.key(Button.new(), Fun.PINK)
	next.focus_mode = Control.FOCUS_NONE
	next.text = "Pour it in [Space]"
	next.custom_minimum_size.y = 44
	next.pressed.connect(_to_pour)
	v.add_child(next)
	var b := Fun.done(Button.new())
	b.text = "Done [E]"
	b.pressed.connect(func(): main.hud.close_panel())
	v.add_child(b)
	_tell()

func _tell() -> void:
	var s := ""
	var v := ml if stage == FILL else given
	match stage:
		FILL:
			s = "Fill it to the red line: %d ml" % int(dose)
			if ml > dose * 1.06:
				s = "A bit too much: pour some back"
			elif absf(ml - dose) <= dose * 0.05:
				s = "Right on the line!"
		POUR:
			s = "Pour it in here and there, so it reaches every corner"
		WATCH:
			s = "It's in! Watch it spread. The fish get better over the next hours."
	if info.text != s:
		info.text = s
	num.text = "%d / %d ml" % [int(round(v)), int(dose)]
	gauge.put(clampf(v / maxf(dose, 0.1), 0.0, 1.0), Fun.GREEN if absf(v - dose) <= dose * 0.05 else (Fun.RED if v > dose * 1.06 else Fun.PINK))
	next.visible = stage == FILL and ml > dose * 0.1

# ------------------------------------------------------------------ input
func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseMotion:
		if _turning:
			view_yaw = clampf(view_yaw - event.relative.x * 0.005, -1.0, 1.0)
			view_tilt = clampf(view_tilt + event.relative.y * 0.004, -0.5, 0.75)
		else:
			_mouse = event.position
			_aim()
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			var turns: float = event.factor if event.factor > 0.0 else 1.0
			_zoom(pow(0.87 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.87, turns))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and (stage != FILL or _turning):
		_turning = event.pressed and stage != FILL
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if event.button_index == MOUSE_BUTTON_LEFT:
			left = event.pressed
		else:
			right = event.pressed
		_mouse = event.position
		_aim()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			_to_pour()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_R:
			_reset_view()
			get_viewport().set_input_as_handled()
		elif event.keycode == KEY_E:
			main.hud.close_panel()
			get_viewport().set_input_as_handled()

func _aim() -> void:
	if stage == FILL or _mouse.x < 0.0:
		return
	var o := cam.project_ray_origin(_mouse)
	var d := cam.project_ray_normal(_mouse)
	if d.y > -0.001:
		return
	var y: float = tank.water_root.global_position.y + tank.water_h
	var p: Vector3 = tank.water_root.to_local(o + d * ((y - o.y) / d.y))
	target = Vector3(clampf(p.x, -tank.W * 0.5 + 0.07, tank.W * 0.5 - 0.07), tank.water_h, clampf(p.z, -tank.D * 0.5 + 0.09, tank.D * 0.5 - 0.06))

func _to_pour() -> void:
	if stage != FILL or ml < dose * 0.1:
		return
	stage = POUR
	_reset_view()
	left = false
	right = false
	Sfx.play("fit_1", -20.0, 1.2)
	_tell()

# ------------------------------------------------------------------ every frame
func _process(delta: float) -> void:
	if finished:
		return
	delta = minf(delta, 0.05)
	tip = move_toward(tip, 1.0 if left and stage == FILL else 0.0, delta * (1.1 if left else 2.6))
	var want := 0.0
	if stage == POUR and left:
		want = 1.0
	elif stage == FILL and right and not left:
		want = -1.0
	lean = move_toward(lean, want, delta * (0.75 if want != 0.0 else 2.2))
	_place(delta)
	_view(delta)
	_run(delta)
	_tell()
	if stage == FILL:
		good_for = good_for + delta if absf(ml - dose) <= dose * 0.05 and not left and not right and flow <= 0.0 else 0.0
		if good_for > 0.9:
			Sfx.play("achievement", -16.0, 1.2)
			_to_pour()

func _place(delta: float, now := false) -> void:
	var k := 1.0 if now else 1.0 - exp(-delta * 11.0)
	var at := _stand()
	if stage != FILL:
		at = target + Vector3(0.03, AIR, 0)
	if stage == WATCH:                # empty: out of the picture, so you can watch
		_watch += delta
		at += Vector3(0.0, 0.35, 0.1) * smoothstep(0.6, 1.8, _watch)
		cup.visible = _watch < 1.7
	cup.position = cup.position.lerp(at, k)
	cup.basis = Basis(Vector3.BACK, lean * 1.95)       # towards the left it goes into the water, to the right back into the bottle
	# the bottle: beside the cup, its neck comes over the rim as it tips; for pouring back it stands under the cup's lip
	var b := Basis(Vector3.BACK, smoothstep(0.0, 1.0, tip) * 1.95)
	var neck := Vector3(0, 0.0845, 0)
	var rest := _stand() + Vector3(0.075, -0.01, 0)
	var over := _stand() + Vector3(0.008, CUP_H + 0.022, 0) - b * neck
	var p := rest.lerp(over, smoothstep(0.0, 0.75, tip))
	if stage == FILL and lean < 0.0:
		p = p.lerp(_lip() - Vector3(-0.004, 0.0845 + 0.02, 0), smoothstep(0.0, 0.35, -lean))
	if stage != FILL:
		p = rest + Vector3(0.35, -0.1, 0.1)
		bottle.visible = _cam_k < 0.3      # put away
	bottle.position = bottle.position.lerp(p, k)
	bottle.basis = b

func _stand() -> Vector3:
	return Vector3(0, tank.water_h + 0.12, tank.D * 0.5 - 0.12)

## The lowest point of the cup's rim, where it runs out.
func _lip() -> Vector3:
	return cup.position + cup.basis * Vector3(-R1 * signf(lean) if lean != 0.0 else -R1, CUP_H + 0.002, 0)

## WASD moves the view (W and S up and down along the glass), the wheel zooms, the right mouse button turns it once the
## cup is filled, R shows everything again. One set of numbers for both views: beside the cup, and at the tank.
var view_move := Vector2.ZERO
var view_zoom := 1.0
var view_yaw := 0.0
var view_tilt := 0.0
var _turning := false
var _now := [Vector2.ZERO, 1.0, 0.0, 0.0]        # where the camera has got to

func _reset_view() -> void:
	view_move = Vector2.ZERO
	view_zoom = 1.0
	view_yaw = 0.0
	view_tilt = 0.0

func _zoom(k: float) -> void:
	var was := view_zoom
	view_zoom = clampf(view_zoom * k, 0.5 if stage == FILL else 0.3, 1.5 if stage == FILL else 1.15)
	if k < 1.0 and stage != FILL:            # towards what you point at
		view_move.x = lerpf(view_move.x, target.x, 1.0 - view_zoom / was)
	_keep_view()

func _keep_view() -> void:
	if stage == FILL:
		view_move = view_move.clamp(Vector2(-0.12, -0.07), Vector2(0.12, 0.1))
	else:
		view_move = view_move.clamp(Vector2(-tank.W * 0.5 + 0.05, -tank.water_h * 0.72), Vector2(tank.W * 0.5 - 0.05, 0.12))

func _view(delta: float) -> void:
	_cam_k = move_toward(_cam_k, 0.0 if stage == FILL else 1.0, delta * 0.9)
	var k := smoothstep(0.0, 1.0, _cam_k)
	var go := Input.get_vector("move_left", "move_right", "move_back", "move_forward")
	if go != Vector2.ZERO:
		view_move += go * (0.12 if stage == FILL else 0.16 + 0.5 * view_zoom) * delta
		_keep_view()
	var e := 1.0 - exp(-delta * 9.0)
	_now = [(_now[0] as Vector2).lerp(view_move, e), lerpf(_now[1], view_zoom, e), lerpf(_now[2], view_yaw, e), lerpf(_now[3], view_tilt, e)]
	var move: Vector2 = _now[0]
	var zoom: float = _now[1]
	var vs := get_viewport().get_visible_rect().size
	var half := tan(deg_to_rad(cam.fov * 0.5)) * vs.x / maxf(vs.y, 1.0)
	var share := clampf(368.0 / maxf(vs.x, 1.0), 0.0, 0.5)
	var c0 := _stand() + Vector3(0.022 + move.x, 0.04 + move.y, 0)
	var e0 := c0 + Vector3(0.0, 0.2, 0.29) * zoom
	var far := maxf(tank.W * 0.56 / (1.0 - share) / half + tank.D * 0.35, 0.8)
	# close enough to see the colour run in; it comes along a little, so both ends stay within reach
	_cam_x = lerpf(_cam_x, target.x * 0.5 if stage == POUR else 0.0, 1.0 - exp(-delta * 2.5))
	var c1 := Vector3(_cam_x * smoothstep(0.5, 1.0, zoom) + move.x, tank.water_h - 0.2 * tank.H + move.y, 0)
	var pitch := clampf(0.5 + float(_now[3]), 0.03, 1.3)
	var yaw: float = _now[2]
	var e1 := c1 + Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)) * maxf(far * 0.62, 0.75) * zoom
	# in front of the glass, unless it looks over the rim
	var front: float = tank.D * 0.5 + 0.07
	e1.z = maxf(e1.z, lerpf(front, -tank.D * 0.5 + 0.1, smoothstep(0.05, 0.16, e1.y - tank.water_h)))
	var eye := e0.lerp(e1, k)
	var c := c0.lerp(c1, k)
	cam.position = eye
	cam.basis = Basis.looking_at(c - eye, Vector3.UP)
	cam.h_offset = -share * eye.distance_to(c) * half
	if _mouse.x >= 0.0 and not _turning and is_inside_tree() and (move.distance_to(view_move) > 0.0005 or absf(zoom - view_zoom) > 0.001 or absf(yaw - view_yaw) > 0.001):
		_aim()                       # the cup stays under the mouse while the view moves

## The liquid: what runs into the cup, how it lies in it, what runs out over the lip.
func _run(delta: float) -> void:
	flow = 0.0
	var from := Vector3.ZERO
	var to := Vector3.ZERO
	var push := 0.0
	if stage == FILL and tip > 0.72:
		var open := smoothstep(0.72, 1.0, tip)
		flow = size * (0.05 + 0.3 * open * open)
		var got := minf(flow * delta, size * 1.09 - ml)
		ml += maxf(got, 0.0)
		from = bottle.transform * Vector3(-0.004, 0.0845, 0)
		push = -0.12
	# how high it stands
	var hs := PackedFloat32Array()
	hs.resize(_pts.size())
	for i in _pts.size():
		hs[i] = (cup.basis * _pts[i]).y
	hs.sort()
	var full := size * 1.1
	if lean != 0.0:
		var lip := _lip().y - cup.position.y
		var holds := full * hs.bsearch(lip) / hs.size()
		if absf(lean) > 0.93:
			holds = 0.0
		if ml > holds + 0.001:
			var out := minf(ml - holds, maxf((ml - holds) * 5.0, size * 0.12) * delta)
			out = minf(out, size * 0.55 * delta)
			flow = out / maxf(delta, 0.0001)
			ml = maxf(0.0, ml - out)
			from = _lip()
			push = -0.18 * signf(lean)
			if stage == POUR:
				_into_water(out, from, delta)
	var i := clampi(int(ml / full * hs.size()), 0, hs.size() - 1)
	liquid.set_shader_parameter("level", (tank.water_root.global_position.y + cup.position.y + hs[i]) if ml > size * 0.004 else -1000.0)
	# the stream
	var end_y := 0.0
	if flow > 0.0:
		if stage == FILL and tip > 0.72:
			end_y = cup.position.y + hs[i] + 0.0005
		elif stage == FILL:
			end_y = bottle.position.y + 0.0835
		else:
			end_y = tank.water_h
	_draw_stream(from, push, end_y, sqrt(flow / maxf(size, 1.0)) * 0.0042)
	_sound(delta)
	if stage == POUR and ml <= size * 0.004:
		ml = 0.0
		stage = WATCH
		Sfx.play("achievement", -10.0)

func _draw_stream(from: Vector3, push: float, end_y: float, r: float) -> void:
	stream.visible = r > 0.0 and from.y > end_y + 0.001
	if not stream.visible:
		return
	var fall := sqrt(2.0 * (from.y - end_y) / 9.8)
	var pts := []
	var rr := []
	for i in 9:
		var t := fall * i / 8.0
		pts.append(from + Vector3(push * t, -4.9 * t * t, 0))
		# it speeds up, so it gets thinner; a little wobble keeps it alive
		rr.append(maxf(r * sqrt(0.25 / (0.25 + 9.8 * t)) * (1.0 + 0.1 * sin(Time.get_ticks_msec() * 0.03 + i * 1.7)), 0.0005))
	var g := Pen.new()
	g.tube(pts, rr, Color.WHITE, 7)
	for c in stream.get_children():
		c.free()
	var mi := g.commit(stream, stream_mat)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _into_water(out: float, from: Vector3, delta: float) -> void:
	given += out
	var fall := sqrt(2.0 * maxf(from.y - tank.water_h, 0.0) / 9.8)
	var at := Vector3(from.x - 0.18 * fall, tank.water_h, from.z)
	var cell := Vector2i(int(floor((at.x / tank.W + 0.5) * 5.0)), int(floor((at.z / tank.D + 0.5) * 2.0)))
	spots[cell] = float(spots.get(cell, 0.0)) + out
	_splash_t -= delta
	if _splash_t <= 0.0:
		_splash_t = 0.09
		tank.splash(at, 0.012, 0.006)
	# the water comes in with some speed, in a few strands
	_owed += out / dose
	while _owed >= SHARE:
		_owed -= SHARE
		dye.add(at - Vector3(0, 0.006, 0), Vector3(randfn(-0.05, 0.025), randf_range(-0.34, -0.2), randfn(0.0, 0.025)), SHARE)

## Running water, soft; the fuller the cup, the higher it sings.
func _sound(delta: float) -> void:
	var on := flow > size * 0.01
	if on and not _snd.playing and _snd.stream != null:
		_snd.play()
	_snd.volume_db = lerpf(_snd.volume_db, -21.0 if on else -60.0, 1.0 - exp(-delta * 14.0))
	_snd.pitch_scale = 1.3 + (0.6 * ml / size if stage == FILL else 0.0)
	if not on and _snd.volume_db < -52.0:
		_snd.stop()

func finish() -> void:
	if finished:
		return
	finished = true
	if is_instance_valid(dye):          # goes on spreading by itself
		dye.remove_meta("pouring")
	if is_instance_valid(tank):
		tank.cared_for = false
		tank.set_hood_open(false)
		_dose_given()
	if main.player and main.player.cam:
		main.player.cam.make_current()
	queue_free()

func _dose_given() -> void:
	var r := given / dose
	if r < 0.05:
		return                      # nothing went in: the bottle goes back on the rack
	var n := int(Game.backstock.get("medicine", 0)) - 1
	if n > 0:
		Game.backstock["medicine"] = n
	else:
		Game.backstock.erase("medicine")
	main.refresh_storage_vis()
	tank.treat(24.0 if r > 0.93 else 24.0 * maxf(r, 0.25), false)
	var word := "Medicine added. Sick fish will recover over the next hours."
	var col := Color(0.6, 1, 0.7)
	if r > 1.25:
		for f in tank.td.fish:
			if not f.dead:
				f.health = maxf(20.0, f.health - 6.0)
		word = "That was more than the label says: hard on the fish, but it works."
		col = Color(1, 0.75, 0.4)
	elif r < 0.75:
		word = "Less than the label says: it wears off after %d hours." % int(tank.td.medicated)
		col = Color(1, 0.75, 0.4)
	elif absf(r - 1.0) <= 0.06:
		tank.nurse(0.35 if spots.size() >= 3 else 0.2)
		Game.reputation = minf(100.0, Game.reputation + 0.3)
		word = "Perfect dose%s! Some fish perk up right away." % (", well spread" if spots.size() >= 3 else "")
		col = Color(1, 0.9, 0.5)
	tank.refresh_visuals()
	Game.emit_signal("notify", word, col)

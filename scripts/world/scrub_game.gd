extends Node3D
## Hands-on glass cleaning. A sponge on a long handle goes down into the tank; hold the left mouse button to
## press it against the front glass and wipe. The algae comes off in a clean track, rolls up into a green
## bead in front of the sponge and drops off in clumps. Dark hard spots need a bit of rubbing until they pop.
## Every patch that comes up clean chimes a note higher than the last while you keep going.
## Lives under the tank's water_root, so positions are in that space.

const THICK := 0.022
const CELL := 0.045
const SHADER := preload("res://shaders/sponge_pad.gdshader")

var PAD := Vector2(0.105, 0.07)        # width and height of the sponge: a big tank gets a big one
var tank
var main
var cam: Camera3D
var overlay: Control
var info: Label
var pad: Node3D
var sponge: MeshInstance3D
var sponge_mat: ShaderMaterial
var rod: MeshInstance3D
var bead: MeshInstance3D
var target := Vector3.ZERO
var pressing := false
var press := 0.0
var vel := Vector3.ZERO
var finished := false
var start_algae := 0.0
var nx := 0
var ny := 0
var weight := PackedFloat32Array()      # how much algae you can see in each patch
var clean := PackedByteArray()
var total := 0.0
var got := 0.0
var spots := []                          # [node, rubbing still needed, needed in all]
var streak := 0
var best := 0
var streak_t := 0.0
var _chime_t := 0.0
var _note := 0
var load_ := 0.0                         # algae rolled up in front of the sponge
var grime := 0.0
var shine := -1.0                        # the gleam that runs over the finished glass
var cloud: CPUParticles3D
var _wiped := -1.0                       # last place wiped (x < 0: sponge was up)
var _last := Vector3.ZERO
var _stroke := 0.0
var _dir := Vector2.ZERO
var _squeak_t := 0.0
var _scare_t := 0.0
var _bottom := 0.0                       # lowest point of the glass, in this space
static var _star: ArrayMesh

func setup(t, m) -> void:
	tank = t
	main = m
	start_algae = float(tank.td.algae)
	PAD.x = clampf(tank.W * 0.1, 0.085, 0.19)
	PAD.y = minf(PAD.x * 0.7, tank.H * 0.28)
	_bottom = tank.STAND_H + 0.01 - tank.water_root.position.y
	tank.set_hood_open(true, -0.55)       # just far enough for the handle to go in front of it
	tank.ensure_wipe_map()
	tank.light_strip.visible = false      # its underside would glare straight at you
	if is_instance_valid(tank.thermo_root):
		tank.thermo_root.visible = false
	_make_cells()
	_build_scene()
	_build_overlay()
	main.hud._open(overlay)
	overlay.set_meta("on_close", finish)
	_aim_camera()
	target = Vector3(-tank.W * 0.25, tank.water_h * 0.5, _glass_z())
	pad.position = target - Vector3(0, 0, 0.04)
	_last = pad.position
	_place_rod()
	_update_overlay()

func _glass_z() -> float:
	return tank.D * 0.5 - 0.0045 - THICK * 0.5

## Straight at the front glass, with room for the panel on the left. Whoever walks past in front is cut away.
func _aim_camera() -> void:
	cam = Camera3D.new()
	cam.fov = 40
	tank.add_child(cam)
	var vs := get_viewport().get_visible_rect().size
	var aspect := vs.x / maxf(vs.y, 1.0)
	var side := clampf(385.0 / maxf(vs.x, 1.0), 0.0, 0.45)       # share of the screen under the panel
	var tn := tan(deg_to_rad(cam.fov * 0.5))
	var dist := maxf((tank.H + 0.16) / (2.0 * tn), (tank.W + 0.12) / (2.0 * tn * aspect * (1.0 - side)))
	var c := Vector3(-side * dist * tn * aspect, tank.STAND_H + tank.H * 0.52, tank.D * 0.5)
	var from := c + Vector3(0, dist * 0.06, dist)
	cam.near = maxf(0.05, dist - 0.14)
	cam.far = 60.0
	cam.transform = Transform3D(Basis.looking_at(c - from, Vector3.UP), from)
	cam.make_current()
	tank.cared_for = true

# ------------------------------------------------------------------ what there is to clean
## The shader draws the algae; this is the same rule without its fine noise: thickest along the edges.
func _make_cells() -> void:
	nx = maxi(4, int(ceil(tank.W / CELL)))
	ny = maxi(3, int(ceil((tank.water_h - _bottom) / CELL)))
	weight.resize(nx * ny)
	clean.resize(nx * ny)
	var a := clampf((start_algae / 100.0 - 0.1) / 0.9, 0.0, 1.0)
	for iy in range(ny):
		for ix in range(nx):
			var p := _cell_pos(ix, iy)
			var edge: float = minf(tank.W * 0.5 - absf(p.x), p.y - _bottom)
			var bias: float = 0.55 * exp(-edge / 0.05) + 0.4 * exp(-absf(p.y - tank.water_h) / 0.025)
			var thr: float = 1.05 - a * 1.25 - bias * minf(1.0, a * 3.0)
			var w: float = clampf((0.68 - thr) / 0.4, 0.0, 1.0)
			w = maxf(w, 0.1 + 0.4 * smoothstep(0.1, 0.55, start_algae / 100.0))      # the thin haze over all of it
			var i := iy * nx + ix
			weight[i] = w
			if w < 0.06 or tank.wiped_at(p) > 0.65:
				clean[i] = 1
			else:
				total += w
				clean[i] = 0

func _cell_pos(ix: int, iy: int) -> Vector3:
	return Vector3((ix + 0.5) / nx * tank.W - tank.W * 0.5, lerpf(_bottom, tank.water_h, (iy + 0.5) / ny), tank.D * 0.5)

func cleaned_fraction() -> float:
	return 1.0 if total <= 0.001 else clampf(got / total, 0.0, 1.0)

# ------------------------------------------------------------------ scene
func _build_scene() -> void:
	pad = Node3D.new()
	add_child(pad)
	var bm := BoxMesh.new()
	bm.size = Vector3(PAD.x, PAD.y, THICK)
	sponge = MeshInstance3D.new()
	sponge.mesh = bm
	sponge_mat = ShaderMaterial.new()
	sponge_mat.shader = SHADER
	sponge.material_override = sponge_mat
	pad.add_child(sponge)
	var g := Pen.new()
	var blue := Color(0.1, 0.42, 0.5)
	g.box(Vector3(PAD.x + 0.006, PAD.y + 0.006, 0.008), Vector3(0, 0, -THICK * 0.5 - 0.002), blue, 0.003)
	g.box(Vector3(0.03, 0.03, 0.016), Vector3(0, 0, -THICK * 0.5 - 0.011), blue.darkened(0.2), 0.004)
	g.commit(pad, Pen.mat(0.4))
	rod = Mk.cyl(self, 0.0065, 0.0065, 1.0, Mk.mat(Color(0.93, 0.93, 0.9), 0.35), Vector3.ZERO, 10)
	bead = MeshInstance3D.new()
	bead.mesh = TankDebris._lump()
	bead.material_override = Mk.mat(Color(0.2, 0.32, 0.08), 0.6)
	add_child(bead)
	bead.visible = false
	for n in [sponge, rod, bead]:
		n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# fine green dust in the water behind the sponge
	cloud = CPUParticles3D.new()
	cloud.amount = 36
	cloud.lifetime = 2.2
	cloud.emitting = false
	cloud.local_coords = false
	cloud.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	cloud.emission_box_extents = Vector3(PAD.x * 0.5, PAD.y * 0.5, 0.006)
	cloud.direction = Vector3(0, -0.4, -1)
	cloud.spread = 60.0
	cloud.initial_velocity_min = 0.01
	cloud.initial_velocity_max = 0.05
	cloud.damping_min = 0.02
	cloud.damping_max = 0.04
	cloud.gravity = Vector3(0, -0.012, 0)
	cloud.scale_amount_min = 0.4
	cloud.scale_amount_max = 1.5
	var fm := SphereMesh.new()
	fm.radius = 0.0028
	fm.height = 0.003
	fm.radial_segments = 5
	fm.rings = 2
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.3, 0.46, 0.12, 0.6)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fm.material = cm
	cloud.mesh = fm
	add_child(cloud)
	# hard, dark spots that a single wipe doesn't take off
	var many := 0 if start_algae < 18.0 else clampi(int(start_algae / 14.0 * clampf(tank.W, 0.5, 1.6)), 2, 9)
	for k in range(many):
		var at := Vector3.ZERO
		for tries in range(12):
			at = Vector3(randf_range(-0.5, 0.5) * (tank.W - PAD.x * 2.0 - 0.04),     # room to rub sideways next to the frame
				 randf_range(tank.floor_y() + 0.03, tank.water_h - 0.04), tank.D * 0.5 + 0.0046)
			if not spots.any(func(s): return s[0].position.distance_to(at) < 0.11):
				break
		var r := randf_range(0.007, 0.013)
		var sp := Pen.new()
		sp.rock(Vector3(r, r * randf_range(0.8, 1.1), 0.0014), Vector3.ZERO, Color(0.07, 0.15, 0.04), randf() * 90.0, 0.4, 12)
		var mi := sp.commit(self, Pen.mat(0.55))
		mi.position = at
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		spots.append([mi, 0.32, 0.32])

func _build_overlay() -> void:
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var r := Fun.game_panel("Scrub the Glass", "sponge", Fun.GREEN, 344)
	overlay.add_child(r[0])
	var v: VBoxContainer = r[1]
	v.add_child(Fun.keys([[["Left mouse"], "hold and wipe"]]))
	var m := Fun.meter("check", "Clean", Fun.TEAL)
	bar = m[1]
	num = m[2]
	v.add_child(m[0])
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	spots_chip = Fun.chip("", Fun.PAPER, Fun.INK, "leaf", 16)
	streak_chip = Fun.chip("", Fun.YELLOW, Fun.INK, "star", 16)
	row.add_child(spots_chip)
	row.add_child(streak_chip)
	v.add_child(row)
	info = Fun.small("Rub back and forth over dark spots", Color(1, 0.96, 0.88), 19)
	v.add_child(info)
	var b := Fun.done(Button.new())
	b.text = "Done [E]"
	b.pressed.connect(func(): main.hud.close_panel())
	v.add_child(b)

var bar: Fun.Gauge
var num: Label
var spots_chip: PanelContainer
var streak_chip: PanelContainer
var _streak_was := 0

func _update_overlay() -> void:
	if info == null:
		return
	var c: float = cleaned_fraction()
	bar.put(c, Fun.TEAL if c < 0.95 else Fun.GREEN)
	num.text = "%d%%" % int(c * 100.0)
	info.modulate.a = 0.0 if spots.is_empty() else 1.0
	spots_chip.get_meta("label").text = "%d hard spots" % spots.size()
	streak_chip.get_meta("label").text = "Streak %d" % streak
	if streak > _streak_was:
		Fun.pop(streak_chip)
	_streak_was = streak

# ------------------------------------------------------------------ input
func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseMotion:
		_aim(event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_aim(event.position)
		pressing = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		main.hud.close_panel()
		get_viewport().set_input_as_handled()

func _aim(mp: Vector2) -> void:
	if cam == null:
		return
	var wr: Node3D = tank.water_root
	var o: Vector3 = wr.to_local(cam.project_ray_origin(mp))
	var d: Vector3 = wr.global_basis.inverse() * cam.project_ray_normal(mp)
	if absf(d.z) < 0.001:
		return
	target = o + d * ((tank.D * 0.5 - o.z) / d.z)
	_hold_inside()

func _hold_inside() -> void:
	target.x = clampf(target.x, -tank.W * 0.5 + PAD.x * 0.5 + 0.006, tank.W * 0.5 - PAD.x * 0.5 - 0.006)
	target.y = clampf(target.y, _low(), tank.water_h - PAD.y * 0.4)
	target.z = _glass_z()

func _low() -> float:
	return tank.floor_y() + PAD.y * 0.5 + 0.002

# ------------------------------------------------------------------ wiping
func _process(delta: float) -> void:
	if finished:
		return
	tank.warn_label.visible = false       # the ALGAE sign would float in front of the lid
	_hold_inside()
	press = move_toward(press, 1.0 if pressing and shine < 0.0 else 0.0, delta * 9.0)
	var want := target - Vector3(0, 0, 0.035 * (1.0 - press))
	pad.position = pad.position.lerp(want, clampf(delta * 20.0, 0.0, 1.0))
	var step := pad.position - _last
	vel = vel.lerp(step / maxf(delta, 0.001), clampf(delta * 12.0, 0.0, 1.0))
	# the sponge squashes against the glass and drags a little behind the hand
	sponge.scale = Vector3(1.0 + 0.05 * press, 1.0 + 0.05 * press, 1.0 - 0.25 * press)
	sponge.position.z = THICK * 0.125 * press
	pad.rotation.z = lerpf(pad.rotation.z, clampf(-vel.x * 0.16, -0.16, 0.16), clampf(delta * 10.0, 0.0, 1.0))
	_place_rod()
	var moved := Vector2(step.x, step.y).length()
	var took := 0.0
	if press > 0.6:
		if _wiped < 0.0:
			_last = pad.position
		took = _wipe(_last, pad.position)
		_rub_spots(pad.position, moved)
		_sounds(Vector2(step.x, step.y), took, delta)
		_wiped = 1.0
	elif _wiped > 0.0:
		_wiped = -1.0
		_drop_bead()
	_last = pad.position
	streak_t -= delta
	_chime_t -= delta
	if streak_t <= 0.0:
		streak = 0
		_note = 0
	load_ += took * 0.35
	grime = clampf(grime + took * 0.02, 0.0, 0.85)
	sponge_mat.set_shader_parameter("grime", grime)
	cloud.position = pad.position - Vector3(0, 0, THICK)
	cloud.emitting = took > 0.02
	_update_bead(Vector2(step.x, step.y))
	_scare_t -= delta
	if _scare_t <= 0.0:
		_scare_t = 0.15
		_make_room()
	if shine < 0.0 and total > 0.0 and cleaned_fraction() >= 0.93 and spots.is_empty():
		_spotless()
	if shine >= 0.0:
		shine += delta * 0.85
		tank.glass_mat.set_shader_parameter("gleam", shine)
		tank.wipe_columns(shine)
		if shine > 1.75:
			main.hud.close_panel()
			return
	_update_overlay()

func _place_rod() -> void:
	var a := pad.position - Vector3(0, 0, THICK * 0.5 + 0.016)
	var b := Vector3(a.x * 0.85, tank.water_h + 0.75, a.z + 0.03)
	var d := b - a
	var y := d.normalized()
	var x := y.cross(Vector3.BACK).normalized()
	rod.transform = Transform3D(Basis(x, y * d.length(), x.cross(y)), (a + b) * 0.5)

## Takes the algae off under the sponge between two points. Returns how much came off (in patches).
func _wipe(a: Vector3, b: Vector3) -> float:
	var low: bool = b.y <= _low() + PAD.y * 0.22          # down on the gravel: the sponge's edge reaches along it, too
	var high: bool = b.y >= tank.water_h - PAD.y * 0.6
	tank.wipe_glass(a, b, PAD * 0.5, low, high)
	var took := 0.0
	var x0 := clampi(int((minf(a.x, b.x) - PAD.x * 0.5) / tank.W * nx + nx * 0.5) - 1, 0, nx - 1)
	var x1 := clampi(int((maxf(a.x, b.x) + PAD.x * 0.5) / tank.W * nx + nx * 0.5) + 1, 0, nx - 1)
	for iy in range(ny):
		var cy := lerpf(_bottom, tank.water_h, (iy + 0.5) / ny)
		if (cy < minf(a.y, b.y) - PAD.y and not low) or (cy > maxf(a.y, b.y) + PAD.y and not high):
			continue
		for ix in range(x0, x1 + 1):
			var i := iy * nx + ix
			if clean[i] == 1:
				continue
			var p := _cell_pos(ix, iy)
			if tank.wiped_at(p) < 0.65:
				continue
			clean[i] = 1
			got += weight[i]
			took += weight[i]
			streak = streak + 1
			best = maxi(best, streak)
			streak_t = 1.3
			if weight[i] > 0.3 and _chime_t <= 0.0:
				_chime_t = 0.11
				_note += 1
				Sfx.play("click", -17.0, 0.9 + (_note % 15) * 0.055)
				_sparkle(p, 0.011)
	return took

func _rub_spots(p: Vector3, moved: float) -> void:
	for s in spots.duplicate():
		var mi: Node3D = s[0]
		if absf(mi.position.x - p.x) > PAD.x * 0.5 or absf(mi.position.y - p.y) > PAD.y * 0.5:
			continue
		s[1] -= moved
		var k := clampf(s[1] / s[2], 0.0, 1.0)
		mi.scale = Vector3(0.45 + 0.55 * k, 0.45 + 0.55 * k, 1.0)
		if s[1] <= 0.0:
			spots.erase(s)
			_sparkle(mi.position, 0.03)
			for q in range(4):
				_clump(mi.position - Vector3(0, 0, 0.03), Color(0.09, 0.18, 0.05), 0.0025)
			mi.queue_free()
			Sfx.play("pickup", -9.0, 1.15 + 0.08 * minf(streak * 0.2, 5.0))
			streak += 2
			streak_t = 1.6

## One soft rub per stroke: dull on algae, a squeak on clean glass.
func _sounds(step: Vector2, took: float, delta: float) -> void:
	_squeak_t -= delta
	if step.length() < 0.0005:
		return
	_stroke += step.length()
	var turned := _dir != Vector2.ZERO and step.normalized().dot(_dir) < -0.2
	if turned and load_ > 0.6:
		_drop_bead()
	if (turned or _stroke > 0.2) and _squeak_t <= 0.0:
		_squeak_t = 0.2
		_stroke = 0.0
		var rate := clampf(vel.length() * 0.5, 0.0, 0.35)
		if took > 0.0 or load_ > 0.2:
			Sfx.play("rub", -19.0, randf_range(0.62, 0.72) + rate * 0.5)
		else:
			Sfx.play("rub", -21.0, randf_range(1.0, 1.12) + rate)
	_dir = _dir.lerp(step.normalized(), 0.4).normalized() if not turned else step.normalized()

func _update_bead(step: Vector2) -> void:
	bead.visible = load_ > 0.05 and press > 0.3
	if not bead.visible:
		return
	var across := absf(_dir.x) > absf(_dir.y)
	var at := Vector3(signf(_dir.x) * (PAD.x * 0.5 + 0.004), 0, 0) if across else Vector3(0, signf(_dir.y) * (PAD.y * 0.5 + 0.004), 0)
	var fat := 0.003 + 0.0055 * minf(1.0, load_ / 2.5)
	bead.position = pad.position + at + Vector3(0, 0, THICK * 0.3)
	bead.scale = Vector3(fat, PAD.y * 0.46, fat) if across else Vector3(PAD.x * 0.46, fat, fat)
	if load_ > 3.0:
		_drop_bead()

func _drop_bead() -> void:
	if load_ < 0.15:
		load_ = 0.0
		return
	var n := clampi(int(load_ * 2.5), 2, 7)
	var from := bead.position if bead.visible else pad.position
	for k in range(n):
		_clump(from + Vector3(randf_range(-0.02, 0.02), randf_range(-0.02, 0.02), -0.012), Color(0.2, 0.33, 0.09).lerp(Color(0.32, 0.45, 0.12), randf()), randf_range(0.002, 0.0042))
	load_ = 0.0

## A clump of algae sinks away, and drifts to the filter like any other gunk.
func _clump(p: Vector3, col: Color, r: float) -> void:
	if tank.debris:
		col.a = 0.9
		tank.debris.add(TankDebris.GUNK, p, Vector3(randf_range(-0.03, 0.03), randf_range(-0.03, 0.0), randf_range(-0.05, -0.01)),
			Vector3(r * randf_range(1.0, 2.0), r * 0.6, r), col, randf_range(14.0, 26.0))

## Fish keep clear of the sponge, and plants it brushes past sway.
func _make_room() -> void:
	for f in tank.fish_nodes:
		if is_instance_valid(f) and f.position.distance_to(pad.position) < 0.08 + f.L * 0.6:
			f.shy_away(pad.position)
	if vel.length() > 0.1:
		for pl in tank.plant_nodes:
			if is_instance_valid(pl) and absf(pl.position.x - pad.position.x) < 0.09 and pl.position.z > tank.D * 0.5 - 0.12:
				tank.wiggle_plant(pl)

func _sparkle(p: Vector3, size: float) -> void:
	if _star == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for k in range(8):
			var a0 := TAU * k / 8.0
			var a1 := TAU * (k + 1) / 8.0
			for q in [Vector3.ZERO, Vector3(cos(a1), sin(a1), 0) * (1.0 if k % 2 == 1 else 0.16), Vector3(cos(a0), sin(a0), 0) * (1.0 if k % 2 == 0 else 0.16)]:
				st.add_vertex(q)
		_star = st.commit()
	var mi := MeshInstance3D.new()
	mi.mesh = _star
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(1, 1, 0.94, 0.95)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(p.x + randf_range(-0.012, 0.012), p.y + randf_range(-0.012, 0.012), tank.D * 0.5 + 0.007)
	mi.rotation.z = randf() * 0.5
	mi.scale = Vector3.ONE * size * 0.2
	add_child(mi)
	var tw := mi.create_tween()
	tw.tween_property(mi, "scale", Vector3.ONE * size, 0.12).set_ease(Tween.EASE_OUT)
	tw.tween_property(mi, "scale", Vector3.ONE * size * 0.05, 0.3)
	tw.parallel().tween_property(m, "albedo_color:a", 0.0, 0.3)
	tw.tween_callback(mi.queue_free)

## The last wisps go by themselves: no hunting for crumbs. A gleam runs over the glass.
func _spotless() -> void:
	shine = 0.0
	pressing = false
	got = total
	_drop_bead()
	for k in range(9):
		_sparkle(Vector3(randf_range(-0.45, 0.45) * tank.W, randf_range(0.2, 0.95) * tank.water_h, 0), randf_range(0.015, 0.035))
	Sfx.play("achievement", -8.0)
	Game.reputation = minf(100.0, Game.reputation + 0.5)
	Game.emit_signal("notify", "Crystal clear! Best streak: %d." % best, Color(0.7, 1, 0.8))

func finish() -> void:
	if is_instance_valid(tank):
		tank.cared_for = false
	if finished:
		return
	finished = true
	tank.glass_mat.set_shader_parameter("gleam", -1.0)
	tank.set_hood_open(false)
	tank.light_strip.visible = true
	if is_instance_valid(tank.thermo_root):
		tank.thermo_root.visible = true
	tank._update_labels()
	var k := cleaned_fraction() if total > 0.0 else 0.0
	if shine >= 0.0:
		tank.clear_wipe_map()
		tank.td.algae = float(tank.td.algae) * 0.02
	elif k > 0.02:
		tank.td.algae = float(tank.td.algae) * (1.0 - 0.8 * k)
	if k > 0.02:
		if k > 0.15:
			Game.track("cleanings")
		tank.refresh_visuals()
		if shine < 0.0:
			Game.emit_signal("notify", "Glass cleaned: algae %d%% -> %d%%." % [int(start_algae), int(tank.td.algae)], Color(0.6, 1, 0.7))
	if main.player and main.player.cam:
		main.player.cam.make_current()
	queue_free()

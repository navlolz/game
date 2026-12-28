class_name TruckBuild
## The delivery truck: a short-nosed box truck with a smooth painted cab, riveted cargo box with a
## roll-up door, steel wheels (double at the back), lamps, mirrors and everything under the frame.
## Built with its nose along +Z, ground at y = 0. Returns the parts that move or light up.

const PANEL := preload("res://shaders/truck_panel.gdshader")
const BLUE := Color(0.03, 0.27, 0.5)
const WHEEL_R := 0.4

static func build(parent: Node3D) -> Dictionary:
	var m := Node3D.new()
	m.name = "Truck"
	m.rotation.y = PI
	parent.add_child(m)
	var paint := CarBuild.paint(BLUE)
	paint.metallic = 0.25
	var black := Mk.mat(Color(0.035, 0.035, 0.04), 0.65)
	var trim := Mk.mat(Color(0.09, 0.09, 0.1), 0.75)
	var steel := Mk.mat(Color(0.14, 0.14, 0.15), 0.6, 0.5)
	var alu := Mk.mat(Color(0.66, 0.68, 0.7), 0.35, 0.8)
	var chrome := Mk.mat(Color(0.8, 0.82, 0.84), 0.15, 0.95)
	_cab(m, paint, black, trim, chrome)
	_cargo(m, black, trim, alu, chrome)
	# ---- frame and what hangs from it
	for sx in [-0.42, 0.42]:
		Mk.box(m, Vector3(0.09, 0.2, 5.5), steel, Vector3(sx, 0.7, -0.45))
	for z in [-2.6, -1.0, 0.2]:
		Mk.box(m, Vector3(0.8, 0.12, 0.09), steel, Vector3(0, 0.7, z))
	for z in [-1.75, 2.0]:
		_rod(m, 0.06, 1.7, steel, Vector3(0, WHEEL_R, z))
	Mk.sphere(m, 0.17, steel, Vector3(0, WHEEL_R, -1.75))
	var tank := Mk.cyl(m, 0.23, 0.23, 0.95, alu, Vector3(0.78, 0.62, 0.05), 20)
	tank.rotation.x = PI * 0.5
	for z in [-0.25, 0.35]:
		var strap := Mk.cyl(m, 0.236, 0.236, 0.04, black, Vector3(0.78, 0.62, z), 20)
		strap.rotation.x = PI * 0.5
	Mk.box(m, Vector3(0.42, 0.36, 0.7), trim, Vector3(-0.78, 0.65, 0.0))                          # battery box
	var pipe := Mk.cyl(m, 0.035, 0.035, 0.9, steel, Vector3(-0.62, 0.42, -2.5), 10)
	pipe.rotation.x = PI * 0.5
	for sx in [-1.0, 1.0]:
		Mk.box(m, Vector3(0.5, 0.5, 0.012), black, Vector3(sx * 0.8, 0.46, -2.33))                 # mud flaps
		for y in [0.5, 0.74]:                                                                       # side guard rails
			Mk.box(m, Vector3(0.03, 0.07, 1.0), alu, Vector3(sx * 1.05, y, -0.72))
	# ---- wheels
	var wheels := []
	for sx in [-1.0, 1.0]:
		wheels.append(_wheel(m, Vector3(sx * 0.87, WHEEL_R, 2.0), sx, false, alu, black))
		wheels.append(_wheel(m, Vector3(sx * 0.82, WHEEL_R, -1.75), sx, true, alu, black))
	# ---- lamps that switch: brake lights and hazard flashers
	var brake := StandardMaterial3D.new()
	brake.albedo_color = Color(0.5, 0.02, 0.02)
	brake.roughness = 0.2
	brake.emission_enabled = true
	brake.emission = Color(1.0, 0.05, 0.03)
	brake.emission_energy_multiplier = 0.4
	var amber := StandardMaterial3D.new()
	amber.albedo_color = Color(0.75, 0.33, 0.03)
	amber.roughness = 0.2
	amber.emission_enabled = true
	amber.emission = Color(1.0, 0.45, 0.05)
	amber.emission_energy_multiplier = 0.15
	var lamps := Node3D.new()
	lamps.name = "Lamps"
	m.add_child(lamps)
	for sx in [-1.0, 1.0]:
		for spec in [[0.94, brake], [0.76, amber]]:
			_disc(m, 0.082, 0.03, black, Vector3(sx * spec[0], 0.78, -2.94))
			_disc(lamps, 0.07, 0.03, spec[1], Vector3(sx * spec[0], 0.78, -2.952))
		_disc(m, 0.06, 0.03, Mk.mat(Color(0.85, 0.85, 0.85), 0.2), Vector3(sx * 0.6, 0.78, -2.95))   # reversing lamp
		Mk.box(lamps, Vector3(0.09, 0.13, 0.05), amber, Vector3(sx * 0.87, 1.0, 2.94)).rotation.y = sx * 0.55
	StaticBatch.fuse(m, wheels + [lamps])
	for w in wheels:
		StaticBatch.fuse(w)
	Surf.dress(m, 1.0, [lamps])
	return {"wheels": wheels, "brake": brake, "amber": amber}

static func _rod(p: Node3D, r: float, l: float, mat: Material, pos: Vector3) -> void:
	Mk.cyl(p, r, r, l, mat, pos, 12).rotation.z = PI * 0.5

## A round lamp facing along Z.
static func _disc(p: Node3D, r: float, d: float, mat: Material, pos: Vector3) -> void:
	Mk.cyl(p, r, r, d, mat, pos, 20).rotation.x = PI * 0.5

static func _cab(m: Node3D, paint: Material, black: Material, trim: Material, chrome: Material) -> void:
	# painted lower body: doors, then the bonnet dropping towards a rounded nose
	const Z0 := 0.98
	const Z1 := 3.02
	const BELT := 1.42
	const HW := 1.0
	var rings := []
	for k in range(25):
		var s := k / 24.0
		var z := lerpf(Z0, Z1, s)
		var top := lerpf(BELT, 1.2, smoothstep(0.62, 0.98, s))
		var nose := pow(1.0 - pow(s, 14.0), 0.3) if s < 1.0 else 0.0
		var hh := (top - 0.52) * 0.5 * maxf(nose, 0.72)
		rings.append(CarBuild._ring(z, (top + 0.52) * 0.5 - (1.0 - nose) * 0.03, HW * lerpf(0.86, 1.0, nose), hh, 28, 7.0))
	CarBuild.loft(m, rings, paint)
	# windows all round, dark like real tinted glass by day
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.05, 0.07, 0.085)
	glass.metallic = 0.4
	glass.metallic_specular = 1.0
	glass.roughness = 0.05
	glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	const ROOF := 2.2
	var gl := []
	for k in range(13):
		var t := k / 12.0
		var h := (ROOF - BELT) * clampf((1.0 - t) / 0.46, 0.02, 1.0)
		gl.append(CarBuild._ring(lerpf(Z0, 2.52, t), BELT - 0.04 + h * 0.5, lerpf(0.965, 0.89, h / (ROOF - BELT)), h * 0.5 + 0.03, 28, 8.0))
	CarBuild.loft(m, gl, glass)
	# roof with a rounded front edge
	var rr := []
	for k in range(11):
		var t := k / 10.0
		var e := pow(1.0 - pow(t, 6.0), 0.4) if t < 1.0 else 0.0
		rr.append(CarBuild._ring(lerpf(Z0, 1.86, t), ROOF + 0.02 - (1.0 - e) * 0.02, 0.905 * lerpf(0.94, 1.0, e), 0.065 * maxf(e, 0.3), 28, 5.0))
	CarBuild.loft(m, rr, paint)
	for sx in [-1.0, 1.0]:
		# windscreen pillar, and the solid panel behind the door
		_beam(m, Vector3(sx * 0.955, BELT - 0.03, 2.5), Vector3(sx * 0.885, ROOF, 1.8), 0.075, paint)
		Mk.box(m, Vector3(0.05, 0.8, 0.3), paint, Vector3(sx * 0.93, 1.79, 1.12)).rotation.z = sx * 0.09
		# quarter-light bar, door seams, handle, sill step
		_beam(m, Vector3(sx * 0.963, BELT - 0.02, 2.12), Vector3(sx * 0.93, 1.86, 2.1), 0.022, black)
		for z in [1.24, 2.26]:
			Mk.box(m, Vector3(0.006, 0.76, 0.01), black, Vector3(sx * 1.0, 0.98, z))
		Mk.box(m, Vector3(0.006, 0.01, 1.02), black, Vector3(sx * 1.0, 0.61, 1.75))
		Mk.box(m, Vector3(0.012, 0.055, 0.19), black, Vector3(sx * 1.0, 1.24, 1.4))
		Mk.box(m, Vector3(0.03, 0.026, 0.15), chrome, Vector3(sx * 1.012, 1.245, 1.4))
		Mk.box(m, Vector3(0.2, 0.05, 0.62), trim, Vector3(sx * 0.93, 0.45, 1.24))
		# wheel arch: a dark well with a rubber lip
		CarBuild.arch(m, Vector3(sx * 0.99, WHEEL_R + 0.05, 2.0), sx, 0.5, 0.02, 0.05, black, trim)
		# big truck mirrors on two arms
		for y in [1.55, 1.95]:
			_beam(m, Vector3(sx * 0.93, y, 2.1), Vector3(sx * 1.2, y, 2.2), 0.024, black)
		var mh := CarBuild.loft(m, [CarBuild._ring(-0.05, 0, 0.07, 0.17, 16, 4.0), CarBuild._ring(-0.045, 0, 0.1, 0.24, 16, 4.0),
			CarBuild._ring(0.02, 0, 0.095, 0.23, 16, 4.0), CarBuild._ring(0.06, 0, 0.05, 0.15, 16, 4.0)], black)
		mh.position = Vector3(sx * 1.24, 1.75, 2.2)
		Mk.box(m, Vector3(0.155, 0.38, 0.004), chrome, Vector3(sx * 1.24, 1.75, 2.147))
		# headlamp: chrome bowl behind a clear lens
		var bowl := Mk.box(m, Vector3(0.33, 0.21, 0.05), black, Vector3(sx * 0.67, 1.0, 2.995))
		bowl.rotation.y = sx * 0.1
		_disc(m, 0.088, 0.05, chrome, Vector3(sx * 0.67, 1.0, 3.005))
		Mk.sphere(m, 0.078, Mk.mat(Color(0.96, 0.96, 0.9), 0.08, 0.1, 1.2), Vector3(sx * 0.67, 1.0, 3.025), Vector3(1, 1, 0.35), 16)
	# grille, bumper, plate, wipers, bonnet line, badge
	Mk.box(m, Vector3(0.92, 0.27, 0.04), black, Vector3(0, 0.98, 3.005))
	for k in range(5):
		Mk.box(m, Vector3(0.9, 0.018, 0.03), chrome, Vector3(0, 0.88 + k * 0.05, 3.025))
	Mk.box(m, Vector3(1.6, 0.012, 0.012), black, Vector3(0, 1.17, 3.0))
	var bp := []
	for k in range(9):
		var t := k / 8.0
		bp.append(CarBuild._ring(lerpf(2.78, 3.14, t), 0.61, 1.02 - pow(t, 5.0) * 0.09, 0.13 - pow(t, 6.0) * 0.035, 24, 6.0))
	CarBuild.loft(m, bp, trim)
	Mk.box(m, Vector3(0.36, 0.13, 0.012), Mk.mat(Color(0.92, 0.92, 0.88), 0.5), Vector3(0, 0.61, 3.146))
	var pl := Mk.label(m, "FNX 482", 48, Vector3(0, 0.61, 3.155), Color(0.08, 0.12, 0.3))
	pl.pixel_size = 0.0017
	pl.outline_size = 0
	pl.double_sided = false
	for x in [-0.42, 0.3]:
		_beam(m, Vector3(x, 1.43, 2.54), Vector3(x + 0.42, 1.66, 2.36), 0.014, black)

static func _cargo(m: Node3D, black: Material, trim: Material, alu: Material, chrome: Material) -> void:
	const W := 2.2
	const Y0 := 0.92
	const H := 2.05
	const ZB := -2.88
	const LEN := 3.8
	var zc := ZB + LEN * 0.5
	var pm := ShaderMaterial.new()
	pm.shader = PANEL
	pm.set_shader_parameter("size", Vector3(W, H, LEN))
	Mk.box(m, Vector3(W, H, LEN), pm, Vector3(0, Y0 + H * 0.5, zc))
	# aluminium rails along every edge, with cast corner caps
	for sx in [-1.0, 1.0]:
		var x: float = sx * (W * 0.5 - 0.02)
		Mk.box(m, Vector3(0.07, 0.09, LEN + 0.02), alu, Vector3(x, Y0 + H - 0.03, zc))
		Mk.box(m, Vector3(0.07, 0.13, LEN + 0.02), alu, Vector3(x, Y0 + 0.05, zc))
		for z in [ZB + 0.03, ZB + LEN - 0.03]:
			Mk.box(m, Vector3(0.078, H - 0.06, 0.085), alu, Vector3(x, Y0 + H * 0.5, z))
			Mk.sphere(m, 0.062, alu, Vector3(x, Y0 + H - 0.03, z), Vector3.ONE, 12)
		# side marker lamps and reflector tape
		for z in [ZB + 0.2, ZB + LEN - 0.2]:
			Mk.box(m, Vector3(0.02, 0.035, 0.09), Mk.mat(Color(0.8, 0.35, 0.05), 0.25, 0.0, 0.5), Vector3(sx * (W * 0.5 + 0.02), Y0 + 0.055, z))
		for k in range(8):
			Mk.box(m, Vector3(0.004, 0.035, 0.2), Mk.mat(Color(0.7, 0.08, 0.06) if k % 2 == 0 else Color(0.85, 0.85, 0.83), 0.35),
				Vector3(sx * (W * 0.5 + 0.017), Y0 + 0.055, zc - 0.84 + k * 0.24))
	for z in [ZB, ZB + LEN]:
		Mk.box(m, Vector3(W - 0.1, 0.09, 0.05), alu, Vector3(0, Y0 + H - 0.03, z))
	for x in [-0.9, -0.12, 0.0, 0.12, 0.9]:
		Mk.box(m, Vector3(0.09, 0.03, 0.03), Mk.mat(Color(0.8, 0.35, 0.05), 0.25, 0.0, 0.5), Vector3(x, Y0 + H - 0.03, ZB + LEN + 0.035))
		Mk.box(m, Vector3(0.09, 0.03, 0.03), Mk.mat(Color(0.65, 0.03, 0.03), 0.25, 0.0, 0.5), Vector3(x, Y0 + H - 0.03, ZB - 0.035))
	# roll-up door: slats in a frame, with a lift strap and latch
	var door := Mk.mat(Color(0.74, 0.75, 0.75), 0.45, 0.1)
	Mk.box(m, Vector3(1.96, 1.84, 0.02), black, Vector3(0, Y0 + 1.0, ZB - 0.006))
	for k in range(9):
		var sl := Mk.box(m, Vector3(1.92, 0.194, 0.03), door, Vector3(0, Y0 + 0.19 + k * 0.2, ZB - 0.02))
		sl.rotation.x = 0.025
	Mk.box(m, Vector3(0.2, 0.1, 0.03), trim, Vector3(0, Y0 + 0.24, ZB - 0.045))
	Mk.box(m, Vector3(0.05, 0.2, 0.035), chrome, Vector3(0, Y0 + 0.2, ZB - 0.06))
	# bumper step with grip strips
	Mk.box(m, Vector3(2.12, 0.05, 0.32), trim, Vector3(0, 0.62, ZB - 0.1))
	Mk.box(m, Vector3(2.12, 0.24, 0.05), trim, Vector3(0, 0.78, ZB - 0.03))
	for k in range(4):
		Mk.box(m, Vector3(2.04, 0.008, 0.02), alu, Vector3(0, 0.649, ZB - 0.21 + k * 0.05))
	# lettering, and one of our fish on each side
	for sx in [-1.0, 1.0]:
		for ln in [["FINS EXPRESS", 150, 2.45, 0.0026, Color(0.03, 0.24, 0.45)], ["Live fish & aquarium supplies", 64, 2.13, 0.0022, Color(0.1, 0.32, 0.48)],
				["555-0147   finsexpress.example", 48, 1.17, 0.0019, Color(0.88, 0.94, 0.97)]]:
			var t := Mk.label(m, ln[0], ln[1], Vector3(sx * (W * 0.5 + 0.004), ln[2], zc), ln[4])
			t.pixel_size = ln[3]
			t.outline_size = 0
			t.double_sided = false
			t.rotation.y = sx * PI * 0.5
	var back := Mk.label(m, "FINS EXPRESS", 96, Vector3(0, Y0 + 1.28, ZB - 0.042), Color(0.03, 0.24, 0.45))
	back.pixel_size = 0.0026
	back.outline_size = 0
	back.double_sided = false
	back.rotation.y = PI

## A wheel on its own pivot (turns about X): tyre with a rounded shoulder and grooves, dished steel rim,
## lug nuts and hub. twin = two tyres side by side.
static func _wheel(m: Node3D, pos: Vector3, sx: float, twin: bool, alu: Material, black: Material) -> Node3D:
	var w := Node3D.new()
	w.name = "Wheel"
	w.position = pos
	m.add_child(w)
	var rubber := Mk.mat(Color(0.045, 0.045, 0.048), 0.92)
	var rim := Mk.mat(Color(0.78, 0.79, 0.8), 0.35, 0.6)
	for off in ([0.12, -0.13] if twin else [0.05]):
		var o: float = off * sx
		var tr := []
		for q in [[-0.11, 0.27], [-0.115, 0.34], [-0.1, 0.385], [-0.07, 0.4], [-0.045, 0.4], [-0.04, 0.388], [-0.03, 0.388], [-0.025, 0.4],
				[0.025, 0.4], [0.03, 0.388], [0.04, 0.388], [0.045, 0.4], [0.07, 0.4], [0.1, 0.385], [0.115, 0.34], [0.11, 0.27]]:
			tr.append(CarBuild._ring(q[0], 0, q[1], q[1], 32, 2.0))
		var t := CarBuild.loft(w, tr, rubber)
		t.rotation.y = PI * 0.5
		t.position.x = o
	var face: float = sx * ((0.12 if twin else 0.05) + 0.112)
	# rim: outer flange, then dished in (rear) or out (front) to the hub
	var dish := -0.07 if twin else 0.02
	_ringx(w, 0.275, 0.03, rim, face)
	_ringx(w, 0.24, 0.012, black, face + sx * 0.012)
	var plate := Mk.cyl(w, 0.215 if sx > 0 else 0.235, 0.235 if sx > 0 else 0.215, 0.03, rim, Vector3(face + sx * maxf(0.02, 0.02 + dish), 0, 0), 28)
	plate.rotation.z = -PI * 0.5
	for k in range(8):
		var a := k * TAU / 8.0
		_ringx(w, 0.028, 0.034, black, face + sx * maxf(0.02, 0.02 + dish), Vector2(cos(a), sin(a)) * 0.178)
	_ringx(w, 0.085, 0.07, alu, face + sx * 0.04)
	_ringx(w, 0.045, 0.1, black, face + sx * 0.045)
	for k in range(6):
		var a := (k + 0.5) * TAU / 6.0
		_ringx(w, 0.013, 0.06, alu, face + sx * 0.035, Vector2(cos(a), sin(a)) * 0.115)
	return w

static func _ringx(p: Node3D, r: float, d: float, mat: Material, x: float, off := Vector2.ZERO) -> void:
	Mk.cyl(p, r, r, d, mat, Vector3(x, off.x, off.y), 24 if r > 0.05 else 8).rotation.z = PI * 0.5

## A square bar from a to b.
static func _beam(p: Node3D, a: Vector3, b: Vector3, th: float, mat: Material) -> void:
	var d := b - a
	var mi := Mk.box(p, Vector3(th, th, d.length()), mat, (a + b) * 0.5)
	mi.basis = Basis.looking_at(d.normalized(), Vector3.UP if absf(d.normalized().y) < 0.95 else Vector3.RIGHT)

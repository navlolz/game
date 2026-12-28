class_name OfficeBuild
## Back-room furniture: the order computer's desk (monitor, keyboard, mouse, tower, clutter),
## an office chair and steel pallet racking.

const WOOD := preload("res://shaders/wood.gdshader")

static func _wood(col: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = WOOD
	m.set_shader_parameter("color", col)
	m.set_shader_parameter("mode", 1)
	return m

static func _no_shadow(mi: MeshInstance3D) -> MeshInstance3D:
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## Desk, centred on parent's origin, user sits on +z looking toward -z.
static func desk(p: Node3D) -> void:
	var steel := Mk.mat(Color(0.16, 0.16, 0.17), 0.45, 0.7)
	var alu := Mk.mat(Color(0.75, 0.76, 0.78), 0.3, 0.9)
	var black := Mk.mat(Color(0.03, 0.03, 0.035), 0.35, 0.1)
	var plastic := Mk.mat(Color(0.07, 0.07, 0.08), 0.6)
	# top: oak laminate with a dark edge band
	Mk.box(p, Vector3(1.6, 0.03, 0.78), _wood(Color(0.62, 0.46, 0.3)), Vector3(0, 0.765, 0))
	Mk.box(p, Vector3(1.604, 0.032, 0.004), Mk.mat(Color(0.15, 0.12, 0.1), 0.5), Vector3(0, 0.765, 0.39))
	# steel T-leg frame
	for sx in [-1, 1]:
		Mk.box(p, Vector3(0.06, 0.72, 0.06), steel, Vector3(sx * 0.72, 0.39, 0))
		Mk.box(p, Vector3(0.07, 0.035, 0.72), steel, Vector3(sx * 0.72, 0.0175, 0))
		for sz in [-1, 1]:
			Mk.cyl(p, 0.018, 0.018, 0.012, Mk.mat(Color(0.05, 0.05, 0.05), 0.9), Vector3(sx * 0.72, 0.006, sz * 0.33), 10)
		Mk.box(p, Vector3(0.05, 0.03, 0.7), steel, Vector3(sx * 0.72, 0.735, 0))
	Mk.box(p, Vector3(1.4, 0.05, 0.03), steel, Vector3(0, 0.72, -0.3))
	Mk.box(p, Vector3(1.38, 0.3, 0.012), Mk.mat(Color(0.2, 0.2, 0.21), 0.5, 0.6), Vector3(0, 0.55, -0.34))   # modesty panel
	# monitor: thin black bezel, curved back shell, aluminium stand
	var mon := Node3D.new()
	mon.position = Vector3(0, 0.78, -0.2)
	p.add_child(mon)
	Mk.box(mon, Vector3(0.24, 0.008, 0.17), alu, Vector3(0, 0.004, 0))
	var neck := Mk.box(mon, Vector3(0.06, 0.3, 0.018), alu, Vector3(0, 0.16, -0.05))
	neck.rotation.x = -0.12
	Mk.box(mon, Vector3(0.64, 0.38, 0.016), black, Vector3(0, 0.37, -0.015))
	_no_shadow(Mk.sphere(mon, 0.5, plastic, Vector3(0, 0.36, -0.03), Vector3(0.56, 0.32, 0.04), 20))
	var scr := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.618, 0.348)
	scr.mesh = q
	var sm := StandardMaterial3D.new()          # the wallpaper of the shop computer
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_texture = preload("res://assets/desk_wall.jpg")
	scr.material_override = sm
	scr.position = Vector3(0, 0.378, -0.0065)
	mon.add_child(scr)
	Mk.box(mon, Vector3(0.006, 0.003, 0.002), Mk.mat(Color(1, 1, 1), 0.5, 0.0, 2.0), Vector3(0.29, 0.186, -0.006))   # power LED
	# cable down the back
	Mk.cyl(p, 0.005, 0.005, 0.5, plastic, Vector3(0.05, 0.6, -0.33), 6)
	# keyboard with real rows of keys
	var kb := Node3D.new()
	kb.position = Vector3(-0.04, 0.782, 0.1)
	kb.rotation.x = 0.06
	p.add_child(kb)
	Mk.box(kb, Vector3(0.44, 0.016, 0.145), Mk.mat(Color(0.12, 0.12, 0.13), 0.5, 0.3), Vector3(0, 0.008, 0))
	var keymat := Mk.mat(Color(0.18, 0.18, 0.19), 0.7)
	var key_mesh := BoxMesh.new()
	key_mesh.size = Vector3(0.0235, 0.008, 0.0225)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = key_mesh
	var keys := []
	for r in range(5):
		for c in range(15):
			var x := -0.195 + c * 0.0262 + (0.006 if r % 2 else 0.0)
			keys.append(Transform3D(Basis(), Vector3(x, 0.02, -0.055 + r * 0.025)))
	# space bar row
	for c in [0, 1, 2]:
		keys.append(Transform3D(Basis(), Vector3(-0.195 + c * 0.0262, 0.02, 0.07)))
	keys.append(Transform3D(Basis().scaled(Vector3(5.2, 1, 1)), Vector3(-0.02, 0.02, 0.07)))
	for c in [0, 1, 2, 3]:
		keys.append(Transform3D(Basis(), Vector3(0.09 + c * 0.0262, 0.02, 0.07)))
	mm.instance_count = keys.size()
	for i in range(keys.size()):
		mm.set_instance_transform(i, keys[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = keymat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	kb.add_child(mmi)
	# mouse on a mat
	Mk.box(p, Vector3(0.26, 0.003, 0.21), Mk.mat(Color(0.06, 0.08, 0.1), 1.0), Vector3(0.36, 0.7815, 0.12))
	Mk.sphere(p, 0.5, Mk.mat(Color(0.06, 0.06, 0.07), 0.3, 0.2), Vector3(0.36, 0.792, 0.12), Vector3(0.062, 0.03, 0.105), 14)
	# mug of coffee
	var mug := Mk.mat(Color(0.92, 0.92, 0.9), 0.2)
	Mk.cyl(p, 0.04, 0.037, 0.1, mug, Vector3(-0.56, 0.83, -0.05), 18)
	_no_shadow(Mk.cyl(p, 0.035, 0.035, 0.002, Mk.mat(Color(0.18, 0.09, 0.04), 0.1), Vector3(-0.56, 0.872, -0.05), 18))
	var handle := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.018
	tm.outer_radius = 0.028
	handle.mesh = tm
	handle.material_override = mug
	handle.position = Vector3(-0.6, 0.83, -0.05)
	handle.rotation.x = PI * 0.5
	p.add_child(handle)
	# stack of invoices and a pen
	for i in range(6):
		var sheet := Mk.box(p, Vector3(0.21, 0.0015, 0.297), Mk.mat(Color(0.96, 0.96, 0.94).darkened(i * 0.01), 0.9), Vector3(0.6, 0.781 + i * 0.0016, -0.15))
		sheet.rotation.y = 0.2 + sin(i * 2.3) * 0.05
	var pen := Mk.cyl(p, 0.004, 0.004, 0.14, Mk.mat(Color(0.1, 0.2, 0.7), 0.3), Vector3(0.55, 0.795, -0.08), 8)
	pen.rotation = Vector3(0, 0.6, PI * 0.5)
	# PC tower under the desk: matte case, tempered-glass side with lit fans
	var tw := Node3D.new()
	tw.position = Vector3(0.52, 0, -0.05)
	p.add_child(tw)
	Mk.box(tw, Vector3(0.21, 0.46, 0.44), Mk.mat(Color(0.06, 0.06, 0.065), 0.5, 0.4), Vector3(0, 0.25, 0))
	for sz in [-1, 1]:
		Mk.box(tw, Vector3(0.012, 0.02, 0.03), Mk.mat(Color(0.03, 0.03, 0.03), 0.9), Vector3(0, 0.01, sz * 0.18)).scale.x = 15.0
	var glass := Mk.mat(Color(0.05, 0.06, 0.08, 0.6), 0.05, 0.3)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	Mk.box(tw, Vector3(0.004, 0.42, 0.4), glass, Vector3(-0.106, 0.25, 0))
	var fan_mat := Mk.mat(Color(0.2, 0.6, 1.0), 0.5, 0.0, 2.0)
	for k in range(3):
		var ring := MeshInstance3D.new()
		var rt := TorusMesh.new()
		rt.inner_radius = 0.045
		rt.outer_radius = 0.05
		ring.mesh = rt
		ring.material_override = fan_mat
		ring.position = Vector3(0.0, 0.12 + k * 0.13, 0.205)
		ring.rotation.x = PI * 0.5
		tw.add_child(ring)
	for k in range(9):
		Mk.box(tw, Vector3(0.18, 0.004, 0.003), Mk.mat(Color(0.12, 0.12, 0.13), 0.6), Vector3(0, 0.08 + k * 0.04, 0.221))
	Mk.cyl(tw, 0.008, 0.008, 0.004, Mk.mat(Color(0.3, 0.7, 1), 0.3, 0.0, 3.0), Vector3(0.06, 0.45, 0.22), 10).rotation.x = PI * 0.5

## Five-star office chair at local pos facing -z (toward the desk).
static func chair(parent: Node3D, pos: Vector3, yaw: float) -> Node3D:
	var c := Node3D.new()
	c.position = pos
	c.rotation.y = yaw
	parent.add_child(c)
	var base := Mk.mat(Color(0.08, 0.08, 0.09), 0.4, 0.3)
	var chrome := Mk.mat(Color(0.8, 0.8, 0.82), 0.15, 1.0)
	var fabric := Mk.mat(Color(0.12, 0.13, 0.15), 0.95)
	var mesh_back := Mk.mat(Color(0.16, 0.17, 0.19), 0.95)
	for i in range(5):
		var a := TAU * float(i) / 5.0
		var d := Vector3(sin(a), 0, cos(a))
		var arm := Mk.box(c, Vector3(0.04, 0.035, 0.3), base, d * 0.15 + Vector3(0, 0.085, 0))
		arm.rotation.y = a
		arm.rotation.x = 0.08
		Mk.sphere(c, 0.028, base, d * 0.3 + Vector3(0, 0.03, 0), Vector3(0.8, 1, 1.2), 10)   # caster
		Mk.cyl(c, 0.008, 0.008, 0.03, chrome, d * 0.3 + Vector3(0, 0.06, 0), 6)
	Mk.cyl(c, 0.04, 0.05, 0.1, base, Vector3(0, 0.1, 0), 14)
	Mk.cyl(c, 0.022, 0.022, 0.26, chrome, Vector3(0, 0.27, 0), 14)            # gas lift
	Mk.box(c, Vector3(0.2, 0.05, 0.22), base, Vector3(0, 0.42, 0))              # tilt mechanism
	# padded seat: a softened cushion with a waterfall front edge
	Mk.box(c, Vector3(0.46, 0.03, 0.44), base, Vector3(0, 0.455, 0))
	Mk.sphere(c, 0.5, fabric, Vector3(0, 0.49, 0.0), Vector3(0.5, 0.09, 0.47), 20)
	# back: spine plus a curved mesh backrest
	var spine := Mk.box(c, Vector3(0.06, 0.4, 0.03), base, Vector3(0, 0.62, 0.25))
	spine.rotation.x = -0.12
	var back := Mk.sphere(c, 0.5, mesh_back, Vector3(0, 0.9, 0.26), Vector3(0.42, 0.46, 0.035), 20)
	back.rotation.x = -0.1
	Mk.sphere(c, 0.5, fabric, Vector3(0, 0.8, 0.245), Vector3(0.3, 0.09, 0.06), 14)   # lumbar pad
	# armrests
	for sx in [-1, 1]:
		Mk.box(c, Vector3(0.03, 0.22, 0.04), base, Vector3(sx * 0.25, 0.57, 0.04))
		Mk.box(c, Vector3(0.025, 0.03, 0.2), base, Vector3(sx * 0.24, 0.45, 0.04))
		Mk.sphere(c, 0.5, Mk.mat(Color(0.05, 0.05, 0.05), 0.7), Vector3(sx * 0.25, 0.69, 0.02), Vector3(0.07, 0.03, 0.24), 12)
	return c

## Steel pallet racking: blue perforated uprights with bracing, orange beams, wire decks.
static func rack(p: Node3D, width: float, depth: float, levels: int, gap: float) -> void:
	var blue := Mk.mat(Color(0.12, 0.3, 0.6), 0.45, 0.5)
	var orange := Mk.mat(Color(0.95, 0.45, 0.08), 0.4, 0.4)
	var wire := Mk.mat(Color(0.65, 0.66, 0.68), 0.35, 0.9)
	var top := gap * levels + 0.3
	var hw := width * 0.5
	var hd := depth * 0.5
	for x in [-hw, 0.0, hw]:
		for z in [-hd, hd]:
			Mk.box(p, Vector3(0.07, top, 0.06), blue, Vector3(x, top * 0.5, z))
			Mk.box(p, Vector3(0.12, 0.01, 0.12), blue, Vector3(x, 0.005, z))   # base plate
			# perforation slots on the front face
			for k in range(int(top / 0.1)):
				_no_shadow(Mk.box(p, Vector3(0.012, 0.03, 0.002), Mk.mat(Color(0.03, 0.05, 0.1), 0.8), Vector3(x, 0.08 + k * 0.1, z + signf(z) * 0.031)))
		# diagonal bracing between front and back uprights
		var n := int(top / 0.5)
		for k in range(n):
			var y0 := 0.15 + k * 0.5
			var br := Mk.box(p, Vector3(0.025, 0.025, sqrt(depth * depth + 0.25)), blue, Vector3(x, y0 + 0.25, 0))
			br.rotation.x = atan2(0.5, depth) * (1.0 if k % 2 == 0 else -1.0)
	for l in range(levels):
		var y := 0.15 + l * gap
		for z in [-hd, hd]:
			Mk.box(p, Vector3(width, 0.1, 0.05), orange, Vector3(0, y, z + signf(z) * 0.0))
		# wire mesh deck
		for k in range(int(width / 0.1) + 1):
			_no_shadow(Mk.box(p, Vector3(0.006, 0.006, depth), wire, Vector3(-hw + k * 0.1, y + 0.053, 0)))
		for k in range(4):
			_no_shadow(Mk.box(p, Vector3(width, 0.006, 0.006), wire, Vector3(0, y + 0.058, -hd + 0.05 + k * (depth - 0.1) / 3.0)))

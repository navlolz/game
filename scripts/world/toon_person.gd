class_name ToonPerson
## Goofy adult-cartoon people: thin limbs, odd bodies, big bulging eyes, silly noses, flat colours and a dark outline.
## Builds onto a walker, with the same joints as the realistic ones, so they walk, carry and pay the same way.

static var _paint: ShaderMaterial

## One material for everybody: colours are in the vertices, and so is how thick the ink line round each piece is.
static func paint() -> ShaderMaterial:
	if _paint == null:
		_paint = ShaderMaterial.new()
		_paint.shader = preload("res://shaders/toon.gdshader")
		_paint.next_pass = ShaderMaterial.new()
		_paint.next_pass.shader = preload("res://shaders/toon_outline.gdshader")
	return _paint

## Everything on one joint becomes one mesh.
static func _merge(root: Node3D, joints: Array) -> void:
	var found := []
	_gather(root, Transform3D.IDENTITY, joints, found)
	if found.is_empty():
		return
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var ix := PackedInt32Array()
	for f in found:
		var mi: MeshInstance3D = f[0]
		var m: StandardMaterial3D = mi.material_override
		var ink: float = mi.get_meta("ink", 1.0)
		for q in range(mi.mesh.get_surface_count()):
			var a: Array = mi.mesh.surface_get_arrays(q)
			var start := vs.size()
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
			var col := PackedColorArray()
			if m.vertex_color_use_as_albedo:
				col = a[Mesh.ARRAY_COLOR]
				for k in range(col.size()):
					col[k].a = ink
			else:
				col.resize(v.size())
				col.fill(Color(m.albedo_color, ink))
			var nb: Basis = f[1].basis.inverse().transposed()
			for k in range(n.size()):
				n[k] = (nb * n[k]).normalized()
			vs.append_array(f[1] * v)
			ns.append_array(n)
			cs.append_array(col)
			var id = a[Mesh.ARRAY_INDEX]
			if id == null or id.is_empty():
				id = PackedInt32Array(range(v.size()))
			for k in range(id.size()):
				id[k] += start
			ix.append_array(id)
	for f in found:
		f[0].get_parent().remove_child(f[0])
		f[0].free()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var out := MeshInstance3D.new()
	out.mesh = mesh
	out.material_override = paint()
	root.add_child(out)

static func _gather(n: Node, xf: Transform3D, joints: Array, found: Array) -> void:
	if n is MeshInstance3D and n.mesh != null:
		found.append([n, xf])
	for c in n.get_children():
		if c is Node3D and not c in joints:
			_gather(c, xf * c.transform, joints, found)

static func _pop(c: Color) -> Color:
	return Color.from_hsv(c.h, minf(1.0, c.s * 1.25), clampf(c.v * 1.12 + 0.05, 0.0, 0.96))

## Rounds off a coarse body outline (a smooth curve through the same points).
static func _round(pr: Array, steps := 3) -> Array:
	var out := []
	for i in range(pr.size() - 1):
		var a: Array = pr[maxi(0, i - 1)]
		var d: Array = pr[mini(pr.size() - 1, i + 2)]
		for k in range(steps):
			var t := float(k) / steps
			var r := [lerpf(pr[i][0], pr[i + 1][0], t)]
			for q in [1, 2]:
				r.append(maxf(0.0, cubic_interpolate_in_time(pr[i][q], pr[i + 1][q], a[q], d[q], t,
					float(pr[i + 1][0]) - float(pr[i][0]), minf(-0.001, float(a[0]) - float(pr[i][0])), maxf(0.001, float(d[0]) - float(pr[i][0])))))
			out.append(r)
	out.append(pr[-1])
	return out

static func build(w: Node3D, shirt: Color, pants: Color, skin: Color, hair: Color, staff: bool) -> void:
	var root := Node3D.new()
	w.body_root = root
	w.add_child(root)
	shirt = _pop(shirt)
	pants = _pop(pants)
	skin = Color.from_hsv(skin.h, skin.s * 0.92, minf(0.96, skin.v * 1.08))
	if Vector3(hair.r - skin.r, hair.g - skin.g, hair.b - skin.b).length() < 0.42:       # hair has to stand out
		hair = Color(1.0, 0.8, 0.2) if hair.v > 0.6 and skin.get_luminance() < 0.8 and skin.s < 0.5 else (Color(0.95, 0.93, 0.9) if skin.v < 0.7 else Color(0.5, 0.24, 0.1))
	if absf(shirt.get_luminance() - pants.get_luminance()) < 0.12 and absf(shirt.h - pants.h) < 0.12:
		pants = pants.darkened(0.55)
	var kind: String = ["gut", "stick", "pear", "slab", "stick", "gut"].pick_random()
	root.scale = Vector3(1.0, randf_range(0.9, 1.1), 1.0)
	var S := Mk.mat(skin, 0.9)
	var T := Mk.mat(shirt, 0.9)
	var P := Mk.mat(pants, 0.9)
	var D := Mk.mat(Color(0.06, 0.04, 0.05), 0.9)
	var shoe := Mk.mat([Color(0.93, 0.93, 0.9), Color(0.1, 0.1, 0.12), Color(0.45, 0.25, 0.12), Color(0.8, 0.2, 0.2)].pick_random(), 0.9)
	var long_sleeves := randf() < 0.4
	var thick := 1.25 if kind in ["gut", "slab"] else 1.0
	# legs: two thin tubes in big shoes
	var hip := 0.1 if kind != "stick" else 0.07
	for s in [-1, 1]:
		var leg := Node3D.new()
		leg.position = Vector3(s * hip, 0.88, 0)
		root.add_child(leg)
		Mk.cyl(leg, 0.062 * thick, 0.048 * thick, 0.44, P, Vector3(0, -0.23, 0), 9)
		var knee := Node3D.new()
		knee.position = Vector3(0, -0.44, 0)
		leg.add_child(knee)
		Mk.sphere(knee, 0.048 * thick, P, Vector3.ZERO, Vector3.ONE, 8)
		Mk.cyl(knee, 0.047 * thick, 0.058 * thick, 0.36, P, Vector3(0, -0.18, 0), 9)
		Mk.sphere(knee, 0.066, shoe, Vector3(0, -0.395, -0.05), Vector3(0.85, 0.68, 1.7), 10)
		Mk.box(knee, Vector3(0.105, 0.02, 0.21), Mk.mat(Color(0.95, 0.94, 0.9), 0.9), Vector3(0, -0.43, -0.05))
		w.legs.append(leg)
		w.knees.append(knee)
	# body
	var prof: Array
	var sh := 0.17            # where the arms hang
	var lean := 0.0           # how far the belly sticks out
	match kind:
		"gut":
			prof = [[0.9, 0.12, 0.1], [0.96, 0.2, 0.17], [1.06, 0.235, 0.205], [1.17, 0.22, 0.19], [1.3, 0.17, 0.13], [1.42, 0.14, 0.1], [1.5, 0.06, 0.055]]
			sh = 0.185
			lean = -0.035
		"pear":
			prof = [[0.88, 0.14, 0.12], [0.94, 0.215, 0.17], [1.02, 0.21, 0.165], [1.14, 0.145, 0.115], [1.28, 0.13, 0.11], [1.42, 0.12, 0.085], [1.5, 0.05, 0.05]]
			sh = 0.15
		"slab":
			prof = [[0.9, 0.13, 0.1], [1.0, 0.14, 0.105], [1.15, 0.19, 0.12], [1.32, 0.255, 0.14], [1.42, 0.24, 0.12], [1.5, 0.08, 0.06]]
			sh = 0.25
		_:
			prof = [[0.88, 0.09, 0.08], [0.95, 0.105, 0.09], [1.15, 0.105, 0.085], [1.35, 0.125, 0.085], [1.44, 0.11, 0.075], [1.5, 0.045, 0.045]]
			sh = 0.14
	var wide := hip + 0.062 * thick
	for q in range(2):
		prof[q][1] = maxf(prof[q][1], wide + 0.014)
		prof[q][2] = maxf(prof[q][2], 0.062 * thick + 0.016 + absf(lean))
	# trousers go up under the shirt, whose hem hangs just outside them
	var hem: Array = prof[0]
	w._lathe(root, P, _round([[0.8, 0.02, 0.02], [0.82, float(hem[1]) * 0.8, float(hem[2]) * 0.8], [float(hem[0]) - 0.04, float(hem[1]) * 0.96, float(hem[2]) * 0.95], [float(hem[0]) + 0.01, float(hem[1]) * 0.86, float(hem[2]) * 0.84]], 2), 16).position.z = lean
	prof.push_front([float(hem[0]) - 0.035, float(hem[1]) * 0.99, float(hem[2]) * 1.0])
	w.torso_node = Node3D.new()
	w.torso_node.position.z = lean
	root.add_child(w.torso_node)
	w._lathe(w.torso_node, T, _round(prof), 20)
	# arms: noodles with four-fingered hands
	for s in [-1, 1]:
		var arm := Node3D.new()
		arm.position = Vector3(s * (sh + 0.012), 1.4, 0)
		root.add_child(arm)
		var sleeve := T if long_sleeves else S
		Mk.sphere(arm, 0.052 * thick, T, Vector3(0, -0.015, 0), Vector3.ONE, 9)
		Mk.cyl(arm, 0.034 * thick, 0.031 * thick, 0.29, sleeve, Vector3(0, -0.15, 0), 8)
		if not long_sleeves:
			Mk.cyl(arm, 0.056 * thick, 0.066 * thick, 0.13, T, Vector3(0, -0.075, 0), 9)
		var elbow := Node3D.new()
		elbow.position = Vector3(0, -0.3, 0)
		arm.add_child(elbow)
		Mk.sphere(elbow, 0.032 * thick, sleeve, Vector3.ZERO, Vector3.ONE, 7)
		Mk.cyl(elbow, 0.031 * thick, 0.03 * thick, 0.25, sleeve, Vector3(0, -0.125, 0), 8)
		if long_sleeves:
			Mk.cyl(elbow, 0.043 * thick, 0.043 * thick, 0.03, T, Vector3(0, -0.24, 0), 8)
		Mk.sphere(elbow, 0.045, S, Vector3(0, -0.295, 0), Vector3(0.75, 1.0, 0.95), 9)
		for k in range(3):
			Mk.sphere(elbow, 0.0165, S, Vector3(0, -0.345, -0.026 + k * 0.026), Vector3(0.95, 1.9, 0.95), 7)
		Mk.sphere(elbow, 0.0165, S, Vector3(-s * 0.018, -0.3, -0.046), Vector3(0.9, 1.6, 0.9), 7)
		w.arms.append(arm)
		w.elbows.append(elbow)
		var hold := Node3D.new()
		hold.name = "Hold"
		hold.position = Vector3(0, -0.64, 0)
		arm.add_child(hold)
		w.holds.append(hold)
	if staff:
		# apron: wraps round the front of whatever belly there is
		var ap := SurfaceTool.new()
		ap.begin(Mesh.PRIMITIVE_TRIANGLES)
		var rows := _round(prof).filter(func(q): return q[0] > 0.86 and q[0] < 1.37)
		for q in rows:
			for k in range(9):
				var a := -PI * 0.5 + (k / 8.0 - 0.5) * 1.75
				ap.add_vertex(Vector3(cos(a) * (float(q[1]) + 0.012), q[0], sin(a) * (float(q[2]) + 0.012) + lean))
		for y in range(rows.size() - 1):
			for k in range(8):
				var o := y * 9 + k
				for q in [o, o + 1, o + 9, o + 1, o + 10, o + 9]:
					ap.add_index(q)
		ap.generate_normals()
		var am := MeshInstance3D.new()
		am.mesh = ap.commit()
		am.material_override = Mk.mat(Color(0.05, 0.3, 0.32), 0.9)
		root.add_child(am)
		var chest: Array = rows[-3]
		Mk.box(root, Vector3(0.085, 0.04, 0.012), Mk.mat(Color(0.98, 0.95, 0.85), 0.9), Vector3(0.035, chest[0], -float(chest[2]) - 0.014 + lean)).set_meta("ink", 0.5)
	Mk.cyl(root, 0.042, 0.047, 0.13, S, Vector3(0, 1.53, 0), 9)
	var head := Node3D.new()
	head.position = Vector3(0, 1.56, -0.01)
	root.add_child(head)
	w.head_node = head
	_head(w, head, S, Mk.mat(hair, 0.9), D, skin, hair, staff)
	var joints: Array = w.legs + w.arms + w.knees + w.elbows + w.holds + [head, w.torso_node, w.lids, w.talk]
	for j in [root] + joints:
		_merge(j, joints)
	for part in [head] + w.arms:             # their shadows are too small to miss
		for mi in part.find_children("*", "MeshInstance3D", true, false):
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# hairdos stay under the door frames
	var hi := 1.9
	for mi in head.get_children():
		if mi is MeshInstance3D:
			hi = head.position.y + mi.mesh.get_aabb().end.y
	root.scale.y = minf(root.scale.y, 2.3 / hi)
	w.tall = hi * root.scale.y
	w.lids.visible = false
	w.talk.visible = false

## A shell over the skull from height y0 up: hair or a cap that fits any head.
static func _shell(w: Node3D, head: Node3D, m: Material, pr: Array, y0: float, grow: float, back := 0.0) -> void:
	var top: float = pr[-1][0]
	var out := []
	for q in _round(pr):
		if float(q[0]) < y0:
			continue
		var y := float(q[0]) + grow * smoothstep(y0, top, float(q[0]))
		if out.is_empty():
			out.append([y - 0.004, float(q[1]) * 0.96, float(q[2]) * 0.96])      # closes the rim
		out.append([y, float(q[1]) + (grow if q[0] < top else 0.0), float(q[2]) + (grow if q[0] < top else 0.0)])
	w._lathe(head, m, out, 18).position.z = back

## Head shapes: how wide and deep it is from the chin up. The face looks along -z.
static func _head(w: Node3D, head: Node3D, S: Material, H: Material, D: Material, skin: Color, hair: Color, staff: bool) -> void:
	var shape: String = ["egg", "tall", "jowl", "round", "chin"].pick_random()
	var pr: Array = {
		"egg": [[0.0, 0.03, 0.03], [0.02, 0.085, 0.08], [0.07, 0.115, 0.115], [0.15, 0.135, 0.135], [0.24, 0.13, 0.13], [0.31, 0.095, 0.095], [0.345, 0.045, 0.045], [0.352, 0.0, 0.0]],
		"tall": [[0.0, 0.03, 0.03], [0.02, 0.085, 0.085], [0.08, 0.108, 0.112], [0.2, 0.115, 0.122], [0.32, 0.112, 0.118], [0.39, 0.085, 0.09], [0.425, 0.04, 0.04], [0.432, 0.0, 0.0]],
		"jowl": [[-0.01, 0.04, 0.04], [0.01, 0.12, 0.11], [0.06, 0.158, 0.14], [0.12, 0.145, 0.135], [0.2, 0.122, 0.125], [0.28, 0.095, 0.1], [0.32, 0.045, 0.045], [0.327, 0.0, 0.0]],
		"round": [[0.0, 0.04, 0.04], [0.02, 0.095, 0.09], [0.07, 0.14, 0.13], [0.15, 0.158, 0.15], [0.23, 0.14, 0.135], [0.29, 0.09, 0.09], [0.32, 0.04, 0.04], [0.326, 0.0, 0.0]],
		"chin": [[-0.03, 0.03, 0.03], [-0.015, 0.075, 0.075], [0.03, 0.095, 0.105], [0.1, 0.105, 0.11], [0.2, 0.125, 0.125], [0.29, 0.115, 0.115], [0.34, 0.07, 0.07], [0.358, 0.0, 0.0]],
	}[shape]
	var top: float = pr[-1][0]
	w._lathe(head, S, _round(pr), 20)
	var fz := func(y: float) -> float:      # how far forward the face is at this height
		for i in range(pr.size() - 1):
			if y <= float(pr[i + 1][0]):
				return -lerpf(float(pr[i][2]), float(pr[i + 1][2]), inverse_lerp(float(pr[i][0]), float(pr[i + 1][0]), y))
		return 0.0
	w.lids = Node3D.new()                 # shut eyes and an open mouth, shown for a moment now and then
	head.add_child(w.lids)
	w.talk = Node3D.new()
	head.add_child(w.talk)
	# eyes: two ping-pong balls that nearly touch, pupils that don't quite agree
	var ey: float = top * 0.56
	var er := randf_range(0.047, 0.058)
	var ex := er * randf_range(0.88, 1.0)
	var ez: float = fz.call(ey) + er * 0.35
	var mood: float = [0.0, 0.0, 0.0, 0.35, 0.5].pick_random()        # how far the lids hang down
	var brow: float = [0.28, 0.2, 0.12, 0.0, -0.22].pick_random()     # worried, surprised ... cross
	var look := Vector2(randf_range(-0.1, 0.1), randf_range(-0.12, 0.12))
	var white := Mk.mat(Color(0.98, 0.98, 0.95), 0.9)
	for s in [-1, 1]:
		var c := Vector3(s * ex, ey, ez)
		Mk.sphere(head, er, white, c, Vector3.ONE, 14)
		var dir := Vector3(look.x - s * randf_range(0.02, 0.16), look.y - (0.12 if mood > 0.0 else 0.0), -1.0).normalized()
		Mk.sphere(head, er * 0.2, D, c + dir * er * 0.93, Vector3.ONE, 8)
		if mood > 0.0:
			var lid := Mk.sphere(head, er * 1.07, Mk.mat(skin.darkened(0.12), 0.9), c + Vector3(0, er * (1.0 - mood) * 0.75, er * 0.1), Vector3(1.0, 0.62, 1.0), 12)
			lid.rotation.x = 0.12
		# brows
		var b := Mk.box(head, Vector3(er * 1.7, 0.014 if hair.v > 0.2 else 0.017, 0.016), H, c + Vector3(s * 0.004, er * (1.18 - mood * 0.25), -er * 0.62))
		b.rotation.z = -s * brow + randf_range(-0.09, 0.09)
		b.position.y += 0.012 * float(brow > 0.05)
		b.set_meta("ink", 0.35)
		Mk.sphere(w.lids, er * 1.05, Mk.mat(skin.darkened(0.12), 0.9), c, Vector3.ONE, 12)
		Mk.box(w.lids, Vector3(er * 1.5, 0.006, 0.01), D, c + Vector3(0, -er * 0.25, -er * 1.02)).set_meta("ink", 0.0)
	if randf() < 0.15:
		Mk.box(head, Vector3(ex * 2.0, 0.016, 0.016), H, Vector3(0, ey + er * 1.05, ez - er * 0.62))       # one long brow
	# nose
	var ny := ey - er * 0.95
	var nz: float = fz.call(ny)
	var nose := Mk.mat(skin.lerp(Color(0.95, 0.35, 0.3), 0.14), 0.9)
	match ["potato", "long", "button", "beak", "droop"].pick_random():
		"potato":
			Mk.sphere(head, 0.036, nose, Vector3(0, ny, nz - 0.026), Vector3(1.15, 0.95, 1.25), 10)
		"long":
			Mk.sphere(head, 0.026, nose, Vector3(0, ny + 0.005, nz - 0.045), Vector3(0.9, 0.9, 2.5), 10)
		"button":
			Mk.sphere(head, 0.022, nose, Vector3(0, ny, nz - 0.016), Vector3.ONE, 9)
		"beak":
			var c := Mk.cyl(head, 0.002, 0.036, 0.1, nose, Vector3(0, ny + 0.004, nz - 0.03), 9)
			c.rotation.x = -PI * 0.5 - 0.35
		"droop":
			Mk.sphere(head, 0.024, nose, Vector3(0, ny + 0.012, nz - 0.014), Vector3(0.9, 1.5, 1.2), 9)
			Mk.sphere(head, 0.031, nose, Vector3(0, ny - 0.022, nz - 0.036), Vector3(1.0, 1.15, 1.0), 10)
	# mouth
	var my := maxf(0.045, ny - 0.066)
	var hw := randf_range(0.045, 0.075)
	var curve: float = [0.022, 0.018, 0.014, 0.004, -0.012].pick_random()
	var pts := []
	for i in range(9):
		var k := i / 8.0 * 2.0 - 1.0
		var x := k * hw
		var y := my + k * k * curve + k * 0.004
		pts.append(Vector3(x, y, float(fz.call(y)) * sqrt(maxf(0.1, 1.0 - pow(x / 0.13, 2.0))) - 0.002))
	var g := Pen.new()
	g.tube(pts, [0.0055, 0.0055, 0.0055, 0.0055, 0.0055, 0.0055, 0.0055, 0.0055, 0.0055], Color(0.16, 0.05, 0.06), 6)
	g.commit(head, Pen.mat(0.9)).set_meta("ink", 0.0)
	var tz: float = float(fz.call(my)) + 0.008
	Mk.sphere(w.talk, 0.026, Mk.mat(Color(0.3, 0.04, 0.07), 0.9), Vector3(0, my - 0.008, tz), Vector3(1.25, 1.0, 0.7), 10)
	Mk.sphere(w.talk, 0.014, Mk.mat(Color(0.93, 0.35, 0.4), 0.9), Vector3(0, my - 0.02, tz - 0.012), Vector3(1.2, 0.7, 0.7), 8).set_meta("ink", 0.0)
	if randf() < 0.35:                                                        # buck teeth
		for s in [-1, 1]:
			Mk.box(head, Vector3(0.019, 0.024, 0.01), white, Vector3(s * 0.0105, my - 0.011, float(fz.call(my)) - 0.013)).set_meta("ink", 0.5)
	else:                                                                     # a fat lower lip
		Mk.sphere(head, 0.026, S, Vector3(0, my - 0.022, float(fz.call(my - 0.02)) + 0.004), Vector3(1.3, 0.5, 0.7), 8)
	for s in [-1, 1]:
		var ew: float = 0.0
		for q in pr:
			if float(q[0]) <= ey - 0.02:
				ew = q[1]
		Mk.sphere(head, 0.036, S, Vector3(s * (ew + 0.014), ey - 0.03, 0.012), Vector3(0.55, 1.0, 0.8), 9)
	# hair
	var side: float = pr[pr.size() - 4][1]
	var line := ey + er * 1.12           # hairline
	var hairy := func():
		_shell(w, head, H, pr, line, 0.011)
		_shell(w, head, H, pr, top * 0.3, 0.008, 0.034)
	if staff:
		var cap := Mk.mat(Color(0.78, 0.36, 0.12), 0.9)
		_shell(w, head, H, pr, top * 0.3, 0.008, 0.034)
		_shell(w, head, cap, pr, line, 0.022, 0.004)
		Mk.sphere(head, 0.1, cap, Vector3(0, line + 0.008, float(fz.call(line)) - 0.03), Vector3(1.0, 0.13, 0.95), 12)
		return
	var style: String = ["combover", "spikes", "beehive", "mop", "mohawk", "afro", "long", "tufts", "swoop", "pigtails"].pick_random()
	match style:
		"combover":
			for s in [-1, 1]:
				Mk.sphere(head, 0.05, H, Vector3(s * side * 0.98, top * 0.52, 0.045), Vector3(0.55, 1.0, 1.3), 8)
			var c := Pen.new()
			for k in range(4):
				var z := -0.05 + k * 0.032
				c.tube([Vector3(-side * 0.9, top * 0.8, z), Vector3(-side * 0.4, top * 1.0 + 0.012, z), Vector3(side * 0.35, top * 1.0 + 0.008, z), Vector3(side * 0.85, top * 0.86, z)], [0.008, 0.008, 0.008, 0.004], hair, 5)
			c.commit(head, Pen.mat(0.9)).set_meta("ink", 0.5)
		"spikes":
			hairy.call()
			for k in range(11):
				var a := k * 2.4
				var r := 0.25 + 0.55 * k / 10.0
				var d := Vector3(cos(a) * r, 1.0 - r * 0.45, sin(a) * r * 0.9 + 0.12).normalized()
				var sp := Mk.cyl(head, 0.001, 0.036, 0.13, H, Vector3(d.x * side * 1.15, top * 0.62 + d.y * top * 0.46, d.z * side * 1.15 + 0.015), 7)
				sp.quaternion = Quaternion(Vector3.UP, d)
		"beehive":
			hairy.call()
			for k in range(4):
				Mk.sphere(head, side * (0.98 - k * 0.14), H, Vector3(0, top * 0.95 + k * 0.062, 0.03), Vector3(1.0, 0.55, 1.0), 10)
		"mop":
			hairy.call()
			for k in range(7):
				var a := PI * (1.12 + k * 0.127)
				Mk.sphere(head, 0.032, H, Vector3(cos(a) * absf(float(fz.call(line))) * 1.0, line + 0.012, sin(a) * absf(float(fz.call(line))) * 1.0), Vector3(0.95, 1.6, 0.8), 7)
		"mohawk":
			for k in range(7):
				var a := -0.95 + k * 0.42
				var d := Vector3(0, cos(a), sin(a))
				var sp := Mk.cyl(head, 0.006, 0.036, 0.12, H, Vector3(0, top * 0.6 + cos(a) * top * 0.44, sin(a) * side * 1.1), 7)
				sp.quaternion = Quaternion(Vector3.UP, d)
		"afro":
			Mk.sphere(head, side * 1.45, H, Vector3(0, top * 0.86, 0.045), Vector3(1.12, 0.92, 1.0), 14)
		"long":
			hairy.call()
			Mk.sphere(head, 0.15, H, Vector3(0, top * 0.22, 0.075), Vector3(1.05, 1.5, 0.55), 10)
			for s in [-1, 1]:
				Mk.sphere(head, 0.045, H, Vector3(s * side * 1.05, top * 0.35, -0.01), Vector3(0.6, 3.0, 1.0), 8)
		"tufts":
			for s in [-1, 1]:
				for k in range(3):
					Mk.sphere(head, 0.036, H, Vector3(s * (side + 0.012), top * 0.5 + k * 0.03, 0.03 + (k % 2) * 0.03), Vector3(0.8, 0.9, 1.1), 7)
		"swoop":
			hairy.call()
			var q := Mk.sphere(head, 0.07, H, Vector3(0.02, top * 1.02, -side * 0.65), Vector3(1.5, 0.75, 1.05), 10)
			q.rotation.z = -0.35
			Mk.sphere(head, 0.035, H, Vector3(0.085, top * 1.06, -side * 0.7), Vector3(1.3, 0.9, 1.0), 8)
		"pigtails":
			hairy.call()
			for s in [-1, 1]:
				Mk.sphere(head, 0.018, Mk.mat(Color(1.0, 0.2, 0.55), 0.9), Vector3(s * side * 1.14, top * 0.74, 0.03), Vector3.ONE, 7)
				var p := Mk.sphere(head, 0.045, H, Vector3(s * side * 1.6, top * 0.62, 0.03), Vector3(0.8, 1.7, 0.8), 8)
				p.rotation.z = s * 0.5
	var r := randf() if not style in ["beehive", "long", "pigtails"] else 1.0
	if r < 0.17:                                                              # moustache
		for s in [-1, 1]:
			var q := Mk.sphere(head, 0.028, H, Vector3(s * 0.027, my + 0.022, float(fz.call(my)) - 0.008), Vector3(1.5, 0.6, 0.6), 8)
			q.rotation.z = -s * 0.3
	elif r < 0.27:                                                            # beard
		var jaw := [[float(pr[0][0]) - 0.03, 0.004, 0.004]]
		for q in _round(pr):
			if float(q[0]) < my - 0.02:
				jaw.append([float(q[0]) - 0.012, float(q[1]) + 0.013, float(q[2]) + 0.013])
		jaw.append([my - 0.014, float(jaw[-1][1]) - 0.004, float(jaw[-1][2]) - 0.004])
		jaw.append([my - 0.01, 0.02, 0.02])
		w._lathe(head, H, jaw, 16).position.z = -0.004
	if randf() < 0.22:                                                        # thick glasses
		for s in [-1, 1]:
			var ring := Pen.new()
			var pp := []
			for k in range(17):
				var a := TAU * k / 16.0
				pp.append(Vector3(s * ex + cos(a) * er * 1.08, ey + sin(a) * er * 1.0, ez - er * 0.72))
			var rr := []
			rr.resize(17)
			rr.fill(0.0065)
			ring.tube(pp, rr, Color(0.08, 0.05, 0.08), 6)
			ring.commit(head, Pen.mat(0.9)).set_meta("ink", 0.0)

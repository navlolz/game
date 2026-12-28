class_name NeonArt
## Neon tubes bent into pictures. Each picture is two meshes: the bright glass and the soft glow round it.

static var _core: StandardMaterial3D
static var _halo: StandardMaterial3D
static var _on := true

static func _mats() -> void:
	if _core != null:
		return
	_core = StandardMaterial3D.new()
	_core.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_core.vertex_color_use_as_albedo = true
	_halo = StandardMaterial3D.new()
	_halo.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_halo.vertex_color_use_as_albedo = true
	_halo.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_halo.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_halo.cull_mode = BaseMaterial3D.CULL_DISABLED
	_halo.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	set_on(_on)

## Without power the tubes are just dull glass.
static func set_on(on: bool) -> void:
	_on = on
	if _core != null:
		_core.albedo_color = Color(1.25, 1.25, 1.25) if on else Color(0.3, 0.3, 0.32)
		_halo.albedo_color = Color(1, 1, 1, 1.0 if on else 0.0)

## lines: [[points, colour, radius], ...] with +z facing the room.
static func draw(at: Node3D, lines: Array) -> void:
	_mats()
	var tube := SurfaceTool.new()
	var glow := SurfaceTool.new()
	for g in [tube, glow]:
		g.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ln in lines:
		var pts: Array = ln[0]
		var col: Color = ln[1]
		var r: float = ln[2]
		var closed: bool = (pts[0] as Vector3).is_equal_approx(pts[-1])
		var rings := []
		var sides := []
		for i in range(pts.size()):
			# one ring at every bend, so neighbouring pieces share their ends
			var before: Vector3 = pts[i - 1] if i > 0 else (pts[-2] if closed else pts[0])
			var after: Vector3 = pts[i + 1] if i < pts.size() - 1 else (pts[1] if closed else pts[-1])
			var side := (after - before).normalized().cross(Vector3.BACK).normalized()
			var ring := []
			for k in range(6):
				var a := TAU * k / 6.0
				ring.append((pts[i] as Vector3) + (side * cos(a) + Vector3.BACK * sin(a)) * r)
			rings.append(ring)
			sides.append(side)
		tube.set_color(col.lerp(Color.WHITE, 0.62))
		for i in range(rings.size() - 1):
			for k in range(6):
				var a: Vector3 = rings[i][k]
				var b: Vector3 = rings[i + 1][k]
				var c: Vector3 = rings[i + 1][(k + 1) % 6]
				var d: Vector3 = rings[i][(k + 1) % 6]
				for v in [a, b, c, a, c, d]:
					tube.add_vertex(v)
			# the glow: a flat ribbon on the wall that fades out to both sides
			for band in [[0.0, 0.42, 2.6, 0.2], [2.6, 0.2, 6.5, 0.0]]:
				for s in [-1.0, 1.0]:
					var q := []
					for e in [[i, 0], [i + 1, 0], [i + 1, 2], [i, 2]]:
						q.append([(pts[e[0]] as Vector3) + (sides[e[0]] as Vector3) * s * r * float(band[e[1]]) - Vector3.BACK * 0.012, Color(col, band[e[1] + 1])])
					for v in ([0, 1, 2, 0, 2, 3] if s > 0.0 else [0, 2, 1, 0, 3, 2]):
						glow.set_color(q[v][1])
						glow.add_vertex(q[v][0])
	for m in [[tube, _core], [glow, _halo]]:
		var mi := MeshInstance3D.new()
		mi.mesh = m[0].commit()
		mi.material_override = m[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		at.add_child(mi)

static func _arc(c: Vector2, rx: float, ry: float, a0 := 0.0, a1 := TAU, n := 18) -> Array:
	var o := []
	for i in range(n + 1):
		var a := lerpf(a0, a1, float(i) / n)
		o.append(Vector3(c.x + cos(a) * rx, c.y + sin(a) * ry, 0.03))
	return o

static func _bubbles(list: Array, col: Color) -> Array:
	return list.map(func(b): return [_arc(Vector2(b[0], b[1]), b[2], b[2]), col, 0.008])

static func half(id: String) -> Vector3:
	match Data.NEONS[id].art:
		"fish": return Vector3(0.6, 0.38, 0.05)
		"weed": return Vector3(0.24, 0.5, 0.05)
		"star": return Vector3(0.33, 0.33, 0.05)
		"jelly": return Vector3(0.32, 0.5, 0.05)
		"bubbles": return Vector3(0.3, 0.45, 0.05)
	return Vector3(0.3, 0.3, 0.05)

static func make(at: Node3D, id: String) -> void:
	var d: Dictionary = Data.NEONS[id]
	var a: Color = d.color
	var b: Color = d.color2
	var out := []
	match d.art:
		"fish":
			var body := []
			for s in [1.0, -1.0]:
				for i in range(21):
					var t: float = i / 20.0 if s > 0.0 else 1.0 - i / 20.0
					body.append(Vector3(0.4 - t * 0.8, s * (0.24 * sin(pow(t, 0.72) * PI) + 0.012), 0.03))
			body.append(body[0])
			out = [[body, a, 0.012],
				[[Vector3(-0.41, 0.03, 0.03), Vector3(-0.58, 0.23, 0.03), Vector3(-0.52, 0, 0.03), Vector3(-0.58, -0.23, 0.03), Vector3(-0.41, -0.03, 0.03)], b, 0.012],
				[_arc(Vector2(-0.02, 0.21), 0.2, 0.14, PI * 0.93, 0.2, 12), b, 0.011],
				[_arc(Vector2(0.23, 0.07), 0.034, 0.034, 0.0, TAU, 10), Color(1, 0.95, 0.8), 0.008],
				[_arc(Vector2(0.03, 0.0), 0.1, 0.16, -1.1, 1.1, 10), b, 0.009]]
			out += _bubbles([[0.48, 0.07, 0.032], [0.54, 0.2, 0.045], [0.45, 0.32, 0.03]], Color(0.5, 0.9, 1.0))
		"weed":
			for k in range(3):
				var p := []
				for i in range(18):
					p.append(Vector3((k - 1) * 0.15 + sin(i * 0.55 + k) * 0.05, -0.46 + i * (0.045 + 0.009 * (k % 2)), 0.03))
				out.append([p, [a, b, a][k], 0.011])
		"star":
			var p := []
			for i in range(61):
				var an := TAU * i / 60.0 + PI * 0.5
				var r := 0.19 + 0.11 * cos((an - PI * 0.5) * 5.0)
				p.append(Vector3(cos(an) * r, sin(an) * r, 0.03))
			out = [[p, a, 0.012], [_arc(Vector2(-0.05, 0.03), 0.018, 0.024, 0.0, TAU, 8), b, 0.007], [_arc(Vector2(0.05, 0.03), 0.018, 0.024, 0.0, TAU, 8), b, 0.007],
				[_arc(Vector2(0.0, -0.01), 0.055, 0.045, PI * 1.1, PI * 1.9, 8), b, 0.008]]
		"jelly":
			out = [[_arc(Vector2(0, 0.16), 0.27, 0.29, 0.0, PI, 20), a, 0.012], [_arc(Vector2(0.18, 0.16), 0.09, 0.05, 0.0, -PI, 8), a, 0.011],
				[_arc(Vector2(0, 0.16), 0.09, 0.05, 0.0, -PI, 8), a, 0.011], [_arc(Vector2(-0.18, 0.16), 0.09, 0.05, 0.0, -PI, 8), a, 0.011]]
			for k in range(4):
				var p := []
				for i in range(16):
					p.append(Vector3((k - 1.5) * 0.12 + sin(i * 0.6 + k * 1.7) * 0.028, 0.08 - i * (0.034 - 0.004 * absf(k - 1.5)), 0.03))
				out.append([p, b, 0.009])
		"bubbles":
			out = _bubbles([[-0.12, -0.3, 0.1], [0.12, -0.12, 0.075], [-0.06, 0.06, 0.055], [0.15, 0.2, 0.09], [-0.1, 0.32, 0.065]], a)
			for q in [[-0.12, -0.3, 0.1], [0.12, -0.12, 0.075], [0.15, 0.2, 0.09]]:
				out.append([_arc(Vector2(q[0], q[1]), q[2] * 0.62, q[2] * 0.62, PI * 0.55, PI * 0.95, 6), b, 0.006])
	draw(at, out)

## An old television on a wall bracket in the corner, playing an aquarium tape.
static func tv(shell: Node3D, pos: Vector3, yaw: float) -> Node3D:
	var t := Node3D.new()
	shell.add_child(t)
	t.position = pos
	t.rotation = Vector3(0.18, yaw, 0)
	var b := Mk.mat(Color(0.07, 0.07, 0.08), 0.5)
	var steel := Mk.mat(Color(0.2, 0.2, 0.22), 0.4, 0.5)
	Mk.box(t, Vector3(0.72, 0.56, 0.12), b, Vector3(0, 0, 0.2))
	Mk.box(t, Vector3(0.58, 0.44, 0.36), b, Vector3(0, 0, -0.03))
	Mk.box(t, Vector3(0.62, 0.03, 0.4), steel, Vector3(0, -0.297, 0))
	for k in range(3):
		Mk.cyl(t, 0.012, 0.012, 0.02, Color(0.5, 0.5, 0.5), Vector3(0.325, 0.12 - k * 0.07, 0.262), 10).rotation.x = PI * 0.5
	Mk.cyl(t, 0.02, 0.02, 0.56, steel, Vector3(0, 0.5, -0.1), 10)
	StaticBatch.fuse(t)
	var q := Mk.quad(t, Vector2(0.56, 0.42), Color.WHITE, Vector3(-0.035, 0.02, 0.263))
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/tv.gdshader")
	q.material_override = m
	return t

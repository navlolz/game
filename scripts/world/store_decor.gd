class_name StoreDecor
## What makes the shop homely: wall murals, and the things you place yourself (rugs, potted plants,
## benches, posters and the store's name in lights).

const MURAL := preload("res://shaders/mural.gdshader")
const RUG := preload("res://shaders/rug.gdshader")
const LOBSTER := preload("res://assets/lobster.woff2")

static func on_wall(kind: String) -> bool:
	return kind in ["poster", "sign", "neon"]

static func solid(kind: String) -> bool:
	return kind in ["plant", "bench"]

## Half its size: across, up, deep.
static func half(kind: String, id: String) -> Vector3:
	match kind:
		"rug":
			var r: Vector2 = Data.RUGS[id].half
			return Vector3(r.x, 0.02, r.y)
		"plant": return Vector3(0.21, 0.45, 0.21)
		"bench": return Vector3(0.74 if id == "short" else 1.1, 0.25, 0.26)
		"neon": return NeonArt.half(id)
		"poster": return Vector3(0.43, 0.59, 0.03)
		"sign": return Vector3(minf(1.85, sign_px() * sign_w() * 0.5) + 0.06, 0.2, 0.03)
	return Vector3.ONE * 0.2

static func make(at: Node3D, kind: String, id: String) -> void:
	match kind:
		"rug": _rug(at, Data.RUGS[id])
		"plant": _plant(at, id)
		"bench": _bench(at, id)
		"poster": _poster(at, id)
		"sign": _sign(at, id)
		"neon": NeonArt.make(at, id)

static func _pane(g: Pen, p0: Vector3, p1: Vector3, y0: float, y1: float, nn: Vector3, u0: float, u1: float) -> void:
	var a := [Vector3(p0.x, y0, p0.z), nn, Vector2(u0, y0)]
	var b := [Vector3(p1.x, y0, p1.z), nn, Vector2(u1, y0)]
	var c := [Vector3(p1.x, y1, p1.z), nn, Vector2(u1, y1)]
	var d := [Vector3(p0.x, y1, p0.z), nn, Vector2(u0, y1)]
	g.tri(a, b, c, Color.WHITE)
	g.tri(a, c, d, Color.WHITE)

## Returns the material if the walls light themselves (the neon look).
static func mural(shell: Node3D, rx: float, wall: Color, trim: Color) -> ShaderMaterial:
	var k: int = Data.MURALS.get(Game.decor.get("mural", "none"), Data.MURALS.none).mode
	if k == 0:
		return null
	var m := ShaderMaterial.new()
	m.shader = MURAL
	m.set_shader_parameter("mode", k)
	m.set_shader_parameter("wall", wall)
	m.set_shader_parameter("trim", trim)
	var g := Pen.new()
	var o := 0.004
	_pane(g, Vector3(-8 + o, 0, 6), Vector3(-8 + o, 0, -6), 0.02, 3.35, Vector3.RIGHT, 0.0, 12.0)
	for q in [[-8.0, -1.0, 0.02], [-1.0, 1.0, 2.42], [1.0, rx, 0.02]]:
		_pane(g, Vector3(q[0], 0, -6 + o), Vector3(q[1], 0, -6 + o), q[2], 3.35, Vector3.BACK, 20.0 + q[0], 20.0 + q[1])
	_pane(g, Vector3(rx - o, 0, -6), Vector3(rx - o, 0, 6), 0.02, 3.35, Vector3.LEFT, 20.0 + rx, 32.0 + rx)
	for q in [[-8.0, -1.27], [1.27, rx]]:       # and under the front windows
		_pane(g, Vector3(q[1], 0, 6 - o), Vector3(q[0], 0, 6 - o), 0.02, 0.9, Vector3.FORWARD, 40.0 + q[1], 40.0 + q[0])
	_pane(g, Vector3(rx, 0, 6 - o), Vector3(-8, 0, 6 - o), 2.6, 3.35, Vector3.FORWARD, 40.0 + rx, 32.0)      # and above them and the door
	var mi := g.commit(shell, m)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if k != 6:
		return null
	m.set_shader_parameter("shop_r", rx)
	mi.layers = SELF_LIT
	return m

const SELF_LIT := 2           # render layer of surfaces that work out the ceiling lamps themselves

static var _rug_mats := {}

static func _rug(at: Node3D, r: Dictionary) -> void:
	if not _rug_mats.has(r.name):
		var m := ShaderMaterial.new()
		m.shader = RUG
		m.set_shader_parameter("mode", r.mode)
		for k in ["a", "b", "c", "d"]:
			m.set_shader_parameter(k, r[k])
		_rug_mats[r.name] = m
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var h: Vector2 = r.half
	for c in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(c[0] * h.x, c[1] * h.y))
		st.set_uv2(h)
		st.add_vertex(Vector3(c[0] * h.x, 0.0, c[1] * h.y))
	Mk._mi(st.commit(), _rug_mats[r.name], Vector3.ZERO, at).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## A leaf that arches over: a strip that widens and then runs to a point.
static func _leaf(g: Pen, base: Vector3, yaw: float, length: float, width: float, lift: float, droop: float, col: Color) -> void:
	var out := Vector3(sin(yaw), 0, cos(yaw))
	var side := Vector3(cos(yaw), 0, -sin(yaw))
	var seg := 6
	var p := base
	var dir := (out * (1.0 - lift) + Vector3.UP * lift).normalized()
	var rows := []
	for i in range(seg + 1):
		var t := float(i) / seg
		var w := width * sin(PI * pow(lerpf(0.06, 1.0, t), 0.75)) * 0.5
		var nn := side.cross(dir).normalized()
		if nn.y < 0.0:
			nn = -nn
		rows.append([[p - side * w + nn * w * 0.35, nn], [p, nn], [p + side * w + nn * w * 0.35, nn]])
		p += dir * length / seg
		dir = (dir + Vector3.DOWN * droop / seg).normalized()
	for i in range(seg):
		var c := col.lerp(col.lightened(0.18), float(i) / seg)
		for k in range(2):
			var cc := c if k == 0 else c.darkened(0.12)
			g.tri(rows[i][k], rows[i][k + 1], rows[i + 1][k + 1], cc)
			g.tri(rows[i][k], rows[i + 1][k + 1], rows[i + 1][k], cc)

static func _pot(g: Pen, at: Vector3, r: float, h: float, col: Color) -> void:
	g.at = Transform3D(Basis.IDENTITY, at)
	g.lathe([[0.0, 0.0], [r * 0.72, 0.0], [r * 0.95, h * 0.82], [r * 1.06, h * 0.83], [r * 1.08, h], [r * 0.96, h], [r * 0.94, h * 0.9], [0.0, h * 0.9]], col, 22)
	g.lathe([[r * 0.93, h * 0.905], [0.0, h * 0.93]], Color(0.12, 0.08, 0.05), 14)

static func _plant(at: Node3D, kind: String) -> void:
	var pots := Pen.new()
	_pot(pots, Vector3.ZERO, 0.2, 0.36, Data.GREENERY[kind].pot)
	pots.commit(at, Pen.mat(0.55))
	var g := Pen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	g.at = Transform3D(Basis.IDENTITY, Vector3(0, 0.33, 0))
	match kind:
		"palm":
			var trunk := [Vector3.ZERO, Vector3(0.02, 0.25, 0.01), Vector3(0.0, 0.52, 0.03)]
			g.tube(trunk, [0.035, 0.028, 0.02], Color(0.36, 0.26, 0.16), 8)
			for i in range(11):          # feathered fronds
				var yaw := TAU * i / 11.0 + rng.randf_range(-0.2, 0.2)
				var out := Vector3(sin(yaw), 0, cos(yaw))
				var p: Vector3 = trunk[2]
				var dir := (out * 0.55 + Vector3.UP * rng.randf_range(0.7, 1.2)).normalized()
				for j in range(9):
					p += dir * 0.075
					dir = (dir + Vector3.DOWN * 0.2 + out * 0.05).normalized()
					for sd in [-1.0, 1.0]:
						_leaf(g, p, yaw + sd * 1.0, 0.24 * sin(PI * (j + 1.5) / 11.0) + 0.04, 0.028, 0.22, 0.9, Color(0.16, 0.42, 0.14).lerp(Color(0.3, 0.55, 0.2), rng.randf()))
		"snake":
			for i in range(16):
				var yaw := rng.randf() * TAU
				_leaf(g, Vector3(sin(yaw), 0, cos(yaw)) * rng.randf_range(0.0, 0.11), yaw, rng.randf_range(0.5, 0.95), 0.085, rng.randf_range(0.86, 0.97), 0.05,
					Color(0.2, 0.36, 0.17).lerp(Color(0.5, 0.56, 0.25), rng.randf() * 0.6))
		_:
			for i in range(46):
				var yaw := rng.randf() * TAU
				_leaf(g, Vector3(sin(yaw), 0, cos(yaw)) * 0.05, yaw, rng.randf_range(0.4, 0.72), 0.06, rng.randf_range(0.5, 0.93), rng.randf_range(0.9, 1.7),
					Color(0.17, 0.4, 0.13).lerp(Color(0.36, 0.6, 0.22), rng.randf()))
	g.commit(at, Pen.mat(0.6, 0.0, true))

## A cushioned bench on tapered legs.
static func _bench(at: Node3D, id: String) -> void:
	var g := Pen.new()
	var wood := Color(0.42, 0.25, 0.13)
	var n := 2 if id == "short" else 3
	var w := 0.72 * n + 0.04
	g.box(Vector3(w, 0.05, 0.5), Vector3(0, 0.36, 0), wood, 0.012)
	for sx in [-1.0, 1.0]:
		for sz in [-0.17, 0.17]:
			g.tube([Vector3(sx * (w * 0.5 - 0.15), 0.34, sz), Vector3(sx * (w * 0.5 - 0.1), 0.0, sz * 1.25)], [0.024, 0.014], wood.darkened(0.2), 10)
	for i in range(n):
		var c: Color = Data.BENCHES[id].seats[i]
		g.box(Vector3(0.69, 0.09, 0.47), Vector3((i - (n - 1) * 0.5) * 0.72, 0.43, 0), c, 0.034)
	g.commit(at, Pen.mat(0.75))

static func _poster(at: Node3D, id: String) -> void:
	var pd: Dictionary = Data.POSTERS[id]
	Mk.box(at, Vector3(0.86, 1.18, 0.02), Color(0.12, 0.1, 0.08), Vector3(0, 0, 0.0))      # frame
	var art := Mk.quad(at, Vector2(0.78, 1.07), Color.WHITE, Vector3(0, 0, 0.012))
	var m := StandardMaterial3D.new()
	m.albedo_texture = PosterArt.texture(id)
	m.roughness = 0.6
	art.material_override = m
	# title on one line, sized to fit the poster's width
	var t := Mk.label(at, pd.title, mini(56, int(460.0 / maxf(1.0, pd.title.length()))), Vector3(0, -0.35, 0.016), Color(1, 1, 1))
	t.outline_size = 6
	var sub := Mk.label(at, pd.sub, 24, Vector3(0, -0.45, 0.016), Color(0.9, 0.9, 0.85))
	sub.outline_size = 4

static func sign_w() -> float:
	return maxf(200.0, LOBSTER.get_string_size(Game.store_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 120).x)

static func sign_px() -> float:
	return minf(0.0031, 3.7 / sign_w())

## The store's name in neon script.
static func _sign(at: Node3D, id: String) -> void:
	var col: Color = Data.WALL_SIGNS[id].color
	for q in [[0.03, col.lightened(0.75), 14, col], [0.02, Color(col, 0.0), 46, Color(col, 0.16)]]:
		var l := Mk.label(at, Game.store_name, 120, Vector3(0, 0, q[0]), q[1])
		l.font = LOBSTER
		l.pixel_size = sign_px()
		l.outline_size = q[2]
		l.outline_modulate = q[3]

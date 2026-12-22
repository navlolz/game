extends Node3D
## A single fish inside a tank. Lives in the tank's water-local space
## (origin = bottom center of the water volume, -Z = forward).

const FISH_SHADER := preload("res://shaders/fish.gdshader")

var tank            # tank.gd node
var data: Dictionary
var sp: Dictionary
var L := 0.06       # visual length
var body_root: Node3D
var tail_pivot: Node3D
var body_mat: ShaderMaterial
var vel := Vector3.ZERO
var target := Vector3.ZERO
var state := "wander"
var timer := 0.0
var t := 0.0
var speed := 0.1
var wag := 0.0
var focus = null          # plant / food node being interacted with
var hide_point := Vector3.ZERO
var hide_door := Vector3.ZERO   # doorway of the decoration being hidden in (enter and leave through it)
var fin_mats: Array = []        # tail/fin membranes that can fold shut
var fin_fold := 0.0
var hide_node = null            # that decoration: the fish may pass inside it, nothing else
var crawler := false
var floating := false
var phase := 0.0
var food_alert := -1.0     # seconds until this fish notices freshly dropped food
var look_dir := Vector3.ZERO   # when set, the fish faces this way instead of its travel direction
var bite_pt := Vector3.ZERO    # spot on a leaf being nibbled
var bite_out := Vector3.ZERO   # outward direction from the stem at that spot
var peck_phase := ""
var peck_t := 0.0
var pecks_left := 0
var bites := 0             # food bits eaten since the last feeding (a full fish stops chasing)

func setup(p_tank, p_data: Dictionary) -> void:
	tank = p_tank
	data = p_data
	sp = Data.FISH[data.sp]
	L = clampf(sp.len * 1.7, 0.045, 0.5)
	crawler = sp.shape in ["shrimp", "snail"]
	speed = clampf(0.05 + L * 0.9, 0.06, 0.28)
	if crawler:
		speed = 0.025 if sp.shape == "snail" else 0.05
	phase = randf() * TAU
	_build()
	position = tank.random_point(sp.zone, L)
	target = position
	_pick_action()
	update_look()

func _build() -> void:
	body_root = Node3D.new()
	add_child(body_root)
	body_mat = ShaderMaterial.new()
	body_mat.shader = FISH_SHADER
	body_mat.set_shader_parameter("c1", sp.c1)
	body_mat.set_shader_parameter("c2", sp.c2)
	body_mat.set_shader_parameter("c3", sp.c3)
	body_mat.set_shader_parameter("pattern", sp.pattern)
	body_mat.set_shader_parameter("seed", randf() * 10.0)
	var fin_col: Color = sp.c1.lerp(sp.c2, 0.4)
	fin_col.a = 0.72
	match sp.shape:
		"ray":
			_build_ray()
			_fuse_body()
			return
		"jelly":
			_build_jelly()
			return
		"shrimp":
			_build_shrimp()
			_fuse_body()
			return
		"snail":
			_build_snail()
			_fuse_body()
			return
	var dims := {
		"slim": Vector2(0.32, 0.17), "round": Vector2(0.48, 0.21), "guppy": Vector2(0.27, 0.15),
		"sword": Vector2(0.3, 0.17), "betta": Vector2(0.34, 0.19), "cory": Vector2(0.4, 0.27),
		"pleco": Vector2(0.24, 0.34), "angel": Vector2(0.72, 0.12), "disc": Vector2(0.95, 0.15),
		"gourami": Vector2(0.52, 0.17), "loach": Vector2(0.27, 0.19), "eel": Vector2(0.15, 0.12),
		"fancy": Vector2(0.66, 0.5), "oscar": Vector2(0.52, 0.25), "tang": Vector2(0.8, 0.13),
		"shark": Vector2(0.17, 0.19),
	}
	var dm: Vector2 = dims.get(sp.shape, Vector2(0.35, 0.2))
	var h := dm.x * L
	var w := dm.y * L
	_bh = h
	_bw = w
	_pp = PROFILES.get(sp.shape, PROFILES["slim"])
	var body := MeshInstance3D.new()
	body.mesh = _body_mesh(sp.shape)
	body.material_override = body_mat
	body.scale = Vector3(w, h, L)
	body.name = "Body"
	body_root.add_child(body)
	if sp.shape == "shark":
		_build_face(body_root, h, w)
		_build_shark(h, w, fin_col)
		_fuse_body()
		return
	# tail: forked on fast swimmers, rounded on chunky ones, long and flowing on fancy fish
	tail_pivot = Node3D.new()
	tail_pivot.position = Vector3(0, _mid_y(0.47) * h, L * 0.47)
	body_root.add_child(tail_pivot)
	var ped := _top_y(0.47) * h          # half-height of the tail stalk
	var ts := L * 0.3
	var tail_col: Color = fin_col
	var style := "fork"
	match sp.shape:
		"guppy":
			ts = L * 0.55
			tail_col = sp.c3
			tail_col.a = 0.9
			style = "fan"
		"betta":
			ts = L * 0.7
			tail_col = sp.c2.lerp(sp.c1, 0.3)
			tail_col.a = 0.85
			style = "flow"
		"fancy":
			ts = L * 0.6
			tail_col = Color(sp.c1.r, sp.c1.g, sp.c1.b, 0.7)
			style = "flow"
		"eel", "loach":
			ts = L * 0.18
			style = "round"
		"pleco", "cory", "oscar", "gourami":
			ts = L * 0.26
			style = "round"
		"angel", "disc":
			ts = L * 0.28
			style = "fan"
	if sp.shape in ["guppy", "betta", "fancy"]:
		_fancy_tail(ts, ped, style)
	else:
		_membrane_tail(ts, ped, style, tail_col)
	if sp.shape == "sword":
		_fin(tail_pivot, [Vector3(0, -ts * 0.45, ts * 0.5), Vector3(0, -ts * 0.85, ts * 1.0),
			Vector3(0, -ts * 0.8, ts * 2.3), Vector3(0, -ts * 0.6, ts * 1.2)], Color(0.1, 0.1, 0.1))
	_build_details(h, w, fin_col)

## Fins, barbels, eyes and mouth. Every fish of a species has the same ones, so they are built once,
## fused into two or three meshes and shared; the eyes of fry stay separate because they're oversized.
static var _detail_cache := {}

func _build_details(h: float, w: float, fin_col: Color) -> void:
	if not StaticBatch.enabled:
		_build_face(body_root, h, w)
		_build_fins(body_root, h, w, fin_col)
		return
	var key := String(data.sp)
	if not _detail_cache.has(key):
		var at := Node3D.new()
		_build_fins(at, h, w, fin_col)
		StaticBatch.fuse(at, [], true)
		var face := Node3D.new()
		_build_face(face, h, w)
		_detail_cache[key] = {"fins": StaticBatch.bake(at), "face": StaticBatch.bake(face)}
		eye_nodes.clear()
		at.free()
		face.free()
	_add_parts(_detail_cache[key].fins)
	if Game.is_fry(data):
		_fry_face = Node3D.new()
		body_root.add_child(_fry_face)
		_build_face(_fry_face, h, w)
	else:
		_add_parts(_detail_cache[key].face)

var _fry_face: Node3D

## Sharks, rays, shrimp and snails: merge the little parts of the body and of the tail.
func _fuse_body() -> void:
	if tail_pivot:
		StaticBatch.fuse(tail_pivot, [], true)
	StaticBatch.fuse(body_root, [tail_pivot] + wings + eye_nodes, true)

func _add_parts(parts: Array) -> void:
	for d in parts:
		var mi := MeshInstance3D.new()
		mi.mesh = d[0]
		mi.material_override = d[1]
		mi.transform = d[3]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 12.0      # a few pixels at most from across the store
		body_root.add_child(mi)

func _build_fins(at: Node3D, h: float, w: float, fin_col: Color) -> void:
	# dorsal fin, rooted on the back
	var dh := h * 0.35
	var d0 := -0.12
	var d1 := 0.3
	if sp.shape in ["angel", "betta"]:
		dh = h * 0.9
		d0 = -0.08
	elif sp.shape in ["tang", "disc"]:
		dh = h * 0.18
		d0 = -0.3
		d1 = 0.4
	elif sp.shape in ["loach", "eel"]:
		dh = h * 0.25
		d0 = 0.05
	elif sp.shape == "fancy":
		dh = h * 0.45
	var sails: bool = sp.shape in SAIL_FINS
	if not sails:
		_fin(at, [Vector3(0, _top_y(d0) * h - h * 0.03, L * d0), Vector3(0, _top_y(d0 + 0.08) * h + dh * 0.85, L * (d0 + 0.1)),
			Vector3(0, _top_y(d1) * h + dh, L * (d1 + 0.02)), Vector3(0, _top_y(d1) * h + dh * 0.35, L * (d1 + 0.12)),
			Vector3(0, _top_y(d1) * h - h * 0.03, L * d1)], fin_col)
	# anal fin under the rear of the belly (big on tall fish)
	var ah := h * 0.16
	if sp.shape in ["angel", "betta"]:
		ah = h * 0.85
	elif sp.shape in ["disc", "tang", "gourami"]:
		ah = h * 0.18
	var a0 := 0.05 if sp.shape not in ["disc", "tang"] else -0.05
	if not sails:
		_fin(at, [Vector3(0, _bot_y(a0) * h + h * 0.03, L * a0), Vector3(0, _bot_y(a0 + 0.1) * h - ah, L * (a0 + 0.14)),
			Vector3(0, _bot_y(0.36) * h - ah * 0.5, L * 0.4), Vector3(0, _bot_y(0.36) * h + h * 0.03, L * 0.36)], fin_col)
	else:
		_sail_fins(at, h, dh, d0, d1, ah, a0, fin_col)
	if sp.shape == "angel":       # long trailing feelers under the chest
		for sd in [-1, 1]:
			var fp := Pen.new()
			var pts := []
			for k in range(8):
				var q := k / 7.0
				pts.append(Vector3(sd * w * (0.14 + 0.2 * q), _bot_y(-0.18) * h - h * 0.62 * q * (1.0 - 0.25 * q), L * (-0.16 + 0.5 * q * q)))
			fp.tube(pts, range(8).map(func(k): return L * (0.012 - 0.0013 * k)), Color(fin_col.r, fin_col.g, fin_col.b), 5)
			fp.commit(at, Pen.mat(0.5))
	if sp.shape == "gourami":  # feeler fins
		for sd in [-1, 1]:
			Mk.fan(at, [Vector3(sd * w * 0.2, _bot_y(-0.2) * h, -L * 0.2), Vector3(sd * w * 0.35, -h * 1.0, L * 0.1),
				Vector3(sd * w * 0.3, -h * 0.95, L * 0.12)], sp.c2)
	if sp.shape in ["pleco", "cory"]:  # barbels at the mouth
		for sd in [-1, 1]:
			Mk.cyl(at, 0.0015, 0.001, L * 0.1, sp.c2, Vector3(sd * w * 0.12, _bot_y(-0.44) * h, -L * 0.47), 4).rotation.x = 1.2
	# pectoral fins behind the gills, angled out, and small pelvic fins under the belly
	for sd in [-1, 1]:
		var px: float = _half_w(-0.2) * w * sd
		_fin(at, [Vector3(px * 0.92, -h * 0.08, -L * 0.2), Vector3(px * 1.35, -h * 0.14, -L * 0.07),
			Vector3(px * 1.25, -h * 0.27, -L * 0.03), Vector3(px * 0.92, -h * 0.2, -L * 0.13)], fin_col)
		var vy := _bot_y(-0.05) * h
		_fin(at, [Vector3(sd * w * 0.12, vy + h * 0.03, -L * 0.08), Vector3(sd * w * 0.3, vy - h * 0.15, L * 0.02),
			Vector3(sd * w * 0.2, vy - h * 0.1, L * 0.06), Vector3(sd * w * 0.1, vy + h * 0.02, L * 0.02)], fin_col)

const SAIL_FINS := ["angel", "betta", "fancy", "gourami"]

## Tall back and belly fins as one swept, rippling membrane with fin rays, instead of flat panels.
func _sail_fins(at: Node3D, h: float, dh: float, d0: float, d1: float, ah: float, a0: float, col: Color) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nu := 16
	var nv := 6
	var sweep := 0.42 if sp.shape == "angel" else 0.2
	var peak := 0.42 if sp.shape == "angel" else 0.62
	for f in [[1.0, dh * 1.1, d0, d1 + 0.04], [-1.0, ah * 1.1, a0, 0.4]]:
		var grid := []
		for i in range(nu + 1):
			var u := float(i) / nu
			var z := lerpf(f[2], f[3], u)
			var root_y: float = (_top_y(z) if f[0] > 0.0 else _bot_y(z)) * h - f[0] * h * 0.04
			# rises along the front edge to a tip, then falls away in a hollow curve
			var tall: float = pow(u / peak, 0.8) if u < peak else lerpf(1.0, 0.16, pow((u - peak) / (1.0 - peak), 0.55 if sp.shape == "angel" else 1.4))
			var row := []
			for j in range(nv + 1):
				var v := float(j) / nv
				row.append(Vector3(0, root_y + f[0] * f[1] * tall * v, L * (z + sweep * tall * v * v)))
			grid.append(row)
		for i in range(nu):
			for j in range(nv):
				for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
					st.set_uv(Vector2(float(q[0]) / nu, float(q[1]) / nv))
					st.add_vertex(grid[q[0]][q[1]])
	st.generate_normals()
	var m := ShaderMaterial.new()
	m.shader = FIN_SHADER
	var c := Color(col.r, col.g, col.b, 1.0)
	m.set_shader_parameter("c0", c.darkened(0.08))
	m.set_shader_parameter("c1", c)
	m.set_shader_parameter("c2", c.darkened(0.25) if sp.shape == "angel" else c.lightened(0.25))
	m.set_shader_parameter("ripple", L * 0.05)
	m.set_shader_parameter("spots", 0.0)
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	at.add_child(mi)

# ---------------------------------------------------------------- body shape
## Side profile per body shape: m = where the body is deepest (0 nose .. 1 tail), ped = tail-stalk
## thickness, arch = how much higher the back is than the belly, nose = how pointed, flat = flat belly.
const PROFILES := {
	"slim": {"m": 0.36, "ped": 0.26, "arch": 0.06, "nose": 0.75, "flat": 0.0},
	"round": {"m": 0.4, "ped": 0.24, "arch": 0.04, "nose": 0.6, "flat": 0.0},
	"guppy": {"m": 0.34, "ped": 0.22, "arch": -0.08, "nose": 0.5, "flat": 0.0},
	"sword": {"m": 0.35, "ped": 0.32, "arch": 0.06, "nose": 0.75, "flat": 0.0},
	"betta": {"m": 0.36, "ped": 0.42, "arch": 0.08, "nose": 0.6, "flat": 0.0},
	"cory": {"m": 0.3, "ped": 0.3, "arch": 0.16, "nose": 0.5, "flat": 0.6},
	"pleco": {"m": 0.25, "ped": 0.3, "arch": 0.2, "nose": 0.5, "flat": 0.85},
	"angel": {"m": 0.4, "ped": 0.16, "arch": 0.0, "nose": 0.65, "flat": 0.0},
	"disc": {"m": 0.5, "ped": 0.14, "arch": 0.0, "nose": 0.45, "flat": 0.0},
	"gourami": {"m": 0.42, "ped": 0.24, "arch": 0.02, "nose": 0.7, "flat": 0.0},
	"loach": {"m": 0.45, "ped": 0.5, "arch": 0.08, "nose": 0.6, "flat": 0.35},
	"eel": {"m": 0.5, "ped": 0.6, "arch": 0.0, "nose": 0.7, "flat": 0.0},
	"fancy": {"m": 0.45, "ped": 0.26, "arch": 0.06, "nose": 0.45, "flat": 0.0},
	"oscar": {"m": 0.38, "ped": 0.3, "arch": 0.05, "nose": 0.55, "flat": 0.0},
	"tang": {"m": 0.45, "ped": 0.2, "arch": 0.0, "nose": 0.7, "flat": 0.0},
	"shark": {"m": 0.32, "ped": 0.24, "arch": 0.1, "nose": 0.9, "flat": 0.3},
}
static var _mesh_cache := {}
var _pp: Dictionary = {}
var eye_nodes := []    # fry have big eyes for their size
var _bh := 0.0
var _bw := 0.0

## Depth of the body at u (0 nose .. 1 tail), 0..1.
static func _depth(pp: Dictionary, u: float) -> float:
	var m: float = pp.m
	u = clampf(u, 0.0, 1.0)
	if u < m:
		var k := (m - u) / m
		return pow(maxf(0.0, 1.0 - pow(k, 2.0)), 0.5 * float(pp.nose) + 0.25)
	var q := (u - m) / (1.0 - m)
	return float(pp.ped) + (1.0 - float(pp.ped)) * pow(cos(q * PI * 0.5), 1.3)

## Unit-space outline at u: Vector3(half width, top y, bottom y).
static func _section(pp: Dictionary, u: float) -> Vector3:
	var d := _depth(pp, u)
	var arch: float = pp.arch
	var top := 0.5 * d * (1.0 + arch)
	var bot := -0.5 * d * (1.0 - arch) * (1.0 - float(pp.flat) * 0.25)
	var wd := d * (0.55 + 0.45 * clampf(1.0 - u, 0.0, 1.0))   # thinner towards the tail
	if u > 0.85:
		wd *= lerpf(1.0, 0.6, (u - 0.85) / 0.15)
	return Vector3(0.5 * wd, top, bot)

func _top_y(z: float) -> float:
	return _section(_pp, z + 0.5).y
func _bot_y(z: float) -> float:
	return _section(_pp, z + 0.5).z
func _half_w(z: float) -> float:
	return _section(_pp, z + 0.5).x
func _mid_y(z: float) -> float:
	var sct := _section(_pp, z + 0.5)
	return (sct.y + sct.z) * 0.5

## Smooth lofted fish body in unit space (x, y about -0.5..0.5, z = -0.5 nose .. 0.5 tail).
static func _body_mesh(shape: String) -> ArrayMesh:
	if _mesh_cache.has(shape):
		return _mesh_cache[shape]
	var pp: Dictionary = PROFILES.get(shape, PROFILES["slim"])
	var rings := 28
	var seg := 18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	for i in range(rings + 1):
		var u := float(i) / rings
		u = u * u * (3.0 - 2.0 * u) * 0.5 + u * 0.5     # more rings at nose and tail
		var sc := _section(pp, u)
		var row := []
		for j in range(seg):
			var a := TAU * j / seg
			var cy := cos(a)
			var sy := sin(a)
			var yy := (sc.y if cy > 0.0 else -sc.z) * cy
			if cy < 0.0 and float(pp.flat) > 0.0:
				yy = -absf(sc.z) * pow(absf(cy), 1.0 - float(pp.flat) * 0.7)
			var xx := sc.x * signf(sy) * pow(absf(sy), 0.85)
			row.append(Vector3(xx, yy + (sc.y + sc.z) * 0.0, u - 0.5))
		pts.append(row)
	var tip_n := Vector3(0, (_section(pp, 0.0).y + _section(pp, 0.0).z) * 0.5, -0.5)
	var tip_t := Vector3(0, (_section(pp, 1.0).y + _section(pp, 1.0).z) * 0.5, 0.5)
	for i in range(rings):
		for j in range(seg):
			var j2 := (j + 1) % seg
			var p00: Vector3 = pts[i][j]
			var p01: Vector3 = pts[i][j2]
			var p10: Vector3 = pts[i + 1][j]
			var p11: Vector3 = pts[i + 1][j2]
			for v in [p00, p10, p11, p00, p11, p01]:
				st.add_vertex(v)
	for j in range(seg):
		var j2 := (j + 1) % seg
		for v in [tip_n, pts[0][j], pts[0][j2]]:
			st.add_vertex(v)
		for v in [tip_t, pts[rings][j2], pts[rings][j]]:
			st.add_vertex(v)
	st.index()
	st.generate_normals()
	var mesh := st.commit()
	_mesh_cache[shape] = mesh
	return mesh

## Eyes (silver iris, black pupil) on the side of the head, and a mouth at the tip of the snout.
func _build_face(at: Node3D, h: float, w: float) -> void:
	var ez := -0.33 if sp.shape not in ["pleco", "cory"] else -0.3
	var ey := _top_y(ez) * 0.35 + _mid_y(ez) * 0.65
	var er := clampf(L * (0.065 if sp.shape in ["slim", "guppy", "round", "angel"] else 0.05), 0.003, 0.03)
	if sp.shape == "shark":
		er = L * 0.022
	for sd in [-1, 1]:
		var ex: float = _half_w(ez) * w * 0.86 * sd
		var iris := Mk.sphere(at, er, Mk.mat(Color(0.62, 0.52, 0.28), 0.1, 0.3), Vector3(ex, ey * h, L * ez), Vector3(0.3, 1, 1), 8)
		iris.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var pupil := Mk.sphere(at, er * 0.76, Mk.mat(Color(0.01, 0.01, 0.015), 0.1, 0.3), Vector3(ex + sd * er * 0.14, ey * h, L * ez), Vector3(0.3, 1, 1), 8)
		pupil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye_nodes.append(iris)
		eye_nodes.append(pupil)
	# mouth: a small dark lip line at the nose
	var my := _mid_y(-0.49) * h - h * 0.04
	if sp.shape == "guppy":
		my = _top_y(-0.48) * h * 0.55      # small upturned mouth
	Mk.sphere(at, L * 0.022, Mk.mat(Color(0.1, 0.06, 0.06), 0.1, 0.3), Vector3(0, my, -L * 0.497), Vector3(1.4 * w / L * 3.0, 0.35, 0.4), 6)

static var _tail_cache := {}      # tail shapes are the same for every fish of a species
const FIN_SHADER := preload("res://shaders/fin.gdshader")

## Big flowing tail for guppies, bettas and fancy goldfish: a broad delta that widens from the
## tail stalk to a rounded edge, with rays, spots and see-through tips that ripple as it swims.
func _fancy_tail(ts: float, ped: float, style: String) -> void:
	var key := String(data.sp)
	if not _tail_cache.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nu := 22
		var nv := 10
		var guppy: bool = sp.shape == "guppy"
		var grid := []
		for j in range(nv + 1):
			var v := float(j) / nv
			var row := []
			for i in range(nu + 1):
				var u := float(i) / nu * 2.0 - 1.0
				var y: float
				var z: float
				var x := 0.0
				if style == "flow":
					var half := lerpf(ped * 0.9, ts * 0.8, pow(v, 0.75))
					y = u * half - ts * 0.12 * v * v
					z = ts * v * (1.0 - 0.1 * u * u) + ts * 0.15 * v * v * absf(u)   # betta: long trailing lobes
				else:
					# fancy guppy delta: flares quickly from a narrow stalk into a broad, rounded fan,
					# a scalloped trailing edge, a gentle droop and a slight cup so it isn't a flat card
					var length := ts * (1.25 if guppy else 1.0)
					var half := lerpf(ped * 0.85, ts * (0.78 if guppy else 0.7), sin(pow(v, 0.8) * PI * 0.5))
					y = u * half - ts * 0.1 * v * v
					z = length * v * (1.0 + 0.06 * (1.0 - u * u))                     # rounded, convex edge
					z += ts * 0.035 * sin(u * 13.0 + float(j)) * pow(v, 6.0)          # scalloped margin
					x = ts * 0.07 * u * u * v                                          # cupped
				row.append(Vector3(x, y, z))
			grid.append(row)
		for j in range(nv):
			for i in range(nu):
				for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
					st.set_uv(Vector2(float(q[0]) / nu, float(q[1]) / nv))
					st.add_vertex(grid[q[1]][q[0]])
		st.generate_normals()
		_tail_cache[key] = st.commit()
	var m := ShaderMaterial.new()
	m.shader = FIN_SHADER
	fin_mats.append(m)
	var main_c: Color = sp.c3 if sp.shape == "guppy" else (sp.c2.lerp(sp.c1, 0.3) if sp.shape == "betta" else sp.c1)
	var accent: Color = sp.c2 if sp.shape == "guppy" else (sp.c1 if sp.shape == "betta" else sp.c2)
	m.set_shader_parameter("c0", sp.c1.lerp(Color(0.9, 0.9, 0.9), 0.4))
	m.set_shader_parameter("c1", main_c)
	m.set_shader_parameter("c2", accent.lightened(0.15))
	m.set_shader_parameter("ripple", ts * 0.2)
	m.set_shader_parameter("spots", 1.0 if sp.shape == "guppy" else 0.3)
	m.set_shader_parameter("seed", randf() * 10.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _tail_cache[key]
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail_pivot.add_child(mi)

## Ordinary tails (forked, rounded, fan) as a real fin membrane: fin rays, a see-through edge, a
## colour that deepens outward and a ripple, using the same fin shader as the fancy tails.
func _membrane_tail(ts: float, ped: float, style: String, col: Color) -> void:
	var key := String(data.sp)
	if not _tail_cache.has(key):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var nu := 18
		var nv := 7
		var grid := []
		for j in range(nv + 1):
			var v := float(j) / nv
			var row := []
			for i in range(nu + 1):
				var u := float(i) / nu * 2.0 - 1.0
				var au := absf(u)
				var ye: float
				var ze: float
				match style:
					"round":
						ye = u * ts * 0.72
						ze = ts * (1.0 - 0.28 * u * u)
					"fan":
						ye = u * ts * 0.9
						ze = ts * (1.12 - 0.14 * u * u)
					_:   # forked: two pointed lobes with a notch in the middle
						ye = u * ts * 0.85 * (1.0 + 0.1 * au)
						ze = ts * (0.55 + 0.62 * pow(au, 1.25))
				var y := lerpf(u * ped * 0.9, ye, pow(v, 0.85))
				row.append(Vector3(ts * 0.03 * u * u * v, y, ze * v))
			grid.append(row)
		for j in range(nv):
			for i in range(nu):
				for q in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]:
					st.set_uv(Vector2(float(q[0]) / nu, float(q[1]) / nv))
					st.add_vertex(grid[q[1]][q[0]])
		st.generate_normals()
		_tail_cache[key] = st.commit()
	var m := ShaderMaterial.new()
	m.shader = FIN_SHADER
	fin_mats.append(m)
	var c := Color(col.r, col.g, col.b, 1.0)
	m.set_shader_parameter("c0", c.lerp(Color(0.85, 0.85, 0.85), 0.35))
	m.set_shader_parameter("c1", c)
	m.set_shader_parameter("c2", c.lightened(0.3))
	m.set_shader_parameter("ripple", ts * 0.09)
	m.set_shader_parameter("spots", 0.15)
	m.set_shader_parameter("seed", randf() * 10.0)
	var mi := MeshInstance3D.new()
	mi.mesh = _tail_cache[key]
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tail_pivot.add_child(mi)

## A fin: a translucent membrane that's slightly see-through at the edges.
func _fin(parent: Node, pts: Array, col: Color) -> MeshInstance3D:
	var m := Mk.fan(parent, pts, col)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

## Tail outlines. ped = half-height of the tail stalk where the fin joins.
func _tail_outline(style: String, ts: float, ped: float) -> Array:
	var r := ped * 0.9
	match style:
		"round":
			var o := [Vector3(0, 0, 0), Vector3(0, r, 0)]
			for k in range(7):
				var a := lerpf(PI * 0.42, -PI * 0.42, k / 6.0)
				o.append(Vector3(0, sin(a) * ts * 0.75, ts * 0.15 + cos(a) * ts * 0.85))
			o.append(Vector3(0, -r, 0))
			return o
		"fan":
			return [Vector3.ZERO, Vector3(0, r, 0), Vector3(0, ts * 0.9, ts * 1.0), Vector3(0, ts * 0.35, ts * 1.15),
				Vector3(0, -ts * 0.35, ts * 1.15), Vector3(0, -ts * 0.9, ts * 1.0), Vector3(0, -r, 0)]
		"flow":
			return [Vector3.ZERO, Vector3(0, r, 0), Vector3(0, ts * 0.8, ts * 0.7), Vector3(0, ts * 0.5, ts * 1.2),
				Vector3(0, 0, ts * 1.05), Vector3(0, -ts * 0.5, ts * 1.2), Vector3(0, -ts * 0.8, ts * 0.7), Vector3(0, -r, 0)]
	# forked
	return [Vector3.ZERO, Vector3(0, r, 0), Vector3(0, ts * 0.85, ts * 0.95), Vector3(0, ts * 0.7, ts * 1.1),
		Vector3(0, 0, ts * 0.55), Vector3(0, -ts * 0.7, ts * 1.1), Vector3(0, -ts * 0.85, ts * 0.95), Vector3(0, -r, 0)]

## Shark: pointed snout, gill slits, tall first dorsal, small second dorsal, wide flat pectorals
## and a tail with a long upper lobe. Blacktips get black fin tips.
func _build_shark(h: float, w: float, fin_col: Color) -> void:
	fin_col.a = 1.0
	var fc: Color = sp.c1.darkened(0.1)
	var tipc: Color = sp.c3 if data.sp == "blacktip_shark" else fc
	for k in range(3):   # gill slits
		for s in [-1, 1]:
			Mk.box(body_root, Vector3(0.001, h * 0.4, L * 0.006), Color(0.15, 0.15, 0.15), Vector3(s * w * 0.49, 0, -L * 0.2 + k * L * 0.03))
	# first dorsal (tall, swept back) + second dorsal
	Mk.fan(body_root, [Vector3(0, h * 0.45, -L * 0.12), Vector3(0, h * 1.25, L * 0.08), Vector3(0, h * 0.45, L * 0.1)], fc)
	if tipc != fc:
		Mk.fan(body_root, [Vector3(0, h * 1.0, L * 0.0), Vector3(0, h * 1.25, L * 0.08), Vector3(0, h * 0.98, L * 0.06)], tipc)
	Mk.fan(body_root, [Vector3(0, h * 0.3, L * 0.3), Vector3(0, h * 0.6, L * 0.4), Vector3(0, h * 0.25, L * 0.42)], fc)
	# wide pectoral fins held out flat like wings
	for s in [-1, 1]:
		Mk.fan(body_root, [Vector3(s * w * 0.4, -h * 0.3, -L * 0.22), Vector3(s * w * 2.4, -h * 0.75, L * 0.0),
			Vector3(s * w * 0.45, -h * 0.35, -L * 0.04)], fc)
		if tipc != fc:
			Mk.fan(body_root, [Vector3(s * w * 2.0, -h * 0.68, -L * 0.03), Vector3(s * w * 2.4, -h * 0.75, L * 0.0),
				Vector3(s * w * 2.0, -h * 0.7, L * 0.0)], tipc)
		# pelvic fins
		Mk.fan(body_root, [Vector3(s * w * 0.3, -h * 0.4, L * 0.18), Vector3(s * w * 0.9, -h * 0.6, L * 0.28),
			Vector3(s * w * 0.3, -h * 0.35, L * 0.28)], fc)
	# heterocercal tail: long upper lobe
	tail_pivot = Node3D.new()
	tail_pivot.position = Vector3(0, h * 0.05, L * 0.62)
	body_root.add_child(tail_pivot)
	var ts := L * 0.35
	Mk.fan(tail_pivot, [Vector3.ZERO, Vector3(0, ts * 0.75, ts * 0.95), Vector3(0, ts * 0.6, ts * 1.05),
		Vector3(0, ts * 0.05, ts * 0.35), Vector3(0, -ts * 0.4, ts * 0.45), Vector3(0, -ts * 0.1, ts * 0.05)], fc)
	if tipc != fc:
		Mk.fan(tail_pivot, [Vector3(0, ts * 0.6, ts * 0.85), Vector3(0, ts * 0.75, ts * 0.95), Vector3(0, ts * 0.6, ts * 1.05)], tipc)

var wings := []      # stingray wing pivots (they ripple as it glides)
var bell: Node3D     # jellyfish bell (it pulses)
# jellyfish bioluminescence: glows in the dark (tank light off, night, power cut) and flashes when disturbed
var jelly_mats: Array = []
var glow_spots: Array = []      # [MeshInstance3D, material, angle]
var glow_light: OmniLight3D
var glow := 0.0
var glow_flash := 0.0
const BIOLUM := Color(0.35, 0.95, 1.0)
var tentacles := []

## Stingray: a flat round disc with rippling wing edges, eyes on top and a long thin tail.
func _build_ray() -> void:
	var w := L * 0.95
	Mk.sphere(body_root, 0.5, body_mat, Vector3(0, L * 0.03, 0), Vector3(w * 0.55, L * 0.13, L * 0.8), 14)
	for side in [-1, 1]:
		var pv := Node3D.new()
		pv.position = Vector3(side * w * 0.22, L * 0.03, 0)
		body_root.add_child(pv)
		wings.append(pv)
		var wing := Mk.sphere(pv, 0.5, body_mat, Vector3(side * w * 0.2, 0, 0.0), Vector3(w * 0.45, L * 0.06, L * 0.72), 12)
		wing.name = "Wing"
	for side in [-1, 1]:   # eyes and spiracles on top
		Mk.sphere(body_root, L * 0.035, Color(0.1, 0.08, 0.05), Vector3(side * L * 0.09, L * 0.09, -L * 0.18), Vector3(1, 0.8, 1), 6)
		Mk.sphere(body_root, L * 0.025, Color(0.25, 0.2, 0.15), Vector3(side * L * 0.1, L * 0.08, -L * 0.1), Vector3(1, 0.5, 1), 6)
	tail_pivot = Node3D.new()
	tail_pivot.position = Vector3(0, L * 0.02, L * 0.38)
	body_root.add_child(tail_pivot)
	var tl := L * 0.8
	var tail := Mk.cyl(tail_pivot, L * 0.004, L * 0.022, tl, sp.c1.darkened(0.15), Vector3(0, 0, tl * 0.5), 6)
	tail.rotation.x = -PI * 0.5
	if data.sp == "blue_spotted_ray":   # blue tail stripes
		Mk.cyl(tail_pivot, L * 0.012, L * 0.016, tl * 0.25, sp.c2, Vector3(0, 0, tl * 0.35), 6).rotation.x = -PI * 0.5
	if data.sp == "cownose_ray":   # the "cow nose" bump
		Mk.sphere(body_root, L * 0.09, body_mat, Vector3(0, L * 0.02, -L * 0.4), Vector3(1.3, 0.8, 0.8), 8)

## Jellyfish: a see-through glowing bell that pulses, with frilly oral arms and long trailing tentacles.
func _build_jelly() -> void:
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(sp.c1.r, sp.c1.g, sp.c1.b, 0.45)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.emission_enabled = true
	gm.emission = sp.c1
	gm.emission_energy_multiplier = 0.6
	gm.roughness = 0.15
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if data.sp == "moon_jelly" else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	var r := L * 0.5
	bell = Node3D.new()
	body_root.add_child(bell)
	var dome := SphereMesh.new()
	dome.radius = r
	dome.height = r * 1.2
	dome.is_hemisphere = true
	var dm := MeshInstance3D.new()
	dm.mesh = dome
	dm.material_override = gm
	bell.add_child(dm)
	dm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# inner pattern: moon jellies show four pink rings, spotted ones white dots
	if data.sp == "moon_jelly":
		for k in range(4):
			var a := k * TAU / 4.0
			var ring := Mk.sphere(bell, r * 0.17, Mk.mat(sp.c2, 0.4, 0.0, 0.8), Vector3(cos(a) * r * 0.32, r * 0.25, sin(a) * r * 0.32), Vector3(1, 0.4, 1), 8)
			ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	elif data.sp == "spotted_lagoon_jelly":
		for k in range(10):
			var a := randf() * TAU
			var e := randf_range(0.2, 0.9)
			Mk.sphere(bell, r * 0.07, Mk.mat(sp.c2, 0.4, 0.0, 0.6), Vector3(cos(a) * r * e * 0.9, r * 0.55 * sqrt(1.0 - e * e) + r * 0.05, sin(a) * r * e * 0.9), Vector3.ONE, 5)
	var tm := gm.duplicate()
	tm.albedo_color = Color(sp.c2.r, sp.c2.g, sp.c2.b, 0.55)
	tm.emission = sp.c2
	jelly_mats = [[gm, sp.c1, 0.6], [tm, sp.c2, 0.6]]
	# a ring of light organs round the bell rim: dark by day, a rippling blue-green glow in the dark
	for k in range(12):
		var a := k * TAU / 12.0
		var spm := StandardMaterial3D.new()
		spm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		spm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		spm.albedo_color = Color(BIOLUM.r, BIOLUM.g, BIOLUM.b, 0.0)
		var spot := Mk.sphere(bell, r * 0.06, spm, Vector3(cos(a) * r * 0.9, r * 0.04, sin(a) * r * 0.9), Vector3.ONE, 5)
		spot.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		glow_spots.append([spot, spm, a])
	glow_light = OmniLight3D.new()
	glow_light.light_color = BIOLUM
	glow_light.omni_range = L * 3.0
	glow_light.light_energy = 0.0
	glow_light.shadow_enabled = false
	glow_light.visible = false
	body_root.add_child(glow_light)
	# frilly oral arms in the middle
	for k in range(4):
		var a := k * TAU / 4.0 + 0.4
		var arm := Mk.fan(body_root, [Vector3(cos(a) * r * 0.08, 0, sin(a) * r * 0.08), Vector3(cos(a) * r * 0.3, -L * 0.7, sin(a) * r * 0.3),
			Vector3(cos(a + 0.5) * r * 0.2, -L * 0.75, sin(a + 0.5) * r * 0.2)], sp.c2)
		arm.material_override = tm
		tentacles.append(arm)
	# fine trailing tentacles round the rim
	var nt := 10 if data.sp != "pacific_nettle" else 14
	var tlen := L * (0.6 if data.sp != "pacific_nettle" else 1.8)
	for k in range(nt):
		var a := k * TAU / nt
		var tv := Node3D.new()
		tv.position = Vector3(cos(a) * r * 0.92, 0, sin(a) * r * 0.92)
		body_root.add_child(tv)
		var tc := Mk.cyl(tv, L * 0.006, L * 0.004, tlen, tm, Vector3(0, -tlen * 0.5, 0), 4)
		tc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tentacles.append(tv)

## Jellyfish don't swim to places: they drift with the water, pulsing their bell to rise, then sink.
func _process_jelly(delta: float) -> void:
	var pulse := sin(t * 2.4 + phase)
	if bell:
		bell.scale = Vector3(1.0 + pulse * 0.08, 1.0 - pulse * 0.12, 1.0 + pulse * 0.08)
	_jelly_glow(delta)
	for i in range(tentacles.size()):
		var tn: Node3D = tentacles[i]
		tn.rotation.x = sin(t * 1.3 + i * 0.8 + phase) * 0.25
		tn.rotation.z = cos(t * 1.1 + i * 0.6 + phase) * 0.2
	# gentle kreisel current: a slow loop around the tank, plus a push upward on each pulse
	var c := Vector3(-position.y + tank.water_h * 0.5, position.x, 0.0).normalized() * 0.012
	var lift := maxf(0.0, pulse) * 0.03 - 0.012
	if timer <= 0.0:
		timer = randf_range(4.0, 8.0)
		target = Vector3(randf_range(-0.6, 0.6), randf_range(-0.2, 0.3), randf_range(-0.6, 0.6)) * 0.02
	vel = vel.lerp(c + Vector3(target.x, lift, target.z), clampf(delta * 1.5, 0, 1))
	timer -= delta
	position += vel * delta
	var m := L * 0.6
	position = tank.clamp_point(position, m)
	position.y = clampf(position.y, tank.floor_y() + L * 0.9, tank.water_h - L * 0.35)
	rotation.z = lerpf(rotation.z, vel.x * -6.0, delta)
	rotation.x = lerpf(rotation.x, vel.z * 6.0, delta)

## Bioluminescence: fades in when the tank goes dark, ripples round the rim with each bell pulse,
## and flashes briefly when the jelly is disturbed (fed) even with the lights on.
func _jelly_glow(delta: float) -> void:
	var dark: bool = tank.light == null or not tank.light.visible
	glow = move_toward(glow, 1.0 if dark and not data.dead else 0.0, delta * 0.5)
	glow_flash = maxf(0.0, glow_flash - delta * 0.8)
	var g := maxf(glow, glow_flash)
	for jm in jelly_mats:
		var m: StandardMaterial3D = jm[0]
		m.emission = (jm[1] as Color).lerp(BIOLUM, g * 0.85)
		m.emission_energy_multiplier = jm[2] + g * (1.6 + 0.6 * sin(t * 2.4 + phase))
	for sp_ in glow_spots:
		var wave := 0.5 + 0.5 * sin(t * 3.0 + phase - float(sp_[2]) * 2.0)   # light travels round the rim
		var a := g * (0.35 + 0.65 * wave)
		var spm: StandardMaterial3D = sp_[1]
		spm.albedo_color = Color(BIOLUM.r, BIOLUM.g, BIOLUM.b, a)
		(sp_[0] as MeshInstance3D).visible = a > 0.02
	if glow_light:
		glow_light.visible = g > 0.03 and bool(Sfx.gfx.get("lights", true))
		glow_light.light_energy = g * 0.5

func _build_shrimp() -> void:
	for i in range(5):
		var z := -L * 0.35 + i * L * 0.17
		var r := L * (0.16 - i * 0.018)
		Mk.sphere(body_root, r, body_mat, Vector3(0, L * 0.12 - absf(i - 1.5) * L * 0.02, z), Vector3(0.9, 1.0, 1.1), 8)
	tail_pivot = Node3D.new()
	tail_pivot.position = Vector3(0, L * 0.08, L * 0.45)
	body_root.add_child(tail_pivot)
	var c: Color = sp.c1
	c.a = 0.9
	Mk.fan(tail_pivot, [Vector3.ZERO, Vector3(-L * 0.12, 0, L * 0.15), Vector3(L * 0.12, 0, L * 0.15)], c)
	for s in [-1, 1]:  # antennae + legs
		Mk.fan(body_root, [Vector3(s * L * 0.03, L * 0.15, -L * 0.45), Vector3(s * L * 0.25, L * 0.35, -L * 1.0),
			Vector3(s * L * 0.26, L * 0.36, -L * 0.98)], c)
		for k in range(3):
			Mk.fan(body_root, [Vector3(s * L * 0.05, L * 0.05, -L * 0.2 + k * L * 0.12),
				Vector3(s * L * 0.15, -L * 0.04, -L * 0.18 + k * L * 0.12), Vector3(s * L * 0.15, -L * 0.04, -L * 0.15 + k * L * 0.12)], c)

func _build_snail() -> void:
	Mk.sphere(body_root, 0.5, body_mat, Vector3(0, L * 0.45, L * 0.05), Vector3(L * 0.8, L * 0.9, L * 0.9), 12)
	Mk.sphere(body_root, 0.5, sp.c2, Vector3(0, L * 0.1, -L * 0.15), Vector3(L * 0.45, L * 0.25, L * 1.1), 10)
	for s in [-1, 1]:
		Mk.cyl(body_root, L * 0.02, L * 0.03, L * 0.35, sp.c2, Vector3(s * L * 0.1, L * 0.25, -L * 0.6), 5).rotation.x = -0.6
	tail_pivot = Node3D.new()
	body_root.add_child(tail_pivot)

# ------------------------------------------------------------------ behaviour
func _start_hide(hp: Dictionary, time_limit: float) -> void:
	hide_point = hp.pt
	hide_door = hp.door
	hide_node = hp.node
	state = "go_door"
	target = hide_door
	timer = time_limit

var leave_via_middle := false

func state_was_inside_roomy() -> bool:
	return hide_node != null and is_instance_valid(hide_node) and hide_node.has_meta("roam")

func _pick_action() -> void:
	# a fish inside a decoration swims out through the doorway first
	if state in ["go_hide", "hiding"] and hide_node != null and is_instance_valid(hide_node) and not data.dead:
		state = "leave_hide"
		target = hide_door
		leave_via_middle = state_was_inside_roomy()
		timer = 6.0
		return
	hide_node = null
	focus = null
	timer = randf_range(2.0, 5.0)
	if data.dead:
		state = "dead"
		return
	if data.sick:
		state = "sick"
		target = tank.random_point("bottom", L)
		timer = randf_range(3.0, 6.0)
		return
	if _go_for_food():
		return
	if Game.is_fry(data) and not crawler:
		# babies stay low and tucked into plants and caves
		var r0 := randf()
		var hp0 = tank.get_hide_point(L, crawler) if r0 < 0.3 else null
		if hp0 != null:
			_start_hide(hp0, 8.0)
			return
		var pl0 = tank.get_random_plant() if r0 < 0.8 else null
		if pl0 != null:
			focus = pl0
			state = "go_plant"
			target = tank.plant_touch_point(pl0, L, crawler)
			timer = 8.0
			return
		state = "wander"
		target = tank.random_point("bottom", L)
		return
	# clownfish host in an anemone: they spend most of their time nestled in its tentacles
	if data.sp in ["clownfish", "black_clown"] and randf() < 0.75:
		var an = tank.get_anemone()
		if an != null:
			focus = an
			state = "host"
			target = an.position + Vector3(0, an.get_meta("h", 0.1) * 0.6, 0)
			timer = randf_range(6.0, 12.0)
			return
	var r := randf()
	var shy: float = sp.shy
	var play: float = sp.playful
	if r < shy * 0.35:
		var hp = tank.get_hide_point(L, crawler)
		if hp != null:
			_start_hide(hp, 10.0)
			return
	# playful swimmers love the filter current: they hold position in it, let it carry them, swim back
	if not crawler and tank.flow_power > 0.0 and randf() < play * 0.3 + 0.05:
		state = "current"
		timer = randf_range(5.0, 10.0)
		return
	r = randf()
	if r < play * 0.45:
		var pl = tank.get_random_plant()
		if pl != null:
			focus = pl
			state = "go_plant"
			target = tank.plant_touch_point(pl, L, crawler)
			timer = 10.0
			return
	state = "wander"
	if sp.school and not crawler:
		var leader = tank.school_leader(data.sp, self)
		if leader != null and leader != self:
			target = tank.clamp_point(leader.target + Vector3(randf_range(-1, 1), randf_range(-0.4, 0.4),
				randf_range(-1, 1)) * L * 2.5, L)
			return
	target = tank.random_point(sp.zone if not crawler else "bottom", L)
	if shy > 0.5 and tank.flow_at(target).length() > tank.flow_power * 0.35:
		target = tank.random_point(sp.zone if not crawler else "bottom", L)

## Food just hit the water: dart over after a short reaction time.
func on_food() -> void:
	bites = 0
	_waited = maxf(_waited, tank.fish_step)      # react right away, watched or not
	if sp.shape == "jelly":
		glow_flash = 1.0       # disturbed jellies flash
	if not data.dead:
		food_alert = randf_range(0.15, 1.2) * (2.0 if data.sick else 1.0)

## Pick a food bit to chase. Surface and midwater fish go for falling flakes, bottom dwellers
## (corys, plecos, loaches, shrimp, snails) clean up what has landed on the gravel.
func _go_for_food() -> bool:
	if tank.food_bits.is_empty():
		return false
	var bottom: bool = crawler or sp.zone == "bottom"
	var full_at := 2 if Game.is_fry(data) else (8 if bottom else 3)
	var keen := 0.25 if data.sick else (0.95 if float(data.hunger) > 8.0 else 0.6)
	if bites >= full_at:
		return false
	if randf() > keen:
		return false
	var best = null
	var best_d := INF
	for b in tank.food_bits:
		if not is_instance_valid(b):
			continue
		var landed: bool = b.get_meta("landed", false)
		if bottom and not landed and (crawler or float(data.hunger) < 60.0):
			continue   # bottom dwellers wait for food to reach the gravel
		var d: float = position.distance_to(b.position) + randf() * 0.05
		if bottom != landed:
			d += 0.25 if bottom else 0.12   # prefer their own layer, but anyone will take an easy bite
		if d < best_d:
			best_d = d
			best = b
	if best == null:
		return false
	focus = best
	state = "eat"
	timer = 6.0
	return true

## Fish nobody is looking at (behind you, off screen, across the store) think and move in bigger, rarer
## steps; tank.fish_step is how long they may wait. Up close it is 0: every frame.
var _waited := randf() * 0.05
var _look_state := -1
var _careful := 0.0

func _process(frame_delta: float) -> void:
	_waited += frame_delta
	# (threading through a decoration's doorway needs small steps, watched or not)
	if state in ["go_door", "go_hide", "hiding", "leave_hide"]:
		_careful = 1.5         # and for a moment after, while it's nudged clear of the decoration
	_careful -= frame_delta
	if _waited < tank.fish_step and _careful <= 0.0:
		return
	var delta := _waited
	_waited = 0.0
	t += delta
	if food_alert > 0.0:
		food_alert -= delta
		if food_alert <= 0.0 and not data.dead and state != "eat":
			if state in ["go_hide", "hiding", "leave_hide"]:
				food_alert = 0.5 if state == "leave_hide" else 0.01   # come out of hiding first, then eat
				if state != "leave_hide":
					_pick_action()
			else:
				_pick_action()
	var look := 2 if data.dead else (1 if data.sick else 0)
	if body_mat and look != _look_state:
		_look_state = look
		body_mat.set_shader_parameter("sick", 1.0 if look == 1 else 0.0)
		body_mat.set_shader_parameter("dead", 1.0 if look == 2 else 0.0)
	if data.dead:
		_process_dead(delta)
		return
	_update_growth()
	if sp.shape == "jelly":
		_process_jelly(delta)
		return
	timer -= delta
	var spd := speed * (0.35 if data.sick else 1.0) * clampf(data.health / 60.0, 0.4, 1.0)
	if Game.is_fry(data):
		spd *= 0.75
	var flow: Vector3 = tank.flow_at(position)
	var riding := false
	var direct := false
	look_dir = Vector3.ZERO
	match state:
		"current":
			# hold just downstream of the outflow, nose into the current
			var hold: Vector3 = tank.clamp_point(tank.flow_src + tank.flow_dir * (0.05 + L) +
				Vector3(sin(phase) * 0.04, cos(phase * 1.7) * 0.02, 0), L)
			riding = fmod(t + phase, 3.2) < 1.1      # every few seconds, relax and get swept along
			target = position if riding else hold
			spd *= 1.4
			if timer <= 0.0:
				_pick_action()
		"wander", "sick":
			if position.distance_to(target) < L * 0.5 or timer <= 0.0:
				_pick_action()
		"eat":
			if focus == null or not is_instance_valid(focus):
				_pick_action()
			else:
				target = tank.clamp_point(focus.position, L)
				spd *= 1.8
				if position.distance_to(target) < L * 0.6 + 0.012:
					tank.eat_food(focus, self)
					bites += 1
					_pick_action()   # usually straight on to the next bite while food lasts
				elif timer <= 0.0:
					_pick_action()
		"go_door":
			if hide_node == null or not is_instance_valid(hide_node):
				_pick_action()
			elif position.distance_to(hide_door) < (0.006 if state_was_inside_roomy() else maxf(L * 0.6, 0.02)):
				state = "go_hide"
				target = hide_point
				timer = 6.0
			elif timer <= 0.0:
				hide_node = null
				_pick_action()
			elif state_was_inside_roomy() and position.distance_to(hide_door) < L * 1.5:
				direct = true   # line up exactly on the doorway, so the way in is straight through the opening
		"leave_hide":
			spd *= 0.7
			direct = state_was_inside_roomy()
			if leave_via_middle and hide_node != null and is_instance_valid(hide_node):
				# back to the middle first, then straight out along the same line it came in on
				target = hide_point
				if position.distance_to(hide_point) < maxf(L * 0.1, 0.004):
					leave_via_middle = false
					target = hide_door
			var out_of_it: bool = hide_node == null or not is_instance_valid(hide_node) \
				or tank._push_once(position, L * 0.3, null).distance_squared_to(position) < 0.0000001
			if hide_node == null or not is_instance_valid(hide_node) or position.distance_to(hide_door) < maxf(L * 0.6, 0.02) \
					or (timer <= 0.0 and out_of_it) or timer <= -4.0:
				if timer <= -4.0:
					position = hide_door   # stuck inside: hop out of the doorway rather than through the wall
				state = "wander"
				hide_node = null
				_pick_action()
		"go_hide":
			spd *= 0.8
			direct = state_was_inside_roomy()   # straight in from the doorway, never across the shell
			var to_mid := position.distance_to(hide_point)
			# (close enough counts too, when a neighbouring decoration keeps it from the exact middle)
			if to_mid < L * 0.4 or (timer < 3.5 and to_mid < L * 0.9):
				state = "hiding"
				timer = randf_range(4.0, 10.0)
			elif timer <= 0.0:
				_pick_action()
		"hiding":
			if hide_node != null and is_instance_valid(hide_node) and hide_node.has_meta("roam"):
				# a roomy hide-out (the hollow skull): swim slow laps around the inside
				if position.distance_to(target) < L * 0.3 or target.distance_to(hide_point) > L * 4.0 + 0.5:
					var ro: Vector3 = hide_node.get_meta("roam")
					var off := Vector3(randf_range(-1, 1) * ro.x, randf_range(-1, 1) * ro.y, randf_range(-1, 1) * ro.z)
					target = hide_point + hide_node.basis * off
				spd *= 0.35
			else:
				target = hide_point + Vector3(sin(t * 0.7) * L * 0.2, 0, 0)
				spd *= 0.2
			if timer <= 0.0:
				_pick_action()
		"go_plant":
			if focus == null or not is_instance_valid(focus):
				_pick_action()
			elif position.distance_to(target) < L * 0.5:
				state = "peck" if randf() < 0.6 else "play"
				timer = randf_range(3.0, 6.0)
				if state == "peck" and not crawler:
					pecks_left = randi_range(2, 5)
					_new_bite_spot()
			elif timer <= 0.0:
				_pick_action()
		"peck":
			if focus == null or not is_instance_valid(focus):
				_pick_action()
			elif crawler:
				# shrimp and snails graze at the base of the plant
				target = position
				if fmod(t + phase, 1.2) < delta:
					tank.wiggle_plant(focus)
				if timer <= 0.0:
					_pick_action()
			else:
				_do_peck(delta)
				spd = _peck_speed
				direct = peck_phase != "line"   # line up smoothly, then precise dart-bite-back moves
		"host":
			if focus == null or not is_instance_valid(focus):
				_pick_action()
			else:
				# snuggle and wriggle through the tentacles, never straying far
				var c: Vector3 = focus.position
				var hh: float = focus.get_meta("h", 0.1)
				var ang := t * 2.3 + phase
				var rad := 0.025 + 0.015 * sin(t * 0.9 + phase)
				target = tank.clamp_point(Vector3(c.x + cos(ang) * rad, c.y + hh * (0.45 + 0.25 * sin(t * 1.3 + phase)),
					c.z + sin(ang) * rad), L)
				if fmod(t, 1.1) < 0.03:
					tank.wiggle_plant(focus)
				if timer <= 0.0:
					_pick_action()
		"play":
			if focus == null or not is_instance_valid(focus):
				_pick_action()
			else:
				var c: Vector3 = focus.position
				var ang := t * 1.6 + phase
				var rad := maxf(0.06, L * 1.2)
				target = tank.clamp_point(Vector3(c.x + cos(ang) * rad, clampf(position.y, c.y + 0.03, c.y + focus.get_meta("h", 0.2)),
					c.z + sin(ang) * rad), L)
				if fmod(t, 0.8) < 0.03:
					tank.wiggle_plant(focus)
				if timer <= 0.0:
					_pick_action()
	if crawler:
		target.y = tank.floor_y() + L * 0.05
	var to := target - position
	var desired := Vector3.ZERO
	if to.length() > 0.001:
		desired = to.normalized() * spd * clampf(to.length() / (L * 1.5), 0.25, 1.0)
	if direct:
		# precise moves (lining up a bite): no drifting, stop right on the target
		if to.length() <= spd * delta:
			vel = to / maxf(delta, 0.0001)
		else:
			vel = to.normalized() * spd
	else:
		vel = vel.lerp(desired, clampf(delta * 2.5, 0, 1))
	position += vel * delta
	# the current pushes the fish: small and weak swimmers more, bottom crawlers hardly at all
	if state not in ["hiding", "go_hide"] and not direct:
		var drift := clampf(0.05 / L, 0.3, 1.0)
		if crawler:
			drift = 0.08
		if data.sick:
			drift *= 1.6
		if riding:
			drift *= 2.2
		position += flow * drift * delta
	if state != "hiding" and state != "go_hide":
		position = tank.clamp_point(position, L * 0.5)
	# swim around decorations, not through them (except into the one we're hiding in, via its door)
	var inside_ok = hide_node if state in ["go_hide", "hiding", "leave_hide"] else null
	if state == "go_door" and state_was_inside_roomy() and position.distance_to(hide_door) < L * 1.5:
		inside_ok = hide_node   # lined up on the doorway: the shell mustn't shove it back off the opening
	if crawler:
		position.y = tank.floor_y() + L * 0.02   # stay on the gravel (before the push, so it can't undo it)
	# inside the hollow skull its own shell keeps the neighbours out, so nothing should shove the fish
	# (same on the short way in and out: get_hide_point only offers openings that are clear)
	if not (state in ["go_hide", "hiding", "leave_hide"] and state_was_inside_roomy()):
		position = tank.push_out_of_decor(position, L * 0.3, inside_ok, crawler)
	if inside_ok == null:
		position = tank.push_out_of_decor(tank.clamp_point(position, L * 0.5), L * 0.3, null, crawler)
	update_look(delta)
	_update_fold(delta)
	var swim := clampf(vel.length() / maxf(speed, 0.01), 0.15, 1.6)
	if tail_pivot:
		tail_pivot.rotation.y = sin(t * (6.0 + swim * 9.0) + phase) * (0.25 + 0.25 * swim) * (1.0 - 0.5 * fin_fold)
		if _bw > 0.0 and sp.shape != "ray":
			# the back half of the body sways with the tail instead of staying rigid
			var bend := tail_pivot.rotation.y * 0.22 * L
			body_mat.set_shader_parameter("bend", bend / _bw)
			tail_pivot.position.x = bend * 0.85
	for i in range(wings.size()):
		# stingray wings ripple up and down as it glides
		var side := -1.0 if i == 0 else 1.0
		wings[i].rotation.z = side * sin(t * (2.5 + swim * 2.0) + phase) * (0.12 + 0.12 * swim)
	if sp.shape == "ray" and tail_pivot:
		tail_pivot.rotation.y *= 0.3
	body_root.position.y = sin(t * 2.0 + phase) * L * 0.03
	var tilt := 0.0
	if data.sick:
		tilt = 0.5 + sin(t * 1.3) * 0.2
	body_root.rotation.z = lerpf(body_root.rotation.z, tilt, delta * 2.0)

## Fish tuck their fins in to squeeze through a decoration's doorway (the skull's mouth or eye) and
## keep them folded while inside, spreading them again once out in open water.
func _update_fold(delta: float) -> void:
	if fin_mats.is_empty():
		return
	var want := 0.0
	if hide_node != null and is_instance_valid(hide_node) and state in ["go_door", "go_hide", "hiding", "leave_hide"]:
		var near_door := position.distance_to(hide_door) < L * 1.6
		want = 1.0 if (near_door or state in ["go_hide", "hiding"]) else 0.0
		if state == "hiding" and hide_node.has_meta("roam"):
			want = 0.7          # roomy inside (the hollow skull): half-spread, but still clear of the walls
		if state == "leave_hide" and not near_door:
			want = 1.0
	var f := move_toward(fin_fold, want, delta * (3.0 if want > fin_fold else 1.5))
	if f == fin_fold:
		return
	fin_fold = f
	for m in fin_mats:
		m.set_shader_parameter("fold", fin_fold)

## Fry start tiny and grow; pregnant females get a rounder belly.
var grow_scale := 1.0

func _update_growth() -> void:
	if Game.is_fry(data):
		var grow_h: float = Data.BREED.get(data.sp, {}).get("grow", 48.0)
		# newborns are tiny and pale, and stay small until they're nearly grown
		var g := clampf(float(data.age) / grow_h, 0.0, 1.0)
		# newborns are a sliver (about a tenth of an adult), still well under half size until nearly grown
		grow_scale = lerpf(0.1, 0.6, pow(g, 2.0))
		scale = Vector3.ONE * grow_scale
		if body_mat:
			body_mat.set_shader_parameter("fry", 1.0 - g * 0.7)
		for e in eye_nodes:
			e.scale = Vector3(0.3, 1, 1) * lerpf(1.7, 1.0, g)
	elif grow_scale < 0.999:
		grow_scale = 1.0
		scale = Vector3.ONE
		if body_mat:
			body_mat.set_shader_parameter("fry", 0.0)
		for e in eye_nodes:
			e.scale = Vector3(0.3, 1, 1)
		if _fry_face:          # grown up: swap to the shared adult face
			_fry_face.queue_free()
			_fry_face = null
			eye_nodes.clear()
			_add_parts(_detail_cache[String(data.sp)].face)
	var belly := 1.0
	if data.has("gravid"):
		var tot: float = data.get("gest_total", 20.0)
		belly = 1.0 + 0.4 * clampf(1.0 - float(data.gravid) / tot, 0.0, 1.0)
	body_root.scale.x = belly

var _peck_speed := 0.0

func _mouth_off() -> float:
	return L * 0.5 * scale.x

func _new_bite_spot() -> void:
	# pick a spot whose hover point isn't blocked by the glass, so the mouth can really reach the leaf
	for i in range(8):
		var r: Array = tank.plant_bite_point(focus, position)
		bite_pt = r[0]
		bite_out = r[1]
		# small plants: bite where a swimming fish can get its mouth (fish can't hug the gravel)
		var touch: Vector3 = bite_pt + bite_out * _mouth_off()
		var lift: float = tank.clamp_point(touch, L * 0.5).y - touch.y
		if lift > 0.0:
			bite_pt.y = minf(bite_pt.y + lift, focus.position.y + float(focus.get_meta("h", 0.1)) + 0.005)
			touch = bite_pt + bite_out * _mouth_off()
		var st: Vector3 = touch + bite_out * (L * 0.45 + 0.012)
		if tank.clamp_point(st, L * 0.5).distance_to(st) < 0.002 and tank.clamp_point(touch, L * 0.5).distance_to(touch) < 0.002:
			break
	peck_phase = "line"
	peck_t = 2.5

## Nibbling: line up facing the leaf, lunge so the mouth touches it, bite (the leaf shakes),
## back off a little, and go again, sometimes moving to another spot on the plant.
func _do_peck(delta: float) -> void:
	peck_t -= delta
	look_dir = -bite_out
	var touch := bite_pt + bite_out * _mouth_off()                 # fish centre when its mouth is on the leaf
	var station := touch + bite_out * (L * 0.45 + 0.012)           # hovering just back from it
	match peck_phase:
		"line":
			target = station
			_peck_speed = maxf(speed * 0.7, 0.04)
			var facing := -transform.basis.z.normalized()
			if (position.distance_to(station) < L * 0.15 and facing.dot(-bite_out) > 0.93) or peck_t <= 0.0:
				peck_phase = "lunge"
				peck_t = 1.2
		"lunge":
			target = touch
			_peck_speed = maxf(speed * 1.3, 0.12)
			if position.distance_to(touch) < 0.003 or peck_t <= 0.0:
				peck_phase = "bite"
				peck_t = randf_range(0.2, 0.4)
				tank.wiggle_plant(focus)
		"bite":
			target = touch
			_peck_speed = maxf(speed, 0.08)
			# a little tug on the leaf while biting
			look_dir = -bite_out + Vector3(0, sin(peck_t * 40.0) * 0.08, 0)
			if peck_t <= 0.0:
				peck_phase = "back"
				peck_t = randf_range(0.35, 0.7)
		"back":
			target = station
			_peck_speed = maxf(speed * 0.5, 0.03)
			if peck_t <= 0.0:
				pecks_left -= 1
				if pecks_left <= 0:
					_pick_action()
				elif randf() < 0.35:
					_new_bite_spot()
				else:
					peck_phase = "line"
					peck_t = 1.0

func update_look(delta := 1.0) -> void:
	var d := vel
	if look_dir != Vector3.ZERO:
		d = look_dir
	elif state == "current" and tank.flow_power > 0.0:
		d = -tank.flow_dir + vel * 2.0      # face upstream while playing in the current
	if d.length() < 0.004:
		return
	d.y *= 0.5
	if crawler:
		d.y = 0
	# no swimming straight up or down: fish tip at most ~40 degrees, flat rays only ~15
	var h := Vector2(d.x, d.z).length()
	if h < 0.0005:
		return
	var slope := 0.27 if sp.shape == "ray" else 0.84
	d.y = clampf(d.y, -h * slope, h * slope)
	if d.length() < 0.001:
		return
	var b := Basis.looking_at(d.normalized(), Vector3.UP)
	var turn := 9.0 if look_dir != Vector3.ZERO else 5.0
	var q := Quaternion(transform.basis.orthonormalized()).slerp(Quaternion(b), clampf(delta * turn, 0, 1))
	transform.basis = Basis(q).scaled(Vector3.ONE * grow_scale)   # keep fry small while turning

func _process_dead(delta: float) -> void:
	if crawler:
		body_root.rotation.z = lerpf(body_root.rotation.z, PI * 0.5, delta)
		return
	var top: float = tank.water_h - L * 0.3
	position.y = move_toward(position.y, top, delta * 0.03)
	# floating bodies get pushed around by the filter current
	position = tank.clamp_point(position + tank.flow_at(position) * 0.8 * delta, L * 0.5)
	position = tank.push_out_of_decor(position, L * 0.3)
	position.y = minf(position.y, top)
	body_root.rotation.z = lerpf(body_root.rotation.z, PI, delta * 0.8)
	if tail_pivot:
		tail_pivot.rotation.y = 0.0

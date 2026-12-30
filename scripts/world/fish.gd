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
var in_leaves := 0.0      # how deep among the leaves of a plant it is (plant_motion.gd)
var biting := false       # tearing at the plant, not just picking food off it
var legs := 0             # plants still to swim through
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
# while it's on a date (courtship.gd leads both fish and tells them how to hold themselves)
var mate = null
var _edge := -1.0             # how near the glass its middle may come
var date: Dictionary = {}
var swimmer: FishSwim
var _fins_mat: ShaderMaterial
var curl := 0.0              # bends the back half of the body to one side
var roll := 0.0              # leans over on its side
var ease_t := 0.0            # just parted: turns away calmly for a moment
var mate_o := -1.0           # how far the mouth is open (-1: just breathing)
var bites := 0             # food bits eaten since the last feeding (a full fish stops chasing)

func setup(p_tank, p_data: Dictionary) -> void:
	tank = p_tank
	data = p_data
	sp = Data.FISH[data.sp]
	L = clampf(sp.len * 1.7, 0.045, 0.5)
	crawler = sp.shape in ["shrimp", "snail"]
	speed = clampf(0.05 + L * 0.9, 0.06, 0.28)
	habit = HABITS.get(data.sp, {})
	pace = habit.get("pace", 1.0)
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
	look = FishLook.of(data.sp)
	FishLook.skin_setup(body_mat, look)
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
	if look.has("body"):
		dm = Vector2(look.body[0], look.body[1])
	var h := dm.x * L
	var w := dm.y * L
	_bh = h
	_bw = w
	_pp = PROFILES.get(sp.shape, PROFILES["slim"]) if not look.has("body") else FishLook.profile(look)
	var body := MeshInstance3D.new()
	body.mesh = _body_mesh(String(data.sp), _pp)
	body.material_override = body_mat
	body.scale = Vector3(w, h, L)
	body.name = "Body"
	body_root.add_child(body)
	if sp.shape == "shark" and not look.has("body"):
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
	if look.has("tail") and look.tail[0] != "fancy":
		var part := FishLook.tail(self, ped)
		fin_mats.append(part[1])
		FishLook.add(tail_pivot, part, 30.0)
		ts = L * float(look.tail[1])
	elif sp.shape in ["guppy", "betta", "fancy"]:
		_fancy_tail(ts, ped, style)
	else:
		_membrane_tail(ts, ped, style, tail_col)
	_build_details(h, w, fin_col)

## Fins, barbels, eyes and mouth. Every fish of a species has the same ones, so they are built once,
## fused into two or three meshes and shared; the eyes of fry stay separate because they're oversized.
static var _detail_cache := {}

func _build_details(h: float, w: float, fin_col: Color) -> void:
	if look.has("body"):
		var part := FishLook.fins(self, h, w)
		_fins_mat = part[1].duplicate()          # its own: they bend with this fish
		_fins_mat.set_shader_parameter("len", L)
		FishLook.add(body_root, [part[0], _fins_mat])
		if Game.is_fry(data):
			_fry_face = Node3D.new()
			body_root.add_child(_fry_face)
			_build_face(_fry_face, h, w)
		else:
			_grown_face(h, w)
		_whiskers(h, w)
		return
	if not StaticBatch.enabled:
		_build_face(body_root, h, w)
		_build_fins(body_root, h, w, fin_col)
		_build_mouth(h, w)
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
		_build_mouth(h, w)

var _fry_face: Node3D
var look: Dictionary = {}

func _grown_face(h: float, w: float) -> void:
	FishLook.add(body_root, FishLook.eyes(self, h, w), 9.0)
	_build_mouth(h, w)

static var _whisker_cache := {}

## Barbels, feelers, chin whiskers and the little tufts over a blenny's eyes.
func _whiskers(h: float, w: float) -> void:
	var key := String(data.sp)
	if not _whisker_cache.has(key):
		var pen := Pen.new()
		var n := 0
		if sp.shape == "shark":       # mouth and nostrils under the snout
			var pts := []
			for k in range(9):
				var a := PI * k / 8.0
				var z := -0.4 - 0.035 * sin(a)
				pts.append(Vector3(cos(a) * w * 0.26, _bot_y(z) * h * (0.98 - 0.12 * absf(cos(a))), L * z))
			pen.tube(pts, range(9).map(func(_k): return L * 0.004), Color("3a2220"), 5)
			n += 1
		for sd in [-1.0, 1.0]:
			var c := Color(look.get("col", "ffffff"))
			if look.has("feelers"):          # long touch-sensitive pelvic rays
				var pts := []
				for k in range(9):
					var q := k / 8.0
					pts.append(Vector3(sd * w * (0.14 + 0.35 * q), _bot_y(-0.16) * h - L * float(look.feelers) * 0.55 * q * (1.0 - 0.3 * q), L * (-0.15 + 0.62 * float(look.feelers) * q * q)))
				pen.tube(pts, range(9).map(func(k): return L * (0.009 - 0.0008 * k)), c, 5)
				n += 1
			if look.get("barbels", false) or sp.shape in ["cory", "pleco"]:
				for b in range(3 if sp.shape == "pleco" else 2):
					var pts := []
					for k in range(5):
						var q := k / 4.0
						pts.append(Vector3(sd * w * (0.1 + 0.07 * b + 0.12 * q), _bot_y(-0.47) * h * 0.7 - (h if sp.shape != "shark" else L * 0.12) * 0.12 * q, -L * (0.485 - 0.03 * b + 0.05 * q * (1.0 - q))))
					pen.tube(pts, range(5).map(func(k): return L * (0.006 - 0.001 * k)), Color(sp.c1.r, sp.c1.g, sp.c1.b).lightened(0.25), 4)
					n += 1
			if look.get("whiskers", false):  # the arowana's two chin barbels point forwards
				pen.tube([Vector3(sd * w * 0.12, 0, -L * 0.49), Vector3(sd * w * 0.2, h * 0.03, -L * 0.54), Vector3(sd * w * 0.24, h * 0.12, -L * 0.58)], [L * 0.004, L * 0.003, L * 0.0015], Color("c8ccc8"), 5)
				n += 1
			if look.get("cirri", false):
				var top := _top_y(-0.35) * h
				pen.tube([Vector3(sd * w * 0.16, top * 0.9, -L * 0.35), Vector3(sd * w * 0.22, top + L * 0.035, -L * 0.35), Vector3(sd * w * 0.26, top + L * 0.06, -L * 0.33)], [L * 0.007, L * 0.005, L * 0.002], c.darkened(0.3), 5)
				n += 1
		if n == 0:
			_whisker_cache[key] = null
		else:
			var at := Node3D.new()
			pen.commit(at, Pen.mat(0.5))
			var got := at.get_child(0) as MeshInstance3D
			_whisker_cache[key] = [got.mesh, got.material_override if got.material_override else got.mesh.surface_get_material(0)]
			at.free()
	if _whisker_cache[key] != null:
		FishLook.add(body_root, _whisker_cache[key], 6.0)

## Sharks, rays, shrimp and snails: merge the little parts of the body and of the tail.
func _fuse_body() -> void:
	if tail_pivot:
		StaticBatch.fuse(tail_pivot, [], true)
	StaticBatch.fuse(body_root, [tail_pivot, body_root.get_node_or_null("Body")] + wings + eye_nodes, true)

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
static func _body_mesh(shape: String, pp: Dictionary) -> ArrayMesh:
	if _mesh_cache.has(shape):
		return _mesh_cache[shape]
	var rings := 28
	var seg := 18
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	var uvs := []         # how high up the side (-1 belly .. 1 back), and how far round from back to belly
	for j in range(seg + 1):
		uvs.append(Vector2(cos(TAU * j / seg), 1.0 - absf(1.0 - 2.0 * j / seg)))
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
			for v in [[p00, j], [p10, j], [p11, j + 1], [p00, j], [p11, j + 1], [p01, j + 1]]:
				st.set_uv(uvs[v[1]])
				st.add_vertex(v[0])
	for j in range(seg):
		var j2 := (j + 1) % seg
		for v in [[tip_t, j], [pts[rings][j2], j + 1], [pts[rings][j], j]]:
			st.set_uv(uvs[v[1]])
			st.add_vertex(v[0])
		# the face is a gently domed cap with enough points in it for the mouth to push out and open
		var caps := 6
		for k in range(caps):
			var t0 := 1.0 - float(k) / caps
			var t1 := 1.0 - float(k + 1) / caps
			var quad := []
			for q in [[t0, j], [t0, j2], [t1, j2], [t1, j]]:
				var c := tip_n.lerp(pts[0][q[1]], q[0])
				c.z = -0.5 - 0.012 * (1.0 - q[0] * q[0])
				quad.append([c, uvs[q[1] if q[1] != 0 or q[1] == j else seg], q[0]])
			for q in ([0, 1, 2, 0, 2, 3] if k < caps - 1 else [0, 1, 2]):
				var uv: Vector2 = quad[q][1]
				st.set_uv(Vector2(uv.x * lerpf(0.0, 1.0, quad[q][2]), uv.y))
				st.add_vertex(quad[q][0])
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
	_my = my
	if not has_mouth():
		Mk.sphere(at, L * 0.022, Mk.mat(Color(0.1, 0.06, 0.06), 0.1, 0.3), Vector3(0, my, -L * 0.497), Vector3(1.4 * w / L * 3.0, 0.35, 0.4), 6)

var _my := 0.0
var mouth_node: Node3D
var mouth_mat: ShaderMaterial
var mouth_open := 0.1
var mouth_jut := 0.0
var _yawn := 0.0

## Sharks, plecos (sucker underneath) and tiny fry keep the simple mouth.
func has_mouth() -> bool:
	return not (sp.shape in ["shark", "pleco", "ray", "jelly", "shrimp", "snail"]) and not Game.is_fry(data)

## Suckermouth catfish: a round, fleshy lip disc under the snout that clamps onto the glass.
var sucker: Node3D
var sucker_in: Node3D
func _build_sucker(h: float) -> void:
	var sc := _section(_pp, 0.1)
	sucker = Node3D.new()
	sucker.position = Vector3(0, minf(sc.y, sc.z) * h + L * 0.006, -L * 0.4)
	body_root.add_child(sucker)
	# soft, fleshy and wider than long, the colour of the bare skin round it, rough with little bumps
	var lip := Color(0.8, 0.66, 0.56) if data.sp == "pleco" else Color(0.88, 0.8, 0.7)
	var g := Pen.new()
	var r := L * (0.088 if data.sp == "pleco" else 0.05)
	var nu := 40
	var nv := 9
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var at := func(i: int, j: int) -> Vector3:
		var ang := TAU * (i % nu) / nu
		var q := float(j) / nv                    # outer edge .. mouth opening
		var rim := 1.0 + 0.05 * sin(ang * 3.0 + 0.6) + 0.035 * sin(ang * 7.0) - 0.1 * exp(-pow((ang - PI * 0.5) * 3.0, 2.0))
		var rad := lerpf(1.12, 0.36, q) * rim
		var high := sin(PI * pow(q, 0.75)) * 0.24 + (0.05 if (i + j) % 2 == 0 and j > 1 and j < nv - 1 else 0.0) - 0.12 * q * q
		return Vector3(cos(ang) * r * rad * 1.16, -r * (high - 0.04), -sin(ang) * r * rad * 0.94)
	for j in range(nv):
		for i in range(nu):
			var p0: Vector3 = at.call(i, j)
			var p1: Vector3 = at.call(i + 1, j)
			var p2: Vector3 = at.call(i + 1, j + 1)
			var p3: Vector3 = at.call(i, j + 1)
			var nrm := (p2 - p0).cross(p1 - p3).normalized()
			if nrm.y > 0.0:
				nrm = -nrm
			var c := lip.lerp(Color(0.72, 0.38, 0.36), pow(float(j) / nv, 2.0) * 0.8).darkened(0.1 * rng.randf())
			g.tri([p0, nrm, Vector2.ZERO], [p1, nrm, Vector2.ZERO], [p2, nrm, Vector2.ZERO], c)
			g.tri([p0, nrm, Vector2.ZERO], [p2, nrm, Vector2.ZERO], [p3, nrm, Vector2.ZERO], c)
	g.commit(sucker, Pen.mat(0.5, 0.0, true))
	sucker_in = Node3D.new()
	sucker.add_child(sucker_in)
	var t2 := Pen.new()
	t2.at = Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)
	t2.lathe([[r * 0.44, r * 0.02], [0.0, r * 0.0]], Color(0.24, 0.08, 0.08), 18)
	for sz in [-1.0, 1.0]:       # two pairs of comb-like teeth
		for sx in [-1.0, 1.0]:
			for k in range(6):
				t2.box(Vector3(r * 0.022, r * 0.05, r * 0.12), Vector3(sx * r * (0.05 + k * 0.04), r * 0.045, sz * r * (0.17 - k * 0.012)), Color(0.8, 0.52, 0.24), 0.0)
	t2.commit(sucker_in, Pen.mat(0.5, 0.0, true))
	for m in sucker.find_children("*", "MeshInstance3D", true, false):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _build_mouth(h: float, w: float) -> void:
	if data.sp in ["pleco", "otocinclus"] and not Game.is_fry(data):
		_build_sucker(h)
	if not has_mouth():
		return
	_my = _mid_y(-0.49) * h - h * 0.04 if sp.shape != "guppy" else _top_y(-0.48) * h * 0.55
	var r := clampf(_half_w(-0.455) * w * 0.6, L * 0.016, L * 0.042)
	if data.sp in ["fancy_goldfish", "comet", "oscar", "jack_dempsey"]:
		r *= 1.25
	# the mouth is part of the head itself: the skin shader forms the lips, jaw and throat
	mouth_mat = body_mat
	var snout := Color(look.get("snout", FishLook.SNOUT.get(data.sp, sp.c1)))
	mouth_mat.set_shader_parameter("body_size", Vector3(w, h, L))
	mouth_mat.set_shader_parameter("mouth_r", r)
	mouth_mat.set_shader_parameter("mouth_y", _my)
	mouth_mat.set_shader_parameter("mouth_reach", L * (0.04 if habit.has("sift") else 0.02))
	mouth_mat.set_shader_parameter("lip", snout.lerp(Color(0.9, 0.55, 0.48), 0.3))
	mouth_node = Node3D.new()
	mouth_node.position = Vector3(0, _my, -L * 0.49)
	body_root.add_child(mouth_node)

## What the jaws are doing: always a slow pump of water over the gills, and wide open, chewing or
## snapping when there's something to do.
func _move_mouth(delta: float) -> void:
	if sucker != null and tank.cam_d < 3.0:
		# rasping: the lips spread and close while the teeth sweep over the glass
		var on := state == "graze" and sift_step == 1
		var k := 0.5 + 0.5 * sin(t * 11.0) if on else 0.1 + 0.08 * sin(t * 4.0 + phase)
		sucker.scale = Vector3(1.0 + 0.16 * k, 1.0, 1.0 + 0.22 * k)
		sucker_in.scale = Vector3(1.0, 1.0, 0.6 + 0.8 * k)
	if mouth_node == null:
		return
	if tank.cam_d > 3.5:
		return
	var o := 0.12 + 0.1 * sin(t * (7.0 if data.sick else 4.2) + phase)          # breathing
	var j := 0.0
	var quick := 14.0
	match state:
		"sift", "nibble", "graze", "root":
			var big := state == "sift"
			if state in ["graze", "root"]:
				o = 0.35 + 0.3 * sin(t * 13.0)
				j = 0.5
			elif sift_step == 0:
				var d := position.distance_to(target)
				if d < L * 0.6:
					o = 1.0 if big else 0.6
					j = 1.0
			elif sift_step == 1:                 # gulp it in, then shut
				o = 1.0 if sift_t < (0.18 if big else 0.05) else 0.05
				j = 1.0
			elif sift_step == 2:                 # chewing: jaws work round and round
				o = 0.28 + 0.26 * sin(sift_t * 15.0)
				j = 0.3 + 0.35 * sin(sift_t * 15.0 + 1.2)
			elif sift_t < 0.3 and big:           # out it comes
				o = 1.0
				j = 0.9
				quick = 30.0
		"air":
			if sift_step == 1 and sift_t > 0.0:
				o = 0.5 - 0.5 * cos(sift_t * 8.0)
				j = 0.4 + 0.5 * o
				quick = 25.0
		"eat":
			if sift_step == 1:                   # wide open: the flake is sucked in
				o = 1.0
				j = 1.0
				quick = 40.0
			elif focus != null and is_instance_valid(focus) and position.distance_to(focus.position) < L * 1.2:
				o = 0.45
				j = 0.3
		"beg":
			if sift_t > 0.0:
				o = 0.55 - 0.45 * cos(sift_t * (9.0 + 3.0 * phase / TAU) + phase)
				j = 0.4 + 0.5 * o
				quick = 28.0
		"chew":
			o = 0.18 + 0.2 * maxf(0.0, sin(sift_t * 24.0))
			j = 0.35
			quick = 30.0
		"peck":
			if peck_phase == "lunge":
				o = 0.9
				j = 0.7
			elif peck_phase == "bite":
				o = 0.25 + 0.25 * sin(peck_t * 40.0)
				j = 0.7
		"spew":
			o = 0.35 + 0.3 * sin(sift_t * 22.0) if sift_step == 0 else (1.0 if sift_t < 1.0 else 0.2)
			j = 0.5 if sift_step == 0 else 0.9
			quick = 28.0
		"flare":
			o = 0.45 if quiver > 0.0 else o
		"mate", "guard", "brood":
			if mate_o >= 0.0:
				o = mate_o
				j = 0.55
				quick = 22.0
	# now and then a big slow yawn
	_yawn -= delta
	if _yawn < -45.0:
		_yawn = randf_range(0.8, 1.1) if state in ["wander", "hover", "pair", "rest"] else -40.0 + randf_range(0.0, 20.0)
	if _yawn > 0.0 and state in ["wander", "hover", "pair", "rest"]:
		o = 1.0
		j = 0.7
		quick = 5.0
	mouth_open = lerpf(mouth_open, clampf(o, 0.0, 1.0), minf(1.0, delta * quick))
	mouth_jut = lerpf(mouth_jut, clampf(j, 0.0, 1.0), minf(1.0, delta * quick))
	mouth_mat.set_shader_parameter("mouth_open", mouth_open)
	mouth_mat.set_shader_parameter("mouth_jut", mouth_jut)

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
	var tails: Dictionary = {"betta": [Color("2038d8"), Color("d01848")], "fancy_goldfish": [Color("ee7026"), Color("f8c890")]}
	var main_c: Color = tails[data.sp][0] if tails.has(data.sp) else sp.c3 if sp.shape == "guppy" else (sp.c2.lerp(sp.c1, 0.3) if sp.shape == "betta" else sp.c1)
	var accent: Color = tails[data.sp][1] if tails.has(data.sp) else sp.c2 if sp.shape == "guppy" else (sp.c1 if sp.shape == "betta" else sp.c2)
	m.set_shader_parameter("c0", {"fancy_goldfish": Color("ea6420"), "betta": Color("1c2a9c")}.get(data.sp, sp.c1.lerp(Color(0.8, 0.8, 0.8), 0.4)))
	m.set_shader_parameter("c1", main_c)
	m.set_shader_parameter("c2", accent.lightened(0.15))
	m.set_shader_parameter("ripple", ts * 0.2)
	m.set_shader_parameter("spots", 1.0 if sp.shape == "guppy" else 0.0)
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
	tail_pivot.position = Vector3(0, _mid_y(0.47) * h, L * 0.47)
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
	var w := L * (0.95 if data.sp != "cownose_ray" else 1.35)
	var disc := MeshInstance3D.new()
	disc.name = "Body"
	disc.mesh = _ray_mesh(data.sp == "cownose_ray")
	disc.material_override = body_mat
	disc.scale = Vector3(w, L * 0.17, L * (0.86 if data.sp != "cownose_ray" else 0.72))
	disc.position.y = L * 0.02
	disc.extra_cull_margin = L
	body_root.add_child(disc)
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
	if data.sp == "cownose_ray":   # the notched "cow nose"
		for side in [-1, 1]:
			var nose := Mk.sphere(body_root, L * 0.06, Color("4a3c2e"), Vector3(side * L * 0.045, 0, -L * 0.34), Vector3(1.0, 0.6, 1.0), 12)
			nose.name = "Nose%d" % side

static var _ray_meshes := {}

## One smooth disc: domed over the back, thin at the wing edges, flat underneath.
static func _ray_mesh(pointed: bool) -> ArrayMesh:
	if _ray_meshes.has(pointed):
		return _ray_meshes[pointed]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 28
	var nz := 16
	for sf in [1.0, -1.0]:
		var g := []
		for i in range(nx + 1):
			var x := sin((float(i) / nx - 0.5) * PI) * 0.5
			var ax := absf(x) * 2.0
			var zf := -0.5 * sqrt(maxf(0.0, 1.0 - ax * ax)) - 0.06 * exp(-ax * ax * 30.0)
			var zb := 0.5 * pow(maxf(0.0, 1.0 - ax * ax), 0.45)
			if pointed:                 # swept-back, wing-like tips
				zf = -0.5 + 0.62 * pow(ax, 1.35)
				zb = 0.42 - 0.28 * pow(ax, 0.7) + 0.0 * ax
				zb = maxf(zb, zf + 0.002)
			var row := []
			for j in range(nz + 1):
				var v := 0.5 - 0.5 * cos(PI * j / nz)
				var z := lerpf(zf, zb, v)
				var thick := pow(maxf(0.0, sin(PI * v)), 0.7) * pow(maxf(0.0, 1.0 - ax), 1.1) * 0.62
				thick += 0.28 * exp(-pow(ax / 0.24, 2.0)) * exp(-pow((z + 0.16) / 0.24, 2.0)) * sin(PI * v)      # head and back
				row.append(Vector3(x, thick * (1.0 if sf > 0.0 else -0.22), z))
			g.append(row)
		for i in range(nx):
			for j in range(nz):
				var qs := [[i, j], [i + 1, j], [i + 1, j + 1], [i, j], [i + 1, j + 1], [i, j + 1]]
				if sf < 0.0:
					qs.reverse()
				for q in qs:
					st.set_uv(Vector2(sf, float(q[1]) / nz))
					st.set_smooth_group(0 if sf > 0.0 else 1)
					st.add_vertex(g[q[0]][q[1]])
	st.generate_normals()
	_ray_meshes[pointed] = st.commit()
	return _ray_meshes[pointed]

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

# ------------------------------------------------------------------ what each species is like
# pace = how briskly it swims about. do = [habit, chance each time it decides what to do next]:
#  sift   take a mouthful of gravel, chew, spit it out (goldfish and most cichlids sort food from grit this way)
#  root   snuffle along with the snout in the gravel      nibble  quick picks at the bottom, a grain at a time
#  graze  cling to the glass and rasp algae               bury    wriggle down until half covered
#  air    dash up for a gulp of air                       flare   spread the gills at whoever is watching
#  court  male: S-shaped quiver in front of a female      chase   dart after a tank mate
#  pair   stay close beside a partner                     hover   hang still in one spot
#  rest   sit on the bottom                               patrol  long laps from end to end
const HABITS := {
	"fancy_goldfish": {"pace": 0.75, "do": [["sift", 0.55]], "sift": [9, 1.0, 2.2, 4]},
	"comet": {"pace": 1.0, "do": [["sift", 0.45], ["patrol", 0.2]], "sift": [7, 0.8, 1.8, 3]},
	"oscar": {"pace": 0.7, "do": [["sift", 0.12], ["hover", 0.25], ["chase", 0.12]], "sift": [12, 0.8, 1.6, 3]},
	"jack_dempsey": {"pace": 0.8, "do": [["sift", 0.4], ["chase", 0.15]], "sift": [12, 0.5, 1.0, 4]},
	"kribensis": {"pace": 0.9, "do": [["sift", 0.35], ["pair", 0.25]], "sift": [6, 0.5, 1.2, 3]},
	"ram": {"pace": 0.75, "do": [["sift", 0.35], ["pair", 0.3]], "sift": [5, 0.8, 1.6, 3]},
	"yellow_lab": {"pace": 1.1, "do": [["sift", 0.2], ["chase", 0.2]], "sift": [7, 0.5, 1.2, 3]},
	"discus": {"pace": 0.5, "do": [["sift", 0.15], ["pair", 0.45], ["hover", 0.15]], "sift": [4, 0.6, 1.2, 2]},
	"angelfish": {"pace": 0.55, "do": [["pair", 0.45], ["hover", 0.15], ["chase", 0.06]]},
	"cory": {"pace": 1.0, "do": [["root", 0.6], ["air", 0.08], ["rest", 0.12]]},
	"clown_loach": {"pace": 1.1, "do": [["root", 0.45], ["rest", 0.15]]},
	"kuhli_loach": {"pace": 1.0, "do": [["bury", 0.35], ["root", 0.3]], "night": true},
	"pleco": {"pace": 0.6, "do": [["graze", 0.55], ["rest", 0.2]], "night": true},
	"otocinclus": {"pace": 0.9, "do": [["graze", 0.7]]},
	"betta": {"pace": 0.6, "do": [["flare", 0.18], ["chase", 0.2], ["air", 0.14], ["rest", 0.14], ["hover", 0.15]]},
	"dwarf_gourami": {"pace": 0.6, "do": [["air", 0.12], ["hover", 0.2], ["pair", 0.15], ["chase", 0.1]]},
	"pearl_gourami": {"pace": 0.55, "do": [["air", 0.12], ["hover", 0.2], ["pair", 0.2]]},
	"guppy": {"pace": 1.0, "do": [["court", 0.3]]},
	"swordtail": {"pace": 1.1, "do": [["court", 0.2], ["chase", 0.1]]},
	"platy": {"pace": 1.0, "do": [["court", 0.15], ["nibble", 0.15]], "sift": [1, 0.15, 0.4, 5]},
	"molly": {"pace": 0.95, "do": [["court", 0.12], ["nibble", 0.25]], "sift": [1, 0.15, 0.4, 5]},
	"zebra_danio": {"pace": 1.7, "do": [["chase", 0.3], ["patrol", 0.2]]},
	"tiger_barb": {"pace": 1.35, "do": [["chase", 0.35]]},
	"cherry_barb": {"pace": 0.95, "do": [["court", 0.15], ["nibble", 0.12]], "sift": [1, 0.2, 0.5, 3]},
	"rainbow": {"pace": 1.3, "do": [["patrol", 0.25], ["court", 0.12]]},
	"arowana": {"pace": 0.75, "do": [["patrol", 0.75]]},
	"clownfish": {"pace": 0.9, "do": [["pair", 0.3], ["chase", 0.05]]},
	"black_clown": {"pace": 0.9, "do": [["pair", 0.3], ["chase", 0.05]]},
	"blue_tang": {"pace": 1.3, "do": [["patrol", 0.4], ["nibble", 0.06]], "sift": [1, 0.15, 0.35, 6]},
	"yellow_tang": {"pace": 1.15, "do": [["nibble", 0.4], ["patrol", 0.2]], "sift": [1, 0.15, 0.35, 8]},
	"powder_blue_tang": {"pace": 1.4, "do": [["patrol", 0.4], ["nibble", 0.25], ["chase", 0.08]], "sift": [1, 0.15, 0.35, 7]},
	"foxface": {"pace": 0.8, "do": [["nibble", 0.4], ["hover", 0.1]], "sift": [1, 0.2, 0.5, 6]},
	"royal_gramma": {"pace": 0.9, "do": [["hover", 0.4]]},
	"firefish": {"pace": 0.8, "do": [["hover", 0.65], ["pair", 0.15]]},
	"banggai": {"pace": 0.45, "do": [["hover", 0.55], ["pair", 0.25]]},
	"sixline": {"pace": 1.45, "do": [["nibble", 0.4]], "sift": [1, 0.1, 0.25, 6]},
	"green_chromis": {"pace": 1.25, "do": [["hover", 0.1]]},
	"yellowtail_damsel": {"pace": 1.25, "do": [["hover", 0.15]]},
	"coral_beauty": {"pace": 1.0, "do": [["nibble", 0.4]], "sift": [1, 0.15, 0.4, 5]},
	"flame_angel": {"pace": 1.05, "do": [["nibble", 0.4]], "sift": [1, 0.15, 0.4, 5]},
	"lawnmower_blenny": {"pace": 0.9, "do": [["graze", 0.35], ["rest", 0.35]]},
	"watchman_goby": {"pace": 0.7, "do": [["sift", 0.35], ["rest", 0.45]], "sift": [8, 0.6, 1.2, 3]},
	"lionfish": {"pace": 0.4, "do": [["hover", 0.5], ["rest", 0.2]], "night": true},
	"cherry_shrimp": {"pace": 1.0, "do": [["pick", 0.75]]},
	"amano_shrimp": {"pace": 1.2, "do": [["pick", 0.7]]},
	"cleaner_shrimp": {"pace": 0.9, "do": [["pick", 0.65], ["rest", 0.2]]},
	"peppermint_shrimp": {"pace": 1.0, "do": [["pick", 0.6]], "night": true},
	"hermit_crab": {"pace": 1.3, "do": [["pick", 0.75]]},
	"mystery_snail": {"pace": 1.0, "do": [["graze", 0.55]]},
	"turbo_snail": {"pace": 0.9, "do": [["graze", 0.7]]},
	"blue_spotted_ray": {"pace": 0.9, "do": [["bury", 0.35], ["root", 0.35], ["patrol", 0.15]]},
	"yellow_ray": {"pace": 0.8, "do": [["bury", 0.4], ["root", 0.35]]},
	"cownose_ray": {"pace": 1.1, "do": [["patrol", 0.85]]},
	"mandarin": {"pace": 0.5, "do": [["nibble", 0.75]], "sift": [1, 0.15, 0.4, 8]},
	"coral_catshark": {"pace": 0.7, "do": [["rest", 0.5], ["root", 0.2]], "night": true},
	"bamboo_shark": {"pace": 0.7, "do": [["rest", 0.45], ["root", 0.3]], "night": true},
	"epaulette_shark": {"pace": 0.6, "do": [["rest", 0.35], ["root", 0.4]], "night": true},
	"blacktip_shark": {"pace": 1.2, "do": [["patrol", 0.9]]},
}
var habit: Dictionary = {}
var pace := 1.0
var mouthful: Array = []         # stones being carried
var sift_step := 0
var habit_n := 0                 # how many habits it has started (lets a test tell them apart)
var sift_t := 0.0
var sift_left := 0
var sift_fwd := Vector3.FORWARD
var look_up := Vector3.UP        # which way its back points (clinging to glass: away from the pane)
var steep := 0.84                # steepest it may tip its nose
var sink := 0.0                  # how far it has wriggled into the gravel
var quiver := 0.0
var step_t := 0.0
var lap := 1.0
var peel_t := 0.0
var _was_down := true
var cheeks := 0.0                # how much food is crammed in its mouth
var poop_t := randf_range(8.0, 60.0)
var gills: Array = []

func _night() -> bool:
	return Game.minutes >= 19 * 60 and not tank.lamp_on()

## Something this species would do now. False: just swim about.
func _habit() -> bool:
	if habit.is_empty() or Game.is_fry(data):
		return false
	if tank.is_salt() and not crawler and randf() < 0.06:        # queue up to be cleaned by the shrimp
		for f in tank.fish_nodes:
			if is_instance_valid(f) and f.data.sp == "cleaner_shrimp" and not f.data.dead and _start_habit("hover"):
				target = tank.clamp_point(f.position + Vector3(0, L * 0.6 + 0.02, 0), L)
				return true
	var chance := 1.0
	if _night() and not habit.get("night", false) and not tank.is_salt() and randf() < 0.55:
		return _start_habit("hover")               # day fish doze through the dark
	if tank.td.dirt > 65.0 and sp.zone != "bottom" and randf() < 0.4:
		return _start_habit("air")                 # stale, dirty water: gasping at the surface
	var r := randf()
	for h in habit.do:
		var c: float = h[1] * chance
		if h[0] in ["rest", "bury"] and habit.get("night", false):
			c *= 0.4 if _night() else 1.3
		if r < c:
			return _start_habit(h[0])
		r -= c
	return false

func _tip_fits(spot: Vector3, fwd: Vector3) -> bool:
	var want: Vector3 = spot - (fwd * cos(0.75) + Vector3.DOWN * sin(0.75)) * L * 0.46
	var p: Vector3 = tank.clamp_point(want, L * 0.3)
	return p.distance_to(want) < L * 0.12 and tank.push_out_of_decor(p, L * 0.3).distance_to(p) < 0.002

func _clear_floor_spot() -> Vector3:
	var fy: float = tank.floor_y()
	var fall_back := Vector3.INF
	for k in range(10):
		var p: Vector3 = tank.clamp_point(Vector3(randf_range(-0.5, 0.5) * tank.W, fy, randf_range(-0.5, 0.5) * tank.D), L * 0.8)
		p.y = fy
		if tank.push_out_of_decor(p + Vector3(0, 0.02, 0), L * 0.4, null, true).distance_to(p + Vector3(0, 0.02, 0)) < 0.003:
			fall_back = p
			var open_way := true              # rather a spot it can glide straight to than one behind the driftwood
			for q in [0.35, 0.6, 0.85]:
				if tank.inside_decor(position.lerp(p + Vector3(0, L * 0.25, 0), q), L * 0.35):
					open_way = false
			if open_way:
				return p
	return fall_back

func _mate(any := false):
	var out := []
	for f in tank.fish_nodes:
		if is_instance_valid(f) and f != self and not f.data.dead and not f.data.sick and not f.crawler \
				and (f.data.sp == data.sp or (any and f.L < L * 1.8)) and not (f.state in ["go_hide", "hiding", "go_door", "leave_hide", "bury"]):
			out.append(f)
	return null if out.is_empty() else out.pick_random()

func _start_habit(h: String) -> bool:
	sift_step = 0
	sift_t = 0.0
	step_t = 0.0
	match h:
		"sift", "nibble":
			var spot := _clear_floor_spot()
			if spot == Vector3.INF:
				return false
			target = spot
			sift_left = randi_range(2, int(habit.sift[3]))
			sift_fwd = Vector3(spot.x - position.x, 0, spot.z - position.z)
			sift_fwd = sift_fwd.normalized() if sift_fwd.length() > 0.01 else Vector3.RIGHT
			var fits := false
			for k in range(8):           # room for its whole body, nose down?
				if _tip_fits(target, sift_fwd):
					fits = true
					break
				sift_fwd = sift_fwd.rotated(Vector3.UP, TAU / 8.0)
			if not fits:
				return false
			timer = 8.0
		"root":
			var spot := _clear_floor_spot()
			if spot == Vector3.INF:
				return false
			target = tank.clamp_point(spot, L * 0.5)
			timer = randf_range(5.0, 10.0)
		"pick":
			var spot := _clear_floor_spot()
			if spot == Vector3.INF:
				return false
			target = spot
			timer = randf_range(8.0, 16.0)
		"rest", "bury":
			if h == "bury" and _bw <= 0.0 and sp.shape != "ray":
				return false
			var spot := _clear_floor_spot()
			if spot == Vector3.INF:
				return false
			target = tank.clamp_point(spot, L * 0.5)
			timer = randf_range(9.0, 18.0)
		"graze":
			if crawler:
				sift_step = 0
			_ate_at = Vector3.INF
			var side := randi() % 4         # front pane twice as often: that's where you see the sucker mouth
			var y: float = randf_range(tank.floor_y() + L, tank.water_h * 0.8)
			var in_by := maxf(_bh * 0.5, L * 0.07) + 0.004
			if side < 2:
				target = Vector3(randf_range(-0.35, 0.35) * tank.W, y, tank.D * 0.5 - in_by)
				look_up = Vector3.FORWARD
			else:
				var sx := 1.0 if side == 2 else -1.0
				target = Vector3(sx * (tank.W * 0.5 - in_by), y, randf_range(-0.1, 0.35) * tank.D)
				look_up = Vector3(-sx, 0, 0)
			# where it's greenest: a few looks around the pane, the least eaten spot wins
			var best: float = tank.algae_left(target)
			for q in range(5):
				var p2 := target
				p2.y = randf_range(tank.floor_y() + L, tank.water_h * 0.8)
				if side < 2:
					p2.x = randf_range(-0.42, 0.42) * tank.W
				else:
					p2.z = randf_range(-0.2, 0.38) * tank.D
				var g: float = tank.algae_left(p2)
				if g > best + 0.05 and not tank.inside_decor(p2, L * 0.4):
					best = g
					target = p2
			if tank.inside_decor(target, L * 0.4):
				look_up = Vector3.UP
				return false
			timer = randf_range(12.0, 24.0)
			if crawler:
				# along the gravel to the nearest pane, then up it (snails can't swim)
				var to_side: float = tank.W * 0.5 - absf(position.x)
				if to_side < tank.D * 0.5 - position.z:
					var s2 := signf(position.x) if position.x != 0.0 else 1.0
					target = Vector3(s2 * (tank.W * 0.5 - in_by), 0, clampf(position.z, -0.1 * tank.D, 0.35 * tank.D))
					look_up = Vector3(-s2, 0, 0)
				else:
					target = Vector3(clampf(position.x, -0.42 * tank.W, 0.42 * tank.W), 0, tank.D * 0.5 - in_by)
					look_up = Vector3.FORWARD
				target.y = tank.floor_y() + L * 0.65
				if tank.inside_decor(target, L * 0.4):
					look_up = Vector3.UP
					return false
				timer = minf(timer + position.distance_to(target) / maxf(speed * 0.5, 0.004), 34.0)
		"air":
			target = tank.clamp_point(Vector3(position.x, tank.water_h, position.z), L * 0.5)
			target.y = tank.water_h - L * 0.36
			timer = 5.0
		"flare":
			# at its own reflection, another long-finned fish, or you
			target = tank.clamp_point(Vector3(randf_range(-0.3, 0.3) * tank.W, tank.water_h * randf_range(0.45, 0.7), tank.D * 0.5), L * 0.7)
			timer = randf_range(4.0, 7.0)
		"court":
			if Game.fish_sex(data) != "m":
				return false
			focus = null
			for f in tank.fish_nodes:
				if is_instance_valid(f) and f.data.sp == data.sp and not f.data.dead and Game.fish_sex(f.data) == "f" and not Game.is_fry(f.data):
					focus = f
					if randf() < 0.5:
						break
			if focus == null:
				return false
			timer = randf_range(4.0, 7.0)
		"chase":
			focus = FishTemper.victim(self)
			if focus == null:
				return false
			timer = randf_range(1.6, 3.2)
		"pair":
			focus = _mate()
			if focus == null:
				return false
			timer = randf_range(5.0, 10.0)
		"hover":
			target = tank.random_point(sp.zone, L)
			timer = randf_range(5.0, 11.0)
		"patrol":
			lap = 1.0 if position.x < 0.0 else -1.0
			target = _lap_point()
			timer = randf_range(12.0, 22.0)
	state = h
	habit_n += 1
	return true

func _lap_point() -> Vector3:
	var p: Vector3 = tank.random_point(sp.zone, L)
	return tank.clamp_point(Vector3(lap * tank.W * 0.5, p.y, p.z), L * 0.7)

## How high it can go at the surface without its back fin standing out of the water. Low-backed fish may break
## the surface a little; tall ones (angelfish) have to tip up to get their lips there.
var _fin_tip := Vector3.INF

func _highest() -> float:
	if _fin_tip == Vector3.INF:
		_fin_tip = Vector3(0, _bh, 0)
		for mi in find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or not mi.visible or (tail_pivot != null and (mi == tail_pivot or tail_pivot.is_ancestor_of(mi))):
				continue
			var rel: Transform3D = global_transform.affine_inverse() * mi.global_transform
			for i in range(mi.mesh.get_surface_count()):
				if not mi.mesh is ArrayMesh:
					continue
				for v in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
					var q: Vector3 = rel * v
					if q.y > _fin_tip.y:
						_fin_tip = q
	return tank.water_h + 0.008 + L * 0.03 - (transform.basis * _fin_tip).y

func _mouth() -> Vector3:
	return transform * Vector3(0, _my, -L * (0.51 + 0.04 * mouth_jut))

func _drop_mouthful() -> void:
	if not mouthful.is_empty():
		if tank.bed and is_instance_valid(tank.bed):
			tank.bed.spit(mouthful, _mouth(), Vector3.ZERO)
		mouthful = []

## One step of the current habit. Returns [speed, exact movement].
func _do_habit(delta: float, spd: float) -> Array:
	var bed = tank.bed
	sift_t += delta
	step_t -= delta
	match state:
		"sift", "nibble":
			return _do_sift(delta, spd)
		"root":
			# nose down, zig-zagging along, stones hopping aside
			var there := position.distance_to(target) < L * 0.5
			if timer <= 0.0:
				_pick_action()
			elif there:
				var a := randf_range(-1.0, 1.0)
				var ahead := (-transform.basis.z.normalized()).rotated(Vector3.UP, a) * L * randf_range(0.8, 2.0)
				var nxt: Vector3 = position + Vector3(ahead.x, 0, ahead.z)
				var cl: Vector3 = tank.clamp_point(nxt, L * 0.6)
				if cl.distance_to(nxt) > L * 0.4:
					cl = tank.clamp_point(position - Vector3(ahead.x, 0, ahead.z), L * 0.6)
				cl.y = tank.clamp_point(Vector3(cl.x, tank.floor_y(), cl.z), L * 0.5).y
				target = cl
			var near_floor: bool = position.y < tank.floor_y() + L * 0.45
			if near_floor:
				look_dir = Vector3(vel.x, 0, vel.z).normalized() + Vector3(0, -0.55 + 0.12 * sin(t * 9.0), 0)
				if step_t <= 0.0 and bed:
					step_t = randf_range(0.18, 0.4)
					var m := _mouth()
					if bed.push(Vector3(m.x, tank.floor_y(), m.z), L * 0.14 + 0.004, 0.045, vel * 0.5, 0.6) > 2 and randf() < 0.25:
						bed.cloud(Vector3(m.x, tank.floor_y() + 0.004, m.z), 0.6)
			return [spd * (0.45 if near_floor else 1.0), false]
		"rest":
			if timer <= 0.0:
				_pick_action()
			var on := position.distance_to(target) < L * 0.35
			return [spd * (0.12 if on else 0.7), false]
		"bury":
			var on := position.distance_to(target) < L * 0.4 or sink > 0.0
			if not on and sift_t < 14.0:
				timer = maxf(timer, 6.0)             # still on its way down
			if not on:
				if timer <= 0.0:
					_pick_action()
				return [spd * 0.8, false]
			target = position
			if timer > 1.2:
				sink = minf(1.0, sink + delta * 0.45)
			else:
				sink = maxf(0.0, sink - delta * 1.6)
			if (sink < 1.0 or timer < 1.2) and step_t <= 0.0 and bed:
				step_t = 0.16
				bed.push(Vector3(position.x, tank.floor_y(), position.z) + transform.basis.z * randf_range(-0.4, 0.4), L * 0.22, 0.05, Vector3.ZERO, 0.5)
				bed.cloud(Vector3(position.x, tank.floor_y() + 0.004, position.z), 0.8)
			quiver = 1.0 if sink < 1.0 else 0.0
			if timer <= 0.0:
				_pick_action()
			return [spd * 0.1, false]
		"graze":
			var d := position.distance_to(target)
			if sift_step == 0:
				if crawler:
					d = Vector2(target.x - position.x, target.z - position.z).length()
					target.y = tank.floor_y() + L * (0.65 if d < L else 0.05)
				if d < 0.02 or timer <= 0.0:
					if d < 0.03:
						sift_step = 1
						sift_fwd = Vector3.UP.rotated(look_up, randf_range(-0.9, 0.9))
					else:
						_pick_action()
				return [spd, d < L]
			# stuck on: a slow slide, stopping to rasp, now and then a turn
			_rasp()
			if step_t <= 0.0:
				step_t = randf_range(0.5, 1.2)
				# on to where there's still some green
				var ahead := -1.0
				var way := sift_fwd
				for q in [0.0, randf_range(0.2, 0.8), randf_range(-0.8, -0.2), randf_range(-1.6, 1.6)]:
					var dir := sift_fwd.rotated(look_up, q)
					var g: float = tank.algae_left(position + dir * L * 0.95) - absf(q) * 0.06
					if g > ahead:
						ahead = g
						way = dir
				sift_fwd = way
				var nxt: Vector3 = position + sift_fwd * L * randf_range(0.15, 0.5)
				if nxt.y > tank.water_h - L * 0.6 or nxt.y < tank.floor_y() + L * 0.6 or absf(nxt.x) > tank.W * 0.46 or absf(nxt.z) > tank.D * 0.5 \
						or tank.inside_decor(nxt, L * 0.35):
					sift_fwd = -sift_fwd
				else:
					target = nxt
			if timer <= 0.0:
				_pick_action()
			return [0.012 + 0.02 * L, true]
		"air":
			var quick: bool = data.sp == "cory" or data.sp == "clown_loach"
			if sift_step == 0:           # up to the surface
				if position.distance_to(target) < L * 0.45 or timer < 2.0:
					sift_step = 1
					sift_t = 0.0
					sift_left = 1 if quick else randi_range(2, 5)
					sift_fwd = Vector3(vel.x, 0, vel.z).normalized() if Vector2(vel.x, vel.z).length() > 0.01 else Vector3.RIGHT.rotated(Vector3.UP, phase)
					timer = 6.0
					step_t = 0.0
			elif sift_step == 1:         # tips up and holds its lips right at the waterline, then gulps
				look_dir = sift_fwd * 0.72 + Vector3.UP * 0.7
				target = position
				vel = vel.lerp(Vector3.ZERO, minf(1.0, delta * 5.0))
				var bob := 0.0015 * sin(sift_t * 8.0)
				var short: float = tank.water_h + bob + L * 0.006 - _mouth().y
				position.y += clampf(short, -0.2 * delta, (0.3 if quick else 0.09) * delta)
				if short > 0.007 and timer > 3.0:
					sift_t = 0.0                 # not there yet: mouth stays shut
				else:
					if step_t <= 0.0:
						step_t = 0.785
						_air_bubble()
					if sift_t > (0.5 if quick else sift_left * 0.785) or timer <= 0.0:
						sift_step = 2
						target = tank.random_point(sp.zone, L)
						timer = 4.0
				return [0.0, true]
			elif position.distance_to(target) < L or timer <= 0.0:
				_pick_action()
			return [spd * (2.4 if quick else 1.1), false]
		"flare":
			var on := position.distance_to(target) < L * 0.6
			if on:
				look_dir = Vector3(sin(t * 0.8) * 0.5, 0, 1.0)
				quiver = 0.6
			if timer <= 0.0:
				_pick_action()
			return [spd * (0.35 if on else 1.2), false]
		"court":
			if not is_instance_valid(focus) or focus.data.dead or timer <= 0.0:
				_pick_action()
				return [spd, false]
			var fwd: Vector3 = -focus.transform.basis.z.normalized()
			target = tank.clamp_point(focus.position + fwd * (focus.L * 0.5 + L * 0.55), L * 0.5)
			if position.distance_to(target) < L * 0.7:
				look_dir = fwd.cross(Vector3.UP) + fwd * 0.25
				quiver = 1.0
			return [spd * 1.7, false]
		"chase":
			if not is_instance_valid(focus) or focus.data.dead or timer <= 0.0:
				_pick_action()
				return [spd, false]
			target = tank.clamp_point(focus.position, L * 0.5)
			if step_t <= 0.0 and position.distance_to(focus.position) < L * 2.0 + focus.L:
				step_t = 0.5
				focus.shy_away(position)
			return [spd * 1.9, false]
		"flee":
			if timer <= 0.0 or position.distance_to(target) < L * 0.5:
				_pick_action()
			return [spd * 2.2, false]
		"pair":
			if not is_instance_valid(focus) or focus.data.dead or timer <= 0.0 or focus.state in ["go_door", "go_hide", "hiding"]:
				_pick_action()
				return [spd, false]
			var side: Vector3 = focus.transform.basis.x.normalized() * (1.0 if phase > PI else -1.0)
			target = tank.clamp_point(focus.position + side * (L + focus.L) * 0.55 + focus.transform.basis.z.normalized() * L * 0.4, L * 0.5)
			var gap := position.distance_to(target)
			if gap < L * 0.5:
				look_dir = -focus.transform.basis.z.normalized()
			return [spd * clampf(gap / L, 0.4, 1.5), false]
		"pick":        # shrimp and crabs: tiny claws picking at one spot after another
			var on := position.distance_to(target) < L * 0.6
			if on and step_t <= 0.0:
				step_t = randf_range(0.8, 2.2)
				if bed and randf() < 0.5:
					bed.push(Vector3(position.x, tank.floor_y(), position.z) - transform.basis.z.normalized() * L * 0.45, L * 0.12 + 0.003, 0.03, Vector3.ZERO, 0.4)
				if randf() < 0.4:
					target = tank.clamp_point(position + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * L * 1.5, L)
			if on:
				body_root.rotation.x = sin(t * 11.0) * 0.05          # the busy little bob
			if timer <= 0.0:
				body_root.rotation.x = 0.0
				_pick_action()
			return [spd * (0.4 if on else 1.0), false]
		"hover":
			var gap := position.distance_to(target)
			if step_t <= 0.0 and gap < L:
				step_t = randf_range(1.2, 3.5)
				# a flick to a new spot a body's length away
				target = tank.clamp_point(target + Vector3(randf_range(-1, 1), randf_range(-0.6, 0.6), randf_range(-1, 1)) * L * 0.6, L)
			if gap < L and tank.flow_power > 0.0 and tank.flow_at(position).length() > 0.01:
				look_dir = -tank.flow_dir          # nose into the current
			if timer <= 0.0:
				_pick_action()
			return [spd * clampf(gap / L, 0.15, 1.0), false]
		"patrol":
			if position.distance_to(target) < L * 0.8:
				lap = -lap
				target = _lap_point()
			if timer <= 0.0:
				_pick_action()
			return [spd * 1.1, false]
	return [spd, false]

## Mouthful after mouthful: tip down, scoop, back off a little and chew, blow the grit out, a bit further on.
func _do_sift(delta: float, spd: float) -> Array:
	var cfg: Array = habit.sift
	var tilt := 0.75
	var down := (sift_fwd * cos(tilt) + Vector3.DOWN * sin(tilt)).normalized()
	var ground := Vector3(target.x, target.y, target.z)
	match sift_step:
		0:         # swim over, then tip down so the mouth meets the gravel
			var spot := bite_pt if sift_t > 0.0 and bite_out == Vector3.ONE else target
			if bite_out != Vector3.ONE:
				bite_pt = target
				bite_out = Vector3.ONE
				spot = bite_pt
			target = tank.clamp_point(spot - down * L * 0.46, L * 0.3)
			var d := position.distance_to(target)
			if d < L * 1.2:
				look_dir = down
			if d < 0.006 + L * 0.04 and (-transform.basis.z.normalized()).dot(down) > 0.93:
				sift_step = 1
				sift_t = 0.0
				if tank.bed:
					var n: int = clampi(int(cfg[0] * (3 if tank.bed.sandy else 1) * clampf(L / 0.12, 0.6, 1.8)), 1, 40)
					if state == "nibble":
						n = randi() % 2
					if n > 0:
						mouthful = tank.bed.pick(Vector3(bite_pt.x, tank.floor_y(), bite_pt.z), L * 0.12 + 0.006, n, self, Vector3(0, 0, -L * 0.46))
					if state == "sift":
						tank.bed.push(Vector3(bite_pt.x, tank.floor_y(), bite_pt.z), L * 0.15 + 0.004, 0.05, sift_fwd * 0.02, 0.5)
			elif timer <= 0.0:
				_pick_action()
			return [spd * (0.9 if d > L else 0.5), d < L * 0.8]
		1:         # scoop
			look_dir = down + Vector3(0, sin(sift_t * 30.0) * 0.06, 0)
			if sift_t > (0.3 if state == "sift" else 0.12):
				sift_step = 2
				sift_t = 0.0
				peck_t = randf_range(cfg[1], cfg[2])
				target = tank.clamp_point(position - sift_fwd * L * 0.18 + Vector3(0, L * (0.35 if state == "sift" else 0.12), 0), L * 0.4)
			return [spd * 0.3, true]
		2:         # chew: level out, jaws working, a few specks trickling out
			look_dir = sift_fwd + Vector3(0, -0.15 + sin(sift_t * 15.0) * 0.05, 0)
			if state == "sift" and step_t <= 0.0 and mouthful.size() > 3 and tank.bed:
				step_t = 0.35
				tank.bed.spit([mouthful.pop_back()], _mouth(), sift_fwd * 0.03)
			if sift_t > peck_t:
				sift_step = 3
				sift_t = 0.0
				if not mouthful.is_empty() and tank.bed:
					tank.bed.spit(mouthful, _mouth(), (sift_fwd + Vector3(0, -0.1, 0)) * 0.16)
					if mouthful.size() > 2:
						tank.bed.cloud(_mouth(), 1.0)
				mouthful = []
			return [spd * 0.4, true]
		_:         # drift back from the blast, then on to the next patch
			look_dir = sift_fwd
			target = tank.clamp_point(position - sift_fwd * L * 0.15, L * 0.4)
			if sift_t > (0.45 if state == "sift" else 0.05):
				sift_left -= 1
				if sift_left <= 0:
					_pick_action()
				else:
					var turn := sift_fwd.rotated(Vector3.UP, randf_range(-0.9, 0.9))
					var spot: Vector3 = bite_pt + turn * L * randf_range(0.3, 0.9)
					var cl: Vector3 = tank.clamp_point(spot, L * 0.8)
					if Vector2(cl.x - spot.x, cl.z - spot.z).length() > L * 0.2:
						turn = -turn
						cl = tank.clamp_point(bite_pt + turn * L * 0.5, L * 0.8)
					cl.y = tank.floor_y()
					if not _tip_fits(cl, turn):
						_pick_action()
						return [spd, false]
					sift_fwd = turn
					bite_pt = cl
					sift_step = 0
					sift_t = 0.0
					timer = 5.0
			return [spd * 0.4, false]

## Someone came at it: a quick dart away.
func shy_away(from: Vector3) -> void:
	if data.dead or data.sick or crawler or sp.shape == "jelly" or state in ["go_door", "go_hide", "hiding", "leave_hide", "eat", "chew", "beg", "spew", "graze", "bury", "flee", "mate", "guard"] or mouth_full() and not visible:
		return
	_drop_mouthful()
	look_up = Vector3.UP
	state = "flee"
	focus = null
	timer = 0.9
	target = tank.clamp_point(position + ((position - from) * Vector3(1, 0.4, 1)).normalized() * L * 3.0, L)
	if nature("leaf") > 0.0 or nature("weave") > 0.0:       # those that live among plants make for the leaves, if there are any on the way
		var cover: Vector3 = tank.cover_from(position, from, L)
		if cover != Vector3.INF:
			target = cover
			timer = 1.8

## Something big is in the water (siphon_fear.gd): off to a safer place, or along behind it. Keeps an eye on it from there.
var wary_of := Vector3.ZERO
var wary_pace := 1.0
var wary_nosy := false
func be_wary(to: Vector3, how_fast: float, secs: float, what: Vector3, nosy := false) -> void:
	visible = true
	var before := state
	if before != "wary":
		if focus != null and is_instance_valid(focus) and focus.has_meta("taken") and focus.get_meta("taken") == self:
			focus.remove_meta("taken")
		focus = null
		bite_out = Vector3.ZERO
		look_up = Vector3.UP
		body_root.rotation.x = 0.0
		_drop_mouthful()
	state = "wary"
	target = to
	timer = secs
	wary_of = what
	wary_pace = how_fast
	wary_nosy = nosy
	if how_fast > 3.0:              # the C-start: a snap of the body, and it is gone
		var go := (to - position).normalized()
		curl = 1.0 if transform.basis.x.dot(go) > 0.0 else -1.0
		vel = go * maxf(speed * 2.6, 0.32)

## Straight into its cave.
func bolt_home(hp: Dictionary) -> void:
	be_wary(hp.door, 3.4, 0.1, wary_of)
	_start_hide(hp, 10.0)

## Takes the bite. True if that was one too many and it has to spit.
func _swallow() -> bool:
	tank.eat_food(focus, self)
	focus = null
	bites += 1
	cheeks += 1.0
	# already full and still stuffing itself: it can't hold it all
	if data.hunger < 14.0 and tank.debris and cheeks > 1.5 and randf() < 0.55 and not crawler and sp.shape != "ray":
		state = "spew"
		timer = 1.5
		sift_t = 0.0
		sift_step = 0
		target = position
		return true
	return false

## Lines its mouth up with a flake, opens wide so the flake is sucked in, then snaps shut. True while it's
## making small exact moves. Floating flakes are sipped off the surface with the nose tipped up.
func _reach_for_food(delta: float) -> bool:
	var food: Vector3 = focus.position
	var m := _mouth()
	var gap := m.distance_to(food)
	var off := food - position
	var flat := Vector2(off.x, off.z).length()
	var ahead := Vector3(off.x, 0, off.z).normalized() if flat > L * 0.12 else Vector3(-transform.basis.z.x, 0, -transform.basis.z.z).normalized()
	var on_top: bool = food.y > tank.water_h - 0.02
	var on_floor: bool = food.y < tank.floor_y() + 0.012 or focus.get_meta("landed", false)
	var tilt := 0.75 if on_top else (-0.7 if on_floor else clampf(off.y / maxf(flat, L * 0.4), -0.6, 0.6))
	if off.length() > L * 1.5:
		target = tank.clamp_point(food - ahead * L * 0.5, L * 0.5)
		if timer <= 0.0:
			_pick_action()
		return false
	look_dir = (ahead + Vector3.UP * tilt).normalized()
	target = position + (food - m)              # exactly far enough to bring the lips to the flake
	target.y = clampf(target.y, tank.floor_y() + minf(_bh * 0.4, L * 0.2), tank.water_h - L * 0.05)
	if sift_step == 0:
		if gap < L * 0.16 + 0.007:
			sift_step = 1
			sift_t = 0.0
			focus.set_meta("taken", self)
			if on_top:
				_surface_ring()
		elif timer < 3.0 and position.distance_to(tank.clamp_point(food, L)) < L * 0.6 + 0.012:
			sift_step = 1                       # squeezed in a corner: a good suck will do it
			sift_t = 0.0
			focus.set_meta("taken", self)
	else:                                      # in it goes
		focus.position = food.lerp(m, minf(1.0, delta * 16.0))
		focus.set_meta("float", 0.0)
		if sift_t > 0.09 and (gap < 0.004 or sift_t > 0.24):
			if not _swallow():
				state = "chew"
				sift_t = 0.0
				timer = randf_range(0.5, 1.0)       # backs down out of the way while it chews: somebody else's turn
				target = tank.clamp_point(position - Vector3(0, L * 0.6, 0) - ahead * L * 0.5, L)
			return false
	if timer <= 0.0:
		_pick_action()
	return true

func _air_bubble() -> void:
	if tank.cam_d > 4.0:
		return
	var b := Mk.sphere(tank.water_root, 0.0025, Mk.clear_mat(Color(0.95, 1, 1, 0.5)), _mouth(), Vector3.ONE, 6)
	var tw := b.create_tween()
	tw.tween_property(b, "position:y", tank.water_h - 0.002, 0.5)
	tw.tween_callback(b.queue_free)
	_surface_ring()

func _surface_ring() -> void:
	if tank.splash(_mouth(), clampf(L * 0.14, 0.013, 0.04), clampf(L * 1.1, 0.05, 0.16)):
		return
	if _ring_mesh == null:
		_ring_mesh = TorusMesh.new()
		_ring_mesh.inner_radius = 0.9
		_ring_mesh.outer_radius = 1.0
		_ring_mesh.rings = 24
		_ring_mesh.ring_segments = 4
	var ring := MeshInstance3D.new()
	ring.mesh = _ring_mesh
	var rm := StandardMaterial3D.new()
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.albedo_color = Color(0.9, 1, 1, 0.35)
	ring.material_override = rm
	ring.position = Vector3(_mouth().x, tank.water_h + 0.001, _mouth().z)
	ring.scale = Vector3(0.004, 0.002, 0.004)
	tank.water_root.add_child(ring)
	var tr := ring.create_tween().set_parallel()
	tr.tween_property(ring, "scale", Vector3(0.035, 0.002, 0.035), 0.9)
	tr.tween_property(rm, "albedo_color:a", 0.0, 0.9)
	tr.chain().tween_callback(ring.queue_free)

static var _ring_mesh: TorusMesh

func _pick_action() -> void:
	# a fish inside a decoration swims out through the doorway first
	visible = true
	if state in ["go_hide", "hiding"] and hide_node != null and is_instance_valid(hide_node) and not data.dead:
		state = "leave_hide"
		target = hide_door
		leave_via_middle = state_was_inside_roomy()
		timer = 6.0
		return
	hide_node = null
	mate = null
	date = {}
	curl = 0.0
	roll = 0.0
	mate_o = -1.0
	if focus != null and is_instance_valid(focus) and focus.has_meta("taken") and focus.get_meta("taken") == self:
		focus.remove_meta("taken")         # interrupted mid-bite: somebody else can have it
	focus = null
	bite_out = Vector3.ZERO
	look_up = Vector3.UP
	quiver = 0.0
	_drop_mouthful()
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
	if tank.feeding and _beg():
		return
	if tank.broods.wants(self):              # minding its young, or being minded
		state = "brood" if Game.is_fry(data) else "guard"
		timer = randf_range(4.0, 8.0)
		return
	if data.has("gravid") and data.sp in BroodCare.MOUTH:      # a mouthful of eggs: keeps out of the way
		var hole = tank.get_hide_point(L, crawler) if randf() < 0.6 else null
		if hole != null:
			_start_hide(hole, 14.0)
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
			biting = false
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
	var sh: Shoal = tank.shoal(data.sp) if sp.school and not crawler else null
	if sh != null and sh.schooling and not data.sick:
		state = "school"
		timer = 4.0
		return
	if _habit():
		return
	if _by_nature():
		return
	state = "wander"
	if sh != null:
		var c: Vector3 = sh.company(self) if randf() < 0.85 else Vector3.INF       # now and then one goes its own way, and others follow
		if c != Vector3.INF:
			target = c
			timer = randf_range(1.0, 2.6)
			return
	target = tank.random_point(sp.zone if not crawler else "bottom", L)
	if nature("flow") < 0.0 and not crawler and tank.flow_power > 0.0:
		var least: float = tank.flow_at(target).length()        # out of the draught
		for k in range(4):
			if least < tank.flow_power * 0.12:
				break
			var q: Vector3 = tank.random_point(sp.zone, L)
			var fl: float = tank.flow_at(q).length()
			if fl < least:
				least = fl
				target = q

func nature(what: String) -> float:
	return FishNature.of(data.sp, what)

## Current, plants and caves, as far as its kind cares for them (fish_nature.gd).
func _by_nature() -> bool:
	var r := randf()
	r -= nature("cave") + (0.25 if FishTemper.suffers(data) else 0.0) + (0.12 if Shoal.lonely(tank, data.sp) else 0.0)       # keeps out of the bully's sight
	if r < 0.0:
		var hp = tank.get_hide_point(L, crawler)
		if hp != null:
			_start_hide(hp, 10.0)
			return true
		return false
	r -= maxf(nature("flow"), 0.0)
	if r < 0.0:
		if crawler or tank.flow_power <= 0.0:
			return false
		state = "current"
		timer = randf_range(5.0, 10.0)
		return true
	r -= nature("weave")
	if r < 0.0:
		return _start_thread()
	r -= nature("leaf")
	if r < 0.0:
		var spot: Vector3 = tank.leafy_spot(position, L)
		if spot == Vector3.INF or not _start_habit("rest" if sp.zone == "bottom" and habit.has("do") and sp.shape == "cory" else "hover"):
			return false
		if state == "hover":
			target = spot
		return true
	for what in ["eat", "pick", "coral"]:
		r -= nature(what)
		if r < 0.0:
			var pl = tank.get_random_plant(what == "coral")
			if pl == null:
				return false
			focus = pl
			biting = what == "eat"
			state = "go_plant"
			target = tank.plant_touch_point(pl, L, crawler)
			timer = 10.0
			return true
	return false

## In between the leaves of a tall plant and out on the other side, often straight on into the next one.
func _start_thread(first := true) -> bool:
	if crawler or L > 0.17 or sp.shape in ["ray", "shark", "jelly"]:
		return false
	var best = null
	var bs := 0.9                     # not right across the tank
	for pl in tank.plant_nodes:
		if is_instance_valid(pl) and pl != focus and not pl.is_queued_for_deletion() and float(pl.get_meta("h", 0.1)) > maxf(0.09, L * 1.4) and String(pl.get_meta("motion", "")) in ["ribbon", "stem", "sword", "fern"]:
			var sc: float = pl.position.distance_to(position) * randf_range(0.6, 1.4)
			if sc < bs:
				bs = sc
				best = pl
	if best == null:
		return false
	var h: float = best.get_meta("h", 0.1)
	var y: float = best.position.y + h * randf_range(0.35, 0.75)
	var across := Vector3(best.position.x - position.x, 0, best.position.z - position.z)
	across = across.normalized() if across.length() > 0.01 else Vector3.RIGHT
	var out: Vector3 = tank.clamp_point(Vector3(best.position.x, y, best.position.z) + across * (0.05 + h * 0.25 + L), L)
	if tank.inside_decor(out, L * 0.4) or out.distance_to(best.position) < L:
		return false
	focus = best
	target = out
	state = "thread"
	timer = 7.0
	if first:
		legs = randi_range(1, 3)
	return true

## Food just hit the water: dart over after a short reaction time.
func on_food() -> void:
	bites = 0
	_waited = maxf(_waited, tank.fish_step)      # react right away, watched or not
	if sp.shape == "jelly":
		glow_flash = 1.0       # disturbed jellies flash
	if not data.dead:
		food_alert = (randf_range(0.15, 1.2) + FishNature.caution(data.sp) * randf_range(0.3, 1.6)) * (2.0 if data.sick else 1.0) + (randf_range(1.0, 2.5) if FishTemper.suffers(data) else 0.0)    # the underdog waits for the others [S]

## Feeding time: the tub is over the water. Hungry fish race up under it, jostle and gulp at the surface and
## follow it around; bottom dwellers dash about below; sharks circle. Full, sick or hiding ones stay out of it.
func _beg() -> bool:
	if mouth_full() or crawler or sp.shape in ["jelly", "ray"] or data.sick or data.dead or float(data.hunger) < 8.0:
		return false
	state = "beg"
	beg_low = sp.zone == "bottom" and (sp.shape != "cory" or randf() < 0.75)
	beg_mid = not beg_low and FishNature.table(data.sp) == "mid" and float(data.hunger) < 60.0
	beg_a = randf() * TAU
	timer = randf_range(3.0, 6.0)
	sift_t = 0.0
	step_t = randf() * 0.4
	return true

var beg_low := false
var beg_mid := false     # waits in open water for what comes down
var beg_a := 0.0
var beg_turn := 0.0      # how much longer it keeps its place at the surface
var beg_rest := 0.0      # just had a go: lets the others in first

func _do_beg(delta: float, spd: float) -> Array:
	sift_t += delta
	step_t -= delta
	beg_rest -= delta
	if not tank.feeding or timer <= 0.0 or float(data.hunger) < 4.0:
		_pick_action()                 # looks for food first, else shoves in somewhere else
		return [spd, false]
	var keen := clampf(float(data.hunger) / 60.0, 0.45, 1.0)
	var c: Vector3 = tank.feed_middle(L)
	if beg_low or not has_mouth():
		var room: float = 0.05 + L * 0.8
		var y: float = tank.floor_y() + L * 0.3 if beg_low else tank.water_h - L * 0.35
		beg_a += delta * (2.6 if beg_low else 1.1) * keen
		target = tank.clamp_point(Vector3(c.x + cos(beg_a) * room, y, c.z + sin(beg_a) * room * 0.6), L * 0.6)
		return [spd * (1.5 + keen), false]
	if beg_mid:
		sift_t = 0.0
		var o2: int = tank.fish_nodes.find(self)
		var a2 := o2 * 2.4 + t * 0.35 * keen
		var r2: float = 0.06 + L * 1.2 + 0.02 * (o2 % 4)
		target = tank.clamp_point(Vector3(c.x + cos(a2) * r2 * 1.4, tank.water_h * (0.62 - 0.05 * (o2 % 4)), c.z + sin(a2) * r2 * 0.8), L * 0.6)
		return [spd * (1.0 + 0.4 * keen), false]
	var place: int = tank.front_place(self)
	if place < 0:
		# no room up there: circle just below and outside the others, watching for a gap
		sift_t = 0.0
		var order: int = tank.fish_nodes.find(self)
		var a := order * 2.4 + t * 0.45 * keen
		var r: float = 0.07 + L * 1.1 + 0.02 * (order % 3)
		target = tank.clamp_point(Vector3(c.x + cos(a) * r * 1.3, tank.water_h - 0.05 - L * 0.7 - 0.035 * (order % 4), c.z + sin(a) * r * 0.8), L * 0.6)
		return [spd * (1.0 + 0.5 * keen), false]
	# its turn: a spot of its own on the ring, nose in towards the food
	var out := Vector3(cos(place * TAU / 5.0 + 0.6), 0, sin(place * TAU / 5.0 + 0.6))
	var spot: Vector3 = c + out * maxf(0.016, tank.front_width() * 0.9)
	var m := _mouth()
	var to := Vector3(spot.x - m.x, 0, spot.z - m.z)
	var short: float = tank.water_h + L * 0.006 + 0.002 * sin(t * 9.0 + phase) - m.y
	if to.length() > L * 0.8 + 0.03 or short > L * 0.6 + 0.02:
		sift_t = 0.0
		target = tank.clamp_point(Vector3(spot.x, tank.water_h - L * 0.4, spot.z) + out * L * 0.5, L * 0.6)
		return [spd * (1.9 + 0.9 * keen), false]              # the rush to the top
	# nose up, tail beating, lips smacking at the waterline
	look_dir = (-out).rotated(Vector3.UP, sin(t * 5.0 + phase * 3.0) * 0.18 * keen) * 0.72 + Vector3.UP * 0.7
	vel = vel.lerp(to * 3.0, minf(1.0, delta * 5.0))
	target = position + to
	position.y += clampf(short, -0.2 * delta, 0.16 * delta)
	if short < 0.008:
		beg_turn -= delta
		if beg_turn <= 0.0:
			tank.leave_front(self)          # had its go: makes room for the next one
			beg_rest = randf_range(1.0, 2.2)
		if step_t <= 0.0:
			step_t = randf_range(0.45, 0.9) / keen
			_surface_ring()
			if randf() < 0.3:
				_air_bubble()
	else:
		sift_t = 0.0
	return [spd * 0.5, false]

## Pick a food bit to chase. Surface and midwater fish go for falling flakes, bottom dwellers
## (corys, plecos, loaches, shrimp, snails) clean up what has landed on the gravel.
## Carrying eggs in the mouth, or being carried in one.
func mouth_full() -> bool:
	return data.has("gravid") and data.sp in BroodCare.MOUTH or state == "brood" and not visible

func _go_for_food() -> bool:
	if tank.food_bits.is_empty() or mouth_full():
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
	var mid: bool = not bottom and FishNature.table(data.sp) == "mid"
	var starving: bool = float(data.hunger) > 60.0
	for b in tank.food_bits:
		if not is_instance_valid(b):
			continue
		if b.has_meta("taken") and is_instance_valid(b.get_meta("taken")):
			continue
		var landed: bool = b.get_meta("landed", false)
		if bottom and not landed and (crawler or float(data.hunger) < 60.0):
			continue   # bottom dwellers wait for food to reach the gravel
		var d: float = position.distance_to(b.position) + randf() * 0.05
		if bottom != landed:
			d += 0.25 if bottom else 0.12   # prefer their own layer, but anyone will take an easy bite
		if mid and not landed and not starving and b.position.y > tank.water_h - 0.012:
			d += 0.45                       # not at the surface if it can help it: something will drift down
		if b.has_meta("want"):              # somebody is already on its way to that one: better take another
			var other = b.get_meta("want")
			if is_instance_valid(other) and other != self and other.focus == b:
				d += 0.3
		if d < best_d:
			best_d = d
			best = b
	if best == null:
		return false
	focus = best
	best.set_meta("want", self)
	state = "eat"
	timer = 6.0
	sift_step = 0
	sift_t = 0.0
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
			if state in ["chew", "spew"]:
				food_alert = 0.3                  # mouth full: finish that first
			elif state in ["go_hide", "hiding", "leave_hide"]:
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
	cheeks = maxf(0.0, cheeks - delta * 0.12)
	poop_t -= delta
	if poop_t <= 0.0:
		poop_t = randf_range(45.0, 120.0) * (0.6 if data.hunger < 35.0 else 1.3)      # well-fed fish go more often
		if tank.debris and tank.cam_d < 4.0 and not Game.is_fry(data):
			tank.debris.poop(self)
	var spd := speed * (0.35 if data.sick else 1.0) * clampf(data.health / 60.0, 0.4, 1.0)
	if Game.is_fry(data):
		spd *= 0.75
	var flow: Vector3 = tank.flow_at(position)
	var riding := false
	var direct := false
	look_dir = Vector3.ZERO
	spd *= pace
	quiver = 0.0
	match state:
		"sift", "nibble", "root", "rest", "bury", "graze", "air", "flare", "court", "chase", "flee", "pick", "pair", "hover", "patrol":
			var hr := _do_habit(delta, spd)
			spd = hr[0]
			direct = hr[1]
		"guard", "brood":
			mate_o = -1.0
			var bm: Array = tank.broods.step(self, delta, spd)
			if bm.is_empty() or timer <= 0.0 and visible:
				_pick_action()
			else:
				spd = bm[0]
				direct = bm[1]
		"mate":
			step_t -= delta
			if mate == null or date.is_empty():
				_pick_action()
			else:
				var mv: Array = mate.step(self, delta, spd)
				spd = mv[0]
				direct = mv[1]
		"current":
			# hold just downstream of the outflow, nose into the current
			var hold: Vector3 = tank.clamp_point(tank.flow_src + tank.flow_dir * (0.05 + L) +
				Vector3(sin(phase) * 0.04, cos(phase * 1.7) * 0.02, 0), L)
			target = hold
			spd *= 1.4
			if timer <= 0.0:
				_pick_action()
		"school":
			var sh: Shoal = tank.shoal(data.sp)
			sh.step(delta)
			if not sh.schooling:
				_pick_action()
			else:
				timer = 4.0
				target = tank.clamp_point(sh.place(self), L)
				var off := target - position
				var lag := off.dot(sh.way)
				var gap := off.length()
				# keeps pace; the stragglers hurry, those too far in front let themselves fall back
				spd *= clampf(1.0 + lag / (L * 3.0), 0.55, 1.0 + minf(gap / (L * 5.0), 0.9))
				look_dir = (sh.way + off.normalized() * clampf(gap / (L * 6.0), 0.0, 0.9)).normalized()
				target += sh.way * L * 1.4
		"wander", "sick":
			if sp.school and not crawler and not data.sick:
				var sh2: Shoal = tank.shoal(data.sp)
				sh2.step(delta)
				if sh2.schooling:
					_pick_action()
				else:
					spd *= 1.0 - 0.6 * sh2.brake(self)
			if position.distance_to(target) < L * 0.5 or timer <= 0.0:
				_pick_action()
		"spew":        # cheeks bulging, chews a moment, then out it all comes
			sift_t += delta
			target = position
			look_dir = Vector3(-transform.basis.z.x, -0.1, -transform.basis.z.z).normalized()
			spd *= 0.2
			if sift_step == 0 and sift_t > 0.7:
				sift_step = 1
				cheeks = 0.0
				if tank.debris:
					tank.debris.spew(_mouth(), look_dir, L)
			if timer <= 0.0:
				_pick_action()
		"eat":
			if focus == null or not is_instance_valid(focus):
				_pick_action()
			else:
				sift_t += delta
				if mouth_node == null or tank.cam_d > 3.5 or sp.shape == "ray":      # nobody's watching closely
					target = tank.clamp_point(focus.position, L)
					spd *= 1.8
					if position.distance_to(target) < L * 0.6 + 0.012:
						if _swallow():
							return
						_pick_action()
					elif timer <= 0.0:
						_pick_action()
				elif focus.get_meta("taken", self) != self:
					_pick_action()             # somebody else got there first
				else:
					direct = _reach_for_food(delta)
					spd *= 1.8 if not direct else 0.8
					if state != "eat":
						return
		"beg":
			var done := _do_beg(delta, spd)
			spd = done[0]
		"chew":
			sift_t += delta
			spd *= 0.6
			if timer <= 0.0:
				_pick_action()               # usually straight on to the next bite while food lasts
		"wary":
			spd *= wary_pace
			wary_pace = move_toward(wary_pace, minf(wary_pace, 1.2), delta * 3.2)       # a burst, then it glides
			curl = move_toward(curl, 0.0, delta * 6.0)
			var there := position.distance_to(target)
			if there < L * 0.8 + 0.01:
				spd *= 0.5
				var eye := Vector3(wary_of.x - position.x, 0, wary_of.z - position.z)
				if eye.length() > 0.01:
					look_dir = eye.normalized()
					if wary_nosy:
						look_dir += Vector3(0, -0.45 + 0.14 * sin(t * 8.0 + phase), 0)      # nosing about in what it stirs up
			if timer <= 0.0:
				curl = 0.0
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
				state = "peck" if randf() < 0.6 or not Game.is_fry(data) else "play"
				timer = randf_range(3.0, 6.0)
				if state == "peck" and not crawler:
					pecks_left = randi_range(2, 5)
					_new_bite_spot()
			elif timer <= 0.0:
				_pick_action()
		"thread":
			if focus == null or not is_instance_valid(focus) or timer <= 0.0:
				_pick_action()
			elif position.distance_to(target) < L * 0.6:
				legs -= 1
				if legs <= 0 or not _start_thread(false):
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
	if in_leaves > 0.0 and not direct and not state in ["flee", "wary", "eat"]:
		spd *= 1.0 - 0.35 * in_leaves          # threading through leaves is slow going
	if crawler and state != "graze" and not (state == "mate" and target.y > tank.floor_y() + L * 0.3):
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
	# up close to the glass for some things; afterwards they drift back from it instead of snapping away
	var edge := L * 0.3 if state in ["sift", "nibble"] or (state == "mate" and mate != null and mate.up_close(date)) or state == "guard" else (L * 0.08 if state == "brood" else L * 0.5)
	_edge = edge if _edge < 0.0 else minf(edge, _edge + L * 0.35 * delta)
	position += vel * delta
	# the current pushes the fish: small and weak swimmers more, bottom crawlers hardly at all
	if state not in ["hiding", "go_hide"] and not direct:
		var drift := clampf(0.05 / L, 0.3, 1.0)
		if crawler:
			drift = 0.08
		if state == "brood":
			drift = 0.25                  # in the lee of the parent and close to the bottom
		if data.sick:
			drift *= 1.6
		if riding:
			drift *= 2.2
		position += flow * drift * delta
	if state != "bury" and sink > 0.0:
		sink = maxf(0.0, sink - delta * 2.0)
	if state == "graze":
		peel_t = 1.0
	elif peel_t > 0.0:
		peel_t -= delta                    # let go of the glass: ease away from it, no snapping
		var open: Vector3 = tank.clamp_point(position, L * 0.5)
		if open.distance_to(position) < 0.002:
			peel_t = 0.0
		else:
			position = position.move_toward(open, delta * (0.12 + L))
	if state == "graze":
		_was_down = false
	var riding_on: bool = state == "mate" and crawler and not date.is_empty() and date.acts[mini(date.i, date.acts.size() - 1)] == "ride" and date.m == self
	if riding_on:
		peel_t = 0.0
		_was_down = false                 # afterwards it sinks back down, it does not drop
	var cling: bool = state == "graze" or peel_t > 0.0 or riding_on          # on the glass: nearer the pane than a swimming fish gets
	if state != "hiding" and state != "go_hide" and not cling:
		position = tank.clamp_point(position, _edge)
	# swim around decorations, not through them (except into the one we're hiding in, via its door)
	var inside_ok = hide_node if state in ["go_hide", "hiding", "leave_hide"] else null
	if state == "go_door" and state_was_inside_roomy() and position.distance_to(hide_door) < L * 1.5:
		inside_ok = hide_node   # lined up on the doorway: the shell mustn't shove it back off the opening
	if crawler and not cling:
		if position.y > tank.floor_y() + L * 0.5 and not _was_down:
			position.y -= delta * 0.14               # let go of the glass: sinks back to the bottom
			if position.y <= tank.floor_y() + L * 0.5:
				_was_down = true
		else:
			_was_down = true
			position.y = tank.floor_y() + L * 0.02   # stay on the gravel (before the push, so it can't undo it)
	# inside the hollow skull its own shell keeps the neighbours out, so nothing should shove the fish
	# (same on the short way in and out: get_hide_point only offers openings that are clear)
	if not (state in ["go_hide", "hiding", "leave_hide"] and state_was_inside_roomy()):
		position = tank.push_out_of_decor(position, L * 0.3, inside_ok, crawler)
	if inside_ok == null and not cling:
		position = tank.push_out_of_decor(tank.clamp_point(position, _edge), L * 0.3, null, crawler)
	# tall fins stay under the surface too (an angelfish's would go through the lid)
	if state in ["eat", "chew", "beg", "air"]:
		position.y = minf(position.y, _highest())
	elif not crawler and not cling and position.y + L * 1.2 > tank.water_h:
		var roof := _highest()
		if position.y > roof:
			position.y = roof
			target.y = minf(target.y, roof)
	update_look(delta)
	if state in ["eat", "chew", "beg", "air"] or (not crawler and not cling and position.y + L * 1.2 > tank.water_h):      # tilting can lift the fin out again
		position.y = minf(position.y, _highest())
	_update_fold(delta)
	var swim := clampf(vel.length() / maxf(speed, 0.01), 0.15, 1.6)
	if swimmer == null:
		swimmer = FishSwim.new(String(sp.shape), phase)
	var long := L * grow_scale
	swimmer.step(delta, vel.length(), long, -transform.basis.z, curl, quiver * 0.5, maxf(fin_fold * 0.5, 0.6 if state == "graze" else 0.0))
	pose_tail()
	for i in range(wings.size()):
		# stingray wings ripple up and down as it glides
		var side := -1.0 if i == 0 else 1.0
		wings[i].rotation.z = side * sin(swimmer.steps + phase) * (0.12 + 0.12 * swim)
	body_root.position.y = sin(t * 2.0 + phase) * L * 0.03 * (1.0 - sink) * (0.0 if state in ["graze", "mate", "guard", "brood"] else 1.0)
	if sink > 0.0:
		body_root.position.y -= sink * maxf(0.0, position.y - tank.floor_y())
	if sp.shape == "betta" and data.sp == "betta":
		_flare_gills(delta)
	_move_mouth(delta)
	var tilt := 0.0
	if data.sick:
		tilt = 0.5 + sin(t * 1.3) * 0.2
	body_root.rotation.z = lerpf(body_root.rotation.z, tilt + roll, delta * (2.0 if state != "mate" else 4.0))

## Body, tail and fins as the swimmer has them at this moment.
func pose_tail() -> void:
	if tail_pivot and sp.shape == "ray":
		tail_pivot.rotation.y = swimmer.fin * 0.5
	elif tail_pivot and _bw <= 0.0:
		tail_pivot.rotation.y = (swimmer.sway() * sin(swimmer.phase) + swimmer.turn) * 2.5
	elif tail_pivot:
		var wide: float = swimmer.sway() * L
		var turned: float = swimmer.turn * L
		body_mat.set_shader_parameter("swim", Vector4(wide / _bw, swimmer.phase, turned / _bw, swimmer.k))
		if _fins_mat and tank.cam_d < 9.0:
			_fins_mat.set_shader_parameter("swim", Vector4(wide, swimmer.phase, turned, swimmer.k))
		tail_pivot.position.x = swimmer.stalk * L
		# x sideways, z back: turning the pivot by a moves the fin's edge to +x
		tail_pivot.rotation.y = swimmer.slope() + swimmer.fin
		body_root.rotation.y = -wide * 0.35 / L * sin(swimmer.phase + 1.2)          # the head gives a little the other way
		if tank.cam_d < 5.0:                  # the soft edge only shows from close by
			for m in fin_mats:
				m.set_shader_parameter("trail", (swimmer.tip * 0.45 - swimmer.fin * 0.15) * L * 0.35 * swimmer.soft)

## The mouth wipes a clean track through the algae wherever it goes over the glass.
var _ate_at := Vector3.INF
var _rasps := 0.0
func _rasp() -> void:
	var m := position + sift_fwd * L * (0.4 if sucker != null else 0.47)
	if _ate_at != Vector3.INF and m.distance_to(_ate_at) < 0.004:
		return
	var from := m if _ate_at == Vector3.INF or m.distance_to(_ate_at) > L else _ate_at
	_ate_at = m
	tank.eat_algae(from, m, maxf(L * (0.13 if sucker != null else 0.07), 0.006), float(sp.algae))

## Betta's gill covers and dark beard swing out when it flares.
func _flare_gills(delta: float) -> void:
	var on := state == "flare" and quiver > 0.0
	if gills.is_empty():
		if not on:
			return
		for sx in [-1.0, 1.0]:
			var piv := Node3D.new()
			piv.position = Vector3(sx * _half_w(-0.3) * 0.8, 0, -L * 0.3)
			body_root.add_child(piv)
			var g := Mk.sphere(piv, L * 0.1, Mk.mat(Color(sp.c2.r, sp.c2.g, sp.c2.b).darkened(0.45), 0.5), Vector3(0, -L * 0.01, L * 0.06), Vector3(0.14, 0.95, 0.75), 10)
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			gills.append(piv)
	for i in range(2):
		var sx := -1.0 if i == 0 else 1.0
		gills[i].rotation.y = move_toward(gills[i].rotation.y, sx * (1.05 if on else 0.0), delta * 4.0)
		gills[i].visible = absf(gills[i].rotation.y) > 0.05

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
	if state == "mate" and not date.is_empty() and date.acts[mini(date.i, date.acts.size() - 1)] == "wrap":
		want = 0.75 if date.m == self else 0.45      # fins in, or they'd be in each other's way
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
			_grown_face(_bh, _bw)
	var belly := 1.0
	if data.has("gravid"):
		var tot: float = data.get("gest_total", 20.0)
		belly = 1.0 + 0.4 * clampf(1.0 - float(data.gravid) / tot, 0.0, 1.0)
	if data.sp in BroodCare.MOUTH:
		belly = 1.0
		_full_throat(data.has("gravid"))
	body_root.scale.x = belly

## A mother carrying her brood: the floor of the mouth sags into a full pouch. She keeps turning the eggs over.
var pouch := 0.0
func _full_throat(on: bool) -> void:
	if not on and pouch == 0.0:
		return
	pouch = 1.0 if on else 0.0
	body_mat.set_shader_parameter("pouch", pouch * (1.0 + 0.12 * maxf(0.0, sin(t * 2.2)) * float(fmod(t + phase, 7.0) < 3.0)))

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
				tank.wiggle_plant(focus, bite_out, 0.5 + minf(L * 5.0, 1.0) if biting else 0.12)      # the leaf comes along with the mouth, then springs back
		"bite":
			target = touch
			_peck_speed = maxf(speed, 0.08)
			# a little tug on the leaf while biting
			look_dir = -bite_out + (Vector3(0, sin(peck_t * 40.0) * 0.08, 0) if biting else Vector3.ZERO)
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
	if state == "graze" and sift_step == 1:
		var gb := Basis.looking_at(sift_fwd, look_up)
		transform.basis = Basis(Quaternion(transform.basis.orthonormalized()).slerp(Quaternion(gb), clampf(delta * 5.0, 0, 1))).scaled(Vector3.ONE * grow_scale)
		return
	if d.length() < 0.004:
		return
	if look_dir == Vector3.ZERO:
		d.y *= 0.5
	if crawler:
		d.y = 0
	# no swimming straight up or down: fish tip at most ~40 degrees, flat rays only ~15
	var h := Vector2(d.x, d.z).length()
	if h < 0.0005:
		return
	var slope := 0.27 if sp.shape == "ray" else (1.0 if state in ["sift", "nibble", "air", "eat", "beg", "mate", "guard", "brood"] else 0.84)
	d.y = clampf(d.y, -h * slope, h * slope)
	if d.length() < 0.001:
		return
	var b := Basis.looking_at(d.normalized(), Vector3.UP)
	var turn := 9.0 if look_dir != Vector3.ZERO else 5.0
	var now := Quaternion(transform.basis.orthonormalized())
	var part := delta * turn
	ease_t = maxf(0.0, ease_t - delta)
	if state == "mate" or (ease_t > 0.0 and not state in ["flee", "wary"]):              # courting is graceful: no whipping round
		part = minf(part, delta * (9.0 if vel.length() > speed * 1.6 else 4.5) / maxf(now.angle_to(Quaternion(b)), 0.01))
	var q := now.slerp(Quaternion(b), clampf(part, 0, 1))
	transform.basis = Basis(q).scaled(Vector3.ONE * grow_scale)   # keep fry small while turning

func _process_dead(delta: float) -> void:
	_drop_mouthful()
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

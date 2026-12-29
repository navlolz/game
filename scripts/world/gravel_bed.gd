class_name GravelBed
extends Node3D
## The loose top of a tank's gravel or sand. Every stone is its own body: shoved, sucked up, carried in a
## fish's mouth and spat out again, it falls through the water, rolls downhill and comes to rest. Where stones
## leave, a hollow is left behind; where they land, a mound grows (the height map also bends the bed below).
## Only stones that are moving cost anything. Lives in the tank's water_root, positions are in that space.

## How each material behaves in water:
## [density (water = 1), real grain in metres, the two shape numbers of Ferguson & Church's falling-speed formula
## (18/1 natural grains, 24/1.2 angular ones), steepest slope it stands at, bounce, how long its dust hangs (s)]
const STUFF := {
	"stone": [2.65, 0.0, 18.0, 1.0, 0.65, 0.22, 1.3],             # 33 degrees: rounded gravel
	"coated": [2.6, 0.0, 18.0, 0.8, 0.6, 0.28, 0.9],              # smooth paint: rolls a bit easier
	"coral": [2.1, 0.0, 24.0, 1.2, 0.86, 0.1, 2.0],               # hollow broken skeleton: light, and it hooks together
	"soil": [1.55, 0.0, 18.0, 0.8, 0.7, 0.03, 4.5],               # baked mud full of pores: sinks slowly, never bounces
	"live_sand": [2.75, 0.0009, 18.0, 1.0, 0.6, 0.0, 2.6],
	"aragonite": [2.85, 0.0005, 18.0, 0.8, 0.56, 0.0, 3.6],       # tiny round grains: finest, and clouds the longest
}
var stuff := "stone"
var weight := 5.0                 # m/s2 downwards once the water has carried its share
var drag := 30.0                  # what slows it, growing with the square of the speed
var repose := 0.6
var bounce := 0.22
var fall_speed := 0.4             # how fast it sinks in the end

static var _rock_tex: ImageTexture
## The scanned stone, with smaller versions for looking from further away.
static func _rock() -> Texture2D:
	if _rock_tex == null:
		var im := ROCK.get_image()
		if im == null:                      # no picture data without a screen (tests)
			return ROCK
		if im.is_compressed():
			im.decompress()
		im.generate_mipmaps()
		_rock_tex = ImageTexture.create_from_image(im)
	return _rock_tex

## Ferguson & Church (2004): falling speed of a grain of size d in water.
static func settling(density: float, d: float, c1: float, c2: float) -> float:
	var rg := (density - 1.0) * 9.81
	return rg * d * d / (c1 * 0.000001 + sqrt(0.75 * c2 * rg * d * d * d))

const ROCK := preload("res://assets/stone_detail.png")
const PEBBLE := preload("res://shaders/pebble.gdshader")
const BIN := 0.025                # look-up cell for "which stones are near here"
const MAX_DIP := 0.022
const MAX_MOVING := 420
const MAX_IN_TUBE := 7            # a siphon lifts the muck; only a few stones tumble in the tube, and they drop back
var HC := 0.016                   # height-map cell
const SHOW_FAR := 2.4             # metres past the tank's width where the stones have shrunk away

var tank
var W := 1.0
var D := 0.5
var top := 0.05
var size := 0.008                 # stone diameter
var sandy := false
var ready_n := 0                  # stones laid out so far (built a few hundred per frame)
var count := 0
var mat: ShaderMaterial
var mm: MultiMesh
var mmi: MultiMeshInstance3D
var pos := PackedVector3Array()
var rad := PackedFloat32Array()
var bas: Array[Basis] = []
var bins: Array[PackedInt32Array] = []
var bw := 1
var bd := 1
var gw := 1
var gd := 1
var heights := PackedFloat32Array()
var hgrid: Array[PackedInt32Array] = []      # stones resting in each height cell
var himg: Image
var htex: ImageTexture
var hdirty := false
var cell_dirty := {}
var moving := {}                  # stone -> [velocity, spin axis * speed, seconds, (up the siphon)]
var carried := {}                 # stone -> [node, local offset, seconds]
var stone_vol := 0.0              # how much one stone raises its height cell
var suck_at := Vector3.ZERO       # the siphon's tube, while it runs
var suck_r := 0.0
var suck_h := 0.1
var puff: CPUParticles3D
var kind := "stone"
var coarse: Mesh                  # the stones from a distance and from close by
var detailed: Mesh
var held := {}                    # fish -> how much sand it has in its mouth (m of height * cells)
var landing := []                 # sand on its way down: [seconds left, spot, amount, radius]
var spray: CPUParticles3D
var _rng := RandomNumberGenerator.new()
var _color: Color
var _nx := 1
var _step := 0.01

# the stones underneath: they never move, but sink and rise with the bed (in the shader). Only drawn up close.
const UNDER_NEAR := 0.75
var under: MultiMesh
var under_i: MultiMeshInstance3D
var under_mat: ShaderMaterial

# stones packed against the front and side glass, seen from the side
var wall: MultiMesh
var wall_i: MultiMeshInstance3D
var wall_n := 0
var wall_home := PackedVector3Array()
var wall_bas: Array[Basis] = []
var wall_cols := {}               # height cell -> wall stones standing in it

func setup(t, sub: String, color: Color, grain: float, is_sand: bool, mixed: float) -> void:
	tank = t
	W = t.W - 0.018
	D = t.D - 0.018
	top = t.floor_y()
	sandy = is_sand
	_color = color
	_rng.seed = hash(sub) + int(W * 1000.0)
	var budget := Sfx.fx(9000 if sandy or sub == "aqua_soil" else 6500)
	if sandy:
		HC = 0.012
	else:
		budget = int(budget * clampf(W * D / 0.52, 1.0, 1.9))      # a big display keeps gravel-sized gravel
	size = 0.0019 if sandy else grain
	# only the very biggest tanks get somewhat bigger stones, so the bed is always covered
	_step = size * (3.0 if sandy else 0.9)
	_step = maxf(_step, sqrt(W * D / float(budget)))
	if not sandy:
		size = _step / 0.9
	_nx = maxi(1, int(W / _step))
	count = _nx * maxi(1, int(D / (_step * 0.87)))
	stone_vol = 0.0 if sandy else 0.52 * pow(size, 3.0) / (HC * HC * 0.6)      # sand moves by volume instead: see _dig
	stuff = sub if sub in STUFF else ("coral" if sub == "crushed_coral" else ("soil" if sub == "aqua_soil" else ("stone" if sub == "gravel_natural" else "coated")))
	var st: Array = STUFF[stuff]
	fall_speed = settling(st[0], st[1] if st[1] > 0.0 else size, st[2], st[3])
	weight = 9.81 * (st[0] - 1.0) / (st[0] + 0.5)       # it also has to shove half its own volume of water along
	drag = weight / (fall_speed * fall_speed)
	repose = st[4]
	bounce = st[5]
	mat = ShaderMaterial.new()
	mat.shader = PEBBLE
	mat.set_shader_parameter("rock", _rock())
	mat.set_shader_parameter("make", ["stone", "coated", "coral", "soil"].find(stuff) if not sandy else 4)
	mat.set_shader_parameter("sandy", 1.0 if sandy else 0.0)
	mat.set_shader_parameter("gloss", {"gravel_black": 0.6, "gravel_pink": 0.6, "gravel_blue": 0.6, "gravel_white": 0.4}.get(sub, 0.0))
	kind = "coral" if sub == "crushed_coral" else ("soil" if sub == "aqua_soil" else ("sand" if sandy else "stone"))
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 4 if sandy else 7
	sm.rings = 1 if sandy else 3
	sm.material = mat
	coarse = sm
	if not sandy:
		detailed = sm.duplicate()
		detailed.radial_segments = 10 if Sfx.gfx.get("effects", 1.0) > 0.9 else 8
		detailed.rings = 6 if Sfx.gfx.get("effects", 1.0) > 0.9 else 4
	mm = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = sm
	mm.instance_count = count
	mm.visible_instance_count = 0
	mmi = MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_plan_wall(sm)
	mmi.custom_aabb = AABB(Vector3(-W * 0.5, 0, -D * 0.5), Vector3(W, 0.4, D))
	add_child(mmi)
	under_mat = mat.duplicate()
	under_mat.set_shader_parameter("under", 1.0)
	under_mat.set_shader_parameter("grow", 1.0)
	under_i = MultiMeshInstance3D.new()
	under_i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	under_i.custom_aabb = mmi.custom_aabb
	under_i.visible = false
	add_child(under_i)
	pos.resize(count)
	rad.resize(count)
	bas.resize(count)
	bw = int(W / BIN) + 1
	bd = int(D / BIN) + 1
	bins.resize(bw * bd)
	gw = int(ceil(W / HC)) + 1
	gd = int(ceil(D / HC)) + 1
	heights.resize(gw * gd)
	hgrid.resize(gw * gd)
	# never perfectly level: raked by hand when the tank was set up
	var fn := FastNoiseLite.new()
	fn.seed = _rng.randi()
	fn.frequency = 5.0 if sandy else 7.0
	for c in range(gw * gd):
		@warning_ignore("integer_division")
		var wp := Vector2((c % gw) * HC, (c / gw) * HC)
		heights[c] = fn.get_noise_2dv(wp) * (0.007 if sandy else 0.004)
	hdirty = true
	himg = Image.create(gw, gd, false, Image.FORMAT_RH)
	htex = ImageTexture.create_from_image(himg)
	puff = CPUParticles3D.new()
	puff.emitting = false
	puff.one_shot = true
	puff.explosiveness = 0.9
	puff.amount = 14
	puff.lifetime = st[6]
	puff.local_coords = false
	puff.spread = 60.0
	puff.initial_velocity_min = 0.008
	puff.initial_velocity_max = 0.03
	puff.gravity = Vector3(0, -0.004, 0)
	puff.damping_min = 0.01
	puff.damping_max = 0.02
	var qm := SphereMesh.new()
	qm.radius = 0.004
	qm.height = 0.008
	qm.radial_segments = 6
	qm.rings = 3
	var pm := StandardMaterial3D.new()
	pm.albedo_color = Color(color.r, color.g, color.b, 0.22).lerp(Color(0.5, 0.45, 0.35, 0.22), 0.4)
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	qm.material = pm
	puff.mesh = qm
	var fade := Curve.new()
	fade.add_point(Vector2(0, 0.4))
	fade.add_point(Vector2(0.4, 1.0))
	fade.add_point(Vector2(1, 0.0))
	puff.scale_amount_curve = fade
	add_child(puff)
	if sandy:
		spray = puff.duplicate()
		spray.amount = 90
		spray.lifetime = 0.8
		spray.explosiveness = 0.75
		spray.gravity = Vector3(0, -0.32, 0)
		spray.damping_min = 0.12
		spray.damping_max = 0.2
		spray.scale_amount_curve = null
		spray.spread = 24.0
		spray.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		spray.emission_sphere_radius = 0.004
		var gm := SphereMesh.new()
		gm.radius = 0.0009
		gm.height = 0.0018
		gm.radial_segments = 4
		gm.rings = 1
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = color * 0.7
		gmat.roughness = 0.9
		gm.material = gmat
		spray.mesh = gm
		add_child(spray)
	set_process(true)

## Lay out all the stones now (the siphon needs them straight away).
func finish_building() -> void:
	while ready_n < count:
		_lay(count)
	if _fade < 1.0:
		_fade = 1.0
		set_far(_far)

func _lay(n: int) -> void:
	if ready_n == 0:
		_lay_wall()
	var last := mini(count, ready_n + n)
	var row := _step * 0.87
	for i in range(ready_n, last):
		@warning_ignore("integer_division")
		var iz := i / _nx
		var ix := i % _nx
		# a scoop of gravel is never sorted: a few big ones, plenty of small ones filling the gaps
		var r := size * 0.5 * (_rng.randf_range(0.7, 1.25) if sandy else lerpf(0.72, 1.7, pow(_rng.randf(), 2.4)))
		var loose := _rng.randf() < 0.12
		var p := Vector3((ix + 0.5 + 0.5 * (iz & 1)) * _step - W * 0.5 + _rng.randf_range(-0.55, 0.55) * _step, 0.0,
			(iz + 0.5) * row - D * 0.5 + _rng.randf_range(-0.55, 0.55) * _step)
		p.x = clampf(p.x, -W * 0.5 + r, W * 0.5 - r)
		p.z = clampf(p.z, -D * 0.5 + r, D * 0.5 - r)
		rad[i] = r
		bas[i] = Basis.from_euler(Vector3(_rng.randf_range(-0.35, 0.35), _rng.randf() * TAU, _rng.randf_range(-0.35, 0.35))) \
			* Basis.from_scale(Vector3(r * _rng.randf_range(1.05, 1.4), r * _rng.randf_range(0.6, 0.95), r * _rng.randf_range(0.8, 1.1)))
		if kind == "coral":
			bas[i] = Basis.from_euler(Vector3(_rng.randf_range(-0.4, 0.4), _rng.randf() * TAU, _rng.randf_range(-0.4, 0.4))) \
				* Basis.from_scale(Vector3(r * _rng.randf_range(1.0, 1.9), r * _rng.randf_range(0.5, 0.75), r * _rng.randf_range(0.5, 0.8)))
		elif kind == "soil":
			r = size * 0.5 * _rng.randf_range(0.8, 1.3)
			rad[i] = r
			bas[i] = Basis.from_euler(Vector3(_rng.randf() * TAU, _rng.randf() * TAU, 0)) * Basis.from_scale(Vector3(r * _rng.randf_range(1.0, 1.3), r * 0.88, r * 0.95))
		p.y = ground(p.x, p.z) + r * (0.7 if loose else _rng.randf_range(-0.15, 0.3))
		pos[i] = p
		mm.set_instance_transform(i, Transform3D(bas[i], p))
		mm.set_instance_color(i, _tone())
		bins[_bin(p)].append(i)
		hgrid[_hc(p)].append(i)
	ready_n = last
	mm.visible_instance_count = ready_n

## The packed layer below the loose stones (sand has its grains in the shader), laid the first time somebody looks this closely.
func _lay_under() -> void:
	var um := SphereMesh.new()
	um.radius = 1.0
	um.height = 2.0
	um.radial_segments = 7
	um.rings = 3
	um.material = under_mat
	var rng := RandomNumberGenerator.new()
	rng.seed = count
	var st := size * 0.92
	var row := st * 0.87
	var ux := maxi(1, int(W / st))
	var n := ux * maxi(1, int(D / row))
	under = MultiMesh.new()
	under.transform_format = MultiMesh.TRANSFORM_3D
	under.use_colors = true
	under.use_custom_data = true
	under.mesh = um
	under.instance_count = n
	for i in range(n):
		@warning_ignore("integer_division")
		var iz := i / ux
		var x := clampf(((i % ux) + 0.5 * (iz & 1) + rng.randf_range(0.2, 0.8)) * st - W * 0.5, -W * 0.5 + st * 0.5, W * 0.5 - st * 0.5)
		var z := clampf((iz + rng.randf_range(0.2, 0.8)) * row - D * 0.5, -D * 0.5 + st * 0.5, D * 0.5 - st * 0.5)
		var rr := st * rng.randf_range(0.56, 0.72)
		var sq := rng.randf_range(0.65, 0.85)
		var sc := Vector3(rr, rr * sq, rr * rng.randf_range(0.8, 1.0))
		if kind == "coral":
			sc = Vector3(rr * rng.randf_range(1.3, 1.8), rr * 0.75, rr * rng.randf_range(0.95, 1.2))
		# upright, so the shader can lift it straight up by the height of the bed
		under.set_instance_transform(i, Transform3D(Basis(Vector3.UP, rng.randf() * TAU) * Basis.from_scale(sc),
			Vector3(x, top - sc.y * rng.randf_range(0.35, 0.75), z)))
		under.set_instance_color(i, _tone())
		under.set_instance_custom_data(i, Color(x / W + 0.5, z / D + 0.5, 1.0 / sc.y, 0.0))
	under_mat.set_shader_parameter("hmap", htex)
	under_i.multimesh = under

## A look shared by all the stones.
func look(key: String, v) -> void:
	mat.set_shader_parameter(key, v)
	under_mat.set_shader_parameter(key, v)

func _plan_wall(sm: Mesh) -> void:
	var st := 0.0072 if sandy else size * 0.86
	var hw: float = tank.W * 0.5 - 0.007
	var hd: float = tank.D * 0.5 - 0.007
	var rows := int(ceil(top / (st * 0.82)))
	for face in range(3):
		var len := (hw if face == 0 else hd) * 2.0
		var cols := int(len / st)
		for iy in range(rows):
			for ix in range(cols):
				var r := st * _rng.randf_range(0.5, 0.68) if not sandy else _rng.randf_range(0.0007, 0.0012)
				var u := clampf((ix + 0.5 + 0.5 * (iy & 1)) * len / cols - len * 0.5 + _rng.randf_range(-0.25, 0.25) * st * (2.0 if sandy else 1.0), -len * 0.5 + r, len * 0.5 - r)
				var y := clampf((iy + 0.45) * st * 0.82 + _rng.randf_range(-0.2, 0.2) * st * (2.0 if sandy else 1.0), r * 0.8, top - (0.002 if sandy else 0.0))
				var into := r * _rng.randf_range(0.75, 1.3) if not sandy else r * 0.2
				var p := Vector3(u, y, hd - into) if face == 0 else Vector3((hw - into) * (1.0 if face == 1 else -1.0), y, u)
				wall_home.append(p)
				# lying at all angles, the flat side towards the glass
				var b := Basis.from_euler(Vector3(0, 0, _rng.randf_range(-0.9, 0.9))) * Basis.from_scale(Vector3(r * _rng.randf_range(0.95, 1.2), r * _rng.randf_range(0.72, 0.95), r * 0.72))
				wall_bas.append(b if face == 0 else Basis(Vector3.UP, PI * 0.5) * b)
	wall_n = wall_home.size()
	wall = MultiMesh.new()
	wall.transform_format = MultiMesh.TRANSFORM_3D
	wall.use_colors = true
	wall.mesh = sm
	wall.instance_count = wall_n
	wall_i = MultiMeshInstance3D.new()
	wall_i.multimesh = wall
	wall_i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wall_i)

func _tone() -> Color:
	var c: Color = _color * (_rng.randf_range(0.82, 1.15) if sandy else _rng.randf_range(0.62, 1.2))
	if sandy:
		c = c * Color(1.03, 0.97, 0.87)
	if stuff == "stone":
		# what a river leaves behind: mostly tan and grey, some rust, white quartz and near-black
		var pick := _rng.randf()
		var hue: Color = Color(0.56, 0.44, 0.3)
		if pick > 0.94:
			hue = Color(0.2, 0.18, 0.17)
		elif pick > 0.84:
			hue = Color(0.78, 0.71, 0.6)
		elif pick > 0.74:
			hue = Color(0.47, 0.31, 0.21)
		elif pick > 0.5:
			hue = Color(0.45, 0.41, 0.36)
		c = hue.lerp(_color, 0.15) * _rng.randf_range(0.78, 1.15)
	elif stuff == "soil":
		c = _color * _rng.randf_range(0.8, 1.25)
	elif stuff == "coral":
		c = _color * _rng.randf_range(0.82, 1.12)
	elif not sandy:
		var warm := _rng.randf()
		c = c * (Color(1.1, 0.95, 0.82) if warm < 0.25 else (Color(0.88, 0.95, 1.08) if warm > 0.85 else Color.WHITE))
	c.a = 1.0
	return c

func _lay_wall() -> void:
	for i in range(wall_n):
		var p := wall_home[i]
		wall.set_instance_transform(i, Transform3D(wall_bas[i], p))
		wall.set_instance_color(i, _tone())
		var c := _hc(p)
		if not wall_cols.has(c):
			wall_cols[c] = PackedInt32Array()
		wall_cols[c].append(i)

## The bed sank or rose beside the glass: the stones there settle with it.
func _shift_wall(c: int) -> void:
	for i in wall_cols[c]:
		var p := wall_home[i]
		var k := ground(p.x, p.z) / top
		var turn := (1.0 - k) * (6.0 + float(i % 7)) * p.y / top
		wall.set_instance_transform(i, Transform3D(Basis(Vector3(p.z, 0, -p.x).normalized(), turn) * wall_bas[i], Vector3(p.x, p.y * k, p.z)))

func _bin(p: Vector3) -> int:
	return clampi(int((p.z + D * 0.5) / BIN), 0, bd - 1) * bw + clampi(int((p.x + W * 0.5) / BIN), 0, bw - 1)

func _hc(p: Vector3) -> int:
	return clampi(int((p.z + D * 0.5) / HC), 0, gd - 1) * gw + clampi(int((p.x + W * 0.5) / HC), 0, gw - 1)

## Height of the bed's surface at x, z (smooth between cells).
func ground(x: float, z: float) -> float:
	var fx := clampf((x + W * 0.5) / HC - 0.5, 0.0, gw - 1.001)
	var fz := clampf((z + D * 0.5) / HC - 0.5, 0.0, gd - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	var i := iz * gw + ix
	var j := mini(iz + 1, gd - 1) * gw + ix
	var a := lerpf(heights[i], heights[mini(ix + 1, gw - 1) + iz * gw], fx - ix)
	var b := lerpf(heights[j], heights[j + (1 if ix + 1 < gw else 0)], fx - ix)
	return top + lerpf(a, b, fz - iz)

func near(p: Vector3, r: float) -> PackedInt32Array:
	var out := PackedInt32Array()
	var x0 := clampi(int((p.x - r + W * 0.5) / BIN), 0, bw - 1)
	var x1 := clampi(int((p.x + r + W * 0.5) / BIN), 0, bw - 1)
	var z0 := clampi(int((p.z - r + D * 0.5) / BIN), 0, bd - 1)
	var z1 := clampi(int((p.z + r + D * 0.5) / BIN), 0, bd - 1)
	var r2 := r * r
	for iz in range(z0, z1 + 1):
		for ix in range(x0, x1 + 1):
			for i in bins[iz * bw + ix]:
				var q := pos[i]
				if (q.x - p.x) * (q.x - p.x) + (q.z - p.z) * (q.z - p.z) <= r2:
					out.append(i)
	return out

func _raise(cell: int, dh: float) -> void:
	heights[cell] = clampf(heights[cell] + dh, -MAX_DIP, MAX_DIP)
	hdirty = true
	cell_dirty[cell] = true

## Sand: take away (depth > 0) a bowl of it and return how much that was.
func _scoop(p: Vector3, r: float, depth: float) -> float:
	var sum := 0.0
	var n := int(ceil(r / HC))
	var c := _hc(p)
	@warning_ignore("integer_division")
	var cz := c / gw
	var cx := c % gw
	for iz in range(maxi(0, cz - n), mini(gd - 1, cz + n) + 1):
		for ix in range(maxi(0, cx - n), mini(gw - 1, cx + n) + 1):
			var dx := (ix + 0.5) * HC - W * 0.5 - p.x
			var dz := (iz + 0.5) * HC - D * 0.5 - p.z
			var k := 1.0 - (dx * dx + dz * dz) / (r * r)
			if k > 0.0:
				var i := iz * gw + ix
				var was := heights[i]
				_raise(i, -depth * k)
				sum += was - heights[i]
	return sum

## Sand: lay an amount down around a spot, in a soft heap (or a ring round a hole of radius `hole`).
func _heap(p: Vector3, r: float, amount: float, hole := 0.0) -> void:
	var cells := []
	var tot := 0.0
	var n := int(ceil(r / HC))
	var c := _hc(p)
	@warning_ignore("integer_division")
	var cz := c / gw
	var cx := c % gw
	for iz in range(maxi(0, cz - n), mini(gd - 1, cz + n) + 1):
		for ix in range(maxi(0, cx - n), mini(gw - 1, cx + n) + 1):
			var l := Vector2((ix + 0.5) * HC - W * 0.5 - p.x, (iz + 0.5) * HC - D * 0.5 - p.z).length()
			var k := 1.0 - l / r
			if k > 0.0 and l >= hole:
				cells.append([iz * gw + ix, k])
				tot += k
	if tot <= 0.0:
		_raise(c, amount)
		return
	for e in cells:
		_raise(e[0], amount * e[1] / tot)

## Too steep to stand: sand slides downhill until it lies at its natural slope.
func _slump(delta: float) -> void:
	var limit := HC * repose
	for c in cell_dirty.keys():
		var x: int = c % gw
		for nb in [c - 1 if x > 0 else -1, c + 1 if x < gw - 1 else -1, c - gw, c + gw]:
			if nb < 0 or nb >= heights.size():
				continue
			var d := heights[c] - heights[nb]
			if absf(d) > limit:
				var m := (absf(d) - limit) * minf(0.24, delta * 9.0) * signf(d)
				heights[c] -= m
				heights[nb] += m
				hdirty = true
				if absf(m) > 0.00004:
					_slid[c] = true
					_slid[nb] = true
var _slid := {}

## Gravel piled too steep: the top stone of the heap rolls down to the lower side.
func _tumble() -> void:
	if moving.size() > 90:
		return
	var limit := HC * repose
	for c in cell_dirty:
		if hgrid[c].is_empty():
			continue
		var x: int = c % gw
		for nb in [c - 1 if x > 0 else -1, c + 1 if x < gw - 1 else -1, c - gw, c + gw]:
			if nb < 0 or nb >= heights.size() or heights[c] - heights[nb] <= limit:
				continue
			var top_i: int = hgrid[c][0]
			for i in hgrid[c]:
				if pos[i].y > pos[top_i].y:
					top_i = i
			var dir := Vector3((nb % gw) - x, 0, 0) if absi(nb - c) == 1 else Vector3(0, 0, signi(nb - c))
			_wake(top_i, dir * 0.09 + Vector3(0, 0.04, 0))
			break

func _throw(p: Vector3, dir: Vector3, amount := 1.0) -> void:
	if spray == null or (spray.emitting and amount < 1.0):
		return
	spray.position = p
	spray.direction = dir.normalized() if dir.length() > 0.001 else Vector3.UP
	spray.initial_velocity_min = maxf(0.05, dir.length() * 0.6)
	spray.initial_velocity_max = maxf(0.09, dir.length() * 1.5)
	spray.restart()
	spray.emitting = true

func _wake(i: int, v: Vector3) -> void:
	if moving.has(i):
		moving[i][0] += v
		return
	if moving.size() >= MAX_MOVING or carried.has(i):
		return
	var c := _hc(pos[i])
	hgrid[c].remove_at(hgrid[c].find(i))
	_raise(c, -stone_vol)
	moving[i] = [v, Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), _rng.randf_range(-1, 1)), 0.0]

func _move_to(i: int, p: Vector3) -> void:
	var a := _bin(pos[i])
	var b := _bin(p)
	if a != b:
		bins[a].remove_at(bins[a].find(i))
		bins[b].append(i)
	pos[i] = p

## Shove the stones around a point: outwards, a little up, and along `along`. chance = share that moves.
func push(p: Vector3, r: float, power: float, along := Vector3.ZERO, chance := 1.0) -> int:
	if ready_n < count or p.y > top + r + 0.05:
		return 0
	var n := 0
	if sandy:
		var rr := maxf(r, HC * 1.6)
		var got := _scoop(p, rr, minf(0.006, 0.0008 + power * 0.03) * chance)
		_heap(p + along.limit_length(rr), rr * 1.9, got, rr * 0.9)
		if power > 0.08:
			_throw(Vector3(p.x, ground(p.x, p.z) + 0.003, p.z), Vector3(0, power * 0.6, 0) + along)
	if stuff in ["soil", "live_sand", "aragonite"] and power > 0.1 and randf() < 0.35:
		cloud(Vector3(p.x, ground(p.x, p.z) + 0.006, p.z), 0.9)          # fine dust comes up with it
	for i in near(p, r):
		if chance < 1.0 and randf() > chance:
			continue
		var d := pos[i] - p
		d.y = 0.0
		var k := 1.0 - 0.6 * d.length() / r
		_wake(i, (d.normalized() * 0.7 + Vector3(0, randf_range(0.5, 1.0), 0)) * power * k + along * k)
		n += 1
	return n

## A fish takes up to n stones into its mouth: they fly in and vanish. Returns them for spit().
func pick(p: Vector3, r: float, n: int, mouth: Node3D, off: Vector3) -> Array:
	var out := []
	if ready_n < count:
		return out
	if sandy and n > 2:
		held[mouth] = _scoop(p, maxf(r * 1.1, HC * 1.8), 0.0065)
	var got := Array(near(p, r))
	got.shuffle()
	for k in range(got.size()):
		if out.size() >= n:
			break
		var i: int = got[k]
		if moving.has(i) or carried.has(i) or i in out:
			continue
		var c := _hc(pos[i])
		hgrid[c].remove_at(hgrid[c].find(i))
		_raise(c, -stone_vol)
		carried[i] = [mouth, off, 0.0]
		out.append(i)
	return out

## Blow carried stones out again.
func spit(stones: Array, from: Vector3, dir: Vector3) -> void:
	if sandy and not stones.is_empty() and carried.has(stones[0]):
		var who = carried[stones[0]][0]
		if held.has(who) and (stones.size() > 1 or dir == Vector3.ZERO):
			landing.append([0.55, from + dir * 0.35, held[who], maxf(0.03, dir.length() * 0.3)])
			held.erase(who)
			_throw(from, dir if dir != Vector3.ZERO else Vector3.DOWN * 0.05)
	for i in stones:
		if not carried.has(i):
			continue
		carried.erase(i)
		_move_to(i, _inside(from + Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * size * 0.6, rad[i]))
		moving[i] = [dir * randf_range(0.7, 1.2) + Vector3(randf_range(-1, 1), randf_range(-0.4, 1), randf_range(-1, 1)) * 0.035,
			Vector3(randf_range(-9, 9), randf_range(-9, 9), randf_range(-9, 9)), 0.0]

func cloud(p: Vector3, strength := 1.0) -> void:
	if puff.emitting and strength < 1.0:
		return
	puff.position = p
	puff.initial_velocity_max = 0.03 * strength
	puff.restart()
	puff.emitting = true

func _inside(p: Vector3, r: float) -> Vector3:
	return Vector3(clampf(p.x, -W * 0.5 + r, W * 0.5 - r), p.y, clampf(p.z, -D * 0.5 + r, D * 0.5 - r))

var _shown := -1.0
var _far := 100.0
var _fade := 0.0                  # the stones only show once they all lie there: half a bed was a dark band across the tank

func set_far(d: float) -> void:
	_far = d
	var close := d < W + UNDER_NEAR and _fade > 0.0
	if close != under_i.visible:
		if close and under == null and not sandy:
			_lay_under()
		under_i.visible = close
		if detailed:
			mm.mesh = detailed if close else coarse
			wall.mesh = mm.mesh
		tank._sub_mat.set_shader_parameter("deep", 1.0 if close else 0.0)
	var k := clampf((W + SHOW_FAR - d) / 0.8, 0.0, 1.0) * _fade
	if k == _shown:
		return
	_shown = k
	mat.set_shader_parameter("grow", smoothstep(0.0, 1.0, k))
	tank._sub_mat.set_shader_parameter("loose", smoothstep(0.0, 1.0, k))
	mmi.visible = k > 0.0
	wall_i.visible = k > 0.0

func _process(delta: float) -> void:
	if ready_n < count:
		_lay(350)
		return
	if _fade < 1.0:
		_fade = minf(1.0, _fade + minf(delta, 0.05) * 4.0)
		set_far(_far)
	if moving.is_empty() and carried.is_empty() and suck_r <= 0.0 and cell_dirty.is_empty() and landing.is_empty() and not hdirty:
		return
	delta = minf(delta, 0.05)
	if suck_r > 0.0:
		_suck(delta)
	for l in landing.duplicate():
		l[0] -= delta
		if l[0] <= 0.0:
			landing.erase(l)
			_heap(l[1], l[3], l[2])
	for i in carried:
		var c: Array = carried[i]
		c[2] += delta
		if c[2] > 0.16:
			if c[2] < 9.0:
				c[2] = 10.0
				mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), pos[i]))
			continue
		if is_instance_valid(c[0]):
			mm.set_instance_transform(i, Transform3D(bas[i], pos[i].lerp(c[0].transform * c[1], c[2] / 0.16)))
	var rested := []
	for i in moving:
		var m: Array = moving[i]
		var v: Vector3 = m[0]
		var p := pos[i]
		var r := rad[i]
		m[2] += delta
		var in_tube := false
		if suck_r > 0.0 and m.size() > 3:
			var dx := p.x - suck_at.x
			var dz := p.z - suck_at.z
			var dd := sqrt(dx * dx + dz * dz)
			if dd < suck_r and p.y < suck_at.y + suck_h * 1.6:
				# tumbling in the rising water: heavy stones only climb so far, then drop back
				in_tube = true
				var lift := 0.27 * clampf(0.4 / fall_speed, 0.8, 1.5) * (1.0 - (p.y - suck_at.y) / (suck_h * 0.6)) + 0.08 * sin(m[2] * 9.0 + i)
				v.y += (lift - v.y) * minf(1.0, delta * 9.0)
				v.x += (-dz * 5.0 + sin(m[2] * 13.0 + i * 1.7) * 0.07 - v.x) * delta * 8.0
				v.z += (dx * 5.0 + cos(m[2] * 11.0 + i * 2.3) * 0.07 - v.z) * delta * 8.0
		if not in_tube:
			v.y -= weight * delta
			var water := Vector3.ZERO
			if p.y > top + 0.02:
				water = tank.flow_at(p)          # on its way down the current takes it along
			var rel := v - water
			v = water + rel / (1.0 + drag * rel.length() * delta)
		p += v * delta
		if in_tube:
			var off := Vector2(p.x - suck_at.x, p.z - suck_at.z).limit_length(suck_r - r)
			p.x = suck_at.x + off.x
			p.z = suck_at.z + off.y
		var q := _inside(p, r)
		if q != p:
			v.x *= -0.3
			v.z *= -0.3
			p = q
		var gy := ground(p.x, p.z) + r * 0.35
		var spin: Vector3 = m[1]
		if p.y <= gy:
			p.y = gy
			if not in_tube:
				var e := 0.012
				var slope := Vector3(ground(p.x - e, p.z) - ground(p.x + e, p.z), 0, ground(p.x, p.z - e) - ground(p.x, p.z + e)) / (2.0 * e)
				var steep := slope.length() > repose
				if absf(v.y) < 0.09 and Vector2(v.x, v.z).length() < 0.02 and not steep or m[2] > 6.0:
					_move_to(i, p)
					rested.append(i)
					continue
				v.y = absf(v.y) * bounce if absf(v.y) > 0.07 else 0.0
				v.x *= 1.0 - minf(1.0, delta * 9.0)
				v.z *= 1.0 - minf(1.0, delta * 9.0)
				if steep:
					v += slope * delta * weight * 0.45
				spin = Vector3(v.z, 0, -v.x) / maxf(r, 0.001)
		m[0] = v
		m[1] = spin
		var sl := spin.length()
		if sl > 0.05:
			bas[i] = Basis(spin / sl, sl * delta) * bas[i]
		_move_to(i, p)
		mm.set_instance_transform(i, Transform3D(bas[i], p))
	for i in rested:
		moving.erase(i)
		var c := _hc(pos[i])
		hgrid[c].append(i)
		_raise(c, stone_vol)
	if sandy:
		_slump(delta)
	elif not cell_dirty.is_empty():
		_tumble()
	# stones lying where the bed rose or sank follow it
	for c in cell_dirty:
		if wall_cols.has(c):
			_shift_wall(c)
		for i in hgrid[c]:
			var p := pos[i]
			var y := ground(p.x, p.z) + rad[i] * 0.25
			if absf(y - p.y) > 0.0008:
				p.y = y
				pos[i] = p
				mm.set_instance_transform(i, Transform3D(bas[i], p))
	cell_dirty = _slid
	_slid = {}
	if hdirty:
		hdirty = false
		for c in range(heights.size()):
			@warning_ignore("integer_division")
			himg.set_pixel(c % gw, c / gw, Color(heights[c], 0, 0))
		htex.update(himg)

## The siphon tube: stones inside it lift off, stones in its way are ploughed aside.
func _suck(delta: float) -> void:
	if sandy and suck_at.y < ground(suck_at.x, suck_at.z) + 0.02:
		_heap(suck_at, suck_r * 2.4, _scoop(suck_at, suck_r * 1.3, delta * 0.02), suck_r * 1.2)
	var tumbling := 0
	for i in moving:
		if pos[i].y > suck_at.y + 0.02 and Vector2(pos[i].x - suck_at.x, pos[i].z - suck_at.z).length() < suck_r:
			tumbling += 1
	for i in near(suck_at, suck_r + 0.012):
		var d := pos[i] - suck_at
		var y := d.y
		d.y = 0.0
		var l := d.length()
		if l < suck_r - rad[i]:
			if not moving.has(i) and tumbling < MAX_IN_TUBE and randf() < delta * 2.0:
				tumbling += 1
				_wake(i, Vector3(0, 0.1, 0))
				if moving.has(i):
					moving[i].append(true)          # one of the few that go up the tube
		elif y < 0.03 and l < suck_r + rad[i] + 0.004 and (moving.has(i) or moving.size() < 70 and randf() < delta * 14.0):
			_wake(i, d.normalized() * 0.035 + Vector3(0, 0.02, 0) if not moving.has(i) else d.normalized() * 0.01)

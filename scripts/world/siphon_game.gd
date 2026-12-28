extends Node3D
## Hands-on gravel vacuum. Move the mouse to steer the siphon over the gravel, hold the left
## mouse button to push it into the gravel. Dirt (mulm) gets sucked up, you can watch the murky
## water travel up the clear tube and over the rim into a bucket, and the patch of gravel you
## worked on comes up clean. Finishing refills the tank with fresh water.
## Lives under the tank's water_root, so all positions are in that space.

const FLOW_SHADER := preload("res://shaders/siphon_flow.gdshader")
const CELL := 0.045          # size of one patch of gravel
const HIST := 96             # samples of water along the hose
const FLOW_SPEED := 0.55     # m/s the water travels through the hose
const TUBE_R := 0.022        # gravel tube radius
const TUBE_LEN := 0.24
const HOSE_R := 0.008

var tank
var main
var cam: Camera3D
var overlay: Control
var info: RichTextLabel
var cells := PackedFloat32Array()
var nx := 0
var nz := 0
var start_sum := 0.0
var start_dirt := 0.0
var mulm: MultiMeshInstance3D
var siphon: Node3D
var tube_water: MeshInstance3D
var hose: MeshInstance3D
var hose_water: MeshInstance3D
var flow_mat: ShaderMaterial
var tube_flow_mat: ShaderMaterial
var hist := PackedFloat32Array()
var hist_img: Image
var hist_tex: ImageTexture
var hist_acc := 0.0
var hose_len := 1.0
var bucket_water: MeshInstance3D
var bucket_mat: StandardMaterial3D
var bucket_fill := 0.0
var bucket_dirt := 0.0
var bed: GravelBed           # the tank's real stones: the siphon lifts and ploughs them
var cloud: CPUParticles3D
var target := Vector3.ZERO
var depth := 0.0             # 0 = hovering above the gravel, 1 = pushed in
var pressing := false
var intake := 0.0            # how dirty the water entering the tube is right now
var sound: AudioStreamPlayer
var finished := false
var floor_top := 0.05
var bucket_pos := Vector3.ZERO
var spotless := false
# loose bits travelling through the siphon: mulm flakes, the odd piece of gravel, air bubbles
const MAX_BITS := 90
var bits: MultiMeshInstance3D
var bit_s := PackedFloat32Array()      # position along the path 0..1, -1 = unused
var bit_kind := PackedInt32Array()     # 0 mulm, 1 gravel, 2 bubble
var bit_off := PackedVector2Array()
var bit_spd := PackedFloat32Array()
var bit_spin := PackedFloat32Array()
var bit_col := PackedColorArray()
var bit_size := PackedFloat32Array()
var spawn_acc := 0.0
var path_pts := PackedVector3Array()
const MAX_SETTLED := 220
var settled: MultiMeshInstance3D
var set_pos := PackedVector3Array()
var set_ang := PackedFloat32Array()
var set_rad := PackedFloat32Array()
var set_floor := PackedFloat32Array()
var set_size := PackedFloat32Array()
var set_col := PackedColorArray()
var set_n := 0
var inset_cam: Camera3D
var path_len := PackedFloat32Array()

func setup(t, m) -> void:
	tank = t
	main = m
	floor_top = tank.floor_y()
	bed = tank.get_bed()
	bed.set_far(0.0)
	bed.finish_building()
	_make_cells()
	_build_scene()
	_build_overlay()
	main.hud._open(overlay)
	overlay.set_meta("on_close", finish)
	cam = Camera3D.new()
	cam.fov = 48
	cam.near = 0.02
	tank.add_child(cam)
	_reset_view()
	_move_view(1.0)
	cam.make_current()
	tank.front_glass.visible = false        # you are leaning in: nothing hazy in front of the gravel
	target = Vector3(0, floor_top, 0)
	# look down into the bucket from just in front of it, in the tank's own frame
	var wr: Node3D = tank.water_root
	var eye: Vector3 = wr.to_global(bucket_pos + Vector3(0.0, 0.5, 0.3))
	var look: Vector3 = wr.to_global(bucket_pos + Vector3(0.0, 0.06, 0.0))
	inset_cam.global_transform = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)
	_update_overlay()

# ------------------------------------------------------------------ dirt on the gravel
func _make_cells() -> void:
	var W: float = tank.W
	var D: float = tank.D
	nx = maxi(4, int((W - 0.04) / CELL))
	nz = maxi(3, int((D - 0.04) / CELL))
	cells.resize(nx * nz)
	start_dirt = float(tank.td.dirt)
	var base := start_dirt / 100.0
	var noise := FastNoiseLite.new()
	noise.seed = randi()
	noise.frequency = 0.35
	for iz in range(nz):
		for ix in range(nx):
			var n := noise.get_noise_2d(ix, iz) * 0.5 + 0.5
			# mulm piles up along the back and in the corners, where the current is weakest
			var back := 1.0 - float(iz) / maxf(1.0, nz - 1.0)
			var corner := maxf(absf(float(ix) / (nx - 1.0) - 0.5) * 2.0, 0.0)
			cells[iz * nx + ix] = clampf(base * (0.3 + 1.3 * n) * (0.8 + 0.4 * back + 0.3 * corner * corner), 0.0, 1.0)
	start_sum = 0.0
	for v in cells:
		start_sum += v
	start_cells = cells.duplicate()

func _cell_pos(ix: int, iz: int) -> Vector3:
	return Vector3(-nx * CELL * 0.5 + (ix + 0.5) * CELL, floor_top + 0.001, -nz * CELL * 0.5 + (iz + 0.5) * CELL)

## A patch counts as clean once most of its dirt is gone: no hunting for the last crumbs.
func cleaned_fraction() -> float:
	if start_sum <= 0.001:
		return 1.0
	var s := 0.0
	for i in range(cells.size()):
		if cells[i] > start_cells[i] * CLEAN_AT:
			s += cells[i]
	return clampf(1.0 - s / start_sum, 0.0, 1.0)

const CLEAN_AT := 0.35        # a patch below a third of its dirt is "clean" (and the rest whisks away)
var start_cells := PackedFloat32Array()
var sweep := 0.0              # seconds left of the last bits whisking away once it is nearly clean
var shown := 0.0              # the percentage on screen runs up to the real one
var bar: ProgressBar
var sparks: Array[CPUParticles3D] = []
var _spark_i := 0
const GOOD_ENOUGH := 0.85     # corners and spots under the decorations can't be reached: the rest comes along
var _combo := 0               # patches cleared in quick succession: each "pop" a little higher
var _combo_t := 0.0

const MULM_PER_CELL := 5
func _update_mulm(only := []) -> void:
	var mm := mulm.multimesh
	var rng := RandomNumberGenerator.new()
	for i in (only if not only.is_empty() else range(cells.size())):
		var ix: int = i % nx
		@warning_ignore("integer_division")
		var iz: int = i / nx
		var d := cells[i]
		# loosened muck slides towards the siphon before it goes up
		var pull := Vector3.ZERO
		if siphon != null and start_cells[i] > 0.0:
			pull = (siphon.position - _cell_pos(ix, iz)) * Vector3(1, 0, 1)
			pull = pull.limit_length(CELL * 1.6) * clampf(1.0 - d / start_cells[i], 0.0, 1.0) * 0.8 * float(sweep <= 0.0)
		for k in range(MULM_PER_CELL):
			rng.seed = i * 7919 + k * 131
			# two big fluffy mounds and a scatter of darker debris crumbs per patch: dark brown on the
			# pale gravel so you can see at a glance what still needs vacuuming
			var crumb := k >= 2
			var p := _cell_pos(ix, iz) + Vector3(rng.randf_range(-0.02, 0.02), 0.001 + k * 0.0004, rng.randf_range(-0.02, 0.02)) + pull
			var r := CELL * (rng.randf_range(0.08, 0.14) if crumb else rng.randf_range(0.32, 0.55)) * sqrt(d)
			var hgt := (0.002 + 0.003 * d) if crumb else (0.0025 + 0.006 * d)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(maxf(r, 0.0001), hgt,
				maxf(r, 0.0001) * rng.randf_range(0.5, 0.95)))
			mm.set_instance_transform(i * MULM_PER_CELL + k, Transform3D(b, p))
			var c := Color(0.09, 0.07, 0.042).lerp(Color(0.19, 0.145, 0.08), rng.randf())
			if crumb:
				c = Color(0.07, 0.06, 0.04).lerp(Color(0.2, 0.17, 0.08), rng.randf())   # leaf bits, waste
			c.a = clampf(d * 1.9, 0.0, 0.95)
			mm.set_instance_color(i * MULM_PER_CELL + k, c)

# ------------------------------------------------------------------ scene
func _build_scene() -> void:
	# brown mulm patches on the gravel
	var cm := SphereMesh.new()      # soft, fluffy mounds of mulm rather than flat discs
	cm.radius = 1.0
	cm.height = 2.0
	cm.radial_segments = 8
	cm.rings = 4
	var mmat := ShaderMaterial.new()
	mmat.shader = preload("res://shaders/mulm.gdshader")
	cm.material = mmat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = cm
	mm.instance_count = cells.size() * MULM_PER_CELL
	mulm = MultiMeshInstance3D.new()
	mulm.multimesh = mm
	mulm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mulm)
	_update_mulm()
	# water flowing through the tubes: a strip of history so dirty water visibly travels along
	hist.resize(HIST)
	hist_img = Image.create(HIST, 1, false, Image.FORMAT_L8)
	hist_tex = ImageTexture.create_from_image(hist_img)
	flow_mat = ShaderMaterial.new()
	flow_mat.shader = FLOW_SHADER
	flow_mat.set_shader_parameter("hist", hist_tex)
	flow_mat.render_priority = 2
	tube_flow_mat = flow_mat.duplicate()
	tube_flow_mat.set_shader_parameter("tube_part", 1.0)
	var glass := StandardMaterial3D.new()
	glass.albedo_color = Color(0.85, 0.95, 1.0, 0.18)
	glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass.roughness = 0.05
	glass.metallic_specular = 0.9
	glass.render_priority = 3
	# the gravel tube: a wide clear cylinder with a grey cap where the hose joins
	siphon = Node3D.new()
	add_child(siphon)
	var tm := Mk.cyl(siphon, TUBE_R, TUBE_R, TUBE_LEN, glass, Vector3(0, TUBE_LEN * 0.5, 0), 16)
	tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Mk.cyl(siphon, TUBE_R * 1.05, TUBE_R * 1.05, 0.012, Color(0.35, 0.37, 0.4), Vector3(0, TUBE_LEN, 0), 16)
	Mk.cyl(siphon, TUBE_R * 1.02, TUBE_R * 1.02, 0.004, Color(0.2, 0.55, 0.85, 0.7), Vector3(0, 0.002, 0), 16)
	var cyl := CylinderMesh.new()
	cyl.top_radius = TUBE_R * 0.92
	cyl.bottom_radius = TUBE_R * 0.92
	cyl.height = TUBE_LEN - 0.01
	cyl.radial_segments = 14
	tube_water = MeshInstance3D.new()
	tube_water.mesh = cyl
	tube_water.material_override = tube_flow_mat
	tube_water.position = Vector3(0, TUBE_LEN * 0.5, 0)
	tube_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	siphon.add_child(tube_water)
	# hose (clear) and the water inside it, rebuilt as the siphon moves
	hose = MeshInstance3D.new()
	hose.material_override = glass
	hose.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hose)
	hose_water = MeshInstance3D.new()
	hose_water.material_override = flow_mat
	hose_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(hose_water)
	# bucket on the floor beside the tank
	var floor_y: float = -tank.water_root.position.y
	bucket_pos = Vector3(tank.W * 0.5 + 0.2, floor_y, 0.1)
	# a semi-clear plastic bucket so you can watch the dirty water and gunk collect inside
	var side := StandardMaterial3D.new()
	side.albedo_color = Color(0.92, 0.95, 0.97, 0.28)
	side.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	side.roughness = 0.25
	side.cull_mode = BaseMaterial3D.CULL_DISABLED
	side.render_priority = 5
	var shell := Mk.cyl(self, 0.13, 0.11, 0.3, side, bucket_pos + Vector3(0, 0.15, 0), 24)
	shell.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	Mk.cyl(self, 0.11, 0.11, 0.006, Mk.mat(Color(0.85, 0.88, 0.9), 0.5), bucket_pos + Vector3(0, 0.003, 0), 24)   # base
	var rim := TorusMesh.new()
	rim.inner_radius = 0.124
	rim.outer_radius = 0.138
	rim.rings = 28
	rim.ring_segments = 8
	var rim_mi := MeshInstance3D.new()
	rim_mi.mesh = rim
	rim_mi.material_override = Mk.mat(Color(0.2, 0.5, 0.85), 0.4)
	rim_mi.position = bucket_pos + Vector3(0, 0.3, 0)
	add_child(rim_mi)
	for k in range(3):   # moulded strengthening rings and fill marks
		Mk.cyl(self, 0.1285 - k * 0.0062, 0.1285 - k * 0.0062, 0.003, Mk.mat(Color(0.75, 0.8, 0.85, 0.6), 0.4), bucket_pos + Vector3(0, 0.24 - k * 0.07, 0), 24)
	# wire bail handle with a grip
	var bail := TorusMesh.new()
	bail.inner_radius = 0.132
	bail.outer_radius = 0.137
	bail.rings = 24
	bail.ring_segments = 5
	var bail_mi := MeshInstance3D.new()
	bail_mi.mesh = bail
	bail_mi.material_override = Mk.mat(Color(0.7, 0.7, 0.72), 0.3, 0.8)
	bail_mi.position = bucket_pos + Vector3(0, 0.3, 0)
	bail_mi.rotation = Vector3(PI * 0.5, 0, 0.0)
	bail_mi.scale = Vector3(1, 1, 0.6)
	add_child(bail_mi)
	bucket_mat = StandardMaterial3D.new()
	bucket_mat.albedo_color = Color(0.6, 0.75, 0.8, 0.4)
	bucket_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bucket_mat.roughness = 0.1
	bucket_mat.render_priority = 3
	var bw := CylinderMesh.new()
	bw.top_radius = 0.124
	bw.bottom_radius = 0.106
	bw.height = 1.0
	bucket_water = MeshInstance3D.new()
	bucket_water.mesh = bw
	bucket_water.material_override = bucket_mat
	bucket_water.visible = false
	bucket_water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bucket_water)
	# gunk that has come down the hose: it swirls, sinks and settles on the bottom of the bucket
	var gm := SphereMesh.new()
	gm.radius = 1.0
	gm.height = 2.0
	gm.radial_segments = 6
	gm.rings = 3
	var gmat := StandardMaterial3D.new()
	gmat.vertex_color_use_as_albedo = true
	gmat.roughness = 0.8
	gm.material = gmat
	var gmm := MultiMesh.new()
	gmm.transform_format = MultiMesh.TRANSFORM_3D
	gmm.use_colors = true
	gmm.mesh = gm
	gmm.instance_count = MAX_SETTLED
	settled = MultiMeshInstance3D.new()
	settled.multimesh = gmm
	settled.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(settled)
	for i in range(MAX_SETTLED):
		gmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.00001), Vector3.ZERO))
	var bm2 := SphereMesh.new()
	bm2.radius = 1.0
	bm2.height = 2.0
	bm2.radial_segments = 6
	bm2.rings = 3
	var bmat := StandardMaterial3D.new()
	bmat.vertex_color_use_as_albedo = true
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.roughness = 0.7
	bmat.render_priority = 4
	bm2.material = bmat
	var bmm := MultiMesh.new()
	bmm.transform_format = MultiMesh.TRANSFORM_3D
	bmm.use_colors = true
	bmm.mesh = bm2
	bmm.instance_count = MAX_BITS
	bits = MultiMeshInstance3D.new()
	bits.multimesh = bmm
	bits.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bits)
	bit_s.resize(MAX_BITS)
	bit_kind.resize(MAX_BITS)
	bit_off.resize(MAX_BITS)
	bit_spd.resize(MAX_BITS)
	bit_spin.resize(MAX_BITS)
	bit_col.resize(MAX_BITS)
	bit_size.resize(MAX_BITS)
	for i in range(MAX_BITS):
		bit_s[i] = -1.0
		bmm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.00001), Vector3.ZERO))
	# brown cloud kicked up from the gravel
	cloud = CPUParticles3D.new()
	cloud.amount = 24
	cloud.lifetime = 1.6
	cloud.emitting = false
	cloud.local_coords = false
	cloud.direction = Vector3.UP
	cloud.spread = 70.0
	cloud.initial_velocity_min = 0.01
	cloud.initial_velocity_max = 0.04
	cloud.gravity = Vector3(0, 0.003, 0)
	cloud.scale_amount_min = 0.6
	cloud.scale_amount_max = 1.4
	var qm := SphereMesh.new()
	qm.radius = 0.006
	qm.height = 0.012
	qm.radial_segments = 6
	qm.rings = 3
	var cmat := StandardMaterial3D.new()
	cmat.albedo_color = Color(0.4, 0.32, 0.16, 0.35)
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	qm.material = cmat
	cloud.mesh = qm
	add_child(cloud)
	sound = AudioStreamPlayer.new()
	sound.bus = "SFX"
	sound.volume_db = -20.0
	sound.stream = Sfx.sounds.get("siphon")
	add_child(sound)

## A little glint where a patch of gravel comes up clean.
func _twinkle(at: Vector3) -> void:
	if sparks.is_empty():
		var qm := QuadMesh.new()
		qm.size = Vector2(0.014, 0.014)
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/twinkle.gdshader")
		m.render_priority = 4
		qm.material = m
		for k in range(8):
			var e := CPUParticles3D.new()
			e.mesh = qm
			e.amount = 5
			e.lifetime = 0.55
			e.one_shot = true
			e.explosiveness = 0.75
			e.emitting = false
			e.local_coords = false
			e.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
			e.emission_box_extents = Vector3(CELL * 0.5, 0.002, CELL * 0.5)
			e.direction = Vector3.UP
			e.spread = 25.0
			e.initial_velocity_min = 0.02
			e.initial_velocity_max = 0.05
			e.gravity = Vector3.ZERO
			e.scale_amount_min = 0.5
			e.scale_amount_max = 1.1
			var c := Curve.new()
			c.add_point(Vector2(0, 0))
			c.add_point(Vector2(0.25, 1))
			c.add_point(Vector2(1, 0))
			e.scale_amount_curve = c
			add_child(e)
			sparks.append(e)
	var e := sparks[_spark_i % sparks.size()]
	_spark_i += 1
	e.position = at + Vector3(0, 0.008, 0)
	e.restart()
	e.emitting = true

## Tube path from the top of the gravel tube, over the tank rim, down into the bucket.
func _hose_points() -> PackedVector3Array:
	var top := siphon.position + Vector3(0, TUBE_LEN + 0.006, 0)
	var rim_y: float = tank.STAND_H + tank.H + 0.04 - tank.water_root.position.y
	# over the right-hand glass (under the hood's edge) and down the side into the bucket
	var rim := Vector3(tank.W * 0.5 - 0.02, rim_y, clampf(top.z * 0.5, -tank.D * 0.3, tank.D * 0.3))
	var ctrl := [top, top + Vector3(0, 0.05, 0), rim.lerp(top, 0.4) + Vector3(0, 0.04, 0), rim,
		rim + Vector3(0.07, 0.0, 0.0), bucket_pos + Vector3(-0.03, 0.4, 0.0), bucket_pos + Vector3(0.0, 0.16, 0.0)]
	var pts := PackedVector3Array()
	for i in range(ctrl.size() - 1):
		var p0: Vector3 = ctrl[maxi(i - 1, 0)]
		var p1: Vector3 = ctrl[i]
		var p2: Vector3 = ctrl[i + 1]
		var p3: Vector3 = ctrl[mini(i + 2, ctrl.size() - 1)]
		for k in range(6):
			var t := k / 6.0
			var t2 := t * t
			var t3 := t2 * t
			pts.append(0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3))
	pts.append(ctrl[ctrl.size() - 1])
	return pts

func _tube_mesh(pts: PackedVector3Array, r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var sides := 8
	var along := 0.0
	var rings := []
	var lens := []
	for i in range(pts.size()):
		var fwd: Vector3 = (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]).normalized()
		var side := fwd.cross(Vector3.UP)
		if side.length() < 0.01:
			side = fwd.cross(Vector3.RIGHT)
		side = side.normalized()
		var up := side.cross(fwd).normalized()
		if i > 0:
			along += pts[i].distance_to(pts[i - 1])
		var ring := []
		for k in range(sides):
			var a := TAU * k / sides
			ring.append(pts[i] + (side * cos(a) + up * sin(a)) * r)
		rings.append(ring)
		lens.append(along)
	hose_len = maxf(along, 0.01)
	for i in range(pts.size() - 1):
		for k in range(sides):
			var k2 := (k + 1) % sides
			var v0: float = lens[i] / hose_len
			var v1: float = lens[i + 1] / hose_len
			for q in [[rings[i][k], v0], [rings[i + 1][k], v1], [rings[i + 1][k2], v1],
					[rings[i][k], v0], [rings[i + 1][k2], v1], [rings[i][k2], v0]]:
				st.set_uv(Vector2(float(k) / sides, q[1]))
				st.add_vertex(q[0])
	st.generate_normals()
	return st.commit()

## The whole water path: up the middle of the gravel tube, then along the hose.
func _build_path(hose_pts: PackedVector3Array) -> void:
	path_pts = PackedVector3Array()
	var bot := siphon.position + Vector3(0, 0.008, 0)
	for k in range(5):
		path_pts.append(bot + Vector3(0, TUBE_LEN * k / 4.0, 0))
	for p in hose_pts:
		path_pts.append(p)
	path_len = PackedFloat32Array()
	var acc := 0.0
	path_len.append(0.0)
	for i in range(1, path_pts.size()):
		acc += path_pts[i].distance_to(path_pts[i - 1])
		path_len.append(acc)

func _path_at(u: float) -> Array:
	var total := path_len[path_len.size() - 1]
	var d := clampf(u, 0.0, 1.0) * total
	for i in range(1, path_pts.size()):
		if path_len[i] >= d:
			var seg := path_len[i] - path_len[i - 1]
			var t := (d - path_len[i - 1]) / maxf(seg, 0.00001)
			return [path_pts[i - 1].lerp(path_pts[i], t), (path_pts[i] - path_pts[i - 1]).normalized(), path_len[i] <= TUBE_LEN + 0.0101]
	return [path_pts[path_pts.size() - 1], Vector3.DOWN, false]

func _spawn_bit(kind: int) -> void:
	for i in range(MAX_BITS):
		if bit_s[i] < 0.0:
			bit_s[i] = 0.0
			bit_kind[i] = kind
			bit_off[i] = Vector2(randf_range(-1, 1), randf_range(-1, 1)).limit_length(1.0)
			bit_spin[i] = randf() * TAU
			match kind:
				0:
					bit_spd[i] = randf_range(0.8, 1.25)
					bit_size[i] = randf_range(0.0018, 0.0036)
					var c := Color(0.25, 0.18, 0.08).lerp(Color(0.4, 0.32, 0.15), randf())
					if randf() < 0.2:
						c = Color(0.22, 0.3, 0.1)     # a bit of plant debris
					c.a = 0.95
					bit_col[i] = c
				1:
					bit_spd[i] = randf_range(0.35, 0.6)
					bit_size[i] = randf_range(0.003, 0.0045)
					var gc: Color = Data.SUBSTRATE_COLORS.get(tank.td.substrate, Color(0.6, 0.5, 0.4)) * randf_range(0.75, 1.15)
					gc.a = 1.0
					bit_col[i] = gc
				2:
					bit_spd[i] = randf_range(1.2, 1.6)
					bit_size[i] = randf_range(0.0012, 0.0024)
					bit_col[i] = Color(0.95, 0.98, 1.0, 0.45)
			return

func _to_bucket(col: Color, size: float) -> void:
	var i := set_n % MAX_SETTLED
	set_n += 1
	if set_pos.size() < MAX_SETTLED:
		set_pos.append(Vector3.ZERO)
		set_ang.append(0.0)
		set_rad.append(0.0)
		set_floor.append(0.0)
		set_size.append(0.0)
		set_col.append(Color.WHITE)
	set_ang[i] = randf() * TAU
	set_rad[i] = randf_range(0.005, 0.03)
	set_pos[i] = bucket_pos + Vector3(0, 0.14, 0)
	# the pile on the bottom slowly builds up
	set_floor[i] = bucket_pos.y + 0.008 + minf(0.03, set_n * 0.00012) + randf_range(0.0, 0.004)
	set_size[i] = size * 1.4
	set_col[i] = Color(col.r, col.g, col.b, 1.0)

func _update_bucket(delta: float) -> void:
	var mm := settled.multimesh
	var surface := bucket_pos.y + 0.012 + 0.27 * bucket_fill
	for i in range(set_pos.size()):
		var p := set_pos[i]
		if p.y > set_floor[i]:
			# swirl round in the water while sinking, spreading out across the bucket
			set_ang[i] += delta * 2.2
			set_rad[i] = minf(0.095, set_rad[i] + delta * 0.03)
			p.y = maxf(set_floor[i], minf(p.y, surface) - delta * 0.05)
			p.x = bucket_pos.x + cos(set_ang[i]) * set_rad[i]
			p.z = bucket_pos.z + sin(set_ang[i]) * set_rad[i]
			set_pos[i] = p
		var sz := set_size[i]
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, set_ang[i]).scaled(Vector3(sz, sz * 0.5, sz * 0.8)), p))
		mm.set_instance_color(i, set_col[i])

func _update_bits(delta: float, flowing: bool) -> void:
	var total := maxf(path_len[path_len.size() - 1], 0.05)
	var mm := bits.multimesh
	for i in range(MAX_BITS):
		if bit_s[i] < 0.0:
			continue
		var info: Array = _path_at(bit_s[i])
		var in_tube: bool = info[2]
		if flowing:
			# water is slow in the wide tube and fast in the narrow hose; gravel tumbles and lags
			var v := FLOW_SPEED * (0.3 if in_tube else 1.0) * bit_spd[i]
			if in_tube and bit_kind[i] == 1:
				v *= 0.45
			bit_s[i] += v * delta / total
			bit_spin[i] += delta * (14.0 if in_tube else 6.0)
		elif in_tube and bit_kind[i] != 2:
			bit_s[i] = maxf(0.0, bit_s[i] - delta * 0.02 / total)   # settles back when the flow stops
		if bit_s[i] >= 1.0:
			bit_s[i] = -1.0
			if bit_kind[i] != 2:
				_to_bucket(bit_col[i], bit_size[i])
			mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.00001), Vector3.ZERO))
			continue
		var pos: Vector3 = info[0]
		var fwd: Vector3 = info[1]
		var side := fwd.cross(Vector3.UP)
		if side.length() < 0.01:
			side = Vector3.RIGHT
		side = side.normalized()
		var up := side.cross(fwd).normalized()
		var rad := (TUBE_R * 0.75) if in_tube else (HOSE_R * 0.55)
		var wob := Vector2(sin(bit_spin[i] * 0.7), cos(bit_spin[i] * 0.9)) * 0.25 if in_tube else Vector2.ZERO
		var o := (bit_off[i] + wob).limit_length(1.0) * rad
		pos += side * o.x + up * o.y
		var sz := bit_size[i]
		var shape := Vector3(sz, sz * 0.45, sz * 0.8) if bit_kind[i] == 0 else Vector3.ONE * sz
		var b := Basis(Vector3(0.3, 1, 0.2).normalized(), bit_spin[i]).scaled(shape)
		mm.set_instance_transform(i, Transform3D(b, pos))
		mm.set_instance_color(i, bit_col[i])

# ------------------------------------------------------------------ UI
func _build_overlay() -> void:
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var pc := PanelContainer.new()
	pc.position = Vector2(12, 112)
	pc.custom_minimum_size = Vector2(360, 0)
	overlay.add_child(pc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	pc.add_child(v)
	var title := Label.new()
	title.text = "Gravel Vacuum"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.6, 0.9, 1.0))
	v.add_child(title)
	info = RichTextLabel.new()
	info.bbcode_enabled = true
	info.fit_content = true
	info.scroll_active = false
	info.custom_minimum_size = Vector2(340, 0)
	info.add_theme_font_size_override("normal_font_size", 17)
	info.add_theme_font_size_override("bold_font_size", 17)
	v.add_child(info)
	bar = ProgressBar.new()
	bar.custom_minimum_size = Vector2(340, 26)
	bar.add_theme_font_size_override("font_size", 17)
	for q in [["background", Color(0.24, 0.15, 0.38)], ["fill", Color(0.05, 0.62, 0.66)]]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = q[1]
		sb.set_corner_radius_all(4)
		bar.add_theme_stylebox_override(q[0], sb)
	v.add_child(bar)
	# close-up of the bucket so you can watch it fill
	var svc := SubViewportContainer.new()
	svc.custom_minimum_size = Vector2(340, 200)
	svc.stretch = true
	var sv := SubViewport.new()
	sv.size = Vector2i(340, 200)
	sv.msaa_3d = Viewport.MSAA_DISABLED
	svc.add_child(sv)
	inset_cam = Camera3D.new()
	inset_cam.fov = 50
	inset_cam.near = 0.02
	sv.add_child(inset_cam)
	var lbl := Label.new()
	lbl.text = "Bucket"
	lbl.add_theme_font_size_override("font_size", 15)
	v.add_child(lbl)
	v.add_child(svc)
	var b := Button.new()
	b.text = "Done - refill the tank [E]"
	b.pressed.connect(func(): main.hud.close_panel())
	v.add_child(b)

func _update_overlay() -> void:
	if info == null:
		return
	var s := "Move the mouse to steer the siphon.\n[b]Hold left mouse[/b] to push it into the gravel and suck up the dirt.\n[b]%s%s%s%s[/b] move the view, [b]wheel[/b] zooms, [b]right mouse[/b] turns it, [b]R[/b] resets.\n\n" % [Game.key_name("move_forward"),
		Game.key_name("move_left"), Game.key_name("move_back"), Game.key_name("move_right")]
	s += "[b]Sparkling clean![/b]\n" if spotless else "Gravel cleaned: [b]%d%%[/b]\n" % int(shown)
	bar.value = shown
	bar.modulate = Color(1, 1, 1).lerp(Color(0.6, 1.35, 1.0), shown / 100.0)
	s += "Bucket: [b]%d%%[/b] full%s" % [int(bucket_fill * 100.0), "  - nearly full!" if bucket_fill > 0.85 else ""]
	info.text = s

# ------------------------------------------------------------------ the view: WASD moves it, the wheel zooms, right mouse turns it
const PANEL_W := 384.0        # screen taken by the panel on the left
const NEAREST := 0.34
var view_at := Vector3.ZERO   # the spot on the gravel you look at
var view_dist := 2.0
var view_yaw := 0.0
var view_tilt := 0.0          # added to the usual angle
var _now := [Vector3.ZERO, 2.0, 0.0, 0.0]        # where the camera has got to
var _turning := false
var _mouse := Vector2(-1, -1)

func _panel_share() -> float:
	return clampf(PANEL_W / maxf(get_viewport().get_visible_rect().size.x, 1.0), 0.0, 0.5)

func _half_width() -> float:          # of the view, per metre of distance
	var vs := get_viewport().get_visible_rect().size
	return tan(deg_to_rad(cam.fov * 0.5)) * vs.x / maxf(vs.y, 1.0)

## Far enough to have the whole tank in the part of the screen the panel leaves free.
func _farthest() -> float:
	return maxf(tank.W * 0.58 / (1.0 - _panel_share()) / _half_width() + tank.D * 0.5, 0.9)

func _reset_view() -> void:
	view_at = Vector3.ZERO
	view_dist = _farthest()
	view_yaw = 0.0
	view_tilt = 0.0
	_now = [view_at, view_dist, view_yaw, view_tilt]

func _zoom(k: float) -> void:
	var was := view_dist
	view_dist = clampf(view_dist * k, NEAREST, _farthest())
	if k < 1.0:                       # towards the siphon, so what you point at stays in view
		view_at = view_at.lerp(Vector3(target.x, 0, target.z), 1.0 - view_dist / was)
	_keep_view()

func _keep_view() -> void:
	view_at.x = clampf(view_at.x, -tank.W * 0.5 + 0.08, tank.W * 0.5 - 0.08)       # the corner in sight, not a screen full of wall
	view_at.z = clampf(view_at.z, -tank.D * 0.5 + 0.05, tank.D * 0.5 - 0.05)

func _move_view(delta: float) -> void:
	if not cam.is_inside_tree():
		return
	var go := Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	if go != Vector2.ZERO:
		view_at += Vector3(go.x, 0, go.y).rotated(Vector3.UP, view_yaw) * (0.4 + view_dist * 0.5) * delta
		_keep_view()
	var k := 1.0 - exp(-delta * 11.0) if delta < 1.0 else 1.0
	_now = [(_now[0] as Vector3).lerp(view_at, k), lerpf(_now[1], view_dist, k), lerpf(_now[2], view_yaw, k), lerpf(_now[3], view_tilt, k)]
	var at: Vector3 = _now[0]
	var dist: float = _now[1]
	var yaw: float = _now[2]
	# steeper the closer you get, but always in under the hood
	var near := 1.0 - clampf((dist - NEAREST) / maxf(_farthest() - NEAREST, 0.01), 0.0, 1.0)
	var room: float = tank.water_h - floor_top - 0.05
	var steepest := atan(room * cos(yaw) / maxf(tank.D * 0.5 - at.z, 0.02))
	var pitch := clampf(lerpf(0.42, 0.85, near) + float(_now[3]), 0.12, minf(steepest, 1.2))
	var back := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch))
	var c: Vector3 = tank.water_root.position + Vector3(at.x, floor_top, at.z)
	cam.transform = Transform3D(Basis.looking_at(-back, Vector3.UP), c + back * dist)
	cam.h_offset = -_panel_share() * dist * _half_width()       # centred in what the panel leaves free
	if go != Vector2.ZERO or k < 1.0:
		if _mouse.x >= 0.0:
			_aim(_mouse)              # the siphon stays under the mouse while the view moves

# ------------------------------------------------------------------ input + loop
func _unhandled_input(event: InputEvent) -> void:
	if finished:
		return
	if event is InputEventMouseMotion:
		if _turning:
			view_yaw = clampf(view_yaw - event.relative.x * 0.005, -1.0, 1.0)
			view_tilt = clampf(view_tilt + event.relative.y * 0.004, -0.5, 0.6)
		else:
			_mouse = event.position
			_aim(event.position)
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		if event.pressed:
			var turns: float = event.factor if event.factor > 0.0 else 1.0
			_zoom(pow(0.86 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 0.86, turns))
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_turning = event.pressed
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		view_at = Vector3.ZERO
		view_dist = _farthest()
		view_yaw = 0.0
		view_tilt = 0.0
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pressing = event.pressed
		_mouse = event.position
		_aim(event.position)
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_E:
		main.hud.close_panel()
		get_viewport().set_input_as_handled()

func _aim(mp: Vector2) -> void:
	if cam == null:
		return
	var o := cam.project_ray_origin(mp)
	var d := cam.project_ray_normal(mp)
	var plane_y: float = tank.water_root.global_position.y + floor_top
	if absf(d.y) < 0.001:
		return
	var t := (plane_y - o.y) / d.y
	if t <= 0.0:
		return
	var lp: Vector3 = tank.water_root.to_local(o + d * t)
	lp.x = clampf(lp.x, -tank.W * 0.5 + TUBE_R + 0.012, tank.W * 0.5 - TUBE_R - 0.012)
	lp.z = clampf(lp.z, -tank.D * 0.5 + TUBE_R + 0.012, tank.D * 0.5 - TUBE_R - 0.012)
	lp.y = floor_top
	target = tank.push_out_of_decor(lp, TUBE_R)

var _last_p := Vector3.ZERO

func _process(delta: float) -> void:
	if finished:
		return
	_move_view(delta)
	# steer: follow the mouse, a little sluggish like a real tube in water
	var p := siphon.position
	p.x = lerpf(p.x, target.x, clampf(delta * 15.0, 0.0, 1.0))
	p.z = lerpf(p.z, target.z, clampf(delta * 15.0, 0.0, 1.0))
	depth = move_toward(depth, 1.0 if pressing else 0.0, delta * 7.0)
	p.y = floor_top + 0.035 * (1.0 - depth) - 0.022 * depth
	siphon.position = p
	var sucking := pressing and depth > 0.6 and bucket_fill < 1.0
	_combo_t -= delta
	var removed := 0.0
	var touched := []
	if sucking:
		var ix := int((p.x + nx * CELL * 0.5) / CELL)
		var iz := int((p.z + nz * CELL * 0.5) / CELL)
		for dz in range(-3, 4):
			for dx in range(-3, 4):
				var cx := ix + dx
				var cz := iz + dz
				if cx < 0 or cz < 0 or cx >= nx or cz >= nz:
					continue
				var cp := _cell_pos(cx, cz)
				var dist := Vector2(cp.x - p.x, cp.z - p.z).length()
				var reach := 1.0 - smoothstep(TUBE_R + CELL * 0.5, TUBE_R + CELL * 2.0, dist)   # a wide pull
				if reach <= 0.0:
					continue
				var i := cz * nx + cx
				if cells[i] <= 0.0:
					continue
				var take := minf(cells[i], delta * 13.0 * reach)
				cells[i] -= take
				removed += take
				touched.append(i)
				if cells[i] <= start_cells[i] * CLEAN_AT:
					# patch done: the last wisps get sucked away at once, with a little rising "pop"
					removed += cells[i]
					cells[i] = 0.0
					_combo = _combo + 1 if _combo_t > 0.0 else 0
					_combo_t = 1.2
					if _combo < 3 or _combo % 2 == 0:
						Sfx.play("click", -14.0, 0.9 + minf(_combo, 24) * 0.035)
					_twinkle(cp)
		bucket_fill = minf(1.0, bucket_fill + delta * 0.028)
		var dirt_now := clampf(removed / maxf(delta, 0.001) * 0.9, 0.0, 1.0)
		bucket_dirt += dirt_now * delta * 0.028
		intake = lerpf(intake, dirt_now, clampf(delta * 2.5, 0.0, 1.0))
		if not touched.is_empty():
			_update_mulm(touched)
		if not sound.playing:
			sound.play()
	else:
		intake = lerpf(intake, 0.0, clampf(delta * 3.0, 0.0, 1.0))
		if sound.playing and not pressing:
			sound.stop()
	# the brown cloud and tumbling gravel only while the tube is in the gravel
	cloud.position = p + Vector3(0, 0.01, 0)
	cloud.emitting = sucking and intake > 0.08
	var moved := Vector2(p.x - bed.suck_at.x, p.z - bed.suck_at.z).length()
	if moved > 0.0015 and randf() < 0.5:          # the hose cuts through the surface
		tank.splash(Vector3(p.x, 0, p.z), 0.018, minf(moved * 6.0, 0.05))
	bed.suck_at = p
	bed.suck_r = TUBE_R * 0.95 if sucking else 0.0
	if not sucking and depth > 0.3 and p.distance_to(_last_p) > 0.002:
		bed.push(p, TUBE_R + 0.006, 0.03)       # dragged through the gravel without sucking
	_last_p = p
	# water moving through the hose: shift the history along at the flow speed
	if sucking:
		hist_acc += delta * FLOW_SPEED / maxf(hose_len + TUBE_LEN, 0.1) * HIST
		while hist_acc >= 1.0:
			hist_acc -= 1.0
			for k in range(HIST - 1, 0, -1):
				hist[k] = hist[k - 1]
			hist[0] = intake
	for k in range(HIST):
		hist_img.set_pixel(k, 0, Color(hist[k], hist[k], hist[k]))
	hist_tex.update(hist_img)
	var flowing := 1.0 if sucking else 0.0
	for m in [flow_mat, tube_flow_mat]:
		m.set_shader_parameter("flowing", flowing)
		m.set_shader_parameter("tube_frac", TUBE_LEN / maxf(hose_len + TUBE_LEN, 0.1))
	var pts := _hose_points()
	hose.mesh = _tube_mesh(pts, HOSE_R)
	hose_water.mesh = _tube_mesh(pts, HOSE_R * 0.8)
	_build_path(pts)
	if sucking:
		spawn_acc += delta * (6.0 + 70.0 * intake)
		while spawn_acc >= 1.0:
			spawn_acc -= 1.0
			var r := randf()
			if r < 0.12:
				_spawn_bit(2)                  # air bubble
			elif randf() < intake * 1.3:
				_spawn_bit(0)                  # mulm / debris
	_update_bits(delta, sucking)
	_update_bucket(delta)
	# bucket
	bucket_water.visible = bucket_fill > 0.005
	var bh := 0.27 * bucket_fill
	bucket_water.scale = Vector3(1, maxf(bh, 0.001), 1)
	bucket_water.position = bucket_pos + Vector3(0, 0.012 + bh * 0.5, 0)
	var murk := clampf(bucket_dirt / maxf(bucket_fill, 0.01) * 2.2, 0.0, 1.0)
	bucket_mat.albedo_color = Color(0.62, 0.78, 0.82, 0.25).lerp(Color(0.36, 0.26, 0.1, 0.8), murk)
	shown = move_toward(shown, cleaned_fraction() * 100.0, delta * 90.0)
	_update_overlay()
	if sweep > 0.0:
		sweep = maxf(0.0, sweep - delta)
		for i in range(cells.size()):
			if cells[i] > 0.0:
				cells[i] = maxf(0.0, cells[i] - delta * 2.4)
				if cells[i] == 0.0 and randf() < 0.3:
					@warning_ignore("integer_division")
					_twinkle(_cell_pos(i % nx, i / nx))
				if sweep == 0.0:
					cells[i] = 0.0
		_update_mulm()
	if not spotless and start_sum > 0.5 and cleaned_fraction() >= GOOD_ENOUGH:
		spotless = true
		sweep = 0.7
		Sfx.play("achievement", -8.0)
		Game.reputation = minf(100.0, Game.reputation + 0.5)
		Game.emit_signal("notify", "Spotless! The gravel is sparkling clean.", Color(0.6, 1, 0.9))
	if bucket_fill >= 1.0 and not finished and sweep <= 0.0:
		Game.emit_signal("notify", "The bucket is full!", Color(0.7, 0.9, 1))
		main.hud.close_panel()

## Ends the mini-game: dirt removed from the gravel comes off the tank, then fresh water goes in.
func finish() -> void:
	if finished:
		return
	finished = true
	tank.front_glass.visible = true
	if is_instance_valid(bed):
		bed.suck_r = 0.0
	if sound.playing:
		sound.stop()
	if bucket_fill > 0.04:
		var before: float = tank.td.dirt
		var left := 1.0 - cleaned_fraction()
		tank.td.dirt = clampf(start_dirt * left * (1.0 - 0.3 * bucket_fill), 0.0, 100.0)
		tank.td.algae = tank.td.algae * 0.9
		Game.today.water_changes += 1
		Game.track("cleanings")
		tank.refresh_visuals()
		Game.emit_signal("notify", "Gravel vacuumed: dirt %d%% -> %d%%. Topped up with fresh water." % [int(before), int(tank.td.dirt)],
			Color(0.6, 1, 0.7))
	if main.player and main.player.cam:
		main.player.cam.make_current()
	queue_free()

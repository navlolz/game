class_name DyeCloud
extends Node3D
## Medicine spreading in an aquarium, the way dye does. It shoots in with the stream, sinks as a plume because it is a
## little heavier than water and drags water in with it (so it widens and pales), creeps out over the bottom, gets drawn
## into ever thinner threads by the eddies and the filter's current, and in the end is an even tint. That tint (td.dye)
## then slowly goes: light and the filter take it out.
## Nothing is painted in or out: every parcel carries its share of the dose, and what it loses goes into the tint.
## Lives under the tank's water_root and goes on after the minigame is closed.

const MAX := 320
const THREADS := 3               # strands pulled out side by side
const PER_FRAME := 45            # parcels put into the grids each frame
const BLUE := Color(0.03, 0.2, 0.78)
const EVEN := [15.0, 40.0]       # seconds: from when to when a parcel becomes part of the even tint

class Grid:
	var n := Vector3i.ONE
	var cell := 0.03
	var origin := Vector3.ZERO
	var sum := PackedFloat32Array()
	var tex := []                 # what was, what is
	var volume := 1.0

	func _init(size: Vector3, at: Vector3, c: float) -> void:
		cell = c
		n = Vector3i(maxi(3, ceili(size.x / c)), maxi(3, ceili(size.y / c)), maxi(3, ceili(size.z / c)))
		origin = at
		volume = size.x * size.y * size.z
		sum.resize(n.x * n.y * n.z)
		for k in 2:
			var t := ImageTexture3D.new()
			t.create(Image.FORMAT_RH, n.x, n.y, n.z, false, _slices())
			tex.append(t)

	func _slices() -> Array[Image]:
		var out: Array[Image] = []
		var bytes := sum.to_byte_array()
		var one := n.x * n.y * 4
		for z in n.z:
			var im := Image.create_from_data(n.x, n.y, false, Image.FORMAT_RF, bytes.slice(z * one, (z + 1) * one))
			im.convert(Image.FORMAT_RH)
			out.append(im)
		return out

	## A soft ball of dye. Values are how many times stronger than when it is spread evenly through the whole tank.
	func put(p: Vector3, sigma: float, m: float) -> void:
		var s := maxf(sigma / cell, 0.62)
		var q := (p - origin) / cell - Vector3(0.5, 0.5, 0.5)
		var rc := minf(s * 2.1, 3.6)
		var gx := PackedFloat32Array()
		var x0 := maxi(0, ceili(q.x - rc))
		var x1 := mini(n.x - 1, floori(q.x + rc))
		var tot := 0.0
		for x in range(x0, x1 + 1):
			gx.append(exp(-(x - q.x) * (x - q.x) / (2.0 * s * s)))
		var ks := []
		for z in range(maxi(0, ceili(q.z - rc)), mini(n.z - 1, floori(q.z + rc)) + 1):
			for y in range(maxi(0, ceili(q.y - rc)), mini(n.y - 1, floori(q.y + rc)) + 1):
				var g := exp(-((y - q.y) * (y - q.y) + (z - q.z) * (z - q.z)) / (2.0 * s * s))
				ks.append([(z * n.y + y) * n.x, g])
				tot += g
		var sx := 0.0
		for v in gx:
			sx += v
		if tot * sx <= 0.0:
			return
		var w := m * volume / (cell * cell * cell) / (tot * sx)       # nothing gets lost against the glass
		for k in ks:
			var i: int = k[0] + x0
			var g: float = k[1] * w
			for v in gx:
				sum[i] += v * g
				i += 1

	func show() -> void:
		tex.reverse()
		tex[1].update(_slices())
		sum.fill(0.0)

var tank
var parcels := []                # {p, v, m, r, t, th}
var _fine: Grid
var _wide: Grid                  # for what has spread far already
var _box: MeshInstance3D
var _mat: ShaderMaterial
var _threads: MultiMesh
var _at := 0
var _blend := 1.0
var _took := 6.0
var _round := 0
var _n := 0
var _gone := 0.0

func setup(t) -> void:
	tank = t
	t.dye_cloud = self
	var low: float = tank.floor_y()
	var size := Vector3(tank.W - 0.02, tank.water_h - low, tank.D - 0.02)
	var at := Vector3(-size.x * 0.5, low, -size.z * 0.5)
	var c := maxf(0.024, pow(size.x * size.y * size.z / 11000.0, 1.0 / 3.0))
	_fine = Grid.new(size, at, c)
	_wide = Grid.new(size, at, c * 2.8)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/dye_cloud.gdshader")
	_mat.render_priority = -2
	_mat.set_shader_parameter("half_size", size * 0.5)
	_mat.set_shader_parameter("fine_size", Vector3(_fine.n) * _fine.cell)
	_mat.set_shader_parameter("wide_size", Vector3(_wide.n) * _wide.cell)
	_mat.set_shader_parameter("color", BLUE)
	var b := BoxMesh.new()
	b.size = size
	_box = MeshInstance3D.new()
	_box.mesh = b
	_box.material_override = _mat
	_box.position = at + size * 0.5
	_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_box.visible = false
	add_child(_box)
	_threads = MultiMesh.new()
	_threads.transform_format = MultiMesh.TRANSFORM_3D
	_threads.use_colors = true
	var q := QuadMesh.new()
	q.size = Vector2.ONE
	_threads.mesh = q
	_threads.instance_count = MAX
	_threads.visible_instance_count = 0
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = _threads
	mi.custom_aabb = AABB(at, size)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mt := ShaderMaterial.new()
	mt.shader = preload("res://shaders/dye_thread.gdshader")
	mt.render_priority = -1
	mt.set_shader_parameter("color", BLUE)
	mi.material_override = mt
	add_child(mi)

## m = this much of a whole dose, going in here at this speed.
func add(at: Vector3, v: Vector3, m: float) -> void:
	if parcels.size() >= MAX:
		parcels[0].m += m
		return
	_n += 1
	parcels.append({"p": at + Vector3(randfn(0, 0.0035), 0, randfn(0, 0.0035)), "v": v, "m": m, "r": 0.0045, "t": 0.0, "th": _n % THREADS})

## The dye that is still in clouds and threads, in doses.
func loose() -> float:
	var s := 0.0
	for q in parcels:
		s += q.m * _own(q)
	return s

static func _own(q: Dictionary) -> float:
	return 1.0 - smoothstep(EVEN[0], EVEN[1], q.t)

func _process(delta: float) -> void:
	delta = minf(delta, 0.05)
	if not parcels.is_empty():
		_gone = 0.0
	if parcels.is_empty():
		_threads.visible_instance_count = 0
		_gone += delta
		if _gone > 1.0 and not has_meta("pouring"):
			queue_free()
			return
	_flow(delta)
	_fill()
	_strands()
	_mat.set_shader_parameter("lamp", 1.0 if tank.lamp_on() else 0.16)

## Two sets of steady rollers (ABC flow): it has no sources, and it stretches and folds whatever is in it.
static func _eddies(p: Vector3, t: float) -> Vector3:
	var a := p * 23.0 + Vector3(t * 0.21, -t * 0.16, t * 0.13)
	var b := p * 67.0 + Vector3(-t * 0.5, t * 0.37, t * 0.44)
	return Vector3(sin(a.z) + cos(a.y), sin(a.x) + cos(a.z), sin(a.y) + cos(a.x)) * 0.0105 \
		+ Vector3(sin(b.z) + cos(b.y), sin(b.x) + cos(b.z), sin(b.y) + cos(b.x)) * 0.0048

var _lo := Vector3.INF
var _hi := Vector3.INF
func _flow(delta: float) -> void:
	_round += 1
	var low: float = tank.floor_y()
	var time := Time.get_ticks_msec() * 0.001 if not Engine.is_editor_hint() else 0.0
	var mid := Vector3.ZERO
	var near := 0
	for q in parcels:
		if q.p.y < low + 0.06:
			mid += q.p
			near += 1
	if near > 0:
		mid /= near
	var swimmers := []
	for f in tank.fish_nodes:
		if is_instance_valid(f) and not f.data.dead and f.vel.length() > 0.015:
			swimmers.append(f)
	var to_tint := 0.0
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for i in range(parcels.size() - 1, -1, -1):
		var q: Dictionary = parcels[i]
		var was := _own(q)
		q.t += delta
		var p: Vector3 = q.p
		var r: float = q.r
		# heavier than water as long as it is strong: the wider it gets the slower it sinks
		# (and it doesn't sink as one lump: water peels off the outside of the plume and leaves it hanging as wisps)
		if not q.has("heavy"):
			q["heavy"] = lerpf(0.12, 1.0, sqrt(randf()))
		var sink: float = 0.17 * q.heavy * pow(minf(1.0, 0.012 / r), 0.9)
		var up := clampf((p.y - low - 0.012) / 0.05, 0.0, 1.0)
		var go: Vector3 = tank.flow_at(p) * 0.55 + _eddies(p, time) * clampf(q.t * 0.8, 0.15, 1.0)
		go.y -= sink * up * (1.0 - 0.75 * smoothstep(4.0, 14.0, q.t))
		if up < 1.0 and r < 0.09:            # it can't go lower: it creeps out over the bottom
			var out := (p - mid) * Vector3(1, 0, 1)
			go += out.normalized() * (0.022 * (1.0 - up) * minf(1.0, 0.03 / r))
		if (i + _round) % 6 == 0:             # a fish swims through and takes some along
			for f in swimmers:
				var d: float = f.position.distance_to(p)
				if d < f.L * 0.8:
					q.v += f.vel * 0.7 * (1.0 - d / (f.L * 0.8))
		q.v = (q.v as Vector3).lerp(go, 1.0 - exp(-delta * (4.5 if q.t < 1.0 else 2.2)))
		p += q.v * delta
		q.r = minf(r + (0.07 * q.v.length() + 0.0019 + 0.0011 * minf(q.t * 0.2, 1.5)) * delta, 0.3)
		p.x = clampf(p.x, -tank.W * 0.5 + 0.014, tank.W * 0.5 - 0.014)
		p.z = clampf(p.z, -tank.D * 0.5 + 0.014, tank.D * 0.5 - 0.014)
		p.y = clampf(p.y, low + minf(0.024, 0.004 + q.r * 0.6), tank.water_h - 0.004)
		q.p = p
		lo = lo.min(p - Vector3.ONE * q.r * 1.3)
		hi = hi.max(p + Vector3.ONE * q.r * 1.3)
		var now := _own(q)
		to_tint += q.m * (was - now)
		if now <= 0.0:
			parcels.remove_at(i)
	if lo.x < hi.x:                          # the picture only looks where there is any
		_lo = _lo.lerp(lo, 1.0 - exp(-delta * 4.0)).min(lo) if _lo != Vector3.INF else lo
		_hi = _hi.lerp(hi, 1.0 - exp(-delta * 4.0)).max(hi) if _hi != Vector3.INF else hi
		_mat.set_shader_parameter("lo", _lo - _box.position - Vector3.ONE * 0.05)
		_mat.set_shader_parameter("hi", _hi - _box.position + Vector3.ONE * 0.05)
	if to_tint > 0.0:
		tank.td["dye"] = minf(1.5, float(tank.td.get("dye", 0.0)) + to_tint)
		tank.med_tint = minf(1.0, tank.td.dye)

## A few parcels a frame; when all are in, the picture moves on to the new state.
func _fill() -> void:
	_blend = minf(1.0, _blend + 1.0 / maxf(_took, 1.0))
	_mat.set_shader_parameter("blend", _blend)
	var stop := mini(_at + PER_FRAME, parcels.size())
	while _at < stop:
		var q: Dictionary = parcels[_at]
		var m: float = q.m * _own(q) * smoothstep(0.009, 0.026, q.r)
		if m > 0.0:
			var far := smoothstep(_fine.cell * 1.8, _fine.cell * 3.2, q.r)
			if far < 1.0:
				_fine.put(q.p, q.r * 0.62, m * (1.0 - far))
			if far > 0.0:
				_wide.put(q.p, q.r * 0.62, m * far)
		_at += 1
	if _at >= parcels.size() and _blend >= 1.0:
		_took = maxf(4.0, ceilf(parcels.size() / float(PER_FRAME)) + 1.0)
		_fine.show()
		_wide.show()
		_mat.set_shader_parameter("fine0", _fine.tex[0])
		_mat.set_shader_parameter("fine1", _fine.tex[1])
		_mat.set_shader_parameter("wide0", _wide.tex[0])
		_mat.set_shader_parameter("wide1", _wide.tex[1])
		_blend = 0.0
		_mat.set_shader_parameter("blend", 0.0)
		_at = 0
		_box.visible = true

## The young dye, thinner than the grid can show: strands from each parcel to the one that followed it.
func _strands() -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var eye := to_local(cam.global_position)
	var last := {}
	var n := 0
	for q in parcels:
		var k: float = 1.0 - smoothstep(0.012, 0.032, q.r)
		var prev = last.get(q.th)
		last[q.th] = q
		if prev == null or k <= 0.0 or n >= MAX:
			continue
		var way: Vector3 = q.p - prev.p
		var long := way.length()
		if long > 0.07 or long < 0.0002:
			continue
		var mid: Vector3 = (q.p + prev.p) * 0.5
		var side := way.cross(eye - mid)
		if side.length() < 1e-7:
			continue
		var wide: float = (q.r + prev.r) * 1.5
		side = side.normalized()
		# the same dye pulled out over a longer stretch is paler
		var a: float = clampf(q.m * 200.0 * 0.0065 / maxf(long + 0.006, 0.004) * pow(0.009 / maxf(q.r, 0.006), 1.3), 0.0, 1.0) * k * minf(1.0, q.t * 14.0)
		var x := way / long
		_threads.set_instance_transform(n, Transform3D(Basis(x * (long + wide * 0.5), side * wide, x.cross(side)), mid))
		_threads.set_instance_color(n, Color(1, 1, 1, a * 0.8))
		n += 1
	_threads.visible_instance_count = n

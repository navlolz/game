class_name WaterSim
extends Node
## Real waves on the water of the aquarium in front of you, worked out by the graphics card.
## Short ripples on water (1 to 4 cm long, held by surface tension and gravity together) all travel at nearly the
## same speed, 23 to 28 cm/s, so the plain wave equation describes them well. Whatever touches the water sends
## them out: the filter's outflow, bubbles, food, lips, tails and tubes. They run through each other and
## bounce off the glass, and everything that depends on the surface sees them: its mirror image from below, the
## lamp's reflection from above and the net of light on the gravel.

const NEAR := 1.7                 # metres past the tank's end
const CELL := 0.0105
const PUSH := 4.5
const STEP := preload("res://shaders/water_step.gdshader")
const SHAPE := preload("res://shaders/water_shape.gdshader")
const CTL := ["wave_map", "wave_at", "wave_size", "wave_on"]

var main
var tank                          # the one being simulated
var on := 0.0
var drops := []                   # waiting: [x, z, radius, push]
var _vp: Array[SubViewport] = []
var _mat: Array[ShaderMaterial] = []
var _turn := 0
var _look := 0.0
var _spawn := 0.0
var _set := []                    # shader materials that look at the water

func _ready() -> void:
	for i in range(3):
		var vp := SubViewport.new()
		vp.disable_3d = true
		vp.transparent_bg = true
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_NEVER if i < 2 else SubViewport.CLEAR_MODE_ALWAYS
		var r := ColorRect.new()
		var m := ShaderMaterial.new()
		m.shader = STEP if i < 2 else SHAPE
		r.material = m
		vp.add_child(r)
		add_child(vp)
		_vp.append(vp)
		_mat.append(m)
	_mat[0].set_shader_parameter("prev", _vp[1].get_texture())
	_mat[1].set_shader_parameter("prev", _vp[0].get_texture())

## Something touched the water of tank t at p (water_root space): r = how wide, power = how hard (m/s).
func splash(t, p: Vector3, r: float, power: float) -> void:
	if t == tank and drops.size() < 40:
		drops.append([clampf(p.x + t.W * 0.5, 0.0, t.W), clampf(p.z + t.D * 0.5, 0.0, t.D), maxf(r, CELL * 1.5), power * PUSH])

func _pick() -> void:
	var best = null
	if float(Sfx.gfx.get("effects", 1.0)) > 0.4:           # not on Low graphics
		var bd := NEAR
		for t in main.tanks:
			if is_instance_valid(t) and t.cam_d < bd - (0.4 if t != tank else 0.0):
				bd = t.cam_d + (0.4 if t != tank else 0.0)
				best = t
	if best != tank:
		_let_go()
		if best != null:
			_take(best)

func _take(t) -> void:
	tank = t
	on = 0.0
	drops.clear()
	var cells := Vector2i(clampi(int(t.W / CELL), 24, 220), clampi(int(t.D / CELL), 16, 110))
	for i in range(3):
		_vp[i].size = cells
		(_vp[i].get_child(0) as ColorRect).size = Vector2(cells)
		_mat[i].set_shader_parameter("cells", Vector2(cells))
		_mat[i].set_shader_parameter("size", Vector2(t.W, t.D))
	_still = 4

var _drawn := -1
var _still := 0                   # steps left of wiping the slate clean

func _let_go() -> void:
	for m in _set:
		if m != null:
			m.set_shader_parameter("wave_on", 0.0)
	_set.clear()
	tank = null

func _bind() -> void:
	var g: Transform3D = tank.global_transform
	var at := Vector4(g.origin.x, g.origin.z, g.basis.x.x, g.basis.x.z)
	at.w = -at.w
	_set = [tank._surf_mat, tank._mirror_mat, tank._sub_mat]
	if tank.bed:
		_set.append(tank.bed.mat)
		_set.append(tank.bed.under_mat)
	for m in _set:
		if m != null:
			m.set_shader_parameter("wave_map", _vp[2].get_texture())
			m.set_shader_parameter("wave_at", at)
			m.set_shader_parameter("wave_size", Vector2(tank.W, tank.D))
			m.set_shader_parameter("wave_on", on)

func _process(delta: float) -> void:
	if tank != null and not is_instance_valid(tank):
		tank = null
		_set.clear()
	_look -= delta
	if _look <= 0.0:
		_look = 0.25
		_pick()
		if tank != null:
			_bind()
	if tank == null:
		return
	if on < 1.0 and _still <= 0:
		on = minf(1.0, on + delta * 2.5)
		for m in _set:
			if m != null:
				m.set_shader_parameter("wave_on", on)
	var drawn := Engine.get_frames_drawn()
	if drawn == _drawn:                 # nothing is being drawn (window minimised): the water waits too
		drops.clear()
		return
	_drawn = drawn
	_stir(delta)
	var take := drops.slice(0, 10)
	drops = drops.slice(10)
	var list := PackedVector4Array()
	list.resize(10)
	for i in range(take.size()):
		var d: Array = take[i]
		list[i] = Vector4(d[0], d[1], d[2], d[3])
	_turn = 1 - _turn
	var m := _mat[_turn]
	m.set_shader_parameter("dt", clampf(delta, 0.004, 0.024))
	m.set_shader_parameter("speed", 0.25)
	m.set_shader_parameter("drops", list)
	m.set_shader_parameter("drop_n", take.size())
	m.set_shader_parameter("wipe", 1.0 if _still > 0 else 0.0)
	_still -= 1
	_vp[_turn].render_target_update_mode = SubViewport.UPDATE_ONCE
	_mat[2].set_shader_parameter("prev", _vp[_turn].get_texture())
	_vp[2].render_target_update_mode = SubViewport.UPDATE_ONCE

## What keeps the water moving by itself.
func _stir(delta: float) -> void:
	var t = tank
	_spawn += delta
	while _spawn > 0.034:
		_spawn -= 0.034
		if t.flow_power > 0.0 and t._powered:
			var s: Vector3 = t.flow_src
			var falls: bool = int(t.td.filter) == 2                 # a hang-on filter pours: the liveliest
			var x: float = s.x + randf_range(-1, 1) * maxf(t.flow_halfw, 0.035 if falls else 0.012)
			splash(t, Vector3(x, 0, s.z + randf_range(0.0, 0.03)), randf_range(0.012, 0.02), randf_range(-0.05, 0.03) * (1.0 if falls else 0.45))
		if t.td.air and t._powered and randf() < 0.5:                 # bubbles bursting above the air stone
			splash(t, Vector3(-t.W * 0.3 + randf_range(-0.02, 0.02), 0, -t.D * 0.3 + randf_range(-0.02, 0.02)), 0.014, randf_range(0.01, 0.035))
	for f in t.fish_nodes:
		if not is_instance_valid(f) or f.data.dead:
			continue
		var deep: float = t.water_h - f.position.y
		if deep < f.L * 0.5 + 0.025:                       # a back just under the surface pushes up a wake
			var v: float = Vector2(f.vel.x, f.vel.z).length()
			if v > 0.05 and randf() < delta * 22.0:
				splash(t, f.position, clampf(f.L * 0.25, 0.013, 0.05), minf(v * 0.1, 0.05) * (1.0 - deep / (f.L * 0.5 + 0.03)))

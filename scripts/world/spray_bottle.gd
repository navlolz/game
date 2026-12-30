class_name SprayBottle
extends Node3D
## The spray bottle at the repair bench: warm soapy water that softens gunk, and rinses the suds off again. The nozzle
## points to -X at the origin, the bottle hangs below it, about 25 cm tall.

const PUMP := 0.34           # seconds between squeezes while you hold it
var trigger: Node3D
var _t := 0.0
var _squeeze := 0.0
var _hiss: AudioStreamPlayer
var _patter: AudioStreamPlayer      # the water on the part
var power := 0.0             # how hard it comes out right now

func _ready() -> void:
	var g := Pen.new()
	var white := Color(0.93, 0.93, 0.91)
	var blue := Color(0.07, 0.38, 0.52)
	# the head: nozzle, barrel, a hood over the back, the collar that screws on
	g.at = Transform3D(Basis(Vector3(0, 0, 1), PI * 0.5), Vector3(0.012, 0, 0))
	g.lathe([[0, 0.012], [0.0055, 0.012], [0.0075, 0.009], [0.0075, 0.0], [0.0, 0.0]], Color(0.95, 0.5, 0.12), 24, 1.0, 8, 0.0008)
	g.at = Transform3D.IDENTITY
	g.box(Vector3(0.05, 0.017, 0.016), Vector3(0.036, 0.001, 0), blue, 0.005)
	g.box(Vector3(0.028, 0.026, 0.021), Vector3(0.061, -0.004, 0), blue, 0.007)
	g.at = Transform3D(Basis.IDENTITY, Vector3(0.058, 0, 0))
	g.lathe([[0.0, -0.05], [0.0145, -0.05], [0.015, -0.047], [0.015, -0.031], [0.012, -0.027], [0.0095, -0.015], [0.0, -0.015]], blue, 32, 1.0, 26, 0.0007)
	g.commit(self, RepairBuild.clean_mat(0.35))
	# the bottle, with the water you can see in it and the dip tube
	var shape := [[0.0, -0.235], [0.031, -0.235], [0.0345, -0.231], [0.0345, -0.15], [0.032, -0.13], [0.024, -0.105], [0.0175, -0.085], [0.0145, -0.068], [0.0135, -0.05]]
	var glass := Pen.new()
	glass.at = Transform3D(Basis.IDENTITY, Vector3(0.058, 0, 0))
	glass.lathe(shape, Color(0.85, 0.93, 0.95, 0.24), 40)
	var gm := StandardMaterial3D.new()
	gm.vertex_color_use_as_albedo = true
	gm.vertex_color_is_srgb = true
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.18
	gm.render_priority = 2
	glass.commit(self, gm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var w := Pen.new()
	w.at = Transform3D(Basis.IDENTITY, Vector3(0.058, 0, 0))
	w.lathe([[0.0, -0.233], [0.030, -0.233], [0.033, -0.229], [0.033, -0.151], [0.0305, -0.132], [0.0275, -0.124], [0.0, -0.124]], Color(0.32, 0.72, 0.86, 0.5), 32)
	var wm: StandardMaterial3D = gm.duplicate()
	wm.render_priority = 1
	w.commit(self, wm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var d := Pen.new()
	d.tube([Vector3(0.058, -0.045, 0), Vector3(0.056, -0.14, 0), Vector3(0.048, -0.226, 0)], 0.0022, white, 10)
	# its label: a band with a drop on it
	d.at = Transform3D(Basis.IDENTITY, Vector3(0.058, 0, 0))
	d.lathe([[0.0349, -0.216], [0.0351, -0.214], [0.0351, -0.166], [0.0349, -0.164]], white, 40)
	d.lathe([[0.0353, -0.176], [0.0353, -0.170]], Color(0.95, 0.5, 0.12), 40)
	d.commit(self, RepairBuild.clean_mat(0.5))
	var t := Mk.label(self, "SOAPY\nWATER", 30, Vector3(0.058, -0.196, 0.0357), Color(0.07, 0.3, 0.42))
	t.outline_size = 0
	t.pixel_size = 0.00042
	t.double_sided = false
	# the trigger swings under the barrel
	trigger = Node3D.new()
	trigger.position = Vector3(0.03, -0.007, 0)
	add_child(trigger)
	var q := Pen.new()
	q.tube([Vector3(0, 0, 0), Vector3(-0.004, -0.012, 0), Vector3(-0.002, -0.026, 0), Vector3(-0.007, -0.04, 0)], [0.0045, 0.0048, 0.0044, 0.0038], Color(0.95, 0.5, 0.12), 14)
	q.commit(trigger, RepairBuild.clean_mat(0.35))
	_hiss = _sound(1.65)
	_patter = _sound(1.1)
	visible = false

func _sound(pitch: float) -> AudioStreamPlayer:
	var a := AudioStreamPlayer.new()
	a.bus = "SFX"
	a.stream = Sfx.sounds.get("run_water")
	a.volume_db = -80.0
	a.pitch_scale = pitch
	add_child(a)
	return a

## Every frame. on = you hold it, hits = share of the water that lands on the part. The spray goes on for as long as you
## hold it, a little stronger with every squeeze.
func work(delta: float, on: bool, hits: float) -> float:
	_t = _t + delta if on else 0.0
	var pump := 0.5 + 0.5 * cos(_t / PUMP * TAU)
	power = move_toward(power, (0.72 + 0.28 * pump) if on else 0.0, delta * 9.0)
	_squeeze = move_toward(_squeeze, (0.55 + 0.45 * pump) if on else 0.0, delta * 8.0)
	trigger.rotation.z = 0.5 * _squeeze
	# the running-water recording: higher and very soft for the nozzle, and lower where it lands
	_level(_hiss, power * 0.1, delta)
	_level(_patter, power * hits * 0.13, delta)
	return power

func _level(a: AudioStreamPlayer, to: float, delta: float) -> void:
	if a.stream == null:
		return
	var v := move_toward(db_to_linear(a.volume_db), to, delta * 0.9)
	a.volume_db = linear_to_db(maxf(0.0001, v))
	if v > 0.001 and not a.playing:
		a.play(randf() * 2.0)
	elif v <= 0.001 and a.playing:
		a.stop()

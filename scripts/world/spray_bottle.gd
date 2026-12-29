class_name SprayBottle
extends Node3D
## The spray bottle at the repair bench: warm soapy water that softens gunk, and rinses the suds off again. The nozzle
## points to -X at the origin, the bottle hangs below it, about 25 cm tall.

const PUMP := 0.3            # seconds between squeezes while you hold it
var trigger: Node3D
var mist: CPUParticles3D
var _t := 0.0
var _squeeze := 0.0
var _hiss: AudioStreamPlayer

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
	mist = CPUParticles3D.new()
	mist.amount = 90
	mist.lifetime = 0.26
	mist.emitting = false
	mist.local_coords = false
	mist.direction = Vector3(-1, 0, 0)
	mist.spread = 13.0
	mist.gravity = Vector3(0, -0.5, 0)
	mist.scale_amount_min = 0.3
	mist.scale_amount_max = 1.2
	add_child(mist)
	_hiss = AudioStreamPlayer.new()
	_hiss.bus = "SFX"
	_hiss.stream = Sfx.sounds.get("run_water")
	_hiss.volume_db = -80.0
	add_child(_hiss)
	visible = false

## Every frame. True at the moment a squirt leaves the nozzle. far = how far away the part is, in the bench's space.
func work(delta: float, on: bool, far: float) -> bool:
	_t -= delta
	_squeeze = move_toward(_squeeze, 0.0, delta * 5.0)
	var shot := on and _t <= 0.0
	if shot:
		_t = PUMP
		_squeeze = 1.0
		if _hiss.stream != null and not _hiss.playing:
			_hiss.play(randf() * 2.0)
	trigger.rotation.z = 0.5 * sin(_squeeze * PI)
	var s := scale.x
	mist.emitting = on and _squeeze > 0.35
	mist.initial_velocity_min = far / mist.lifetime * 0.85
	mist.initial_velocity_max = far / mist.lifetime * 1.15
	if mist.mesh == null or absf(float(mist.mesh.get_meta("s")) - s) > s * 0.15:
		var m := SphereMesh.new()
		m.radius = 0.0016 * s
		m.height = 0.0032 * s
		m.radial_segments = 6
		m.rings = 3
		m.material = Mk.clear_mat(Color(0.93, 0.98, 1.0, 0.5))
		m.set_meta("s", s)
		mist.mesh = m
	# a soft breath with every squeeze: the running-water recording, higher and swelling in and out
	_hiss.pitch_scale = 1.65
	_hiss.volume_db = linear_to_db(maxf(0.0001, 0.16 * sin(clampf(_squeeze, 0.0, 1.0) * PI)))
	if not on and _squeeze <= 0.0 and _hiss.playing:
		_hiss.stop()
	return shot

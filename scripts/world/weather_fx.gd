extends Node
## Weather you can see and hear: rain streaks with wind, splashes on the ground, wet streets with
## puddles and ripples, raindrops running down the store windows, fog, lightning with thunder, and
## the sound of rain - clear outside, a muffled drumming on the roof when you're inside.
## main.gd calls update() every frame after the daylight has been set.

const STREAK_SHADER := preload("res://shaders/rain_streak.gdshader")
const SPLASH_SHADER := preload("res://shaders/rain_splash.gdshader")
const RATE := 22050

var main
var rain_p: CPUParticles3D
var splash_p: CPUParticles3D
var streak_mat: ShaderMaterial
var splash_mat: ShaderMaterial
var wet := -1.0               # 0 dry .. 1 soaked; dries slowly after the rain stops
var flash := 0.0
var _flash_seq: Array = []    # [seconds from now, brightness]
var _bolt_t := 5.0
var _bolt_vis := 0.0
var _thunder_q: Array = []    # [seconds from now, volume db, variant]
var _fog_in := 1.0
var _day := -1

# rain sound: two long loops of different lengths built from thousands of single drops, so the
# mix never repeats audibly; generated a slice per frame so the game never hitches
var _bus := -1
var _lowpass: AudioEffectLowPassFilter
var _beds: Array = []         # AudioStreamPlayer
var _gen: Array = []          # pending jobs: {buf, drops_left, kind, ...}
var _thunder: Array = []      # AudioStreamWAV
var _thunder_gen_started := false
var _rain_vol := 0.0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.randomize()

# ------------------------------------------------------------------ per frame
func update(delta: float) -> void:
	var wx: Dictionary = Game.wx()
	var rain := Game.rain_now()
	var fx := float(Sfx.gfx.get("effects", 1.0))
	var day := float(main.sky_mat.get_shader_parameter("day"))
	# wetness follows the rain in game time: soaks in ~20 game minutes, dries over ~2 hours
	var target := 1.0 if rain > 0.05 else 0.0
	if Game.day != _day:
		_day = Game.day
		wet = -1.0                                   # the street dried (or soaked) overnight
	if wet < 0.0:
		wet = target if rain > 0.05 or float(wx.get("rain", 0.0)) > 0.0 else 0.0
	var gm := delta / maxf(Game.sec_per_game_min, 0.01)
	wet = move_toward(wet, target, gm * (1.0 / 20.0 if target > wet else 1.0 / 120.0))
	var sky_tint := Color(0.5, 0.53, 0.58) * (0.06 + 0.94 * day) + Color(0.7, 0.75, 1.0) * flash
	for m in main.outdoor_mats:
		m.set_shader_parameter("wet", wet)
		m.set_shader_parameter("rain", rain)
		m.set_shader_parameter("sky_tint", sky_tint)
	if main.window_rain_mat:
		main.window_rain_mat.set_shader_parameter("wet", clampf(maxf(wet * 0.7, rain * 1.2), 0.0, 1.0))
		main.window_rain_mat.set_shader_parameter("rain", rain)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var inside := cam != null and cam.global_position.z < 6.05 and cam.global_position.z > -12.5
	_update_particles(rain, fx, day, cam, wx)
	_update_fog(cam, inside, day)
	_update_lightning(delta, wx, rain, inside)
	_update_sound(delta, rain, inside)

func _update_particles(rain: float, fx: float, day: float, cam: Camera3D, wx: Dictionary) -> void:
	var show := rain > 0.01 and fx > 0.0
	if not show:
		if rain_p:
			rain_p.emitting = false
			rain_p.visible = false
			splash_p.emitting = false
			splash_p.visible = false
		return
	if rain_p == null:
		_make_particles(fx)
	var storm := wx.has("bolt")
	var lean := Vector2(0.14, 0.04) if storm else Vector2(0.05, 0.01)
	rain_p.direction = Vector3(lean.x, -1, lean.y)
	streak_mat.set_shader_parameter("lean", lean)
	var bright := 0.42 + 0.45 * day + flash * 0.8
	streak_mat.set_shader_parameter("brightness", bright)
	streak_mat.set_shader_parameter("density", clampf(rain * 1.1, 0.05, 1.0))
	splash_mat.set_shader_parameter("brightness", bright * 0.9)
	splash_mat.set_shader_parameter("density", clampf(rain * 1.1, 0.05, 1.0))
	rain_p.visible = true
	rain_p.emitting = true
	splash_p.visible = true
	splash_p.emitting = true
	if cam:
		var c := cam.global_position
		# rain only falls outside: never behind the store front (z 6.1)
		rain_p.global_position = Vector3(c.x, c.y + 6.5, maxf(c.z, 6.4 + 10.0))
		splash_p.global_position = Vector3(c.x, 0.0, clampf(c.z, 6.4 + 8.0, 14.4))

func _make_particles(fx: float) -> void:
	rain_p = CPUParticles3D.new()
	rain_p.amount = int(3200 * clampf(fx, 0.3, 1.0))
	rain_p.lifetime = 0.95
	rain_p.local_coords = false
	rain_p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain_p.emission_box_extents = Vector3(13, 0.5, 10)
	rain_p.direction = Vector3(0.05, -1, 0)
	rain_p.spread = 1.5
	rain_p.initial_velocity_min = 11.0
	rain_p.initial_velocity_max = 14.0
	rain_p.gravity = Vector3(0, -4, 0)
	rain_p.preprocess = 1.0
	var q := QuadMesh.new()
	q.size = Vector2(0.016, 0.6)
	streak_mat = ShaderMaterial.new()
	streak_mat.shader = STREAK_SHADER
	q.material = streak_mat
	rain_p.mesh = q
	rain_p.visibility_aabb = AABB(Vector3(-16, -20, -14), Vector3(32, 24, 28))
	add_child(rain_p)
	splash_p = CPUParticles3D.new()
	splash_p.amount = int(1100 * clampf(fx, 0.3, 1.0))
	splash_p.lifetime = 0.38
	splash_p.local_coords = false
	splash_p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	splash_p.emission_box_extents = Vector3(12, 0.0, 8)
	splash_p.gravity = Vector3.ZERO
	splash_p.initial_velocity_min = 0.0
	splash_p.initial_velocity_max = 0.0
	splash_p.preprocess = 0.5
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.16, 0.16)
	splash_mat = ShaderMaterial.new()
	splash_mat.shader = SPLASH_SHADER
	pm.material = splash_mat
	splash_p.mesh = pm
	splash_p.visibility_aabb = AABB(Vector3(-14, -1, -10), Vector3(28, 2, 20))
	add_child(splash_p)

## Fog: thick outside on foggy and rainy days, but thin inside the store so the shop stays crisp
## (exponential fog, which also works in the browser renderer).
func _update_fog(cam: Camera3D, inside: bool, day: float) -> void:
	var f := Game.fog_now()
	var env: Environment = main.env
	if f < 0.01:
		env.fog_enabled = false
		return
	env.fog_enabled = true
	env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	var target := 0.12 if inside else 1.0
	if cam:
		_fog_in = lerpf(_fog_in, target, 0.08)
	env.fog_density = 0.05 * f * f * _fog_in + 0.006 * f * _fog_in
	env.fog_light_color = Color(0.64, 0.67, 0.71) * (0.1 + 0.9 * day) + Color(0.6, 0.65, 0.8) * flash * 0.4
	env.fog_light_energy = 1.0
	env.fog_sun_scatter = 0.0
	env.fog_sky_affect = clampf(f * 0.9, 0.0, 0.9)
	env.fog_height_density = 0.0
	env.fog_aerial_perspective = 0.0

# ------------------------------------------------------------------ lightning
func _update_lightning(delta: float, wx: Dictionary, rain: float, inside: bool) -> void:
	if wx.has("bolt") and rain > 0.3:
		_bolt_t -= delta
		if _bolt_t <= 0.0:
			strike()
	# the flash sequence: quick flickers that fade
	var peak := 0.0
	for i in range(_flash_seq.size() - 1, -1, -1):
		_flash_seq[i][0] -= delta
		if _flash_seq[i][0] <= 0.0:
			peak = maxf(peak, _flash_seq[i][1])
			_flash_seq.remove_at(i)
	flash = maxf(flash - delta * 6.0, peak)
	_bolt_vis = maxf(_bolt_vis - delta * 5.0, 0.0) if peak <= 0.0 else _bolt_vis
	main.sky_mat.set_shader_parameter("flash", flash)
	main.sky_mat.set_shader_parameter("bolt", _bolt_vis * flash)
	if flash > 0.001:
		main.env.ambient_light_energy += flash * (0.7 if inside else 1.4)
		main.sun.light_energy += flash * 2.2
		main.sun.light_color = main.sun.light_color.lerp(Color(0.8, 0.85, 1.0), clampf(flash, 0.0, 1.0))
	for i in range(_thunder_q.size() - 1, -1, -1):
		_thunder_q[i][0] -= delta
		if _thunder_q[i][0] <= 0.0:
			var t: Array = _thunder_q[i]
			_thunder_q.remove_at(i)
			if _thunder.size() > int(t[2]):
				Sfx.play_stream(_thunder[int(t[2])], float(t[1]) - (7.0 if inside else 0.0), randf_range(0.85, 1.05))

## One lightning strike: 1-3 flickers, maybe a visible bolt, thunder after a delay (closer = sooner
## and louder, with a sharp crack).
func strike() -> void:
	_bolt_t = randf_range(8.0, 24.0)
	if not _thunder_gen_started:
		_start_thunder_gen()
	var n := randi_range(1, 3)
	var t := 0.0
	for k in range(n):
		_flash_seq.append([t, randf_range(0.55, 1.0) if k == 0 else randf_range(0.3, 0.9)])
		t += randf_range(0.07, 0.18)
	if randf() < 0.65:
		_bolt_vis = 1.0
		main.sky_mat.set_shader_parameter("bolt_at", Vector2(randf_range(-PI, PI), randf() * 10.0))
	else:
		_bolt_vis = 0.0
		main.sky_mat.set_shader_parameter("bolt_at", Vector2(randf_range(-PI, PI), randf() * 10.0))
	var delay := randf_range(0.3, 4.0)
	var close := delay < 1.2
	_thunder_q.append([delay, lerpf(-2.0, -12.0, delay / 4.0), 0 if close else randi_range(1, 2)])

# ------------------------------------------------------------------ sound
func _update_sound(delta: float, rain: float, inside: bool) -> void:
	_step_gen()
	var want := rain > 0.01
	if want and _beds.is_empty() and _gen.is_empty():
		_start_bed_gen()
	if _beds.is_empty():
		return
	_rain_vol = move_toward(_rain_vol, rain if want else 0.0, delta * 0.5)
	var db := linear_to_db(maxf(_rain_vol, 0.0001)) + (-4.0 if inside else 0.0)
	for i in range(_beds.size()):
		var p: AudioStreamPlayer = _beds[i]
		p.volume_db = db - 6.0 - 3.0 * i
		if _rain_vol > 0.002 and not p.playing:
			p.play(randf() * 3.0)
		elif _rain_vol <= 0.002 and p.playing:
			p.stop()
	# inside, the rain is a dull drumming on the roof
	if _lowpass:
		_lowpass.cutoff_hz = lerpf(_lowpass.cutoff_hz, 700.0 if inside else 9000.0, 0.1)

func _ensure_bus() -> void:
	_bus = AudioServer.get_bus_index("Rain")
	if _bus < 0:
		AudioServer.add_bus()
		_bus = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bus, "Rain")
		AudioServer.set_bus_send(_bus, "SFX")
		AudioServer.add_bus_effect(_bus, AudioEffectLowPassFilter.new())
	_lowpass = AudioServer.get_bus_effect(_bus, 0) as AudioEffectLowPassFilter

## Drop "templates": tiny ticks (drops on the pavement) and rounder plinks (drops into puddles).
var _ticks: Array = []
var _plinks: Array = []
func _make_templates() -> void:
	for k in range(14):
		var f := _rng.randf_range(1800.0, 6000.0)
		var tau := _rng.randf_range(0.0012, 0.0045)
		var n := int(tau * 5.0 * RATE)
		var b := PackedFloat32Array()
		b.resize(n)
		var ph := _rng.randf() * TAU
		var nz := 0.0
		for i in range(n):
			var t := float(i) / RATE
			nz = nz * 0.6 + _rng.randf_range(-1.0, 1.0) * 0.4      # a bit of grit
			b[i] = (sin(TAU * f * t + ph) * 0.6 + nz * 0.7) * exp(-t / tau) * minf(1.0, t / 0.0003)
		_ticks.append(b)
	for k in range(6):
		var f0 := _rng.randf_range(700.0, 1500.0)
		var tau := _rng.randf_range(0.012, 0.025)
		var n := int(tau * 5.0 * RATE)
		var b := PackedFloat32Array()
		b.resize(n)
		var ph := 0.0
		for i in range(n):
			var t := float(i) / RATE
			ph += TAU * f0 * (1.0 + t * 18.0) / RATE                  # rising "bloop"
			b[i] = sin(ph) * exp(-t / tau) * minf(1.0, t / 0.001)
		_plinks.append(b)

func _start_bed_gen() -> void:
	_ensure_bus()
	if _ticks.is_empty():
		_make_templates()
	for secs in [5.3, 7.1]:
		var b := PackedFloat32Array()
		b.resize(int(RATE * secs))
		_gen.append({"kind": "bed", "buf": b, "drops": int(secs * 330), "plinks": int(secs * 7), "noise": 0, "nz": 0.0, "nz2": 0.0})

func _start_thunder_gen() -> void:
	_thunder_gen_started = true
	for v in range(3):
		var secs := 6.5 if v == 0 else 5.5
		var b := PackedFloat32Array()
		b.resize(int(RATE * secs))
		var bumps := []
		for k in range(5):
			bumps.append([_rng.randf_range(0.15, 2.6), _rng.randf_range(0.25, 0.9), _rng.randf_range(0.4, 1.0)])
		_gen.append({"kind": "thunder", "buf": b, "i": 0, "crack": v == 0, "bumps": bumps, "b1": 0.0, "b2": 0.0, "b3": 0.0})

## Generates a slice of whatever sound is pending; finishes it into an AudioStreamWAV when done.
func _step_gen() -> void:
	if _gen.is_empty():
		return
	var j: Dictionary = _gen[0]
	var b: PackedFloat32Array = j.buf
	var n := b.size()
	if j.kind == "bed":
		if j.noise < n:
			# a soft hiss underneath, smoothed so it reads as distant rain, not static
			var e := mini(j.noise + 6000, n)
			var nz: float = j.nz
			var nz2: float = j.nz2
			for i in range(j.noise, e):
				nz = nz * 0.82 + _rng.randf_range(-1.0, 1.0) * 0.18
				nz2 = nz2 * 0.995 + nz * 0.005
				b[i] = (nz - nz2) * 0.22
			j.noise = e
			j.nz = nz
			j.nz2 = nz2
			return
		var budget := 90
		while budget > 0 and (j.drops > 0 or j.plinks > 0):
			budget -= 1
			var tpl: PackedFloat32Array
			var a: float
			if j.drops > 0:
				j.drops -= 1
				tpl = _ticks[_rng.randi() % _ticks.size()]
				a = 0.04 + 0.5 * pow(_rng.randf(), 3.0)
			else:
				j.plinks -= 1
				tpl = _plinks[_rng.randi() % _plinks.size()]
				a = _rng.randf_range(0.08, 0.25)
			var at := _rng.randi() % n
			for i in range(tpl.size()):
				var k := (at + i) % n                                    # wraps: a seamless loop
				b[k] += tpl[i] * a
		if j.drops > 0 or j.plinks > 0:
			return
		var peak := 0.001
		for i in range(n):
			peak = maxf(peak, absf(b[i]))
		for i in range(n):
			b[i] = b[i] / peak * 0.85
		var p := AudioStreamPlayer.new()
		p.bus = "Rain"
		p.stream = Sfx.make_wav(b, true)
		p.volume_db = -80.0
		add_child(p)
		_beds.append(p)
		_gen.pop_front()
	else:
		var e := mini(int(j.i) + 5000, n)
		var b1: float = j.b1
		var b2: float = j.b2
		var b3: float = j.b3
		for i in range(int(j.i), e):
			var t := float(i) / RATE
			var w := _rng.randf_range(-1.0, 1.0)
			b1 = b1 * 0.985 + w * 0.06            # brown-ish rumble
			b2 = b2 * 0.9 + b1 * 0.1
			b3 = b3 * 0.6 + w * 0.4
			var env := 0.0
			for bm in j.bumps:
				var d: float = (t - float(bm[0])) / float(bm[1])
				env += exp(-d * d) * float(bm[2])
			env *= exp(-t / 2.4) * minf(1.0, t / 0.04)
			var v := b2 * env * 1.6
			if j.crack and t < 0.35:
				v += b3 * exp(-t / 0.07) * 0.9 + b1 * exp(-t / 0.2) * 1.2
			b[i] = v
		j.i = e
		j.b1 = b1
		j.b2 = b2
		j.b3 = b3
		if e < n:
			return
		var peak := 0.001
		for i in range(n):
			peak = maxf(peak, absf(b[i]))
		for i in range(n):
			b[i] = b[i] / peak * 0.95
		_thunder.append(Sfx.make_wav(b, false))
		_gen.pop_front()

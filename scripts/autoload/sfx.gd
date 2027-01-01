extends Node
## All game audio. Most is synthesized in code: effects, tank bubbling loops and store music. The repair bench uses
## real recordings, and so does the money at the till (assets/sounds, all public domain).
## No bursts of noise that start at once: that is what a gunshot is, however short and quiet.
## Sfx.play("kaching")  /  Sfx.play_3d("splash", pos)  /  Sfx.bubble_player() for a looping 3D tank sound.

const RATE := 22050
const MUSIC_RATE := 11025

var sounds := {}            # name -> AudioStreamWAV
var pool := []
var pool_i := 0
var music_player: AudioStreamPlayer
var music_volume := 0.6     # 0..1
var sfx_volume := 0.8       # 0..1
var mouse_sens := 1.0       # look-speed multiplier, 0.1..3 (kept with the other settings)

# ------------------------------------------------------------------ graphics settings
signal graphics_changed
const GFX_PRESETS := {
	"Low": {"textures": false, "shadows": false, "glow": false, "msaa": 0, "smaa": false, "upscale": 1, "scale": 0.67, "effects": 0.35, "lights": false, "raytrace": false},
	"Medium": {"textures": true, "shadows": true, "glow": false, "msaa": 0, "smaa": true, "upscale": 2, "scale": 0.67, "effects": 0.7, "lights": true, "raytrace": true},
	"High": {"textures": true, "shadows": true, "glow": true, "msaa": 1, "smaa": true, "upscale": 0, "scale": 1.0, "effects": 1.0, "lights": true, "raytrace": true},
}
## shadows / glow / lights (extra ceiling lights) on-off, msaa 0=off 1=2x 2=4x, scale = 3D render
## resolution 0.5..1, smaa = smooths what multisampling misses (edges inside textures and shaders), upscale = AMD FSR
## (0 off, 1 = FSR 1, 2 = FSR 2.2), effects = how many bubbles and water specks (0.2..1), fps cap 0 = unlimited.
var gfx := {"shadows": true, "glow": true, "msaa": 1, "smaa": true, "upscale": 0, "scale": 1.0, "effects": 1.0, "lights": true,
	"vsync": true, "fps": 0, "fov": 72.0, "fullscreen": false, "raytrace": true, "textures": true, "hdr_out": true}

## Scales a particle count by the effects setting (never below 1).
func fx(n: int) -> int:
	return maxi(1, int(round(n * float(gfx.effects))))

func set_gfx(key: String, value) -> void:
	gfx[key] = value
	apply_graphics()
	_save_settings()

func set_gfx_preset(name: String) -> void:
	for k in GFX_PRESETS[name]:
		gfx[k] = GFX_PRESETS[name][k]
	apply_graphics()
	_save_settings()

## SMAA and FSR need the Forward+ or Mobile renderer; the Compatibility one goes without them.
func can_smooth() -> bool:
	return RenderingServer.get_rendering_device() != null

func _smooth(vp: Viewport) -> void:
	if not can_smooth():
		return
	var best := 2 if ClassDB.class_has_integer_constant("Viewport", "SCREEN_SPACE_AA_SMAA") else 1      # 1 = FXAA, before Godot 4.5
	var up := upscaler()
	if up == 2 and not fsr2_ready:
		up = 1                      # until it is
		_prepare_fsr2()
	vp.set("screen_space_aa", best if gfx.smaa and up != 2 else 0)
	if up == 2:
		vp.msaa_3d = Viewport.MSAA_DISABLED         # FSR 2 smooths the edges itself, from many frames
	vp.scaling_3d_mode = [Viewport.SCALING_3D_MODE_BILINEAR, Viewport.SCALING_3D_MODE_FSR, Viewport.SCALING_3D_MODE_FSR2][up]
	vp.fsr_sharpness = 0.3

## AMD FSR, on any graphics card: 0 = off, 1 = FSR 1 (sharpens up one smaller picture), 2 = FSR 2.2 (rebuilds the full
## picture out of many frames and where everything moved; Forward+ only).
func can_fsr2() -> bool:
	return can_smooth() and (not RenderingServer.has_method("get_current_rendering_method") \
		or RenderingServer.call("get_current_rendering_method") == "forward_plus")

var fsr2_ready := false
var _preparing := false

## FSR 2 has to know where everything moved, and for that Godot builds a second version of every shader in the game, all of
## them in the one frame that first needs them. That can take half a minute the first time on a computer (then they are kept
## on the disk), and can't be done on the side: the picture stands still. So say so first, and switch behind that.
func _prepare_fsr2() -> void:
	if _preparing:
		return
	_preparing = true
	if not is_node_ready():
		await ready
	var cover := CanvasLayer.new()
	cover.layer = 120
	var back := ColorRect.new()
	back.color = Color(0.035, 0.05, 0.075)
	back.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(back)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 12)
	back.add_child(box)
	for t in [["Getting FSR 2.2 ready...", 28, 1.0], ["The first time can take up to a minute, and the picture stands still. After that it's quick.", 18, 0.68]]:
		var l := Label.new()
		l.text = t[0]
		l.add_theme_font_override("font", Retro.HEAD if t[1] > 20 else Retro.mono())
		l.add_theme_font_size_override("font_size", t[1])
		l.add_theme_color_override("font_color", Color(1, 1, 1, t[2]))
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	add_child(cover)
	for i in range(3):                          # until it is really on the screen
		await RenderingServer.frame_post_draw
	fsr2_ready = true
	apply_graphics()                            # whatever is picked by now
	for i in range(5):
		await RenderingServer.frame_post_draw
	cover.queue_free()
	_preparing = false

func upscaler() -> int:
	var up := clampi(int(gfx.upscale), 0, 2)
	if up == 2 and not can_fsr2():
		up = 1
	return 0 if up == 1 and float(gfx.scale) > 0.999 else up

## AMD's own steps: [name, FSR version, render resolution].
const FSR_STEPS := [["Off", 0, 1.0], ["FSR 2.2 Native AA", 2, 1.0], ["FSR 2.2 Quality", 2, 0.67], ["FSR 2.2 Balanced", 2, 0.59], ["FSR 2.2 Performance", 2, 0.5], ["FSR 1 Quality", 1, 0.67]]

func set_fsr(step: int) -> void:
	gfx.upscale = FSR_STEPS[step][1]
	set_gfx("scale", FSR_STEPS[step][2])

func fsr_step() -> int:
	for i in range(FSR_STEPS.size()):
		if FSR_STEPS[i][1] == int(gfx.upscale) and (FSR_STEPS[i][1] == 0 or absf(FSR_STEPS[i][2] - float(gfx.scale)) < 0.03):
			return i
	return -1

## What is really going on, read back from the renderer.
func fsr_note() -> String:
	var vp := get_viewport()
	var full := Vector2(get_window().size)
	var part := (full * vp.scaling_3d_scale).round()
	match vp.scaling_3d_mode:
		Viewport.SCALING_3D_MODE_FSR2:
			if vp.scaling_3d_scale > 0.999:
				return "FSR 2.2 is on: full resolution, smoothed over many frames"
			return "FSR 2.2 is on: %dx%d drawn, rebuilt to %dx%d" % [part.x, part.y, full.x, full.y]
		Viewport.SCALING_3D_MODE_FSR:
			return "FSR 1 is on: %dx%d drawn, sharpened up to %dx%d" % [part.x, part.y, full.x, full.y]
	return "FSR is off"

## HDR for screens that can do it (OLED and such). Needs Godot 4.7 or newer, and on Windows the DirectX 12 driver
## (project.godot asks for it; without it Godot falls back to Vulkan, which has no HDR there). It comes on by itself
## when the screen is in HDR mode and off again when it isn't.
var hdr_on := false                     # the picture really goes out in HDR now
var hdr_test := false                   # the tests: as if the screen could do it
var _hdr_look := 0.0

func can_hdr() -> bool:
	return can_smooth() and not OS.has_feature("web") and get_window().has_method("set_hdr_output_requested")

func _wrong_driver() -> bool:
	return OS.get_name() == "Windows" and RenderingServer.has_method("get_current_rendering_driver_name") \
		and RenderingServer.call("get_current_rendering_driver_name") != "d3d12"

func _hdr_screen() -> bool:
	return hdr_test or (not _wrong_driver() and DisplayServer.has_method("window_is_hdr_output_supported") \
		and DisplayServer.call("window_is_hdr_output_supported", get_window().get_window_id()))

func _apply_hdr(vp: Viewport) -> void:
	var want: bool = can_hdr() and gfx.hdr_out and _hdr_screen()
	if want == hdr_on:
		return
	hdr_on = want
	vp.use_hdr_2d = want
	get_window().call("set_hdr_output_requested", want)
	# lamps, neon, the glitter in the water: far brighter than white paper, as they really are
	RenderingServer.global_shader_parameter_set("glare", 2.6 if want else 1.0)
	Mk.set_glow(1.7 if want else 1.0)

## Windows' HDR switch can be turned while the game runs, and the window can move to another screen.
func _watch_hdr(delta: float) -> void:
	_hdr_look += delta
	if _hdr_look < 1.0:
		return
	_hdr_look = 0.0
	if can_hdr() and (bool(gfx.hdr_out) and _hdr_screen()) != hdr_on:
		apply_graphics()

## How many times brighter than white the screen can go right now (1 = no HDR).
func hdr_room() -> float:
	return float(get_window().call("get_output_max_linear_value")) if hdr_on and get_window().has_method("get_output_max_linear_value") else 1.0

## What the settings say under the switch.
func hdr_note() -> String:
	if not gfx.hdr_out:
		return "For OLED and other HDR screens"
	if _wrong_driver():
		return "HDR needs DirectX 12, but the game is running on Vulkan. Update Windows and the graphics driver, or pick D3D12 in Godot's project settings"
	if not hdr_on:
		return "The screen isn't in HDR mode. In Windows: Settings > System > Display > Use HDR"
	var room := hdr_room()
	if room < 1.05:
		return "HDR is on, but there is no room above white: turn down \"SDR content brightness\" in the Windows HDR settings"
	return "HDR is on: lights go up to %.1f times as bright as white" % room

## Window-wide settings here; the store (shadows, glow, lights, effects) listens to graphics_changed.
func apply_graphics() -> void:
	var vp := get_viewport()
	if vp:
		if OS.has_feature("web"):
			# In the browser (WebGL), multisampling and lower render resolution draw the 3D view into an
			# extra buffer that some browsers/GPUs lose, leaving only the brown sky on screen. Keep them off.
			vp.msaa_3d = Viewport.MSAA_DISABLED
			vp.scaling_3d_scale = 1.0
		else:
			vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X][clampi(int(gfx.msaa), 0, 2)]
			vp.scaling_3d_scale = clampf(float(gfx.scale), 0.5, 1.0)
			_smooth(vp)
			_apply_hdr(vp)
	Engine.max_fps = int(gfx.fps)
	if not OS.has_feature("web"):
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if gfx.vsync else DisplayServer.VSYNC_DISABLED)
		# only touch the window when fullscreen actually changes (so a maximised window stays maximised)
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if bool(gfx.fullscreen) != full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if gfx.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)
	Surf.set_detail(bool(gfx.textures))
	emit_signal("graphics_changed")
var _music_buf := PackedFloat32Array()
var _music_pos := 0
var _music_len := 0
var _bubble_stream: AudioStreamWAV
var bubble_pops: Array = []

const SETTINGS_PATH := "user://settings.cfg"

## Recordings, each with its takes: play() never uses the same take twice running.
const TAKES := {"brush_wet": 0, "brush_dry": 0, "run_pump": 0, "run_water": 0, "unscrew": 1, "screw_in": 1, "screw_drop": 1, "fit": 2, "clamp": 1,
	"plastic": 4, "glass": 2, "water_in": 1, "squelch": 1, "switch": 1, "bill": 3, "coin": 3, "drawer": 1}
var _take := {}

func _load_takes() -> void:
	for n: String in TAKES:
		if TAKES[n] < 2:
			sounds[n] = load("res://assets/sounds/%s.ogg" % n)
			if TAKES[n] == 0 and sounds[n] != null:
				sounds[n].loop = true
		else:
			for k in range(TAKES[n]):
				sounds["%s_%d" % [n, k + 1]] = load("res://assets/sounds/%s_%d.ogg" % [n, k + 1])

func _ready() -> void:
	_load_takes()
	process_mode = Node.PROCESS_MODE_ALWAYS
	for b in ["Music", "SFX"]:
		if AudioServer.get_bus_index(b) < 0:
			AudioServer.add_bus()
			AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
			AudioServer.set_bus_send(AudioServer.bus_count - 1, "Master")
	_load_settings()
	apply_graphics.call_deferred()
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		pool.append(p)
	music_player = AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)
	_build_sounds()
	# the music loop is synthesized a bit at a time so the game never hitches
	_music_len = int(MUSIC_RATE * _music_seconds())
	_music_buf.resize(_music_len)
	_apply_volumes()

# ------------------------------------------------------------------ public
func play(snd: String, vol_db := 0.0, pitch := 1.0) -> void:
	if int(TAKES.get(snd, 0)) > 1:
		_take[snd] = (int(_take.get(snd, 0)) + randi_range(1, TAKES[snd] - 1)) % int(TAKES[snd])
		snd = "%s_%d" % [snd, _take[snd] + 1]
	if not sounds.has(snd):
		return
	var p: AudioStreamPlayer = pool[pool_i]
	pool_i = (pool_i + 1) % pool.size()
	p.stream = sounds[snd]
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()

## Plays a stream that isn't one of the named sounds (thunder, made on demand by the weather).
func play_stream(st: AudioStream, vol_db := 0.0, pitch := 1.0) -> void:
	var p: AudioStreamPlayer = pool[pool_i]
	pool_i = (pool_i + 1) % pool.size()
	p.stream = st
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.play()

func make_wav(samples: PackedFloat32Array, loop := false) -> AudioStreamWAV:
	return _wav(samples, RATE, loop)

func play_3d(snd: String, pos: Vector3, vol_db := 0.0, pitch := 1.0) -> void:
	if not sounds.has(snd) or get_tree().current_scene == null:
		return
	var p := AudioStreamPlayer3D.new()
	p.bus = "SFX"
	p.stream = sounds[snd]
	p.volume_db = vol_db
	p.pitch_scale = pitch
	p.unit_size = 3.0
	p.max_distance = 25.0
	get_tree().current_scene.add_child(p)
	p.global_position = pos
	p.finished.connect(p.queue_free)
	p.play()

## Water sound for a tank (trickle + randomly timed bubbles). Add it as a child of the tank.
## kind: "trickle" (hang-on-back), "soft" (canister - quieter bed) or "bubbles" (sponge filter / air pump).
func bubble_player(strength: float, kind := "trickle") -> Node3D:
	var e := BubbleEmitter.new()
	e.strength = clampf(strength, 0.0, 1.0)
	e.trickle = kind != "bubbles"
	e.bed_db = -7.0 if kind == "soft" else 0.0
	return e

func set_volumes(music: float, sfx: float) -> void:
	music_volume = clampf(music, 0.0, 1.0)
	sfx_volume = clampf(sfx, 0.0, 1.0)
	_apply_volumes()
	_save_settings()

func set_mouse_sens(v: float) -> void:
	mouse_sens = clampf(v, 0.1, 3.0)
	_save_settings()

func _save_settings() -> void:
	var cf := ConfigFile.new()
	cf.set_value("audio", "music", music_volume)
	cf.set_value("audio", "sfx", sfx_volume)
	cf.set_value("controls", "mouse_sens", mouse_sens)
	for k in gfx:
		cf.set_value("graphics", k, gfx[k])
	cf.save(SETTINGS_PATH)

## True in the browser build (or when a test sets FAKE_WEB=1 to measure the browser settings).
func is_web() -> bool:
	return OS.has_feature("web") or OS.get_environment("FAKE_WEB") == "1"

func _load_settings() -> void:
	var cf := ConfigFile.new()
	if is_web():
		# browsers draw every lamp as an extra pass over each object: start lighter there
		gfx.lights = false
		gfx.effects = 0.6
	if cf.load(SETTINGS_PATH) == OK:
		music_volume = float(cf.get_value("audio", "music", music_volume))
		sfx_volume = float(cf.get_value("audio", "sfx", sfx_volume))
		mouse_sens = clampf(float(cf.get_value("controls", "mouse_sens", mouse_sens)), 0.1, 3.0)
		for k in gfx:
			gfx[k] = cf.get_value("graphics", k, gfx[k])
		if not cf.has_section_key("graphics", "upscale") and float(gfx.scale) < 0.999:      # saved before FSR 2 came
			gfx.upscale = 1

func _apply_volumes() -> void:
	for pair in [["Music", music_volume], ["SFX", sfx_volume]]:
		var i := AudioServer.get_bus_index(pair[0])
		AudioServer.set_bus_volume_db(i, linear_to_db(maxf(pair[1], 0.0001)))
		AudioServer.set_bus_mute(i, pair[1] <= 0.001)

# ------------------------------------------------------------------ synthesis helpers
func _wav(samples: PackedFloat32Array, rate := RATE, loop := false) -> AudioStreamWAV:
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in range(samples.size()):
		data.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w

func _buf(sec: float) -> PackedFloat32Array:
	var b := PackedFloat32Array()
	b.resize(int(RATE * sec))
	return b

## Adds a decaying tone. f1 -> f2 glide, harmonics adds a bell-like overtone.
func _tone(b: PackedFloat32Array, start: float, dur: float, f1: float, f2: float, amp: float, decay: float,
		bell := 0.0, square := 0.0) -> void:
	var s0 := int(start * RATE)
	var n := int(dur * RATE)
	var ph := 0.0
	for i in range(n):
		if s0 + i >= b.size():
			break
		var t := float(i) / RATE
		var f := lerpf(f1, f2, float(i) / n)
		ph += TAU * f / RATE
		var v := sin(ph)
		if bell > 0.0:
			v += bell * sin(ph * 2.76) + bell * 0.5 * sin(ph * 5.4)
		if square > 0.0:
			v = lerpf(v, signf(v), square)
		var env := exp(-t * decay) * minf(1.0, i / 60.0)
		b[s0 + i] += v * amp * env

func _noise(b: PackedFloat32Array, start: float, dur: float, amp: float, decay: float, smooth := 0.5,
		attack := 0.002) -> void:
	var s0 := int(start * RATE)
	var n := int(dur * RATE)
	var last := 0.0
	for i in range(n):
		if s0 + i >= b.size():
			break
		last = lerpf(last, randf_range(-1.0, 1.0), 1.0 - smooth)   # one-pole low-pass
		b[s0 + i] += last * amp * exp(-float(i) / RATE * decay) * minf(1.0, float(i) / (attack * RATE))

## Built a slice per frame (see _breathe) so the menu appears straight away instead of after all of it.
func _build_sounds() -> void:
	_slice_t = Time.get_ticks_usec()
	var b := _buf(0.05)
	_tone(b, 0, 0.05, 1400, 1100, 0.35, 60.0, 0.0, 0.6)
	sounds.click = _wav(b)
	await _breathe()
	b = _buf(0.12)
	_tone(b, 0, 0.12, 320, 640, 0.4, 18.0)
	sounds.pickup = _wav(b)
	await _breathe()
	b = _buf(0.2)
	_noise(b, 0, 0.2, 0.45, 22.0, 0.93, 0.012)
	_tone(b, 0, 0.15, 120, 70, 0.5, 25.0)
	sounds.drop = _wav(b)
	await _breathe()
	b = _buf(0.07)      # something set down on a shelf
	_noise(b, 0, 0.05, 0.3, 70.0, 0.8, 0.002)
	_tone(b, 0, 0.07, 240, 170, 0.4, 60.0)
	sounds.place = _wav(b)
	await _breathe()
	b = _buf(0.26)      # cardboard flaps
	_noise(b, 0, 0.1, 0.5, 30.0, 0.75, 0.01)
	_noise(b, 0.11, 0.14, 0.42, 26.0, 0.8, 0.012)
	sounds.carton = _wav(b)
	await _breathe()
	b = _buf(1.4)
	_tone(b, 0.0, 1.0, 988, 988, 0.3, 4.0, 0.25)
	_tone(b, 0.45, 0.95, 784, 784, 0.3, 4.0, 0.25)
	sounds.chime = _wav(b)
	await _breathe()
	b = _buf(0.8)
	_tone(b, 0.0, 0.75, 1568, 1568, 0.16, 6.0, 0.2)
	_tone(b, 0.09, 0.7, 2093, 2093, 0.14, 6.0, 0.2)
	sounds.kaching = _wav(b)
	await _breathe()
	b = _buf(0.18)
	_tone(b, 0, 0.18, 880, 990, 0.3, 14.0)
	sounds.notify = _wav(b)
	await _breathe()
	b = _buf(1.2)
	var notes := [523.25, 659.25, 783.99, 1046.5]
	for k in range(notes.size()):
		_tone(b, k * 0.09, 1.1 - k * 0.09, notes[k], notes[k], 0.22, 3.5 if k == 3 else 9.0, 0.2)
	sounds.achievement = _wav(b)
	await _breathe()
	# soft "plop": a falling water tone, a gentle fade-in swish and a few bubbles (no sharp attack)
	b = _buf(0.6)
	_tone(b, 0.0, 0.25, 520, 220, 0.18, 9.0)
	_noise(b, 0.0, 0.5, 0.12, 6.0, 0.93, 0.04)
	for k in range(5):
		var bf := randf_range(700.0, 1200.0)
		_tone(b, 0.08 + k * randf_range(0.04, 0.08), 0.06, bf, bf * 1.5, 0.06, 40.0)
	sounds.splash = _wav(b)
	await _breathe()
	# water change / gravel vacuum: soft gurgles and trickling droplets (no noise, so no "breath")
	b = _buf(1.8)
	var tt := 0.05
	while tt < 1.6:
		var f := randf_range(220.0, 520.0)
		_tone(b, tt, 0.12, f, f * randf_range(1.5, 2.1), randf_range(0.08, 0.16), randf_range(22.0, 35.0))
		tt += randf_range(0.05, 0.16)
	tt = 0.1
	while tt < 1.7:
		var f2 := randf_range(900.0, 1700.0)
		_tone(b, tt, 0.05, f2, f2 * 1.3, randf_range(0.03, 0.06), 60.0)
		tt += randf_range(0.03, 0.09)
	for i in range(b.size()):
		var t := float(i) / RATE
		b[i] *= minf(1.0, t / 0.2) * minf(1.0, (1.8 - t) / 0.3)
	sounds.siphon = _wav(b)
	await _breathe()
	b = _buf(0.7)
	_tone(b, 0, 0.32, 330, 330, 0.25, 1.0, 0.0, 0.7)
	_tone(b, 0, 0.32, 415, 415, 0.2, 1.0, 0.0, 0.7)
	_tone(b, 0.38, 0.32, 330, 330, 0.25, 1.0, 0.0, 0.7)
	_tone(b, 0.38, 0.32, 415, 415, 0.2, 1.0, 0.0, 0.7)
	sounds.horn = _wav(b)
	await _breathe()
	b = _buf(0.12)
	_tone(b, 0, 0.12, 600, 1250, 0.35, 16.0)
	sounds.like = _wav(b)
	await _breathe()
	b = _buf(0.4)
	_noise(b, 0, 0.18, 0.2, 12.0, 0.8, 0.03)
	_tone(b, 0.12, 0.28, 1175, 1175, 0.25, 10.0, 0.2)
	sounds.post = _wav(b)
	await _breathe()
	b = _buf(0.25)
	_tone(b, 0, 0.25, 150, 140, 0.3, 6.0, 0.0, 0.8)
	sounds.error = _wav(b)
	await _breathe()
	# scrub: a sponge squeaking on wet glass - three strokes of soft squeaks, no rumble
	b = _buf(1.1)
	for k in range(3):
		var t0 := k * 0.36 + 0.03
		var f0 := randf_range(950.0, 1250.0)
		var n := int(0.26 * RATE)
		var ph := 0.0
		for i in range(n):
			var t := float(i) / RATE
			var f := f0 * (1.0 + 0.06 * sin(t * 38.0)) * (1.0 + 0.15 * t)
			ph += TAU * f / RATE
			var env := pow(sin(PI * float(i) / n), 2.0)
			var v := sin(ph) * 0.7 + sin(ph * 2.0) * 0.2
			var idx := int(t0 * RATE) + i
			if idx < b.size():
				b[idx] += v * env * 0.22
	sounds.scrub = _wav(b)
	await _breathe()
	# rub: a single stroke of the sponge, for the glass-scrubbing game
	b = _buf(0.3)
	var rp := 0.0
	for i in range(b.size()):
		var t := float(i) / RATE
		rp += TAU * 1040.0 * (1.0 + 0.05 * sin(t * 41.0)) * (1.0 + 0.3 * t) / RATE
		b[i] = (sin(rp) * 0.6 + sin(rp * 0.5) * 0.35 + sin(rp * 2.0) * 0.15) * pow(sin(PI * float(i) / b.size()), 2.0) * 0.24
	sounds.rub = _wav(b)
	await _breathe()
	b = _buf(0.3)
	_tone(b, 0, 0.3, 700, 300, 0.2, 9.0)
	for k in range(6):
		_tone(b, randf_range(0.0, 0.2), 0.05, 1200, 1800, 0.08, 40.0)
	sounds.feed = _wav(b)
	await _breathe()
	b = _buf(0.09)      # a flake touching the water
	_tone(b, 0, 0.09, 900, 1700, 0.22, 55.0)
	_noise(b, 0, 0.02, 0.1, 160.0, 0.3, 0.001)
	sounds.plip = _wav(b)
	await _breathe()
	# receipt printer: a buzzy thermal-printer whirr in little steps, then the paper tear
	b = _buf(1.1)
	for k in range(16):
		_tone(b, k * 0.055, 0.045, 520, 560, 0.07, 30.0, 0.0)
		_noise(b, k * 0.055, 0.045, 0.06, 40.0, 0.4)
	_noise(b, 0.92, 0.17, 0.12, 14.0, 0.5, 0.05)      # the paper tears off
	sounds.printer = _wav(b)
	await _breathe()
	# vending machine: a geared motor turning the spiral once
	b = _buf(1.2)
	for k in range(26):
		_tone(b, k * 0.042, 0.05, 150 + (k % 2) * 14, 140, 0.09, 12.0, 0.3)
		_noise(b, k * 0.042, 0.02, 0.05, 60.0, 0.3)
	sounds.vend = _wav(b)
	await _breathe()
	b = _buf(0.36)      # a screwdriver ratcheting
	for k in range(9):
		_noise(b, k * 0.038, 0.016, 0.3, 190.0, 0.25, 0.0005)
		_tone(b, k * 0.038, 0.018, 2300, 1700, 0.08, 160.0)
	sounds.ratchet = _wav(b)
	b = _buf(0.12)      # plastic clicking into place
	_tone(b, 0, 0.03, 1500, 700, 0.3, 90.0)
	_tone(b, 0.03, 0.09, 320, 200, 0.4, 45.0)
	_noise(b, 0, 0.04, 0.3, 90.0, 0.4, 0.0005)
	sounds.snap = _wav(b)
	await _breathe()
	b = _buf(1.0)       # a small mains motor, loops without a seam
	_tone(b, 0, 1.0, 120, 120, 0.22, 0.0, 0.0, 0.25)
	_tone(b, 0, 1.0, 240, 240, 0.1, 0.0)
	_tone(b, 0, 1.0, 60, 60, 0.12, 0.0)
	sounds.hum = _wav(b, RATE, true)
	await _breathe()
	b = _buf(0.35)
	_tone(b, 0, 0.16, 120, 60, 0.4, 22.0)
	_noise(b, 0, 0.1, 0.35, 40.0, 0.35)
	_noise(b, 0.12, 0.08, 0.14, 45.0, 0.3)
	sounds.thunk = _wav(b)
	await _breathe()
	_build_water_sounds()

## Water for tanks: a long, seamless filter-trickle bed (no audible repeat) plus a set of
## single bubble pops that each tank plays at random moments (see BubbleEmitter).
var _slice_t := 0
## Lets a frame go by once this slice of sound-building has used ~6 ms.
func _breathe() -> void:
	if Time.get_ticks_usec() - _slice_t > 6000:
		await get_tree().process_frame
		_slice_t = Time.get_ticks_usec()

func _build_water_sounds() -> void:
	# Trickle bed: built from hundreds of tiny water droplets (short rising tones) over a deep,
	# heavily smoothed body - no broadband noise, so there's no hiss/static.
	var sec := 9.0
	var fade := 1.5
	var n := int(sec * RATE)
	var nf := int(fade * RATE)
	var raw := PackedFloat32Array()
	raw.resize(n + nf)
	var t := 0.0
	var total := float(n + nf) / RATE
	while t < total:
		var f := randf_range(320.0, 1100.0)
		_tone(raw, t, 0.07, f, f * randf_range(1.15, 1.6), randf_range(0.05, 0.16), randf_range(45.0, 80.0))
		t += randf_range(0.004, 0.045)
	var lp := 0.0
	var lp2 := 0.0
	for i in range(raw.size()):
		lp = lerpf(lp, randf_range(-1.0, 1.0), 0.02)
		lp2 = lerpf(lp2, lp, 0.05)
		raw[i] += lp2 * 0.9
	var bed := PackedFloat32Array()
	bed.resize(n)
	for i in range(n):
		bed[i] = raw[i]
	for i in range(nf):                           # crossfade the tail into the head: seamless loop
		var a := float(i) / nf
		bed[i] = raw[i] * sqrt(a) + raw[n + i] * sqrt(1.0 - a)
	var peak := 0.001
	for v in bed:
		peak = maxf(peak, absf(v))
	for i in range(n):
		bed[i] = bed[i] / peak * 0.55
	_bubble_stream = _wav(bed, RATE, true)
	# single bubble pops: a soft attack, a rising "bloop" and a quick fade
	bubble_pops.clear()
	for k in range(12):
		var bb := _buf(0.12)
		var f := randf_range(380.0, 1100.0)
		_tone(bb, 0, 0.12, f, f * randf_range(1.4, 2.0), 0.5, randf_range(30.0, 50.0))
		for i in range(80):
			bb[i] *= float(i) / 80.0
		bubble_pops.append(_wav(bb))

## One tank's water sound: the trickle bed plus bubbles popping at random times,
## each with its own pitch and loudness, so nothing sounds like a loop.
class BubbleEmitter extends Node3D:
	var strength := 0.5
	var trickle := true     # hang-on-back / canister: water bed; sponge / air pump: bubbles only
	var bed_db := 0.0
	var bed: AudioStreamPlayer3D
	var pool: Array = []
	var wait := 0.3
	var next := 0

	func _ready() -> void:
		if trickle:
			_make_bed()
		for i in range(3):
			var p := AudioStreamPlayer3D.new()
			p.bus = "SFX"
			p.unit_size = 0.8
			p.max_distance = 6.0
			add_child(p)
			pool.append(p)
		wait = randf_range(0.1, 1.0)

	func _make_bed() -> void:
		bed = AudioStreamPlayer3D.new()
		bed.bus = "SFX"
		bed.stream = Sfx._bubble_stream
		bed.volume_db = lerpf(-30.0, -20.0, strength) + bed_db
		bed.unit_size = 0.9
		bed.max_distance = 7.0
		bed.pitch_scale = randf_range(0.92, 1.08)
		add_child(bed)
		bed.play(randf() * 8.0)               # every tank starts somewhere else in the bed

	func _process(delta: float) -> void:
		if bed != null and bed.stream == null and Sfx._bubble_stream != null:
			bed.stream = Sfx._bubble_stream      # the bed sound finished building after this tank appeared
			bed.play(randf() * 8.0)
		wait -= delta
		if wait > 0.0:
			return
		if Sfx.bubble_pops.is_empty():
			return                            # still being built in the background
		var p: AudioStreamPlayer3D = pool[next]
		next = (next + 1) % pool.size()
		p.stream = Sfx.bubble_pops[randi() % Sfx.bubble_pops.size()]
		p.pitch_scale = randf_range(0.75, 1.3)
		p.volume_db = lerpf(-30.0, -20.0, strength) + randf_range(-6.0, 2.0)
		p.position = Vector3(randf_range(-0.04, 0.04), randf_range(-0.03, 0.0), randf_range(-0.04, 0.04))
		p.play()
		# mostly scattered pops, now and then a quick little cluster
		if randf() < 0.25:
			wait = randf_range(0.05, 0.15)
		elif trickle:
			wait = randf_range(0.4, 2.5)       # the trickle carries the sound; bubbles are just accents
		else:
			wait = randf_range(0.15, 1.1) * lerpf(1.4, 0.7, strength)

# ------------------------------------------------------------------ music
# A mellow 8-bar loop: soft pad chords, walking bass and a pentatonic pluck melody.
const BPM := 84.0
const CHORDS := [[60, 64, 67, 71], [57, 60, 64, 67], [53, 57, 60, 64], [55, 59, 62, 67],
	[60, 64, 67, 71], [57, 60, 64, 67], [53, 57, 60, 64], [55, 59, 62, 65]]

func _music_seconds() -> float:
	return CHORDS.size() * 4.0 * 60.0 / BPM

func _midi(n: float) -> float:
	return 440.0 * pow(2.0, (n - 69.0) / 12.0)

var _melody := []

func _process(d: float) -> void:
	_watch_hdr(d)
	if _music_pos >= _music_len:
		return
	if _melody.is_empty():
		var rng := RandomNumberGenerator.new()
		rng.seed = 7
		var notes_pent := [72, 74, 76, 79, 81, 84]
		var beat := 60.0 / BPM
		var t := 0.0
		while t < _music_seconds() - beat:
			if rng.randf() < 0.7:
				_melody.append([t, _midi(notes_pent[rng.randi() % notes_pent.size()])])
			t += beat * (0.5 if rng.randf() < 0.5 else 1.0)
	var end_i := mini(_music_pos + 4000, _music_len)
	var bar_len := 4.0 * 60.0 / BPM
	var beat2 := 60.0 / BPM
	for i in range(_music_pos, end_i):
		var t := float(i) / MUSIC_RATE
		var bar := int(t / bar_len) % CHORDS.size()
		var tb := fmod(t, bar_len)
		var ch: Array = CHORDS[bar]
		var v := 0.0
		var pad_env := minf(1.0, tb * 3.0) * minf(1.0, (bar_len - tb) * 4.0)
		for n in ch:
			var f := _midi(n)
			v += (sin(TAU * f * t) + 0.3 * sin(TAU * f * 1.003 * t)) * 0.045 * pad_env
		var bt := fmod(t, beat2)
		var bass_note: int = ch[0] - 12 + (7 if int(tb / beat2) % 2 == 1 else 0)
		v += sin(TAU * _midi(bass_note) * t) * 0.12 * exp(-bt * 3.0)
		var tick := fmod(t, beat2 * 0.5)
		v += (randf() - 0.5) * 0.02 * exp(-tick * 60.0)
		_music_buf[i] = v
	# melody plucks for this chunk
	var t0 := float(_music_pos) / MUSIC_RATE
	var t1 := float(end_i) / MUSIC_RATE
	for m in _melody:
		var mt: float = m[0]
		var f: float = m[1]
		var s := maxi(int(mt * MUSIC_RATE), _music_pos)
		var e := mini(int((mt + 1.2) * MUSIC_RATE), end_i)
		if mt > t1 or mt + 1.2 < t0:
			continue
		for i in range(s, e):
			var dt := float(i) / MUSIC_RATE - mt
			_music_buf[i] += (sin(TAU * f * dt) + 0.25 * sin(TAU * f * 2.0 * dt)) * 0.07 * exp(-dt * 4.0) * minf(1.0, dt * 200.0)
	_music_pos = end_i
	if _music_pos >= _music_len:
		music_player.stream = _wav(_music_buf, MUSIC_RATE, true)
		music_player.volume_db = -4.0
		music_player.play()

## F11 toggles fullscreen anywhere (desktop only; the browser has its own fullscreen button).
func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F11 and not OS.has_feature("web"):
		set_gfx("fullscreen", not bool(gfx.fullscreen))

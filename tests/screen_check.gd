extends Node
## Headless: the HDR and FSR switches. HDR turns everything that glows up and exactly back again, however often it is
## switched; FSR steps set what they say; settings saved before FSR 2 keep their FSR.
var bad := 0

func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	var glows := []
	for w in Mk._glowing:
		if w.get_ref():
			glows.append(w.get_ref())
	ok(glows.size() > 20, "only %d things glow" % glows.size())
	var was := glows.map(func(m): return m.emission_energy_multiplier)
	for k in range(5):
		Mk.set_glow(1.7)
		for i in range(glows.size()):
			ok(is_equal_approx(glows[i].emission_energy_multiplier, was[i] * 1.7), "not brighter in HDR")
		var lamp := Mk.mat(Color(0.2, 0.9 - k * 0.01, 0.31), 0.3, 0.0, 2.0)
		ok(is_equal_approx(lamp.emission_energy_multiplier, 3.4), "made in HDR, but not bright")
		Mk.set_glow(1.0)
		ok(is_equal_approx(lamp.emission_energy_multiplier, 2.0), "stayed bright without HDR")
	for i in range(glows.size()):
		ok(absf(glows[i].emission_energy_multiplier - was[i]) < 0.001, "came back different")
	Mk.power(false)
	Mk.set_glow(1.7)
	Mk.power(true)
	Mk.set_glow(1.0)
	for k in Mk._lit:
		ok(is_equal_approx(Mk._lit[k][0].emission_energy_multiplier, Mk._lit[k][1]), "a sign is wrong after a power cut in HDR")
	for i in range(Sfx.FSR_STEPS.size()):
		Sfx.set_fsr(i)
		ok(Sfx.fsr_step() == i, "step %d became %d" % [i, Sfx.fsr_step()])
		ok(is_equal_approx(get_viewport().scaling_3d_scale, Sfx.FSR_STEPS[i][2]), "wrong resolution at step %d" % i)
	Sfx.set_gfx_preset("High")
	ok(Sfx.fsr_step() == 0, "High has FSR on")
	main.hud._open_pause()
	main.hud._open_graphics()
	await get_tree().process_frame
	Sfx.set_fsr(2)
	main.hud.close_panel()
	await get_tree().process_frame
	Sfx.set_fsr(0)                # nobody left listening in a closed window
	var cf := ConfigFile.new()
	cf.set_value("graphics", "scale", 0.85)
	cf.set_value("graphics", "fsr", true)
	cf.save("user://settings.cfg")
	Sfx.gfx.upscale = 0
	Sfx._load_settings()
	ok(int(Sfx.gfx.upscale) == 1, "an old save lost its FSR")
	print("SCREEN OK" if bad == 0 else "SCREEN FAIL (%d)" % bad)
	get_tree().quit(0 if bad == 0 else 1)

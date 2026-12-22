extends Node
## Screenshots for visual checks: checkout, front doors, a lit tank and the outside. Saved to SHOTS_DIR.
var main
var shots := [
	{"pos": Vector3(2.0, 0, 1.6), "yaw": 0.0, "pitch": -0.55, "name": "s_boxes"},
	{"pos": Vector3(-2.5, 0, -4.25), "yaw": 0.0, "pitch": -0.42, "name": "s_tank"},
	{"pos": Vector3(-2.2, 0, -4.6), "yaw": 0.15, "pitch": -0.6, "name": "s_tank_low"},
	{"pos": Vector3(-2.2, 0, -3.9), "yaw": 0.15, "pitch": -0.32, "name": "s_tank_front"},
	{"pos": Vector3(-3.0, 0, -4.4), "yaw": -0.25, "pitch": -0.5, "name": "s_tank_low2"},
	{"pos": Vector3(-6.1, 0, -8.4), "yaw": 0.15, "pitch": -0.35, "name": "s_desk"},
	{"pos": Vector3(0, 0, 0), "yaw": 0.0, "pitch": -0.1, "name": "s_rack", "rack": true},
	{"pos": Vector3(0, 0, 13.0), "yaw": 0.0, "pitch": 0.05, "name": "s_outside"},
	{"pos": Vector3(-3, 0, 9.5), "yaw": PI * 0.5 + 0.35, "pitch": 0.0, "name": "s_street"},
	{"pos": Vector3(4, 0, 9.0), "yaw": -PI * 0.5 - 0.5, "pitch": 0.15, "name": "s_street2"},
	{"pos": Vector3(-3, 0, 9.5), "yaw": PI * 0.5 + 0.35, "pitch": 0.0, "name": "s_dusk", "time": 20 * 60 + 10},
	{"pos": Vector3(0, 0, 12.0), "yaw": PI, "pitch": 0.1, "name": "s_across", "time": 11 * 60},
	{"pos": Vector3(-12.0, 0, 17.5), "yaw": PI, "pitch": 0.45, "name": "s_tree_close", "time": 11 * 60},
	{"pos": Vector3(0.8, 0, -0.9), "yaw": -2.48, "pitch": -0.25, "name": "s_shelf_end"},
	{"pos": Vector3(-2.5, 0, 14.0), "yaw": -0.15, "pitch": 0.12, "name": "s_night", "time": 21 * 60 + 30},
	{"pos": Vector3(4, 0, 9.0), "yaw": -PI * 0.5 - 0.5, "pitch": 0.1, "name": "s_rain", "time": 13 * 60, "weather": "rainy"},
	{"pos": Vector3(-2, 0, 10.5), "yaw": PI * 0.5 + 0.2, "pitch": -0.35, "name": "s_puddles", "time": 14 * 60, "weather": "storm"},
	{"pos": Vector3(1.8, 0, 5.3), "yaw": PI - 0.35, "pitch": 0.0, "name": "s_window", "time": 12 * 60, "weather": "storm"},
	{"pos": Vector3(-2.5, 0, 14.0), "yaw": -0.15, "pitch": 0.25, "name": "s_storm", "time": 21 * 60 + 30, "weather": "storm", "strike": true},
	{"pos": Vector3(1.8, 0, 4.4), "yaw": PI - 0.2, "pitch": 0.0, "name": "s_window_dry", "time": 12 * 60},
	{"pos": Vector3(0.5, 0, 13.0), "yaw": 0.1, "pitch": -0.05, "name": "s_umbrella", "time": 11 * 60, "weather": "rainy", "spawn": 4, "yaw2": 0.0},
	{"pos": Vector3(-6.0, 0, 12.0), "yaw": PI, "pitch": 0.08, "name": "s_cinema", "time": 14 * 60},
	{"pos": Vector3(-14.5, 0, 11.2), "yaw": 0.12, "pitch": 0.06, "name": "s_video", "time": 13 * 60},
	{"pos": Vector3(-14.5, 0, 11.2), "yaw": 0.12, "pitch": 0.06, "name": "s_video_night", "time": 21 * 60},
	{"pos": Vector3(-34.0, 0, 13.0), "yaw": PI, "pitch": 0.06, "name": "s_lane_night", "time": 21 * 60},
	{"pos": Vector3(34.0, 0, 13.0), "yaw": PI, "pitch": 0.06, "name": "s_lane2", "time": 12 * 60},
	{"pos": Vector3(0, 0, 13.0), "yaw": 0.0, "pitch": 0.05, "name": "s_fog", "time": 8 * 60, "weather": "foggy"},
]
var i := 0
var wait := 0
var ready_ok := false

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	Game.minutes = 10 * 60
	var t = main.tanks[0]
	for p in ["java_fern", "anubias", "ludwigia"]:
		t.add_plant(p)
	for f in ["guppy", "guppy", "guppy", "neon_tetra", "neon_tetra", "neon_tetra"]:
		t.add_fish(f)
	main.hud.help_panel.visible = false
	var k := 0
	for c in [{"type": "fish", "id": "neon_tetra", "count": 6}, {"type": "fish", "id": "clownfish" if Data.FISH.has("clownfish") else "guppy", "count": 2},
			{"type": "fish", "id": "oscar" if Data.FISH.has("oscar") else "guppy", "count": 1}, {"type": "product", "id": Data.PRODUCTS.keys()[0], "count": 6}]:
		var b = main.spawn_box(c, Vector3(1.25 + k * 0.55, 0.3, 0.6))
		b.freeze = true
		b.rotation.y = 0.0
		k += 1
	if OS.get_environment("ONLY_FIRST") != "":
		shots = [shots[0], shots[shots.size() - 1]]
	var only := OS.get_environment("SHOTS")
	if only != "":
		shots = shots.filter(func(x): return x.name in only.split(","))
	for x in shots:
		if x.get("rack", false):
			x.pos = main.storage_rack_pos + Vector3(0.3, 0, 2.6)
	ready_ok = true

func _process(_d: float) -> void:
	if not ready_ok:
		return
	if i >= shots.size():
		print("done")
		get_tree().quit()
		return
	var s: Dictionary = shots[i]
	if wait == 0:
		if s.has("time"):
			Game.minutes = float(s.time)
		Game.weather = s.get("weather", "sunny")
		Game.rain_force = 1.0 if s.has("weather") else -1.0
		main.player.global_position = s.pos
		main.player.rotation.y = s.yaw
		main.player.pitch = s.pitch
		main.player.cam.rotation.x = s.pitch
	if wait == 1 and s.has("spawn"):
		for k in range(int(s.spawn)):
			main._spawn_customer()
			var c = main.customers[main.customers.size() - 1]
			c.global_position = Vector3(-1.5 + k * 1.1, 0, 9.4 + (k % 2) * 0.9)
			c.set_process(false)
			c.rotation.y = randf() * TAU
			c._umbrella_process(1.0)
	wait += 1
	if wait == 58 and s.get("strike", false):
		main.weather_fx.strike()
		main.weather_fx._flash_seq = [[0.0, 1.0]]
		main.weather_fx._bolt_vis = 1.0
	if wait == 60:
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join(s.name + ".png"))
		print("saved ", s.name)
		wait = 0
		i += 1

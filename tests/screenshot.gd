extends Node
## Renders a few screenshots of the store for visual checks.
## Run: xvfb-run godot --path . res://tests/screenshot.tscn

var main
var shots := [
	{"pos": Vector3(0, 0, 3.5), "yaw": 0.0, "pitch": -0.1, "name": "store"},
	{"pos": Vector3(-2.5, 0, -4.25), "yaw": 0.0, "pitch": -0.42, "name": "tank"},
	{"pos": Vector3(-2.0, 0, -4.6), "yaw": 0.35, "pitch": -0.62, "name": "tank_close"},
	{"pos": Vector3(-2.0, 0, 2.6), "yaw": 1.2, "pitch": -0.25, "name": "register"},
	{"pos": Vector3(1.0, 0, -7.0), "yaw": 0.9, "pitch": -0.25, "name": "backroom"},
	{"pos": Vector3(-2.5, 0, -4.25), "yaw": 0.0, "pitch": -0.42, "name": "ui_tank", "ui": "tank"},
	{"pos": Vector3(-6.5, 0, -9.3), "yaw": 0.0, "pitch": -0.3, "name": "ui_computer", "ui": "computer"},
	{"pos": Vector3(0, 0, 14.0), "yaw": 0.0, "pitch": 0.05, "name": "outside"},
]
var i := 0
var wait := 0

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	Game.minutes = 10 * 60
	var t = main.tanks[0]
	for d in ["skull", "castle", "rock_cave"]:
		t.add_decor(d)
	for p in ["java_fern", "anubias", "ludwigia", "hairgrass", "moss_ball"]:
		t.add_plant(p)
	for f in ["angelfish", "betta", "cory", "cory", "pleco", "guppy", "guppy", "tiger_barb", "tiger_barb", "fancy_goldfish",
			"clown_loach", "dwarf_gourami", "cherry_shrimp", "mystery_snail", "discus", "oscar"]:
		t.add_fish(f)
	t.td.algae = 25.0
	for x in range(3):
		main.spawn_box({"type": "product", "id": "flakes", "count": 12}, Vector3(3 + x * 0.6, 0.5, -9))
	Game.sec_per_game_min = 0.6
	if OS.get_cmdline_user_args().has("open"):
		Game.set_open(true)
	main.hud.help_panel.visible = false

func _process(_d: float) -> void:
	if i >= shots.size():
		get_tree().quit()
		return
	var s: Dictionary = shots[i]
	if wait == 0:
		main.player.global_position = s.pos
		main.player.rotation.y = s.yaw
		main.player.pitch = s.pitch
		main.player.cam.rotation.x = s.pitch
	wait += 1
	if wait == 60 and s.has("ui"):
		if s.ui == "tank":
			main.hud.open_tank(main.tanks[0])
		else:
			main.hud.open_computer()
	if wait == 89 and s.has("ui"):
		pass
	if wait == 90:
		var img := get_viewport().get_texture().get_image()
		img.save_png("user://shot_%s.png" % s.name)
		print("saved ", s.name)
		wait = 0
		i += 1
		main.hud.close_panel()

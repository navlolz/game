extends Node
## HUD-free screenshots for the itch.io store page and cover.
## Run: xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 1600x900 res://tests/store_page_shots.tscn
## Saves user://page_*.png

var main
var f := 0
var shots := [
	{"pos": Vector3(-2.3, 0, -3.7), "yaw": 0.05, "pitch": -0.38, "name": "tank"},
	{"pos": Vector3(-2.0, 0, -4.5), "yaw": 0.3, "pitch": -0.6, "name": "tank_close"},
	{"pos": Vector3(1.5, 0, -1.8), "yaw": 2.1, "pitch": -0.15, "name": "busy"},
	{"pos": Vector3(0, 0, 3.5), "yaw": 0.0, "pitch": -0.12, "name": "store"},
]
var i := 0

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	Game.minutes = 9 * 60
	Game.sec_per_game_min = 0.08
	var t = main.tanks[0]
	for d in ["castle", "rock_cave", "driftwood", "skull"]:
		t.add_decor(d)
	for p in ["java_fern", "anubias", "ludwigia", "hairgrass", "moss_ball", "amazon_sword", "vallisneria", "java_fern"]:
		t.add_plant(p)
	for fish in ["angelfish", "angelfish", "neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra", "neon_tetra",
			"cory", "cory", "guppy", "guppy", "guppy", "tiger_barb", "tiger_barb", "tiger_barb", "dwarf_gourami", "betta",
			"cherry_shrimp", "mystery_snail", "clown_loach", "discus"]:
		t.add_fish(fish)
	Game.set_open(true)
	main.hud.help_panel.visible = false
	main.hud.visible = false

func _process(_d: float) -> void:
	f += 1
	if i >= shots.size():
		get_tree().quit()
		return
	var s: Dictionary = shots[i]
	if f == 1:
		main.player.global_position = s.pos
		main.player.rotation.y = s.yaw
		main.player.pitch = s.pitch
		main.player.cam.rotation.x = s.pitch
	# the busy shot waits for customers to come in
	var need := 600 if s.name == "busy" else 90
	if f >= need:
		main.hud.visible = false
		get_viewport().get_texture().get_image().save_png("user://page_%s.png" % s.name)
		print("saved ", s.name, " customers=", main.customers.size())
		f = 0
		i += 1

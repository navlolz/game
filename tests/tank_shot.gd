extends Node
## Screenshot: front view of a planted tank (gravel, plants, fish) to check the look.
var main
var f := 0
var cam: Camera3D
var t

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(4):
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	main.hud.game_ui.visible = false
	Game.minutes = 12 * 60
	t = main.tanks[0]
	for d in t.decor_nodes:
		d.visible = false
	for pid in ["amazon_sword", "java_fern", "ludwigia", "rotala", "hairgrass", "vallisneria", "anubias"]:
		if Data.PLANTS.has(pid):
			t.add_plant(pid)
	t.add_decor("driftwood")
	for sp in ["neon_tetra", "neon_tetra", "guppy", "guppy", "guppy", "betta", "cory", "platy"]:
		t.add_fish(sp)
	t.td.dirt = 0.0
	t.td.algae = 35.0
	cam = Camera3D.new()
	main.add_child(cam)
	cam.fov = 45
	cam.make_current()

func _process(_d: float) -> void:
	if t == null:
		return
	f += 1
	if f < 250:
		var c: Vector3 = t.water_root.global_position + Vector3(0, t.water_h * 0.4, 0)
		cam.global_position = c + t.global_basis * Vector3(0, 0.3, maxf(t.W, 0.6) * 1.05)
		cam.look_at(c)
	if f == 250:
		t.td.dirt = 70.0
		main.start_siphon(t)
	if f > 250 and main.siphon_game:
		var sg = main.siphon_game
		sg.target = Vector3(-t.W * 0.3 + (f - 250) * 0.004, sg.floor_top, -t.D * 0.2)
		sg.pressing = true
	if f == 200:
		for ch in main.hud.get_children():
			if ch is ColorRect:
				ch.visible = false
	if f == 240:
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("tank.png"))
		print("saved tank")
	if f == 400:
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("siphon.png"))
		print("saved siphon")
		get_tree().quit()

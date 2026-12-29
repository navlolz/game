extends Node
## Screenshots of the ray-traced reflections: the same tank from three angles, with them on and off.
var main
var t
var cam: Camera3D

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	main.hud.game_ui.visible = false
	Game.minutes = 12 * 60.0
	t = main.tanks[0]
	for pid in ["amazon_sword", "java_fern", "ludwigia", "vallisneria"]:
		t.add_plant(pid)
	t.add_decor("skull")
	for sp in ["guppy", "guppy", "betta", "platy", "angelfish"]:
		t.add_fish(sp)
	t.td.dirt = 0.0
	t.td.algae = 0.0
	cam = Camera3D.new()
	main.add_child(cam)
	cam.fov = 45
	cam.make_current()
	for ch in main.hud.get_children():
		if ch is ColorRect:
			ch.visible = false
	RenderingServer.render_loop_enabled = false
	for i in range(40):
		await get_tree().process_frame
	RenderingServer.render_loop_enabled = true
	var c: Vector3 = t.water_root.global_position + Vector3(0, t.water_h * 0.5, 0)
	var views := {"front": Vector3(0, 0.05, 1.15), "side": Vector3(0.75, 0.1, 0.85), "low": Vector3(-0.35, -0.22, 0.75), "above": Vector3(-0.35, 0.35, 1.0), "right_end": Vector3(1.75, 0.2, 0.12), "left_end": Vector3(-1.75, 0.2, 0.25)}
	for on in (OS.get_environment("ORDER") if OS.has_environment("ORDER") else "real,simple").split(","):
		Sfx.gfx.effects = 1.0
		FishMirror.off = on != "real"
		for v in views:
			if OS.has_environment("VIEW") and not v in OS.get_environment("VIEW").split(","):
				continue
			cam.global_position = c + t.global_basis * views[v]
			cam.look_at(c + Vector3(0.75 if v == "above" else 0.0, 0.05 if v == "low" else 0.0, 0))
			for i in range(8):
				await get_tree().process_frame
			t._step_timer = 0.0
			for i in range(3):
				await get_tree().process_frame
			get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("rays_%s_%s.png" % [v, on]))
			print("saved ", v, " ", on)
	get_tree().quit()

extends Node
## The same frozen moment with the real fish in the reflections and with the simple shapes: they must sit in the same places.
var main
func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	RenderingServer.render_loop_enabled = false
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	main.hud.game_ui.visible = false
	Game.minutes = 12 * 60.0
	Sfx.gfx.effects = 1.0
	var t = main.tanks[0]
	for sp in ["angelfish", "discus", "clown_loach", "fancy_goldfish"]:
		t.add_fish(sp)
	t.td.dirt = 0.0
	t.td.algae = 0.0
	if OS.has_environment("DIRT"):
		t.td.dirt = 70.0
	if OS.has_environment("FISH"):                  # other fish
		t.td.fish.clear()
		for id in OS.get_environment("FISH").split(","):
			t.td.fish.append(Game.new_fish(id))
		t.rebuild_contents()
	if OS.has_environment("HOUR"):
		Game.minutes = float(OS.get_environment("HOUR")) * 60.0
	if OS.has_environment("TWO"):                   # a neighbour right next to it
		var n := {"uid": Game.next_uid(), "type": t.fdata.type, "slot": "at_900", "tank": Game.new_tank_data(t.fdata.type)}
		for id in ["guppy", "guppy", "angelfish", "platy"]:
			n.tank.fish.append(Game.new_fish(id))
		var node = main.make_fixture(n, t.position + t.basis * Vector3(-t.W - 0.12, 0, 0), t.rotation.y)
		main.tanks.append(node)
	if OS.has_environment("TURN"):
		t.rotation.y += float(OS.get_environment("TURN"))
	var cam := Camera3D.new()
	main.add_child(cam)
	cam.fov = 45
	cam.make_current()
	for ch in main.hud.get_children():
		if ch is ColorRect:
			ch.visible = false
	for i in range(500):
		await get_tree().process_frame
	if OS.has_environment("NOSHADOW"):
		t.light.shadow_enabled = false
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	var c: Vector3 = t.water_root.global_position + t.global_basis * Vector3(0, t.water_h * 0.5, 0)
	var views := {"side": Vector3(0.8, 0.02, 0.9), "end": Vector3(-1.6, 0.0, 0.2), "low": Vector3(-0.3, -0.2, 0.7), "front": Vector3(0.0, 0.02, 1.3), "close": Vector3(-0.6, 0.0, 0.42), "wide": Vector3(-1.1, 0.0, 1.9)}
	for v in OS.get_environment("VIEW").split(","):
		cam.global_position = c + t.global_basis * views[v]
		cam.look_at(c if v != "close" else c + t.global_basis * Vector3(-1.05, 0.05, 0.0))
		for kind in ["real"] if OS.has_environment("REAL") else ["simple", "real"]:
			FishMirror.off = kind != "real"
			for i in range(3):
				await get_tree().process_frame
			t._step_timer = 0.0
			t._update_fish_step(0.2)
			t._update_mirrors(true)
			RenderingServer.render_loop_enabled = true
			for i in range(3):
				await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("mir_%s%s_%s.png" % [OS.get_environment("TAG"), v, kind]))
			RenderingServer.render_loop_enabled = false
			print("OK ", v, " ", kind, " parts ", main.get_node("FishMirror").drawn)
	get_tree().quit()

extends Node
## Algae eaters cling to the glass, leave a clean track in the algae, and it grows back.
## (needs --fixed-fps 60)   SHOTS_DIR: pictures from the front
var bad := 0
func ok(c: bool, what: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM ", what)

func _clean(t) -> float:
	if t._eat_img == null:
		return 0.0
	var s := 0.0
	for v in t._eat_img.get_data():
		s += v
	return s / 255.0 / (256.0 * 192.0)

func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	seed(4)
	var t = main.tanks[0]
	t.td.auto_feed = false
	var shots := OS.get_environment("SHOTS_DIR")
	for sp in ["pleco", "otocinclus", "mystery_snail"] if shots == "" else ["pleco"]:
		t.td.fish = []
		for i in range(3):
			t.td.fish.append(Game.new_fish(sp))
		t.td.algae = 75.0
		t.rebuild_contents()
		t.scrub()
		t.eaten = 0.0
		t.td.algae = 75.0
		t.refresh_visuals()
		await get_tree().process_frame
		Game.minutes = 12 * 60
		var grazing := 0
		var cam: Camera3D = null
		if shots != "":
			main.hud.visible = false
			cam = Camera3D.new()
			add_child(cam)
			cam.fov = 40
			cam.make_current()
		for f in t.fish_nodes:
			f._start_habit("graze")
			if shots != "":
				f.target = Vector3([-0.12, 0.08, 0.2][f.get_index() % 3], [0.2, 0.3, 0.16][f.get_index() % 3], t.D * 0.5 - maxf(f._bh * 0.5, f.L * 0.07) - 0.004)
				f.look_up = Vector3.FORWARD
				f.position = f.target
		for i in range(1500 if shots == "" else 1100):
			await get_tree().process_frame
			for f in t.fish_nodes:
				grazing += int(f.state == "graze" and f.sift_step == 1)
				if shots != "":
					f.timer = 9.0
			if cam != null:
				var f0 = t.fish_nodes[0]
				var at: Vector3 = t.water_root.to_global(f0.position)
				var far := 0.32 if i > 900 else 0.75
				cam.global_position = cam.global_position.lerp(at + Vector3(0.05, 0.02, far), 1.0 if i in [0, 901] else 0.02)
				cam.look_at(cam.global_position + Vector3(-0.05, -0.02, -far))
				RenderingServer.render_loop_enabled = (i > 885 and i < 900) or i > 1075
				if i in [898, 1095]:
					get_viewport().get_texture().get_image().save_png(shots.path_join("algae_%d.png" % i))
					print("saved ", i)
		var c := _clean(t)
		print("%s: grazing %d, clean %.2f%%, eaten %.2f" % [sp, grazing, c * 100, t.eaten])
		ok(grazing > 200, sp + " hardly grazed")
		ok(c > 0.0004, sp + " left no track")
		ok(t.eaten > 0.02, sp + " ate nothing")
		if shots == "":
			for i in range(1200):
				t._regrow_algae(0.05)
			ok(_clean(t) < c * 0.1, "algae didn't grow back: %.4f" % _clean(t))
	print("ALGAE OK" if bad == 0 else "ALGAE FAIL")
	get_tree().quit(bad)

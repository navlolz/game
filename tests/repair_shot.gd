extends Node
## Pictures of the repair job. GEAR=hob:impeller,... STEPS=start,apart,hold,broken,run,wait
func _ready() -> void:
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	await frames(120)
	Game.day = 9
	Game.backstock = {"repair_kit": 3, "filter_media": 3, "air_stone": 2, "led_basic": 2}
	var steps := OS.get_environment("STEPS").split(",", false)
	for q in OS.get_environment("GEAR").split(",", false):
		var a := q.split(":")
		var j: Dictionary = main.jobs.new_repair(a[0], a[1] if a.size() > 1 else "")
		if a.size() > 2:
			j["size"] = int(a[2])
			a[0] += a[2]
			main.job_bench.waiting.set_meta("sig", "")
			main.job_bench._sig = ""
			main.jobs.changed()
		if "wait" in steps:
			var c := Camera3D.new()
			main.job_bench.add_child(c)
			c.look_at_from_position(main.job_bench.to_global(Vector3(-0.1, 1.45, 1.35)), main.job_bench.to_global(Vector3(-0.1, 0.95, 0)))
			c.make_current()
			await shot(a[0] + "_wait")
			c.queue_free()
		if "card" in steps:
			main.job_bench.open()
			await frames(30)
			await shot(a[0] + "_card")
			main.hud.close_panel()
			await frames(5)
		main.job_bench.start_repair(j)
		var r = main.job_bench.repair
		while not r.ready_to_work:
			await get_tree().process_frame
		await frames(50)
		if "start" in steps:
			await shot(a[0] + "_start")
		if "film" in steps:          # the first part, scrubbed by hand, a picture every so often
			_film(a[0])
			const Robot := preload("res://tests/repair_robot.gd")
			Robot.PX = 12.0
			await Robot.play(self, r)
			filming = false
			continue
		for k in range(40):
			if r.next_off().is_empty():
				break
			r.click(r.next_off())
			await frames(50)
		if "apart" in steps:
			await shot(a[0] + "_apart")
		for p in r.parts.duplicate():
			if not p.d.id in OS.get_environment("HOLD").split(",") and not ("broken" in steps and p.broken) and OS.get_environment("HOLD") != "all":
				continue
			r.pick_up(p)
			await frames(70)
			if not p.broken:
				var vs: Vector2 = r.cam.unproject_position(r.to_global(r.hold_at))
				r.scrubbing = true
				var w := 250.0
				for s in range(3):
					r._last = vs + Vector2(-w, -60 + s * 34)
					for x in range(26):
						r._mouse = vs + Vector2(-w + x * 20, -60 + s * 34 + sin(x) * 8)
						r._scrub_to(r._mouse)
						await frames(1)
				r._mouse = vs + Vector2(30, 10)
				await frames(3)
			await shot("%s_hold_%s" % [a[0], p.d.id])
			r.put_down()
			await frames(35)
		if "run" in steps:
			for p in r.parts:
				if p.broken:
					r.pick_up(p)
					r.swap()
					r.put_down()
				p.map.wipe_all()
				p.done = true
				j.clean[p.d.id] = 1.0
			await frames(40)
			await shot(a[0] + "_clean")
			for k in range(10):
				if r.next_on().is_empty():
					break
				r.click(r.next_on())
				await frames(110)
			r.switch_on()
			await frames(300)
			await shot(a[0] + "_run")
		main.hud.close_panel()
		await frames(10)
		Game.jobs.erase(j)
		main.jobs.changed()
	print("saved")
	get_tree().quit()

var filming := false
func _film(n: String) -> void:
	filming = true
	var k := 0
	var i := 0
	while filming:
		await get_tree().process_frame
		k += 1
		if k % int(OS.get_environment("EVERY")) == 0:
			await shot("film_%s_%02d" % [n, i])
			i += 1

func frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func shot(n: String) -> void:
	RenderingServer.render_loop_enabled = true
	for q in range(3):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("rep_%s.png" % n))
	RenderingServer.render_loop_enabled = false

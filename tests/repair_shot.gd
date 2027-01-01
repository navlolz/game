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
			if not p.broken and "spray" in steps:
				var mid: Vector2 = r.cam.unproject_position(r.to_global(r.hold_at))
				r._mouse = mid
				r.spraying = true
				await frames(38)
				await shot("%s_spray_%s" % [a[0], p.d.id])
				r.spraying = false
				await frames(30)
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
			if "rinse" in steps:
				for sx in range(5000):
					var x: float = r._mouse.x
					if p.map.cleaned() > 0.8: break
					p.map.scrub(p.map.origin + Vector3(randf() * p.map.nx, randf() * p.map.ny, randf() * p.map.nz) * p.map.cell, p.r * 0.4, 0.9)
				r._scrubbed_off(p)
				r._mouse = r.cam.unproject_position(r.to_global(r.hold_at)) + Vector2(-90, -10)
				await frames(20)
				await shot("%s_suds_%s" % [a[0], p.d.id])
				r.spraying = true
				await frames(16)
				await shot("%s_rinse_%s" % [a[0], p.d.id])
				r.spraying = false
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
			if "pack" in steps:
				r.pack_up()
				if r.draining:
					while r.draining and r._water.scale.y > 0.5:
						await get_tree().process_frame
					await shot("%s_drain" % a[0])
					while r.pack == null:
						await get_tree().process_frame
				for t in [40, 45, 40]:
					await frames(t)
					await shot("%s_pack%d" % [a[0], t if t != 40 or r.pack.k > 9 else (1 if r.pack.taping else 0)])
				while not r.pack.taping:
					await frames(1)
				r.pack.pull(0.55)
				await frames(12)
				await shot(a[0] + "_tape")
				r.pack.pull(1.0)
				await frames(60)
				await shot(a[0] + "_packed")
				j.packed = true
				await frames(140)
				var c2 := Camera3D.new()
				main.job_bench.add_child(c2)
				c2.look_at_from_position(main.job_bench.to_global(Vector3(-0.3, 1.45, 1.25)), main.job_bench.to_global(Vector3(-0.3, 0.95, 0)))
				c2.make_current()
				await frames(10)
				await shot(a[0] + "_bench")
				c2.queue_free()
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

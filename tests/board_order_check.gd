extends Node
## Ordering straight from the jobs board, repairs opening early with a full staff, and first steps the staff do for you.
var bad := 0
func ok(c: bool, m: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM: ", m)
func frames(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame
func until(f: Callable, secs: float) -> bool:
	for i in range(int(secs * 60)):
		if f.call(): return true
		await get_tree().process_frame
	return f.call()

func _ready() -> void:      # runs with --fixed-fps 60
	seed(7)
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	main.spawn_t = 1e9
	Game.money = 4000.0
	Game.xp = 99999
	var jobs = main.jobs
	await frames(30)
	ok(Game.jobs.is_empty() and not Jobs.repairs_open(), "repairs on day one without staff")
	ok(not main.hud._first_steps()[1][1], "fern step done by itself")
	for t in ["cashier", "aquarist"]: Game.hire(t)
	main.refresh_staff()
	await frames(20)
	ok(Game.jobs.is_empty(), "repairs with two employees")
	for b in main.box_root.get_children():
		b.set_meta("dropped_ms", -99999)        # they have been standing there for a while
	Game.hire("stocker")
	main.refresh_staff()
	await frames(20)
	ok(jobs.count("repair") == 1, "no repair with all three hired: %d" % jobs.count("repair"))
	ok(await until(func(): return main.hud._first_steps().slice(0, 3).all(func(s): return s[1]), 120), "first steps stuck: %s" % [main.hud._first_steps().map(func(s): return s[1])])
	# a second one comes during the day when the first is done
	Game.jobs.clear()
	Game.set_open(true)
	jobs.next_drop = 0.0
	Game.minutes = maxf(Game.minutes, 10 * 60)
	await frames(10)
	ok(jobs.count("repair") == 1, "nothing dropped off during the day")
	for d in range(12):
		Game.jobs.clear()
		jobs.morning()
		ok(jobs.count("repair") in [1, 2], "a morning without repairs")
	Game.jobs.clear()
	# order the spare, a special order and aquarium parts at the board
	var rj: Dictionary = jobs.new_repair("hob", "impeller")
	var id := Jobs.spare_for(rj)
	Game.backstock.erase(id)
	var sj: Dictionary = jobs.new_special()
	var bj: Dictionary = jobs.new_setup()
	Game.minutes = 11 * 60
	main.job_bench.open()
	await frames(4)
	var find := func(txt: String) -> Array: return main.job_bench.box.find_children("*", "Button", true, false).filter(func(b): return txt in b.text and not b.is_queued_for_deletion())
	var was := Game.money
	var orders: int = Game.pending_orders.size()
	if jobs.stock(id) == 0:
		ok(find.call("Order ").size() >= 1, "no order button")
		find.call("Order ")[0].pressed.emit()
		await frames(2)
		ok(Game.pending_orders.size() == orders + 1 and Game.money < was, "not ordered")
		ok(jobs.coming(id) > 0 and jobs.coming_at(id) != "", "not on its way")
	# every part of the aquarium, chosen there and then
	for i in range(6):
		var pick: String = JobData.options(i).filter(func(o): return Jobs.liked(bj, i, o) and jobs.can_order(o))[0]
		main.job_bench.open_part = i
		main.job_bench._fill()
		await frames(2)
		var bs: Array = find.call(Data.item_name(pick) + "  (")
		ok(bs.size() == 1, "%s isn't offered" % pick)
		if bs.size() == 1:
			bs[0].pressed.emit()
			await frames(2)
			ok(bj.parts[i] == pick or bj.get("wish", {}).get(str(i), "") == pick, "%s not chosen" % pick)
	if OS.get_environment("SHOTS_DIR") != "":
		RenderingServer.render_loop_enabled = true
		for i in range(6): await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("board.png"))
		RenderingServer.render_loop_enabled = false
	main.hud.close_panel()
	var data: Dictionary = JSON.parse_string(JSON.stringify(bj))
	ok(data.has("wish"), "wishes lost when saving")
	Engine.time_scale = 1.0
	ok(await until(func(): return jobs.complete(bj), 240), "parts never arrived: %s %s" % [bj.parts, bj.get("wish", {})])
	ok(bj.get("wish", {}).is_empty(), "wishes left over")
	print("BOARD OK" if bad == 0 else "BOARD FAIL")
	get_tree().quit(bad)

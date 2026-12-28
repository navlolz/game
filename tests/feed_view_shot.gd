extends Node
## The feeding game: pouring, then close up on what floats. Pictures when rendered, checks always.
var bad := 0
func ok(c: bool, m: String) -> void:
	if not c:
		bad += 1
		print("PROBLEM: ", m)
func snap(nm: String) -> void:
	var d := OS.get_environment("SHOTS_DIR")
	if d == "":
		return
	RenderingServer.render_loop_enabled = true
	for i in range(8):
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(d.path_join(nm + ".png"))
	print("saved ", nm)
	RenderingServer.render_loop_enabled = false
func wait(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame

func _ready() -> void:      # runs with --fixed-fps 60
	seed(3)
	RenderingServer.render_loop_enabled = false
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	main.hud.help_panel.visible = false
	var t = main.tanks[0]
	for fd in t.td.fish:
		fd.hunger = 3.0          # nobody eats what we want to look at
	main.player.global_position = t.global_transform * Vector3(0, 0, 1.0)
	await wait(100)
	main.start_feeding(t)
	var g = main.feed_game
	await wait(40)
	g.target = Vector3(0.05, t.water_h, 0.05)
	g.pouring = true
	await wait(50)
	await snap("fv_pour")
	await wait(25)
	g.pouring = false
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	for i in range(14):
		g._unhandled_input(wheel)
	var d0: float = g._now[1]
	await wait(60)
	ok(g._now[1] < d0 * 0.4, "the wheel doesn't zoom")
	var fl := []
	for b in t.food_bits:
		if float(b.get_meta("float", 0.0)) > 0.0:
			fl.append(b)
	ok(fl.size() > 8, "hardly any flakes float: %d" % fl.size())
	await snap("fv_close")
	var worst := 0.0
	var pairs := 0
	for i in range(fl.size()):
		ok(absf(fl[i].position.y - t.water_h) < 0.012, "a floating flake is not at the surface")
		for j in range(i):
			var l := Vector2(fl[i].position.x - fl[j].position.x, fl[i].position.z - fl[j].position.z).length()
			var touch: float = fl[i].get_meta("surf").r + fl[j].get_meta("surf").r
			worst = maxf(worst, touch - l)
			pairs += int(l < touch + 0.0025)
	print("%d afloat, %d touching pairs, deepest overlap %.1f mm" % [fl.size(), pairs, worst * 1000.0])
	ok(worst < 0.005, "floating flakes lie through each other")
	ok(pairs > 2, "floating flakes don't cling together")
	g.view_tilt = 0.7
	g.view_at = Vector3(fl[0].position.x, 0, fl[0].position.z)
	g.view_dist = 0.16
	await wait(30)
	await snap("fv_top")
	g.view_tilt = -0.4
	g._zoom(0.7)
	await wait(50)
	await snap("fv_low")
	Input.action_press("move_right")
	var x0: float = g.view_at.x
	await wait(20)
	Input.action_release("move_right")
	ok(g.view_at.x > x0 + 0.02, "D doesn't move the view")
	await wait(900)
	var up := 0
	for b in t.food_bits:
		up += int(float(b.get_meta("float", 0.0)) > 0.0)
	ok(up == 0, "%d flakes never sink" % up)
	main.hud.close_panel()
	print("FEED VIEW OK" if bad == 0 else "FEED VIEW FAIL")
	get_tree().quit()

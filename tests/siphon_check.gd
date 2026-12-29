extends Node
## Counts frames: run with --fixed-fps 60.
## Gravel vacuum mini-game: sweeping the siphon over the gravel removes dirt, dirty water travels
## along the hose, the bucket fills, and finishing lowers the tank's dirt.
var main
var sg
var t
var f := 0
var start_dirt := 0.0

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	t = main.tanks[0]
	t.td.dirt = 70.0
	start_dirt = 70.0
	main.start_siphon(t)
	sg = main.siphon_game
	assert(sg != null and sg.cells.size() > 10, "siphon game didn't start")
	assert(get_viewport().get_camera_3d() == sg.cam, "siphon camera not active")

var best_y := 0.0

func _process(_d: float) -> void:
	if sg == null:
		return
	f += 1
	# sweep back and forth across the gravel with the button held
	var W: float = minf(t.W, 1.2)      # a hand moves at the same speed over any tank
	var D: float = t.D
	var row := (f / 240) % 4
	var x := -W * 0.45 + W * 0.9 * fmod(f / 240.0, 1.0)
	sg.target = Vector3(x, sg.floor_top, -D * 0.35 + row * D * 0.23)
	sg.pressing = true
	if f == 40 and OS.get_environment("SHOTS_DIR") != "":
		get_viewport().get_texture().get_image().save_png(OS.get_environment("SHOTS_DIR").path_join("siphon_stir.png"))
	if f in [60, 200, 330]:       # the view reaches the back and both ends, and what you point at is where the siphon goes
		var e := InputEventMouseButton.new()
		e.button_index = MOUSE_BUTTON_WHEEL_UP if f == 60 else MOUSE_BUTTON_WHEEL_DOWN
		e.pressed = true
		e.factor = 1.0
		for q in range(24):
			sg._unhandled_input(e)
		Input.action_press("move_left" if f == 60 else "move_right")
		Input.action_press("move_forward")
	if f in [199, 329]:
		var far: float = sg.view_dist
		var corner := Vector3(signf(sg.view_at.x) * (t.W * 0.5 - 0.02), sg.floor_top, -t.D * 0.5 + 0.03)
		assert(absf(sg.view_at.x) > t.W * 0.5 - 0.1 and sg.view_at.z < -t.D * 0.5 + 0.07, "the view doesn't get to the back corner: %s" % corner)
		assert((far < 0.4) == (f == 199), "zoom does nothing: %.2f" % far)
		var on: Vector2 = sg.cam.unproject_position(t.water_root.to_global(corner))
		var vs: Vector2 = get_viewport().get_visible_rect().size
		assert(on.x > 384.0 and on.x < vs.x and on.y > 0.0 and on.y < vs.y, "the corner is off the screen or behind the panel: %s" % on)
		sg._aim(on)
		assert(absf(sg.target.x) > t.W * 0.4 and sg.target.z < -t.D * 0.35, "pointing at the corner sends the siphon to %s" % sg.target)
		for a in ["move_left", "move_right", "move_forward"]:
			Input.action_release(a)
	if f > 90 and f < 120:
		for i in sg.bed.moving:
			best_y = maxf(best_y, sg.bed.pos[i].y)
	if f == 120:
		assert(sg.bed.moving.size() > 10, "no gravel stirred around the nozzle")
		var top_y := best_y       # the highest of the last half second: a single frame can fall between two stones
		for i in sg.bed.moving:
			top_y = maxf(top_y, sg.bed.pos[i].y)
		print("stones moving %d, highest %.3f above the bed" % [sg.bed.moving.size(), top_y - sg.floor_top])
		assert(top_y > sg.floor_top + 0.02, "no stones lifted inside the tube")
		var up := 0
		for i in sg.bed.moving:
			up += int(sg.bed.pos[i].y > sg.floor_top + 0.015)
		assert(up <= 14 and sg.bed.moving.size() < 130, "too many stones: %d up the tube, %d moving" % [up, sg.bed.moving.size()])
		assert(sg.bed.under_i.visible and sg.bed.under.instance_count > 1000, "no stones underneath")
		var mx := 0.0
		for v in sg.hist:
			mx = maxf(mx, v)
		print("dirty water in hose: %.2f, intake %.2f" % [mx, sg.intake])
		assert(mx > 0.2, "no dirty water travelling up the hose")
	if f == 700:
		var cleaned: float = sg.cleaned_fraction()
		var bucket: float = sg.bucket_fill
		print("cleaned %.0f%%, bucket %.0f%%" % [cleaned * 100.0, bucket * 100.0])
		if cleaned < 0.3 or bucket < 0.1:
			print("SIPHON FAIL")
			get_tree().quit()
			return
		main.hud.close_panel()
		await get_tree().process_frame
		print("dirt %.1f -> %.1f" % [start_dirt, t.td.dirt])
		assert(t.td.dirt < start_dirt - 5.0, "dirt not reduced")
		assert(get_viewport().get_camera_3d() == main.player.cam, "camera not restored")
		assert(t.front_glass.visible, "the front glass is still away")
		print("SIPHON OK")
		get_tree().quit()

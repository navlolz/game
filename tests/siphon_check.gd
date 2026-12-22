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
	if f == 120:
		assert(sg.bed.moving.size() > 10, "no gravel stirred around the nozzle")
		var top_y := 0.0
		for i in sg.bed.moving:
			top_y = maxf(top_y, sg.bed.pos[i].y)
		print("stones moving %d, highest %.3f above the bed" % [sg.bed.moving.size(), top_y - sg.floor_top])
		assert(top_y > sg.floor_top + 0.02, "no stones lifted inside the tube")
		var mx := 0.0
		for v in sg.hist:
			mx = maxf(mx, v)
		print("dirty water in hose: %.2f, intake %.2f" % [mx, sg.intake])
		assert(mx > 0.2, "no dirty water travelling up the hose")
	if f == 700:
		var cleaned: float = sg.cleaned_fraction()
		var bucket: float = sg.bucket_fill
		print("cleaned %.0f%%, bucket %.0f%%" % [cleaned * 100.0, bucket * 100.0])
		if cleaned < 0.15 or bucket < 0.1:
			print("SIPHON FAIL")
			get_tree().quit()
			return
		main.hud.close_panel()
		await get_tree().process_frame
		print("dirt %.1f -> %.1f" % [start_dirt, t.td.dirt])
		assert(t.td.dirt < start_dirt - 5.0, "dirt not reduced")
		assert(get_viewport().get_camera_3d() == main.player.cam, "camera not restored")
		print("SIPHON OK")
		get_tree().quit()

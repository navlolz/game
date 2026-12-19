extends Node
## Hand feeding: pouring drops flakes, fish eat them and get fuller.
var main
var fg
var t
var f := 0
var h0 := 0.0

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	while not main.world_ready:
		await get_tree().process_frame
	t = main.tanks[0]
	for fd in t.td.fish:
		fd.hunger = 80.0
	main.start_feeding(t)
	fg = main.feed_game
	h0 = fg._avg_hunger()
	assert(get_viewport().get_camera_3d() == fg.cam, "feeding camera not active")

func _process(_d: float) -> void:
	if fg == null:
		return
	f += 1
	if f < 90:
		fg.target = Vector3(-0.1 + f * 0.002, t.water_h, 0.0)
		fg.pouring = true
	elif f == 90:
		fg.pouring = false
		print("dropped ", fg.dropped)
		assert(fg.dropped > 5, "no flakes poured")
	if f == 1500:
		var h1: float = fg._avg_hunger()
		print("hunger %.1f -> %.1f" % [h0, h1])
		main.hud.close_panel()
		if h1 < h0 - 5.0 and get_viewport().get_camera_3d() == main.player.cam:
			print("FEEDGAME OK")
		else:
			print("FEEDGAME FAIL")
		get_tree().quit()

extends Node
## Screenshots of the FinFeed phone (with real store photos) and the achievements tab. Run with xvfb-run.
var main
var f := 0
var dir := ""
var stage := 0

func _ready() -> void:
	dir = OS.get_environment("SHOTS_DIR")
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	main.hud.help_panel.visible = false
	Game.minutes = 9 * 60
	Game.sec_per_game_min = 0.05
	Game.set_open(true)
	Game.backstock["flakes"] = 40

func _process(_d: float) -> void:
	f += 1
	if f == 20 and stage == 0:
		stage = -1
		_make_posts()
	if stage == 1 and f == 30:
		get_viewport().get_texture().get_image().save_png(dir.path_join("feed.png"))
		main.hud.close_panel()
		main.hud.open_computer()
		main.hud.comp_tabs.current_tab = 9
	if stage == 1 and f == 60:
		get_viewport().get_texture().get_image().save_png(dir.path_join("achievements.png"))
		print("saved")
		get_tree().quit()

func _make_posts() -> void:
	var soc = main.social
	var t = main.tanks[0]
	var reviews := [
		[5, [{"kind": "fish", "id": "neon_tetra", "qty": 3, "price": 3.99}], []],
		[2, [], ["Prices too high", "Long checkout lines"]],
		[4, [{"kind": "product", "id": "flakes", "qty": 1, "price": 5.99}], []],
	]
	for rv in reviews:
		var post := {"id": Game.next_uid(), "user": soc._username(), "color": soc.AVATAR_COLORS.pick_random(),
			"stars": rv[0], "text": soc._review_text(rv[0], rv[1], rv[2], t), "likes": 0, "liked": false,
			"day": Game.day, "min": Game.minutes, "photo": ""}
		if rv[0] != 2:
			post.photo = await soc._take_photo(t, post.id)
		soc._publish(post)
	Game.track("customers", 1)
	Game.track("fish_sold", 12)
	print("posts=", Game.posts.size(), " followers=", Game.followers, " photo=", Game.posts[0].photo)
	main.hud.open_finfeed()
	stage = 1
	f = 0

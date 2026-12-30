extends Node
## Headless check: the store's FinFeed profile, photo mode, photo scoring and posting your own photo.
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(5):
		await get_tree().process_frame
	var hud = main.hud
	var soc = main.social
	var t = main.tanks[0]
	t.add_plant("java_fern")
	t.add_decor("skull")
	# a customer review so the rating has something to average
	soc._publish({"id": Game.next_uid(), "user": "fishfan", "color": "3498db", "stars": 4, "text": "nice",
		"likes": 0, "liked": false, "day": Game.day, "min": Game.minutes, "photo": ""})
	# stand in front of the tank and look at it
	var p = main.player
	var front: Vector3 = t.global_transform * Vector3(0, 0, t.D * 0.5 + 1.0)
	p.global_position = Vector3(front.x, p.global_position.y, front.z)
	p.look_at(Vector3(t.global_position.x, p.global_position.y, t.global_position.z), Vector3.UP)
	p.pitch = -0.3
	for i in range(3):
		await get_tree().process_frame
	var cam: Camera3D = get_viewport().get_camera_3d()
	cam.look_at(t.water_root.global_position + Vector3(0, t.water_h * 0.5, 0))
	var score_tank: float = soc.photo_score(cam)
	cam.look_at(cam.global_position - (t.global_position - cam.global_position))   # turn away
	var score_away: float = soc.photo_score(cam)
	print("photo score at tank %.1f, looking away %.1f" % [score_tank, score_away])
	# photo mode -> composer -> post
	hud.open_finfeed()
	hud.start_photo_mode()
	var mode_ok: bool = hud.photo_mode and not hud.game_ui.visible
	await hud._snap_photo()
	var composer_ok: bool = hud.current_panel != null and not hud.photo_mode and hud.game_ui.visible
	var f0 := Game.followers
	var post: Dictionary = soc.publish_own("", "Look at my tank", score_tank)
	var own_ok: bool = soc.own_posts().size() == 1 and post.user == soc.store_handle() and Game.followers >= f0
	var rating_ok: bool = is_equal_approx(soc.average_rating(), 4.0) and soc.review_count() == 1
	hud.close_panel()
	hud.feed_tab = "profile"
	hud.open_finfeed()
	await get_tree().process_frame
	var likes0 := int(post.likes)
	soc.toggle_like(post)
	own_ok = own_ok and post.liked and int(post.likes) == likes0 + 1
	var profile_ok: bool = hud.current_panel != null
	hud.close_panel()
	print("photo mode %s, composer %s, own post %s (followers %d -> %d), rating ignores own %s, profile %s" % [
		mode_ok, composer_ok, own_ok, f0, Game.followers, rating_ok, profile_ok])
	var ok: bool = score_tank > 2.0 and score_away < 0.5 and mode_ok and composer_ok and own_ok and rating_ok and profile_ok
	print("FINFEED POST OK" if ok else "FINFEED POST FAIL")
	get_tree().quit(0 if ok else 1)

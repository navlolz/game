extends Node
## FinFeed: a little social network where customers post reviews (and photos) of the store.
## Posts live in Game.posts (newest first) and are saved; photos are PNGs in user://finfeed/.

const PHOTO_DIR := "user://finfeed/"
const PHOTO_SIZE := Vector2i(480, 270)
const MAX_POSTS := 40

var main
var photo_cache := {}     # path -> ImageTexture
var _pending := []        # [{post, delay}] reviews waiting to be posted ("posted from home")
var _like_t := 0.0
var _vp: SubViewport
var _cam: Camera3D

const FIRST := ["fish", "tetra", "reef", "guppy", "betta", "aqua", "coral", "pleco", "shrimp", "tank", "bubble",
	"neon", "molly", "cichlid", "koi", "angel", "snail", "plant", "scape", "fin"]
const SECOND := ["fan", "mom", "dad", "keeper", "lover", "nerd", "queen", "king", "guy", "gal", "life", "addict",
	"daily", "vibes", "squad", "boss", "kid", "hobby", "dreams", "tok"]
const AVATAR_COLORS := ["e74c3c", "3498db", "2ecc71", "f1c40f", "9b59b6", "e67e22", "1abc9c", "ff7eb3", "34495e", "16a085"]

func setup(p_main) -> void:
	main = p_main
	DirAccess.make_dir_recursive_absolute(PHOTO_DIR)

func can_photograph() -> bool:
	return DisplayServer.get_name() != "headless"

# ------------------------------------------------------------------ reviews
## Called when a customer walks out. Builds their review (maybe with a photo) and posts it a bit later.
func customer_left_store(c) -> void:
	var bought: Array = c.cart
	var complaints: Array = c.complaints
	if bought.is_empty() and complaints.is_empty():
		return
	var stars := 5
	for r in complaints:
		stars -= 2 if r in ["Wrong change", "Dirty tanks", "Dead fish on display", "Sick fish"] else 1
	if c.has_meta("perfect_change") and stars < 5:
		stars += 1
	var tank = _favorite_tank(c)
	var pretty := 0
	if tank != null:
		pretty = tank.td.plants.size() + tank.td.decor.size()
		if pretty >= 5 and tank.quality() > 70.0:
			stars += 1
	if Game.reputation < 30.0:
		stars -= 1
	stars = clampi(stars, 1, 5)
	# unhappy people almost always post; happy ones sometimes
	var chance := 0.85 if stars <= 2 else (0.3 + Game.followers / 4000.0)
	if randf() > minf(chance, 0.75 if stars > 2 else 0.9):
		return
	var post := {
		"id": Game.next_uid(), "user": _username(), "color": AVATAR_COLORS.pick_random(),
		"stars": stars, "text": _review_text(stars, bought, complaints, tank),
		"likes": 0, "liked": false, "day": Game.day, "min": Game.minutes, "photo": "",
	}
	if tank != null and can_photograph() and randf() < 0.65:
		post.photo = await _take_photo(tank, post.id)
	_pending.append({"post": post, "delay": randf_range(15.0, 45.0)})

func _favorite_tank(c):
	for it in c.cart:
		if it.kind == "fish":
			var t = main.find_tank_with(it.id)
			if t != null:
				return t
	if main.tanks.is_empty():
		return null
	return main.tanks.pick_random()

func _username() -> String:
	var n: String = FIRST.pick_random() + ("_" if randf() < 0.5 else "") + SECOND.pick_random()
	if randf() < 0.6:
		n += str(randi_range(1, 99))
	return n

func _review_text(stars: int, bought: Array, complaints: Array, tank) -> String:
	var store := Game.store_name
	var fish_names := []
	var items := []
	for it in bought:
		if it.kind == "fish":
			fish_names.append("%d %s" % [it.qty, Data.item_name(it.id)])
		else:
			items.append(Data.item_name(it.id))
	var lines := []
	if stars >= 4:
		if not fish_names.is_empty():
			lines.append(["Just brought home %s from %s!" % [fish_names[0], store],
				"New babies! Picked up %s at %s today." % [fish_names[0], store],
				"Look who's coming home with me - %s from %s." % [fish_names[0], store]].pick_random())
		elif not items.is_empty():
			lines.append(["Grabbed %s at %s. Friendly place." % [items[0], store],
				"Supply run at %s - got %s." % [store, items[0]]].pick_random())
	else:
		lines.append(["Went to %s today..." % store, "Not impressed with %s." % store,
			"Mixed feelings about %s." % store].pick_random())
	for r in complaints:
		lines.append({
			"Prices too high": "Prices are way too high.",
			"Out of stock": "Half the shelves were empty.",
			"Fish out of stock": "They didn't have the fish I wanted.",
			"Dirty tanks": "Some tanks were green and filthy. Clean your tanks!",
			"Dead fish on display": "There were DEAD fish floating in a display tank. Gross.",
			"Sick fish": "The fish looked sick. Wouldn't buy here.",
			"Long checkout lines": "Waited forever at the register.",
			"Wrong change": "Cashier gave me the wrong change!!",
		}.get(r, "Something felt off."))
	if tank != null and stars >= 4:
		var counts: Dictionary = tank.fry_counts()
		if not counts.is_empty():
			lines.append("They have baby %s swimming around, so cute!" % Data.FISH[counts.keys()[0]].name)
		elif tank.td.plants.size() >= 3:
			lines.append(["The planted tanks are gorgeous.", "Their aquascapes are so green and lush!"].pick_random())
		for d in tank.td.decor:
			if Data.DECOR[d.id].get("hide", false) and randf() < 0.5:
				lines.append("A fish was hiding inside the %s, lol." % Data.DECOR[d.id].name.to_lower())
				break
	var tags := ["#fishkeeping", "#aquarium", "#fishtank", "#plantedtank", "#localfishstore", "#tankgoals"]
	if stars <= 2:
		tags = ["#disappointed", "#fishkeeping", "#doBetter"]
	lines.append(tags.pick_random())
	return " ".join(lines)

func _process(delta: float) -> void:
	for p in _pending.duplicate():
		p.delay -= delta
		if p.delay <= 0.0:
			_pending.erase(p)
			_publish(p.post)
	# other people like posts over time, more with more followers and better reviews
	_like_t -= delta
	if _like_t <= 0.0:
		_like_t = 6.0
		for i in range(mini(Game.posts.size(), 10)):
			var po: Dictionary = Game.posts[i]
			var age_days: int = Game.day - int(po.day)
			if age_days > 2:
				continue
			var gain := randi_range(0, int(1 + Game.followers * 0.004 * po.stars))
			po.likes = int(po.likes) + gain
			if gain > 0 and po.stars >= 4 and randf() < 0.3:
				_add_followers(1)

func _publish(post: Dictionary) -> void:
	Game.posts.push_front(post)
	while Game.posts.size() > MAX_POSTS:
		var old: Dictionary = Game.posts.pop_back()
		if old.photo != "" and FileAccess.file_exists(old.photo):
			DirAccess.remove_absolute(old.photo)
	post.likes = randi_range(0, 2 + int(Game.followers * 0.02 * post.stars / 5.0))
	_add_followers((int(post.stars) - 3) * randi_range(1, 4) + (2 if post.photo != "" and post.stars >= 4 else 0))
	Game.change_rep(0.4 if post.stars >= 4 else (-0.8 if post.stars <= 2 else 0.0))
	if post.stars == 5:
		Game.track("five_star")
	Game.emit_signal("new_post", post)

func _add_followers(n: int) -> void:
	Game.followers = maxi(0, Game.followers + n)
	Game.track_max("followers", Game.followers)

func toggle_like(post: Dictionary) -> void:
	post.liked = not post.liked
	post.likes = int(post.likes) + (1 if post.liked else -1)
	if post.liked:
		Sfx.play("like", -4.0)
		if not post.get("like_counted", false):
			post.like_counted = true
			Game.track("likes_given")
			if int(post.stars) >= 4:
				_add_followers(1)   # the poster appreciates it and tells their friends

func average_rating() -> float:
	if Game.posts.is_empty():
		return 0.0
	var s := 0.0
	for p in Game.posts:
		s += float(p.stars)
	return s / Game.posts.size()

# ------------------------------------------------------------------ photos
## Renders the store from a customer's point of view in front of a tank. Returns the saved PNG path.
func _take_photo(tank, id: int) -> String:
	if _vp == null:
		_vp = SubViewport.new()
		_vp.size = PHOTO_SIZE
		_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_cam = Camera3D.new()
		_cam.fov = 62
		_vp.add_child(_cam)
		add_child(_vp)
	var front: Vector3 = tank.global_transform * Vector3(randf_range(-0.3, 0.3), 0, tank.D * 0.5 + randf_range(0.7, 1.3))
	var eye := front + Vector3(0, randf_range(1.15, 1.5), 0)
	var look: Vector3 = tank.water_root.global_position + tank.global_basis * Vector3(randf_range(-0.15, 0.15), tank.water_h * 0.5, 0)
	_cam.global_transform = Transform3D(Basis.looking_at(look - eye, Vector3.UP), eye)
	_cam.current = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	for k in range(3):
		await get_tree().process_frame
	var img := _vp.get_texture().get_image()
	if img == null or img.is_empty():
		return ""
	var path := PHOTO_DIR + "post_%d.png" % id
	img.save_png(path)
	photo_cache[path] = ImageTexture.create_from_image(img)
	return path

func photo_texture(path: String) -> Texture2D:
	if path == "":
		return null
	if photo_cache.has(path):
		return photo_cache[path]
	if not FileAccess.file_exists(path):
		return null
	var img := Image.load_from_file(path)
	if img == null:
		return null
	var tex := ImageTexture.create_from_image(img)
	photo_cache[path] = tex
	return tex

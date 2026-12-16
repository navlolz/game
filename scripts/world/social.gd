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
	var stylish := Game.decor_score() >= 6
	if stylish and stars < 5 and randf() < 0.4:
		stars += 1   # people love a store that looks nice
	stars = clampi(stars, 1, 5)
	# unhappy people almost always post; happy ones sometimes
	var chance := 0.85 if stars <= 2 else (0.3 + Game.followers / 4000.0)
	if randf() > minf(chance, 0.75 if stars > 2 else 0.9):
		return
	var post := {
		"id": Game.next_uid(), "user": _username(), "color": AVATAR_COLORS.pick_random(),
		"stars": stars, "text": _review_text(stars, bought, complaints, tank) + (
			" " + ["Love how the store looks, too!", "The posters and decor are so cute.", "Such a nicely decorated shop."].pick_random()
			if stylish and stars >= 4 and randf() < 0.35 else ""),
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
			var weight: float = float(po.get("score", 0.0)) / 2.0 if po.get("own", false) else float(po.stars)
			var gain := randi_range(0, int(1 + Game.followers * 0.004 * weight))
			po.likes = int(po.likes) + gain
			if gain > 0 and weight >= 4.0 and randf() < 0.3:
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
	var s := 0.0
	var n := 0
	for p in Game.posts:
		if not p.get("own", false):
			s += float(p.stars)
			n += 1
	return s / n if n > 0 else 0.0

func review_count() -> int:
	var n := 0
	for p in Game.posts:
		if not p.get("own", false):
			n += 1
	return n

# ------------------------------------------------------------------ the store's own account
const STORE_COLOR := "1e88b4"
const CAPTIONS := ["Fresh fish just arrived - come say hi!", "Our planted tank is looking amazing today.",
	"Tank of the week!", "Who wants to take one of these beauties home?", "Freshly cleaned and sparkling.",
	"Look at these little guys go!", "New aquascape, what do you think?", "Feeding time is the best time.",
	"Open today 8 AM to 8 PM. Come visit!", "Our baby fish are growing up so fast."]

func store_handle() -> String:
	var h := ""
	for ch in Game.store_name.to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			h += ch
	return h if h != "" else "mystore"

func own_posts() -> Array:
	return Game.posts.filter(func(p): return p.get("own", false))

func total_own_likes() -> int:
	var n := 0
	for p in own_posts():
		n += int(p.likes)
	return n

## How good a photo is (0..10): which tanks are in the shot, how close and centred they are,
## and how nice they look (plants, decorations, fish, babies, clean water).
func photo_score(cam: Camera3D) -> float:
	if cam == null:
		return 0.0
	var vp_size := cam.get_viewport().get_visible_rect().size
	var best := 0.0
	var extra := 0.0
	for t in main.tanks:
		var c: Vector3 = t.water_root.global_position + t.global_basis * Vector3(0, t.water_h * 0.5, 0)
		if cam.is_position_behind(c):
			continue
		var sp := cam.unproject_position(c)
		var off := (sp / vp_size - Vector2(0.5, 0.5)).length()   # 0 = dead centre
		if off > 0.6:
			continue
		var dist := cam.global_position.distance_to(c)
		var framing := clampf(1.0 - off * 1.3, 0.0, 1.0) * clampf(2.2 / maxf(dist, 0.5), 0.2, 1.0)
		var living: int = t.living_fish().size()
		var looks: float = clampf(float(t.td.plants.size() + t.td.decor.size()) * 0.7 + living * 0.25, 0.0, 6.0)
		if not t.fry_counts().is_empty():
			looks += 1.0
		looks *= clampf(t.quality() / 100.0, 0.2, 1.0)    # nobody likes a photo of a dirty tank
		if t.td.fish.any(func(f): return f.dead):
			looks *= 0.4
		var sc := framing * (2.0 + looks)
		if sc > best:
			extra += best * 0.25
			best = sc
		else:
			extra += sc * 0.25
	return clampf(best + extra, 0.0, 10.0)

## Snap the player's current view (without the HUD). Returns the saved PNG path, or "".
func snap_player_view(id: int) -> String:
	if not can_photograph():
		return ""
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	if img == null or img.is_empty():
		return ""
	# crop the middle to 16:9, then shrink to the feed's photo size
	var w := img.get_width()
	var h := img.get_height()
	var cw := mini(w, int(h * 16.0 / 9.0))
	var ch := mini(h, int(cw * 9.0 / 16.0))
	img = img.get_region(Rect2i((w - cw) / 2, (h - ch) / 2, cw, ch))
	img.resize(PHOTO_SIZE.x, PHOTO_SIZE.y, Image.INTERPOLATE_BILINEAR)
	var path := PHOTO_DIR + "own_%d.png" % id
	img.save_png(path)
	photo_cache[path] = ImageTexture.create_from_image(img)
	return path

## Post from the store's account. Good photos earn likes and followers; posting too often wears people out.
func publish_own(photo: String, caption: String, score: float) -> Dictionary:
	var recent := 0
	for p in own_posts():
		var ago: float = (Game.day - int(p.day)) * 1440.0 + Game.minutes - float(p.min)
		if ago < 180.0:
			recent += 1
	var fatigue := 1.0 / (1.0 + recent)
	var post := {
		"id": Game.next_uid(), "user": store_handle(), "color": STORE_COLOR, "own": true,
		"stars": 0, "text": caption.strip_edges() if caption.strip_edges() != "" else CAPTIONS.pick_random(),
		"likes": 0, "liked": false, "day": Game.day, "min": Game.minutes, "photo": photo,
		"score": snappedf(score * fatigue, 0.1),
	}
	Game.posts.push_front(post)
	while Game.posts.size() > MAX_POSTS:
		var old: Dictionary = Game.posts.pop_back()
		if old.photo != "" and FileAccess.file_exists(old.photo):
			DirAccess.remove_absolute(old.photo)
	var q: float = post.score
	post.likes = randi_range(0, 1 + int(Game.followers * 0.01 * q / 10.0 * 4.0))
	_add_followers(int(round(q * 0.8 * randf_range(0.7, 1.3))) + (1 if photo != "" else 0))
	if q >= 6.0:
		Game.change_rep(0.3)
	Game.track("own_posts")
	Sfx.play("post", -6.0)
	return post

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

extends Node
## Headless check: customers have their own FinFeed accounts, come back as regulars, and it all saves.
var main

func _ready() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(5):
		await get_tree().process_frame
	var ok := true
	var soc = main.social
	var returning := 0
	for day in range(1, 12):
		Game.day = day
		for i in range(8):
			main._spawn_customer()
			var c = main.customers[-1]
			ok = ok and not c.account.is_empty()
			if int(c.account.visits) > 1:
				returning += 1
			c.cart = [{"kind": "fish", "id": "guppy", "qty": 2, "price": 4.0}, {"kind": "product", "id": "flakes", "qty": 1, "price": 5.0}]
			await soc.customer_left_store(c)
		var here := {}
		for c in main.customers:
			ok = ok and not here.has(c.account.user)   # nobody is in the store twice
			here[c.account.user] = true
		for c in main.customers:
			c.queue_free()
		main.customers.clear()
		main.register.queue.clear()
		await get_tree().process_frame
		soc._on_new_day(day)
	for p in soc._pending:
		p.delay = 0.0
	soc._process(0.1)
	var homes: Array = Game.posts.filter(func(p): return p.get("home", false))
	print("accounts ", Game.fans.size(), ", returning visits ", returning, ", posts ", Game.posts.size(), ", from home ", homes.size(),
		", avg rating %.1f" % soc.average_rating())
	ok = ok and returning > 5 and Game.fans.size() <= soc.MAX_FANS and Game.posts.size() > 0 and homes.size() > 0
	ok = ok and soc.average_rating() >= 3.0
	# an old save's post with no account still opens
	Game.posts.push_front({"id": 1, "user": "oldtimer", "color": "3498db", "stars": 4, "text": "hi", "likes": 1, "liked": false,
		"day": 2, "min": 600.0, "photo": ""})
	for w in [360.0, 900.0]:
		for tab in ["feed", "profile", "people", "@oldtimer", "@" + String(Game.fans[0].user), "@nobody"]:
			var box := VBoxContainer.new()
			add_child(box)
			main.hud.feed_tab = tab
			main.hud._feed_view(box, w)
			await get_tree().process_frame
			box.queue_free()
	ok = ok and not soc.account_named("oldtimer").is_empty()
	var a: Dictionary = Game.fans[0]
	soc.toggle_follow(a)
	var n := Game.fans.size()
	main.save_now()
	Game.fans = []
	Game.load_game()
	var b: Dictionary = soc.account_named(a.user)
	print("after loading: ", Game.fans.size(), " accounts, followed ", b.get("followed"), ", fish ", soc.fish_owned(b))
	ok = ok and Game.fans.size() == n and b.followed and int(b.look) == int(a.look)
	print("FANS OK" if ok else "FANS FAIL")
	get_tree().quit(0 if ok else 1)

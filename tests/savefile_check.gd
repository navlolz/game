extends Node
## Headless check: export the save (with photos) to text, wipe everything, import it back.
func _ready() -> void:
	var main = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await get_tree().process_frame
	main.hud._start(false)
	for i in range(3):
		await get_tree().process_frame
	Game.money = 4321.5
	Game.store_name = "Fin City"
	Game.set_decor("floor", "oak")
	# a post with a photo on disk
	DirAccess.make_dir_recursive_absolute("user://finfeed/")
	var img := Image.create(480, 270, false, Image.FORMAT_RGB8)
	img.fill(Color(0.2, 0.6, 0.9))
	img.save_png("user://finfeed/post_9999.png")
	Game.posts.push_front({"id": 9999, "user": "x", "color": "3498db", "stars": 5, "text": "hi", "likes": 3,
		"liked": false, "day": 1, "min": 600.0, "photo": "user://finfeed/post_9999.png"})
	main.save_now()
	var saved_money := Game.money
	var text := SaveFile.export_text()
	var name_ok := SaveFile.file_name() == "fin_city_day%d.json" % Game.day
	# simulate clearing the browser: save and photo gone
	DirAccess.remove_absolute(Game.SAVE_PATH)
	DirAccess.remove_absolute("user://finfeed/post_9999.png")
	Game.money = 0.0
	var bad1 := SaveFile.import_text("not json at all")
	var bad2 := SaveFile.import_text(JSON.stringify({"hello": 1}))
	# a sneaky photo path outside the FinFeed folder must be ignored
	var evil: Dictionary = JSON.parse_string(text)
	evil.photos["user://finfeed/../evil.png"] = evil.photos.values()[0]
	var err := SaveFile.import_text(JSON.stringify(evil))
	var loaded := Game.load_game()
	var photo_back := FileAccess.file_exists("user://finfeed/post_9999.png")
	var evil_written := FileAccess.file_exists("user://evil.png")
	print("export %d chars, name %s, bad files rejected %s/%s, import '%s', loaded %s money %.2f store %s floor %s photo %s evil %s" % [
		text.length(), name_ok, bad1 != "", bad2 != "", err, loaded, Game.money, Game.store_name, Game.decor.floor, photo_back, evil_written])
	var ok: bool = text.length() > 100 and name_ok and bad1 != "" and bad2 != "" and err == "" and loaded \
		and is_equal_approx(Game.money, saved_money) and Game.store_name == "Fin City" and Game.decor.floor == "oak" \
		and photo_back and not evil_written
	print("SAVEFILE OK" if ok else "SAVEFILE FAIL")
	get_tree().quit(0 if ok else 1)

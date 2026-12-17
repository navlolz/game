class_name SaveFile
## Save files you keep yourself: export the browser/user save (with FinFeed photos packed inside)
## to a .json file, and import one back.

const PHOTO_PREFIX := "user://finfeed/"

## The current save as one self-contained JSON text. Photos are packed in as JPEG (base64).
static func export_text() -> String:
	if not FileAccess.file_exists(Game.SAVE_PATH):
		return ""
	var parsed = JSON.parse_string(FileAccess.get_file_as_string(Game.SAVE_PATH))
	if typeof(parsed) != TYPE_DICTIONARY:
		return ""
	var d: Dictionary = parsed
	var photos := {}
	for p in d.get("posts", []):
		var path := String(p.get("photo", ""))
		if path.begins_with(PHOTO_PREFIX) and FileAccess.file_exists(path) and not photos.has(path):
			var img := Image.load_from_file(path)
			if img != null and not img.is_empty():
				photos[path] = Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.85))
	d["photos"] = photos
	d["export"] = {"game": "aquarium_shop", "format": 1}
	return JSON.stringify(d)

## Checks and installs an exported save. Returns "" on success, otherwise what went wrong.
static func import_text(text: String) -> String:
	var parsed = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return "That file isn't a save file."
	var d: Dictionary = parsed
	for k in ["money", "day", "fixtures", "reputation"]:
		if not d.has(k):
			return "That file isn't an Aquarium Shop save."
	DirAccess.make_dir_recursive_absolute(PHOTO_PREFIX)
	var photos: Dictionary = d.get("photos", {})
	for path in photos:
		var p := String(path)
		# only ever write photos into the FinFeed folder, with a plain file name
		if not p.begins_with(PHOTO_PREFIX) or p.get_file() != p.trim_prefix(PHOTO_PREFIX) or not p.ends_with(".png"):
			continue
		var img := Image.new()
		if img.load_jpg_from_buffer(Marshalls.base64_to_raw(String(photos[path]))) == OK:
			img.save_png(p)
	d.erase("photos")
	d.erase("export")
	var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return "Couldn't write the save."
	f.store_string(JSON.stringify(d))
	f.close()
	return ""

static func file_name() -> String:
	var nm := ""
	for ch in Game.store_name.to_lower().replace(" ", "_"):
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9") or ch == "_":
			nm += ch
	return "%s_day%d.json" % [nm if nm != "" else "aquarium_shop", Game.day]

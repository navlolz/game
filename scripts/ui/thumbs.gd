class_name Thumbs
## Product photos for the shop, the prices, storage and the tank window: real pictures of the 3D models,
## taken by tests/photo_studio.tscn and kept in assets/photos.

static var _kept := {}

static func path(id: String) -> String:
	for p in [id, "plant_" + id, "decor_" + id]:      # what stands in a tank goes by its short name
		var f := "res://assets/photos/%s.webp" % p
		if ResourceLoader.exists(f):
			return f
	return ""

static func photo(id: String) -> Texture2D:
	if not _kept.has(id):
		var f := path(id)
		if f == "":
			return Fun.pix("box")
		# cut to what is in the picture, so a slim fish fills a wide card
		var at := AtlasTexture.new()
		at.atlas = load(f)
		var im := at.atlas.get_image()
		at.region = Rect2(Vector2.ZERO, at.atlas.get_size()) if im == null else Rect2(im.get_used_rect()).grow(5).intersection(Rect2(Vector2.ZERO, at.atlas.get_size()))
		_kept[id] = at
	return _kept[id]

static func rect(id: String, size: Vector2) -> TextureRect:
	return Fun.tex_rect(photo(id), size)

## Called every frame: fetches one picture now and then, so no window has to wait for them.
static var _todo = null
static var _beat := 0
static func warm() -> void:
	if _todo is Array and _todo.is_empty():
		return
	_beat += 1
	if _beat % 3 != 0:
		return
	if _todo == null:
		_todo = Data.FISH.keys() + Data.PRODUCTS.keys() + Data.FIXTURES.keys()
		_todo.append_array(Data.DECOR_KINDS.poster.keys().map(func(k): return "poster:" + k))
	var id: String = _todo.pop_front()
	if id.begins_with("poster:"):
		PosterArt.texture(id.substr(7))
	else:
		photo(id)

class_name PosterArt
## Paints the store posters into textures (no image files needed). Cached per poster id.

const W := 240
const H := 330
static var _cache := {}

static func texture(id: String) -> Texture2D:
	if _cache.has(id):
		return _cache[id]
	var d: Dictionary = Data.POSTERS[id]
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	# background gradient
	for y in range(H):
		var c: Color = d.bg1.lerp(d.bg2, float(y) / H)
		for x in range(W):
			img.set_pixel(x, y, c)
	# bubbles
	for i in range(14):
		var r := rng.randf_range(3.0, 9.0)
		_ring(img, rng.randf_range(20, W - 20), rng.randf_range(20, H * 0.7), r, Color(1, 1, 1, 0.35))
	match String(d.shape):
		"slim":
			_fish(img, Vector2(120, 135), 72, 22, d.fish, d.accent, "stripe")
			_fish(img, Vector2(70, 215), 36, 11, d.fish, d.accent, "stripe")
		"betta":
			for k in range(7):
				var a := -0.9 + k * 0.3
				_ellipse(img, Vector2(150 + cos(a) * 45, 140 + sin(a) * 45), 48, 16, a, d.accent.lerp(d.fish, k / 7.0), 0.85)
			_ellipse(img, Vector2(105, 105), 40, 12, -0.5, d.accent, 0.8)
			_ellipse(img, Vector2(105, 170), 40, 12, 0.5, d.accent, 0.8)
			_fish(img, Vector2(105, 140), 48, 22, d.fish, d.accent, "none")
		"clown":
			_fish(img, Vector2(120, 140), 62, 36, d.fish, d.accent, "bands")
		"koi":
			_fish(img, Vector2(110, 120), 80, 25, d.accent, d.fish, "patches")
			_fish(img, Vector2(150, 220), 55, 17, d.fish, d.accent, "patches")
		"angel":
			_triangle(img, Vector2(120, 40), Vector2(120, 250), Vector2(55, 145), d.fish)
			_triangle(img, Vector2(120, 60), Vector2(185, 130), Vector2(120, 220), d.fish)
			_triangle(img, Vector2(175, 145), Vector2(215, 100), Vector2(215, 190), d.fish.darkened(0.1))
			for sx in [90, 115, 145]:
				for y in range(60, 235):
					for x in range(sx, sx + 7):
						if _in_tri(Vector2(x, y), Vector2(120, 40), Vector2(120, 250), Vector2(55, 145)) or \
								_in_tri(Vector2(x, y), Vector2(120, 60), Vector2(185, 130), Vector2(120, 220)):
							img.set_pixel(x, y, d.accent)
			_disc(img, Vector2(78, 135), 5, Color(0.05, 0.05, 0.05))
		"plants":
			for k in range(9):
				var bx := 20 + k * 25
				_ellipse(img, Vector2(bx, 210), 11, 70 + (k % 3) * 18, rng.randf_range(-0.25, 0.25), d.accent.lightened(k % 2 * 0.2), 1.0)
			_fish(img, Vector2(120, 95), 40, 13, d.fish, d.fish.darkened(0.3), "none")
			_fish(img, Vector2(175, 135), 25, 8, d.fish, d.fish.darkened(0.3), "none")
		"angler":
			_disc(img, Vector2(185, 70), 26, Color(d.accent, 0.15))
			_disc(img, Vector2(185, 70), 10, d.accent)
			for t in range(40):
				var p := Vector2(185, 70).lerp(Vector2(125, 120), t / 40.0) + Vector2(0, -sin(t / 40.0 * PI) * 25)
				_disc(img, p, 2, d.fish.lightened(0.2))
			_ellipse(img, Vector2(120, 160), 70, 55, 0.0, d.fish, 1.0)
			for k in range(7):
				var tx := 70 + k * 12
				_triangle(img, Vector2(tx, 168), Vector2(tx + 10, 168), Vector2(tx + 5, 150), Color(0.95, 0.95, 0.9))
			_disc(img, Vector2(150, 130), 9, d.accent)
			_disc(img, Vector2(150, 130), 4, Color(0, 0, 0))
		"jelly":
			for k in range(3):
				var c := Vector2(60 + k * 65, 90 + (k % 2) * 70)
				for t in range(5):
					for y in range(0, 90):
						var x := c.x - 22 + t * 11 + sin(y * 0.12 + t) * 5
						img.set_pixel(clampi(int(x), 0, W - 1), clampi(int(c.y + y), 0, H - 1), Color(d.accent, 0.8))
				_ellipse_half(img, c, 32, 26, d.fish)
	# darker title band at the bottom (the title itself is a 3D label on top)
	for y in range(int(H * 0.76), H):
		for x in range(W):
			img.set_pixel(x, y, img.get_pixel(x, y).darkened(0.55))
	var tex := ImageTexture.create_from_image(img)
	_cache[id] = tex
	return tex

static func _blend(img: Image, x: int, y: int, c: Color) -> void:
	if x < 0 or y < 0 or x >= W or y >= H:
		return
	img.set_pixel(x, y, img.get_pixel(x, y).blend(c))

static func _disc(img: Image, c: Vector2, r: float, col: Color) -> void:
	for y in range(int(c.y - r), int(c.y + r) + 1):
		for x in range(int(c.x - r), int(c.x + r) + 1):
			if Vector2(x, y).distance_to(c) <= r:
				_blend(img, x, y, col)

static func _ring(img: Image, cx: float, cy: float, r: float, col: Color) -> void:
	for y in range(int(cy - r - 1), int(cy + r) + 2):
		for x in range(int(cx - r - 1), int(cx + r) + 2):
			var d := Vector2(x, y).distance_to(Vector2(cx, cy))
			if absf(d - r) < 1.0:
				_blend(img, x, y, col)

static func _ellipse(img: Image, c: Vector2, rx: float, ry: float, ang: float, col: Color, alpha: float) -> void:
	var rr := maxf(rx, ry)
	var ca := cos(ang)
	var sa := sin(ang)
	for y in range(int(c.y - rr), int(c.y + rr) + 1):
		for x in range(int(c.x - rr), int(c.x + rr) + 1):
			var dx := x - c.x
			var dy := y - c.y
			var u := dx * ca + dy * sa
			var v := -dx * sa + dy * ca
			if (u * u) / (rx * rx) + (v * v) / (ry * ry) <= 1.0:
				_blend(img, x, y, Color(col, alpha))

static func _ellipse_half(img: Image, c: Vector2, rx: float, ry: float, col: Color) -> void:
	for y in range(int(c.y - ry), int(c.y) + 1):
		for x in range(int(c.x - rx), int(c.x + rx) + 1):
			var u := (x - c.x) / rx
			var v := (y - c.y) / ry
			if u * u + v * v <= 1.0:
				_blend(img, x, y, Color(col, 0.9))

static func _in_tri(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1 := (p - b).cross(a - b)
	var d2 := (p - c).cross(b - c)
	var d3 := (p - a).cross(c - a)
	var neg := d1 < 0 or d2 < 0 or d3 < 0
	var pos := d1 > 0 or d2 > 0 or d3 > 0
	return not (neg and pos)

static func _triangle(img: Image, a: Vector2, b: Vector2, c: Vector2, col: Color) -> void:
	for y in range(int(minf(a.y, minf(b.y, c.y))), int(maxf(a.y, maxf(b.y, c.y))) + 1):
		for x in range(int(minf(a.x, minf(b.x, c.x))), int(maxf(a.x, maxf(b.x, c.x))) + 1):
			if _in_tri(Vector2(x, y), a, b, c):
				_blend(img, x, y, col)

## A fish facing left: body ellipse, tail, fin, eye, plus an optional pattern clipped to the body.
static func _fish(img: Image, c: Vector2, rx: float, ry: float, body: Color, accent: Color, pattern: String) -> void:
	_triangle(img, c + Vector2(rx * 0.8, 0), c + Vector2(rx * 1.45, -ry * 1.1), c + Vector2(rx * 1.45, ry * 1.1), body.darkened(0.1))
	_triangle(img, c + Vector2(-rx * 0.1, -ry * 0.8), c + Vector2(rx * 0.45, -ry * 0.8), c + Vector2(rx * 0.3, -ry * 1.5), body.darkened(0.15))
	for y in range(int(c.y - ry), int(c.y + ry) + 1):
		for x in range(int(c.x - rx), int(c.x + rx) + 1):
			var u := (x - c.x) / rx
			var v := (y - c.y) / ry
			if u * u + v * v > 1.0:
				continue
			var col := body
			match pattern:
				"stripe":
					if v > -0.1 and v < 0.3:
						col = accent if u > -0.2 else body.lightened(0.3)
				"bands":
					for bu in [-0.55, 0.0, 0.55]:
						var d := absf(u - bu)
						if d < 0.12:
							col = accent
						elif d < 0.16:
							col = Color(0.05, 0.05, 0.05)
				"patches":
					if sin(u * 6.0 + 1.0) * cos(v * 3.0) > 0.25:
						col = accent
			col = col.darkened(maxf(0.0, v) * 0.25)   # a little shading underneath
			_blend(img, x, y, col)
	_disc(img, c + Vector2(-rx * 0.62, -ry * 0.2), maxf(2.0, ry * 0.18), Color(1, 1, 1))
	_disc(img, c + Vector2(-rx * 0.64, -ry * 0.2), maxf(1.2, ry * 0.1), Color(0, 0, 0))

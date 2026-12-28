class_name FishArt
## Paints a small "product photo" of a fish species (side view on a soft aqua backdrop) for
## printing on delivery boxes. Pure 2D signed-distance painting, cached per species.

const W := 192
const H := 128
static var _cache := {}

static func portrait(id: String) -> ImageTexture:
	if _cache.has(id):
		return _cache[id]
	var shot := _photo_on_water(id)
	if shot != null:
		_cache[id] = shot
		return shot
	var sp: Dictionary = Data.FISH[id]
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	var c1: Color = sp.c1
	var c2: Color = sp.c2
	var c3: Color = sp.c3
	var shape: String = sp.shape
	var pat: int = int(sp.pattern)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id)
	var bubbles := []
	for i in range(7):
		bubbles.append(Vector3(rng.randf_range(0.04, 0.96), rng.randf_range(0.05, 0.95), rng.randf_range(0.012, 0.03)))
	# body proportions: half height relative to length, and where the tail starts
	var hh := 0.17
	var tail_u := 0.24
	match shape:
		"slim", "shark": hh = 0.13
		"round", "gourami", "betta", "fancy", "guppy", "cory", "loach": hh = 0.18
		"disc", "tang": hh = 0.3
		"angel": hh = 0.24
		"oscar", "pleco": hh = 0.2
		"eel": hh = 0.055; tail_u = 0.08
	var aspect := float(H) / float(W)
	for py in range(H):
		var v := float(py) / float(H - 1)
		for px in range(W):
			var u := float(px) / float(W - 1)
			# backdrop: soft aqua studio gradient with a few bubbles
			var bg := Color(0.72, 0.9, 0.97).lerp(Color(0.25, 0.55, 0.78), v)
			bg = bg.lerp(Color(1, 1, 1), 0.25 * maxf(0.0, 1.0 - Vector2(u - 0.5, (v - 0.35) * 1.4).length() * 2.0))
			var col := bg
			for b in bubbles:
				var d := Vector2((u - b.x), (v - b.y) * aspect).length()
				if d < b.z:
					col = col.lerp(Color(1, 1, 1), 0.35 if d > b.z * 0.7 else 0.12)
			var x := u
			var y := (v - 0.5) * aspect   # y in length units, 0 = centre line, + = down
			var fc := _paint(shape, x, y, hh, tail_u, c1, c2, c3, pat)
			col = col.lerp(Color(fc.r, fc.g, fc.b), fc.a)
			# thin white frame like a printed photo panel
			if px < 3 or py < 3 or px > W - 4 or py > H - 4:
				col = Color(0.97, 0.97, 0.95)
			img.set_pixel(px, py, col)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[id] = tex
	return tex

## Returns the fish colour at (x, y) with alpha = coverage (0 outside the fish).
static func _paint(shape: String, x: float, y: float, hh: float, tail_u: float, c1: Color, c2: Color, c3: Color, pat: int) -> Color:
	if shape == "ray":
		return _ray(x, y, c1, c2, c3)
	if shape == "jelly":
		return _jelly(x, y, c1, c2, c3)
	var nose := 0.93
	var t := (x - tail_u) / (nose - tail_u)     # 0 at the tail root, 1 at the nose
	# body outline: fuller toward the head, tapering into the caudal peduncle
	var half := 0.0
	if t > 0.0 and t < 1.0:
		half = hh * pow(sin(PI * pow(t, 0.8)), 0.75) * (0.42 + 0.58 * smoothstep(0.0, 0.45, t))
	var yc := y + hh * 0.08 * sin(PI * clampf(t, 0.0, 1.0))   # slight arch of the back
	var ay := absf(yc)
	if half > 0.0 and ay < half:
		var edge := clampf((half - ay) / 0.006, 0.0, 1.0)
		var top := clampf(-yc / half, -1.0, 1.0)            # +1 at the back, -1 at the belly
		var col := c1.darkened(0.35 * maxf(top, 0.0)).lerp(c1.lightened(0.45), maxf(-top, 0.0) * 0.8)
		# markings
		match pat % 4:
			1:   # lateral stripe
				if absf(yc + half * 0.15) < half * 0.22 and t > 0.12:
					col = c2
			2:   # vertical bars
				if fmod(t * 4.5, 1.0) < 0.28 and t > 0.1 and t < 0.85:
					col = c2
			3:   # spots
				var g := Vector2(fmod(t * 9.0, 1.0) - 0.5, fmod((yc / maxf(half, 0.001) + 1.0) * 2.0, 1.0) - 0.5)
				if g.length() < 0.22:
					col = c2
			_:   # accent tint on the back half
				col = col.lerp(c2, 0.45 * smoothstep(0.45, 0.0, t))
		# gill line and sheen
		if absf(t - 0.78) < 0.012 and ay < half * 0.75:
			col = col.darkened(0.3)
		col = col.lerp(Color(1, 1, 1), 0.35 * exp(-pow((yc + half * 0.45) / (half * 0.18 + 0.001), 2.0)) * smoothstep(0.2, 0.6, t))
		# eye
		var e := Vector2(x - (tail_u + (nose - tail_u) * 0.86), yc + half * 0.25)
		var er := hh * 0.17
		if e.length() < er:
			col = Color(0.95, 0.85, 0.4) if e.length() > er * 0.55 else Color(0.03, 0.03, 0.03)
			if Vector2(e.x - er * 0.2, e.y + er * 0.2).length() < er * 0.2:
				col = Color(1, 1, 1)
		return Color(col.r, col.g, col.b, edge)
	# fins in the accent fin colour, translucent
	var fin := c3.lerp(c1, 0.3)
	# tail
	if shape != "eel" and x < tail_u + 0.01 and x > 0.03:
		var s := (tail_u + 0.01 - x) / (tail_u - 0.03)   # 0 at the root, 1 at the tip
		var spread := hh * (0.25 + 1.1 * s)
		if shape in ["fancy", "guppy", "betta"]:
			spread = hh * (0.3 + 1.7 * s)
		var fork := 0.0
		if shape in ["slim", "shark", "tang"]:
			fork = hh * 0.9 * s * s
		var r := absf(y)
		if r < spread and r > fork * (1.0 - smoothstep(0.85, 1.0, s)) - 0.001:
			var rays := 0.85 + 0.15 * sin(r / maxf(spread, 0.001) * 26.0)
			return Color(fin.r * rays, fin.g * rays, fin.b * rays, 0.75 * (1.0 - smoothstep(0.92, 1.0, s)))
	# dorsal and anal fins
	if t > 0.3 and t < 0.75:
		var fh := hh * (0.55 if shape in ["angel", "betta", "fancy"] else 0.35)
		if shape == "angel":
			fh = hh * 1.3
		if shape == "shark" and t > 0.45 and t < 0.65:
			fh = hh * 0.9
		var prof := sin(PI * (t - 0.3) / 0.45)
		if yc < 0.0 and ay < half + fh * prof and ay > half - 0.002:
			return Color(fin.r, fin.g, fin.b, 0.7)
		if yc > 0.0 and t < 0.6 and ay < half + fh * 0.7 * prof and ay > half - 0.002:
			return Color(fin.r, fin.g, fin.b, 0.6)
	return Color(0, 0, 0, 0)

static func _ray(x: float, y: float, c1: Color, c2: Color, c3: Color) -> Color:
	# seen from above: a wide disc with a whip tail
	var p := Vector2((x - 0.58) / 0.3, y / 0.26)
	var d := p.length()
	if d < 1.0:
		var col := c1.lerp(c1.darkened(0.3), d)
		var g := Vector2(fmod(x * 22.0, 1.0) - 0.5, fmod(y * 22.0 + 10.0, 1.0) - 0.5)
		if g.length() < 0.22:
			col = c2
		if Vector2(x - 0.74, absf(y) - 0.05).length() < 0.014:
			col = Color(0.05, 0.05, 0.05)
		return Color(col.r, col.g, col.b, clampf((1.0 - d) / 0.03, 0.0, 1.0))
	if x < 0.3 and x > 0.04 and absf(y) < 0.006 + (x - 0.04) * 0.02:
		return Color(c3.r, c3.g, c3.b, 1.0)
	return Color(0, 0, 0, 0)

static func _jelly(x: float, y: float, c1: Color, c2: Color, c3: Color) -> Color:
	# drifting bell with trailing tentacles (head up)
	var p := Vector2((x - 0.5) / 0.2, (y + 0.12) / 0.14)
	if p.y < 0.35 and p.length() < 1.0:
		var col := c1.lerp(Color(1, 1, 1), 0.4 * (1.0 - p.length()))
		if absf(p.length() - 0.45) < 0.06:
			col = c2
		return Color(col.r, col.g, col.b, 0.8)
	var ty := y + 0.07
	if ty > 0.0 and ty < 0.24 and absf(x - 0.5) < 0.18:
		var k := (x - 0.5) / 0.18 * 5.0 + sin(ty * 40.0) * 0.25
		if absf(k - roundf(k)) < 0.09:
			return Color(c3.r, c3.g, c3.b, 0.7 * (1.0 - ty / 0.24))
	return Color(0, 0, 0, 0)

## The real photo of the fish in front of soft blue water with a few bubbles.
static func _photo_on_water(id: String) -> ImageTexture:
	var f := Thumbs.path(id)
	if f == "":
		return null
	var pic: Image = (load(f) as Texture2D).get_image()
	if pic == null or pic.is_empty():
		return null
	if pic.is_compressed():
		pic.decompress()
	pic.clear_mipmaps()
	pic.convert(Image.FORMAT_RGBA8)
	pic.resize(174, 130, Image.INTERPOLATE_BILINEAR)
	var img := Image.create(W, H, false, Image.FORMAT_RGBA8)
	for y in range(H):
		img.fill_rect(Rect2i(0, y, W, 1), Color(0.66, 0.87, 0.95).lerp(Color(0.24, 0.55, 0.74), float(y) / H))
	img.blend_rect(pic, Rect2i(0, 0, 174, 130), Vector2i(9, -1))
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)

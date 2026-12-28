class_name Retro
extends RefCounted
## The 90s look of every window, by lamplight: warm plum plastic with worn corners, a sunset bar with the title,
## pixel letters, and the shop computer on its wooden desk.

const FONT := preload("res://assets/vt323.woff2")
static var _mono: FontVariation
## The pixel letters with every letter in its own space ("ff" and "fi" would melt together and break up columns).
static func mono() -> Font:
	if _mono == null:
		var ff: FontFile = FONT
		ff.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER      # or a scaled window rounds the last letter off a button
		_mono = FontVariation.new()
		_mono.base_font = FONT
		var ts := TextServerManager.get_primary_interface()
		_mono.opentype_features = {ts.name_to_tag("liga"): 0, ts.name_to_tag("clig"): 0, ts.name_to_tag("dlig"): 0}
	return _mono

const HEAD := preload("res://assets/righteous.woff2")
const PX := 1.3                                  # pixel letters are small for their size
const FACE := Color(0.215, 0.125, 0.155)          # window plastic
const LIGHT := Color(0.74, 0.47, 0.42)
const DARK := Color(0.075, 0.03, 0.05)
const KEY := Color(0.5, 0.255, 0.22)             # button plastic
const CREAM := Color(1.0, 0.94, 0.84)
const GOLD := Color(1.0, 0.77, 0.3)
const TEAL := Color(0.32, 0.88, 0.82)
const PINK := Color(1.0, 0.36, 0.64)

static var _cache := {}

## A box with a raised (or sunken) edge and soft, worn corners, a little lighter at the top as if under a lamp.
static func box(face: Color, up := true, w := 3, margin := 8.0) -> StyleBoxTexture:
	var key := [face.to_rgba32(), up, w]
	var pad := w + 5                    # the corners and the edge
	if not _cache.has(key):
		var n := pad * 2 + 2
		var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var lt := face.lerp(Color(1.0, 0.86, 0.66), 0.3) if up else face.darkened(0.5)
		var dk := face.darkened(0.45) if up else face.lerp(Color(1.0, 0.86, 0.66), 0.16)
		var rad := float(pad)
		for y in range(n):
			for x in range(n):
				# how deep inside the rounded outline
				var q := Vector2(absf(x + 0.5 - n * 0.5), absf(y + 0.5 - n * 0.5)) - Vector2.ONE * (n * 0.5 - rad)
				var deep := rad - Vector2(maxf(q.x, 0.0), maxf(q.y, 0.0)).length() - minf(maxf(q.x, q.y), 0.0)
				var c := face
				if deep < w + 0.5:
					var side := clampf((float(n - x - y) / n) * 1.6 + 0.5, 0.0, 1.0)
					c = dk.lerp(lt, side).lerp(face, clampf(deep - w + 0.5, 0.0, 1.0))
				if up and deep < 1.0:
					c = c.lerp(Color(0.05, 0.015, 0.03, face.a), 0.75)
				c.a = face.a * clampf(deep + 0.3, 0.0, 1.0)
				im.set_pixel(x, y, c)
		_cache[key] = ImageTexture.create_from_image(im)
	var sb := StyleBoxTexture.new()
	sb.texture = _cache[key]
	sb.set_texture_margin_all(pad)
	sb.set_content_margin_all(margin)
	sb.content_margin_left = margin + 5.0
	sb.content_margin_right = margin + 5.0
	return sb

const PAPERY := Color(1.0, 0.95, 0.85)
static func _knob(col: Color) -> ImageTexture:
	var im := Image.create(26, 26, false, Image.FORMAT_RGBA8)
	for y in range(26):
		for x in range(26):
			var d := Vector2(x - 12.5, y - 12.5).length()
			var c := Fun.INK if d > 9.5 else (col.lightened(0.35) if y < 9 else col)
			c.a = clampf(12.7 - d, 0.0, 1.0)
			im.set_pixel(x, y, c)
	return ImageTexture.create_from_image(im)

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = mono()
	t.default_font_size = int(17 * PX)
	for c in ["Label", "Button", "LineEdit", "CheckButton", "CheckBox", "OptionButton"]:
		t.set_color("font_color", c, CREAM)
	t.set_color("default_color", "RichTextLabel", CREAM)
	t.set_stylebox("panel", "PanelContainer", box(FACE, true, 3, 14.0))
	var coral := Color(0.86, 0.38, 0.32)
	for c in ["Button", "OptionButton"]:
		for q in [["normal", Fun.flat(coral, 9, 5.0, 5)], ["hover", Fun.flat(coral.lightened(0.14), 9, 5.0, 5)], ["pressed", Fun.flat(coral.darkened(0.15), 9, 5.0, 2)],
				["disabled", Fun.flat(Color(0.52, 0.45, 0.48), 9, 5.0, 4)]]:
			q[1].content_margin_left = 12
			q[1].content_margin_right = 12
			t.set_stylebox(q[0], c, q[1])
		t.set_color("font_disabled_color", c, Color(0.86, 0.8, 0.78))
		t.set_color("font_hover_color", c, Color.WHITE)
	for q in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		t.set_stylebox(q, "CheckButton", StyleBoxEmpty.new())
	# sliders: a fat groove with a round yellow knob
	var groove := Fun.flat(Color(0.33, 0.2, 0.3), 6, 0.0, 0)
	groove.content_margin_top = 6
	groove.content_margin_bottom = 6
	t.set_stylebox("slider", "HSlider", groove)
	var full := Fun.flat(Fun.TEAL, 6, 0.0, 0)
	full.content_margin_top = 6
	full.content_margin_bottom = 6
	t.set_stylebox("grabber_area", "HSlider", full)
	t.set_stylebox("grabber_area_highlight", "HSlider", full)
	for q in [["grabber", GOLD], ["grabber_highlight", GOLD.lightened(0.3)], ["grabber_disabled", Fun.GREY]]:
		t.set_icon(q[0], "HSlider", _knob(q[1]))
	var field := Fun.flat(Color(1.0, 0.99, 0.95), 9, 5.0, 0)
	field.border_width_top = 3
	field.border_color = Color(0.62, 0.48, 0.5)
	field.content_margin_left = 12
	t.set_stylebox("normal", "LineEdit", field)
	t.set_color("font_color", "LineEdit", Fun.INK)
	t.set_color("caret_color", "LineEdit", Fun.INK)
	t.set_color("font_placeholder_color", "LineEdit", Color(0.5, 0.4, 0.44, 0.8))
	t.set_color("clear_button_color", "LineEdit", Fun.SOFT)
	t.set_stylebox("focus", "LineEdit", StyleBoxEmpty.new())
	for c in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", c, Fun.flat(Color(0, 0, 0, 0.22), 6, 7.0, 0))
		for q in [["grabber", PAPERY], ["grabber_highlight", Color.WHITE], ["grabber_pressed", GOLD]]:
			t.set_stylebox(q[0], c, Fun.flat(q[1], 6, 4.0, 3))
	return t

## The coloured bar on top of a window.
static func title_bar(text: String, close: Callable, col := Color(0.82, 0.24, 0.36), icon := "") -> PanelContainer:
	var bar := PanelContainer.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([col.lightened(0.18), col, col.darkened(0.35).lerp(Color(0.35, 0.1, 0.4), 0.25)])
	g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.width = 64
	gt.height = 4
	var sb := StyleBoxTexture.new()
	sb.texture = gt
	sb.content_margin_left = 12
	sb.content_margin_right = 5
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	bar.add_theme_stylebox_override("panel", sb)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	bar.add_child(h)
	if icon != "":
		h.add_child(Fun.pic(icon, 32))
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", HEAD)
	l.add_theme_font_size_override("font_size", 23)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.35))
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var x := Button.new()
	x.text = "X"
	x.tooltip_text = "Close (Esc)"
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(42, 34)
	Fun.key(x, Fun.RED, Color.WHITE, 1.0)
	Fun.juice(x)
	x.pressed.connect(close)
	h.add_child(x)
	bar.set_meta("close", x)
	bar.set_meta("title", l)
	return bar

## Pictures for the desktop and the shop, 16 pixels wide.
const ART := {
	"Shop": ["###.............", "..#.............", "..############..", "...#..#..#..#...", "...#..#..#..#...", "...##########...", "....#...........", "....#########...", "................", ".....##...##....", ".....##...##...."],
	"Prices": [".......#######..", "......#.....#.#.", ".....#.....#.##.", "....#.......###.", "...#..#..#....#.", "..#..#..#....#..", ".#....##....#...", ".##........#....", "..##......#.....", "...##....#......", "....######......"],
	"Upgrades": [".......##.......", "......####......", ".....######.....", "....########....", "...##########...", "......####......", "......####......", "......####......", "................", "......####......", "......####......"],
	"Staff": ["......####......", ".....######.....", ".....######.....", ".....######.....", "......####......", ".......##.......", "....########....", "...##########...", "...##########...", "...##.####.##...", "...##.####.##..."],
	"Bills": ["...##########...", "...#........#...", "...#.######.#...", "...#........#...", "...#.####...#...", "...#........#...", "...#.######.#...", "...#........#...", "...#....###.#...", "...#........#...", "...#.#.##.#.#..."],
	"Decorate": [".###########....", ".############...", ".###########.#..", ".............#..", "......########..", "......#.........", ".....###........", ".....###........", ".....###........", ".....###........", ".....###........"],
	"FinFeed": ["................", "......#####.....", "#...##.....##...", "##.#.........#..", "#.#........#..#.", "#.............#.", "#.#........##.#.", "##.#.........#..", "#...##.....##...", "......#####.....", "................"],
	"Achievements": ["...##########...", ".############.#.", ".#.########..#..", ".#.########..#..", "..#########.#...", "...#######......", "....#####.......", "......#.........", "......#.........", "....#####.......", "...#######......"],
	"Store": [".##############.", ".#.##.##.##.##..", "################", "#..#..##..#..##.", ".#............#.", ".#.####..####.#.", ".#.#..#..#..#.#.", ".#.#..#..####.#.", ".#.#..#.......#.", ".#.#..#.......#.", ".##############."],
	"Fish": ["................", "......#####.....", "#...#########...", "##.##########...", "#########.####..", "##############..", "#############...", "##.##########...", "#...#########...", "......#####.....", "................"],
	"Equipment": ["......####......", "..#..######..#..", ".####......####.", "..##........##..", ".##...####...##.", "###..##..##..###", "###..##..##..###", ".##...####...##.", "..##........##..", ".####......####.", "..#..######..#.."],
	"Supplies": [".....######.....", ".....######.....", "....########....", "...##########...", "...#........#...", "...#..#..##.#...", "...#.####.#.#...", "...#..#..##.#...", "...#........#...", "...##########...", "...##########..."],
	"Scenery": [".......#........", "...#...##...#...", "...##..##..##...", "....##.##.##....", ".#...######...#.", ".##...####...##.", "..##...##...##..", "...###.##.###...", ".....######.....", ".......##.......", ".##############."],
	"Furniture": [".##############.", ".#............#.", ".#.##..###.#..#.", ".#.##..###.#..#.", ".##############.", ".#............#.", ".#.###.#..##..#.", ".#.###.#..##..#.", ".##############.", ".#............#.", ".#............#."],
}

class Icon extends Control:
	var id := "Shop"
	var px := 4.0
	var col := Color.WHITE
	func _init(p_id: String, p_px := 4.0, p_col := Color.WHITE) -> void:
		id = p_id
		px = p_px
		col = p_col
		custom_minimum_size = Vector2(16, 11) * px
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		for pass_ in [[Vector2(px, px) * 0.6, Color(0, 0, 0, 0.5)], [Vector2.ZERO, col]]:
			var art: Array = Retro.ART[id]
			for y in range(art.size()):
				var row: String = art[y]
				var x := 0
				while x < row.length():
					var n := 0
					while x + n < row.length() and row[x + n] == "#":
						n += 1
					if n > 0:
						draw_rect(Rect2(pass_[0] + Vector2(x, y) * px, Vector2(n * px, px)), pass_[1])
					x += maxi(n, 1)

## The shop computer: a cream monitor with a tube, buttons and a wooden stripe like the register.
class Monitor extends Control:
	const CREAM := Color(0.83, 0.77, 0.64)
	const RIM := 30.0
	const CHIN := 66.0
	func _box(r: Rect2, c: Color, rad: int, line := Color.TRANSPARENT, w := 0) -> void:
		var b := StyleBoxFlat.new()
		b.bg_color = c
		b.set_corner_radius_all(rad)
		b.border_color = line
		b.set_border_width_all(w)
		draw_style_box(b, r)
	func _draw() -> void:
		var sh := StyleBoxFlat.new()
		sh.bg_color = CREAM.darkened(0.55)
		sh.set_corner_radius_all(26)
		sh.shadow_color = Color(0, 0, 0, 0.55)
		sh.shadow_size = 30
		draw_style_box(sh, Rect2(Vector2(0, 6), size))
		_box(Rect2(Vector2.ZERO, size - Vector2(0, 2)), CREAM, 26, CREAM.lightened(0.3), 3)
		_box(Rect2(8, 8, size.x - 16, size.y - 18), CREAM.darkened(0.05), 20, CREAM.darkened(0.16), 2)
		var tube := Rect2(RIM - 12, RIM - 12, size.x - RIM * 2 + 24, size.y - RIM - CHIN + 24)
		_box(tube, Color(0.05, 0.045, 0.05), 20, CREAM.darkened(0.42), 4)
		var y := size.y - 27.0
		draw_string(HEAD, Vector2(44, y + 6), "FINTEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.24, 0.18, 0.2))
		draw_string(HEAD, Vector2(120, y + 6), "486", HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.8, 0.13, 0.42))
		for i in range(3):
			draw_rect(Rect2(178, y - 8 + i * 5, size.x - 560, 3), [Color(0.85, 0.16, 0.48), Color(0.45, 0.22, 0.72), Color(0.1, 0.58, 0.58)][i])
		for i in range(12):                   # vents
			draw_rect(Rect2(size.x - 350 + i * 10, y - 9, 4, 18), CREAM.darkened(0.4))
		for i in range(2):                    # brightness and contrast
			var c := Vector2(size.x - 196 + i * 42, y)
			draw_circle(c + Vector2(0, 2), 14, CREAM.darkened(0.5))
			draw_circle(c, 13, CREAM.darkened(0.12))
			draw_line(c, c + Vector2(6 - i * 13, -10), Color(0.24, 0.18, 0.2), 3)
		_box(Rect2(size.x - 104, y - 12, 48, 24), CREAM.darkened(0.2), 5, CREAM.darkened(0.45), 2)
		draw_circle(Vector2(size.x - 122, y), 5, Color(0.35, 1.0, 0.45))

## Where the monitor stands: a wooden desk in the evening, a lamp, a mug, a plant and a note for tomorrow.
class Desk extends Control:
	var t := 0.0
	func _ready() -> void:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_STOP
		var bg := ColorRect.new()
		bg.set_anchors_preset(Control.PRESET_FULL_RECT)
		bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bg.show_behind_parent = true
		bg.material = ShaderMaterial.new()
		bg.material.shader = preload("res://shaders/desk_room.gdshader")
		bg.resized.connect(func(): bg.material.set_shader_parameter("size", bg.size))
		add_child(bg)
	func _process(delta: float) -> void:
		t += delta
		queue_redraw()
	func _draw() -> void:
		var y := size.y - 34.0
		# a plant on the left
		var a := Vector2(58, y)
		for i in range(9):
			var ang := -PI * 0.5 + (i - 4) * 0.27 + sin(t * 0.7 + i) * 0.012
			var len := 118.0 - absf(i - 4) * 9.0
			var tip := a + Vector2(0, -52) + Vector2(cos(ang), sin(ang)) * len
			var mid := a + Vector2(0, -52) + Vector2(cos(ang), sin(ang)) * len * 0.55 + Vector2(0, -10)
			var n := Vector2(-sin(ang), cos(ang)) * 8.0
			var g := Color(0.2, 0.42, 0.24).lerp(Color(0.42, 0.62, 0.3), fmod(i * 0.37, 1.0))
			draw_colored_polygon(PackedVector2Array([a + Vector2(0, -50), mid + n, tip + Vector2(0, 12), mid - n]), g)
			draw_line(a + Vector2(0, -50), mid, g.darkened(0.3), 2.0, true)
		draw_colored_polygon(PackedVector2Array([a + Vector2(-34, -58), a + Vector2(34, -58), a + Vector2(24, 2), a + Vector2(-24, 2)]), Color(0.68, 0.33, 0.2))
		draw_colored_polygon(PackedVector2Array([a + Vector2(10, -58), a + Vector2(34, -58), a + Vector2(24, 2), a + Vector2(8, 2)]), Color(0.52, 0.23, 0.15))
		draw_rect(Rect2(a + Vector2(-38, -64), Vector2(76, 13)), Color(0.76, 0.4, 0.25))
		# a mug on the right, still warm
		var m := Vector2(size.x - 62, y)
		for k in range(2):
			var pts := PackedVector2Array()
			for i in range(14):
				var f := i / 13.0
				pts.append(m + Vector2(-9 + k * 18 + sin(f * 7.0 - t * 1.5 + k * 2.0) * (3.0 + f * 7.0), -70 - f * 74.0))
			draw_polyline(pts, Color(1.0, 0.93, 0.82, 0.13 + 0.04 * sin(t + k)), 5.0, true)
		draw_arc(m + Vector2(32, -32), 15, -PI * 0.5, PI * 0.5, 16, Color(0.13, 0.42, 0.44), 8.0, true)
		draw_colored_polygon(PackedVector2Array([m + Vector2(-33, -64), m + Vector2(33, -64), m + Vector2(29, 3), m + Vector2(-29, 3)]), Color(0.17, 0.52, 0.53))
		draw_colored_polygon(PackedVector2Array([m + Vector2(12, -64), m + Vector2(33, -64), m + Vector2(29, 3), m + Vector2(12, 3)]), Color(0.13, 0.42, 0.44))
		draw_set_transform(m + Vector2(0, -64), 0.0, Vector2(1.0, 0.24))
		draw_circle(Vector2.ZERO, 33, Color(0.24, 0.62, 0.62))
		draw_circle(Vector2(0, 5), 27, Color(0.2, 0.09, 0.05))
		draw_set_transform(Vector2.ZERO)
		var fish := PackedVector2Array([m + Vector2(-22, -31), m + Vector2(-10, -41), m + Vector2(4, -31), m + Vector2(12, -39), m + Vector2(12, -23), m + Vector2(4, -31), m + Vector2(-10, -21)])
		draw_polyline(fish, Color(1.0, 0.8, 0.45), 2.5, true)

## The note stuck to the monitor.
class Note extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		rotation = 0.07
	func _draw() -> void:
		draw_rect(Rect2(4, 5, 104, 92), Color(0, 0, 0, 0.28))
		draw_rect(Rect2(0, 0, 104, 92), Color(0.99, 0.87, 0.46))
		draw_rect(Rect2(0, 0, 104, 15), Color(0.93, 0.78, 0.36))
		var f := preload("res://assets/lobster.woff2")
		for i in range(3):
			draw_string(f, Vector2(10, 37 + i * 21), ["feed the", "fish, then", "coffee!"][i], HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Color(0.3, 0.18, 0.3))

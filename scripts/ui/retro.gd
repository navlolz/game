class_name Retro
extends RefCounted
## The 90s look of every window: raised plastic edges, a colour bar with the title, pixel letters,
## and the shop computer's desktop.

const FONT := preload("res://assets/vt323.woff2")
static var _mono: FontVariation
## The pixel letters with every letter in its own space ("ff" and "fi" would melt together and break up columns).
static func mono() -> Font:
	if _mono == null:
		_mono = FontVariation.new()
		_mono.base_font = FONT
		var ts := TextServerManager.get_primary_interface()
		_mono.opentype_features = {ts.name_to_tag("liga"): 0, ts.name_to_tag("clig"): 0, ts.name_to_tag("dlig"): 0}
	return _mono

const HEAD := preload("res://assets/righteous.woff2")
const PX := 1.3                                  # pixel letters are small for their size
const FACE := Color(0.155, 0.105, 0.25)          # window plastic
const LIGHT := Color(0.5, 0.38, 0.74)
const DARK := Color(0.045, 0.02, 0.09)
const KEY := Color(0.29, 0.18, 0.48)             # button plastic
const GOLD := Color(1.0, 0.77, 0.3)
const TEAL := Color(0.32, 0.88, 0.82)
const PINK := Color(1.0, 0.36, 0.64)

static var _cache := {}

## A box with a raised (or sunken) edge, like every button in 1995.
static func box(face: Color, up := true, w := 3, margin := 8.0) -> StyleBoxTexture:
	var key := [face.to_rgba32(), up, w]
	if not _cache.has(key):
		var n := w * 2 + 6
		var im := Image.create(n, n, false, Image.FORMAT_RGBA8)
		var lt := face.lerp(Color(0.85, 0.75, 1.0), 0.42) if up else face.darkened(0.6)
		var dk := face.darkened(0.6) if up else face.lerp(Color(0.85, 0.75, 1.0), 0.28)
		for y in range(n):
			for x in range(n):
				var c := face
				if x < w or y < w:
					c = lt
				if (x >= n - w or y >= n - w) and x + y >= n - 1:
					c = dk
				if up and (x == n - 1 or y == n - 1):
					c = Color(0.02, 0.01, 0.04, face.a)
				im.set_pixel(x, y, c)
		_cache[key] = ImageTexture.create_from_image(im)
	var sb := StyleBoxTexture.new()
	sb.texture = _cache[key]
	sb.set_texture_margin_all(w)
	sb.set_content_margin_all(margin)
	sb.content_margin_left = margin + 5.0
	sb.content_margin_right = margin + 5.0
	return sb

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = mono()
	t.default_font_size = int(17 * PX)
	t.set_stylebox("panel", "PanelContainer", box(FACE, true, 3, 14.0))
	t.set_stylebox("normal", "Button", box(KEY, true, 3, 4.0))
	t.set_stylebox("hover", "Button", box(KEY.lightened(0.16), true, 3, 4.0))
	t.set_stylebox("pressed", "Button", box(KEY.darkened(0.25), false, 3, 4.0))
	t.set_stylebox("disabled", "Button", box(Color(0.17, 0.15, 0.21), true, 2, 4.0))
	t.set_color("font_disabled_color", "Button", Color(0.55, 0.52, 0.6))
	t.set_color("font_hover_color", "Button", GOLD)
	t.set_stylebox("normal", "LineEdit", box(Color(0.06, 0.035, 0.11), false, 3, 5.0))
	t.set_stylebox("focus", "LineEdit", StyleBoxEmpty.new())
	for c in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", c, box(Color(0.1, 0.07, 0.16), false, 2, 7.0))
		t.set_stylebox("grabber", c, box(KEY, true, 2, 4.0))
		t.set_stylebox("grabber_highlight", c, box(KEY.lightened(0.16), true, 2, 4.0))
		t.set_stylebox("grabber_pressed", c, box(KEY.darkened(0.2), true, 2, 4.0))
	return t

## The coloured bar on top of a window.
static func title_bar(text: String, close: Callable) -> PanelContainer:
	var bar := PanelContainer.new()
	var g := Gradient.new()
	g.colors = PackedColorArray([Color(0.86, 0.16, 0.5), Color(0.42, 0.18, 0.72), Color(0.1, 0.42, 0.56)])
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
	bar.add_child(h)
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", HEAD)
	l.add_theme_font_size_override("font_size", 20)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	var x := Button.new()
	x.text = "X"
	x.tooltip_text = "Close (Esc)"
	x.focus_mode = Control.FOCUS_NONE
	x.custom_minimum_size = Vector2(38, 30)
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

class_name Fun
extends RefCounted
## The building blocks of every window: glass panes, light cards, smooth pills, clean pictures, gauges and key caps.
## Each program has its own colour.

const PAPER := Color(0.975, 0.978, 0.99, 0.94)
const PAPER2 := Color(0.91, 0.915, 0.935)
const INK := Color(0.11, 0.115, 0.14)
const SOFT := Color(0.42, 0.43, 0.47)          # small print on a card
const GREEN := Color(0.16, 0.7, 0.32)
const BLUE := Color(0.04, 0.48, 1.0)
const RED := Color(0.98, 0.24, 0.21)
const ORANGE := Color(1.0, 0.56, 0.04)
const YELLOW := Color(1.0, 0.8, 0.1)
const WALNUT := Color(0.62, 0.42, 0.24)
const PINK := Color(1.0, 0.2, 0.38)
const TEAL := Color(0.12, 0.65, 0.75)
const GREY := Color(0.56, 0.56, 0.58)

const APP := {
	"Shop": Color(0.04, 0.48, 1.0), "Prices": Color(0.16, 0.7, 0.32), "Upgrades": Color(0.24, 0.47, 0.62),
	"Staff": Color(1.0, 0.56, 0.04), "Bills": Color(0.98, 0.24, 0.21), "Decorate": Color(1.0, 0.24, 0.48),
	"FinFeed": Color(0.1, 0.64, 0.86), "Achievements": Color(0.96, 0.68, 0.05), "Store": Color(0.12, 0.65, 0.62),
}
const DEPT := {"Fish": BLUE, "Equipment": Color(0.24, 0.47, 0.62), "Supplies": ORANGE, "Scenery": GREEN, "Furniture": Color(0.62, 0.47, 0.34)}

# ------------------------------------------------------------------ pictures
## The colour of each picture where nothing else is asked for.
const COL := {"coin": GREEN, "sun": YELLOW, "moon": Color(0.55, 0.72, 0.95), "star": YELLOW, "heart": PINK, "drop": BLUE, "leaf": GREEN, "dirt": Color(0.62, 0.47, 0.34),
	"food": ORANGE, "sponge": TEAL, "siphon": BLUE, "medicine": RED, "bulb": YELLOW, "lightoff": YELLOW, "heater": RED, "bolt": YELLOW, "house": TEAL, "truck": BLUE, "box": Color(0.72, 0.54, 0.34),
	"person": ORANGE, "user": ORANGE, "bag": BLUE, "skull": GREY, "plant": GREEN, "fern": GREEN, "coral": TEAL, "castle": GREY, "gravel": Color(0.62, 0.47, 0.34), "tank": BLUE,
	"shelf": Color(0.62, 0.47, 0.34), "vending": ORANGE, "trophy": YELLOW, "lock": GREY, "check": GREEN, "cross": RED, "happy": GREEN, "ok": YELLOW, "unsure": ORANGE,
	"angry": RED, "brush": PINK, "roller": PINK, "camera": GREY, "music": PINK, "gear": GREY, "door": Color(0.62, 0.47, 0.34), "save": BLUE, "bank": GREEN,
	"calendar": BLUE, "net": TEAL, "quick": ORANGE, "megaphone": RED, "cold": BLUE, "fish": ORANGE, "filter": Color(0.24, 0.47, 0.62)}

static var _tex := {}
## A white picture, smooth at any size; whoever shows it gives it a colour.
static func pix(id: String) -> Texture2D:
	if not _tex.has(id):
		var path := "res://assets/icons/%s.png" % id
		var im: Image = (load(path if ResourceLoader.exists(path) else "res://assets/icons/box.png") as Texture2D).get_image()
		im.convert(Image.FORMAT_RGBA8)
		im.generate_mipmaps()
		_tex[id] = ImageTexture.create_from_image(im)
	return _tex[id]

static func pic(id: String, size := 36.0, tint := Color.TRANSPARENT) -> TextureRect:
	var r := tex_rect(pix(id), Vector2(size, size))
	r.self_modulate = tint if tint.a > 0.0 else COL.get(id, INK)
	return r

static func tex_rect(t: Texture2D, size: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = size
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

# ------------------------------------------------------------------ boxes
## `_lip` and `_edge` are left from the days of chunky plastic buttons.
static func flat(col: Color, rad := 12, margin := 8.0, _lip := 0, _edge := Color.TRANSPARENT) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = col
	s.set_corner_radius_all(rad)
	s.corner_detail = 12
	s.set_content_margin_all(margin)
	s.anti_aliasing_size = 0.8
	return s

## A light card with a soft shadow.
static func card(col := PAPER, margin := 12.0) -> StyleBoxFlat:
	var s := flat(col, 18, margin)
	s.set_border_width_all(1)
	s.border_color = Color(1, 1, 1, 0.55)
	s.shadow_color = Color(0, 0.02, 0.06, 0.12)
	s.shadow_size = 8
	s.shadow_offset = Vector2(0, 3)
	return s

const GLASS := preload("res://shaders/glass.gdshader")
const SMOKE := Color(0.07, 0.085, 0.12, 0.6)
## Turn a panel into a pane of glass over whatever is behind it.
static func glass(p: Control, tint := SMOKE, rad := 26.0, margin := 0.0, blur := 3.6) -> Control:
	var s := flat(Color.WHITE, int(rad), margin)
	s.shadow_color = Color(0, 0, 0, 0.3)
	s.shadow_size = int(clampf(rad * 0.7, 8.0, 22.0))
	s.shadow_offset = Vector2(0, 5)
	p.add_theme_stylebox_override("panel", s)
	var m: ShaderMaterial = p.material if p.material is ShaderMaterial else ShaderMaterial.new()
	m.shader = GLASS
	m.set_shader_parameter("tint", tint)
	m.set_shader_parameter("rad", rad)
	m.set_shader_parameter("blur", blur)
	if p.material != m:
		p.material = m
		p.draw.connect(func(): m.set_shader_parameter("size", p.size))
	return p

## A fresh look at the picture so far, for glass on top of something that was drawn after the last look.
static func look_again() -> BackBufferCopy:
	var b := BackBufferCopy.new()
	b.copy_mode = BackBufferCopy.COPY_MODE_VIEWPORT
	return b

## Dress a button as a smooth coloured pill.
static func key(b: Button, col: Color, text_col := Color.WHITE, margin := 6.0) -> Button:
	var up := flat(col, 20, margin)
	up.content_margin_left = margin + 10
	up.content_margin_right = margin + 10
	up.set_border_width_all(1)
	up.border_blend = true
	up.border_color = col.lightened(0.28)
	up.shadow_color = Color(0, 0.02, 0.06, 0.16)
	up.shadow_size = 5
	up.shadow_offset = Vector2(0, 2)
	var over := up.duplicate()
	over.bg_color = col.lightened(0.12)
	var down := up.duplicate()
	down.bg_color = col.darkened(0.14)
	down.border_color = col.darkened(0.14)
	down.shadow_size = 1
	var off := up.duplicate()
	off.bg_color = Color(0.62, 0.64, 0.68, 0.45)
	off.border_color = Color(1, 1, 1, 0.12)
	off.shadow_size = 0
	for q in [["normal", up], ["hover", over], ["pressed", down], ["disabled", off]]:
		b.add_theme_stylebox_override(q[0], q[1])
	for q in ["font_color", "font_hover_color", "font_pressed_color", "icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
		b.add_theme_color_override(q, text_col)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.75))
	b.add_theme_color_override("icon_disabled_color", Color(1, 1, 1, 0.75))
	return b

static func with_icon(b: Button, id: String, size := 26) -> Button:
	b.icon = pix(id)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.add_theme_constant_override("icon_max_width", size)
	b.add_theme_constant_override("h_separation", 8)
	if b.has_theme_color_override("font_color") and b.get_theme_color("font_color").get_luminance() < 0.4:
		for q in ["icon_normal_color", "icon_hover_color", "icon_pressed_color"]:
			b.add_theme_color_override(q, COL.get(id, INK))
	b.custom_minimum_size.y = maxf(b.custom_minimum_size.y, size + 14)
	return b

## Buttons swell a little under the mouse and give when pressed.
static func juice(b: Button) -> Button:
	b.mouse_entered.connect(func():
		if not b.disabled:
			_to(b, 1.045)
			Sfx.play("click", -26.0, 1.9))
	b.mouse_exited.connect(func(): _to(b, 1.0))
	b.button_down.connect(func(): _to(b, 0.95))
	b.button_up.connect(func(): _to(b, 1.045 if b.is_hovered() else 1.0))
	return b

static func _to(c: Control, s: float) -> void:
	if c.is_inside_tree():
		c.pivot_offset = c.size * 0.5
		c.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(c, "scale", Vector2.ONE * s, 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

static func pop(c: Control) -> void:
	if c.is_inside_tree():
		c.pivot_offset = c.size * 0.5
		c.scale = Vector2.ONE * 1.1
		c.create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).tween_property(c, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

# ------------------------------------------------------------------ words
static func head(text: String, size := 20, col := INK) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Retro.HEAD)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

## `size` counts as it did for the old narrow letters.
static func small(text: String, col := SOFT, size := 20) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Retro.mono())
	l.add_theme_font_size_override("font_size", roundi(size * 0.79))
	l.add_theme_color_override("font_color", col)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func wrap(l: Label, w := 0.0) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = w
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return l

static func cut(l: Label, w := 0.0) -> Label:
	l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	l.clip_text = true
	l.custom_minimum_size.x = w
	return l

## A little coloured label: a price, a number, a state.
static func chip(text: String, col := YELLOW, text_col := INK, icon := "", size := 18) -> PanelContainer:
	var p := PanelContainer.new()
	var s := flat(col, 16, 4.0)
	s.content_margin_left = 11
	s.content_margin_right = 11
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 5)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(h)
	if icon != "":
		h.add_child(pic(icon, size + 3, Color.WHITE if col.a > 0.5 and text_col.get_luminance() > 0.6 else Color.TRANSPARENT))
	var l := head(text, size, text_col)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.add_child(l)
	p.set_meta("label", l)
	return p

## A key from the keyboard.
static func keycap(text: String, size := 20, col := Color.TRANSPARENT) -> PanelContainer:
	var p := PanelContainer.new()
	var c: Color = col if col.a > 0.0 else Color(0.97, 0.975, 0.99, 0.95)
	var s := flat(c, 9, 3.0)
	s.content_margin_left = 9
	s.content_margin_right = 9
	s.shadow_color = Color(0, 0, 0, 0.35)
	s.shadow_size = 2
	s.shadow_offset = Vector2(0, 2)
	p.add_theme_stylebox_override("panel", s)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := head(text, size, Color.WHITE if c.get_luminance() < 0.62 else INK)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.custom_minimum_size.x = size * 0.8
	p.add_child(l)
	return p

## A number with a picture over a word: "3 customers".
static func tile(icon: String, value: String, word: String, col: Color, w := 0.0) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", card(PAPER, 8.0))
	p.custom_minimum_size.x = w
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	p.add_child(h)
	h.add_child(badge(icon, col, 52))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 0)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	v.add_child(head(value, 24, INK))
	v.add_child(small(word))
	return p

const TILE := preload("res://assets/icons/_tile.png")
## A picture on a coloured app tile.
static func badge(icon: String, col: Color, size := 56.0, _tint := Color.TRANSPARENT) -> Control:
	var p := tex_rect(TILE, Vector2(size, size))
	p.self_modulate = col.lightened(0.14)
	var g := pic(icon, size * 0.6, Color.WHITE)
	g.position = Vector2(size, size) * 0.2
	g.size = Vector2(size, size) * 0.6
	p.add_child(g)
	return p

## A smooth bar that runs up to its value.
class Gauge extends Control:
	var value := 0.0             # 0..1
	var shown := 0.0
	var col := Fun.GREEN
	func _init(v := 0.0, c := Fun.GREEN, w := 180.0, h := 22.0, _n := 14) -> void:
		value = clampf(v, 0.0, 1.0)
		col = c
		custom_minimum_size = Vector2(w, h)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func put(v: float, c: Color) -> void:
		value = clampf(v, 0.0, 1.0)
		if col != c:
			col = c
			queue_redraw()
	func _process(delta: float) -> void:
		if absf(shown - value) > 0.001:
			shown = lerpf(shown, value, 1.0 - exp(-delta * 7.0))
			queue_redraw()
	func _draw() -> void:
		var h := minf(size.y, 10.0)
		var r := Rect2(0, (size.y - h) * 0.5, size.x, h)
		draw_style_box(Fun.flat(Color(0.5, 0.52, 0.58, 0.28), 5, 0.0), r)
		if shown > 0.005:
			r.size.x = maxf(h, r.size.x * shown)
			draw_style_box(Fun.flat(col, 5, 0.0), r)

## Dots for "2 of 5".
class Pips extends Control:
	var n := 0
	var of := 1
	var col := Fun.YELLOW
	func _init(p_n: int, p_of: int, c := Fun.YELLOW, d := 14.0) -> void:
		n = p_n
		of = p_of
		col = c
		custom_minimum_size = Vector2(of * (d + 1.0), d)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var d := size.y
		for i in range(of):
			draw_circle(Vector2(i * (d + 1.0) + d * 0.5, d * 0.5), d * 0.36, col if i < n else Color(0.5, 0.52, 0.58, 0.32), true, -1.0, true)

## A sample of paint, floor or mural.
class Swatch extends Control:
	var a := Color.WHITE
	var b := Color.WHITE
	var kind := ""
	func _init(p_a: Color, p_b: Color, p_kind: String, sz := Vector2(120, 70)) -> void:
		a = p_a
		b = p_b
		kind = p_kind
		custom_minimum_size = sz
		clip_contents = true
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, a)
		match kind:
			"floor":
				var s := size.y / 3.0
				for y in range(3):
					for x in range(int(size.x / s) + 1):
						if (x + y) % 2 == 1:
							draw_rect(Rect2(x * s, y * s, s, s), b)
			"planks":
				for y in range(4):
					var h := size.y / 4.0
					draw_rect(Rect2(0, y * h, size.x, h), a.lerp(b, fmod(y * 0.37, 1.0)))
					draw_line(Vector2(0, y * h), Vector2(size.x, y * h), a.darkened(0.4), 2.0)
					draw_line(Vector2(size.x * fmod(0.3 + y * 0.43, 1.0), y * h), Vector2(size.x * fmod(0.3 + y * 0.43, 1.0), (y + 1) * h), a.darkened(0.4), 2.0)
			"confetti":
				for i in range(22):
					var p := Vector2(fmod(i * 47.3, size.x), fmod(i * 29.7, size.y))
					draw_circle(p, 3.0, [Fun.PINK, Fun.YELLOW, Fun.TEAL, Fun.ORANGE][i % 4])
			"trim":
				draw_rect(r, Color(0.2, 0.14, 0.09))
				for i in range(3):
					draw_rect(Rect2(0, size.y * (0.24 + i * 0.2), size.x, size.y * 0.12), a.lightened(i * 0.12))
			"mural":
				for i in range(3):
					var pts := PackedVector2Array()
					for k in range(13):
						var x := size.x * k / 12.0
						pts.append(Vector2(x, size.y * (0.35 + i * 0.2) + sin(k * 0.9 + i) * 5.0))
					draw_polyline(pts, b.lightened(i * 0.15), 5.0, true)
			"rug":
				draw_rect(r, Fun.PAPER2)
				var m := r.grow_individual(-10, -12, -10, -12)
				draw_rect(m, a)
				draw_rect(m.grow(-6), a.lightened(0.3), false, 3.0)
				draw_rect(m.grow(-13), a.darkened(0.3))
				for i in range(9):
					var y := m.position.y + m.size.y * (i + 0.5) / 9.0
					draw_line(Vector2(m.position.x - 5, y), Vector2(m.position.x, y), a.darkened(0.2), 2.0)
					draw_line(Vector2(m.end.x, y), Vector2(m.end.x + 5, y), a.darkened(0.2), 2.0)
			"bench":
				draw_rect(r, Fun.PAPER2)
				var y0 := size.y * 0.42
				draw_style_box(Fun.flat(a, 7, 0.0, 5), Rect2(14, y0, size.x - 28, 20))
				for x in [24.0, size.x - 30.0]:
					draw_rect(Rect2(x, y0 + 20, 6, size.y * 0.26), Color(0.3, 0.2, 0.2))
			"neon":
				draw_rect(r, Color(0.1, 0.075, 0.055))
				var c := size * 0.5
				var pts := PackedVector2Array()
				for k in range(25):
					var t := TAU * k / 24.0
					pts.append(c + Vector2(cos(t) * size.x * 0.2 + 4.0, sin(t) * size.y * 0.24))
				var fin := PackedVector2Array([c + Vector2(-size.x * 0.17, 0), c + Vector2(-size.x * 0.3, -size.y * 0.2), c + Vector2(-size.x * 0.3, size.y * 0.2), c + Vector2(-size.x * 0.17, 0)])
				for q in [[9.0, 0.16], [6.0, 0.3], [2.5, 1.0]]:
					var col := Color(a, q[1]) if q[1] < 1.0 else a.lightened(0.45)
					draw_polyline(pts, col, q[0], true)
					draw_polyline(fin, col, q[0], true)

## The shop from above: what is built, and what could be.
class FloorPlan extends Control:
	var built := 0
	var names := []
	func _init(p_built: int, p_names: Array) -> void:
		built = p_built
		names = p_names
		custom_minimum_size = Vector2(0, 178)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func _draw() -> void:
		var unit := size.x / (16.0 + 8.0 * names.size())
		var x := 0.0
		for i in range(names.size() + 1):
			var w := (16.0 if i == 0 else 8.0) * unit
			var r := Rect2(x + 3, 4, w - 6, size.y - 8)
			var on := i <= built
			if on:
				draw_style_box(Fun.flat(Color(0.16, 0.56, 0.95, 0.75), 16, 0.0, 0), r)
				for k in range(1, 7):
					draw_line(r.position + Vector2(4, r.size.y * k / 7.0), r.position + Vector2(r.size.x - 4, r.size.y * k / 7.0), Color(1, 1, 1, 0.07), 1.0)
				var n := 4 if i == 0 else 2
				for k in range(n):
					var c := r.position + Vector2(r.size.x * (k + 0.5) / n, r.size.y * 0.24)
					draw_texture_rect(Fun.pix("tank" if (k + i) % 2 == 0 else "shelf"), Rect2(c - Vector2(24, 24), Vector2(48, 48)), false, Color(1, 1, 1, 0.9))
			else:
				var c := Color(1, 1, 1, 0.55 if i == built + 1 else 0.25)
				draw_style_box(Fun.flat(Color(1, 1, 1, 0.08), 16, 0.0, 0), r)
				for k in range(int(r.size.x / 18.0)):
					for y in [r.position.y, r.end.y - 3]:
						draw_rect(Rect2(r.position.x + k * 18.0 + 4, y, 10, 3), c)
				for k in range(int(r.size.y / 18.0)):
					for xx in [r.position.x, r.end.x - 3]:
						draw_rect(Rect2(xx, r.position.y + k * 18.0 + 4, 3, 10), c)
				draw_texture_rect(Fun.pix("lock"), Rect2(r.get_center() - Vector2(21, 40), Vector2(42, 42)), false, Color(1, 1, 1, c.a + 0.3))
			var t: String = "Your store" if i == 0 else String(names[i - 1])
			var fs := 20 if i == 0 else 16
			draw_string(Retro.HEAD, Vector2(r.position.x, r.end.y - 20), t, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, fs, Color.WHITE)
			x += w

## A mini-game's panel: a pane of glass with its picture and name, then room for keys, gauges and a big button.
static func game_panel(title: String, icon: String, col: Color, w: float, at := Vector2(12, 112)) -> Array:
	var pc := PanelContainer.new()
	pc.position = at
	pc.custom_minimum_size.x = w
	glass(pc, SMOKE, 26.0, 16.0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	pc.add_child(v)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 11)
	h.add_child(badge(icon, col, 38))
	h.add_child(head(title, 21, Color.WHITE))
	v.add_child(h)
	return [pc, v]

## Rows of key caps with what they do: [[["W", "A"], "move"], ...]
static func keys(rows: Array) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	for q in rows:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 3)
		for k in q[0]:
			h.add_child(keycap(k, 14))
		h.add_child(small("  " + q[1], Color(1, 1, 1, 0.82), 19))
		v.add_child(h)
	return v

## Picture, word, gauge and number on one line: [row, gauge, number].
static func meter(icon: String, word: String, col: Color, w := 150.0) -> Array:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	h.add_child(pic(icon, 24))
	var l := head(word, 15, Color.WHITE)
	l.custom_minimum_size.x = 66
	h.add_child(l)
	var g := Gauge.new(0.0, col, w, 24, 12)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(g)
	var n := head("", 15, Color(1, 1, 1, 0.85))
	n.custom_minimum_size.x = 50
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	h.add_child(n)
	return [h, g, n]

static func done(b: Button, icon := "check") -> Button:
	b.focus_mode = Control.FOCUS_NONE
	key(b, GREEN)
	with_icon(b, icon, 24)
	b.add_theme_font_override("font", Retro.HEAD)
	b.add_theme_font_size_override("font_size", 18)
	b.custom_minimum_size.y = 46
	return juice(b)

## Paper behind the words of a rich text.
static func rich(size := 17, col := INK) -> RichTextLabel:
	var t := RichTextLabel.new()
	t.bbcode_enabled = true
	t.fit_content = true
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.add_theme_font_size_override("normal_font_size", size)
	t.add_theme_font_size_override("bold_font_size", size)
	t.add_theme_color_override("default_color", col)
	return t

## Pictures for tabs and buttons that go by a word.
const WORDS := {"Fish": "fish", "Live Fish": "fish", "Saltwater Fish": "coral", "Equipment": "gear", "Supplies": "food", "Scenery": "plant",
	"Aquariums": "tank", "Filters": "filter", "Heaters": "heater", "Lighting": "bulb", "Food": "food", "Care": "medicine", "Accessories": "net",
	"Snacks": "vending", "Plants": "plant", "Decor": "castle", "Substrate": "gravel", "Reef": "coral", "Furniture": "chair",
	"Licenses": "calendar", "Upgrades": "star", "Expansion": "house", "Paint & floor": "roller", "Things to place": "plant",
	"Controls": "gear", "First day": "sun", "Tanks": "tank", "Growing": "star", "Electricity": "bolt", "Water": "drop", "Rent": "house"}
